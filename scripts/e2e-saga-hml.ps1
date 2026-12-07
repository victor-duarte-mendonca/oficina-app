<#
  E2E da Saga em hml, pelo API Gateway, com a Stripe real (Fase 4).
  Fluxo: login admin -> cliente/veiculo/servico -> OS -> diagnostico -> envio para aprovacao (Saga inicia)
  -> orcamento no Billing -> aprovacao -> Pix (PaymentIntent) -> "Simulate scan" (acao manual)
  -> webhook pelo gateway -> Execution (start/finish) -> Saga COMPLETED -> historico da OS.
  Precisa: sessao do Academy ativa (~/.aws), hml no ar, APP_SAGA_ENABLED=true.
  A senha do admin e pedida em prompt oculto; nada de segredo e impresso.
  Uso: powershell -ExecutionPolicy Bypass -File oficina-app\scripts\e2e-saga-hml.ps1 [-AdminUser admin]
#>
param([string]$AdminUser = "admin", [int]$TimeoutSec = 180, [ValidateSet("hml","prod")][string]$Ambiente = "hml")

$ErrorActionPreference = "Continue"
$env:AWS_DEFAULT_REGION = "us-east-1"
$Results = New-Object System.Collections.ArrayList

function Step([string]$Name, [bool]$Ok, [string]$Detail = "") {
    $r = if ($Ok) { "OK" } else { "FALHOU" }
    [void]$Results.Add([pscustomobject]@{ Passo = $Name; Resultado = $r; Detalhe = $Detail })
    $color = if ($Ok) { "Green" } else { "Red" }
    Write-Host ("[{0}] {1} {2}" -f $r, $Name, $Detail) -ForegroundColor $color
    if (-not $Ok) { throw "Passo falhou: $Name" }
}

function Call([string]$Method, [string]$Path, $Body = $null, [string]$Token = $null) {
    $h = @{}
    if ($Token) { $h["Authorization"] = "Bearer $Token" }
    $args2 = @{ Method = $Method; Uri = "$script:Api$Path"; Headers = $h; ErrorAction = "Stop"; UseBasicParsing = $true }
    if ($null -ne $Body) { $args2["ContentType"] = "application/json"; $args2["Body"] = ($Body | ConvertTo-Json -Depth 8 -Compress) }
    try { return Invoke-RestMethod @args2 }
    catch {
        $code = ""
        if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
        throw "$Method $Path -> HTTP $code"
    }
}

function Wait-Until([scriptblock]$Cond, [int]$Sec, [int]$Every = 3) {
    $end = (Get-Date).AddSeconds($Sec)
    while ((Get-Date) -lt $end) {
        $v = $null
        try { $v = & $Cond } catch { $v = $null }
        if ($v) { return $v }
        Start-Sleep -Seconds $Every
    }
    return $null
}

function New-Cpf {
    $d = 1..9 | ForEach-Object { Get-Random -Minimum 0 -Maximum 10 }
    foreach ($n in 10, 11) {
        $sum = 0
        for ($i = 0; $i -lt $n - 1; $i++) { $sum += $d[$i] * ($n - $i) }
        $r = ($sum * 10) % 11
        if ($r -eq 10) { $r = 0 }
        $d += $r
    }
    return ($d -join "")
}

try {
    $script:Api = ((aws ssm get-parameter --name "/oficina/$Ambiente/api_gateway_url" --query Parameter.Value --output text) | Out-String).Trim().TrimEnd("/")
    Step "URL do gateway lida do SSM" ($script:Api -like "https://*") $script:Api

    $sec = Read-Host "Senha do admin de $Ambiente (oculta)" -AsSecureString
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
    $login = Call "POST" "/auth/login" @{ username = $AdminUser; password = $plain }
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr); $plain = $null
    $tk = $login.token
    Step "Login do admin pelo gateway" ([bool]$tk)

    # --- cadastros e OS ---
    $cpf = New-Cpf
    $plate = "EZE" + (Get-Random -Minimum 1000 -Maximum 9999)
    $client = Call "POST" "/admin/clients" @{ name = "E2E Saga"; cpfCnpj = $cpf; clientType = "PF"; email = "e2e.saga@example.com"; phone = "11999998888" } $tk
    Step "Cliente criado" ($null -ne $client.id) "id $($client.id)"
    $vehicle = Call "POST" "/admin/vehicles" @{ licensePlate = $plate; brand = "Volkswagen"; model = "Golf"; productionYear = 2021; clientId = $client.id } $tk
    Step "Veiculo criado" ($null -ne $vehicle.id)
    $service = Call "POST" "/admin/services" @{ name = "E2E troca de oleo $plate"; description = "e2e"; basePrice = 180.00; estimatedDurationMinutes = 60 } $tk
    Step "Servico criado" ($null -ne $service.id)
    $wo = Call "POST" "/admin/work-orders" @{ clientCpfCnpj = $cpf; vehicleId = $vehicle.id; notes = "E2E da Saga"; services = @(@{ serviceItemId = $service.id; notes = "e2e" }); parts = @() } $tk
    $woId = $wo.id; $orderNumber = $wo.orderNumber
    Step "OS aberta" ([bool]$orderNumber) "$orderNumber (id $woId)"

    $null = Call "PATCH" "/admin/work-orders/$woId/start-diagnosis" $null $tk
    Step "Diagnostico iniciado" $true
    $null = Call "PATCH" "/admin/work-orders/$woId/send-for-approval" $null $tk
    Step "OS enviada para aprovacao (Saga inicia)" $true

    # --- Saga: orcamento no Billing ---
    $saga = Wait-Until { $s = Call "GET" "/admin/work-orders/$woId/saga" $null $tk; if ($s.state -eq "AWAITING_APPROVAL") { $s } } $TimeoutSec
    Step "Saga em AWAITING_APPROVAL (Billing gerou o orcamento)" ([bool]$saga) $(if ($saga) { "sagaId $($saga.id)" } else { "ultimo estado: " + (Call "GET" "/admin/work-orders/$woId/saga" $null $tk).state })
    $sagaId = $saga.id
    $b = Call "GET" "/admin/budgets/$orderNumber" $null $tk
    Step "Orcamento consultado no Billing pelo gateway" ($null -ne $b.budget) "status $($b.budget.status) total $($b.budget.total)"

    # --- aprovacao e Pix ---
    $null = Call "POST" "/admin/budgets/$orderNumber/approve" $null $tk
    Step "Orcamento aprovado (admin)" $true
    $pay = Wait-Until { $d = Call "GET" "/admin/budgets/$orderNumber" $null $tk; $p = $d.payments | Where-Object { $_.ticketUrl } | Select-Object -First 1; if ($p) { $p } } $TimeoutSec
    Step "Pix criado na Stripe (PaymentIntent)" ([bool]$pay) $(if ($pay) { "paymentId $($pay.paymentId) status $($pay.status)" } else { "" })

    Write-Host "`n>>> ACAO MANUAL: abra a URL, clique em 'Simulate scan' e AUTORIZE o pagamento:" -ForegroundColor Yellow
    Write-Host "    $($pay.ticketUrl)`n" -ForegroundColor Yellow
    Start-Process $pay.ticketUrl
    $null = Read-Host "Depois de autorizar, tecle Enter"

    $paid = Wait-Until { $d = Call "GET" "/admin/budgets/$orderNumber" $null $tk; ($d.payments | Where-Object { $_.status -eq "APPROVED" }) } 120
    Step "Webhook da Stripe pelo gateway -> pagamento APPROVED" ([bool]$paid)

    # --- Execution ---
    $task = Wait-Until { Call "GET" "/admin/executions/$woId" $null $tk } 120
    Step "Execution recebeu a tarefa (fila SQS)" ([bool]$task) $(if ($task) { "$(@($task.tasks).Count) tarefa(s)" })
    $null = Call "POST" "/admin/executions/$woId/start" @{} $tk
    Step "Execucao iniciada" $true
    $null = Call "POST" "/admin/executions/$woId/finish" @{ summary = "e2e: servico concluido" } $tk
    Step "Execucao finalizada" $true

    $done = Wait-Until { $s = Call "GET" "/admin/work-orders/$woId/saga" $null $tk; if ($s.state -eq "COMPLETED") { $s } } $TimeoutSec
    Step "Saga COMPLETED" ([bool]$done) $(if (-not $done) { "estado: " + (Call "GET" "/admin/work-orders/$woId/saga" $null $tk).state })

    $hist = Call "GET" "/admin/work-orders/$woId/history" $null $tk
    Step "Historico da OS com as transicoes" (@($hist).Count -ge 3) "$(@($hist).Count) transicoes"
    $st = Call "GET" "/public/work-orders/$orderNumber/status"
    Write-Host "Status publico: $($st | ConvertTo-Json -Compress)" -ForegroundColor Cyan
}
catch {
    Write-Host "`nERRO: $($_.Exception.Message)" -ForegroundColor Red
}
finally {
    Write-Host "`n=== Resumo ===" -ForegroundColor Cyan
    $Results | Format-Table -AutoSize -Wrap | Out-String | Write-Host
    if (($Results | Where-Object Resultado -eq "FALHOU").Count -gt 0) { exit 1 }
}
