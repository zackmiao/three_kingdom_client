import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'global_overlay.dart';

/// 技能选牌舞台的统一外框：居中技能名标题（带 ▾）+ 主体 + 规则/提示 +
/// 倒计时读条 + 居中的【确定】/【取消】。
///
/// 用于复刻移动版「技能选牌」弹窗（【杨彪·让节】【神甘宁·魄袭】等）：
/// - 标题居中显示（`技能名 ▾`），与 `OverlayShell` 的左对齐标题不同；
/// - 底部按钮居中，上方内建倒计时读条；
/// - 读条只订阅传入的 `ValueListenable<int>`（房间倒计时），
///   每秒 tick 只重建读条本身，不会让整个舞台重绘。
class SkillStageFrame extends StatelessWidget {
  const SkillStageFrame({
    super.key,
    required this.title,
    required this.body,
    this.hint = '',
    this.rule = '',
    required this.onConfirm,
    required this.onCancel,
    this.confirmEnabled = true,
    this.confirmLabel = '确定',
    this.cancelLabel = '取消',
    this.seconds,
    this.totalSeconds = 0,
    this.width = 1080,
    this.height,
  });

  final String title;
  final Widget body;
  final String hint;
  final String rule;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;
  final bool confirmEnabled;
  final String confirmLabel;
  final String cancelLabel;
  final ValueListenable<int>? seconds;
  final int totalSeconds;
  final double width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    final double w = width > screen.width * 0.94 ? screen.width * 0.94 : width;
    final double fraction = screen.height < 600 ? 0.9 : 0.8;
    final double rawH = height ?? screen.height * fraction;
    final double h = rawH > screen.height * 0.94 ? screen.height * 0.94 : rawH;
    return Center(
      child: SizedBox(
        width: w,
        height: h,
        child: Container(
          decoration: BoxDecoration(
            color: kOverlayInk,
            border: Border.all(color: kOverlayGold, width: 1.2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // 居中技能名标题（`技能名 ▾`）
              SizedBox(
                height: 50,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: kOverlayGold,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.arrow_drop_down, color: kOverlayGold, size: 24),
                  ],
                ),
              ),
              Container(height: 1, color: kOverlayGoldDim),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
                  child: body,
                ),
              ),
              if (hint.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 2, 24, 0),
                  child: Text(
                    hint,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: kOverlayMuted, fontSize: 12.5),
                  ),
                ),
              if (rule.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
                  child: Text(
                    rule,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: kOverlayText, fontSize: 12.5),
                  ),
                ),
              _CountdownStrip(seconds: seconds, totalSeconds: totalSeconds),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  OverlayButton(
                    label: confirmLabel,
                    primary: true,
                    width: 132,
                    onTap: confirmEnabled ? onConfirm : null,
                  ),
                  const SizedBox(width: 14),
                  OverlayButton(
                    label: cancelLabel,
                    width: 132,
                    onTap: onCancel,
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }
}

/// 舞台底部倒计时读条：只订阅 `ValueListenable<int>`，每秒 tick 只重建自身。
class _CountdownStrip extends StatelessWidget {
  const _CountdownStrip({this.seconds, this.totalSeconds = 0});

  final ValueListenable<int>? seconds;
  final int totalSeconds;

  @override
  Widget build(BuildContext context) {
    final ValueListenable<int>? vn = seconds;
    if (vn == null || totalSeconds <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(26, 8, 26, 0),
      child: ValueListenableBuilder<int>(
        valueListenable: vn,
        builder: (BuildContext context, int secs, Widget? _) {
          final double ratio = (secs / totalSeconds).clamp(0.0, 1.0);
          final Color color =
              secs <= 5 ? const Color(0xFFFF6E40) : const Color(0xFFC9A227);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  height: 4,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      const ColoredBox(color: Color(0x33FFFFFF)),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: ratio,
                        child: ColoredBox(color: color),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '剩余 $secs 秒',
                style: TextStyle(
                  color: color,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
