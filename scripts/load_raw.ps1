<#
.SYNOPSIS
    Loads the 7 raw CSV files into the stg tables of the NejmaRetail database.
.DESCRIPTION
    Reads each file with the rights of the current Windows user, checks the header against the
    table, stores every value as text and compares the rows read with the rows in the table.
#>
param(
    [string]$Server   = ".\SQLEXPRESS",
    [string]$Database = "NejmaRetail",
    [string]$RawDir   = (Join-Path $PSScriptRoot "..\data\raw")
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName Microsoft.VisualBasic

$tables = "customers", "products", "orders", "order_lines", "shipments", "returns", "targets"
$conn = New-Object System.Data.SqlClient.SqlConnection("Server=$Server;Database=$Database;Integrated Security=True;TrustServerCertificate=True")
$conn.Open()
$allOk = $true
try {
    foreach ($name in $tables) {
        $table = "stg.$name"
        $path = Join-Path $RawDir "$name.csv"
        if (-not (Test-Path $path)) { throw "Missing file: $path" }

        $cmd = $conn.CreateCommand()
        $cmd.CommandTimeout = 0
        $cmd.CommandText = "SELECT name FROM sys.columns WHERE object_id = OBJECT_ID(N'$table') ORDER BY column_id"
        $reader = $cmd.ExecuteReader()
        $cols = New-Object System.Collections.Generic.List[string]
        while ($reader.Read()) { $cols.Add($reader.GetString(0)) }
        $reader.Close()
        if ($cols.Count -eq 0) { throw "Table $table not found. Run sql\01_staging.sql first." }
        $cmd.CommandText = "TRUNCATE TABLE $table"
        [void]$cmd.ExecuteNonQuery()

        $parser = New-Object Microsoft.VisualBasic.FileIO.TextFieldParser($path, [System.Text.Encoding]::UTF8)
        $parser.TextFieldType = [Microsoft.VisualBasic.FileIO.FieldType]::Delimited
        $parser.SetDelimiters(";")
        $parser.HasFieldsEnclosedInQuotes = $true
        $parser.TrimWhiteSpace = $false          # the cleaning script handles the spaces
        $header = $parser.ReadFields()
        if (($header -join ";") -ne ($cols -join ";")) { throw "Header mismatch in $name.csv" }

        $dt = New-Object System.Data.DataTable
        foreach ($c in $cols) { [void]$dt.Columns.Add($c, [string]) }
        while (-not $parser.EndOfData) { [void]$dt.Rows.Add([object[]]$parser.ReadFields()) }
        $parser.Close()

        $bulk = New-Object System.Data.SqlClient.SqlBulkCopy($conn)
        $bulk.DestinationTableName = $table
        $bulk.BulkCopyTimeout = 0
        foreach ($c in $cols) { [void]$bulk.ColumnMappings.Add($c, $c) }
        $bulk.WriteToServer($dt)

        $cmd.CommandText = "SELECT COUNT_BIG(*) FROM $table"
        $inTable = [int64]$cmd.ExecuteScalar()
        $status = if ($inTable -eq $dt.Rows.Count) { "OK" } else { $allOk = $false; "MISMATCH" }
        Write-Output ("{0,-16} rows read: {1,7}   rows in table: {2,7}   {3}" -f $name, $dt.Rows.Count, $inTable, $status)
    }
}
finally { $conn.Close() }
if (-not $allOk) { throw "At least one row count does not match." }
