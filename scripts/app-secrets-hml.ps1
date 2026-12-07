# Grava no environment "homologacao" do oficina-app os secrets que faltam para o deploy (hml).
# Nenhum valor e impresso. Somente ASCII (PowerShell 5.1). Segredos pedidos com entrada oculta.
$ErrorActionPreference = "Continue"
$org = "victor-duarte-mendonca"
$gh  = "C:\Program Files\GitHub CLI\gh.exe"
$env_ = "homologacao"

function Read-Secret($label) {
  $s = Read-Host $label -AsSecureString
  $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
  try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b) }
}
function Set-Sec($repo, $name, $value) {
  & $gh secret set $name --repo "$org/$repo" --env $env_ --body $value | Out-Null
  if ($LASTEXITCODE -ne 0) { Write-Host "FALHOU: $repo/$name" -ForegroundColor Red } else { Write-Host "ok  $repo  $name" }
}

$pem = Join-Path $PSScriptRoot "..\keys\privateKey.pem"
if (-not (Test-Path $pem)) { throw "Nao achei keys\privateKey.pem" }

# DB_PASSWORD nao e gravado aqui: use db-password-hml.ps1 (grava a mesma senha no RDS, Billing e app).
$admin = Read-Secret "APP_SEED_ADMIN_PASSWORD (oculto, 12+ caracteres)"
$mech  = Read-Secret "APP_SEED_MECHANIC_PASSWORD (oculto, 12+ caracteres)"

# Senha do papel oficina_auth_ro: gerada aqui e gravada igual na app e no auth-lambda.
$bytes = New-Object byte[] 24; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$ro = [Convert]::ToBase64String($bytes).Replace("+","A").Replace("/","B").Replace("=","C")

Set-Sec "oficina-app" "DB_USERNAME" "oficina_admin"
Set-Sec "oficina-app" "APP_SEED_ADMIN_PASSWORD" $admin
Set-Sec "oficina-app" "APP_SEED_MECHANIC_PASSWORD" $mech
Set-Sec "oficina-app" "LAMBDA_RO_PASSWORD" $ro
Set-Sec "oficina-auth-lambda" "LAMBDA_RO_PASSWORD" $ro
Set-Sec "oficina-app" "JWT_PRIVATE_KEY_PEM" ((Get-Content $pem -Raw).Replace("`r`n", "`n").TrimEnd())
Write-Host "Pronto."
