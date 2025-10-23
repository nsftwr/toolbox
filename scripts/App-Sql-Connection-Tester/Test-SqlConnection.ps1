<#
    Guide:

    The script below verifies that an app service can reach and read a SQL database. The script assumes that you have already added the App Service Identity to the Database, and given all the required permissions.
    This script is purely to verify that everything has been setup correctly from infrastructure side.

    1. Go to the App Service > Advanced Tools (Under Development Tools) to open the Kudu Console
    2. Go to Debug Console > Powershell. Above the terminal you will see a directory UI with a '+' icon. Click it to add a new file, and name it 'Test-SqlConnection.ps1'. Open that file and copy this script in and save it.
    3. Using the terminal run the script. This should return all of the database principals, including the apps managed identity that you've added beforehand
#>
$ErrorActionPreference = 'Stop'

# Insert your server name and db name here

param(
	[String] $Server,
	[String] $Database
)


# Obtains the JWT as the Managed Identity
Write-Output "Obtaining JWT"
try {
	if ($env:HTTP_HOST -like "*.azurewebsites.net") {
		$resource    = "https://database.windows.net"
		$endpoint    = $env:IDENTITY_ENDPOINT
		$header      = $env:IDENTITY_HEADER
		$apiVersion  = "2019-08-01"
		$response    = Invoke-RestMethod -Method Get -Uri "$($endpoint)?api-version=$apiVersion&resource=$resource" -Headers @{ 'X-Identity-Header' = $header }

		$accessToken = $response.access_token
	} else {
		$accessToken = az account get-access-token --resource "https://database.windows.net" --query "accessToken" --output tsv
	}
} catch {
	$_
	exit 1
}

# Establishes the connection to the database
Write-Output "Establishing a server connection"
$connectionString = "Server=tcp:$($server).database.windows.net,1433;Initial Catalog=$database;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30"

try {
	$sqlConn = New-Object System.Data.SqlClient.SqlConnection
	$sqlConn.ConnectionString = $connectionString
	$sqlConn.AccessToken = $accessToken
	$sqlConn.Open()
} catch {
	$_
	exit 1
}

# Run an SQL query to validate that you can authenticate and access the database
Write-Output "Connected. Executing SQL 'SELECT * FROM sys.database_principals DP'"
$command = $sqlConn.CreateCommand()
$command.CommandText = "SELECT * FROM sys.database_principals DP"

$reader = $command.ExecuteReader()
Write-Output "Command Results:"
while ($reader.Read()) {
    Write-Output $reader[0]
}

$reader.Close()
$sqlConn.Close()