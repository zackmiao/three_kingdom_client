import 'package:flutter/material.dart';

import '../../models/player_mark.dart';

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
Future<void> showMarkDetail(BuildContext context, PlayerMark mark) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.18),
    barrierDismissible: true,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: Container(
        width: 320,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: <Color>[Color(0xF22B1F12), Color(0xF21C1409)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFC9A227).withValues(alpha: 0.8), width: 1.2),
          boxShadow: const [
            BoxShadow(color: Color(0x99000000), blurRadius: 18, offset: Offset(0, 6)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.local_fire_department, size: 16, color: Color(0xFFFFD54F)),
              const SizedBox(width: 6),
              Text('【${mark.name}】',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFFFFE9B8))),
              const Spacer(),
              if (mark.count.isNotEmpty)
                Text(mark.count,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF9CCC65))),
            ]),
            const SizedBox(height: 8),
            Text(
              mark.desc.isEmpty ? '暂无效果说明。' : mark.desc,
              style: const TextStyle(fontSize: 12, height: 1.45, color: Color(0xFFE6D3B3)),
            ),
            const SizedBox(height: 10),
            Text(
              mark.targets.isEmpty ? '已记录角色：暂无' : '已记录角色：${mark.targets.join('、')}',
              style: const TextStyle(fontSize: 11.5, height: 1.4, color: Color(0xFFC8B48A)),
            ),
            const SizedBox(height: 6),
            const Text('点击空白处关闭',
                style: TextStyle(fontSize: 10, color: Color(0x88C8B48A))),
          ],
        ),
      ),
    ),
  );
}
