<p align="center">
  <img src="docs/media/20261226-logo.webp" width="128" alt="星语的手绘星星图标" />
</p>

<h1 align="center">星语 · Starry</h1>

<p align="center"><strong>每个人，都能成为你的搭子。</strong></p>

<p align="center">
  给搭子取个名字，选一种声音，写下你们是怎么认识的。<br />
  想说心事时聊两句，想热闹时打个群电话，或叫上两位搭子来一局斗地主。
</p>

<p align="center">
  <img alt="Flutter · Android" src="https://img.shields.io/badge/Flutter-Android-406994?logo=flutter&amp;logoColor=white" />
  <img alt="FastAPI · Python 3.12+" src="https://img.shields.io/badge/FastAPI-Python_3.12%2B-2E927F?logo=fastapi&amp;logoColor=white" />
  <img alt="对话 · 语音 · 多 Agent" src="https://img.shields.io/badge/AI-对话_·_语音_·_多_Agent-716CAF" />
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/License-MIT-5A9378" /></a>
</p>

## 看看现在的星语

星语是 Starry 项目的 Android 客户端。新版换上了手绘头像和星星图标。打开首页就能接着上次的话题聊，也可以从底部导航进入聊天、娱乐、社区和「我的」。

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/media/20261226-home.webp" width="210" alt="小晴的介绍卡和最近聊天" /><br /><sub><b>首页</b></sub></td>
    <td align="center" width="25%"><img src="docs/media/20261226-messages.webp" width="210" alt="按未读、单聊或群聊筛选会话" /><br /><sub><b>聊天</b></sub></td>
    <td align="center" width="25%"><img src="docs/media/20261226-games.webp" width="210" alt="真心话大冒险、狼人杀和斗地主" /><br /><sub><b>娱乐</b></sub></td>
    <td align="center" width="25%"><img src="docs/media/20261226-community.webp" width="210" alt="按分类浏览搭子并添加" /><br /><sub><b>社区</b></sub></td>
  </tr>
</table>

## 演示

<table>
  <tr>
    <th width="50%">给搭子选性格</th>
    <th width="50%">约搭子玩一局</th>
  </tr>
  <tr>
    <td align="center"><a href="docs/media/20261226-role.mp4"><img src="docs/media/20261226-role.gif" width="270" alt="从首页进入创建搭子，查看人物关系，选中温柔体贴和幽默风趣" /></a></td>
    <td align="center"><a href="docs/media/20261226-play.mp4"><img src="docs/media/20261226-play.gif" width="270" alt="把狼人杀切换为五人局，选择甜甜和暖暖，再查看斗地主组局页" /></a></td>
  </tr>
  <tr>
    <td align="center"><a href="docs/media/20261226-role.mp4">查看人物设置视频 · MP4</a></td>
    <td align="center"><a href="docs/media/20261226-play.mp4">查看组局视频 · MP4</a></td>
  </tr>
</table>

<p align="center"><sub>2026-12-26 · Android 模拟器实录 · 无声 · <a href="docs/media/README.md">素材说明与历史演示</a></sub></p>

## 可以一起做什么

| 场景 | 在星语里试试 |
| --- | --- |
| **认识搭子** | 从已有搭子中选一位，或在社区按朋友、学习、生活等分类浏览。喜欢的搭子可以收藏，也可以添加后直接聊天。 |
| **创建搭子** | 设置头像、名称和关系，选 2～3 个性格标签，再写下人物故事。说话风格和音色都能调整，也可以试听自己的复刻音色。 |
| **单聊与通话** | 发送文字、语音、照片或位置。搭子可以分几条消息回复。你可以把语音转成文字、开启自动朗读，或直接打电话。 |
| **群聊与群电话** | 每位搭子按自己的设定接话。配置决策模型后，系统会结合点名、提问和最近的对话决定谁接着说。通话中可以随时插话或换话题。 |
| **一起玩** | 真心话大冒险轮流接题，狼人杀可选 5 人小局或 7 人标准局，斗地主由你和两位搭子凑成三人桌。可以从「我的搭子」选人，也可以从已有群聊组局。 |
| **记忆与日常** | 从聊天框旁的「＋」打开搭子约定或今日小记。搭子也能结合之前聊过的事，在早安问候或回访时接着聊。 |

### 从一句话开始

- **“周末想去看海，能给我看看那边的风景吗？”** 配好联网搜索后，搭子可以把文字和图片一起发来。图片能否加载取决于来源站点。
- **“给我推荐一首适合散步听的歌。”** 收到歌曲卡片后，点播放按钮即可尝试用手机上的音乐应用或浏览器打开。
- **“大家周末想去哪儿？”** 把问题发到群里，听听各位搭子的想法。想直接聊就拨群电话，连续自主发言次数由服务端的 `group_call.max_silent_turns` 控制，默认 30 次。

## 技术结构

```mermaid
flowchart LR
    App[Flutter Android] <-->|HTTP / WebSocket| API[FastAPI]
    API --> Agents[独立角色 Agent / 群聊调度 / 游戏流程]
    Agents --> Models[通用模型 / 决策模型]
    Agents --> Tools[联网搜索等工具]
    API <--> Voice[ASR / 流式 TTS / 实时语音]
    API --> Data[(SQLite / Redis)]
    API --> Jobs[欢迎任务 / 回访 / 推荐 / 推送]
```

客户端负责消息、播放和交互；服务端负责人物上下文、模型调用、工具、持久化和后台任务。通用模型与决策模型分别配置，语音能力也可按服务单独接入。详见[系统架构](docs/architecture.md)。

```text
apps/mobile   Flutter Android 客户端
apps/server   Python / FastAPI 智能体服务
docs          架构、协议、功能文档与展示素材
infra         Redis 等基础设施配置
scripts       本地开发和移动端辅助脚本
```

## 本地运行

需要 Python 3.12+、uv、Flutter、Android SDK 和 JDK 17。具体依赖见[服务端说明](apps/server/README.md)和[客户端说明](apps/mobile/README.md)。

**1. 启动 Redis**

```powershell
docker compose -f infra/docker/docker-compose.yml up -d
```

**2. 配置并启动服务端**

```powershell
if (-not (Test-Path apps/server/config/config.yaml)) {
    Copy-Item apps/server/config/config.example.yaml apps/server/config/config.yaml
}
Set-Location apps/server
uv sync --extra dev
uv run python -m starry
```

默认 `echo` 提供商无需模型 Key，仅用于基础联调。接入兼容 OpenAI 的接口时，将 `model.provider` 改为 `openai_compat`，填入接口地址、模型名和密钥；决策选人需配置 `decision_model`，当前模型名为 `decision-model`，使用独立 HTTP 接口。ASR、TTS、实时通话与声音复刻按需配置对应服务。凭证放在本地配置或环境变量中，不提交到仓库。

服务启动后访问 `http://127.0.0.1:8000/docs`，或检查：

```powershell
Invoke-RestMethod http://127.0.0.1:8000/api/v1/health
```

**3. 运行 Android 客户端**

另开一个 PowerShell 窗口，在仓库根目录运行。示例使用 Android 官方模拟器访问宿主机。真机请换成电脑的局域网地址和实际设备 ID。

```powershell
./scripts/run_mobile.ps1 `
  -DeviceId emulator-5554 `
  -ApiBaseUrl http://10.0.2.2:8000 `
  -ApiPrefix /api/v1
```

公网自托管时，将基础地址换成自己的 HTTPS 域名；API 前缀可单独配置。

## 开发检查

```powershell
Set-Location apps/server
uv run ruff check .
uv run pytest

Set-Location ../mobile
flutter analyze
flutter test
```

## 文档

- [系统架构](docs/architecture.md) · [API 与通信协议](docs/protocol.md)
- [人物七项核心字段](docs/character-fields.md) · [自定义搭子与声音复刻](docs/custom-roles.md)
- [聊天外观](docs/chat-appearance.md) · [聊天信息](docs/chat-info.md) · [群聊选人](docs/decision-model-routing.md)
- [群聊](docs/group-chat.md) · [群聊电话实现](docs/group-call-implementation.md)
- [工具扩展](docs/tools.md) · [API 与地区信息](docs/api-and-location.md)
- [后台任务](docs/background-jobs.md) · [回访与早安](docs/proactive-greetings.md) · [推送](docs/push.md)
- [声音复刻指南](docs/voice-cloning.md) · [展示素材与演示来源](docs/media/README.md)

## 数据与使用边界

- 模型与语音凭证由服务端持有，对话和记忆按已鉴权用户隔离；移动端令牌由 Android Keystore 加密保存。
- 涉及设备的操作需由用户明确批准；生产部署使用 HTTPS。
- 声音复刻仅使用本人或取得明确授权的声音。第三方依赖、图片和声音素材遵循各自许可。
- 项目持续迭代，推送送达受 Android 厂商通道与后台限制影响；Starry 不替代医疗、心理治疗或紧急援助服务。

## 许可证

[MIT License](LICENSE) · © 2026 MingGuang Tian。
