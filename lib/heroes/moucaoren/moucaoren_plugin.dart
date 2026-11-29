import '../hero_plugin.dart';

/// 谋曹仁（谋攻篇 · 虞包 · 魏 4 血）：据守 + 解围
const HeroPlugin mouCaoRenPlugin = HeroPlugin(
  name: '谋曹仁',
  portrait: 'assets/heroes/mou_caoren.jpg',
  skills: ['据守', '解围'],
  note: '【据守】出牌阶段限一次：弃置至多两张牌（手牌或装备）→ 武将牌翻面并获得等量护甲；'
      '受到伤害后若背面朝上，可选择翻回正面（随后摸等同于护甲的牌）或获得 1 点护甲。'
      '【解围】消耗 1 点护甲，观看一名有手牌的其他角色的手牌并获得其中一张。',
  buttons: [
    HeroButtonSpec(
      id: 'jushou',
      label: '据守',
      protocol: 'JUSHOU',
      tip: '弃至多 2 张牌 → 翻面并获得等量护甲',
    ),
    HeroButtonSpec(
      id: 'jiewei',
      label: '解围',
      protocol: 'JIEWEI',
      tip: '消耗 1 点护甲，观看并拿取一张手牌',
    ),
  ],
);
