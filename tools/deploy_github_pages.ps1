# 把网页版发布到 GitHub Pages（免费 HTTPS，静态托管，无后端）。
#
# 前置条件（只需做一次）：
#   1. 本机已安装 GitHub CLI：gh --version
#   2. 登录一次：gh auth login   （选 GitHub.com → HTTPS → 用浏览器授权）
#
# 用法（在项目根目录执行）：
#   powershell -ExecutionPolicy Bypass -File tools\deploy_github_pages.ps1
#   powershell -ExecutionPolicy Bypass -File tools\deploy_github_pages.ps1 -Repo english-paradise
#   # 只发布网页版，不提交源码：
#   powershell -ExecutionPolicy Bypass -File tools\deploy_github_pages.ps1 -SkipSource
#
# 它会做什么：
#   - 构建带正确 base-href 的网页版产物（子路径部署必须，否则白屏）；
#   - 把源码推到 main 分支（可用 -SkipSource 跳过）；
#   - 用「单次提交 + 强制推送」的方式把构建产物推到 gh-pages 分支（仓库不会越滚越大）；
#   - 开启 GitHub Pages 并打印访问地址。

param(
    [string]$Repo = "english-paradise",
    [ValidateSet("public", "private")]
    [string]$Visibility = "public",
    [switch]$SkipBuild,
    [switch]$SkipSource
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$webOut = Join-Path $root "release\web-pages"
$siteDir = "D:\dev\english_paradise_pages"

function Invoke-Step($text, [scriptblock]$action) {
    Write-Host "==> $text"
    & $action
    if ($LASTEXITCODE -ne 0 -and $null -ne $LASTEXITCODE) { throw "步骤失败：$text" }
}

# 1) 检查 gh 登录状态（未登录时 gh 会把提示写到 stderr，
#    这里临时放开 ErrorActionPreference，避免被当成致命错误中断脚本）
$prevEap = $ErrorActionPreference
$ErrorActionPreference = "Continue"
$authCheck = (gh auth status 2>&1 | Out-String)
$ErrorActionPreference = $prevEap
if ($authCheck -notmatch "Logged in to github.com") {
    Write-Host "还没登录 GitHub。请先在 PowerShell 里执行一次：" -ForegroundColor Yellow
    Write-Host "    gh auth login" -ForegroundColor Yellow
    Write-Host "（选 GitHub.com → HTTPS → Login with a web browser，按提示点几下即可）" -ForegroundColor Yellow
    exit 1
}
$login = (gh api user --jq .login).Trim()
Write-Host "已登录：$login，目标仓库：$login/$Repo"

# 让 git 复用 gh 的凭据（HTTPS 推送时不再要求输密码）
gh auth setup-git | Out-Null

# 2) 构建（子路径部署必须指定 base-href，否则资源 404 白屏）
if (-not $SkipBuild) {
    Invoke-Step "构建网页版（base-href /$Repo/）" {
        & powershell -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "build_web.ps1") `
            -BaseHref "/$Repo/" -OutDir "release\web-pages" -NoZip
    }
}
if (-not (Test-Path (Join-Path $webOut "index.html"))) {
    throw "找不到 $webOut\index.html，请先构建"
}

# 3) 源码推到 main（首次会自动建仓）
if (-not $SkipSource) {
    Push-Location $root
    try {
        if (-not (Test-Path (Join-Path $root ".git"))) {
            Invoke-Step "初始化本地仓库" { git init -b main }
        }
        # 提交身份：没有全局配置时用 GitHub 的 noreply 邮箱，避免暴露私人邮箱
        $userName = (git config user.name)
        if (-not $userName) {
            git config user.name $login
            git config user.email "$login@users.noreply.github.com"
        }
        Invoke-Step "提交源码" {
            git add -A
            git commit -m "feat: 英语幼儿乐园（含网页版 / iPad 添加到主屏幕）" --allow-empty
        }
        # 仓库不存在时 gh 会往 stderr 报错，这里同样临时放开 ErrorActionPreference
        $prevEap2 = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        gh repo view "$login/$Repo" --json name 2>$null | Out-Null
        $repoExists = ($LASTEXITCODE -eq 0)
        $ErrorActionPreference = $prevEap2

        if (-not $repoExists) {
            Invoke-Step "创建仓库 $login/$Repo（$Visibility）" {
                gh repo create "$login/$Repo" "--$Visibility" `
                    --description "英语幼儿乐园：面向小学 1-5 年级的英语启蒙 App + 网页版（iPad 可添加到主屏幕）" `
                    --source . --remote origin --push
            }
        } else {
            Invoke-Step "推送源码到 main" { git push -u origin main }
        }
    }
    finally {
        Pop-Location
    }
}

# 4) 构建产物推到 gh-pages（单次提交 + 强制推送，仓库不会随版本数膨胀）
if (Test-Path $siteDir) { Remove-Item -Recurse -Force $siteDir }
New-Item -ItemType Directory -Path $siteDir | Out-Null
Copy-Item (Join-Path $webOut "*") $siteDir -Recurse -Force
# 关掉 GitHub Pages 的 Jekyll 处理，避免静态资源被改写
New-Item -ItemType File -Path (Join-Path $siteDir ".nojekyll") -Force | Out-Null

Push-Location $siteDir
try {
    Invoke-Step "提交站点产物" {
        git init -b gh-pages | Out-Null
        git add -A
        git -c user.name="$login" -c user.email="$login@users.noreply.github.com" `
            commit -m "deploy: web build $(Get-Date -Format 'yyyy-MM-dd HH:mm')" | Out-Null
    }
    $remoteUrl = "https://github.com/$login/$Repo.git"
    Invoke-Step "推送到 gh-pages" {
        git push --force $remoteUrl "gh-pages:gh-pages"
    }
}
finally {
    Pop-Location
}

# 5) 开启 / 更新 Pages
$pagesBody = @{ source = @{ branch = "gh-pages"; path = "/" } }
try {
    gh api -X POST "repos/$login/$Repo/pages" `
        -f "source[branch]=gh-pages" -f "source[path]=/" | Out-Null
    Write-Host "==> 已开启 GitHub Pages"
} catch {
    gh api -X PUT "repos/$login/$Repo/pages" `
        -f "source[branch]=gh-pages" -f "source[path]=/" | Out-Null
    Write-Host "==> 已更新 GitHub Pages 配置"
}

$url = "https://$login.github.io/$Repo/"
Write-Host ""
Write-Host "==> 完成！网页版地址（首次发布约 1-2 分钟后生效）："
Write-Host "    $url" -ForegroundColor Green
Write-Host "    iPad：Safari 打开该地址 → 分享 → 添加到主屏幕"
Write-Host "    注意：github.io 在国内访问有时不稳定，孩子日常用建议再配一个国内静态托管。"
