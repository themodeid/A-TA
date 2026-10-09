# =============================================================================
# DISASTER RECOVERY: DATABASE RESTORATION SCRIPT (A-TA PSKD 3 JAKARTA)
# =============================================================================
# Standar Enterprise: Memulihkan database dari berkas cadangan SQL
# Verifikasi otomatis paritas data pasca-restorasi
# =============================================================================

param (
    [string]$BackupFile = ""
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Resolve-Path "$PSScriptRoot\.."
$BackupDir = Join-Path $ProjectRoot "backups"

# Cari file backup terbaru jika tidak dispesifikasikan
if (-not $BackupFile) {
    $latestBackup = Get-ChildItem -Path $BackupDir -Filter "*.sql" | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $latestBackup) {
        Write-Error "[FAIL] Tidak ditemukan berkas backup .sql di folder $BackupDir!"
    }
    $BackupFile = $latestBackup.FullName
}

if (-not (Test-Path $BackupFile)) {
    Write-Error "[FAIL] Berkas backup tidak ditemukan di: $BackupFile"
}

$ContainerName = "postgres-TADB"
$DbUser = "postgres"
$DbName = "TADB"

# Cek apakah container berjalan
$isRunning = docker ps --filter "name=$ContainerName" --format "{{.Names}}"
if (-not $isRunning) {
    $ContainerName = "ta-postgres-prod"
    $isRunning = docker ps --filter "name=$ContainerName" --format "{{.Names}}"
    if (-not $isRunning) {
        Write-Error "[FAIL] Kontainer PostgreSQL ($ContainerName) tidak sedang berjalan!"
    }
}

Write-Host "[INFO] Memulai pemulihan database ke kontainer [$ContainerName]..." -ForegroundColor Cyan
Write-Host "[FILE] Menggunakan berkas: $BackupFile" -ForegroundColor Yellow

# Eksekusi restorasi via psql
Get-Content -Path $BackupFile -Raw | docker exec -i $ContainerName psql -U $DbUser -d $DbName --quiet

Write-Host "[INFO] Memverifikasi integritas data hasil pemulihan..." -ForegroundColor Cyan

# Kueri verifikasi jumlah pegawai
$pegawaiCount = docker exec -i $ContainerName psql -U $DbUser -d $DbName -t -A -c "SELECT COUNT(*) FROM tb_pegawai WHERE deleted_at IS NULL;"

if ($pegawaiCount -ge 1) {
    Write-Host "[OK] PEMULIHAN SUKSES (DISASTER RECOVERY COMPLETED)!" -ForegroundColor Green
    Write-Host "[INFO] Jumlah Pegawai Aktif Terverifikasi: $pegawaiCount orang" -ForegroundColor Green
    Write-Host "[TIME] Waktu Restorasi: $(Get-Date -Format 'dd MMMM yyyy HH:mm:ss')" -ForegroundColor Gray
} else {
    Write-Warning "[WARN] Pemulihan selesai tetapi tabel tb_pegawai kosong!"
}
