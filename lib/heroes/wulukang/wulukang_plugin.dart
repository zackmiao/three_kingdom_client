import '../hero_plugin.dart';

/// 武·陆抗（吴 · 武庙 4 体力）。
const HeroPlugin wuLuKangPlugin = HeroPlugin(
  name: '武·陆抗',
  portrait: 'assets/heroes/wulukang.jpg',
  skills: ['审断', '克构', '砥贤'],
  note: '【审断】你拼点时，可弃置一张牌，然后用牌堆中点数最大的牌拼点；【克构】出牌阶段开始时或你使用或打出过牌的回合结束时，可与一名其他角色拼点；【砥贤】限定技，选择一个点数，获得牌堆中相应的牌或点数为 K 的牌。',
);
