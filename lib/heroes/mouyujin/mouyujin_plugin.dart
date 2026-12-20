import 'package:flutter/material.dart';
import '../hero_plugin.dart';

/// 谋于禁（谋攻篇 · 魏 4 血）：狭援 / 节钺
const HeroPlugin mouYuJinPlugin = HeroPlugin(
  name: '谋于禁',
  portrait: 'assets/heroes/mou_yujin.jpg',
  skills: [
    '狭援（触发技·稀有）：每轮限一次，当其他角色受到伤害后，若此伤害令其失去全部【护甲】，'
        '你可以弃置两张手牌，令其重新获得本次伤害失去的【护甲】。',
    '节钺（触发技·普通）：结束阶段，你可以选择一名其他角色，令其获得1点【护甲】，'
        '然后其可以交给你一张手牌。',
  ],
  note: '【狭援】其他角色护甲被一次伤害打空后，可弃两张手牌令其重新获得护甲（每轮限一次）；'
      '【节钺】结束阶段为队友补甲并有机会回收一张手牌。',
  marks: [
    HeroMarkSpec('狭援已用', '狭援已用', Color(0xFF90A4AE)),
  ],
);
