import 'package:flutter/material.dart';

import '../../models/card_catalog.dart';
import '../components/card_face.dart';

/// 【清正】专属四花色看牌面板（对齐《三国杀移动版》原版样式）：
///
/// ```
/// ┌──────────────── 清正 ────────────────┐
/// │ 观看 曹操 的手牌，选择要弃置的一种花色      │
/// │ ┌──────────┐ ┌──────────┐            │
/// │ │ ♠ 黑桃    │ │ ♣ 梅花    │            │
/// │ │ [牌][牌]  │ │ [牌]      │            │
/// │ │ 黑桃牌2张 │ │ 梅花牌1张 │            │
/// │ └──────────┘ └──────────┘            │
/// │ ┌──────────┐ ┌──────────┐            │
/// │ │ ♥ 红桃    │ │ ♦ 方块    │            │
/// │ │ 没有红桃牌│ │ 没有方块牌│            │
/// │ └──────────┘ └──────────┘            │
/// │              【确定】【取消】            │
/// └──────────────────────────────────────┘
/// ```
///
/// 只有「有牌」的花色格可选；没有牌的花色格整体压暗且不可点击。
class QingZhengWatchDialog extends StatefulWidget {
  /// 目标角色名（仅用于副标题）。
  final String targetName;

  /// 四组花色数据：suitKey → 该花色的牌（typeKey / points）。
  final Map<String, List<QingZhengCardInfo>> groups;

  /// 关闭回调：返回选中的花色 key（SPADE / CLUB / HEART / DIAMOND），取消返回 null。
  final ValueChanged<String?> onClose;

  /// 副标题；为空时使用默认的「其只弃 1 张」文案（谋曹操版）。
  final String? subtitle;

  const QingZhengWatchDialog({
    super.key,
    required this.targetName,
    required this.groups,
    required this.onClose,
    this.subtitle,
  });

  @override
  State<QingZhengWatchDialog> createState() => _QingZhengWatchDialogState();
}

/// 面板里一张牌的轻量数据。
class QingZhengCardInfo {
  final String typeKey;
  final String points;

  const QingZhengCardInfo(this.typeKey, this.points);
}

class _QingZhengWatchDialogState extends State<QingZhengWatchDialog> {
  String? _picked;

  /// 展示顺序与移动版一致：黑桃 / 梅花 / 红桃 / 方块。
  static const List<String> _order = <String>['SPADE', 'CLUB', 'HEART', 'DIAMOND'];

  static const Map<String, String> _cn = <String, String>{
    'SPADE': '黑桃',
    'CLUB': '梅花',
    'HEART': '红桃',
    'DIAMOND': '方块',
  };

  static const Map<String, String> _glyph = <String, String>{
    'SPADE': '♠',
    'CLUB': '♣',
    'HEART': '♥',
    'DIAMOND': '♦',
  };

  int _count(String suitKey) => widget.groups[suitKey]?.length ?? 0;

  @override
  Widget build(BuildContext context) {
    final double w = MediaQuery.of(context).size.width;
    final double panelW = w < 700 ? w * 0.92 : 640;
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: panelW,
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xF21A1712), Color(0xF20E0C0A)],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFB08A46), width: 1.4),
            boxShadow: const [
              BoxShadow(color: Color(0xCC000000), blurRadius: 22, spreadRadius: 2),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '清正',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFF0DCA8),
                  letterSpacing: 6,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.subtitle ??
                    '观看 ${widget.targetName} 的手牌，选择要弃置的花色（其只弃 1 张）',
                style: const TextStyle(fontSize: 12, color: Color(0xFFC8B992)),
              ),
              const SizedBox(height: 10),
              for (int row = 0; row < 2; row++)
                Padding(
                  padding: EdgeInsets.only(bottom: row == 0 ? 8 : 0),
                  child: Row(
                    children: [
                      Expanded(child: _cell(_order[row * 2])),
                      const SizedBox(width: 8),
                      Expanded(child: _cell(_order[row * 2 + 1])),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _button(
                    text: '确定',
                    enabled: _picked != null,
                    primary: true,
                    onTap: () => widget.onClose(_picked),
                  ),
                  const SizedBox(width: 12),
                  _button(
                    text: '取消',
                    enabled: true,
                    primary: false,
                    onTap: () => widget.onClose(null),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(String suitKey) {
    final int n = _count(suitKey);
    final bool empty = n == 0;
    final bool selected = _picked == suitKey;
    final bool red = suitKey == 'HEART' || suitKey == 'DIAMOND';
    final Color accent = red ? const Color(0xFFC6453A) : const Color(0xFFB9BEC6);

    return Opacity(
      opacity: empty ? 0.45 : 1,
      child: GestureDetector(
        onTap: empty
            ? null
            : () => setState(() => _picked = selected ? null : suitKey),
        child: Container(
          height: 150,
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          decoration: BoxDecoration(
            color: selected ? const Color(0x33E0C36A) : const Color(0x1AFFFFFF),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: selected ? const Color(0xFFE0C36A) : const Color(0x44B08A46),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    _glyph[suitKey] ?? '',
                    style: TextStyle(fontSize: 14, color: accent, height: 1),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _cn[suitKey] ?? suitKey,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFEADDB4),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  if (empty)
                    const Text(
                      '空',
                      style: TextStyle(fontSize: 10, color: Color(0xFF9A8F76)),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: empty
                    ? Center(
                        child: Text(
                          '没有${_cn[suitKey]}牌',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF8C8168),
                          ),
                        ),
                      )
                    : ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: n,
                        separatorBuilder: (_, __) => const SizedBox(width: 4),
                        itemBuilder: (BuildContext ctx, int i) {
                          final info = widget.groups[suitKey]![i];
                          final name =
                              CardCatalog.of(info.typeKey, info.typeKey).name;
                          return CardFace(
                            typeKey: info.typeKey,
                            name: name,
                            suitSymbol: _glyph[suitKey] ?? '',
                            points: info.points,
                            isRed: red,
                            index: i,
                            showIndex: false,
                            width: 46,
                            height: 64,
                          );
                        },
                      ),
              ),
              const SizedBox(height: 4),
              Text(
                empty ? '没有${_cn[suitKey]}牌' : '${_cn[suitKey]}牌 $n 张',
                style: TextStyle(
                  fontSize: 11,
                  color: empty ? const Color(0xFF8C8168) : const Color(0xFFD9C894),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _button({
    required String text,
    required bool enabled,
    required bool primary,
    required VoidCallback onTap,
  }) {
    final Color bg = primary
        ? (enabled ? const Color(0xFF8A6A2A) : const Color(0xFF3A3326))
        : const Color(0xFF2A2620);
    final Color fg = enabled ? const Color(0xFFF3E7C4) : const Color(0xFF7A7364);
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 104,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: enabled ? const Color(0xFFD3B46A) : const Color(0xFF4A4436),
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13,
            color: fg,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }
}
