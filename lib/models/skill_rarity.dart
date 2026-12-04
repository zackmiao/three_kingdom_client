import 'package:flutter/material.dart';

/// 技能品阶（7 阶）：与服务端 `SkillRarity` 的 key 一一对应。
enum SkillRarity {
  common('COMMON', '普通', Color(0xFFB0BEC5), Color(0xFFB0BEC5), Color(0xFF78909C)),
  rare('RARE', '稀有', Color(0xFF4CAF50), Color(0xFF81C784), Color(0xFF2E7D32)),
  uncommon('UNCOMMON', '罕见', Color(0xFF2196F3), Color(0xFF64B5F6), Color(0xFF1565C0)),
  epic('EPIC', '史诗', Color(0xFF9C27B0), Color(0xFFCE93D8), Color(0xFF6A1B9A)),
  legendary('LEGENDARY', '传说', Color(0xFFFF9800), Color(0xFFFFC94D), Color(0xFFE65100)),
  mythic('MYTHIC', '神话', Color(0xFFFF3D00), Color(0xFFFF8A65), Color(0xFFB71C1C)),
  eternal('ETERNAL', '永恒', Color(0xFFE040FB), Color(0xFFFFD740), Color(0xFF7B1FA2));

  const SkillRarity(this.key, this.label, this.color, this.highlight, this.deep);

  /// 协议里的 key（COMMON / RARE / ...）。
  final String key;

  /// 中文名（普通 / 稀有 / …）。
  final String label;

  /// 主色。
  final Color color;

  /// 高光色（渐变的另一端）。
  final Color highlight;

  /// 深色（阴影/描边用）。
  final Color deep;

  /// 高阶技能带微光描边。
  bool get glowing =>
      this == epic || this == legendary || this == mythic || this == eternal;

  /// 永恒用七彩流光边框，其余用「主色 → 高光」渐变。
  List<Color> get borderColors => this == eternal
      ? const [Color(0xFFE040FB), Color(0xFF40C4FF), Color(0xFFFFD740), Color(0xFFE040FB)]
      : [color, highlight];

  /// 从服务端 key / 中文名解析，未知按普通处理。
  static SkillRarity parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return SkillRarity.common;
    final v = raw.trim();
    for (final r in SkillRarity.values) {
      if (r.key == v.toUpperCase() || r.label == v) return r;
    }
    return SkillRarity.common;
  }

  /// 该字符串是否是协议里的品阶 key（用于把技能描述与末尾品阶拆开）。
  static bool isKey(String? raw) {
    if (raw == null) return false;
    final v = raw.trim().toUpperCase();
    for (final r in SkillRarity.values) {
      if (r.key == v) return true;
    }
    return false;
  }
}
