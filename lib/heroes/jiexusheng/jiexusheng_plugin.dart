import 'package:flutter/material.dart';
import '../hero_plugin.dart';

/// 界徐盛（界限突破 · 吴 4 血）：破军
const HeroPlugin jieXuShengPlugin = HeroPlugin(
  name: '界徐盛',
  portrait: 'assets/heroes/jiexusheng.jpg',
  skills: [
    '【破军】触发技：当你使用【杀】指定一名角色为目标后，你可以观看其手牌与装备区，'
        '将至多 X 张牌扣置于其武将牌上（X 为其体力值，至少 1 张）。',
    '【破军】当前回合的结束阶段开始时，所有被扣置的牌由其拥有者收回手牌。',
    '【破军】当你使用【杀】对其造成伤害时，若其手牌数不大于你且装备区牌数不大于你，'
        '此伤害 +1（扣牌发生在伤害结算之前，所以扣完牌更容易满足条件）。',
  ],
  note: '先用【杀】扣走对方的牌，再结算伤害：对方手牌与装备都被压到不高于你时，这一刀会额外 +1。',
  marks: [
    HeroMarkSpec('破军', '破军', Color(0xFF8E5A2B), icon: Icons.inventory_2_outlined),
  ],
);
