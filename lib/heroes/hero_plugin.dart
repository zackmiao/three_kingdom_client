import 'package:flutter/material.dart';

/// 一名武将的客户端插件描述：立绘、技能文本、专属按钮与标记配置。
///
/// 与服务端 `com.threekingdom.hero.<武将>` 一一对应。新增武将时在
/// `lib/heroes/<拼音>/` 下放一个 `HeroPlugin` 实现，并在
/// `hero_plugins.dart` 的注册表里加一行即可，无需改动主视图。
class HeroPlugin {
  /// 武将名（与协议里的武将名一致）。
  final String name;

  /// 立绘资源路径（缺省时由 `HeroPortrait` 回退到公共立绘目录）。
  final String portrait;

  /// 技能名（用于图鉴排序与提示）。
  final List<String> skills;

  /// 专属标记：标记名 → 展示样式。
  final List<HeroMarkSpec> marks;

  /// 专属操作按钮（例如「朽政四选一」「篡权光环二选一」）。
  final List<HeroButtonSpec> buttons;

  /// 技能面板底部的一句话提示。
  final String? note;

  const HeroPlugin({
    required this.name,
    this.portrait = '',
    this.skills = const [],
    this.marks = const [],
    this.buttons = const [],
    this.note,
  });
}

/// 专属标记的展示样式（「社」金色、「弑」赤红……）。
class HeroMarkSpec {
  final String markName;
  final String label;
  final Color color;
  final IconData? icon;

  const HeroMarkSpec(this.markName, this.label, this.color, {this.icon});
}

/// 专属按钮：id 用于 UI 识别，protocol 是需要发给服务端的指令前缀。
class HeroButtonSpec {
  final String id;
  final String label;
  final String protocol;
  final String tip;

  const HeroButtonSpec({
    required this.id,
    required this.label,
    required this.protocol,
    this.tip = '',
  });
}
