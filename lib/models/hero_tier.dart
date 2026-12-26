import 'hero_model.dart';

/// 武将强度分级（图鉴按此分档，而不是按扩展包）。
///
/// 目前只有标准包与谋攻篇，所以：
/// - 标准包（标将）→ 废物
/// - 谋攻篇（谋将）→ 弱
/// 后续要加自制武将 / BOSS 武将时，只需要在 [overrides] 里登记，
/// 或者把新包的默认档位加到 [_packTier] 里即可。
enum HeroTier {
  boss('BOSS', '神将', 0xFFE53935),
  strong('S', '强', 0xFFFF7043),
  medium('A', '中', 0xFFFFC107),
  weak('B', '弱', 0xFF66BB6A),
  trash('C', '废物', 0xFF90A4AE);

  const HeroTier(this.tag, this.label, this.colorValue);

  /// 卡片角标里的短标签
  final String tag;

  /// 中文档位名
  final String label;

  final int colorValue;
}

class HeroTiers {
  HeroTiers._();

  /// 手工登记（优先级最高）：自制武将、BOSS 武将都放这里
  ///
  /// 口径：全库图鉴强度一律「弱」及以下，不允许出现「中」及以上。
  static final Map<String, HeroTier> overrides = <String, HeroTier>{
    // 神荀彧（始计篇-智包）：强度偏弱，图鉴按「弱」展示（技能不做改动）
    '神荀彧': HeroTier.weak,
    // 傅佥（一将成名）：图鉴按「弱」展示
    '傅佥': HeroTier.weak,
    // 界徐盛（界限突破）：图鉴按「弱」展示
    '界徐盛': HeroTier.weak,
    // 公孙康（一将成名）：图鉴按「弱」展示
    '公孙康': HeroTier.weak,
    // 曹髦 / 裴秀（一将成名）：图鉴按「弱」展示
    '曹髦': HeroTier.weak,
    '裴秀': HeroTier.weak,
    // 神鲁肃 / 司马师：图鉴按「弱」展示
    '神鲁肃': HeroTier.weak,
    '司马师': HeroTier.weak,
    // 十常侍：图鉴按「弱」展示
    '十常侍': HeroTier.weak,
    // 谋甄姬 / 谋大乔：图鉴按「弱」展示
    '谋甄姬': HeroTier.weak,
    '谋大乔': HeroTier.weak,
    // 杨彪 / 文鸯 / 刘焉 / 星黄忠 / 神甘宁：图鉴按「弱」展示
    '杨彪': HeroTier.weak,
    '文鸯': HeroTier.weak,
    '刘焉': HeroTier.weak,
    '星黄忠': HeroTier.weak,
    '神甘宁': HeroTier.weak,
    // 花鬘：图鉴按「弱」展示
    '花鬘': HeroTier.weak,
    // 刘备 / 曹操 / 孙权 / 周处……谋张角（标准与谋攻篇 12 将）：图鉴按「弱」展示
    '刘备': HeroTier.weak,
    '曹操': HeroTier.weak,
    '孙权': HeroTier.weak,
    '周处': HeroTier.weak,
    '谋袁绍': HeroTier.weak,
    '谋吕布': HeroTier.weak,
    '谋华雄': HeroTier.weak,
    '谋田豫': HeroTier.weak,
    '谋周瑜': HeroTier.weak,
    '谋贾诩': HeroTier.weak,
    '谋张角': HeroTier.weak,
    '界曹操': HeroTier.weak,
    '神吕蒙': HeroTier.weak,
    '神太史慈': HeroTier.weak,
    '神孙策': HeroTier.weak,
    '麴义': HeroTier.weak,
    '神陆逊': HeroTier.weak,
    // 武·陆逊：强度档位统一为「中」
    '武·陆逊': HeroTier.medium,
    '武·皇甫嵩': HeroTier.medium,
    '武·张飞': HeroTier.medium,
    '武·关羽': HeroTier.medium,
    '武·陆抗': HeroTier.medium,
    '武·诸葛亮': HeroTier.medium,
    '势·邓艾': HeroTier.medium,
  };

  /// 扩展包 → 默认档位
  static final Map<String, HeroTier> _packTier = <String, HeroTier>{
    '标准': HeroTier.trash,
    '谋攻篇': HeroTier.weak,
  };

  /// 宽松解析档位（tag / 中文档位名 / 常见别名；无法识别返回 null）。
  /// 供服务端 `#TIER:` 与本地 `custom_heroes.json` 的 `tier` 字段使用。
  static HeroTier? parseTag(String? raw) {
    if (raw == null) return null;
    final s = raw.trim();
    if (s.isEmpty) return null;
    final upper = s.toUpperCase();
    for (final t in HeroTier.values) {
      if (t.tag.toUpperCase() == upper || t.name.toUpperCase() == upper || t.label == s) {
        return t;
      }
    }
    switch (s) {
      case '神':
      case '最强':
        return HeroTier.boss;
      case '强力':
      case '强势':
        return HeroTier.strong;
      case '中等':
      case '普通':
        return HeroTier.medium;
      case '偏弱':
      case '弱将':
        return HeroTier.weak;
      case '垫底':
      case '最弱':
        return HeroTier.trash;
      default:
        return null;
    }
  }

  static HeroTier of(HeroModel hero) {
    final manual = overrides[hero.name];
    if (manual != null) return manual;
    // 配置型自制武将：服务端 #TIER: / 本地 custom_heroes.json 的 tier 优先于扩展包推断
    final configured = parseTag(hero.tierTag);
    if (configured != null) return configured;
    for (final entry in _packTier.entries) {
      if (hero.pack.startsWith(entry.key)) return entry.value;
    }
    // 未知扩展包（未来的自制/BOSS 包）也按「弱」处理：图鉴强度红线是不高于「弱」
    return HeroTier.weak;
  }

  /// 图鉴优先展示的高档位在前
  static const List<HeroTier> displayOrder = <HeroTier>[
    HeroTier.boss,
    HeroTier.strong,
    HeroTier.medium,
    HeroTier.weak,
    HeroTier.trash,
  ];
}
