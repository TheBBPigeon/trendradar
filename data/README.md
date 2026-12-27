# 本地数据（开发期）

## B 站真实快照

`bilibili_analyzer_snapshots/` 里有 8 份 B 站热门快照，下载自：

- 仓库：[BlackishGreen33/BiliBili-Analyzer](https://github.com/BlackishGreen33/BiliBili-Analyzer)
- 分支：`result`（目录 `result/`）
- 日期：2026-12-19 17:56 ～ 2026-12-26 18:53（Asia/Shanghai，日级）
- 每份 619–657 条；原始数据来自 B 站公开热门接口，**不是官方 SLA / 全站榜单**。
- 代码仓库标注 MIT；数据引用请保留来源链接。数据仅用于课程项目和本地开发。

`SHA256SUMS` 记录本地副本的校验值。需要重新拉取时运行 `scripts/pull_bilibili_snapshots.py`（需要 GitHub 可达）。

这些快照经过 `scripts/build_seed.py` 清洗，生成：

```
app/TopicRadar/Resources/seed_bundle.json
```

App 默认离线读取这个 Bundle 种子；不会在运行时访问 GitHub。等 Windows 采集与静态托管准备好后，把 `AppConfig.route` 切到远程即可，见根目录 README。

## 标题意图 bootstrap 数据集

`title_intent_training.json` 有 235 条来自上述快照的真实标题，分 6 类。标签是**关键词规则弱标注**（`scripts/build_title_intent_dataset.py`），不是人工标注。CoreML 模型只做辅助展示，不计入草稿评分。

- `training rows` 188，`holdout` 47（固定随机种子）
- holdout 与规则标签的一致率：87.2%
- 六类：教程攻略 / 测评避坑 / 清单盘点 / 对比反差 / 情绪故事 / 新闻吃瓜
- 模型：`models/TitleIntent.mlmodel` → `app/TopicRadar/Resources/TitleIntent.mlmodelc`
- 训练 / 评估脚本：`scripts/train_title_intent.swift`
- MVP 不下载、不重训、不更新模型。
