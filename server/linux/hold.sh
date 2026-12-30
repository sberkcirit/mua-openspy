#!/bin/bash
set -eu
cd "${MUA_DIR:-/opt/mua}"
systemctl start docker
ip=$(hostname -I | cut -d' ' -f1)
sed -i -E "s/([0-9]+\.){3}[0-9]+:([0-9]+):([0-9]+)/${ip}:\2:\3/g" compose.yaml
docker compose up -d mysql mongo redis rabbit core-web qr natneg GP SM peerchat serverbrowsing
docker compose ps --format 'table {{.Service}} {{.Status}}'
exec docker compose wait qr natneg GP SM peerchat serverbrowsing
