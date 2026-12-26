import '../hero_plugin.dart';

/// 武·张飞（蜀 · 武庙 4 体力）。
const HeroPlugin wuZhangFeiPlugin = HeroPlugin(
  name: '武·张飞',
  portrait: 'assets/heroes/wuzhangfei.jpg',
  skills: ['恣胜', '显略', '豪贤'],
  note: '【恣胜】使用点数大于 3 且为 3 的倍数的牌时，可从牌堆随机三张点数 3 的牌选一张获得；弃置或获得其他角色牌时可对其造成等量伤害（不超过其体力值）；【显略】观看受伤或失去过牌角色的手牌并记录点数，3/6/9 阈值摸牌；【豪贤】限定技，将弃牌堆点 3 牌洗回牌堆并获得其他角色手牌点 3 牌。',
);
