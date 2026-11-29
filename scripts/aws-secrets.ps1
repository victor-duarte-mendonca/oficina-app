# Grava as credenciais do AWS Academy (lidas de ~/.aws/credentials) nos 6 repositorios,
# ambientes homologacao e producao. Nao imprime valores. Somente ASCII (PowerShell 5.1).
$ErrorActionPreference = "Continue"
$org  = "victor-duarte-mendonca"
$repos = "oficina-app","oficina-auth-lambda","oficina-infra-k8s","oficina-infra-database","oficina-execution-service","oficina-billing-service"
$envs  = "homologacao","producao"
$gh = "C:\Program Files\GitHub CLI\gh.exe"

# As credenciais ficam em ~/.aws/config (ou credentials, se existir). Le os dois; o config vence.
$files = @((Join-Path $HOME ".aws\credentials"), (Join-Path $HOME ".aws\config")) | Where-Object { Test-Path $_ }
if (-not $files) { throw "Nao achei ~/.aws/config nem ~/.aws/credentials - cole o bloco do AWS Details." }
$path = $files -join " / "

$map = @{}
foreach ($f in $files) {
  foreach ($line in Get-Content $f) {
    if ($line -match '^\s*(aws_access_key_id|aws_secret_access_key|aws_session_token)\s*=\s*(\S+)\s*$') { $map[$Matches[1]] = $Matches[2] }
  }
}
foreach ($k in "aws_access_key_id","aws_secret_access_key","aws_session_token") {
  if (-not $map[$k]) { throw "Falta $k em $path" }
}
if ($map["aws_access_key_id"] -notmatch '^ASIA') { throw "AWS_ACCESS_KEY_ID nao parece credencial de sessao (ASIA...)" }

$pairs = @{ AWS_ACCESS_KEY_ID = $map["aws_access_key_id"]; AWS_SECRET_ACCESS_KEY = $map["aws_secret_access_key"]; AWS_SESSION_TOKEN = $map["aws_session_token"] }

# Secrets de ORGANIZACAO: os jobs sem "environment:" (ex.: job image/stack dos deploys) leem estes, nao os dos ambientes.
foreach ($name in $pairs.Keys) {
  & $gh secret set $name --org $org --visibility selected --repos ($repos -join ",") --body $pairs[$name] | Out-Null
  if ($LASTEXITCODE -ne 0) { Write-Host "FALHOU (org): $name - se for permissao, rode: gh auth refresh -s admin:org" -ForegroundColor Red }
}
Write-Host "ok  organizacao  ($($repos.Count) repos)"
foreach ($repo in $repos) {
  foreach ($e in $envs) {
    foreach ($name in $pairs.Keys) {
      & $gh secret set $name --repo "$org/$repo" --env $e --body $pairs[$name] | Out-Null
      if ($LASTEXITCODE -ne 0) { Write-Host "FALHOU: $repo/$e/$name" -ForegroundColor Red }
    }
    Write-Host "ok  $repo  $e"
  }
}
Write-Host "Pronto: 6 repos x 2 ambientes x 3 secrets."
