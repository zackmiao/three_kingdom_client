import 'package:flutter/material.dart';

import '../hero_plugin.dart';

/// 谋赵云（谋攻篇 · 识包 · 蜀 4 血）：龙胆（蓄力技）+ 积著
const HeroPlugin mouZhaoYunPlugin = HeroPlugin(
  name: '谋赵云',
  portrait: 'assets/heroes/mou_zhaoyun.jpg',
  skills: ['龙胆', '积著'],
  note: '【龙胆】蓄力技：任意角色回合结束获得 1 点蓄力（上限 3）；消耗 1 点蓄力可将【杀】当【闪】'
      '或【闪】当无色普通【杀】使用或打出，以此法使用后摸 1 张牌。'
      '【积著】准备阶段与一名其他角色协力，成功后直到你的下个结束阶段，'
      '【龙胆】升级为「将一张基本牌当任意基本牌使用或打出」。',
  marks: [
    HeroMarkSpec('蓄力', '蓄力点', Color(0xFFFFE082), icon: Icons.bolt),
    HeroMarkSpec('协力成功·龙胆强化', '龙胆强化', Color(0xFFFFC107), icon: Icons.upgrade),
  ],
  buttons: [
    HeroButtonSpec(
      id: 'longdan',
      label: '龙胆',
      protocol: 'LONGDAN',
      tip: '消耗 1 蓄力：杀↔闪（积著强化后任意基本牌互转）',
    ),
    HeroButtonSpec(
      id: 'jizhu',
      label: '积著',
      protocol: 'JIZHU',
      tip: '准备阶段发起协力，成功则升级【龙胆】',
    ),
  ],
);
