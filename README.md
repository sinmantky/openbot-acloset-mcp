# OpenBot × Acloset MCP Connector

Setup guide and PKCE authentication script to connect the **Acloset** remote MCP server to **OpenBot** (via **OpenCode**) on Windows.

## What are OpenBot & Acloset?

- **[OpenBot](https://github.com/nightly-labs/openbot):** A local-first multi-agent runtime and desktop/mobile assistant that wraps local AI coding CLIs (such as OpenCode, Claude Code, and Codex) with persistent browser automation, scheduling, and remote iOS control.
- **[Acloset](https://www.acloset.app):** A digital wardrobe management app and AI outfit styling platform that lets users catalog their clothes, track outfit history, and connect their closet to AI assistants via its remote MCP server.

---

## Why This Workaround Is Needed
1. **OAuth Redirect Restriction:** OpenCode's built-in OAuth flow uses `http://127.0.0.1`, which Acloset's production server rejects (`invalid_redirect_uri`). This script uses Dynamic Client Registration (`/oauth/register`) with PKCE to acquire a Bearer token cleanly.
2. **Local LLM Image URL Compatibility:** Acloset's `show_clothes` returns external `https://` image URLs, causing local servers (like LM Studio) to throw `'url' field must be a base64 encoded image`. Setting the model's input modality to `["text"]` in `opencode.json` resolves this.

## Quick Start (Windows)
1. Clone this repository and run the setup script:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\setup-acloset.ps1
   ```
2. Sign in to Acloset in the browser that opens and click **Allow**.
3. Copy the redirected URL (`https://example.com...`) from your browser's address bar and paste it into PowerShell.
4. *(LM Studio / Local LLM users)* Add your model under `provider` in `%USERPROFILE%\.config\opencode\opencode.json` with `"modalities": { "input": ["text"], "output": ["text"] }`.

## 日本語ガイド (Japanese Summary)
Windows版 **OpenBot**（および連携するiOS版）から **OpenCode** 経由で **Acloset** MCP を利用するためのセットアップスクリプトです。

1. `setup-acloset.ps1` を PowerShell で実行し、開いたブラウザで Acloset にログインして「許可」を押します。
2. リダイレクト先の URL（`https://example.com...`）をコピーして PowerShell に貼り付けると、自動でトークン取得と `opencode.json` の設定が完了します。
3. LM Studio などのローカルLLMで画像URLエラーが出る場合は、`opencode.json` の該当モデル設定で入力モダリティを `["text"]` のみに指定してください。

## Quick Start (macOS / Linux)
1. Clone this repository and run the shell script (requires curl and python3):
   ```bash
   chmod +x ./setup-acloset.sh
   ./setup-acloset.sh
   ```
2. Sign in to Acloset in the browser that opens and click **Allow**.
3. Copy the redirected URL (https://example.com...) and paste it into your terminal.
