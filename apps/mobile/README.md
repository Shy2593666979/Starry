# 星语 Android 客户端

[项目首页](../../README.md) · [服务端配置](../server/README.md) · [视觉规范](../../docs/designs/README.md) · [演示素材](../../docs/media/README.md)

Flutter 负责聊天、语音交互和娱乐页面。Android 原生层负责录音、通知、分享等设备能力。模型和语音服务的密钥放在服务端。

## 连接开发设备

以下 PowerShell 命令从**仓库根目录**运行。准备 Flutter、Android SDK 和 JDK 17，先按[服务端指南](../server/README.md)启动 API。

```powershell
flutter doctor
flutter devices
(Invoke-RestMethod http://127.0.0.1:8000/api/v1/health).data.status
```

看到 `ok` 后，按设备选择地址。`-ApiBaseUrl` 只填协议、主机和端口，路径单独传给 `-ApiPrefix`。

| 设备 | 示例地址 | 连接前检查 |
| --- | --- | --- |
| Android 官方模拟器 | `http://10.0.2.2:8000` | 用 `flutter devices` 显示的设备 ID |
| 同一局域网的真机 | `http://192.168.1.20:8000` | 换成电脑的实际局域网 IP，先用手机浏览器访问健康检查地址 |
| 自托管 HTTPS | `https://chat.example.com` | 换成自己的域名，确认代理对外暴露的 API 前缀 |

```powershell
./scripts/run_mobile.ps1 -DeviceId emulator-5554 -ApiBaseUrl http://10.0.2.2:8000 -ApiPrefix /api/v1
```

直接运行 `flutter run` 时，应用默认访问 `10.0.2.2:8000`。仓库脚本另有固定的局域网默认地址，建议显式传参。脚本找不到 JDK 时可加 `-JavaHome $env:JAVA_HOME`。运行后按 `r` 热重载、`R` 热重启、`q` 退出。更换地址、修改 Kotlin 或 Gradle 后请退出再启动。

## 从哪里改

| 功能 | 代码入口 | 对应检查 |
| --- | --- | --- |
| 消息、录音与更多功能 | [输入栏](lib/features/chat/presentation/widgets/message_input.dart) | [语音与点击](test/message_input_test.dart) · [面板与键盘](test/chat_panels_test.dart) |
| 聊天外观 | [背景与气泡](lib/core/appearance/) | [外观说明](../../docs/chat-appearance.md) |
| 图片名片与二维码 | [分享面板](lib/features/roles/presentation/guest_share_sheet.dart) | [名片测试](test/guest_image_share_test.dart) |
| 五子棋与性格测试 | [娱乐首页](lib/features/entertainment/presentation/party_home.dart) | [玩法测试](test/play_features_test.dart) |
| 环境与原生能力 | [接口地址](lib/core/config/app_config.dart) · [Android 工程](android/app/) | [推送配置](../../docs/push.md) |

## 测试

```powershell
Set-Location apps/mobile
flutter pub get
flutter analyze
flutter test
flutter test --dart-define=STARRY_PUSH_WS=true test/push_stream_test.dart
```

最后一条单独启用默认跳过的 WebSocket 推送测试，使用本机回环服务。二维码和录音相关的自动化测试通过后，仍需在目标手机上验证分享、扫码和麦克风授权。

## 构建 ARM64 测试包

以下命令在 `apps/mobile` 下执行。把示例域名、前缀和构建号改成目标环境的值。

```powershell
flutter build apk --release --split-per-abi --target-platform android-arm64 --build-number=107 --dart-define=API_BASE_URL=https://chat.example.com --dart-define=API_PREFIX=/api/v1
```

产物位于 `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`。默认包名为 `cloud.agentchat.starry`。设置环境变量 `STARRY_PREVIEW=true` 后，预览包使用 `cloud.agentchat.starry.preview`，可单独安装。

**发布签名**　从 v107 开始，星语使用独立的发布证书。旧调试签名包无法直接覆盖安装，请先备份本地数据再卸载旧版。后续更新需沿用同一密钥并递增构建号。

[Gradle](android/app/build.gradle.kts) 默认读取 `D:\Starry-Keys\key.properties`，也可通过 `STARRY_SIGNING_FILE` 指定绝对路径。配置需包含 `storeFile`（JKS 路径，相对于配置文件所在目录）、`storePassword`、`keyAlias` 和 `keyPassword`。请将密钥库和配置文件加密离线备份，切勿提交。调试构建无需发布密钥。

维护者在仓库根目录运行 `.\scripts\build_public_android.ps1 -BuildNumber 108`，每次更新递增构建号。脚本通过 Android SDK 的 apksigner 核验星语发布证书，同时检查包名、版本号、接口地址和公网健康状态。自托管项目请使用上面的显式参数。

### 更新官网下载包

从 v108 起，公网脚本会把同一个构建号写入 APK 和设置页。点击「设置 → 检查更新」会向官网下载地址发送 HEAD 请求，通过 `X-Starry-Build` 比较构建号。只有用户确认后才打开系统浏览器下载。v107 需先从官网手动更新一次。自行构建且未传入 `STARRY_PUBLIC_BUILD` 的版本不显示此入口。

1. 构建通过后，在仓库根目录运行 `(Get-FileHash apps/mobile/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk).Hash`，记录 APK 的 SHA-256。
2. 通过 SFTP 将该 APK 和 [发布脚本](../../scripts/publish_android.sh) 上传到服务器的私有工作目录。密钥库和密码始终留在本机。
3. 在服务器该目录运行 `bash publish_android.sh 108 app-arm64-v8a-release.apk <文件的SHA256>`，将最后一项连同尖括号替换为实际摘要。脚本核对文件、拒绝旧版本，再原子切换下载链接，保留上一版本，无需重启服务。
4. 从 [固定下载地址](https://starry.agentchat.cloud/download/android) 重新下载，核对文件 SHA-256 与第一步一致。
