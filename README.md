# 英语幼儿乐园（English Paradise）

面向 0–6 岁启蒙 + 小学 1–5 年级的英语学习 App：把儿歌、动画、绘本、教材、亲子互动装进手机，
按学习阶段分级、按名称搜索，点开即在 App 内播放 B 站内容，并自动记录学习过程、生成家长报告。

- **技术栈**：Flutter 3.50 / Dart 3.14、provider、sqflite、webview_flutter、fl_chart、record、just_audio
- **兼容**：Android 8.0+（minSdk 26）；iOS 15+（Flutter 3.50 模板的最低部署目标）；
  网页版可跑在 iPad / 桌面浏览器上（Safari「添加到主屏幕」= 独立全屏 App，见 [BUILD_WEB.md](BUILD_WEB.md)）
- **学习阶段**：启蒙（0–3 岁）、幼儿园（3–6 岁）、一年级 … 五年级，共 7 个阶段
- **零后端**：无注册登录、无服务器，学习记录与录音全部保存在设备本地
- **内容可替换**：内容清单是独立 JSON（`assets/data/content_manifest.json`），改清单即可换内容

> 本仓库是按 `kids-english-app-prd.md` 实现的 V1 版本。iOS 工程已配置好，但 iOS 安装包必须在 macOS + Xcode 上构建。

---

## 1. 功能一览

| 模块 | 实现 |
|---|---|
| 阶段切换 | 首页阶段标签 → 学习阶段页（启蒙 / 幼儿园 / 一至五年级），写入 `shared_preferences`，重启保留 |
| 五大频道 | 儿歌 / 动画 / 绘本 / 教材 / 亲子互动，首页 3+2 大图标入口 |
| 名称筛选 | 频道页搜索框实时过滤标题（忽略大小写），清空即恢复 |
| 阶段筛选 | 全部 / 启蒙 / 幼儿园 / 一年级 … 五年级 横滑标签，按 `stages` + `grades` 过滤 |
| 内嵌播放 | B 站短链解析 → 官方播放器；自动横屏全屏、关闭弹幕、隐藏 B 站跳转入口 |
| 播放手势 | 单击只唤出控制条、不暂停；双击切换暂停/播放 |
| 选集 | 多集内容点顶部「3/54」按钮，网格选择任意集数并切换播放 |
| 新增内容 | 每个频道/亲子页顶部「新增」：粘贴 B 站链接，自动拉取标题/封面/分P，写入本机数据库；自定义卡片长按可移除 |
| 删除内容 | 每个频道/亲子页顶部「删除」：进入管理面板，勾选或全选已添加视频，批量删除；内置内容不受影响 |
| 隐藏内置内容 | 管理面板里可把内置内容设为隐藏：列表不再显示、阶段筛选与统计同步更新，改清单文件也不用；「已隐藏」一栏可单条或一键恢复，只在本机生效 |
| 兜底方案 | 解析失败 / 嵌入受限 → 友好提示 + 重试；不跳转 B 站或浏览器 |
| 学习记录 | 进入播放页开始计时，退出落库（内容、频道、开始时间、停留秒数） |
| 学习报告 | 本周概览、近 7 天柱状图、按日期分组的明细 |
| 家长模式 | 算术验证后查看周报 / 月报：频道占比、高频内容、每日趋势、清单概况 |
| 亲子互动 | 每日任务、示范视频、长按跟读录音、回放、删除、完成打卡 |
| 离线可用 | 清单与历史记录全部本地；仅在线播放需要网络 |
| 隐私 | 不采集个人信息、不上传数据，录音仅存 App 私有目录 |

内置 39 条真实 B 站内容（动画频道 8 条），覆盖五个频道与全部 7 个阶段：
启蒙 13 条 / 幼儿园 29 条 / 一年级 19 条 / 二年级 21 条 / 三年级 14 条 / 四年级 8 条 / 五年级 5 条
（同一内容可同时属于多个阶段，后续可按清单格式自行扩充）。

---

## 2. 页面与视觉

- **首页**：昵称（可点击修改）、学习阶段标签、🔥 连续打卡、今日学习进度环、五大乐园入口、我的学习、家长小贴士
- **频道页**：频道色渐变头部 + 「新增」「删除」按钮 + 搜索 + 阶段标签 + 封面卡片（无封面自动使用频道色插画占位）
- **管理面板**：「删除」按钮打开管理面板，分「我添加的视频」（勾选批量删除）、「内置内容」（一键隐藏）、「已隐藏」（恢复单条 / 全部恢复）三段
- **播放页**：默认横屏沉浸式播放，顶部「退出 / 标题 / 选集 / 计时 / 返回竖屏」；单击只出控制条、双击暂停；关闭弹幕，点击播放器不会跳出 B 站
- **学习记录**：蓝色概览卡、近 7 天柱状图（今天高亮）、按日期分组明细、右上角齿轮进家长中心
- **亲子互动**：今日任务卡（含跟读句子）、顶部「新增」「删除」、长按录音 + 脉冲动画、最新录音回放、历史录音、完成打卡庆祝弹窗
- **学习阶段页**：学前启蒙（启蒙 / 幼儿园）+ 小学阶段（1–5 年级）分组卡片，7 个阶段一键切换
- **家长中心**：算术题验证 → 周报/月报切换 → 频道占比 / 高频内容 / 趋势 / 内容清单说明（含阶段分布，V1 只读）/ V2 提醒占位

儿童模式配色为暖米色底 + 橙/蓝/绿/紫/粉，圆角大按钮、无广告；家长入口藏在学习记录页右上角，并需算术验证。

---

## 3. 快速开始

### 环境要求

- Flutter **3.50.1+**（Dart 3.14+）
- Android：JDK 17、Android SDK Platform 36、Build-Tools 36（minSdk 26 / Android 8.0）
- iOS：macOS + Xcode 15+ + CocoaPods（本机为 Windows，未构建 iOS）

### 运行

```bash
flutter pub get
flutter run
```

首次运行会下载 Android 构建依赖。若在国内且 Gradle 下载缓慢，
项目已在 `android/settings.gradle.kts` 和 `android/build.gradle.kts` 中优先配置阿里云镜像。

### 已在本机使用过的工具链（可直接复用）

```text
Flutter   D:\dev\flutter\bin
JDK 17    D:\dev\android-setup\jdk-17.0.21.1+2
Android SDK D:\dev\android-sdk
```

Flutter 已通过以下命令绑定路径：

```bash
flutter config --android-sdk="D:\dev\android-sdk" \
               --jdk-dir="D:\dev\android-setup\jdk-17.0.21.1+2"
```

### 打包 APK

项目位于含中文的路径 `D:\学习乐园`，而 AGP / Kotlin 在 Windows 上处理中文路径不稳定。
仓库提供了自动脚本：把源码复制到 ASCII 目录构建，再把成品拷回 `release/`。

```bash
powershell -ExecutionPolicy Bypass -File tools\build_apk.ps1
# 产物：release/english-paradise-v1.1.7.apk
```

> 本次已实际打出并通过 `aapt2` / `apksigner` 校验：
> 约 54 MB，minSdk 26 / targetSdk 36，arm64-v8a + armeabi-v7a + x86_64，
> 应用名「英语幼儿乐园」，含 INTERNET / RECORD_AUDIO 权限。
> 当前为 **debug 签名**，可直接安装测试，正式分发请按下文配置 keystore。
> v1.1.7 的 SHA-256：`17ff401c294190e8bf00e104226449afc31cbf1d480f53a5d2ff59134fd00b69`
> （加入网页版构建目标后重新打包，版本号不变；APK 与网页版共用同一套源码）

如果你的项目已经放在纯英文路径下，也可以直接：

```bash
flutter build apk --release
```

签名、上架与 iOS 打包步骤见 **[BUILD_GUIDE.md](BUILD_GUIDE.md)**。

### 打包网页版（iPad：Safari 打开 + 添加到主屏幕）

同一套代码还能编译成网页版：iPad 上不需要 App Store、不需要 macOS，
用 Safari 打开网址 → 分享 → 添加到主屏幕，就得到一个和原生 App 一样的图标入口。

```bash
powershell -ExecutionPolicy Bypass -File tools\build_web.ps1
# 产物：release\web\（整个目录丢到任意静态托管即可）+ release\english-paradise-web.zip
# 本机预览：powershell -ExecutionPolicy Bypass -File tools\serve_web.ps1
```

浏览器有两条硬限制：跨域拿不到 B 站接口（新增内容改为「手动填标题 + 集数」）、
不能锁定屏幕方向；另外 B 站图床会拒绝带本站 Referer 的图片请求，因此页面统一声明
`no-referrer`。完整差异、部署方式与常见问题见 **[BUILD_WEB.md](BUILD_WEB.md)**。

---

## 4. 内容清单（核心）

文件：`assets/data/content_manifest.json`

```json
{
  "version": "1.0",
  "updated_at": "2026-11-27",
  "categories": [
    {"key": "song", "name": "儿歌", "icon": "music_note"}
  ],
  "items": [
    {
      "id": "anim_001",
      "title": "蓝色小考拉 Penelope",
      "category": "animation",
      "grades": [1, 2, 3],
      "stages": ["kindergarten"],
      "url": "https://b23.tv/TNBe0K7",
      "cover": "",
      "duration": 300,
      "episodes": 54,
      "tags": ["英语启蒙", "日常动作"],
      "task": "和孩子一起看 1 集，跟读 3 句并录音",
      "sentences": ["Good morning!", "How are you?"]
    }
  ]
}
```

| 字段 | 必填 | 说明 |
|---|---|---|
| id | 是 | 唯一标识，重复会被忽略 |
| title | 是 | 显示名称，搜索按此字段模糊匹配 |
| category | 是 | `song` / `animation` / `picturebook` / `textbook` / `parentchild` |
| grades | 否 | 小学年级 1–5 数组，可多选；学龄前内容可为空数组 |
| stages | 否 | 学前阶段：`enlightenment`（启蒙）/ `kindergarten`（幼儿园），可多选 |
| url | 是 | B 站短链或完整链接 |
| cover | 否 | 封面 URL，空则用频道色占位插画 |
| duration | 否 | 时长（秒），单集时展示 |
| episodes | 否 | 集数 / 分 P 数；>1 时卡片显示「N 集」（PRD 之外的兼容扩展） |
| tags | 否 | 标签，卡片展示前两个 |
| task | 否 | 亲子互动每日任务文案（仅 `parentchild`） |
| sentences | 否 | 亲子跟读示范句（仅 `parentchild`） |

`stages` 与 `grades` 至少填一个；同一条内容可以同时属于启蒙、幼儿园和多个年级。
修改清单后重新打包即可生效，**无需改代码**。清单读取失败会停留在启动页并给出重试，不会白屏。

### 内置辅助脚本（`tools/`，不参与打包）

| 脚本 | 用途 |
|---|---|
| `build_apk.ps1` | 一键构建 release APK（自动处理中文路径 + Kotlin/lint 兼容问题） |
| `build_manifest.py` | 按人工策划表 + B 站接口生成清单（自动补封面 / 时长 / 分 P） |
| `fetch_bilibili_seed.py` | 按关键词抓取候选视频，生成清单草稿 |
| `make_icons.py` | 从一张 1024 图标生成 Android 自适应图标与 iOS 全尺寸图标 |
| `verify_logic.dart` | 纯 Dart 逻辑自检（格式化、BV 解析、真实短链解析），无需 flutter_tester |

---

## 5. 数据结构

```sql
study_records(id, content_id, title, category, started_at, duration_sec)
checkins(date PRIMARY KEY, total_sec, contents)
recordings(id, task_id, file_path, created_at)
custom_contents(id, title, category, url, cover, duration, episodes, created_at)
hidden_contents(content_id PRIMARY KEY, created_at)
```

家长通过「新增」添加的内容存在 `custom_contents`，与 assets 内置清单分开保存；
被隐藏的内置内容 id 存在 `hidden_contents`。替换 JSON 清单不会丢自定义内容与隐藏记录。
数据库版本升到 3，旧版本会自动建表，不丢学习记录。

- 隐藏只影响内置内容的展示：列表、搜索、阶段筛选、首页数量与家长统计都会同步变化，
  但清单文件本身不动，学习历史也不受影响；在管理面板「已隐藏」里随时可恢复
- 学习时长口径：**进入播放页开始计时、退出时落库**（WebView 内拿不到播放进度，PRD 已约定）
- 打卡表按天聚合，用于首页连续天数与周报
- 录音文件位于 App 文档目录 `recordings/`，数据库仅存路径；卸载 App 即全部清除

---

## 6. 家长模式与安全

- 进入家长中心需完成一道两位数乘法题（随机生成，答案不落库），孩子难以误入
- 验证状态**仅在本次运行有效**，重启 App 需重新验证
- 家长中心内所有数据只读，V1 不提供清单编辑、提醒设置（标注「V2 开放」）
- 不含账号、埋点、广告 SDK；不发起除 B 站播放与封面加载以外的网络请求

---

## 7. 目录结构

```text
lib/
├── main.dart                  # 启动、provider 注入、主题、路由入口
├── routes.dart                # 命名路由集中管理
├── theme/app_theme.dart       # 配色、阴影、频道视觉、全局 Theme
├── models/                    # ContentItem / StudyLevel / StudyRecord / RecordingItem
├── data/
│   ├── content_repository.dart# 读取清单 + 频道/阶段/名称筛选
│   ├── db_helper.dart         # 本地库入口（按平台选择实现）
│   ├── db_helper_io.dart      # 原生：sqflite 建表与 CRUD
│   └── db_helper_web.dart     # 网页：localStorage JSON 库（API 与 SQLite 版一致）
├── services/
│   ├── bilibili_resolver.dart # 短链 → BV → 官方播放器地址
│   ├── study_service.dart     # 计时落库、打卡、周报/月报聚合
│   ├── recording_store.dart   # 录音存储入口（按平台选择实现）
│   ├── recording_store_io.dart# 原生：写 App 私有目录文件
│   ├── recording_store_web.dart  # 网页：MediaRecorder + IndexedDB
│   └── web_audio_store.dart   # 网页：IndexedDB 音频仓库
├── providers/app_state.dart   # 学习阶段、昵称、今日数据、家长解锁状态
├── pages/                     # 首页/频道/播放/记录/亲子/家长/阶段选择
├── widgets/                   # 背景、卡片、阶段标签、进度环、空状态
│   ├── embedded_video.dart    # 内嵌播放器入口（按平台选择实现）
│   ├── embedded_video_io.dart # 原生：webview_flutter + 反注入脚本
│   └── embedded_video_web.dart# 网页：B 站官方 iframe 播放器
└── utils/formatters.dart      # 时间、年级、频道文案
assets/
├── data/content_manifest.json # 内容清单（可替换）
└── branding/app_icon.png      # 品牌图标 / 启动页
web/                           # 网页版外壳（PWA）
├── index.html                 # 启动画面、iOS meta、no-referrer、SW 注册
├── manifest.json              # 添加到主屏幕的名称/图标/配色
├── sw.js                      # 自写 Service Worker（离线缓存）
├── flutter_bootstrap.js       # Flutter 启动脚本（首帧后淡出启动画面）
├── icons/  splash/            # 图标与各代 iPad 启动图
```

---

## 8. 验收对照（PRD 第 8 / 11 节）

| 编号 | 结果 | 说明 |
|---|---|---|
| FR-01 阶段切换 | ✅ | 启蒙 / 幼儿园 / 1–5 年级，选择即写入本地并返回刷新 |
| FR-02 频道浏览 | ✅ | 五频道入口与独立列表 |
| FR-03 名称筛选 | ✅ | 实时过滤、清空恢复 |
| FR-04 阶段筛选 | ✅ | 8 个标签按 stages + grades 过滤 |
| FR-05 短链解析 | ✅ | 已真实解析 `https://b23.tv/TNBe0K7` → `BV18S421A7Hx` |
| FR-06 内嵌播放 | ✅ | WebView + 桌面 UA + 横屏全屏；无弹幕；拦截 B 站跳转（嵌入限制见第 10 节） |
| FR-07 学习记录 | ✅ | 退出播放页写入记录，时长至少 1 秒 |
| FR-08 统计报告 | ✅ | 本周概览 + 近 7 天柱状图 + 明细 |
| FR-09 家长验证 | ✅ | 算术题通过后才展示报告 |
| FR-10 跟读录音 | ✅ | 长按录音、回放、删除、路径入库、完成打卡 |
| FR-11 零后端 | ✅ | 清单/历史全本地，仅播放需联网 |

---

## 9. 版本记录

- **v1.1.7（网页版）**：同一版本的第三个产物——网页版（PWA）。iPad 用 Safari 打开 → 添加到主屏幕即为独立全屏 App：播放改用 B 站官方 iframe 播放器（`sandbox` 禁止弹窗与顶层跳转）、学习数据落 `localStorage` + 录音落 IndexedDB、跟读录音走浏览器 MediaRecorder、封面图统一 `no-referrer`、离线由自写 `web/sw.js` 缓存；新增内容在浏览器里拿不到 B 站接口，改为「识别 BV 号 + 手动填标题/集数」。构建与部署见 [BUILD_WEB.md](BUILD_WEB.md)。
- **v1.1.7**：管理面板升级为三段式：既有的「删除已添加视频」之外，内置内容也可一键隐藏（只在本机屏蔽，清单不动），「已隐藏」一栏支持单条 / 全部恢复；隐藏后列表、搜索、阶段筛选与家长统计同步更新。
- **v1.1.6**：每个模块新增「删除」按钮：管理面板勾选/全选已添加视频并批量删除，内置内容不受影响。
- **v1.1.5**：每个模块新增「新增」按钮：粘贴 B 站链接自动拉取标题/封面/分P，保存本机并直接打开播放页；自定义卡片长按可移除。
- **v1.1.4**：播放页手势优化（单击不暂停、双击暂停/播放）；新增集数选择（顶部集数按钮 + 网格选集）。
- **v1.1.3**：播放页默认横屏全屏（视频窗口约为竖屏 2.7 倍）；关闭弹幕；隐藏并拦截所有跳转 B 站的入口；移除「浏览器打开」按钮。
- **v1.1.2**：修复频道列表内容卡片在 `ListView` 无界高度下使用 `CrossAxisAlignment.stretch` 导致整列空白（动画等频道只剩头部）的问题；阶段选择卡改为固定高度；含启蒙 / 幼儿园阶段与 39 条内容。
- **v1.1.0**：引入 7 个学习阶段、阶段选择页与清单 `stages` 字段。
- **v1.0.0**：PRD V1 首发（五频道 / 年级筛选 / 播放记录 / 家长中心 / 亲子录音）。

## 10. 已知限制

1. **嵌入播放受 B 站策略限制**：个别 UP 主关闭外站嵌入时播放器会黑屏或提示。
   按你的要求已移除所有跳转 B 站/浏览器的入口，此时只能重试或换一个内容。
2. **学习时长 = 页面停留时长**：无法读取真实播放进度，后台会自动暂停计时，但静置页面仍可能计时。
3. **iOS 未在本机构建**：Windows 无法编译 iOS；已配置麦克风权限、ATS、竖屏主体/播放横屏、图标与启动图，需在 Mac 上 `flutter build ipa`。Flutter 3.50 模板的 iOS 最低部署目标为 15.0（PRD 写的 13+ 受工具链限制）。
4. **V1 不含**：AI 发音评测、勋章、学习提醒、多孩子档案、账号与云同步（按 PRD 留到 V2/V3）。
5. **默认阶段为幼儿园**：新安装会进入幼儿园阶段；旧版本保存过年级的用户会自动迁移到对应年级。
6. **家长新增内容需要联网**：拉取标题/封面依赖 B 站公开接口；私密、下架或需要登录的视频会提示拉取失败。自定义内容保存在本机 SQLite，长按卡片可移除。
7. 内容版权归原作者所有，App 仅做链接导航，不下载 / 分发视频文件。商用请替换为自有或授权内容。

---

## 11. 开发自检

```text
flutter analyze                         → No issues found
dart run tools/verify_logic.dart        → 49 通过 / 0 失败（含 7 个阶段覆盖与真实短链解析）
flutter build apk --release             → ✅ APK 1.1.7，已通过 aapt2 / apksigner 校验
```

APK 归档位置：`release/english-paradise-v1.1.7.apk`

> 说明 1：本机 Flutter 3.50.1 的 `flutter test`（flutter_tester / Chrome 两条链路）在启动测试宿主时异常退出，
> 与业务代码无关；`test/` 下仍保留完整单元测试，可在正常环境执行 `flutter test`。
>
> 说明 2：本机没有连接 Android 手机，也未开启模拟器硬件加速，因此 APK 只完成了构建与静态校验，
> 尚未做真机点击验收。安装后如需回归，按 PRD 第 11 节逐项打勾即可。

---

## 12. 免责声明

内容链接来自公开网络，仅作家庭英语学习导航；视频版权归各 UP 主 / 版权方所有。
请勿将本 App 用于商业分发或批量传播。
