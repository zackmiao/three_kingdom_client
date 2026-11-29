import 'package:flutter/material.dart';
import '../hero_plugin.dart';

/// 谋曹丕（谋攻篇 · 魏 4 血）：行殇 / 放逐
const HeroPlugin mouCaoPiPlugin = HeroPlugin(
  name: '谋曹丕',
  skills: ['行殇', '放逐'],
  note: '【行殇】其他角色受伤后你获得 2 个【颂】标记（每回合限一次）。',
  marks: [
    HeroMarkSpec('颂', '颂', Color(0xFF7E57C2)),
    HeroMarkSpec('行殇本回合', '行殇已用', Color(0xFF90A4AE)),
  ],
);
