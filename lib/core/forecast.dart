/// 离线摸牌模型。只在向听数可在两摸内归零并胡牌时计算。
library;

import 'dart:math';
import 'dart:typed_data';

import 'fan.dart';
import 'hand_state.dart';
import 'rules_config.dart';
import 'tile.dart';
import 'ting.dart';
import 'win.dart';

enum DiscardStrategy { balanced, speed, value, defense }

/// 一向听时，看到首摸之后再决定打哪张。waits 是次摸可胡的牌及未见数。
class DrawRoute {
  final int draw;
  final int copies;
  final int discard;
  final Map<int, int> waits;

  const DrawRoute(this.draw, this.copies, this.discard, this.waits);
}

/// 同一个分母下，分别累计能胡的路径数、番倍数之和与均衡效用。
/// 只按每张胡牌的最优分解计一次。未胡的路径贡献零。
class DrawForecast {
  final int outcomes;
  final int wins;
  final int fanSum;
  final double balancedSum;
  final List<DrawRoute> routes;

  const DrawForecast(
    this.outcomes,
    this.wins,
    this.fanSum,
    this.balancedSum, {
    this.routes = const [],
  });

  double get probability => outcomes == 0 ? 0 : wins / outcomes;
  double get expectedFan => outcomes == 0 ? 0 : fanSum / outcomes;

  // 同一深度的分母一致，直接比较分子。均衡对高倍数取平方根，
  // 保留大番价值，同时降低极少数高倍路径的影响。
  num utility(DiscardStrategy strategy) => switch (strategy) {
    DiscardStrategy.speed => wins,
    DiscardStrategy.value => fanSum,
    _ => balancedSum,
  };

  int compare(DrawForecast other, DiscardStrategy strategy) {
    final score = utility(strategy).compareTo(other.utility(strategy));
    if (score != 0) return score;
    final byWins = wins.compareTo(other.wins);
    return byWins != 0 ? byWins : fanSum.compareTo(other.fanSum);
  }
}

/// 一摸选项按用户所选胡牌情境过滤。点炮时这里只提供未见张数和番型权重，
/// 不将未见比例解读为对手出牌概率。
DrawForecast immediateForecast(UkeireResult ukeire, int unseen) {
  var wins = 0, sum = 0;
  var balanced = 0.0;
  for (final a in ukeire.accepted) {
    if (a.remain == 0 || a.wins!.isEmpty) continue;
    final best = a.wins!.first.score;
    if (!best.canWin) continue;
    wins += a.remain;
    sum += a.remain * best.multiplier;
    balanced += a.remain * sqrt(best.multiplier);
  }
  return DrawForecast(unseen, wins, sum, balanced);
}

/// 普通接炮资格。不能把暗四归一、杠上开花等自摸番带进来。
int ordinaryRonCopies(HandState h, UkeireResult ukeire) {
  final c = Uint8List.fromList(h.concealed);
  var n = 0;
  for (final a in ukeire.accepted) {
    if (a.remain == 0) continue;
    c[a.tile]++;
    if (a.wins!.any(
      (w) => evaluateFan(
        c14: c,
        honorMelds: h.honorMelds,
        winTile: a.tile,
        structure: w.structure,
        ctx: WinContext.defaults,
      ).canWin,
    )) {
      n += a.remain;
    }
    c[a.tile]--;
  }
  return n;
}

/// 一向听的两摸搜索。未知牌无放回等概率抽取，不模拟对手或碰杠。
/// 只有首摸使向听数下降才可能在次摸胡牌，其余路径保留在分母。
/// 两次弃牌都已可见，因此只在首摸后把未见池扣一张。
DrawForecast twoDrawForecast(
  HandState h,
  UkeireResult ukeire,
  DiscardStrategy strategy,
  int unseen,
) {
  assert(ukeire.shanten == 1);
  if (unseen < 2) return const DrawForecast(0, 0, 0, 0);
  final left = [for (final t in kAllTiles) h.remainCount(t)];
  final c = Uint8List.fromList(h.concealed);
  final routes = <DrawRoute>[];
  var wins = 0, sum = 0;
  var balanced = 0.0;
  for (final a in ukeire.accepted) {
    if (a.remain == 0) continue;
    c[a.tile]++;
    left[a.tile]--;
    var best = DrawForecast(unseen - 1, 0, 0, 0);
    DrawRoute? route;
    for (final d in kAllTiles) {
      // 打回首摸会回到原来的一向听，次摸不可能胡。
      if (c[d] == 0 || d == a.tile) continue;
      c[d]--;
      var count = 0, fanSum = 0;
      var weight = 0.0;
      final waits = <int, int>{};
      for (final t in kAllTiles) {
        if (left[t] == 0) continue;
        c[t]++;
        var fan = 0;
        for (final s in decompose(c)) {
          final score = evaluateFan(
            c14: c,
            honorMelds: h.honorMelds,
            winTile: t,
            structure: s,
            ctx: const WinContext(selfDraw: true),
          );
          if (score.canWin && score.multiplier > fan) fan = score.multiplier;
        }
        c[t]--;
        if (fan == 0) continue;
        waits[t] = left[t];
        count += left[t];
        fanSum += left[t] * fan;
        weight += left[t] * sqrt(fan);
      }
      c[d]++;
      if (count == 0) continue;
      final next = DrawForecast(unseen - 1, count, fanSum, weight);
      // 先对次打取最优，再以首摸张数加权，不能偷看第二张。
      if (next.compare(best, strategy) > 0) {
        best = next;
        route = DrawRoute(a.tile, a.remain, d, waits);
      }
    }
    left[a.tile]++;
    c[a.tile]--;
    if (route == null) continue;
    routes.add(route);
    wins += a.remain * best.wins;
    sum += a.remain * best.fanSum;
    balanced += a.remain * best.balancedSum;
  }
  return DrawForecast(
    unseen * (unseen - 1),
    wins,
    sum,
    balanced,
    routes: routes,
  );
}

/// 统计这张弃牌在未见牌中还能配出的将、刻、顺的形状数。
/// 仅是保守打法的比较依据，不能推出某家听牌或放炮概率。
int opponentShapes(HandState h, int tile) {
  final same = h.remainCount(tile);
  var n = same >= 2 ? 2 : same;
  if (isHonor(tile)) return n;
  final base = tile ~/ 9 * 9;
  for (var start = max(tile - 2, base); start <= min(tile, base + 6); start++) {
    var possible = true;
    for (var t = start; t <= start + 2; t++) {
      if (t != tile && h.remainCount(t) == 0) possible = false;
    }
    if (possible) n++;
  }
  return n;
}
