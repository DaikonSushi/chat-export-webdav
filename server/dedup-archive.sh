#!/bin/bash
# Chat Export - Dedup & Archive Script
# Scans inbox, keeps latest version per conversation_id, archives to organized dirs
# Cron: 0 * * * * /opt/chat-export/dedup-archive.sh

set -eo pipefail

INBOX_DIR="/data/chat-inbox"
ARCHIVE_DIR="/data/chat-archive"
LOCK_FILE="/tmp/chat-export-dedup.lock"

# Prevent concurrent runs
if [ -f "$LOCK_FILE" ]; then
    pid=$(cat "$LOCK_FILE")
    if kill -0 "$pid" 2>/dev/null; then
        echo "Already running (PID $pid), exiting."
        exit 0
    fi
fi
echo $$ > "$LOCK_FILE"
trap 'rm -f "$LOCK_FILE"' EXIT

# Check if there are files to process
shopt -s nullglob
files=("$INBOX_DIR"/*.md)
if [ ${#files[@]} -eq 0 ]; then
    echo "$(date): No files to process."
    exit 0
fi

echo "$(date): Processing ${#files[@]} files..."

# Parse frontmatter and collect file info
declare -A latest_file    # conversation_id -> best file path
declare -A latest_time    # conversation_id -> best exported_at
declare -A latest_source  # conversation_id -> source platform

for file in "${files[@]}"; do
    # Extract frontmatter fields
    conv_id=""
    exported_at=""
    source_platform=""

    while IFS= read -r line; do
        case "$line" in
            "---") ;;
            conversation_id:*)
                conv_id="${line#conversation_id: }"
                ;;
            exported_at:*)
                exported_at="${line#exported_at: }"
                ;;
            source:*)
                source_platform="${line#source: }"
                ;;
        esac
    done < <(head -10 "$file")

    # Skip files without valid metadata
    if [ -z "$conv_id" ] || [ "$conv_id" = "unknown" ]; then
        echo "  Skipping (no conv_id): $file"
        continue
    fi

    if [ -z "$exported_at" ]; then
        exported_at="1970-01-01T00:00:00Z"
    fi

    if [ -z "$source_platform" ]; then
        source_platform="unknown"
    fi

    # Keep the latest version per conversation_id
    if [ -z "${latest_time[$conv_id]:-}" ] || [[ "$exported_at" > "${latest_time[$conv_id]}" ]]; then
        # If there was a previous best, mark it for deletion
        if [ -n "${latest_file[$conv_id]:-}" ]; then
            rm -f "${latest_file[$conv_id]}"
            echo "  Removed older: ${latest_file[$conv_id]}"
        fi
        latest_file[$conv_id]="$file"
        latest_time[$conv_id]="$exported_at"
        latest_source[$conv_id]="$source_platform"
    else
        # This file is older, remove it
        rm -f "$file"
        echo "  Removed older: $file"
    fi
done

# Move latest versions to archive
for conv_id in "${!latest_file[@]}"; do
    file="${latest_file[$conv_id]}"
    source_platform="${latest_source[$conv_id]}"
    exported_at="${latest_time[$conv_id]}"

    # Extract year-month from exported_at
    year_month=$(echo "$exported_at" | grep -oP '^\d{4}-\d{2}' || echo "unknown")

    # Create archive directory
    dest_dir="$ARCHIVE_DIR/$source_platform/$year_month"
    mkdir -p "$dest_dir"

    # Destination filename: conversation_id.md (overwrite old version)
    dest_file="$dest_dir/${conv_id}.md"
    mv "$file" "$dest_file"
    echo "  Archived: $dest_file"
done

echo "$(date): Done. Archived ${#latest_file[@]} conversations."
