#!/bin/bash

# Absolute paths relative to script location
N8N_DATA_DIR="./data"
EXPORT_DIR="$N8N_DATA_DIR/exported"

# Ensure export directory exists
mkdir -p "$EXPORT_DIR"

# Run the export using n8n CLI in Docker
docker run --rm \
  -v "$(realpath "$N8N_DATA_DIR")":/home/node/.n8n \
  -v "$(realpath "$EXPORT_DIR")":/home/node/exported \
  --entrypoint n8n \
  docker.n8n.io/n8nio/n8n \
  export:workflow --backup --output=/home/node/exported

# Post-export log
echo "✅ Workflows exported to: $EXPORT_DIR"

