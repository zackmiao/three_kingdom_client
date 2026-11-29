import 'package:flutter/material.dart';
import '../hero_plugin.dart';

/// 谋于禁（谋攻篇 · 魏 4 血）：狭援
const HeroPlugin mouYuJinPlugin = HeroPlugin(
  name: '谋于禁',
  skills: ['狭援'],
  note: '【狭援】其他角色护甲被一次伤害打空后，可弃两张手牌令其重新获得护甲（每轮限一次）。',
  marks: [
    HeroMarkSpec('狭援已用', '狭援已用', Color(0xFF90A4AE)),
  ],
);
