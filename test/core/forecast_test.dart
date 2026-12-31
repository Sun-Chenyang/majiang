import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kawuxing/core/advice.dart';
import 'package:kawuxing/core/engine.dart';
import 'package:kawuxing/core/forecast.dart';
import 'package:kawuxing/core/hand_state.dart';
import 'package:kawuxing/core/result.dart';
import 'package:kawuxing/core/rules_config.dart';
import 'package:kawuxing/core/shanten.dart';
import 'package:kawuxing/core/tile.dart';
import 'package:kawuxing/core/ting.dart';

import 'test_util.dart';

const self = WinContext(selfDraw: true);
const example = [2, 2, 3, 4, 4, 4, 5, 6, 6, 7, 14, 15, 16, 20];

// 穷举所有首摸、次打，旧版布尔引擎独立检查所有次摸；不依赖进张剪枝。
// 分别对张数和收益取最大值，检验没有在摸到第二张后反选弃牌。
(int, int) brute(HandState h, int discard) {
  final c = Uint8List.fromList(h.concealed);
  c[discard]--;
  var paths = 0, fanSum = 0;
  for (final draw in kAllTiles) {
    final weight = h.remainCount(draw);
    if (weight == 0) continue;
    c[draw]++;
    var bestCount = 0, bestFan = 0;
    for (final cut in kAllTiles) {
      if (c[cut] == 0) continue;
      c[cut]--;
      var count = 0, gain = 0;
      for (final t in Engine.waitsOf(c)) {
        final copies = h.remainCount(t) - (t == draw ? 1 : 0);
        if (copies <= 0) continue;
        count += copies;
        c[t]++;
        final groups = evaluateWinStructures(c, h.honorMelds, self, winTile: t);
        gain += copies * groups.first.score.multiplier;
        c[t]--;
      }
      bestCount = max(bestCount, count);
      bestFan = max(bestFan, gain);
      c[cut]++;
    }
    paths += weight * bestCount;
    fanSum += weight * bestFan;
    c[draw]--;
  }
  return (paths, fanSum);
}

void main() {
  test('优先快胡：第一手少一张进张，却能在两摸内多出38条胡牌路径', () {
    final h = HandState(handKinds(example), {});
    final options = analyzeHand(
      h,
      self,
      strategy: DiscardStrategy.speed,
    ).advice!.options;
    final first = options.first;
    expect(first.discard, 20);
    expect(first.totalRemain, 26);
    final f = first.forecast!;
    expect(f.wins, 221);
    expect(f.outcomes, 70 * 69);
    expect(f.probability, closeTo(221 / 4830, 1e-9));
    final d = f.routes.singleWhere((r) => r.draw == 5);
    expect(d.discard, 2);
    expect(d.waits, {1: 4, 4: 1, 7: 3});
    final other = options.firstWhere((o) => o.discard == 6);
    expect(other.totalRemain, 27);
    expect(other.forecast!.wins, 183);
    expect(h.concealed, handKinds(example));
  });

  test('七对和龙七对按不同偏好排序，零张时不选高番', () {
    final c = handKinds([0, 0, 2, 2, 4, 4, 15, 15, 17, 17, 18, 18, 18, 20]);
    DiscardOptionV2 best(
      DiscardStrategy strategy, [
      List<int> seen = const [],
    ]) => rankDiscards(
      HandState(c, {}, externalSeen: handKinds(seen)),
      self,
      strategy: strategy,
    ).options.first;
    expect(best(DiscardStrategy.balanced).discard, 18);
    expect(best(DiscardStrategy.speed).discard, 18);
    final value = best(DiscardStrategy.value);
    expect(value.discard, 20);
    expect(value.forecast!.expectedFan, 16 / 70);
    expect(best(DiscardStrategy.value, [18]).discard, 18);
    expect(best(DiscardStrategy.speed, [20, 20]).discard, 20);
  });

  test('接炮资格独立计算，情境不会把屁胡误报为普通接炮', () {
    final h = HandState(handKinds([...kTongTiles, 11, 12, 14, 18, 18]), {});
    final a = rankDiscards(h, self, strategy: DiscardStrategy.speed);
    expect(a.options.first.discard, 14);
    expect(a.options.first.ronCopies, 0);
    expect(a.options[1].ronCopies, 4);
    final ron = rankDiscards(h, WinContext.defaults);
    expect(ron.options.first.discard, 11);
    expect(ron.options[1].forecast!.wins, 0);
    final rob = rankDiscards(h, const WinContext(robKong: true));
    expect(rob.options.first.ronCopies, 0);
  });

  test('防守按可配形状，边张不跨花色，字牌没有顺子', () {
    final h = HandState(
      handKinds([...kTongTiles, 12, 13, 13, 13, 20]),
      {},
      externalSeen: handKinds([11, 11, 11, 11, 14, 14, 14, 14, 20, 20, 20]),
    );
    expect(opponentShapes(h, 20), 0);
    expect(opponentShapes(h, 8), 3);
    expect(opponentShapes(h, 9), 2); // 3条全见，不能再配成123条
    expect(opponentShapes(h, 12), 2);
    final guard = rankDiscards(h, self, strategy: DiscardStrategy.defense);
    expect(guard.options.first.discard, 20);
    expect(guard.options.first.shapes, 0);
    final alt = HandState(
      handKinds([...kTongTiles, 11, 12, 14, 18, 18]),
      {},
      externalSeen: handKinds([9, 9, 9, 9]),
    );
    expect(rankDiscards(alt, self).options.first.discard, 14);
    expect(
      rankDiscards(
        alt,
        self,
        strategy: DiscardStrategy.defense,
      ).options.first.discard,
      11,
    );
  });

  test('不足两张时收益归零，不除零，不凭空补牌', () {
    final c = handKinds(example);
    final seen = Uint8List.fromList([for (final t in kAllTiles) 4 - c[t]]);
    seen[0]--;
    final h = HandState(c, {}, externalSeen: seen);
    final o = rankDiscards(h, self).options.firstWhere((o) => o.shanten == 1);
    expect(o.forecast!.probability, 0);
    expect(o.forecast!.expectedFan, 0);
  });

  test('两摸自摸与收益对拍：全枚举 14/11/8/5 张，已见牌及副露，含同时听多张', () {
    final rng = Random(130);
    for (final n in [14, 11, 8, 5]) {
      final deck = [
        for (final t in kAllTiles)
          for (var i = 0; i < 4; i++) t,
      ];
      var tested = 0;
      for (var i = 0; i < 3000 && tested < 10; i++) {
        deck.shuffle(rng);
        final c = handKinds(deck.take(n).toList());
        if (calculateShanten(c, (14 - n) ~/ 3) != 1) continue;
        final seen = handKinds(deck.skip(n).take(tested * 2).toList());
        final h = HandState(c, {}, externalSeen: seen);
        final speed = rankDiscards(h, self, strategy: DiscardStrategy.speed);
        final value = rankDiscards(h, self, strategy: DiscardStrategy.value);
        for (final o in speed.options.where((o) => o.shanten == 1)) {
          final (paths, fan) = brute(h, o.discard);
          final maxValue = value.options.singleWhere(
            (v) => v.discard == o.discard,
          );
          expect(o.forecast!.wins, paths, reason: describeHand(c));
          final unseen = 84 - n - tested * 2;
          expect(o.forecast!.outcomes, unseen * (unseen - 1));
          expect(maxValue.forecast!.fanSum, fan, reason: describeHand(c));
        }
        tested++;
      }
      expect(tested, 10);
    }
  });
}
