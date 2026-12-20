import 'package:flutter/material.dart';

import '../../models/player_mark.dart';
import 'global_overlay.dart';

/// 武将卡上的通用状态标记条（古风暗褐渐变 + 细金描边）。
///
/// 表面只显示「标记名 + 数量/进度」（例如 `义绝 1`、`武圣 2/3`），
/// 绝不显示角色名或 `P_xxx` 之类的底层 ID；点击后由 [showMarkDetail] 弹出详情。
class PlayerMarkBadge extends StatelessWidget {
  final PlayerMark mark;
  final VoidCallback? onTap;

  /// 与武将卡一致的整体缩放系数。
  final double scale;

  const PlayerMarkBadge({
    super.key,
    required this.mark,
    this.onTap,
    this.scale = 1.0,
  });

  static const Color _edge = Color(0xFFC9A227);
  static const List<Color> _fill = <Color>[Color(0xE65A3B1B), Color(0xE63A2410)];
  static const Color _text = Color(0xFFFFE9B8);

  /// 个别标记的专属配色，其余沿用默认的暗褐渐变 + 金边。
  ///
  /// 【谋大乔·流离】用绿色系：一眼区分「保护/转移」类标记，在暗色牌桌上也醒目。
  static const Map<String, _MarkPalette> _palettes = <String, _MarkPalette>{
    '流离': _MarkPalette(
      edge: Color(0xFF4C9F6A),
      fill: <Color>[Color(0xE61D4A2E), Color(0xE6122E1C)],
      text: Color(0xFFD9F7DE),
    ),
  };

  static const _MarkPalette _defaultPalette = _MarkPalette(
    edge: _edge,
    fill: _fill,
    text: _text,
  );

  static _MarkPalette _paletteOf(String name) {
    final String trimmed = name.trim();
    final _MarkPalette? exact = _palettes[trimmed];
    if (exact != null) return exact;
    for (final MapEntry<String, _MarkPalette> e in _palettes.entries) {
      if (trimmed.startsWith(e.key)) return e.value;
    }
    return _defaultPalette;
  }

  /// 进度型数量（如 `20/99`）的正则：解析出「当前值 / 上限」。
  static final RegExp _progressRe = RegExp(r'^\s*(\d+)\s*/\s*(\d+)\s*$');

  /// 数量是否为「当前值/上限」型进度（高数值也能完整展示，如 `道心 20/99`）。
  static (int, int)? parseProgress(String count) {
    final m = _progressRe.firstMatch(count);
    if (m == null) return null;
    final a = int.tryParse(m.group(1)!);
    final b = int.tryParse(m.group(2)!);
    if (a == null || b == null || b <= 0) return null;
    return (a, b);
  }

  @override
  Widget build(BuildContext context) {
    final double k = scale;
    final progress = parseProgress(mark.count);
    final _MarkPalette palette = _paletteOf(mark.name);
    final Widget badge = Container(
      padding: EdgeInsets.symmetric(horizontal: 4 * k, vertical: 1.6 * k),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: palette.fill, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(3 * k),
        border: Border.all(color: palette.edge.withValues(alpha: 0.75), width: 0.8),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 3 * k, offset: Offset(0, 1 * k)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            mark.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 7.6 * k,
              height: 1.05,
              color: palette.text,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
          // 进度条：`20/99` 这类高数值进度在徽章下方画一条细金线，读数仍完整显示在上方。
          if (progress != null)
            Padding(
              padding: EdgeInsets.only(top: 1.4 * k),
              child: SizedBox(
                width: 46 * k,
                height: 2.6 * k,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(1.4 * k),
                  child: Stack(
                    children: <Widget>[
                      const Positioned.fill(
                        child: ColoredBox(color: Color(0x55FFFFFF)),
                      ),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: (progress.$1 / progress.$2).clamp(0.0, 1.0),
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: <Color>[Color(0xFFFFE082), Color(0xFFD4AF37)],
                            ),
                          ),
                          child: SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    Widget result = badge;
    if (onTap != null) {
      result = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: MouseRegion(cursor: SystemMouseCursors.click, child: badge),
      );
    }
    // 悬停（桌面）/ 长按（触屏）都能看到标记说明：不强制要求「点开」。
    // Tooltip 默认在桌面端鼠标悬停时出现、在 Android 上长按触发。
    final String tip =
        mark.desc.isEmpty ? mark.name : '${mark.name}：${mark.desc}';
    return Tooltip(
      message: tip,
      waitDuration: const Duration(milliseconds: 300),
      child: result,
    );
  }
}

/// 单个标记徽章的配色组（描边 / 渐变底 / 文字）。
class _MarkPalette {
  final Color edge;
  final List<Color> fill;
  final Color text;

  const _MarkPalette({
    required this.edge,
    required this.fill,
    required this.text,
  });
}

/// 点击标记后的轻量悬浮详情卡：标题 / 效果说明 / 已记录角色名单。
/// 走全局浮层（非路由 Dialog），打开/关闭不触发牌桌任何重建。
Future<void> showMarkDetail(BuildContext context, PlayerMark mark) {
  return GlobalOverlays.instance.push<void>(
    (ctx) => OverlayShell(
      title: mark.name,
      subtitle: mark.count.isEmpty ? '标记详情' : mark.count,
      width: 470,
      height: 300,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              mark.desc.isEmpty ? '暂无效果说明。' : mark.desc,
              style: const TextStyle(
                  fontSize: 12, height: 1.45, color: kOverlayText),
            ),
            const SizedBox(height: 10),
            Text(
              mark.targets.isEmpty
                  ? '已记录角色：暂无'
                  : '已记录角色：${mark.targets.join('、')}',
              style: const TextStyle(
                  fontSize: 11.5, height: 1.4, color: kOverlayMuted),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        OverlayButton(
          label: '关闭',
          onTap: () => GlobalOverlays.instance.pop<void>(),
        ),
      ],
    ),
    barrierDismissible: true,
    name: 'mark:detail',
  );
}
