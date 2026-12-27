# TopicRadar · 自媒体热点选题雷达

> 方向 3（娱乐）· 把「时尚趋势」扩展为「自媒体内容热点」
> iPhone 16 / iOS 18 / Xcode 16.0 · SwiftUI · 无第三方依赖

给刚起步的校园 / 垂类短视频博主做的「选题雷达」：看 B 站热门里与自己领域有关的信号，看懂它为什么在榜，再给自己的标题 + 标签草稿做一次可解释的自检。

![TopicRadar 榜单首页](docs/screenshots/feed.jpg)

## 当前状态（2026-12-27）

**可运行的本地 MVP 已完成**，使用从 GitHub 拉取的 8 份真实 B 站热门历史快照作为离线种子：

- Tab 1 **榜单**：639 条 B 站热门、搜索、领域词筛选、新上榜 / 正在上升；
- **热点详情**：排名轨迹、在榜次数、标签、标题写法信号、CoreML 标题意图、TF-IDF 关键词、B 站原链接；
- Tab 2 **统计**：标签规范化聚合、综合分、热度 / 上升 / 覆盖度、标签详情；
- Tab 3 **草稿**：输入标题、手动标签、标签抽卡、保存后系统评分、复评并追加历史；
- **分享体检卡**：Core Graphics 渲染 1080×1440 PNG；
- **数据路由**：默认本地 Bundle 种子；已实现并验证 `manifest.json → seed_bundle.json` 的远程静态路由。
- **界面与说明**：三个 Tab、详情、草稿和分享卡只保留数据与操作；数据边界、评分口径、模型说明和隐私声明统一收进右上角「说明」页。

**还没做的**（不要误认为已上线）：Windows 24h 采集器、Cloudflare Pages 正式部署、真实热词榜、长周期校准、真实设备适配。当前是没有联网请求也能完整演示的本地数据版本。

## 运行

用 Xcode 打开：

```text
app/TopicRadar.xcodeproj
```

选择 scheme `TopicRadar`、iPhone 16（iOS 18.0），Run。项目已在 `app/TopicRadar.xcodeproj` 中生成；若要重新生成：

```bash
cd app
xcodegen generate
```

需要 XcodeGen（本机未预装，开发时使用 2.49.1 临时二进制；`project.yml` 已提交）。

命令行构建 / 测试：

```bash
cd app
xcodebuild -project TopicRadar.xcodeproj -scheme TopicRadar \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -derivedDataPath /tmp/TopicRadarDerived build

xcodebuild -project TopicRadar.xcodeproj -scheme TopicRadar \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -derivedDataPath /tmp/TopicRadarDerived test
```

默认启动不需要网络。首次启动显示本地种子（BiliBili-Analyzer 2026-12-19～2026-12-26，8 份日级快照）。

## 数据：从 GitHub 拉到本地

- 原始快照：[`data/bilibili_analyzer_snapshots/`](data/bilibili_analyzer_snapshots/)
  - 来源：[BlackishGreen33/BiliBili-Analyzer](https://github.com/BlackishGreen33/BiliBili-Analyzer) 的 `result` 分支；
  - 8 份，2026-12-19 17:56 ～ 2026-12-26 18:53（Asia/Shanghai），每份 619–657 条；
  - 有 `SHA256SUMS`；它是**公开热门接口的日级快照，不是实时榜单、不是官方全站排名**。
- 清洗转换：`python3 scripts/build_seed.py` → `app/TopicRadar/Resources/seed_bundle.json`（3.14 MB）。
- 重新拉取（需要 GitHub 可达）：`python3 scripts/pull_bilibili_snapshots.py`。
- 更详细的来源、许可与字段说明：[`data/README.md`](data/README.md)。

种子 bundle 带 `schemaVersion = 1`、`rulesVersion`、`intervalMinutes`（本数据约 1,443 分钟 ≈ 24h）与 `snapshots`。App 运行时读取 Bundle，不访问 GitHub。

**暂未接入**抖音、YouTube、小红书、微博；也没有抓评论、下载视频或采集个人数据。

## 数据路由：之后只改这一处

当前实现在 [`app/TopicRadar/App/AppConfig.swift`](app/TopicRadar/App/AppConfig.swift)：

```swift
enum AppRoute {
    case localSeed
    case remote(baseURL: URL)
}
```

默认是 `.localSeed`。等另一侧（Windows 采集 → Cloudflare Pages）准备好后：

1. 把 `AppConfig.route` 里的常量改成 `.remote(baseURL: URL(string: "https://<project>.pages.dev")!)`；
2. 或启动时设置环境变量 `TOPICRADAR_REMOTE_BASE_URL`（开发 / 测试用）；
3. 重新运行 App。界面会在「说明」页显示「远程静态包 · HTTP(S)」。

远程端点约定（已通过本地 HTTP fixture 和模拟器 App 实测）：

```text
<baseURL>/manifest.json
<baseURL>/v/<version>/seed_bundle.json
```

```json
{
  "schemaVersion": 1,
  "version": "20261226T185314",
  "generatedAt": "2026-12-27T15:06:52+08:00",
  "dataAt": "2026-12-26T18:53:14+08:00",
  "bundle": "v/20261226T185314/seed_bundle.json"
}
```

本地可复现的 fixture：

```bash
python3 scripts/export_dev_remote.py
python3 -m http.server 8765 --bind 127.0.0.1 --directory dist
# 在另一个终端跑 UI 测试，或在 Scheme 添加环境变量：
# TOPICRADAR_REMOTE_BASE_URL = http://127.0.0.1:8765
```

当前 `RemoteDataLoader` 用 `URLSession` + async/await + actor 串行拉 manifest 再拉 bundle；失败时 `DataService` 会回退到 Bundle 种子，说明页会记录回退原因，手动刷新失败时给出简短错误提示（通过 UI 测试验证成功路线）。这不是最终 Windows 端，也没有部署在公网。实现代码已提交并推送到 `main`；静态数据单独放在 `data` 分支（见下）。

## data 分支：Cloudflare Pages 的静态数据源

`data` 是一个没有父提交的 orphan 分支，**只放已生成的数据文件**，不含 App 源码：

```text
manifest.json
v/20261226T185314/seed_bundle.json
_headers
index.html
README.md
```

它由 `python3 scripts/export_dev_remote.py` 生成的 `dist/` 内容组成。Cloudflare Pages 接入 GitHub 仓库时使用这些设置：

- Production branch：`data`
- Framework preset：None
- Build command：留空
- Build output directory：`/`（文件已在仓库根目录，无需构建）

部署后的 App 远程入口就是 `https://<project>.pages.dev`：先请求 `/manifest.json`，再按其中 `bundle` 路径取版本化数据。`manifest.json` 设为 no-cache，`/v/*` 为一年 immutable；`index.html` 是给浏览器看的简单数据端点页。当前 Pages 项目尚未创建，所以 `<project>` 还要等实际部署后填写。更新数据时在 `main` 重新运行导出脚本，把 `dist/` 提交到 `data` 分支即可。

## 已实现的评分

**不是「爆款预测」**。所有分都是当前采样内的相对排序，并显示分量、权重与覆盖率。

- 单条视频（用于 Tab 2 标签聚合）：当前名次 25、观看 15、点赞率 10、收藏率 10、投币率 10、升降趋势 30；
  - 各项在同快照内做百分位归一化；观看用 `log1p`；互动用 `rate/view`；
  - 有效权重不足 80% 不出视频总分；缺分项不按 0 分算。
- 标签综合分：当前快照带该标签、可评分的视频中，VideoScore 最高的前 3 条取均值。
- 草稿自检分（100）：**标签热度 30、标签上升 25、标题–标签匹配 25、标题写法 20**；
  - 标题–标签匹配：规范化标签整句命中或 NLTokenizer 词覆盖率；
  - 标题写法：数字 / 对象 / 行动收益词 / 长度标点的 20 分启发式清单（归一化到 100 后乘权重），**不是流量规律**；
  - 部分标签无样本时，相关分项为「无样本」；四项不全都有效就不出总分；
  - 复评会追加新记录，旧记录不可变。同一快照复评分数会相同；不同快照的分差只说明样本变了。
- 「新上榜」相对上一份可用快照；间隔 >2×采样间隔时不计算名次差；没有历史就显示样本不足，不插值。

当前规则的完整说明也写在 App 的「说明」页和 [完整项目计划](docs/TopicRadar_完整项目计划_v2.md)。

## CoreML、NLP 与分享图

- **CoreML 标题意图**：六类（教程攻略 / 测评避坑 / 清单盘点 / 对比反差 / 情绪故事 / 新闻吃瓜），模型文件随 App 打包，离线推理；详情页展示类别、置信度和 Top 概率。
- 训练数据 235 条真实标题，标签由关键词规则**弱标注**（不是人工 ground truth）；20% holdout 与规则标签的一致率 87.2%。这是 bootstrap 模型，只作为辅助信息，**不进入草稿评分**。
- **MVP 不更新模型**：不下载、不重训、不做服务端推理；若要更新，随 App 版本发布。
- `NLTokenizer`：用于标题分词与标题–标签匹配；详情页有 TF-IDF 关键词及出现次数、标题写法信号。
- **Core Graphics 分享卡**：`ImageRenderer` 生成 1080×1440 PNG，含标题、标签、总分、四项分数、快照时间与规则版本，并用 `ShareLink` 分享。非预测等边界声明不放在卡片上，统一放在 App 的「说明」页。

## 复核资料

| 内容 | 文件 |
|---|---|
| 项目完整计划与边界 | [docs/TopicRadar_完整项目计划_v2.md](docs/TopicRadar_完整项目计划_v2.md) |
| 主要截图 | [docs/screenshots/](docs/screenshots/) |
| 榜单 | [feed.jpg](docs/screenshots/feed.jpg) |
| 统计 | [stats.jpg](docs/screenshots/stats.jpg) |
| 热点详情 | [detail.jpg](docs/screenshots/detail.jpg) |
| 多点在榜的排名轨迹 | [timeline.jpg](docs/screenshots/timeline.jpg) |
| 标签详情 | [tag-report.jpg](docs/screenshots/tag-report.jpg) |
| 草稿编辑 | [draft-editor.jpg](docs/screenshots/draft-editor.jpg) |
| 系统评分结果 | [draft-score.jpg](docs/screenshots/draft-score.jpg) |
| 分享体检卡 | [share-card.jpg](docs/screenshots/share-card.jpg) |
| 说明页 | [data-info.jpg](docs/screenshots/data-info.jpg) |
| 说明页 · 评分口径 | [info-scoring.jpg](docs/screenshots/info-scoring.jpg) |
| 说明页 · 模型与边界 | [info-boundary.jpg](docs/screenshots/info-boundary.jpg) |

## 工程结构与测试

```text
app/
  TopicRadar/              SwiftUI 应用（App / Models / Analysis / Data / Persistence / UI）
  TopicRadarTests/         8 个单元测试
  TopicRadarUITests/       5 个 UI 测试（含远程路由 fixture 测试）
  TopicRadar.xcodeproj     XcodeGen 生成并已提交
  project.yml
models/TitleIntent.mlmodel  CoreML 源模型（另编译到 Resources/TitleIntent.mlmodelc）
data/                       8 份原始快照 + bootstrap 标题训练集 + 校验和
scripts/                    build_seed.py / export_dev_remote.py / pull_bilibili_snapshots.py / train_title_intent.swift / build_title_intent_dataset.py
docs/                       完整计划、调研、截图
```

最终验证（2026-12-27，iPhone 16 / iOS 18）：

- **单元测试：8/8 通过**。覆盖真实种子解码、标签归一化、趋势计数、分数边界、无样本不出总分、CoreML 离线预测。
- **UI 测试：6/6 通过**（本地 fixture server 运行中）：榜单/统计/草稿页、详情页、草稿保存与系统评分、复评追加记录、体检卡导出、标签详情、说明页及其评分与边界内容、搜索与多点在榜时间线、远程 manifest 路由。
- UI 测试的远程路由测试会在本地 fixture server 没有启动时自动 `XCTSkip`；其余测试无需网络。

UI 测试命令：

```bash
python3 scripts/export_dev_remote.py
python3 -m http.server 8765 --bind 127.0.0.1 --directory dist &
cd app
xcodebuild -project TopicRadar.xcodeproj -scheme TopicRadarUITests \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -derivedDataPath /tmp/TopicRadarDerived test
```

## 与完整计划的已知差异

MVP 第一版优先保证「真实数据 + 主流程 + 可验证技术点」，以下还不是计划里的最终形态：

- 目前种子是 **8 份日级 GitHub 历史快照**，不是 Windows 30 分钟采集的实时数据；尚无 hotword（`hotwords` 为空数组）；
- 远程路由读取的是单个版本化 `seed_bundle.json`，不是计划里的 `feed.json / tags.json / hotwords.json` 分文件；
- 远程 loader 是 manifest → bundle 顺序请求（不是 TaskGroup 并发拉多文件），也无持久化的远程 last-known-good；本地种子与内存数据可离线；
- 草稿用本机 JSON 持久化（`Application Support/TopicRadar/drafts.json`），不是 SwiftData；草稿只有本机，不上传；
- CoreML 标签是规则弱标注而非人工标注；意图分类只作展示，不参与评分；
- 「我的领域」是字面包含匹配，不是语义理解；热门来自历史快照，不能当实时榜；
- Windows 采集器、Cloudflare Pages 项目和真实远程 URL 尚未创建；`data` 分支已准备为 Pages 的静态数据源。完整部署方案见计划第 6 节。

## 许可与引用

- 数据来源：[BiliBili-Analyzer](https://github.com/BlackishGreen33/BiliBili-Analyzer)（`result` 分支，MIT，数据来自 B 站公开接口）；引用时请保留来源链接。
- CoreML 训练集与模型为本地生成，只作课程项目演示。
- 本项目仅用于课程 / 个人非商业用途；不提供官方数据接口、不保证数据完整性、不预测流量。
