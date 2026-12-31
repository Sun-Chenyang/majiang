import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kawuxing/design_system/design_system.dart';
import 'package:kawuxing/main.dart';

import '../widget_test.dart' show pumpPortrait, prefillOf;
import 'dark_palette_test.dart' show contrastRatio;

void main() {
  testWidgets('系统关闭动画时底栏立即切换到选中项', (tester) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await pumpPortrait(tester, const KaWuXingApp());
    await tester.tap(find.text('规则'));
    await tester.pump();
    expect(find.text('规则速查'), findsOneWidget);
    expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget);
  });

  testWidgets('拖动策略时只预览，松手后再更新推荐，取消则恢复原策略', (tester) async {
    await pumpPortrait(
      tester,
      KaWuXingApp(
        prefill: prefillOf([0, 0, 2, 2, 4, 4, 15, 15, 17, 17, 18, 18, 18, 20]),
      ),
    );
    final start = tester.getCenter(find.text('均衡'));
    final end = tester.getCenter(find.text('大番'));
    final drag = await tester.startGesture(start);
    await drag.moveTo(tester.getCenter(find.text('快胡')));
    await tester.pump();
    await drag.moveTo(end);
    await tester.pump();
    expect(
      tester.widget<Text>(find.text('大番')).style!.fontWeight,
      FontWeight.w700,
    );
    expect(find.textContaining('一摸期望倍数'), findsNothing);
    await drag.up();
    await tester.pump();
    expect(find.textContaining('一摸期望倍数'), findsOneWidget);
    final cancel = await tester.startGesture(end);
    await cancel.moveTo(start);
    await tester.pump();
    await cancel.cancel();
    await tester.pump(const Duration(milliseconds: 320));
    expect(
      tester.widget<Text>(find.text('大番')).style!.fontWeight,
      FontWeight.w700,
    );
    expect(find.textContaining('一摸期望倍数'), findsOneWidget);
  });

  testWidgets('滑动底栏切页保留手牌，图标和文字均可点', (tester) async {
    await pumpPortrait(tester, KaWuXingApp(prefill: prefillOf([1, 2, 3, 5])));
    await tester.dragFrom(
      tester.getCenter(find.text('听牌器')),
      const Offset(224, 0),
    );
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('触感反馈'), findsOneWidget);
    await tester.tap(find.text('听牌器'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.textContaining('已选牌 4 张', findRichText: true), findsOneWidget);
  });

  testWidgets('暗色高对比度滑块为实底，切页时深色文字跟随滑块', (tester) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      highContrast: true,
    );
    addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
    addTearDown(() => GlassColors.current = GlassPalette.light);
    await pumpPortrait(tester, const KaWuXingApp(initialMode: ThemeMode.dark));

    Color ink(String label) =>
        tester.widget<Text>(find.text(label)).style!.color!;
    final tint = GlassColors.thumbTint(GlassColors.mint);
    final surfaces = find.descendant(
      of: find.byType(GlassBottomBar),
      matching: find.byType(DecoratedBox),
    );
    expect(
      tester.widgetList<DecoratedBox>(surfaces).any((box) {
        final decoration = box.decoration;
        return decoration is BoxDecoration && decoration.color == tint;
      }),
      isTrue,
    );
    expect(tint.a, 1);
    expect(contrastRatio(ink('听牌器'), tint), greaterThanOrEqualTo(4.5));

    await tester.tap(find.text('规则'));
    await tester.pump();
    expect(find.text('规则速查'), findsOneWidget);
    expect(ink('规则'), GlassColors.textSecondary);
    await tester.pump(GlassDuration.switchToggle);
    expect(ink('规则'), GlassColors.thumbInk(GlassColors.iceBlue));
    expect(ink('听牌器'), GlassColors.textSecondary);
  });

  testWidgets('系统高对比模式使玻璃卡片变为实底，避免背景干扰', (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(highContrast: true),
        child: GlassCard(child: SizedBox.square(dimension: 100)),
      ),
    );
    expect(find.byType(BackdropFilter), findsNothing);
    final face = tester.widget<DecoratedBox>(find.byType(DecoratedBox).last);
    final fill = (face.decoration as BoxDecoration).gradient!;
    expect(fill.colors.every((c) => c.a == 1), isTrue);
  });
}
