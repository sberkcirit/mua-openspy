#!/bin/bash
set -eu
cd "${MUA_DIR:-/opt/mua}"
addr="$1"
redis() { docker compose exec -T redis redis-cli --raw "$@"; }
while docker compose ps --services --status running | grep -qx qr; do
    for key in $(redis --scan --pattern 'marvlegpc:*:' | grep -E '^marvlegpc:[0-9]+:$' || true); do
        if [ "$(redis HGET "$key" deleted)" = 0 ] && [ "$(redis HGET "${key}custkeys" localip1)" = "$addr" ]; then
            port=$(redis HGET "${key}custkeys" hostport)
            # A later heartbeat rewrites custkeys but not wan_ip, so check all of them.
            now="$(redis HMGET "$key" allow_unsolicited_udp wan_ip | tr "\n" " ")$(redis HMGET "${key}custkeys" localip0 publicip publicport | tr "\n" " ")"
            if [ "$port" = 5165 ] && [ "$now" != "1 $addr $addr $addr $port " ]; then
                redis HSET "$key" wan_ip "$addr" wan_port "$port" allow_unsolicited_udp 1 >/dev/null # direct connect: Tailscale needs no NAT negotiation
                redis HSET "${key}custkeys" localip0 "$addr" publicip "$addr" publicport "$port" >/dev/null
                echo "Published $key on $addr:$port"
            fi
        fi
    done
    sleep 3
done
