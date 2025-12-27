#!/bin/bash

source .env 2>/dev/null || true

echo "=========================================="
echo "ERPNext MariaDB Monitoring"
echo "Device: ${DEVICE_NAME:-unknown}"
echo "=========================================="

# 1. Container stats
echo -e "\n=== Container Resources ==="
docker stats --no-stream erpnext_mariadb erpnext_redis 2>/dev/null || echo "Containers not running"

# 2. Database status
echo -e "\n=== Database Status ==="
docker exec erpnext_mariadb mysql -uroot -p"${DB_ROOT_PASSWORD}" -e "
    SELECT 
        'Uptime (hours)' as Metric,
        ROUND(VARIABLE_VALUE/3600, 2) as Value 
    FROM information_schema.GLOBAL_STATUS 
    WHERE VARIABLE_NAME='Uptime'
    UNION ALL
    SELECT 'Connections (current)', VARIABLE_VALUE 
    FROM information_schema.GLOBAL_STATUS 
    WHERE VARIABLE_NAME='Threads_connected'
    UNION ALL
    SELECT 'Slow Queries', VARIABLE_VALUE 
    FROM information_schema.GLOBAL_STATUS 
    WHERE VARIABLE_NAME='Slow_queries'
    UNION ALL
    SELECT 'Buffer Pool Usage (%)',
        ROUND(
            (SELECT VARIABLE_VALUE FROM information_schema.GLOBAL_STATUS 
             WHERE VARIABLE_NAME='Innodb_buffer_pool_bytes_data') / 
            (SELECT VARIABLE_VALUE FROM information_schema.GLOBAL_VARIABLES 
             WHERE VARIABLE_NAME='innodb_buffer_pool_size') * 100, 2
        );
" 2>/dev/null || echo "Cannot connect to database"

# 3. Storage I/O
echo -e "\n=== Storage I/O ==="
iostat -x 1 2 2>/dev/null | grep -A 5 "Device" || echo "iostat not available (install: apt install sysstat)"

# 4. Temperature
echo -e "\n=== CPU Temperature ==="
if [ -f /sys/class/thermal/thermal_zone0/temp ]; then
    TEMP=$(cat /sys/class/thermal/thermal_zone0/temp)
    echo "$((TEMP/1000))°C"
else
    echo "Temperature sensor not found"
fi

# 5. Recent slow queries
echo -e "\n=== Recent Slow Queries (last 5) ==="
docker exec erpnext_mariadb tail -n 50 /var/log/mysql/slow.log 2>/dev/null | grep -A 3 "Query_time" | tail -20 || echo "No slow queries"

echo -e "\n=========================================="
