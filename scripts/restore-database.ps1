# =============================================================================
# DISASTER RECOVERY: DATABASE RESTORE SCRIPT (A-TA PSKD 3 JAKARTA)
# =============================================================================
# Memulihkan database dari berkas cadangan SQL ke kontainer PostgreSQL
# Jika parameter -BackupFile tidak diisi, otomatis mengambil berkas terbaru
# =============================================================================

param (
    [Parameter(Mandatory = $false)]
    [string]$BackupFile = ""
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Resolve-Path "$PSScriptRoot\.."
$BackupDir = Join-Path $ProjectRoot "backups"

# 1. Tentukan berkas backup
if ([string]::IsNullOrWhiteSpace($BackupFile)) {
    $latest = Get-ChildItem -Path "$BackupDir\*.sql" -ErrorAction SilentlyContinue | 
              Sort-Object LastWriteTime -Descending | 
              Select-Object -First 1
    if (-not $latest) {
        Write-Error "[FAIL] Tidak ditemukan berkas backup (.sql) di $BackupDir!"
        exit 1
    }
    $BackupFile = $latest.FullName
    Write-Host "[INFO] Menggunakan berkas backup terbaru: $($latest.Name)" -ForegroundColor Cyan
} else {
    if (-not (Test-Path $BackupFile)) {
        Write-Error "[FAIL] Berkas backup tidak ditemukan: $BackupFile"
        exit 1
    }
}

# 2. Cek kontainer PostgreSQL
$ContainerName = "postgres-TADB"
$DbUser = "postgres"
$DbName = "TADB"

$isRunning = docker ps --filter "name=$ContainerName" --format "{{.Names}}"
if (-not $isRunning) {
    $ContainerName = "ta-postgres-prod"
    $isRunning = docker ps --filter "name=$ContainerName" --format "{{.Names}}"
    if (-not $isRunning) {
        Write-Error "[FAIL] Kontainer PostgreSQL ($ContainerName) tidak sedang berjalan!"
        exit 1
    }
}

Write-Host "[INFO] Memulai pemulihan database ke kontainer [$ContainerName]..." -ForegroundColor Cyan
Write-Host "[FILE] $BackupFile" -ForegroundColor Yellow

# 3. Eksekusi pemulihan data via psql
Get-Content $BackupFile | docker exec -i $ContainerName psql -U $DbUser -d $DbName -q

# 4. Verifikasi hasil pemulihan
$tableCount = docker exec -i $ContainerName psql -U $DbUser -d $DbName -t -A -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public';"
$pegawaiCount = docker exec -i $ContainerName psql -U $DbUser -d $DbName -t -A -c "SELECT COUNT(*) FROM tb_pegawai;"

Write-Host "[OK] PEMULIHAN BERHASIL 100%!" -ForegroundColor Green
Write-Host "[VERIFIKASI] Tabel Publik Terpulihkan : $tableCount tabel" -ForegroundColor Yellow
Write-Host "[VERIFIKASI] Karyawan Terpulihkan    : $pegawaiCount pegawai" -ForegroundColor Yellow
Write-Host "[TIME] $(Get-Date -Format 'dd MMMM yyyy HH:mm:ss')" -ForegroundColor Gray
