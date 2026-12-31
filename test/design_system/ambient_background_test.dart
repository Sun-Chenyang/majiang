import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kawuxing/design_system/design_system.dart';
import 'package:kawuxing/features/calculator/widgets.dart';
import 'package:kawuxing/main.dart';

import '../widget_test.dart' show prefillOf, pumpPortrait;

void main() {
  tearDown(() => GlassColors.current = GlassPalette.light);

  testWidgets('水晶和翡翠底图只铺静态纹理，不叠加动态绘制层或滤镜', (tester) async {
    for (final palette in [GlassPalette.light, GlassPalette.dark]) {
      GlassColors.current = palette;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AmbientGlassBackground(child: const SizedBox()),
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.image, AssetImage(palette.wallpaper));
      expect(image.fit, BoxFit.cover);
      expect(find.byType(CustomPaint), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
    }
  });

  testWidgets('设置不再提供动态底图，切换外观更换纹理并保留录牌和位置', (tester) async {
    await pumpPortrait(
      tester,
      KaWuXingApp(prefill: prefillOf([0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 8, 8])),
    );
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    // 第十四张由用户录入，重建时若仅恢复预填数据，回到听牌器就会丢牌。
    await tester.tap(find.byType(PoolTileCell).at(18));
    await tester.pump();
    final bounds = tester.getRect(find.text('均衡'));
    expect(
      find.image(AssetImage(GlassPalette.light.wallpaper)),
      findsOneWidget,
    );
    await tap('设置');
    expect(find.text('动态氛围底图'), findsNothing);
    await tap('黑暗');
    expect(find.image(AssetImage(GlassPalette.dark.wallpaper)), findsOneWidget);
    expect(find.image(AssetImage(GlassPalette.light.wallpaper)), findsNothing);
    await tap('听牌器');
    expect(tester.getRect(find.text('均衡')), bounds);
    expect(find.text('听 9 种 · 23 张'), findsOneWidget);
    expect(find.textContaining('已选牌 14 张', findRichText: true), findsOneWidget);
  });
}
