import 'package:flutter/material.dart';

import '../hero_plugin.dart';

/// 谋关羽 · 蜀 · 体力 4
///
/// 武圣：任意手牌当【杀】（不限颜色）；出牌阶段锁定一名主公以外的角色，
/// 本阶段对其出杀无距离无次数限制，出杀后摸牌（身份场 2 / 其它 1），累计 3 张后失效。
/// 义绝（锁定技）：谋关羽回合内其伤害若令目标濒死则防止之，且本回合不能再对该角色用牌。
const HeroPlugin mouGuanYuPlugin = HeroPlugin(
  name: '谋关羽',
  portrait: 'assets/heroes/mou_guanyu.jpg',
  skills: [
    '武圣：任意手牌当【杀】使用或打出；可锁定一名角色，本阶段对其出杀无距离无次数限制，出杀后摸牌（身份场 2 / 其它 1），累计 3 张后失效。',
    '义绝：锁定技，你的回合内你造成的伤害若会令目标进入濒死，防止此伤害；本回合你不能再对该角色使用牌。',
  ],
  marks: [
    HeroMarkSpec('武圣目标', '武圣锁定', Color(0xFFFFC94D), icon: Icons.gps_fixed),
    HeroMarkSpec('义绝', '义绝', Color(0xFFFF8A80), icon: Icons.shield_outlined),
  ],
  buttons: [
    HeroButtonSpec(
      id: 'wusheng',
      label: '武圣',
      protocol: 'USE_SKILL_CONVERT:WUSHENG',
      tip: '把一张手牌当【杀】使用或打出（选择手牌后再点目标）',
    ),
  ],
  note: '武圣转化不消耗【杀】次数上限（锁定目标内前 3 张），义绝会保护即将濒死的角色并封锁本回合对其用牌。',
);
