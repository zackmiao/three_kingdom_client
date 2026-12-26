import '../hero_plugin.dart';

/// 武·陆逊（吴 · 武庙 3 体力）。
const HeroPlugin wuLuXunPlugin = HeroPlugin(
  name: '武·陆逊',
  portrait: 'assets/heroes/wuluxun.jpg',
  skills: ['雄略', '英才', '奋怨'],
  note: '【雄略】每轮开始摸至手牌上限后将任意张手牌置入牌堆，换取等量点数为 8 的牌（本回合不计入手牌上限），每回合首次受伤时若手牌数不大于体力值则伤害 -1；【英才】使用或打出点数为 8 的牌时摸牌；【奋怨】限定技，令【英才】对所有点数生效直到下回合开始。',
);
