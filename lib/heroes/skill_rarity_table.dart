import '../models/skill_rarity.dart';

/// 技能品阶的客户端权威表（服务端 SKILLS 段会带品阶；图鉴等静态页面用这张表）。
///
/// 全库统一口径（与需求红线一致）：
/// - 只允许【普通 common】与【稀有 rare】两档；
/// - 唯一例外：地主专属锁定技【飞扬】【跋扈】= 史诗 epic；
/// - 任何武将都不得再出现 罕见 / 传说 品阶。
class SkillRarityTable {
  SkillRarityTable._();

  static const Map<String, Map<String, SkillRarity>> _byHero = {
    '谋关羽': {'武圣': SkillRarity.rare, '义绝': SkillRarity.common},
    '谋曹仁': {'据守': SkillRarity.rare, '解围': SkillRarity.rare},
    '谋曹丕': {
      '行殇': SkillRarity.rare,
      '放逐': SkillRarity.rare,
      '颂威': SkillRarity.common,
    },
    '谋张飞': {'咆哮': SkillRarity.rare, '协击': SkillRarity.common},
    '谋赵云': {'龙胆': SkillRarity.rare, '积著': SkillRarity.common},
    '谋黄忠': {'烈弓': SkillRarity.rare},
    '谋吕蒙': {
      '克己': SkillRarity.rare,
      '渡江': SkillRarity.rare,
      '夺荆': SkillRarity.rare,
    },
    '谋马超': {'马术': SkillRarity.common, '铁骑': SkillRarity.rare},
    '谋郭嘉': {'天妒': SkillRarity.rare, '遗计': SkillRarity.rare},
    '神荀彧': {
      '天佐': SkillRarity.rare,
      '灵策': SkillRarity.rare,
      '定汉': SkillRarity.rare,
    },
    '谋曹操': {
      '奸雄': SkillRarity.common,
      '清正': SkillRarity.rare,
      '护驾': SkillRarity.common,
    },
    '傅佥': {'破降': SkillRarity.rare, '绝勇': SkillRarity.rare},
    '界徐盛': {'破军': SkillRarity.rare},
    '谋诸葛亮': {
      '火计': SkillRarity.rare,
      '看破': SkillRarity.rare,
      '观星': SkillRarity.rare,
      '空城': SkillRarity.common,
    },
    '神郭嘉': {
      '慧识': SkillRarity.rare,
      '辉逝': SkillRarity.rare,
      '天翊': SkillRarity.rare,
      '佐幸': SkillRarity.rare,
    },
    '公孙康': {
      '据辽': SkillRarity.common,
      '讨灭': SkillRarity.rare,
    },
    '曹髦': {
      '潜龙': SkillRarity.common,
      '卫统': SkillRarity.rare,
      '清正': SkillRarity.rare,
      '酒诗': SkillRarity.rare,
      '放逐': SkillRarity.rare,
      '决进': SkillRarity.rare,
    },
    '裴秀': {
      '行图': SkillRarity.common,
      '爵制': SkillRarity.rare,
    },
    '神鲁肃': {
      '榻谟': SkillRarity.rare,
      '定州': SkillRarity.rare,
      '智盟': SkillRarity.rare,
    },
    '司马师': {
      '景略': SkillRarity.rare,
      '败移': SkillRarity.rare,
      '擅立': SkillRarity.rare,
    },
    '十常侍': {
      '党锢': SkillRarity.common,
      '殁亡': SkillRarity.rare,
      '滔乱': SkillRarity.rare,
      '鸩咽': SkillRarity.rare,
      '自谋': SkillRarity.rare,
      '广材': SkillRarity.rare,
      '谣诼': SkillRarity.rare,
      '宵赂': SkillRarity.rare,
      '窥机': SkillRarity.rare,
      '叱吓': SkillRarity.rare,
      '逆取': SkillRarity.rare,
      '妙语': SkillRarity.rare,
    },
    '谋甄姬': {
      '洛神': SkillRarity.rare,
      '倾国': SkillRarity.rare,
    },
    '谋大乔': {
      '国色': SkillRarity.rare,
      '流离': SkillRarity.rare,
    },
    '司马昭': {
      '镇主': SkillRarity.rare,
      '昭然': SkillRarity.common,
      '篡权': SkillRarity.rare,
      '挟征': SkillRarity.rare,
      '弑龙': SkillRarity.common,
      '推弑': SkillRarity.common,
      '筹伐': SkillRarity.common,
      '成务': SkillRarity.common,
      '朽政': SkillRarity.common,
      '掌政': SkillRarity.rare,
      '谦吞': SkillRarity.rare,
      '怠攻': SkillRarity.rare,
      '昭心': SkillRarity.common,
    },
  };

  /// 地主专属锁定技（谋曹仁/谋关羽等也可能出现，按技能名兜底）——全库唯一的史诗例外。
  static const Map<String, SkillRarity> _bySkill = {
    '飞扬': SkillRarity.epic,
    '跋扈': SkillRarity.epic,
  };

  /// 查询某武将某技能的品阶；未配置按普通。
  static SkillRarity of(String heroName, String skillName) {
    final byHero = _byHero[heroName.trim()];
    final r = byHero?[skillName.trim()];
    if (r != null) return r;
    return _bySkill[skillName.trim()] ?? SkillRarity.common;
  }
}
