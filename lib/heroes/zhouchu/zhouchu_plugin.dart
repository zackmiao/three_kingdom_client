import 'package:flutter/material.dart';
import '../hero_plugin.dart';

/// 周处（谋攻篇 · 群 4 血）：乡害 / 除害
const HeroPlugin zhouChuPlugin = HeroPlugin(
  name: '周处',
  portrait: 'assets/heroes/zhouchu.jpg',
  skills: ['乡害', '除害'],
  note: '【乡害】使命达成前，其他角色手牌上限 -1，且你的装备牌视为【酒】；'
      '【除害】对带「除害标记」的角色造成伤害后获得一件装备。',
  marks: [
    HeroMarkSpec('除害标记※', '除害', Color(0xFFEF6C00)),
    HeroMarkSpec('使命达成', '使命', Color(0xFF00897B)),
  ],
);
