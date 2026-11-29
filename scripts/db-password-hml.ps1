# Define UMA senha de banco para hml e grava como DB_PASSWORD, no environment "homologacao", em:
# oficina-infra-database (senha do RDS), oficina-billing-service e oficina-app.
# Nenhum valor e impresso. Somente ASCII (PowerShell 5.1).
$ErrorActionPreference = "Continue"
$org = "victor-duarte-mendonca"
$gh  = "C:\Program Files\GitHub CLI\gh.exe"
$repos = "oficina-infra-database","oficina-billing-service","oficina-app"

function Read-Secret($label) {
  $s = Read-Host $label -AsSecureString
  $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
  try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b) }
}

$p1 = Read-Secret "Nova DB_PASSWORD (16+ caracteres, sem / @ aspas duplas ou espaco)"
$p2 = Read-Secret "Repita a senha"
if ($p1 -ne $p2) { throw "As duas digitacoes nao conferem" }
if ($p1.Length -lt 16) { throw "Precisa de 16+ caracteres (o Terraform recusa menos)" }
if ($p1 -notmatch '^[^/@" ]+$') { throw "Nao pode conter barra, arroba, aspas duplas nem espaco" }

foreach ($r in $repos) {
  & $gh secret set DB_PASSWORD --repo "$org/$r" --env homologacao --body $p1 | Out-Null
  if ($LASTEXITCODE -ne 0) { Write-Host "FALHOU: $r" -ForegroundColor Red } else { Write-Host "ok  $r  DB_PASSWORD" }
}
Write-Host "Pronto. Proximo passo: rodar o workflow Terraform do oficina-infra-database (homolog, hml) para aplicar a senha no RDS."
