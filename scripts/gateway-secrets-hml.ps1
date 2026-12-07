# Uso: ... -File gateway-secrets-hml.ps1 [-Ambiente producao]
# Grava os secrets que ligam o gateway aos servicos em hml (environment "homologacao"):
#  - APP_GATEWAY_KEY: valor aleatorio, o MESMO em auth-lambda, oficina-app, billing e execution (header X-Gateway-Key)
#  - JWT_PRIVATE_KEY_PEM no auth-lambda: a mesma chave privada do app (keys\privateKey.pem)
# Nenhum valor e impresso. Somente ASCII (PowerShell 5.1).
param([ValidateSet("homologacao","producao")][string]$Ambiente = "homologacao")
$ErrorActionPreference = "Continue"
$org = "victor-duarte-mendonca"
$gh  = "C:\Program Files\GitHub CLI\gh.exe"

function Set-Sec($repo, $name, $value) {
  & $gh secret set $name --repo "$org/$repo" --env $Ambiente --body $value | Out-Null
  if ($LASTEXITCODE -ne 0) { Write-Host "FALHOU: $repo/$name" -ForegroundColor Red } else { Write-Host "ok  $repo  $name" }
}

$pem = Join-Path $PSScriptRoot "..\keys\privateKey.pem"
if (-not (Test-Path $pem)) { throw "Nao achei keys\privateKey.pem" }

$bytes = New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$key = [Convert]::ToBase64String($bytes).Replace("+","A").Replace("/","B").Replace("=","C")

foreach ($r in "oficina-auth-lambda","oficina-app","oficina-billing-service","oficina-execution-service") { Set-Sec $r "APP_GATEWAY_KEY" $key }
Set-Sec "oficina-auth-lambda" "JWT_PRIVATE_KEY_PEM" ((Get-Content $pem -Raw).Replace("`r`n", "`n").TrimEnd())
Write-Host "Pronto."
