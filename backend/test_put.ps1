$body = @{ status='Đã xác nhận'; proposedByStaff=$true } | ConvertTo-Json
try {
    $r = Invoke-RestMethod -Uri 'http://localhost:3000/api/orders?id=DH-894' -Method PUT -Body $body -ContentType 'application/json'
    Write-Host (ConvertTo-Json $r -Depth 2)
} catch {
    Write-Host 'ERROR:' $_.Exception.ToString()
}
