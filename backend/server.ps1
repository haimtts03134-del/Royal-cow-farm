# Royal Cow Farm API - PowerShell Backend
# This script creates a simple HTTP server that connects to SQL Server

param(
    [string]$Server = ".",
    [string]$Database = "royal_cow_farm",
    [string]$User = "sa",
    [string]$Password = "12345",
    [int]$Port = 3000,
    [switch]$AutoStart
)

Write-Host "Royal Cow Farm API Server (PowerShell)" -ForegroundColor Green
Write-Host "======================================"
Write-Host ""
Write-Host "IMPORTANT: Before starting, update the password in this script" -ForegroundColor Yellow
Write-Host "Search for: your_password_here"
Write-Host ""
if (-not $AutoStart) {
    Read-Host "Press Enter to start server on http://localhost:$Port"
    Write-Host ""
}

# Create HTTP Listener
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")

try {
    $listener.Start()
    Write-Host "Server started successfully!" -ForegroundColor Green
}
catch {
    Write-Host "Error starting server: $_" -ForegroundColor Red
    Write-Host "Port $Port might already be in use or you need admin privileges" -ForegroundColor Red
    exit
}

# Function to execute SQL query
function Execute-SQLQuery {
    param(
        [string]$Query,
        [string]$CommandType = "Text"
    )
    
    try {
        $ConnectionString = "Server=$Server;Database=$Database;User Id=$User;Password=$Password;"
        $Connection = New-Object System.Data.SqlClient.SqlConnection($ConnectionString)
        $Connection.Open()
        
        $Command = $Connection.CreateCommand()
        $Command.CommandText = $Query
        $Command.CommandType = [System.Data.CommandType]::$CommandType
        
        $Adapter = New-Object System.Data.SqlClient.SqlDataAdapter($Command)
        $DataSet = New-Object System.Data.DataSet
        $Adapter.Fill($DataSet) | Out-Null
        
        $Connection.Close()
        return ,$DataSet.Tables[0]
    }
    catch {
        Write-Host "SQL Error: $_" -ForegroundColor Red
        return $null
    }
}

# Function to convert DataTable to JSON
function ConvertTo-JsonArray {
    param([System.Data.DataTable]$Table)
    
    if ($Table -is [System.Object[]] -and $Table.Length -gt 0) {
        $Table = $Table[0]
    }
    if ($Table -eq $null -or $Table.Rows.Count -eq 0) {
        return "[]"
    }
    
    $JsonArray = @()
    foreach ($Row in $Table.Rows) {
        $JsonObj = @{}
        foreach ($Column in $Table.Columns) {
            $value = $Row[$Column.ColumnName]
            if ($value -is [DBNull]) {
                $JsonObj[$Column.ColumnName] = $null
            } else {
                $JsonObj[$Column.ColumnName] = $value
            }
        }
        $JsonArray += $JsonObj
    }
    
    return ConvertTo-Json -InputObject $JsonArray
}

# Function to get single value
function Get-ScalarValue {
    param([string]$Query)
    
    $Result = Execute-SQLQuery -Query $Query
    if ($Result -ne $null -and $Result.Rows.Count -gt 0) {
        return $Result.Rows[0][0]
    }
    return 0
}

function Get-QueryParam {
    param(
        [System.Net.HttpListenerRequest]$Request,
        [string]$Name
    )
    $query = $Request.Url.Query.TrimStart('?')
    if ([string]::IsNullOrWhiteSpace($query)) { return $null }
    foreach ($pair in $query -split '&') {
        if ($pair -match '^(.*?)=(.*)$') {
            $key = [System.Uri]::UnescapeDataString($matches[1])
            $value = [System.Uri]::UnescapeDataString($matches[2])
            if ($key -eq $Name) { return $value }
        }
    }
    return $null
}

# API Endpoints
function Get-Dashboard {
    $Revenue = Get-ScalarValue "SELECT current_amount FROM dbo.revenue"
    $Cattle = Get-ScalarValue "SELECT SUM(quantity) FROM dbo.breed_counts"
    $Orders = Get-ScalarValue "SELECT COUNT(*) FROM dbo.orders"
    $Partners = Get-ScalarValue "SELECT COUNT(*) FROM dbo.partners"
    
    return ConvertTo-Json @{
        revenue = [int64]$Revenue
        totalCattle = [int64]$Cattle
        orders = [int64]$Orders
        partners = [int64]$Partners
    }
}

function Get-Cattle {
    $Query = @"
    SELECT cr.tag, b.name as breed, cr.weight, cr.health, cr.status, cr.inspected_date
    FROM dbo.cattle_records cr
    JOIN dbo.breeds b ON cr.breed_id = b.id
"@
    $Result = Execute-SQLQuery -Query $Query
    return ConvertTo-JsonArray -Table $Result
}

function Get-Orders {
    $Query = "SELECT * FROM dbo.orders ORDER BY id DESC"
    $Result = Execute-SQLQuery -Query $Query
    return ConvertTo-JsonArray -Table $Result
}

function Get-Breeds {
    $Query = @"
    SELECT b.id, b.name, b.subtitle, bc.quantity
    FROM dbo.breeds b
    LEFT JOIN dbo.breed_counts bc ON b.id = bc.breed_id
"@
    $Result = Execute-SQLQuery -Query $Query
    return ConvertTo-JsonArray -Table $Result
}

function Get-VaccineSchedules {
    $Query = "SELECT * FROM dbo.vaccine_schedules ORDER BY id DESC"
    $Result = Execute-SQLQuery -Query $Query
    return ConvertTo-JsonArray -Table $Result
}

function Get-Partners {
    $Query = "SELECT * FROM dbo.partners ORDER BY id DESC"
    $Result = Execute-SQLQuery -Query $Query
    return ConvertTo-JsonArray -Table $Result
}

function Get-TransactionHistory {
    $Query = @"
    SELECT id, customer, breed_required, amount, status, estimated_delivery_date, note, proposed_by_staff
    FROM dbo.orders
    ORDER BY id DESC
"@
    $Result = Execute-SQLQuery -Query $Query
    return ConvertTo-JsonArray -Table $Result
}

function Update-Order {
    param([System.Net.HttpListenerContext]$Context)
    $data = Parse-RequestBody -Request $Context.Request
    $id = Get-QueryParam -Request $Context.Request -Name 'id'
    if (-not $id) {
        return ConvertTo-Json @{error = 'Missing order id.'}
    }
    $fields = @()
    if ($data.customer) { $customer = ($data.customer -replace "'", "''"); $fields += "customer = N'${customer}'" }
    if ($data.status) { $status = ($data.status -replace "'", "''"); $fields += "status = N'${status}'" }
    if ($data.amount -ne $null) { $amount = [int64]$data.amount; $fields += "amount = ${amount}" }
    if ($data.breedRequired -ne $null) { $breedRequired = ($data.breedRequired -replace "'", "''"); $fields += "breed_required = N'${breedRequired}'" }
    if ($data.estimatedDeliveryDate -ne $null) { $estimatedDeliveryDate = ($data.estimatedDeliveryDate -replace "'", "''"); $fields += "estimated_delivery_date = N'${estimatedDeliveryDate}'" }
    if ($data.note -ne $null) { $note = ($data.note -replace "'", "''"); $fields += "note = N'${note}'" }
    if ($data.proposedByStaff -ne $null) { $prop = [int]($data.proposedByStaff -eq $true); $fields += "proposed_by_staff = ${prop}" }
    if ($fields.Count -eq 0) {
        return ConvertTo-Json @{error = 'No order fields provided to update.'}
    }
    $updateQuery = "UPDATE dbo.orders SET $(($fields -join ', ')) WHERE id = N'${id}'"
    if (Execute-SQLNonQuery -Query $updateQuery) {
        return ConvertTo-Json @{success = $true; id = $id}
    }
    return ConvertTo-Json @{error = 'Unable to update order.'}
}

function Delete-Order {
    param([System.Net.HttpListenerContext]$Context)
    $id = Get-QueryParam -Request $Context.Request -Name 'id'
    if (-not $id) {
        return ConvertTo-Json @{error = 'Missing order id.'}
    }
    $deleteQuery = "DELETE FROM dbo.orders WHERE id = N'${id}'"
    if (Execute-SQLNonQuery -Query $deleteQuery) {
        return ConvertTo-Json @{success = $true; id = $id}
    }
    return ConvertTo-Json @{error = 'Unable to delete order.'}
}

function Update-Partner {
    param([System.Net.HttpListenerContext]$Context)
    $data = Parse-RequestBody -Request $Context.Request
    $id = Get-QueryParam -Request $Context.Request -Name 'id'
    if (-not $id) {
        return ConvertTo-Json @{error = 'Missing partner id.'}
    }
    $fields = @()
    if ($data.name) { $name = ($data.name -replace "'", "''"); $fields += "name = N'${name}'" }
    if ($data.type) { $type = ($data.type -replace "'", "''"); $fields += "type = N'${type}'" }
    if ($data.contact -ne $null) { $contact = ($data.contact -replace "'", "''"); $fields += "contact = N'${contact}'" }
    if ($data.createdDate -ne $null) { $createdDate = ($data.createdDate -replace "'", "''"); $fields += "created_date = N'${createdDate}'" }
    if ($fields.Count -eq 0) {
        return ConvertTo-Json @{error = 'No partner fields provided to update.'}
    }
    $updateQuery = "UPDATE dbo.partners SET $(($fields -join ', ')) WHERE id = N'${id}'"
    if (Execute-SQLNonQuery -Query $updateQuery) {
        return ConvertTo-Json @{success = $true; id = $id}
    }
    return ConvertTo-Json @{error = 'Unable to update partner.'}
}

function Delete-Partner {
    param([System.Net.HttpListenerContext]$Context)
    $id = Get-QueryParam -Request $Context.Request -Name 'id'
    if (-not $id) {
        return ConvertTo-Json @{error = 'Missing partner id.'}
    }
    $deleteQuery = "DELETE FROM dbo.partners WHERE id = N'${id}'"
    if (Execute-SQLNonQuery -Query $deleteQuery) {
        return ConvertTo-Json @{success = $true; id = $id}
    }
    return ConvertTo-Json @{error = 'Unable to delete partner.'}
}

function Update-Cattle {
    param([System.Net.HttpListenerContext]$Context)
    $data = Parse-RequestBody -Request $Context.Request
    $tag = Get-QueryParam -Request $Context.Request -Name 'tag'
    if (-not $tag) {
        return ConvertTo-Json @{error = 'Missing cattle tag.'}
    }
    $fields = @()
    if ($data.breed) {
        $breedName = ($data.breed -replace "'", "''")
        $breedId = Get-ScalarValue "SELECT id FROM dbo.breeds WHERE name = N'${breedName}'"
        if (-not $breedId) { return ConvertTo-Json @{error = 'Breed not found.'} }
        $fields += "breed_id = ${breedId}"
    }
    if ($data.weight -ne $null) { $weight = ($data.weight -replace "'", "''"); $fields += "weight = N'${weight}'" }
    if ($data.health -ne $null) { $health = ($data.health -replace "'", "''"); $fields += "health = N'${health}'" }
    if ($data.status -ne $null) { $status = ($data.status -replace "'", "''"); $fields += "status = N'${status}'" }
    if ($data.inspectedDate -ne $null) { $inspected = ($data.inspectedDate -replace "'", "''"); $fields += "inspected_date = N'${inspected}'" }
    if ($fields.Count -eq 0) {
        return ConvertTo-Json @{error = 'No cattle fields provided to update.'}
    }
    $updateQuery = "UPDATE dbo.cattle_records SET $(($fields -join ', ')) WHERE tag = N'${tag}'"
    if (Execute-SQLNonQuery -Query $updateQuery) {
        return ConvertTo-Json @{success = $true; tag = $tag}
    }
    return ConvertTo-Json @{error = 'Unable to update cattle record.'}
}

function Delete-Cattle {
    param([System.Net.HttpListenerContext]$Context)
    $tag = Get-QueryParam -Request $Context.Request -Name 'tag'
    if (-not $tag) {
        return ConvertTo-Json @{error = 'Missing cattle tag.'}
    }
    $deleteQuery = "DELETE FROM dbo.cattle_records WHERE tag = N'${tag}'"
    if (Execute-SQLNonQuery -Query $deleteQuery) {
        return ConvertTo-Json @{success = $true; tag = $tag}
    }
    return ConvertTo-Json @{error = 'Unable to delete cattle record.'}
}

function Execute-SQLNonQuery {
    param([string]$Query)
    try {
        $ConnectionString = "Server=$Server;Database=$Database;User Id=$User;Password=$Password;"
        $Connection = New-Object System.Data.SqlClient.SqlConnection($ConnectionString)
        $Connection.Open()

        $Command = $Connection.CreateCommand()
        $Command.CommandText = $Query
        $Command.CommandType = [System.Data.CommandType]::Text
        $Command.ExecuteNonQuery() | Out-Null

        $Connection.Close()
        return $true
    }
    catch {
        Write-Host "SQL Error: $_" -ForegroundColor Red
        return $false
    }
}

function Parse-RequestBody {
    param([System.Net.HttpListenerRequest]$Request)
    $reader = New-Object System.IO.StreamReader($Request.InputStream, [System.Text.Encoding]::UTF8)
    $body = $reader.ReadToEnd()
    $reader.Close()
    return ConvertFrom-Json $body
}

function Add-Order {
    param([System.Net.HttpListenerContext]$Context)
    $data = Parse-RequestBody -Request $Context.Request
    if (-not $data.customer -or -not $data.amount) {
        return ConvertTo-Json @{error = 'Missing customer or amount.'}
    }
    $maxIdQuery = "SELECT ISNULL(MAX(CAST(SUBSTRING(id, 4, 3) AS INT)), 900) FROM dbo.orders WHERE id LIKE 'DH-%'"
    $maxNum = Get-ScalarValue $maxIdQuery
    $nextId = 'DH-' + ([int]$maxNum + 1).ToString().PadLeft(3, '0')
    $customer = $data.customer -replace "'", "''"
    $status = ($data.status -or 'Đang xử lý') -replace "'", "''"
    $amount = [int64]$data.amount
    $breedRequired = ($data.breedRequired -or '') -replace "'", "''"
    $estimatedDeliveryDate = ($data.estimatedDeliveryDate -or '') -replace "'", "''"
    $note = ($data.note -or '') -replace "'", "''"

    $insertQuery = "INSERT INTO dbo.orders (id, customer, status, amount, breed_required, estimated_delivery_date, proposed_by_staff, note) VALUES (N'${nextId}', N'${customer}', N'${status}', ${amount}, N'${breedRequired}', N'${estimatedDeliveryDate}', 0, N'${note}')"
    if (Execute-SQLNonQuery -Query $insertQuery) {
        return ConvertTo-Json @{success = $true; id = $nextId}
    }
    return ConvertTo-Json @{error = 'Unable to add order.'}
}

function Add-Cattle {
    param([System.Net.HttpListenerContext]$Context)
    $data = Parse-RequestBody -Request $Context.Request
    if (-not $data.tag -or -not $data.breed -or -not $data.weight) {
        return ConvertTo-Json @{error = 'Missing cattle record data.'}
    }
    $breedName = $data.breed -replace "'", "''"
    $breedIdQuery = "SELECT id FROM dbo.breeds WHERE name = N'${breedName}'"
    $breedId = Get-ScalarValue $breedIdQuery
    if (-not $breedId) {
        return ConvertTo-Json @{error = 'Breed not found'}
    }
    $tag = ($data.tag -replace "'", "''")
    $weight = ($data.weight -replace "'", "''")
    $health = ($data.health -or 'Good') -replace "'", "''"
    $status = ($data.status -or 'Recorded') -replace "'", "''"
    $inspected = ($data.inspected -or (Get-Date).ToString('dd/MM/yyyy')) -replace "'", "''"
    $insertQuery = "INSERT INTO dbo.cattle_records (tag, breed_id, weight, health, status, inspected_date) VALUES (N'${tag}', ${breedId}, N'${weight}', N'${health}', N'${status}', N'${inspected}')"
    if (Execute-SQLNonQuery -Query $insertQuery) {
        return ConvertTo-Json @{success = $true; tag = $tag}
    }
    return ConvertTo-Json @{error = 'Unable to add cattle record.'}
}

function Add-Breed {
    param([System.Net.HttpListenerContext]$Context)
    $data = Parse-RequestBody -Request $Context.Request
    if (-not $data.name) {
        return ConvertTo-Json @{error = 'Missing breed name.'}
    }
    $name = ($data.name -replace "'", "''").Trim()
    $subtitle = ($data.subtitle -or '') -replace "'", "''"
    $quantity = 0
    if ($data.quantity -ne $null) { $quantity = [int]$data.quantity }

    $existing = Get-ScalarValue "SELECT COUNT(*) FROM dbo.breeds WHERE name = N'${name}'"
    if ($existing -gt 0) {
        return ConvertTo-Json @{error = 'Breed already exists.'}
    }

    $insertBreed = "INSERT INTO dbo.breeds (name, subtitle) VALUES (N'${name}', N'${subtitle}')"
    if (-not (Execute-SQLNonQuery -Query $insertBreed)) {
        return ConvertTo-Json @{error = 'Unable to add breed.'}
    }

    $breedId = Get-ScalarValue "SELECT id FROM dbo.breeds WHERE name = N'${name}'"
    if ($breedId -and $quantity -ge 0) {
        Execute-SQLNonQuery -Query "INSERT INTO dbo.breed_counts (breed_id, quantity) VALUES (${breedId}, ${quantity})" | Out-Null
    }

    return ConvertTo-Json @{success = $true; name = $name; subtitle = $subtitle; quantity = $quantity}
}

function Update-Revenue {
    param([System.Net.HttpListenerContext]$Context)
    $data = Parse-RequestBody -Request $Context.Request
    if ($data.amount -eq $null) {
        return ConvertTo-Json @{error = 'Missing revenue amount.'}
    }
    $amount = [int64]$data.amount
    if ($amount -lt 0) {
        return ConvertTo-Json @{error = 'Revenue must be zero or positive.'}
    }

    $exists = Get-ScalarValue "SELECT COUNT(*) FROM dbo.revenue"
    if ($exists -eq 0) {
        $query = "INSERT INTO dbo.revenue (current_amount, updated_at) VALUES (${amount}, SYSUTCDATETIME())"
    } else {
        $query = "UPDATE dbo.revenue SET current_amount = ${amount}, updated_at = SYSUTCDATETIME()"
    }

    if (Execute-SQLNonQuery -Query $query) {
        return ConvertTo-Json @{success = $true; revenue = $amount}
    }
    return ConvertTo-Json @{error = 'Unable to update revenue.'}
}

function Login-Customer {
    param([System.Net.HttpListenerContext]$Context)
    try {
        $data = Parse-RequestBody -Request $Context.Request
        if (-not $data.email -or -not $data.password) {
            return ConvertTo-Json @{error = 'Missing email or password.'}
        }
        $email = ($data.email -replace "'", "''")
        $password = ($data.password -replace "'", "''")
        $selectQuery = "SELECT TOP 1 email, role FROM dbo.users WHERE email = N'$email' AND password = N'$password'"
        
        $ConnectionString = "Server=$Server;Database=$Database;User Id=$User;Password=$Password;"
        $Connection = New-Object System.Data.SqlClient.SqlConnection($ConnectionString)
        $Connection.Open()
        $Command = $Connection.CreateCommand()
        $Command.CommandText = $selectQuery
        $Adapter = New-Object System.Data.SqlClient.SqlDataAdapter($Command)
        $DataSet = New-Object System.Data.DataSet
        $Adapter.Fill($DataSet) | Out-Null
        $Connection.Close()
        
        $result = $DataSet.Tables[0]
        if ($result.Rows.Count -eq 0) {
            return ConvertTo-Json @{error = 'Invalid credentials.'}
        }
        $row = $result.Rows[0]
        return ConvertTo-Json @{email = $row['email']; role = $row['role']}
    }
    catch {
        Write-Host "SQL Error in Login-Customer: $_" -ForegroundColor Red
        return ConvertTo-Json @{error = 'Login error: ' + $_.Exception.Message}
    }
}

function Register-Customer {
    param([System.Net.HttpListenerContext]$Context)
    try {
        $data = Parse-RequestBody -Request $Context.Request
        if (-not $data.email -or -not $data.password) {
            return ConvertTo-Json @{error = 'Missing email or password.'}
        }
        $email = ($data.email -replace "'", "''")
        $password = ($data.password -replace "'", "''")
        
        $ConnectionString = "Server=$Server;Database=$Database;User Id=$User;Password=$Password;"
        
        # Check if email exists
        $checkQuery = "SELECT COUNT(*) as cnt FROM dbo.users WHERE email = N'$email'"
        $Connection = New-Object System.Data.SqlClient.SqlConnection($ConnectionString)
        $Connection.Open()
        $Command = $Connection.CreateCommand()
        $Command.CommandText = $checkQuery
        $Adapter = New-Object System.Data.SqlClient.SqlDataAdapter($Command)
        $DataSet = New-Object System.Data.DataSet
        $Adapter.Fill($DataSet) | Out-Null
        $Connection.Close()
        
        $existing = $DataSet.Tables[0]
        if ($existing.Rows.Count -gt 0 -and $existing.Rows[0]['cnt'] -gt 0) {
            return ConvertTo-Json @{error = 'Email already registered.'}
        }
        
        # Insert new customer
        $insertQuery = "INSERT INTO dbo.users (email, password, role) VALUES (N'$email', N'$password', N'customer')"
        $Connection = New-Object System.Data.SqlClient.SqlConnection($ConnectionString)
        $Connection.Open()
        $Command = $Connection.CreateCommand()
        $Command.CommandText = $insertQuery
        $Command.ExecuteNonQuery() | Out-Null
        $Connection.Close()
        
        return ConvertTo-Json @{email = $email; role = 'customer'}
    }
    catch {
        Write-Host "SQL Error in Register-Customer: $_" -ForegroundColor Red
        return ConvertTo-Json @{error = 'Unable to register: ' + $_.Exception.Message}
    }
}

function Add-Partner {
    param([System.Net.HttpListenerContext]$Context)
    $data = Parse-RequestBody -Request $Context.Request
    if (-not $data.name -or -not $data.type) {
        return ConvertTo-Json @{error = 'Missing partner name or type.'}
    }
    $name = ($data.name -replace "'", "''").Trim()
    $type = ($data.type -replace "'", "''").Trim()
    $contact = ($data.contact -or '') -replace "'", "''"
    $createdDate = ($data.createdDate -or (Get-Date).ToString('dd/MM/yyyy')) -replace "'", "''"

    $maxId = Get-ScalarValue "SELECT ISNULL(MAX(CAST(SUBSTRING(id, 4, 3) AS INT)), 0) FROM dbo.partners WHERE id LIKE 'PT-%'"
    $nextId = 'PT-' + ([int]$maxId + 1).ToString().PadLeft(3, '0')

    $insertQuery = "INSERT INTO dbo.partners (id, name, type, contact, created_date) VALUES (N'${nextId}', N'${name}', N'${type}', N'${contact}', N'${createdDate}')"
    if (Execute-SQLNonQuery -Query $insertQuery) {
        return ConvertTo-Json @{success = $true; id = $nextId}
    }
    return ConvertTo-Json @{error = 'Unable to add partner.'}
}

# Run DB cleanup maintenance (used by admin to normalize bad values)
function Run-DbCleanup {
    $results = @{}
    $queries = @(
        @{name='orders_null_breed_required'; sql="UPDATE dbo.orders SET breed_required = NULL WHERE LOWER(ISNULL(breed_required,'')) IN ('true','false')"},
        @{name='orders_null_note'; sql="UPDATE dbo.orders SET note = NULL WHERE LOWER(ISNULL(note,'')) IN ('true','false')"},
        @{name='orders_normalize_status'; sql="UPDATE dbo.orders SET status = N'Đang xử lý' WHERE LOWER(ISNULL(status,'')) IN ('true','false') OR status IS NULL OR status = ''"},
        @{name='orders_null_estimated_date'; sql="UPDATE dbo.orders SET estimated_delivery_date = NULL WHERE LOWER(ISNULL(estimated_delivery_date,'')) IN ('true','false') OR (estimated_delivery_date IS NOT NULL AND estimated_delivery_date <> '' AND TRY_CONVERT(datetime, estimated_delivery_date, 103) IS NULL)"},
        @{name='partners_null_contact'; sql="UPDATE dbo.partners SET contact = NULL WHERE LOWER(ISNULL(contact,'')) IN ('true','false')"},
        @{name='partners_null_created_date'; sql="UPDATE dbo.partners SET created_date = NULL WHERE LOWER(ISNULL(created_date,'')) IN ('true','false') OR (created_date IS NOT NULL AND created_date <> '' AND TRY_CONVERT(datetime, created_date, 103) IS NULL)"},
        @{name='cattle_null_inspected_date'; sql="UPDATE dbo.cattle_records SET inspected_date = NULL WHERE LOWER(ISNULL(inspected_date,'')) IN ('true','false') OR (inspected_date IS NOT NULL AND inspected_date <> '' AND TRY_CONVERT(datetime, inspected_date, 103) IS NULL)"}
    )
    # common mojibake fixes (targeted replacements observed in data)
    $replacements = @(
        @{name='fix_TrA_orders'; sql="UPDATE dbo.orders SET customer = REPLACE(customer, N'TrÃ ', N'Trà') WHERE customer LIKE N'%TrÃ%';"},
        @{name='fix_TrA_partners'; sql="UPDATE dbo.partners SET name = REPLACE(name, N'TrÃ ', N'Trà') WHERE name LIKE N'%TrÃ%';"},
        @{name='fix_Nguyen_mojibake_orders'; sql="UPDATE dbo.orders SET customer = REPLACE(customer, N'Nguyá»…n', N'Nguyễn') WHERE customer LIKE N'%Nguyá%'"},
        @{name='fix_Hoang_mojibake_orders'; sql="UPDATE dbo.orders SET customer = REPLACE(customer, N'HoÃ ng', N'Hoàng') WHERE customer LIKE N'%HoÃ%';"}
    )

    # Use direct ADO.NET to execute and capture rows affected
    $ConnectionString = "Server=$Server;Database=$Database;User Id=$User;Password=$Password;"
    try {
        $Conn = New-Object System.Data.SqlClient.SqlConnection($ConnectionString)
        $Conn.Open()
        foreach ($q in $queries) {
            $Cmd = $Conn.CreateCommand()
            $Cmd.CommandText = $q.sql
            try {
                $affected = $Cmd.ExecuteNonQuery()
                $results[$q.name] = $affected
            }
            catch {
                $results[$q.name] = "ERROR: $_"
            }
        }
        foreach ($q in $replacements) {
            $Cmd = $Conn.CreateCommand()
            $Cmd.CommandText = $q.sql
            try {
                $affected = $Cmd.ExecuteNonQuery()
                $results[$q.name] = $affected
            }
            catch {
                $results[$q.name] = "ERROR: $_"
            }
        }
        $Conn.Close()
    }
    catch {
        return ConvertTo-Json @{error = "DB connection failed: $_"}
    }

    return ConvertTo-Json $results
}

# Main loop
Write-Host "Waiting for requests..." -ForegroundColor Cyan

while ($listener.IsListening) {
    try {
        $Context = $listener.GetContext()
        $Request = $Context.Request
        $Response = $Context.Response
        
        # CORS headers
        $Response.AddHeader("Access-Control-Allow-Origin", "*")
        $Response.AddHeader("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS")
        $Response.AddHeader("Access-Control-Allow-Headers", "Content-Type")
        $Response.ContentType = "application/json; charset=utf-8"
        $Response.ContentEncoding = [System.Text.Encoding]::UTF8
        
        # Handle OPTIONS
        if ($Request.HttpMethod -eq "OPTIONS") {
            $Response.StatusCode = 200
            $Response.Close()
            continue
        }
        
        $Path = $Request.Url.AbsolutePath
        $Method = $Request.HttpMethod
        
        Write-Host "[$(Get-Date -Format 'HH:mm:ss')] $Method $Path" -ForegroundColor Cyan
        
        $ResponseString = ""
        $StatusCode = 200
        
        if ($Path -eq "/health") {
            $ResponseString = ConvertTo-Json @{status = "API is running"}
        }
        elseif ($Path -eq "/api/dashboard") {
            $ResponseString = Get-Dashboard
        }
        elseif ($Path -eq "/api/cattle" -and $Method -eq "GET") {
            $ResponseString = Get-Cattle
        }
        elseif ($Path -eq "/api/cattle" -and $Method -eq "POST") {
            $ResponseString = Add-Cattle -Context $Context
        }
        elseif ($Path -eq "/api/cattle" -and $Method -eq "PUT") {
            $ResponseString = Update-Cattle -Context $Context
        }
        elseif ($Path -eq "/api/cattle" -and $Method -eq "DELETE") {
            $ResponseString = Delete-Cattle -Context $Context
        }
        elseif ($Path -eq "/api/orders" -and $Method -eq "GET") {
            $ResponseString = Get-Orders
        }
        elseif ($Path -eq "/api/orders" -and $Method -eq "POST") {
            $ResponseString = Add-Order -Context $Context
        }
        elseif ($Path -eq "/api/orders" -and $Method -eq "PUT") {
            $ResponseString = Update-Order -Context $Context
        }
        elseif ($Path -eq "/api/orders" -and $Method -eq "DELETE") {
            $ResponseString = Delete-Order -Context $Context
        }
        elseif ($Path -eq "/api/breeds" -and $Method -eq "GET") {
            $ResponseString = Get-Breeds
        }
        elseif ($Path -eq "/api/breeds" -and $Method -eq "POST") {
            $ResponseString = Add-Breed -Context $Context
        }
        elseif ($Path -eq "/api/revenue" -and $Method -eq "POST") {
            $ResponseString = Update-Revenue -Context $Context
        }
        elseif ($Path -eq "/api/vaccine-schedules") {
            $ResponseString = Get-VaccineSchedules
        }
        elseif ($Path -eq "/api/transactions" -and $Method -eq "GET") {
            $ResponseString = Get-TransactionHistory
        }
        elseif ($Path -eq "/api/partners" -and $Method -eq "GET") {
            $ResponseString = Get-Partners
        }
        elseif ($Path -eq "/api/partners" -and $Method -eq "POST") {
            $ResponseString = Add-Partner -Context $Context
        }
        elseif ($Path -eq "/api/partners" -and $Method -eq "PUT") {
            $ResponseString = Update-Partner -Context $Context
        }
        elseif ($Path -eq "/api/partners" -and $Method -eq "DELETE") {
            $ResponseString = Delete-Partner -Context $Context
        }
        elseif ($Path -eq "/api/customers/login" -and $Method -eq "POST") {
            $ResponseString = Login-Customer -Context $Context
        }
        elseif ($Path -eq "/api/customers/register" -and $Method -eq "POST") {
            $ResponseString = Register-Customer -Context $Context
        }
        else {
            $StatusCode = 404
            $ResponseString = ConvertTo-Json @{error = "Endpoint not found"}
        }
        
        $Response.StatusCode = $StatusCode
        $Buffer = [System.Text.Encoding]::UTF8.GetBytes($ResponseString)
        $Response.ContentLength64 = $Buffer.Length
        $Response.OutputStream.Write($Buffer, 0, $Buffer.Length)
        $Response.Close()
        
        if ($StatusCode -ne 200) {
            Write-Host "Response: $StatusCode - Error" -ForegroundColor Red
        } else {
            Write-Host "Response: 200 - OK" -ForegroundColor Green
        }
    }
    catch {
        Write-Host "Error: $_" -ForegroundColor Red
    }
}

$listener.Stop()
