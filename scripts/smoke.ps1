# Smoke test: full marketplace golden path against a running backend on http://localhost:8081
# ASCII-only on purpose: Windows PowerShell 5.1 mis-decodes Arabic JSON responses.
# Usage: powershell -ExecutionPolicy Bypass -File scripts\smoke.ps1
$ErrorActionPreference = 'Stop'
$base = 'http://localhost:8081/api/v1'
$step = 0

function Step($name) {
    $script:step++
    Write-Host "`n[$script:step] $name" -ForegroundColor Cyan
}

function Invoke-Api {
    param($Method, $Path, $Body, $Token, $ExtraHeaders)
    $headers = @{}
    if ($Token) { $headers['Authorization'] = "Bearer $Token" }
    if ($ExtraHeaders) { $ExtraHeaders.GetEnumerator() | ForEach-Object { $headers[$_.Key] = $_.Value } }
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

Step 'Health check'
$health = Invoke-RestMethod 'http://localhost:8081/actuator/health'
Assert ($health.status -eq 'UP') "actuator health is UP"

Step 'Public catalog'
$products = Invoke-Api GET '/public/products?size=50'
Assert ($products.data.content.Count -gt 0) "public products returned ($($products.data.content.Count))"
$product = $products.data.content | Where-Object { $_.availableQty -gt 1 } | Select-Object -First 1
Assert ($null -ne $product) "product with stock found"
$lastUnitProduct = $products.data.content | Where-Object { $_.availableQty -eq 1 } | Select-Object -First 1
Assert ($null -ne $lastUnitProduct) "seed product with last unit found"

Step 'Buyer login'
$buyerAuth = Invoke-Api POST '/auth/login' @{ email = 'buyer@sudanmarket.local'; password = 'Buyer123!' }
$buyerToken = $buyerAuth.data.accessToken
Assert ($buyerAuth.data.user.role -eq 'BUYER') "buyer role"

Step 'Add to cart'
$cart = Invoke-Api POST '/cart/items' @{ productId = $product.id; quantity = 2 } $buyerToken
Assert ($cart.data.itemCount -ge 1) "cart has items"

Step 'Checkout (idempotent)'
$idem = [guid]::NewGuid().ToString()
$checkoutBody = @{ buyerName = 'Smoke Buyer'; buyerPhone = '+249900000000'; deliveryCity = 'Dongola'; deliveryAddress = 'Nile Street 12'; notes = 'smoke'; paymentMethod = 'BANK_TRANSFER' }
$order = Invoke-Api POST '/orders/checkout' $checkoutBody $buyerToken @{ 'Idempotency-Key' = $idem }
$orderId = $order.data.id
Assert ($order.data.sellerOrders.Count -eq 1) "one seller order created"
$duplicate = Invoke-Api POST '/orders/checkout' $checkoutBody $buyerToken @{ 'Idempotency-Key' = $idem }
Assert ($duplicate.data.id -eq $orderId) "same order returned for same Idempotency-Key"

Step 'Seller login + accept'
$sellerAuth = Invoke-Api POST '/auth/login' @{ email = 'seller@sudanmarket.local'; password = 'Seller123!' }
$sellerToken = $sellerAuth.data.accessToken
$sellerOrderId = $order.data.sellerOrders[0].id
$accepted = Invoke-Api POST "/seller/orders/$sellerOrderId/accept" $null $sellerToken
Assert ($accepted.data.status -eq 'AWAITING_PAYMENT' -or $accepted.data.status -eq 'ACCEPTED') "seller order accepted ($($accepted.data.status))"

Step 'Buyer uploads payment receipt'
$receiptPath = Join-Path $env:TEMP 'smoke-receipt.png'
[IO.File]::WriteAllBytes($receiptPath, [Convert]::FromBase64String('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='))
$reference = "SMOKE-$([guid]::NewGuid().ToString().Substring(0,8))"
$uploadRaw = curl.exe -s -X POST "$base/orders/$orderId/receipt" -H "Authorization: Bearer $buyerToken" -F "file=@$receiptPath;type=image/png" -F "reference=$reference" -F "method=BANK_TRANSFER" -F "notes=smoke test"
$upload = $uploadRaw | ConvertFrom-Json
Assert ($upload.success -eq $true) "receipt uploaded"
Assert ($upload.data.status -eq 'PENDING_VERIFICATION') "payment pending verification"
$paymentId = $upload.data.id

Step 'Finance verifies payment'
$financeAuth = Invoke-Api POST '/auth/login' @{ email = 'finance@sudanmarket.local'; password = 'Finance123!' }
$financeToken = $financeAuth.data.accessToken
$verified = Invoke-Api POST "/finance/payments/$paymentId/verify" $null $financeToken
Assert ($verified.data.status -eq 'VERIFIED') "payment verified"

$ledger = Invoke-Api GET '/finance/ledger/summary' $null $financeToken
Assert ($ledger.data.balanced -eq $true) "ledger balanced after verification"

Step 'Fulfillment'
$preparing = Invoke-Api POST "/seller/orders/$sellerOrderId/preparing" $null $sellerToken
Assert ($preparing.data.status -eq 'PREPARING') "preparing"
$ready = Invoke-Api POST "/seller/orders/$sellerOrderId/ready" $null $sellerToken
Assert ($ready.data.status -eq 'READY_FOR_DELIVERY') "ready for delivery"
$delivery = Invoke-Api POST "/seller/orders/$sellerOrderId/in-delivery" $null $sellerToken
Assert ($delivery.data.status -eq 'IN_DELIVERY') "in delivery"

Step 'Buyer confirms receipt'
$completed = Invoke-Api POST "/seller-orders/$sellerOrderId/confirm-receipt" $null $buyerToken
Assert ($completed.data.status -eq 'COMPLETED') "seller order completed"

Step 'Seller earnings + settlement'
$earnings = Invoke-Api GET '/seller/earnings' $null $sellerToken
Assert ($earnings.data.availableMinor -gt 0) "seller available balance > 0 ($($earnings.data.availableMinor))"
$requested = Invoke-Api POST '/seller/settlements' @{ notes = 'smoke settlement' } $sellerToken
$settlementId = $requested.data.id
Assert ($requested.data.status -eq 'REQUESTED') "settlement requested"

Step 'Finance completes settlement'
$approved = Invoke-Api POST "/finance/settlements/$settlementId/approve" $null $financeToken
Assert ($approved.data.status -eq 'APPROVED') "settlement approved"
$processing = Invoke-Api POST "/finance/settlements/$settlementId/process" $null $financeToken
Assert ($processing.data.status -eq 'PROCESSING') "settlement processing"
$done = Invoke-Api POST "/finance/settlements/$settlementId/complete" @{ transferReference = "BANK-$([guid]::NewGuid().ToString().Substring(0,8))"; transferMethod = 'BANK_TRANSFER' } $financeToken
Assert ($done.data.status -eq 'COMPLETED') "settlement completed"

$ledger2 = Invoke-Api GET '/finance/ledger/summary' $null $financeToken
Assert ($ledger2.data.balanced -eq $true) "ledger balanced after settlement"

Step 'Authorization: buyer2 cannot read buyer1 order'
$buyer2Auth = Invoke-Api POST '/auth/login' @{ email = 'buyer2@sudanmarket.local'; password = 'Buyer123!' }
$buyer2Token = $buyer2Auth.data.accessToken
try {
    Invoke-Api GET "/orders/$orderId" $null $buyer2Token | Out-Null
    throw 'ASSERTION FAILED: buyer2 read buyer1 order'
} catch {
    $status = $null
    if ($_.Exception.Response) { $status = [int]$_.Exception.Response.StatusCode }
    Assert ($status -eq 403 -or $status -eq 404) "buyer2 blocked from buyer1 order (status $status)"
}

Write-Host "`nSMOKE TEST PASSED" -ForegroundColor Green
