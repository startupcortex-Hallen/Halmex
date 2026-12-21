#requires -Version 5.1
<#
.SYNOPSIS
  Publicacao controlada e em etapas do HALMEX (Supabase + Edge Functions + build do app).

.DESCRIPTION
  Executa TODAS as fases na ordem, com portoes de seguranca (para no primeiro erro):
    Fase 0  - autenticacao/vinculo + preflight somente leitura + portoes
    Fase 1  - backup completo do banco (schema+dados) + backup data-only + checksums
    Fase 2  - dry-run e push das 3 migrations + pos-checks + comparacao de contagens
    Fase 3  - secrets (janela de graca de 7 dias) + deploy das Edge Functions + smoke
    Fase 4  - build web e APK
    Fase 5  - publica o web novo na Vercel (auto-deploy Git) e confirma o dominio

  Requer:
    - SUPABASE_ACCESS_TOKEN no ambiente (Personal Access Token) OU `supabase login` previo
    - SUPABASE_DB_PASSWORD no ambiente (senha do banco de producao)
    - -ConfirmDeploy para confirmar alteracoes em producao

.EXAMPLE
  $env:SUPABASE_ACCESS_TOKEN = '<pat>'
  $env:SUPABASE_DB_PASSWORD = '<db-password>'
  powershell -ExecutionPolicy Bypass -File scripts\deploy_production.ps1 -ConfirmDeploy
#>
param(
  [switch]$ConfirmDeploy,
  [switch]$SkipBuild,
  [string]$ProjectRef = "tbckigurtfwpgnuhrapr"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$logDir = Join-Path $root "backups"
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir | Out-Null }
$logFile = Join-Path $logDir "deploy-$stamp.log"
Start-Transcript -Path $logFile | Out-Null

function Write-Step([string]$title) {
  Write-Host ""
  Write-Host "==============================================================="
  Write-Host " $title"
  Write-Host "==============================================================="
}

function Invoke-Supa {
  param(
    [Parameter(Mandatory = $true)][string[]]$SupaArgs,
    [switch]$AllowFail,
    [switch]$Quiet
  )
  $display = @()
  for ($i = 0; $i -lt $SupaArgs.Count; $i++) {
    if ($SupaArgs[$i] -eq "--password" -and ($i + 1) -lt $SupaArgs.Count) {
      $display += "--password"
      $display += "***"
      $i++
    } else {
      $display += $SupaArgs[$i]
    }
  }
  if (-not $Quiet) { Write-Host "> npx supabase $($display -join ' ')" }
  $prev = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  $raw = & npx --yes supabase@latest @SupaArgs 2>&1
  $code = $LASTEXITCODE
  $ErrorActionPreference = $prev
  $text = ($raw | Out-String).Trim()
  if (-not $AllowFail -and $code -ne 0) {
    throw "Comando falhou (exit $code): supabase $($display -join ' ')`n$text"
  }
  return [PSCustomObject]@{ Code = $code; Text = $text }
}

function Get-GateValue {
  param([string]$Text, [string]$Key)
  $pattern = [regex]::Escape($Key) + "=([^\s|]+)"
  $match = [regex]::Match($Text, $pattern)
  if (-not $match.Success) { throw "Nao foi possivel ler '$Key' da saida do banco." }
  return $match.Groups[1].Value
}

function Get-EnvValue([string]$path, [string]$key) {
  if (-not (Test-Path $path)) { return "" }
  foreach ($line in Get-Content $path) {
    $trimmed = $line.Trim()
    if ($trimmed -eq "" -or $trimmed.StartsWith("#")) { continue }
    $idx = $trimmed.IndexOf("=")
    if ($idx -lt 1) { continue }
    $k = $trimmed.Substring(0, $idx).Trim()
    if ($k -ne $key) { continue }
    $v = $trimmed.Substring($idx + 1).Trim()
    if (($v.StartsWith('"') -and $v.EndsWith('"')) -or ($v.StartsWith("'") -and $v.EndsWith("'"))) {
      $v = $v.Substring(1, $v.Length - 2)
    }
    return $v
  }
  return ""
}

if (-not $ConfirmDeploy) {
  throw "Nada foi alterado. Reexecute com -ConfirmDeploy para autorizar alteracoes em producao."
}

$dbPassword = $env:SUPABASE_DB_PASSWORD
$dbAuth = @()
if ($dbPassword -and $dbPassword.Trim().Length -gt 0) { $dbAuth = @("--password", $dbPassword) }

$anonKey = Get-EnvValue (Join-Path $root ".env") "SUPABASE_ANON_KEY"
if (-not $anonKey) { throw ".env sem SUPABASE_ANON_KEY. Build web/APK e smoke dependem dessa chave publica." }

$newMigrations = @(
  "20261220001000_product_negotiation.sql",
  "20261220002000_product_negotiation_threads.sql",
  "20261220050000_integration_negotiation_security.sql"
)
$newVersions = $newMigrations | ForEach-Object { $_.Replace(".sql", "") }
$existingVersions = Get-ChildItem (Join-Path $root "supabase\migrations") -Filter "*.sql" |
  Where-Object { $newMigrations -notcontains $_.Name } |
  ForEach-Object { $_.BaseName } |
  Sort-Object

try {
  Write-Step "FASE 0 - Autenticacao e preflight (somente leitura)"
  $projects = Invoke-Supa -SupaArgs @("projects", "list") -AllowFail
  if ($projects.Code -ne 0 -or $projects.Text -match "AccessTokenRequiredError|Access token not provided") {
    throw "Supabase CLI sem autenticacao. Rode 'npx supabase login' ou defina SUPABASE_ACCESS_TOKEN."
  }
  Write-Host "Autenticacao Supabase: OK"

  if (-not $dbPassword) {
    Write-Host "Aviso: SUPABASE_DB_PASSWORD nao definido; comandos de banco podem pedir senha e falhar em modo nao interativo."
  }

  $migrationList = Invoke-Supa -SupaArgs (@("migration", "list", "--remote=$ProjectRef") + $dbAuth)
  $migrationList.Text | Out-File (Join-Path $logDir "migration-list-$stamp.txt") -Encoding UTF8

  $gateExpected = ($existingVersions | ForEach-Object { "('$_')" }) -join ","
  $gateSql = @"
with expected(version) as (values $gateExpected)
select 'GATE_MISSING_BASELINE=' || coalesce(string_agg(e.version, ','), '')
from expected e
left join supabase_migrations.schema_migrations m on m.version = e.version
where m.version is null;
"@
  $gate = Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $gateSql)
  $missing = Get-GateValue -Text $gate.Text -Key "GATE_MISSING_BASELINE"
  if ($missing -ne "") {
    throw "Migrations base ausentes no historico de producao: $missing. NAO usar db push. Aplicar manualmente/conferir drift."
  }
  Write-Host "Historico de migrations alinhado com as 31 migrations existentes: OK"

  $depsSql = @"
select 'GATE_DEPENDENCIES=' || count(*)::text
from pg_depend d
where d.deptype not in ('i', 'a')
  and d.classid <> 'pg_proc'::regclass
  and d.refobjid in (
    select p.oid from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname in ('create_sale', 'marketplace_feed')
  );
"@
  $deps = Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $depsSql)
  $depCount = Get-GateValue -Text $deps.Text -Key "GATE_DEPENDENCIES"
  if ($depCount -ne "0") {
    throw "Existem $depCount dependencias de objetos em create_sale/marketplace_feed. Revise preflight secao 5 antes de prosseguir."
  }
  Write-Host "Sem dependencias bloqueando DROP FUNCTION: OK"

  $tablesSql = @"
select 'GATE_TABLES=' || count(*)::text
from information_schema.tables
where table_schema = 'public'
  and table_name in ('stores','store_members','profiles','plans','subscriptions','products','sales','sale_items','pending_signups','academy_reviews','marketplace_listings','app_settings');
"@
  $tablesGate = Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $tablesSql)
  $tableCount = Get-GateValue -Text $tablesGate.Text -Key "GATE_TABLES"
  if ($tableCount -ne "12") {
    throw "Schema inesperado: $tableCount/12 tabelas base encontradas. Abortando."
  }
  Write-Host "Tabelas base presentes: OK"

  $couponTablesSql = @"
select 'GATE_COUPON_TABLES=' || count(*)::text
from information_schema.tables
where table_schema = 'public'
  and table_name in ('coupon_admins','coupons','coupon_redemptions');
"@
  $couponTablesGate = Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $couponTablesSql)
  $couponTableCount = Get-GateValue -Text $couponTablesGate.Text -Key "GATE_COUPON_TABLES"
  if ($couponTableCount -ne "3") {
    throw "Modulo de cupons ausente/incompleto no banco ($couponTableCount/3 tabelas). Verifique a migration 20261220030000 antes de prosseguir."
  }
  $couponPlanSql = @"
select 'GATE_COUPON_PLAN=' || count(*)::text from public.plans where slug = 'coupon';
"@
  $couponPlanGate = Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $couponPlanSql)
  if ((Get-GateValue -Text $couponPlanGate.Text -Key "GATE_COUPON_PLAN") -ne "1") {
    throw "Plano interno 'coupon' ausente. Modulo de cupons incompativel."
  }
  $couponFnSql = @"
select 'GATE_COUPON_FN=' || count(*)::text
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.proname in ('redeem_coupon','coupon_precheck','expire_coupons');
"@
  $couponFnGate = Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $couponFnSql)
  if ((Get-GateValue -Text $couponFnGate.Text -Key "GATE_COUPON_FN") -ne "3") {
    throw "Funcoes de cupons ausentes. Modulo de cupons incompativel."
  }
  Write-Host "Modulo de cupons presente (3 tabelas, plano interno, RPCs): OK"

  $accessFnSql = @"
select 'GATE_ACCESS_FNS=' || count(*)::text
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.proname in ('store_access_allowed','session_has_active_subscription','activate_trial_account');
"@
  $accessFnGate = Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $accessFnSql)
  if ((Get-GateValue -Text $accessFnGate.Text -Key "GATE_ACCESS_FNS") -ne "3") {
    throw "Helpers de acesso da migration 20261220040000 ausentes. Banco de producao divergente; abortando."
  }
  Write-Host "Helpers de acesso (040000) presentes: OK"

  $preflight = Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--file", "supabase/preflight/pre_deploy_checks.sql", "--output-format", "text")
  $preflightFile = Join-Path $logDir "preflight-$stamp.txt"
  $preflight.Text | Out-File $preflightFile -Encoding UTF8
  Write-Host "Preflight read-only salvo em: $preflightFile"
  Write-Host $preflight.Text

  $countsSql = @"
select 'COUNT|' || t || '|' || n::text
from (
  select 'profiles' t, count(*) n from public.profiles
  union all select 'stores', count(*) from public.stores
  union all select 'store_members', count(*) from public.store_members
  union all select 'products', count(*) from public.products
  union all select 'sales', count(*) from public.sales
  union all select 'sale_items', count(*) from public.sale_items
  union all select 'fiados', count(*) from public.fiados
  union all select 'subscriptions', count(*) from public.subscriptions
  union all select 'payments', count(*) from public.payments
  union all select 'academy_courses', count(*) from public.academy_courses
  union all select 'academy_enrollments', count(*) from public.academy_enrollments
  union all select 'academy_reviews', count(*) from public.academy_reviews
  union all select 'academy_certificates', count(*) from public.academy_certificates
  union all select 'pending_signups', count(*) from public.pending_signups
  union all select 'vip_supplier_purchases', count(*) from public.vip_supplier_purchases
  union all select 'marketplace_listings', count(*) from public.marketplace_listings
  union all select 'notifications', count(*) from public.notifications
  union all select 'coupon_admins', count(*) from public.coupon_admins
  union all select 'coupons', count(*) from public.coupons
  union all select 'coupon_redemptions', count(*) from public.coupon_redemptions
) x;
"@
  $countsBeforeText = (Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $countsSql)).Text
  $countsBefore = @{}
  foreach ($line in ($countsBeforeText -split "`r?`n")) {
    $m = [regex]::Match($line, "COUNT\|([a-z_]+)\|(\d+)")
    if ($m.Success) { $countsBefore[$m.Groups[1].Value] = [int64]$m.Groups[2].Value }
  }
  if ($countsBefore.Count -lt 20) { throw "Nao foi possivel capturar as contagens pre-deploy ($($countsBefore.Count)/20)." }
  Write-Host "Contagens pre-deploy capturadas ($($countsBefore.Count) tabelas)."

  Write-Step "FASE 1 - Backup do banco de producao"
  $dumpFull = Join-Path $logDir "halmex-pre-deploy-$stamp.sql"
  $dumpData = Join-Path $logDir "halmex-pre-deploy-$stamp-data.sql"
  Invoke-Supa -SupaArgs (@("db", "dump", "--remote=$ProjectRef", "--file", $dumpFull) + $dbAuth) | Out-Null
  if (-not (Test-Path $dumpFull) -or (Get-Item $dumpFull).Length -lt 1000) {
    throw "Dump completo vazio ou ausente. Abortando antes de qualquer migration."
  }
  $dumpFullText = Get-Content $dumpFull -TotalCount 400 | Out-String
  if ($dumpFullText -notmatch "CREATE TABLE|create table") {
    throw "Dump completo nao contem schema (CREATE TABLE). Formato inesperado; abortando."
  }
  Invoke-Supa -SupaArgs (@("db", "dump", "--remote=$ProjectRef", "--data-only", "--use-copy", "--file", $dumpData) + $dbAuth) | Out-Null
  if (-not (Test-Path $dumpData) -or (Get-Item $dumpData).Length -lt 1000) {
    throw "Dump de dados vazio ou ausente. Abortando."
  }
  $dumpDataText = Get-Content $dumpData -TotalCount 400 | Out-String
  if ($dumpDataText -notmatch "COPY|INSERT") {
    throw "Dump de dados nao contem COPY/INSERT. Formato inesperado; abortando."
  }
  $hashFull = (Get-FileHash $dumpFull -Algorithm SHA256).Hash
  $hashData = (Get-FileHash $dumpData -Algorithm SHA256).Hash
  Add-Content -Path (Join-Path $logDir "MANIFEST.txt") -Encoding UTF8 -Value @(
    "pre-deploy-db $stamp full=$dumpFull sha256=$hashFull",
    "pre-deploy-db $stamp data=$dumpData sha256=$hashData"
  )
  Write-Host "Backup DB completo: $dumpFull ($((Get-Item $dumpFull).Length) bytes, sha256 $hashFull)"
  Write-Host "Backup DB dados:   $dumpData ($((Get-Item $dumpData).Length) bytes, sha256 $hashData)"

  Write-Step "FASE 2 - Migrations"
  $dry = Invoke-Supa -SupaArgs (@("db", "push", "--remote=$ProjectRef", "--dry-run", "--skip-vault", "--yes") + $dbAuth)
  Write-Host $dry.Text
  $mentioned = [regex]::Matches($dry.Text, "\d{14}_[a-zA-Z0-9_]+\.sql") | ForEach-Object { $_.Value } | Sort-Object -Unique
  $unexpected = $mentioned | Where-Object { $newMigrations -notcontains $_ }
  if ($unexpected) {
    throw "Dry-run listou migrations inesperadas: $($unexpected -join ', '). Abortando."
  }
  if ($mentioned.Count -eq 0) {
    throw "Dry-run nao listou nenhuma migration pendente. Verifique 'migration list' antes de continuar."
  }
  Write-Host "Dry-run OK. Migrations pendentes: $($mentioned -join ', ')"

  Invoke-Supa -SupaArgs (@("db", "push", "--remote=$ProjectRef", "--skip-vault", "--yes") + $dbAuth) | Out-Null
  Write-Host "Migrations aplicadas."

  $postChecks = Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--file", "supabase/preflight/post_deploy_checks.sql", "--output-format", "text")
  $postFile = Join-Path $logDir "post-deploy-$stamp.txt"
  $postChecks.Text | Out-File $postFile -Encoding UTF8
  Write-Host "Pos-checks salvos em: $postFile"

  $postGateSql = @"
select 'GATE_POST=' || json_build_object(
  'create_sale_overloads', (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname='public' and p.proname='create_sale'),
  'counter_fn', (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname='public' and p.proname='counter_product_proposal'),
  'bad_threads', (select count(*) from public.product_proposals where thread_id is null or thread_id not in (select id from public.product_proposals)),
  'password_token_col', (select count(*) from information_schema.columns where table_schema='public' and table_name='pending_signups' and column_name='password_token'),
  'events_table', (select count(*) from information_schema.tables where table_schema='public' and table_name='product_proposal_events')
)::text;
"@
  $postGate = (Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $postGateSql)).Text
  $jsonMatch = [regex]::Match($postGate, "GATE_POST=(\{.*\})")
  if (-not $jsonMatch.Success) { throw "Nao foi possivel ler o gate pos-deploy." }
  $jsonRaw = $jsonMatch.Groups[1].Value -replace "\|\s*$", ""
  $jsonRaw = $jsonRaw -replace "(\d+)\s*\|\s*$", '$1'
  $gateJson = $jsonRaw | ConvertFrom-Json
  if ([int]$gateJson.create_sale_overloads -ne 1) { throw "create_sale deveria ter 1 sobrecarga (encontrado: $($gateJson.create_sale_overloads))." }
  if ([int]$gateJson.counter_fn -ne 1) { throw "Funcao counter_product_proposal ausente." }
  if ([int]$gateJson.bad_threads -ne 0) { throw "Propostas com thread_id invalido: $($gateJson.bad_threads)." }
  if ([int]$gateJson.password_token_col -ne 1) { throw "Coluna pending_signups.password_token ausente." }
  if ([int]$gateJson.events_table -ne 1) { throw "Tabela product_proposal_events ausente." }
  Write-Host "Gate pos-deploy OK."

  $marketNegSql = @"
select 'GATE_MARKET_NEG=' || case when pg_get_function_result('public.marketplace_feed(integer,integer)'::regprocedure) like '%negotiation_mode%' then '1' else '0' end;
"@
  $marketNeg = Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $marketNegSql)
  if ((Get-GateValue -Text $marketNeg.Text -Key "GATE_MARKET_NEG") -ne "1") {
    throw "marketplace_feed sem campos de negociacao apos as migrations."
  }
  $directWritesSql = @"
select 'GATE_DIRECT_WRITES=' || count(*)::text
from pg_policies
where schemaname = 'public'
  and tablename in ('sales','sale_items','financial_transactions','inventory_movements')
  and policyname like '%_write';
"@
  $directWrites = Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $directWritesSql)
  if ((Get-GateValue -Text $directWrites.Text -Key "GATE_DIRECT_WRITES") -ne "0") {
    throw "Policies de escrita direta ainda ativas em vendas/financeiro."
  }
  $storageSql = @"
select 'GATE_PROPOSAL_STORAGE=' || case when exists(
  select 1 from pg_policies
  where schemaname = 'storage' and tablename = 'objects' and policyname = 'product_images_write'
    and coalesce(with_check, '') || coalesce(qual, '') like '%proposals%'
) then '1' else '0' end;
"@
  $storageGate = Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $storageSql)
  if ((Get-GateValue -Text $storageGate.Text -Key "GATE_PROPOSAL_STORAGE") -ne "1") {
    throw "Policy de storage para propostas ausente."
  }
  $notifSql = @"
select 'GATE_NOTIF=' || (
  (select count(*) from pg_policies where schemaname='public' and tablename='notifications' and policyname='notifications_update')::text
  || ':' ||
  (select count(*) from pg_policies where schemaname='public' and tablename='notifications' and policyname='notifications_write')::text
  || ':' ||
  (select count(*) from pg_policies where schemaname='public' and tablename='marketplace_listings' and policyname='marketplace_listings_write')::text
);
"@
  $notifGate = Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $notifSql)
  if ((Get-GateValue -Text $notifGate.Text -Key "GATE_NOTIF") -ne "1:0:0") {
    throw "Policies de notificacoes/marketplace fora do esperado (update-only / sem escrita direta)."
  }
  Write-Host "Gate pos-deploy de integracao (negociacao/RLS/storage): OK"

  $countsAfterText = (Invoke-Supa -SupaArgs @("db", "query", "--remote=$ProjectRef", "--read-only", "--output-format", "text", $countsSql)).Text
  foreach ($line in ($countsAfterText -split "`r?`n")) {
    $m = [regex]::Match($line, "COUNT\|([a-z_]+)\|(\d+)")
    if ($m.Success) {
      $table = $m.Groups[1].Value
      $after = [int64]$m.Groups[2].Value
      if ($countsBefore.ContainsKey($table) -and $after -lt $countsBefore[$table]) {
        throw "Contagem regrediu na tabela $table ($($countsBefore[$table]) -> $after). Investigar imediatamente."
      }
    }
  }
  Write-Host "Contagens pos-deploy conferidas (nenhuma reducao)."

  Write-Step "FASE 3 - Secrets e Edge Functions"
  $secretNames = ""
  $secretsList = Invoke-Supa -SupaArgs @("secrets", "list", "--remote=$ProjectRef")
  $secretNames = $secretsList.Text
  $hasAcademySecret = $secretNames -match "\bACADEMY_WEBHOOK_SECRET\b"
  $hasKinescopeUser = $secretNames -match "\bKINESCOPE_WEBHOOK_USER\b"
  $hasKinescopePass = $secretNames -match "\bKINESCOPE_WEBHOOK_PASSWORD\b"
  $hasKinescopeAuth = $secretNames -match "\bKINESCOPE_AUTH_SECRET\b"
  $videoWebhookConfigured = $hasAcademySecret -or ($hasKinescopeUser -and $hasKinescopePass)
  Write-Host "Secrets (apenas presenca): ACADEMY_WEBHOOK_SECRET=$hasAcademySecret KINESCOPE_WEBHOOK_USER=$hasKinescopeUser KINESCOPE_WEBHOOK_PASSWORD=$hasKinescopePass KINESCOPE_AUTH_SECRET=$hasKinescopeAuth"

  $graceUntil = (Get-Date).ToUniversalTime().AddDays(7).ToString("yyyy-MM-ddTHH:mm:ssZ")
  Invoke-Supa -SupaArgs @("secrets", "set", "SIGNUP_PASSWORD_TOKEN_ENFORCE_AFTER=$graceUntil", "--remote=$ProjectRef", "--yes") | Out-Null
  Write-Host "SIGNUP_PASSWORD_TOKEN_ENFORCE_AFTER definido para: $graceUntil (deploy + 7 dias)"

  $functions = @(
    @{ Name = "admin-api"; NoJwt = $false },
    @{ Name = "signup-checkout"; NoJwt = $true },
    @{ Name = "radar-run"; NoJwt = $true },
    @{ Name = "telegram-notify"; NoJwt = $true },
    @{ Name = "academy-api"; NoJwt = $true },
    @{ Name = "academy-video-auth"; NoJwt = $true }
  )
  if ($videoWebhookConfigured) {
    $functions += @{ Name = "academy-video-webhook"; NoJwt = $true }
  } else {
    Write-Host "ATENCAO: academy-video-webhook RETIDA (sem ACADEMY_WEBHOOK_SECRET nem KINESCOPE_WEBHOOK_USER/PASSWORD). Configure e deploye depois."
  }
  foreach ($fn in $functions) {
    $fnArgs = @("functions", "deploy", $fn.Name, "--remote=$ProjectRef", "--use-api", "--yes")
    if ($fn.NoJwt) { $fnArgs += "--no-verify-jwt" }
    Invoke-Supa -SupaArgs $fnArgs | Out-Null
    Write-Host "Deploy OK: $($fn.Name)"
  }
  Start-Sleep -Seconds 5

  $functionsList = Invoke-Supa -SupaArgs @("functions", "list", "--remote=$ProjectRef")
  $hasCouponSignup = $functionsList.Text -match "\bcoupon-signup\b"
  if (-not $hasCouponSignup) {
    Write-Host "coupon-signup ausente no projeto; publicando funcao do modulo de cupons..."
    Invoke-Supa -SupaArgs @("functions", "deploy", "coupon-signup", "--remote=$ProjectRef", "--use-api", "--yes") | Out-Null
    Write-Host "Deploy OK: coupon-signup"
  } else {
    Write-Host "Funcao coupon-signup ja publicada: OK"
  }

  Write-Host ""
  Write-Host "Smoke das Edge Functions:"
  $base = "https://$ProjectRef.supabase.co/functions/v1"
  function Invoke-Smoke([string]$label, [string]$url, [string]$body, [string]$expected) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $out = & curl.exe -s -o NUL -w "%{http_code}" -X POST $url -H "Content-Type: application/json" -d $body 2>&1
    $ErrorActionPreference = $prev
    $code = ($out | Out-String).Trim()
    Write-Host "  $label -> HTTP $code (esperado $expected)"
    if ($code -ne $expected) { throw "Smoke falhou em $label (HTTP $code, esperado $expected)." }
  }
  Invoke-Smoke "signup-checkout verify inexistente" "$base/signup-checkout" '{"action":"verify","order_nsu":"halmex-nao-existe"}' "404"
  Invoke-Smoke "admin-api sem token" "$base/admin-api" '{"action":"overview"}' "401"
  Invoke-Smoke "radar-run sources sem auth" "$base/radar-run" '{"action":"sources"}' "401"
  Invoke-Smoke "telegram-notify sem secret" "$base/telegram-notify" '{}' "401"
  Invoke-Smoke "academy-api certificate.verify" "$base/academy-api" '{"action":"certificate.verify","payload":{"code":"INVALIDO"}}' "200"
  Invoke-Smoke "coupon-signup sem token" "$base/coupon-signup" '{"action":"cleanup"}' "401"
  if ($videoWebhookConfigured) {
    Invoke-Smoke "academy-video-webhook sem secret" "$base/academy-video-webhook" '{}' "401"
  }

  Write-Step "FASE 4 - Build do app"
  if ($SkipBuild) {
    Write-Host "Build pulado por -SkipBuild."
  } else {
    Write-Host "Rodando scripts/build_web.ps1 ..."
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root "scripts\build_web.ps1")
    if ($LASTEXITCODE -ne 0) { throw "Build web falhou (exit $LASTEXITCODE)." }
    Write-Host "Build web OK: build/web pronto para publicar."
    Write-Host "Para publicar na Vercel (integracao Git): rode scripts\sync_web_root.ps1, commite e faca push para halmex main APOS validar banco/functions."
    Write-Host "Rodando scripts/build_apk.ps1 ..."
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root "scripts\build_apk.ps1")
    if ($LASTEXITCODE -ne 0) { Write-Host "AVISO: build APK falhou (exit $LASTEXITCODE). O banco e as functions ja estao publicados; resolva o build Android e gere o APK." }
    else { Write-Host "Build APK OK." }
  }

  if (-not $SkipBuild) {
    Write-Step "FASE 5 - Publicar web novo na Vercel (auto-deploy Git)"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root "scripts\sync_web_root.ps1")
    if ($LASTEXITCODE -ne 0) { throw "Falha ao sincronizar build web na raiz." }
    $rootBundle = Join-Path $root "main.dart.js"
    if (-not (Get-Content $rootBundle -Raw).Contains('counter_product_proposal')) {
      throw "Build web na raiz nao contem counter_product_proposal. Abortando publicacao do web."
    }
    git add -A -- . ':!docs/auditoria'
    $pendingChanges = git status --porcelain
    if ($pendingChanges) {
      git commit -m "release: web de producao com negociacao, cupons e hardening"
      if ($LASTEXITCODE -ne 0) { throw "Falha no commit do build web." }
      git push halmex HEAD:main
      if ($LASTEXITCODE -ne 0) { throw "Falha no push do build web." }
      Write-Host "Push feito; aguardando deploy automatico da Vercel..."
      $published = $false
      for ($attempt = 0; $attempt -lt 30; $attempt++) {
        Start-Sleep -Seconds 8
        $liveCode = & curl.exe -s -o NUL -w "%{http_code}" --max-time 15 "https://halmex.app.br/"
        if ($liveCode -eq "200") {
          $liveBundlePath = Join-Path $env:TEMP "halmex-live-check.js"
          & curl.exe -s --max-time 60 "https://halmex.app.br/main.dart.js" -o $liveBundlePath
          if ((Test-Path $liveBundlePath) -and (Get-Content $liveBundlePath -Raw).Contains('counter_product_proposal')) {
            $published = $true
            break
          }
        }
        Write-Host "  aguardando deploy... tentativa $($attempt + 1)/30 (HTTP $liveCode)"
      }
      if (-not $published) {
        throw "Deploy da Vercel nao confirmou o bundle novo em https://halmex.app.br. Verifique GitHub/Vercel antes de seguir."
      }
      Write-Host "Web publicado e confirmado em https://halmex.app.br (bundle com negociacao)."
    } else {
      Write-Host "Sem mudancas nos arquivos estaticos; Vercel mantem o deploy atual."
    }
  }

  Write-Step "CONCLUIDO"
  Write-Host "Log completo: $logFile"
  Write-Host "Backups do banco: $dumpFull e $dumpData"
  Write-Host "APK: build/app/outputs/flutter-apk/app-release.apk (distribuir manualmente)"
} catch {
  Write-Host ""
  Write-Host "*** DEPLOY INTERROMPIDO ***"
  Write-Host $_.Exception.Message
  Write-Host "Log: $logFile"
  throw
} finally {
  Stop-Transcript | Out-Null
}
