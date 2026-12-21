#requires -Version 5.1
<#
.SYNOPSIS
  Sincroniza build/web (Flutter Web de producao) para os caminhos estaticos na raiz
  do repositorio, que sao servidos automaticamente pela integracao Git da Vercel.

.DESCRIPTION
  A Vercel deste projeto esta conectada ao GitHub (main) e serve os arquivos estaticos
  da raiz do repositorio. Rode scripts\build_web.ps1 antes deste script, valide o build
  contra o banco/functions atualizados e so entao commite/publique.
#>
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$dist = Join-Path $root "build\web"
if (-not (Test-Path (Join-Path $dist "index.html"))) {
  throw "build\web\index.html nao encontrado. Rode scripts\build_web.ps1 primeiro."
}

Copy-Item -Path (Join-Path $dist '*') -Destination $root -Recurse -Force
foreach ($skip in @("CNAME", ".nojekyll")) {
  Remove-Item -Force (Join-Path $root $skip) -ErrorAction SilentlyContinue
}

Write-Host "Arquivos de build\web copiados para a raiz do repositorio."
Write-Host "Revise 'git status', faca commit e push para halmex main para a Vercel publicar."
