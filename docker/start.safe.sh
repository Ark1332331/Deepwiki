#!/usr/bin/env bash
set -euo pipefail

# Load environment variables from .env file if it exists.
# This implementation avoids running `export` with no args (which would print all env vars).
if [ -f .env ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    # Skip comments and blank lines
    if [[ "$line" =~ ^[[:space:]]*# ]] || [[ "$line" =~ ^[[:space:]]*$ ]]; then
      continue
    fi

    # Only accept KEY=VALUE lines
    if [[ "$line" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; then
      export "$line"
    fi
  done < .env
fi

python -m api.main --port "${PORT:-8001}" &
PORT=3000 HOSTNAME=0.0.0.0 node server.js &
wait -n
exit $?
