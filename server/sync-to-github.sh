#!/bin/bash
# Chat Export - Sync archived chats to GitHub repository
# Uses fine-grained PAT for authentication
# Cron: runs after dedup-archive.sh, e.g. 15 * * * *

set -euo pipefail

# ==================== Config ====================
GITHUB_USER="${CHAT_EXPORT_GITHUB_USER:-your-username}"
GITHUB_TOKEN="${CHAT_EXPORT_GITHUB_TOKEN:-ghp_xxxx}"
GITHUB_REPO="${CHAT_EXPORT_GITHUB_REPO:-your-username/chat-records}"

ARCHIVE_DIR="/data/chat-archive"
REPO_DIR="/data/chat-repo"
LOCK_FILE="/tmp/chat-export-sync.lock"

# ==================== Lock ====================
if [ -f "$LOCK_FILE" ]; then
    pid=$(cat "$LOCK_FILE")
    if kill -0 "$pid" 2>/dev/null; then
        echo "Already running (PID $pid), exiting."
        exit 0
    fi
fi
echo $$ > "$LOCK_FILE"
trap 'rm -f "$LOCK_FILE"' EXIT

# ==================== Clone/Pull Repo ====================
REPO_URL="https://${GITHUB_USER}:${GITHUB_TOKEN}@github.com/${GITHUB_REPO}.git"

if [ ! -d "$REPO_DIR/.git" ]; then
    echo "$(date): Cloning repo..."
    git clone "$REPO_URL" "$REPO_DIR"
else
    echo "$(date): Pulling latest..."
    cd "$REPO_DIR"
    git pull --rebase origin main || git pull --rebase origin master || true
fi

cd "$REPO_DIR"

# ==================== Sync Files ====================
# Copy archive structure into repo: {source}/{YYYY-MM}/conversation_id.md
changed=0

for source_dir in "$ARCHIVE_DIR"/*/; do
    [ -d "$source_dir" ] || continue
    source_name=$(basename "$source_dir")

    for month_dir in "$source_dir"*/; do
        [ -d "$month_dir" ] || continue
        month_name=$(basename "$month_dir")

        # Create target dir in repo
        target_dir="$REPO_DIR/$source_name/$month_name"
        mkdir -p "$target_dir"

        # Copy/overwrite files
        for file in "$month_dir"*.md; do
            [ -f "$file" ] || continue
            filename=$(basename "$file")
            target_file="$target_dir/$filename"

            # Only copy if content differs
            if [ ! -f "$target_file" ] || ! cmp -s "$file" "$target_file"; then
                cp "$file" "$target_file"
                git add "$target_file"
                changed=$((changed + 1))
            fi
        done
    done
done

# ==================== Commit & Push ====================
if [ $changed -eq 0 ]; then
    echo "$(date): No changes to push."
    exit 0
fi

echo "$(date): Committing $changed file(s)..."
git commit -m "chore: sync chat exports $(date +%Y-%m-%d_%H:%M)"

# Push with retry
for i in 1 2 3; do
    if git push origin HEAD; then
        echo "$(date): Pushed successfully."
        exit 0
    fi
    echo "Push attempt $i failed, retrying in 5s..."
    sleep 5
    git pull --rebase origin main || git pull --rebase origin master || true
done

echo "$(date): ERROR - Failed to push after 3 attempts."
exit 1
