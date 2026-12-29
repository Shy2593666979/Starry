import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:starry/core/design/apricot_scaffold.dart';
import 'package:starry/core/theme/today_theme.dart';
import 'package:starry/core/widgets/center_toast.dart';
import 'package:flutter/material.dart';

class AvatarCropPage extends StatefulWidget {
  const AvatarCropPage({required this.image, super.key});
  final Uint8List image;

  @override
  State<AvatarCropPage> createState() => _AvatarCropPageState();
}

class _AvatarCropPageState extends State<AvatarCropPage> {
  final _transform = TransformationController();
  bool _saving = false;
  Size? _imageSize;
  double? _diameter;
  double _zoom = 1.0;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.image);
      final frame = await codec.getNextFrame();
      final size =
          Size(frame.image.width.toDouble(), frame.image.height.toDouble());
      frame.image.dispose();
      codec.dispose();
      if (mounted) setState(() => _imageSize = size);
    } on Exception {
      if (mounted) {
        showCenterToast(context, '无法读取这张图片，请重新选择');
        Navigator.of(context).pop();
      }
    }
  }

  Size _displaySize(double diameter) {
    final size = _imageSize!;
    final scale = diameter / size.shortestSide;
    return Size(size.width * scale, size.height * scale);
  }

  void _applyZoom(double zoom) {
    if (_diameter == null || _imageSize == null) return;
    final clamped = zoom.clamp(1.0, 4.0);
    final size = _displaySize(_diameter!);
    final dx = (_diameter! - size.width * clamped) / 2;
    final dy = (_diameter! - size.height * clamped) / 2;
    _transform.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(clamped, clamped, 1, 1);
    setState(() => _zoom = clamped);
  }

  void _reset() => _applyZoom(1.0);

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final codec = await ui.instantiateImageCodec(widget.image);
      final frame = await codec.getNextFrame();
      codec.dispose();
      final display = _displaySize(_diameter!);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.scale(512 / _diameter!);
      canvas.transform(_transform.value.storage);
      canvas.drawImageRect(
        frame.image,
        Rect.fromLTWH(
          0,
          0,
          frame.image.width.toDouble(),
          frame.image.height.toDouble(),
        ),
        Offset.zero & display,
        Paint()..filterQuality = FilterQuality.high,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(512, 512);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      picture.dispose();
      frame.image.dispose();
      if (mounted && data != null) {
        Navigator.of(context).pop(data.buffer.asUint8List());
      }
    } on Exception {
      if (mounted) showCenterToast(context, '头像裁剪失败，请重试');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = TodayColors.of(context);
    return ApricotScaffold(
      appBar: AppBar(title: const Text('裁剪头像'), centerTitle: true),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          child: Column(
            children: [
              const TodayPageHero(
                subtitleSize: 18,
                fontSize: 32,
                top: 18,
                title: '裁剪你的头像',
                subtitle: '拖动或缩放，选取最合适的区域。',
                bottom: 20,
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final diameter = constraints.maxWidth.clamp(220.0, 340.0);
                  if (_imageSize == null) {
                    return SizedBox.square(
                      dimension: diameter,
                      child: const Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (_diameter != diameter) {
                    _diameter = diameter;
                    final size = _displaySize(diameter);
                    _transform.value = Matrix4.identity()
                      ..translateByDouble(
                        (diameter - size.width) / 2,
                        (diameter - size.height) / 2,
                        0,
                        1,
                      );
                  }
                  final display = _displaySize(diameter);
                  return Container(
                    decoration: BoxDecoration(
                      color: c.wash,
                      borderRadius: BorderRadius.circular(diameter / 2),
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(diameter / 2),
                      border: Border.all(
                        color: const Color(0xEEFFFFFF),
                        width: 3,
                      ),
                    ),
                    child: ClipRSuperellipse(
                      borderRadius: BorderRadius.circular(diameter / 2),
                      child: SizedBox.square(
                        dimension: diameter,
                        child: InteractiveViewer(
                          transformationController: _transform,
                          constrained: false,
                          alignment: Alignment.topLeft,
                          minScale: 1,
                          maxScale: 5,
                          child: Image.memory(
                            widget.image,
                            width: display.width,
                            height: display.height,
                            fit: BoxFit.fill,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 22),
              TodayGlassCard(
                radius: 20,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _toolButton(
                          icon: Icons.zoom_out_rounded,
                          label: '缩小',
                          onTap: () => _applyZoom(_zoom - 0.35),
                        ),
                        _toolButton(
                          icon: Icons.zoom_in_rounded,
                          label: '放大',
                          onTap: () => _applyZoom(_zoom + 0.35),
                        ),
                        _toolButton(
                          icon: Icons.crop_free_rounded,
                          label: '重置位置',
                          onTap: _reset,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        activeTrackColor: c.primaryBg,
                        inactiveTrackColor: c.soft,
                        thumbColor: c.primaryBg,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 7,
                        ),
                        overlayShape: SliderComponentShape.noOverlay,
                      ),
                      child: Slider(
                        value: _zoom,
                        min: 1.0,
                        max: 4.0,
                        onChanged: _applyZoom,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: ApricotFooter(
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton(
            onPressed: _saving || _imageSize == null ? null : _save,
            child: Text(_saving ? '正在保存…' : '使用头像'),
          ),
        ),
      ),
    );
  }

  Widget _toolButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final c = TodayColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
                size: const Size.square(26),
                painter: _CropToolPainter(icon, c.textPrimary)),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CropToolPainter extends CustomPainter {
  const _CropToolPainter(this.icon, this.ink);
  final IconData icon;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.7
      ..color = ink;
    if (icon == Icons.crop_free_rounded) {
      canvas.translate(13, 13);
      canvas.drawCircle(
          Offset.zero, 6, Paint()..color = const Color(0xffb3ceff));
      for (var i = 0; i < 4; i++) {
        canvas.drawPath(
            Path()
              ..moveTo(3, -10)
              ..quadraticBezierTo(11, -11, 10, -3),
            pen);
        canvas.rotate(1.57079632679);
      }
      return;
    }
    canvas.drawLine(
        const Offset(17, 17), const Offset(23, 23), pen..strokeWidth = 4);
    canvas.drawLine(
        const Offset(17, 17),
        const Offset(23, 23),
        Paint()
          ..color = const Color(0xffffbb78)
          ..strokeWidth = 1.8);
    const lens = Rect.fromLTWH(2, 2, 17, 18);
    canvas.drawOval(lens, Paint()..color = const Color(0xffb4c9ff));
    canvas.drawOval(lens, pen..strokeWidth = 1.6);
    pen.color = const Color(0xff233557);
    canvas.drawLine(const Offset(7, 11), const Offset(14, 11), pen);
    if (icon == Icons.zoom_in_rounded) {
      canvas.drawLine(const Offset(10.5, 7.5), const Offset(10.5, 14.5), pen);
    }
  }

  @override
  bool shouldRepaint(_CropToolPainter old) =>
      old.icon != icon || old.ink != ink;
}
