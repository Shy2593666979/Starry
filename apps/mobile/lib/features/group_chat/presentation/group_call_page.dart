import 'package:starry/shared/widgets/call_control.dart';
import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:starry/features/group_chat/data/group_gateway.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:starry/shared/widgets/user_avatar.dart';

class GroupCallPickerPage extends StatefulWidget {
  const GroupCallPickerPage({required this.group, super.key});
  final ChatGroup group;
  @override
  State<GroupCallPickerPage> createState() => _GroupCallPickerPageState();
}

class _GroupCallPickerPageState extends State<GroupCallPickerPage> {
  final selected = <String>{};
  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final members = widget.group.activeMembers;
    return ApricotScaffold(
      appBar: AppBar(
        title: const Text('选择通话成员'),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: () => setState(() {
              if (selected.length == members.length) {
                selected.clear();
              } else {
                selected.addAll(members.map((m) => m.id));
              }
            }),
            child: Text(
              selected.length == members.length ? '取消全选' : '全选',
              style: TextStyle(color: c.textPrimary),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 16),
            child: Text(
              selected.isEmpty
                  ? '请选择要邀请语音通话的成员（可多选）'
                  : '${widget.group.name} · 已选择 ${selected.length} 位搭子',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                height: 1.5,
                fontWeight: FontWeight.w500,
                color: c.isDark ? c.textSecondary : const Color(0xFF263E5E),
              ),
            ),
          ),
          TodayGlassCard(
            radius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              children: [
                for (var i = 0; i < members.length; i++)
                  Builder(
                    builder: (context) {
                      final person = members[i];
                      final picked = selected.contains(person.id);
                      return ApricotRow(
                        leading: AssistantAvatar(
                          role: person.roleName,
                          cornerRadius: 35,
                          size: 70,
                          backgroundColor: c.avatarBg,
                        ),
                        title: person.name,
                        showChevron: false,
                        trailing: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(7),
                            color: picked ? c.primaryBg : Colors.transparent,
                            border: Border.all(
                              color: picked
                                  ? c.primaryBg
                                  : c.textSecondary.withValues(alpha: 0.45),
                              width: 1.6,
                            ),
                          ),
                          child: picked
                              ? const Center(
                                  child: TodayIcon(
                                    TodaySymbol.check,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                )
                              : null,
                        ),
                        showDivider: i < members.length - 1,
                        onTap: () => setState(() {
                          picked
                              ? selected.remove(person.id)
                              : selected.add(person.id);
                        }),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: ApricotFooter(
        child: SizedBox(
          width: double.infinity,
          height: 58,
          child: FilledButton(
            onPressed: selected.isEmpty
                ? null
                : () => Navigator.pop(
                      context,
                      members.where((m) => selected.contains(m.id)).toList(),
                    ),
            child: Text(
              selected.isEmpty ? '至少选择一位搭子' : '发起通话（${selected.length}）',
            ),
          ),
        ),
      ),
    );
  }
}

class GroupCallPage extends StatefulWidget {
  const GroupCallPage(
      {required this.group,
      required this.members,
      required this.gateway,
      this.userAvatarData,
      this.gameSession = false,
      super.key});
  final ChatGroup group;
  final List<GroupPerson> members;
  final GroupCallGateway gateway;
  final String? userAvatarData;
  final bool gameSession;
  @override
  State<GroupCallPage> createState() => _GroupCallPageState();
}

class _GroupCallPageState extends State<GroupCallPage>
    with WidgetsBindingObserver {
  static const device = MethodChannel('starry/device_tools');
  static const microphone = EventChannel('starry/audio_stream');
  WebSocket? socket;
  StreamSubscription<dynamic>? events, audio;
  Future<void> playback = Future.value();
  Timer? timer;
  String status = '正在连接…', caption = '', speakerName = '';
  String? speaker;
  int seconds = 0, generation = 0;
  String discussionPhase = 'idle';
  bool muted = false, loudspeaker = true, ending = false, allowPop = false;
  bool requestingAudio = false, failed = false;
  Map<String, dynamic>? gameState;
  bool gameChoiceBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(connect());
  }

  Future<void> connect() async {
    try {
      final value = await widget.gateway.connectGroupCall(
          widget.group.id, widget.members.map((m) => m.id).toList());
      if (!mounted || ending) {
        await value.close();
        return;
      }
      socket = value;
      events = value.listen(onEvent,
          onError: (Object error) => fail('连接已中断，请重新拨打'),
          onDone: () {
            if (!ending) fail('通话连接已结束');
          });
    } catch (_) {
      fail('无法接通，请检查网络或语音服务配置');
    }
  }

  void fail(String message) {
    if (!mounted || ending || failed) return;
    timer?.cancel();
    failed = true;
    if (socket?.readyState == WebSocket.open) {
      socket?.add(jsonEncode({'type': 'hangup'}));
    }
    unawaited(audio?.cancel());
    unawaited(device.invokeMethod<void>('stopCallAudio'));
    setState(() {
      status = message;
      speaker = null;
    });
  }

  void onEvent(dynamic raw) {
    if (ending || raw is! String) return;
    final event = jsonDecode(raw) as Map<String, dynamic>;
    final type = event['type'];
    if (type == 'game_state' && widget.gameSession) {
      setState(() {
        gameState = Map<String, dynamic>.from(event['state'] as Map);
        gameChoiceBusy = false;
      });
      return;
    }
    final eventGeneration = event['generation'];
    if (eventGeneration is int && eventGeneration < generation) return;
    if (type == 'discussion_state') {
      setState(() {
        discussionPhase = event['phase'] as String? ?? 'idle';
        if (speaker == null) {
          status = discussionPhase == 'processing_user'
              ? '正在准备回应'
              : {'discussing', 'winding_down'}.contains(discussionPhase)
                  ? '大家正在聊天'
                  : '正在聆听';
        }
      });
      return;
    }
    if (type == 'command_error') {
      gameChoiceBusy = false;
      setState(() => status = event['message'] as String? ?? '操作未完成');
      return;
    }
    if (type == 'interrupted') {
      generation = event['generation'] as int;
      setState(() {
        speaker = null;
        status = '正在聆听';
      });
      unawaited(device.invokeMethod<void>('clearCallAudio'));
      return;
    }
    if (type == 'ready') {
      unawaited(startAudio());
      return;
    }
    if (type == 'error') {
      fail(event['message'] as String? ?? '语音服务不可用');
      return;
    }
    if (type == 'ended') {
      if (!failed) unawaited(finish(notify: false));
      return;
    }
    if (type == 'participant_error') {
      setState(() => status = event['message'] as String? ?? '搭子暂时无法回应');
      return;
    }
    if (type == 'user_transcript') {
      setState(() {
        caption = event['text'] as String;
        speakerName = widget.group.humanName;
      });
      return;
    }
    final epoch = event['generation'] as int? ?? generation;
    playback = playback.then((_) async {
      if (ending || epoch != generation || !mounted) return;
      switch (type) {
        case 'speaker':
          final id = event['role_id'] as String;
          setState(() {
            speaker = id;
            speakerName = widget.members.firstWhere((m) => m.id == id).name;
            caption = event['text'] as String;
            status = '$speakerName正在说话';
          });
        case 'audio':
          await device.invokeMethod<void>(
              'playCallAudio', base64Decode(event['data'] as String));
        case 'audio_end':
          final result = await device.invokeMethod<Object?>('finishCallAudio');
          final outcome = result is Map ? result['status'] : 'failed';
          if (!ending && epoch == generation) {
            socket?.add(jsonEncode({
              'type': 'played',
              'utterance_id': event['utterance_id'],
              'generation': epoch,
              'status': outcome
            }));
            if (mounted) {
              setState(() {
                speaker = null;
                status =
                    {'discussing', 'winding_down'}.contains(discussionPhase)
                        ? '大家正在聊天'
                        : '正在聆听';
              });
            }
          }
        case 'listening':
          setState(() {
            speaker = null;
            status = '正在聆听';
          });
      }
    }).catchError((Object _) {
      fail('通话音频异常，请重新拨打');
    });
  }

  void gameCommand(String type, {String value = '', String action = ''}) {
    if (gameChoiceBusy ||
        socket?.readyState != WebSocket.open ||
        gameState == null) {
      return;
    }
    setState(() => gameChoiceBusy = true);
    socket!.add(jsonEncode({
      'type': type,
      'value': value,
      'action': action,
      'revision': gameState!['revision'],
      'stage': gameState!['action_stage']
    }));
  }

  Widget gameControls() {
    final state = gameState!;
    final options = Map<String, dynamic>.from(state['options'] as Map? ?? {});
    final paused = state['paused'] == true;
    String name(String id) => id == 'self'
        ? '你'
        : widget.members.where((p) => p.id == id).firstOrNull?.name ?? id;
    void details() {
      final own = Map<String, dynamic>.from(state['private'] as Map? ?? {});
      const labels = {
        'wolf': '狼人',
        'seer': '预言家',
        'witch': '女巫',
        'villager': '村民'
      };
      showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
                  title: Text(labels[own['identity']] ?? '本局记录'),
                  content: SingleChildScrollView(
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        if (own['teammates'] is List)
                          Text(
                              '狼队：${(own['teammates'] as List).map((p) => name(p as String)).join('、')}'),
                        for (final clue in own['clues'] as List? ?? [])
                          Text(
                              '第 ${clue['day']} 夜：${name(clue['target'] as String)}是${clue['wolf'] == true ? '狼人' : '好人'}'),
                        if (own['potions'] is Map)
                          Text(
                              '解药：${own['potions']['save'] == true ? '可用' : '已用'}　毒药：${own['potions']['poison'] == true ? '可用' : '已用'}'),
                        if (own['victim'] is String)
                          Text('今晚被袭击的是：${name(own['victim'] as String)}'),
                        const SizedBox(height: 12),
                        for (final item in (state['messages'] as List)
                            .reversed
                            .take(12)
                            .toList()
                            .reversed)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                  '${item['speaker'] == null ? '提示' : name(item['speaker'] as String)}：${item['text']}',
                                  style: const TextStyle(
                                      fontSize: 13, height: 1.5))),
                      ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('知道了'))
                  ]));
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (state['action_hint'] is String)
        Text(state['action_hint'] as String,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 12, color: TodayColors.of(context).textSecondary)),
      Wrap(alignment: WrapAlignment.center, spacing: 4, children: [
        TextButton(
            onPressed: details,
            child: Text(state['mode'] == 'wolf' ? '身份与线索' : '本局记录')),
        TextButton(
            onPressed: gameChoiceBusy
                ? null
                : () => gameCommand('game_action',
                    action: paused ? 'resume' : 'pause'),
            child: Text(paused ? '继续游戏' : '暂停')),
        if (state['can_advance'] == true)
          TextButton(
              onPressed: gameChoiceBusy || paused
                  ? null
                  : () => gameCommand('game_action', action: 'advance'),
              child: Text(state['mode'] == 'truth' ? '下一轮' : '进入投票')),
      ]),
      if (options.isNotEmpty)
        ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 140),
            child: SingleChildScrollView(
                child: Wrap(spacing: 6, runSpacing: 4, children: [
              for (final option in options.entries)
                ActionChip(
                    label: Text(option.value.toString()),
                    onPressed: gameChoiceBusy || paused
                        ? null
                        : () => gameCommand('game_choice', value: option.key)),
            ]))),
    ]);
  }

  Future<void> startAudio() async {
    requestingAudio = true;
    try {
      audio = microphone.receiveBroadcastStream().listen((dynamic data) {
        if (!ending && socket?.readyState == WebSocket.open) {
          if (data is Uint8List || data is List<int>) {
            final bytes = data as List<int>;
            socket?.add(muted ? Uint8List(bytes.length) : bytes);
          }
        }
      }, onError: (Object _) => fail('无法读取麦克风'));
      await device
          .invokeMethod<void>('startCallAudio', {'speaker': loudspeaker});
      if (!mounted || ending) return;
      socket?.add(
          jsonEncode({'type': 'client_audio_ready', 'playback_results': true}));
      setState(() => status = '正在聆听');
      timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => seconds++);
      });
    } catch (_) {
      fail('无法启用麦克风，请检查权限');
    } finally {
      requestingAudio = false;
    }
  }

  Future<void> finish({bool notify = true}) async {
    if (ending) return;
    ending = true;
    generation++;
    timer?.cancel();
    if (notify && socket?.readyState == WebSocket.open) {
      socket?.add(jsonEncode({'type': 'hangup'}));
    }
    await audio?.cancel();
    await device.invokeMethod<void>('stopCallAudio');
    await events?.cancel();
    await socket?.close();
    if (mounted) {
      setState(() => allowPop = true);
      Navigator.pop(context);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (requestingAudio) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(finish());
    }
  }

  @override
  void dispose() {
    ending = true;
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    unawaited(audio?.cancel());
    unawaited(events?.cancel());
    unawaited(socket?.close());
    unawaited(device.invokeMethod<void>('stopCallAudio'));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return PopScope(
      canPop: allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(finish());
      },
      child: ApricotScaffold(
        appBar: AppBar(
          title: Text(widget.group.name),
          centerTitle: true,
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
            child: Column(
              children: [
                if (widget.gameSession && gameState != null) gameControls(),
                TodayPageHero(
                  title: '群语音通话中',
                  subtitle: '${widget.members.length + 1} 人正在通话 · '
                      '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}',
                  top: MediaQuery.sizeOf(context).height >= 740 ? 39 : 4,
                  bottom: 14,
                  fontSize: 34,
                  subtitleSize: 20,
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final total = widget.members.length + 1;
                      final columns = total <= 3 ? total.clamp(2, 3) : 3;
                      final size = (constraints.maxWidth / columns - 16)
                          .clamp(42.0, total <= 4 ? 106.0 : 58.0);
                      final scale = MediaQuery.textScalerOf(context);
                      return Center(
                        child: SingleChildScrollView(
                          child: GridView.count(
                            key: const ValueKey('group-call-members'),
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: columns,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 9,
                            mainAxisExtent: size +
                                40 +
                                scale.scale(13) * 1.4 +
                                scale.scale(10) * 1.4,
                            children: [
                              for (final member in widget.members)
                                _tile(
                                  member.name,
                                  AssistantAvatar(
                                    role: member.roleName,
                                    size: size,
                                    cornerRadius: size / 2,
                                    backgroundColor: c.avatarBg,
                                  ),
                                  speaker == member.id,
                                ),
                              _tile(
                                '${widget.group.humanName}（我）',
                                ClipOval(
                                  child: UserAvatar(
                                    useAppFallback: true,
                                    avatarData: widget.userAvatarData,
                                    username: widget.group.humanName,
                                    size: size,
                                  ),
                                ),
                                false,
                                self: true,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 12),
                  child: Text(
                    status,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: failed ? c.danger : c.textSecondary,
                    ),
                  ),
                ),
                if (caption.isNotEmpty)
                  TodayGlassCard(
                    key: const ValueKey('group-call-captions'),
                    radius: 18,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      height: 54 +
                          (MediaQuery.textScalerOf(context).scale(12) - 12) * 4,
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              caption.isEmpty ? '通话字幕' : '$speakerName · 实时字幕',
                              style: TextStyle(
                                fontSize: 13,
                                color: c.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              caption.isEmpty ? '说话时，字幕会显示在这里' : caption,
                              style: TextStyle(
                                fontSize: 15,
                                height: 1.6,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    CallControl(
                      muted ? Icons.mic_off_outlined : Icons.mic_none_outlined,
                      muted ? '取消静音' : '静音',
                      () => setState(() => muted = !muted),
                      active: muted,
                    ),
                    CallControl(
                      Icons.volume_up_outlined,
                      '扬声器',
                      () async {
                        try {
                          await device.invokeMethod<void>(
                            'setCallSpeaker',
                            !loudspeaker,
                          );
                          if (mounted) {
                            setState(() => loudspeaker = !loudspeaker);
                          }
                        } catch (_) {
                          fail('无法切换扬声器');
                        }
                      },
                      active: loudspeaker,
                    ),
                    CallControl(
                        Icons.person_add_alt_1_outlined,
                        '通话成员',
                        () => showModalBottomSheet<void>(
                            context: context,
                            builder: (context) => SafeArea(
                                    child:
                                        ListView(shrinkWrap: true, children: [
                                  for (final member in widget.members)
                                    ListTile(
                                        leading: AssistantAvatar(
                                            role: member.roleName,
                                            size: 48,
                                            cornerRadius: 24),
                                        title: Text(member.name)),
                                  ListTile(
                                      leading: ClipOval(
                                          child: UserAvatar(
                                              useAppFallback: true,
                                              avatarData: widget.userAvatarData,
                                              username: widget.group.humanName,
                                              size: 48)),
                                      title:
                                          Text('${widget.group.humanName}（我）')),
                                ])))),
                  ],
                ),
                SizedBox(
                    height: MediaQuery.sizeOf(context).height >= 740 ? 72 : 18),
                Tooltip(
                  message: '挂断',
                  child: SizedBox(
                    width: double.infinity,
                    height: 58,
                    child: FilledButton.icon(
                      onPressed: () => unawaited(finish()),
                      style: FilledButton.styleFrom(
                        backgroundColor: c.primaryBg,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                        textStyle:
                            Theme.of(context).textTheme.labelLarge?.copyWith(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                      icon: const Icon(Icons.call_end_rounded, size: 32),
                      label: const Text('挂断'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(
    String name,
    Widget avatar,
    bool speaking, {
    bool self = false,
  }) {
    final c = TodayColors.of(context);
    return Semantics(
      label: speaking ? '$name，正在说话' : name,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: speaking ? c.wash : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: speaking ? Border.all(color: c.accent, width: 1.5) : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            avatar,
            const SizedBox(height: 6),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            if (speaking)
              Text(
                '说话中',
                style: TextStyle(fontSize: 10, color: c.accent),
              )
            else if (self && muted)
              Text(
                '已静音',
                style: TextStyle(fontSize: 10, color: c.textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}
