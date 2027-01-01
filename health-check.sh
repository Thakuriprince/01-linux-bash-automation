#!/bin/bash
set -euo pipefail
URL="http://127.0.0.1:8000/health"
status="UP"
rc=0

if ! curl -fsS --max-time 5 "$URL" >/dev/null; then
    status="DOWN"
    rc=1
fi

cpu=$(vmstat 1 2 | tail -1 | awk '{print 100-$15}')
memory=$(awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2} END {printf "%.0f",100*(t-a)/t}' /proc/meminfo)
disk=$(df -P /opt/devops-app | awk 'NR==2 {print $5}')

echo "$(date -Is) APP=$status CPU=$cpu% MEMORY=$memory% DISK=$disk"
exit "$rc"
