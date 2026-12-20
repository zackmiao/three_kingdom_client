import 'skill_rarity.dart';

class SkillModel {
  final String name;
  final String type; // PASSIVE / ACTIVE / TRIGGER / LIMITED
  final String desc;
  /// 当前是否可以发动（次数用完、翻面、标记不足时为 false，按钮置暗）。
  final bool usable;
  /// 剩余可用次数（0 表示该技能没有次数概念）。
  final int remain;
  /// 次数上限（0 表示该技能没有次数概念）。
  final int cap;
  /// 技能品阶（7 阶），决定按钮描边/微光/角标。
  final SkillRarity rarity;
  /// 【封印系统】剩余封印回合数：0 = 未被封印；-1 = 无限时长；>0 = 剩余回合。
  final int sealedRounds;
  /// 【封印系统】破封免疫冷却回合数（>0 时该技能暂时不可再被封印）。
  final int immuneCooldown;
  /// 【主公技】是否为主公技（仅在身份场且自己为主公时生效）。
  final bool lord;
  /// 【回合内禁用】是否被本回合禁用（回合结束自动恢复）。
  final bool disabledThisTurn;

  SkillModel({
    required this.name,
    required this.type,
    required this.desc,
    this.usable = true,
    this.remain = 0,
    this.cap = 0,
    this.rarity = SkillRarity.common,
    this.sealedRounds = 0,
    this.immuneCooldown = 0,
    this.lord = false,
    this.disabledThisTurn = false,
  });

  /// 是否处于封印态（无限 -1 或剩余 > 0）。
  bool get isSealed => sealedRounds != 0;

  /// 是否处于破封免疫期（未封印且冷却 > 0）。
  bool get isSealImmune => !isSealed && immuneCooldown > 0;

  /// 封印 / 免疫的展示文案；都没有返回 null。
  String? get sealText {
    if (isSealed) {
      return '已封印（${sealedRounds < 0 ? '无限' : '剩 $sealedRounds 回合'}）';
    }
    if (immuneCooldown > 0) return '免疫封印（剩 $immuneCooldown 回合）';
    return null;
  }

  bool get isActive => type == 'ACTIVE';

  /// 是否需要在按钮上显示「剩余/上限」（蓄力、限定次数类技能）
  bool get hasCounter => cap > 0;

  static const Set<String> _activeNames = {
    '除害', '制衡', '武圣', '乱击', '突袭', '扬威', '国色', '明策', '清正',
    '反间', '据守', '解围', '乱武', '雷击', '颂', '震袭', '天妒', '破降', '火计',
    '妙语',
  };

  /// 需要玩家手动点按钮发动的技能（ACTIVE 或已知主动/半主动技）。
  bool get isManual => isActive || _activeNames.contains(name);

  /// 技能类型的中文名（用于长按详情）。
  String get typeLabel {
    switch (type) {
      case 'ACTIVE':
        return '主动技';
      case 'TRIGGER':
        return '触发技';
      case 'LIMITED':
        return '限定技';
      default:
        return '锁定技';
    }
  }
}
