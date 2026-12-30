# Starry 服务端

[项目首页](../../README.md) · [Android 客户端](../mobile/README.md) · [接口协议](../../docs/protocol.md) · [系统架构](../../docs/architecture.md)

FastAPI 为 Android 客户端提供角色、会话、群聊、语音和娱乐接口，同时托管[访客聊天网页](../web/guest/)。以下命令均从 `apps/server` 目录执行，使用 Python 3.12+ 和 uv。

## 官网与 App 共用一个服务

在仓库根目录执行 `./scripts/run_server.ps1`，或按下方首次启动命令运行。官网和 App 共用 `config/config.yaml` 中的端口、模型和语音配置。网页会话独立于 App 账号。

| 功能 | 默认地址 |
| --- | --- |
| 星语官网 V2 | [首页](http://127.0.0.1:8000/) |
| 官网流式聊天和通话 | `/official/chat`、`/official/voice/{person}` |
| App 接口 | `/api/v1`，可通过 `server.api_prefix` 调整 |
| 访客分享页 | `/guest/` 跳转至 `/api/v1/visit/`，原分享链接继续有效 |

如需单独调试官网，仍可选择 `./scripts/run_official.ps1`。正常启动只运行主服务即可。

- 前端源码在 `apps/web/official`。构建 sdist 和 wheel 时会同时收录官网及访客页面。安装 wheel 后，将 `STARRY_CONFIG_FILE` 指向外部配置文件，再用安装环境的 Python 启动服务。
- 本机预览从仓库 `artifacts/android` 选择构建号最大的 `星语-版本-日期-arm64-v构建号.apk`。如需指定预览文件，设置 `STARRY_OFFICIAL_APK` 为 APK 的绝对路径。未找到文件时按钮指向公网正式版。
- 公网官网位于 [星语](https://starry.agentchat.cloud/)，[Android 下载](https://starry.agentchat.cloud/download/android) 仅提供 `STARRY_PUBLIC_APK` 指定的文件。生产服务使用 `/var/lib/starry/releases/current.apk`，它是指向同目录版本包的相对软链接。缺少配置或文件时接口返回 404。反向代理见 [子域名配置](../../infra/nginx/starry-domain.conf) 和 [原路径配置](../../infra/nginx/starry-site.conf)。
- `/official/local.apk` 和 `/official/local.apk/info` 仅供 127.0.0.1 本机预览。公网反向代理需保留 Host、转发语音 WebSocket，并禁用聊天流缓冲。请勿对外转发本机下载接口。
- 发布脚本将 `current.apk` 指向 `v构建号.apk`（例如 `v108.apk`）。下载接口从实际文件名读取 1 至 999 的构建号，通过 `X-Starry-Build` 返回。请用 `curl -I https://starry.agentchat.cloud/download/android` 检查版本与文件大小。

## 首次启动

```powershell
uv sync --extra dev
uv run --extra dev python -m starry
```

保留该终端，在另一窗口运行健康检查。默认返回 `ok`，接口列表见 [本地 Swagger UI](http://127.0.0.1:8000/docs)。

```powershell
(Invoke-RestMethod http://127.0.0.1:8000/api/v1/health).data.status
```

首次启动会按默认配置创建 `data/starry.db`、`logs/starry.log` 和 `logs/access.log`。数据库、用户资源和日志不会提交到 Git。相对 SQLite 路径以启动目录为基准，切换目录可能打开另一份数据库。

## 从回声模式接入模型

没有本地配置时，程序读取 [config.example.yaml](config/config.example.yaml)。它使用 `echo` 验证消息收发。需要真实模型时，先创建本地配置副本。

```powershell
if (-not (Test-Path config/config.yaml)) {
    Copy-Item config/config.example.yaml config/config.yaml
}
```

编辑 `config/config.yaml` 后重启服务。通过 `STARRY_CONFIG_FILE` 指定其他配置文件时，该路径必须存在。请勿将密钥、语音样本或真实分享链接提交到 Git。

| 能力 | 在哪里配置 | 启用时注意 |
| --- | --- | --- |
| 文字与图片 | `model`、`vision` | 将 `model.provider` 设为 `openai_compat`，填写 `base_url`、`api_key`、`model`。视觉模型留空时复用主模型，需要模型本身支持图片。 |
| 群聊选人 | `decision_model` | 单独配置 HTTP 接口和模型，启用 `enabled`。密钥可通过 `STARRY_DECISION_API_KEY` 注入。[选人逻辑](../../docs/decision-model-routing.md) |
| 语音与通话 | `asr.file`、`asr.realtime`、`realtime_call` | 文件识别、实时转写和通话分别配置。请分别验证录音转写、语音播放和通话。 |
| 声音复刻 | `voice_cloning` | 复刻音色使用 [CosyVoice 3.5 Flash](starry/services/cosyvoice.py)。核对样本托管地址及音色服务配置，仅上传获授权的音频。[复刻说明](../../docs/voice-cloning.md) |
| 回访与推送 | `engagement`、`push` | 默认关闭推送，按需接入个推及厂商通道。[后台任务](../../docs/background-jobs.md) · [推送](../../docs/push.md) |
| 地图与位置 | `maps` | 服务端可通过 `STARRY_AMAP_API_KEY` 配置，客户端地图密钥单独管理。[位置服务](../../docs/api-and-location.md) |

### 可选的 Redis

当 `redis.url` 为空时，后台任务使用进程内队列。需要 Redis 时，运行以下命令，在配置中将 `redis.url` 改为 `redis://127.0.0.1:6379/0`，再重启服务。只启动容器不会改变队列实现。

```powershell
docker compose -f ../../infra/docker/docker-compose.yml up -d
```

## 访客聊天与图片名片

1. 已登录用户通过 `POST /roles/{identifier}/guest-link` 获取分享令牌，客户端生成图片名片。
2. 访客扫码后打开 `/visit/`，网页通过 `/guest/profile`、`/guest/reply` 和 `/guest/voice` 获取资料、聊天和转写。访客会话与分享人的账号聊天记录分开。
3. 分享人通过 `DELETE /roles/{identifier}/guest-link` 停用链接，旧名片随即失效。

以上路径均相对于 API 前缀。默认网页入口为 `/api/v1/visit/`，访问完整会话还需要有效的分享链接。反向代理需同时转发网页、静态资源和 API。

源码部署时保留 `apps/web/guest` 与 `apps/server` 的相对目录。更新移动端表情后可运行 `python ../../scripts/sync_guest_emoji.py`。`uv build` 会把访客网页打入源码包和 wheel。

## 群电话

默认允许搭子连续接话，`group_call.max_silent_turns` 控制用户未发言时的连续发言上限，默认 30。达到上限后通话回到监听状态。[群电话实现](../../docs/group-call-implementation.md)

<details>
<summary>播放回执、插话与单次通话限制</summary>

群聊电话仍使用 `/groups/{group_id}/calls/stream`。客户端在 `client_audio_ready` 中发送
`playback_results: true` 后即自动使用自然多人接话；旧客户端保留有界回应以兼容旧播放回执。
新客户端的 `played` 必须携带 `utterance_id`、`generation` 和真实播放 `status`
（`completed`、`interrupted`、`timeout`、`failed`）。只有完成播放才写入已听历史并计数。

服务端通过 `discussion_state` 返回内部状态。有效用户转写开启新段并重置连续计数；
partial 只打断，不清零。无最终转写时，连续 8 秒没有新的 partial 才尝试恢复。
明确要求先安静后，不会因误识别 partial 自动恢复；用户再次正常说话时自然回应。
没有新内容或达到连续上限后回到监听，通话保持连接。

当前保护边界为单讨论段 20 分钟、单通电话自动生成时间 60 分钟、模型请求 400 次；
用户插话不会重置整通电话的预算。调度、角色生成、摘要和意图识别都计入请求数。
统计包含 TTS 请求、生成音频字节和播放结果，尚不等同于供应商的精确计费 token。
状态由当前通话内存持有；结束时在 `GroupCall.transcript_json` 列表末尾追加
`type=discussion_summary, version=1` 的统计记录，不将讨论摘要写入角色长期记忆。
部署新服务端后需配套更新客户端，才能验证自主讨论与严格播放回执；回声误打断仍须真机测试。

</details>

## 检查与维护

```powershell
uv run --extra dev ruff check .
uv run --extra dev pytest -q
uv build
```

- **本机可访问，手机连不上**　核对 `server.host`、端口和 [Android 访问地址](../mobile/README.md)。手机上的 `127.0.0.1` 指向手机自身。
- **接口返回 404**　对照 `server.api_prefix`、代理路径和客户端 `API_PREFIX`，检查是否重复添加或漏掉前缀。
- **只收到回声**　确认加载了预期的配置文件，检查 `model.provider`，再重启服务。健康检查只验证 HTTP 服务可用。
- **日志与备份**　默认按北京时间每日轮换日志，保留 14 天。由运行环境采集标准输出时，可将 `logging.application_file` 和 `logging.access_file` 设为 `null`。升级前备份数据库、用户资源和本地配置。
