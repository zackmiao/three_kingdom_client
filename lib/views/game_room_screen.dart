// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, prefer_const_declarations, unnecessary_brace_in_string_interps
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/card_catalog.dart';
import '../models/card_label.dart';
import '../models/card_model.dart';
import '../models/changshi.dart';
import '../models/global_aura.dart';
import '../models/hand_order.dart';
import '../models/hand_filter.dart';
import '../models/player_mark.dart';
import '../models/opponent_model.dart';
import '../models/pindian_data.dart';
import '../models/prompt_rules.dart';
import '../models/prompt_text.dart';
import '../models/skill_model.dart';
import '../models/skill_rarity.dart';
import '../models/target_rules.dart';
import '../heroes/hero_plugins.dart';
import '../network/command.dart';
import '../network/packet.dart';
import '../network/socket_service.dart';
import '../services/audio_service.dart';
import '../services/feature_flags.dart';
import '../services/user_service.dart';
import '../services/admin_config_store.dart';
import '../services/admin_service.dart';
import 'components/action_prompt_bar.dart';
import 'components/bottom_option_bar.dart';
import 'components/ancient_choice_overlay.dart';
import 'components/rank_badge.dart';
import 'components/battle_log_view.dart';
import 'components/card_face.dart';
import 'components/card_name_declare_overlay.dart';
import 'components/star_order_overlay.dart';
import 'components/center_stage_view.dart';
import 'components/game_background.dart';
import 'components/equip_strip.dart';
import 'components/global_overlay.dart';
import 'components/hand_card_area.dart';
import 'components/hero_skill_picker_overlay.dart';
import 'components/move_field_card_overlay.dart';
import 'components/four_suit_discard_overlay.dart';
import 'components/seat_swap_overlay.dart';
import 'components/skill_conversion_overlay.dart';
import 'components/skill_conversion_spec.dart';
import 'components/table_seat_card.dart';
import 'components/target_arrow_painter.dart';
import 'components/wugu_stage.dart';
import 'dialogs/choice_prompt_dialog.dart';
import 'dialogs/judge_result_dialog.dart';
import 'dialogs/lucky_card_dialog.dart';
import 'components/pindian_overlay.dart';
import 'dialogs/po_jun_pick_dialog.dart';
import 'dialogs/qing_zheng_watch_dialog.dart';
import 'dialogs/settings_dialog.dart';
import 'components/damage_immune_overlay.dart';
import 'dialogs/target_zone_dialog.dart';
import 'dialogs/wugu_dialog.dart';
import 'game/game_log_parser.dart';
import 'lobby_screen.dart';
import 'room_screen.dart';
import 'ui_scale.dart';
import '../utils/screen_layout.dart';
import 'components/hero_portrait.dart';
part 'game/game_room_packets.dart';
part 'game/game_room_effects.dart';
part 'game/game_room_state.dart';
part 'game/game_room_actions.dart';
part 'game/game_room_view.dart';
part 'game/game_room_panels.dart';
part 'game/game_room_widgets.dart';
part 'game/game_room_roles.dart';
part 'game/debug_toolbar.dart';
part 'game/game_room_mobile.dart';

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
  StreamSubscription<String>? _disconnectSub;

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

  /// 手牌本地顺序（cardId 列表，左→右）：手动理牌 / 按类型 / 按点数后更新。
  /// 收到 SYNC_STATE 时由 `_reconcileLocalOrder` 保留旧牌相对位置、
  /// 新摸到的牌追加右侧、已打出的牌自动移除，绝不被服务端顺序粗暴覆盖。
  final List<int> _localCardOrder = <int>[];
  final List<int> _localStarOrder = <int>[];

  /// 按本地顺序展示的手牌 / 星牌（索引卡牌解析仍以 `_handCards` / `_starCards` 为准）。
  List<CardModel> get _orderedHandCards =>
      _applyLocalOrder(_handCards, _localCardOrder);
  List<CardModel> get _orderedStarCards =>
      _applyLocalOrder(_starCards, _localStarOrder);

  /// 手牌「搜牌 / 分类视图」：只影响显示，不改动服务端手牌与 `card.index`。
  bool _handSearchOpen = false;
  HandFilterKind _handFilter = HandFilterKind.all;
  String _handQuery = '';
  final TextEditingController _handQueryCtrl = TextEditingController();

  /// 当前可见手牌：退出检索 = 完整手牌；检索中 = 分类 + 关键字过滤后的子集。
  List<CardModel> get _visibleHandCards {
    if (!_handSearchOpen) return _orderedHandCards;
    return HandFilter.apply(_orderedHandCards, _handFilter, _handQuery);
  }

  /// 是否处于「过滤掉部分手牌」的状态（此时禁理牌/滑动多选，避免隐藏的牌被拖乱）。
  bool get _handFiltering =>
      _handSearchOpen &&
      (_handFilter != HandFilterKind.all || _handQuery.trim().isNotEmpty);

  void _toggleHandSearch() {
    _refresh(() {
      _handSearchOpen = !_handSearchOpen;
      if (!_handSearchOpen) {
        _handFilter = HandFilterKind.all;
        _handQuery = '';
        _handQueryCtrl.clear();
      }
    });
  }

  void _closeHandSearch() {
    if (!_handSearchOpen) return;
    _refresh(() {
      _handSearchOpen = false;
      _handFilter = HandFilterKind.all;
      _handQuery = '';
      _handQueryCtrl.clear();
    });
  }

  void _setHandFilter(HandFilterKind kind) {
    _refresh(() => _handFilter = kind);
  }

  void _setHandQuery(String value) {
    if (_handQuery == value) return;
    _refresh(() => _handQuery = value);
  }

  List<CardModel> _applyLocalOrder(List<CardModel> cards, List<int> order) =>
      HandOrder.apply(cards, order);

  /// 服务端手牌更新后调和本地顺序：保留旧牌相对位置、新摸到的牌追加右侧、已打出移除。
  void _reconcileLocalOrder(List<CardModel> cards, List<int> order) =>
      HandOrder.reconcile(cards, order);

  bool _sameIds(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// 手动理牌落位 / 排序按钮回传的新顺序（cardId 左→右）。
  void _onHandReorder(List<int> ids) {
    if (!_sameIds(ids, _orderedHandCards.map((c) => c.cardId).toList())) {
      _refresh(() => _localCardOrder
        ..clear()
        ..addAll(ids));
    }
  }

  void _onStarReorder(List<int> ids) {
    if (!_sameIds(ids, _orderedStarCards.map((c) => c.cardId).toList())) {
      _refresh(() => _localStarOrder
        ..clear()
        ..addAll(ids));
    }
  }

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

  // 已装备牌的原始花色/点数（服务端 EQUIP 段第 3、4 列），
  // 用于主将卡底部「⚔ ♣A 诸葛连弩 1」式的紧凑装备条。
  final Map<String, String> _equipSuit = <String, String>{};
  final Map<String, String> _equipPoint = <String, String>{};
  List<String> _judgeAreaCards = [];
  List<PlayerMark> _myMarks = [];

  /// 全局光环（服务端 SYNC_STATE `AURAS:` 段，如【向死存魏】）：
  /// 在顶部全局状态栏显示为暗红/金色小徽章（悬停/点击看效果说明）。
  List<GlobalAura> _auras = <GlobalAura>[];

  /// 【潜龙】等动态获得的衍生技铭牌：座位 id → 技能名列表（只记开局之后新出现的白名单技能，
  /// 只显示技能名）。由 `_noteGainedSkills` 在每次 SYNC_STATE 解析技能表后维护。
  final Map<String, List<String>> _gainedSkillTags = <String, List<String>>{};

  /// 【通用使命技失败】自己已失败的使命技名（服务端 SYNC_STATE `FAILEDMISSIONS:` 段），
  /// 在身份标签正下方以暗灰小铭牌展示（如 火计 / 除害）。
  List<String> _failedMissions = <String>[];

  /// 【防御距离技能加成】其他角色计算与自己的距离 +X（服务端 SYNC_STATE `EXTRA_DEF:` 段，
  /// 由 DefenseDistance 统一汇总，如公孙康【据辽】、星黄忠【势敌·阴】）。
  /// 防御马槽位未装备时直接显示 +X，已装备时与马的 +y 合并显示为 +(X+y)。
  int _extraDefDistance = 0;

  /// 每个座位首次同步时的技能名基线（用于区分初始技能与「后获得」的衍生技）。
  final Map<String, Set<String>> _skillBaseline = <String, Set<String>>{};

  /// 【爵制】多选弃牌：至少 2 张手牌，提示栏末尾实时显示点数之和 mod 13 的余数（0 显示 13）。
  bool _isJueZhiPick = false;

  /// 【神鲁肃·定州】交牌多选：恰好 X 张手牌/装备牌（与【爵制】同一套多选状态机）。
  bool _isDingZhouPick = false;
  int _dingZhouNeed = 0;

  /// 【韩悝·宵赂】给牌：原生「手牌区选 2 张 + 点击另一名角色 + 确定」流程
  bool _isXiaoLuGive = false;

  /// 正在等待玩家应答的浮层名（如 `[[SEATSWAP]]` / `[[HEROPICK]]` / 追思选将面板）。
  /// 服务端发完这类提示后紧接着还会发一条 ASK_ACTION（出牌循环继续询问），
  /// 若不做保留，`_purgeStaleOverlays` 会把刚弹出的面板当成过期浮层立刻关掉
  /// —— 表现为「点了追思，面板一闪就没了 / 没反应」。关闭浮层时清除。
  String? _pinnedOverlay;

  /// 【克己】本阶段的发动次数以服务端公开标记「克己 X」为准（MarkDisplay 下发），
  /// 客户端不再保留本地掩码，避免回合判定错误导致选项被永久置灰。

  /// 【火攻】第二步：需要弃置的同花色（suitKey）。为 null 表示当前不是火攻弃牌步骤。
  /// 【克己】本地掩码仅参与状态签名去重；真正的次数以服务端「克己 X」标记为准。
  final int _keJiUsedMask = 0;

  /// 【天妒】阳面选定的普通锦囊牌型（null 表示还没选 / 当前走阴面判定）。
  String? _tianDuTrick;

  /// 【遗计】分牌的临时状态：待分配的牌、可接收的角色、已做出的选择。
  List<List<String>> _yiJiCards = const <List<String>>[];
  List<List<String>> _yiJiOthers = const <List<String>>[];
  final List<String> _yiJiAnswer = <String>[];
  bool _yiJiSingle = false;
  String? _yiJiForcedTarget;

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

  /// 「星」牌区（观星 / 看破 等技能放在武将牌上的牌）：服务端 SYNC_STATE 的 STAR 段下发，
  /// 在手牌区侧边展示，与手牌一样点选 → 底部【确定】使用 / 打出。
  List<CardModel> _starCards = <CardModel>[];
  final Set<int> _selectedStarIndices = <int>{};
  /// 「星」扩展栏默认收起；点右侧【观星】技能按钮才平滑滑入展开，再点 / 结束操作收回。
  bool _starExpanded = false;

  /// 「星」牌能否像手牌一样点选使用 / 打出：
  /// 与手牌共用的出牌 / 响应链路，只在当前不是「选择类 / 弃牌类」流程时放开，
  /// 避免和 弃牌阶段、贯石斧、丈八蛇矛、仁德、制衡、除害、火攻 等选择规则打架。
  bool get _starUsableNow =>
      _askPrompt != null &&
      _wuxieAskId == null &&
      _activeSkill == null &&
      !_isDiscardPhase &&
      !_isGuanShiFuDiscard &&
      !_isZhangBaMode &&
      !_isRenDeMode &&
      !_isZhiHengMode &&
      !_isChuHaiMode &&
      !_huoGongExposeMine &&
      _huoGongDiscardSuit == null;
  final Set<String> _selectedTargetIds = {};

  /// 中央结算区当前展示的牌（支持同时展示，如【杀】与【闪】）
  final List<PlayedCard> _shownCards = [];
  String? _activeCardSourceId;
  List<String> _activeCardTargetIds = [];
  List<String> _activeCardTargetNames = [];

  /// 技能指定目标的光效线（【武圣】【协力】等不经过实体牌的技能）：
  /// 来源/目标席位 ID + 技能名，1.2 秒后自动淡出，与【杀】共用同一套贝塞尔光效。
  String? _skillLineFromId;
  String? _skillLineToId;
  String _skillLineName = '';
  int _skillLineGen = 0;

  void _showSkillLine(String skillName, String fromId, String toId) {
    if (fromId.isEmpty || toId.isEmpty || fromId == toId) return;
    final int gen = ++_skillLineGen;
    _refresh(() {
      _skillLineName = skillName;
      _skillLineFromId = fromId;
      _skillLineToId = toId;
    });
    _later(const Duration(milliseconds: 1200), () {
      if (gen != _skillLineGen) return;
      _refresh(() {
        _skillLineFromId = null;
        _skillLineToId = null;
        _skillLineName = '';
      });
    });
  }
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

  /// 拖拽指示线的起点（舞台坐标）与当前正在拖拽的牌。
  /// 只有「按住卡牌向外拖动」时才非空——单纯点击选中不再画线（只抬起高亮 + 目标跳剑）。
  final ValueNotifier<Offset?> _aimFromVN = ValueNotifier<Offset?>(null);
  /// 拖拽过程中指针的舞台坐标（每帧更新，只重绘准星线图层，绝不 setState）。
  final ValueNotifier<Offset?> _aimPosVN = ValueNotifier<Offset?>(null);
  CardModel? _dragCard;

  /// 牌桌层 / 手牌层 / 提示条层的局部刷新开关。
  /// 打开转化面板、切换选中手牌、古风选择层弹出时，只让受影响的那一层重建，
  /// 不再整棵 GameRoomScreen 重绘（此前每次 setState 都会重建全部 TableSeatCard）。
  final ValueNotifier<int> _boardRev = ValueNotifier<int>(0);
  final ValueNotifier<int> _handRev = ValueNotifier<int>(0);
  final ValueNotifier<int> _promptRev = ValueNotifier<int>(0);
  /// 特效层（飞牌 / 席位飘字 / 爆点 / 横幅 / 中央大字）专用重建通知器：
  /// 只有特效真正增删时才重建，不再跟着每次 `_refresh` 空转。
  final ValueNotifier<int> _fxRev = ValueNotifier<int>(0);
  /// 一次性计时器登记表（dispose 时统一取消）。
  final Set<Timer> _transientTimers = <Timer>{};

  /// 全局坐标 → 战局舞台坐标（ScaledStage 内部空间）
  Offset? _toStage(Offset global) {
    final box = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.globalToLocal(global);
  }

  /// 按住卡牌开始拖拽：记录牌与起点（手牌区中心），不 setState。
  void _beginCardDrag(CardModel card) {
    _dragCard = card;
    final from = _stageCenterOf(_handKey);
    _aimFromVN.value = from;
    _aimPosVN.value = from;
  }

  /// 拖拽移动：只写 ValueNotifier，仅准星线图层重绘。
  void _updateCardDrag(Offset global) {
    if (_dragCard == null) return;
    final p = _toStage(global);
    if (p == null) return;
    _aimPosVN.value = p;
  }

  /// 拖拽结束（无论是否命中目标）：收回卡牌、隐藏指示线。
  void _endCardDrag() {
    _dragCard = null;
    _aimFromVN.value = null;
    _aimPosVN.value = null;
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
  String? _activeSkill; // 谋攻篇主动技：武圣 / 乱击 / 国色 / 明策 / 反间 / 据守 ...

  /// 非选择类（确认型）技能的「选中待确认」态：
  /// 点技能按钮只高亮并点亮底部【确定】，再点【确定】才真正发包，避免一碰就发动（防误触）。
  String? _pendingSkill;

  /// 技能转化浮层当前声明的牌名下标（0=殺 1=雷殺 2=火殺）。
  int _conversionOption = 0;
  /// 【据守】：本阶段被选中要弃置的装备槽（WEAPON/ARMOR/OFFENSIVE_HORSE/DEFENSIVE_HORSE）。
  final Set<String> _juShouEquips = <String>{};

  /// 【行殇·追思】：等待服务端 XINGSHANG_POOL 时记住的目标 id。
  String? _xingShangTargetId;

  /// 被【放逐】废除的装备栏（WEAPON/ARMOR/OFFENSIVE_HORSE/DEFENSIVE_HORSE）。
  final Set<String> _abolishedSlots = <String>{};

  /// 当前激活的转化规范（武圣 / 龙胆）：由 ConversionRegistry 统一提供，
  /// 界面里不再硬编码任何武将的转化规则。
  ConversionSpec? get _conversionSpec {
    final spec = ConversionRegistry.bySkillName(_activeSkill);
    if (spec == null || spec.passive) return null;
    return spec;
  }

  /// 是否处于「主动转化」状态（武圣 / 龙胆）。
  bool get _isConverting => _conversionSpec != null;

  /// 转化引擎的输入局面：灰化判定、是否需要选目标，全部由它推导。
  ConversionState get _conversionState => ConversionState(
        responding: _isResponding || _inResponseAsk,
        shaUsable: _shaUsable,
        wineUsed: _wineUsedThisTurn,
        upgraded: _longDanUpgraded,
        charge: _chargeCount,
        responseKey: _longDanDeclared,
        usageLimitExempt: _wuShengLockActive,
      );

  /// 当前可声明牌型（引擎输出）：武圣 3 项；龙胆按局面 1~6 项。
  List<ConversionOption> get _conversionOptionList {
    final spec = _conversionSpec;
    if (spec == null) return const <ConversionOption>[];
    return spec.declaredOptions(_conversionState);
  }

  /// 双模式分流：可声明牌型 ≥2 → 中央古风面板（模式一）；唯一 → 不弹面板，
  /// 直接用底部提示 + 手牌下半部分铭牌（模式二）。
  bool get _conversionNeedsPanel => _conversionOptionList.length > 1;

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
  bool get _conversionSelfTarget =>
      _isConverting && (_conversionDeclared?.selfUse ?? false);

  /// 【积著】协力成功期间【龙胆】升级为「基本牌→任意基本牌」。
  /// 服务端以 `LONGDANUP:1` 下发（武将卡徽章统一叫「协力成功」，不再带后缀）。
  bool _longDanUpgradedFlag = false;
  // 强化态判定：优先用服务端 LONGDANUP，再兜底看「协力成功」徽章
  // （徽章名已统一，防止标记键改名后客户端仍按旧名判断导致【龙胆】不解锁）
  bool get _longDanUpgraded =>
      _longDanUpgradedFlag ||
      _myMarks.any((m) => m.name.contains('协力成功'));

  /// 谋关羽【武圣②】：已锁定【武圣】目标，且本阶段对其出杀未满 3 张
  /// → 对其出杀不受次数限制（服务端 doWuShengWithHand 里 `unlimited || locked` 同一口径）。
  /// 锁定信息来自服务端标记：自己身上的「武圣 n/3」（targets 为被锁定者），
  /// 以及被锁定者身上的「武圣目标」。
  bool get _wuShengLockActive {
    if (_activeSkill != '武圣') return false;
    var used = 0;
    var locked = false;
    for (final m in _myMarks) {
      if (m.name != '武圣') continue;
      used = int.tryParse(m.count.split('/').first.trim()) ?? 0;
      locked = m.targets.any((t) => t.trim().isNotEmpty);
      break;
    }
    if (!locked) {
      for (final o in _opponents) {
        for (final m in PlayerMark.parseList(o.marks)) {
          if (m.name.startsWith('武圣目标')) {
            locked = true;
            break;
          }
        }
        if (locked) break;
      }
    }
    if (!locked) return false;
    return used < 3;
  }

  // 出牌/饮酒次数（服务端 SHAUSED/SHAOK/WINEUSED 下发）：
  // 次数用尽时转化面板里的【殺】类与【酒】选项必须置灰不可选，
  // 否则玩家会反复触发服务端拒绝（m16221 P1.2）。
  bool _shaUsable = true;
  bool _wineUsedThisTurn = false;

  /// 座位信息（服务端下发）：自己在 1~N 号位中的位置、参与人数。
  /// 牌桌拓扑用它算「上家在右、下家在左」，武将框旁用它标注「N 号位」。
  int _mySeat = 1;
  int _seatCount = 0;

  /// 休整（移出游戏，下轮回归）角色 id 集合：卡面蒙灰盖印章，且不能成为目标。
  final Set<String> _restingIds = <String>{};

  /// 副将名映射（双将，如【十常侍·结党】）：玩家 id → 副将名。
  final Map<String, String> _subHeroes = <String, String>{};

  /// 十常侍【党锢】当前亮出的主将 / 副将常侍人名（玩家 id → 宦官人名）。
  ///
  /// 由技能表里挂载的常侍技能反推（主将在前、副将在后）：
  /// 服务端 SUBHERO 段只带副将名，主将必须从技能列表还原，
  /// 牌桌据此把将面立绘与名称切到当前亮出的 mainChangShi / subChangShi。
  final Map<String, String> _changShiMain = <String, String>{};
  final Map<String, String> _changShiSub = <String, String>{};

  /// 清空本地残留的副将 / 主副常侍缓存。
  ///
  /// 这些缓存只对当前这一局的【十常侍】有效：新开一局、换将、断线重连时必须清空，
  /// 否则上一局残留的副将（如【毕岚】）会被错误贴到单将（如【曹髦】）的卡面上。
  void _resetSubHeroCaches() {
    _subHeroes.clear();
    _changShiMain.clear();
    _changShiSub.clear();
  }

  List<String> get _conversionOptions =>
      _conversionOptionList.map((o) => o.label).toList(growable: false);

  /// 当前声明项（下标越界或该项被次数锁住时，由引擎回落到第一个可用项）。
  /// 【妙语】按已选源牌的花色推导声明牌型（♥桃 / ♦火杀 / ♣闪 / ♠无懈可击）。
  ConversionOption? get _conversionDeclared {
    if (_activeSkill == '妙语') {
      if (_selectedIndices.isEmpty) return null;
      CardModel? first;
      for (final c in _handCards) {
        if (_selectedIndices.contains(c.index)) {
          first = c;
          break;
        }
      }
      if (first == null) return null;
      switch (first.suitKey.toUpperCase()) {
        case 'HEART':
          return const ConversionOption(label: '桃', typeKey: 'TAO', selfUse: true);
        case 'DIAMOND':
          return const ConversionOption(
              label: '火杀', typeKey: 'FIRE_SHA', consumesSha: true);
        case 'CLUB':
          return const ConversionOption(label: '闪', typeKey: 'SHAN');
        case 'SPADE':
          return const ConversionOption(label: '无懈可击', typeKey: 'WU_XIE_KE_JI');
      }
      return null;
    }
    return _conversionSpec?.optionAt(_conversionOption, _conversionState);
  }

  /// 该声明牌型当前是否被次数限制锁住（true = 置灰不可选）。
  bool _conversionOptionLocked(String label) =>
      _conversionSpec?.lockedLabel(label, _conversionState) ?? false;

  /// 面板里是否还有可选项（全锁时禁用确认并提示）
  bool get _conversionAllLocked =>
      _conversionOptionList.every((o) => _conversionOptionLocked(o.label));

  String get _conversionLabel => _conversionDeclared?.label ?? '';

  /// 当前声明牌是否「无需指定目标」：閃 / 桃 / 酒 / 無懈可擊 一律不拉红线，
  /// 点选源牌后直接亮起【确定】打出 / 使用（谋赵云响应求【闪】误拉红线的根因修复）。
  bool get _conversionNeedsTarget => _conversionDeclared?.needsTarget ?? false;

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

  /// 本阶段的「基准提示」：服务端最近一次 ASK 的原文（进入技能选择前拍快照）。
  /// 再次点击技能取消 / 点底部【取消】时用它恢复原本的操作栏（【确定】/【结束出牌】）。
  String? _phasePrompt;
  bool _phaseConfirmAsk = false;

  /// 选择性技能的底部横排按钮条（选项 + 取消 + 倒计时）。
  /// 非空时在底部提示条正上方渲染，替代中央 AncientChoiceOverlay 列表；
  /// 【谋弈】与谋曹丕专属面板仍走各自的中央面板。
  List<AncientChoiceOption> _bottomOptions = const <AncientChoiceOption>[];
  String _bottomOptionTitle = '';
  String _bottomOptionHint = '';

  /// 客户端本地发起的选项（如【克己】【篡权】）：选中/取消后回调本地逻辑；
  /// 为 null 时表示选项来自服务端询问，回包统一走 `_sendResponse(key)`。
  ValueChanged<String>? _bottomOptionPick;
  VoidCallback? _bottomOptionCancel;

  /// 数量选择器的当前值（仅在 `_promptCountRange != null` 时使用）。
  int _countValue = 0;

  /// 提示文案里的机读数量范围标记 `[[COUNT:min-max]]`：
  /// 服务端在需要「本次要几个」的询问后追加该标记，客户端解析后
  /// 在【确定】左侧渲染 [-][数字][+] 调节器，并把标记从人类可见文案中剥掉。
  (int, int)? get _promptCountRange {
    final p = _askPrompt;
    if (p == null) return null;
    final m = RegExp(r'\[\[COUNT:(\d+)-(\d+)\]\]').firstMatch(p);
    if (m == null) return null;
    final a = int.tryParse(m.group(1)!);
    final b = int.tryParse(m.group(2)!);
    if (a == null || b == null || b < a) return null;
    return (a, b);
  }

  /// 剥掉机读载荷后的提示文案（给玩家看的那一份），实现见 [cleanAskPrompt]。
  /// 服务端会下发 `[[COUNT:min-max]]`、`[[CHAINJUDGE:...]]` 这类标记，以及
  /// `|CAND|…`、`|TRICK|…`、`|0~选项|1~选项` 这类选项载荷，全部不显示给玩家。
  String get _askPromptText => cleanAskPrompt(_askPrompt);

  /// 濒死救援「还需几张【桃】」：由服务端提示文案 `还需 N 张【桃】` 解析，非求桃时为 0。
  int get _dyingNeed {
    final m = RegExp(r'还需\s*(\d+)\s*张【桃】').firstMatch(_askPromptText);
    if (m == null) return 0;
    return int.tryParse(m.group(1)!) ?? 0;
  }

  /// 本次询问是「是否发动某技能」（`0 = 放弃，1 = 发动`）：用底部提示栏的
  /// 【发动】/【放弃】按钮直接应答，不弹选项框
  bool _isConfirmAsk = false;
  bool _isResponding = false;
  bool _isDiscardPhase = false;

  /// 弃牌阶段「需要弃置的精确张数」（服务端下发 `请弃置 X 张手牌`）
  int? _discardRequired;

  /// 【贯石斧】：复用弃牌阶段的多选状态机（`_isDiscardPhase` = true、`_discardRequired` = 2），
  /// 额外允许把「除【贯石斧】外的其它已装备牌」一起点亮。
  bool _isGuanShiFuDiscard = false;

  /// 贯石斧多选时被点亮的装备槽（WEAPON/ARMOR/OFFENSIVE_HORSE/DEFENSIVE_HORSE）。
  final Set<String> _discardEquipKeys = <String>{};

  /// 通用【多区弃牌协议】ASK_DISCARD：`[[ASK_DISCARD:min~max~allowEquip]]`，
  /// 允许手牌区 + 装备区组合选牌，回包 `H<i>,E<槽名>`。
  bool _isAskDiscard = false;
  bool _askDiscardAllowEquip = false;

  /// 【拼点】选牌阶段：玩家直接在底部真实手牌区点一张（高亮上浮），
  /// 再点中央展台的【确定】回包；展台本身严禁内嵌手牌。
  bool _isPindianPick = false;

  /// 拼点回包格式：`true` 回 cardId（义争 / 谣诼），`false` 回手牌下标。
  bool _pindianWantsCardId = false;

  /// 当前拼点技能名（用于提示条显示）。
  String _pindianTitle = '拼点';

  /// `|CAND|` 牌候选属于自己时的「真实手牌区 / 装备栏」选牌态：
  /// 【流离】【嬉战】【妙语】【却敌】【洛神】等询问不再中央弹窗重画牌面，
  /// 直接在底部真实手牌区（及主将卡装备栏）点选，点【确定】回包 cardId。
  bool _isCandOwnPick = false;

  /// 当前自己选牌询问的技能名（提示条用）。
  String _candOwnTitle = '选择一张牌';

  /// 可选的自己手牌 cardId 集合（来自 `|CAND|` 候选）。
  Set<int> _candOwnHandCardIds = <int>{};

  /// 可选的自己装备槽 → 候选 cardId（WEAPON/ARMOR/...）。
  Map<String, String> _candOwnEquipIds = <String, String>{};

  /// 傅佥【破降】摸到的 3 张牌（cardId）：手牌区右下角贴「破降」角标，回合结束清空。
  Set<int> _poJiangBadgeIds = <int>{};

  /// 发完 `POJIANG` 后的下一次 `CARDS:` 同步，用它做差集找出刚摸到的 3 张。
  bool _pendingPoJiangBadge = false;

  /// 角标所属回合（`_turnPlayerId`）：回合切换时清空角标。
  String _poJiangBadgeTurn = '';
  bool _isDead = false;

  // 倒计时用 ValueNotifier 承载：秒数变化只通知订阅它的极小部件（顶部细进度条 / 提示条），
  // 不再走 setState 触发整张牌桌与手牌区重建（m17219 第 1 项）。
    final ValueNotifier<int> _secondsVN = ValueNotifier<int>(0);
  // 局内所有交互浮层（古风选项 / 检视手牌 / 五谷选牌 / 判定 / 拼点 / 设置 / 结算…）
  // 统一走 GlobalOverlays + 顶层 GlobalOverlayLayer：不新建路由、不 setState 牌桌。
  // 全局浮层挂载点已上移到 main.dart 的 MaterialApp.builder（大厅/房间/对局共用）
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
    // 新一局 / 重新进入牌桌：先清空本地残留的副将与常侍缓存
    _resetSubHeroCaches();
    _subscription = _socket.packetStream.listen(_handlePacket);
    // 断线重连：旧局的副将 / 常侍缓存立即作废，等新的 SYNC_STATE 重新建立
    _disconnectSub = _socket.disconnectStream.listen((_) {
      if (!mounted) return;
      _refresh(_resetSubHeroCaches);
    });
    // 判定展台（【慧识】常驻）里的【✓ 继续】/【✕ 停止】按钮直接回包给服务端。
    JudgeStage.instance.onRespond = _sendResponse;
    // 对局背景音乐（鏖战/经典由血量自动切换，见 _syncBgm）
    AudioService.instance.playBgm('classic');
    // 预加载牌局常用音效：技能/按钮点击时零 IO 同步发声，避免交互卡顿
    AudioService.instance.preloadGameplay();
    // 静默预热：点击/技能等短音效提前初始化播放通道并落盘到本地缓存，
    // 首次点击技能按钮只剩一次同步 PlaySoundW，不再在 UI 线程解包资源 + 写盘。
    AudioService.instance.warmSfx(
      const ['click', 'skill', 'play', 'draw', 'judge', 'turn'],
    );
    // 首帧后把常用牌面预解码进 Flutter 图片缓存：第一次打开技能/选择浮层
    // 或首次出牌时不再现场解码 PNG（首帧卡顿源之一）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? ctx = _stageKey.currentContext;
      if (ctx == null) return;
      const List<String> warmArt = <String>[
        'assets/cards/SHA.png',
        'assets/cards/SHAN.png',
        'assets/cards/TAO.png',
        'assets/cards/JIU.png',
        'assets/cards/WU_XIE_KE_JI.png',
        'assets/cards/SHAN_DIAN.png',
      ];
      for (final String asset in warmArt) {
        precacheImage(AssetImage(asset), ctx);
      }
    });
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
  ///
  /// 事件钩子：无论状态如何变化，只要走到这里就说明「有状态变了」。
  /// 局部刷新：变更前后各取一次「牌桌 / 手牌 / 特效」特征串，只有真正变化的那一层才重建。
  /// 注意：**不再调用根 setState**（那会让 Scaffold / 舞台 / 所有非缓存子层整棵重建）。
  /// 所有依赖状态的 UI 都已拆成订阅 ValueNotifier 的局部层：
  /// 牌桌 `_boardRev`、手牌/底栏 `_handRev`、提示条 `_promptRev`、特效 `_fxRev`。
  void _refresh(VoidCallback fn) {
    final boardBefore = _boardSignature();
    final handBefore = _handSignature();
    final fxBefore = _fxSignature();
    fn();
    if (_boardSignature() != boardBefore) _boardRev.value++;
    if (_handSignature() != handBefore) _handRev.value++;
    if (_fxSignature() != fxBefore) _fxRev.value++;
    _promptRev.value++; // 提示条极轻量：任何状态变化都允许重建
  }

  /// 特效层重建特征串：只有特效列表 / 横幅 / 中央飘字变化才重建特效层。
  String _fxSignature() {
    final sb = StringBuffer()
      ..write(_bannerVisible)
      ..write('|')
      ..write(_bannerText)
      ..write('|')
      ..write(_flashSeq)
      ..write('|')
      ..write(_flashText)
      ..write('|')
      ..write(_flashColor.toARGB32());
    for (final f in _flying) {
      sb
        ..write(';')
        ..write(f.seq);
    }
    sb.write('|');
    for (final f in _seatFloats) {
      sb
        ..write(';')
        ..write(f.seq);
    }
    sb.write('|');
    for (final b in _bursts) {
      sb
        ..write(';')
        ..write(b.seq);
    }
    sb.write('|');
    for (final f in _immuneFx) {
      sb
        ..write(';')
        ..write(f.seq);
    }
    return sb.toString();
  }

  /// 一次性计时器统一登记：组件销毁时全部取消，避免退房后残留回调继续触碰已销毁状态。
  /// 强制重建根层。根 `build` 已不读对局状态，只有「设置改了 / 要打开战况抽屉 /
  /// 登录态变化」这类根 build 才读取的东西才需要走这里（在扩展里 `setState` 不可用）。
  void _rebuildRoot() {
    if (mounted) setState(() {});
  }

  void _later(Duration d, void Function() fn) {
    late final Timer t;
    t = Timer(d, () {
      _transientTimers.remove(t);
      if (!mounted) return;
      fn();
    });
    _transientTimers.add(t);
  }

  /// 牌桌层重建特征串：_buildBoard 读取的全部状态（席位/中央结算/选目标/特效标记）。
  String _boardSignature() {
    final sb = StringBuffer()
      ..write(_turnPlayerId)
      ..write('|')
      ..write(_currentPhaseName)
      ..write('|')
      ..write(_gameMode)
      ..write('|')
      ..write(_deckInfo)
      ..write('|')
      ..write(_roundNo)
      ..write('|')
      ..write(_aliveCount)
      ..write('|')
      ..write(_attackRange)
      ..write('|')
      ..write(_activeSkill)
      ..write('|')
      ..write(_activeNature)
      ..write('|')
      ..write(_activeCardSourceId)
      ..write('|')
      ..write(_activeCardTargetIds.join(','))
      ..write('|')
      ..write(_skillLineFromId)
      ..write('|')
      ..write(_skillLineToId)
      ..write('|')
      ..write(_selectedTargetIds.join(','))
      ..write('|')
      ..write(_selectedIndices.join(','))
      ..write('|')
      ..write(_isZhangBaMode)
      ..write(_isRenDeMode)
      ..write(_isChuHaiMode)
      ..write(_isResponding)
      ..write(_isDiscardPhase)
      ..write('|')
      ..write(_askPrompt)
      ..write('|')
      ..write(_waitingSeatId)
      ..write('|')
      ..write(_waitingForDodge)
      ..write('|')
      ..write(_wuxieTargetId)
      ..write(_wuxieBadgeState)
      ..write(_wuxieTrickName)
      ..write(_wuxieStampVisible)
      ..write('|')
      ..write(_dodgedStamp)
      ..write('|')
      ..write(_aoeBanner)
      ..write('|')
      ..write(_hitSeats.join(','))
      ..write('|')
      ..write(_yiJueCancelled.join(','))
      ..write('|')
      ..write(_roleMarks.toString())
      ..write('|')
      ..write(_shownCards.length)
      ..write(':')
      ..write(_shownCards.map((c) => c.name).join(','))
      ..write('|')
      ..write(_huoGongShown)
      ..write(_huoGongTargetName)
      ..write('|')
      ..write(_handCards.length)
      ..write(':')
      ..write(_handCards.map((c) => '${c.index}${c.typeKey}').join(','))
      ..write('|')
      ..write(_weapon)
      ..write(_armor)
      ..write(_defHorse)
      ..write(_offHorse)
      ..write('|')
      ..write(_hp)
      ..write('/')
      ..write(_maxHp)
      ..write('|')
      ..write(_myArmor)
      ..write('|')
      ..write(_myMarks.map((m) => '${m.name}${m.count}${m.desc}').join(','))
      ..write('|')
      ..write(_skills
          .map((s) =>
              '${s.name}:${s.sealedRounds}:${s.immuneCooldown}:${s.disabledThisTurn}')
          .join(','))
      ..write('|')
      ..write(_auras.map((a) => '${a.name}:${a.desc}').join(','))
      ..write('|')
      ..write(_gainedSkillTags.entries
          .map((e) => '${e.key}=${e.value.join("/")}')
          .join(','))
      ..write('|')
      ..write(_isDead)
      ..write(_myFlipped)
      ..write(_wineBonus)
      ..write(_myFaction)
      ..write(_myExileCount)
      ..write('|')
      ..write(_wuguPhase)
      ..write(_wuguPickerId)
      ..write(_wuguSlots.length)
      ..write('|')
      ..write(_keJiUsedMask)
      // 座次变化（服务端座次调整广播 / 换位）必须触发牌桌层重建：
      // 环形摆位与每张武将卡下方的「N号位」徽章都直接读这些字段。
      ..write('|')
      ..write(_mySeat)
      ..write('/')
      ..write(_seatCount)
      // 双将副将 / 休整状态：任一变化都要重建牌桌层（将面、蒙灰、目标可选性）。
      ..write('|')
      ..write(_restingIds.join(','))
      ..write('|')
      ..write(_subHeroes.entries.map((e) => '${e.key}=${e.value}').join(','))
      ..write('|')
      ..write(_failedMissions.join(','))
      ..write('|')
      ..write(_extraDefDistance)
      // 十常侍结党：当前亮出的主/副将常侍变化 → 立即切换将面立绘与双将名。
      ..write('|')
      ..write(_changShiMain.entries.map((e) => '${e.key}=${e.value}').join(','))
      ..write('|')
      ..write(_changShiSub.entries.map((e) => '${e.key}=${e.value}').join(','));
    for (final o in _opponents) {
      sb
        ..write(';')
        ..write(o.id)
        ..write(o.name)
        ..write(o.hero)
        ..write(o.hp)
        ..write('/')
        ..write(o.maxHp)
        ..write(o.handCount)
        ..write(o.equips)
        ..write(o.judges)
        ..write(o.marks)
        ..write(o.role)
        ..write(o.alive)
        ..write(o.distance)
        ..write(o.armor)
        ..write(o.flipped)
        ..write(o.wineBonus)
        ..write(o.faction)
        ..write(o.shield)
        ..write(o.exileCount)
        ..write(o.dying)
        ..write(o.seatNo)
        ..write(o.subHero)
        ..write(o.resting)
        ..write(o.failedMissions.join(','))
        ..write('|')
        ..write(o.extraDefDistance);
    }
    return sb.toString();
  }

  /// 手牌层 / 右侧武将装备栏的重建特征串。
  String _handSignature() {
    return <Object?>[
      _handCards.length,
      _handCards.map((c) => '${c.index}:${c.typeKey}:${c.asTransformed}:${c.deadSoldier}').join(','),
      // 本地理牌 / 排序顺序：变化时同样触发手牌层重置位（AnimatedPositioned 平滑滑行）
      _localCardOrder.join(','),
      _localStarOrder.join(','),
      _selectedIndices.join(','),
      _starCards.map((c) => '${c.index}:${c.typeKey}').join(','),
      _selectedStarIndices.join(','),
      _starExpanded,
      _maxHandCards,
      _askPrompt,
      _isResponding,
      _isDiscardPhase,
      _isJueZhiPick,
      _isDingZhouPick,
      _dingZhouNeed,
      _isXiaoLuGive,
      _discardRequired,
      _isConfirmAsk,
      _wuxieAskId,
      _activeSkill,
      _conversionOption,
      _conversionLabel,
      _conversionNeedsPanel,
      _conversionAllLocked,
      _chargeCount,
      _isZhangBaMode,
      _isRenDeMode,
      _isZhiHengMode,
      _isChuHaiMode,
      // 手牌搜牌/分类视图：开关、分类与关键字都纳入签名，触发局部手牌层刷新
      _handSearchOpen,
      _handFilter.index,
      _handQuery,
      _juShouEquips.join(','),
      _isGuanShiFuDiscard,
      _discardEquipKeys.join(','),
      _lieGongNormalizesSha,
      _shaUsable,
      _wineUsedThisTurn,
      _skills.map((s) => '${s.name}:${s.sealedRounds}:${s.immuneCooldown}').join(','),
      (_gainedSkillTags[widget.playerId] ?? const <String>[]).join(','),
      _weapon,
      _armor,
      _defHorse,
      _offHorse,
      _abolishedSlots.join(','),
      _selectedTargetIds.join(','),
      _myMarks.map((m) => '${m.name}${m.count}').join(','),
      _hp,
      _maxHp,
      _myArmor,
      _isDead,
      _myFlipped,
      _myFaction,
      _myExileCount,
      _heroName,
      _myRole,
      _myRoleCn,
      _gameMode,
      _turnPlayerId,
      _currentPhaseName,
      _countdownTotal,
      _hitSeats.join(','),
      _waitingSeatId,
      _wuxieTargetId,
      _wuxieBadgeState,
      _wuxieTrickName,
      _judgeAreaCards.join(','),
      _huoGongDiscardSuit,
      _huoGongExposeMine,
      _keJiUsedMask,
      _tianDuTrick,
    ].join('|');
  }

  /// 是否处于「正在给手牌 / 转化牌指定目标」的状态（牌桌、提示条、主视角武将卡共用）。
  ///
  /// 统一口径：只要当前声明的转化牌名是 閃 / 桃 / 酒 / 無懈可擊，一律判定为无需选目标
  /// （needsTarget = false），点选源牌后直接亮起【确定】打出 / 使用，绝不拉红线。
  bool _computeTargetSelecting() {
    // 确认型技能（慧识 / 佐幸 / 扬威 / 乱武）：点技能只点亮底部【确定】待确认，
    // 此时不进入选目标态（否则全场会误亮跳动宝剑）。
    // 【慧识】的交牌目标要等连续判定全部结束后，由服务端下发【选择目标】再点选。
    if (_pendingSkill != null) return false;
    // 【天妒】印全局锦囊（无中生有 / 桃园 / 五谷 / 南蛮 / 万箭）时不需要点角色，
    // 否则会造成全员「跳动宝剑」的误导高亮。
    if (_activeSkill == '天妒' && !_tianDuNeedsTarget) return false;
    final declaredNoTarget = _isConverting && !_conversionNeedsTarget;
    final respondingNow = _isResponding || _inResponseAsk;
    return _isChuHaiMode ||
        _isZhangBaMode ||
        _isRenDeMode ||
        _isXiaoLuGive ||
        (_activeSkill != null &&
            !declaredNoTarget &&
            !_conversionSelfTarget &&
            !respondingNow) ||
        (_askPrompt != null && _askPrompt!.contains('【选择目标】')) ||
        (_selectedIndices.isNotEmpty &&
            !respondingNow &&
            !_isDiscardPhase &&
            !declaredNoTarget &&
            _handCards.any((c) =>
                _selectedIndices.contains(c.index) &&
                (_isCardRequiringTarget(c) || c.typeKey == 'TIE_SUO_LIAN_HUAN'))) ||
        // 「星」牌（观星 / 看破 等）被选中且需要目标时，同样进入选目标态
        (_selectedStarIndices.isNotEmpty &&
            !respondingNow &&
            !_isDiscardPhase &&
            !declaredNoTarget &&
            _starCards.any((c) =>
                _selectedStarIndices.contains(c.index) &&
                (_isCardRequiringTarget(c) || c.typeKey == 'TIE_SUO_LIAN_HUAN')));
  }

  // ===== 局部刷新图层（实例只创建一次：父层重建时 Flutter 直接跳过这些子树）=====
  late final Widget _boardLayer = _BoardLayer(this);
  late final Widget _bottomLayer = _BottomLayer(this);
  late final Widget _promptLayer = _PromptLayer(this);
  late final Widget _conversionLayerWidget = _ConversionLayer(this);
  late final Widget _identityLayer = _IdentityLayer(this);
  late final Widget _statusLayer = _StatusLayer(this);
  late final Widget _effectsLayer = _EffectsLayer(this);
  late final Widget _wuGuLayer = _WuGuLayer(this);

  @override
  void dispose() {
    _subscription?.cancel();
    _disconnectSub?.cancel();
    _cardDisplayTimer?.cancel();
    _cardSweepTimer?.cancel();
    _countdownTimer?.cancel();
    _secondsVN.dispose();
    _handQueryCtrl.dispose();
    _aimFromVN.dispose();
    _aimPosVN.dispose();
    _boardRev.dispose();
    _handRev.dispose();
    _promptRev.dispose();
    _fxRev.dispose();
    for (final t in _transientTimers) {
      t.cancel();
    }
    _transientTimers.clear();
    // 对局结束时清空所有未完成的浮层（未 await 的 Future 统一收到 null）
    GlobalOverlays.instance.clearAll();
    if (JudgeStage.instance.onRespond == _sendResponse) {
      JudgeStage.instance.onRespond = null;
    }
    JudgeStage.instance.reset();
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

  /// 【方天画戟】（攻击范围 4）：当此【杀】是你最后一张手牌时，
  /// 可额外指定至多 2 名目标（总共最多 3 名），按座次依次结算。
  bool get _fangTianMultiTarget =>
      _weapon == '方天画戟' &&
      _handCards.length == 1 &&
      _selectedIndices.isNotEmpty &&
      _handCards.any((c) =>
          _selectedIndices.contains(c.index) && isShaTypeKey(c.typeKey));

  @override
  Widget build(BuildContext context) {
    // 安卓手机竖屏（9:16 / 20:9）走独立的三段式布局：对手区 / 结算台 / 操控区，
    // 不再套用 1500×940 的桌面设计基准。Windows 桌面端仍走下方原横屏布局。
    if (ScreenLayout.isPortraitMobile(context)) {
      return _buildMobileScaffold();
    }
    // 根 build 刻意不读取任何对局状态：所有状态变化都通过 _boardRev/_handRev/
    // _promptRev/_fxRev 通知到各自的局部层（见下方各 Layer 组件），
    // 因此弹窗开合 / 悬停 / 倒计时走动 / 手牌点选都不会重建整棵树。
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFF0D0906),
      endDrawer: _buildLogDrawer(),
      // 窗口放大（尤其全屏）时整体等比放大，键盘区/卡牌/字号一起变大
      // 手机端外层再套 SafeArea：避开刘海/挖孔（左侧摄像头）与底部手势条；
      // 桌面端窗口没有 insets，这层等价于空操作。
      body: SafeArea(
        child: ScaledStage(
        extraScale: AppSettings.instance.uiScale,
        // 说明：这里刻意不再挂 MouseRegion.onHover —— 指示线只在「按住卡牌拖拽」时出现，
        // 单纯点击/悬停选中【杀】只会抬起高亮 + 目标席位跳剑，不再跟随鼠标画红线。
        child: Stack(
            key: _stageKey,
            children: [
              const GameBackground(),
              LayoutBuilder(
                builder: (context, stageBox) {
                  // 底部手牌区占屏高约 26%：手牌尺寸再收紧后底部操作区继续保持紧凑，
                  // 把高度让给牌桌视野（提示条是悬浮图层，不吃这块高度）。
                  final bottomH = stageBox.maxHeight.isFinite
                      ? (stageBox.maxHeight * 0.26).clamp(212.0, 312.0).toDouble()
                      : 252.0;
                  return RepaintBoundary(
                    child: Stack(
                      children: [
                        Column(
                          children: [
                            // 顶部留白 = 胶囊按钮的实际触控高度（手机端 ≥40dp），
                            // 保证席位卡顶排不与右上角按钮重叠（桌面约 50，与旧值 46 基本一致）。
                            SizedBox(height: touchTargetMin(22) + 10),
                            // 五谷丰登展台只允许占用「牌桌区域」（手牌区顶边以上）：
                            // 放进 Expanded 里 → 永远不会压住底部手牌区 / 提示条，
                            // 也不会拦截手牌与【确定/取消】的点击（无懈询问期间可正常响应）。
                            Expanded(
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  _boardLayer,
                                  _wuGuLayer,
                                ],
                              ),
                            ),
                            SizedBox(height: bottomH, child: _bottomLayer),
                          ],
                        ),
                        // 提示条：悬浮在手牌区正上方的独立图层（永不挤压手牌）
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: bottomH - 6,
                          child: _promptLayer,
                        ),
                      ],
                    ),
                  );
                },
              ),
              // 左上：身份局势
              Positioned(left: 12, top: 8, child: _identityLayer),
              // 右上：牌堆 / 轮次 / 倒计时
              Positioned(right: 12, top: 8, child: _statusLayer),
              // 特效层
              Positioned.fill(child: _effectsLayer),
              // 准星线：仅在按住卡牌拖拽时出现，只重绘这一层
              Positioned.fill(child: IgnorePointer(child: _buildAimLayer())),
              // 强化测试工具箱（仅管理员 + 测试模式开启时自行浮现，位于牌桌左边缘）
              Positioned(left: 4, top: 96, child: DebugToolbarOverlay(host: this)),
              // 技能转化浮层（通用组件 SkillConversionOverlay）
              // 双模式分流：可声明牌型 ≥2 才弹中央面板；唯一可声明时直接用手牌上的铭牌（模式二）
              Positioned.fill(child: _conversionLayerWidget),
              // 全局交互浮层已统一挂载在 App 根节点（main.dart 的 MaterialApp.builder），
              // 这里不再重复挂载，否则同一份 GlobalOverlays 会被两个图层各画一遍。
            ],
          ),
        ),
      ),
    );
  }
}

/// 牌桌层：只在 _boardRev 变化时重建（鼠标移动 / 秒数跳动 / 面板开合都不再重绘席位）。
class _BoardLayer extends StatefulWidget {
  final _GameRoomScreenState host;
  const _BoardLayer(this.host);
  @override
  State<_BoardLayer> createState() => _BoardLayerState();
}

class _BoardLayerState extends State<_BoardLayer> {
  @override
  void initState() {
    super.initState();
    widget.host._boardRev.addListener(_tick);
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.host._boardRev.removeListener(_tick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: widget.host._buildBoard(widget.host._computeTargetSelecting()),
      );
}

/// 手牌区 + 左下工具栏 + 右下武将/装备区：只在手牌特征串变化时重建。
class _BottomLayer extends StatefulWidget {
  final _GameRoomScreenState host;
  const _BottomLayer(this.host);
  @override
  State<_BottomLayer> createState() => _BottomLayerState();
}

class _BottomLayerState extends State<_BottomLayer> {
  @override
  void initState() {
    super.initState();
    widget.host._handRev.addListener(_tick);
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.host._handRev.removeListener(_tick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: widget.host._buildBottomBar(),
      );
}

/// 悬浮提示条层：倒计时秒数 / 提示文案变化只重建这一条。
class _PromptLayer extends StatefulWidget {
  final _GameRoomScreenState host;
  const _PromptLayer(this.host);
  @override
  State<_PromptLayer> createState() => _PromptLayerState();
}

class _PromptLayerState extends State<_PromptLayer> {
  late final Listenable _deps =
      Listenable.merge(<Listenable>[widget.host._promptRev, widget.host._secondsVN]);

  @override
  void initState() {
    super.initState();
    _deps.addListener(_tick);
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _deps.removeListener(_tick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: widget.host._buildPromptBar(),
      );
}

/// 技能转化浮层（中央古风面板 + 无极暗角）：只在手牌特征串变化时重建。
class _ConversionLayer extends StatefulWidget {
  final _GameRoomScreenState host;
  const _ConversionLayer(this.host);
  @override
  State<_ConversionLayer> createState() => _ConversionLayerState();
}

class _ConversionLayerState extends State<_ConversionLayer> {
  @override
  void initState() {
    super.initState();
    widget.host._handRev.addListener(_tick);
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.host._handRev.removeListener(_tick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: widget.host._buildConversionLayer(),
      );
}

/// 左上「身份局势」层：仅随 `_promptRev`（任何 `_refresh`）重建这一小块。
class _IdentityLayer extends StatefulWidget {
  final _GameRoomScreenState host;
  const _IdentityLayer(this.host);
  @override
  State<_IdentityLayer> createState() => _IdentityLayerState();
}

class _IdentityLayerState extends State<_IdentityLayer> {
  @override
  void initState() {
    super.initState();
    widget.host._promptRev.addListener(_tick);
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.host._promptRev.removeListener(_tick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: widget.host._buildIdentityPanel(),
      );
}

/// 右上状态胶囊层：牌堆/轮次/体力/护甲/光环/倒计时/BGM/退出。
/// 倒计时圆环内部自己订阅 `_secondsVN`，本层只随 `_promptRev` 重建。
class _StatusLayer extends StatefulWidget {
  final _GameRoomScreenState host;
  const _StatusLayer(this.host);
  @override
  State<_StatusLayer> createState() => _StatusLayerState();
}

class _StatusLayerState extends State<_StatusLayer> {
  @override
  void initState() {
    super.initState();
    widget.host._promptRev.addListener(_tick);
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.host._promptRev.removeListener(_tick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDrunk =
        widget.host._myMarks.any((m) => m.name.contains('酒'));
    return RepaintBoundary(
      child: widget.host._buildStatusCapsule(isDrunk),
    );
  }
}

/// 特效层：飞牌 / 席位飘字 / 爆点 / 横幅 / 中央大字，只在 `_fxRev` 变化时重建。
class _EffectsLayer extends StatefulWidget {
  final _GameRoomScreenState host;
  const _EffectsLayer(this.host);
  @override
  State<_EffectsLayer> createState() => _EffectsLayerState();
}

class _EffectsLayerState extends State<_EffectsLayer> {
  @override
  void initState() {
    super.initState();
    widget.host._fxRev.addListener(_tick);
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.host._fxRev.removeListener(_tick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: Stack(
          clipBehavior: Clip.none,
          children: widget.host._buildEffects(),
        ),
      );
}

/// 五谷丰登展台层：只在 `_boardRev` 变化时重建（展台内容属于牌桌状态）。
class _WuGuLayer extends StatefulWidget {
  final _GameRoomScreenState host;
  const _WuGuLayer(this.host);
  @override
  State<_WuGuLayer> createState() => _WuGuLayerState();
}

class _WuGuLayerState extends State<_WuGuLayer> {
  @override
  void initState() {
    super.initState();
    widget.host._boardRev.addListener(_tick);
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.host._boardRev.removeListener(_tick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.host._buildWuGuStageLayer();
}
