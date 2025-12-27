# Pre-Deployment Checklist

## Device Preparation
- [ ] Measure available RAM: `free -h`
- [ ] Check CPU cores: `nproc`
- [ ] Verify storage speed: `dd if=/dev/zero of=test bs=1M count=1000 oflag=direct`
- [ ] Monitor temperature baseline: `cat /sys/class/thermal/thermal_zone0/temp`

## Configuration
- [ ] Selected correct device profile
- [ ] Changed all default passwords
- [ ] Verified DATA_PATH exists and has space
- [ ] Set TIMEZONE correctly
- [ ] Reviewed INNODB_FLUSH_LOG_TRXCOMMIT (1=safe, 2=fast)

## Generated Files
- [ ] Ran `./generate.sh` successfully
- [ ] Reviewed `config/my.cnf` - buffer pool size reasonable?
- [ ] Checked `docker-compose.yml` - memory limits correct?
- [ ] Read `DEPLOYMENT-INFO.md`

## Storage
- [ ] Storage path mounted: `df -h ${DATA_PATH}`
- [ ] Sufficient free space (10GB+ recommended)
- [ ] Write permissions: `touch ${DATA_PATH}/test && rm ${DATA_PATH}/test`

## Deployment
- [ ] `docker-compose up -d` successful
- [ ] Container started: `docker ps`
- [ ] Health check passing: `docker inspect erpnext_mariadb | grep Health`
- [ ] Can connect: `mysql -h 127.0.0.1 -u${DB_USER} -p`

## Post-Deployment
- [ ] Monitor memory: `docker stats --no-stream`
- [ ] Check slow queries: `docker exec erpnext_mariadb tail /var/log/mysql/slow.log`
- [ ] Verify buffer pool usage: Query `SHOW STATUS LIKE 'Innodb_buffer_pool%';`
- [ ] Setup automated backups
- [ ] Document in DEPLOYMENT-INFO.md

## Load Testing
- [ ] Run sample queries and measure response time
- [ ] Monitor during peak usage
- [ ] Check for OOM kills: `dmesg | grep -i killed`
- [ ] Verify no disk I/O bottleneck: `iostat -x 5`
