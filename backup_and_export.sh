#!/bin/bash

# Absolute paths relative to script location
N8N_DATA_DIR="./data"
EXPORT_DIR="$N8N_DATA_DIR/exported"
BACKUP_DIR="$N8N_DATA_DIR/backups"

# Ensure export and backup directories exist
mkdir -p "$EXPORT_DIR"
mkdir -p "$BACKUP_DIR"

# Run the database backup using Docker
BACKUP_FILE="$BACKUP_DIR/postgres_backup_$(date +%Y%m%d%H%M%S).sql"
docker exec postgres pg_dump -U n8n n8n > "$BACKUP_FILE"

if [ $? -eq 0 ]; then
  echo "✅ Database backup created: $BACKUP_FILE"
else
  echo "❌ Database backup failed"
  exit 1
fi

# Run the export using n8n CLI in Docker
docker run --rm \
  -v "$(realpath "$N8N_DATA_DIR")":/home/node/.n8n \
  -v "$(realpath "$EXPORT_DIR")":/home/node/exported \
  --entrypoint n8n \
  docker.n8n.io/n8nio/n8n \
  export:workflow --backup --output=/home/node/exported

if [ $? -eq 0 ]; then
  echo "✅ Workflows exported to: $EXPORT_DIR"
else
  echo "❌ Workflow export failed"
  exit 1
fi
