import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/heroes/hero_plugins.dart';
import 'package:three_kingdom_client/heroes/skill_rarity_table.dart';
import 'package:three_kingdom_client/models/hero_model.dart';
import 'package:three_kingdom_client/models/hero_tier.dart';
import 'package:three_kingdom_client/models/skill_rarity.dart';
import 'package:three_kingdom_client/services/custom_hero_config_loader.dart';
import 'package:three_kingdom_client/views/components/hero_portrait.dart';

/// v2.0.0 自制武将底座：纯数据配置 → 图鉴/选将/品阶/立绘 的注册与合并回归。
void main() {
  test('HeroModel 解析 TIER / PORTRAIT / DECKPACK 可选元数据', () {
    final hero = HeroModel.parse(
        '谋某某#魏#4#自定义#奇策:TRIGGER:描述0~2~妙算:ACTIVE:描述#TIER:S#PORTRAIT:assets/heroes/mo_mou.jpg#DECKPACK:custom_pack');
    expect(hero, isNotNull);
    expect(hero!.skills.length, 2);
    expect(hero.tierTag, 'S');
    expect(hero.customPortrait, 'assets/heroes/mo_mou.jpg');
    expect(hero.deckPack, 'custom_pack');
    expect(HeroTiers.parseTag(hero.tierTag), HeroTier.strong);
    expect(HeroTiers.parseTag('BOSS'), HeroTier.boss);
    expect(HeroTiers.parseTag('强'), HeroTier.strong);
    expect(HeroTiers.parseTag('未知档'), isNull);
    expect(HeroTiers.of(hero), HeroTier.strong);
  });

  test('CustomHeroConfigLoader 从外部 JSON 加载纯数据武将并注册到全局表', () async {
    final dir = await Directory.systemTemp.createTemp('tk_custom_hero_test');
    final file = File('${dir.path}${Platform.pathSeparator}custom_heroes.json');
    await file.writeAsString('''
[
  {
    "id": "mo_ce",
    "name": "测试·谋策",
    "force": "WEI",
    "hp": 3,
    "maxHp": 4,
    "initialArmor": 2,
    "tier": "S",
    "portrait": "assets/heroes/mo_ce.jpg",
    "deckPack": "custom_pack",
    "skills": [
      {"name": "奇策", "type": "TRIGGER", "rarity": "EPIC", "description": "描述0~2条"},
      {"name": "妙算", "type": "主动", "rarity": "传说", "description": "desc"}
    ]
  }
]
''');
    try {
      await CustomHeroConfigLoader.instance.loadFromFile(file);
      final custom = HeroCatalog.instance.customHeroes;
      expect(custom.length, 1);
      final h = custom.first;
      expect(h.name, '测试·谋策');
      expect(h.force, '魏');
      expect(h.hp, 4);
      expect(h.hpDisplay, '3/4');
      expect(h.initialShield, 2);
      expect(h.pack, '自定义');
      expect(h.skills.length, 2);
      expect(h.skills.first.type, 'TRIGGER');
      expect(h.skills[1].type, 'ACTIVE');

      // 品阶：配置 rarity 优先于静态表（静态表查不到该武将 → 默认普通）
      expect(SkillRarityTable.of('测试·谋策', '奇策'), SkillRarity.epic);
      expect(SkillRarityTable.of('测试·谋策', '妙算'), SkillRarity.legendary);
      // 强度：配置 tier 生效
      expect(HeroTiers.of(h), HeroTier.strong);
      // 立绘与插件登记
      expect(HeroPortrait.customPortraitOf('测试·谋策'), 'assets/heroes/mo_ce.jpg');
      expect(HeroPlugins.isKnown('测试·谋策'), isTrue);

      // 服务端 HERO_LIST 同名覆盖，且不与本地配置重复
      HeroCatalog.instance
          .update('测试·谋策#魏#4#自定义#奇策:TRIGGER:来自服务端~妙算:PASSIVE:来自服务端');
      expect(HeroCatalog.instance.heroes.length, 1);
      expect(HeroCatalog.instance.byName('测试·谋策')!.skills.first.desc, '来自服务端');

      // 服务端另有武将时：服务端在前、本地配置合并追加
      HeroCatalog.instance.update('谋张飞#蜀#4#谋攻篇-同包#咆哮:PASSIVE:锁定技');
      expect(HeroCatalog.instance.byName('测试·谋策'), isNotNull);
      expect(HeroCatalog.instance.heroes.length, 2);
    } finally {
      await dir.delete(recursive: true);
      HeroCatalog.instance.setCustomHeroes(const []);
      SkillRarityTable.clearCustomRarities();
      HeroPortrait.clearCustomPortraits();
    }
  });
}
