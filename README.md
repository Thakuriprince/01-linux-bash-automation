# Linux Server Setup and Bash Automation

One Bash script turns a fresh Ubuntu 24.04 server into a running FastAPI application, with health checks every five minutes and compressed backups.

**Stack:** Bash, systemd, cron, Python, FastAPI, Ubuntu 24.04, AWS EC2

## Project overview and architecture

### What it does

- **Application:** a small FastAPI service with two endpoints. `/` returns a message and `/health` reports whether the app is responding.
- **Deployment:** `setup.sh` installs the packages, creates the service account, copies the files, builds the Python environment and starts the service. It is written to be safe to run again after a change.
- **Monitoring:** `health-check.sh` tests the `/health` endpoint and records CPU, memory and disk use.
- **Backups:** `backup.sh` creates a timestamped archive and deletes archives older than seven days.

### Architecture

```mermaid
flowchart TD
  G["GitHub repository<br/>source code"] -->|git clone| S
  subgraph U["Ubuntu 24.04 server (AWS EC2)"]
    S["setup.sh"] -->|installs and starts| D["systemd service"]
    D -->|runs and restarts| F["FastAPI app<br/>127.0.0.1:8000"]
    C["cron<br/>every 5 minutes"] -->|runs| H["health-check.sh"]
    H -->|GET /health| F
    H -->|one line per check| L["system log"]
    B["backup.sh<br/>run by adminstrator"] -->|archives app files| V["/var/backups/devops-app"]
  end
```

Everything except GitHub runs on one Ubuntu server.

### Why systemd

Running the app from a terminal would stop it when the session closes. systemd runs it in the background, starts it at boot, restarts it if it crashes and keeps its logs in one place.

### Why a dedicated service account

The app runs as `devopsapp`, not `root`. That account has no login shell and no home directory, and it doesn't own the application files. If someone exploited the app, they would get a restricted account instead of control of the server. Only `setup.sh` and `backup.sh` need root.

### Project files

| File | Purpose |
|---|---|
| `app.py` | FastAPI application |
| `requirements.txt` | Python packages |
| `setup.sh` | Installs and deploys everything |
| `devops-app.service` | systemd service definition |
| `health-check.sh` | Checks the app and system usage |
| `backup.sh` | Creates and rotates backups |

## Installation and operations

### Requirements

- Ubuntu 24.04 with systemd
- A user with `sudo` access
- Internet access to download packages

### Deploy

```bash
git clone https://github.com/Thakuriprince/01-linux-bash-automation.git
cd 01-linux-bash-automation
sudo ./setup.sh
```

Confirm that it works:

```bash
systemctl status devops-app --no-pager
curl http://127.0.0.1:8000/
curl http://127.0.0.1:8000/health
```

Expected responses:

```text
{"message":"DevOps application running"}
{"status":"healthy"}
```

### Manage the service

```bash
sudo systemctl restart devops-app
sudo systemctl stop devops-app
sudo journalctl -u devops-app -n 30 --no-pager
```

### Run a health check

```bash
/opt/devops-app/health-check.sh
echo $?
```

Example output:

```text
2026-12-26T10:30:00+00:00 APP=UP CPU=4% MEMORY=32% DISK=18%
0
```

| Exit code | Meaning |
|---|---|
| 0 | The application responded |
| 1 | The application is down or took longer than 5 seconds |

### Schedule health checks

Open the crontab with `crontab -e` and add this line:

```text
*/5 * * * * /opt/devops-app/health-check.sh 2>&1 | logger -t devops-health
```

Read the results:

```bash
sudo journalctl -t devops-health --since "10 minutes ago" --no-pager
```

### Back up and restore

Create a backup and list the archives:

```bash
sudo /opt/devops-app/backup.sh
sudo ls -lh /var/backups/devops-app/
```

The archive leaves out the Python environment because `requirements.txt` can rebuild it.

Extract the newest backup to a temporary folder and compare it with the live file:

```bash
LATEST=$(sudo find /var/backups/devops-app -name 'app-*.tar.gz' | sort | tail -n 1)
mkdir -p /tmp/restore-test
sudo tar -xzf "$LATEST" -C /tmp/restore-test
sudo diff /opt/devops-app/app.py /tmp/restore-test/app.py && echo "Backup matches"
```

## Testing and troubleshooting

### Tests

| Test | Command | Expected result |
|---|---|---|
| Script quality | `shellcheck setup.sh health-check.sh backup.sh` | No output |
| Service running | `systemctl is-active devops-app` | `active` |
| Healthy app | `/opt/devops-app/health-check.sh; echo $?` | `APP=UP`, exit code 0 |
| Failed app | Stop the service, then run the health check | `APP=DOWN`, exit code 1 |
| Recovery | Start the service, then run the health check | `APP=UP`, exit code 0 |
| Backup contents | `sudo find /var/backups/devops-app -name '*.tar.gz' -exec tar -tzf {} \;` | Five project files per archive |

