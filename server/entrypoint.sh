#!/bin/bash
set -e

# Mounted volumes can override image-time ownership and directories.
mkdir -p /data/chat-inbox /data/chat-archive /data/chat-repo
chown nginx:nginx /data/chat-inbox /data/chat-archive

# Generate htpasswd from env
if [ -n "$WEBDAV_USER" ] && [ -n "$WEBDAV_PASS" ]; then
    htpasswd -bc /etc/nginx/htpasswd.chatexport "$WEBDAV_USER" "$WEBDAV_PASS"
    echo "[entrypoint] Created htpasswd for user: $WEBDAV_USER"
else
    echo "[entrypoint] WARNING: WEBDAV_USER/WEBDAV_PASS not set, using default"
    htpasswd -bc /etc/nginx/htpasswd.chatexport chatexport chatexport
fi

# Configure git
if [ -n "$GITHUB_USER" ]; then
    git config --global user.name "$GITHUB_USER"
    git config --global user.email "${GITHUB_USER}@users.noreply.github.com"
    git config --global credential.helper store
fi

# Export env vars for cron jobs
env | grep -E '^(GITHUB_|CHAT_EXPORT_)' > /etc/environment.chatexport 2>/dev/null || true

# Start cron
crond -b -l 2

# Start nginx in foreground
echo "[entrypoint] Starting nginx..."
exec nginx -g 'daemon off;'
