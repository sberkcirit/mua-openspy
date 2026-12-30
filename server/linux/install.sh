#!/bin/bash
# Runs inside the WSL distro: Docker, OpenSpy sources (pinned), configuration, first database import.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
dir=${MUA_DIR:-/opt/mua}
name=${MUA_PROJECT:-mua-private}
core=221c6a7931914362a04ffe6f374957eff2fe1bac
web=b2d071683466feb60146b5572a740a9b18a6f346
if [ ! -d /run/systemd/system ]; then
    printf '[boot]\nsystemd=true\n' > /etc/wsl.conf
    echo 'RESTART-NEEDED'; exit 3
fi
if ! docker compose version >/dev/null 2>&1; then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -q && apt-get install -yq ca-certificates curl
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" > /etc/apt/sources.list.d/docker.list
    apt-get update -q
    apt-get install -yq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi
python3 -c 'import yaml' 2>/dev/null || { apt-get update -q; apt-get install -yq python3-yaml; }
systemctl start docker
if [ ! -f "$dir/compose.yaml" ]; then
    src=$(mktemp -d); trap 'rm -rf "$src"' EXIT
    for x in "openspy-core $core" "openspy-web-backend $web"; do
        set -- $x
        mkdir "$src/$1"
        curl -fsSL "https://codeload.github.com/openspy/$1/tar.gz/$2" | tar xz --strip-components=1 -C "$src/$1"
    done
    python3 "$here/configure.py" "$src/openspy-core" "$src/openspy-web-backend" "$dir" "$name"
    chmod 700 "$dir"
fi
cd "$dir"
sql() { docker compose exec -T mysql sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -h127.0.0.1 -uroot -N' ; }
docker compose up -d mysql mongo redis rabbit core-web
for i in $(seq 90); do echo 'select 1' | sql >/dev/null 2>&1 && break; sleep 2; done
echo 'select 1' | sql >/dev/null
count() { echo "select count(*) from Gamemaster.games where gamename='marvlegpc'" | sql 2>/dev/null || echo 0; }
if [ "$(count)" = 0 ]; then
    for i in $(seq 60); do docker compose exec -T rabbit rabbitmq-diagnostics -q check_port_listener 15672 >/dev/null 2>&1 && break; sleep 2; done
    docker compose run --rm seeder
fi
[ "$(count)" != 0 ] || { echo 'Could not load the game list.'; exit 1; }
docker compose stop
echo 'SERVER-READY'
