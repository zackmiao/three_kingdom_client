/// 全局光环（服务端 `SYNC_STATE` 的 `AURAS:` 段下发）。
///
/// 协议格式：`AURAS:光环名^效果说明,光环名2^效果说明2`（用 `,` 分隔多条，
/// 用 `^` 分隔名称与说明；也兼容旧的 `名|说明` 写法）。
/// 只有名称时，说明取 [defaultDescs] 里的兜底文案。
///
/// 例：`AURAS:向死存魏^全场【闪】【桃】【酒】已移出游戏`
class GlobalAura {
  final String name;

  /// 效果说明（为空时回退到 [defaultDescs]）。
  final String desc;

  const GlobalAura({required this.name, this.desc = ''});

  /// 已知全局光环的默认说明（服务端只下发名称时的兜底文案）。
  static const Map<String, String> defaultDescs = <String, String>{
    '向死存魏': '全场【闪】【桃】【酒】已移出游戏',
  };

  /// 给玩家看的完整说明。
  String get description => desc.isNotEmpty ? desc : (defaultDescs[name] ?? '');

  /// 解析整段 `AURAS:` 内容。
  static List<GlobalAura> parseList(String raw) {
    if (raw.trim().isEmpty) return const <GlobalAura>[];
    final List<GlobalAura> out = <GlobalAura>[];
    for (final token in raw.split(',')) {
      final String t = token.trim();
      if (t.isEmpty) continue;
      final String sep = t.contains('^') ? '^' : (t.contains('|') ? '|' : '');
      String name = t;
      String desc = '';
      if (sep.isNotEmpty) {
        final List<String> p = t.split(sep);
        name = p.isNotEmpty ? p[0].trim() : '';
        desc = p.length > 1 ? p.sublist(1).join(sep).trim() : '';
      }
      if (name.isEmpty) continue;
      if (out.any((a) => a.name == name)) continue;
      out.add(GlobalAura(name: name, desc: desc));
    }
    return out;
  }
}
