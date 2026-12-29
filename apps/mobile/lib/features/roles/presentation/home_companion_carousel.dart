import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:starry/core/role_avatar_store.dart';
import 'package:starry/core/theme/app_theme.dart';
import 'package:starry/core/theme/home_palette.dart';
import 'package:starry/features/auth/models/auth_models.dart';
import 'package:starry/features/roles/presentation/home_editorial_art.dart';
import 'package:starry/shared/widgets/assistant_avatar.dart';
import 'package:starry/shared/widgets/avatar_frame.dart';
import 'package:flutter/material.dart';

/// Home B3 dual-card vertical portrait carousel (双人轮播).
class HomeCompanionCarousel extends StatefulWidget {
  const HomeCompanionCarousel({
    required this.roles,
    required this.active,
    required this.onChat,
    required this.onDetail,
    required this.onAll,
    this.headline,
    super.key,
  });

  final List<RoleOption> roles;
  final bool active;
  final Future<void> Function(RoleOption) onChat, onDetail;
  final VoidCallback onAll;
  final String? headline;

  @override
  State<HomeCompanionCarousel> createState() => _HomeCompanionCarouselState();
}

class _HomeCompanionCarouselState extends State<HomeCompanionCarousel>
    with WidgetsBindingObserver {
  static const _greetings = [
    '来啦，陪你说会儿话。',
    '一起学习、聊天、放松。',
    '今天想聊点什么？',
    '今天过得怎么样呀？',
    '今天有什么事让你笑了？',
    '最近有什么想跟我分享的？',
    '有什么想说的？我听着呢。',
    '今天有啥想吐槽的吗？',
    '最近在期待什么呀？',
    '有什么纠结的事？我们一起想想。',
    '最近听到什么好听的歌了吗？',
    '今天吃到什么好吃的了？',
    '要是现在能出去走走，你想去哪儿？',
    '最近遇到什么新鲜事了吗？',
    '今天有什么值得记住的小事？',
    '有什么好消息想跟我说吗？',
    '明天有什么打算呀？',
    '现在心情怎么样呀？',
    '要不要随便聊两句？',
  ];

  final _random = math.Random();
  final _slideGreetings = <int, String>{};
  late final PageController _pages = PageController(
    viewportFraction: widget.roles.length == 1 ? 0.88 : 0.63,
    initialPage: widget.roles.length == 1 ? 0 : widget.roles.length * 16,
  );
  late int _page = _pages.initialPage;
  Timer? _timer;
  bool _opening = false, _touching = false;
  bool _foreground = true;

  bool get _multiple => widget.roles.length > 1;
  int get _index => _page % widget.roles.length;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground = WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _schedule();
  }

  @override
  void didUpdateWidget(covariant HomeCompanionCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    if (!_multiple || !widget.active || !_foreground) return;
    _timer = Timer(const Duration(seconds: 4), () {
      if (mounted &&
          !_touching &&
          !_opening &&
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          !MediaQuery.disableAnimationsOf(context) &&
          _pages.hasClients &&
          !_pages.position.isScrollingNotifier.value) {
        _move(_page + 1);
      } else {
        _schedule();
      }
    });
  }

  void _move(int page) {
    if (!_multiple || !_pages.hasClients || page < 0) return;
    final current = _pages.page ?? _page.toDouble();
    if ((current - page).abs() < .000001) return;
    _schedule();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(page);
    } else {
      unawaited(_pages.animateToPage(
        page,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      ));
    }
  }

  Future<void> _open(
      Future<void> Function(RoleOption) action, RoleOption role) async {
    if (_opening) return;
    _opening = true;
    try {
      await action(role);
    } finally {
      _opening = false;
      if (mounted) _schedule();
    }
  }

  void _pageChanged(int page) {
    if (page == _page) return;
    setState(() {
      _page = page;
    });
  }

  String _greetingFor(int page) => _slideGreetings.putIfAbsent(
        page,
        () => _greetings[_random.nextInt(_greetings.length)],
      );

  bool _onCarouselScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollEndNotification) {
      _slideGreetings.removeWhere((page, _) => (page - _page).abs() > 2);
      _schedule();
    }
    return false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final scale = MediaQuery.textScalerOf(context);
    final narrow = screenWidth < 340;
    final dotCount = math.min(widget.roles.length, 5);
    final firstDot =
        (_index - dotCount ~/ 2).clamp(0, widget.roles.length - dotCount);
    final cardHeight = (screenWidth * 0.85).clamp(290.0, 368.0) +
        math.max(0, scale.scale(14) - 14) * 3.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.headline != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Text(
              widget.headline!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StarryTypography.sectionTitle.copyWith(
                fontSize: narrow ? 19.5 : 21.5,
                height: 1.2,
                fontWeight: FontWeight.w800,
                color: HomePalette.ink,
              ),
            ),
          ),
        Listener(
          onPointerDown: (_) => _touching = true,
          onPointerUp: (_) {
            _touching = false;
            _schedule();
          },
          onPointerCancel: (_) {
            _touching = false;
            _schedule();
          },
          child: SizedBox(
            height: cardHeight,
            child: NotificationListener<ScrollNotification>(
              onNotification: _onCarouselScroll,
              child: PageView.builder(
                controller: _pages,
                padEnds: false,
                clipBehavior: Clip.none,
                physics: _multiple
                    ? const PageScrollPhysics()
                    : const NeverScrollableScrollPhysics(),
                itemCount: _multiple ? null : 1,
                onPageChanged: _pageChanged,
                itemBuilder: (context, page) {
                  final roleIndex = page % widget.roles.length;
                  final role = widget.roles[roleIndex];
                  final greeting = _greetingFor(page);
                  return AnimatedBuilder(
                    animation: _pages,
                    builder: (context, _) {
                      final current =
                          (_pages.hasClients && _pages.position.haveDimensions)
                              ? (_pages.page ?? _page.toDouble())
                              : _page.toDouble();
                      final distance = (current - page).abs().clamp(0.0, 1.0);
                      return _portraitCard(
                        role: role,
                        roleIndex: roleIndex,
                        page: page,
                        greeting: greeting,
                        distance: distance,
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
        if (_multiple)
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 2),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = firstDot; i < firstDot + dotCount; i++)
                    Semantics(
                      button: true,
                      selected: i == _index,
                      label: '切换到${widget.roles[i].displayName}',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _move(_page + i - _index),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 3, vertical: 4),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            key: ValueKey('carousel-dot-${widget.roles[i].id}'),
                            width: i == _index ? 15 : 5.5,
                            height: 5.5,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              color: i == _index
                                  ? HomePalette.accent
                                  : const Color(0xFFEED3C3),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _portraitCard({
    required RoleOption role,
    required int roleIndex,
    required int page,
    required String greeting,
    required double distance,
  }) {
    final name = role.displayName;
    final (topColor, bottomColor, scrimBase) =
        HomePalette.tintForIndex(roleIndex);
    final activeWeight = (1.0 - distance).clamp(0.0, 1.0);
    final topInset = ui.lerpDouble(0, 22, distance)!;
    final bottomInset = ui.lerpDouble(0, 14, distance)!;
    final isPrimary = distance < 0.45;

    return Padding(
      padding: EdgeInsets.fromLTRB(14, topInset, 0, bottomInset),
      child: GestureDetector(
        onTap: () {
          if (isPrimary) {
            _open(widget.onDetail, role);
          } else {
            _move(page);
          }
        },
        child: Container(
          key: ValueKey('companion-card-${role.id}'),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Color.lerp(
                  const Color(0x228C5738),
                  const Color(0x108C5738),
                  distance,
                )!,
                blurRadius: ui.lerpDouble(20, 12, distance)!,
                offset: Offset(0, ui.lerpDouble(10, 5, distance)!),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 1. Warm pastel portrait backdrop
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [topColor, bottomColor],
                    ),
                  ),
                ),

                // 2. Full-bleed companion portrait
                ListenableBuilder(
                  listenable: RoleAvatarStore.images,
                  builder: (context, _) {
                    final uploaded = RoleAvatarStore.images.value[role.name];
                    if (uploaded != null) {
                      return Image.memory(
                        uploaded,
                        gaplessPlayback: true,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -0.22),
                        cacheWidth: 720,
                      );
                    }
                    final asset = squareAvatarAsset(
                      RoleAvatarStore.assets[role.name] ??
                          assistantAvatarAsset(role.name),
                    );
                    return Image.asset(
                      asset,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.22),
                      cacheWidth: 720,
                      errorBuilder: (_, __, ___) => Center(
                        child: AssistantAvatar(
                          role: role.name,
                          size: 120,
                          cornerRadius: 28,
                        ),
                      ),
                    );
                  },
                ),

                // 3. Playful coral sparks at top-right of active card
                if (activeWeight > 0.15)
                  Positioned(
                    right: 16,
                    top: 34,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: activeWeight,
                        child: const WarmSparksDecoration(),
                      ),
                    ),
                  ),

                // 4. Warm caramel bottom scrim so white text pops cozily
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 195,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            scrimBase.withValues(alpha: 0.0),
                            scrimBase.withValues(alpha: 0.48),
                            scrimBase.withValues(alpha: 0.88),
                          ],
                          stops: const [0.0, 0.45, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),

                // 5. Bottom overlay: Name + Online badge + Greeting + Cream Pill CTA
                Positioned(
                  left: 16,
                  right: 14,
                  bottom: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: ui.lerpDouble(23, 19.5, distance),
                                height: 1.15,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                shadows: const [
                                  Shadow(
                                    color: Color(0x28000000),
                                    blurRadius: 6,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Container(
                            width: 7.5,
                            height: 7.5,
                            decoration: BoxDecoration(
                              color: const Color(0xFF68C440),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.92),
                                width: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '在线',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        greeting,
                        key: (page - _page).abs() <= 1
                            ? ValueKey('carousel-greeting-${role.id}')
                            : null,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.8,
                          height: 1.35,
                          fontWeight: FontWeight.w400,
                          color: Colors.white.withValues(alpha: 0.92),
                        ),
                      ),
                      if (activeWeight > 0.25) ...[
                        SizedBox(height: 10 * activeWeight),
                        Opacity(
                          opacity: activeWeight,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Material(
                              color: const Color(0xFFFFF9F2),
                              shape: const StadiumBorder(),
                              elevation: 0,
                              child: InkWell(
                                customBorder: const StadiumBorder(),
                                onTap: () => _open(widget.onChat, role),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 15, vertical: 8),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '和我聊聊',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: HomePalette.ink,
                                        ),
                                      ),
                                      SizedBox(width: 3),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 16.5,
                                        color: HomePalette.ink,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // 6. Crisp luminous white inner rim
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.78),
                          width: 1.6,
                        ),
                      ),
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
}
