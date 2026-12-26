import 'package:flutter/material.dart';

class HeroSkillModel {
  final String name;
  final String type;
  final String desc;

  HeroSkillModel({required this.name, required this.type, required this.desc});

  bool get isActive => type == 'ACTIVE';
}

/// 服务端下发的武将资料：`名字#势力#体力#扩展包#技能1~技能2`
class HeroModel {
  final String name;
  final String force;
  final int hp;
  final String pack;
  final List<HeroSkillModel> skills;

  /// 可选显示文本（如 `？/？`）。服务端在 HERO_LIST 的武将 token 末尾以
  /// `#HPTEXT:？/？` 下发；为空时按 [hp] 显示。
  final String? hpLabel;

  /// 开局初始护盾（护甲）数：>0 时在选将/图鉴界面展示。
  final int initialShield;

  /// 配置型自制武将的强度档位（来自服务端/本地配置的 `tier`，如 BOSS/S/A/B/C）。
  /// 为 null 时按 [HeroTiers.overrides] 与扩展包规则推断。
  final String? tierTag;

  /// 配置型自制武将的立绘（`#PORTRAIT:` 或本地 `custom_heroes.json` 的 `portrait`）。
  /// 可为 assets 路径、assets/heroes 下的 id，或磁盘绝对路径。
  final String? customPortrait;

  /// 配置型自制武将可选挂载的牌堆扩展包标识（`#DECKPACK:`，预留）。
  final String? deckPack;

  HeroModel({
    required this.name,
    required this.force,
    required this.hp,
    required this.pack,
    required this.skills,
    this.hpLabel,
    this.initialShield = 0,
    this.tierTag,
    this.customPortrait,
    this.deckPack,
  });

  /// 体力显示文本：有特殊文案（非满血/动态血量）用文案，否则用整数体力。
  String get hpDisplay => (hpLabel != null && hpLabel!.isNotEmpty) ? hpLabel! : '$hp';

  /// 体力是否为特殊显示（`？/？`）。
  bool get hasSpecialHp => hpLabel != null && hpLabel!.isNotEmpty;

  /// 技能片段头部：`技能名:类型:`（类型只可能是 PASSIVE / ACTIVE / TRIGGER）。
  /// 服务端用 `~` 连接技能，但技能描述里也可能出现 `~`（如“0~2”），因此只有在
  /// 片段开头符合该结构时才视为新技能，其余片段拼回上一个技能的描述。
  static final RegExp _skillSegmentHead =
      RegExp(r'^[^:~]{1,24}:(PASSIVE|ACTIVE|TRIGGER):', caseSensitive: false);

  static HeroModel? parse(String token) {
    final p = token.split('#');
    if (p.length < 5) return null;
    final skills = <HeroSkillModel>[];
    if (p[4].trim().isNotEmpty) {
      final List<List<String>> groups = <List<String>>[];
      for (final String chunk in p[4].split('~')) {
        if (_skillSegmentHead.hasMatch(chunk.trim())) {
          groups.add(<String>[chunk]);
        } else if (groups.isNotEmpty) {
          groups.last.add(chunk);
        } else if (chunk.trim().isNotEmpty) {
          groups.add(<String>[chunk]);
        }
      }
      for (final List<String> group in groups) {
        final s = group.join('~');
        final sp = s.split(':');
        if (sp.isEmpty || sp[0].trim().isEmpty) continue;
        skills.add(HeroSkillModel(
          name: sp[0].trim(),
          type: sp.length > 1 ? sp[1].trim() : 'PASSIVE',
          desc: sp.length > 2 ? sp.sublist(2).join(':') : '',
        ));
      }
    }
    // token 末尾可选元数据（旧服务端不下发时保持默认值）：
    //   #QUN            双势力第二势力 key（忽略）
    //   #HPTEXT:？/？   体力显示文本
    //   #SHIELD:1       初始护盾（护甲）数
    //   #TIER:S         配置型自制武将的强度档位
    //   #PORTRAIT:xxx   配置型自制武将的立绘（路径或 id）
    //   #DECKPACK:xxx   配置型自制武将挂载的牌堆扩展包（预留）
    String? hpLabel;
    int initialShield = 0;
    String? tierTag;
    String? customPortrait;
    String? deckPack;
    for (int i = 5; i < p.length; i++) {
      final extra = p[i].trim();
      if (extra.startsWith('HPTEXT:')) {
        final v = extra.substring('HPTEXT:'.length).trim();
        if (v.isNotEmpty) hpLabel = v;
      } else if (extra.startsWith('SHIELD:')) {
        initialShield = int.tryParse(extra.substring('SHIELD:'.length).trim()) ?? 0;
        if (initialShield < 0) initialShield = 0;
      } else if (extra.startsWith('TIER:')) {
        final v = extra.substring('TIER:'.length).trim();
        if (v.isNotEmpty) tierTag = v;
      } else if (extra.startsWith('PORTRAIT:')) {
        final v = extra.substring('PORTRAIT:'.length).trim();
        if (v.isNotEmpty) customPortrait = v;
      } else if (extra.startsWith('DECKPACK:')) {
        final v = extra.substring('DECKPACK:'.length).trim();
        if (v.isNotEmpty) deckPack = v;
      }
    }
    return HeroModel(
      name: p[0],
      force: p[1],
      hp: int.tryParse(p[2]) ?? 4,
      pack: p[3],
      skills: skills,
      hpLabel: hpLabel,
      initialShield: initialShield,
      tierTag: tierTag,
      customPortrait: customPortrait,
      deckPack: deckPack,
    );
  }

  static List<HeroModel> parseAll(String raw) {
    if (raw.trim().isEmpty) return [];
    return raw
        .split(';')
        .map((t) => HeroModel.parse(t.trim()))
        .whereType<HeroModel>()
        .toList();
  }

  static Color forceColor(String force) {
    switch (force) {
      case '魏':
        return const Color(0xFF4A90D9);
      case '蜀':
        return const Color(0xFFD9534F);
      case '吴':
        return const Color(0xFF3CB371);
      case '群':
        return const Color(0xFFB0883E);
      case '神':
        return const Color(0xFF9B59B6);
      default:
        return const Color(0xFF7A7A7A);
    }
  }

  Color get color => forceColor(force);

  bool get isMou => pack.startsWith('谋攻篇');
}

/// 全局武将池缓存：HERO_LIST 只在进房时下发一次，
/// 缓存后即使切换到对局/回到房间也不用重新请求。
class HeroCatalog {
  static final HeroCatalog instance = HeroCatalog._();
  HeroCatalog._();

  List<HeroModel> heroes = const [];

  /// 服务端 HERO_LIST 最近一次下发的武将（用于与本地 custom_heroes.json 合并）。
  List<HeroModel> _serverHeroes = const [];

  /// 本地 custom_heroes.json 配置的纯数据武将（服务端未下发时也会出现在图鉴/选将中）。
  final List<HeroModel> _customHeroes = <HeroModel>[];

  void update(String raw) {
    final list = HeroModel.parseAll(raw);
    if (list.isNotEmpty) _serverHeroes = list;
    _rebuildMerged();
  }

  /// 由 CustomHeroConfigLoader 在启动/刷新配置时写入；与服务端武将按名字去重合并
  /// （同名时以服务端下发的数据为准，避免配置不一致覆盖服务器字段）。
  void setCustomHeroes(List<HeroModel> list) {
    _customHeroes
      ..clear()
      ..addAll(list);
    _rebuildMerged();
  }

  List<HeroModel> get customHeroes => List<HeroModel>.unmodifiable(_customHeroes);

  void _rebuildMerged() {
    final seen = <String>{for (final h in _serverHeroes) h.name};
    final merged = <HeroModel>[..._serverHeroes];
    for (final c in _customHeroes) {
      if (seen.add(c.name)) merged.add(c);
    }
    heroes = merged;
  }

  HeroModel? byName(String name) {
    for (final h in heroes) {
      if (h.name == name) return h;
    }
    return null;
  }
}
