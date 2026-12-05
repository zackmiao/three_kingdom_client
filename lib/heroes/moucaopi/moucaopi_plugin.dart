import 'package:flutter/material.dart';

import '../hero_plugin.dart';

/// 谋曹丕（谋攻篇 · 颂包 · 魏 3 血）：行殇 / 放逐 / 颂威（主公技）。
const HeroPlugin mouCaoPiPlugin = HeroPlugin(
  name: '谋曹丕',
  portrait: 'assets/heroes/mou_caopi.jpg',
  skills: ['行殇', '放逐', '颂威'],
  note: '【行殇】其他角色受伤后、或有角色阵亡时，你获得 2 枚「颂」（上限 9，每回合限一次）；'
      '出牌阶段限两次，可消耗「颂」为一名角色摸牌、复原、提升体力上限或追思已阵亡角色的技能。'
      '【放逐】消耗「颂」限制一名其他角色直到其下回合结束。'
      '【颂威】主公技：出牌阶段开始时按存活魏势力角色数获得「颂」。',
  marks: [
    HeroMarkSpec('颂', '颂', Color(0xFF7E57C2)),
    HeroMarkSpec('放逐·限基本', '放逐·限基本', Color(0xFFEF5350)),
    HeroMarkSpec('放逐·禁响应', '放逐·禁响应', Color(0xFFD84315)),
    HeroMarkSpec('放逐·封技', '放逐·封技', Color(0xFFB71C1C)),
    HeroMarkSpec('放逐·仅锦囊', '放逐·仅锦囊', Color(0xFFAD1457)),
    HeroMarkSpec('放逐·仅装备', '放逐·仅装备', Color(0xFF6A1B9A)),
  ],
  buttons: [
    HeroButtonSpec(
      id: 'xingshang',
      label: '行殇',
      protocol: 'XINGSHANG',
      tip: '消耗「颂」标记：摸 3 张 / 复原 / 提升体力上限 / 追思',
    ),
    HeroButtonSpec(
      id: 'fangzhu',
      label: '放逐',
      protocol: 'FANGZHU',
      tip: '消耗「颂」标记限制一名其他角色直到其下回合结束',
    ),
  ],
);
