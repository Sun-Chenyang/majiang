import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app_glass_theme.dart';
import 'glass_card.dart';
import 'skeuo_button.dart';

/// 磨砂玻璃抽屉弹窗（Glass Modal Bottom Sheet）。
///
/// 用法：
/// ```dart
/// showGlassModalBottomSheet(
///   context,
///   title: '番型详情',
///   builder: (_) => const Text('内容'),
/// );
/// ```
///
/// 特性：
///  - 悬浮式：四边留白 + 四角圆角 30，区别于贴边的老式 sheet；
///  - 单层磨砂，沿用卡片的凸面亮边，弧光只绘制在内容下方；
///  - 默认支持拖拽把手下滑关闭（沿 showModalBottomSheet 手势）；
///  - 自动避开键盘（viewInsets）。
Future<T?> showGlassModalBottomSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String? title,
  Color? accent,
  Color? barrierColor,
  bool showDragHandle = true,
}) {
  final effectiveAccent = accent ?? GlassColors.mint;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    enableDrag: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    // 冷墨遮罩在突出弹层的同时保留底图色彩。
    barrierColor: barrierColor ?? GlassColors.scrim.withValues(alpha: 0.18),
    builder: (sheetContext) => _GlassSheet(
      title: title,
      accent: effectiveAccent,
      showDragHandle: showDragHandle,
      child: Builder(builder: builder),
    ),
  );
}

class _GlassSheet extends StatelessWidget {
  const _GlassSheet({
    required this.child,
    required this.accent,
    this.title,
    this.showDragHandle = true,
  });

  final Widget child;
  final Color accent;
  final String? title;
  final bool showDragHandle;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final palette = GlassColors.current;

    return Padding(
      // 键盘弹起时把整个抽屉顶上去
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        // 悬浮边距：左右 12 / 底 12，让磨砂边缘能"折"出环境光
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        constraints: BoxConstraints(maxHeight: mq.size.height * 0.82),
        child: GlassCard(
          radius: GlassRadius.xl,
          padding: EdgeInsets.zero,
          ambient: accent,
          blurSigma: 10,
          fill: LinearGradient(
            begin: GlassLight.begin,
            end: GlassLight.end,
            colors: [palette.sheetHi, palette.sheetLo],
          ),
          child: CustomPaint(
            painter: mq.highContrast
                ? null
                : _SheetReflections(accent, palette),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showDragHandle) _dragHandle(),
                  if (title != null) ...[
                    const SizedBox(height: 6),
                    _header(context),
                  ],
                  Flexible(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dragHandle() {
    return Center(
      child: Container(
        width: 38,
        height: 4.5,
        decoration: BoxDecoration(
          // 把手在浅色、暗色玻璃上均与底色保持区分。
          borderRadius: BorderRadius.circular(GlassRadius.pill),
          color: GlassColors.textSecondary.withValues(alpha: 0.32),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title!, style: GlassTypography.title)),
        SkeuoButton(
          icon: Icons.close_rounded,
          glass: true,
          accent: accent,
          minHeight: 38,
          haptics: false,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}

/// 光斑以弹层宽度为基准，长列表也只在两角保留反光。外层 GlassCard
/// 负责圆角裁剪、磨砂与亮边，这里只给玻璃着色，不再采样背景。
class _SheetReflections extends CustomPainter {
  const _SheetReflections(this.accent, this.palette);

  final Color accent;
  final GlassPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final dark = palette.isDark;
    final keyLight = dark ? palette.mint : accent;
    final reflected = dark ? palette.thumbTint(accent) : palette.iceBlue;
    // 受光侧先聚色，再沿弧面收成一道窄亮光，向正文区淡出。
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(-0.12 * w, -0.72 * w),
          1.18 * w,
          [
            palette.rim(0.22),
            keyLight.withValues(alpha: dark ? 0.16 : 0.28),
            keyLight.withValues(alpha: dark ? 0.08 : 0.14),
            palette.rim(0.70),
            palette.rim(0.24),
            palette.rim(0),
          ],
          const [0.62, 0.76, 0.80, 0.806, 0.84, 1],
        ),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          rect.bottomRight + Offset(0.28 * w, 0.48 * w),
          0.96 * w,
          [
            reflected.withValues(alpha: dark ? 0.15 : 0.30),
            reflected.withValues(alpha: dark ? 0.06 : 0.12),
            palette.rim(0.42),
            palette.rim(0.16),
            reflected.withValues(alpha: 0),
          ],
          const [0.56, 0.73, 0.74, 0.78, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_SheetReflections oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.palette != palette;
}
