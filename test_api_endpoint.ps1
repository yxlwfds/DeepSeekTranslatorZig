param()
$ErrorActionPreference = 'Continue'

# 探测 DeepSeek API 的正确端点与模型组合。
# 用法： powershell -ExecutionPolicy Bypass -File test_api_endpoint.ps1

$cfgPath = Join-Path $env:USERPROFILE '.deepseek_translator\config.json'
if (-not (Test-Path $cfgPath)) {
    Write-Host "config.json not found: $cfgPath" -ForegroundColor Red
    exit 1
}
$cfg = Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
$apiKey = $cfg.api_key
if ([string]::IsNullOrEmpty($apiKey)) {
    Write-Host 'api_key empty' -ForegroundColor Red
    exit 1
}

$keyPreview = $apiKey.Substring(0,8)
Write-Host ("API Key: {0}... loaded" -f $keyPreview) -ForegroundColor Green
Write-Host ''

$endpoints = @(
    'https://api.deepseek.com/chat/completions',
    'https://api.deepseek.com/v1/chat/completions'
)
$models = @(
    'deepseek-v4-flash',
    'deepseek-v4-pro',
    'deepseek-chat',
    'deepseek-reasoner'
)

foreach ($url in $endpoints) {
    foreach ($model in $models) {
        $body = '{"model":"' + $model + '","temperature":0.7,"stream":false,"messages":[{"role":"user","content":"Say hi"}]}'
        $headers = @{ Authorization = ('Bearer ' + $apiKey); 'Content-Type' = 'application/json' }
        try {
            $resp = Invoke-WebRequest -Uri $url -Method Post -Headers $headers -Body $body -UseBasicParsing -TimeoutSec 30
            $code = [int]$resp.StatusCode
            $snippet = $resp.Content
            if ($snippet.Length -gt 300) { $snippet = $snippet.Substring(0, 300) + '...' }
            $color = if ($code -eq 200) { 'Green' } else { 'Yellow' }
            Write-Host ("[{0}] {1}  model={2}" -f $code, $url, $model) -ForegroundColor $color
            Write-Host ('       ' + $snippet) -ForegroundColor DarkGray
        } catch {
            $code = 'ERR'
            $msg = $_.Exception.Message
            if ($_.Exception.Response) {
                try { $code = [int]$_.Exception.Response.StatusCode.value__ } catch {}
            }
            Write-Host ("[{0}] {1}  model={2}" -f $code, $url, $model) -ForegroundColor Red
            Write-Host ('       ' + $msg) -ForegroundColor DarkGray
        }
        Write-Host ''
    }
}
