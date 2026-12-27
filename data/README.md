# 数据说明

## B 站快照

`bilibili_analyzer_snapshots/` 收录 9 份日级 B 站热门快照，下载自 [BiliBili-Analyzer](https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result) 的 `result` 分支。

- 时间：2026-12-19 17:56 ～ 2026-12-27 19:00（Asia/Shanghai）。
- 每份 619–666 条，最新 666 条；数据来自 B 站公开热门接口，不是实时榜或全站排行榜。
- 代码仓库标注 MIT；数据引用保留来源链接，仅用于课程项目与本地开发。
- `SHA256SUMS` 为本地副本的校验值；重新下载运行 `python3 scripts/pull_bilibili_snapshots.py`（需要 GitHub 可达）。脚本固定 8 个文件的已知 SHA-256，限制响应大小，校验通过后才原子替换，不会重新定义校验基准。

`python3 scripts/build_seed.py` 将这些快照转换为 `app/TopicRadar/Resources/seed_bundle.json`；App 默认从 `https://tjutrendradar.space` 的静态包加载，远程不可用时回退到该 Bundle，不访问 GitHub。

转换时会去重 `bvid`、限制标题 / 标签 / 互动数范围，并只保留允许的 HTTPS 视频链接与封面。App 读取 Bundle 或远程包前还会再做一次完整校验。

## 标题意图训练集

`title_intent_training.json` 有 235 条来自上述快照的真实标题，分 6 类。标签由关键词规则弱标注，不是人工标注。

- 划分：188 train / 47 holdout（固定随机种子）。
- holdout 47 条与规则标签的一致率：87.2%。
- 六类：教程攻略 / 测评避坑 / 清单盘点 / 对比反差 / 情绪故事 / 新闻吃瓜。
- 标签生成：`scripts/build_title_intent_dataset.py`；模型训练：`scripts/train_title_intent.swift`。
- 模型：`models/TitleIntent.mlmodel` → `app/TopicRadar/Resources/TitleIntent.mlmodelc`。只作辅助展示，不计入草稿评分；MVP 不下载、不重训、不更新模型。
