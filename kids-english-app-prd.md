# 儿童英语启蒙 App 产品说明书（PRD）

> 版本：v1.0（需求确认版）
> 日期：2026-11-27
> 状态：✅ 需求已确认，可直接进入开发
> 目标读者：ZCode（AI 编程助手）、开发工程师

---

## 0. 给 ZCode 的开发指令（请直接复制这段开始）

```
请基于 Flutter 实现一个儿童英语启蒙 App（Android + iOS 双端），严格按本文档实现 V1 范围。
技术栈：Flutter 3.x + Dart 3.x，状态管理 provider，本地数据库 sqflite，
网络请求 http，WebView 用 webview_flutter，图表用 fl_chart，录音用 record。
要求：零后端、全部数据本地、内容通过内置 JSON 清单 + B站链接在线播放。
请按「开发任务拆解」顺序逐文件输出代码，每个文件带中文注释。
```

---

## 1. 项目概述

### 1.1 一句话定位
面向**小学 1–5 年级**学生的英语学习 App，把儿歌、动画、绘本、英语教材、亲子互动五大模块装进手机，按年级分级、按名称筛选，点击后 App 内嵌播放网络内容，自动记录学习过程并生成家长报告。

### 1.2 要解决什么问题
| 痛点 | 本 App 的解法 |
|---|---|
| 优质英文内容散落各处，家长不会挑 | 五大频道聚合 + 年级分级，打开即用 |
| 孩子学了什么、学了多久看不见 | 自动记录时长/次数，生成家长周报 |
| 家长英语发音不标准，不敢辅导 | 亲子互动模块：跟读录音 + 回放（AI 评测留 V2） |
| 内容更新要重装 App | 内容走链接清单，改清单即可换内容 |

### 1.3 产品原则
- **简单**：儿童模式按钮大、文字少、颜色明亮；家长模式藏起来。
- **零后端**：不需要注册登录、不需要服务器，数据全在本地。
- **可替换**：内容与代码解耦，内容清单是独立 JSON，随时替换。

---

## 2. 用户画像

| 角色 | 年龄 | 特征 | 核心诉求 |
|---|---|---|---|
| 小学生（主用户） | 6–12 岁（1–5 年级） | 已识字、能自主点按；专注 15–25 分钟；喜欢动画和儿歌 | 有趣、能看懂、点开就能看 |
| 家长（次用户） | 25–45 岁 | 关注课内同步与学习效果；没时间挑内容 | 看得见进度、能参与互动 |

---

## 3. 范围与版本规划

### 3.1 V1 MVP 范围（本次开发）
- ✅ 五大频道：儿歌 / 动画 / 绘本 / 英语教材 / 亲子互动
- ✅ 按年级（1–5 年级）分级筛选
- ✅ 按名称搜索筛选内容
- ✅ B站短链解析 → 内嵌播放器播放
- ✅ 学习记录：打开次数、停留时长、跟读录音
- ✅ 家长模式：验证后查看学习报告（周/月）
- ✅ 内容清单：内置 JSON，可替换

### 3.2 V1 不做（明确排除）
- ❌ 后端 / 账号登录 / 云同步
- ❌ AI 发音评测、勋章体系、学习提醒
- ❌ 多孩子档案、家长社区
- ❌ 应用商店上架（本次只做本地打包）

### 3.3 后续版本
- **V2**：AI 发音评测、勋章激励、学习提醒、内容在线更新
- **V3**：多孩子档案、云同步、家长社区

---

## 4. 技术规格（强制）

### 4.1 框架与依赖
| 用途 | 技术 | 说明 |
|---|---|---|
| 跨端框架 | Flutter 3.x / Dart 3.x | 一套代码打 Android APK + iOS IPA |
| 状态管理 | `provider` | 轻量够用 |
| 本地数据库 | `sqflite` + `path` | 存学习记录、录音路径 |
| 简单配置 | `shared_preferences` | 存当前年级、家长验证状态 |
| 网络请求 | `http` | 解析 B站短链重定向 |
| 内嵌播放 | `webview_flutter` | 加载 B站官方嵌入播放器 |
| 图表 | `fl_chart` | 家长报告柱状图 |
| 录音 | `record` + `just_audio` | 亲子跟读录音与回放 |
| 权限 | `permission_handler` | 麦克风权限 |

### 4.2 关键技术实现细则

**① B站短链解析（核心逻辑）**
```
输入：https://b23.tv/TNBe0K7
步骤1：用 http.get() 跟随 302 重定向，拿到最终 URL
       → https://www.bilibili.com/video/BV18S421A7Hx/?...
步骤2：正则提取 BV 号 → BV18S421A7Hx
步骤3：拼成官方嵌入播放器地址：
       https://player.bilibili.com/player.html?bvid=BV18S421A7Hx&page=1&high_quality=1
步骤4：webview_flutter 加载该地址
```
> 已实测：该短链解析成功，嵌入播放器返回 HTTP 200。

**② WebView 必配项**
- `JavaScriptMode.unrestricted`（B站播放器依赖 JS）
- 桌面版 User-Agent（规避"请用 APP 打开"提示）
- iOS 需 `allowsInlineMediaPlayback: true`
- Android 需 INTERNET 权限（Flutter 默认已有）

**③ 已知限制与兜底**
- 个别 UP 主关闭外站嵌入 → 播放器黑屏/提示。需在页面提供「在浏览器打开」按钮（`url_launcher`）作为兜底。
- WebView 内拿不到精确播放进度 → V1 学习记录按「打开次数 + 页面停留时长」统计，进入播放页开始计时、退出时落库。

### 4.3 目录结构（建议）
```
lib/
├── main.dart                      # 入口、路由
├── models/
│   ├── content_item.dart          # 内容条目模型
│   └── study_record.dart          # 学习记录模型
├── data/
│   ├── content_repository.dart    # 读取 assets 清单、筛选
│   └── db_helper.dart             # sqflite 建表与 CRUD
├── services/
│   ├── bilibili_resolver.dart     # 短链→BV号→播放器地址
│   └── study_service.dart         # 计时、落库、统计
├── providers/
│   └── app_state.dart             # 年级、筛选条件
├── pages/
│   ├── home_page.dart             # 首页
│   ├── category_page.dart         # 频道页（列表+搜索）
│   ├── player_page.dart           # 播放页
│   ├── parent_kids_page.dart      # 亲子互动
│   ├── records_page.dart          # 学习记录
│   └── parent_center_page.dart    # 家长中心
└── widgets/
    ├── content_card.dart          # 内容卡片
    └── grade_selector.dart        # 年级选择器
assets/
├── data/content_manifest.json     # 内容清单（核心）
└── images/                        # 图标、占位封面
```

---

## 5. 信息架构与页面清单

| 页面 | 作用 | 入口 |
|---|---|---|
| 首页 | 年级切换、打卡、五大模块入口 | App 启动 |
| 频道页 | 按名称搜索 + 年级标签 + 内容卡片列表 | 首页五图标 |
| 播放页 | 内嵌 B站播放器 + 退出记账 | 频道页卡片 |
| 亲子互动页 | 今日任务 + 跟读录音/回放 | 首页"亲子互动" |
| 学习记录页 | 时长/次数统计 + 图表 + 明细 | 首页"我的学习" |
| 家长中心 | 验证 → 报告 / 内容清单管理 / 提醒设置 | 学习记录页右上角 |
| 年级选择页 | 选择 1–5 年级 | 首页年级标签 |

**导航流程**：
```
启动 → 首页
  ├─ 点五图标 → 频道页 → 点卡片 → 播放页 → 退出 → 回频道页（记一条记录）
  ├─ 点"亲子互动" → 亲子页 → 录音 → 保存
  ├─ 点"我的学习" → 学习记录页 → 家长中心
  └─ 点年级标签 → 年级选择页 → 返回首页
```

---

## 6. 页面详细规格

### 6.1 首页（home_page）
- **顶部**：孩子昵称 / 头像占位 + 当前年级标签（如「三年级」，可点切换）+ 连续打卡天数（🔥 N 天）
- **中部**：五个大图标按钮，2 行网格（儿歌 / 动画 / 绘本 / 教材 / 亲子互动），每个带图标 + 文字，点击进对应频道页（亲子互动进亲子页）
- **底部**：「我的学习」按钮 → 学习记录页
- **儿童模式视觉**：明亮配色（橙/蓝/绿）、圆角大按钮、无广告、无复杂文字

### 6.2 频道页（category_page）
- **顶部搜索框**：`输入动画/儿歌名称筛选`，输入即时过滤当前频道内容（按 title 模糊匹配）
- **年级标签行**：全部 / 一年级 / 二年级 / 三年级 / 四年级 / 五年级，选中态高亮，切换后过滤
- **内容卡片列表**：封面图（无封面用占位色块）+ 标题 + 时长/集数 + 年级标签，点击 → 播放页
- **空状态**：显示「这个年级还没有内容，换个年级试试～」

### 6.3 播放页（player_page）
- **主体**：WebView 全屏加载 B站嵌入播放器（短链解析后地址）
- **顶部**：返回按钮「退出」+ 内容标题
- **退出行为**：停止计时 → 把「内容ID + 标题 + 频道 + 开始时间 + 停留秒数」写入学习记录表 → 返回频道页
- **兜底按钮**：右上角「在浏览器打开」（url_launcher），应对嵌入失败

### 6.4 亲子互动页（parent_kids_page）
- **今日任务卡**：如「跟读本课 3 句并录音」，显示任务文字（来自内容清单）
- **录音按钮**：长按开始、松开停止（record 包），保存本地路径
- **回放按钮**：播放刚录的音（just_audio）
- **完成打卡**：点「完成」→ 记一条亲子互动记录

### 6.5 学习记录页（records_page）
- **概览卡**：本周学习 X 天 / 共 X 分钟 / 完成 X 个内容
- **图表**：fl_chart 柱状图，展示近 7 天每日学习时长
- **明细列表**：日期 + 内容标题 + 频道 + 时长
- **右上角**：齿轮图标 → 家长中心（需验证）

### 6.6 家长中心（parent_center_page）
- **验证**：进入时弹简单验证（如算术题或 4 位数字 PIN，防止孩子乱改）
- **周报/月报**：切换 Tab，展示各频道学习占比、高频内容、学习趋势
- **内容清单管理**：说明清单文件路径与格式（V1 只读展示，不编辑）
- **提醒设置**：V1 置灰，标注「V2 开放」

### 6.7 年级选择页（grade_selector）
- 1–5 年级大按钮网格，选中后写入 shared_preferences，返回首页并刷新

---

## 7. 数据模型

### 7.1 内容清单 `assets/data/content_manifest.json`

```json
{
  "version": "1.0",
  "categories": [
    {"key": "song",         "name": "儿歌",     "icon": "music_note"},
    {"key": "animation",    "name": "动画",     "icon": "movie"},
    {"key": "picturebook",  "name": "绘本",     "icon": "menu_book"},
    {"key": "textbook",     "name": "教材",     "icon": "school"},
    {"key": "parentchild",  "name": "亲子互动", "icon": "family_restroom"}
  ],
  "items": [
    {
      "id": "anim_001",
      "title": "蓝色小考拉 Penelope - 自己穿衣服",
      "category": "animation",
      "grades": [1, 2, 3],
      "url": "https://b23.tv/TNBe0K7",
      "cover": "",
      "duration": 300,
      "tags": ["英语启蒙", "日常动作"]
    }
  ]
}
```

**字段说明**
| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| id | string | 是 | 唯一标识 |
| title | string | 是 | 显示名称，搜索按此字段 |
| category | string | 是 | song/animation/picturebook/textbook/parentchild |
| grades | int[] | 是 | 适用年级，1–5 |
| url | string | 是 | B站链接（短链或完整链接均可） |
| cover | string | 否 | 封面图 URL，空则用占位色块 |
| duration | int | 否 | 时长（秒），仅展示 |
| tags | string[] | 否 | 标签 |

> 后续用户会提供完整清单，按此格式追加 items 即可，无需改代码。

### 7.2 SQLite 表结构

```sql
-- 学习记录
CREATE TABLE study_records (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  content_id TEXT NOT NULL,
  title TEXT NOT NULL,
  category TEXT NOT NULL,
  started_at TEXT NOT NULL,
  duration_sec INTEGER NOT NULL DEFAULT 0
);

-- 打卡（按天聚合）
CREATE TABLE checkins (
  date TEXT PRIMARY KEY,          -- YYYY-MM-DD
  total_sec INTEGER NOT NULL DEFAULT 0,
  contents INTEGER NOT NULL DEFAULT 0
);

-- 亲子录音
CREATE TABLE recordings (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  task_id TEXT NOT NULL,
  file_path TEXT NOT NULL,
  created_at TEXT NOT NULL
);
```

### 7.3 关键模型

```dart
class ContentItem {
  final String id, title, category, url;
  final List<int> grades;
  final String? cover;
  final int? duration;
  final List<String> tags;
}

class StudyRecord {
  final String contentId, title, category;
  final DateTime startedAt;
  final int durationSec;
}
```

---

## 8. 功能需求清单（验收标准）

| 编号 | 功能 | 验收标准 |
|---|---|---|
| FR-01 | 年级切换 | 首页点年级标签→选择→返回后首页显示新年级，重启 App 仍保留 |
| FR-02 | 频道浏览 | 首页五图标分别进入对应频道，列表只显示该频道内容 |
| FR-03 | 名称筛选 | 搜索框输入关键字，列表实时过滤；清空后恢复全部 |
| FR-04 | 年级筛选 | 切年级标签后列表只显示 grades 含该年级的内容 |
| FR-05 | 短链解析 | 传入 `https://b23.tv/TNBe0K7` 能解析出 BV18S421A7Hx 并成功加载播放器 |
| FR-06 | 内嵌播放 | 播放页 WebView 显示 B站播放器，可播放；失败时有「浏览器打开」兜底 |
| FR-07 | 学习记录 | 退出播放页后，学习记录表新增一条，时长 >0 |
| FR-08 | 统计报告 | 学习记录页显示本周天数/总时长，柱状图正确渲染 |
| FR-09 | 家长验证 | 未验证无法进入家长中心；验证后可看报告 |
| FR-10 | 跟读录音 | 亲子页可录音、回放、保存路径入库 |
| FR-11 | 零后端 | 断网时 App 可启动、可浏览清单、可看历史记录（仅播放需联网） |

---

## 9. 非功能需求

| 类别 | 要求 |
|---|---|
| 性能 | 首页启动 <2s；清单加载 <500ms；列表滚动流畅 |
| 兼容 | Android 8.0+ / iOS 13+；适配手机竖屏 |
| 隐私 | 不采集个人信息、不上传任何数据；录音仅存本地 |
| 错误处理 | 短链解析失败/网络异常 → 友好提示 + 重试按钮，不闪退 |
| 内容安全 | 清单中的链接由家长提供，App 不做内容审核（V1 定位为家庭工具） |

---

## 10. 开发任务拆解（严格按顺序）

| 步骤 | 任务 | 产出 |
|---|---|---|
| 1 | 项目初始化 + 依赖配置 + 目录骨架 | `pubspec.yaml`、`main.dart`、目录结构 |
| 2 | 数据层：模型 + JSON 清单读取 + sqflite 建表 | `models/`、`data/` |
| 3 | 首页 + 年级选择 + 导航路由 | `home_page.dart`、`grade_selector.dart` |
| 4 | 频道页：搜索 + 年级筛选 + 卡片列表 | `category_page.dart`、`content_card.dart` |
| 5 | 核心：短链解析 + WebView 嵌入播放 + 计时 | `bilibili_resolver.dart`、`player_page.dart` |
| 6 | 学习记录 + 统计图表 | `study_service.dart`、`records_page.dart` |
| 7 | 亲子互动录音 + 家长中心 | `parent_kids_page.dart`、`parent_center_page.dart` |
| 8 | 本地打包：Android APK / iOS IPA | 打包操作指南文档 |

---

## 11. 验收清单（开发完成后逐项打勾）

- [ ] 双端均能编译运行，无报错
- [ ] 五频道、年级分级、名称筛选可用
- [ ] 示例链接BV18S421A7Hx 可解析并播放
- [ ] 退出播放页自动生成学习记录
- [ ] 家长报告图表正确
- [ ] 亲子录音可录可放
- [ ] 断网时除播放外功能正常
- [ ] 无后端、无账号、数据全在本地

---

## 12. 附录

### 12.1 实测数据（已验证）
- 短链：`https://b23.tv/TNBe0K7`
- 跳转：`https://www.bilibili.com/video/BV18S421A7Hx/`
- 标题：蓝色小考拉 Penelope 英语启蒙动画（01 Penelope gets dressed all by herself）
- 嵌入播放器：`https://player.bilibili.com/player.html?bvid=BV18S421A7Hx&page=1` → HTTP 200 ✅

### 12.2 版权提醒
- 内嵌播放 B站链接属于"导航到第三方内容"，App 本身不下载/分发视频文件。
- 若未来商用，建议使用自有版权或获授权的内容源。

### 12.3 待用户提供
- 完整内容清单（各频道链接、标题、适用年级），按第 7.1 节 JSON 格式整理后替换 `content_manifest.json` 即可。
