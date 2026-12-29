# Android 推送

星语使用个推 REST API V2 作为统一的服务端推送提供商。Android 客户端包含个推以及小米、OPPO、vivo 离线通道适配器。配置凭据前，推送功能处于关闭状态。

## 所需账号

发布前，确定最终的 Android 应用 ID 和签名证书。在个推以及所需的各厂商控制台创建相同的应用，然后在个推控制台配置厂商凭据。包名和签名证书必须与已安装的 APK 匹配。

官方配置参考：

- 个推 Android：<https://docs.getui.com/getui/mobile/android/overview/>
- 个推厂商通道：<https://docs.getui.com/getui/mobile/vendor/vendor_open/>
- 个推厂商 SDK：<https://docs.getui.com/getui/mobile/vendor/androidstudio/>
- 个推 REST API V2：<https://docs.getui.com/getui/server/rest_v2/push/>

## Android 构建配置

仅使用个推在线通道时，只需设置 STARRY_GETUI_APP_ID，可写入已忽略的 apps/mobile/android/local.properties。其余厂商配置当前不使用。也可将以下值放入用户级 Gradle 属性文件 `%USERPROFILE%\.gradle\gradle.properties`。不要提交凭据。

```properties
STARRY_GETUI_APP_ID=
STARRY_XIAOMI_APP_ID=
STARRY_XIAOMI_APP_KEY=
STARRY_OPPO_APP_KEY=
STARRY_OPPO_APP_SECRET=
STARRY_VIVO_APP_ID=
STARRY_VIVO_APP_KEY=
```

不设置 `STARRY_GETUI_APP_ID` 构建 APK 时，推送功能会保持关闭，应用仍然可以正常使用。只有在用户接受应用隐私政策后才初始化 SDK；生产发布流程必须在发布前包含这一步授权。

## 服务端配置

在 `apps/server/config/config.yaml` 的 `push` 部分设置以下值：

```yaml
push:
  provider: getui
  android:
    channel_id: starry_companion
    channel_name: 星语陪伴消息
  getui:
    app_id: ""
    app_key: ""
    master_secret: ""
```

`push.getui.master_secret` 只能保存在服务端，绝不能放入 APK。

## 送达语义

### 个推在线通道

当前版本使用个推在线通道，不传厂商通道参数。用户完成登录及首次设置后，客户端初始化个推并注册设备。注册失败会在恢复前台或一分钟后重试。通知渠道使用 starry_companion，在线通知的重要性设为 4。同一聊天按会话 ID 更新同一条通知，点击后匹配当前账号的搭子并打开会话。个推队列有效期为 5 分钟，服务端请求失败时仍使用已有发件箱重试策略。

### 通知设置与图标

v74 保留首次登录后的 Android 通知权限询问，取消横幅引导弹窗。在「我的 → 设置 → 通用 → 消息通知」里可以打开系统通知、查看渠道和测试横幅。Android 的渠道重要性不能证明厂商横幅开关已开启。

设备注册版本带有 +portrait1 时，服务端发送 xingyu_portrait_v1 透传消息。新版 Android 客户端仅设置星语通知小图标，不再生成右侧头像。保留原协议标识以兼容已部署的服务端。旧客户端继续使用通知消息。单聊与日报沿用发件箱，主动群话题完成后仅向支持透传的设备发一次未读摘要，群通知不进重试队列。静音和归档的群会跳过。

### 后台延迟

设备离线时，个推会在有效期内暂存消息。重新连接后，Android 客户端对 SDK 标记为离线补发的消息按相邻到达时间处理，第一条正常提醒，后续间隔不足 10 秒的补发消息静默更新通知栏。在线消息不参与该判断。系统冻结进程或关闭后台网络时，客户端无法保证实时送达。可从「消息通知 → 后台收不到消息？」打开应用详情，检查后台耗电与联网限制。

### 主动消息 WebSocket 试验

服务端设置 STARRY_PUSH_WS=1，Android 构建传入 --dart-define=STARRY_PUSH_WS=true，两端默认关闭。公网须通过 HTTPS 对应的 WSS 和支持 Upgrade 的反向代理访问。仅在个推设备注册成功后连接 /proactive/stream，握手使用 Authorization 和 X-Installation-Id。服务端按账号与安装 ID 匹配连接，发送前再次检查登录状态和设备归属。连接表仅在进程内共享，试验需由同一进程运行发件箱和连接处理程序。多进程环境下其他进程仍走个推。

仅镜像带 role_id 的主动通知，包含走这条路径的日报。每连接最多缓存 16 条，满时跳过镜像。个推照常发送，Android 两路共用最近 128 个事件 ID 去重。此通道不做已读确认或历史同步，不改变轮询。关闭客户端开关可停止连接，关闭服务端开关并重启可停止镜像。若系统冻结主进程或限制网络，连接仍可能中断。

服务端测试运行 pytest tests/test_push_stream.py，移动端运行 flutter test --dart-define=STARRY_PUSH_WS=true test/push_stream_test.dart。正式启用前还需要真机验证后台存活、双通道去重和点击跳转。

### 连接检查

Android 在登录并初始化个推后，进入前台或前台默认网络变化时通过 queryPushOnLine 查询连接，使用 onReceiveOnlineState 回调判断在线状态。未确认在线时分别等待 5、15、30、60 秒重试，仅在 SDK 开关开启时尝试重新初始化。确认在线或页面退到后台会取消待执行的检查，退出账号时移除网络监听。此逻辑用于恢复前台连接，无法保持被系统停止的后台服务。

### 验收

1. 在安卓设备登录星语并允许通知。打开「我的 → 设置 → 通用 → 消息通知 → 系统通知」，确认星语陪伴消息已允许横幅，勿扰模式关闭。
2. 在设置点「测试悬浮通知」，返回桌面立即测试，或停留在当前页面等待 5 秒。这只检查手机本地的通知展示。
3. 在测试账号下触发真实搭子问候。保持设备联网、个推连接在线和屏幕解锁，切到其他应用，验证横幅及点击后的目标会话。确认已静音的聊天不会进入发件箱。
4. 系统省电、厂商管控和应用进程终止可能导致在线通道不可用。个推接受请求不代表手机已展示。重新进入应用仍会同步消息。
5. 用系统默认耗电策略，先确认前台 CID 在线。以 Activity 的 onStop 为起点，在第 1、2、3、5 分钟各发一条标有时间点的短有效期透传消息。期间不打开星语，分别记录个推返回状态、手机 notification_enqueue 和横幅事件。将推送服务停止时间与推送进程退出时间分开记录。

参考 [个推在线通知字段](https://docs.getui.com/getui/server/rest_v2/common_args/)。
