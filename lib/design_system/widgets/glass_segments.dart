import 'package:flutter/material.dart';

import '../app_glass_theme.dart';
import 'glass_card.dart';

/// 共用的玻璃滑块。拖动仅在本地移动，松手才提交，避免沿途重复算牌或切页。
class GlassSegments extends StatefulWidget {
  const GlassSegments({
    super.key,
    required this.count,
    required this.index,
    required this.onChanged,
    required this.itemBuilder,
    required this.accent,
    this.height = 44,
    this.navigation = false,
  }) : assert(index >= 0 && index < count);

  final int count;
  final int index;
  final ValueChanged<int> onChanged;
  final Widget Function(int index, bool selected) itemBuilder;
  final Color accent;
  final double height;
  final bool navigation;

  @override
  State<GlassSegments> createState() => _GlassSegmentsState();
}

class _GlassSegmentsState extends State<GlassSegments> {
  double? _drag;
  int? _press;

  void _commit(int index) {
    setState(() {
      _drag = null;
      _press = null;
    });
    if (index != widget.index) widget.onChanged(index);
  }

  Widget _thumb(double radius) {
    final solid = MediaQuery.highContrastOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        // 高对比度保留滑块自己的浅色衬底，深绿字不能落到暗色卡片上。
        color: solid ? GlassColors.thumbTint(widget.accent) : null,
        // 用环境投影，避免品牌色透过薄荷或浅金玻璃形成彩边。
        boxShadow: solid ? null : GlassShadow.chip(),
      ),
      child: solid
          ? const SizedBox.expand()
          : GlassCard(
              frost: false,
              shadow: false,
              liquid: true,
              padding: EdgeInsets.zero,
              radius: radius,
              fill: LinearGradient(
                begin: GlassLight.begin,
                end: GlassLight.end,
                colors: GlassColors.current.thumbFill(widget.accent),
              ),
              child: const SizedBox.expand(),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final nav = widget.navigation;
    final inset = nav ? 5.0 : 3.0;
    final radius = widget.height / 2;
    final tracking = _drag != null;
    final thumb = _thumb(radius - inset);
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final slot = bounds.maxWidth / widget.count;
          void track(double x) {
            final target = (x / slot - 0.5).clamp(0.0, widget.count - 1.0);
            setState(() => _drag = target);
          }

          // 系统中断已获胜的拖动手势时也可能回调 dragEnd。先撤掉预览，
          // 避免来电或切后台被误认成用户已经选定。
          return Listener(
            onPointerCancel: (_) => _commit(widget.index),
            child: GestureDetector(
              excludeFromSemantics: true,
              onHorizontalDragStart: (d) => track(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => track(d.localPosition.dx),
              onHorizontalDragEnd: (_) =>
                  _commit(_drag?.round() ?? widget.index),
              onHorizontalDragCancel: () => _commit(widget.index),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: _drag ?? widget.index.toDouble()),
                duration: tracking || reduced
                    ? Duration.zero
                    : GlassDuration.switchToggle,
                curve: Curves.easeOutCubic,
                builder: (context, value, child) {
                  // 翡翠主题的深绿字要跟随金色滑块，否则会落在暗色轨道上。
                  // 浅色沿用原来的即时选中反馈，取消拖动后立即恢复。
                  final active = GlassColors.isDark
                      ? value.round()
                      : _drag?.round() ?? widget.index;
                  final distance = (value - value.round()).abs();
                  final stretch = reduced ? 0.0 : distance * 0.24;
                  return Stack(
                    children: [
                      if (!nav)
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(radius),
                              // 轻微压暗凹槽，不遮挡外层玻璃透出的底色。
                              color: GlassColors.shadowInk.withValues(
                                alpha: 0.05,
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        top: inset,
                        bottom: inset,
                        left: value * slot + inset,
                        width: slot - inset * 2,
                        child: Transform.scale(
                          scaleX: 1 + stretch,
                          scaleY: 1 - stretch * 0.35,
                          child: child,
                        ),
                      ),
                      _items(active, radius, inset),
                    ],
                  );
                },
                child: AnimatedScale(
                  scale: !reduced && (tracking || _press == widget.index)
                      ? 1.055
                      : 1,
                  duration: reduced ? Duration.zero : GlassDuration.press,
                  child: thumb,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _items(int active, double radius, double inset) => Row(
    children: [
      for (var i = 0; i < widget.count; i++)
        Expanded(
          child: Semantics(
            button: true,
            selected: widget.index == i,
            child: InkWell(
              borderRadius: BorderRadius.circular(radius),
              enableFeedback: false,
              onHighlightChanged: (pressed) {
                if (mounted) {
                  setState(() => _press = pressed ? i : null);
                }
              },
              onTap: () => _commit(i),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: inset + 1),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: widget.itemBuilder(i, active == i),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
