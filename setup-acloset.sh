#!/usr/bin/env bash
set -euo pipefail

MCP_BASE="https://mcp.acloset.net"
REG_URL="$MCP_BASE/oauth/register"
AUTH_BASE="$MCP_BASE/oauth/authorize"
TOKEN_URL="$MCP_BASE/oauth/token"
RESOURCE_URL="$MCP_BASE/mcp/v1"
REDIRECT_URI="https://example.com"

echo "=== Acloset MCP Setup for OpenBot / OpenCode (macOS / Linux) ==="

# 1. Dynamic Client Registration
REG_RESP=$(curl -sS -X POST "$REG_URL" \
  -H "Content-Type: application/json" \
  -d "{\"client_name\":\"OpenBot-OpenCode-Unix\",\"redirect_uris\":[\"$REDIRECT_URI\"],\"grant_types\":[\"authorization_code\",\"refresh_token\"],\"response_types\":[\"code\"],\"token_endpoint_auth_method\":\"none\"}")

CLIENT_ID=$(python3 -c 'import sys, json; print(json.load(sys.stdin).get("client_id", ""))' <<< "$REG_RESP")
if [ -z "$CLIENT_ID" ]; then
  echo "Error: Failed to obtain client_id." >&2
  exit 1
fi

# 2. PKCE Generation (Python3 standard library)
read -r VERIFIER CHALLENGE <<< $(python3 -c '
import os, base64, hashlib
v = base64.urlsafe_b64encode(os.urandom(32)).rstrip(b"=").decode()
c = base64.urlsafe_b64encode(hashlib.sha256(v.encode()).digest()).rstrip(b"=").decode()
print(v, c)
')

# 3. Open Browser for Sign-in
AUTH_URL="$AUTH_BASE?response_type=code&client_id=$CLIENT_ID&redirect_uri=https%3A%2F%2Fexample.com&code_challenge=$CHALLENGE&code_challenge_method=S256&scope=acloset%3Aread+acloset%3Awrite+offline_access&resource=https%3A%2F%2Fmcp.acloset.net%2Fmcp%2Fv1"

echo "Opening browser for Acloset sign-in..."
if command -v open >/dev/null 2>&1; then
  open "$AUTH_URL"
elif command -v xdg-open >/dev/null 2>&1; then
  xdg-open "$AUTH_URL"
else
  echo "Open this URL in your browser: $AUTH_URL"
fi

read -rp "Paste the full redirected URL (or code) from your browser: " CALLBACK_INPUT
CODE=$(python3 -c '
import sys, urllib.parse
inp = sys.argv[1].strip()
if "code=" in inp:
    q = urllib.parse.parse_qs(urllib.parse.urlparse(inp).query)
    print(q.get("code", [""])[0])
else:
    print(inp)
' "$CALLBACK_INPUT")

# 4. Exchange Code for Access Token
TOKEN_RESP=$(curl -sS -X POST "$TOKEN_URL" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode "grant_type=authorization_code" \
  --data-urlencode "code=$CODE" \
  --data-urlencode "redirect_uri=$REDIRECT_URI" \
  --data-urlencode "client_id=$CLIENT_ID" \
  --data-urlencode "code_verifier=$VERIFIER" \
  --data-urlencode "resource=$RESOURCE_URL")

# 5. Write Global opencode.json
CONFIG_DIR="$HOME/.config/opencode"
mkdir -p "$CONFIG_DIR"
printf '%s\n' "$TOKEN_RESP" > "$CONFIG_DIR/acloset_tokens.json"

python3 - "$CONFIG_DIR/opencode.json" "$RESOURCE_URL" <<< "$TOKEN_RESP" << 'PY'
import sys, json, os
cfg_path, res_url = sys.argv[1], sys.argv[2]
tokens = json.load(sys.stdin)
access_token = tokens.get("access_token")
if not access_token:
    sys.exit("Error: Failed to retrieve access_token.")

cfg = {}
if os.path.exists(cfg_path):
    with open(cfg_path, "r", encoding="utf-8") as f:
        cfg = json.load(f)

cfg.setdefault("$schema", "https://opencode.ai")
cfg.setdefault("mcp", {})["acloset"] = {
    "type": "remote",
    "url": res_url,
    "oauth": False,
    "headers": {"Authorization": f"Bearer {access_token}"},
    "enabled": True
}

with open(cfg_path, "w", encoding="utf-8") as f:
    json.dump(cfg, f, indent=2)
print(f"Setup complete! Saved to {cfg_path}")
PY