import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/heroes/hero_plugins.dart';

void main() {
  test('已注册的武将插件都能按名字查到', () {
    final all = HeroPlugins.all();
    expect(all.length, greaterThanOrEqualTo(6));
    for (final p in all) {
      expect(HeroPlugins.of(p.name), isNotNull, reason: '${p.name} 应可反查');
      expect(p.skills, isNotEmpty, reason: '${p.name} 应声明技能');
    }
  });

  test('司马昭插件带专属标记与按钮', () {
    final p = HeroPlugins.of('司马昭');
    expect(p, isNotNull);
    expect(p!.marks.map((m) => m.markName), contains('社'));
    expect(p.buttons.map((b) => b.id), containsAll(<String>['xiuzheng', 'cuanquan']));
    expect(p.note, isNotNull);
  });

  test('标记样式按前缀匹配（社*3 也能匹配到「社」）', () {
    final spec = HeroPlugins.markSpec('司马昭', '社*3');
    expect(spec, isNotNull);
    expect(spec!.color, const Color(0xFFC9A227));
  });

  test('未插件化的武将返回 null（不抛异常）', () {
    // 「刘备」等 12 位补全武将已由并行会话接入客户端插件，这里改用未插件化的标准关羽。
    expect(HeroPlugins.of('关羽'), isNull);
    expect(HeroPlugins.noteOf('关羽'), isNull);
    expect(HeroPlugins.markSpec('关羽', '任意'), isNull);
  });
}
