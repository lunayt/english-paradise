# 网页版构建与 iPad 安装指南

同一套 Dart 代码，除了 Android / iOS 原生包，还能编译成**网页版**：
iPad 用 Safari 打开，点「添加到主屏幕」，就得到一个和原生 App 几乎一样的图标入口。
数据依旧零后端、只存在本机；服务器上只有一个静态网页，不含任何用户数据。

---

## 1. 三步上手

```powershell
# 1) 构建（产物：release\web\ 和 release\english-paradise-web.zip）
powershell -ExecutionPolicy Bypass -File tools\build_web.ps1

# 2) 本机预览（同一 Wi-Fi 下，iPad 也能先试玩）
powershell -ExecutionPolicy Bypass -File tools\serve_web.ps1
#    控制台会打印 iPad 访问用的 http://<电脑IP>:8080

# 3) 部署：把 release\english-paradise-web.zip 解压后的文件传到任意静态托管
```

> 构建脚本会把源码复制到 `D:\dev\english_paradise_web`（纯英文路径）再编译，
> 这和 `tools\build_apk.ps1` 是同一个套路，避免非 ASCII 路径引起的工具链问题。

---

## 2. 在 iPad 上安装（添加主屏幕）

1. iPad 连上网络，用 **Safari**（必须是 Safari，微信内置浏览器不行）打开网页版网址；
2. 等首页出现后，点 Safari 工具栏的 **分享** 按钮（方框加向上箭头）；
3. 在菜单里选 **添加到主屏幕**，名称建议填「英语乐园」，点 **添加**；
4. 回到主屏幕，会看到一个橙色 ABC 图标，点开就是独立窗口的全屏 App
   （没有地址栏，第一次打开会显示启动图）；
5. 进入「亲子互动」长按录音时，Safari 会弹出麦克风授权，选 **允许**。

**要让麦克风（跟读录音）和离线缓存可用，网址必须是 HTTPS。**
只在内网用 `http://192.168.x.x` 也能打开和添加到主屏幕，但 Safari 会禁用麦克风，
并且不会缓存离线内容。

---

## 3. 怎么部署（都是静态托管，无需后端）

`release\english-paradise-web.zip` 解压后就是全部文件（`index.html`、`main.dart.js`、
`canvaskit/`、`assets/`、`icons/`、`splash/`、`manifest.json`、`flutter_service_worker.js` …），
**整个上传到网站根目录**即可，任选其一：

| 方式 | 说明 |
|---|---|
| GitHub Pages（一条命令） | 见下方「3.1」，免费 HTTPS，国外访问稳定 |
| 公司/个人已有的静态服务器 | 直接把文件丢进站点根目录，无需任何配置 |
| 对象存储 + CDN（阿里云 OSS、腾讯云 COS 等） | 开启静态网站托管，上传全部文件；国内访问快 |
| Cloudflare Pages / Netlify / Vercel | 拖拽 zip 上传即可，自带 HTTPS |

### 3.1 发布到 GitHub Pages

```powershell
gh auth login      # 只需一次（选 GitHub.com → HTTPS → 用浏览器授权）
powershell -ExecutionPolicy Bypass -File tools\deploy_github_pages.ps1
#   默认仓库名 english-paradise（公开），可用 -Repo 改名、-Visibility private 改私有
#   -SkipSource：只发网页版，不推源码
```

脚本会自动完成：按 `/<仓库名>/` 重新构建（子路径部署必须，否则白屏）→ 源码推 `main` →
构建产物以「单次提交 + 强制推送」发到 `gh-pages`（仓库不会随版本数膨胀）→ 开启 Pages 并打印网址：

```text
https://<你的用户名>.github.io/<仓库名>/
```

> **国内访问提醒**：`github.io` 在国内经常慢或间歇性打不开。孩子每天用的话，
> 建议同时放一份到国内静态托管（对象存储 + CDN），把那个地址添加到主屏幕。
>
> 根域名部署（比如自己的域名、OSS 根目录）不用改参数，默认 `-BaseHref /` 就是对的；
> 只有部署到 `https://域名/子路径/` 时才需要用 `tools\build_web.ps1 -BaseHref /子路径/`。

### 3.2 手动上传

也可以把 `release\english-paradise-web.zip` 直接解压上传，注意两点：

- 若是**子路径**（`https://域名/子路径/`），必须用 `tools\build_web.ps1 -BaseHref /子路径/` 重新构建；
- 站点根目录建议放一个空的 `.nojekyll` 文件（GitHub Pages 用来关闭 Jekyll 处理）。

几点注意：

- **不需要**配置「SPA 回退」或 rewrite 规则：App 内部路由走 `#`，任意静态托管都能跑；
- 站点**没有任何后端接口**，不收集个人信息，学习记录/录音都写在浏览器本地；
- 换新版本：重新上传覆盖即可，孩子 iPad 上刷新页面就更新（主屏幕图标点开也是最新版）；
- 建议开启 gzip / brotli，首次加载约 3–4 MB（gzip 后），本地 Wi-Fi 几乎瞬间完成。

---

## 4. 网页版与原生的差异（先看这段）

功能完全对齐，但浏览器有两条硬限制绕不过去，表现会略有不同：

| 项目 | 原生 App | 网页版 |
|---|---|---|
| 视频播放 | WebView 内嵌 B 站播放器，可注入脚本隐藏弹幕、拦截跳转 | 官方 iframe 播放器（`danmaku=0`），跨域无法注入样式，底部会保留一条 B 站自己的提示；已用 `sandbox` 禁止弹窗和顶层跳转，孩子点不出去 |
| 横竖屏 | 进播放页自动转横屏 | Safari 不支持锁定屏幕方向：竖屏时给「把 iPad 横过来」的提示；全屏按钮会隐藏顶栏，iPad 支持时同时进入浏览器全屏 |
| 封面图 | 请求时带 Referer | 页面声明 `no-referrer`：B 站图床（hdslb）对带非 B 站 Referer 的请求直接返回 403，去掉 Referer 才允许跨域读图 |
| 新增内容 | 粘贴短链自动拉标题 / 封面 / 集数 | 浏览器跨域拿不到 B 站接口：识别出 BV 号后进入「手动填写」（标题 + 集数），卡片用频道色占位图。**b23.tv 短链无法解析**，请在视频页复制完整链接再粘贴 |
| 跟读录音 | 存 App 私有目录 | 存浏览器 IndexedDB；需要 HTTPS + 麦克风授权；只能在同一台 iPad 的同一个浏览器里播放 |
| 学习记录 | 本地 SQLite | 浏览器 localStorage（纯文本，一条记录约 200 字节，够存数年） |
| 离线 | 除视频外完全离线 | 首次打开后由自写的 Service Worker（`web/sw.js`）缓存，之后断网也能进入 App 浏览内容列表；视频仍需联网 |
| 升级 | 重装 APK | 服务器换版本，iPad 刷新即更新 |
| 数据迁移 | 换机需备份 | 换 iPad / 清除 Safari 网站数据 / 删除主屏幕图标都会**清空**记录和录音 |

---

## 5. 自测与排查

没有 iPad 也能验证网页版是否正常（需要本机有 Chrome）：

```bash
# 1) 起静态服务器
powershell -ExecutionPolicy Bypass -File tools\serve_web.ps1

# 2) 起一个带调试端口的 Chrome（另开一个窗口执行）
"C:\Program Files\Google\Chrome\Application\chrome.exe" --headless=new ^
  --remote-debugging-port=9223 --user-data-dir=%TEMP%\ep-web about:blank

# 3) 打开页面、抓图并回读页面状态（可传点击坐标）
dart run tools/webtest/cdp_probe.dart http://127.0.0.1:8080/ build/webtest/home.png 15000
#    多步点击：坐标用分号分隔，例如 "148,408;200,265"（先进儿歌频道，再点第一个内容）
```

常见问题：

- **封面不显示**：检查 `index.html` 里的 `<meta name="referrer" content="no-referrer">` 是否被改掉；
- **播放器空白**：B 站个别视频关闭了外站嵌入，换一个内容或稍后重试（原生版也一样）；
- **录音没反应**：确认网址是 HTTPS、Safari 已允许麦克风（地址栏左侧「大小/ᴀA」→ 网站设置）；
- **页面还是旧版**：Service Worker 缓存所致，强制刷新或下次打开会自动更新。

---

## 6. 已知限制（有意为之）

- 网页版**无法**像原生版那样隐藏 B 站播放器里的所有站内入口（跨域限制），
  但已禁止弹窗与顶层跳转，孩子不会跳出 App；
- 播放器加载进度拿不到（跨域 iframe），进度条显示为不确定状态；
- 网页版不提供「家长中心」以外的额外权限，数据不上传、无账号、无广告；
- 离线缓存是「先给缓存、后台更新」：重新部署后第一次打开可能还是旧版，再刷新一次即最新；
- Flutter 自带的 `flutter_service_worker.js` 在 3.29+ 已变成「注销旧缓存并刷新页面」的收尾脚本，
  因此本项目**不使用**它，离线能力由 `web/sw.js` 提供（升级 Flutter 不受影响）。
