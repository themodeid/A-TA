#!/bin/sh
set -e

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BACKUP_DIR="${PROJECT_ROOT}/backups"

BACKUP_FILE="$1"
if [ -z "${BACKUP_FILE}" ]; then
  BACKUP_FILE=$(ls -t "${BACKUP_DIR}"/ta_payroll_backup_*.sql* 2>/dev/null | head -n1)
fi

if [ -z "${BACKUP_FILE}" ] || [ ! -f "${BACKUP_FILE}" ]; then
  echo "❌ Berkas backup tidak ditemukan di ${BACKUP_DIR}!"
  exit 1
fi

CONTAINER_NAME="ta-postgres-prod"
if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
  CONTAINER_NAME="postgres-TADB"
fi

DB_USER="${POSTGRES_USER:-postgres}"
DB_NAME="${POSTGRES_DB:-TADB}"

echo "🔄 [RESTORE] Memulihkan ke ${CONTAINER_NAME} dari ${BACKUP_FILE}..."

if echo "${BACKUP_FILE}" | grep -q "\.gz$"; then
  gunzip -c "${BACKUP_FILE}" | docker exec -i "${CONTAINER_NAME}" psql -U "${DB_USER}" -d "${DB_NAME}" --quiet
else
  cat "${BACKUP_FILE}" | docker exec -i "${CONTAINER_NAME}" psql -U "${DB_USER}" -d "${DB_NAME}" --quiet
fi

COUNT=$(docker exec -i "${CONTAINER_NAME}" psql -U "${DB_USER}" -d "${DB_NAME}" -t -A -c "SELECT COUNT(*) FROM tb_pegawai WHERE deleted_at IS NULL;")
echo "✅ [RESTORE] Sukses! Jumlah Pegawai Terverifikasi: ${COUNT} orang."
