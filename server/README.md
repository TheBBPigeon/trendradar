# TopicRadar Windows Server 采集器

该目录实现 `main` 分支预留的 Windows 端工作流：

```text
B 站公开接口 → 采集与校验 → SQLite → schema 2 静态包 →（可选）data 分支
```

采集器只使用 Python 标准库，不需要 Node、Swift、数据库服务或第三方 Python 包。它不登录 B 站、不读取 Cookie，也不抓评论或下载视频。

## 采集内容

- 热门视频：`https://api.bilibili.com/x/web-interface/popular`，默认最多 14 页、50 条/页、最终保留 700 条。
- 视频标签：`https://api.bilibili.com/x/tag/archive/tags`，逐条补充并缓存 30 天；单个标签请求失败时回退缓存或空标签，不阻断整次快照。
- 搜索热词：`https://s.search.bilibili.com/main/hotword`，与视频榜分开存储，写入 bundle 顶层的 `hotwords` 字段。
- 历史种子：首次运行时把 `data/bilibili_analyzer_snapshots/` 的 9 份历史快照导入 SQLite，避免新采集数据从单点开始。

接口返回后会验证 `bvid`、互动数、时长、日期、标签、URL 白名单和 schema 2 的 16 MiB 上限。热门响应不包含视频标签，因此标签通过独立接口补充；B 站可能返回的 HTTP 封面地址会在域名白名单校验后升级为 HTTPS。请求带超时、响应大小上限、指数退避和对 `-412/-509` 等限流码的重试。

## 一次完整运行

要求 Python 3.10+（已在 Python 3.12 环境验证），工作目录为仓库根目录：

```powershell
python -m server.cli run
```

它会依次完成：

1. 首次导入仓库中的历史快照（幂等）。
2. 采集一份新的日级快照，并写入 `server/data/topicradar.sqlite3`。
3. 从 SQLite 中最近的快照构建 `server/dist/`：
   - `manifest.json`（schema 2）
   - `v/<sha256>/seed_bundle.json`
   - `_headers`
   - `index.html`
   - `README.md`
4. 校验 bundle 的 SHA-256、字节数和与 iOS `SeedLoader` 对齐的结构约束。

`server/data/`、`server/logs/` 和 `server/dist/` 都是本地运行产物，不提交到 `server` 分支。

常用参数：

```powershell
# 小规模快速验证，不逐条请求标签
python -m server.cli run --max-pages 1 --max-items 5 --skip-tags

# 完整采集并强制刷新标签缓存
python -m server.cli run --refresh-tags

# 仅查看 SQLite 和最近一次运行状态
python -m server.cli status

# 不联网，只把数据库中的快照重新导出为静态包
python -m server.cli export
```

默认的标签补充是串行请求，每次间隔 0.25 秒；首次完整采集标签需要几分钟，后续 30 天内复用缓存。网络错误或限流时最多重试 3 次；连续 3 个视频的标签请求失败会熔断本轮剩余标签请求，而热门快照仍会正常导出。

## 每 24 小时执行

Windows Server 使用任务计划程序。以管理员身份在仓库根目录运行：

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\server\scripts\install_scheduled_task.ps1 `
  -At "03:00" `
  -PythonPath "C:\Program Files\Python312\python.exe"
```

脚本默认：

- 创建名为 `TopicRadar Bilibili Collector` 的任务；
- 用 `New-ScheduledTaskTrigger -Daily` 设置一次/24 小时的触发器；
- 以 `SYSTEM` 账户运行，不需要交互登录；
- 错过计划时间后补跑（`StartWhenAvailable`）；
- 禁止同一任务并发实例（`IgnoreNew`）；
- 最多重试 3 次，间隔 15 分钟，单次最长运行 6 小时；
- 日志写入 `server\logs\collector.log`，滚动保留 5 份。

如只需当前登录用户运行，可加 `-RunAsCurrentUser`。查看或移除任务：

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\server\scripts\check_scheduled_task.ps1
powershell.exe -ExecutionPolicy Bypass -File .\server\scripts\uninstall_scheduled_task.ps1
```

## 自动更新 `data` 分支

静态包生成后，默认只落本地 `server\dist\`。安装任务时加 `-PublishDataBranch`，或单次运行加 `--publish`，采集成功后会把它提交并推送到远端 `data` 分支，从而触发 Cloudflare Pages 更新：

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\server\scripts\install_scheduled_task.ps1 `
  -At "03:00" `
  -PythonPath "C:\Program Files\Python312\python.exe" `
  -PublishDataBranch
```

发布器使用 `server/data/publish-worktree/data` 下的独立临时克隆，不会改动主工作树。它依赖运行账户已有的 Git 凭据（例如凭据管理器、部署密钥或系统级环境配置），不会把 token 写进仓库或日志。默认读取主仓库的 `origin` URL；需要单独配置时可给任务账户设置 `TOPICRADAR_GIT_REMOTE`。如果任务以 `SYSTEM` 运行且要发布，必须把可用凭据配置在 `SYSTEM` 可见的位置，否则采集、落库和本地产包仍会成功，但推送会失败并记录到日志。

## 失败与数据保留

- 采集请求全部成功后，快照才在一个 SQLite 事务中写入；中途失败只记录 `runs.status = 'failed'`，不会污染已有快照。
- 导出先在 `server\dist` 同级临时目录完整生成并校验，再原子替换旧目录。
- 发布失败不会删除已验证的本地产包；下一次定时任务可以继续使用本地 SQLite 并重试。
- 最多保留 64 份快照，并自动丢弃最旧的快照以满足 iOS 的 16 MiB bundle 上限；当前最多 1,000 条视频/快照、256 个热词，和 `SeedLoader` 的边界一致。
- 热词接口失败时默认保留视频快照并写空热词表；加 `--strict-hotwords` 可把热词失败视为整次失败。

## 测试

```powershell
python -m unittest discover -s server\tests -v
```

测试不访问网络，覆盖 API 数据归一化、分页/标签缓存、SQLite 幂等导入、schema 2 完整性及导出原子性。
