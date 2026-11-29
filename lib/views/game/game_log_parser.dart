import 'package:flutter/material.dart';

/// 服务端播报 → 界面特效的纯解析层。
///
/// 这里只放「无状态、可单测」的函数：把协议字符串翻译成颜色/文案，
/// 不持有任何 State，因此可以从 `game_room_screen.dart` 里剥离出来，
/// 让主视图只负责把解析结果画出来。
class GameLogParser {
  GameLogParser._();

  /// 由牌的类型键推导属性（决定攻击光束的颜色：赤红 / 炽橙 / 紫蓝）。
  static String natureOf(String typeKey) {
    switch (typeKey) {
      case 'FIRE_SHA':
        return 'FIRE';
      case 'THUNDER_SHA':
        return 'THUNDER';
      case 'SHA':
        return 'SHA';
      case 'GUO_HE_CHAI_QIAO':
        return 'DISMANTLE';
      case 'SHUN_SHOU_QIAN_YANG':
        return 'SNATCH';
      case 'DUEL':
        return 'DUEL';
      default:
        return 'OTHER';
    }
  }

  /// 是否是【杀】类（普通杀 / 火杀 / 雷杀）。
  static bool isShaNature(String nature) =>
      nature == 'SHA' || nature == 'FIRE' || nature == 'THUNDER';

  /// 属性对应的主色（用于光束、飘字与提示）。
  static Color natureColor(String nature) {
    switch (nature) {
      case 'SHA':
        return const Color(0xFFFF5252);
      case 'FIRE':
        return const Color(0xFFFF9100);
      case 'THUNDER':
        return const Color(0xFF8E9BFF);
      default:
        return const Color(0xFFFFC107);
    }
  }

  /// 花色中文名（【火攻】提示用）。
  static String suitCn(String suitKey) {
    switch (suitKey.toUpperCase()) {
      case 'HEART':
        return '红桃';
      case 'DIAMOND':
        return '方块';
      case 'CLUB':
        return '梅花';
      case 'SPADE':
        return '黑桃';
      default:
        return '同花色';
    }
  }

  /// 解析 `SHOW_JUDGE_RESULT`（7 段：玩家|锦囊|判定牌|typeKey|suitKey|point|效果）。
  static JudgeReport? judgeReport(String payload) {
    final seg = payload.split('|');
    if (seg.length < 7) return null;
    return JudgeReport(
      who: seg[0].trim(),
      trick: seg[1].trim(),
      cardLabel: seg[2].trim(),
      typeKey: seg[3].trim(),
      suitKey: seg[4].trim(),
      point: seg[5].trim(),
      effect: seg[6],
    );
  }

  /// 判定生效后应该在受影响席位上方飘出的提示（没有则返回 null）。
  static SeatHint? judgeSeatHint(JudgeReport report) {
    if (report.trick == '乐不思蜀' && report.effect.contains('跳过出牌阶段')) {
      return const SeatHint('❌ 跳过出牌', Color(0xFFFF5252));
    }
    if (report.trick == '兵粮寸断' && report.effect.contains('跳过摸牌阶段')) {
      return const SeatHint('❌ 跳过摸牌', Color(0xFFFF5252));
    }
    if (report.trick == '八卦阵' && report.effect.contains('视为打出一张【闪】')) {
      return const SeatHint('🔮 八卦抵消', Color(0xFF4DD0E1));
    }
    return null;
  }
}

/// 一条判定结果的结构化视图。
class JudgeReport {
  final String who;
  final String trick;
  final String cardLabel;
  final String typeKey;
  final String suitKey;
  final String point;
  final String effect;

  const JudgeReport({
    required this.who,
    required this.trick,
    required this.cardLabel,
    required this.typeKey,
    required this.suitKey,
    required this.point,
    required this.effect,
  });
}

/// 席位飘字提示（文案 + 颜色）。
class SeatHint {
  final String text;
  final Color color;

  const SeatHint(this.text, this.color);
}
