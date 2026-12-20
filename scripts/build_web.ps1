param(
  [string]$BaseHref = "/"
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$envPath = Join-Path $root ".env"
$values = @{}

if (Test-Path $envPath) {
  foreach ($line in Get-Content $envPath) {
    $trimmed = $line.Trim()
    if ($trimmed -eq "" -or $trimmed.StartsWith("#")) { continue }
    $index = $trimmed.IndexOf("=")
    if ($index -lt 1) { continue }
    $key = $trimmed.Substring(0, $index).Trim()
    $value = $trimmed.Substring($index + 1).Trim()
    if (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'"))) {
      $value = $value.Substring(1, $value.Length - 2)
    }
    $values[$key] = $value
  }
}

if (-not $values.ContainsKey("SUPABASE_ANON_KEY") -or $values["SUPABASE_ANON_KEY"] -eq "") {
  throw "SUPABASE_ANON_KEY vazio no .env. O build web de release nao pode ser gerado em modo demonstracao."
}

$keys = @(
  "SUPABASE_URL", "SUPABASE_ANON_KEY", "APP_ENV", "BRAND_NAME", "BRAND_PRIMARY_COLOR",
  "SUPPORT_WHATSAPP", "SUPPORT_TELEGRAM", "SUPPORT_EMAIL", "GROUP_WHATSAPP", "REFERRAL_WHATSAPP",
  "PUBLIC_APP_URL", "AUTH_REDIRECT_URL", "COURSE_COMMUNITY_URL",
  "SUPPLIERS_PRODUCT_URL"
)

$args = @()
foreach ($key in $keys) {
  if ($values.ContainsKey($key) -and $values[$key] -ne "") {
    $args += "--dart-define=$key=$($values[$key])"
  }
}

Set-Location $root
flutter build web --release --base-href $BaseHref @args
