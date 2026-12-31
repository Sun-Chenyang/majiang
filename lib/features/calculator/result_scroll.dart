import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/feedback.dart';
import '../../design_system/design_system.dart';

/// 听牌和出牌共用一个吸顶区。头部按实际内容定高，兼容换行和系统字体缩放。
class ResultSection extends StatelessWidget {
  const ResultSection({super.key, required this.header, required this.body});

  final Widget header;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        PinnedHeaderSliver(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: header,
          ),
        ),
        _BelowHeader(
          child: SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: body,
          ),
        ),
      ],
    );
  }
}

/// 本页自上而下滚动。仅裁去与吸顶栏重叠的列表内容，让玻璃透出原本的
/// 环境底图，并避免点到被遮挡的候选。直接使用布局给出的重叠量，无需测高。
class _BelowHeader extends SingleChildRenderObjectWidget {
  const _BelowHeader({required super.child});

  @override
  RenderProxySliver createRenderObject(BuildContext context) =>
      _RenderBelowHeader();
}

class _RenderBelowHeader extends RenderProxySliver {
  Rect get _clip => Rect.fromLTRB(
    0,
    constraints.overlap,
    constraints.crossAxisExtent,
    geometry!.paintExtent,
  );

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      constraints.overlap > 0 ? _clip : null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (constraints.overlap <= 0) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushClipRect(
      needsCompositing,
      offset,
      _clip,
      super.paint,
      oldLayer: layer as ClipRectLayer?,
    );
  }

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) =>
      mainAxisPosition >= constraints.overlap &&
      super.hitTestChildren(
        result,
        mainAxisPosition: mainAxisPosition,
        crossAxisPosition: crossAxisPosition,
      );
}

/// 仅按钮监听滚动，避免手势每帧触发手牌分析。
class BackToTopButton extends StatelessWidget {
  const BackToTopButton({super.key, required this.controller});

  static const size = 48.0;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final accent = GlassColors.mint;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, child) {
        // 标题移出视口后才出现，轻微拖动和顶部回弹不触发。
        final visible = controller.hasClients && controller.offset > 96;
        return IgnorePointer(
          ignoring: !visible,
          child: AnimatedSwitcher(
            duration: GlassDuration.press,
            child: visible ? child : null,
          ),
        );
      },
      child: GlassCard(
        radius: size / 2,
        padding: EdgeInsets.zero,
        ambient: accent,
        blurSigma: 12, // 图标只有 24，抹去下方牌面细节即可。
        surfaceTint: Color.lerp(GlassColors.glassWhite, accent, 0.24),
        tintStrength: 0.86,
        child: Material(
          type: MaterialType.transparency,
          child: IconButton(
            tooltip: '返回顶部',
            style: IconButton.styleFrom(fixedSize: const Size.square(size)),
            icon: Icon(
              Icons.vertical_align_top_rounded,
              color: GlassColors.textPrimary,
            ),
            enableFeedback: false,
            onPressed: () {
              AppFeedback.tap();
              if (MediaQuery.disableAnimationsOf(context)) {
                controller.jumpTo(0);
                return;
              }
              controller.animateTo(
                0,
                duration: const Duration(milliseconds: 360),
                curve: Curves.easeOutCubic,
              );
            },
          ),
        ),
      ),
    );
  }
}
