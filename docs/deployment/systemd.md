# Systemd Deployment

Run your Telegram bot as a systemd service on Linux servers.

## Service File

Create `/etc/systemd/system/telegram-bot.service`:

```ini
[Unit]
Description=Telegram Bot
After=network.target

[Service]
Type=simple
User=bot
Group=bot
WorkingDirectory=/opt/telegram-bot

Environment="TELEGRAM_BOT_TOKEN=your-token-here"
EnvironmentFile=-/etc/telegram-bot/env

ExecStart=/usr/local/bin/sbcl --load /opt/telegram-bot/run.lisp
ExecReload=/bin/kill -HUP $MAINPID

Restart=always
RestartSec=5

# Graceful shutdown
TimeoutStopSec=30
KillSignal=SIGTERM

# Security hardening
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=/var/lib/telegram-bot

# Logging
StandardOutput=journal
StandardError=journal
SyslogIdentifier=telegram-bot

[Install]
WantedBy=multi-user.target
```

## run.lisp

```lisp
(require :asdf)

;; Add to ASDF registry
(push #p"/opt/telegram-bot/" asdf:*central-registry*)
(asdf:load-system :tg)

(defpackage :bot
  (:use :cl))

(in-package :bot)

(defvar *ctx* nil)
(defvar *router* (tg.api:command-router))

(tg.api:defcommand (*router* "start") (ctx msg args)
  (tg.api:reply ctx msg "Bot is running."))

(defun handle-update (ctx update)
  (handler-case
      (when-let ((msg (tg.types:update-message update)))
        (tg.api:route-message *router* ctx msg))
    (error (e)
      (format *error-output* "~a~%" e))))

(defun main ()
  (setf *ctx*
    (tg.api:make-production-context
      :token (uiop:getenv "TELEGRAM_BOT_TOKEN")
      :rate-limit 30))
  
  ;; Graceful shutdown on SIGTERM
  (tg.api:install-shutdown-handler *ctx*)
  
  (format t "Bot started: ~a~%" (tg.api:get-me *ctx*))
  (force-output)
  
  ;; Run with checkpointing
  (tg.api:run-production-bot *ctx* #'handle-update
    :checkpoint-file "/var/lib/telegram-bot/offset.txt"))

(main)
```

## Setup

### 1. Create User

```bash
sudo useradd -r -s /bin/false bot
```

### 2. Create Directories

```bash
sudo mkdir -p /opt/telegram-bot
sudo mkdir -p /var/lib/telegram-bot
sudo mkdir -p /etc/telegram-bot

sudo chown bot:bot /opt/telegram-bot
sudo chown bot:bot /var/lib/telegram-bot
sudo chown bot:bot /etc/telegram-bot
```

### 3. Deploy Code

```bash
sudo cp -r /path/to/your/bot/* /opt/telegram-bot/
sudo chown -R bot:bot /opt/telegram-bot
```

### 4. Environment File

Create `/etc/telegram-bot/env`:

```bash
TELEGRAM_BOT_TOKEN=123456789:ABCdefGHIjklMNOpqrsTUVwxyz
```

Secure it:

```bash
sudo chmod 600 /etc/telegram-bot/env
sudo chown bot:bot /etc/telegram-bot/env
```

### 5. Enable Service

```bash
sudo systemctl daemon-reload
sudo systemctl enable telegram-bot
sudo systemctl start telegram-bot
```

## Management Commands

```bash
# Start
sudo systemctl start telegram-bot

# Stop (graceful)
sudo systemctl stop telegram-bot

# Restart
sudo systemctl restart telegram-bot

# Status
sudo systemctl status telegram-bot

# View logs
journalctl -u telegram-bot -f

# View recent logs
journalctl -u telegram-bot --since "1 hour ago"
```

## Log Rotation

Journald handles log rotation automatically. Configure limits in `/etc/systemd/journald.conf`:

```ini
[Journal]
SystemMaxUse=500M
MaxFileSec=1week
```

For file-based logging, create `/etc/logrotate.d/telegram-bot`:

```
/var/log/telegram-bot/*.log {
    daily
    rotate 7
    compress
    delaycompress
    missingok
    notifempty
    create 0640 bot bot
    postrotate
        systemctl reload telegram-bot
    endscript
}
```

## Health Check Integration

Add a health check timer:

`/etc/systemd/system/telegram-bot-health.service`:

```ini
[Unit]
Description=Telegram Bot Health Check
After=telegram-bot.service

[Service]
Type=oneshot
ExecStart=/usr/bin/curl -sf http://localhost:8080/health
```

`/etc/systemd/system/telegram-bot-health.timer`:

```ini
[Unit]
Description=Run Telegram Bot Health Check

[Timer]
OnBootSec=1min
OnUnitActiveSec=1min

[Install]
WantedBy=timers.target
```

Enable:

```bash
sudo systemctl enable telegram-bot-health.timer
sudo systemctl start telegram-bot-health.timer
```

## Multiple Instances

For multiple bots, use template units.

`/etc/systemd/system/telegram-bot@.service`:

```ini
[Unit]
Description=Telegram Bot %i
After=network.target

[Service]
Type=simple
User=bot
WorkingDirectory=/opt/telegram-bot-%i
EnvironmentFile=/etc/telegram-bot/%i.env
ExecStart=/usr/local/bin/sbcl --load /opt/telegram-bot-%i/run.lisp
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
```

Usage:

```bash
# Create instance directories
sudo mkdir /opt/telegram-bot-prod
sudo mkdir /opt/telegram-bot-staging

# Create env files
echo "TELEGRAM_BOT_TOKEN=prod-token" | sudo tee /etc/telegram-bot/prod.env
echo "TELEGRAM_BOT_TOKEN=staging-token" | sudo tee /etc/telegram-bot/staging.env

# Enable instances
sudo systemctl enable telegram-bot@prod
sudo systemctl enable telegram-bot@staging

# Start
sudo systemctl start telegram-bot@prod
sudo systemctl start telegram-bot@staging
```

## Deployment Script

`/opt/telegram-bot/deploy.sh`:

```bash
#!/bin/bash
set -e

BOT_DIR="/opt/telegram-bot"
BACKUP_DIR="/var/backups/telegram-bot"

# Backup current version
timestamp=$(date +%Y%m%d_%H%M%S)
mkdir -p "$BACKUP_DIR"
tar -czf "$BACKUP_DIR/backup_$timestamp.tar.gz" -C "$BOT_DIR" .

# Stop bot
systemctl stop telegram-bot

# Deploy new version
cd "$BOT_DIR"
git pull origin main

# Clear FASL cache
rm -rf ~/.cache/common-lisp/

# Start bot
systemctl start telegram-bot

# Verify
sleep 5
if systemctl is-active telegram-bot > /dev/null; then
    echo "Deployment successful"
else
    echo "Deployment failed, rolling back..."
    tar -xzf "$BACKUP_DIR/backup_$timestamp.tar.gz" -C "$BOT_DIR"
    systemctl start telegram-bot
    exit 1
fi
```

## Security

### Minimal Privileges

```ini
[Service]
# Drop capabilities
CapabilityBoundingSet=
AmbientCapabilities=

# Network access only
RestrictAddressFamilies=AF_INET AF_INET6

# No real-time scheduling
RestrictRealtime=true

# No kernel module loading
ProtectKernelModules=true

# No kernel tuning
ProtectKernelTunables=true

# No control groups
ProtectControlGroups=true
```

### Resource Limits

```ini
[Service]
MemoryMax=256M
CPUQuota=50%
TasksMax=50
```

## Troubleshooting

```bash
# Check if service is running
systemctl is-active telegram-bot

# Check recent failures
systemctl --failed

# View full log output
journalctl -u telegram-bot -n 100 --no-pager

# Check for SBCL crashes
dmesg | grep sbcl
```
