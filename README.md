# TopicRadar

**面向 B 站内容创作者的 iOS 热点分析与草稿自检工具。**

TopicRadar 将每日 B 站热门快照整理为可检索的选题样本：在榜单中观察排名变化，在统计页查看标签趋势，并为标题与标签草稿提供基于当前样本的检查。分析、评分与标题意图推理均在本机完成。

![TopicRadar 榜单首页](docs/screenshots/feed.jpg)

## 功能

- **榜单**：浏览当前热门，按标题、UP 或标签搜索，使用领域词、新上榜、正在上升筛选；热点详情包含作者、排名轨迹、标签、标题写法、TF-IDF 关键词、CoreML 标题意图及原视频链接。
- **统计**：按规范化标签聚合，支持按综合分、上升、热度、关联数排序；标签详情展示热度、上升指数、覆盖度和代表视频。
- **草稿**：填写标题并添加 1–5 个标签；标签可手输、从建议中添加或抽卡。标签抽卡每次追加一个未选标签，保留已有选择。保存后立即评分，复评追加历史记录。
- **分享**：在本机生成 1080×1440 的「草稿体检卡」，通过系统分享面板导出。
- **离线优先**：默认加载远程静态数据包；加载或校验失败时自动回退到内置种子。草稿、领域词和评分历史均保存在本机。

## 发布信息

| 项目 | 内容 |
|---|---|
| 当前版本 | 1.0（1） |
| 平台 | iOS 18+ · iPhone |
| 构建环境 | Xcode 16 · SwiftUI · 无第三方依赖 |
| 当前数据 | 9 份日级快照，2026-12-19 至 2026-12-27；最新 666 条，中位采样间隔 1444 分钟 |
| 数据服务 | `https://tjutrendradar.space`（manifest schema 2）；内置种子作为离线回退 |
| Windows Server 采集 | `server` 分支：每 24 小时采集 B 站热门、标签与热词，落 SQLite 并导出同一 schema 2 静态包 |
| 已验证环境 | iPhone 16 模拟器 · iOS 18 |

## 运行

在 Xcode 中打开 [TopicRadar.xcodeproj](app/TopicRadar.xcodeproj)，选择 scheme `TopicRadar` 和 iPhone 16 模拟器后运行。真机运行需在 Xcode 签名设置中选择自己的开发团队。

```bash
cd app
xcodebuild -project TopicRadar.xcodeproj -scheme TopicRadar \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -derivedDataPath /tmp/TopicRadarDerived build CODE_SIGNING_ALLOWED=NO
```

工程文件已生成并提交。修改 [project.yml](app/project.yml) 后，使用 XcodeGen 重新生成工程：

```bash
cd app
xcodegen generate
```

## 数据

- 默认来源：`https://tjutrendradar.space/manifest.json`，随后按 manifest 指定的版本路径加载 `seed_bundle.json`。
- 数据快照：9 份日级 B 站热门快照，2026-12-19 17:56 至 2026-12-27 19:00（Asia/Shanghai），每份 619–666 条。
- 内置种子：[seed_bundle.json](app/TopicRadar/Resources/seed_bundle.json)，与当前线上 bundle 逐字节一致。
- 原始快照与许可说明：[data/README.md](data/README.md)。
- 数据协议、加载流程和校验规则：[docs/技术说明.md](docs/技术说明.md)。

当前线上包的标识：

```text
bundle SHA-256  4e890fcb0980efd0c60ef15346c26068e288a357b5238d6204262ed23a219d18
bundle bytes    3717824
dataAt          2026-12-27T19:00:56+08:00
```

以下数据更新命令在仓库根目录执行：

```bash
python3 scripts/pull_bilibili_snapshots.py   # 校验或下载白名单快照
python3 scripts/build_seed.py                # 清洗并生成 seed_bundle.json
python3 scripts/export_dev_remote.py         # 生成 manifest schema 2 与 dist/
```

将 `dist/` 内容更新到 `data` 分支并推送后，Cloudflare Pages 会自动部署到 `https://tjutrendradar.space`。运行时加载失败会回退到内置种子，不中断使用。

## Windows Server 采集

`server` 分支提供仅依赖 Python 标准库的 Windows Server 采集器。它定时抓取 B 站公开热门流、视频标签和独立搜索热词，成功后写入 SQLite，并按同一 manifest schema 2 协议生成 `dist/`；失败不会覆盖上一份可用数据。计划任务安装脚本以每日一次（24 小时）注册运行，并可选自动推送 `data` 分支。

部署、任务注册、发布凭据、参数和测试说明见 [server/README.md](server/README.md)。Windows 采集器不参与在线推理；App 仍只读取静态 JSON，并在远程不可达时回退到内置种子。

## 测试

验证环境：2026-12-27，Xcode 16，iPhone 16 / iOS 18 模拟器。

- **单元测试 22/22 通过**：快照装载与校验、趋势与评分、标题分析、CoreML、路由默认值、标签抽卡过滤，以及 12 项异常输入与远程安全测试。
- **UI 测试 7/7 通过**：三个 Tab、详情、草稿保存与复评、标签抽卡、分享卡、标签详情、说明页、搜索、时间线和远程加载。
- **线上验证通过**：`https://tjutrendradar.space` 的 manifest、bundle 大小与 SHA-256 校验一致；App 通过真实域名完成远程加载测试。

```bash
cd app

# 在仓库根目录执行单元测试
xcodebuild -project app/TopicRadar.xcodeproj -scheme TopicRadar \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -derivedDataPath /tmp/TopicRadarDerived test CODE_SIGNING_ALLOWED=NO

# 在仓库根目录启动本地 fixture（另一个终端）
python3 scripts/export_dev_remote.py
python3 -m http.server 8765 --bind 127.0.0.1 --directory dist

# 在仓库根目录执行 UI 测试
xcodebuild -project app/TopicRadar.xcodeproj -scheme TopicRadarUITests \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -derivedDataPath /tmp/TopicRadarDerived test CODE_SIGNING_ALLOWED=NO
```

UI 测试中的本地用例强制使用内置种子；远程 fixture 未启动时，远程路由用例会跳过。其余测试不需要网络。

## 项目结构

```text
app/       iOS 应用、Xcode 工程与测试
data/      原始 B 站快照与标题意图训练集
docs/      技术说明与界面截图
models/    CoreML 模型
scripts/   数据下载、清洗、发布与模型训练脚本
server/    Windows Server 24 小时采集、SQLite 与静态包发布
```

## 文档

- [技术说明](docs/技术说明.md)：架构、数据契约、安全校验、评分规则、存储与发布。
- [数据说明](data/README.md)：快照清单、校验值和标题意图训练集。
- [界面截图](docs/screenshots/)：榜单、统计、详情、草稿、分享卡与说明页。

## 已知限制

- 数据来自 B 站公开热门流的历史采样，不是实时接口，也不是全站排行榜或官方 SLA。
- 当前内置种子与线上包仅包含视频热门快照；`server` 分支采集器会另行写入 `hotwords`，但当前 App 界面尚未展示热搜词榜。
- 评分仅表示当前样本内的相对表现，不是流量预测或创作结果保证。
- 领域词按标题、UP、分区和标签做规范化文字匹配，不做语义理解。
- 草稿、评分历史和领域词仅保存在本机；不提供账号、云同步或多设备同步。
- 标题意图模型使用规则弱标注数据训练，推理结果仅作辅助展示，不计入评分。

## 数据来源与声明

- 榜单数据来自 [BiliBili-Analyzer](https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result) 的 `result` 分支；上游代码仓库标注 MIT，数据来自 B 站公开热门接口。引用或再分发数据时请保留来源链接与原始许可信息。
- 「Bilibili」和「B 站」是其权利人的商标。本项目为独立项目，与哔哩哔哩无隶属、合作或背书关系，不提供官方数据接口，也不保证数据完整性或可用性。
- 应用不下载视频、不抓取评论，不收集账号或个人信息。
