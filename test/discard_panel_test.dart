import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kawuxing/design_system/design_system.dart';
import 'package:kawuxing/features/calculator/widgets.dart';
import 'package:kawuxing/main.dart';

import 'widget_test.dart' show pumpPortrait, prefillOf;

const pairs = [0, 0, 2, 2, 4, 4, 15, 15, 17, 17, 18, 18, 18, 20];

Finder bestCard(int t) => find.descendant(
  of: find.byKey(ValueKey('discard-$t')),
  matching: find.text('推荐'),
);

void main() {
  testWidgets('系统切换到暗色后，推荐徽标使用暗色文字令牌', (tester) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    await pumpPortrait(tester, KaWuXingApp(prefill: prefillOf(pairs)));
    final badge = find.text('推荐');
    expect(
      tester.widget<Text>(badge).style?.color,
      GlassPalette.light.mintDeep,
    );
    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();
    expect(tester.widget<Text>(badge).style?.color, GlassPalette.dark.mintDeep);
  });

  testWidgets('切换四种策略后原手牌保留，详情对比首选和次选', (tester) async {
    await pumpPortrait(tester, KaWuXingApp(prefill: prefillOf(pairs)));
    expect(bestCard(18), findsOneWidget);
    await tester.tap(find.text('大番'));
    await tester.pump();
    expect(bestCard(20), findsOneWidget);
    expect(find.textContaining('最高 ×16'), findsOneWidget);
    await tester.tap(find.text('防守'));
    await tester.pump();
    expect(bestCard(18), findsOneWidget);
    expect(find.textContaining('对手可配'), findsWidgets);
    await tester.tap(find.text('均衡'));
    await tester.pump();
    await tester.tap(find.text('快胡'));
    await tester.pump();
    expect(find.textContaining('已选牌 14 张', findRichText: true), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('discard-18')));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('打中 · 快胡分析'), findsOneWidget);
    expect(find.textContaining('次选打白'), findsOneWidget);
  });

  testWidgets('已见联动覆盖打牌推荐，死听失去推荐标记', (tester) async {
    await pumpPortrait(tester, KaWuXingApp(prefill: prefillOf(pairs)));
    expect(bestCard(18), findsOneWidget);
    await tester.longPress(find.byType(PoolTileCell).at(20));
    await tester.pump(const Duration(milliseconds: 450));
    await tester.tap(find.textContaining('他家碰了'));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('见3'), findsOneWidget);
    expect(bestCard(20), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.scrollUntilVisible(
      find.text('听牌已见完'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('听牌已见完'), findsOneWidget);
  });

  testWidgets('窄屏暗色下的一向听建议和摸打路线', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      KaWuXingApp(
        initialMode: ThemeMode.dark,
        prefill: prefillOf([2, 2, 3, 4, 4, 4, 5, 6, 6, 7, 14, 15, 16, 20]),
      ),
    );
    await tester.tap(find.text('快胡'));
    await tester.pump();
    expect(bestCard(20), findsOneWidget);
    expect(find.textContaining('两摸内自摸 4.58%'), findsOneWidget);
    await tester.tap(find.text('打白'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.textContaining('221 / 4830'), findsOneWidget);
    expect(find.text('摸牌后怎么打'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('摸6筒 → 打3筒'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('摸6筒 → 打3筒'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
