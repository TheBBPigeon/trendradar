# B 站热门 / 热搜历史数据源（数据补充调研）

> 日期：2026-12-26
> 用途：给「自媒体热点雷达」补历史数据。先找现成的，再决定要不要自己从今天开始存。
> 结论先说：**没有 B 站官方免费开放的「热门榜全量历史 API」**；但有 5 类可用的历史数据集，粒度和语义不同，不能混着用。

## 0. 先给结论

| 你要的 | 首选 | 粒度 | 覆盖 | 拿到什么 |
|---|---|---|---|---|
| **历史热门视频 + 标题 + 标签 + 互动** | [BiliBili-Analyzer 的 `result` 分支](https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result) | 每日（部分日期多次） | 2024-04-03～2024-12-31（272 天）；2025-01-01～01-04 仅 4 天；2026-06-10～2026-12-26（193 天） | `title / tags / UP / views / like / coin / favorite / share / reply / danmaku / desc`，单次最新快照 639 条 |
| **历史热搜词（最近 69 天）** | [hot-search-archive](https://github.com/data-x-api/hot-search-archive)（DataXAPI） | 每 4 小时读，公开数据是**日聚合** | 2026-10-17～2026-12-24，69 天，5,171 条 | `topic / best_rank / peak_heat / first_seen / last_seen / times_seen / readings`，**没有标题、没有标签、没有视频** |
| **超长历史（2019–2026）的官方「每周必看」** | [BiliPicks](https://arxiv.org/html/2610.38416v1)（HKU，Harvard Dataverse） | 周 | 371 期，13,758 个视频，2019-03-22～2026-05-07 | 标题、UP、分类、推荐语、互动计数、评论/弹幕、封面分析；**编辑精选，不是热榜** |
| **2023 年以前的每周必看（轻量 JSON）** | [CCH21/BilibiliPopular](https://github.com/CCH21/BilibiliPopular) | 周 | 241 期，2023-11-02 为止 | 原始 JSON + 处理后的 CSV（没有 tags 字段） |
| **超长历史的每日标题 + 链接（无统计）** | [iiecho1/hot_searches_for_apps](https://github.com/iiecho1/hot_searches_for_apps) | 日（小时内多次抓取后按天去重） | 2023-10-23 起，但有断档 | 一天约 100–150 条 `标题 + B 站视频链接`；**无排名、无热度、无标签** |
| **小时级** | 自己从今天开始采，或看 [China Trending Topics Hourly](https://www.kaggle.com/datasets/showlcw/china-trending-topics-hourly-weibo-douyin-baidu) | 小时 / 超短窗口 | 后者 2026-10-30～2026-11-03，仅约 5 天 | 只能当样例；别指望它给你「本周」 |

**最推荐：`BiliBili-Analyzer` 的 `result` 分支**——它是唯一一个我找到的、**近期、有标题、有 tags、有互动指标、日级、可整批下载**的 B 站热门视频历史。  
**第二推荐：`hot-search-archive`**——补「热搜词」这条线，但不是视频数据。  
**BiliPicks** 很长、很学术，但它是「编辑每周挑的视频」，不能叫「热门榜」；拿来做长期品类/标题变化可以，做「热度趋势」不行。

---

## 1. 三个层次：热门 ≠ 排行榜 ≠ 每周必看

B 站有几种看起来都叫「榜」的东西，历史数据必须标清是哪一种：

| 名称 | 接口 / 来源 | 含义 | 历史是否现成 |
|---|---|---|---|
| **综合热门** `popular` | 我们直接调 `api.bilibili.com/x/web-interface/popular`，会变 | 首页热门流（算法混合），不是严格名次榜 | ❌ 没有官方历史；只能从今天采 |
| **全站排行榜** `ranking/v2` | `api.bilibili.com/x/web-interface/ranking/v2?rid=0&type=all` | 全站排行榜，通常 100 条；分区榜同理 | ❌ 接口只给当前；社区归档主要存这个 |
| **热搜词** | `s.search.bilibili.com/main/hotword`（约 50 词） | 搜索热词，**不是视频** | ✅ 有 DataXAPI 等日档 |
| **每周必看** | `api.bilibili.com/x/web-interface/popular/series/list`；详情 `popular/series/one?number=` | 编辑每周挑的 8–50 个视频 | ✅ 有第三方长期数据集；官方列表可拿期号 |

- iiecho1 的归档代码用的其实是 **`ranking/v2?rid=0&type=all`**（全站排行榜），不是 `popular`；它按天把多次抓到的标题/链接合并去重。
- BiliBili-Analyzer 的数据源是 **B 站热门 API（popular）+ tags + up**；它保存的是**某次抓取时的快照**，不是「当天完整榜单的唯一官方版本」。
- 任何「历史排行」都只是某个时间、某种接口的样本；答辩时说清楚页面名、接口名、抓取时间。

---
## 2. 首选：BiliBili-Analyzer 的 `result` 分支

**入口**
- 在线看板：<https://bilibili-analyzer.vercel.app/>
- 仓库：[BlackishGreen33/BiliBili-Analyzer](https://github.com/BlackishGreen33/BiliBili-Analyzer)（MIT）
- 数据分支：[`result`](https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result)
  - `result/list.json`：所有快照索引（按时间倒序；最新 → 最早）
  - `result/2026-12-26T18-53-14+0800.json`：具体快照

**我核对到的内容（2026-12-26）**

- `result` 分支约 **1,098 个快照 JSON**，覆盖 **469 个不同日期**：
  - 2024-04-03～2024-12-31：272 个日期
  - 2025-01：仅 4 个日期
  - 2026-06-10～2026-12-26：193 个日期
- 最新快照：`2026-12-26T18-53-14+0800`，`video` 数组 **639 条**。
- 单条字段（实测）：
  `bvid / url / cover / title / UP / mid / views / duration / pubdate / tags / dimension / desc / tid / shortLink / rights / pubLocation / statLike / statCoin / statFavorite / statShare / statReply / statDanmaku / upMeta`
- `tags` 里不仅有普通标签，还有频道：
  `tags.firstChannel`（一级分区）、`tags.secondChannel`、`tags.ordinaryTags[]`
- `upMeta` 里有 UP 主粉丝数（抓取时）；`views` 等是快照时计数。
- README 说：每日 12:00 UTC+8 左右抓；GitHub Actions 自动提交到 `result` 分支；数据来自公开 API。

**为什么把它排第一**
- 只要标题+标签+指标做历史分析，这个分支直接就是结构化 JSON；
- 你可以在 App 里离线 Bundle 「最近 N 天精选样本」；
- 在线看板已有「90 天时序、跨日 diff、标签筛选、单日聚合」可参考；
- 许可 MIT；数据来自公开接口，但仍需注明来源。

**使用注意**
- **有断档**：2025-01-04 之后到 2026-06-10 前没有数据；别画一条连续的「这两年趋势线」，只能按有数据的时段说。
- 同一日期有时多次快照（比如 2026-12-16 有两次）——先选每天固定一个时间或最新快照，别把同一天多次当多天。
- `views`、`like` 等是**抓取时值**，不是视频发布时的值；老视频的累计数天然更高，比较要注明。
- 它只说明「抓取当时在热门 API 里」；不等于全站客观排名。
- 用之前把数据日期、快照时间显示在 UI 上；不要和你的「实时采集」混在一起算「趋势」。

---

## 3. 最近 69 天的 B 站热搜词：hot-search-archive（DataXAPI）

**入口**
- 仓库：<https://github.com/data-x-api/hot-search-archive>（代码 MIT；数据引用要求署名）
- PyPI：<https://pypi.org/project/hot-search-archive/>
- 直接下载（B 站 2026-12 月）：<https://raw.githubusercontent.com/data-x-api/hot-search-archive/main/data/bilibili/2026-12.csv>
- B 站档案页：`data/bilibili/2026-10.csv` … `2026-12.csv`（按月）
- 每天一个网页示例：<https://dataxapi.com/zh/tools/hot-search/bilibili/2026-10-30/>

**我核对到的字段与覆盖**

- 2026-10-17 至 2026-12-24，**69 天不缺**，5,171 行；B 站热搜每天约 50 条；
- CSV 字段：`date, topic, best_rank, peak_heat, first_seen, last_seen, times_seen, readings`
- 每 **4 小时读一次**（00、04、08、12、16、20 点左右）；一次抓取读到的最高名次/最高热度合并为当天一行；
- 2026-12-02 及以前每天只存一张（`readings=1`），之后通常 `readings=6`；
- 同一天同一话题一行；`times_seen` 是“当天读到它在榜几次”，`first_seen`/`last_seen` 是当天首末次读到的时间（北京时间）；
- **没有**：视频标题、BV 号、tags、UP 主、播放/点赞数。

**能怎么用**
- 做「热搜词首次出现 / 在榜时长 / 最高名次 / 热度峰值」的 69 天回溯；
- 做「热词 × 热门视频标题」的交叉补充：热搜词是主题，热门视频能补标题/标签；
- **不能**拿它当「视频热度」，也不能把 `peak_heat` 与视频播放量相加（量纲不同）。

**局限**
- 两次读数之间上去又下来的话题可能没被记到；
- 数据是 DataXAPI 这家第三方从公开榜采集的，不是 B 站官方存档；引用请按仓库要求写 “DataXAPI 热榜存档”；
- 到我核对的 12-26，页面显示到 12-24（每天凌晨补前一天）；演示前要确认最新日期。

---

## 4. 超长历史（周级）：BiliPicks（2019–2026，学术数据集）

**是什么**：HKU 一篇论文发布的 B 站「每周必看」数据集。

- 论文：[BiliPicks: Seven Years of Weekly Platform Curation on Bilibili](https://arxiv.org/html/2610.38416v1)（arXiv:2610.38416，2026-10-28）
- 数据集 DOI：<https://doi.org/10.7910/DVN/RCDO59>（Harvard Dataverse）
- 规模：**371 期、13,758 个视频，2019-03-22～2026-05-07**；115 个品类
- 内容：期号/主题/日期；视频标题、UP、分类、时长、发布时间、推荐语、互动计数；约 4,779 万条一级评论、1.257 亿条弹幕、13,739 张封面；还有封面特征、派生聚合表
- 体量：完整数据约 **9.43 GiB / 126 个文件**（评论、弹幕分片占大部分）；做标题/标签分析不必全下，可只下聚合表
- 轻量获取：看板项目 [LINKK-CN/bilipicks-dashboard](https://github.com/LINKK-CN/bilipicks-dashboard) 的 README 给出 Dataverse 文件 ID，例如：
  - `videos.csv`：file id `14379056` → `https://dataverse.harvard.edu/api/access/datafile/14379056`
  - `weeks.tsv`：`14379007`
  - `cover_features.tsv`：`14378956`
  - 它还自带约 13 MB 的 `data/*.parquet`（派生表）

**能怎么用**
- 7 年品类变化、标题/封面的长期风格、UP 主入选轨迹、主题推荐语变化；
- 对「内容选题」做长期叙事：「哪些品类在每周必看里份额上升」。
- 评论/弹幕适合做受众语言，但论文说弹幕只回收了官方计数的 38.4%；不要把它当全量。

**边界（很重要）**
- 这是**平台编辑精选的「每周必看」**，不是「热门榜」/「全站排行榜」；不能叫「B 站热门历史」。
- 互动计数是 2026 年采集时的值，**不是历史当时的计数**；别拿它算「当年热度」。
- 2019 年以前的没有；2026-05-07 之后的没有（截至 2026-12-26）。
- 它的许可是研究/非再识别用途（按 Dataverse README）；别拿评论区文本做再分发。

---

## 5. 老而轻的每周必看：CCH21/BilibiliPopular（2019–2023）

- 仓库：<https://github.com/CCH21/BilibiliPopular>
- `raw_data/week_1.json` … `week_241.json`（241 期，最后到 **2023-11-02**）
- 每期约 8–51 个视频；原始结构 `data.config.number/name/stime/etime` + `data.list[]`
- 每条有 `title / desc / tname / pubdate / duration / owner / stat(view, like, coin, favorite, share, reply, danmaku)` 等
- 没有 tags；没有明确 LICENSE（仓库无 LICENSE 文件）→ 只当研究参考，别直接再分发
- 2023-11 之后没更新；新的周必看可以用 BiliPicks 或官方接口（见 §6）补

---

## 6. 官方「每周必看」历史列表（可拿期号，详情接口有风控）

- 列表接口：`GET https://api.bilibili.com/x/web-interface/popular/series/list`
  - 我 2026-12-26 实测 `code: 0`，返回 **404 条已列出期号**；最新 `number: 405`，`name: "2026第405期 12.18 - 12.24"`；最早 `number: 1`，`2019第1期 03.22 - 03.28`。
  - 每项：`number / subject / status / name`（可得到期号 + 主题 + 日期范围）。
- 详情接口：`GET https://api.bilibili.com/x/web-interface/popular/series/one?number=405`
  - 我直接请求得到 `code: -352`；按社区做法加 WBI 签名后仍返回 `-352`（可能是风控/Cookie 要求）。
  - 结论：**列表能拿期号；详情视频列表不建议靠自己硬抓**，直接用 BiliPicks / 旧数据集或浏览器手工。
- 官方页面：<https://www.bilibili.com/v/popular/weekly?num=405>（需要浏览器；适合人工核对和截图）

---

## 7. 超长每日标题 + 链接：iiecho1/hot_searches_for_apps（有断档）

- 仓库：<https://github.com/iiecho1/hot_searches_for_apps>（MIT；约 407 stars，仍在更新）
- 在线：<https://hotsearch-web.vercel.app/>
- 结构：`archives/哔哩哔哩/YYYY/MM/YYYY-MM-DD.md`
  - 例：`archives/哔哩哔哩/2026/12/2026-12-26.md`（我在 12-26 看到 **125 条**）
  - 2026-12-20 是 143 条
- 每天一条 `+ [标题](https://www.bilibili.com/video/BV...)`
- 代码的实际抓取：`api.bilibili.com/x/web-interface/ranking/v2?rid=0&type=all`（**全站排行榜**，不是 `popular` 热门流）；每小时抓一次，按天去重汇总。
- **只有标题+链接**：无排名顺序（别把文件顺序当榜序）、无热度值、无 tags、无 UP/播放/点赞。
- 覆盖有断档（我核对目录得到）：
  - 2023-10-23 起有；2024 年目录到 10 月，之后缺；2025-01-10 才恢复；
  - 2025 年 12 个月有；2026 年目录从 03 开始，最新到 2026-12-26。
  - **不是逐日连续**；用前先按日期建索引，缺的标出来。
- 适合：补 2023–2026 年「有哪些视频标题上过全站排行榜」的候选池；做词频/标题套路的长线对照。

---

## 8. 想补小时级 / 自己采：现成工具与数据集

| 来源 | 粒度 | 覆盖 | 备注 |
|---|---|---|---|
| [qq3163450460/hot_list](https://github.com/qq3163450460/hot_list) | **小时**（整点） | 你部署之后 | 6 平台（含 B 站）；Docker；SQLite/MySQL；有历史查询 API；**没有现成的公有历史**，要自己跑 |
| [player0718/bilibili-hot-analyzer](https://github.com/player0718/bilibili-hot-analyzer) | 每次手动/定时 | 你跑之后 | Python + SQLite；支持热门 + 20 个分区榜；字段含标题/UP/播放/点赞/投币/收藏/分享/评论/弹幕/时长/分区 |
| [kibuouo/dynamicData](https://github.com/kibuouo/dynamicData) | 每 18 小时（Actions；UTC 2026-10-01 起） | 自部署/云端数据库 | 每次最多 200 热门 + 100 全站排行榜；SQLite/D1 历史快照；**云端历史不全公开**；有官方风控（-352）时停止翻页，不硬绕 |
| [cffjzsb6r7-cloud/danmaku-radar](https://github.com/cffjzsb6r7-cloud/danmaku-radar) | 每 24 小时 | 上线以来 | 「近 7 天点赞增量 Top 20」不是官方榜；有 `/api/history`；我这次解析 `danmaku-radar-api.onrender.com` 超时，可用性需自己测 |
| [China Trending Topics Hourly（Kaggle）](https://www.kaggle.com/datasets/showlcw/china-trending-topics-hourly-weibo-douyin-baidu) | **小时** | **2026-10-30～2026-11-03，约 5 天** | 22 个榜包含 Bilibili；95 个 hourly 快照/榜；只适合做「小时级样例」 |
| [China Hot Search Daily（Kaggle / HF）](https://www.kaggle.com/datasets/yongxianhe/china-hot-search-daily-douyin-weibo-rednote/data) | 日 | 2026-11-12 起 | 五个平台含 B 站热搜；与 DataXAPI 的 69 天档案可互相对照 |
| [silklinedata/china-trending-daily](https://github.com/silklinedata/china-trending-daily) | 日 | 2026-12-14～12-23（10 天） | 五平台热搜；短 |

> **想真正拿到「小时级排名曲线」**，最可靠的还是从今天起，每 30–60 分钟抓一次 `popular`/`ranking/v2` 并保存时间戳、排名、原始字段。公开历史最多帮你补「日级 baseline」，补不了每小时榜序。

---

## 9. 建议的组合方式

**做「自媒体选题雷达」时，可以这样用历史补充：**

1. **主数据（实时/最近）**：自己从今天起每 30–60 分钟采 `popular`、`hotword`、`ranking/v2`（＋抖音官方）。这是你真正能算「首次上榜/上升」的来源。
2. **历史基线（日级）**：`BiliBili-Analyzer` 的 `result` 分支：**2026-06～2026-12** 的每日热门快照（带 tags、互动）用来做「过去半年，某类标题/标签在热门里长什么样」。只取 2026 这段，避开 2024/2025 的断档。
3. **历史关键词（最近 69 天）**：`hot-search-archive` 的 B 站热搜日档 → 补「某词首次出现、最高排名、在榜时长」。
4. **长线叙事（周级）**：`BiliPicks` → 只作为「每周必看的 7 年品类/标题变化」，别叫「热榜」。
5. **2023 年以前**：`CCH21/BilibiliPopular` 或官方每周必看；只作参考，不用于做「当前热度」。

**展示口径要写清**：

- 「热门」「排行榜」「热搜」「每周必看」四个词在 UI 上分开展示；
- 每条历史写清 `snapshotAt`、`source`、`board`、`capturedAt`；
- 不把不同来源的热度值相加；
- 不用历史快照替代「今天此刻」的数据；
- 历史缺档用空白表示，不插值、不补造。

---

## 10. 来源 / 核对记录（2026-12-26）

- BiliBili-Analyzer：[仓库](https://github.com/BlackishGreen33/BiliBili-Analyzer) / [result 分支](https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result) / [在线看板](https://bilibili-analyzer.vercel.app/)；MIT。实测 `list.json` 最新快照 `2026-12-26T18-53-14+0800`，639 条；`result` 分支 469 个不同日期。
- hot-search-archive：[PyPI](https://pypi.org/project/hot-search-archive/) / [GitHub](https://github.com/data-x-api/hot-search-archive)；实测 raw CSV（jsDelivr）字段 `date,topic,best_rank,peak_heat,first_seen,last_seen,times_seen,readings`；B 站 69 天 5,171 条（10-17～12-24）。
- iiecho1/hot_searches_for_apps：[README / 仓库](https://github.com/iiecho1/hot_searches_for_apps)；实测 `archives/哔哩哔哩/2026/12/2026-12-26.md` 125 条；适配器代码 `app/bilibili.go` 用 `ranking/v2?rid=0&type=all`。
- BiliPicks：[arXiv HTML](https://arxiv.org/html/2610.38416v1) / [DOI 10.7910/DVN/RCDO59](https://doi.org/10.7910/DVN/RCDO59)；[bilipicks-dashboard](https://github.com/LINKK-CN/bilipicks-dashboard)（Dataverse 文件 ID 与轻量下载说明）。
- CCH21/BilibiliPopular：[仓库](https://github.com/CCH21/BilibiliPopular)；实测 `raw_data/week_241.json` 是「2023第241期 10.27 - 11.02」；无 LICENSE。
- 官方每周必看接口：`/x/web-interface/popular/series/list` 实测 404 条，最新 #405（2026-12-18～12-24）；`/series/one?number=405` 实测 -352。
- hot_list、bilibili-hot-analyzer、dynamicData、danmaku-radar：见各自 GitHub README。
- Kaggle：`China Trending Topics Hourly`、`China Hot Search Daily`（见上链接）。
