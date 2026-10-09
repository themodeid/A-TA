#!/bin/sh
set -e

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BACKUP_DIR="${PROJECT_ROOT}/backups"
mkdir -p "${BACKUP_DIR}"

CONTAINER_NAME="ta-postgres-prod"
if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
  CONTAINER_NAME="postgres-TADB"
fi

DB_USER="${POSTGRES_USER:-postgres}"
DB_NAME="${POSTGRES_DB:-TADB}"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
OUTPUT_FILE="${BACKUP_DIR}/ta_payroll_backup_${TIMESTAMP}.sql.gz"

echo "🔄 [BACKUP] Memulai pencadangan dari ${CONTAINER_NAME}..."
docker exec -i "${CONTAINER_NAME}" pg_dump -U "${DB_USER}" -d "${DB_NAME}" --clean --if-exists --no-owner --no-privileges | gzip > "${OUTPUT_FILE}"

echo "✅ [BACKUP] Selesai: ${OUTPUT_FILE} ($(du -h "${OUTPUT_FILE}" | cut -f1))"
