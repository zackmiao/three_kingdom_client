import '../hero_plugin.dart';

/// 武·诸葛亮（蜀 · 武庙 7 体力）。
const HeroPlugin wuZhuGeLiangPlugin = HeroPlugin(
  name: '武·诸葛亮',
  portrait: 'assets/heroes/wuzhugeliang.jpg',
  skills: ['尽瘁', '情势', '智哲'],
  note: '【尽瘁】锁定技，游戏开始时将手牌摸至 7 张；准备阶段将体力值调整为牌堆中点数为 7 的牌数（至少 1），然后观看牌堆顶 X 张牌并任意放回牌堆顶/底。【情势】出牌阶段使用牌时（每种牌名每回合限一次），若手牌中有同名牌，可选择令此牌对一名目标伤害 +1、令任意名其他角色各摸一张牌、或摸三张牌并令本回合此技能失效。【智哲】限定技，出牌阶段可复制一张手牌。',
);
