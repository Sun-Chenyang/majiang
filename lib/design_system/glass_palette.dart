/// 玻璃调色板（Glass Palette）：同一套语义令牌的浅色 / 暗色两套值。
///
/// 设计约定（规范 §2/§3，暗色扩展）：
///  - 全局光照方向左上→右下在暗色下**不变**：受光面仍是"更亮的一端"，
///    只是暗色下的"亮"指相对提亮（低透明白），而非纯白；
///  - 品牌色（薄荷/冰蓝/薰衣草）两套共用——它们是"环境光色相"，
///    在深浅底上都成立；**Deep 系列反转**：浅色下 Deep 是加深文字色，
///    暗色下是提亮文字色（保证暗色玻璃上 ≥ 4.5:1，见 color_range_test）；
///  - 白玻璃表面在暗色下按 [surfaceAlphaScale] 收敛为"低透明白"，
///    避免大面积刺眼白块；牌面（象牙白实物）不参与反转。
library;

import 'package:flutter/material.dart';

/// 一套完整色彩令牌。
class GlassPalette {
  final bool isDark;

  // —— 品牌色板（两套共用） ——
  final Color mint;
  final Color iceBlue;
  final Color lavender;
  final Color canvas;

  // —— 深化色：浅色下=加深（浅底文字），暗色下=提亮（深底文字） ——
  final Color mintDeep;
  final Color iceDeep;
  final Color lavenderDeep;

  // —— 功能色 ——
  final Color warning;
  final Color warningDeep;
  final Color danger;
  final Color dangerDeep;
  final Color neutral;
  final Color neutralDeep;

  // —— 文字色：浅色青灰 slate / 暗色浅雾 slate ——
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textOnAccent;

  // —— 玻璃材质 ——
  /// 玻璃本体色（GlassCard surfaceTint 缺省）：浅色纯白 / 暗色翡翠。
  final Color glass;

  /// 投影墨色：浅色冷调蓝灰 / 暗色深松绿。
  final Color shadowInk;

  /// 弹层遮罩基色。
  final Color scrim;

  // —— 环境底图 ——
  /// 底图对角渐变（左上→右下，3 档）。
  final List<Color> ambientBase;

  /// 与主题一同切换的本地底图。读取期间用 ambientBase 兜底。
  final String wallpaper;

  // —— 白玻璃表面缩放：业务里"画白玻璃"的 alpha 乘子 ——
  /// 表面填充：浅色 1.0 / 暗色 0.22（低透明白，避免刺眼）。
  final double surfaceAlphaScale;

  /// 边缘/描边高光：浅色 1.0 / 暗色 0.35。
  final double rimAlphaScale;

  // —— 大面积玻璃面（弹层 / 底栏船体）：内容可读性优先的专用填充 ——
  /// 弹层玻璃（亮端/暗端）：浅色冰蓝水晶，暗色半透翡翠。
  final Color sheetHi;
  final Color sheetLo;

  /// 底栏船体填充（亮端/暗端）：浅色近无色，暗色翡翠半透。
  final Color hullHi;
  final Color hullLo;

  const GlassPalette({
    required this.isDark,
    required this.mint,
    required this.iceBlue,
    required this.lavender,
    required this.canvas,
    required this.mintDeep,
    required this.iceDeep,
    required this.lavenderDeep,
    required this.warning,
    required this.warningDeep,
    required this.danger,
    required this.dangerDeep,
    required this.neutral,
    required this.neutralDeep,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textOnAccent,
    required this.glass,
    required this.shadowInk,
    required this.scrim,
    required this.ambientBase,
    required this.wallpaper,
    required this.surfaceAlphaScale,
    required this.rimAlphaScale,
    required this.sheetHi,
    required this.sheetLo,
    required this.hullHi,
    required this.hullLo,
  });

  /// 白玻璃表面填充：chips / 托盘 / 玻璃按钮等"画白玻璃"处统一走这里，
  /// 暗色下自动收敛为低透明白。
  Color surface(double alpha) =>
      Colors.white.withValues(alpha: alpha * surfaceAlphaScale);

  /// 白玻璃边缘高光 / 描边。
  Color rim(double alpha) =>
      Colors.white.withValues(alpha: alpha * rimAlphaScale);

  /// GlassCard 染色修正：暗色下把彩色 tint 向深翡翠混合，
  /// 得到"彩色暗玻璃"而非高饱和亮色块；浅色原样返回。
  Color tintForGlass(Color tint) =>
      isDark ? Color.lerp(tint, glass, 0.55)! : tint;

  /// 浅色滑块透出品牌色，翡翠桌面统一用浅金色琉璃和深绿字。
  Color thumbTint(Color accent) {
    if (isDark) return const Color(0xFFF8DFA1);
    // 冰蓝和紫色比薄荷色更暗，减少染色以保持高对比模式下的可读性。
    return Color.lerp(glass, accent, accent == mint ? 0.64 : 0.52)!;
  }

  Color thumbInk(Color accent) =>
      isDark ? const Color(0xFF103D2F) : accentOnGlass(accent);

  List<Color> thumbFill(Color accent) {
    final tint = thumbTint(accent);
    // 金色滑块的背光端也留足亮度，保证深色字经过牌面和桌布时均可读。
    return [
      isDark ? const Color(0xFFFFEDBD) : Color.lerp(glass, tint, 0.57)!,
      tint.withValues(alpha: isDark ? 0.78 : 0.80),
    ];
  }

  /// 品牌色做玻璃面上的文字/图标用色（"玻璃上可读变体"）：
  ///  - 暗色：换提亮 Deep 变体（基础品牌色亮度不足——lavender 仅
  ///    ~4.4:1，叠上浅色光斑穿透后更低；Deep 系列按 dark_palette_test
  ///    ≥ 4.5:1）；
  ///  - 浅色：换加深 Deep 变体（基础品牌色是"环境光色相"，亮度过高，
  ///    在白玻璃上对比仅 ~1.5:1——底栏选中文字实测）。
  /// 非品牌三色原样返回。滑块选中态走 thumbInk。
  Color accentOnGlass(Color brand) {
    if (brand == mint) return mintDeep;
    if (brand == iceBlue) return iceDeep;
    if (brand == lavender) return lavenderDeep;
    return brand;
  }

  static const GlassPalette light = GlassPalette(
    isDark: false,
    mint: Color(0xFF64D2B7),
    iceBlue: Color(0xFF70B6FF),
    lavender: Color(0xFFA58BFF),
    canvas: Color(0xFFF8FAFC),
    mintDeep: Color(0xFF006257),
    iceDeep: Color(0xFF1553A7),
    lavenderDeep: Color(0xFF5740AE),
    warning: Color(0xFFFFB454),
    warningDeep: Color(0xFF824005),
    danger: Color(0xFFFF8FA3),
    dangerDeep: Color(0xFFB72B4A),
    neutral: Color(0xFF9DB0BC),
    neutralDeep: Color(0xFF435B6C),
    textPrimary: Color(0xFF102638),
    textSecondary: Color(0xFF304C5F),
    textTertiary: Color(0xFF455F70),
    textOnAccent: Color(0xFFFFFFFF),
    glass: Color(0xFFFFFFFF),
    shadowInk: Color(0xFF244C68),
    scrim: Color(0xFF1B2A33),
    ambientBase: [Color(0xFFFDFFFF), Color(0xFFEAF8FC), Color(0xFFD4EAF0)],
    wallpaper: 'assets/backgrounds/crystal.webp',
    surfaceAlphaScale: 1.0,
    rimAlphaScale: 1.0,
    sheetHi: Color(0xB8F6FEFF),
    sheetLo: Color(0x91E6F5FF),
    hullHi: Color(0x97FFFFFF), // 亮端仍有底色，给滚动经过的牌面留出折射空间
    hullLo: Color(0x69EAF7FF),
  );

  /// 翡翠桌布上的透绿玻璃，象牙白牌面和浅金色滑块不参与反转。
  static const GlassPalette dark = GlassPalette(
    isDark: true,
    mint: Color(0xFF64D2B7),
    iceBlue: Color(0xFF70B6FF),
    lavender: Color(0xFFA58BFF),
    canvas: Color(0xFF002720),
    mintDeep: Color(0xFFA6FFDA),
    iceDeep: Color(0xFFA6DDFF),
    lavenderDeep: Color(0xFFD7CBFF),
    warning: Color(0xFFFFB454),
    warningDeep: Color(0xFFFFE7AE),
    danger: Color(0xFFFF8FA3),
    dangerDeep: Color(0xFFFFB8A9),
    neutral: Color(0xFF9DB0BC),
    neutralDeep: Color(0xFFBBD9CC),
    textPrimary: Color(0xFFF8FFFD),
    textSecondary: Color(0xFFE0EEE6),
    textTertiary: Color(0xFFB5D6CA),
    textOnAccent: Color(0xFFFFFFFF),
    glass: Color(0xFF052F29),
    shadowInk: Color(0xFF001412),
    scrim: Color(0xFF000E0B),
    ambientBase: [Color(0xFF0B4939), Color(0xFF02392E), Color(0xFF002720)],
    wallpaper: 'assets/backgrounds/jade.webp',
    surfaceAlphaScale: 0.22,
    rimAlphaScale: 0.35,
    sheetHi: Color(0xC709493A), // 亮端保留足够底色，压住下方的白牌
    sheetLo: Color(0xA303302B),
    hullHi: Color(0xBF0B4036),
    hullLo: Color(0xAC022521),
  );
}
