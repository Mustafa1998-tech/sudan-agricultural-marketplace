# Concurrency test: two buyers race for the LAST unit of a product.
# Exactly one checkout must succeed; the other must fail with INVENTORY_INSUFFICIENT.
# ASCII-only on purpose (Windows PowerShell 5.1 JSON encoding).
# Usage: powershell -ExecutionPolicy Bypass -File scripts\concurrency.ps1
$ErrorActionPreference = 'Stop'
$base = 'http://localhost:8081/api/v1'

function Invoke-Api {
    param($Method, $Path, $Body, $Token)
    $headers = @{}
    if ($Token) { $headers['Authorization'] = "Bearer $Token" }
    $params = @{ Method = $Method; Uri = "$base$Path"; Headers = $headers }
    if ($null -ne $Body) {
        $params['ContentType'] = 'application/json; charset=utf-8'
        $params['Body'] = ($Body | ConvertTo-Json -Depth 10)
    }
    Invoke-RestMethod @params
}

function Assert($condition, $message) {
    if (-not $condition) { throw "ASSERTION FAILED: $message" }
    Write-Host "    OK: $message" -ForegroundColor Green
}

Write-Host "`n[1] Find a product with exactly one unit available" -ForegroundColor Cyan
$products = Invoke-Api GET '/public/products?size=50'
$target = $products.data.content | Where-Object { $_.availableQty -eq 1 } | Select-Object -First 1
Assert ($null -ne $target) "last-unit product found: $($target.name)"

Write-Host "`n[2] Login both buyers and fill their carts" -ForegroundColor Cyan
$buyer1 = Invoke-Api POST '/auth/login' @{ email = 'buyer@sudanmarket.local'; password = 'Buyer123!' }
$buyer2 = Invoke-Api POST '/auth/login' @{ email = 'buyer2@sudanmarket.local'; password = 'Buyer123!' }
$t1 = $buyer1.data.accessToken
$t2 = $buyer2.data.accessToken
foreach ($token in @($t1, $t2)) {
    $current = Invoke-Api GET '/cart' $null $token
    foreach ($cartItem in @($current.data.items)) {
        Invoke-Api DELETE "/cart/items/$($cartItem.id)" $null $token | Out-Null
    }
}
Invoke-Api POST '/cart/items' @{ productId = $target.id; quantity = 1 } $t1 | Out-Null
Invoke-Api POST '/cart/items' @{ productId = $target.id; quantity = 1 } $t2 | Out-Null
Write-Host "    carts prepared" -ForegroundColor Green

Write-Host "`n[3] Fire both checkouts concurrently" -ForegroundColor Cyan
$scriptBlock = {
    param($base, $token, $buyerName)
    $headers = @{ Authorization = "Bearer $token"; 'Idempotency-Key' = [guid]::NewGuid().ToString() }
    $body = @{ buyerName = $buyerName; buyerPhone = '+249900000000'; deliveryCity = 'Dongola'; deliveryAddress = 'Test Street 1'; paymentMethod = 'BANK_TRANSFER' } | ConvertTo-Json
    try {
        $result = Invoke-RestMethod -Method Post -Uri "$base/orders/checkout" -Headers $headers -ContentType 'application/json; charset=utf-8' -Body $body
        return @{ ok = $true; id = $result.data.id }
    } catch {
        $status = $null
        $code = $null
        if ($_.Exception.Response) { $status = [int]$_.Exception.Response.StatusCode }
        try {
            $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
            $payload = $reader.ReadToEnd() | ConvertFrom-Json
            $code = $payload.error.code
        } catch { }
        return @{ ok = $false; status = $status; code = $code }
    }
}
$job1 = Start-Job -ScriptBlock $scriptBlock -ArgumentList $base, $t1, 'Buyer One'
$job2 = Start-Job -ScriptBlock $scriptBlock -ArgumentList $base, $t2, 'Buyer Two'
Wait-Job $job1, $job2 | Out-Null
$r1 = Receive-Job $job1
$r2 = Receive-Job $job2
Remove-Job $job1, $job2
$r1 | Format-List | Out-String | Write-Host
$r2 | Format-List | Out-String | Write-Host

$results = @($r1) + @($r2)
$successes = @($results | Where-Object { $_.ok })
$failures = @($results | Where-Object { -not $_.ok })
Assert ($successes.Count -eq 1) "exactly one checkout succeeded"
Assert ($failures.Count -eq 1) "exactly one checkout failed"
Assert ($failures[0].status -eq 409) "loser received HTTP 409"
Assert ($failures[0].code -eq 'INVENTORY_INSUFFICIENT') "loser error code is INVENTORY_INSUFFICIENT"

Write-Host "`n[4] Stock is not oversold" -ForegroundColor Cyan
$after = Invoke-Api GET "/public/products/$($target.id)"
Assert ($after.data.availableQty -eq 0) "available quantity is now 0 (was 1)"
Assert ($after.data.reservedQty -eq 1) "reserved quantity is 1"

Write-Host "`n[5] Cleanup: cancel the winning order" -ForegroundColor Cyan
$winnerToken = if ($r1.ok) { $t1 } else { $t2 }
Invoke-Api POST "/orders/$($successes[0].id)/cancel" $null $winnerToken | Out-Null
$afterCancel = Invoke-Api GET "/public/products/$($target.id)"
Assert ($afterCancel.data.availableQty -eq 1) "cancellation released the reservation (available back to 1)"

Write-Host "`nCONCURRENCY TEST PASSED" -ForegroundColor Green
