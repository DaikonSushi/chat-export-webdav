#!/bin/bash
# Chat Export WebDAV - Fedora Server Setup
# Run as root on your Fedora server

set -euo pipefail

DOMAIN="webdav.daikonsushi.me"
WEBDAV_USER="chatexport"
INBOX_DIR="/data/chat-inbox"
ARCHIVE_DIR="/data/chat-archive"
SCRIPT_DIR="/opt/chat-export"

echo "=== Chat Export WebDAV Setup ==="

# 1. Install packages
echo "[1/7] Installing packages..."
dnf install -y nginx nginx-mod-http-dav-ext certbot python3-certbot-nginx httpd-tools git

# 2. Create directories
echo "[2/7] Creating directories..."
mkdir -p "$INBOX_DIR" "$ARCHIVE_DIR" "$SCRIPT_DIR"
chown nginx:nginx "$INBOX_DIR" "$ARCHIVE_DIR"
chmod 755 "$INBOX_DIR" "$ARCHIVE_DIR"

# 3. Create htpasswd
echo "[3/7] Creating WebDAV user..."
echo "Set password for WebDAV user '$WEBDAV_USER':"
htpasswd -c /etc/nginx/htpasswd.chatexport "$WEBDAV_USER"

# 4. Deploy nginx config
echo "[4/7] Deploying nginx config..."
cp "$(dirname "$0")/nginx-webdav.conf" /etc/nginx/conf.d/webdav.conf

# Test nginx config (will fail on SSL certs not yet existing, that's ok)
echo "Note: nginx config test may warn about missing SSL certs - run certbot next."

# 5. Deploy dedup script
echo "[5/7] Setting up dedup cron..."
cp "$(dirname "$0")/dedup-archive.sh" "$SCRIPT_DIR/dedup-archive.sh"
chmod +x "$SCRIPT_DIR/dedup-archive.sh"

# Add cron job
CRON_LINE="0 * * * * $SCRIPT_DIR/dedup-archive.sh >> /var/log/chat-export-dedup.log 2>&1"
(crontab -l 2>/dev/null | grep -v "dedup-archive"; echo "$CRON_LINE") | crontab -

# 6. Deploy GitHub sync script
echo "[6/7] Setting up GitHub sync..."
cp "$(dirname "$0")/sync-to-github.sh" "$SCRIPT_DIR/sync-to-github.sh"
chmod +x "$SCRIPT_DIR/sync-to-github.sh"

# Create env config file
ENV_FILE="/etc/chat-export.env"
if [ ! -f "$ENV_FILE" ]; then
    cat > "$ENV_FILE" <<'EOF'
# GitHub fine-grained PAT config
CHAT_EXPORT_GITHUB_USER=your-github-username
CHAT_EXPORT_GITHUB_TOKEN=github_pat_xxxx
CHAT_EXPORT_GITHUB_REPO=your-username/chat-records
EOF
    chmod 600 "$ENV_FILE"
    echo "  Created $ENV_FILE - edit it with your GitHub credentials"
fi

# Add sync cron job (runs 15 min after dedup)
SYNC_CRON="15 * * * * . /etc/chat-export.env && $SCRIPT_DIR/sync-to-github.sh >> /var/log/chat-export-sync.log 2>&1"
(crontab -l 2>/dev/null | grep -v "sync-to-github"; echo "$SYNC_CRON") | crontab -

# 7. Firewall
echo "[7/7] Opening firewall ports..."
firewall-cmd --permanent --add-service=http
firewall-cmd --permanent --add-service=https
firewall-cmd --reload

echo ""
echo "=== Setup Complete ==="
echo ""
echo "Next steps:"
echo "  1. Run certbot to get SSL certificate:"
echo "     certbot --nginx -d $DOMAIN"
echo ""
echo "  2. Start nginx:"
echo "     systemctl enable --now nginx"
echo ""
echo "  3. Test WebDAV:"
echo "     curl -u $WEBDAV_USER:PASSWORD -T test.txt https://$DOMAIN/chat-inbox/test.txt"
echo ""
echo "  4. Update the Tampermonkey script with your password"
echo ""
echo "  5. Edit /etc/chat-export.env with your GitHub credentials:"
echo "     - CHAT_EXPORT_GITHUB_USER: your GitHub username"
echo "     - CHAT_EXPORT_GITHUB_TOKEN: fine-grained PAT (needs Contents read/write permission)"
echo "     - CHAT_EXPORT_GITHUB_REPO: owner/repo-name"
echo ""
