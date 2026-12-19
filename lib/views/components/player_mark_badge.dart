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

  @override
  Widget build(BuildContext context) {
    final double k = scale;
    final badge = Container(
      padding: EdgeInsets.symmetric(horizontal: 4 * k, vertical: 1.6 * k),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: _fill, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(3 * k),
        border: Border.all(color: _edge.withValues(alpha: 0.75), width: 0.8),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 3 * k, offset: Offset(0, 1 * k)),
        ],
      ),
      child: Text(
        mark.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 7.6 * k,
          height: 1.05,
          color: const Color(0xFFFFE9B8),
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
    if (onTap == null) return badge;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: MouseRegion(cursor: SystemMouseCursors.click, child: badge),
    );
  }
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
