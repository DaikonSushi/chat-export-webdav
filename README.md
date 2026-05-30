# Chat Export WebDAV

Small WebDAV service for receiving Markdown chat exports, deduplicating them by `conversation_id`, archiving them by source and month, then syncing the archive to a GitHub repository.

## Quick Start

1. Copy `.env.example` to `.env` and fill in the values.
2. Start the service:

```sh
docker compose up -d --build
```

3. Upload Markdown exports to WebDAV:

```sh
curl -u chatexport:YOUR_PASSWORD -T chat.md http://localhost:8880/chat-inbox/chat.md
```

## Environment

`WEBDAV_PASS` is the WebDAV password for the default `chatexport` user.

`GITHUB_USER`, `GITHUB_TOKEN`, and `GITHUB_REPO` configure the archive sync target. The token needs repository contents read/write permission.

## Data Layout

Incoming files are written to `/data/chat-inbox`.

Archived files are stored under `/data/chat-archive/{source}/{YYYY-MM}/{conversation_id}.md`.

The Git clone used for sync is stored at `/data/chat-repo`.
