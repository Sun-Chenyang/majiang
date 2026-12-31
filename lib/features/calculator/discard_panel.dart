import 'package:flutter/material.dart';

import '../../core/advice.dart';
import '../../core/feedback.dart';
import '../../core/forecast.dart';
import '../../core/rules_config.dart';
import '../../core/tile.dart';
import '../../design_system/design_system.dart';
import 'result_scroll.dart';
import 'widgets.dart';

extension StrategyText on DiscardStrategy {
  String get label => switch (this) {
    DiscardStrategy.balanced => '均衡',
    DiscardStrategy.speed => '快胡',
    DiscardStrategy.value => '大番',
    DiscardStrategy.defense => '防守',
  };

  String get description => switch (this) {
    DiscardStrategy.balanced => '兼顾机会和番型，按每条胡牌路径的倍数开平方后加权。',
    DiscardStrategy.speed => '优先选择可胡路径更多的打法，机会相同时再比番型。',
    DiscardStrategy.value => '按可胡张数和对应倍数加权，允许为高番减少进张。',
    DiscardStrategy.defense => '同向听时优先打出对手能配成将、刻、顺的形状较少的牌。仅作参考，无法预测放炮概率。',
  };
}

class DiscardPanel extends StatelessWidget {
  final DiscardAdvice advice;
  final WinContext contextFlags;
  final List<String> notices;
  final DiscardStrategy strategy;
  final ValueChanged<DiscardStrategy> onChanged;

  const DiscardPanel({
    super.key,
    required this.advice,
    required this.contextFlags,
    required this.notices,
    required this.strategy,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ResultSection(
      header: _strategyBar(),
      body: SliverList.builder(
        itemCount: advice.options.length,
        itemBuilder: (context, i) {
          final o = advice.options[i];
          final best =
              i == 0 &&
              o.totalRemain > 0 &&
              (!o.tenpai || o.forecast!.wins > 0);
          final accent = o.tenpai ? GlassColors.mint : GlassColors.iceBlue;
          final label = o.tenpai ? GlassColors.mintDeep : GlassColors.iceDeep;
          final loss = advice.lossHints[o.discard];
          return Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
            child: Semantics(
              button: true,
              child: InkWell(
                key: ValueKey('discard-${o.discard}'),
                onTap: () => _details(context, o),
                borderRadius: BorderRadius.circular(16),
                child: GlassCard(
                  frost: false,
                  shadow: false,
                  radius: 20,
                  raisedEdge: true,
                  surfaceTint: best
                      ? Color.lerp(GlassColors.glassWhite, accent, 0.32)
                      : GlassColors.glassWhite,
                  // 水晶边缘通过时保持摘要文字清晰，暗色留出桌布的纹理。
                  tintStrength: best ? 0.82 : (GlassColors.isDark ? 0.60 : 0.72),
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  child: Row(
                    children: [
                      MiniTile(tile: o.discard, width: 34),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  '打${tileName(o.discard)}',
                                  style: GlassTypography.titleSm,
                                ),
                                // 调色板由静态门面提供，明暗切换时必须重建徽标。
                                if (best)
                                  FanChip(
                                    key: ValueKey(GlassColors.isDark),
                                    label: '推荐',
                                  ),
                                Text(
                                  _status(o),
                                  style: GlassTypography.captionStrong.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: o.totalRemain == 0
                                        ? GlassColors.dangerDeep
                                        : label,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _summary(o),
                              style: GlassTypography.captionStrong,
                            ),
                            if (best ||
                                o.tenpai ||
                                strategy == DiscardStrategy.defense)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  best ? _reason(o) : _comparison(o),
                                  style: GlassTypography.captionStrong.copyWith(
                                    color: best
                                        ? GlassColors.textPrimary
                                        : GlassColors.textSecondary,
                                  ),
                                ),
                              ),
                            if (loss != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: FanChip(label: '损失 ×$loss 番'),
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 19,
                        color: GlassColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _strategyBar() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GlassCard(
        frost: false,
        raisedEdge: true,
        tintStrength: 0.58,
        radius: 26,
        padding: const EdgeInsets.fromLTRB(16, 4, 5, 4),
        child: Row(
          children: [
            Text('打牌建议', style: GlassTypography.titleSm),
            const SizedBox(width: 10),
            Expanded(
              child: GlassSegments(
                count: DiscardStrategy.values.length,
                index: strategy.index,
                accent: GlassColors.mint,
                onChanged: (i) {
                  AppFeedback.tap();
                  onChanged(DiscardStrategy.values[i]);
                },
                itemBuilder: (i, selected) => Text(
                  DiscardStrategy.values[i].label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? GlassColors.thumbInk(GlassColors.mint)
                        : GlassColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      if (notices.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 5, left: 4),
          child: Text(
            notices.join(' · '),
            style: GlassTypography.captionStrong,
          ),
        ),
    ],
  );

  String _status(DiscardOptionV2 o) {
    if (o.totalRemain == 0) return o.tenpai ? '听牌已见完' : '进张已见完';
    final live = o.ukeire.liveKinds;
    return o.tenpai
        ? '听 $live 种 · ${o.totalRemain} 张'
        : '${o.shanten} 向听 · 进张 ${o.totalRemain} 张';
  }

  String _summary(DiscardOptionV2 o) {
    final f = o.forecast;
    if (o.totalRemain == 0) return '相关牌均已见完，建议换听或改搭。';
    if (o.tenpai) {
      final waits = o.ukeire.accepted.where((w) => w.remain > 0);
      return '听 ${waits.map((w) => "${tileName(w.tile)} ×${w.remain}").join("、")}';
    }
    if (f == null) {
      final tiles = o.ukeire.accepted
          .where((a) => a.remain > 0)
          .map((a) => tileName(a.tile))
          .toList();
      return '进张 ${tiles.take(5).join("、")}${tiles.length > 5 ? " 等 ${tiles.length} 种" : ""}';
    }
    if (f.outcomes == 0) return '未见牌不足两张';
    return '两摸内自摸 ${_pct(f)} · 期望倍数 ${_ev(f)}';
  }

  String _comparison(DiscardOptionV2 o) {
    if (o.totalRemain == 0) return '暂无活张';
    if (strategy == DiscardStrategy.defense) {
      return '对手可配 ${o.shapes} 种牌形 · 仅供参考';
    }
    if (o.tenpai) {
      final ron = o.ronCopies == 0 ? '普通局仅自摸' : '可接炮 ${o.ronCopies} 张';
      final mult = o.bestFanMultiplier;
      return mult == 0 ? '当前情境无法胡牌' : '$ron · 最高 ×$mult';
    }
    return _status(o);
  }

  String _reason(DiscardOptionV2 o) {
    if (strategy == DiscardStrategy.defense) return _comparison(o);
    if (o.tenpai) {
      final f = o.forecast!;
      if (strategy == DiscardStrategy.value && contextFlags.selfDraw) {
        return '一摸期望倍数 ${_ev(f)} · 最高 ×${o.bestFanMultiplier}';
      }
      return _comparison(o);
    }
    if (o.forecast == null) return '先降向听数，再保留更多进张。';
    final routes = o.forecast!.routes;
    if (routes.isEmpty) return '暂无两摸内可胡的路线。';
    final r = routes.reduce((a, b) => _live(a) >= _live(b) ? a : b);
    return '如摸${tileName(r.draw)}再打${tileName(r.discard)}，可听 ${_live(r)} 张';
  }

  String _why(DiscardOptionV2 a, DiscardOptionV2 b) {
    final name = '打${tileName(a.discard)}';
    final other = '打${tileName(b.discard)}';
    if (a.totalRemain == 0) return '所有候选的进张均已见完。';
    if (b.totalRemain == 0) return '$other的进张已见完，$name仍有活张。';
    if (a.shanten != b.shanten) {
      return a.tenpai
          ? '$name能直接听牌，$other还差 ${b.shanten} 步。'
          : '$name比$other少 ${b.shanten - a.shanten} 向听。';
    }
    final fa = a.forecast, fb = b.forecast;
    if (fa != null && fb != null && fa.wins > 0 && fb.wins == 0) {
      return a.tenpai ? '$other在当前情境下无法胡牌。' : '$other没有两摸内自摸的路线。';
    }
    if (strategy == DiscardStrategy.defense && a.shapes < b.shapes) {
      return '$name比$other少给对手 ${b.shapes - a.shapes} 种配牌形状。';
    }
    if (fa != null && fb != null && fa.outcomes > 0) {
      if (strategy == DiscardStrategy.value && fa.fanSum > fb.fanSum) {
        return a.tenpai && !contextFlags.selfDraw
            ? '$name的番型加权为 ${fa.fanSum}，$other为 ${fb.fanSum}。'
            : '$name的期望倍数为 ${_ev(fa)}，$other为 ${_ev(fb)}。';
      }
      if (fa.wins > fb.wins) {
        return a.tenpai
            ? '$name比$other多 ${fa.wins - fb.wins} 张可胡。'
            : '$name两摸内自摸 ${_pct(fa)}，高于$other的 ${_pct(fb)}。';
      }
      if (fa.balancedSum > fb.balancedSum || fa.fanSum > fb.fanSum) {
        return fa.wins == fb.wins
            ? '两种打法的可胡机会相同，$name的番型加权更高。'
            : '$name牺牲部分胡牌机会，保留了更高的番型收益。';
      }
    }
    if (a.totalRemain != b.totalRemain) {
      return '$name比$other多 ${a.totalRemain - b.totalRemain} 张进张。';
    }
    if (a.ronCopies > b.ronCopies) return '$name普通接炮机会更多。';
    return '两种打法评分相同，可结合牌局自行选择。';
  }

  int _live(DrawRoute r) => r.waits.values.fold(0, (s, n) => s + n);
  String _pct(DrawForecast f) => '${(f.probability * 100).toStringAsFixed(2)}%';
  String _ev(DrawForecast f) => f.expectedFan.toStringAsFixed(3);

  void _details(BuildContext context, DiscardOptionV2 o) {
    AppFeedback.tap();
    final f = o.forecast;
    final two = o.shanten == 1 && f != null;
    final first = identical(advice.options.first, o);
    final other = first
        ? advice.options.elementAtOrNull(1)
        : advice.options.first;
    showGlassModalBottomSheet<void>(
      context,
      title: '打${tileName(o.discard)} · ${strategy.label}分析',
      builder: (_) => ListView(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        children: [
          Text(_status(o), style: GlassTypography.title),
          const SizedBox(height: 6),
          if (other != null)
            Text(
              first ? _why(o, other) : _why(other, o),
              style: GlassTypography.body.copyWith(
                color: GlassColors.textPrimary,
              ),
            ),
          Text(strategy.description, style: GlassTypography.body),
          if (o.shanten > 1 || (o.shanten == 1 && !two))
            Text('当前按向听数和进张比较，未推算后续番型。', style: GlassTypography.body),
          if (o.tenpai && o.totalRemain > 0)
            Text(
              o.ronCopies == 0
                  ? '普通局只能自摸'
                  : '普通局可接炮 ${o.ronCopies} 张'
                        '${o.ronCopies < o.totalRemain ? "，其余仅自摸" : ""}',
              style: GlassTypography.body,
            ),
          if (strategy == DiscardStrategy.defense)
            Text(_comparison(o), style: GlassTypography.body),
          if (f != null && f.outcomes > 0) ...[
            const SizedBox(height: 10),
            Text(
              two || contextFlags.selfDraw
                  ? '${two ? "两摸内" : "下一摸"}自摸 ${_pct(f)} · 期望倍数 ${_ev(f)}'
                  : '当前情境可胡 ${f.wins} 张 · 番型加权 ${f.fanSum}',
              style: GlassTypography.titleSm,
            ),
            if (two || contextFlags.selfDraw)
              Text(
                '${f.wins} / ${f.outcomes} 条路径可胡。按未见牌等概率、不放回估算，未胡计零，不含对手行动、碰杠结算和找马。${two ? "两摸只计普通自摸。" : ""}',
                style: GlassTypography.captionStrong,
              ),
          ],
          if (other != null) ...[
            const SizedBox(height: 10),
            Text(
              '${first ? "次选" : "首选"}打${tileName(other.discard)} · ${_status(other)}',
              style: GlassTypography.body,
            ),
            Text(
              strategy == DiscardStrategy.defense || other.tenpai
                  ? _comparison(other)
                  : _summary(other),
              style: GlassTypography.captionStrong,
            ),
          ],
          const SizedBox(height: 16),
          Text(
            two && f.routes.isNotEmpty
                ? '摸牌后怎么打'
                : o.tenpai
                ? '听牌明细'
                : '进张明细',
            style: GlassTypography.titleSm,
          ),
          const SizedBox(height: 6),
          if (two && f.routes.isNotEmpty)
            for (final r in f.routes)
              _row(
                r.draw,
                '摸${tileName(r.draw)} → 打${tileName(r.discard)}',
                '听 ${r.waits.keys.map(tileName).join("、")} · 共 ${_live(r)} 张',
              )
          else
            for (final a in o.ukeire.accepted)
              _row(
                a.tile,
                '${tileName(a.tile)} · ${a.remain > 0 ? "剩 ${a.remain} 张" : "已见 4 张"}',
                a.wins == null || a.wins!.isEmpty
                    ? ''
                    : a.wins!.first.score.canWin
                    ? a.wins!.first.score.describe
                    : '屁胡只能自摸',
              ),
        ],
      ),
    );
  }

  Widget _row(int tile, String title, String subtitle) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        MiniTile(tile: tile, width: 26),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GlassTypography.body.copyWith(
                  color: GlassColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle.isNotEmpty)
                Text(subtitle, style: GlassTypography.captionStrong),
            ],
          ),
        ),
      ],
    ),
  );
}
