param(
    [string]$Database = "hris_db",
    [string]$User = "root",
    [string]$OutputDir = "C:\Portofolio\Hris\backups"
)

if (-not (Test-Path $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir | Out-Null
}

$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$outFile = Join-Path $OutputDir "$Database`_$timestamp.sql"

Write-Output "Backing up MySQL database '$Database' to $outFile ..."
mysqldump -u $User -p $Database > $outFile
if ($LASTEXITCODE -eq 0) {
    Write-Output "Backup completed: $outFile"
} else {
    Write-Error "Backup failed with exit code $LASTEXITCODE"
}
