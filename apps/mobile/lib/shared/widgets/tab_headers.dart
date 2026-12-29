import 'package:starry/core/design/sketch_controls.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:flutter/material.dart';

class GreetingHeader extends StatelessWidget {
  const GreetingHeader({
    required this.text,
    required this.action,
    required this.onCreate,
    this.subtitle,
    this.accent,
    super.key,
  });

  final String text, action;
  final String? subtitle;
  final Widget? accent;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  header: true,
                  child: Row(children: [
                    Flexible(
                        child: Text(
                      text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 21,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: c.mainInk,
                      ),
                    )),
                    if (accent != null) ...[
                      const SizedBox(width: 7),
                      accent!,
                    ]
                  ]),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.25,
                      fontWeight: FontWeight.w400,
                      color: c.subInk,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onCreate != null) ...[
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .40,
              ),
              child: SketchLabel(action,
                  art: 'add', onTap: onCreate, tint: const Color(0xffffedb9)),
            ),
          ],
        ],
      ),
    );
  }
}

class SearchHeader extends StatelessWidget {
  const SearchHeader({
    required this.search,
    required this.tooltip,
    this.buttonKey,
    this.onCreate,
    this.onLongPress,
    this.actionLabel,
    super.key,
  });

  final Widget search;
  final String tooltip;
  final Key? buttonKey;
  final VoidCallback? onCreate, onLongPress;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Expanded(child: search),
          if (onCreate != null) ...[
            const SizedBox(width: 10),
            if (actionLabel != null)
              Tooltip(
                message: tooltip,
                child: SketchLabel(actionLabel!,
                    key: buttonKey,
                    art: 'pencil',
                    tint: const Color(0xffffedba),
                    onTap: onCreate,
                    onLongPress: onLongPress),
              )
            else
              Tooltip(
                message: tooltip,
                child: Material(
                  key: buttonKey,
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onCreate,
                    onLongPress: onLongPress,
                    child: SizedBox.square(
                      dimension: 40,
                      child: Center(
                        child: sketchIcon('add', 32),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
