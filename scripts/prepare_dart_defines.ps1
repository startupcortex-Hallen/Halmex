$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$envPath = Join-Path $root ".env"
if (-not (Test-Path $envPath)) {
  throw "Arquivo .env nao encontrado. Copie .env.example e preencha as chaves publicas."
}

$values = @{}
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

# Only public client values go to the IDE/runtime. Never add server secrets.
$keys = @(
  "SUPABASE_URL", "SUPABASE_ANON_KEY", "APP_ENV", "BRAND_NAME", "BRAND_PRIMARY_COLOR",
  "SUPPORT_WHATSAPP", "SUPPORT_TELEGRAM", "SUPPORT_EMAIL", "GROUP_WHATSAPP",
  "REFERRAL_WHATSAPP", "PUBLIC_APP_URL", "AUTH_REDIRECT_URL"
)

$defines = @{}
foreach ($key in $keys) {
  if ($values.ContainsKey($key) -and $values[$key] -ne "") {
    $defines[$key] = $values[$key]
  }
}

$outputDir = Join-Path $root ".dart_tool"
New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
$outputPath = Join-Path $outputDir "dart_defines.json"
$defines | ConvertTo-Json | Set-Content -LiteralPath $outputPath -Encoding UTF8
Write-Output "Dart defines publicos gerados em $outputPath"
