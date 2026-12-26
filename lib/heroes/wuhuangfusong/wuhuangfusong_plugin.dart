import '../hero_plugin.dart';

/// 武·皇甫嵩（群 · 武庙 4 体力上限，初始 1 体力）。
const HeroPlugin wuHuangfuSongPlugin = HeroPlugin(
  name: '武·皇甫嵩',
  portrait: 'assets/heroes/wuhuangfusong.jpg',
  skills: ['朝镇', '连捷', '将贤'],
  note: '【朝镇】准备阶段或进入濒死状态时，可获得场上或牌堆中点数最小的一张牌，若为 A 则回复 1 点体力且本回合失效；【连捷】使用手牌指定目标后，可将一名角色手牌中点数最小的一张牌置于牌堆底并将手牌摸至体力上限，以此法摸的牌本回合无距离和次数限制；【将贤】限定技，本回合连捷摸的牌造成伤害时额外 +X。',
);
