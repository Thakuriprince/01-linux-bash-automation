#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
APP_DIR="/opt/devops-app"
apt-get update
apt-get install -y python3 python3-venv curl procps cron
id devopsapp >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin devopsapp
mkdir -p "$APP_DIR"
install -m 644 app.py requirements.txt devops-app.service "$APP_DIR/"
install -m 755 health-check.sh backup.sh "$APP_DIR/"
python3 -m venv "$APP_DIR/venv"
"$APP_DIR/venv/bin/pip" install -r "$APP_DIR/requirements.txt"
install -m 644 devops-app.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable devops-app.service
systemctl restart devops-app.service
echo "Application deployment completed."
