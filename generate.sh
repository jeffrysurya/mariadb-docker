#!/bin/bash
set -euo pipefail

echo "=========================================="
echo "ERPNext MariaDB Configuration Generator"
echo "=========================================="

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check dependencies
command -v envsubst >/dev/null 2>&1 || {
    echo -e "${RED}ERROR: envsubst not found. Install: apt install gettext-base${NC}"
    exit 1
}

# Check for .env
if [ ! -f .env ]; then
    echo -e "${RED}ERROR: .env file not found${NC}"
    echo ""
    echo "Quick start:"
    echo "  1. Copy a device profile:"
    echo "     cp device-profiles/s905x4-2gb.env .env"
    echo ""
    echo "  2. Edit .env and set passwords:"
    echo "     nano .env"
    echo ""
    echo "  3. Run this script again"
    exit 1
fi

# Load environment
set -a
source .env
set +a

# Validate required variables
REQUIRED_VARS=(
    "DEVICE_NAME"
    "MEMORY_LIMIT"
    "CPU_LIMIT"
    "INNODB_BUFFER_POOL_SIZE"
    "DB_ROOT_PASSWORD"
    "DB_PASSWORD"
)

MISSING_VARS=()
for var in "${REQUIRED_VARS[@]}"; do
    if [ -z "${!var:-}" ]; then
        MISSING_VARS+=("$var")
    fi
done

if [ ${#MISSING_VARS[@]} -ne 0 ]; then
    echo -e "${RED}ERROR: Missing required variables:${NC}"
    printf '%s\n' "${MISSING_VARS[@]}"
    echo ""
    echo "Make sure you sourced a device profile in .env or set all variables manually"
    exit 1
fi

# Validate passwords
if [[ "$DB_ROOT_PASSWORD" == *"ChangeMe"* ]] || [[ "$DB_PASSWORD" == *"ChangeMe"* ]]; then
    echo -e "${YELLOW}WARNING: Default passwords detected!${NC}"
    read -p "Continue anyway? (y/N) " -n 1 -r
    echo
    [[ ! $REPLY =~ ^[Yy]$ ]] && exit 1
fi

# Create directories
echo "Creating directory structure..."
mkdir -p config logs/mysql backups init

# Extract memory value for calculations
MEMORY_MB=$(echo "$MEMORY_LIMIT" | sed 's/[^0-9]//g')
BUFFER_POOL_MB=$(echo "$INNODB_BUFFER_POOL_SIZE" | sed 's/[^0-9]//g')

# Validate buffer pool size
if [ "$BUFFER_POOL_MB" -gt "$MEMORY_MB" ]; then
    echo -e "${RED}ERROR: innodb_buffer_pool_size ($INNODB_BUFFER_POOL_SIZE) > memory_limit ($MEMORY_LIMIT)${NC}"
    exit 1
fi

# Calculate percentages
BUFFER_POOL_PCT=$((BUFFER_POOL_MB * 100 / MEMORY_MB))
if [ "$BUFFER_POOL_PCT" -gt 70 ]; then
    echo -e "${YELLOW}WARNING: Buffer pool is ${BUFFER_POOL_PCT}% of memory limit (recommended: 50-70%)${NC}"
fi

# Generate timestamp
export GENERATED_AT=$(date -u +"%Y-%m-%d %H:%M:%S UTC")

# Generate docker-compose.yml
echo "Generating docker-compose.yml for ${DEVICE_NAME}..."
envsubst < docker-compose.template > docker-compose.yml
echo -e "${GREEN}✓ docker-compose.yml generated${NC}"

# Generate my.cnf
echo "Generating MariaDB configuration..."
envsubst < config/my.cnf.template > config/my.cnf
echo -e "${GREEN}✓ config/my.cnf generated${NC}"

# Create init script
cat > init/01-erpnext-setup.sql <<EOF
-- Generated for: ${DEVICE_NAME}
-- Profile: ${DEVICE_PROFILE:-custom}
-- Generated: ${GENERATED_AT}

CREATE USER IF NOT EXISTS 'monitor'@'%' IDENTIFIED BY 'MonitorPass123';
GRANT PROCESS, REPLICATION CLIENT ON *.* TO 'monitor'@'%';

SET GLOBAL innodb_stats_auto_recalc = 1;
SET GLOBAL innodb_stats_persistent = 1;
SET GLOBAL innodb_stats_persistent_sample_pages = 20;

FLUSH PRIVILEGES;
EOF

echo -e "${GREEN}✓ init/01-erpnext-setup.sql generated${NC}"

# Summary
echo ""
echo "=========================================="
echo "Configuration Summary"
echo "=========================================="
echo "Device: ${DEVICE_NAME}"
echo "Profile: ${DEVICE_PROFILE:-custom}"
echo "Platform: ${PLATFORM:-arm64}"
echo "Environment: ${ENVIRONMENT:-development}"
echo ""
echo "Resources:"
echo "  Memory Limit: ${MEMORY_LIMIT}"
echo "  CPU Limit: ${CPU_LIMIT} cores"
echo "  InnoDB Buffer Pool: ${INNODB_BUFFER_POOL_SIZE} (${BUFFER_POOL_PCT}%)"
echo "  Max Connections: ${MYSQL_MAX_CONNECTIONS}"
echo ""
echo "Storage:"
echo "  MariaDB Data: ${DATA_PATH:-/mnt/usb3/mariadb_data}"
echo "  Redis Data: ${REDIS_DATA_PATH:-/mnt/usb3/redis_data}"
echo ""

# Verify data paths exist
if [ ! -d "$(dirname "${DATA_PATH}")" ]; then
    echo -e "${RED}WARNING: Data path parent directory does not exist: $(dirname "${DATA_PATH}")${NC}"
    echo "You need to create it or update DATA_PATH in .env"
fi

# Create README for this deployment
cat > DEPLOYMENT-INFO.md <<EOF
# Deployment Information

**Generated:** ${GENERATED_AT}  
**Device:** ${DEVICE_NAME}  
**Profile:** ${DEVICE_PROFILE:-custom}  

## Resource Allocation

| Component | Memory | CPU |
|-----------|--------|-----|
| MariaDB | ${MEMORY_LIMIT} | ${CPU_LIMIT} |
| Redis | ${REDIS_MEMORY_LIMIT} | ${REDIS_CPU_LIMIT} |

## MariaDB Configuration

- **Buffer Pool:** ${INNODB_BUFFER_POOL_SIZE} (${BUFFER_POOL_PCT}% of memory)
- **Max Connections:** ${MYSQL_MAX_CONNECTIONS}
- **I/O Capacity:** ${INNODB_IO_CAPACITY} / ${INNODB_IO_CAPACITY_MAX}
- **Durability:** innodb_flush_log_at_trx_commit=${INNODB_FLUSH_LOG_TRXCOMMIT}

## Next Steps

1. Verify storage paths exist:
   \`\`\`bash
   mkdir -p ${DATA_PATH}
   mkdir -p ${REDIS_DATA_PATH}
   \`\`\`

2. Start services:
   \`\`\`bash
   docker-compose up -d
   \`\`\`

3. Monitor startup:
   \`\`\`bash
   docker-compose logs -f mariadb
   \`\`\`

4. Test connection:
   \`\`\`bash
   mysql -h 127.0.0.1 -u${DB_USER} -p
   \`\`\`

## Files Generated

- \`docker-compose.yml\` - Main compose file
- \`config/my.cnf\` - MariaDB configuration
- \`init/01-erpnext-setup.sql\` - Init script
EOF

echo -e "${GREEN}✓ DEPLOYMENT-INFO.md generated${NC}"
echo ""
echo "=========================================="
echo "Next Steps:"
echo "=========================================="
echo "1. Create storage directories:"
echo "   mkdir -p ${DATA_PATH}"
echo "   mkdir -p ${REDIS_DATA_PATH}"
echo ""
echo "2. Start services:"
echo "   docker-compose up -d"
echo ""
echo "3. Monitor logs:"
echo "   docker-compose logs -f mariadb"
echo ""
echo "4. Check status:"
echo "   docker stats ${CONTAINER_NAME}"
echo ""
