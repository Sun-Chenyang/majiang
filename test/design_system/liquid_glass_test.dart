import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kawuxing/design_system/design_system.dart';
import 'package:kawuxing/features/calculator/widgets.dart';
import 'package:kawuxing/main.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lg;

import '../widget_test.dart' show pumpPortrait, prefillOf;
import 'dark_palette_test.dart' show contrastRatio;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // 预热后再数合成层，避免只测到着色器加载前的静态占位。
  setUpAll(lg.LightweightLiquidGlass.preWarm);

  testWidgets('Android GLES 3.0 关闭折射，3.1 允许折射，通道缺失安全降级', (tester) async {
    const channel = MethodChannel('kawuxing/graphics');
    final messenger = tester.binding.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    for (final version in [0x30000, 0x30001]) {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'glesVersion');
        return version;
      });
      final allowed = await GlassRendering.checkRefraction();
      await pumpPortrait(
        tester,
        GlassRendering(allowRefraction: allowed, child: const KaWuXingApp()),
      );
      final bar = tester
          .widgetList<lg.AdaptiveGlass>(find.byType(lg.AdaptiveGlass))
          .singleWhere((g) => g.settings.blur > 0);
      expect(
        bar.quality,
        version == 0x30000 ? lg.GlassQuality.standard : lg.GlassQuality.premium,
      );
    }
    messenger.setMockMethodCallHandler(channel, (_) async {
      throw MissingPluginException();
    });
    expect(await GlassRendering.checkRefraction(), isFalse);
  });

  test('滑块叠在明暗底栏上时，三种选中文字均有足够对比度', () {
    for (final p in [GlassPalette.light, GlassPalette.dark]) {
      for (final accent in [p.mint, p.iceBlue, p.lavender]) {
        expect(
          contrastRatio(p.thumbInk(accent), p.thumbTint(accent)),
          greaterThanOrEqualTo(4.5),
          reason: '高对比度使用不透明的滑块底色',
        );
        final thumb = p.thumbFill(accent);
        for (final hull in [p.hullHi, p.hullLo]) {
          for (final base in p.ambientBase) {
            final surface = Color.alphaBlend(hull, base);
            final center = Color.lerp(thumb.first, thumb.last, 0.5)!;
            expect(
              contrastRatio(
                p.thumbInk(accent),
                Color.alphaBlend(center, surface),
              ),
              greaterThanOrEqualTo(4.5),
            );
          }
        }
      }
    }
  });

  test('弹窗正文区覆盖桌面和浅色牌面时，主次文字均保持可读', () {
    for (final p in [GlassPalette.light, GlassPalette.dark]) {
      for (final base in [...p.ambientBase, GlassPalette.light.glass]) {
        final backdrop = Color.alphaBlend(
          p.scrim.withValues(alpha: 0.18),
          base,
        );
        for (final tint in [p.sheetHi, p.sheetLo]) {
          final surface = Color.alphaBlend(tint, backdrop);
          for (final ink in [p.textPrimary, p.textSecondary]) {
            expect(contrastRatio(ink, surface), greaterThanOrEqualTo(4.5));
          }
        }
      }
    }
  });

  testWidgets('拖动只拉长滑块，关闭动画后保持原宽，图文和触控位置不变', (tester) async {
    final dispatcher = tester.binding.platformDispatcher;
    addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
    for (final reduced in [false, true]) {
      dispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: reduced,
      );
      await pumpPortrait(tester, const KaWuXingApp());
      final thumb = find.descendant(
        of: find.byType(GlassSegments),
        matching: find.byType(GlassCard),
      );
      double width() =>
          tester.getTopRight(thumb).dx - tester.getTopLeft(thumb).dx;
      final initial = width();
      final start = tester.getCenter(find.text('听牌器'));
      final end = tester.getCenter(find.text('规则'));
      final gesture = await tester.startGesture(start);
      await gesture.moveTo(Offset.lerp(start, end, 0.5)!);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        width(),
        reduced ? closeTo(initial, 0.01) : greaterThan(initial * 1.1),
      );
      expect(tester.getCenter(find.text('规则')).dx, end.dx);
      expect(find.text('规则速查'), findsNothing);
      await gesture.cancel();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(width(), closeTo(initial, 0.01));
      expect(find.text('卡五星听牌器'), findsOneWidget);
    }
  });

  testWidgets('只有底栏采样背景，回顶按钮和抽屉同时出现仍在滤镜预算内', (tester) async {
    expect(lg.LightweightLiquidGlass.isCachedForTesting, isTrue);
    await pumpPortrait(
      tester,
      KaWuXingApp(
        prefill: prefillOf([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 13, 18, 20]),
      ),
    );
    final glass = tester.widgetList<lg.AdaptiveGlass>(
      find.byType(lg.AdaptiveGlass),
    );
    final lens = glass.singleWhere((g) => g.settings.blur > 0);
    expect(lens.quality, lg.GlassQuality.premium);
    expect(lens.settings.frost, 0);
    for (final surface in glass.where((g) => g != lens)) {
      expect(surface.quality, lg.GlassQuality.standard);
    }
    // Widget 测试使用 Skia，底栏回退为单层磨砂。Impeller 多一层折射。
    int filters() => tester.layers.whereType<BackdropFilterLayer>().length;
    expect(filters(), 1);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    scroll.position.jumpTo(120);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byTooltip('返回顶部'), findsOneWidget);
    expect(filters(), 2);
    await tester.longPress(find.byType(PoolTileCell).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(filters(), 3);
    final top = tester.getRect(find.byType(BottomSheet)).topCenter;
    await tester.flingFrom(
      top + const Offset(0, 12),
      const Offset(0, 260),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(filters(), 2);
  });

  testWidgets('规则分组、搜索和详情共用玻璃样式，列表不额外采样背景', (tester) async {
    await pumpPortrait(tester, const KaWuXingApp());
    await tester.tap(find.text('规则'));
    await tester.pumpAndSettle();
    int filters() => tester.layers.whereType<BackdropFilterLayer>().length;
    // Skia 下只需搜索框和底栏各一层，详情打开后再加一层。
    expect(filters(), 2);
    final panels = tester.widgetList<GlassCard>(
      find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(GlassCard),
      ),
    );
    expect(panels.length, greaterThan(1));
    expect(panels.every((p) => p.raisedEdge && !p.frost && !p.liquid), isTrue);
    final search = find.byType(TextField);
    await tester.enterText(search, '无此规则');
    await tester.pump();
    expect(find.textContaining('没有匹配'), findsOneWidget);
    await tester.enterText(search, '卡五星');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('基础玩法'), findsNothing);
    await tester.tap(find.text('卡五星').last);
    await tester.pumpAndSettle();
    expect(find.text('牌例'), findsOneWidget);
    expect(find.text('×2 番'), findsOneWidget);
    expect(filters(), 3);
    final sheet = tester
        .widgetList<GlassCard>(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(GlassCard),
          ),
        )
        .singleWhere((card) => card.frost);
    expect(sheet.rimLight, isTrue);
    expect(sheet.radius, GlassRadius.xl);
    expect((sheet.fill! as LinearGradient).colors, [
      GlassColors.current.sheetHi,
      GlassColors.current.sheetLo,
    ]);
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    await tester.enterText(search, '');
    await tester.pump();
    expect(find.text('起手牌数'), findsOneWidget);
    expect(filters(), 2);
  });

  testWidgets('高对比度下导航、牌池、抽屉及搜索框均停用玻璃滤镜', (tester) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      highContrast: true,
    );
    addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
    await pumpPortrait(tester, const KaWuXingApp());
    expect(find.byType(lg.AdaptiveGlass), findsNothing);
    await tester.longPress(find.byType(PoolTileCell).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(tester.layers.whereType<BackdropFilterLayer>(), isEmpty);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.tap(find.text('规则'));
    await tester.pump();
    expect(find.byType(GlassInputField), findsOneWidget);
    expect(tester.layers.whereType<BackdropFilterLayer>(), isEmpty);
  });
}
