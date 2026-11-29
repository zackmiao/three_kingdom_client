import 'package:flutter/material.dart';

/// 通用「技能转化」浮层（如【武圣】把任意手牌当【杀】）。
///
/// 设计要点（参考《三国杀》移动版）：
/// * 只在牌桌中央区域叠加半透明黑金渐变遮罩，**不遮挡**底部手牌区、顶部角色卡与右侧取消按钮；
/// * 正中是技能大字标题 + 纵向虚拟牌名横幅（水墨底纹 + 牌名艺术字），单选项默认高亮；
/// * 底部提示文案 + 【取消】按钮，点手牌后由外层负责高亮合法目标（跳动宝剑）。
class SkillConversionOverlay extends StatelessWidget {
  const SkillConversionOverlay({
    super.key,
    required this.title,
    required this.options,
    required this.selectedIndex,
    required this.hint,
    required this.onCancel,
    this.onSelect,
    this.responding = false,
    this.width = 560,
  });

  /// 技能名（如「武圣」）。
  final String title;

  /// 可声明的虚拟牌名（如 ['殺']），多于一个时纵向排列可供切换。
  final List<String> options;

  /// 当前高亮的虚拟牌名下标（单选项固定为 0）。
  final int selectedIndex;

  /// 底部提示文案。
  final String hint;

  /// 点【取消】退出转化模式。
  final VoidCallback onCancel;

  /// 多选项时的切换回调（单选项可传 null）。
  final ValueChanged<int>? onSelect;

  /// 是否处于「响应」阶段（文案区分使用 / 打出）。
  final bool responding;

  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 技能大字标题
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xCC1A1206), Color(0xCC2E2109)],
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xAAFFC94D), width: 1.4),
              boxShadow: const [
                BoxShadow(color: Color(0x66FFC107), blurRadius: 18),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 6,
                    color: Color(0xFFFFD54F),
                    shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                  ),
                ),
                if (options.length > 1) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.expand_more, color: Color(0xFFFFD54F), size: 22),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          // 虚拟牌名横幅
          for (var i = 0; i < options.length; i++) ...[
            GestureDetector(
              onTap: onSelect == null ? null : () => onSelect!(i),
              child: _BannerOption(text: options[i], active: i == selectedIndex),
            ),
            if (i != options.length - 1) const SizedBox(height: 8),
          ],
          const SizedBox(height: 10),
          // 提示 + 取消
          Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
            decoration: BoxDecoration(
              color: const Color(0xB3080603),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0x66FFC94D)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    hint,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: Color(0xFFF0E6D2),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  key: const ValueKey('skill-convert-cancel'),
                  onPressed: onCancel,
                  style: TextButton.styleFrom(
                    backgroundColor: const Color(0x33FF5252),
                    foregroundColor: const Color(0xFFFF8A80),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  ),
                  child: const Text('取消', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 水墨牌画底纹的虚拟牌名横幅。
class _BannerOption extends StatelessWidget {
  const _BannerOption({required this.text, required this.active});

  final String text;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: 200,
      height: 54,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: active
              ? const [Color(0xF2FBEFD0), Color(0xF2D9BE86)]
              : const [Color(0xCC3A2E1C), Color(0xCC241B0F)],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: active ? const Color(0xFFFFC107) : const Color(0x66FFC94D),
          width: active ? 2.2 : 1,
        ),
        boxShadow: active
            ? const [BoxShadow(color: Color(0x88FFC107), blurRadius: 16, spreadRadius: 1)]
            : null,
      ),
      child: Center(
        child: Text(
          text,
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            letterSpacing: 4,
            color: active ? const Color(0xFF5A1114) : const Color(0xFFD9C08A),
            shadows: active
                ? const [Shadow(color: Color(0x33FFFFFF), blurRadius: 8)]
                : null,
          ),
        ),
      ),
    );
  }
}
