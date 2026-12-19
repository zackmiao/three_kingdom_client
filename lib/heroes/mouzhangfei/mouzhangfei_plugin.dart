import 'package:flutter/material.dart';

import '../hero_plugin.dart';

/// 谋张飞（谋攻篇 · 同包 · 蜀 4 血）：咆哮 + 协击
const HeroPlugin mouZhangFeiPlugin = HeroPlugin(
  name: '谋张飞',
  portrait: 'assets/heroes/mou_zhangfei.jpg',
  skills: ['咆哮', '协击'],
  note: '【咆哮】锁定技：出【杀】无次数限制；装备武器时无视距离；本阶段第 2 张及以后的【杀】'
      '令目标本回合非锁定技失效、不可被响应、伤害 +1，结算后每有一名未杀死目标，你失去 1 点体力并弃 1 张牌。'
      '【协击】准备阶段与一名其他角色协力（同仇 / 并进 / 疏财 / 戮力），'
      '从发动起至你的下个回合开始时若达成条件，可视为对至多三名角色使用无色【杀】。',
  marks: [
    HeroMarkSpec('非锁定技失效', '技能失效', Color(0xFFB39DDB)),
  ],
  buttons: [
    HeroButtonSpec(
      id: 'xiao',
      label: '咆哮',
      protocol: 'XIAO',
      tip: '锁定技：连杀、无距离、第 2 杀强化',
    ),
    HeroButtonSpec(
      id: 'xieji',
      label: '协击',
      protocol: 'XIEJI',
      tip: '准备阶段发起协力（4 选 1 任务）',
    ),
  ],
);
