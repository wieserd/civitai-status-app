#!/usr/bin/env bash
set -e
PROJ="/Users/dw2022/.gemini/antigravity/scratch/CivitaiStatus"
BACKUPS="$PROJ/.backups"

mkdir -p "$BACKUPS"

# Rotate backup_1 to backup_2, and save fresh backup_1
rm -rf "$BACKUPS/backup_2"
if [ -d "$BACKUPS/backup_1" ]; then
    mv "$BACKUPS/backup_1" "$BACKUPS/backup_2"
fi
mkdir -p "$BACKUPS/backup_1"
cp -R "$PROJ/CivitaiStatus" "$BACKUPS/backup_1/"
echo "✅ Rotated backups: backup_1 and backup_2 updated at $(date)"
