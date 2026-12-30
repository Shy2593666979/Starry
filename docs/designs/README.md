# 星语界面参考

[项目首页](../../README.md) · [客户端开发](../../apps/mobile/README.md) · [截图与演示](../media/README.md)

当前界面使用浅色纸纹、深蓝描边和手绘插图。对照页面时先看对应 Flutter 组件，再看标注日期的截图。早期概念图保留用于追溯设计过程。

## 当前界面

<table>
<tr>
<td width="33%" align="center"><img src="../media/20261226-home.webp" width="210" alt="首页搭子卡片与最近会话" /><br />首页</td>
<td width="33%" align="center"><img src="../media/20261229-play.png" width="210" alt="带有五子棋和性格测试入口的娱乐页" /><br />娱乐</td>
<td width="33%" align="center"><img src="../media/20261226-community.webp" width="210" alt="社区分类和搭子列表" /><br />社区</td>
</tr>
</table>

| 要修改的部分 | 首先查看 | 检查重点 |
| --- | --- | --- |
| 页面底色、卡片、深色模式 | [主题与材质](../../apps/mobile/lib/core/theme/today_theme.dart) | 在明暗两种背景上检查文字、边界和选中态 |
| 手绘插图和底部导航 | [绘图资源](../../apps/mobile/assets/ink/) · [导航实现](../../apps/mobile/lib/core/design/ink_style.dart) | 留意图像本身的透明边距，比较可见轮廓的中心 |
| 弹出菜单与操作反馈 | [菜单容器](../../apps/mobile/lib/core/design/ink_menu.dart) · [点击反馈](../../apps/mobile/lib/shared/widgets/icon_feedback.dart) | 图标与文字都能触发操作，按下时反馈不遮挡标题 |
| 输入栏、气泡和背景 | [消息输入](../../apps/mobile/lib/features/chat/presentation/widgets/message_input.dart) · [聊天外观](../chat-appearance.md) | 检查单聊和群聊、键盘与语音切换、面板收起后的滚动位置 |
| 娱乐页与游戏 | [娱乐首页](../../apps/mobile/lib/features/entertainment/presentation/party_home.dart) · [游戏场景](../../apps/mobile/lib/features/entertainment/presentation/play_scene.dart) | 检查不同屏宽下的插图比例、按钮位置和底部导航遮挡 |

## 交付前检查

- 在窄屏和常用屏宽下分别查看浅色与深色界面。相邻图标要比较实际绘制边缘，不能只看组件尺寸。
- 涉及人物卡片时，用长昵称、缺省头像和真实比例的图片检查裁切与换行。
- 将用于项目首页的截图、GIF 和录屏放到 [docs/media](../media/README.md)，注明来源、日期以及是否使用示例数据。

## 历史设计稿

[多面板产品参考](product-standard.png)和[社区与详情概念稿](community-detail-v2.png)记录了早期薄荷色方案。前者来自用户提供的原图，后者按参考风格生成。图中的热门排行、卡片和操作入口仅代表当时方案。

其他资料包括[群聊设计记录](group-chat-v2-implementation.md)和[文件存储说明](file-storage-current.md)。
