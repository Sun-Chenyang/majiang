import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kawuxing/design_system/design_system.dart';
import 'package:kawuxing/features/calculator/calculator_page.dart';
import 'package:kawuxing/features/calculator/widgets.dart';
import 'package:kawuxing/main.dart';

import 'widget_test.dart' show prefillOf;

const _discards = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 13, 18, 20];
const _nineWaits = [0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 8, 8];

Future<ScrollPosition> _open(WidgetTester tester, List<int> hand) async {
  await tester.binding.setSurfaceSize(const Size(360, 640));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(KaWuXingApp(prefill: prefillOf(hand)));
  final scrollable = find.descendant(
    of: find.byType(CalculatorPage),
    matching: find.byType(Scrollable),
  );
  return tester.state<ScrollableState>(scrollable).position;
}

void main() {
  testWidgets('整页上滑，策略吸顶，切换后首选可见，回顶保留手牌和策略', (tester) async {
    final position = await _open(tester, _discards);
    final button = find.byTooltip('返回顶部');
    final title = find.text('打牌建议');
    final pool = find.byType(PoolTileCell).first;
    final initial = tester.getTopLeft(pool);
    expect(button, findsNothing);

    // 从牌池发起拖动，不需要先找到下方结果区，也不会误选牌。
    await tester.dragFrom(tester.getCenter(pool), const Offset(0, -145));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.getTopLeft(pool).dy, lessThan(initial.dy));
    expect(button, findsOneWidget);
    position.jumpTo(570);
    await tester.pump();
    final pinned = tester.getTopLeft(title);
    expect(pinned.dy, inInclusiveRange(0, 60));
    position.jumpTo(810);
    await tester.pump();
    expect(tester.getTopLeft(title), pinned);
    expect(find.text('卡五星听牌器').hitTestable(), findsNothing);
    expect(
      tester.getBottomRight(button).dy,
      lessThan(tester.getTopLeft(find.byType(GlassBottomBar)).dy),
    );

    await tester.tap(find.text('大番'));
    await tester.pump();
    expect(tester.getTopLeft(title), pinned);
    expect(tester.getTopLeft(find.text('推荐')).dy, inInclusiveRange(60, 150));
    expect(find.text('推荐').hitTestable(), findsOneWidget);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    await tester.pump(const Duration(milliseconds: 150));
    expect(position.pixels, 0);
    expect(tester.getTopLeft(pool), initial);
    expect(button, findsNothing);
    expect(find.textContaining('已选牌 14 张', findRichText: true), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('大番')).style!.fontWeight,
      FontWeight.w700,
    );
  });

  testWidgets('九门听摘要固定，末张完整露出，回顶后能继续编辑', (tester) async {
    final position = await _open(tester, _nineWaits);
    final summary = find.text('听 9 种 · 共 23 张');
    final header = find.text('听牌');
    position.jumpTo(560);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    final pinned = tester.getTopLeft(header);
    expect(pinned.dy, inInclusiveRange(0, 60));
    expect(summary, findsOneWidget);
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    expect(tester.getTopLeft(header), pinned);
    expect(
      tester.getBottomRight(find.text('9筒')).dy,
      lessThan(tester.getTopLeft(find.byTooltip('返回顶部')).dy),
    );
    await tester.tap(find.byTooltip('返回顶部'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    await tester.tap(find.byType(PoolTileCell).at(18));
    await tester.pump();
    expect(find.text('已上牌 · 待出牌'), findsOneWidget);
    expect(find.text('打牌建议'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('吸顶区不会点到后面的出牌建议，露出的部分仍可点', (tester) async {
    final position = await _open(tester, _discards);
    final first = find.byKey(const ValueKey('discard-18'));
    final initial = tester.getRect(first);
    // 让第一条建议横穿标题栏，顶部 4 像素落在标题留白中。
    position.jumpTo(initial.top);
    await tester.pump();
    expect(tester.getTopLeft(first).dy, closeTo(0, 0.1));
    await tester.tapAt(const Offset(50, 4));
    await tester.pump();
    expect(find.byType(BottomSheet), findsNothing);
    await tester.tapAt(tester.getBottomLeft(first) + const Offset(34, -6));
    await tester.pump(const Duration(milliseconds: 420));
    expect(find.text('打中 · 均衡分析'), findsOneWidget);
  });
}
