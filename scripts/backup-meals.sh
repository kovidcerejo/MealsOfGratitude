#!/bin/bash

set -euo pipefail
umask 077

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REMOTE="gdrive:MealsOfGratitude-Backups"
TIMESTAMP=$(date +%Y-%m-%d_%H-%M-%S)
WORK_DIR=$(mktemp -d)
ARCHIVE="meals-backup-$TIMESTAMP.tar.gz"

trap 'rm -rf "$WORK_DIR"' EXIT

mkdir -p "$WORK_DIR/data"

echo "Creating database snapshot..."
sqlite3 "$APP_DIR/meals.db" \
    ".backup '$WORK_DIR/data/meals.db'"

echo "Checking database integrity..."
RESULT=$(sqlite3 "$WORK_DIR/data/meals.db" \
    "PRAGMA integrity_check;")

if [ "$RESULT" != "ok" ]; then
    echo "Database integrity check failed."
    exit 1
fi

echo "Copying recipe images..."
mkdir -p "$WORK_DIR/data/static/images"
cp -a "$APP_DIR/static/images/recipes" \
    "$WORK_DIR/data/static/images/"

echo "Compressing backup..."
tar -czf "$WORK_DIR/$ARCHIVE" \
    -C "$WORK_DIR/data" .

echo "Uploading backup to Google Drive..."
rclone copy "$WORK_DIR/$ARCHIVE" "$REMOTE" \
    --retries 5 \
    --low-level-retries 20 \
    --stats 10s

echo "Removing backups older than 7 days..."
rclone delete "$REMOTE" \
    --min-age 7d \
    --include "meals-backup-*.tar.gz" \
    --retries 5 \
    --low-level-retries 20

echo "Backup completed successfully."
echo "File: $ARCHIVE"