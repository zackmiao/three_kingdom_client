import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../models/card_model.dart';
import '../../models/changshi.dart';
import '../../models/hero_model.dart';
import '../../models/hero_names.dart';
import '../../models/player_mark.dart';
import 'hero_portrait.dart';
import 'equip_strip.dart';
import 'player_mark_badge.dart';

/// 经典《三国杀》风格的武将卡：
/// 左侧竖排状态条（势力 / 竖排武将名 / 竖向勾玉）+ 立绘 + 身份角标 + 手牌菱形角标 + 底部装备/座次条。
class TableSeatCard extends StatelessWidget {
  final Key? cardKey;
  final String id;
  final String name;
  final String hero;
  final int hp;
  final int maxHp;
  final int handCount;
  final String equips; // 槽位:牌名:花色:点数（逗号分隔）；主视角走 equipOverlay
  /// 主视角专用：交互式装备浓缩条（可点选），画在卡片内部 Stack 的底部；
  /// 传入后不再用 equips 文本渲染（自己/对手共用同一套 [EquipStrip] 样式）。
  final Widget? equipOverlay;

  /// 主视角传入 equipOverlay 时，装备栏实际渲染的行数（0 = 无装备栏不占位）。
  /// 席位卡据此把左下角的手牌数菱形、昵称与距离角标整体上移，避免被装备条压住。
  final int equipRowCount;
  final List<String> judges;
  final List<String> marks;

  /// 结构化标记（名称 + 数量/进度 + 说明 + 关联角色），渲染为古风长条徽章。
  final List<PlayerMark> markList;

  /// 指定武将卡高度（主视角要跟手牌区等高时用）；为空则按 compact 走默认尺寸。
  final double? fillHeight;
  final bool isMe;
  final bool isCurrentTurn;
  final String? currentPhaseName;
  final bool isSelectedAsTarget;
  final bool isTargetSelectionMode;

  /// 目标在攻击范围之外（选中【杀】时置灰并标注「距离不足」）
  final bool isOutOfRange;

  /// 刚刚受到伤害：武将卡边框与光晕短暂闪红
  final bool isHitFlash;

  /// 濒死求桃中（头像压灰 + 红字警示）
  final bool isDying;

  /// 正在等待该角色响应（出闪/出杀/无懈）：呼吸脉冲边框 + 「思考响应中…」气泡
  final bool isWaitingResponse;

  final String role;
  final String roleLabel;
  /// 身份场里未知身份的本地猜测标记（忠 / 反 / 内），空串表示未标记
  final String roleMark;
  /// 点击身份角标（身份未知时可循环标记）
  final VoidCallback? onRoleTap;
  final bool alive;
  final int distance;
  final int armor;
  final bool flipped;
  final int seatNo;

  /// 副将名（双将，如【十常侍·结党】张让·赵忠）：立绘主副并排、左侧竖条双列。
  final String subHero;

  /// 休整（移出游戏，下轮回归）：卡面蒙灰、中央盖印章，且不能成为目标。
  final bool resting;
  final bool compact; // 紧凑模式（主视角右下角使用）
  /// 酒加成（>0 时武将牌泛血色红光，表示下一张【杀】伤害 +N）
  final int wineBonus;
  /// 当前势力（WEI/QUN/SHU/WU/SHEN）：优先于按武将名猜测，支持【篡权】实时变身。
  final String faction;
  /// 护盾值（先于护甲承伤），显示在体力勾玉上方。
  /// 武将牌上扣置的牌数量（【弑龙】【成务】），左上角显示「扣:N」。
  final int exileCount;
  /// 玩家选中一张需要指定目标的牌时：该角色是合法目标 → 头顶显示「跳动宝剑」提示
  final bool showTargetSword;

  /// 【无懈可击】询问状态：'' = 无；'ACTIVE' = 即将生效；'NEGATED' = 即将失效
  final String wuxieBadge;
  final String wuxieTrick;

  /// 斗地主地主专属锁定技标签（如 ['飞扬','跋扈']），非地主传空。
  final List<String> lordTags;

  /// 通过觉醒/使命获得的衍生技名称（如谋吕蒙觉醒获得的『夺荆』），
  /// 渲染在身份角标正下方的古风小铭牌上；空列表则不显示。
  final List<String> gainedSkills;

  /// 【通用使命技失败】已失败的使命技名称（如 火计 / 除害）：身份标签正下方的暗灰小铭牌。
  final List<String> failedMissions;

  /// 【防御距离技能加成】其他角色计算与该角色的距离 +X（如公孙康【据辽】、
  /// 星黄忠【势敌·阴】）。未装备防御马且 X>0 时在 +1 马槽位显示 `+X`；
  /// 已装备防御马时与马自身 +1 合并显示为 `+(X+1)`。默认为 0，不影响其他武将。
  final int extraDefDistance;

  /// 当前回合的倒计时（每秒变化）。只有当前回合的席位卡会订阅它，
  /// 用来在卡框下沿画一条细进度条，替代旧的「出牌阶段思考中…」大胶囊。
  final ValueListenable<int>? turnSeconds;

  /// 本轮倒计时总秒数（turnSeconds 的分母）
  final int turnTotalSeconds;

  /// 主视角装备栏（equipOverlay）实际使用的缩放系数，
  /// 席位卡据此把标记条抬到装备栏正上方、绝不重叠。
  final double equipOverlayScale;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Function(CardModel droppedCard, String targetId)? onCardDropped;

  const TableSeatCard({
    super.key,
    this.cardKey,
    required this.id,
    required this.name,
    required this.hero,
    required this.hp,
    required this.maxHp,
    required this.handCount,
    required this.equips,
    this.equipOverlay,
    this.equipRowCount = 0,
    required this.judges,
    required this.marks,
    this.markList = const <PlayerMark>[],
    this.fillHeight,
    required this.isMe,
    this.isCurrentTurn = false,
    this.currentPhaseName,
    this.isSelectedAsTarget = false,
    this.isTargetSelectionMode = false,
    this.isOutOfRange = false,
    this.isHitFlash = false,
    this.isDying = false,
    this.isWaitingResponse = false,
    this.role = "HIDDEN",
    this.roleLabel = "？",
    this.roleMark = '',
    this.onRoleTap,
    this.alive = true,
    this.distance = 1,
    this.armor = 0,
    this.flipped = false,
    this.seatNo = 1,
    this.subHero = '',
    this.resting = false,
    this.compact = false,
    this.wineBonus = 0,
    this.faction = "",
    this.exileCount = 0,
    this.showTargetSword = false,
    this.wuxieBadge = '',
    this.wuxieTrick = '',
    this.lordTags = const [],
    this.gainedSkills = const [],
    this.failedMissions = const [],
    this.extraDefDistance = 0,
    this.turnSeconds,
    this.turnTotalSeconds = 0,
    this.equipOverlayScale = 0.85,
    this.onTap,
    this.onLongPress,
    this.onCardDropped,
  });

  // 对面将面：按官方参考图适度缩小（仍保持 3:4 竖版标准比例），
  // 把更多空间让给中央出牌结算台与手牌区。
  static const double w = 126;
  static const double cardH = 168;
  /// 旧版「出牌阶段思考中…」胶囊占的高度。现已改为卡框下沿的细进度条（高度并入卡框内部），
  /// 这里保留常量名以便外部按总高计算时不用改公式，值恒为 0。
  static const double bubbleH = 0;
  // 武将牌面正下方的独立信息栏（玩家名 + 手牌数 + 距离）：
  // 手牌数/名字从立绘里搬出来后，标记长条与装备栏都不再与它们互相遮挡。
  static const double infoH = 16;
  static const double h = cardH + bubbleH + infoH;

  static const List<String> _cnNums = ['一', '二', '三', '四', '五', '六', '七', '八'];

  /// 衍生技白名单：只有这些技能是通过觉醒/使命/潜龙「后获得」的，
  /// 才会以铭牌形式挂在身份角标下方（避免把初始技能也重复展示）。
  /// 谋诸葛亮使命成功后获得【观星】【空城】，神郭嘉觉醒后获得【天翊】觉醒状态，
  /// 谋吕蒙觉醒后获得【渡江】；曹髦【潜龙】动态获得【清正】【酒诗】【放逐】【决进】。
  /// 服务端会分别通过技能列表（SKILLS / OPPSKILLS）或公开标记下发，
  /// 客户端只把「开局之后新出现」的白名单技能当衍生技（见 _noteGainedSkills）。
  static const Set<String> gainedSkillNames = {
    '渡江', '观星', '空城', '天翊', '清正', '酒诗', '放逐', '决进',
  };

  /// 觉醒技铭牌：只认服务端公开标记（MarkDisplay 对已觉醒的谋吕蒙撒布一条「渡江」标记），
  /// 白名单过滤保证角标下方只出现觉醒技名，不会出现【克己】这类基础技或【夺荆】这类衍生技。
  List<String> get _gainedTags {
    final List<String> out = <String>[];
    for (final s in gainedSkills) {
      if (gainedSkillNames.contains(s) && !out.contains(s)) out.add(s);
    }
    for (final m in markList) {
      if (gainedSkillNames.contains(m.name) && !out.contains(m.name)) {
        out.add(m.name);
      }
    }
    return out;
  }

  /// 转换技名单：这些技能在身份角标下方用「黑白双色铭牌」展示当前阳 / 阴状态。
  /// （星黄忠·势敌 与 谋郭嘉·天妒 / 司马昭·怠攻 / 谋曹丕·掠命 同一套阴阳标识）
  static const Set<String> conversionSkillNames = {'天妒', '怠攻', '掠命', '势敌'};

  /// 转换技铭牌：服务端把状态撒布成「技能名·阳 / 技能名·阴」标记，
  /// 这里解析出「纯技能名 + 是否阳态」，与觉醒技共用同一行技能栏。
  List<_ConversionTag> get _conversionTags {
    final List<_ConversionTag> out = <_ConversionTag>[];
    for (final m in markList) {
      final String n = m.name;
      final int dot = n.lastIndexOf('·');
      if (dot <= 0) continue;
      final String skill = n.substring(0, dot);
      if (!conversionSkillNames.contains(skill)) continue;
      final String state = n.substring(dot + 1);
      if (state != '阳' && state != '阴') continue;
      if (out.any((t) => t.name == skill)) continue;
      out.add(_ConversionTag(name: skill, yang: state == '阳'));
    }
    return out;
  }

  /// 转换技状态标记不参与「普通状态长条」展示（已经挪到身份下方铭牌）。
  static bool isConversionMark(String markName) {
    final int dot = markName.lastIndexOf('·');
    if (dot <= 0) return false;
    final String state = markName.substring(dot + 1);
    return (state == '阳' || state == '阴') &&
        conversionSkillNames.contains(markName.substring(0, dot));
  }

  Color _roleColor() {
    if (role == "HIDDEN" && roleMark.isNotEmpty) {
      switch (roleMark) {
        case '忠':
          return const Color(0xFF79C7FF);
        case '反':
          return const Color(0xFFFF6B6B);
        case '内':
          return const Color(0xFFC08BFF);
        default:
          break;
      }
    }
    switch (role) {
      case "MAIN":
      case "WARM":
      case "LORD":
        return const Color(0xFFFFC94D);
      case "LOYAL":
      case "COLD":
        return const Color(0xFF79C7FF);
      case "FARMER":
        // 斗地主：农民徽章用绿色（地主为金色）
        return const Color(0xFF66D38A);
      case "REBEL":
        return const Color(0xFFFF6B6B);
      case "TRAITOR":
        return const Color(0xFFC08BFF);
      default:
        return const Color(0xFF9E9E9E);
    }
  }

  String _roleChar() {
    // 身份场：未知身份优先显示本地猜测，其次显示「？」
    if (role == "HIDDEN" && roleMark.isNotEmpty) return roleMark;
    switch (role) {
      case "MAIN":
        return '主';
      case "LOYAL":
        return '忠';
      case "REBEL":
        return '反';
      case "TRAITOR":
        return '内';
      case "WARM":
        return '暖';
      case "COLD":
        return '冷';
      case "LORD":
        return '地';
      case "FARMER":
        return '农';
      default:
        return roleLabel.length > 1 ? '？' : roleLabel;
    }
  }

  static String guessForce(String hero) {
    const shu = ['刘备', '关羽', '张飞', '赵云', '黄忠', '诸葛亮', '周处', '祝融', '孟获', '法正', '庞统'];
    const wei = [
      '曹操', '张辽', '甄姬', '田豫', '夏侯', '郭嘉', '荀彧', '曹仁', '于禁', '曹丕',
      '徐晃', '陈泰', '张郃', '曹洪', '曹爽', '钟会'
    ];
    const wu = ['孙权', '大乔', '小乔', '周瑜', '陆逊', '黄盖', '甘宁', '吕蒙', '孙策', '韩当', '朱然', '程普'];
    for (final n in shu) {
      if (hero.contains(n)) return '蜀';
    }
    for (final n in wei) {
      if (hero.contains(n)) return '魏';
    }
    for (final n in wu) {
      if (hero.contains(n)) return '吴';
    }
    return '群';
  }

  /// 势力中文（服务端下发 WEI / QUN / SHU / WU / SHEN）
  static String factionCn(String f) {
    switch (f.toUpperCase()) {
      case 'WEI':
        return '魏';
      case 'SHU':
        return '蜀';
      case 'WU':
        return '吴';
      case 'QUN':
        return '群';
      case 'SHEN':
        return '神';
      default:
        return f.isEmpty ? '' : f;
    }
  }

  /// 势力配色：魏蓝 / 群灰金（【篡权】变身）/ 蜀红 / 吴绿 / 神紫
  static Color factionColor(String f) {
    switch (f.toUpperCase()) {
      case 'WEI':
        return const Color(0xFF3D6DB5);
      case 'SHU':
        return const Color(0xFFC0392B);
      case 'WU':
        return const Color(0xFF2E8B57);
      case 'QUN':
        return const Color(0xFF9E8B5A);
      case 'SHEN':
        return const Color(0xFF7E57C2);
      default:
        return const Color(0xFF6D6D6D);
    }
  }

  /// 竖向勾玉：颜色随血量比例变化
  ///
  /// 体力上限 > 5（神郭嘉加体力上限、主公加成等）时改为 `当前/上限` 数字，
  /// 避免 6~10 个圆点竖排把卡框撑爆或挤压布局。
  Widget _hpDotsVertical(double k) {
    final ratio = maxHp <= 0 ? 0.0 : hp / maxHp;
    final color = ratio > 0.6
        ? const Color(0xFF66BB6A)
        : (ratio > 0.3 ? const Color(0xFFFFCA28) : const Color(0xFFEF5350));
    if (maxHp > 5) {
      // 体力上限 > 5（神郭嘉加体力上限等）：左侧竖条里用竖排大号数字，
      // 上方血滴图标，下方大号「当前」，再下面细线 + 上限数字。
      // 带深色描边阴影，醒目且不会把 6~10 个勾玉塞进卡框。
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('♥',
              style: TextStyle(
                  fontSize: 10 * k,
                  height: 1.0,
                  color: color,
                  shadows: const [
                    Shadow(color: Colors.black, blurRadius: 3, offset: Offset(0, 1)),
                  ])),
          SizedBox(height: 1 * k),
          Text('$hp',
              style: TextStyle(
                  fontSize: 17 * k,
                  height: 1.0,
                  fontWeight: FontWeight.w900,
                  color: color,
                  shadows: const [
                    Shadow(color: Colors.black, blurRadius: 4, offset: Offset(0, 1)),
                    Shadow(color: Color(0xCC000000), blurRadius: 2, offset: Offset(0, 0)),
                  ])),
          Container(
            width: 12 * k,
            height: 1.2 * k,
            margin: EdgeInsets.symmetric(vertical: 1.5 * k),
            color: Colors.white38,
          ),
          Text('$maxHp',
              style: TextStyle(
                  fontSize: 11 * k,
                  height: 1.0,
                  fontWeight: FontWeight.w800,
                  color: Colors.white70,
                  shadows: const [
                    Shadow(color: Colors.black, blurRadius: 3, offset: Offset(0, 1)),
                  ])),
        ],
      );
    }
    final count = maxHp.clamp(1, 8);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(count, (i) {
        final filled = i < hp;
        return Container(
          width: 8 * k,
          height: 8 * k,
          margin: EdgeInsets.symmetric(vertical: 1 * k),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? color : Colors.black.withValues(alpha: 0.55),
            border: Border.all(
                color: filled ? Colors.white70 : Colors.white24, width: 0.7),
            boxShadow: filled
                ? [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 4)]
                : null,
          ),
        );
      }),
    );
  }

  /// 护甲徽章：金色盾牌 + 数字，紧贴在体力勾玉的**上方**并与之居中对齐
  Widget _armorBadge(double k) {
    return Container(
      width: 16 * k,
      margin: EdgeInsets.only(bottom: 2 * k),
      padding: EdgeInsets.symmetric(vertical: 0.8 * k),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFE082), Color(0xFFC9A227)],
        ),
        borderRadius: BorderRadius.circular(3.5 * k),
        border: Border.all(color: const Color(0xFFFFF3C4), width: 0.7),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFFFFC107).withValues(alpha: 0.55),
              blurRadius: 5 * k),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('🛡', style: TextStyle(fontSize: 6.5 * k, height: 1.0)),
            SizedBox(width: 0.5 * k),
            Text('$armor',
                style: TextStyle(
                    fontSize: 8.5 * k,
                    height: 1.0,
                    color: const Color(0xFF3E2A00),
                    fontWeight: FontWeight.w900)),
          ],
        ),
      ),
    );
  }
  /// 花色符号（烈弓记录花色等标记展示用）
  static String _suitGlyph(String key) {
    switch (key.toUpperCase()) {
      case 'SPADE':
        return '♠';
      case 'HEART':
        return '♥';
      case 'CLUB':
        return '♣';
      case 'DIAMOND':
        return '♦';
      default:
        return '';
    }
  }
  /// 竖排武将名：逐字一列（最多 4 字）。双将时字号略小，主副各占一列。
  List<Widget> _verticalNameChars(String name, double k, {bool small = false}) {
    final double fontSize = (small ? 9.0 : 11.0) * k;
    return name
        .split('')
        .take(4)
        .map((ch) => Text(ch,
            style: TextStyle(
                fontSize: fontSize,
                color: Colors.white,
                fontWeight: FontWeight.bold,
                height: 1.12)))
        .toList();
  }

  /// 休整（移出游戏）蒙灰用的灰度矩阵。
  static const ColorFilter _restGrey = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 0.85, 0,
  ]);

  /// 左侧竖条 + 立绘主区（单将 / 双将并排 / 谋诸葛亮觉醒切换）。
  Widget _bodyRow(double k, DualHeroName dual) {
    final bool awaken =
        hero == '谋诸葛亮' && markList.any((m) => m.name == '观星');
    return Row(
      children: [
        _strip(k),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (dual.hasSub)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: HeroPortrait(hero: dual.main)),
                    Container(width: 1.2, color: const Color(0x99FFC94D)),
                    Expanded(child: HeroPortrait(hero: dual.sub)),
                  ],
                )
              else
                HeroPortrait(hero: awaken ? '谋诸葛亮·觉醒' : hero),
              // 底部渐变，压住立绘下沿（玩家名/手牌数已移到卡框下方独立信息栏）
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 46,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.85)
                      ],
                    ),
                  ),
                ),
              ),
              if (dual.hasSub)
                Positioned(
                  left: 2 * k,
                  right: 2 * k,
                  bottom: 3 * k,
                  child: IgnorePointer(
                    child: Text(
                      dual.display,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 8.5 * k,
                        color: const Color(0xFFFFE082),
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                        shadows: const <Shadow>[
                          Shadow(color: Colors.black, blurRadius: 4),
                        ],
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

  /// 严格守卫后的双将名：**只有【十常侍】允许出现副将**。
  ///
  /// 其它单将（曹髦、谋关羽、…）即使本地残留或服务端误发了 `subHero`
  /// （例如上一局的「毕岚」缓存），也必须强制按单将渲染，绝不能出现
  /// 「曹髦 | 毕岚」这种双将名 / 双拼立绘。
  DualHeroName get _resolvedDual {
    final DualHeroName parsed = DualHeroName.of(hero, subHero: subHero);
    if (!parsed.hasSub) return parsed;
    final String mainPerson = changShiPersonOf(parsed.main);
    final String subPerson = changShiPersonOf(parsed.sub);
    final bool changShiSeat = parsed.main == '十常侍' ||
        (changShiPersonNames.contains(mainPerson) &&
            changShiPersonNames.contains(subPerson));
    return changShiSeat ? parsed : DualHeroName(main: hero);
  }

  Widget _strip(double k) {
    final DualHeroName dual = _resolvedDual;
    final String mainName = dual.hasSub ? dual.main : hero;
    final force = faction.isNotEmpty
        ? factionCn(faction)
        : guessForce(mainName.replaceFirst('谋', ''));
    final forceColor =
        faction.isNotEmpty ? factionColor(faction) : HeroModel.forceColor(force);
    return Container(
      width: 24 * k,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            forceColor.withValues(alpha: 0.85),
            Colors.black.withValues(alpha: 0.75),
          ],
        ),
        border: const Border(right: BorderSide(color: Color(0x66FFC94D), width: 0.8)),
      ),
      child: Column(
        children: [
          // 势力标
          Container(
            width: 24 * k,
            height: 22 * k,
            color: forceColor,
            child: Center(
              child: Text(force,
                  style: TextStyle(
                      fontSize: 12 * k,
                      color: Colors.white,
                      fontWeight: FontWeight.bold)),
            ),
          ),
          SizedBox(height: 3 * k),
          // 竖排武将名（双将时主副两列并排，中间一道暗金细线）
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                ..._verticalNameChars(dual.main, k, small: dual.hasSub),
                if (dual.hasSub) ...<Widget>[
                  SizedBox(height: 1.6 * k),
                  Container(
                    width: 11 * k,
                    height: 1,
                    color: const Color(0x66FFC94D),
                  ),
                  SizedBox(height: 1.6 * k),
                  ..._verticalNameChars(dual.sub, k, small: true),
                ],
              ],
            ),
          ),
          // 竖向勾玉（护甲显示在体力上方）
          Padding(
            padding: EdgeInsets.only(bottom: 4 * k),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (armor > 0) _armorBadge(k),
                _hpDotsVertical(k),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 统一解析装备栏（与主视角同一套 [EquipStrip] 行模型）：
  /// 服务端下发 `WEAPON:青釭剑:CLUB:A,ARMOR:八卦阵:SPADE:2,…`（4 段）；
  /// 兼容旧格式 `WEAPON:青釭剑` 与裸名字顺序（武器、防具、+1 马、-1 马）。
  List<EquipStripRow> _equipRows() {
    const Map<String, String> icons = <String, String>{
      'WEAPON': '⚔',
      'ARMOR': '🛡',
      'DEFENSIVE_HORSE': '🐴',
      'OFFENSIVE_HORSE': '🐎',
    };
    const List<String> order = <String>[
      'WEAPON',
      'ARMOR',
      'DEFENSIVE_HORSE',
      'OFFENSIVE_HORSE',
    ];
    final Map<String, List<String>> parsed = <String, List<String>>{};
    if (equips.trim().isNotEmpty) {
      var sequential = 0;
      for (final raw in equips.split(',')) {
        final p = raw.trim();
        if (p.isEmpty || p == '无') continue;
        final parts = p.split(':');
        String slot;
        String name;
        String suit = '';
        String point = '';
        if (parts.length >= 2) {
          slot = parts[0].trim().toUpperCase();
          name = parts[1].trim();
          if (parts.length >= 3) suit = parts[2].trim().toUpperCase();
          if (parts.length >= 4) point = parts[3].trim();
        } else {
          slot = sequential < order.length ? order[sequential] : '';
          name = p;
          sequential++;
        }
        if (name.isEmpty || name == '无' || !icons.containsKey(slot)) continue;
        parsed[slot] = <String>[name, suit, point];
      }
    }
    final List<EquipStripRow> rows = <EquipStripRow>[];
    final int extraDef = extraDefDistance > 0 ? extraDefDistance : 0;
    for (final slot in order) {
      final v = parsed[slot];
      if (v == null) {
        // 技能提供了额外防御距离但未装备防御马：在 +1 马槽位直接显示 +X，
        // 提醒玩家该武将拥有「其他角色计算与其距离 +X」的技能（X 为 0 时不留空行）。
        if (slot == 'DEFENSIVE_HORSE' && extraDef > 0) {
          rows.add(EquipStripRow(
            icon: icons[slot]!,
            slotKey: slot,
            name: '+$extraDef',
            tooltip: '防御距离 +$extraDef（技能加成）',
          ));
        }
        continue;
      }
      final String symbol = switch (v[1]) {
        'SPADE' => '♠',
        'HEART' => '♥',
        'CLUB' => '♣',
        'DIAMOND' => '♦',
        _ => '',
      };
      // 已装备防御马：正常显示马名，同时把技能 +x 与马自身 +1 合并为 +(x+1)。
      final bool isDefHorse = slot == 'DEFENSIVE_HORSE';
      final bool mergeDef = isDefHorse && extraDef > 0;
      rows.add(EquipStripRow(
        icon: icons[slot]!,
        slotKey: slot,
        name: mergeDef ? '${v[0]} +${extraDef + 1}' : v[0],
        suitSymbol: symbol,
        point: v[2],
        isRed: v[1] == 'HEART' || v[1] == 'DIAMOND',
        tooltip: mergeDef ? '${v[0]}：防御距离 +${extraDef + 1}' : null,
      ));
    }
    return rows;
  }

  /// 标记徽章：社=金色、弑=赤红、颂=紫、酒=暗红、烈弓=青，其余沿用棕色
  Widget _markChip(String label, double k) {
    String text = label;
    late Color bg;
    late Color border;
    if (label.startsWith('社')) {
      final n = label.contains('*') ? label.split('*').last : '1';
      text = '社×$n';
      bg = const Color(0xFFC9A227); // 金色：使命进度
      border = const Color(0xFFFFE082);
    } else if (label.startsWith('弑')) {
      text = '弑';
      bg = const Color(0xFFD32F2F); // 赤红：亲手造就的「弑」
      border = const Color(0xFFFF8A80);
    } else if (label.startsWith('颂')) {
      final n = label.contains('*') ? label.split('*').last : '1';
      text = '颂×$n';
      bg = const Color(0xFF7E57C2);
      border = const Color(0xFFB39DDB);
    } else if (label.startsWith('🍶')) {
      bg = const Color(0xFF8E2B2B);
      border = const Color(0xFFFF7A7A);
    } else if (label.startsWith('烈弓')) {
      bg = const Color(0xFF00796B);
      border = const Color(0xFF4DB6AC);
    } else if (label.startsWith('流离')) {
      // 谋大乔【流离】：绿色标记（其回合开始时执行一个额外出牌阶段并移去此标记）
      bg = const Color(0xFF2E7D32);
      border = const Color(0xFF81C784);
    } else {
      bg = const Color(0xCC8D2F00);
      border = const Color(0x66FFCC80);
    }
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 3.2 * k, vertical: 1 * k),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [bg, bg.withValues(alpha: 0.78)]),
        borderRadius: BorderRadius.circular(3 * k),
        border: Border.all(color: border, width: 0.8),
        boxShadow: [
          BoxShadow(color: bg.withValues(alpha: 0.55), blurRadius: 4 * k, spreadRadius: 0.3),
        ],
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 7.5 * k,
              color: Colors.white,
              fontWeight: FontWeight.w700,
              height: 1.05)),
    );
  }

  /// 判定区标记：不同延时锦囊用不同底色，尺寸放大到能看清
  Widget _judgeChip(String name, double k) {
    late final Color bg;
    late final Color border;
    late final String text;
    late final Color fg;
    if (name.contains('乐')) {
      bg = const Color(0xFFE91E63); // 乐不思蜀：粉红
      border = const Color(0xFFFF80AB);
      fg = Colors.white;
      text = '乐';
    } else if (name.contains('兵粮') || name.contains('断粮')) {
      bg = const Color(0xFF1E88E5); // 兵粮寸断：蓝
      border = const Color(0xFF90CAF9);
      fg = Colors.white;
      text = '兵粮';
    } else if (name.contains('闪电')) {
      bg = const Color(0xFF6A1B9A); // 闪电：紫
      border = const Color(0xFFBA68C8);
      fg = Colors.white;
      text = '雷';
    } else if (name.contains('铁索')) {
      bg = const Color(0xFF795548);
      border = const Color(0xFFBCAAA4);
      fg = Colors.white;
      text = '铁索';
    } else {
      bg = const Color(0xFFC62828);
      border = const Color(0xFFEF9A9A);
      fg = Colors.white;
      text = name.length > 2 ? name.substring(0, 2) : name;
    }
    return Tooltip(
      message: name,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 4 * k, vertical: 1.5 * k),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [bg, bg.withValues(alpha: 0.72)]),
          borderRadius: BorderRadius.circular(4 * k),
          border: Border.all(color: border, width: 1),
          boxShadow: [
            BoxShadow(color: bg.withValues(alpha: 0.55), blurRadius: 5 * k, spreadRadius: 0.5),
          ],
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 8.5 * k, color: fg, fontWeight: FontWeight.w700, height: 1.1)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isChained = marks.contains("铁索连环※") ||
        markList.any((m) => m.name.contains('铁索连环'));
    // 旧版字符串标记：仅在没有结构化标记时作为兜底展示
    final displayMarks = marks
        .where((m) => m != "铁索连环※")
        .map((m) => m.startsWith('烈弓-') ? '烈弓${_suitGlyph(m.substring(3))}' : m)
        .toList();
    if (wineBonus > 0) displayMarks.insert(0, '🍶+$wineBonus');
    final seatChar =
        seatNo >= 1 && seatNo <= _cnNums.length ? _cnNums[seatNo - 1] : '$seatNo';
    final cardWidth = compact ? 180.0 : w;
    // 紧凑模式需要给底部“思考中”提示留出空间，避免父级高度不足时溢出；
    // fillHeight 用于主视角：跟手牌区等高，让右下区域被武将卡填满。
    // fillHeight 是「整张卡（含下方 22px 状态气泡）」的总高：
    // 内部卡面必须扣掉 bubbleH，否则父级按总高约束时会溢出 22px。
    final cardHeight = fillHeight != null
        ? fillHeight! - bubbleH - infoH
        : (compact ? 240.0 - infoH : cardH);
    // 内部元素缩放系数：主视角（compact）放大，让名字/勾玉/角标清晰可读
    // 紧凑（主视角）卡片：按实际可用高度等比缩放内容，避免固定 1.16 在小高度下溢出
    final double k = compact ? (cardHeight / 232.0).clamp(0.72, 1.15).toDouble() : 1.0;
    final double stripW = 24 * k;
    // 装备栏（自己/对手同一套 EquipStrip，画在卡片底部内侧）实际占用的高度：
    // 状态标记长条一律抬到装备栏上方的安全区，不再互相遮挡。
    // 装备栏字号/行高收小：紧凑区域只占底部一小条（⚔ ♠6 青釭剑），
    // 把更多立绘留给标记条与左侧竖条。
    final double equipScale =
        equipOverlay != null ? equipOverlayScale : (k * 0.85);
    final int equipRows =
        equipOverlay != null ? equipRowCount : _equipRows().length;
    final double equipBandH =
        equipRows == 0 ? 0.0 : EquipStrip.heightFor(equipRows, equipScale);
    final double marksBottom = equipBandH + 4 * k;
    final double statusLeft = stripW + 2;
    // 双将（【十常侍·结党】张让·赵忠）：主副并排立绘、名称双列；休整（移出游戏）整脸蒙灰。
    // `_resolvedDual` 内含严格守卫：仅十常侍允许副将，其它武将一律单将。
    final DualHeroName dual = _resolvedDual;

    final card = DragTarget<CardModel>(
      onWillAcceptWithDetails: (details) => !isMe && alive && !resting,
      onAcceptWithDetails: (details) {
        if (onCardDropped != null) onCardDropped!(details.data, id);
      },
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty && candidateData.first != null;
        final highlight = isHovered || isSelectedAsTarget;

        final drunk = wineBonus > 0;
        return GestureDetector(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Container(
            key: cardKey,
            width: cardWidth,
            height: cardHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: isWaitingResponse
                    ? const Color(0xFF4DD0E1)
                    : (isHitFlash
                        ? const Color(0xFFFF1744)
                        : (isOutOfRange
                            ? const Color(0x55FFFFFF)
                            : (highlight
                                ? const Color(0xFFFF5252)
                                : (isCurrentTurn
                                    ? const Color(0xFFFFC94D)
                                    : (drunk
                                        ? const Color(0xFFFF4D4D)
                                        : const Color(0x66FFD9A0)))))),
                width: isWaitingResponse
                    ? 2.6
                    : (isHitFlash
                        ? 3.2
                        : (highlight ? 3 : ((isCurrentTurn || drunk) ? 2.5 : 1.2))),
              ),
              boxShadow: [
                if (isWaitingResponse)
                  const BoxShadow(
                      color: Color(0xAA4DD0E1), blurRadius: 20, spreadRadius: 3),
                if (isHitFlash)
                  const BoxShadow(
                      color: Color(0xCCFF1744), blurRadius: 26, spreadRadius: 4),
                if (drunk) ...[
                  const BoxShadow(
                      color: Color(0x996B4A00), blurRadius: 22, spreadRadius: 3),
                  const BoxShadow(
                      color: Color(0xAAFFB300), blurRadius: 14, spreadRadius: 1),
                ],
                if (isCurrentTurn)
                  const BoxShadow(color: Color(0xAAFFB300), blurRadius: 18, spreadRadius: 2),
                BoxShadow(
                    color: highlight ? const Color(0x99FF5252) : Colors.black87,
                    blurRadius: highlight ? 16 : 8,
                    offset: const Offset(0, 3)),
              ],
              color: const Color(0xFF1A1410),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                if (isWaitingResponse)
                  const Positioned.fill(child: _WaitingPulse(radius: 9)),
                if (isWaitingResponse)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 2 * k,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 5 * k, vertical: 1.5 * k),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                                colors: [Color(0xFF006064), Color(0xFF26C6DA)]),
                            borderRadius: BorderRadius.circular(8 * k),
                            boxShadow: const [
                              BoxShadow(color: Color(0xAA26C6DA), blurRadius: 8),
                            ],
                          ),
                          child: Text('思考响应中…',
                              style: TextStyle(
                                  fontSize: 8.6 * k,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white)),
                        ),
                      ),
                    ),
                  ),
                // 立绘区：单将直接铺满；双将主副并排（中间一道暗金细线）。
                // 休整（移出游戏）：整脸套灰度矩阵蒙灰，视觉上明确「暂时离场」。
                if (resting)
                  ColorFiltered(
                    colorFilter: _restGrey,
                    child: _bodyRow(k, dual),
                  )
                else
                  _bodyRow(k, dual),
                // 身份角标（右上）：身份未知时可点击循环标记 忠/反/内
                Positioned(
                  right: 3 * k,
                  top: 3 * k,
                  child: GestureDetector(
                    onTap: onRoleTap,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 20 * k,
                      height: 20 * k,
                      decoration: BoxDecoration(
                        color: _roleColor().withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.black45, width: 0.8),
                      ),
                      child: Center(
                        child: Text(_roleChar(),
                            style: TextStyle(
                                fontSize: 11 * k,
                                color: Colors.black87,
                                fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ),
                ),
                // 觉醒 / 使命获得的衍生技 + 转换技阴阳态：身份角标正下方的古风小铭牌
                // （只写纯技能名；转换技按阳=白底黑字 / 阴=黑底白字渲染，与移动版一致）
                if (_gainedTags.isNotEmpty ||
                    _conversionTags.isNotEmpty ||
                    failedMissions.isNotEmpty)
                  Positioned(
                    right: 2 * k,
                    top: (isChained ? 44 : 25) * k,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // 潜龙最多会一次点亮 4 个衍生技（清正 / 酒诗 / 放逐 / 决进），
                        // 铭牌栏全部展示，不再只取前 2 个。
                        for (final s in _gainedTags.take(4))
                          _GainedSkillTag(text: s, scale: k),
                        for (final t in _conversionTags.take(2))
                          _ConversionSkillTag(tag: t, scale: k),
                        // 使命技失败：身份标签正下方的暗灰小铭牌（如 火计 / 除害）
                        for (final s in failedMissions.take(4))
                          _FailedMissionTag(text: s, scale: k),
                      ],
                    ),
                  ),
                // 手牌数与玩家名已移到卡框正下方的独立信息栏（见 build 末尾），
                // 这里不再叠加在立绘上，标记长条与装备栏也就不会压住它们。
                if (isChained)
                  Positioned(
                    right: 3,
                    top: 26 * k,
                    child: Tooltip(
                      message: '铁索连环（横置）',
                      child: Container(
                        width: 15 * k,
                        height: 15 * k,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFFFFE082), Color(0xFFC08A00)],
                          ),
                          borderRadius: BorderRadius.circular(4 * k),
                          border: Border.all(
                              color: const Color(0xFFFFF3C4), width: 1),
                          boxShadow: const [
                            BoxShadow(
                                color: Color(0x99FFC107),
                                blurRadius: 8,
                                spreadRadius: 1),
                          ],
                        ),
                        child: Icon(Icons.lock,
                            size: 10 * k, color: const Color(0xFF4A3200)),
                      ),
                    ),
                  ),
                if (flipped)
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: ColoredBox(color: Color(0x4D000000)),
                    ),
                  ),
                if (flipped)
                  Positioned(
                    left: stripW + 6 * k,
                    right: 6 * k,
                    top: cardHeight * 0.40,
                    child: IgnorePointer(
                      child: Transform.rotate(
                        angle: -0.30,
                        child: Center(
                          child: Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 10 * k, vertical: 2.5 * k),
                            decoration: BoxDecoration(
                              color: const Color(0x4D140B22),
                              borderRadius: BorderRadius.circular(4 * k),
                              border: Border.all(
                                  color: const Color(0x99C9A227), width: 1.2),
                            ),
                            child: Text(
                              '已翻面',
                              style: TextStyle(
                                fontSize: 12 * k,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 3 * k,
                                color: const Color(0x99E8D8A8),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                // 濒死求桃：整张牌压灰 + 红字警示
                if (isDying)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0x77000000),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xE6B71C1C),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                  color: const Color(0xFFFF8A80), width: 1.2),
                              boxShadow: const [
                                BoxShadow(
                                    color: Color(0x99FF1744),
                                    blurRadius: 16,
                                    spreadRadius: 2),
                              ],
                            ),
                            child: Text('濒死',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11 * k,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1)),
                          ),
                        ),
                      ),
                    ),
                  ),
                // 左上信息列：扣置牌数量 + 标记（社/弑等）+ 判定区，自上而下自然排布避免互相压字
                Positioned(
                  left: statusLeft,
                  top: 3 * k,
                  right: 2 * k,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (exileCount > 0)
                        Container(
                          margin: EdgeInsets.only(bottom: 2 * k),
                          padding: EdgeInsets.symmetric(
                              horizontal: 3.5 * k, vertical: 1 * k),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                                colors: [Color(0xFFD4AF37), Color(0xFF8D6E1F)]),
                            borderRadius: BorderRadius.circular(3 * k),
                            border: Border.all(color: const Color(0xFFFFE082), width: 0.9),
                            boxShadow: [
                              BoxShadow(
                                  color: const Color(0x99FFD54F),
                                  blurRadius: 5 * k,
                                  spreadRadius: 0.5),
                            ],
                          ),
                          child: Text('扣:$exileCount',
                              style: TextStyle(
                                  fontSize: 7.5 * k,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800)),
                        ),
                      if (isOutOfRange)
                        Container(
                          margin: EdgeInsets.only(bottom: 2 * k),
                          padding: EdgeInsets.symmetric(
                              horizontal: 4 * k, vertical: 1.5 * k),
                          decoration: BoxDecoration(
                            color: const Color(0xCC2A2A2A),
                            borderRadius: BorderRadius.circular(3 * k),
                            border: Border.all(color: Colors.white30, width: 0.9),
                          ),
                          child: Text('距离不足',
                              style: TextStyle(
                                  fontSize: 7.5 * k,
                                  color: Colors.white70,
                                  fontWeight: FontWeight.w700)),
                        ),
                      if (markList.isEmpty && displayMarks.isNotEmpty)
                        Wrap(
                          spacing: 2.5 * k,
                          runSpacing: 2 * k,
                          children:
                              displayMarks.map((m) => _markChip(m, k)).toList(),
                        ),
                      if (judges.isNotEmpty)
                        Padding(
                          padding: EdgeInsets.only(
                              top: (markList.isEmpty && displayMarks.isEmpty)
                                  ? 0
                                  : 2 * k),
                          child: Wrap(
                            spacing: 3 * k,
                            runSpacing: 2 * k,
                            children:
                                judges.take(3).map((j) => _judgeChip(j, k)).toList(),
                          ),
                        ),
                    ],
                  ),
                ),
                // 状态标记：立绘中下部的古风长条徽章（只显示名称+数量，点击弹出详情）
                // 觉醒获得的衍生技已经在身份角标下方单独成铭牌，这里不再重复出徽章
                if (markList.any((m) =>
                    !gainedSkillNames.contains(m.name) &&
                    !isConversionMark(m.name)))
                  Positioned(
                    left: stripW + 5 * k,
                    right: 5 * k,
                    bottom: marksBottom,
                    child: Wrap(
                      alignment: WrapAlignment.start,
                      spacing: 3 * k,
                      runSpacing: 2.5 * k,
                      children: [
                        for (final m in markList.where((m) =>
                            !gainedSkillNames.contains(m.name) &&
                            !isConversionMark(m.name)))
                          PlayerMarkBadge(
                            key: ValueKey('mark-badge-$id-${m.name}'),
                            mark: m,
                            scale: k,
                            onTap: () => showMarkDetail(context, m),
                          ),
                      ],
                    ),
                  ),
                // 装备栏：主视角传入交互式 equipOverlay（_buildEquipOverlay），
                // 对手用同一套 EquipStrip；统一贴在立绘区最底部，且左边界严格从
                // stripW 开始 —— 绝不侵入左侧竖条（势力字 / 竖排武将名 / 体力区）。
                if (equipOverlay != null)
                  Positioned(
                    left: stripW,
                    right: 0,
                    bottom: 0,
                    child: equipOverlay!,
                  )
                else
                  Positioned(
                    left: stripW,
                    right: 0,
                    bottom: 0,
                    child: EquipStrip(
                      scale: equipScale,
                      rows: _equipRows(),
                      trailing: Text(seatChar,
                          style: TextStyle(
                              fontSize: 9 * equipScale,
                              color: const Color(0xFFFFD54F),
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                // 休整（移出游戏，下轮回归）：整体压暗 + 中央古风半透明印章
                if (resting)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        color: const Color(0x66000000),
                        alignment: Alignment.center,
                        child: Transform.rotate(
                          angle: -0.12,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 7 * k, vertical: 4 * k),
                            decoration: BoxDecoration(
                              color: const Color(0xB3140F08),
                              borderRadius: BorderRadius.circular(3),
                              border: Border.all(
                                  color: const Color(0xCCD4AF37), width: 1.2),
                            ),
                            child: Text(
                              '休整中（下轮回归）',
                              style: TextStyle(
                                fontSize: 10.5 * k,
                                color: const Color(0xFFE8C766),
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                // 阵亡（濒死阶段不算阵亡，卡面由 isDying 单独写「濒死」）
                if (!alive && !isDying)
                  Container(
                    color: Colors.black.withValues(alpha: 0.66),
                    child: const Center(
                      child: Text('阵 亡',
                          style: TextStyle(
                              fontSize: 15,
                              color: Color(0xFFFF6B6B),
                              fontWeight: FontWeight.bold,
                              letterSpacing: 3)),
                    ),
                  ),
                // 选中/可选
                if (isSelectedAsTarget && alive)
                  const Positioned(
                      right: 3, bottom: 24, child: Icon(Icons.gps_fixed, size: 15, color: Color(0xFFFF5252))),
                if (!isMe && isTargetSelectionMode && !isSelectedAsTarget && alive)
                  Positioned(
                    right: 3,
                    bottom: 24,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
                      decoration: BoxDecoration(
                          color: Colors.black87, borderRadius: BorderRadius.circular(2)),
                      child: const Text('可选',
                          style: TextStyle(fontSize: 6.5, color: Color(0xFFFFD54F))),
                    ),
                  ),
                // 当前回合：紧贴卡框下沿的细长进度条（替代旧「出牌阶段思考中…」大胶囊）
                if (isCurrentTurn)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 3.5 * k,
                    child: IgnorePointer(
                      child: _TurnProgressBar(
                        seconds: turnSeconds,
                        total: turnTotalSeconds,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );

    return SizedBox(
      width: cardWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 合法可选目标：武将卡正上方悬浮「跳动宝剑」
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              card,
              if (showTargetSword)
                Positioned(
                  top: -16,
                  child: _JumpingSword(size: compact ? 34 : 28),
                ),
              // 【无懈可击】询问中的生效状态角标（绿=即将生效 / 红=即将失效）
              if (wuxieBadge.isNotEmpty)
                Positioned(
                  top: showTargetSword ? -54 : -22,
                  child: _WuxieBadge(state: wuxieBadge, trick: wuxieTrick),
                ),
              // 斗地主：地主武将卡右侧挂「飞扬 / 跋扈」专属锁定技标签
              // （挂在右边缘、身份角标「地」的**下方**，避免压住角标与势力块）
              if (lordTags.isNotEmpty)
                Positioned(
                  right: compact ? -2 : -4,
                  top: compact ? 30 : 27,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final t in lordTags) _LordTag(text: t, scale: k),
                    ],
                  ),
                ),
            ],
          ),
          // 独立信息栏：玩家名（左）+ 距离 + 手牌数（右）。
          // 与立绘 / 标记长条 / 装备栏彻底解耦，任何情况下都不会互相遮挡。
          SizedBox(
            height: infoH,
            child: Row(
              children: [
                // 位次徽章（N 号位）：座次调整 / 服务端下发 seatIndex 后随 SYNC_STATE 立即刷新。
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 3.5 * k, vertical: 0.5 * k),
                  decoration: BoxDecoration(
                    color: const Color(0xCC1C1408),
                    borderRadius: BorderRadius.circular(3 * k),
                    border: Border.all(color: const Color(0x99D4AF37), width: 0.8),
                  ),
                  child: Text(
                    '$seatNo号位',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 8 * k,
                      color: const Color(0xFFFFE082),
                      fontWeight: FontWeight.w700,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5 * k,
                      fontWeight: FontWeight.bold,
                      color: isMe ? const Color(0xFF7FE7FF) : Colors.white,
                      shadows: const [Shadow(color: Colors.black, blurRadius: 4)],
                    ),
                  ),
                ),
                if (distance > 1 && !isMe) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
                    decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(3)),
                    child: Text('距$distance',
                        style: TextStyle(fontSize: 7.5 * k, color: Colors.white70)),
                  ),
                ],
                const SizedBox(width: 5),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 5 * k, vertical: 1 * k),
                  decoration: BoxDecoration(
                    color: const Color(0xE6B8860B),
                    borderRadius: BorderRadius.circular(4 * k),
                    border: Border.all(color: const Color(0xFFFFE082), width: 0.8),
                  ),
                  child: Text('手牌 $handCount',
                      maxLines: 1,
                      style: TextStyle(
                          fontSize: 8.5 * k,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          height: 1.1)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 卡框下沿的细长倒计时进度条（替代旧版「出牌阶段思考中…」大胶囊）。
/// 只订阅 turnSeconds 这个 ValueListenable，每秒仅重绘这一条线，不重建整张席位卡。
class _TurnProgressBar extends StatelessWidget {
  const _TurnProgressBar({this.seconds, this.total = 0});

  final ValueListenable<int>? seconds;
  final int total;

  @override
  Widget build(BuildContext context) {
    final listenable = seconds;
    if (listenable == null) return const SizedBox.shrink();
    return ValueListenableBuilder<int>(
      valueListenable: listenable,
      builder: (context, value, _) {
        final double fraction =
            total <= 0 ? 0.0 : (value / total).clamp(0.0, 1.0).toDouble();
        final bool low = total > 0 && value <= 5;
        return DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xCC0C0905),
            border: Border(top: BorderSide(color: Color(0x55FFD54F), width: 0.5)),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: fraction,
              heightFactor: 1.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: low
                      ? const [Color(0xFFFF7043), Color(0xFFD84315)]
                      : const [Color(0xFFFFE082), Color(0xFFFFB300)]),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 「思考响应中…」呼吸脉冲边框（等待该角色出闪/出杀/出无懈时使用）
class _WaitingPulse extends StatefulWidget {
  const _WaitingPulse({required this.radius});

  final double radius;

  @override
  State<_WaitingPulse> createState() => _WaitingPulseState();
}

class _WaitingPulseState extends State<_WaitingPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final v = _c.value;
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              border: Border.all(
                color: const Color(0xFF4DD0E1).withValues(alpha: 0.35 + 0.55 * v),
                width: 2.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF26C6DA).withValues(alpha: 0.20 + 0.45 * v),
                  blurRadius: 10 + 16 * v,
                  spreadRadius: 1 + 2 * v,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
/// 「跳动宝剑」：玩家选中需要指定目标的牌时，在合法可选目标上方上下往复跳动的赤金宝剑
/// （±6px 浮动 + 金色光晕），提示「点这张席位就能指定」。
class _JumpingSword extends StatefulWidget {
  const _JumpingSword({required this.size});

  final double size;

  @override
  State<_JumpingSword> createState() => _JumpingSwordState();
}

class _JumpingSwordState extends State<_JumpingSword>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final double t = Curves.easeInOut.transform(_c.value);
          return Transform.translate(
            offset: Offset(0, -6 + 12 * t),
            child: Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  colors: [Color(0xFFFFF59D), Color(0xFFC9A227)],
                ),
                border: Border.all(color: const Color(0xFFFFD54F), width: 1.4),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFFC107).withValues(alpha: 0.55 + 0.35 * t),
                    blurRadius: 10 + 8 * t,
                    spreadRadius: 1.5,
                  ),
                ],
              ),
              child: Icon(
                Icons.gavel,
                size: widget.size * 0.62,
                color: const Color(0xFF4A2E00),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 【无懈可击】询问中的席位状态角标：
/// ACTIVE = 绿色「即将生效」（提示敌方可用无懈抵消）
/// NEGATED = 红色「即将失效」（提示友方可用无懈救回）
class _WuxieBadge extends StatelessWidget {
  const _WuxieBadge({required this.state, required this.trick});

  final String state;
  final String trick;

  @override
  Widget build(BuildContext context) {
    final bool active = state == 'ACTIVE';
    final Color main = active ? const Color(0xFF2E7D32) : const Color(0xFFC62828);
    final Color light = active ? const Color(0xFF66BB6A) : const Color(0xFFEF5350);
    final String label = active ? '即将生效' : '即将失效';
    final String suffix = trick.isEmpty ? '' : '·$trick';

    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [light, main]),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.72), width: 1.1),
          boxShadow: [
            BoxShadow(color: main.withValues(alpha: 0.65), blurRadius: 12, spreadRadius: 1.5),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(active ? Icons.check_circle : Icons.cancel,
                size: 12, color: Colors.white),
            const SizedBox(width: 3),
            Text(
              '$label$suffix',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 觉醒/使命获得的衍生技小铭牌（如『夺荆』）：比地主标签更窄，玉青底 + 描金边，
/// 挂在身份角标正下方，只显示技能名，不遮挡头像与血条。
class _GainedSkillTag extends StatelessWidget {
  const _GainedSkillTag({required this.text, this.scale = 1.0});

  final String text;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 3 * scale),
      padding: EdgeInsets.symmetric(horizontal: 4 * scale, vertical: 1.4 * scale),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2E6B5A), Color(0xFF123B31)],
        ),
        borderRadius: BorderRadius.circular(3 * scale),
        border: Border.all(color: const Color(0xFFE0C36A), width: 0.8),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3DD68C).withValues(alpha: 0.35),
            blurRadius: 5 * scale,
            spreadRadius: 0.4,
          ),
        ],
      ),
      child: Text(
        text,
        style: TextStyle(
          color: const Color(0xFFF3E9C4),
          fontSize: 8.5 * scale,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.3,
          height: 1.05,
        ),
      ),
    );
  }
}
/// 使命技失败小铭牌（如「火计」「除害」）：暗灰色，挂在身份角标正下方，
/// 与高亮的觉醒/衍生技同时存在时可清楚区分「已失败」状态。
class _FailedMissionTag extends StatelessWidget {
  const _FailedMissionTag({required this.text, this.scale = 1.0});

  final String text;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 3 * scale),
      padding: EdgeInsets.symmetric(horizontal: 4 * scale, vertical: 1.4 * scale),
      decoration: BoxDecoration(
        color: const Color(0xE62A2825),
        borderRadius: BorderRadius.circular(3 * scale),
        border: Border.all(color: const Color(0xCC6E6A62), width: 0.8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: const Color(0xFFA8A29A),
          fontSize: 8.5 * scale,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          height: 1.05,
        ),
      ),
    );
  }
}

/// 转换技状态铭牌数据：纯技能名 + 当前是否阳态。
class _ConversionTag {
  const _ConversionTag({required this.name, required this.yang});
  final String name;
  final bool yang;
}

/// 转换技「黑白双色」铭牌（《三国杀移动版》【成略】同款）：
/// 阳态 = 米白底 + 深墨细边 + 黑色粗体；阴态 = 深墨黑底 + 银灰细边 + 白色粗体。
class _ConversionSkillTag extends StatelessWidget {
  const _ConversionSkillTag({required this.tag, this.scale = 1.0});

  final _ConversionTag tag;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final bool yang = tag.yang;
    final Color bg = yang ? const Color(0xFFF4EBD7) : const Color(0xFF0E0E10);
    final Color fg = yang ? const Color(0xFF14100A) : const Color(0xFFF7F4EC);
    final Color border = yang ? const Color(0xFF2A2016) : const Color(0xFF9E9E9E);
    return Container(
      margin: EdgeInsets.only(bottom: 3 * scale),
      padding: EdgeInsets.symmetric(horizontal: 4 * scale, vertical: 1.4 * scale),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(3 * scale),
        border: Border.all(color: border, width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 4 * scale,
            spreadRadius: 0.2,
          ),
        ],
      ),
      child: Text(
        tag.name,
        style: TextStyle(
          color: fg,
          fontSize: 8.5 * scale,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
          height: 1.05,
        ),
      ),
    );
  }
}

class _LordTag extends StatelessWidget {
  const _LordTag({required this.text, this.scale = 1.0});

  final String text;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 5 * scale),
      padding: EdgeInsets.symmetric(horizontal: 5 * scale, vertical: 2 * scale),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFE082), Color(0xFFC9A227)],
        ),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: const Color(0xFF4A2E00), width: 0.7),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFC107).withValues(alpha: 0.5),
            blurRadius: 6,
            spreadRadius: 0.8,
          ),
        ],
      ),
      child: Text(
        text,
        style: TextStyle(
          color: const Color(0xFF3E2600),
          fontSize: 9.5 * scale,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}