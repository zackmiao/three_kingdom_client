import 'package:flutter/material.dart';
import '../hero_plugin.dart';

/// 谋贾诩（群 · 3 体力 · 谋攻篇-识包）。
const HeroPlugin mouJiaXuPlugin = HeroPlugin(
  name: '谋贾诩',
  portrait: 'assets/heroes/mou_jiaxu.jpg',
  skills: ['完杀', '乱武', '帷幕'],
  marks: [HeroMarkSpec('乱武已用', '乱武', Color(0xFF8E24AA))],
  note: '【完杀】你的回合内濒死者求桃受限；【乱武】令其他角色互相出【杀】或失去体力；【帷幕】黑色锦囊无效并可回收黑色锦囊/防具。',
);
