# 数据说明

## 来源与范围

`bilibili_analyzer_snapshots/` 收录了 9 份日级 B 站热门快照，下载自 [BiliBili-Analyzer](https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result) 的 `result` 分支。上游代码仓库标注 MIT，数据来自 B 站公开热门接口；引用时请保留来源链接。

数据是热门流的历史采样，不是实时榜或全站排行榜。当前 `hotwords` 为空，未接入热搜词榜。

## 快照清单

采集时间均为 Asia/Shanghai。

| 采集时间 | 条数 |
|---|---:|
| 2026-12-19 17:56:14 | 639 |
| 2026-12-20 17:59:24 | 653 |
| 2026-12-21 19:38:37 | 632 |
| 2026-12-22 19:11:22 | 619 |
| 2026-12-23 19:17:08 | 632 |
| 2026-12-24 19:16:08 | 639 |
| 2026-12-25 19:25:01 | 657 |
| 2026-12-26 18:53:14 | 639 |
| 2026-12-27 19:00:56 | 666 |

- `SHA256SUMS` 记录 9 个原始文件的校验值。
- `python3 scripts/pull_bilibili_snapshots.py` 使用固定的 SHA-256 白名单校验或重新下载快照；脚本限制响应大小，校验通过后才原子替换，不会重新定义校验基准。
- 重新下载需要 GitHub 可达；App 运行时不访问 GitHub。

## 种子构建

```bash
python3 scripts/build_seed.py
```

脚本读取 `bilibili_analyzer_snapshots/` 中的快照，清洗并生成 `app/TopicRadar/Resources/seed_bundle.json`：

- 去重 `bvid`，丢弃非法标识与无效条目，按原始顺序生成排名；
- 限制标题、作者、分类、标签、互动数和时长的有效范围；
- 视频链接与封面只保留符合 HTTPS 域名白名单的地址；
- 记录每份快照的 `snapshotID` 与 `capturedAt`，并按相邻快照间隔的中位数生成 `intervalMinutes`；
- 当前产物包含 9 份快照、最新 666 条，`intervalMinutes` 为 1444。

当前发布到 `https://tjutrendradar.space` 的 bundle 为 3,717,824 字节，SHA-256 为 `4e890fcb0980efd0c60ef15346c26068e288a357b5238d6204262ed23a219d18`。App 默认从该静态端点加载；远程不可用时回退到内置种子。

App 在读取内置种子或远程 bundle 前还会执行完整的结构校验，具体约束见 [技术说明](../docs/技术说明.md)。

`server` 分支的 Windows Server 采集器首次运行时会幂等导入这 9 份历史快照到本地 SQLite，之后追加每日新快照并导出同一 schema 2 协议；定时任务不会改写本目录的原始种子文件。

## 标题意图训练集

`title_intent_training.json` 包含 235 条来自上述快照的真实标题，分为 6 类。标签由关键词规则弱标注，不是人工标注。

- 划分：188 条训练集 / 47 条 holdout，固定随机种子。
- holdout 与规则标签的一致率：87.2%。该指标不代表人工标注准确率。
- 类别：教程攻略 / 测评避坑 / 清单盘点 / 对比反差 / 情绪故事 / 新闻吃瓜。
- 标签生成：`scripts/build_title_intent_dataset.py`；模型训练：`scripts/train_title_intent.swift`。
- 模型：`models/TitleIntent.mlmodel` → `app/TopicRadar/Resources/TitleIntent.mlmodelc`。模型随 App 打包，离线推理，只作辅助展示，不计入草稿评分，也不在运行时下载或重训。
