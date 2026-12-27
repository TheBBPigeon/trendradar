# TopicRadar · 自媒体热点选题雷达

> 方向 3（娱乐）的延伸：把「时尚趋势」换成「自媒体内容热点」，面向校园 / 垂类新手博主。
> iPhone 16 · iOS 18 · SwiftUI · 无第三方依赖

看 B 站热门里与自己领域有关的信号，理解它为什么在榜，再给自己的标题和标签草稿做一次可解释的自检。

![TopicRadar 榜单首页](docs/screenshots/feed.jpg)

## 当前状态

| 项目 | 状态 |
|---|---|
| 本地 MVP | 已完成，可离线运行和演示 |
| 默认数据 | 远程 `https://tjutrendradar.space` 的 v2 静态包；失败时回退到内置的 9 份真实 B 站热门快照 |
| 远程路由 | 默认使用远程；线上为 schema 2 `manifest.json → seed_bundle.json` |
| 静态数据 | `data` 分支已推送并部署为 v2 静态包；自定义域名 HTTPS 内容与 SHA-256 已验证 |
| 尚未完成 | Windows 采集器、真实热词榜、长周期校准、真机适配 |

App 有三个 Tab：

- **榜单**：搜索、领域词筛选、新上榜 / 正在上升、热点详情与排名轨迹；
- **统计**：标签规范化聚合、综合分、热度 / 上升 / 覆盖度、标签详情；
- **草稿**：标题 + 1–5 个标签（手输或抽卡）；标签抽卡每次只追加一个未选标签，保留已有选择；保存即评分，复评追加历史。

另有标题写法、CoreML 标题意图、TF-IDF 关键词、B 站原链接和 1080×1440 分享卡。主界面只保留数据和操作，数据边界、评分口径与隐私声明统一放在右上角「说明」页。

界面采用深色夜览配色：B 站粉 `#FB7299` 用于主操作与排名强调，B 站蓝 `#00AEEC` 用于标签和辅助信息，粉蓝渐变用于品牌字标、雷达标记与分享卡；应用图标和系统强调色同步。

## 运行

用 Xcode 打开 [TopicRadar.xcodeproj](app/TopicRadar.xcodeproj)，选择 scheme `TopicRadar`、iPhone 16（iOS 18），直接 Run。

```bash
cd app
xcodebuild -project TopicRadar.xcodeproj -scheme TopicRadar \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -derivedDataPath /tmp/TopicRadarDerived build
```

工程由 XcodeGen 生成；需要重新生成时运行 `cd app && xcodegen generate`（本机未预装，开发时使用 2.49.1）。

## 数据

原始快照在 [data/bilibili_analyzer_snapshots](data/bilibili_analyzer_snapshots/)，来自 [BiliBili-Analyzer](https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result) 的 `result` 分支：

- 9 份日级快照，2026-12-19 17:56 ～ 2026-12-27 19:00（Asia/Shanghai），每份 619–666 条，最新 666 条；
- 本地保留 `SHA256SUMS`；来源说明见 [data/README.md](data/README.md)；
- `python3 scripts/build_seed.py` 生成 [seed_bundle.json](app/TopicRadar/Resources/seed_bundle.json)，它同时作为离线回退；App 默认从远程静态包加载，不访问 GitHub；
- 重新下载快照：`python3 scripts/pull_bilibili_snapshots.py`（需要 GitHub 可达；脚本固定已知 SHA-256，限制 16 MiB，并先写临时文件再原子替换）。

MVP 只做 B 站，不接抖音、YouTube、小红书或微博；不抓评论、不下载视频、不采集个人数据。

## 数据路由与静态发布

路由定义在 [AppConfig.swift](app/TopicRadar/App/AppConfig.swift)：默认 `.remote(baseURL:)`，指向 `https://tjutrendradar.space`。

- `TOPICRADAR_REMOTE_BASE_URL=https://...`：指向本地 fixture 或 staging 主机；
- `TOPICRADAR_FORCE_LOCAL_SEED=1`：强制使用内置离线种子（UI 本地测试和离线演练）；
- 远程加载失败时不崩溃，回退到内置种子并保留失败原因。

```text
<baseURL>/manifest.json
<baseURL>/v/<sha256>/seed_bundle.json
```

`manifest.json` 的 schema 2 给出 `version`、`generatedAt`、`dataAt`、`bundle`、`bundleSHA256` 和 `bundleBytes`。`version` 就是种子文件的 SHA-256，`bundle` 必须为 `v/<sha256>/seed_bundle.json`。

`RemoteDataLoader` 使用 `URLSession` + async/await + actor 拉取。读取时强制：

- 远程地址必须为 HTTPS；HTTP 只接受 `127.0.0.1` / `localhost` / `::1` 测试地址；
- manifest 不超过 256 KiB，bundle 不超过 16 MiB，流式接收并截断超大响应；
- 不会跟随跨域、跨端口或越出 base 路径的重定向；
- bundle 大小和 SHA-256 与 manifest 一致，`dataAt` 与包内最新快照一致；
- 快照必须通过结构校验：`bvid`、排名、标签、互动数、URL 等都有边界和唯一性检查；
- 视频链接与封面只使用允许的 HTTPS 域名；旧的 manifest schema 1 会被拒绝。

失败时回退到本地种子，手动刷新失败会显示简短提示，详细原因记录在「说明」页。

当前实测状态：

- **生产域名**：`https://tjutrendradar.space`。2026-12-27 验证：证书有效，`manifest.json` 为 schema 2；bundle 3,717,824 字节、SHA-256 `4e890fcb0980efd0c60ef15346c26068e288a357b5238d6204262ed23a219d18`，与 App 内置种子一致；响应带 HSTS、CSP、nosniff 与 frame-deny。
- **`data` 分支**：orphan 分支，只放 `manifest.json`、`v/<sha256>/seed_bundle.json`、`_headers`、`index.html`、`README.md`，与当前 App 的 schema 2 对齐；推送到 `data` 会触发静态站点自动部署。
- **本地 fixture**：`python3 scripts/export_dev_remote.py` 生成 `dist/`，App 远程路由通过 UI 测试，覆盖 schema 2 加载路径。
- **Cloudflare Pages**：从 `data` 分支部署时 Framework None、Build command 留空、Build output directory `/`。

iOS ATS 保持默认，仅保留本地网络测试例外；没有开启任意 HTTP。

## 评分与 AI

评分完全在本地、可复算；完整口径见 [说明页实现](app/TopicRadar/UI/InfoViews.swift) 和 [设计与实现](docs/设计与实现.md)。

- 视频分：名次、观看、点赞率、收藏率、投币率、趋势，共 100；有效权重不足 80% 不出总分。
- 标签综合分：可评分关联视频中 VideoScore 前 3 条的平均。
- 草稿分：标签热度 30、标签上升 25、标题–标签匹配 25、标题写法 20；四项全有效才出总分。复评追加记录，不覆盖旧分。
- CoreML 标题意图：6 类、235 条真实标题、规则弱标注；holdout 47 条，与规则标签一致率 87.2%。仅作辅助标签，不进入评分，不随 App 更新。
- `NLTokenizer` 用于分词与 TF-IDF；分享卡由 `ImageRenderer` 生成 1080×1440 PNG。

## 测试

2026-12-27，iPhone 16 / iOS 18 模拟器：

- 单元测试 **22/22 通过**：10 项功能测试（含默认远程路由和标签抽卡候选过滤），以及 12 项对抗测试（重复 `bvid`、极端数值、URL 白名单、跨端口 / 跨域重定向、超大响应、校验和与大小不符、错误 schema / `dataAt` / bundle 路径）。
- UI 测试 **7/7 通过**：三 Tab、详情、草稿保存 / 复评、标签抽卡仅追加一个且保留已选标签、分享卡、标签详情、说明页、搜索、时间线、远程路由。

```bash
cd app
# 单元测试
xcodebuild -project TopicRadar.xcodeproj -scheme TopicRadar \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -derivedDataPath /tmp/TopicRadarDerived test CODE_SIGNING_ALLOWED=NO

# UI 测试前启动 fixture（另一个终端）
python3 scripts/export_dev_remote.py
python3 -m http.server 8765 --bind 127.0.0.1 --directory dist

xcodebuild -project TopicRadar.xcodeproj -scheme TopicRadarUITests \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -derivedDataPath /tmp/TopicRadarDerived test CODE_SIGNING_ALLOWED=NO
```

远程 fixture 未启动时，对应 UI 测试会 `XCTSkip`；其余测试无需网络。

## 文档与截图

- [设计与实现](docs/设计与实现.md)：产品范围、评分规则、模型、数据契约和后续工作。
- [调研摘要](docs/调研摘要.md)：数据源选择、竞品差异和技术取舍。
- [数据说明](data/README.md)：原始数据、许可和训练集统计。
- [截图](docs/screenshots/)：榜单、统计、详情、草稿、分享卡和说明页。

## 已知限制

- Windows 24 小时采集器尚未实现；种子是历史快照，不是实时数据。
- hotwords 未接入；界面没有热词榜。
- 草稿保存在本机 `Application Support/TopicRadar/drafts.json`（JSON 文件，非 SwiftData），不会上传。
- 领域词按标题、UP、分区、标签做字面包含匹配，不做语义理解。
- 远程 loader 串行拉 manifest 与单个 bundle，无持久化远程缓存 / ETag；远程不可达时回退到内置种子，可离线使用。
- 验证时本机系统 DNS 对 `tjutrendradar.space` 间歇不解析；直连 Cloudflare 边缘的证书、v2 manifest 和 bundle 哈希已通过。DNS 失败时 App 会自动回退本地种子；换网和真机上的远程首屏仍需复测。
- 分数是当前样本内的相对排序，不是流量预测；不做爆款概率承诺。

## 许可与引用

- 数据来源：[BiliBili-Analyzer](https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result)（`result` 分支，代码仓库标注 MIT），数据来自 B 站公开热门接口；引用时保留来源链接。
- CoreML 训练集与模型在本地生成，仅用于课程项目演示。
- 本项目用于课程 / 个人非商业用途，不提供官方数据接口，也不保证数据完整性。
