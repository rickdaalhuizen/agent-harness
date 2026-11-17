#!/bin/bash
set -euo pipefail

claude mcp remove --scope user clockify-mcp >/dev/null 2>&1 || true

config=$(cat <<'EOF'
{
  "type": "http",
  "url": "https://api.clockify.me/mcp-server/mcp",
  "headersHelper": "jq -n --arg n x-api-key --arg k $(security find-generic-password -s clockify-api-key -w) '{($n): $k}'"
}
EOF
)
claude mcp add-json --scope user clockify-mcp "$config"
