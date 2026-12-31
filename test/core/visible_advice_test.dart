import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kawuxing/core/advice.dart';
import 'package:kawuxing/core/hand_state.dart';
import 'package:kawuxing/core/result.dart';
import 'package:kawuxing/core/rules_config.dart';
import 'package:kawuxing/core/tile.dart';

import 'test_util.dart';

const self = WinContext(selfDraw: true);

void main() {
  test('模拟碰与明杠均只多见一张，字牌和数牌的扣减一致', () {
    for (final t in [3, 18]) {
      for (final gang in [false, true]) {
        final c = handKinds([t, t, t, 0, 1, 2, 9, 10, 11, 15, 16, 17, 20]);
        final h = HandState(c, {}, externalSeen: handKinds([20, 20]));
        final after = h.afterCall(t, gang: gang);
        expect(after.honorMelds.contains(t), isHonor(t));
        expect(after.meldCount, 1);
        expect(after.remainCount(t), 0);
        expect(after.remainCount(20), 1);
        if (!gang) {
          final cut = after.afterDiscard(t);
          expect(cut.remainCount(t), 0);
          expect(cut.remainCount(20), 1);
        }
        expect(h.remainCount(t), 1);
        expect(h.honorMelds, isEmpty);
      }
    }
  });

  test('唯一的听牌已经见完时，首选有进张的一向听', () {
    final h = HandState(
      handKinds([...kTongTiles, 9, 10, 13, 13, 20]),
      {},
      externalSeen: handKinds([11, 11, 11, 11]),
    );
    final a = rankDiscards(h, self);
    expect(a.options.first.shanten, 1);
    expect(a.options.first.forecast!.wins, greaterThan(0));
    expect(a.options.singleWhere((o) => o.discard == 20).totalRemain, 0);
  });

  test('打中听白已绝，打白听中还剩一张，死张不计番型损失', () {
    final h = HandState(
      handKinds([0, 0, 2, 2, 4, 4, 15, 15, 17, 17, 18, 18, 18, 20]),
      {},
      externalSeen: handKinds([20, 20, 20]),
    );
    final a = analyzeHand(h, self).advice!;
    expect(a.options.first.discard, 20);
    expect(a.options.first.totalRemain, 1);
    final dead = a.options.singleWhere((o) => o.discard == 18);
    expect(dead.totalRemain, 0);
    expect(dead.bestFanMultiplier, 0);
    expect(a.lossHints, isEmpty);
  });

  test('2条全见时，打3条卡五星优于打6条听同样的5条', () {
    final h = HandState(
      handKinds([...kTongTiles, 11, 12, 14, 18, 18]),
      {},
      externalSeen: handKinds([10, 10, 10, 10]),
    );
    final a = rankDiscards(h, self);
    expect(a.options.first.discard, 11);
    expect(a.options[1].totalRemain, 4);
    expect(a.options[1].ukeire.accepted.first.remain, 0);
  });

  test('随机逐项核对每种出牌，手上移至桌上的牌仍然已见，输入不变', () {
    final random = Random(130);
    final deck = [
      for (final t in kAllTiles)
        for (var i = 0; i < 4; i++) t,
    ];
    for (var i = 0; i < 200; i++) {
      deck.shuffle(random);
      final c = handKinds(deck.take(14).toList());
      final seen = handKinds(deck.skip(14).take(i % 24).toList());
      final h = HandState(
        Uint8List.fromList(c),
        {},
        externalSeen: Uint8List.fromList(seen),
      );
      for (final o in rankDiscards(h, self).options) {
        for (final a in o.ukeire.accepted) {
          expect(a.remain, 4 - c[a.tile] - seen[a.tile]);
        }
      }
      expect(h.concealed, c);
      expect(h.externalSeen, seen);
    }
  });

  test('碰杠预测排除已见完的牌，手中四张不能再碰', () {
    final h = HandState(
      handKinds([18, 18, 18, 3, 3, 3, 3, 0, 1, 2, 6, 7, 8]),
      {},
      externalSeen: handKinds([18]),
    );
    expect(analyzeHand(h, self).meldAdvice!.options, isEmpty);
  });

  test('碰杠要继承已见牌，不能凭空多出白板', () {
    final h = HandState(
      handKinds([18, 18, 18, 0, 1, 2, 3, 4, 5, 15, 16, 17, 20]),
      {},
      externalSeen: handKinds([20, 20]),
    );
    final calls = analyzeHand(h, self).meldAdvice!.options;
    expect(calls, hasLength(2));
    for (final call in calls) {
      expect(call.totalRemain, 1);
    }
  });
}
