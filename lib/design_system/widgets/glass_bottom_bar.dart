import 'package:flutter/material.dart';

import '../app_glass_theme.dart';
import 'glass_card.dart';
import 'glass_segments.dart';

class GlassBottomBarItem {
  const GlassBottomBarItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.activeColor,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final Color? activeColor;
}

/// 悬浮导航共用一个背景透镜。三个标题常驻，滑动时由凸面滑块跟随手指。
class GlassBottomBar extends StatelessWidget {
  const GlassBottomBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<GlassBottomBarItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  static const double barHeight = 64;
  static const double bottomGap = 12;

  /// 内容滑到最底部时，在底栏上方再留 16。
  static double clearance(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom + bottomGap + barHeight + 16;

  @override
  Widget build(BuildContext context) {
    final palette = GlassColors.current;
    final accent = items[currentIndex].activeColor ?? palette.mint;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 338),
        child: GlassCard(
          padding: EdgeInsets.zero,
          radius: barHeight / 2,
          liquid: true,
          blurSigma: 7, // 抹去下方笔画，保留足够的色块供圆弧边缘折射。
          ambient: accent,
          fill: LinearGradient(
            begin: GlassLight.begin,
            end: GlassLight.end,
            colors: [palette.hullHi, palette.hullLo],
          ),
          child: GlassSegments(
            navigation: true,
            height: barHeight,
            count: items.length,
            index: currentIndex,
            onChanged: onTap,
            accent: accent,
            itemBuilder: (index, selected) {
              final item = items[index];
              // 预览时滑块仍沿用当前页的底色，图文始终与这块玻璃配色。
              final ink = selected
                  ? GlassColors.thumbInk(accent)
                  : palette.textSecondary;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    selected ? item.activeIcon : item.icon,
                    size: 23,
                    color: ink,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.15,
                      color: ink,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
