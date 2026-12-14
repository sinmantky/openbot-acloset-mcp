$ErrorActionPreference = "Stop"
$mcpBase = "https://" + "mcp.acloset.net"
$regUrl = "$mcpBase/oauth/register"
$authBase = "$mcpBase/oauth/authorize"
$tokenUrl = "$mcpBase/oauth/token"
$resourceUrl = "$mcpBase/mcp/v1"
$redirectUri = "https://" + "example.com"

Write-Host "=== Acloset MCP Setup for OpenBot / OpenCode ===" -ForegroundColor Cyan

# 1. Dynamic Client Registration
$regBody = @{
    client_name = "OpenBot-OpenCode-Client"
    redirect_uris = @($redirectUri)
    grant_types = @("authorization_code", "refresh_token")
    response_types = @("code")
    token_endpoint_auth_method = "none"
} | ConvertTo-Json

$client = Invoke-RestMethod -Uri $regUrl -Method Post -ContentType "application/json" -Body $regBody
$clientId = $client.client_id
if (-not $clientId) { throw "Failed to obtain client_id." }

# 2. PKCE Generation
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$bytes = New-Object byte[] 32
$rng.GetBytes($bytes)
$verifier = [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+','-').Replace('/','_')
$sha256 = [System.Security.Cryptography.SHA256]::Create()
$challengeBytes = $sha256.ComputeHash([System.Text.Encoding]::ASCII.GetBytes($verifier))
$challenge = [Convert]::ToBase64String($challengeBytes).TrimEnd('=').Replace('+','-').Replace('/','_')

# 3. Browser Sign-in & Token Exchange
$encodedRedirect = [uri]::EscapeDataString($redirectUri)
$encodedResource = [uri]::EscapeDataString($resourceUrl)
$authUrl = "$authBase`?response_type=code&client_id=$clientId&redirect_uri=$encodedRedirect&code_challenge=$challenge&code_challenge_method=S256&scope=acloset%3Aread+acloset%3Awrite+offline_access&resource=$encodedResource"
Start-Process $authUrl

$callbackInput = Read-Host "Paste the full redirected URL (or code) from your browser"
$code = if ($callbackInput -match "code=([^&]+)") { $Matches[1] } else { $callbackInput.Trim() }

$tokens = Invoke-RestMethod -Uri $tokenUrl -Method Post -ContentType "application/x-www-form-urlencoded" -Body @{
    grant_type = "authorization_code"
    code = $code
    redirect_uri = $redirectUri
    client_id = $clientId
    code_verifier = $verifier
    resource = $resourceUrl
}

# 4. Write Global opencode.json (UTF-8 No-BOM)
$configDir = "$env:USERPROFILE\.config\opencode"
New-Item -ItemType Directory -Force -Path $configDir | Out-Null
$configPath = "$configDir\opencode.json"
$tokens | ConvertTo-Json | Set-Content -Path "$configDir\acloset_tokens.json" -Encoding UTF8

$configObj = if (Test-Path $configPath) { Get-Content $configPath -Raw | ConvertFrom-Json } else { [PSCustomObject]@{ '$schema' = "https://opencode.ai" } }
if (-not $configObj.mcp) { $configObj | Add-Member -NotePropertyName "mcp" -NotePropertyValue ([PSCustomObject]@{}) }

$configObj.mcp | Add-Member -NotePropertyName "acloset" -NotePropertyValue ([PSCustomObject]@{
    type = "remote"
    url = $resourceUrl
    oauth = $false
    headers = @{ Authorization = "Bearer $($tokens.access_token)" }
    enabled = $true
}) -Force

[System.IO.File]::WriteAllText($configPath, ($configObj | ConvertTo-Json -Depth 10), [System.Text.UTF8Encoding]::new($false))
Write-Host "Setup complete! Saved to $configPath" -ForegroundColor Green