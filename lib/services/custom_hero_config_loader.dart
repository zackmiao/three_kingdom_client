import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../heroes/hero_plugin.dart';
import '../heroes/hero_plugins.dart';
import '../heroes/skill_rarity_table.dart';
import '../models/hero_model.dart';
import '../models/hero_tier.dart';
import '../models/skill_rarity.dart';
import '../views/components/hero_portrait.dart';

/// 配置型自制武将（纯数据）读取器 —— v2.0.0 自制武将底座。
///
/// 读取 `config/custom_heroes.json`（与打包资源 `assets/config/custom_heroes.json` 兜底），
/// 把纯数据条目注册进 [HeroCatalog]、[HeroPlugins]、[HeroPortrait]、[SkillRarityTable]，
/// 这样图鉴、选将界面无需任何硬编码就能识别自制武将。
///
/// 优先级：环境变量 `TK_CUSTOM_HEROES` → 当前目录 `config/custom_heroes.json` →
/// 可执行文件同级/上级 `config/custom_heroes.json` →
/// `%APPDATA%/ThreeKingdomsLAN/custom_heroes.json` → 打包内置资源
/// `assets/config/custom_heroes.json`。
///
/// 说明：本读取器只处理「纯数据」条目（技能仅做声明）。需要主动/触发结算逻辑的武将，
/// 仍按 `hero/_template/README.md` 与客户端 `lib/heroes/<id>/` 插件方式接入。
class CustomHeroConfigLoader {
  CustomHeroConfigLoader._();

  static final CustomHeroConfigLoader instance = CustomHeroConfigLoader._();

  static const String assetPath = 'assets/config/custom_heroes.json';

  /// 最近一次成功读取的来源（文件路径或 `asset:assets/config/custom_heroes.json`）。
  String? source;

  List<HeroModel> _customHeroes = const [];

  List<HeroModel> get customHeroes => _customHeroes;

  /// 启动时调用（main.dart）。可重复调用以重新读取配置。
  Future<void> load() async {
    String? text;
    source = null;
    for (final String candidate in _candidatePaths()) {
      try {
        final file = File(candidate);
        if (!file.existsSync()) continue;
        text = await file.readAsString();
        source = file.path;
        break;
      } catch (e) {
        debugPrint('[自制武将] 读取配置失败 $candidate: $e');
      }
    }
    if (text == null) {
      try {
        text = await rootBundle.loadString(assetPath);
        source = 'asset:$assetPath';
      } catch (_) {
        text = null;
      }
    }
    if (text == null) {
      _apply(const <dynamic>[]);
      return;
    }
    _parseAndApply(text);
  }

  /// 测试用：直接从指定文件读取并应用配置（不污染真实配置优先级）。
  @visibleForTesting
  Future<void> loadFromFile(File file) async {
    try {
      final String text = await file.readAsString();
      source = file.path;
      _parseAndApply(text);
    } catch (e) {
      debugPrint('[自制武将] 配置解析失败（${file.path}）: $e');
      _apply(const <dynamic>[]);
    }
  }

  void _parseAndApply(String text) {
    try {
      final dynamic decoded = jsonDecode(text);
      final List<dynamic> rows;
      if (decoded is List) {
        rows = decoded;
      } else if (decoded is Map && decoded['heroes'] is List) {
        rows = decoded['heroes'] as List<dynamic>;
      } else {
        rows = const <dynamic>[];
      }
      _apply(rows);
      if (rows.isNotEmpty) {
        final String src = source ?? '配置';
        final int count = _customHeroes.length;
        debugPrint('[自制武将] 已从 $src 加载 $count 位配置型武将');
      }
    } catch (e) {
      debugPrint('[自制武将] 配置解析失败（$source）: $e');
      _apply(const <dynamic>[]);
    }
  }

  List<String> _candidatePaths() {
    final List<String> out = <String>[];
    final String? env = Platform.environment['TK_CUSTOM_HEROES'];
    if (env != null && env.trim().isNotEmpty) out.add(env.trim());
    final String sep = Platform.pathSeparator;
    out.add('config${sep}custom_heroes.json');
    try {
      final String exeDir = File(Platform.resolvedExecutable).parent.path;
      out.add('$exeDir${sep}config${sep}custom_heroes.json');
      final String parentDir = File(exeDir).parent.path;
      out.add('$parentDir${sep}config${sep}custom_heroes.json');
    } catch (_) {
    }
    final String? appData = Platform.environment['APPDATA'] ?? Platform.environment['HOME'];
    if (appData != null && appData.trim().isNotEmpty) {
      out.add('$appData${sep}ThreeKingdomsLAN${sep}custom_heroes.json');
    }
    return out;
  }

  void _apply(List<dynamic> rows) {
    final List<HeroModel> heroes = <HeroModel>[];
    SkillRarityTable.clearCustomRarities();
    HeroPortrait.clearCustomPortraits();

    for (final dynamic raw in rows) {
      if (raw is! Map) continue;
      final String name = _str(raw['name']);
      if (name.isEmpty) continue;

      final int maxHpRaw = _int(raw['maxHp'], 4);
      final int maxHp = maxHpRaw <= 0 ? 4 : maxHpRaw;
      final int initialHpRaw = _int(raw['hp'], maxHp);
      final int initialHp = initialHpRaw.clamp(0, maxHp);
      final int armor = _int(raw['initialArmor'] ?? raw['initialShield'], 0).clamp(0, 5);
      final String force = _forceCn(_str(raw['force']));
      final String? tierTag = HeroTiers.parseTag(_str(raw['tier']))?.tag;
      final String portrait = _str(raw['portrait']);
      final String deckPack = _str(raw['deckPack']);

      final List<HeroSkillModel> skills = <HeroSkillModel>[];
      final Map<String, SkillRarity> rarities = <String, SkillRarity>{};
      final List<String> skillNames = <String>[];
      final dynamic rawSkills = raw['skills'];
      if (rawSkills is List) {
        final Set<String> seen = <String>{};
        for (final dynamic sr in rawSkills) {
          String sname;
          String stype = 'PASSIVE';
          String sdesc = '';
          SkillRarity rarity = SkillRarity.common;
          if (sr is Map) {
            sname = _str(sr['name']);
            stype = _skillType(_str(sr['type']));
            sdesc = _str(sr['description'] ?? sr['desc']);
            rarity = SkillRarity.parse(_str(sr['rarity']));
          } else if (sr is String) {
            sname = sr.trim();
          } else {
            continue;
          }
          if (sname.isEmpty || !seen.add(sname)) continue;
          skills.add(HeroSkillModel(name: sname, type: stype, desc: sdesc));
          skillNames.add(sname);
          rarities[sname] = rarity;
        }
      }

      final String? hpLabel = initialHp != maxHp ? '$initialHp/$maxHp' : null;
      heroes.add(HeroModel(
        name: name,
        force: force,
        hp: maxHp,
        pack: '自定义',
        skills: skills,
        hpLabel: hpLabel,
        initialShield: armor,
        tierTag: tierTag,
        customPortrait: portrait.isEmpty ? null : portrait,
        deckPack: deckPack.isEmpty ? null : deckPack,
      ));

      if (rarities.isNotEmpty) {
        SkillRarityTable.registerCustomRarities(name, rarities);
      }
      if (portrait.isNotEmpty) {
        HeroPortrait.registerCustomPortrait(name, portrait);
      }
      // 纯数据插件：让技能预览、备注等通用 UI 能识别该武将；已有内置插件的同名武将不覆盖。
      if (!HeroPlugins.isKnown(name)) {
        HeroPlugins.register(HeroPlugin(
          name: name,
          portrait: portrait,
          skills: skillNames,
          note: '配置型自制武将（custom_heroes.json）',
        ));
      }
    }

    _customHeroes = heroes;
    HeroCatalog.instance.setCustomHeroes(heroes);
  }

  static String _str(dynamic v) => v == null ? '' : v.toString().trim();

  static int _int(dynamic v, int fallback) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim()) ?? fallback;
    return fallback;
  }

  static String _forceCn(String raw) {
    const Map<String, String> map = <String, String>{
      'WEI': '魏',
      'SHU': '蜀',
      'WU': '吴',
      'QUN': '群',
      'SHEN': '神',
      'JIN': '晋',
    };
    final String up = raw.trim().toUpperCase();
    return map[up] ?? (raw.isEmpty ? '群' : raw);
  }

  static String _skillType(String raw) {
    final String up = raw.trim().toUpperCase();
    switch (up) {
      case 'ACTIVE':
      case '主动':
        return 'ACTIVE';
      case 'TRIGGER':
      case '触发':
      case '转换':
      case '触发/转换':
        return 'TRIGGER';
      case 'PASSIVE':
      case '被动':
      default:
        return 'PASSIVE';
    }
  }
}
