#!/bin/bash
set -e

# Load environment variables
source .env

EXPECTED_SUBDOMAIN="$WEBHOOK_SUBDOMAIN"
EXPECTED_URL="https://${EXPECTED_SUBDOMAIN}.loca.lt"
TUNNEL_PORT=5678

# Temporary file to capture tunnel logs
LT_OUTPUT=$(mktemp)

# Function to attempt starting localtunnel with retries
start_localtunnel() {
  local FLAG=$1
  local RETRIES=3
  local ATTEMPT=1

  while [ $ATTEMPT -le $RETRIES ]; do
    echo "🔁 Attempt $ATTEMPT with flag: $FLAG $EXPECTED_SUBDOMAIN"
    lt $FLAG "$EXPECTED_SUBDOMAIN" --port "$TUNNEL_PORT" > "$LT_OUTPUT" 2>&1 &
    LT_PID=$!

    sleep 3

    ACTUAL_URL=$(grep -oE 'https://[a-zA-Z0-9.-]+\.loca\.lt' "$LT_OUTPUT" | head -n 1)

    if [[ "$ACTUAL_URL" == "$EXPECTED_URL" ]]; then
      echo "✅ LocalTunnel succeeded on attempt $ATTEMPT: $ACTUAL_URL"
      return 0
    else
      echo "⚠️  Mismatch (Expected: $EXPECTED_URL | Got: ${ACTUAL_URL:-[none]})"
      kill "$LT_PID" >/dev/null 2>&1 || true
      wait "$LT_PID" 2>/dev/null || true
      sleep 2
    fi

    ((ATTEMPT++))
  done

  return 1
}

# Reconnection logic for LocalTunnel
tunnel_reconnect() {
  echo "🔄 Reconnecting LocalTunnel..."
  while true; do
    if start_localtunnel "--subdomain"; then
      echo "🔗 Tunnel reconnected: $ACTUAL_URL"
      break
    else
      echo "❌ Reconnection failed. Retrying in 5 seconds..."
      sleep 5
    fi
  done
}

# Graceful shutdown
trap "echo '🛑 Shutting down...'; if [ -n \"$LT_PID\" ] && kill -0 $LT_PID 2>/dev/null; then kill $LT_PID; fi; docker compose down; rm $LT_OUTPUT" SIGINT

# Start LocalTunnel
if ! start_localtunnel "--subdomain"; then
  echo "🔁 Retrying with short flag (-s)..."
  if ! start_localtunnel "-s"; then
    echo ""
    echo "❌ ERROR: Could not establish tunnel with expected subdomain after multiple attempts."
    echo "   🔴 Expected: $EXPECTED_URL"
    echo "   ⚠️  Last Actual: ${ACTUAL_URL:-[none]}"
    echo ""
    echo "💥 Aborting startup. Webhooks will break without the correct URL."
    rm "$LT_OUTPUT"
    exit 1
  fi
fi

# Monitor tunnel and reconnect if needed
(tail -f "$LT_OUTPUT" | while read -r line; do
  if echo "$line" | grep -q "Tunnel closed"; then
    echo "⚠️  Tunnel closed. Attempting to reconnect..."
    tunnel_reconnect
  fi

done) &

# Start n8n after tunnel validation
echo "🐳 Starting n8n via Docker Compose..."
docker compose up -d -e N8N_TRUST_PROXY=true

echo "✅ n8n is live and connected to LocalTunnel"
echo ""
echo "🔗 Access your n8n instance at: $ACTUAL_URL"
echo ""

# Graceful shutdown
wait

