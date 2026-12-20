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

  /// 当前是【无懈可击】并发询问：点手牌只进高亮选中态，
  /// 必须再点本栏的【确定打出】才真正打出（防误触）。
  final bool isWuxieAsk;

  /// 必须精确选中的张数（弃牌阶段「需弃 X 张」）：选多选少都不允许提交。
  final int? exactCount;

  /// 多选场景的「至少选 N 张」下限（如【爵制】至少 2 张）：不足时【确定】保持置灰。
  final int? minCount;

  /// 技能转化模式（如【武圣】）：底部栏提供【取消转化】并把引导文案放在这里，
  /// 中央转化浮层只保留标题与牌名选项，避免上下两套提示重影。
  final bool isSkillConvert;

  /// 允许「一张都不选」就提交（例如【据守】弃 0~2 张）。
  final bool allowZeroSelection;

  /// 濒死救援时「还需几张【桃】」（由服务端提示文案解析而来，0 表示当前不是求桃）。
  final int dyingNeed;

  /// 数量选择器范围：两者都不为 null 时，在【确定】左侧显示 [-][+][数字]。
  final int? countMin;
  final int? countMax;

  /// 当前数值（由宿主状态维护，点击 +/- 通过 [onCountChanged] 回传）。
  final int countValue;

  final ValueChanged<int>? onCountChanged;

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
    this.isWuxieAsk = false,
    this.secondsLeft = 0,
    this.totalSeconds = 25,
    this.isTargetOnly = false,
    this.hasTarget = false,
    this.isConfirmAsk = false,
    this.exactCount,
    this.minCount,
    this.isSkillConvert = false,
    this.allowZeroSelection = false,
    this.dyingNeed = 0,
    this.countMin,
    this.countMax,
    this.countValue = 0,
    this.onCountChanged,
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
    final bool countMode = countMin != null && countMax != null;
    final bool baseCanConfirm = isChuHaiMode ||
        allowZeroSelection ||
        countMode ||
        selectedCount > 0 ||
        (isTargetOnly && hasTarget) ||
        isConfirmAsk;
    // 弃牌阶段等「需精确 N 张」的场景：选多选少都不允许提交
    final bool countOk = (exactCount == null || selectedCount == exactCount) &&
        (minCount == null || selectedCount >= minCount!);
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
            // 【-】[数字]【+】数量调节器：仅当本次询问带 min/max 范围时出现在【确定】正左侧
            if (countMode)
              _countStepper(countMin!, countMax!, countValue, onCountChanged),
            _pill(
              isWuxieAsk
                  ? (selectedCount > 0 ? '确定打出' : '请选【无懈】')
                  : (isConfirmAsk
                      ? '发动'
                      : (isChuHaiMode
                          ? '确定发动'
                          : (isTargetOnly
                              ? (hasTarget ? '确定目标' : '请选目标')
                              : (exactCount != null
                                  ? '确定 ($selectedCount/$exactCount)'
                                  : (selectedCount > 0
                                      ? '确定 ($selectedCount)'
                                      : '确定'))))),
              canConfirm ? const Color(0xFFB8860B) : const Color(0xFF37474F),
              canConfirm ? onConfirm : null,
              highlight: canConfirm,
              big: true,
              minWidth: 130,
              minHeight: 46,
            ),
            if (exactCount == null)
              _pill(
                isWuxieAsk
                    ? '放弃'
                    : (isConfirmAsk ? '取消' : (isResponding ? '跳过' : '结束出牌')),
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
              if (dyingNeed > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🩸',
                          style: TextStyle(fontSize: 12, color: Color(0xFFFF8A65))),
                      const SizedBox(width: 4),
                      Text(
                        '还需 $dyingNeed 张【桃】才能脱离濒死',
                        style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFFF8A65),
                            fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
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

  /// 紧凑型数量调节器：[ - ] [ 数字 ] [ + ]，暗金细边框，贴在【确定】左侧。
  /// 到达上下限时对应按钮置灰；点击通过 [onChanged] 回传新值（由宿主状态保存）。
  Widget _countStepper(int min, int max, int value, ValueChanged<int>? onChanged) {
    final int v = value.clamp(min, max);
    final bool canMinus = v > min;
    final bool canPlus = v < max;

    Widget btn(String glyph, bool enabled, VoidCallback onTap) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Container(
          width: 34,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: enabled
                  ? const [Color(0xFF3A2C10), Color(0xFF1E170E)]
                  : const [Color(0xFF2A2620), Color(0xFF191512)],
            ),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: enabled ? const Color(0x99C9A227) : const Color(0x33795F1A),
              width: 1.2,
            ),
          ),
          child: Text(
            glyph,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: enabled ? const Color(0xFFF5E9C8) : Colors.white24,
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn('−', canMinus, () => onChanged?.call(v - 1)),
        Container(
          width: 52,
          height: 46,
          alignment: Alignment.center,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF0C0905),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFC9A227), width: 1.2),
          ),
          child: Text(
            '$v',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Color(0xFFFFD54F),
            ),
          ),
        ),
        btn('+', canPlus, () => onChanged?.call(v + 1)),
        const SizedBox(width: 2),
        Text('$min~$max',
            style: const TextStyle(fontSize: 10, color: Colors.white38)),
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
      // 注意：Container 直接带 alignment 时会撑满可用宽度（Wrap 里会被拉成整行）；
      // 这里用 Center(widthFactor:1) 收回到「文字 + 内边距」的自然尺寸，
      // 不再使用 IntrinsicWidth（每帧两遍测量，桌面端会拖慢整条提示栏）。
      child: Container(
        constraints: BoxConstraints(minWidth: minWidth, minHeight: minHeight),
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
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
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
