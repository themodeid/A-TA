# =============================================================================
# DISASTER RECOVERY: DATABASE BACKUP SCRIPT (A-TA PSKD 3 JAKARTA)
# =============================================================================
# Standar Enterprise: Dump terstruktur dengan opsi --clean --if-exists
# Menghasilkan berkas cadangan SQL mandiri yang siap di-restore ke database kosong
# =============================================================================

$ErrorActionPreference = "Stop"

$ProjectRoot = Resolve-Path "$PSScriptRoot\.."
$BackupDir = Join-Path $ProjectRoot "backups"

if (-not (Test-Path $BackupDir)) {
    New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
}

$ContainerName = "postgres-TADB"
$DbUser = "postgres"
$DbName = "TADB"

# Cek apakah container berjalan
$isRunning = docker ps --filter "name=$ContainerName" --format "{{.Names}}"
if (-not $isRunning) {
    # Cek container prod fallback
    $ContainerName = "ta-postgres-prod"
    $isRunning = docker ps --filter "name=$ContainerName" --format "{{.Names}}"
    if (-not $isRunning) {
        Write-Error "❌ Kontainer PostgreSQL ($ContainerName) tidak sedang berjalan!"
    }
}

$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$OutputFile = Join-Path $BackupDir "ta_payroll_backup_$Timestamp.sql"

Write-Host "🔄 Memulai pencadangan database dari kontainer [$ContainerName]..." -ForegroundColor Cyan

# Eksekusi pg_dump dengan clean & if-exists
docker exec -i $ContainerName pg_dump -U $DbUser -d $DbName --clean --if-exists --no-owner --no-privileges > $OutputFile

if (Test-Path $OutputFile) {
    $fileSize = (Get-Item $OutputFile).Length / 1KB
    Write-Host "✅ PENCADANGAN SUKSES!" -ForegroundColor Green
    Write-Host "📁 File    : $OutputFile" -ForegroundColor Yellow
    Write-Host "📊 Ukuran  : $([math]::Round($fileSize, 2)) KB" -ForegroundColor Yellow
    Write-Host "🕒 Waktu   : $(Get-Date -Format 'dd MMMM yyyy HH:mm:ss')" -ForegroundColor Gray
} else {
    Write-Error "❌ Gagal menghasilkan file cadangan!"
}
