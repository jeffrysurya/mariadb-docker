# MariaDB - Multi-Device Deployment

Production-ready MariaDB setup for with device-specific optimization. Single configuration system that works across ARM SBCs (S905X4, RK3588) and x86 servers.

## Features

- ✅ **Multi-device support** - One repo, multiple device profiles
- ✅ **Environment-driven** - All tuning via `.env` file
- ✅ **Production-tested** - Settings based on real deployments
- ✅ **Resource-optimized** - Per-device memory/CPU/IO tuning
- ✅ **Auto-generation** - Configs generated from templates
- ⚡ **ARM-optimized** - Tested on S905X4, RK3588, Orange Pi

## Supported Devices

| Device            | RAM   | CPU        | Storage | Profile           |
| ----------------- | ----- | ---------- | ------- | ----------------- |
| S905X4 (AX810)    | 2GB   | 4-core ARM | USB 3.0 | `s905x4-2gb`      |
| S905X4 (upgraded) | 4GB   | 4-core ARM | USB 3.0 | `s905x4-4gb`      |
| RK3588            | 8GB   | 8-core ARM | NVMe    | `rk3588-8gb`      |
| x86 VPS/Server    | 16GB+ | 6+ cores   | NVMe    | `x86-server-16gb` |

## Quick Start

### 1. Clone/Download Repository

```bash
git clone https://github.com/jeffrysurya/mariadb-docker.git
cd mariadb-docker
```

### 2. Choose Device Profile

```bash
# For S905X4 2GB device
cp device-profiles/s905x4-2gb.env .env

# For S905X4 4GB device
cp device-profiles/s905x4-4gb.env .env

# For RK3588 8GB device
cp device-profiles/rk3588-8gb.env .env

# For x86 Production Server
cp device-profiles/x86-server-16gb.env .env
```

### 3. Configure Credentials

```bash
nano .env
```

**CRITICAL: Change these passwords:**

```bash
DB_ROOT_PASSWORD="your-secure-root-password"
DB_PASSWORD="your-secure-user-password"
```

**Update storage paths if needed:**

```bash
DATA_PATH="/mnt/usb3/mariadb_data"  # Change to your mount point
REDIS_DATA_PATH="/mnt/usb3/redis_data"
```

### 4. Generate Configurations

```bash
chmod +x generate.sh
./generate.sh
```

This generates:

- `docker-compose.yml` - Configured for your device
- `config/my.cnf` - MariaDB settings optimized for your RAM/CPU
- `init/01--setup.sql` - Initial database setup
- `DEPLOYMENT-INFO.md` - Deployment documentation

### 5. Create Storage Directories

```bash
# Update path based on your .env DATA_PATH
sudo mkdir -p /mnt/usb3/mariadb_data
sudo mkdir -p /mnt/usb3/redis_data

# Set permissions
sudo chown -R 999:999 /mnt/usb3/mariadb_data  # mysql user in container
```

### 6. Deploy

```bash
docker-compose up -d
```

### 7. Monitor Startup

```bash
# Watch logs (wait for "ready for connections")
docker-compose logs -f mariadb

# Check resource usage
docker stats _mariadb _redis

# Monitor script
chmod +x monitor.sh
./monitor.sh
```

### 8. Test Connection

```bash
# From host
mysql -h 127.0.0.1 -u_f8d4e1c4d8c7c3a3 -p

# Inside container
docker exec -it _mariadb mysql -uroot -p
```

## Configuration Details

### Memory Allocation Strategy

Each profile allocates memory based on total device RAM:

| Device | Total RAM | MariaDB       | Redis        | OS/Other     |
| ------ | --------- | ------------- | ------------ | ------------ |
| 2GB    | 2048MB    | 1200MB (60%)  | 300MB (15%)  | 548MB (25%)  |
| 4GB    | 4096MB    | 2400MB (58%)  | 600MB (15%)  | 1096MB (27%) |
| 8GB    | 8192MB    | 5000MB (61%)  | 1200MB (15%) | 1992MB (24%) |
| 16GB   | 16384MB   | 12000MB (73%) | 2400MB (15%) | 1984MB (12%) |

### InnoDB Buffer Pool Sizing

Critical setting - determines query performance:

```bash
# 2GB device
INNODB_BUFFER_POOL_SIZE="768M"   # 64% of MariaDB allocation

# 4GB device
INNODB_BUFFER_POOL_SIZE="1536M"  # 64% of MariaDB allocation

# 8GB device
INNODB_BUFFER_POOL_SIZE="3200M"  # 64% of MariaDB allocation

# 16GB device
INNODB_BUFFER_POOL_SIZE="8G"     # 67% of MariaDB allocation
```

### I/O Optimization

Settings tuned for storage type:

**USB 3.0 / eMMC (2-4GB devices):**

```bash
INNODB_IO_CAPACITY="200-400"
INNODB_READ_IO_THREADS="2-4"
INNODB_WRITE_IO_THREADS="2-4"
```

**NVMe SSD (8GB+ devices):**

```bash
INNODB_IO_CAPACITY="2000"
INNODB_READ_IO_THREADS="8"
INNODB_WRITE_IO_THREADS="8"
```

## Switching Devices

Moving from one device to another:

```bash
# 1. Backup current data
docker-compose exec mariadb mysqldump -uroot -p${DB_ROOT_PASSWORD} \
  --all-databases --single-transaction > backup-$(date +%Y%m%d).sql

# 2. Stop services
docker-compose down

# 3. Switch profile
cp device-profiles/new-device.env .env
nano .env  # Update passwords, paths

# 4. Regenerate configs
./generate.sh

# 5. Start with new settings
docker-compose up -d

# 6. Restore data (if needed)
cat backup-20241227.sql | docker exec -i _mariadb mysql -uroot -p
```

## Management Scripts

### `generate.sh`

Generates config files from templates based on `.env`

### `monitor.sh`

Real-time monitoring dashboard showing:

- Container resource usage
- Database connections/queries
- Storage I/O
- CPU temperature
- Recent slow queries

### `backup.sh`

Automated backup script creating:

- Full database dump
- Config file backup
- Compressed archive with timestamp

## Troubleshooting

### Container Won't Start

```bash
# Check logs
docker-compose logs mariadb

# Check memory limits
docker inspect _mariadb | grep -i memory

# Fix permissions
sudo chown -R 999:999 /mnt/usb3/mariadb_data
```

### Performance Issues

```bash
# Check resource usage
docker stats --no-stream

# Check slow queries
docker exec _mariadb tail -f /var/log/mysql/slow.log

# Monitor I/O
iostat -x 5
```

### Out of Memory

```bash
# Check for OOM kills
dmesg | grep -i "killed process"

# Reduce buffer pool in .env
INNODB_BUFFER_POOL_SIZE="512M"  # Reduce from 768M

# Regenerate and restart
./generate.sh
docker-compose down && docker-compose up -d
```

## Integration

### Bench Configuration

**sites/common_site_config.json:**

```json
{
  "db_host": "172.29.0.2",
  "db_port": 3306,
  "redis_cache": "redis://172.29.0.3:6379",
  "redis_queue": "redis://172.29.0.3:6379",
  "redis_socketio": "redis://172.29.0.3:6379"
}
```

**sites/your_site/site_config.json:**

```json
{
  "db_name": "_f8d4e1c4d8c7c3a3",
  "db_password": "your_db_password_from_env"
}
```

## License

MIT License - see LICENSE file

## Contributing

PRs welcome! Especially:

- New device profiles
- Performance optimizations
- Bug fixes
