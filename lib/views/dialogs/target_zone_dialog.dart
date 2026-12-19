import 'package:flutter/material.dart';
import '../../models/card_catalog.dart';
import '../components/card_face.dart';
import '../components/global_overlay.dart';

class TargetZoneDialog {
  static void show(BuildContext context, String rawData, Function(String) onChoice) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      final parts = rawData.split('|');
      if (parts.length < 2) return;
      final targetName = parts[0];
      final subParts = parts[1].split(';');

      final handCount = int.tryParse(subParts[0]) ?? 0;
      final equipStr = subParts.length > 1 ? subParts[1] : "";
      final judgeStr = subParts.length > 2 ? subParts[2] : "";

      final equipList = equipStr.isNotEmpty ? equipStr.split(',') : <String>[];
      final judgeList = judgeStr.isNotEmpty ? judgeStr.split(',') : <String>[];

      // 全局浮层（非路由 Dialog）：固定安全区尺寸 + 单一滚动区
      GlobalOverlays.instance.push<void>(
        (ctx) {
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
            title: '选择区域',
            subtitle: '请选择 $targetName 的一张牌',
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
                    children: List.generate(handCount, (index) {
                      return MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () {
                            GlobalOverlays.instance.pop<void>();
                            onChoice('HAND:$index');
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
                  if (equipList.isEmpty)
                    const Text('无装备',
                        style: TextStyle(color: kOverlayMuted, fontSize: 11.5))
                  else
                    Wrap(
                      spacing: 0,
                      children: equipList.map((eq) {
                        final eqParts = eq.split(':');
                        final name = eqParts.length > 1 ? eqParts[1] : eqParts[0];
                        return miniCard(
                          typeKey: CardCatalog.typeKeyOfName(name),
                          name: name,
                          onTap: () {
                            GlobalOverlays.instance.pop<void>();
                            onChoice('EQUIP:${eqParts[0]}');
                          },
                        );
                      }).toList(),
                    ),
                  const Divider(color: Colors.white24, height: 22),
                  sectionTitle('【判定区】', const Color(0xFFFFAB91)),
                  if (judgeList.isEmpty)
                    const Text('无延时锦囊',
                        style: TextStyle(color: kOverlayMuted, fontSize: 11.5))
                  else
                    Wrap(
                      spacing: 0,
                      children: List.generate(judgeList.length, (idx) {
                        final jParts = judgeList[idx].split(':');
                        final name = jParts.length > 1 ? jParts[1] : jParts[0];
                        return miniCard(
                          typeKey: CardCatalog.typeKeyOfName(name),
                          name: name,
                          onTap: () {
                            GlobalOverlays.instance.pop<void>();
                            onChoice('JUDGE:$idx');
                          },
                        );
                      }),
                    ),
                ],
              ),
            ),
          );
        },
        barrierDismissible: false,
        name: 'target:zone',
      );
    });
  }
}
