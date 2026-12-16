import 'package:flutter/material.dart';

/// Keep the reading anchor when the keyboard or an in-layout composer panel
/// changes the viewport. Newest messages stay above the composer; history does
/// not jump to the bottom just because a panel was opened.
class ChatViewportResize extends StatefulWidget {
  const ChatViewportResize(
      {required this.controller, required this.child, super.key});
  final ScrollController controller;
  final Widget child;
  @override
  State<ChatViewportResize> createState() => _ChatViewportResizeState();
}

class _ChatViewportResizeState extends State<ChatViewportResize> {
  double? _height;
  double? _maxExtent;
  bool _userScrolling = false;
  bool _jumpScheduled = false;

  @override
  void didUpdateWidget(covariant ChatViewportResize oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _maxExtent = null;
      _userScrolling = false;
    }
  }

  void _scheduleStickToBottom() {
    if (_jumpScheduled) return;
    _jumpScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _jumpScheduled = false;
      final scroll = widget.controller;
      if (!mounted ||
          _userScrolling ||
          !scroll.hasClients ||
          !scroll.position.hasContentDimensions) {
        return;
      }
      final updated = scroll.position;
      if (updated.extentAfter > .1) {
        scroll.jumpTo(updated.maxScrollExtent);
      }
    });
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _userScrolling = true;
    } else if (notification is ScrollEndNotification) {
      _userScrolling = false;
    }
    return false;
  }

  bool _onMetricsChanged(ScrollMetricsNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final metrics = notification.metrics;
    final previousMax = _maxExtent;
    _maxExtent = metrics.maxScrollExtent;
    final scroll = widget.controller;
    if (previousMax != null &&
        metrics.maxScrollExtent > previousMax + .5 &&
        previousMax - metrics.pixels < 48 &&
        !_userScrolling &&
        scroll.hasClients &&
        scroll.position.hasContentDimensions) {
      _scheduleStickToBottom();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: _onMetricsChanged,
          child: LayoutBuilder(builder: (context, constraints) {
            final previousHeight = _height;
            _height = constraints.maxHeight;
            final scroll = widget.controller;
            if (previousHeight != null &&
                (previousHeight - constraints.maxHeight).abs() > .1 &&
                scroll.hasClients &&
                scroll.position.hasContentDimensions) {
              final position = scroll.position;
              final stickToBottom = position.extentAfter < 48;
              final offset = position.pixels;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted ||
                    !scroll.hasClients ||
                    scroll.position.isScrollingNotifier.value) {
                  return;
                }
                final updated = scroll.position;
                final target = stickToBottom
                    ? updated.maxScrollExtent
                    : offset
                        .clamp(updated.minScrollExtent, updated.maxScrollExtent)
                        .toDouble();
                if ((updated.pixels - target).abs() > .1) scroll.jumpTo(target);
              });
            }
            return widget.child;
          }),
        ),
      );
}
