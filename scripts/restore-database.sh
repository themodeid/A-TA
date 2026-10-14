#!/bin/sh
# =============================================================================
# DISASTER RECOVERY: DATABASE RESTORE SCRIPT (A-TA PSKD 3 JAKARTA - LINUX/VPS)
# =============================================================================
set -e

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BACKUP_DIR="${PROJECT_ROOT}/backups"

BACKUP_FILE="$1"
if [ -z "$BACKUP_FILE" ]; then
  BACKUP_FILE=$(ls -t "${BACKUP_DIR}"/ta_payroll_backup_*.sql* 2>/dev/null | head -n 1)
  if [ -z "$BACKUP_FILE" ]; then
    echo "❌ [FAIL] Tidak ditemukan berkas cadangan di ${BACKUP_DIR}!"
    exit 1
  fi
  echo "ℹ️ [INFO] Menggunakan berkas cadangan terbaru: $(basename "${BACKUP_FILE}")"
fi

CONTAINER_NAME="ta-postgres-prod"
if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
  CONTAINER_NAME="postgres-TADB"
fi

DB_USER="${POSTGRES_USER:-postgres}"
DB_NAME="${POSTGRES_DB:-TADB}"

echo "🔄 [RESTORE] Memulai pemulihan database ${DB_NAME} di kontainer ${CONTAINER_NAME}..."

case "${BACKUP_FILE}" in
  *.gz)
    gzip -dc "${BACKUP_FILE}" | docker exec -i "${CONTAINER_NAME}" psql -U "${DB_USER}" -d "${DB_NAME}" -q
    ;;
  *)
    docker exec -i "${CONTAINER_NAME}" psql -U "${DB_USER}" -d "${DB_NAME}" -q < "${BACKUP_FILE}"
    ;;
esac

TABLE_COUNT=$(docker exec -i "${CONTAINER_NAME}" psql -U "${DB_USER}" -d "${DB_NAME}" -t -A -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public';")
PEGAWAI_COUNT=$(docker exec -i "${CONTAINER_NAME}" psql -U "${DB_USER}" -d "${DB_NAME}" -t -A -c "SELECT COUNT(*) FROM tb_pegawai;")

echo "✅ [OK] Pemulihan Sukses!"
echo "📊 [STAT] Tabel Pulih: ${TABLE_COUNT} | Pegawai Pulih: ${PEGAWAI_COUNT}"
