# Cleanup script to normalize boolean/date fields in DB
param()

$Server = "."
$Database = "royal_cow_farm"
$User = "sa"
$Password = "12345"

$ConnectionString = "Server=$Server;Database=$Database;User Id=$User;Password=$Password;"
$Connection = New-Object System.Data.SqlClient.SqlConnection($ConnectionString)
$Connection.Open()
$Command = $Connection.CreateCommand()

$queries = @(
    @{name='Orders - nullify breed_required true/false'; sql="UPDATE dbo.orders SET breed_required = NULL WHERE LOWER(ISNULL(breed_required,'')) IN ('true','false')"},
    @{name='Orders - nullify note true/false'; sql="UPDATE dbo.orders SET note = NULL WHERE LOWER(ISNULL(note,'')) IN ('true','false')"},
    @{name='Orders - normalize status'; sql="UPDATE dbo.orders SET status = N'Đang xử lý' WHERE LOWER(ISNULL(status,'')) IN ('true','false') OR status IS NULL OR status = ''"},
    @{name='Orders - nullify invalid estimated_delivery_date'; sql="UPDATE dbo.orders SET estimated_delivery_date = NULL WHERE LOWER(ISNULL(estimated_delivery_date,'')) IN ('true','false') OR (estimated_delivery_date IS NOT NULL AND estimated_delivery_date <> '' AND TRY_CONVERT(datetime, estimated_delivery_date, 103) IS NULL)"},
    @{name='Partners - nullify contact true/false'; sql="UPDATE dbo.partners SET contact = NULL WHERE LOWER(ISNULL(contact,'')) IN ('true','false')"},
    @{name='Partners - nullify/invalid created_date'; sql="UPDATE dbo.partners SET created_date = NULL WHERE LOWER(ISNULL(created_date,'')) IN ('true','false') OR (created_date IS NOT NULL AND created_date <> '' AND TRY_CONVERT(datetime, created_date, 103) IS NULL)"},
    @{name='Cattle - nullify/invalid inspected_date'; sql="UPDATE dbo.cattle_records SET inspected_date = NULL WHERE LOWER(ISNULL(inspected_date,'')) IN ('true','false') OR (inspected_date IS NOT NULL AND inspected_date <> '' AND TRY_CONVERT(datetime, inspected_date, 103) IS NULL)"}
)

# targeted mojibake replacements
$replacements = @(
    @{name='fix_TrA_orders'; sql="UPDATE dbo.orders SET customer = REPLACE(customer, N'TrÃ ', N'Trà') WHERE customer LIKE N'%TrÃ%'"},
    @{name='fix_TrA_partners'; sql="UPDATE dbo.partners SET name = REPLACE(name, N'TrÃ ', N'Trà') WHERE name LIKE N'%TrÃ%'"},
    @{name='fix_Nguyen_mojibake_orders'; sql="UPDATE dbo.orders SET customer = REPLACE(customer, N'Nguyá»…n', N'Nguyễn') WHERE customer LIKE N'%Nguyá%'"},
    @{name='fix_Hoang_mojibake_orders'; sql="UPDATE dbo.orders SET customer = REPLACE(customer, N'HoÃ ng', N'Hoàng') WHERE customer LIKE N'%HoÃ%'"}
)

$results = @{}
foreach ($q in $queries) {
    try {
        $Command.CommandText = $q.sql
        $affected = $Command.ExecuteNonQuery()
        $results[$q.name] = $affected
        Write-Host "$($q.name): $affected rows affected"
    }
    catch {
        $results[$q.name] = "ERROR: $_"
        Write-Host "Error executing [$($q.name)]: $_" -ForegroundColor Red
    }
}

foreach ($q in $replacements) {
    try {
        $Command.CommandText = $q.sql
        $affected = $Command.ExecuteNonQuery()
        $results[$q.name] = $affected
        Write-Host "$($q.name): $affected rows affected"
    }
    catch {
        $results[$q.name] = "ERROR: $_"
        Write-Host "Error executing replacement [$($q.name)]: $_" -ForegroundColor Red
    }
}

# write results to JSON file for later inspection
$OutPath = Join-Path $PSScriptRoot 'cleanup_results.json'
try {
    $json = ConvertTo-Json $results -Depth 5
    $json | Out-File -FilePath $OutPath -Encoding UTF8
    Write-Host "Wrote results to $OutPath"
}
catch {
    Write-Host "Failed writing results file: $_" -ForegroundColor Red
}


$Connection.Close()
Write-Host 'Cleanup complete.'
