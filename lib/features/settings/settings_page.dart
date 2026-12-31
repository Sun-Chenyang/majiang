import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';

/// 设置页：外观三态 + 体验开关 + 规则速览 + 关于信息。
///
/// 开关状态由 DashboardShell / 根部 App 持有（跨页面生效）：
///  - 外观（白天/黑暗/跟随系统）→ 根部 MaterialApp 双主题 + 调色板切换，
///    选择持久化（M10.2：仅此项落盘）；
///  - 触感反馈 → 写入 AppFeedback 全局开关。
/// 玩法规则已全部裁决固定，此处仅速览（详见"规则"Tab）。
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.hapticsEnabled,
    required this.onHapticsEnabledChanged,
    required this.appearanceMode,
    required this.onAppearanceModeChanged,
  });

  final bool hapticsEnabled;
  final ValueChanged<bool> onHapticsEnabledChanged;

  final ThemeMode appearanceMode;
  final ValueChanged<ThemeMode> onAppearanceModeChanged;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          GlassBottomBar.clearance(context),
        ),
        children: [
          Text('设置', style: GlassTypography.display),
          const SizedBox(height: 3),
          Text('调整视觉偏好，立即生效', style: GlassTypography.captionStrong),
          const SizedBox(height: 16),
          _section('外观', [_appearanceSection()]),
          const SizedBox(height: 14),
          _section('体验', [
            _switch(
              '触感反馈',
              '选牌与切换时轻微震动',
              hapticsEnabled,
              onHapticsEnabledChanged,
            ),
          ]),
          const SizedBox(height: 14),
          _section('规则速览', [
            _aboutRow('卡五星', '手中 4、6 卡张夹 5（筒/条同计）×2'),
            _aboutRow('屁胡', '只能自摸；点炮胡需有其他番型'),
          ]),
          const SizedBox(height: 14),
          _section('关于', [
            _aboutRow('应用', '卡五星听牌器 v1.3.3'),
            _aboutRow('定位', '单机离线工具 · 无账号 · 无网络依赖'),
            _aboutRow('数据', '规则内容整理自本地规则文档'),
          ]),
        ],
      ),
    );
  }

  // ---------------- 外观（M10.2 三态） ----------------

  Widget _appearanceSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.dark_mode_outlined,
                size: 20,
                color: GlassColors.lavenderDeep,
              ),
              const SizedBox(width: 10),
              Text('主题', style: GlassTypography.titleSm),
              const Spacer(),
              Text(_modeLabel(appearanceMode), style: GlassTypography.caption),
            ],
          ),
          const SizedBox(height: 10),
          GlassSegments(
            count: _modes.length,
            index: _modes.indexWhere((m) => m.$1 == appearanceMode),
            accent: GlassColors.lavender,
            onChanged: (i) => onAppearanceModeChanged(_modes[i].$1),
            itemBuilder: (i, selected) {
              final (_, label, icon) = _modes[i];
              final color = selected
                  ? GlassColors.thumbInk(GlassColors.lavender)
                  : GlassColors.textSecondary;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: TextStyle(
                      color: color,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Text('应用会记住你的外观选择。', style: GlassTypography.caption),
        ],
      ),
    );
  }

  static const _modes = [
    (ThemeMode.light, '白天', Icons.light_mode_outlined),
    (ThemeMode.dark, '黑暗', Icons.dark_mode_outlined),
    (ThemeMode.system, '跟随系统', Icons.brightness_auto_outlined),
  ];

  String _modeLabel(ThemeMode mode) => switch (mode) {
    ThemeMode.light => '白天模式',
    ThemeMode.dark => '黑暗模式',
    ThemeMode.system => '跟随系统',
  };

  Widget _switch(
    String title,
    String subtitle,
    bool enabled,
    ValueChanged<bool> change,
  ) {
    return MergeSemantics(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        title: Text(title, style: GlassTypography.titleSm),
        subtitle: Text(subtitle, style: GlassTypography.caption),
        onTap: () => change(!enabled),
        trailing: CupertinoSwitch(
          activeTrackColor: GlassColors.mint.darken(0.12),
          value: enabled,
          onChanged: change,
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 7),
          child: Text(
            title,
            style: GlassTypography.body.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        GlassCard.section(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _aboutRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 40,
            child: Text(label, style: GlassTypography.caption),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: GlassTypography.body.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
