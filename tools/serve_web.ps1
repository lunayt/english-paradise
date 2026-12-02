# 在本机启动一个静态服务器，方便在同一 Wi-Fi 下的 iPad 上试玩网页版。
#
# 用法（在项目根目录执行）：
#   powershell -ExecutionPolicy Bypass -File tools\serve_web.ps1
#   powershell -ExecutionPolicy Bypass -File tools\serve_web.ps1 -Port 9000
#
# 然后：
#   1. 用 ipconfig 找到电脑的局域网 IP（形如 192.168.x.x）；
#   2. iPad 连同一个 Wi-Fi，Safari 打开 http://<电脑IP>:<端口>。
#
# 注意：http 下 Safari 会禁用麦克风（跟读录音）并跳过离线缓存。
#       要完整功能请部署到 HTTPS 网址，详见 BUILD_WEB.md。

param(
    [int]$Port = 8080,
    [string]$Dir = ""
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($Dir)) {
    $Dir = Join-Path $root "release\web"
}

if (-not (Test-Path $Dir)) {
    throw "找不到产物目录 $Dir，请先运行 tools\build_web.ps1"
}

$python = (Get-Command python -ErrorAction SilentlyContinue).Source
if (-not $python) {
    throw "需要 Python 3（用于 http.server）。也可以用任意静态服务器托管 $Dir"
}

$ips = Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.IPAddress -notlike "127.*" -and $_.IPAddress -notlike "169.254.*" } |
    Select-Object -ExpandProperty IPAddress

Write-Host "==> Serving $Dir"
Write-Host "    本机：http://127.0.0.1:$Port"
foreach ($ip in $ips) {
    Write-Host "    iPad：http://${ip}:$Port"
}
Write-Host "    按 Ctrl+C 结束"
Write-Host ""

& $python -m http.server $Port --bind 0.0.0.0 --directory $Dir
