/// 武将卡上的状态标记（结构化）。
///
/// 服务端 `MARKS:` 段的新格式为 `标记名^数量^效果说明^关联角色名(用 / 分隔)`，
/// 多个标记用 `,` 连接（字段分隔符**不能**用 `|`，那是 SYNC_STATE 的字段分隔符）；
/// 旧格式 `名字` 或 `名字*N` 仍兼容解析。
class PlayerMark {
  final String name;

  /// 数量或进度文本，例如 `1`、`2/3`、`+1`。
  final String count;
  final String desc;
  final List<String> targets;

  const PlayerMark({
    required this.name,
    this.count = '',
    this.desc = '',
    this.targets = const <String>[],
  });

  /// 标记条表面文字：只显示「名称 + 数量/进度」（如 `义绝 1`、`武圣 2/3`），
  /// 绝不拼接角色名或 `P_xxx` 之类的底层 ID。
  String get label => count.isEmpty ? name : '$name $count';

  bool get hasDetail => desc.isNotEmpty || targets.isNotEmpty;

  /// 解析整段 `MARKS:` 内容（新格式优先，兼容旧的 `名字` / `名字*N`）。
  static List<PlayerMark> parseList(String raw) {
    if (raw.trim().isEmpty) return const <PlayerMark>[];
    final out = <PlayerMark>[];
    for (final token in raw.split(',')) {
      final t = token.trim();
      if (t.isEmpty) continue;
      // 新格式：名^数量^说明^名单（`|` 仅作旧包兼容）
      final sep = t.contains('^') ? '^' : (t.contains('|') ? '|' : null);
      if (sep != null) {
        final p = t.split(sep);
        final name = p.isNotEmpty ? p[0].trim() : '';
        if (name.isEmpty) continue;
        final count = p.length > 1 ? p[1].trim() : '';
        final desc = p.length > 2 ? p[2].trim() : '';
        final targets = (p.length > 3 && p[3].trim().isNotEmpty)
            ? p[3].split('/').map((s) => s.trim()).where((s) => s.isNotEmpty).toList()
            : const <String>[];
        out.add(PlayerMark(name: name, count: count, desc: desc, targets: targets));
        continue;
      }
      // 旧格式：名字 或 名字*N
      final star = t.lastIndexOf('*');
      if (star > 0 && star < t.length - 1) {
        final value = int.tryParse(t.substring(star + 1).trim());
        if (value != null) {
          out.add(PlayerMark(name: t.substring(0, star).trim(), count: '$value'));
          continue;
        }
      }
      out.add(PlayerMark(name: t));
    }
    return out;
  }
}
