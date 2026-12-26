import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/heroes/skill_rarity_table.dart';
import 'package:three_kingdom_client/models/hero_tier.dart';
import 'package:three_kingdom_client/models/skill_rarity.dart';
import 'package:three_kingdom_client/services/admin_config_store.dart';

void main() {
  final AdminConfigStore store = AdminConfigStore.instance;

  setUp(() {
    store.applyJson('{}');
    store.setAdmin(false);
  });

  test('applyJson 解析 heroTiers / skillRarities / testModeEnabled 并驱动覆盖查询', () {
    store.applyJson(jsonEncode(<String, Object>{
      'testModeEnabled': true,
      'heroTiers': <String, String>{'谋黄忠': '史诗', '神甘宁': 'S', '曹髦': '强'},
      'skillRarities': <String, String>{'武圣': 'ETERNAL', '魄袭': 'mythic', '看破': '传说', '乱写的': '??'},
    }));
    expect(store.testModeEnabled, isTrue);
    // 兼容「史诗/传说」这类描述性评级别名：史诗→强、传说→神将
    expect(store.tierOf('谋黄忠'), HeroTier.strong);
    expect(AdminConfigStore.parseTier('传说'), HeroTier.boss);
    expect(store.tierOf('神甘宁'), HeroTier.strong);
    expect(store.tierOf('曹髦'), HeroTier.strong);
    expect(store.tierOf('不存在'), isNull);
    expect(store.rarityOf('武圣'), SkillRarity.eternal);
    expect(store.rarityOf('魄袭'), SkillRarity.mythic);
    expect(store.rarityOf('看破'), SkillRarity.legendary);
    expect(store.rarityOf('乱写的'), isNull);
  });

  test('畸形 JSON 不影响已有配置（保留旧值）', () {
    store.applyJson(jsonEncode(<String, Object>{
      'heroTiers': <String, String>{'谋黄忠': 'A'},
    }));
    expect(store.tierOf('谋黄忠'), HeroTier.medium);
    store.applyJson('{not json');
    expect(store.tierOf('谋黄忠'), HeroTier.medium);
  });

  test('parseTier / parseRarity 兼容 tag、中文 label 与别名', () {
    expect(AdminConfigStore.parseTier('BOSS'), HeroTier.boss);
    expect(AdminConfigStore.parseTier('s'), HeroTier.strong);
    expect(AdminConfigStore.parseTier('神将'), HeroTier.boss);
    expect(AdminConfigStore.parseTier('中等'), HeroTier.medium);
    expect(AdminConfigStore.parseTier('垫底'), HeroTier.trash);
    expect(AdminConfigStore.parseTier('史诗'), HeroTier.strong);
    expect(AdminConfigStore.parseTier('传说'), HeroTier.boss);
    expect(AdminConfigStore.parseTier('完全看不懂'), isNull);
    expect(AdminConfigStore.parseRarity('COMMON'), SkillRarity.common);
    expect(AdminConfigStore.parseRarity('永恒'), SkillRarity.eternal);
    expect(AdminConfigStore.parseRarity('罕见'), SkillRarity.uncommon);
    expect(AdminConfigStore.parseRarity('x'), isNull);
  });

  test('updateLocal → toJson 往返一致（提交 ADMIN_UPDATE_CONFIG 用的负载）', () {
    store.updateLocal(
      heroTiers: <String, String>{'谋关羽': '弱'},
      skillRarities: <String, String>{'武圣': 'MYTHIC'},
      testModeEnabled: true,
    );
    final Map<String, dynamic> decoded =
        jsonDecode(store.toJson()) as Map<String, dynamic>;
    expect(decoded['testModeEnabled'], isTrue);
    expect((decoded['heroTiers'] as Map)['谋关羽'], '弱');
    expect((decoded['skillRarities'] as Map)['武圣'], 'MYTHIC');
    // 不包含口令/账号等敏感字段
    expect(decoded.containsKey('adminPassword'), isFalse);
    expect(decoded.containsKey('adminAccounts'), isFalse);
  });

  test('管理员身份随断线失效，但配置覆盖保留', () async {
    store.applyJson(jsonEncode(<String, Object>{
      'heroTiers': <String, String>{'谋黄忠': 'BOSS'},
    }));
    store.setAdmin(true);
    expect(store.isAdmin, isTrue);
    int notified = 0;
    void onChanged() => notified++;
    store.addListener(onChanged);
    store.onDisconnected();
    store.removeListener(onChanged);
    expect(store.isAdmin, isFalse);
    expect(notified, 1);
    expect(store.tierOf('谋黄忠'), HeroTier.boss);
  });

  test('SkillRarityTable.of 无条件优先管理员持久化品阶', () {
    // 静态表里 谋关羽·武圣 是 rare；管理员改成 ETERNAL 后必须立即生效。
    expect(SkillRarityTable.of('谋关羽', '武圣'), SkillRarity.rare);
    store.applyJson(jsonEncode(<String, Object>{
      'skillRarities': <String, String>{'武圣': 'ETERNAL'},
    }));
    expect(SkillRarityTable.of('谋关羽', '武圣'), SkillRarity.eternal);
    // 没有管理员覆盖的技能仍使用静态表。
    expect(SkillRarityTable.of('谋关羽', '义绝'), SkillRarity.common);
  });

  test('applyJson 写本地缓存，重启后可从缓存恢复（不依赖服务端同步）', () async {
    final Directory dir = await Directory.systemTemp.createTemp('tk_admin_cache_test');
    try {
      final File cache = File('${dir.path}${Platform.pathSeparator}admin_cache.json');
      await store.useCacheFileForTesting(cache);
      store.applyJson(jsonEncode(<String, Object>{
        'testModeEnabled': true,
        'heroTiers': <String, String>{'神甘宁': 'BOSS'},
        'skillRarities': <String, String>{'武圣': 'MYTHIC', '奸雄': 'EPIC'},
      }));
      expect(cache.existsSync(), isTrue);
      final Map<String, dynamic> onDisk =
          jsonDecode(cache.readAsStringSync()) as Map<String, dynamic>;
      expect((onDisk['skillRarities'] as Map)['武圣'], 'MYTHIC');
      expect(onDisk.containsKey('adminPassword'), isFalse);

      // 模拟重启：清空内存（关闭缓存后 applyJson 不写盘），再从缓存文件加载。
      await store.useCacheFileForTesting(null);
      store.applyJson('{}');
      expect(store.rarityOf('武圣'), isNull);
      final File cache2 = File('${dir.path}${Platform.pathSeparator}admin_cache_copy.json')
        ..writeAsStringSync(cache.readAsStringSync());
      await store.useCacheFileForTesting(cache2);
      expect(store.tierOf('神甘宁'), HeroTier.boss);
      expect(store.rarityOf('武圣'), SkillRarity.mythic);
      expect(SkillRarityTable.of('谋关羽', '武圣'), SkillRarity.mythic);
      expect(store.rarityOf('奸雄'), SkillRarity.epic);
    } finally {
      await store.useCacheFileForTesting(null);
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    }
  });
}
