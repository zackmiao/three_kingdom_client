import 'package:flutter/material.dart';

class ActionPromptBar extends StatelessWidget {
  final String prompt;
  final bool isResponding;
  final int selectedCount;
  final bool isZhangBaMode;
  final bool isRenDeMode;
  final bool isZhiHengMode;
  final bool isChuHaiMode;
  final bool hasZhangBaWeapon;
  final bool hasRenDeSkill;
  final bool hasZhiHengSkill;
  final bool hasChuHaiSkill;
  final int secondsLeft;
  final int totalSeconds;
  /// 本次询问只需要指定目标（武圣②、洛神、节钺、解围、雷击、清正、颂…）
  final bool isTargetOnly;
  /// 当前是否已经选中了目标席位
  final bool hasTarget;

  /// 本次询问是「是否发动某个被动技能」（形如 `0 = 放弃，1 = 发动`）：
  /// 直接用本栏的【确定】= 发动、【放弃】= 不发动，不再弹选项弹窗
  final bool isConfirmAsk;

  /// 是否选中了【铁索连环】（选中后可以点「重铸」直接换牌，不必指定目标）
  final bool hasTieSuoSelected;

  /// 必须精确选中的张数（弃牌阶段「需弃 X 张」）：选多选少都不允许提交。
  final int? exactCount;

  /// 技能转化模式（如【武圣】）：底部栏提供【取消转化】并把引导文案放在这里，
  /// 中央转化浮层只保留标题与牌名选项，避免上下两套提示重影。
  final bool isSkillConvert;

  /// 允许「一张都不选」就提交（例如【据守】弃 0~2 张）。
  final bool allowZeroSelection;

  final VoidCallback? onCancelSkill;

  final VoidCallback onConfirm;
  final VoidCallback onCancelSelection;
  final VoidCallback onToggleZhangBa;
  final VoidCallback onToggleRenDe;
  final VoidCallback onToggleZhiHeng;
  final VoidCallback onToggleChuHai;
  final VoidCallback onRecastTieSuo;
  final VoidCallback onPass;

  const ActionPromptBar({
    super.key,
    required this.prompt,
    required this.isResponding,
    required this.selectedCount,
    required this.isZhangBaMode,
    required this.isRenDeMode,
    required this.isZhiHengMode,
    required this.isChuHaiMode,
    required this.hasZhangBaWeapon,
    required this.hasRenDeSkill,
    required this.hasZhiHengSkill,
    required this.hasChuHaiSkill,
    required this.onConfirm,
    required this.onCancelSelection,
    required this.onToggleZhangBa,
    required this.onToggleRenDe,
    required this.onToggleZhiHeng,
    required this.onToggleChuHai,
    required this.onPass,
    this.onRecastTieSuo = _noop,
    this.hasTieSuoSelected = false,
    this.secondsLeft = 0,
    this.totalSeconds = 25,
    this.isTargetOnly = false,
    this.hasTarget = false,
    this.isConfirmAsk = false,
    this.exactCount,
    this.isSkillConvert = false,
    this.allowZeroSelection = false,
    this.onCancelSkill,
  });

  static void _noop() {}

  Widget _countdown() {
    final ratio = totalSeconds <= 0 ? 0.0 : (secondsLeft / totalSeconds).clamp(0.0, 1.0);
    final color = secondsLeft <= 5 ? Colors.redAccent : Colors.cyanAccent;
    return SizedBox(
      width: 30,
      height: 30,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: ratio,
            strokeWidth: 3,
            backgroundColor: Colors.white12,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
          Text('$secondsLeft',
              style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 除害 / 选目标 / 是否发动 模式下不需要勾选手牌
    final bool baseCanConfirm = isChuHaiMode ||
        allowZeroSelection ||
        selectedCount > 0 ||
        (isTargetOnly && hasTarget) ||
        isConfirmAsk;
    // 弃牌阶段等「需精确 N 张」的场景：选多选少都不允许提交
    final bool countOk = exactCount == null || selectedCount == exactCount;
    final bool canConfirm = baseCanConfirm && countOk;
    // 红色倒计时进度条（响应 / 出牌都需要一眼看出剩余时间）
    final double barRatio =
        totalSeconds <= 0 ? 0.0 : (secondsLeft / totalSeconds).clamp(0.0, 1.0);

    // —— 移动版风格：不再横贯屏幕，只在与手牌区正上方居中悬浮一小块古风面板 ——
    // 上：紧凑立体操作键；下：暗金细边提示横幅 + 细倒计时进度条。
    final Color accent =
        isResponding ? const Color(0xFFFF6E40) : const Color(0xFFC9A227);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ① 操作键（居中悬浮，紧贴提示横幅上方）
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            if (isSkillConvert)
              _pill('取消转化', const Color(0x66FFFFFF), onCancelSkill),
            if (selectedCount > 0)
              _pill('取消选择', const Color(0x44FFFFFF), onCancelSelection),
            if (hasChuHaiSkill && !isResponding)
              _pill(isChuHaiMode ? '取消除害' : '发动【除害】',
                  const Color(0xFFBF360C), onToggleChuHai),
            if (hasZhiHengSkill && !isResponding)
              _pill(isZhiHengMode ? '取消制衡' : '制衡',
                  const Color(0xFF4A148C), onToggleZhiHeng),
            if (hasRenDeSkill && !isResponding)
              _pill(isRenDeMode ? '取消仁德' : '仁德',
                  const Color(0xFF00695C), onToggleRenDe),
            if (hasZhangBaWeapon && !isResponding)
              _pill(isZhangBaMode ? '取消丈八' : '丈八出杀',
                  const Color(0xFF4E342E), onToggleZhangBa),
            if (hasTieSuoSelected && !isResponding)
              _pill('重铸铁索', const Color(0xFF455A64), onRecastTieSuo),
            _pill(
              isConfirmAsk
                  ? '发动'
                  : (isChuHaiMode
                      ? '确定发动'
                      : (isTargetOnly
                          ? (hasTarget ? '确定目标' : '请选目标')
                          : (exactCount != null
                              ? '确定 ($selectedCount/$exactCount)'
                              : (selectedCount > 0
                                  ? '确定 ($selectedCount)'
                                  : '确定')))),
              canConfirm ? const Color(0xFFB8860B) : const Color(0xFF37474F),
              canConfirm ? onConfirm : null,
              highlight: canConfirm,
              big: true,
              minWidth: 130,
              minHeight: 46,
            ),
            if (exactCount == null)
              _pill(
                isConfirmAsk ? '放弃' : (isResponding ? 'PASS/放弃' : '结束出牌'),
                const Color(0xFF37474F),
                onPass,
              ),
          ],
        ),
        const SizedBox(height: 6),
        // ② 古风暗金边框提示横幅（宽度自适应、最长 860，绝不横贯整屏）
        Container(
          constraints: const BoxConstraints(maxWidth: 980),
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isResponding
                  ? const [Color(0xF2321414), Color(0xF21A0A0A)]
                  : const [Color(0xF2201A0E), Color(0xF2100C06)],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: accent.withValues(alpha: 0.5), width: 1.2),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 3)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isResponding)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding:
                          const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF5252),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text('请响应',
                          style: TextStyle(
                              fontSize: 10,
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ),
                  if (secondsLeft > 0) ...[
                    _countdown(),
                    const SizedBox(width: 6),
                  ],
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Text(
                      isChuHaiMode
                          ? '【除害发动中】点击上方席位指定拼点目标，然后点【确定发动】'
                          : prompt,
                      style: TextStyle(
                        color:
                            isChuHaiMode ? Colors.cyanAccent : const Color(0xFFF0DFAE),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (isTargetOnly && !hasTarget)
                const Padding(
                  padding: EdgeInsets.only(top: 3),
                  child: Text('↑ 请点击上方任意席位选择目标',
                      style: TextStyle(fontSize: 10.5, color: Colors.cyanAccent)),
                )
              else if (selectedCount > 0 || exactCount != null)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                      exactCount != null
                          ? '已选 $selectedCount / $exactCount 张${countOk ? "" : "（需选满 $exactCount 张）"}'
                          : '已选 $selectedCount 张${isZhangBaMode ? "（丈八需 2 张）" : ""}',
                      style: TextStyle(
                          fontSize: 10.5,
                          color: exactCount != null && !countOk
                              ? Colors.orangeAccent
                              : Colors.white54)),
                ),
              if (totalSeconds > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      height: 5,
                      color: const Color(0x33FFFFFF),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: barRatio.clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: secondsLeft <= 5
                                    ? const [Color(0xFFFF1744), Color(0x88FF8A80)]
                                    : const [Color(0xFFFFD54F), Color(0x99B8860B)],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// 立体古风操作键。[big] 时按移动版主按钮尺寸渲染（金橙渐变 / 灰铁禁用态）。
  Widget _pill(String label, Color base, VoidCallback? onTap,
      {bool highlight = false,
      bool big = false,
      double minWidth = 0,
      double minHeight = 0}) {
    final bool enabled = onTap != null;
    final List<Color> colors = big
        ? (enabled
            ? const [Color(0xFFFFB74D), Color(0xFFB8860B)]
            : const [Color(0xFF4A5A62), Color(0xFF2B353A)])
        : [
            base.withValues(alpha: 0.95),
            base.withValues(alpha: 0.62),
          ];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      // 注意：Container 带 alignment 时会撑满可用宽度（Wrap 里会被拉成整行），
      // 用 IntrinsicWidth 收回到「文字 + 内边距」的自然尺寸。
      child: IntrinsicWidth(
        child: Container(
          constraints: BoxConstraints(minWidth: minWidth, minHeight: minHeight),
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(
              horizontal: big ? 26 : 14, vertical: big ? 10 : 7),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors,
            ),
            borderRadius: BorderRadius.circular(big ? 10 : 8),
            border: Border.all(
              color: highlight
                  ? const Color(0xFFFFE082)
                  : (big ? const Color(0x88C9A227) : const Color(0x66C9A227)),
              width: highlight ? 1.8 : 1.0,
            ),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: big ? 15 : 12,
              fontWeight: big ? FontWeight.w900 : FontWeight.w700,
              letterSpacing: big ? 1.2 : 0,
              color: enabled
                  ? const Color(0xFFF5E9C8)
                  : (big ? Colors.white24 : Colors.white30),
            ),
          ),
        ),
      ),
    );
  }
}
