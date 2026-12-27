# TopicRadar

**面向 B 站内容创作者的 iOS 热点分析与草稿自检工具。**

TopicRadar 将每日 B 站热门快照整理为可检索的选题样本：在榜单中切换日期观察当日排名与跨期变化，在统计页查看标签趋势，并为标题与标签草稿提供基于当前样本的检查。分析、评分与标题意图推理均在本机完成。

![TopicRadar 榜单首页](docs/screenshots/feed.jpg)

## 功能

- **榜单**：浏览最新热门，按标题、UP 或标签搜索，使用领域词、新上榜、正在上升筛选；下滑后显示“顶部”按钮。
- **历史榜单**：切换任意已加载快照查看当日排名；每个出现过的视频均可进入详情。详情始终汇总全部快照，显示最近在榜时的数据、完整排名轨迹与每期名次，退出榜单后的日期保留为「未上榜」。
- **热点详情**：包含作者、标签、标题写法、TF-IDF 关键词、CoreML 标题意图及原视频链接。
- **统计**：按规范化标签聚合，支持按综合分、上升、热度、关联数排序；标签详情展示热度、上升指数、覆盖度和带封面的代表视频，点击视频可进入完整视频详情；统计页下滑后同样显示“顶部”按钮。
- **草稿**：填写标题并添加 1–5 个标签；标签可手输、从建议中添加或抽卡。标签抽卡每次追加一个未选标签，保留已有选择。保存后立即评分，复评追加历史记录。
- **分享**：在本机生成 1080×1440 的「草稿体检卡」，通过系统分享面板导出。
- **离线优先**：默认加载远程静态数据包；加载或校验失败时自动回退到内置种子。草稿、领域词和评分历史均保存在本机。

历史榜单与完整记录示例：[历史榜单](docs/screenshots/history-board.jpg) · [详情中的全部记录](docs/screenshots/history-detail.jpg)。

远程失败回退时的提示与重试入口：[远程回退提示](docs/screenshots/remote-fallback.jpg)。

标签代表视频与跳转示例：[代表视频封面](docs/screenshots/tag-report.jpg) · [视频详情](docs/screenshots/tag-video-detail.jpg)。

回顶按钮示例：[榜单](docs/screenshots/back-to-top.jpg) · [统计](docs/screenshots/stats-back-to-top.jpg)。

## 发布信息

| 项目 | 内容 |
|---|---|
| 当前版本 | 1.0（1） |
| 平台 | iOS 18+ · iPhone |
| 构建环境 | Xcode 16 · SwiftUI · 无第三方依赖 |
| 当前数据 | 9 份日级快照，2026-12-19 至 2026-12-27；最新 666 条，中位采样间隔 1444 分钟 |
| 数据服务 | `https://tjutrendradar.space`（manifest schema 2）；内置种子作为离线回退 |
| 已验证环境 | iPhone 16 模拟器 · iOS 18 |

## 运行

推荐直接打开仓库根目录的 [TopicRadar.xcworkspace](TopicRadar.xcworkspace)；它引用 [TopicRadar.xcodeproj](app/TopicRadar.xcodeproj)，也可以直接打开后者。

1. 在 Xcode 顶部工具栏选择 scheme `TopicRadar`。
2. 在 scheme 右侧的运行目标中选择 `iPhone 16`（iOS 18）模拟器。
3. 点击左上角 Run 按钮，或按 `⌘R` 运行。

如果运行目标中没有 iPhone 16：打开 Xcode 菜单 `Window > Devices and Simulators`（`⇧⌘2`），确认 `iPhone 16` 模拟器存在；也可以从 `Xcode > Open Developer Tool > Simulator` 启动 Simulator。真机运行需在 target 的 Signing & Capabilities 中选择自己的开发团队。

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

将 `dist/` 内容更新到 `data` 分支并推送后，Cloudflare Pages 会自动部署到 `https://tjutrendradar.space`。运行时加载失败会回退到内置种子，不中断使用；榜单和统计页会显示具体原因与「重试远程数据」按钮，且下拉刷新始终会重新发起远程请求。

## 测试

验证环境：2026-12-27，Xcode 16，iPhone 16 / iOS 18 模拟器。

- **单元测试 27/27 通过**：快照装载与校验、历史榜单独立性、跨快照完整详情、远程刷新重试与恢复、趋势与评分、标题分析、CoreML、路由默认值、标签抽卡过滤，以及 14 项异常输入与远程安全测试。
- **UI 测试 10/10 通过**：三个 Tab、详情、历史榜单与完整记录、远程回退提示与重试、榜单与统计回顶、标签视频封面与详情跳转、草稿保存与复评、标签抽卡、分享卡、标签详情、说明页、搜索、时间线和远程加载。
- **线上验证通过**：`https://tjutrendradar.space` 的 manifest、bundle 大小与 SHA-256 校验一致；App 通过真实域名完成远程加载测试。

```bash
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
```

## 文档

- [技术说明](docs/技术说明.md)：架构、数据契约、安全校验、评分规则、存储与发布。
- [数据说明](data/README.md)：快照清单、校验值和标题意图训练集。
- [界面截图](docs/screenshots/)：榜单、历史榜单与完整详情、统计、草稿、分享卡与说明页。
- [答辩 PPT](docs/defense/TopicRadar_5分钟答辩.pptx) · [PDF 预览](docs/defense/TopicRadar_5分钟答辩_预览.pdf)：5 分钟项目答辩材料。

## 已知限制

- 数据来自 B 站公开热门流的历史采样，不是实时接口，也不是全站排行榜或官方 SLA。
- 当前版本仅接入视频热门快照；未接入热搜词榜。
- 评分仅表示当前样本内的相对表现，不是流量预测或创作结果保证。
- 领域词按标题、UP、分区和标签做规范化文字匹配，不做语义理解。
- 草稿、评分历史和领域词仅保存在本机；不提供账号、云同步或多设备同步。
- 标题意图模型使用规则弱标注数据训练，推理结果仅作辅助展示，不计入评分。

## 数据来源与声明

- 榜单数据来自 [BiliBili-Analyzer](https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result) 的 `result` 分支；上游代码仓库标注 MIT，数据来自 B 站公开热门接口。引用或再分发数据时请保留来源链接与原始许可信息。
- 「Bilibili」和「B 站」是其权利人的商标。本项目为独立项目，与哔哩哔哩无隶属、合作或背书关系，不提供官方数据接口，也不保证数据完整性或可用性。
- 应用不下载视频、不抓取评论，不收集账号或个人信息。
