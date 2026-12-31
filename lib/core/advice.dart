/// 打牌建议（docs/02-技术方案设计.md §4.5）。
///
/// 对暗牌中每个不同牌种模拟打出 → 计算进张 → 排序。
/// 保留全部候选，优先有活张且向听数较低的打法，同向听按策略择优。
library;

import 'forecast.dart';
import 'hand_state.dart';
import 'rules_config.dart';
import 'ting.dart';
import 'tile.dart';

class DiscardOptionV2 {
  final int discard;

  /// 打后向听数。
  final UkeireResult ukeire;

  final DrawForecast? forecast;
  final int ronCopies;
  final int shapes;

  const DiscardOptionV2(
    this.discard,
    this.ukeire, {
    this.forecast,
    this.ronCopies = 0,
    this.shapes = 0,
  });

  int get shanten => ukeire.shanten;

  /// Σ 进张剩余张数。
  int get totalRemain => ukeire.totalRemain;

  /// 番型加权分 = Σ(进张剩余 × 该进张最优可胡倍数)，仅听牌候选非 0。
  int get fanWeighted =>
      tenpai ? (forecast ?? immediateForecast(ukeire, 0)).fanSum : 0;

  /// 本候选最优可胡倍数（非听牌为 0）。
  int get bestFanMultiplier {
    var best = 0;
    for (final a in ukeire.accepted) {
      if (a.remain == 0) continue;
      final wins = a.wins;
      if (wins == null) continue;
      for (final w in wins) {
        if (w.score.canWin && w.score.multiplier > best) {
          best = w.score.multiplier;
        }
      }
    }
    return best;
  }

  bool get tenpai => shanten == 0;
}

/// 建议列表（已排序）。附带 [lossHints]：与最优听牌候选相比的番型损失
/// 倍数（"打这张损失 ×N 番"，PRD FR3.5），无损失/非听牌候选不记录。
class DiscardAdvice {
  final List<DiscardOptionV2> options;
  final Map<int, int> lossHints;

  const DiscardAdvice(this.options, this.lossHints);
}

DiscardAdvice rankDiscards(
  HandState hand,
  WinContext ctx, {
  DiscardStrategy strategy = DiscardStrategy.balanced,
  bool lookAhead = true,
}) {
  final unseen = kAllTiles.fold<int>(0, (s, t) => s + hand.remainCount(t));
  final options = <DiscardOptionV2>[];
  for (var t = 0; t < kTileKindCount; t++) {
    if (hand.concealed[t] == 0) continue;
    final next = hand.afterDiscard(t);
    final uk = computeUkeire(next, ctx);
    options.add(
      DiscardOptionV2(
        t,
        uk,
        forecast: uk.shanten == 0 ? immediateForecast(uk, unseen) : null,
        ronCopies: uk.shanten == 0 ? ordinaryRonCopies(next, uk) : 0,
        shapes: opponentShapes(hand, t),
      ),
    );
  }

  // 已有活听时，一向听不会成为首选，省去无关的两摸推演。
  if (lookAhead && !options.any((o) => o.tenpai && o.totalRemain > 0)) {
    for (var i = 0; i < options.length; i++) {
      final o = options[i];
      if (o.shanten != 1) continue;
      options[i] = DiscardOptionV2(
        o.discard,
        o.ukeire,
        shapes: o.shapes,
        forecast: twoDrawForecast(
          hand.afterDiscard(o.discard),
          o.ukeire,
          strategy,
          unseen,
        ),
      );
    }
  }

  options.sort((a, b) {
    if ((a.totalRemain == 0) != (b.totalRemain == 0)) {
      return a.totalRemain == 0 ? 1 : -1;
    }
    final byShanten = a.shanten.compareTo(b.shanten);
    if (byShanten != 0) return byShanten;
    final fa = a.forecast, fb = b.forecast;
    if (fa != null && fb != null && (fa.wins == 0) != (fb.wins == 0)) {
      return fa.wins == 0 ? 1 : -1;
    }
    if (strategy == DiscardStrategy.defense && a.shapes != b.shapes) {
      return a.shapes.compareTo(b.shapes);
    }
    if (fa != null && fb != null) {
      final byModel = fb.compare(fa, strategy);
      if (byModel != 0) return byModel;
    }
    final byRemain = b.totalRemain.compareTo(a.totalRemain);
    if (byRemain != 0) return byRemain;
    final byRon = b.ronCopies.compareTo(a.ronCopies);
    if (byRon != 0) return byRon;
    return a.discard.compareTo(b.discard);
  });

  // 损失提示：同为听牌的候选中，较最优可胡倍数折损的倍数
  var bestFan = 0;
  for (final o in options) {
    if (o.tenpai) {
      final f = o.bestFanMultiplier;
      if (f > bestFan) bestFan = f;
    }
  }
  final lossHints = <int, int>{};
  if (bestFan > 0) {
    for (final o in options) {
      final f = o.bestFanMultiplier;
      if (o.tenpai && f > 0 && f < bestFan) {
        lossHints[o.discard] = bestFan ~/ f;
      }
    }
  }
  return DiscardAdvice(options, lossHints);
}
