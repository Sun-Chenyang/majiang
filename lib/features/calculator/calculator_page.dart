import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/fan.dart';
import '../../core/feedback.dart';
import '../../core/forecast.dart';
import '../../core/hand_state.dart';
import '../../core/meld_advice.dart';
import '../../core/result.dart';
import '../../core/rules_config.dart';
import '../../core/ting.dart';
import '../../core/tile.dart';
import '../../core/win.dart';
import '../../design_system/design_system.dart';
import 'discard_panel.dart';
import 'result_scroll.dart';
import 'widgets.dart';

/// 主页：标题栏 → 牌池玻璃卡（顶）→ 手牌玻璃卡（中）→ 结果区（下）。
///
/// 结果区是 (手牌, 情境) 的纯函数渲染：每次输入全量重算（v0.2 起由
/// analyzeHand 提供向听数 / 进张 / 全分解番型 / 建议）。手牌是"待出牌"
/// 还是"待上牌"由张数自动判定（3n+2 / 3n+1），无需手动切换。
class CalculatorPage extends StatefulWidget {
  /// 初始暗牌计数（调试/视觉测试用，正常启动为 null）。
  final Uint8List? initialCounts;

  const CalculatorPage({super.key, this.initialCounts});

  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  final _scroll = ScrollController();
  final _inputsKey = GlobalKey();
  late final Uint8List _counts = _initCounts();
  final List<Uint8List> _undoStack = [];
  WinContext _ctx = const WinContext(selfDraw: true); // 默认自摸：展示完整番型潜力
  DiscardStrategy _strategy = DiscardStrategy.balanced;
  final Set<int> _honorMelds = {};

  /// 他家已见张数（长按牌池标记，M8.4）。独立于撤销栈——标记描述的是
  /// 场上信息，不随手牌编辑回退；重置（新一局）时清空。
  final Uint8List _seen = Uint8List(kTileKindCount);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _changeStrategy(DiscardStrategy strategy) {
    // 深入列表后换策略，直接看新首选。仍在录牌时则保持当前位置。
    final start = _inputsKey.currentContext!.size!.height;
    if (_scroll.offset > start) _scroll.jumpTo(start);
    setState(() => _strategy = strategy);
  }

  Uint8List _initCounts() {
    final c = Uint8List(kTileKindCount);
    final init = widget.initialCounts;
    if (init != null) {
      for (var t = 0; t < kTileKindCount && t < init.length; t++) {
        c[t] = init[t] > 4 ? 4 : init[t];
      }
    }
    return c;
  }

  int get _total {
    var s = 0;
    for (final v in _counts) {
      s += v;
    }
    return s;
  }

  HandState get _handState => HandState(_counts, _honorMelds, externalSeen: _seen);

  void _add(int t) {
    if (!_canAdd(t)) return;
    AppFeedback.tap();
    setState(() {
      _pushUndo();
      _counts[t]++;
    });
  }

  bool _canAdd(int t) => _total < 14 - 3 * _honorMelds.length &&
      _handState.remainCount(t) > 0;

  void _remove(int t) {
    if (_counts[t] == 0) return;
    setState(() {
      _pushUndo();
      _counts[t]--;
    });
  }

  void _pushUndo() {
    _undoStack.add(Uint8List.fromList(_counts));
    if (_undoStack.length > 30) _undoStack.removeAt(0);
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    // 已见牌和副露独立于手牌撤销，避免恢复出第 5 张或过多副露。
    final previous = HandState(_undoStack.last, _honorMelds, externalSeen: _seen);
    if (previous.count + 3 * _honorMelds.length > 14 ||
        kAllTiles.any((t) => previous.seenCount(t) > 4)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('上一步与当前标记冲突，请先调整已见牌或碰杠标记'),
      ));
      return;
    }
    setState(() {
      _counts.setAll(0, _undoStack.removeLast());
    });
  }

  void _reset() {
    setState(() {
      _pushUndo();
      _counts.fillRange(0, kTileKindCount, 0);
      _seen.fillRange(0, kTileKindCount, 0); // 新一局：已见标记一并清空
      _honorMelds.clear();
    });
  }

  /// 长按牌池：他家已见张数标记（弃牌 +1 / 碰 +3 / 杠 +4，PRD FR1.6）。
  Future<void> _showSeenSheet(int t) {
    final own = _counts[t];
    final melded = _honorMelds.contains(t) ? 3 : 0;
    final seen = _seen[t];
    final remain = 4 - own - melded - seen;
    final capacity = 4 - own - melded; // 他家可见上限（含已标记部分）

    Widget actionRow({
      required IconData icon,
      required String title,
      required String subtitle,
      required bool enabled,
      required VoidCallback onTap,
      bool danger = false,
    }) {
      final deep = danger ? GlassColors.dangerDeep : GlassColors.iceDeep;
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(GlassRadius.sm),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: GlassLight.begin,
                  end: GlassLight.end,
                  colors: [
                    GlassColors.surface(0.55),
                    GlassColors.surface(0.26),
                  ],
                ),
                borderRadius: BorderRadius.circular(GlassRadius.sm),
                border: Border.all(
                  color: (danger ? GlassColors.danger : GlassColors.iceBlue)
                      .withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: deep),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: TextStyle(
                                color: GlassColors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w700)),
                        Text(subtitle, style: GlassTypography.caption),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    void mark(int delta) {
      AppFeedback.tap();
      setState(() => _seen[t] += delta);
      Navigator.of(context).pop();
    }

    return showGlassModalBottomSheet(
      context,
      accent: GlassColors.iceBlue,
      title: '${tileName(t)} · 已见牌标记',
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '手上 $own 张${melded > 0 ? ' · 自家碰/杠 3 张' : ''} · '
              '他家已见 $seen 张 · 剩余 $remain 张',
              style: GlassTypography.body,
            ),
            const SizedBox(height: 6),
            actionRow(
              icon: Icons.outbound_rounded,
              title: '他家弃牌 · +1',
              subtitle: '他家打出一张${tileName(t)}',
              enabled: seen + 1 <= capacity,
              onTap: () => mark(1),
            ),
            actionRow(
              icon: Icons.join_inner_rounded,
              title: '他家碰了 · +3',
              subtitle: '他家亮出 ${tileName(t)} 刻子',
              enabled: seen + 3 <= capacity,
              onTap: () => mark(3),
            ),
            actionRow(
              icon: Icons.layers_rounded,
              title: '他家杠了 · +4',
              subtitle: '他家亮出 4 张${tileName(t)}',
              enabled: seen + 4 <= capacity,
              onTap: () => mark(4),
            ),
            actionRow(
              icon: Icons.delete_outline_rounded,
              title: '清除标记',
              subtitle: '清掉该牌的他家已见计数（当前 $seen）',
              enabled: seen > 0,
              danger: true,
              onTap: () {
                AppFeedback.tap();
                setState(() => _seen[t] = 0);
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = analyzeHand(_handState, _ctx, strategy: _strategy);
    // 回顶按钮与悬浮底栏之间留 16，避免触控区域重叠。
    final buttonBottom = GlassBottomBar.clearance(context);
    return SafeArea(
      bottom: false,
      child: Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  key: _inputsKey,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(),
                    _buildPoolCard(),
                    const SizedBox(height: 12),
                    _buildHandCard(result),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
              _buildResult(result),
              // 末行能完全滑到按钮上方，保留整行的点击区域。
              SliverToBoxAdapter(
                child: SizedBox(height: buttonBottom + BackToTopButton.size + 8),
              ),
            ],
          ),
          Positioned(
            right: 20,
            bottom: buttonBottom,
            child: BackToTopButton(controller: _scroll),
          ),
        ],
      ),
    );
  }

  // ---------------- 标题栏 ----------------

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('卡五星听牌器', style: GlassTypography.display),
                const SizedBox(height: 3),
                // 副标题直接叠在底图上，用高对比辅助字（captionStrong）。
                Text('筒 · 条 · 中发白 · 即时听牌与打牌建议',
                    style: GlassTypography.captionStrong),
              ],
            ),
          ),
          Tooltip(
            message: '撤销',
            child: SkeuoButton(
              icon: Icons.undo_rounded,
              glass: true,
              haptics: false,
              onPressed: _undoStack.isEmpty ? null : _undo,
            ),
          ),
          const SizedBox(width: 9),
          Tooltip(
            message: '重置',
            child: SkeuoButton(
              icon: Icons.restart_alt_rounded,
              glass: true,
              accent: GlassColors.danger,
              haptics: false,
              onPressed: _total == 0 && _honorMelds.isEmpty && !_seen.any((n) => n > 0)
                  ? null : _reset,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- 牌池（录牌区） ----------------

  Widget _buildPoolCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GlassCard(
        padding: const EdgeInsets.all(10),
        radius: 25,
        // 牌池和手牌保留底图细节，靠窄边曲面反光表现厚度。
        frost: false,
        liquid: true,
        tintStrength: GlassColors.isDark ? 0.55 : 0.40,
        ambient: GlassColors.mint, // 牌池近影染薄荷，呼应顶部光斑
        child: LayoutBuilder(
          builder: (context, constraints) {
            const gap = 3.0;
            final cellW = (constraints.maxWidth - gap * 8) / 9;
            return Column(
              children: [
                _poolRow(kTongTiles, cellW, gap),
                const SizedBox(height: 4),
                _poolRow(kTiaoTiles, cellW, gap),
                const SizedBox(height: 4),
                _poolRow(kHonorTiles, cellW, gap, alignLeft: true),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _poolRow(List<int> tiles, double cellW, double gap, {bool alignLeft = false}) {
    final cells = tiles
        .map((t) => SizedBox(
              width: cellW,
              child: PoolTileCell(
                tile: t,
                count: _counts[t],
                onTap: _canAdd(t) ? () => _add(t) : null,
                onLongPress: () => _showSeenSheet(t),
                externalSeen: _seen[t],
              ),
            ))
        .toList();
    if (!alignLeft) {
      return Row(
        children: [
          for (final c in cells) ...[Expanded(child: c), if (c != cells.last) SizedBox(width: gap)],
        ],
      );
    }
    final visible = _seen.fold<int>(0, (n, v) => n + v);
    return Row(children: [
      for (var i = 0; i < cells.length; i++) ...[
        if (i > 0) SizedBox(width: gap),
        cells[i],
      ],
      const SizedBox(width: 12),
      Expanded(
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          Icon(visible > 0 ? Icons.visibility_outlined : Icons.touch_app_outlined,
              color: GlassColors.textSecondary, size: 16),
          const SizedBox(width: 5),
          Flexible(
            child: Text(visible > 0 ? '他家已见 $visible 张' : '长按标记已见牌',
                textAlign: TextAlign.end, style: GlassTypography.captionStrong),
          ),
          const SizedBox(width: 6),
        ]),
      ),
    ]);
  }

  // ---------------- 手牌区（玻璃卡 + 凹槽托盘 + 情境开关） ----------------

  (Color, Color) _statusColors(HandAnalysis result) {
    final total = _total;
    if (total == 0) return (GlassColors.neutral, GlassColors.textSecondary);
    if (!result.validPhase) return (GlassColors.danger, GlassColors.dangerDeep);
    if (result.drawPhase) return (GlassColors.warning, GlassColors.warningDeep);
    return (GlassColors.iceBlue, GlassColors.iceDeep);
  }

  String _statusText(HandAnalysis result) {
    final total = _total;
    if (total == 0) return '待录入';
    if (!result.validPhase) return '张数有误';
    if (result.drawPhase) return '已上牌 · 待出牌';
    return '已出牌 · 待上牌';
  }

  Widget _statusPill(HandAnalysis result) {
    final (main, deep) = _statusColors(result);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        // 状态胶囊：主题色 α0.20→α0.08 对角渐变，左上亮右下透
        gradient: LinearGradient(
          begin: GlassLight.begin,
          end: GlassLight.end,
          colors: [
            main.withValues(alpha: 0.20),
            main.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(GlassRadius.pill),
        border: Border.all(color: main.withValues(alpha: 0.45)),
      ),
      child: Text(
        _statusText(result),
        style: TextStyle(color: deep, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildHandCard(HandAnalysis result) {
    final total = _total;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GlassCard(
        padding: const EdgeInsets.all(12),
        radius: 26,
        frost: false,
        liquid: true,
        tintStrength: GlassColors.isDark ? 0.55 : 0.40,
        ambient: GlassColors.iceBlue, // 手牌卡近影染冰蓝
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '已选牌 $total 张',
                          style: TextStyle(
                            color: GlassColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (result.meldCount > 0)
                          TextSpan(
                            text: ' · 碰/杠过 ${result.meldCount} 组',
                            style: TextStyle(
                                color: GlassColors.iceDeep, fontSize: 13),
                          ),
                      ],
                    ),
                  ),
                ),
                _statusPill(result),
              ],
            ),
            const SizedBox(height: 8),
            _handTray(),
            const SizedBox(height: 8),
            _contextRow(result),
          ],
        ),
      ),
    );
  }

  /// 手牌托盘：比卡片更深一层的浅玻璃凹槽，视觉上"嵌"进卡片。
  Widget _handTray() {
    final total = _total;
    final dark = GlassColors.isDark;
    final ink = GlassColors.shadowInk;
    return CustomPaint(
      foregroundPainter: GlassInsetPainter(
        borderWidth: 1,
        radius: 16,
        depth: 6, // 内影收在托盘留白中，避开第一排牌的顶边。
        shadowColor: ink.withValues(alpha: dark ? 0.64 : 0.24),
      ),
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        width: double.infinity,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: GlassLight.begin,
            end: GlassLight.end,
            colors: dark
                ? [ink.withValues(alpha: 0.24), ink.withValues(alpha: 0.44)]
                : [GlassColors.surface(0.34), GlassColors.iceBlue.withValues(alpha: 0.08)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: GlassColors.rim(0.55)),
        ),
        child: total == 0
            ? Center(
                child: Text('点击上方牌池录入手牌（已碰/杠的牌不用录入）',
                    style: GlassTypography.caption),
              )
            : Builder(builder: (context) {
                final tiles = <int>[];
                for (var t = 0; t < kTileKindCount; t++) {
                  tiles.addAll(List.filled(_counts[t], t));
                }
                return Wrap(
                  spacing: 3,
                  runSpacing: 4,
                  children: [
                    for (final t in tiles)
                      InkWell(
                        onTap: () {
                          AppFeedback.tap();
                          _remove(t);
                        },
                        borderRadius: BorderRadius.circular(6),
                        child: TileCard(tile: t, width: 34),
                      ),
                  ],
                );
              }),
      ),
    );
  }

  /// 情境开关 + 字牌碰/杠标记（PRD FR4.2 / FR1.5）。
  Widget _contextRow(HandAnalysis result) {
    if (_total == 0) return const SizedBox.shrink();
    // 紧凑排布：spacing 5 + chip 水平 padding 8 让"自摸~碰白"
    // 全部挤进一行；极端窄屏换行时 runSpacing 3 兜底
    return Wrap(
      spacing: 5,
      runSpacing: 3,
      children: [
        // 互斥胡法不能叠加，否则接炮机会会被当成下一摸自摸。
        _ctxChip('自摸', _ctx.selfDraw, (v) {
          setState(() => _ctx = WinContext(selfDraw: v));
        }),
        // 杠上开花本身即自摸：打开时联动开启自摸，避免"开了杠上开花
        // 却因未开自摸而不生效"的困惑
        _ctxChip('杠上开花', _ctx.afterGang, (v) {
          setState(() => _ctx = v
              ? const WinContext(afterGang: true, selfDraw: true)
              : _ctx.copyWith(afterGang: false));
        }),
        _ctxChip('抢杠', _ctx.robKong, (v) {
          setState(() => _ctx = WinContext(robKong: v));
        }),
        _ctxChip('杠上炮', _ctx.gangPao, (v) {
          setState(() => _ctx = WinContext(gangPao: v));
        }),
        if (result.meldCount > 0) ...[
          // 竖分隔线：rim() 门面（暗色收敛），不能 const —— 门面随主题换值
          SizedBox(
            width: 6,
            height: 30,
            child: Center(
              child: VerticalDivider(
                width: 1,
                thickness: 1,
                color: GlassColors.rim(0.5),
              ),
            ),
          ),
          for (final t in kHonorTiles)
            _ctxChip('碰${tileName(t)}', _honorMelds.contains(t), (v) {
              if (v && (_counts[t] + _seen[t] > 1 ||
                  _honorMelds.length >= result.meldCount)) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('请检查该牌的已见张数和可标记的碰杠组数'),
                ));
                return;
              }
              setState(() {
                v ? _honorMelds.add(t) : _honorMelds.remove(t);
              });
            }),
        ],
      ],
    );
  }

  /// 拟物小开关 chip：选中态薄荷染色玻璃（左上亮右下暗，遵循全局光照）。
  /// InkWell 内垫垂直 padding 撑出 ~36px 触控热区（视觉不变、
  /// 不占用水平空间，Wrap 保持横排；空间优先于 44 标准）。
  Widget _ctxChip(String label, bool value, ValueChanged<bool> onChanged) {
    final base = GlassColors.mint;
    final fg = value ? GlassColors.mintDeep : GlassColors.textSecondary;
    return InkWell(
      onTap: () {
        AppFeedback.tap();
        onChanged(!value);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3.5),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: GlassLight.begin,
              end: GlassLight.end,
              colors: [
                value
                    ? base.withValues(alpha: 0.30)
                    : GlassColors.surface(0.34),
                value
                    ? base.withValues(alpha: 0.16)
                    : GlassColors.surface(0.20),
              ],
            ),
            borderRadius: BorderRadius.circular(GlassRadius.pill),
            border: Border.all(color: value
                ? base.withValues(alpha: 0.62) : GlassColors.rim(0.42)),
          ),
          child: Text(label,
              style: TextStyle(
                  color: fg, fontSize: 12, fontWeight: value ? FontWeight.w700 : FontWeight.w500)),
        ),
      ),
    );
  }

  // ---------------- 结果区 ----------------

  Widget _buildResult(HandAnalysis result) {
    if (!result.validPhase) {
      if (_total == 0) return _buildOnboarding();
      return _resultCard(
        icon: Icons.info_outline_rounded,
        color: GlassColors.danger,
        deepColor: GlassColors.dangerDeep,
        title: '手牌张数不对（当前 $_total 张）',
        child: Text(
          '手牌应为 待摸 3n+1 张（13/10/7/4/1）或 待打 3n+2 张（14/11/8/5/2）。\n'
          '已碰/杠出的牌不用录入：碰一组后待摸剩 10 张、待打剩 11 张。',
          style: GlassTypography.body,
        ),
      );
    }

    if (result.drawPhase) return _buildDrawResult(result);
    return _buildWaitResult(result);
  }

  /// 空手牌教程卡（total == 0）：柔和中性色（与状态胶囊「待录入」同语言），
  /// 教用户基本操作；红色只留给张数不对的错误态。
  Widget _buildOnboarding() {
    return _resultCard(
      icon: Icons.touch_app_outlined,
      color: GlassColors.neutral,
      deepColor: GlassColors.neutralDeep,
      title: '开始录入 · 使用指引',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _tipRow(
            Icons.add_circle_outline_rounded,
            '加手牌',
            '点上方牌池的牌面，每点一次加一张',
          ),
          _tipRow(
            Icons.remove_circle_outline_rounded,
            '减手牌',
            '点手牌区里的牌，每点一次减一张',
          ),
          _tipRow(
            Icons.outbound_rounded,
            '同步牌池',
            '长按牌池牌面，标记他家弃牌 / 碰 / 杠的已见张',
          ),
          _tipRow(
            Icons.lightbulb_outline_rounded,
            '打牌建议',
            '选择均衡、快胡、大番或防守，点建议查看原因和摸打路线',
          ),
          _tipRow(
            Icons.info_outline_rounded,
            '碰 / 杠的牌不用录入',
            '程序自动推断：碰一组后待摸 10 张、待打 11 张',
          ),
        ],
      ),
    );
  }

  /// 教程共享一块玻璃，用图标区分操作，避免嵌套卡片挤占空间。
  Widget _tipRow(IconData icon, String title, String subtitle) {
    final ink = switch (icon) {
      Icons.add_circle_outline_rounded => GlassColors.mintDeep,
      Icons.remove_circle_outline_rounded => GlassColors.dangerDeep,
      Icons.outbound_rounded => GlassColors.iceDeep,
      Icons.lightbulb_outline_rounded => GlassColors.warningDeep,
      _ => GlassColors.lavenderDeep,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ink.withValues(alpha: 0.1),
            ),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(icon, size: 20, color: ink),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: GlassTypography.titleSm),
                const SizedBox(height: 1),
                Text(subtitle, style: GlassTypography.captionStrong),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 待摸（3n+1）：听牌判断 / n 向听进张 + 碰/杠时机。
  Widget _buildWaitResult(HandAnalysis result) {
    final ukeire = result.ukeire!;
    final meld = result.meldAdvice;
    final meldShown = meld == null
        ? const <MeldOption>[]
        : meld.options.where((o) => isWorthShowing(o, meld)).toList();
    final totalRemain = ukeire.totalRemain;

    final header = ukeire.shanten == 0
        ? _badgeHeader(
          icon: Icons.check_circle_outline_rounded,
          color: GlassColors.mint,
          deepColor: GlassColors.mintDeep,
          title: '听牌',
          subtitle: totalRemain == 0 ? '所听牌均已见完' :
              '听 ${ukeire.liveKinds} 种 · 共 $totalRemain 张',
        )
        : _badgeHeader(
          icon: Icons.arrow_circle_up_rounded,
          color: GlassColors.iceBlue,
          deepColor: GlassColors.iceDeep,
          title: '未听牌 · ${ukeire.shanten} 向听',
          subtitle: '进张 ${ukeire.liveKinds} 种 · 共 $totalRemain 张',
        );
    final children = <Widget>[
      if (ukeire.shanten == 0)
        for (final w in ukeire.accepted) _waitCard(w)
      else if (ukeire.accepted.isEmpty)
        Padding(
          padding: EdgeInsets.all(8),
          child: Text('当前无进张：手牌结构已定型或剩余张数不足。',
              style: GlassTypography.body),
        )
      else
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final w in ukeire.accepted) _miniWaitChip(w, highlight: true),
          ],
        ),
      // 碰/杠时机（他家打出对应牌时的鸣牌收益预计算）
      if (meldShown.isNotEmpty) ...[
        const SizedBox(height: 12),
        _badgeHeader(
          icon: Icons.bolt_outlined,
          color: GlassColors.lavender,
          deepColor: GlassColors.lavenderDeep,
          title: '碰/杠时机',
          subtitle: '他家打出对应牌时可鸣',
        ),
        for (final o in meldShown)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _meldCard(o, meld!),
          ),
      ],
    ];
    return ResultSection(
      header: header,
      body: SliverList.list(children: children),
    );
  }

  /// 碰/杠建议行（M8.3）：与打牌建议行同一套玻璃行样式。
  Widget _meldCard(MeldOption o, MeldAdvice meld) {
    final warn = o.breaksTenpai;
    final (accent, accentDeep) = warn
        ? (GlassColors.danger, GlassColors.dangerDeep)
        : (GlassColors.lavender, GlassColors.lavenderDeep);
    return GlassCard(
      frost: false,
      surfaceTint: warn ? accent : GlassColors.glassWhite,
      tintStrength: warn ? 0.16 : 0.5,
      shadow: false,
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          // 鸣牌类型徽标：拟物小凸起（与"推荐"徽标同光照语言）
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: GlassLight.begin,
                end: GlassLight.end,
                colors: [accent.lighten(0.24), accent.darken(0.1)],
              ),
              borderRadius: BorderRadius.circular(GlassRadius.pill),
              boxShadow: GlassShadow.chip(accent),
            ),
            child: Text(o.isGang ? '杠' : '碰',
                style: TextStyle(
                    color: GlassColors.textOnAccent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 6),
          MiniTile(tile: o.tile, width: 30),
          const SizedBox(width: 4),
          if (!o.isGang && o.discard != null) ...[
            Text('→ 打',
                style:
                    TextStyle(color: GlassColors.textTertiary, fontSize: 12)),
            const SizedBox(width: 4),
            MiniTile(tile: o.discard!, width: 30),
            const SizedBox(width: 6),
          ] else ...[
            Text('补摸',
                style:
                    TextStyle(color: GlassColors.textTertiary, fontSize: 12)),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_meldShantenText(o, meld)} · 进张 ${o.ukeireKinds} 种 ${o.totalRemain} 张',
                  style: TextStyle(
                      color: accentDeep,
                      fontSize: 13,
                      fontWeight: FontWeight.w600),
                ),
                if (o.breaksTenpai || o.killsSevenPairs) ...[
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      if (o.breaksTenpai)
                        _warnChip('破坏听牌', GlassColors.danger,
                            GlassColors.dangerDeep),
                      if (o.killsSevenPairs)
                        _warnChip('七对作废', GlassColors.warning,
                            GlassColors.warningDeep),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _meldShantenText(MeldOption o, MeldAdvice m) {
    if (o.shantenAfter == 0 && o.totalRemain == 0) return '鸣后听牌已见完';
    if (o.breaksTenpai) return '鸣后掉到 ${o.shantenAfter} 向听';
    if (m.currentShanten == 0 && o.shantenAfter == 0) return '鸣后仍听牌';
    if (o.shantenAfter == 0) return '${m.currentShanten} 向听 → 听牌';
    return '${m.currentShanten} 向听 → ${o.shantenAfter} 向听';
  }

  /// 前提警示小标签：白玻璃 chip + 功能色描边。
  Widget _warnChip(String label, Color color, Color deep) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: GlassLight.begin,
          end: GlassLight.end,
          colors: [
            GlassColors.surface(0.72),
            GlassColors.surface(0.38),
          ],
        ),
        borderRadius: BorderRadius.circular(GlassRadius.xs),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(label,
          style: TextStyle(fontSize: 11, color: deep)),
    );
  }

  /// 待打（3n+2）：已胡展示 / 打牌建议。
  Widget _buildDrawResult(HandAnalysis result) {
    if (result.isWin) {
      return _resultCard(
        icon: Icons.celebration_outlined,
        color: GlassColors.lavender,
        deepColor: GlassColors.lavenderDeep,
        title: '已胡牌！',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final w in _dedupeWins(result.winStructures))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final h in w.score.hits)
                      FanChip(label: _fanLabel(h.type)),
                    if (w.isBest)
                      const FanChip(label: '最优 ★'),
                  ],
                ),
              ),
          ],
        ),
      );
    }
    final advice = result.advice!;
    if (advice.options.isEmpty) {
      return const SliverToBoxAdapter();
    }
    return DiscardPanel(
      advice: advice,
      strategy: _strategy,
      contextFlags: _ctx,
      notices: result.notices,
      onChanged: _changeStrategy,
    );
  }

  // ---------------- 结果区零件 ----------------

  Widget _badgeHeader({
    required IconData icon,
    required Color color,
    required Color deepColor,
    required String title,
    required String subtitle,
  }) {
    // 摘要随列表吸顶，底色比列表行更实。
    return GlassCard(
      frost: false,
      surfaceTint: Color.lerp(GlassColors.glassWhite, color, 0.26),
      tintStrength: 0.85,
      raisedEdge: true,
      shadow: false,
      radius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, color: deepColor, size: 22),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: Text(title,
                maxLines: 2,
                style: TextStyle(
                    color: deepColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: Text(
              subtitle,
              maxLines: 2,
              textAlign: TextAlign.right,
              style: GlassTypography.captionStrong,
            ),
          ),
        ],
      ),
    );
  }

  /// 同一多分解组合按番型描述去重（排序已保证最优在前）。
  List<WinWithFan> _dedupeWins(List<WinWithFan> wins) {
    final seen = <String>{};
    final out = <WinWithFan>[];
    for (final w in wins) {
      if (seen.add(w.score.describe)) out.add(w);
    }
    return out;
  }

  Widget _waitCard(AcceptedTile w) {
    final wins = _dedupeWins(w.wins ?? const []);
    final anyBlocked = wins.isNotEmpty && wins.every((x) => !x.score.canWin);
    return GlassCard(
      frost: false,
      tintStrength: 0.5,
      shadow: false,
      radius: 16,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // 剩余 0：整张牌灰化（已见 4 张，物理不可进）
              Opacity(
                opacity: w.remain == 0 ? 0.45 : 1,
                child: MiniTile(tile: w.tile, width: 34),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 52,
                child: Text(tileName(w.tile),
                    style: TextStyle(
                        color: GlassColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700)),
              ),
              Text(
                w.remain == 0 ? '已见 4 张' : '剩 ${w.remain} 张',
                style: TextStyle(
                    color: w.remain == 0
                        ? GlassColors.textTertiary
                        : GlassColors.mintDeep,
                    fontSize: 13,
                    fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final win in wins)
                      for (var i = 0; i < win.score.hits.length; i++)
                        FanChip(
                          label: _fanLabel(win.score.hits[i].type,
                              best: win.isBest && i == 0),
                        ),
                  ],
                ),
              ),
            ],
          ),
          if (wins.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(_structureText(wins.first.structure, w.tile),
                style: GlassTypography.caption),
          ],
          if (anyBlocked)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('点炮不可胡 · 屁胡只能自摸（打开"自摸"开关查看自摸番型）',
                  style: TextStyle(
                      color: GlassColors.dangerDeep,
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
            ),
        ],
      ),
    );
  }

  /// 番型标签文案：最优分解首个标签带 ★。
  String _fanLabel(FanType type, {bool best = false}) =>
      '${type.displayLabel}${best ? ' ★' : ''}';

  /// 牌型结构预览（FR2.3）：将 + 面子，或七对形态（术语见规则页）。
  String _structureText(WinStructure s, int winTile) {
    final winMark = winTile >= 0 ? '（胡 ${tileName(winTile)}）' : '';
    if (s.isSevenPairs) return '七对形态$winMark';
    final head = '${tileName(s.pair)}${tileName(s.pair)}';
    final melds = s.melds.map((m) => m.toString()).join(' ');
    final extra = _handMeldCount > 0 ? ' + 碰/杠 $_handMeldCount 组' : '';
    return '将 $head · $melds$extra$winMark';
  }

  int get _handMeldCount => _handState.meldCount;

  Widget _miniWaitChip(AcceptedTile w, {bool highlight = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: GlassLight.begin,
          end: GlassLight.end,
          colors: [
            GlassColors.surface(0.62),
            GlassColors.surface(0.30),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlight
              ? GlassColors.iceBlue.withValues(alpha: 0.55)
              : GlassColors.rim(0.7),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Opacity(
            opacity: w.remain == 0 ? 0.45 : 1,
            child: MiniTile(tile: w.tile, width: 24),
          ),
          const SizedBox(width: 5),
          Text(
            w.remain == 0 ? '${tileName(w.tile)}·已见4' : '${tileName(w.tile)}·${w.remain}',
            style: TextStyle(
              // 剩余 0 灰化：进张物理不可进
              color: w.remain == 0
                  ? GlassColors.textTertiary
                  : (highlight ? GlassColors.iceDeep : GlassColors.textSecondary),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard({
    required IconData icon,
    required Color color,
    required Color deepColor,
    required String title,
    required Widget child,
  }) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: GlassCard(
          frost: false,
          surfaceTint: Color.lerp(GlassColors.glassWhite, color, 0.08),
          tintStrength: 0.68,
          raisedEdge: true,
          shadow: false,
          radius: 26,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: deepColor, size: 24),
                  const SizedBox(width: 8),
                  Text(title,
                      style: TextStyle(
                          color: deepColor,
                          fontSize: 17,
                          fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 10),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
