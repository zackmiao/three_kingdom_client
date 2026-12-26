import 'package:flutter/material.dart';

import '../hero_plugin.dart';

/// 客户端标准武将插件模板（v2.0.0 自制武将底座）。
///
/// 使用方式：复制到 `lib/heroes/<武将拼音>/<武将拼音>_plugin.dart`，
/// 修改常量内容，并在 `lib/heroes/hero_plugins.dart` 的注册表里 `register(...)` 一行。
///
/// 铁律：本文件只能做 **纯数据声明**（[HeroPlugin] / [HeroMarkSpec] / [HeroButtonSpec]）。
/// 严禁出现 showDialog / showModalBottomSheet / Overlay / 自定义弹窗 Widget；
/// 所有交互统一走 `lib/views/components/` 的公共原语（AncientChoiceOverlay、
/// SkillConversionOverlay、TargetZoneDialog、MoveFieldCardOverlay 等全局浮层）。
///
/// 若只是「纯数据配置型武将」（无专属结算/弹窗交互），**不需要写本插件**，
/// 直接在 `config/custom_heroes.json` 中声明即可（见 `hero/_template/README.md`）。
const HeroPlugin templatePlugin = HeroPlugin(
  name: '模板武将',
  // 立绘：assets/heroes/<id>.jpg（pubspec.yaml 已声明 assets/heroes/ 目录）
  portrait: 'assets/heroes/template_hero.jpg',
  skills: <String>['示例主动', '示例触发'],
  note: '模板武将：复制本文件后按《新武将接入 5 步检查表》登记即可。',
  marks: <HeroMarkSpec>[
    // 可选：专属标记展示配置。markName 必须与服务端下发的标记名前缀完全一致。
    HeroMarkSpec('示例标记', '示', Color(0xFFD4AF37), icon: Icons.star),
  ],
  buttons: <HeroButtonSpec>[
    // 可选：专属操作按钮。protocol 是点击后发给服务端的指令前缀。
    HeroButtonSpec(
      id: 'template_demo',
      label: '示例按钮',
      protocol: 'TEMPLATE_DEMO',
      tip: '按钮提示文案（展示在技能面板底部）',
    ),
  ],
);
