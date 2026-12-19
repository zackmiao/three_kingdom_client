// 通用技能转化框架（ConversionSpec）的回归测试：
// 覆盖 3 个已知 Bug 的判定口径，防止以后再次被写死回各武将的分支里。
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/card_model.dart';
import 'package:three_kingdom_client/views/components/skill_conversion_spec.dart';

CardModel _card(String typeKey, {int index = 0, int id = 100}) => CardModel(
      index: index,
      typeKey: typeKey,
      suitKey: 'SPADE',
      points: '7',
      cardId: id,
      name: typeKey,
    );

void main() {
  group('是否需要指定目标（谋赵云求【闪】拉红线 Bug）', () {
    test('閃/桃/酒/無懈可擊 一律不需要目标', () {
      expect(conversionTypeNeedsTarget('SHAN'), isFalse);
      expect(conversionTypeNeedsTarget('TAO'), isFalse);
      expect(conversionTypeNeedsTarget('JIU'), isFalse);
      expect(conversionTypeNeedsTarget('WU_XIE_KE_JI'), isFalse);
    });

    test('殺类与锦囊仍然需要目标', () {
      expect(conversionTypeNeedsTarget('SHA'), isTrue);
      expect(conversionTypeNeedsTarget('THUNDER_SHA'), isTrue);
      expect(conversionTypeNeedsTarget('FIRE_SHA'), isTrue);
      expect(conversionTypeNeedsTarget('DUEL'), isTrue);
    });

    test('龙胆响应求【闪】时唯一可声明项是【閃】且不需要目标', () {
      const spec = LongDanSpec();
      final opts = spec.declaredOptions(
          const ConversionState(responding: true, charge: 2, responseKey: 'SHAN'));
      expect(opts.length, 1);
      expect(opts.first.label, '閃');
      expect(opts.first.needsTarget, isFalse);
    });

    test('酒/桃 作为自用牌也不需要目标', () {
      const spec = LongDanSpec();
      final upgraded =
          spec.declaredOptions(const ConversionState(upgraded: true, charge: 2));
      expect(upgraded.firstWhere((o) => o.typeKey == 'JIU').needsTarget, isFalse);
      expect(upgraded.firstWhere((o) => o.typeKey == 'TAO').needsTarget, isFalse);
      expect(upgraded.firstWhere((o) => o.typeKey == 'SHA').needsTarget, isTrue);
    });
  });

  group('武圣：锁定目标后出杀次数豁免（谋关羽灰化 Bug）', () {
    const spec = WuShengSpec();
    final sha = spec.optionOfLabel('殺', const ConversionState())!;

    test('次数用尽且未锁定目标 → 置灰', () {
      const st = ConversionState(shaUsable: false);
      expect(spec.locked(sha, st), isTrue);
      expect(spec.lockedLabel('殺', st), isTrue);
      expect(spec.lockedLabel('雷殺', st), isTrue);
      expect(spec.lockedLabel('火殺', st), isTrue);
    });

    test('次数用尽但已锁定目标（对其出杀未满 3 张）→ 豁免，绝不灰化', () {
      const st = ConversionState(shaUsable: false, usageLimitExempt: true);
      expect(spec.ignoreUsageLimit, isTrue);
      expect(spec.locked(sha, st), isFalse);
      expect(spec.lockedLabel('殺', st), isFalse);
      expect(spec.lockedLabel('雷殺', st), isFalse);
      expect(spec.lockedLabel('火殺', st), isFalse);
    });

    test('响应期「打出」不计入使用次数 → 永不灰化', () {
      const st = ConversionState(responding: true, shaUsable: false);
      expect(spec.locked(sha, st), isFalse);
    });

    test('optionAt 在被锁时会回落到第一个可用项', () {
      const st = ConversionState(shaUsable: false);
      // 三项都锁 → 原样返回当前项（由 UI 显示全锁提示）
      expect(spec.optionAt(0, st)!.label, '殺');
      // 豁免后保持玩家选择
      const exempt = ConversionState(shaUsable: false, usageLimitExempt: true);
      expect(spec.optionAt(2, exempt)!.label, '火殺');
    });
  });

  group('龙胆：源牌过滤与声明（服务端 canConvert 镜像）', () {
    const spec = LongDanSpec();
    const ready = ConversionState(charge: 1);
    // 出牌阶段只能声明【殺】；响应求【闪】时才能声明【閃】
    const readyShan = ConversionState(charge: 1, responseKey: 'SHAN');
    final shanOption = spec.optionOfLabel('閃', readyShan)!;
    final shaOption = spec.optionOfLabel('殺', ready)!;

    test('蓄力不足时任何牌都不能转化', () {
      const empty = ConversionState(charge: 0);
      expect(spec.acceptsSource(_card('SHAN'), empty), isFalse);
      expect(spec.canConvert(_card('SHAN'), shaOption, empty), isFalse);
    });

    test('常规期：閃→殺 成立，桃→殺 不成立', () {
      expect(spec.canConvert(_card('SHAN'), shaOption, ready), isTrue);
      expect(spec.canConvert(_card('TAO'), shaOption, ready), isFalse);
    });

    test('常规期：殺→閃 成立，閃→閃 不成立', () {
      expect(spec.canConvert(_card('SHA'), shanOption, ready), isTrue);
      expect(spec.canConvert(_card('SHAN'), shanOption, ready), isFalse);
    });

    test('积著强化期：任意基本牌 → 任意基本牌', () {
      const up = ConversionState(charge: 1, upgraded: true);
      expect(spec.canConvert(_card('TAO'), shaOption, up), isTrue);
      expect(spec.declaredOptions(up).length, 6);
    });

    test('非基本牌永远不能作为龙胆源牌', () {
      expect(spec.acceptsSource(_card('DUEL'), ready), isFalse);
    });
  });

  group('烈弓①：无武器时雷杀/火杀按普通杀', () {
    const spec = LieGongSpec();

    test('被动技能、没有声明面板', () {
      expect(spec.passive, isTrue);
      expect(spec.declaredOptions(const ConversionState()), isEmpty);
    });

    test('只接管雷杀/火杀', () {
      expect(spec.acceptsSource(_card('FIRE_SHA'), const ConversionState()), isTrue);
      expect(spec.acceptsSource(_card('THUNDER_SHA'), const ConversionState()), isTrue);
      expect(spec.acceptsSource(_card('SHA'), const ConversionState()), isFalse);
    });
  });

  group('注册表', () {
    test('按技能名 / 协议键查找一致', () {
      expect(ConversionRegistry.bySkillName('武圣')!.skillKey, 'WUSHENG');
      expect(ConversionRegistry.bySkillName('龙胆')!.skillKey, 'LONGDAN');
      expect(ConversionRegistry.bySkillKey('wusheng')!.skillName, '武圣');
      expect(ConversionRegistry.bySkillKey('LONGDAN')!.skillName, '龙胆');
      expect(ConversionRegistry.bySkillName('不存在'), isNull);
      expect(ConversionRegistry.isActiveConversion('武圣'), isTrue);
      expect(ConversionRegistry.isActiveConversion('烈弓'), isFalse);
    });
  });
}
