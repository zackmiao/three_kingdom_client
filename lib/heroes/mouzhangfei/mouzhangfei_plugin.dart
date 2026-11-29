import 'package:flutter/material.dart';
import '../hero_plugin.dart';

/// 谋张飞（谋攻篇 · 蜀 4 血）：协击 + 咆哮
const HeroPlugin mouZhangFeiPlugin = HeroPlugin(
  name: '谋张飞',
  skills: ['协击', '咆哮'],
  note: '【协击】准备阶段与一名其他角色协力，其回合内造成伤害即协力成功，'
      '回合结束可视为对至多三名角色使用【杀】。',
  marks: [
    HeroMarkSpec('协力·', '协力', Color(0xFF7CB342)),
    HeroMarkSpec('协力成功·', '协力成功', Color(0xFF2E7D32)),
  ],
);
