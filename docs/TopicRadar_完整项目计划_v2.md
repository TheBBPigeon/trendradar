# TopicRadar · 自媒体热点选题雷达 — 完整项目计划 v2

> 方向 3（娱乐）：保留「趋势雷达」题目，把对象从「时尚风格」扩展为「自媒体内容热点」
> 日期：2026-12-27 · iOS 18 / Xcode 16.0 / iPhone 16 模拟器 · 单人项目
> 定位：这是 **当前执行口径**，取代 `自媒体Radar_项目计划_v1.md`。与本文冲突的旧描述，以本文为准。
> **实现状态（2026-12-27）**：可运行的本地 MVP 已完成，见根目录 `README.md`。Windows 采集 / Cloudflare Pages 尚未部署；本文件保留目标方案，实际实现差异见 README。
> **界面口径**：主界面已精简为数据与操作，数据边界、评分口径、模型说明和隐私声明集中在右上角「说明」页。

## 0. 一页摘要

### 0.1 现在做到哪一步

截至 2026-12-27，项目已经有一个**可运行的本地 MVP**：`app/` 内有 SwiftUI 三 Tab、从 GitHub 拉取的 8 份真实 B 站历史快照种子、草稿评分、CoreML 标题意图和分享图；见根目录 `README.md`。**Windows 24h 采集器、Cloudflare Pages 正式部署尚未开始**。下面仍是目标方案与边界说明，不是「已经上线」。

已经确定的关键选择：

1. **产品**：TopicRadar，给 18–24 岁校园 / 垂类新手短视频博主（0–5000 粉）做热点选题雷达。
2. **范围**：MVP 只做 **B 站**，暂不做抖音、YouTube、小红书、微博。
3. **主线**：**榜单 → 热点详情 → 标签统计 → 视频草稿自评**；不做账号、社交、发布、评论抓取。
4. **玩法**：用户自己写标题、填标签（手动输入或「标签抽卡」）→ 保存视频草稿 → 系统立刻按当前快照算分 → 之后可用新快照复评，历史分数不覆盖。
5. **技术指标**：选 **b + d + e**，不选相机 / 麦克风 / CoreMotion / ARKit / WWDC 新特性。
6. **数据链路**：**Windows 24 小时采集机 → SQLite → 导出静态 JSON → Cloudflare Pages → iOS App 用 URLSession 读取**。App 不直接访问 Windows，也不需要公网 IP、端口映射或动态后端。
7. **离线原则**：App 内置最近一份 Bundle 快照；联网失败时仍可看、可评分，但必须显示数据时间和「离线 / 数据较旧」。

当前已经实测确认的基线：

- B 站热门 `.../x/web-interface/popular?ps=50&pn=1..3` 每页 50 条且可翻页；返回标题、BV、UP、分区、播放 / 点赞 / 投币 / 收藏 / 分享 / 评论 / 弹幕等，**不包含视频标签**。
- 视频标签需对 bvid 另调 `.../x/tag/archive/tags?bvid=...`，再按 bvid 缓存。
- 实时热搜 `https://s.search.bilibili.com/main/hotword` 实测返回 **10 条热搜词**，不是 10 个视频；数量以实际返回为准，不能写死。
- 2026-12-27 13:54 的单次网络实测：`api.bilibili.com`、`www.cloudflare.com`、`api.cloudflare.com`、`pages.dev` 可达；iPhone 16 模拟器 Safari 实际打开了 `demo.pages.dev` 和现有 `github.io` 页面。与此同时 `github.com`、`raw.githubusercontent.com`、`tailscale.com` 超时。
- 这些只是**单次可达性测试**，不是永久稳定性保证；正式演示前必须复测自己的 URL。

### 0.2 一句话定位

**给刚起步的校园 / 垂类博主做「选题雷达」：只看与我相关的热点，看懂它为什么在上榜，再用自己写的标题和标签做一次可解释的投稿前自检。**

它是「B 站热门数据 + 我的领域筛选 + 可核对趋势 + 草稿评分」的窄工具，不是第二个今日热榜，也不是爆款预测器。

### 0.3 最终形态

| 层 | 做什么 | 部署在哪 |
|---|---|---|
| 采集层 | 定时抓 B 站热门 / 热搜 / 标签，SQLite 保存历史，生成派生指标 | Windows 常开机上的 Python 定时任务 |
| 发布层 | 生成 `manifest.json` + 版本化 JSON，直传到静态托管 | **Cloudflare Pages（首选）** |
| 展示与本地分析层 | 三个 Tab、CoreML 标题分类、NLTokenizer / TF-IDF、草稿评分、分享图、离线缓存 | Mac 上编译，运行在 iPhone 16 模拟器 / iOS 18 |

没有用户账号，没有自建常驻 HTTP 服务，没有云数据库，也没有实时推送。数据更新是「采集机定时发布 + App 每次启动 / 下拉刷新时拉 manifest」。

### 0.4 边界一句话

> 我们只描述「本次已采集样本里发生了什么」；不承诺流量，不叫「爆款预测」，不编造没采到的历史。

---

## 1. 项目定位

### 1.1 题目与调整

原始方向 3 是「时尚趋势雷达」。本项目保留它的核心结构：

- 趋势雷达：从多条时间快照里看变化；
- 让普通用户能理解趋势、参与趋势。

只把对象从「穿搭风格」换成「自媒体内容热点」，把用户从「普通消费者」换成「内容创作者」。产品名 **TopicRadar · 自媒体热点选题雷达**。答辩第一页和 README 都要主动说明这个变化，避免被误认为偏题。

### 1.2 目标用户与痛点

**目标用户**：18–24 岁、刚开始做短视频的校园博主 / 垂类新手，粉丝约 0–5000。典型领域：AI 工具、学习方法、校园生活。代表用户：小林，大三，运营一个 800 粉的学习方法账号，每天花半小时刷热榜找题。

**两个痛点**：

1. **「热榜很多，但和我没关系」**：榜上的大事件、娱乐内容无法直接用于自己领域，筛不到能做的题。
2. **「知道它热，但不知道怎么写」**：标题、标签、热度是否还在上升，全凭感觉；写稿与发稿前缺少可解释的自检。

### 1.3 核心价值 / 与竞品的差异

| 常见选择 | 它解决什么 | TopicRadar 的不同 |
|---|---|---|
| 今日热榜 / AnyKnew | 聚多个平台的热搜 | 不卖「全网最全」；只看 B 站，围绕我的领域和「能不能拍」 |
| 新榜 / 飞瓜等数据平台 | 专业创作者数据 | 不堆大屏；提供可验证的原始证据和轻度草稿自检，适合学生做课程项目与日常选题 |
| B 站自己的热门 / 热搜 | 给出现在什么热 | 我们自己保存时间快照，才能算新上榜 / 排名变化 / 在榜次数；并解释分项 |
| 通用 AI 标题生成器 | 生成标题 / 脚本 | 不假装懂流量；评分是透明的系统计算，不拿大模型自由生成一个数 |

**差异化一句话**：不只告诉你「什么热」，还告诉你「证据是什么」以及「你这张标题 + 标签的草稿，按当前样本值多少分、分在哪里失分」。

### 1.4 MVP 明确不做

- 不做抖音 / YouTube / 小红书 / 微博；不接广告平台后台数据。
- 不做账号系统、社区、评论、点赞、发布视频、自动抓评论。
- 不做真实「爆款预测」；不训练端到端点击率模型；不承诺爆款。
- 不做全网热点、自动语义聚类、LLM 在线生成脚本。
- 不依赖自建动态 API、Cloudflare Tunnel、Tailscale Funnel 或家庭公网 IP。
- 不采集用户个人数据；草稿只保存在本机。

### 1.5 三种草稿 / 选项的明确关系

- Tab 1「榜单」是 **B 站 `popular` 热门流的时间采样**，不是全站排行榜 `ranking/v2`，也不是「每周必看」。UI 来源文案统一写「B 站热门」，不写「官方全站排行榜」。
- 「热搜词」是搜索热词，**不是视频**；只作信号，和热门视频分开存、分开展示。
- 「抽卡」在新版里只指 **标签抽卡**：从当前快照的标签池抽一组候选标签。v1 的「每日 3 张选题卡 / 从热点自动生成 3 个角度」玩法已被「草稿评分」取代，MVP 不再实现。

---

## 2. 用户流程与页面规格

### 2.1 首次进入

1. 本地加载 Bundle 里的最近快照（无网络也能看到内容）。
2. 引导用户填 3–5 个领域词，例如 `AI工具、学习方法、大学生`；存在本机，用于「与我相关」筛选和标签抽卡池。
3. 显示顶部状态：`B 站热门 · 数据时间 12-27 14:00 · 已是最新` 或 `离线快照 / 数据较旧 / 刷新失败`。
4. 不需要登录、手机号或权限申请。

### 2.2 Tab 1 · 榜单

**顶部**

- 稳定显示 `dataAt`（数据时间）与来源 `B站热门`，不要伪装成实时。
- 「刷新」按钮 / 下拉刷新；展示加载状态、最后成功时间、失败原因摘要。
- 领域设置入口，以及「全部 / 与我相关 / 新上榜 / 正在上升」筛选。

**列表**

每条热点至少显示：

- 名次、标题、UP 主、分区（`tname`）；
- 累计播放、点赞、投币、收藏（有则显示，原始数字，不跨口径相加）；
- 相关标签（从 `tags` 来）；
- 变化标记：`新上榜`、`↑ 5`、`↓ 3`、`在榜 8/12 次`；
- 封面缩略图（加载失败时用本地占位图）。

「与我相关」是本地字面匹配（领域词与标题 / 标签的规范化 token 有交集），UI 要说明规则，不声称是语义推荐。涉及的历史快照不足时，不显示「正在上升」结论，改显示「样本积累中」。

**点击一条进入热点详情**

- 排名时间线：每个真实快照一个点，中间缺采不补、不连线编造；显示首次出现、当前 / 前一名次、在榜次数、最高名次；
- 标签 / 相关词：来自该视频的标签和标题分词，附出现条数；
- 标题分析：规则特征（数字、问句、对比、教程、避坑等）+ CoreML 标题意图类别与置信度；并给 2 条真实标题样本 + 原链接；
- 跨榜信号：同一关键词是否同时出现在「热门」和「热搜词」中（同站、不是跨平台）；只作提示，不并入评分；
- 操作：`看原视频`（外部链接）、`用这个热点写草稿`（带入相关标签，标题由用户自己写）。

### 2.3 Tab 2 · 统计

按规范化后的标签聚合当前热门视频，展示：

- 标签名、关联视频数、当前最好名次、出现条数；
- 当前名次 / 观看 / 点赞 / 收藏 / 投币 / 升降趋势的分项与权重；
- 0–100 的系统综合分、覆盖度（哪些分项有有效数据）、规则版本 `rulesVersion`；
- 可按综合分、出现数、上升、名称排序，并可搜索；
- 点击标签展开：包含的视频、证据时间、计算说明。

**「合并类似标签」的 MVP 规则**

1. 统一 Unicode（NFKC）、去掉首尾空格和前导 `#`、英文字母大小写统一、压缩空格，得到 `canonicalKey`；
2. 用人工维护的小型别名表合并明确同义项，例如 `AI工具` / `AI 工具` / `ai工具`；`displayName` 取出现最多的写法；
3. **不做自动语义合并**：`AI`、`AI绘画`、`AI教程` 是不同标签，不能仅凭相似字面合在一起；算法只能给出候选提示，最终进入别名表必须人工确认；
4. 所有合并与评分都记录规则版本，UI 可展开查看「这个标签由哪些写法合并而来」。

### 2.4 Tab 3 · 视频草稿与系统评分

**这是相对 v1 的主要变化。**

**流程**

1. 进入「新草稿」：输入标题（必填，长度限制），选择标签 1–5 个；
2. 标签可手动输入，也可点「抽卡」。抽卡从当前快照中「有样本」的标签中抽取一组候选；用户可换一组、删掉、改字；抽卡只提供候选，不代替用户选择；
3. 点「保存草稿」→ 本地保存成功 → 系统立刻按当前已加载快照计算「草稿自检分」；显示总分、四项分解、证据（标签在多少个视频中出现、名次证据、标题匹配命中的词）与 `snapshotAt / rulesVersion`；
4. 草稿列表可搜索、编辑、删除；编辑标题或标签后，重新保存生成新的评分记录（旧记录保留）；
5. 数据刷新后，若新快照已到，显示「可复评」。用户点复评 → 用最新快照重算 → **追加**一条记录；不覆盖旧分，列表显示分差；
6. 若来源热点已落榜：在草稿上记录「灵感来源已落榜」，但不自动让草稿失效；评分仍只看当前标签样本。

**草稿对象（本地）**

- `id`、`title`、`tags[]`、`createdAt`、`updatedAt`；
- 可选 `inspirationBVID`（从详情页带入）；
- `scoreRecords[]`：每次评分的 `id`、`createdAt`、`snapshotVersion`、`snapshotAt`、`rulesVersion`、`total`、`coverage`、四项分数、`missingReasons[]`。

**必须遵守**

- 「现场打分 = 系统给分」：只用当前已加载快照的确定性规则计算；不是大模型随口打分，不是用户自选分数。
- 没有有效样本时显示「无样本 / 样本不足」；**不把缺失数据当 0 分**，没有四项有效数据就不显示总分。
- 文案不叫「爆款概率」「流量预测」「必火指数」；可叫「草稿自检分」。
- 离线时如果当前加载的是旧快照，仍可打分，但必须带上该快照时间并标为「数据较旧 / 离线」；不能假装这是最新分。

### 2.5 其他页面

- **数据说明 / 设置**：B 站是公开 Web 接口、非官方 SLA；什么是热门 / 热搜；数据只从开始采集的时间算起；更新节奏；已知断档；评分规则版本；隐私（只存公开信息和本机草稿）；来源与许可链接。
- **Debug 网络页**（技术指标 d 的证据）：最近请求 URL、状态码、耗时、字节数、是否 304、失败信息、当前快照版本、缓存命中、上次成功刷新时间。演示时用此页展示真的发生了网络请求与离线回退。
- **分享**：把最新评分（或热点）导出成图片并调起系统分享面板；不请求相册权限也能完成导出（用文件 URL / ShareLink）。

---

## 3. 数据方案

### 3.1 来源与用途

| 数据 | 来源 | 用途 | 口径与边界 |
|---|---|---|---|
| 当前热门 | `https://api.bilibili.com/x/web-interface/popular?ps=50&pn=1..3` | 主数据：标题、rank、UP、分区、BV、封面、统计 | 这是 `popular`，不是 `ranking/v2`；是我们抓取时看到的顺序；接口无 tags |
| 当前标签 | `https://api.bilibili.com/x/tag/archive/tags?bvid=<bvid>` | 标签聚合、草稿评分、标签抽卡 | 逐 bvid 查；缓存；以接口返回为准 |
| 当前热搜词 | `https://s.search.bilibili.com/main/hotword` | 同站跨榜信号、标题 / 标签关联词 | 是搜索热词、非视频；实测约 10 条，不写死 |
| 历史热门 | [BiliBili-Analyzer `result`](https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result) | 标题分类训练样本、历史标题 / 标签背景 | 日级、不连续；不得拼进当前实时趋势；每次标日期 |
| 历史热搜词 | [hot-search-archive](https://github.com/data-x-api/hot-search-archive) | 背景参考（2026-10-17～12-24 共 69 天，5,171 行） | 日聚合；无标题 / 无视频；不能当视频热度或排名 |
| 研究参考 | BiliPicks 等 | 只用来理解长期变化 | 「每周必看」是编辑精选，**不是热门榜**；不进分数 |

**暂不接入**：抖音（此前已确认暂时不考虑）、YouTube、小红书及其他平台。

### 3.2 采集策略

- 默认频率：**每 30 分钟**一次；若接口限流或耗时高，可退到 60 分钟，频率写进配置并在 UI 说明。
- 每次采样：
  1. 拉 `popular` 第 1–3 页（每页 50，按 bvid 去重，以 API 返回顺序编号名次）；任一页失败则本轮标 `partial`，不进入趋势计算、也不发布，下次调度重试；
  2. 拉 `hotword`，单独保存；
  3. 只对「没有缓存或缓存过期」的 bvid 拉标签，标签缓存至少按 bvid 索引（默认 7 天；手动清缓存）。
- 限速：低并发（初始 1–2 个标签请求并发），小间隔，指数退避；不循环重试、不登录、不绕验证码 / 风控。
- 失败快照只记运行日志，**不覆盖**上一份成功快照；`hotword` 失败也不能解释为「今天没有热搜」。
- 每次运行保存：开始 / 结束时间、请求 URL、HTTP 状态、耗时、响应码、错误摘要。
- 采集脚本与配置放 Windows 常开机；**原始快照、SQLite、日志、密钥都不上传静态托管**。

### 3.3 存储模型

Windows 上使用 SQLite（标准库即可）+ 原始响应归档。建议表：

- `captures(id, board, requested_at, captured_at, status, error, request_meta)`
- `videos(bvid, first_seen_at, last_seen_at, ...)`
- `video_snapshots(capture_id, bvid, rank, title, author, tname, views, likes, coins, favorites, shares, replies, danmakus, pubdate, cover_url, url, PRIMARY KEY(capture_id, bvid))`
- `tags(tag_key, display_name, ...)`
- `video_tags(bvid, tag_key, captured_at)`
- `hotword_snapshots(capture_id, keyword, rank, heat_score)`
- `fetch_cache(bvid, tags_json, fetched_at, status)`

保留规则：结构化历史长期保留；原始响应压缩保留最近 7–14 天（磁盘够可更久）；每次导出只发布最新的一个小包，不在 Pages 上公开整库。

### 3.4 必须可核对的指标

| 指标 | 定义 / 计算 | 前提 |
|---|---|---|
| 首次出现 | 该 bvid 第一次被成功采样到的 `capturedAt` | 真实采样 |
| 新上榜 | 上一份有效快照没有、本份出现 | 必须已有上一份；首次采样不算全员新上榜 |
| 排名变化 | `上一份 rank − 当前 rank`，正数为升 | 相邻有效快照相隔不超过 2×采集周期，否则标「数据断档」，不硬算 |
| 在榜次数 | 当前 item 在最近 24h 有效快照中出现的次数 / 有效快照数 | 窗口内样本够且标明 N |
| 最高名次 | 样本期内 `min(rank)` | 只用有观测的样本 |
| 热搜词关联 | 同关键词同时出现在当前 `hotword` 和标题 / 标签中 | 只是同站信号，不并入主分 |
| 关键词 / 标签频次 | 分词后的词频、TF-IDF 对比，显示出现条数 | 中文用 `NLTokenizer`；低样本不得称趋势 |

**怎么对待空白 / 断档**：没采样就是没采样，不插值、不补假数据、不把历史数据伪装成今天；时间线上用断点表示。

### 3.5 时间、数据质量与版本

- 所有最终时间用带时区的 ISO 8601（如 `2026-12-27T14:00:00+08:00`）；采集机保持系统时钟同步。
- `capturedAt` 是我们的抓取时间；B 站不保证给出榜单官方更新时间，UI 不得称「B 站官方刚刚更新」。
- 每份快照有 `schemaVersion`、`rulesVersion`（评分）、`version`；契约变更要升版本，旧 App 遇到不支持的新 schema 不崩溃，继续用旧快照。
- App 刷新校验：manifest 字段、路径只允许本站相对路径、必需文件齐全、基本数量 / 字段检查；任一文件失败不切换当前快照。
- 过期阈值（可配置）：`now − dataAt ≤ 2×采集周期` 为正常；超过则显示「数据较旧」；超过 24h 显示「数据已过期，仍在使用离线快照」。

---

## 4. 评分设计（v0，透明、可复算）

### 4.1 两个分不能混

- **标签综合分（TagScore，Tab 2）**：当前热门样本中，这个标签下的视频有多强、是否在升。
- **草稿自检分（DraftScore，Tab 3）**：在自己的标题 + 标签下，标签是否有样本、上升与否、标题是否对得上、写法是否具体。
- 两者都是**本 App 在这份采样里的相对排序**，不是平台热度，更不是成功概率。分数不能跨快照直接比较；比较时必须带 `snapshotVersion` 和覆盖率。

### 4.2 统一预处理

1. 当前热门按 bvid 去重；以第 1–3 页的返回顺序给 rank 1…N。
2. 标签按 §2.3 规范化；每个视频的 tags 来自 tags 接口，失败则记录缺失，不能补造。
3. 互动率用 `likes/views`、`favorites/views`、`coins/views`；`views ≤ 0` 时为无效值，不填 0。
4. 同快照内做**百分位归一化**（0–100）：
   - `rankPct = 100 × (N − rank + 1) / N`；
   - `viewPct`：`log1p(views)` 在本快照所有视频中的百分位；
   - `likePct / favPct / coinPct`：对应互动率在本快照中的百分位。
5. 趋势分：仅与上一份有效快照比较；`T = clamp(50 + 50 × (prevRank − rank)/N, 0, 100)`。新上榜、没有上一份或间隔 >2×采集周期 → `trend = null`，并另有「新上榜」标记。
6. **缺失不等于 0**：一个分项无效就不计入该视频的分子分母；`coverage = 有效权重 / 100`。`coverage < 80%` 的视频不出总分（显示各项和缺失原因）。

### 4.3 标签综合分 TagScore v0

**视频分**（100 分）：

| 分项 | 默认权重 | 使用值 |
|---|---:|---|
| 当前名次 | 25 | `rankPct` |
| 观看 | 15 | `viewPct` |
| 点赞 | 10 | `likePct` |
| 收藏 | 10 | `favPct` |
| 投币 | 10 | `coinPct` |
| 升降趋势 | 30 | `T` |

`VideoScore = Σ(有效分项×权重) ÷ Σ(有效权重) × 100`

**标签分**：取当前快照中带该标签、且 `coverage ≥ 80%` 的视频，按 `VideoScore` 取最高 3 条（不足 3 条就全部）求平均。标签页面同时显示关联视频数，避免只看最高分误以为很多人在做；未进入前 3 的视频仍可在明细中查看。无合格视频 → 显示「样本不足」，不给 0 分。

> 这是 v0 产品权重（排名与趋势合计 55，防不了一个爆款把标签抬高，所以 Top 3 取均值并显示关联条数）。权重全部放在 `rulesVersion` 配置里并显示在 UI；达到至少 3 天样本后，检查分布与敏感性再决定是否调参。调参必须改 `rulesVersion`，不得悄悄改。

### 4.4 草稿自检分 DraftScore v0

总分 100，四项：

| 分项 | 默认权重 | 怎么算 |
|---|---:|---|
| 标签热度 | 30 | 所选标签的热度分：沿用 §4.3 的 Top 3 关联视频（按 `VideoScore` 选），对其当前名次 / 观看 / 点赞 / 收藏 / 投币五项按 25/15/10/10/10 重新归一化后求均值；多个标签用有效标签均值 |
| 标签上升 | 25 | 所选标签的趋势分：用上述同一组 Top 3 关联视频的 `T` 均值（需有至少 2 条有效趋势观测，否则缺失）；多个标签取均值 |
| 标题–标签匹配 | 25 | 对每个标签：规范化标签短语若完整出现在标题中得 100；否则用 NLTokenizer 分词后的标签 token 在标题中的覆盖率（0–100）；多个标签取均值 |
| 标题写法 | 20 | 规则自检分：+6 含数字 / 时间 / 范围之一；+5 出现具体对象或场景；+5 含动作或收益信号（教程 / 实测 / 对比 / 避坑 / 清单 / 方法 / 复盘等）；+4 长度约 10–30 字、标点 / emoji 不过量、单句可读。仅作写法检查 |

- **标题–标签匹配**只用字词重合与规范化，不做语义 embedding，也不假装理解「讽刺 / 反话」。
- **标题写法**不来自任何流量实验，只是启发式清单；UI 标注「规则自检，不是爆款规律」。CoreML 的意图类别（教程 / 测评避坑 / 清单盘点 / 对比反差 / 情绪故事 / 新闻吃瓜）显示在热点详情和草稿分析中，但**不把分类置信度直接当质量分**。
- 多个标签最多 5 个；有标签无样本时不按 0 分计入，显示「无样本」。四项中任一项缺失 → 不给总分，只显示已有分项与缺口说明；全部有效才给总分，并显示 `coverage`。
- 复评：用最新快照再次计算同一条草稿；**追加** `scoreRecord`，不修改旧记录。总分变化可展示，但不同 snapshotVersion 的分差只说明样本变了，不说明作品变好 / 变差。
- 评分规则必须能在 App 离线复算（纯本地 Swift，确定性输入 → 确定性输出）；测试用固定 fixture 校验。

### 4.5 判定与文案边界

| 不写 | 改写 |
|---|---|
| 爆款预测 / 必火 / 流量预测 | 草稿自检分 / 当前样本中的相对排序 |
| 平台官方热度 | 本 App 在本次采样里的系统分 |
| 上升趋势（只有一份快照时） | 样本积累中 / 仅显示当前名次 |
| 跨平台共振 | 同站「热门—热搜词」关键词重合（MVP 无跨平台） |
| 因为用了某标题所以会火 | 这些标题特征同时出现，仅作参考 |

---

## 5. 技术架构

### 5.1 总体数据流

```text
Windows 常开机（Python + SQLite）
  B站 popular / hotword / tags
        │ 每 30 分钟采一次；失败不覆盖
        ▼
  normalize → 去重 / 标签规范化 / 指标 → 导出版本化 JSON
        │ 校验通过才发布；Wrangler Direct Upload
        ▼
Cloudflare Pages：https://<project>.pages.dev
  manifest.json
  v/<version>/feed.json
  v/<version>/tags.json
  v/<version>/hotwords.json
        │ HTTPS GET；URLSession + TaskGroup + ETag；超时 / 重试
        ▼
iOS App（SwiftUI，iOS 18）
  URLSession → 校验 → 原子落盘 / 内存快照 → @MainActor UI
  Tab1 榜单 / 详情   Tab2 统计   Tab3 草稿评分
  本地：NLTokenizer / TF-IDF、CoreML 标题分类、Core Image 分享卡
  离线回退：上次成功快照 → Bundle 种子快照
```

**拓扑原则**：Windows 是写入方，Pages 是只读 CDN，App 是只读消费者。App 运行时不直连 B 站；App 不向 Windows 发请求；没有任何入站端口。

### 5.2 iOS 工程结构（目标）

```text
repo/app/
  TopicRadar.xcodeproj
  TopicRadar/
    App/                 TopicRadarApp.swift、应用入口、依赖装配
    Models/              FeedSnapshot、TagStat、Draft、ScoreRecord、Manifest
    Data/
      APIClient.swift      URLSession、超时、ETag、状态码
      SnapshotRepository.swift  刷新编排、TaskGroup、原子切换、离线回退
      SnapshotCache.swift       actor 缓存 / 落盘路径
    Analysis/
      Tokenizer.swift     NLTokenizer 分词、停用词、TF-IDF
      TagNormalizer.swift 和服务器同一规则（有单测）
      TitleFeatures.swift 数字、问句、对比等特征
      TitleIntentClassifier.swift  CoreML 推理
      DraftScoringEngine.swift    本地确定性评分
    Features/
      Feed/ FeedDetail/ Stats/ Drafts/ Settings/ DebugNetwork/
    Persistence/         SwiftData：Draft、ScoreRecord
    Resources/           Seed 快照、TitleIntent.mlmodelc、Assets
  TopicRadarTests/
```

- 状态管理：`@Observable` / `@State`，UI 在 `@MainActor`；不在 View 里做网络或分词。
- 持久化：草稿与评分历史用 **SwiftData**（本地）；服务器快照与 manifest 用 Application Support 下的版本目录；领域词和设置用 UserDefaults。这样重启模拟器仍可离线看到数据与草稿。
- 单例的依赖用协议注入，使 `URLProtocol` stub 和 fixture 可以测试「刷新成功 / 304 / 超时 / 无效 payload / 写入失败」。
- 不用第三方库，不引入 CocoaPods / SPM 外部依赖；只用系统框架 `SwiftUI`、`Foundation`、`NaturalLanguage`、`CoreML`、`CoreImage`、`CoreGraphics`、`UniformTypeIdentifiers`、`SwiftData`（及可选 `AVFoundation`）。

### 5.3 对应技术指标 b + d + e（必须留下证据）

| 指标 | 实现 | 必须能演示 / 截图的内容 |
|---|---|---|
| **b · AI** | `NLTokenizer` 分词 + 停用词 + TF-IDF 关键词 / 标题—标签匹配；CoreML 六类标题意图分类器（教程攻略 / 测评避坑 / 清单盘点 / 对比反差 / 情绪故事 / 新闻吃瓜） | 热点详情显示意图类别 + 置信度；关键词 / TF-IDF 结果可展开；**真实 CoreML 模型文件**在 Bundle 中并能离线推理 |
| **d · 并发 + 网络** | 启动 / 下拉刷新：GET manifest → `withThrowingTaskGroup` 并发拉 feed / tags / hotwords → actor 缓存 → 校验 → 原子切换 → 主线程更新；`Task.detached` 做重分词；`AsyncStream` 汇报进度；超时、1–2 次退避重试、ETag / 304、取消 | Debug 网络页的 URL、状态码、耗时、字节、304、缓存命中、失败；断网时仍显示上次快照；下拉刷新在真网络走通 |
| **e · 图像** | Core Image 对封面做模糊 / 调色，Core Graphics（`UIGraphicsImageRenderer` / `CGContext`）合成 1080×1440 的「草稿体检卡」：标题、标签、分数、分项、数据时间、来源、非预测声明；导出 PNG 并 ShareLink 分享 | 从草稿页导出一张带真实评分和来源的图片；系统分享面板弹出；可再打开图片；封面加载失败时也有占位版本 |

- 不申报 a / c（相机、麦克风、CoreMotion、ARKit 都不可用或不在模拟器验证范围），不申报 f（需要 Xcode 升级）。
- 可选 P2：`AVSpeechSynthesizer` 读「今日热点简报」。它不能替代 e 的证据，e 仍以生成的图片为准。

### 5.4 CoreML 分类器的最小路径

1. 先做关键词 / 规则 baseline（6 类），记录准确率；
2. 从 BiliBili-Analyzer 的 2026 年快照和本机采集标题中选 200–300 条（目标 240 条），人工标注 6 类；同一视频 / 标题组按组切分 train / hold-out，避免泄漏；
3. 用 CreateML 文本分类器训练，导出 `.mlmodel` → 编译后的 `.mlmodelc` 进 App；对比 baseline 的 macro-F1 与混淆矩阵；
4. 若模型不如规则，不硬吹「AI 更准」：保留 CoreML 作为**辅助标签**（显示置信度与「参考」），规则仍是可解释 baseline；真实模型推理仍是 b 的证据；
5. 类别分布、样本来源、训练日期、限制写进技术说明页；模型在 App 离线推理，不在运行时依赖 Windows 服务。**服务器不承担实时推理 API**；若以后更新模型，随 App 版本发布。

### 5.5 网络刷新状态机

```text
启动 / 下拉刷新
  ├─ 读取持久化的 last-known-good → 立即显示
  ├─ GET manifest（no-cache；校验 schemaVersion / 版本）
  │    ├─ 版本相同 → 结束（不重复下载）
  │    └─ 新版本 → TaskGroup 拉 feed/tags/hotwords
  │         ├─ 全部成功且校验通过 → 暂存 → 原子替换 last-known-good → 更新 UI
  │         └─ 任一失败 / 超时 / 校验失败 → 保留旧快照；显示失败原因与最后成功时间
  └─ 没有任何本地快照 → 读 Bundle Seed（标记「离线种子」）
```

- 超时：单请求有超时（例如 10–15 秒），重试 1–2 次后退避；取消当前页面刷新时 Task 被取消并清理。
- 缓存：同一版本的快照按 version 缓存；manifest 用 `.reloadIgnoringLocalCacheData` 或查询参数防旧；`If-None-Match` / ETag 协商，304 不重下载。
- 网络基础 URL 配置集中在 `AppConfig`；使用 `https://<project>.pages.dev`（不能写死不存在的项目名）。ATS 用默认 HTTPS，不添加明文例外。

### 5.6 性能与小工程约束

- 150 条视频 / 快照，JSON 与本地处理体量很小；HTML 不是 App 依赖，不内嵌 WebView。
- 列表按需加载封面并缓存；所有图片解码 / 图像合成不在主线程。
- 需要 `.mlmodelc` 的加载失败 / 模型输出非法时有 fallback：显示「分类暂不可用」，不使页面崩溃；b 的证据仍来自正常路径。
- 所有 analytics 只上报本地日志，不接第三方统计 SDK。

---

## 6. 静态部署方案（当前方案）

### 6.1 结论与拓扑

- **首选 Cloudflare Pages，Wrangler Direct Upload**；默认域名 `https://<project>.pages.dev`。项目名在第一次创建时确定，若别名已被占用，Cloudflare 会加随机后缀——以实际创建结果为准，之后写进 AppConfig / README。
- 不使用 GitHub Actions 或 Git 集成构建；不把 Cloudflare API Token 放进 App。
- 不暴露 Windows 的任何端口；不使用 Cloudflare Tunnel / Tailscale Funnel / DDNS。静态文件托管平台负责公网 HTTPS。
- GitHub Pages 仅作备选考虑：现有 `*.github.io` 页面可读，但本网络 `github.com` 超时，不适合作为主部署链路。
- 这是**只读的公开数据 CDN**：无用户上传、无账号、无写接口。

### 6.2 静态目录契约

```text
public/
  _headers
  manifest.json
  v/20261227T1430/
    feed.json
    tags.json
    hotwords.json
```

`manifest.json`（小、易校验；App 的入口）：

```json
{
  "schemaVersion": 1,
  "version": "20261227T1430",
  "generatedAt": "2026-12-27T14:32:10+08:00",
  "dataAt": "2026-12-27T14:30:00+08:00",
  "collectorIntervalMinutes": 30,
  "rulesVersion": "v0.1",
  "files": {
    "feed":     "v/20261227T1430/feed.json",
    "tags":     "v/20261227T1430/tags.json",
    "hotwords": "v/20261227T1430/hotwords.json"
  },
  "sha256": {
    "feed": "<hex>",
    "tags": "<hex>",
    "hotwords": "<hex>"
  }
}
```

- `version` 用 UTC 时间戳 / 等价唯一串；`dataAt` 是这一包的样本时间；`generatedAt` 是导出时间。
- `feed.json`：`schemaVersion`、`version`、`dataAt`、`items[]`。每个 item：`bvid`、`rank`、`title`、`author`、`tname`、`url`、`cover`、`pubdate`、`tags[]`、`stats {view,like,coin,favorite,share,reply,danmaku}`、`trend {prevRank?, delta?, isNew, onListCount24h, observedSnapshots24h, trendStatus}`；时间线以 `[{capturedAt, rank|null}]` 的点列存储，缺测留空。
- `tags.json`：标签规范化后的 `tagKey / displayName`、关联视频数、聚合指标、分项分、总分、覆盖度、`rulesVersion`、生成时间。
- `hotwords.json`：`capturedAt`、`items[{rank, keyword, heatScore}]`；与视频分开，不混入 `feed` 的排名。
- 时间线 / 趋势只基于我们自己的 SQLite；若历史快照不足，字段可为 null 并带 `missingReasons`，不填假数字。
- 服务端可加的检查：JSON 可解析、必需字段存在、popular 至少 1 条、tags 文件完整、`version` 递增、文件小、没有本地路径 / 密钥；通过才发布。

### 6.3 缓存策略

`public/_headers`（Cloudflare Pages 支持；具体写法以[官方文档](https://developers.cloudflare.com/pages/configuration/headers/)为准）：

```text
/manifest.json
  Cache-Control: no-cache, max-age=0

/v/*
  Cache-Control: public, max-age=31536000, immutable
```

- `manifest.json` 永远取新鲜；数据文件路径含 `version`、内容不变，可长期缓存；
- App 的 manifest 请求用 `.reloadIgnoringLocalCacheData`，或加 `?t=<now>`；成功后按 `version` 缓存数据；
- 不要覆盖旧版本文件。每个版本放新目录（Cloudflare Pages 保留旧部署 30 天 / 最近 100 个；详见[Limits](https://developers.cloudflare.com/pages/platform/limits/)）。服务端磁盘保留长期历史。

### 6.4 第一次部署（D0 要跑的步骤）

在 Windows 服务器上：

1. 准备 Python 3.11+、Node LTS；建 `C:\TopicRadar\` 目录，放采集 / 导出脚本。Python 用标准库 + 少量已确认可安装的 HTTP 库均可；关键是能在 Windows 任务计划程序里非交互运行。
2. 建 Cloudflare 账号，创建一个 **Pages Edit 权限的 API Token**；把它和 Account ID 只放进 Windows 用户级环境变量，例如 `CLOUDFLARE_API_TOKEN`、`CLOUDFLARE_ACCOUNT_ID`；不要 commit，不进 App，不出现在任何导出的 JSON 里。
3. 首次登录 / 建项目：
   ```bat
   npx wrangler login
   npx wrangler pages project create topicradar
   npx wrangler pages deploy public --project-name topicradar
   ```
   第一次也可以直接 `deploy` 让它提示创建项目。命令成功后记下实际 `<project>.pages.dev` 地址。定时任务里使用环境变量中的 API Token 而非交互登录。
4. 先用一份真实但**不含私密信息**的 manifest + 数据包部署占位；从 Mac 和 iPhone 16 模拟器各打开 `https://<project>.pages.dev/manifest.json`，确认 200、TLS 正常、JSON 正确。
5. 验证通过后，才接上真实采集 / 导出；把最终 base URL 写进 `AppConfig` 与 README。**目前还没有实际创建项目或上传，这是待办而不是既成事实。**

### 6.5 Windows 上的常驻与定时

- Windows 电源设置：接通电源时永不睡眠；关闭自动休眠；重启后自动登录并让计划任务可启动。任务设置「错过后尽快启动」。
- 任务计划程序（Task Scheduler）：
  - `TopicRadar-Collect`：每 30 分钟跑一次采集；写日志，失败用下次调度重试；
  - `TopicRadar-Publish`：每小时（或每次成功采集后）导出并发布；与采集用锁文件 / 单实例保护，避免同时写库。
- 每次流程：采集 → normalize / derive → 导出到临时目录 → 校验 → 写日志 → `wrangler pages deploy` → 部署后 GET manifest 验证版本。**任何一步失败就跳过本次发布，保留上一份最后好数据。**
- 服务器不是数据唯一备份：保留最近 2–3 份本地已验证的 `public` 目录和 SQLite；需要时可手动重发上一版本。
- 不需要固定公网 IP；本机处于 NAT 后也可发布（Wrangler 出站 HTTPS 即可）。若 Windows 断网 / 关机，只是停止更新，Pages 上的旧文件仍能服务。
- 日志保留至少 7 天；记录成功 / 失败、HTTP 码、快照版本、部署结果。页面上用 `dataAt / lastSuccessAt` 让用户看到 freshness，不另造「系统在线」假象。

### 6.6 频次与免费限制（纠正 v1 口径）

- Cloudflare 的 **500 builds / 月**（免费）是 **Git 推送触发的云端 build**；我们的 **Wrangler Direct Upload 不执行云端 build，不能把 500 次套在直传上**（是否计入以账号控制台实际显示为准）。所以直传的节奏不需要按 500 次/月来压。
- 仍要遵守：免费版 **单站 20,000 个文件、单文件 25 MiB**；部署历史保留 30 天 / 最近 100 个部署。以官网当前文档与账户实际限额为准。
- 我们的选择：**采集每 30 分钟一次；静态发布每小时一次**（必要时每次采集后发也行）。这样 manifest 与线上版本节奏一致、便于演示「刷新后更新」，也不会把整库放上 CDN。
- 每次发布只带「最新版本」的 3 个文件和 manifest，并保留 `_headers`；历史留在 Windows 的 SQLite，不在 Pages 上堆全部快照。

### 6.7 App 如何拿到更新

1. 用户在 App 点刷新 / 冷启动：先显示本地 last-known-good；
2. `GET https://<project>.pages.dev/manifest.json`；
3. version 与本地不同 → `TaskGroup` 拉对应 3 个文件 → 校验 → 原子写入；
4. 失败 → 继续使用上一次成功快照，顶部显示原因和上次成功时间；
5. 新数据不需要重新安装 App；只有改代码 / 模型 / Bundle 种子才重新构建安装。

「用户会更新数据和网络」「服务器维护数据」在本计划里统一理解为：**Windows 持续发布，App 每次刷新拉取最新静态包；不引入推送、账号或在线推理**。

### 6.8 已验证的网络事实与不能保证的部分

2026-12-27 13:54（Asia/Shanghai）单次测试，来源是 Mac shell 加 iPhone 16 模拟器 Safari：

| 目标 | 结果 |
|---|---|
| `api.bilibili.com` | 200，约 0.27s |
| `www.cloudflare.com` | 200，约 3.2s |
| `api.cloudflare.com` | 可达（404 是裸路径的正常响应） |
| `demo.pages.dev` | 200；**模拟器 Safari 实际加载成功** |
| 现有 `*.github.io` 页面 | 200，约 1.4–2.0s；**模拟器 Safari 实际加载成功** |
| `github.com` / `raw.githubusercontent.com` | 超时（约 12s） |
| `api.github.com` | 200，约 0.5s |
| `tailscale.com` | 超时（Funnel 路线当前不推荐） |
| `dash.cloudflare.com` 的 curl | 403（机器人防护，不能据此判断浏览器是否可用） |

- 模拟器共享 Mac 网络栈（Apple DTS 的说明，见文末）；我们只验证了 Safari 打开现有 demo 站，**还没有验证自己项目的 URL，也没有用 URLSession 实测** → D0 验收。
- **不能保证永久稳定**：单次成功不代表校园网、CDN、DNS 或接口未来不变。因此保留 Bundle 种子 + last-known-good + 过期提示；演示前 24h 复测。
- Cloudflare Pages 的 Dashboard / Wrangler 登录真实操作也还没做；成功创建项目和上传是 D0 gate。

### 6.9 备选与不选的方案

- **GitHub Pages**：读已有 `*.github.io` 页面可用，但当前网络 `github.com` 和 raw 超时，不把 `git push` / Actions 作为主链路；若日后要作镜像，可用可达的 GitHub API 重新评估，成本不纳入 MVP。
- **Vercel**：本次 200 可达，但只当未测备选，不增加维护面。
- **Cloudflare Tunnel / Tailscale Funnel / ngrok**：仅在未来需要实时写入型 API 才考虑；当前静态读取不需要，Tailscale 主站在本网络还超时。Quick tunnel 每次 URL 会变，更不能做稳定依赖。
- **Cloudflare R2**：可行但不必要；Pages 免费文件额度足够。
- 不做公网 IP + DDNS + 端口映射：把家庭网络暴露成写入 / 动态服务，风险高且对课程 MVP 无收益。

### 6.10 安全 / 回滚 / 演示前检查

- 只采公开数据；不抓评论、不下载视频、不绕登录 / 验证码；低频请求；页面保留来源链接和采集时间。
- 静态 CDN 完全公开；因此不发布 SQLite、原始日志、账号 token、设备信息或草稿。
- Token 只存 Windows 环境变量（最小权限、必要时定期轮换）；`.env`、日志不得进公开仓库或 App Bundle。
- App 校验 manifest 的 `schemaVersion`、相对路径、文件 SHA-256、大小和字段后再替换；中途失败不破坏旧缓存。
- 发布前保留上一份可重发的 `public`；部署失败时 Cloudflare 生产保持旧版；部署后 GET 验证版本，失败就重发旧版本。
- 演示前：Windows 开机 / 电源不睡、任务成功、manifest `dataAt` 近、`/v/...` 可打开、模拟器联网刷新成功、关闭网络再打开 App 仍有 Bundle/缓存、草稿评分 / 复评可演、导出分享图可打开。

---

## 7. 交付物与工程目录

```text
repo/
  docs/                         调研、数据源、本计划、演示脚本
  server/
    topicradar_collector/       采集、规范化、SQLite、派生、导出
    scoring_config.json         v0 权重 / 版本（与 App 共享同一份规则常量）
    tests/                      解析、缓存、别名、缺失值测试
  app/                          Xcode 工程（SwiftUI）
  public/                       Wrangler 上传的生成目录（发布时生成）
  README.md                     运行、部署、数据来源、边界、演示步骤
```

- `public/` 每次由导出脚本重建；不手改线上 JSON。
- Windows 实际数据目录（SQLite / 原始响应 / 日志）不在 `public/`，也不进入交付的公开附件。
- 交付 / 答辩材料：5 分钟演示、录屏备份、架构图、数据来源与算法页、CoreML 评估摘要、网络日志截图、生成的分享图、竞品对比。

---

## 8. 最短实施排期（D0–D6）

> D0 当晚必须先开始采集。数据采集越早开始，后面的「上升 / 在榜 / 复评」越有东西可讲；没有历史快照就无法回填**我们自己口径的**时间线。

| 天 | 做什么 | 当天验收 |
|---|---|---|
| **D0** | Windows 采集脚本、SQLite、首次导出；建 Cloudflare Pages 项目并试直传；在 Mac 和模拟器实测自己的 URL；开始每 30 分钟采 | 至少 1 份真实快照（当晚再等到第 2 份）；自建 `manifest.json` 200；App 未写也要先把数据链跑通 |
| **D1** | 解析 / 规范化 / 去重 / `new / rank_delta / onList` / 24h 窗口 / 缺失规则；标签别名与聚合；评分 v0 与单测；固定导出契约 | 两份真实快照能算出「新上榜」「↑位」；标签综合分有分项与覆盖度；离线 fixture 全部通过 |
| **D2** | SwiftUI 工程、Tab 框架、启动读 Bundle 种子、Tab 1 榜单 + 领域筛选 + 数据时间 / 来源 / 空状态 | 模拟器打开看到真实快照；断网也有内容；列表可下拉刷新 |
| **D3** | 热点详情（排名时间线、标签、热词、标题特征、原链接、跨榜）；Tab 2 聚合标签与评分明细 | 点一条热点能看到可核对证据；统计页可排序 / 搜索；数字带时间与来源 |
| **D4** | Tab 3：写标题 / 输入标签 / 标签抽卡 / 保存草稿 / 系统现场评分 / 复评历史；SwiftData | 草稿保存后立刻出分项；刷新后再评分追加历史；无样本时不出假分 |
| **D5** | b：NLTokenizer / TF-IDF + 标注 240 条并训练 CoreML 六类分类器；e：Core Image/CG 导出 1080×1440 分享卡 + ShareLink；d：TaskGroup / ETag / actor / Debug 网络日志 / 超时回退 | CoreML 真实推理截图；导出一张带分数与 dataAt 的图；飞行模式仍能看；网络日志能看到状态码 / 304 / 耗时 |
| **D6** | 完整验收、空数据 / 断网 / 取消 / 无效 JSON 测试；README、架构图、竞品对比、5 分钟讲稿、录屏备份；演示前最终复测 | 关网络能完整演一遍；所有 b/d/e 有证据页；线上 URL 是新鲜的 |

**时间不够时的取舍顺序**：先保「采集 + 静态发布 + 榜单 → 统计/详情 → 草稿评分」的主闭环，再保 b/d/e 的真实证据；砍掉 TTS、额外统计图、超过 3 页翻页、锦上添花的动效。**不要砍掉**离线回退、`snapshotAt` 和「无样本」处理——它们不是装饰，是可信度的一部分。

---

## 9. 验收与测试

### 9.1 数据与部署

- 同一 bvid 在两份快照相隔 30 分钟的样本里：能正确算出 `new` / `rank_delta`；首次采样不把全部判为「新上榜」；断档不计算。
- 标签规范化：`AI 工具` ≡ `ai工具`；`AI` ≠ `AI绘画`；别名可撤销；缺失 tags 不被当成空数组写回。
- 采集失败（超时 / HTTP 错误 / B 站业务错误码）不覆盖成功快照；`hotword` 失败不显示「没有热搜」。
- 导出的 manifest 在 Mac 上 `curl` 成功；模拟器 Safari / Safari 可访问；App 的 URLSession 实际走通；URL、版本、`dataAt` 三者一致。
- 部署失败 / 校验失败 / 文件缺失 → 旧版仍可用；部署验证后清理测试数据，不把测试快照发布成「最新」。
- 至少一份完整包能离线打开；模拟器重启后仍读得到上次成功缓存。

### 9.2 App / 评分

- 冷启动无网络：Bundle Seed 显示「离线种子」；有缓存则显示上次成功 + 过期标记。
- 新 manifest 到达：三个文件并发拉取成功才替换；中途终止或校验失败回退旧快照；进度指示不卡主线程。
- 断网 / 超时 / 取消 / 304 / 非法 JSON / 空列表，各有一条可重复的测试路径。
- 草稿保存 → 立即有系统分；无样本标签或历史不足 → 不出总分、明确原因；复评追加记录且旧分不覆盖。
- 评分 fixture 的期望值与实现一致；UI 明确显示 `rulesVersion / snapshotVersion / dataAt`。
- `NLTokenizer` 中文分词、TF-IDF 结果有可核对的 token；CoreML 分类器离线运行；模型 / 分类失败时有 fallback。
- 分享图包含：草稿标题、标签、分数 / 分项、数据时间、来源与「非爆款预测」声明；无网络也能导出（缺封面用占位）。
- 相机 / 麦克风 / AR 等未使用，不需要相关权限；App 不请求不必要权限。

### 9.3 5 分钟答辩结构

| 时间 | 内容 |
|---|---|
| 0:00–0:35 | 小林 + 两个痛点；方向 3 的「时尚 → 自媒体内容」解释 |
| 0:35–1:10 | 数据从哪来：B 站热门 + 热搜 + 标签；Windows 采集 → Cloudflare Pages → App；时间线与边界 |
| 1:10–3:05 | 演示：榜单 / 我的领域 → 详情证据 → 统计 → 写标题 + 抽标签 → 保存草稿 → 系统分项 → 刷新后复评 → 分享图 |
| 3:05–4:10 | 技术：b（NLTokenizer/CoreML 分类）、d（TaskGroup/缓存/304/离线回退）、e（Core Image 分享卡）；如何保证分数可解释 |
| 4:10–5:00 | 差异化：不是第二个热榜、不是爆款预测；局限（只做 B 站、只从开始采样算趋势、断档不补）；下一步 |

---

## 10. 风险与边界

| 风险 | 当前应对 |
|---|---|
| B 站接口改字段、限频、风控或不可用 | 低频采样、缓存、退避；采集失败保留最后好快照；接口响应校验；答辩标注「公开 Web 接口，非官方 SLA」；准备离线演示 |
| CDN / 校园网断网 | Bundle Seed + last-known-good；显示数据时间与过期；演示前复测；不把「今天 200」说成保证 |
| Windows 睡眠 / 关机 / 重启 / 时钟错 | 不睡眠、任务自启动、错过任务尽快运行；时间同步；计划任务日志；演示前手工看 |
| GitHub 写入不可用 | 主链路用 Cloudflare Pages Direct Upload；GitHub Pages 不进入关键路径 |
| 历史断档 / 样本少 | 明确显示样本数与时间线空段；不插值；没有两份有效快照就不显示排名变化 |
| 「分数」被理解成爆款概率 | 叫「草稿自检分」；展示分项、权重、覆盖率、规则版本；声明不承诺流量、不构成创作建议 |
| 标签同义 / 歧义合并错误 | 只做明确规范化 + 人工别名；不做自动语义合并；UI 可查看合并来源 |
| CoreML 分类效果一般 | 先规则 baseline；报告 hold-out 结果与混淆矩阵；模型只作辅助标签 + 置信度，不拿它当分数依据 |
| 封面加载失败 / 版权 | 加载失败用占位图；只显示公开封面与原始链接；不下载 / 转载完整视频 |
| 时间不够 | 保主闭环 + b/d/e；P1（TTS、复杂动效、额外图表）可砍 |
| 题目方向被质疑 | 文档 + 答辩第一页说明方向 3 的扩展；保留「趋势雷达」与参与玩法；若老师不接受，再回退（不在当前计划内） |

**事实边界**：

- 热门是 B 站 `popular` 的抓取时样本，不是全站客观实时排名，也不是官方承诺的趋势指数；
- 我们算出的「趋势」是相邻快照里的名次 / 出现变化，不是官方趋势分；
- 从 D0 才有的小时级采样不能回填；公开历史数据只作背景 / 训练样本，只标实际日期；
- 评分、标题分析、抽卡都是规则 / 系统结果，不是流量承诺；
- 只做课堂演示与个人非商业使用；数据来源、日期、许可逐项标注。

---

## 11. 立即执行清单（按顺序）

1. **D0 数据先跑**：Windows 上写最小采集 / 落库 / 导出；第一份真实快照保存；30 分钟后第二份；检查 `new` 与 `rank_delta` 有真实结果。
2. **D0 发布前门**：创建 Cloudflare Pages 项目，Wrangler Direct Upload 试传占位 manifest；从 Mac、模拟器 Safari、App URLSession 三处确认可达（目前前两者只验证过 demo 站）。
3. **冻结 JSON 契约**：`manifest` / `feed` / `tags` / `hotwords` 的字段、版本、缺失语义先写单测，再写 UI。
4. **SwiftUI 主流程**：先做离线种子 → 榜单 → 详情 → 统计 → 草稿评分；所有页面把 `dataAt` / 来源 / 样本不足放在明显位置。
5. **b / d / e 证据侧**：CoreML 分类器、网络日志 / 离线回退、分享图分别做，不等到答辩前一夜才补。
6. **连续采集**：Windows 任务计划持续跑，页面只发布最新小包；保留 last-known-good；每日检查旧快照是否成功入库。

### 本版采用的两个执行假设（如与你本意不同请指出）

- 「服务器维护数据和分词神经网络」按 **服务器只负责采集、统计、导出；分词与标题分类模型随 App 离线运行** 落地；不在服务端暴露推理接口，也不做在线模型下载。
- 「用户会更新数据和网络」按 **App 启动 / 下拉刷新时拉最新 manifest，不引入推送或实时长连接** 落地。

---

## 参考与核对记录

- Cloudflare Pages — Direct Upload：https://developers.cloudflare.com/pages/get-started/direct-upload/
- Cloudflare Pages — Limits（文件、构建、部署保留）：https://developers.cloudflare.com/pages/platform/limits/
- Cloudflare Pages — Headers（`_headers`）：https://developers.cloudflare.com/pages/configuration/headers/
- Apple DTS 关于模拟器共享 Mac 网络的回答：https://developer.apple.com/forums/thread/808339?answerId=867982022#867982022
- B 站热门接口：`https://api.bilibili.com/x/web-interface/popular?ps=50&pn=1`（2026-12-26 实测）
- B 站热搜：`https://s.search.bilibili.com/main/hotword`（2026-12-26/27 实测约 10 条）
- B 站视频标签：`https://api.bilibili.com/x/tag/archive/tags?bvid=...`
- BiliBili-Analyzer `result`：https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result
- hot-search-archive：https://github.com/data-x-api/hot-search-archive
- 网络到各域名的实际测试时间：2026-12-27 13:54 CST（单次）；详细数据在会话记录与部署实测记录中。
