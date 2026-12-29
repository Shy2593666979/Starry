import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/features/auth/presentation/role_editor_choices.dart';
import 'package:flutter/material.dart';

const editorCanvas = ApricotScaffold.canvas;

Future<T?> showRoleSheet<T>(BuildContext context, String title, Widget body) {
  final c = TodayColors.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    showDragHandle: true,
    builder: (context) => SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom +
            24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: TodayColors.of(context).textPrimary,
            ),
          ),
          const SizedBox(height: 18),
          body,
        ],
      ),
    ),
  );
}

class RoleFieldSheet extends StatefulWidget {
  const RoleFieldSheet({
    required this.initial,
    required this.limit,
    this.options = const [],
    super.key,
  });

  final String initial;
  final int limit;
  final List<String> options;

  @override
  State<RoleFieldSheet> createState() => _RoleFieldSheetState();
}

class _RoleFieldSheetState extends State<RoleFieldSheet> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.options.isNotEmpty) ...[
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              for (final option in widget.options)
                ApricotChip(
                  label: option,
                  selected: option == _text.text,
                  onTap: () => setState(() => _text.text = option),
                ),
            ],
          ),
          const SizedBox(height: 15),
        ],
        TodayGlassCard(
          radius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: TextField(
            controller: _text,
            autofocus: widget.options.isEmpty,
            maxLength: widget.limit,
            minLines: widget.limit == 2000 ? 5 : 1,
            maxLines: widget.limit > 30 ? 7 : 1,
            onChanged: (_) => setState(() {}),
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: c.textPrimary),
            decoration: const InputDecoration(
              filled: false,
              isDense: true,
              counterText: '',
              contentPadding: EdgeInsets.symmetric(vertical: 6),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: _text.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, _text.text.trim()),
            child: const Text('确定'),
          ),
        ),
      ],
    );
  }
}

class RoleTagsSheet extends StatefulWidget {
  const RoleTagsSheet(this.initial, {super.key});
  final List<String> initial;

  @override
  State<RoleTagsSheet> createState() => _RoleTagsSheetState();
}

class _RoleTagsSheetState extends State<RoleTagsSheet> {
  late final _tags = List.of(widget.initial);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RoleTraitPicker(
            showTitle: false,
            selected: _tags,
            onToggle: (label) => setState(() {
              if (!_tags.remove(label) && _tags.length < 3) {
                _tags.add(label);
              }
            }),
          ),
          if (_tags.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text('已选  ${_tags.join(' · ')}',
                    style: TextStyle(
                        fontSize: 14, color: TodayColors.of(context).tagFg))),
          const SizedBox(height: 18),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _tags.length < 2 || _tags.length > 3
                  ? null
                  : () => Navigator.pop(context, _tags),
              child: const Text('确定'),
            ),
          ),
        ],
      );
}

class RoleSummaryRow extends StatelessWidget {
  const RoleSummaryRow(
    this.label,
    this.content, {
    this.onTap,
    this.vertical = false,
    this.requiredField = false,
    this.chevron = true,
    this.showDivider = true,
    super.key,
  });

  final String label;
  final Widget content;
  final VoidCallback? onTap;
  final bool vertical, requiredField;
  final bool chevron;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    final title = Row(mainAxisSize: MainAxisSize.min, children: [
      Text(
        label,
        style: TextStyle(
            fontSize: 17, fontWeight: FontWeight.w600, color: c.textPrimary),
      ),
      if (requiredField)
        Text(" *",
            semanticsLabel: "必填",
            style: TextStyle(fontSize: 15, color: c.tagFg))
    ]);
    final stacked = vertical || MediaQuery.textScalerOf(context).scale(15) > 19;
    final styledContent = DefaultTextStyle.merge(
      style: TextStyle(
          fontSize: 16,
          height: 1.25,
          fontWeight: FontWeight.w500,
          color: c.textSecondary),
      child: content,
    );
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        alignment: Alignment.centerLeft,
        padding: EdgeInsets.symmetric(vertical: vertical ? 12 : 10),
        decoration: showDivider
            ? BoxDecoration(
                border: Border(bottom: BorderSide(color: c.divider, width: 1)),
              )
            : null,
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, const SizedBox(height: 8), styledContent],
              )
            : Row(
                children: [
                  title,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: styledContent,
                    ),
                  ),
                  if (chevron && onTap != null) ...[
                    const SizedBox(width: 6),
                    TodayIcon(
                      TodaySymbol.chevronRight,
                      size: 20,
                      color: c.textPrimary,
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class VoiceSummary extends StatelessWidget {
  const VoiceSummary({
    required this.label,
    required this.playing,
    required this.preview,
    required this.select,
    super.key,
  });

  final String label;
  final bool playing;
  final VoidCallback? preview;
  final VoidCallback? select;

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return TodayGlassCard(
      radius: 18,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: playing ? '停止试听' : '试听',
            child: ApricotPlayBadge(
              playing: playing,
              enabled: preview != null,
              onTap: preview,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              key: select != null ? const ValueKey('voice-selector') : null,
              onTap: select,
              borderRadius: BorderRadius.circular(12),
              child: Row(
                children: [
                  const Expanded(
                      child: TodayWaveMeter(barCount: 24, height: 30)),
                  const SizedBox(width: 12),
                  Flexible(
                    flex: 0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 112),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: c.textSecondary),
                      ),
                    ),
                  ),
                  if (select != null) ...[
                    const SizedBox(width: 4),
                    TodayIcon(
                      TodaySymbol.chevronRight,
                      size: 16,
                      color: c.textSecondary,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
