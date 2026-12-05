import '../models/skill_rarity.dart';

/// 技能品阶的客户端权威表（服务端 SKILLS 段会带品阶；图鉴等静态页面用这张表）。
///
/// 与服务端 `com.threekingdom.skill.SkillRarity` 的分配保持一致：
/// - 谋关羽【武圣】稀有、【义绝】普通
/// - 谋曹仁【据守】【解围】稀有
/// - 地主特权【飞扬】【跋扈】传说
/// - 司马昭全套高阶
class SkillRarityTable {
  SkillRarityTable._();

  static const Map<String, Map<String, SkillRarity>> _byHero = {
    '谋关羽': {'武圣': SkillRarity.rare, '义绝': SkillRarity.common},
    '谋曹仁': {'据守': SkillRarity.rare, '解围': SkillRarity.rare},
    '谋曹丕': {'行殇': SkillRarity.rare, '放逐': SkillRarity.rare, '颂威': SkillRarity.common},
  '谋张飞': {'咆哮': SkillRarity.rare, '协击': SkillRarity.common},
  '谋赵云': {'龙胆': SkillRarity.rare, '积著': SkillRarity.common},
    '司马昭': {
      '镇主': SkillRarity.legendary,
      '昭然': SkillRarity.epic,
      '篡权': SkillRarity.legendary,
      '挟征': SkillRarity.legendary,
      '弑龙': SkillRarity.epic,
      '推弑': SkillRarity.epic,
      '筹伐': SkillRarity.uncommon,
      '成务': SkillRarity.epic,
      '朽政': SkillRarity.uncommon,
      '掌政': SkillRarity.rare,
      '谦吞': SkillRarity.rare,
      '怠攻': SkillRarity.rare,
      '昭心': SkillRarity.epic,
    },
  };

  /// 地主专属锁定技（谋曹仁/谋关羽等也可能出现，按技能名兜底）。
  static const Map<String, SkillRarity> _bySkill = {
    '飞扬': SkillRarity.legendary,
    '跋扈': SkillRarity.legendary,
  };

  /// 查询某武将某技能的品阶；未配置按普通。
  static SkillRarity of(String heroName, String skillName) {
    final byHero = _byHero[heroName.trim()];
    final r = byHero?[skillName.trim()];
    if (r != null) return r;
    return _bySkill[skillName.trim()] ?? SkillRarity.common;
  }
}
