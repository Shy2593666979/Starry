import 'dart:ui' as ui;

import 'package:starry/core/design/starry_wordmark.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

/// The same branded scene is used while restoring the session and loading home.
class StartupBrandScene extends StatefulWidget {
  const StartupBrandScene({this.onIntroComplete, super.key});

  final VoidCallback? onIntroComplete;

  @override
  State<StartupBrandScene> createState() => _StartupBrandSceneState();
}

class _StartupBrandSceneState extends State<StartupBrandScene>
    with SingleTickerProviderStateMixin {
  late final _intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2600));
  bool _waitingForFrame = false;

  @override
  void initState() {
    super.initState();
    _intro.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onIntroComplete?.call();
        });
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
    } else if (!WidgetsBinding.instance.sendFramesToEngine) {
      if (!_waitingForFrame) {
        _waitingForFrame = true;
        WidgetsBinding.instance.waitUntilFirstFrameRasterized.then((_) {
          if (mounted && !MediaQuery.disableAnimationsOf(context)) {
            _startIntro();
          }
        });
      }
    } else if (!_waitingForFrame ||
        WidgetsBinding.instance.firstFrameRasterized) {
      _startIntro();
    }
  }

  void _startIntro() {
    if (_intro.value < 1 && !_intro.isAnimating) _intro.forward();
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  double _progress(double start, double end) => Curves.easeOutCubic.transform(
      ((_intro.value * 2600 - start) / (end - start)).clamp(0.0, 1.0));

  Widget _line(String text, Color color, double progress, String key) =>
      Opacity(
        key: ValueKey(key),
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, 5 * (1 - progress)),
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
                sigmaX: 3 * (1 - progress), sigmaY: 3 * (1 - progress)),
            child: Text(text,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: color,
                    fontSize: 21,
                    fontWeight: FontWeight.w500,
                    height: 1.65,
                    letterSpacing: 1.55,
                    decoration: TextDecoration.none)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return TodayBackdrop(
      child: AnimatedBuilder(
        animation: _intro,
        builder: (context, _) {
          // Match Android's solid launch color, then reveal the home gradient.
          final t = (_intro.value * 2600 / 1200).clamp(0.0, 1.0);
          final fade = t * t * (3 - 2 * t);
          return Stack(fit: StackFit.expand, children: [
            ColoredBox(
              key: const ValueKey('startup-sky'),
              color: c.dawnStart.withValues(alpha: 1 - fade),
            ),
            // Keep the mascot still as the tagline appears below it.
            Align(
              alignment: const Alignment(0, -.322),
              child: Opacity(
                key: const ValueKey('startup-logo'),
                opacity: _progress(0, 360),
                child: const StarryWordmark(width: 174, height: 174),
              ),
            ),
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) => Stack(children: [
                  Positioned(
                    top: (constraints.maxHeight - 174) * .339 + 180,
                    left: 20,
                    right: 20,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Opacity(
                          opacity: _progress(450, 1650),
                          child: Text(
                            '星语',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 65,
                              height: 1.2,
                              letterSpacing: 2,
                              shadows: const [
                                Shadow(
                                    offset: Offset(0, 2),
                                    color: Color(0x30233852))
                              ],
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 19),
                        Semantics(
                          label: '每个人，都可以成为你的搭子',
                          excludeSemantics: true,
                          child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _line(
                                    '每个人，',
                                    c.isDark
                                        ? c.textSecondary
                                        : const Color(0xFF475E7B),
                                    _progress(650, 2150),
                                    'startup-tagline-first',
                                  ),
                                  _line(
                                    '都可以成为你的搭子',
                                    c.isDark
                                        ? c.textSecondary
                                        : const Color(0xFF475E7B),
                                    _progress(1100, 2600),
                                    'startup-tagline-second',
                                  ),
                                ],
                              )),
                        ),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
