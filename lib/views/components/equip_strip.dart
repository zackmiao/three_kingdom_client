import 'package:flutter/material.dart';

/// 装备浓缩条的一行：例如 `⚔ ♣A 诸葛连弩`。
class EquipStripRow {
  const EquipStripRow({
    required this.icon,
    required this.slotKey,
    required this.name,
    this.suitSymbol = '',
    this.point = '',
    this.isRed = false,
    this.highlighted = false,
    this.abolished = false,
    this.onTap,
    this.tooltip,
  });

  /// 槽位图标：⚔ 武器 / 🛡 防具 / 🐎 -1 马 / 🐴 +1 马
  final String icon;

  /// WEAPON / ARMOR / OFFENSIVE_HORSE / DEFENSIVE_HORSE
  final String slotKey;
  final String name;
  final String suitSymbol;
  final String point;
  final bool isRed;

  /// 可点选态的选中高亮（据守 / 贯石斧 / 破降）
  final bool highlighted;
  final bool abolished;
  final VoidCallback? onTap;
  final String? tooltip;
}

/// 统一装备栏渲染（主视角与对手共用同一套）：
/// 半透明黑底、嵌在武将卡底部内侧（覆盖原画下沿），
/// 只渲染有装备（或已废除）的槽位行：`⚔ ♣A 诸葛连弩` / `🛡 ♣2 仁王盾` / `🐎 -1 ♥5 赤兔`。
class EquipStrip extends StatelessWidget {
  const EquipStrip({
    super.key,
    required this.rows,
    this.scale = 1.0,
    this.rowHeight,
    this.trailing,
  });

  final List<EquipStripRow> rows;
  final double scale;
  final double? rowHeight;

  /// 可选角标（对手席位卡右下角「①②…」座次字符）
  final Widget? trailing;

  /// 装备栏实际占用的高度（行高 + 上下内边距），供席位卡把
  /// 手牌数 / 昵称 / 座次等底部元素上移让出安全区，互不遮挡。
  static double heightFor(int rows, double scale) {
    final int n = rows < 0 ? 0 : rows;
    return n * 18 * scale + 4 * scale;
  }

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty && trailing == null) return const SizedBox.shrink();
    final double h = rowHeight ?? 18 * scale;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 2 * scale),
      padding: EdgeInsets.symmetric(vertical: 2 * scale, horizontal: 2 * scale),
      decoration: const BoxDecoration(
        color: Color(0xB3060402),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(6)),
      ),
      child: Stack(
        alignment: Alignment.bottomRight,
        children: <Widget>[
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final r in rows) _row(r, h),
              if (rows.isEmpty) SizedBox(height: h),
            ],
          ),
          if (trailing != null)
            Positioned(right: 3 * scale, bottom: 1 * scale, child: trailing!),
        ],
      ),
    );
  }

  Widget _row(EquipStripRow r, double h) {
    final Widget body = GestureDetector(
      behavior: r.onTap == null ? HitTestBehavior.deferToChild : HitTestBehavior.opaque,
      onTap: r.onTap,
      child: Container(
        height: h,
        padding: EdgeInsets.symmetric(horizontal: 4 * scale),
        decoration: BoxDecoration(
          color: r.highlighted
              ? const Color(0x66FFC94D)
              : (r.abolished ? const Color(0x447F1D1D) : Colors.transparent),
          borderRadius: BorderRadius.circular(3),
          border: r.highlighted
              ? Border.all(color: const Color(0xFFFFC94D), width: 1.0)
              : null,
        ),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 14 * scale,
              child: Text(r.icon,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10 * scale, height: 1.1)),
            ),
            const SizedBox(width: 2),
            if (!r.abolished && (r.suitSymbol.isNotEmpty || r.point.isNotEmpty)) ...<Widget>[
              Text('${r.suitSymbol}${r.point}',
                  style: TextStyle(
                      fontSize: 10 * scale,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                      color: r.isRed
                          ? const Color(0xFFFF8A80)
                          : const Color(0xFFF0E3C2))),
              const SizedBox(width: 3),
            ],
            Expanded(
              child: Text(r.abolished ? '已废除' : r.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 10 * scale,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: r.abolished
                          ? const Color(0xFFFF8A80)
                          : const Color(0xFFFFF3C4))),
            ),
            if (trailing != null) SizedBox(width: 12 * scale),
          ],
        ),
      ),
    );
    if (r.tooltip == null) return body;
    return Tooltip(message: r.tooltip!, child: body);
  }
}
