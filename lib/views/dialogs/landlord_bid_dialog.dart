import 'package:flutter/material.dart';

/// 斗地主·抢地主叫分弹窗。
///
/// 三种合法叫分（100 / 200 / 300）都必须严格高于当前最高分，否则按钮禁用；
/// 关闭弹窗或点「不叫」都按 0 回复（服务端把 0 视为不叫）。
class LandlordBidDialog extends StatelessWidget {
  const LandlordBidDialog({
    super.key,
    required this.prompt,
    required this.currentHighest,
  });

  /// 服务端下发的询问文案
  final String prompt;

  /// 当前最高叫分（0 表示尚无人叫分）
  final int currentHighest;

  static Future<int?> show(
    BuildContext context, {
    required String prompt,
    required int currentHighest,
  }) {
    return showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (_) => LandlordBidDialog(
        prompt: prompt,
        currentHighest: currentHighest,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFE0A93B);
    final levels = <int>[100, 200, 300];
    return Dialog(
      backgroundColor: const Color(0xFF1B1C24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: gold, width: 1.6),
      ),
      child: Container(
        width: 460,
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.monetization_on, color: gold, size: 20),
                const SizedBox(width: 8),
                const Text(
                  '抢地主 · 叫分',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 0.8,
                  ),
                ),
                const Spacer(),
                Text(
                  currentHighest <= 0 ? '尚无人叫分' : '当前最高 $currentHighest 分',
                  style: const TextStyle(fontSize: 12, color: Color(0xFFE0A93B)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              prompt.isEmpty ? '请选择叫分：叫分最高者成为地主。' : prompt,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFFCFCFCF), height: 1.5),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final lv in levels)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _BidButton(
                        label: '$lv 分',
                        enabled: lv > currentHighest,
                        highlighted: lv == 300,
                        onTap: () => Navigator.of(context).pop(lv),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(0),
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFF2A2B33),
                      foregroundColor: const Color(0xFFBDBDBD),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('不叫', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  flex: 2,
                  child: Text(
                    '叫分最高者成为地主并获得【飞扬】【跋扈】；全员不叫则由 1 号位当地主。',
                    style: TextStyle(fontSize: 10.5, color: Color(0xFF8C8C8C), height: 1.4),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BidButton extends StatelessWidget {
  const _BidButton({
    required this.label,
    required this.enabled,
    required this.highlighted,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color base = highlighted ? const Color(0xFFE0A93B) : const Color(0xFF3D6DB5);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: enabled
                  ? [base.withValues(alpha: 0.95), base.withValues(alpha: 0.55)]
                  : [const Color(0xFF2C2D34), const Color(0xFF232429)],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: enabled ? base : const Color(0xFF3A3B42),
              width: 1.4,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: enabled ? Colors.white : const Color(0xFF777777),
            ),
          ),
        ),
      ),
    );
  }
}
