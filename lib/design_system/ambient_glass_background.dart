import 'package:flutter/material.dart';

import 'app_glass_theme.dart';

/// 主题静态底图。与滚动内容分层，只在换图或尺寸改变时重绘背景。
class AmbientGlassBackground extends StatelessWidget {
  const AmbientGlassBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = GlassColors.current;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: GlassLight.begin,
                end: GlassLight.end,
                colors: palette.ambientBase,
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 翡翠底图向上多铺 24 dp，让金色角花避开状态栏时间。
                Positioned.fill(
                  top: palette.isDark ? -24 : 0,
                  child: Image.asset(
                    palette.wallpaper,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.low,
                    excludeFromSemantics: true,
                  ),
                ),
                if (palette.isDark)
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      // 压暗左上方灯斑，保证白色标题和状态栏的对比度。
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment(0, -0.60),
                        colors: [
                          Color(0xA302291E),
                          Color(0xA3022E22),
                          Color(0x0001271C),
                        ],
                        stops: [0, 0.54, 1],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}
