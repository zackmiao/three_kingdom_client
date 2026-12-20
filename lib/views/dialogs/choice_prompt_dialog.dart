import 'package:flutter/material.dart';

import '../../models/prompt_text.dart';
import '../components/ancient_choice_overlay.dart';
import '../components/global_overlay.dart';

/// 通用的“数值选项”面板：从服务端提示里解析 `0 = xxx，1 = yyy` 形式的选项，
/// 用古风悬浮面板（[AncientChoiceOverlay]）呈现，替代原来的深蓝 AlertDialog。
/// 用于谋弈、反间、明策、鬼道、狭援、据守②、斗地主农民阵亡二选一等技能。
class ChoicePromptDialog {
  static final RegExp _titleRegex = RegExp(r'【([^】]+)】');

  /// 选项提取统一委托给 [parsePromptOptions]：同时兼容 `0 = 基本牌，1 = 锦囊牌`
  /// 与 `|0~基本牌|1~锦囊牌` 两种服务端格式，文案去掉「（放弃点 PASS）」类尾巴。
  static List<MapEntry<String, String>> options(String prompt) => <MapEntry<String, String>>[
        for (final PromptOption o in parsePromptOptions(prompt))
          MapEntry<String, String>(o.key, _cleanLabel(o.label)),
      ];

  static bool matches(String prompt) => options(prompt).length >= 2;

  /// 从提示里提取技能名（【据守】→ 据守），没有就用「请选择」。
  static String titleOf(String prompt) {
    final m = _titleRegex.firstMatch(prompt);
    if (m != null && m.group(1)!.trim().isNotEmpty) return m.group(1)!.trim();
    return '请选择';
  }

  static void show(BuildContext context, String prompt, Function(String) onPick) {
    final opts = options(prompt);
    if (opts.length < 2) return;

    // 局内唯一浮层入口：不走 Navigator 路由，牌桌与手牌区保持 0 次 rebuild。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      GlobalOverlays.instance
          .choose(
            title: titleOf(prompt),
            hint: '选择后将立即结算，倒计时结束按放弃处理',
            options: <AncientChoiceOption>[
              for (final e in opts) _optionOf(e.key, _cleanLabel(e.value)),
            ],
            name: 'choice:${titleOf(prompt)}',
          )
          .then<void>((String? v) {
        if (v == null) return;
        onPick(v);
      });
    });
  }

  /// 通用【背水】选项：文案以「背水」开头时，自动套用 BEISHUI 华丽样式，
  /// 标题「背水」+ 副标题展示冒号后的效果说明。
  static AncientChoiceOption _optionOf(String key, String label) {
    final b = splitBeishuiOptionLabel(label);
    if (b != null) {
      return AncientChoiceOption(
        key: key,
        label: b.label,
        subtitle: b.subtitle,
        style: 'BEISHUI',
      );
    }
    return AncientChoiceOption(key: key, label: label);
  }

  /// 去掉提示里的「放弃点 PASS」等尾巴，让选项文案更干净。
  static String _cleanLabel(String raw) {
    var s = raw.trim();
    const cutters = ['（放弃点 PASS）', '(放弃点 PASS)', '放弃点PASS', '（放弃点PASS）', '放弃点 PASS'];
    for (final c in cutters) {
      s = s.replaceAll(c, '');
    }
    return s.trim();
  }
}
