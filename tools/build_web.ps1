# 构建网页版（PWA）产物：release\web\ + release\english-paradise-web.zip
#
# 为什么要拷贝到英文目录：
#   和构建 APK 同理，Dart/Flutter 工具链在非 ASCII 路径下偶发奇怪的编码问题，
#   复制到纯英文工作区里构建最省心，也能避免和正在开发中的源码互相干扰。
#
# 用法（在项目根目录执行）：
#   powershell -ExecutionPolicy Bypass -File tools\build_web.ps1
#   # 部署到子路径（例如 GitHub Pages 的 https://<用户名>.github.io/<仓库名>/）
#   powershell -ExecutionPolicy Bypass -File tools\build_web.ps1 -BaseHref /<仓库名>/

param(
    # 站点根路径：根域名部署用 "/"，子路径部署用 "/仓库名/"。
    [string]$BaseHref = "/",
    # 产物目录（相对项目根）：默认 release\web；发布到子路径时可另存一份，
    # 这样本地预览那份（base-href "/"）不会被覆盖。
    [string]$OutDir = "",
    # 不生成 zip（发布到 GitHub Pages 时用不到）
    [switch]$NoZip
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$work = "D:\dev\english_paradise_web"
$releaseDir = Join-Path $root "release"
$webOut = if ([string]::IsNullOrEmpty($OutDir)) {
    Join-Path $releaseDir "web"
} else {
    Join-Path $root $OutDir
}
$zipOut = Join-Path $releaseDir "english-paradise-web.zip"

$flutter = (Get-Command flutter -ErrorAction SilentlyContinue).Source
if (-not $flutter) {
    $fallback = "D:\dev\flutter\bin\flutter.bat"
    if (Test-Path $fallback) { $flutter = $fallback }
}
if (-not $flutter) {
    throw "Flutter not found. Install Flutter 3.50+ and add it to PATH."
}

Write-Host "==> Preparing ASCII workspace: $work"
if (Test-Path $work) { Remove-Item -Recurse -Force $work }
New-Item -ItemType Directory -Path $work | Out-Null

$copyItems = @(
    "lib", "assets", "web",
    ".metadata", "pubspec.yaml", "pubspec.lock", "analysis_options.yaml"
)
foreach ($item in $copyItems) {
    $source = Join-Path $root $item
    if (Test-Path $source) {
        Copy-Item -Path $source -Destination $work -Recurse -Force
    }
}

Push-Location $work
try {
    Write-Host "==> flutter pub get"
    & $flutter pub get
    if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed" }

    Write-Host "==> flutter build web --release --base-href $BaseHref"
    & $flutter build web --release --base-href $BaseHref
    if ($LASTEXITCODE -ne 0) { throw "Web build failed" }

    $built = Join-Path $work "build\web"
    if (-not (Test-Path $built)) { throw "Web output not found: $built" }

    # 逐个文件替换而不是删除整个目录：本地预览服务器（tools\serve_web.ps1）
    # 可能正把 release\web 当成工作目录，删目录会失败，清空内容再拷贝最稳。
    New-Item -ItemType Directory -Path $webOut -Force | Out-Null
    Get-ChildItem -Path $webOut -Force | Remove-Item -Recurse -Force
    Copy-Item (Join-Path $built "*") $webOut -Recurse -Force

    if ($NoZip) {
        Write-Host ""
        Write-Host "==> Build succeeded"
        Write-Host "    目录：$webOut（base-href $BaseHref）"
    }
    else {
        Write-Host "==> Packaging zip for upload"
        if (Test-Path $zipOut) { Remove-Item -Force $zipOut }
        Compress-Archive -Path (Join-Path $webOut "*") -DestinationPath $zipOut

        $size = [math]::Round((Get-Item $zipOut).Length / 1MB, 2)
        Write-Host ""
        Write-Host "==> Build succeeded"
        Write-Host "    目录：$webOut"
        Write-Host "    压缩包：$zipOut ($size MB)"
        Write-Host "    本地预览：powershell -ExecutionPolicy Bypass -File tools\serve_web.ps1"
    }
}
finally {
    Pop-Location
}
