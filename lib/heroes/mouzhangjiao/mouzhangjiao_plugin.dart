import 'package:flutter/material.dart';
import '../hero_plugin.dart';

/// 谋张角（群 · 3 体力 · 谋攻篇-知包）。
const HeroPlugin mouZhangJiaoPlugin = HeroPlugin(
  name: '谋张角',
  portrait: 'assets/heroes/mou_zhangjiao.jpg',
  skills: ['雷击', '鬼道', '黄天'],
  marks: [HeroMarkSpec('道兵', '道兵', Color(0xFF8E24AA))],
  note: '【鬼道】积攒「道兵」；【雷击】移去 4 个道兵造成雷电伤害；【黄天】主公技：第一轮置【太平要术】，群势力造成伤害时获得道兵。',
);
