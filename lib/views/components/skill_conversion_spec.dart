// 通用技能转化框架（ConversionSpec）
//
// 目标：废除各武将零散写死的转化判断。每个转化技能只声明三件事——
//   ① sourceFilter（可用源牌）
//   ② declaredOptions（可声明牌列表）
//   ③ ignoreUsageLimit（是否豁免出杀 / 饮酒次数限制）
// 其余（多选项弹古风面板 vs 单选项贴淡黄铭牌、手牌过滤、目标选择、服务端校验）
// 全部由这一套引擎驱动。
//
// 服务端对应实现：com.threekingdom.engine.convert.ConversionSpec + ConversionRegistry，
// 协议键保持一致：WUSHENG（谋关羽·武圣）/ LONGDAN（谋赵云·龙胆）/ LIEGONG（谋黄忠·烈弓）。
//
// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables

import '../../models/card_catalog.dart';
import '../../models/card_model.dart';
import '../../models/target_rules.dart';

/// 基本牌类型键（【龙胆】的源牌与声明牌都必须是基本牌）。
const Set<String> kBasicTypeKeys = <String>{
  'SHA',
  'FIRE_SHA',
  'THUNDER_SHA',
  'SHAN',
  'TAO',
  'JIU',
};

/// 杀类类型键。
const Set<String> kShaTypeKeys = <String>{'SHA', 'FIRE_SHA', 'THUNDER_SHA'};

/// 全局禁令：任何技能都不得把牌转化为这些牌型，只能使用牌堆中的实体牌。
/// 【奇正相生】硬编码禁止进入任何转化候选列表（即使场上存在【神荀彧】也不允许转化）。
const Set<String> kConversionBannedTypeKeys = <String>{'QI_ZHENG_XIANG_SHENG'};

bool isShaTypeKey(String typeKey) => kShaTypeKeys.contains(typeKey.toUpperCase());

bool isBasicTypeKey(String typeKey) => kBasicTypeKeys.contains(typeKey.toUpperCase());

/// 转化的「是否需要指定目标」唯一判定。
///
/// 【閃】【桃】【酒】【無懈可擊】都是无目标牌：点选源牌后直接亮起【确定】打出 / 使用，
/// 绝不再进入「选择目标」状态（不拉红色目标线）。这是客户端与服务端共用的唯一口径，
/// 之前【谋赵云】响应求【闪】后仍然拉红线，就是因为各处各写了一套判断。
bool conversionTypeNeedsTarget(String typeKey) {
  // 统一口径：与服务端目标规则（target_rules.dart 的 cardNeedsTarget）一致。
  // 除【闪】【桃】【酒】【无懈可击】外，无中生有 / 南蛮入侵 / 万箭齐发 / 桃园结义 /
  // 五谷丰登 等无目标锦囊同样不需要选目标（不漏判为「需要目标」而多弹选目标态）。
  return cardNeedsTarget(typeKey.toUpperCase());
}

/// 一次转化中「可声明」的一个牌型。
class ConversionOption {
  const ConversionOption({
    required this.label,
    required this.typeKey,
    this.selfUse = false,
    this.consumesSha = false,
    this.consumesWine = false,
  });

  /// 展示名（手牌铭牌 / 古风面板 / 提示文案）：殺 / 雷殺 / 火殺 / 閃 / 桃 / 酒
  final String label;

  /// 协议键：SHA / THUNDER_SHA / FIRE_SHA / SHAN / TAO / JIU
  final String typeKey;

  /// 自用牌（桃 / 酒）：目标恒为自己，不进入选目标流程。
  final bool selfUse;

  /// 占用本回合【杀】的使用次数。
  final bool consumesSha;

  /// 占用本回合【酒】的使用次数。
  final bool consumesWine;

  bool get needsTarget => !selfUse && conversionTypeNeedsTarget(typeKey);

  bool get isShaLike => kShaTypeKeys.contains(typeKey.toUpperCase());

  @override
  String toString() => '$label($typeKey)';
}

/// 转化判定所需的当前局面（由 GameRoomScreen 组装，服务端同名字段一一对应）。
class ConversionState {
  const ConversionState({
    this.responding = false,
    this.shaUsable = true,
    this.wineUsed = false,
    this.upgraded = false,
    this.charge = 0,
    this.responseKey = '',
    this.usageLimitExempt = false,
  });

  /// 当前是「打出」响应（求闪 / 求杀 / 濒死求桃）：不计入使用次数。
  final bool responding;

  /// 本回合【杀】次数是否还有（服务端 SHAOK）。
  final bool shaUsable;

  /// 本回合【酒】是否已用（服务端 WINEUSED）。
  final bool wineUsed;

  /// 【龙胆】是否处于【积著】强化期（基本牌 → 任意基本牌）。
  final bool upgraded;

  /// 【蓄力点】当前点数。
  final int charge;

  /// 响应期服务端要求的牌型：SHA / SHAN / TAO / ''（主动出牌阶段）。
  final String responseKey;

  /// 技能当前的次数豁免是否生效（谋关羽：已锁定目标且对其出杀未满 3 张）。
  final bool usageLimitExempt;

  ConversionState copyWith({
    bool? responding,
    bool? shaUsable,
    bool? wineUsed,
    bool? upgraded,
    int? charge,
    String? responseKey,
    bool? usageLimitExempt,
  }) {
    return ConversionState(
      responding: responding ?? this.responding,
      shaUsable: shaUsable ?? this.shaUsable,
      wineUsed: wineUsed ?? this.wineUsed,
      upgraded: upgraded ?? this.upgraded,
      charge: charge ?? this.charge,
      responseKey: responseKey ?? this.responseKey,
      usageLimitExempt: usageLimitExempt ?? this.usageLimitExempt,
    );
  }
}

/// 统一转化规范：一个转化技能 = 源牌过滤 + 可声明牌 + 次数豁免。
abstract class ConversionSpec {
  const ConversionSpec();

  /// 协议键（客户端 USE_SKILL_CONVERT 首段 / 服务端 ConversionRegistry 键）。
  String get skillKey;

  /// 展示名（武圣 / 龙胆 / 烈弓）。
  String get skillName;

  /// 被动常驻转化（烈弓①：无武器时【雷杀】/【火杀】按普通【杀】结算）：没有声明面板。
  bool get passive => false;

  /// 该技能是否具备「豁免出杀 / 饮酒次数限制」的能力（是否生效见 [ConversionState.usageLimitExempt]）。
  bool get ignoreUsageLimit => false;

  /// sourceFilter：这张手牌能否作为本次转化的源牌。
  bool acceptsSource(CardModel card, ConversionState st);

  /// 这张源牌能否转化成本次声明的牌型（服务端 canConvert 的客户端镜像）。
  bool canConvert(CardModel card, ConversionOption declared, ConversionState st) =>
      !kConversionBannedTypeKeys.contains(declared.typeKey.toUpperCase()) &&
      acceptsSource(card, st);

  /// declaredOptions：当前局面下可声明的牌型（≥2 弹古风面板，唯一则直接贴铭牌）。
  List<ConversionOption> declaredOptions(ConversionState st);

  /// 该声明牌型当前是否被次数限制锁住（true = 置灰不可选）。
  bool locked(ConversionOption option, ConversionState st) {
    // 响应期「打出」不计入使用次数，永不锁定。
    if (st.responding) return false;
    if (option.consumesWine && st.wineUsed) return true;
    if (option.consumesSha && !st.shaUsable) {
      // 【武圣②】已锁定目标且对其出杀未满 3 张 → 豁免次数锁定（此前灰化的 Bug 根因）
      if (ignoreUsageLimit && st.usageLimitExempt) return false;
      return true;
    }
    return false;
  }

  ConversionOption? optionOfLabel(String label, ConversionState st) {
    for (final o in declaredOptions(st)) {
      if (o.label == label) return o;
    }
    return null;
  }

  ConversionOption? optionOfTypeKey(String typeKey, ConversionState st) {
    final key = typeKey.toUpperCase();
    for (final o in declaredOptions(st)) {
      if (o.typeKey.toUpperCase() == key) return o;
    }
    return null;
  }

  bool lockedLabel(String label, ConversionState st) {
    final o = optionOfLabel(label, st);
    if (o == null) return false;
    return locked(o, st);
  }

  /// 当前下标对应的声明项；被锁住时回落到第一个可用项（全锁则原样返回）。
  ConversionOption? optionAt(int index, ConversionState st) {
    final opts = declaredOptions(st);
    if (opts.isEmpty) return null;
    final i = index.clamp(0, opts.length - 1);
    if (!locked(opts[i], st)) return opts[i];
    for (final o in opts) {
      if (!locked(o, st)) return o;
    }
    return opts[i];
  }
}

/// 【谋关羽 · 武圣】：任意手牌当【殺】/【雷殺】/【火殺】。
/// 武圣②：锁定目标后对其出杀无次数限制（未满 3 张前）。
class WuShengSpec extends ConversionSpec {
  const WuShengSpec();

  static const List<ConversionOption> _options = <ConversionOption>[
    ConversionOption(label: '殺', typeKey: 'SHA', consumesSha: true),
    ConversionOption(label: '雷殺', typeKey: 'THUNDER_SHA', consumesSha: true),
    ConversionOption(label: '火殺', typeKey: 'FIRE_SHA', consumesSha: true),
  ];

  @override
  String get skillKey => 'WUSHENG';

  @override
  String get skillName => '武圣';

  @override
  bool get ignoreUsageLimit => true;

  @override
  bool acceptsSource(CardModel card, ConversionState st) => true;

  @override
  List<ConversionOption> declaredOptions(ConversionState st) => _options;
}

/// 【谋赵云 · 龙胆】：基本牌互转。
/// 常规：閃→殺（出牌阶段）/ 殺→閃（响应求闪）；【积著】强化后：任意基本牌 → 任意基本牌。
class LongDanSpec extends ConversionSpec {
  const LongDanSpec();

  static const ConversionOption _sha =
      ConversionOption(label: '殺', typeKey: 'SHA', consumesSha: true);
  static const ConversionOption _thunderSha =
      ConversionOption(label: '雷殺', typeKey: 'THUNDER_SHA', consumesSha: true);
  static const ConversionOption _fireSha =
      ConversionOption(label: '火殺', typeKey: 'FIRE_SHA', consumesSha: true);
  static const ConversionOption _shan =
      ConversionOption(label: '閃', typeKey: 'SHAN');
  static const ConversionOption _tao =
      ConversionOption(label: '桃', typeKey: 'TAO', selfUse: true);
  static const ConversionOption _jiu =
      ConversionOption(label: '酒', typeKey: 'JIU', selfUse: true, consumesWine: true);

  static const List<ConversionOption> _upgraded = <ConversionOption>[
    _sha,
    _thunderSha,
    _fireSha,
    _shan,
    _tao,
    _jiu,
  ];

  @override
  String get skillKey => 'LONGDAN';

  @override
  String get skillName => '龙胆';

  @override
  bool acceptsSource(CardModel card, ConversionState st) =>
      isBasicTypeKey(card.typeKey) && st.charge >= 1;

  /// 与服务端 MouZhaoyunSkillHandler.canConvert 同一口径：
  /// 必须有【龙胆】+ 蓄力点 ≥1 + 双方都是基本牌；
  /// 【积著】强化期任意基本牌 → 任意基本牌；常规期只能 閃→殺 / 殺→閃。
  @override
  bool canConvert(CardModel card, ConversionOption declared, ConversionState st) {
    if (!isBasicTypeKey(card.typeKey)) return false;
    if (st.charge < 1) return false;
    if (st.upgraded) return true;
    final src = card.typeKey.toUpperCase();
    final dst = declared.typeKey.toUpperCase();
    if (src == 'SHAN' && isShaTypeKey(dst)) return true;
    if (isShaTypeKey(src) && dst == 'SHAN') return true;
    return false;
  }

  @override
  List<ConversionOption> declaredOptions(ConversionState st) {
    // 【积著】强化：基本牌 → 任意基本牌（6 选 1）
    if (st.upgraded) return _upgraded;
    // 常规：可声明牌型由「当前询问文案」锁定，不能按源牌反推
    switch (st.responseKey) {
      case 'SHAN':
        return const <ConversionOption>[_shan];
      case 'TAO':
        return const <ConversionOption>[_tao];
      case 'SHA':
        return const <ConversionOption>[_sha];
    }
    // 出牌阶段：閃 → 殺
    return const <ConversionOption>[_sha];
  }
}

/// 【谋黄忠 · 烈弓①】：装备区没有武器时，手牌里的【雷杀】/【火杀】只能当普通【杀】使用或打出。
/// 纯被动转化：没有声明面板，手牌卡面直接贴淡黄「殺」铭牌（与服务端 CardPlayDispatcher 同一判定）。
class LieGongSpec extends ConversionSpec {
  const LieGongSpec();

  @override
  String get skillKey => 'LIEGONG';

  @override
  String get skillName => '烈弓';

  @override
  bool get passive => true;

  @override
  bool acceptsSource(CardModel card, ConversionState st) {
    final key = card.typeKey.toUpperCase();
    return key == 'FIRE_SHA' || key == 'THUNDER_SHA';
  }

  @override
  List<ConversionOption> declaredOptions(ConversionState st) => const <ConversionOption>[];
}

/// 【十常侍 · 滔乱】：出牌阶段限一次，将 1 张手牌当任意一张基本牌或普通锦囊牌使用。
/// 任意 1 张手牌可作源牌；可声明的牌型为 6 张基本牌 + 12 张普通锦囊牌。
class TaoLuanSpec extends ConversionSpec {
  const TaoLuanSpec();

  static const List<ConversionOption> _options = <ConversionOption>[
    ConversionOption(label: '杀', typeKey: 'SHA', consumesSha: true),
    ConversionOption(label: '雷杀', typeKey: 'THUNDER_SHA', consumesSha: true),
    ConversionOption(label: '火杀', typeKey: 'FIRE_SHA', consumesSha: true),
    ConversionOption(label: '闪', typeKey: 'SHAN'),
    ConversionOption(label: '桃', typeKey: 'TAO', selfUse: true),
    ConversionOption(label: '酒', typeKey: 'JIU', selfUse: true, consumesWine: true),
    ConversionOption(label: '过河拆桥', typeKey: 'GUO_HE_CHAI_QIAO'),
    ConversionOption(label: '顺手牵羊', typeKey: 'SHUN_SHOU_QIAN_YANG'),
    ConversionOption(label: '无中生有', typeKey: 'WU_ZHONG_SHENG_YOU'),
    ConversionOption(label: '决斗', typeKey: 'DUEL'),
    ConversionOption(label: '无懈可击', typeKey: 'WU_XIE_KE_JI'),
    ConversionOption(label: '南蛮入侵', typeKey: 'NAN_MAN_RU_QIN'),
    ConversionOption(label: '万箭齐发', typeKey: 'WAN_JIAN_QI_FA'),
    ConversionOption(label: '桃园结义', typeKey: 'TAO_YUAN_JIE_YI'),
    ConversionOption(label: '五谷丰登', typeKey: 'WU_GU_FENG_DENG'),
    ConversionOption(label: '火攻', typeKey: 'HUO_GONG'),
    ConversionOption(label: '铁索连环', typeKey: 'TIE_SUO_LIAN_HUAN'),
  ];

  @override
  String get skillKey => 'TAOLUAN';

  @override
  String get skillName => '滔乱';

  @override
  bool acceptsSource(CardModel card, ConversionState st) => true;

  @override
  List<ConversionOption> declaredOptions(ConversionState st) => _options;
}

/// 【谋甄姬 · 倾国】：你可以将 1 张黑色手牌当【闪】使用或打出。
class QingGuoSpec extends ConversionSpec {
  const QingGuoSpec();

  static const ConversionOption _shan = ConversionOption(label: '闪', typeKey: 'SHAN');

  @override
  String get skillKey => 'QINGGUO';

  @override
  String get skillName => '倾国';

  @override
  bool acceptsSource(CardModel card, ConversionState st) {
    final s = card.suitKey.toUpperCase();
    return s == 'SPADE' || s == 'CLUB';
  }

  @override
  List<ConversionOption> declaredOptions(ConversionState st) =>
      const <ConversionOption>[_shan];
}

/// 【谋大乔 · 国色】：你可以将 1 张 ♦ 牌当【乐不思蜀】使用。
/// （另一种用法「弃置场上的 1 张【乐不思蜀】」由技能入口单独选择，不走转化声明。）
class GuoSeSpec extends ConversionSpec {
  const GuoSeSpec();

  static const ConversionOption _le =
      ConversionOption(label: '乐不思蜀', typeKey: 'LE_BU_SI_SHU');

  @override
  String get skillKey => 'GUOSE';

  @override
  String get skillName => '国色';

  @override
  bool acceptsSource(CardModel card, ConversionState st) =>
      card.suitKey.toUpperCase() == 'DIAMOND';

  @override
  List<ConversionOption> declaredOptions(ConversionState st) =>
      const <ConversionOption>[_le];
}

/// 【文鸯 · 冲坚】：你可以将一张装备牌当【酒】或无距离限制且无视防具的任意一种【杀】使用。
class ChongJianSpec extends ConversionSpec {
  const ChongJianSpec();

  static const ConversionOption _jiu = ConversionOption(
      label: '酒', typeKey: 'JIU', selfUse: true, consumesWine: true);
  static const ConversionOption _sha = ConversionOption(
      label: '杀', typeKey: 'SHA', consumesSha: true);
  static const ConversionOption _thunderSha = ConversionOption(
      label: '雷杀', typeKey: 'THUNDER_SHA', consumesSha: true);
  static const ConversionOption _fireSha = ConversionOption(
      label: '火杀', typeKey: 'FIRE_SHA', consumesSha: true);

  @override
  String get skillKey => 'CHONGJIAN';

  @override
  String get skillName => '冲坚';

  @override
  bool acceptsSource(CardModel card, ConversionState st) =>
      CardCatalog.isEquip(card.typeKey.toUpperCase());

  @override
  List<ConversionOption> declaredOptions(ConversionState st) =>
      const <ConversionOption>[_jiu, _sha, _thunderSha, _fireSha];
}

/// 【星黄忠 · 骑射①】：你可以将一张装备牌当【酒】使用。
class QiSheSpec extends ConversionSpec {
  const QiSheSpec();

  static const ConversionOption _jiu = ConversionOption(
      label: '酒', typeKey: 'JIU', selfUse: true, consumesWine: true);

  @override
  String get skillKey => 'QISHE';

  @override
  String get skillName => '骑射';

  @override
  bool acceptsSource(CardModel card, ConversionState st) =>
      CardCatalog.isEquip(card.typeKey.toUpperCase());

  @override
  List<ConversionOption> declaredOptions(ConversionState st) =>
      const <ConversionOption>[_jiu];
}

/// 【刘焉 · 立牧①】：你可以将一张♦牌当【乐不思蜀】对自己使用，并回复 1 点体力。
class LiMuSpec extends ConversionSpec {
  const LiMuSpec();

  static const ConversionOption _le = ConversionOption(
      label: '乐不思蜀', typeKey: 'LE_BU_SI_SHU', selfUse: true);

  @override
  String get skillKey => 'LIMU';

  @override
  String get skillName => '立牧';

  @override
  bool acceptsSource(CardModel card, ConversionState st) =>
      card.suitKey.toUpperCase() == 'DIAMOND';

  @override
  List<ConversionOption> declaredOptions(ConversionState st) =>
      const <ConversionOption>[_le];
}

/// 【十常侍 · 高望 · 妙语】：1~2 张同花色手牌按花色当【桃】/火【杀】/【闪】/【无懈可击】。
/// 声明牌型由选中的源牌花色决定（不弹声明面板），故 declaredOptions 仅提供占位项；
/// 真正可点牌与声明牌型在 game_room_screen 的 `_conversionDeclared` 中按花色推导。
class MiaoYuSpec extends ConversionSpec {
  const MiaoYuSpec();

  @override
  String get skillKey => 'MIAOYU';

  @override
  String get skillName => '妙语';

  @override
  bool acceptsSource(CardModel card, ConversionState st) => true;

  @override
  bool canConvert(CardModel card, ConversionOption declared, ConversionState st) => true;

  @override
  List<ConversionOption> declaredOptions(ConversionState st) =>
      const <ConversionOption>[ConversionOption(label: '桃', typeKey: 'TAO')];
}

/// 【武·关羽 · 绝武】：点数为 2 的牌可当任意伤害牌使用（每种牌名每回合限一次）。
/// 还可转化为专属锦囊【水淹七军】。次数与牌名限制由服务端统一校验。
class JueWuSpec extends ConversionSpec {
  const JueWuSpec();

  static const List<ConversionOption> _options = <ConversionOption>[
    ConversionOption(label: '杀', typeKey: 'SHA', consumesSha: true),
    ConversionOption(label: '雷杀', typeKey: 'THUNDER_SHA', consumesSha: true),
    ConversionOption(label: '火杀', typeKey: 'FIRE_SHA', consumesSha: true),
    ConversionOption(label: '决斗', typeKey: 'DUEL'),
    ConversionOption(label: '火攻', typeKey: 'HUO_GONG'),
    ConversionOption(label: '南蛮入侵', typeKey: 'NAN_MAN_RU_QIN'),
    ConversionOption(label: '万箭齐发', typeKey: 'WAN_JIAN_QI_FA'),
    ConversionOption(label: '水淹七军', typeKey: 'SHUI_YAN_QI_JUN'),
  ];

  @override
  String get skillKey => 'JUEWU';

  @override
  String get skillName => '绝武';

  @override
  bool get ignoreUsageLimit => true;

  @override
  bool acceptsSource(CardModel card, ConversionState st) =>
      card.effectivePointValue == 2;

  @override
  List<ConversionOption> declaredOptions(ConversionState st) => _options;
}

/// 转化规范注册表：技能名 / 协议键 → 规范。
class ConversionRegistry {
  const ConversionRegistry._();

  static const List<ConversionSpec> all = <ConversionSpec>[
    WuShengSpec(),
    LongDanSpec(),
    LieGongSpec(),
    TaoLuanSpec(),
    QingGuoSpec(),
    GuoSeSpec(),
    ChongJianSpec(),
    QiSheSpec(),
    LiMuSpec(),
    MiaoYuSpec(),
    JueWuSpec(),
  ];

  /// 主动转化技能（有声明面板）：武圣 / 龙胆 / 滔乱 / 倾国 / 国色 / 冲坚 / 骑射 / 立牧 / 妙语。
  static const List<String> activeSkillNames = <String>[
    '武圣',
    '龙胆',
    '滔乱',
    '倾国',
    '国色',
    '冲坚',
    '骑射',
    '立牧',
    '妙语',
    '绝武',
  ];

  static ConversionSpec? bySkillName(String? name) {
    if (name == null || name.isEmpty) return null;
    for (final s in all) {
      if (s.skillName == name) return s;
    }
    return null;
  }

  static ConversionSpec? bySkillKey(String? key) {
    if (key == null || key.isEmpty) return null;
    final upper = key.toUpperCase();
    for (final s in all) {
      if (s.skillKey == upper) return s;
    }
    return null;
  }

  /// 该技能名是否属于「主动转化」（需要声明牌型）。
  static bool isActiveConversion(String? name) =>
      name != null && activeSkillNames.contains(name);
}
