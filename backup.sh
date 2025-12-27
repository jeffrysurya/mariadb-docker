#!/bin/bash
set -euo pipefail

BACKUP_DIR="./backups"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_NAME="erpnext-mariadb-${TIMESTAMP}"

# Load env
if [ -f .env ]; then
    source .env
else
    echo "ERROR: .env not found"
    exit 1
fi

echo "=== ERPNext MariaDB Backup ==="
echo "Timestamp: ${TIMESTAMP}"

# Create backup directory
mkdir -p "${BACKUP_DIR}"

# Dump database
echo "Dumping database..."
docker exec erpnext_mariadb mysqldump \
    -uroot -p"${DB_ROOT_PASSWORD}" \
    --all-databases \
    --single-transaction \
    --quick \
    --lock-tables=false \
    --routines \
    --triggers \
    --events \
    | gzip > "${BACKUP_DIR}/${BACKUP_NAME}.sql.gz"

# Backup configs
echo "Backing up configs..."
tar -czf "${BACKUP_DIR}/${BACKUP_NAME}-configs.tar.gz" \
    .env \
    docker-compose.yml \
    config/my.cnf \
    2>/dev/null || true

# Cleanup old backups (keep last 7)
echo "Cleaning old backups (keeping last 7)..."
ls -t "${BACKUP_DIR}"/*.sql.gz 2>/dev/null | tail -n +8 | xargs -r rm

# Summary
BACKUP_SIZE=$(du -h "${BACKUP_DIR}/${BACKUP_NAME}.sql.gz" | cut -f1)
echo "✓ Backup complete: ${BACKUP_NAME}.sql.gz (${BACKUP_SIZE})"
echo "Location: ${BACKUP_DIR}/"
