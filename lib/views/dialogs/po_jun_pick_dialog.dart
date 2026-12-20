import 'package:flutter/material.dart';

import '../components/card_face.dart';
import '../components/global_overlay.dart';

/// 【界徐盛 · 破军】专用横排手牌/装备扣置面板。
///
/// 与【顺手牵羊 / 过河拆桥】的选择面板同一套视觉：顶部标题，主体按区域分行
/// 展示对方的手牌区（暗置背面）与装备区（明牌），可点选多张并高亮；
/// 底部动态提示「请选择至多 X 张牌（当前还可以选择 Y 张）」，点【确定】后把
/// 选中的下标按「手牌在前、装备在后」的顺序回给服务端。
class PoJunPickDialog {
  /// [rawData] 形如：
  /// `【破军】请选择至多 3 张牌（当前还可以选择 3 张）|2;WEAPON:QING_GANG_JIAN:青釭剑|曹操`
  /// 第二段是「手牌数;槽位:typeKey:装备名,槽位:typeKey:装备名」，第三段是目标武将名。
  static void show(
      BuildContext context, String rawData, Function(String) onChoice) {
    final parts = rawData.split('|');
    if (parts.length < 2) return;
    final prompt = parts[0];
    final skillTitleMatch = RegExp(r'【([^】]+)】').firstMatch(prompt);
    final skillTitle = skillTitleMatch?.group(1) ?? '破军';

    final maxMatch = RegExp(r'至多\s*(\d+)\s*张').firstMatch(prompt);
    final maxPick = int.tryParse(maxMatch?.group(1) ?? '') ?? 1;

    final desc = parts[1].split(';');
    final int handCount = int.tryParse(desc.isNotEmpty ? desc[0].trim() : '') ?? 0;
    final String equipRaw = desc.length > 1 ? desc[1].trim() : '';
    final List<String> equips =
        equipRaw.isEmpty ? const <String>[] : equipRaw.split(',');
    final String targetName = parts.length > 2 && parts[2].trim().isNotEmpty
        ? parts[2].trim()
        : '目标';

    if (handCount + equips.length == 0) {
      onChoice('');
      return;
    }

    GlobalOverlays.instance.push<void>(
      (ctx) => _PoJunPickBody(
        title: skillTitle,
        targetName: targetName,
        handCount: handCount,
        equips: equips,
        maxPick: maxPick,
        onConfirm: (indices) {
          GlobalOverlays.instance.pop<void>();
          onChoice(indices.join(','));
        },
        onCancel: () {
          GlobalOverlays.instance.pop<void>();
          onChoice('');
        },
      ),
      barrierDismissible: false,
      name: 'pojun:pick',
    );
  }
}

class _PoJunPickBody extends StatefulWidget {
  const _PoJunPickBody({
    required this.title,
    required this.targetName,
    required this.handCount,
    required this.equips,
    required this.maxPick,
    required this.onConfirm,
    required this.onCancel,
  });

  final String title;
  final String targetName;
  final int handCount;
  final List<String> equips;
  final int maxPick;
  final ValueChanged<List<int>> onConfirm;
  final VoidCallback onCancel;

  @override
  State<_PoJunPickBody> createState() => _PoJunPickBodyState();
}

class _PoJunPickBodyState extends State<_PoJunPickBody> {
  final Set<int> _picked = <int>{};

  int get _left => widget.maxPick - _picked.length;

  void _toggle(int index) {
    setState(() {
      if (_picked.contains(index)) {
        _picked.remove(index);
      } else if (_picked.length < widget.maxPick) {
        _picked.add(index);
      }
    });
  }

  Widget _sectionTitle(String text, Color color) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 2),
        child: Text(text,
            style: TextStyle(
                color: color, fontSize: 12.5, fontWeight: FontWeight.bold)),
      );

  Widget _frame({required bool picked, required Widget child}) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          color: picked ? const Color(0x59D4AF37) : Colors.transparent,
          border: Border.all(
            color: picked ? const Color(0xFFE0C36A) : const Color(0x33FFD9A0),
            width: picked ? 2 : 1,
          ),
        ),
        padding: const EdgeInsets.all(3),
        child: child,
      );

  Widget _handBack(int index) {
    final picked = _picked.contains(index);
    return Padding(
      padding: const EdgeInsets.only(right: 10, bottom: 8),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => _toggle(index),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _frame(
                picked: picked,
                child: Container(
                  width: 62,
                  height: 88,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF2A2116), Color(0xFF120D07)],
                    ),
                  ),
                  child: const Center(
                    child: Text('三',
                        style: TextStyle(
                            color: Color(0x99FFD54F),
                            fontSize: 24,
                            fontWeight: FontWeight.w900)),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text('手牌 ${index + 1}',
                  style: const TextStyle(color: kOverlayMuted, fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _equipCard(int equipIndex, String raw) {
    final int index = widget.handCount + equipIndex;
    final picked = _picked.contains(index);
    final parts = raw.split(':');
    final typeKey = parts.length > 1 ? parts[1].trim() : '';
    final name = parts.length > 2 ? parts[2].trim() : (parts[0].trim());
    return Padding(
      padding: const EdgeInsets.only(right: 10, bottom: 8),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => _toggle(index),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _frame(
                picked: picked,
                child: CardFace.hasArt(typeKey)
                    ? CardFace(
                        typeKey: typeKey,
                        name: name,
                        suitSymbol: '',
                        points: '',
                        isRed: false,
                        index: 0,
                        showIndex: false,
                        showCorner: false,
                        width: 62,
                        height: 88,
                      )
                    : Container(
                        width: 62,
                        height: 88,
                        decoration: BoxDecoration(
                          color: kOverlayInkRaised,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Text(name,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: kOverlayMuted, fontSize: 11)),
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 3),
              Text(name,
                  style: const TextStyle(color: kOverlayMuted, fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(String text,
      {required bool enabled, required bool primary, VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: MouseRegion(
        cursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: GestureDetector(
          onTap: enabled ? onTap : null,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 22, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              color: enabled
                  ? (primary ? const Color(0xFF3A2C10) : kOverlayInkRaised)
                  : const Color(0x33FFFFFF),
              border: Border.all(
                  color: enabled
                      ? (primary ? kOverlayGold : kOverlayGoldDim)
                      : const Color(0x33FFFFFF)),
            ),
            child: Text(text,
                style: TextStyle(
                    color: enabled
                        ? (primary ? kOverlayGold : kOverlayText)
                        : kOverlayMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OverlayShell(
      title: widget.title,
      subtitle: '选择要扣置于 ${widget.targetName} 武将牌上的牌（本回合结束时归还）',
      width: 760,
      height: 560,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.max,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _sectionTitle('【手牌区】暗置盲选', const Color(0xFFFFD9A0)),
                  if (widget.handCount == 0)
                    const Text('对方没有手牌',
                        style:
                            TextStyle(color: kOverlayMuted, fontSize: 11.5))
                  else
                    Wrap(
                      spacing: 0,
                      children: [
                        for (int i = 0; i < widget.handCount; i++) _handBack(i),
                      ],
                    ),
                  const Divider(color: Colors.white24, height: 22),
                  _sectionTitle('【装备区】', const Color(0xFF80CBC4)),
                  if (widget.equips.isEmpty)
                    const Text('对方没有装备',
                        style:
                            TextStyle(color: kOverlayMuted, fontSize: 11.5))
                  else
                    Wrap(
                      spacing: 0,
                      children: [
                        for (int i = 0; i < widget.equips.length; i++)
                          _equipCard(i, widget.equips[i]),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.only(top: 8),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0x33FFD9A0))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '请选择至多 ${widget.maxPick} 张牌（当前还可以选择 ${_left < 0 ? 0 : _left} 张）'
                    '，已选 ${_picked.length} 张',
                    style: TextStyle(
                        color: _picked.isEmpty
                            ? kOverlayMuted
                            : const Color(0xFFE0C36A),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600),
                  ),
                ),
                _button('确定',
                    enabled: _picked.isNotEmpty && _picked.length <= widget.maxPick,
                    primary: true,
                    onTap: () {
                      final list = _picked.toList()..sort();
                      widget.onConfirm(list);
                    }),
                _button('取消', enabled: true, primary: false, onTap: widget.onCancel),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
