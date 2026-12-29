import 'package:flutter/material.dart';

/// Keep the caption tappable. Paint above opaque art without covering the
/// caption, changing the hit target, or intercepting pointer events.
class IconFeedback extends StatefulWidget {
  const IconFeedback({
    required this.size,
    required this.onTap,
    required this.child,
    this.radius,
    this.top = 0,
    this.centered = false,
    super.key,
  });

  final Size size;
  final double? radius;
  final double top;
  final bool centered;
  final VoidCallback? onTap;
  final Widget child;

  @override
  State<IconFeedback> createState() => _IconFeedbackState();
}

class _IconFeedbackState extends State<IconFeedback> {
  final states = WidgetStatesController();

  @override
  void dispose() {
    states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: widget.onTap,
      statesController: states,
      splashFactory: NoSplash.splashFactory,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      child: Stack(fit: StackFit.passthrough, children: [
        widget.child,
        Positioned.fill(
          top: widget.top,
          child: IgnorePointer(
            child: Align(
              alignment:
                  widget.centered ? Alignment.center : Alignment.topCenter,
              child: SizedBox.fromSize(
                size: widget.size,
                child: ValueListenableBuilder(
                  valueListenable: states,
                  builder: (context, value, _) {
                    final pressed = value.contains(WidgetState.pressed);
                    final focused = value.contains(WidgetState.focused) ||
                        value.contains(WidgetState.hovered);
                    final color = dark ? Colors.white : const Color(0xff183c70);
                    return AnimatedContainer(
                      duration: Duration(milliseconds: pressed ? 0 : 155),
                      curve: Curves.easeOut,
                      decoration: BoxDecoration(
                        shape: widget.radius == null
                            ? BoxShape.circle
                            : BoxShape.rectangle,
                        borderRadius: widget.radius == null
                            ? null
                            : BorderRadius.circular(widget.radius!),
                        color: color.withValues(
                            alpha: widget.onTap == null
                                ? 0
                                : pressed
                                    ? .16
                                    : focused
                                        ? .09
                                        : 0),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
