import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lg;

import '../app_glass_theme.dart';

/// 启动时只查询一次设备能力。Impeller 可用也不保证双层折射流畅，
/// 例如 GLES 3.0 的 SwiftShader 会在首帧长时间阻塞渲染。
class GlassRendering extends InheritedWidget {
  const GlassRendering({
    super.key,
    required this.allowRefraction,
    required super.child,
  });

  final bool allowRefraction;

  static Future<bool> checkRefraction() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;
    const channel = MethodChannel('kawuxing/graphics');
    try {
      final version = await channel.invokeMethod<int>('glesVersion');
      return version != null && version >= 0x30001; // GLES 3.1 起允许尝试折射
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  bool updateShouldNotify(GlassRendering oldWidget) =>
      allowRefraction != oldWidget.allowRefraction;
}

/// 玻璃卡片。光学层在内容下方，牌面与文字始终按原尺寸绘制。
///
/// [liquid] 开启曲面高光，[frost] 控制是否采样背景。仅悬浮底栏
/// 同时使用两者（模糊 + 折射）。列表行与小标签两者均关闭。
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = GlassRadius.lg,
    this.blurSigma = 16,
    this.frost = true,
    this.liquid = false,
    this.surfaceTint,
    this.tintStrength = 0.5,
    this.ambient,
    this.shadow = true,
    this.rimLight = true,
    this.margin,
    this.raisedEdge = false,
    this.fill,
  });

  /// 设置与规则分组用同一块通透玻璃。只绘制切面，列表滚动不采样底图。
  const GlassCard.section({
    Key? key,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(vertical: 4),
    EdgeInsetsGeometry? margin,
  }) : this(
         key: key,
         padding: padding,
         margin: margin,
         frost: false,
         raisedEdge: true,
         shadow: false,
         tintStrength: 0.65,
         child: child,
       );

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// 圆角（默认主卡片 24）。
  final double radius;

  /// 磨砂强度 σ：像素采样半径。16≈磨砂亚克力；8≈轻纱；列表项建议 frost=false。
  final double blurSigma;

  /// 是否启用 BackdropFilter 真实磨砂（性能开关，见类注释）。
  final bool frost;

  /// 用着色器绘制曲面。关闭磨砂时只绘制表面光泽。
  final bool liquid;

  /// 玻璃染色：默认白玻璃（暗色下自动为翡翠玻璃）；传品牌色可得到
  /// 「薄荷玻璃 / 冰蓝玻璃」等彩色磨砂。
  final Color? surfaceTint;

  /// 染色强度 0~1：玻璃不透明度。0.5=通透；0.15=彩色薄纱（用于状态卡）。
  final double tintStrength;

  /// 阴影环境染色：让近影呼应页面主色，产生"玻璃在折射环境光"的错觉。
  final Color? ambient;

  /// 是否投影。嵌套在玻璃内的子卡可关闭，避免影子叠脏。
  final bool shadow;

  /// 是否绘制 RimLight 高光描边（顶部折射白边）。
  final bool rimLight;

  final EdgeInsetsGeometry? margin;

  /// 紧凑控件可共享凸面高光，无需每个控件单独模糊。
  final bool raisedEdge;
  final Gradient? fill;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    // 暗色染色修正：彩色 tint 混入翡翠底色，未染色的玻璃保持原色。
    final tint = GlassColors.tintForGlass(
      surfaceTint ?? GlassColors.glassWhite,
    );
    final solid = MediaQuery.highContrastOf(context);
    final strength = solid ? 1.0 : tintStrength;
    final color = solid
        ? Color.lerp(GlassColors.glassWhite, tint, tintStrength * 0.3)!
        : tint;

    final optics = liquid && rimLight && !solid;
    // 透镜背光侧多透出一些底色。高对比度时整个表面不透明。
    final falloff = solid ? 1.0 : (frost || liquid ? 0.58 : 0.8);
    Widget tinted(Widget content) => DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        gradient:
            (solid ? null : fill) ??
            LinearGradient(
              begin: GlassLight.begin,
              end: GlassLight.end,
              colors: [
                color.withValues(alpha: strength),
                color.withValues(alpha: strength * falloff),
              ],
            ),
      ),
      child: content,
    );

    // 底栏先折射再染色以遮盖背后的字。其余曲面将光泽画在染色层之上，
    // 即使滑块衬底较实也能看见边缘的反光。
    Widget body = Padding(padding: padding, child: child);
    if (frost || !optics) body = tinted(body);
    if (optics) {
      final rendering = context
          .dependOnInheritedWidgetOfExactType<GlassRendering>();
      final lens = frost && (rendering?.allowRefraction ?? true);
      body = lg.AdaptiveGlass(
        shape: lg.LiquidRoundedRectangle(borderRadius: radius),
        // 仅对悬浮内容折射。缺少 Impeller 时库自动回退到单层磨砂。
        quality: lens ? lg.GlassQuality.premium : lg.GlassQuality.standard,
        allowElevation: false,
        settings: lg.LiquidGlassSettings(
          bodyMode: lg.GlassBodyMode.clear, // 保留项目的明暗渐变与品牌色
          blur: frost ? blurSigma : 0,
          thickness: frost ? 16 : 10, // 底栏厚透镜，主卡和滑块只保留窄边
          refractiveIndex: 1.24,
          saturation: 1.18, // 补偿模糊带来的色彩损失
          chromaticAberration: 0, // 小字和牌面经过边缘时不出现彩边
          lightAngle: 3 * math.pi / 4, // 屏幕坐标 (cos θ, -sin θ)，左上光
          lightIntensity: GlassColors.isDark ? 0.45 : 0.85,
          rimLight: GlassColors.isDark ? 1.35 : 2.2,
          edgeAbsorption: 0.08,
          shadow: const [], // 外层已有随主题染色的柔影
        ),
        child: body,
      );
      if (!frost) body = tinted(body);
    } else if (frost && !solid) {
      body = ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          // sigmaX/sigmaY 相等 = 各向同性磨砂；只在 ClipRRect 内生效，边缘不糊出
          filter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: body,
        ),
      );
    }

    Widget card = body;
    if (rimLight) {
      card = CustomPaint(
        foregroundPainter: _RimLightPainter(
          radius: radius,
          raised: !solid && (liquid || frost || raisedEdge),
        ),
        child: card,
      );
    }

    if (shadow) {
      card = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: r,
          boxShadow: GlassShadow.soft(ambient, translucent: optics),
        ),
        child: card,
      );
    }

    return margin == null ? card : Padding(padding: margin!, child: card);
  }
}

/// 玻璃切面。将衰减的反光叠在染色层上，标准档和折射档共享同一条亮边。
class _RimLightPainter extends CustomPainter {
  _RimLightPainter({required this.radius, required this.raised});

  final double radius;
  final bool raised;

  /// 上次绘制时的明暗态：主题切换后与之不同则强制重绘。
  bool? _paintedDark;

  @override
  void paint(Canvas canvas, Size size) {
    _paintedDark = GlassColors.isDark;
    final rect = Offset.zero & size;
    final stroke = raised ? 1.1 : 0.8;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(stroke / 2), // 内缩半个笔宽，避免被裁切
      Radius.circular(radius),
    );
    // 沿左上到右下分配亮度，右上和左下处于相同亮度。
    // 按长宽比校正投影，否则长胶囊的整条左边都会成为最亮点。
    final axis = Offset(rect.height, rect.width);
    if (rect.isEmpty) return;
    final end = axis * (2 * rect.width * rect.height / axis.distanceSquared);
    if (raised && rect.shortestSide > 8) {
      // 只柔化玻璃本身的窄边蒙版，不采样背景。内侧约 6 dp 内自然衰减，
      // 避免多条同心描边在金色滑块和墨绿桌面上产生台阶。
      final bright = GlassColors.rim(1);
      final shade = GlassColors.shadowInk;
      canvas.save();
      canvas.clipRRect(rrect);
      canvas.drawRRect(
        rrect.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.8)
          ..shader = ui.Gradient.linear(
            rect.topLeft,
            end,
            [
              bright.withValues(alpha: 0.80),
              bright.withValues(alpha: 0.32),
              shade.withValues(alpha: 0.04),
              shade.withValues(alpha: 0.32),
            ],
            const [0, 0.32, 0.60, 1],
          ),
      );
      canvas.restore();
    }
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..isAntiAlias = true
        ..shader = ui.Gradient.linear(
          rect.topLeft,
          end,
          [
            GlassColors.rim(raised ? 1 : 0.72),
            GlassColors.rim(raised ? 0.68 : 0.32),
            GlassColors.rim(raised ? 0.50 : 0.14),
          ],
          const [0, 0.46, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_RimLightPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.raised != raised ||
      oldDelegate._paintedDark != GlassColors.isDark;
}
