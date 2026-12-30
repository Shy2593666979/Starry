<p align="center">
  <img src="docs/media/20261226-logo.webp" width="128" alt="星语的手绘星星图标" />
</p>

<h1 align="center">星语 · Starry</h1>

<p align="center"><strong>每个人，都能成为你的搭子。</strong></p>

<p align="center">
  <a href="https://starry.agentchat.cloud/">体验星语官网</a> ·
  <a href="https://starry.agentchat.cloud/download/android">下载 Android 版（ARM64）</a>
</p>

<p align="center">
  星语是一款 Android AI 陪伴应用。你可以为搭子设定性格、声音和共同经历。<br />
  想说心事时聊两句，想热闹时打个群电话，或叫上两位搭子来一局斗地主。
</p>

<p align="center">
  <img alt="Flutter · Android" src="https://img.shields.io/badge/Flutter-Android-406994?logo=flutter&amp;logoColor=white" />
  <img alt="FastAPI · Python 3.12+" src="https://img.shields.io/badge/FastAPI-Python_3.12%2B-2E927F?logo=fastapi&amp;logoColor=white" />
  <img alt="对话 · 语音 · 多 Agent" src="https://img.shields.io/badge/AI-对话_·_语音_·_多_Agent-716CAF" />
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/License-MIT-5A9378" /></a>
</p>


<p align="center">
  <a href="#演示">看演示</a> · <a href="#本地运行">本地运行</a> · <a href="apps/mobile/README.md">Android 开发</a> · <a href="apps/server/README.md">服务端配置</a> · <a href="docs/media/README.md">素材库</a>
</p>

## 从一段聊天开始

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/media/20261226-home.webp" width="210" alt="小晴的介绍卡和最近聊天" /><br /><sub><b>首页</b></sub></td>
    <td align="center" width="25%"><img src="docs/media/20261226-messages.webp" width="210" alt="按未读、单聊或群聊筛选会话" /><br /><sub><b>聊天</b></sub></td>
    <td align="center" width="25%"><img src="docs/media/20261229-play.png" width="210" alt="五子棋、性格测试和三款多人游戏" /><br /><sub><b>娱乐</b></sub></td>
    <td align="center" width="25%"><img src="docs/media/20261226-community.webp" width="210" alt="按分类浏览搭子并添加" /><br /><sub><b>社区</b></sub></td>
  </tr>
</table>

**聊到一半，约好明天再聊。** 在单聊里点「＋」打开「搭子约定」，写下想一起做的事。想留住今天的心情，可以打开「今日小记」。聊天时还可以发送照片、位置和语音，或开启自动朗读。

**把搭子介绍给朋友。** 分享带二维码的图片名片，朋友扫码就能在浏览器里聊天，无需安装 App。访客看不到你的聊天记录。选择「停用分享链接」后，之前发出的链接和二维码会一起失效。

**让几位搭子一起接话。** 从群聊发起群电话，选择要参加的搭子。你可以点名问其中一位，也可以直接插话换个话题。[了解群聊如何选人](docs/decision-model-routing.md)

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

### 和搭子下五子棋，或做一份性格测试

<table>
  <tr>
    <td align="center" width="50%"><img src="docs/media/20261229-gomoku.png" width="260" alt="与甜甜对弈，棋盘上已有十二手，轮到我执黑落子" /></td>
    <td align="center" width="50%"><img src="docs/media/20261229-quiz.png" width="260" alt="性格测试第一题，聚餐时大家意见不合怎么办" /></td>
  </tr>
  <tr>
    <td align="center"><b>五子棋</b><br />猜拳定先手，和一位搭子轮流落子。</td>
    <td align="center"><b>性格测试</b><br />回答 10 道日常情境题，查看自己的性格画像。</td>
  </tr>
</table>

首页、聊天和社区来自 12 月 26 日的 Android 模拟器。娱乐、棋局和测试由 12 月 29 日的 Flutter 组件渲染，棋局使用示例落子。想看聊天和通话过程，也可以看早期版本的[图文对话](docs/media/20261211-image-chat-demo.mp4)和[语音来电](docs/media/incoming-call-demo.mp4)。

<details>
<summary>还能和搭子做什么？</summary>

- **“下次散步时，提醒我带上相机。”** 用「搭子约定」记下计划，或在「今日小记」里记录当天发生的事。
- **“周末想去看海，能看看附近的风景吗？”** 配好联网搜索后，搭子可以把文字和图片一起发来。图片能否显示取决于来源站点。
- **“给我推荐一首适合散步听的歌。”** 收到歌曲卡片后，可以尝试用手机上的音乐应用或浏览器打开。
- **想多叫几位朋友？** 在娱乐页选择真心话大冒险、狼人杀或斗地主。狼人杀可选 5 人或 7 人局，斗地主由你和两位搭子组成一桌。

</details>

## 本地运行

下面以 Windows PowerShell 和 Android 官方模拟器为例。先准备 Python 3.12+、uv、Flutter、Android SDK 和 JDK 17。两个终端都从仓库根目录开始。

**终端一 · 启动服务端**

```powershell
Set-Location apps/server
uv sync --extra dev
uv run --extra dev python -m starry
```

启动后直接打开[星语官网](http://127.0.0.1:8000/)。官网、App 接口和访客分享页共用这一服务。

全新检出时，服务端会读取[示例配置](apps/server/config/config.example.yaml)，自动创建 SQLite 数据目录和日志目录。默认的 `echo` 模式用于验证收发流程，不需要模型密钥或 Redis。已有本地配置时，以本地配置为准。

**终端二 · 检查连接并启动客户端**

```powershell
(Invoke-RestMethod http://127.0.0.1:8000/api/v1/health).data.status
flutter devices
./scripts/run_mobile.ps1 -DeviceId emulator-5554 -ApiBaseUrl http://10.0.2.2:8000 -ApiPrefix /api/v1
```

健康检查应返回 `ok`。将 `emulator-5554` 换成设备列表中的实际 ID。模拟器通过 `10.0.2.2` 访问电脑，真机请按[连接指南](apps/mobile/README.md)配置。

## 代码与文档

```mermaid
flowchart LR
    App[Flutter Android] <-->|HTTP / WebSocket| API[FastAPI]
    Web[访客聊天网页] <-->|访客接口| API
    API --> Chat[角色对话与群聊调度]
    Chat --> Models[通用模型与决策模型]
    Chat --> Tools[搜索与工具]
    API <--> Voice[语音识别、合成与通话]
    API --> DB[(SQLite)]
    API --> Jobs[回访与推送]
    Jobs -. 可选 .-> Redis[(Redis)]
```

| 想了解什么 | 从哪里开始 |
| --- | --- |
| 运行与打包 | [Android 客户端](apps/mobile/README.md) · [FastAPI 服务端](apps/server/README.md) · [访客网页源码](apps/web/guest/) |
| 对话与工具 | [系统架构](docs/architecture.md) · [通信协议](docs/protocol.md) · [群聊](docs/group-chat.md) · [工具扩展](docs/tools.md) · [位置服务](docs/api-and-location.md) |
| 搭子与声音 | [人物字段](docs/character-fields.md) · [自定义搭子](docs/custom-roles.md) · [声音复刻](docs/voice-cloning.md) · [群电话](docs/group-call-implementation.md) |
| 主动陪伴 | [后台任务](docs/background-jobs.md) · [早安与回访](docs/proactive-greetings.md) · [推送](docs/push.md) |
| 界面与素材 | [视觉规范](docs/designs/README.md) · [聊天外观](docs/chat-appearance.md) · [聊天信息](docs/chat-info.md) · [截图与录屏](docs/media/README.md) |

## 数据与使用边界

- 模型与语音凭证由服务端持有，对话和记忆按已鉴权用户隔离；移动端令牌由 Android Keystore 加密保存。
- 涉及设备的操作需由用户明确批准；生产部署使用 HTTPS。
- 声音复刻仅使用本人或取得明确授权的声音。第三方依赖、图片和声音素材遵循各自许可。
- 项目持续迭代，推送送达受 Android 厂商通道与后台限制影响；Starry 不替代医疗、心理治疗或紧急援助服务。

## 许可证

[MIT License](LICENSE) · © 2026 MingGuang Tian。
