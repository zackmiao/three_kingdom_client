import 'package:flutter/material.dart';
import '../../models/card_catalog.dart';
import '../components/card_face.dart';
import '../components/global_overlay.dart';

/// ASK_TARGET_ZONE 的客户端状态（支持「连续多选，弹窗不关闭」）：
/// payload 格式：`目标名|手牌数;装备(A:名,B:名);判定(A:名)|action|title|remaining`
/// 末尾三段为可选元数据（action = discard / gain，remaining = 还需选择的张数）。
class _ZonePickState {
  final String targetName;
  final int handCount;
  final List<String> equipList;
  final List<String> judgeList;
  final String action;
  final String title;
  final int remaining;

  const _ZonePickState({
    required this.targetName,
    required this.handCount,
    required this.equipList,
    required this.judgeList,
    required this.action,
    required this.title,
    required this.remaining,
  });

  int get totalRemainingCards =>
      handCount + equipList.length + judgeList.length;

  bool get isGain => action == 'gain';
}

class TargetZoneDialog {
  static ValueNotifier<_ZonePickState?>? _notifier;

  static void show(
      BuildContext context, String rawData, Function(String) onChoice) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      final parsed = _parse(rawData);
      if (parsed == null) return;

      // 连选：弹窗已打开时只刷新剩余牌列表，不重新 push（GlobalOverlays 同名防重）。
      if (GlobalOverlays.instance.topName == 'target:zone' &&
          _notifier != null) {
        _notifier!.value = parsed;
        return;
      }

      final ValueNotifier<_ZonePickState?> notifier =
          ValueNotifier<_ZonePickState?>(parsed);
      _notifier = notifier;
      GlobalOverlays.instance
          .push<void>(
            (ctx) => _ZonePickOverlay(notifier: notifier, onChoice: onChoice),
            barrierDismissible: false,
            name: 'target:zone',
          )
          .whenComplete(() {
        if (identical(_notifier, notifier)) _notifier = null;
      });
    });
  }

  static _ZonePickState? _parse(String rawData) {
    final parts = rawData.split('|');
    if (parts.length < 2) return null;
    final subParts = parts[1].split(';');
    final handCount = int.tryParse(subParts[0]) ?? 0;
    final equipStr = subParts.length > 1 ? subParts[1] : '';
    final judgeStr = subParts.length > 2 ? subParts[2] : '';
    return _ZonePickState(
      targetName: parts[0],
      handCount: handCount,
      equipList: equipStr.isNotEmpty ? equipStr.split(',') : const <String>[],
      judgeList: judgeStr.isNotEmpty ? judgeStr.split(',') : const <String>[],
      action: parts.length > 2 && parts[2].isNotEmpty ? parts[2] : 'discard',
      title: parts.length > 3 && parts[3].isNotEmpty ? parts[3] : '选择区域',
      remaining: parts.length > 4
          ? (int.tryParse(parts[4]) ?? 1).clamp(1, 99)
          : 1,
    );
  }
}

class _ZonePickOverlay extends StatelessWidget {
  const _ZonePickOverlay({required this.notifier, required this.onChoice});

  final ValueNotifier<_ZonePickState?> notifier;
  final Function(String) onChoice;

  void _reply(_ZonePickState st, String token, _ZonePickState next) {
    if (st.remaining <= 1 || next.totalRemainingCards <= 0) {
      GlobalOverlays.instance.pop<void>();
    } else {
      notifier.value = next;
    }
    onChoice(token);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<_ZonePickState?>(
      valueListenable: notifier,
      builder: (context, st, _) {
        if (st == null) return const SizedBox.shrink();
        final String verb = st.isGain ? '获得' : '弃置';
        final String countHint =
            st.remaining > 1 ? '（还需选择 ${st.remaining} 张）' : '';

        Widget sectionTitle(String text, Color color) => Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 2),
              child: Text(text,
                  style: TextStyle(
                      color: color, fontSize: 12.5, fontWeight: FontWeight.bold)),
            );

        Widget miniCard({
          required String? typeKey,
          required String name,
          required VoidCallback onTap,
        }) {
          return Padding(
            padding: const EdgeInsets.only(right: 10, bottom: 6),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: onTap,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (typeKey != null && CardFace.hasArt(typeKey))
                      CardFace(
                        typeKey: typeKey,
                        name: name,
                        suitSymbol: '',
                        points: '',
                        isRed: false,
                        index: 0,
                        showIndex: false,
                        showCorner: false,
                        width: 78,
                        height: 110,
                      )
                    else
                      Container(
                        width: 78,
                        height: 110,
                        decoration: BoxDecoration(
                          color: kOverlayInkRaised,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0x66FFD9A0)),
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
                    const SizedBox(height: 3),
                    Text(name,
                        style: const TextStyle(
                            color: kOverlayMuted, fontSize: 10)),
                  ],
                ),
              ),
            ),
          );
        }

        return OverlayShell(
          title: st.title,
          subtitle:
              '请选择要$verb $st.targetName 的一张牌 $countHint',
          width: 740,
          height: 600,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                sectionTitle('【手牌区】暗置盲选', const Color(0xFFFFD9A0)),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(st.handCount, (index) {
                    return MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () {
                          final next = _ZonePickState(
                            targetName: st.targetName,
                            handCount: st.handCount - 1,
                            equipList: st.equipList,
                            judgeList: st.judgeList,
                            action: st.action,
                            title: st.title,
                            remaining: st.remaining - 1,
                          );
                          _reply(st, 'HAND:$index', next);
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 62,
                              height: 88,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                color: kOverlayInkRaised,
                                border: Border.all(
                                    color: const Color(0xFFFFD54F), width: 1.2),
                              ),
                              child: const Center(
                                child: Text('三',
                                    style: TextStyle(
                                        color: Color(0x99FFD54F),
                                        fontSize: 24,
                                        fontWeight: FontWeight.w900)),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text('手牌 ${index + 1}',
                                style: const TextStyle(
                                    color: kOverlayMuted, fontSize: 10)),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
                const Divider(color: Colors.white24, height: 22),
                sectionTitle('【装备区】', const Color(0xFF80CBC4)),
                if (st.equipList.isEmpty)
                  const Text('无装备',
                      style: TextStyle(color: kOverlayMuted, fontSize: 11.5))
                else
                  Wrap(
                    spacing: 0,
                    children: st.equipList.map((eq) {
                      final eqParts = eq.split(':');
                      final name = eqParts.length > 1 ? eqParts[1] : eqParts[0];
                      return miniCard(
                        typeKey: CardCatalog.typeKeyOfName(name),
                        name: name,
                        onTap: () {
                          final next = _ZonePickState(
                            targetName: st.targetName,
                            handCount: st.handCount,
                            equipList: List<String>.of(st.equipList)
                              ..remove(eq),
                            judgeList: st.judgeList,
                            action: st.action,
                            title: st.title,
                            remaining: st.remaining - 1,
                          );
                          _reply(st, 'EQUIP:${eqParts[0]}', next);
                        },
                      );
                    }).toList(),
                  ),
                const Divider(color: Colors.white24, height: 22),
                sectionTitle('【判定区】', const Color(0xFFFFAB91)),
                if (st.judgeList.isEmpty)
                  const Text('无延时锦囊',
                      style: TextStyle(color: kOverlayMuted, fontSize: 11.5))
                else
                  Wrap(
                    spacing: 0,
                    children: List.generate(st.judgeList.length, (idx) {
                      final jParts = st.judgeList[idx].split(':');
                      final name = jParts.length > 1 ? jParts[1] : jParts[0];
                      return miniCard(
                        typeKey: CardCatalog.typeKeyOfName(name),
                        name: name,
                        onTap: () {
                          final next = _ZonePickState(
                            targetName: st.targetName,
                            handCount: st.handCount,
                            equipList: st.equipList,
                            judgeList: List<String>.of(st.judgeList)
                              ..removeAt(idx),
                            action: st.action,
                            title: st.title,
                            remaining: st.remaining - 1,
                          );
                          _reply(st, 'JUDGE:$idx', next);
                        },
                      );
                    }),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
