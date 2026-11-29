import 'package:flutter/material.dart';
import '../hero_plugin.dart';

/// 谋曹操（谋攻篇 · 魏 4 血）：奸雄 / 治世
const HeroPlugin mouCaoCaoPlugin = HeroPlugin(
  name: '谋曹操',
  skills: ['奸雄', '治世'],
  note: '【奸雄】受到伤害后获得造成伤害的牌并摸一张；'
      '【治世】相关的「治世」标记会在受伤结算时被消耗。',
  marks: [
    HeroMarkSpec('治世', '治世', Color(0xFF42A5F5)),
  ],
);
