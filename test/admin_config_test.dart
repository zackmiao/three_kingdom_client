import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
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
}
