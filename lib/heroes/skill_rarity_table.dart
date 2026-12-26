import '../models/skill_rarity.dart';
import '../services/admin_config_store.dart';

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
    '杨彪': {
      '昭汉': SkillRarity.rare,
      '让节': SkillRarity.rare,
      '义争': SkillRarity.rare,
    },
    '文鸯': {
      '却敌': SkillRarity.rare,
      '仇决': SkillRarity.common,
      '椎锋': SkillRarity.rare,
      '冲坚': SkillRarity.rare,
    },
    '刘焉': {
      '图射': SkillRarity.rare,
      '立牧': SkillRarity.rare,
    },
    '星黄忠': {
      '势敌': SkillRarity.rare,
      '义释': SkillRarity.rare,
      '骑射': SkillRarity.rare,
    },
    '神甘宁': {
      '魄袭': SkillRarity.rare,
      '劫营': SkillRarity.rare,
    },
    '花鬘': {
      '象阵': SkillRarity.rare,
      '芳踪': SkillRarity.rare,
      '嬉战': SkillRarity.rare,
    },
    '谋陈宫': {
      '明策': SkillRarity.rare,
      '智迟': SkillRarity.common,
    },
    '谋于禁': {
      '狭援': SkillRarity.rare,
      '节钺': SkillRarity.common,
    },
    '刘备': {'仁德': SkillRarity.rare, '激将': SkillRarity.rare},
    '曹操': {'奸雄': SkillRarity.rare, '护驾': SkillRarity.rare},
    '孙权': {'制衡': SkillRarity.rare, '救援': SkillRarity.common},
    '周处': {'乡害': SkillRarity.rare, '除害': SkillRarity.rare},
    '谋袁绍': {'乱击': SkillRarity.rare, '血裔': SkillRarity.rare},
    '谋吕布': {'无双': SkillRarity.rare, '利驭': SkillRarity.rare},
    '谋华雄': {'耀武': SkillRarity.rare, '扬威': SkillRarity.rare},
    '谋田豫': {'震袭': SkillRarity.rare, '扬师': SkillRarity.rare},
    '谋周瑜': {'英姿': SkillRarity.common, '反间': SkillRarity.rare},
    '谋贾诩': {'完杀': SkillRarity.rare, '乱武': SkillRarity.rare, '帷幕': SkillRarity.rare},
    '谋张角': {'雷击': SkillRarity.rare, '鬼道': SkillRarity.rare, '黄天': SkillRarity.rare},
    '界曹操': {'奸雄': SkillRarity.rare, '护驾': SkillRarity.rare},
    '神吕蒙': {'涉猎': SkillRarity.rare, '攻心': SkillRarity.rare},
    '神太史慈': {'笃烈': SkillRarity.rare, '破围': SkillRarity.rare, '神著': SkillRarity.rare},
    '神孙策': {'英霸': SkillRarity.rare, '覆海': SkillRarity.rare, '冯河': SkillRarity.common},
    '麴义': {'伏骑': SkillRarity.rare, '骄恣': SkillRarity.rare},
    '神陆逊': {'军略': SkillRarity.common, '摧克': SkillRarity.rare, '绽火': SkillRarity.rare},
    '武·陆逊': {'雄略': SkillRarity.rare, '英才': SkillRarity.common, '奋怨': SkillRarity.rare},
    '武·皇甫嵩': {'朝镇': SkillRarity.rare, '连捷': SkillRarity.rare, '将贤': SkillRarity.rare},
    '武·张飞': {'恣胜': SkillRarity.rare, '显略': SkillRarity.rare, '豪贤': SkillRarity.rare},
    '武·关羽': {'绝武': SkillRarity.rare, '武佑': SkillRarity.rare, '义贤': SkillRarity.rare},
    '武·陆抗': {'审断': SkillRarity.rare, '克构': SkillRarity.rare, '砥贤': SkillRarity.rare},
    '武·诸葛亮': {'尽瘁': SkillRarity.rare, '情势': SkillRarity.rare, '智哲': SkillRarity.rare},
    '势·邓艾': {'屯田': SkillRarity.rare, '凿险': SkillRarity.rare, '急袭': SkillRarity.rare},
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

  /// 配置型自制武将的品阶（来自 custom_heroes.json / 服务端数据）。
  static final Map<String, Map<String, SkillRarity>> _customByHero = {};

  /// 登记/刷新某位配置型武将的技能品阶表（由 CustomHeroConfigLoader 调用）。
  static void registerCustomRarities(String heroName, Map<String, SkillRarity> rarities) {
    _customByHero[heroName.trim()] = <String, SkillRarity>{
      for (final e in rarities.entries) e.key.trim(): e.value,
    };
  }

  /// 清空配置型武将品阶表（重新加载 custom_heroes.json 前调用）。
  static void clearCustomRarities() => _customByHero.clear();

  /// 查询某武将某技能的品阶；未配置按普通。
  ///
  /// 管理员在管理面板保存的技能品阶是**唯一权威值**：只要 `AdminConfigStore`
  /// 里有该技能的持久化覆盖（本地缓存 / 服务端同步），这里无条件优先返回它，
  /// 不再回退代码静态常量。其次读取配置型自制武将的品阶；最后才读静态表。
  static SkillRarity of(String heroName, String skillName) {
    final override = AdminConfigStore.instance.rarityOf(skillName);
    if (override != null) return override;
    final custom = _customByHero[heroName.trim()]?[skillName.trim()];
    if (custom != null) return custom;
    final byHero = _byHero[heroName.trim()];
    final r = byHero?[skillName.trim()];
    if (r != null) return r;
    return _bySkill[skillName.trim()] ?? SkillRarity.common;
  }
}
