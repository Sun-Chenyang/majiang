# 卡五星听牌器 · KaWuXing 🀄

[![Flutter](https://img.shields.io/badge/Flutter-3.44-64D2B7?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.12-70B6FF?logo=dart)](https://dart.dev)
[![Platform](https://img.shields.io/badge/platform-Android%208%2B-A58BFF)](https://github.com/Sun-Chenyang/majiang/releases)
[![Tests](https://img.shields.io/badge/tests-flutter__test-brightgreen)](./test/)
[![License: MIT](https://img.shields.io/badge/License-MIT-FFB454.svg)](./LICENSE)

湖北三人麻将「卡五星」的离线听牌器。录入手牌，立即查看**听哪几张、还剩多少张、打哪张更合适**。无需账号，无广告。

[下载 Android 版](https://github.com/Sun-Chenyang/majiang/releases) · [卡五星规则](./library/03-卡五星规则.md) · [技术方案](./library/01-技术方案设计.md)

<p align="center">
  <img src="screenshots/readme/light_advice.png" width="260" alt="白天模式，清透水晶背景，均衡策略推荐打中">
  <img src="screenshots/readme/dark_advice.png" width="260" alt="黑暗模式，翡翠桌布背景，同一手牌推荐打中">
</p>
<p align="center"><sub>同一手牌，左为白天模式，右为黑暗模式。打出红中后可听 1 至 9 筒，共 23 张未见牌。</sub></p>

## 🀄 快速上手

1. 点牌池**加牌**，点手牌**减牌**。已经碰出或杠出的牌不用录入，应用会根据手牌张数推断副露组数。碰杠过中、发、白时，可补充标记以判断三元番型。
2. 待摸牌时查看听牌或向听数，待出牌时**点击候选查看分析**。上图中，打红中能听 9 种共 23 张，打 2 筒只能听红中，剩 3 张。
3. **长按牌池里的牌**，标记他家的弃牌、碰或杠。剩余张数和出牌建议会随之更新。
4. 在**「规则」页搜索**「卡五星」或「七对」，点击条目查看倍数、牌例和说明。下滑弹窗或点击右上角的关闭按钮即可返回。

## ✨ 听牌与出牌建议

出牌建议优先考虑有剩余进张、向听数较低的打法。点击或左右滑动策略栏，可用同一手牌比较四种选择。

| 策略 | 同向听时如何取舍 |
| --- | --- |
| 均衡（默认） | 兼顾胡牌机会和番型，减小少数高倍路径对排序的影响 |
| 快胡 | 优先选择可胡路径更多的打法，机会相同时再比较番型 |
| 大番 | 优先考虑期望倍数，可以为高番减少进张 |
| 防守 | 优先打出与未见牌组成将、刻、顺的方式较少的牌，无法据此预测放炮概率 |

- **听牌判断**会列出所听牌、剩余张数和番型，并区分普通接炮与仅可自摸的牌。尚未听牌时会显示向听数和有效进张。
- 如果打出任一张牌都无法听到还有余张的牌，应用会为一向听的打法做**两摸推演**，展示第一摸后怎么打、第二摸哪些牌能胡。推演按未见牌等概率、不放回计算，只考虑普通自摸，不模拟对手行动和碰杠。
- **番型与碰杠**覆盖 14 种番型、互斥规则和自摸、杠上开花、抢杠、杠上炮等情境。碰杠建议会提示破坏听牌或放弃七对的风险。
- **滚动查看**时，听牌摘要或策略栏会固定在顶部。点击右下角的向上箭头可返回牌池。

## 📸 界面一览

| 已见牌标记 | 出牌分析 | 规则速查 |
| :---: | :---: | :---: |
| <img src="screenshots/readme/light_seen_sheet.png" width="240" alt="长按 1 筒标记他家已见牌"> | <img src="screenshots/readme/dark_analysis.png" width="240" alt="打中后的听牌明细及与次选的对比"> | <img src="screenshots/readme/light_rules.png" width="240" alt="搜索框和基础玩法列表"> |

| 卡五星牌例 · 白天 | 卡五星牌例 · 黑暗 | 外观与触感 |
| :---: | :---: | :---: |
| <img src="screenshots/readme/light_rules_fans.png" width="240" alt="浅色规则详情，高亮 4、5、6 筒顺子"> | <img src="screenshots/readme/dark_rules.png" width="240" alt="深色规则详情，展示相同卡五星牌例"> | <img src="screenshots/readme/dark_settings.png" width="240" alt="设置页的主题选择和触感反馈开关"> |

## 🎨 设计系统

在「设置」中选择白天、黑暗或跟随系统，应用会记住选择。两套主题均使用本地静态底图，白天是清透水晶，黑暗模式则搭配翡翠桌布和浅金色滑块。

- **分组与弹窗**共用左上方光源。规则速查和设置页使用同款玻璃分组卡片。规则详情、出牌分析和已见牌标记均使用单层磨砂、圆角高光和静态弧光，正文与牌面保持清晰。
- **导航与滑块**支持点击和拖动。底部导航、出牌策略和外观选项会在拖动时预览目标，松手后切换。
- **渲染与无障碍**使用 [liquid_glass_widgets](https://github.com/sdegenaar/liquid_glass_widgets) 绘制曲面高光。底栏按设备能力选择折射或单层磨砂，同屏背景滤镜最多 4 层。开启系统高对比度后，卡片、搜索框、底栏和弹窗停用背景滤镜。

完整规范见 [library/02-UI设计规范.md](./library/02-UI设计规范.md)。

## 📥 下载安装

从 [Releases](https://github.com/Sun-Chenyang/majiang/releases) 选择适合设备的 APK。上面的截图来自当前源码，已发布版本的界面可能有所不同。

| 产物 | 适用设备 |
|---|---|
| `kawuxing-*-arm64-v8a-release.apk` | 主流 64 位手机（推荐） |
| `kawuxing-*-armeabi-v7a-release.apk` | 32 位老设备 |
| `kawuxing-*-x86_64-release.apk` | x86_64 Android 模拟器 |

Android 8.0 及以上直接安装。应用不申请任何敏感权限。

## 🔨 从源码构建

使用 Flutter 3.44、Dart 3.12 和 Android SDK，在仓库根目录执行以下命令。

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

按架构构建 APK 并归档至 `build/release/`。签名从 `android/key.properties` 读取，缺失时回退到调试签名。

```bash
dart run tool/package_release.dart
```

在已安装调试版的 Android 设备上，可用以下命令重启应用并复现首页截图中的 14 张手牌。

```bash
adb shell am start -S -n dev.kawuxing.kawuxing/.MainActivity --es prefill "0,0,0,1,2,3,4,5,6,7,8,8,8,18"
```

牌种编码可以重复。`0–8` 表示 1–9 筒，`9–17` 表示 1–9 条，`18/19/20` 表示中、发、白。

## 🧮 算法与可靠性

核心计算使用纯 Dart 实现。引擎枚举胡牌分解，按当前情境选取可胡的最高倍数。

- [胡牌对拍](./test/core/cross_check_test.dart) 通过 11 万组随机手牌交叉验证胡牌判断。
- [两摸推演测试](./test/core/forecast_test.dart) 独立穷举两次摸牌，校验最优路径数和期望倍数。
- [34 组验收用例](./test/golden/) 覆盖番型与边界情境。[性能基准](./test/core/benchmark_test.dart) 检查全量分析耗时。
- [界面回归测试](./test/design_system/liquid_glass_test.dart) 覆盖明暗主题对比度、弹窗关闭手势、滤镜层数和高对比度模式。

## 📖 规则口径（本 App 采用）

- 庄家起手 14 张，闲家 13 张。能碰能杠不能吃，屁胡只能自摸。
- 卡五星计 ×2，手中 4、6 卡张夹 5，筒、条同计。
- 杠后从牌墙末尾补牌。碰碰胡计 ×2，杠上开花不计碰碰胡。

完整规则与番型总表见 [library/03-卡五星规则.md](./library/03-卡五星规则.md)。

## 🤝 参与贡献

改动前请阅读 [AGENTS.md](./AGENTS.md)，了解工程约束、文档和验证流程。

## 📄 许可

[MIT License](./LICENSE) © 2026 KaWuXing Authors · [玻璃组件第三方声明](./assets/licenses/liquid_glass_widgets.txt)
