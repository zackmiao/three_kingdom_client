// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_brace_in_string_interps
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/card_catalog.dart';
import '../models/card_model.dart';
import '../models/player_mark.dart';
import '../models/opponent_model.dart';
import '../models/prompt_rules.dart';
import '../models/skill_model.dart';
import '../models/skill_rarity.dart';
import '../models/target_rules.dart';
import '../heroes/hero_plugins.dart';
import '../network/command.dart';
import '../network/packet.dart';
import '../network/socket_service.dart';
import '../services/audio_service.dart';
import '../services/user_service.dart';
import 'components/action_prompt_bar.dart';
import 'components/ancient_choice_overlay.dart';
import 'components/battle_log_view.dart';
import 'components/card_face.dart';
import 'components/center_stage_view.dart';
import 'components/game_background.dart';
import 'components/hand_card_area.dart';
import 'components/skill_conversion_overlay.dart';
import 'components/table_seat_card.dart';
import 'components/target_arrow_painter.dart';
import 'components/wugu_stage.dart';
import 'dialogs/choice_prompt_dialog.dart';
import 'dialogs/judge_result_dialog.dart';
import 'dialogs/lucky_card_dialog.dart';
import 'dialogs/pindian_dialog.dart';
import 'dialogs/settings_dialog.dart';
import 'components/damage_immune_overlay.dart';
import 'dialogs/target_zone_dialog.dart';
import 'dialogs/wugu_dialog.dart';
import 'game/game_log_parser.dart';
import 'lobby_screen.dart';
import 'room_screen.dart';
import 'ui_scale.dart';
part 'game/game_room_packets.dart';
part 'game/game_room_effects.dart';
part 'game/game_room_state.dart';
part 'game/game_room_actions.dart';
part 'game/game_room_view.dart';
part 'game/game_room_panels.dart';
part 'game/game_room_widgets.dart';
part 'game/game_room_roles.dart';

class GameRoomScreen extends StatefulWidget {
  final String playerId;
  final String playerName;

  const GameRoomScreen({super.key, required this.playerId, required this.playerName});

  @override
  State<GameRoomScreen> createState() => _GameRoomScreenState();
}

class _GameRoomScreenState extends State<GameRoomScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final SocketService _socket = SocketService();
  final List<String> _logs = [];
  final ScrollController _scrollController = ScrollController();
  StreamSubscription<Packet>? _subscription;

  // ===== 服务端同步的状态 =====
  String _heroName = "未选将";
  /// 已经播过出场语音的武将（避免每次同步都念一遍）
  String _introPlayedHero = "";
  int _hp = 4;
  int _maxHp = 4;
  String _deckInfo = "0/0";
  String _myRole = "LOYAL";
  String _myRoleCn = "忠臣";
  /// 游戏模式：IDENTITY / TEAM_2V2 / LANDLORD（服务端 SYNC_STATE 的 MODE 字段）
  String _gameMode = "IDENTITY";
  int _roundNo = 1;
  int _timeoutSeconds = 25;
  int _maxHandCards = 0;
  int _myArmor = 0;
  int _aliveCount = 1;
  int _attackRange = 1;
  bool _myFlipped = false;

  String _turnPlayerId = "";
  String _currentPhaseName = "准备";

  List<CardModel> _handCards = [];
  List<SkillModel> _skills = [];
  List<OpponentModel> _opponents = [];

  /// 每个席位的位置引用（用于「牌从谁那里飞出来」的动画）
  final Map<String, GlobalKey> _seatKeys = <String, GlobalKey>{};
  GlobalKey _seatKeyOf(String id) =>
      _seatKeys.putIfAbsent(id, () => GlobalKey());

  String _weapon = "无";
  String _armor = "无";
  String _defHorse = "无";
  String _offHorse = "无";
  List<String> _judgeAreaCards = [];
  List<PlayerMark> _myMarks = [];

  /// 【火攻】第二步：需要弃置的同花色（suitKey）。为 null 表示当前不是火攻弃牌步骤。
  String? _huoGongDiscardSuit;
  /// 【火攻】中被展示的那张牌（在中央结算台并排展示，带「XX 火攻展示」水印）
  Map<String, String>? _huoGongShown;
  /// 【火攻】的目标名（水印用）
  String _huoGongTargetName = '';
  /// 火攻第一步：我自己的牌被要求展示
  bool _huoGongExposeMine = false;

  /// 酒加成（>0 时主视角武将卡显示红色血气）
  int _wineBonus = 0;

  /// 我的势力（WEI/QUN/...，随【篡权】等技能变化）、护盾、武将牌扣置牌数量
  String _myFaction = "";
  int _myExileCount = 0;

  /// 全场上扣置于武将牌上的牌（【弑龙】【成务】产生），用于成务选牌弹窗
  List<_ExiledCardInfo> _exiledCards = const [];

  /// 对手技能表：playerId -> 技能列表（长按对方武将牌查看）
  Map<String, List<SkillModel>> _oppSkills = {};

  final Set<int> _selectedIndices = {};
  final Set<String> _selectedTargetIds = {};

  /// 中央结算区当前展示的牌（支持同时展示，如【杀】与【闪】）
  final List<PlayedCard> _shownCards = [];
  String? _activeCardSourceId;
  List<String> _activeCardTargetIds = [];
  List<String> _activeCardTargetNames = [];
  Timer? _cardDisplayTimer;
  /// 中央结算牌生命周期清扫器：每张牌最多在中央停留 3000ms，到点自动淡出移除
  Timer? _cardSweepTimer;
  static const Duration _cardLifetime = Duration(milliseconds: 3000);

  /// 当前结算中牌的属性：SHA / FIRE / THUNDER / OTHER（决定攻击光束配色）
  String _activeNature = 'OTHER';

  /// 出牌代次：用于忽略上一张牌遗留的延迟动画
  int _cardGen = 0;

  /// 本次【杀】已被【闪】抵消（中央盖「已抵消」印章）
  bool _dodgedStamp = false;
  /// 无懈把中央这张锦囊抵消了 → 中央盖红「已抵消」印章（反无懈翻回 ACTIVE 时动态移除）
  bool _wuxieStampVisible = false;
  /// 无懈可击并发询问（走底部统一操作栏）：askId 与剩余秒数
  String? _wuxieAskId;
  int _wuxieAskLeft = 0;
  Timer? _wuxieAskTimer;

  /// 正在等待目标响应【闪】
  bool _waitingForDodge = false;

  /// 本地身份标记：HIDDEN 的玩家由玩家自己点击角标猜测 忠/反/内
  final Map<String, String> _roleMarks = <String, String>{};

  /// 本回合被【义绝】保护、谋关羽不能指定的角色 id（服务端 YIJUECANCEL 段）。
  Set<String> _yiJueCancelled = <String>{};


  /// 刚刚受击的玩家（武将卡闪红）
  final Set<String> _hitSeats = <String>{};

  /// 爆炸/爆点特效（火攻命中、传导等）
  final List<_Burst> _bursts = <_Burst>[];
  int _burstSeq = 0;

  /// 通用【伤害免疫】护体特效（义绝等免伤技能触发时下发 SHOW_EFFECT|IMMUNE）
  final List<_ImmuneFx> _immuneFx = <_ImmuneFx>[];
  int _immuneSeq = 0;

  /// 拖动/选中【杀】时鼠标的舞台坐标（用于画动态准星线）
  Offset? _aimPos;

  /// 当前选中的【杀】类牌（普通杀/火杀/雷杀），没有则返回 null
  CardModel? _aimShaCard() {
    for (final c in _handCards) {
      if (_selectedIndices.contains(c.index) && _isShaNature(c.typeKey)) {
        return c;
      }
    }
    return null;
  }

  /// 群体锦囊横幅（南蛮入侵 / 万箭齐发）
  String? _aoeBanner;

  /// ===== 【五谷丰登】全员共享选牌台 =====
  List<WuGuSlot> _wuguSlots = const [];
  final Map<String, GlobalKey> _wuguSlotKeys = <String, GlobalKey>{};

  /// 展台格位唯一键序号：牌池里可能有完全相同的牌，Key 必须逐格唯一。
  int _wuguSlotSeq = 0;
  String _wuguPickerId = '';
  String _wuguPickerName = '';
  String _wuguPhase = ''; // ASK / PICK / SKIP / END
  Timer? _wuguCloseTimer;

  bool get _wuguVisible => _wuguSlots.isNotEmpty;

  bool get _wuguCanPick =>
      _wuguPhase == 'ASK' &&
      _wuguPickerId == widget.playerId &&
      _wuguSlots.any((s) => !s.taken);

  String get _wuguStatusText {
    if (_wuguPhase == 'END') return '全员选牌完毕，正在结算…';
    if (_wuguCanPick) return '轮到你了！请点击选择一张牌';
    if (_wuguPickerName.isNotEmpty) return '正在等待【$_wuguPickerName】选牌…';
    return '正在结算…';
  }

  bool _isZhangBaMode = false;
  bool _isRenDeMode = false;
  bool _isZhiHengMode = false;
  bool _isChuHaiMode = false;
  String? _activeSkill; // 谋攻篇主动技：武圣 / 乱击 / 突袭 / 国色 / 明策 / 反间 / 据守 ...

  /// 技能转化浮层当前声明的牌名下标（0=殺 1=雷殺 2=火殺）。
  int _conversionOption = 0;
  /// 【据守】：本阶段被选中要弃置的装备槽（WEAPON/ARMOR/OFFENSIVE_HORSE/DEFENSIVE_HORSE）。
  final Set<String> _juShouEquips = <String>{};

  /// 【行殇·追思】：等待服务端 XINGSHANG_POOL 时记住的目标 id。
  String? _xingShangTargetId;

  /// 被【放逐】废除的装备栏（WEAPON/ARMOR/OFFENSIVE_HORSE/DEFENSIVE_HORSE）。
  final Set<String> _abolishedSlots = <String>{};

  /// 当前声明的转化牌名（手牌铭牌与底部提示共用）。
  /// 【武圣】只能声明 殺/雷殺/火殺；【龙胆】常规为 殺/閃，积著强化后为任意基本牌。
  bool get _isConverting => _activeSkill == '武圣' || _activeSkill == '龙胆';

  /// 双模式分流：可声明牌型 ≥2 → 中央古风面板（模式一）；唯一 → 不弹面板，
  /// 直接用底部提示 + 手牌下半部分铭牌（模式二）。
  bool get _conversionNeedsPanel => _conversionOptions.length > 1;

  /// 当前是否处于「服务端要求打出一张牌」的被动响应（求闪/求杀/濒死求桃）。
  /// 只看询问文案，避免依赖可能被倒计时清掉的 _isResponding。
  bool get _inResponseAsk {
    final p = _askPrompt ?? '';
    if (p.isEmpty) return false;
    if (p.contains('濒死')) return true;
    if (promptAsksShan(p) || promptAsksSha(p)) return true;
    return p.contains('请打出') &&
        (p.contains('【闪】') || p.contains('【杀】') || p.contains('【桃】'));
  }

  /// 被动响应时【龙胆】唯一可声明的牌型（主动出牌阶段返回空串）。
  /// 求【闪】→ SHAN；求【杀】→ SHA；濒死求【桃】→ TAO（仅【积著】强化期）。
  String get _longDanDeclared {
    if (!_inResponseAsk) return '';
    final p = _askPrompt ?? '';
    if (promptAsksShan(p)) return 'SHAN';
    if (promptAsksSha(p)) return 'SHA';
    if (p.contains('【桃】') || p.contains('濒死')) {
      return _longDanUpgraded ? 'TAO' : '';
    }
    return '';
  }

  /// 转化声明为【桃】/【酒】时是自用牌：目标恒为自己，不进入选目标流程。
  bool get _conversionSelfTarget {
    if (!_isConverting) return false;
    final label = _conversionLabel;
    return label == '桃' || label == '酒';
  }

  /// 【积著】协力成功期间【龙胆】升级为「基本牌→任意基本牌」。
  /// 服务端以 `LONGDANUP:1` 下发（武将卡徽章统一叫「协力成功」，不再带后缀）。
  bool _longDanUpgradedFlag = false;
  // 强化态判定：优先用服务端 LONGDANUP，再兜底看「协力成功」徽章
  // （徽章名已统一，防止标记键改名后客户端仍按旧名判断导致【龙胆】不解锁）
  bool get _longDanUpgraded =>
      _longDanUpgradedFlag ||
      _myMarks.any((m) => m.name.contains('协力成功'));

  // 出牌/饮酒次数（服务端 SHAUSED/SHAOK/WINEUSED 下发）：
  // 次数用尽时转化面板里的【殺】类与【酒】选项必须置灰不可选，
  // 否则玩家会反复触发服务端拒绝（m16221 P1.2）。
  bool _shaUsable = true;
  bool _wineUsedThisTurn = false;

  List<String> get _conversionOptions {
    if (_activeSkill != '龙胆') {
      // 武圣：普通/雷/火杀；次数用尽时整组都不可用（由调用方据 _conversionBlocked 置灰）
      return const <String>['殺', '雷殺', '火殺'];
    }
    if (_longDanUpgraded) {
      // 积著强化：基本牌 → 任意基本牌（6 选 1），次数用尽的项照样列出但灰化
      return const <String>['殺', '雷殺', '火殺', '閃', '桃', '酒'];
    }
    // 常规【龙胆】：可声明牌型由「当前询问文案」决定，而不是由 _isResponding 决定
    // （倒计时超时/状态刷新曾把 _isResponding 清成 false，导致求【闪】时误显示【殺】并要求选目标）。
    switch (_longDanDeclared) {
      case 'SHAN':
        return const <String>['閃'];
      case 'TAO':
        return const <String>['桃'];
      case 'SHA':
        return const <String>['殺'];
    }
    return const <String>['殺'];
  }

  /// 该声明牌型当前是否被次数限制锁住（true = 置灰不可选）
  bool _conversionOptionLocked(String label) {
    if (_isResponding) return false; // 响应期「打出」不计入使用次数
    if (label == '酒') return _wineUsedThisTurn;
    if (label == '殺' || label == '雷殺' || label == '火殺') return !_shaUsable;
    return false;
  }

  /// 面板里是否还有可选项（全锁时禁用确认并提示）
  bool get _conversionAllLocked =>
      _conversionOptions.every((o) => _conversionOptionLocked(o));

  String get _conversionLabel {
    final opts = _conversionOptions;
    final i = _conversionOption.clamp(0, opts.length - 1);
    if (!_conversionOptionLocked(opts[i])) return opts[i];
    // 当前选项已被次数限制锁住时，自动落到第一个可选项
    for (final o in opts) {
      if (!_conversionOptionLocked(o)) return o;
    }
    return opts[i];
  }

  /// 通用【蓄力点】当前点数（从「蓄力 1/3」标记里读）。
  int get _chargeCount {
    for (final m in _myMarks) {
      if (m.name.contains('蓄力')) {
        final first = m.count.split('/').first.trim();
        return int.tryParse(first) ?? 0;
      }
    }
    return 0;
  }
  String? _skillParam;  // 技能额外参数（清正的花色、颂的标记数）
  /// 【成务】指定消耗武将牌上的哪一张扣置牌（cardId，为空则由服务端取第一张）
  int? _chengWuCardId;

  bool _isMyTurn = false;
  String? _askPrompt;

  /// 本次询问是「是否发动某技能」（`0 = 放弃，1 = 发动`）：用底部提示栏的
  /// 【发动】/【放弃】按钮直接应答，不弹选项框
  bool _isConfirmAsk = false;
  bool _isResponding = false;
  bool _isDiscardPhase = false;

  /// 弃牌阶段「需要弃置的精确张数」（服务端下发 `请弃置 X 张手牌`）
  int? _discardRequired;
  bool _isDead = false;

  // 倒计时用 ValueNotifier 承载：秒数变化只通知订阅它的极小部件（顶部细进度条 / 提示条），
  // 不再走 setState 触发整张牌桌与手牌区重建（m17219 第 1 项）。
    final ValueNotifier<int> _secondsVN = ValueNotifier<int>(0);
  // 牌桌内的古风选项面板（Stack 叠加层，见 _openChoice）：只让这一层重建
  final ValueNotifier<Widget?> _choiceLayer = ValueNotifier<Widget?>(null);
  int get _secondsLeft => _secondsVN.value;
  set _secondsLeft(int v) => _secondsVN.value = v;
  int _countdownTotal = 25;
  Timer? _countdownTimer;

  // ==== 特效状态 ====
  String? _flashText;
  Color _flashColor = Colors.redAccent;
  int _flashSeq = 0;
  bool _bannerVisible = false;
  String _bannerText = '';
  String _lastTurnId = '';

  String? _latestRoomRaw;
  bool _gameOverShown = false;
  bool _leaving = false;

  // ==== 牌滑动动画 ====
  final GlobalKey _stageKey = GlobalKey();
  final GlobalKey _deckKey = GlobalKey();
  /// 虚拟牌堆锚点：牌桌正中央（摸牌/弃牌/重铸的飞行起点与终点都从这里放射）
  final GlobalKey _deckAnchorKey = GlobalKey();

  /// 本局累计阵亡数：决定「一破 / 双连 / 三连…」播报的档位
  int _deathBroadcastCount = 0;

  final GlobalKey _handKey = GlobalKey();
  final GlobalKey _equipKey = GlobalKey();
  final GlobalKey _centerKey = GlobalKey();
  final List<_FlyingCard> _flying = [];
  int _flyingSeq = 0;
  /// 席位飘字（掉血 / 回复 / 护甲），直接落在对应武将头顶
  final List<_SeatFloat> _seatFloats = [];
  int _seatFloatSeq = 0;
  bool _hasSynced = false;
  DateTime _lastCardPlayedAt = DateTime.fromMillisecondsSinceEpoch(0);
  PlayedCard? _lastTextPlayed;
  DateTime _lastTextPlayedAt = DateTime.fromMillisecondsSinceEpoch(0);
  /// 当前正在等待谁响应（WAITING_RESPONSE），该席位显示呼吸脉冲边框
  String? _waitingSeatId;
  Timer? _waitingTimer;

  /// 【无懈可击】询问中的目标席位与生效状态：'' / ACTIVE（即将生效）/ NEGATED（即将失效）
  String? _wuxieTargetId;
  String _wuxieBadgeState = '';
  String _wuxieTrickName = '';

  /// 刚发过「牌被拿走 / 被弃置」明牌动画的席位，短时间内屏蔽手牌数量变化触发的冗余飞牌
  final Map<String, DateTime> _suppressFlowUntil = <String, DateTime>{};

  @override
  void initState() {
    super.initState();
    _subscription = _socket.packetStream.listen(_handlePacket);
    // 对局背景音乐（鏖战/经典由血量自动切换，见 _syncBgm）
    AudioService.instance.playBgm('classic');
    // 预加载牌局常用音效：技能/按钮点击时零 IO 同步发声，避免交互卡顿
    AudioService.instance.preloadGameplay();
    // 选将界面已销毁、牌桌已挂载：通知服务端可以开始发牌与开局询问
    _socket.sendPacket(Packet(
      command: Command.DRAFT_READY,
      senderId: widget.playerId,
      data: '',
    ));
    // 中央结算牌自动淡出：任何来源加入的牌（主动牌 / 响应牌 / 判定牌）都在 3 秒后移除
    _cardSweepTimer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (!mounted || _shownCards.isEmpty) return;
      final now = DateTime.now();
      final expired = _shownCards
          .where((c) => now.difference(c.createdAt) >= _cardLifetime)
          .toList();
      if (expired.isEmpty) return;
      _refresh(() {
        for (final c in expired) {
          _shownCards.remove(c);
        }
      });
    });
  }

  /// 供拆分到 part 文件里的扩展方法安全触发重建（扩展方法内直接调 setState 会触发 protected 警告）。
  void _refresh(VoidCallback fn) => setState(fn);

  @override
  void dispose() {
    _subscription?.cancel();
    _cardDisplayTimer?.cancel();
    _cardSweepTimer?.cancel();
    _countdownTimer?.cancel();
    _secondsVN.dispose();
    _choiceLayer.dispose();
    _wuguCloseTimer?.cancel();
    _waitingTimer?.cancel();
    _wuxieAskTimer?.cancel();
    // 回到大厅时把背景音乐换回大厅曲
    AudioService.instance.playBgm('lobby');
    super.dispose();
  }


  // ==================== 布局：沉浸式战局 ====================

  /// 谋黄忠【烈弓①】：装备区没有武器时，手牌里的【雷杀】/【火杀】只能当普通【杀】使用或打出。
  /// 手牌卡面与中央结算台据此贴「殺」转化铭牌（与服务端 CardPlayDispatcher 同一判定）。
  bool get _lieGongNormalizesSha =>
      _skills.any((s) => s.name == '烈弓') && (_weapon.isEmpty || _weapon == '无');

  @override
  Widget build(BuildContext context) {
    final hasZhangBa = _weapon.contains('丈八蛇矛');
    final hasRenDe = _skills.any((s) => s.name == '仁德');
    final hasZhiHeng = _skills.any((s) => s.name == '制衡');
    final hasChuHai = _skills.any((s) => s.name == '除害');
    final isDrunk = _myMarks.any((m) => m.name.contains('酒'));

    final isTargetSelecting = _isChuHaiMode ||
        _isZhangBaMode ||
        _isRenDeMode ||
        // 【桃】【酒】转化是自用牌、被动响应是「打出」牌：都不进入选目标态
        (_activeSkill != null && !_conversionSelfTarget && !_inResponseAsk) ||
        (_askPrompt != null && _askPrompt!.contains('【选择目标】')) ||
        (_selectedIndices.isNotEmpty &&
            !_isResponding &&
            !_isDiscardPhase &&
            _handCards.any((c) => _selectedIndices.contains(c.index) &&
                (_isCardRequiringTarget(c) || c.typeKey == 'TIE_SUO_LIAN_HUAN')));

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFF0D0906),
      endDrawer: _buildLogDrawer(),
      // 窗口放大（尤其全屏）时整体等比放大，键盘区/卡牌/字号一起变大
      body: ScaledStage(
        extraScale: AppSettings.instance.uiScale,
        child: MouseRegion(
          onHover: _aimShaCard() == null
              ? null
              : (e) => setState(() => _aimPos = e.localPosition),
          onExit: (_) {
            if (_aimPos != null) setState(() => _aimPos = null);
          },
          child: Stack(
            key: _stageKey,
          children: [
            const GameBackground(),
            LayoutBuilder(
              builder: (context, stageBox) {
                // 底部（提示栏 + 手牌/武将区）占 33%~35%：手牌饱满舒展，且给
                // 左下工具栏 / 右下武将卡留足高度（此前压缩到 27% 时两侧溢出的根因）
                final bottomH = stageBox.maxHeight.isFinite
                    ? (stageBox.maxHeight * 0.34).clamp(262.0, 392.0).toDouble()
                    : 320.0;
                // 牌桌层单独隔离重绘
                return RepaintBoundary(
                  child: Column(
                    children: [
                      const SizedBox(height: 46),
                      Expanded(
                        child: RepaintBoundary(
                          child: _buildBoard(isTargetSelecting),
                        ),
                      ),
                      _buildBottomBar(hasZhangBa, hasRenDe, hasZhiHeng,
                          hasChuHai, height: bottomH),
                    ],
                  ),
                );
              },
            ),
            // 左上：身份局势
            Positioned(left: 12, top: 8, child: _buildIdentityPanel()),
            // 右上：牌堆 / 轮次 / 倒计时
            Positioned(right: 12, top: 8, child: _buildStatusCapsule(isDrunk)),
            // 特效层
            ..._buildEffects(),
            // 技能转化浮层（通用组件 SkillConversionOverlay）：无极淡上下暗角 + 悬浮排版
            // 双模式分流：可声明牌型 ≥2 才弹中央面板；唯一可声明时直接用手牌上的铭牌（模式二）
            if (_isConverting && _conversionNeedsPanel && _selectedIndices.isEmpty)
              const Positioned.fill(child: ConversionVignette()),
            if (_isConverting && _conversionNeedsPanel)
              Positioned.fill(
                child: Align(
                  alignment: const Alignment(0, -0.34),
                  child: SkillConversionOverlay(
                    title: _activeSkill!,
                    options: _conversionOptions,
                    selectedIndex: _conversionOption,
                    collapsed: _selectedIndices.isNotEmpty,
                    // 次数用尽的声明项灰化并加锁（杀/雷杀/火杀 用尽、酒已喝过）
                    lockedOptions: _conversionOptions
                        .where(_conversionOptionLocked)
                        .toSet(),
                    onSelect: (i) => _refresh(() => _conversionOption = i),
                    onCancel: () => _refresh(() {
                      _activeSkill = null;
                      _selectedIndices.clear();
                      _selectedTargetIds.clear();
                    }),
                  ),
                ),
              ),
            // 古风选项面板：牌桌安全区内的 Stack 轻量叠加层（无路由/无动画，零延迟瞬开）
            ValueListenableBuilder<Widget?>(
              valueListenable: _choiceLayer,
              builder: (context, layer, _) =>
                  layer ?? const SizedBox.shrink(),
            ),
          ],
          ),
        ),
      ),
    );
  }
}
