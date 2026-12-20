import 'package:flutter_test/flutter_test.dart';

import 'package:three_kingdom_client/models/skill_model.dart';
import 'package:three_kingdom_client/models/skill_rarity.dart';

void main() {
  test('SkillRarity 七阶严格整数等级与 isEternal / compareLevel', () {
    final levels = SkillRarity.values.map((r) => r.level).toList();
    expect(levels, [1, 2, 3, 4, 5, 6, 7]);
    expect(SkillRarity.common.isEternal, isFalse);
    expect(SkillRarity.mythic.isEternal, isFalse);
    expect(SkillRarity.eternal.isEternal, isTrue);
    // 高阶压制为正、平阶为 0、越阶为负
    expect(SkillRarity.legendary.compareLevel(SkillRarity.common), 4);
    expect(SkillRarity.epic.compareLevel(SkillRarity.epic), 0);
    expect(SkillRarity.rare.compareLevel(SkillRarity.epic), -2);
    // 旧协议解析兼容
    expect(SkillRarity.parse('ETERNAL'), SkillRarity.eternal);
    expect(SkillRarity.parse('传说'), SkillRarity.legendary);
    expect(SkillRarity.isKey('MYTHIC'), isTrue);
    expect(SkillRarity.isKey('不是品阶'), isFalse);
  });

  test('SkillModel 封印 / 免疫文案', () {
    final normal = SkillModel(name: '慧识', type: 'ACTIVE', desc: '');
    expect(normal.isSealed, isFalse);
    expect(normal.isSealImmune, isFalse);
    expect(normal.sealText, isNull);

    final infinite = SkillModel(
        name: '慧识', type: 'ACTIVE', desc: '', usable: false, sealedRounds: -1);
    expect(infinite.isSealed, isTrue);
    expect(infinite.sealText, '已封印（无限）');

    final timed = SkillModel(
        name: '慧识', type: 'ACTIVE', desc: '', usable: false, sealedRounds: 3);
    expect(timed.isSealed, isTrue);
    expect(timed.sealText, '已封印（剩 3 回合）');

    final immune = SkillModel(
        name: '慧识', type: 'ACTIVE', desc: '', immuneCooldown: 2);
    expect(immune.isSealed, isFalse);
    expect(immune.isSealImmune, isTrue);
    expect(immune.sealText, '免疫封印（剩 2 回合）');
  });
}
