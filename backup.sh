#!/bin/bash
set -euo pipefail
DEST="/var/backups/devops-app"
STAMP=$(date -u +%Y%m%dT%H%M%SZ)
umask 077

mkdir -p "$DEST"
tar -czf "$DEST/app-$STAMP.tar.gz" -C /opt/devops-app \
    app.py requirements.txt devops-app.service health-check.sh backup.sh
find "$DEST" -maxdepth 1 -type f -name 'app-*.tar.gz' -mmin +10080 -delete
echo "Backup completed: $DEST/app-$STAMP.tar.gz"

