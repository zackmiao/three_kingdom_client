import 'dart:ffi';
import 'dart:io';
import 'dart:math';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

import 'user_service.dart';

/// 游戏音频服务。
///
/// 两条播放通道，都不依赖第三方音频插件：
/// - **wav 音效**：`winmm.dll!PlaySoundW`，素材在 `assets/audio/sfx/*.wav`（程序合成，节奏提示用）
/// - **mp3 官方素材**：`winmm.dll!mciSendStringW`（MCI 的 mpegvideo 设备），素材在
///   `assets/audio/handle/**`（卡牌语音 / 卡牌音效 / 文字播报 / 背景音乐）
///
/// 首次播放时把资源解包到临时目录（文件名统一改成 ASCII，避免 MCI 在非 ASCII 路径上打不开），
/// 之后复用同一路径缓存。所有失败都静默处理：宁可没有声音也不打断对局。
class AudioService {
  AudioService._();

  static final AudioService instance = AudioService._();

  static const String _sfxDir = 'assets/audio/sfx';
  static const String _handleDir = 'assets/audio/handle';

  static const int _sndAsync = 0x0001;
  static const int _sndNoDefault = 0x0002;
  static const int _sndFilename = 0x00020000;

  static const Set<String> _sfx = {
    'play', 'draw', 'damage', 'heal', 'shield', 'judge', 'click', 'turn',
    'win', 'lose', 'skill',
  };

  /// 牌名 → 卡牌语音编号（文件名形如 `01【男】杀.mp3` / `01【女】杀.mp3`）
  static const Map<String, String> _cardVoiceNum = {
    '杀': '01',
    '火杀': '02',
    '雷杀': '03',
    '闪': '04',
    '决斗': '05',
    '酒': '06',
    '火攻': '07',
    '闪电': '08',
    '无懈可击': '09',
    '顺手牵羊': '10',
    '过河拆桥': '11',
    '乐不思蜀': '12',
    '兵粮寸断': '13',
    '南蛮入侵': '14',
    '万箭齐发': '15',
    '桃园结义': '16',
    '借刀杀人': '17',
    '铁索连环': '18',
    '无中生有': '19',
    '五谷丰登': '20',
  };

  /// 国战 / 特殊 / 其他 牌名 → 语音文件相对 `卡牌语音/` 的路径（扩展用）
  static const Map<String, String> _extraCardVoice = {
    '知己知彼': '国战/21【国战】【男】知己知彼.mp3',
    '调虎离山': '国战/22【国战】【男】调虎离山.mp3',
    '固国安邦': '国战/23【国战】【男】固国安邦.mp3',
    '以逸待劳': '国战/24【国战】【男】以逸待劳.mp3',
    '远交近攻': '国战/25【国战】【男】远交近攻.mp3',
    '文和乱武': '国战/26【国战】【男】文和乱武.mp3',
    '戮力同心': '国战/27【国战】【男】戮力同心.mp3',
    '号令天下': '国战/28【国战】【男】号令天下.mp3',
    '克复中原': '国战/29【国战】【男】克复中原.mp3',
    '爆竹': '特殊/【特殊】【男】爆竹.mp3',
    '兵临城下': '特殊/【特殊】【男】兵临城下.mp3',
    '趁火打劫': '特殊/【特殊】【男】趁火打劫.mp3',
    '吃粽': '特殊/【特殊】【男】吃粽.mp3',
    '刺杀': '特殊/【特殊】【男】刺杀.mp3',
    '调度粮草': '特殊/【特殊】【男】调度粮草.mp3',
    '调剂盐梅': '特殊/【特殊】【男】调剂盐梅.mp3',
    '斗转星移': '特殊/【特殊】【男】斗转星移.mp3',
    '毒': '特殊/【特殊】【男】毒.mp3',
    '分兵搦战': '特殊/【特殊】【男】分兵搦战.mp3',
    '釜底抽薪': '特殊/【特殊】【男】釜底抽薪.mp3',
    '刮骨疗毒': '特殊/【特殊】【男】刮骨疗毒.mp3',
    '箭如雨发': '特殊/【特殊】【男】箭如雨发.mp3',
    '看招': '特殊/【特殊】【男】看招.mp3',
    '联军盛宴': '特殊/【特殊】【男】联军盛宴.mp3',
    '普天同庆': '特殊/【特殊】【男】普天同庆.mp3',
    '奇正相生': '特殊/【特殊】【男】奇正相生.mp3',
    '瑞雪丰年': '特殊/【特殊】【男】瑞雪丰年.mp3',
    '树上开花': '特殊/【特殊】【男】树上开花.mp3',
    '水淹七军': '特殊/【特殊】【男】水淹七军.mp3',
    '速战速决': '特殊/【特殊】【男】速战速决.mp3',
    '同舟共济': '特殊/【特殊】【男】同舟共济.mp3',
    '偷梁换柱': '特殊/【特殊】【男】偷梁换柱.mp3',
    '推心置腹': '特殊/【特殊】【男】推心置腹.mp3',
    '勇争上游': '特殊/【特殊】【男】勇争上游.mp3',
    '月桂酒': '特殊/【特殊】【男】月桂酒.mp3',
    'card_11215_1': '其他/card_11215_1.mp3',
    'card_11215_2': '其他/card_11215_2.mp3',
    'card_11215_3': '其他/card_11215_3.mp3',
    'card_11215_4': '其他/card_11215_4.mp3',
    'card_11223_3_1': '其他/card_11223_3_1.mp3',
    'card_11223_3_2': '其他/card_11223_3_2.mp3',
    'card_20054_1': '其他/card_20054_1.mp3',
    'card_20054_2': '其他/card_20054_2.mp3',
  };

  /// 牌种 typeKey → 卡牌音效（相对 `卡牌音效/`，列表表示随机选一条）
  static const Map<String, List<String>> _typeSfx = {
    // 普杀-1/普杀-2、雷杀-1/-2、火杀-1/-2 都不在这里播：
    // 它们只属于「真实扣血」（见 game_room_state.dart 的伤害分支），
    // 出牌瞬间播放会导致「被【闪】躲开 / 被免疫 / 护甲吸满」时也响。
    'TAO': <String>['07【音效】加血'],
    'JIU': <String>['07【音效】加血'],
    // 【闪电】不在这里：出牌/放置时应保持安静，只有「黑桃 2~9 判定生效、
    // 真的吃到 3 点雷电伤害」才播雷声，见 playLightningStrike()。
  };

  /// 装备牌 typeKey（用 10【音效】装备）
  static const Set<String> _equipTypes = {
    'ZHU_GE_LIAN_NU', 'ZHANG_BA_SHE_MAO', 'QING_GANG_JIAN', 'GUAN_SHI_FU',
    'BA_GUA_ZHEN', 'REN_WANG_DUN', 'BAI_YIN_SHI_ZI', 'TENG_JIA', 'TAI_PING_YAO_SHU',
    'OFFENSIVE_HORSE', 'DEFENSIVE_HORSE',
  };

  static const List<String> _shieldBreak = <String>[
    '其他/11【音效】盾破-1', '其他/12【音效】盾破-2',
  ];
  static const List<String> _thunderShield = <String>[
    '其他/13【音效】雷盾-1', '其他/14【音效】雷盾-2',
  ];
  static const List<String> _fireShield = <String>[
    '其他/15【音效】火盾-1', '其他/16【音效】火盾-2',
  ];

  /// 背景音乐：key → 文件（相对 `背景音乐/`）
  static const Map<String, String> bgmTracks = {
    'lobby': '02【背景】大厅',
    'classic': '01【背景】经典',
    'fierce': '03【背景】鏖战',
    'qixi': '04【背景】七夕',
    'yoka': '05【背景】游卡桌游',
    'unknown1': '06【Unknow01】',
    'unknown2': '07【Unknow02】',
  };

  bool _enabled = Platform.isWindows;
  bool _ready = false;
  DynamicLibrary? _winmm;
  Future<void>? _initFuture;

  int Function(Pointer<Utf16>, Pointer<Utf16>, int, int)? _mci;

  final Map<String, String> _paths = {};
  final Map<String, String> _handleFileNames = {};
  final Random _random = Random();
  int _aliasSeq = 0;
  String? _bgmAlias;

  bool get enabled => _enabled;

  /// 音频引擎是否已就绪（纯内存字段读取，**不会**碰 winmm/MCI，可在 build 里安全调用）。
  bool get ready => _ready;

  /// 当前是否有背景音乐在播（同样是纯字段读取）。
  bool get bgmPlaying => _bgmAlias != null;

  /// 关掉声音（设置里可以留个开关）
  void setEnabled(bool value) => _enabled = value;

  Future<void> init() async {
    if (!_enabled) return;
    _initFuture ??= _doInit();
    return _initFuture;
  }

  Future<void> _doInit() async {
    try {
      _winmm = DynamicLibrary.open('winmm.dll');
      _mci = _winmm!.lookupFunction<
          Int32 Function(Pointer<Utf16>, Pointer<Utf16>, Uint32, IntPtr),
          int Function(Pointer<Utf16>, Pointer<Utf16>, int, int)>(
          'mciSendStringW');
      _ready = true;
    } catch (_) {
      _enabled = false;
    }
  }

  // ---------------------------------------------------------------- wav 通道

  void _playWinmm(String path) {
    final lib = _winmm;
    if (lib == null || !_ready) return;
    try {
      final play = lib.lookupFunction<
          Int32 Function(Pointer<Utf16>, IntPtr, Uint32),
          int Function(Pointer<Utf16>, int, int)>('PlaySoundW');
      final ptr = path.toNativeUtf16();
      play(ptr, 0, _sndFilename | _sndAsync | _sndNoDefault);
      // PlaySoundW 在 SND_ASYNC + 文件名模式下由系统自己读文件，
      // 这里延后释放以避免个别驱动的竞态。
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        calloc.free(ptr);
      });
    } catch (_) {
      // 静默失败：宁可没有声音也不要打断对局
    }
  }

  Future<String?> _ensureAsset(String relPath, String fileName) async {
    final cached = _paths[relPath];
    if (cached != null && File(cached).existsSync()) return cached;
    try {
      final data = await rootBundle.load(relPath);
      final dir = Directory(
              '${Directory.systemTemp.path}${Platform.pathSeparator}tk_audio')
          ..createSync(recursive: true);
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      _paths[relPath] = file.path;
      return file.path;
    } catch (_) {
      return null;
    }
  }

  Future<void> playSfx(String name, {double volume = 1.0}) async {
    if (!_enabled || !_sfx.contains(name)) return;
    final settings = AppSettings.instance;
    if (!settings.sfxEnabled || settings.sfxVolume <= 0) return;
    if (volume * settings.sfxVolume < 0.06) return;
    // 快路径：路径已预热 → 不 await、不碰 IO，直接同步 PlaySoundW。
    // （此前每次 playSfx 都先 await init() 再 await _ensureAsset()，首次点击时
    //   会在主线程做资源解包 + 写盘 + Directory.createSync，导致技能按钮首点卡顿。）
    final String? cached = _paths['$_sfxDir/$name.wav'];
    if (cached != null && _ready) {
      _playWinmm(cached);
      return;
    }
    await init();
    if (!_ready) return;
    final path = await _ensureAsset('$_sfxDir/$name.wav', 'sfx_$name.wav');
    if (path == null) return;
    _playWinmm(path);
  }

  /// 预热「点击 / 技能」等短音效：提前初始化播放通道并把 wav 落到本地缓存，
  /// 保证进入牌桌后的第一次点击只是一次同步 PlaySoundW，不在 UI 线程做 IO。
  Future<void> warmSfx(Iterable<String> names) async {
    if (!_enabled) return;
    await init();
    if (!_ready) return;
    for (final name in names) {
      await _ensureAsset('$_sfxDir/$name.wav', 'sfx_$name.wav');
    }
  }

  // ---------------------------------------------------------------- mp3 通道

  int _mciSend(String command) {
    final mci = _mci;
    if (mci == null) return -1;
    final cmd = command.toNativeUtf16();
    try {
      return mci(cmd, nullptr, 0, 0);
    } finally {
      calloc.free(cmd);
    }
  }

  String _mciQuery(String command) {
    final mci = _mci;
    if (mci == null) return '';
    const int cap = 128;
    final cmd = command.toNativeUtf16();
    final buf = calloc<Uint16>(cap);
    try {
      final rc = mci(cmd, buf.cast<Utf16>(), cap, 0);
      return rc == 0 ? buf.cast<Utf16>().toDartString() : '';
    } finally {
      calloc.free(cmd);
      calloc.free(buf);
    }
  }

  /// 进入牌局时预加载固定音效到本地缓存，之后点击按钮可零 IO 同步触发。
  Future<void> preloadGameplay() async {
    if (!_enabled) return;
    await init();
    const preload = <String>[
      '卡牌音效/01【音效】普杀-1.mp3',
      '卡牌音效/02【音效】普杀-2.mp3',
      '卡牌音效/03【音效】雷杀-1.mp3',
      '卡牌音效/04【音效】雷杀-2.mp3',
      '卡牌音效/05【音效】火杀-1.mp3',
      '卡牌音效/06【音效】火杀-2.mp3',
      '卡牌音效/07【音效】加血.mp3',
      '卡牌音效/08【音效】自残.mp3',
      '卡牌音效/09【音效】闪电.mp3',
      '卡牌音效/10【音效】装备.mp3',
      '卡牌音效/其他/11【音效】盾破-1.mp3',
      '卡牌音效/其他/13【音效】雷盾-1.mp3',
      '卡牌音效/其他/15【音效】火盾-1.mp3',
      '文字播报/01一破·卧龙出山.mp3',
      '文字播报/02双连·一战成名.mp3',
      '文字播报/03三连·举世皆惊.mp3',
    ];
    for (final rel in preload) {
      final fileName = _handleFileNames.putIfAbsent(
          rel, () => 'h${_handleFileNames.length}.mp3');
      await _ensureAsset('$_handleDir/$rel', fileName);
      // 预热：常用音效一次性 open 好（别名常驻），播放时只剩 seek+play
      final warmKey = '$_handleDir/$rel';
      final warmPath = _paths[warmKey];
      if (warmPath != null && _mci != null && !_warmAliases.containsKey(warmKey)) {
        final warmAlias = 'warm${_aliasSeq++}';
        if (_mciSend('open "$warmPath" type mpegvideo alias $warmAlias') == 0) {
          _warmAliases[warmKey] = warmAlias;
        }
      }
    }
  }

  /// 已有缓存路径时零 IO 同步播放（返回 false 表示未缓存，调用方再走异步路径）。
  /// 预热别名：预加载阶段就把 mp3 `open` 好，播放时只做 seek+play，
  /// 避免每次音效都在 UI 线程里做一次 `open ... type mpegvideo`（约 3~10ms 磁盘 IO）。
  final Map<String, String> _warmAliases = <String, String>{};

  /// 已有缓存路径时零 IO 同步播放（返回 false 表示未缓存，调用方再走异步路径）。
  bool _playCached(String relPath, double effective, bool loop) {
    if (_mci == null || !_ready) return false;
    final key = '$_handleDir/$relPath';
    final path = _paths[key];
    if (path == null) return false;

    // ① 预热别名命中：stop → seek 0 → setaudio → play（纯内存态命令，无磁盘 IO）
    final warm = _warmAliases[key];
    if (warm != null) {
      _mciSend('stop $warm');
      _mciSend('seek $warm to start');
      _mciSend(
          'setaudio $warm volume to ${(effective.clamp(0.0, 1.0) * 1000).round()}');
      if (_mciSend('play $warm${loop ? ' repeat' : ''}') == 0) return true;
    }

    // ② 未预热（冷门素材首次播放）：open → play → 定时 close
    if (!File(path).existsSync()) return false;
    final alias = 'tk${_aliasSeq++}';
    if (_mciSend('open "$path" type mpegvideo alias $alias') != 0) return false;
    _mciSend('setaudio $alias volume to ${(effective.clamp(0.0, 1.0) * 1000).round()}');
    if (_mciSend('play $alias${loop ? ' repeat' : ''}') != 0) {
      _mciSend('close $alias');
      return false;
    }
    if (loop) return true;
    final lengthMs = int.tryParse(_mciQuery('status $alias length')) ?? 0;
    final waitMs = lengthMs > 200 ? lengthMs + 200 : 4000;
    Future<void>.delayed(Duration(milliseconds: waitMs), () {
      _mciSend('close $alias');
    });
    return true;
  }
  /// 播放 `assets/audio/handle` 下的 mp3。
  /// [relPath] 形如 `卡牌音效/01【音效】普杀-1.mp3`。
  Future<void> playHandle(String relPath,
      {double volume = 1.0, bool loop = false}) async {
    if (!_enabled) return;
    await init();
    if (!_ready || _mci == null) return;
    final settings = AppSettings.instance;
    if (!settings.sfxEnabled || settings.sfxVolume <= 0) return;
    final effective = volume * settings.sfxVolume;
    if (effective < 0.06) return;

    // 已预加载 → 同步立即播放，避免点击交互被 IO/异步调度拖慢
    if (!_paths.containsKey('$_handleDir/$relPath')) {
      await preloadOne(relPath);
    }
    if (_playCached(relPath, effective, loop)) return;

    final fileName = _handleFileNames.putIfAbsent(
        relPath, () => 'h${_handleFileNames.length}.mp3');
    final path = await _ensureAsset('$_handleDir/$relPath', fileName);
    if (path == null) return;
    if (_playCached(relPath, effective, loop)) return;
  }

  /// 预加载单个素材（供 playHandle 在缺缓存时补齐）。
  Future<void> preloadOne(String relPath) async {
    if (!_enabled) return;
    await init();
    final fileName = _handleFileNames.putIfAbsent(
        relPath, () => 'h${_handleFileNames.length}.mp3');
    await _ensureAsset('$_handleDir/$relPath', fileName);
  }

  String _pick(List<String> list) => list[_random.nextInt(list.length)];

  /// 繁体牌名 → 简体牌名归一。
  ///
  /// 服务端广播的转化牌名用的是繁体（殺 / 雷殺 / 火殺 / 閃 / 無懈可擊 …），
  /// 而语音表 [_cardVoiceNum] 是按简体索引的（`01【男】杀.mp3`）。
  /// 逐字替换比维护一张全量对照表更耐用，新牌名也不用再改这里。
  static String normalizeCardName(String raw) {
    if (raw.isEmpty) return raw;
    const Map<String, String> map = <String, String>{
      '殺': '杀', '閃': '闪', '無': '无', '擊': '击', '橋': '桥', '順': '顺',
      '牽': '牵', '樂': '乐', '糧': '粮', '斷': '断', '蠻': '蛮', '萬': '万',
      '齊': '齐', '園': '园', '義': '义', '鐵': '铁', '連': '连', '環': '环',
      '穀': '谷', '豐': '丰', '決': '决', '電': '电', '過': '过', '陰': '阴',
      '陽': '阳', '馬': '马', '鳥': '鸟', '龍': '龙', '機': '机', '術': '术',
      '竊': '窃', '備': '备', '將': '将', '軍': '军', '強': '强', '襲': '袭',
    };
    final StringBuffer sb = StringBuffer();
    for (final int code in raw.runes) {
      final String ch = String.fromCharCode(code);
      sb.write(map[ch] ?? ch);
    }
    return sb.toString();
  }

  /// 卡牌语音：按牌名播报「杀 / 闪 / 桃…」的中文喊话（无桃的语音，改用加血音效）
  Future<void> playCardVoice(String cardName, {bool female = false}) async {
    final settings = AppSettings.instance;
    if (!settings.voiceEnabled || settings.voiceVolume <= 0) return;
    final name = normalizeCardName(cardName.trim());
    final num = _cardVoiceNum[name];
    final String rel;
    if (num != null) {
      rel = '卡牌语音/$num【${female ? '女' : '男'}】$name.mp3';
    } else {
      final extra = _extraCardVoice[name];
      if (extra == null) return;
      rel = '卡牌语音/$extra';
    }
    await playHandle(rel, volume: settings.voiceVolume);
  }

  /// 卡牌音效：按 typeKey 播普杀/雷杀/火杀/加血/闪电/装备
  Future<void> playTypeSound(String typeKey) async {
    final key = typeKey.toUpperCase();
    final list = _typeSfx[key];
    if (list != null) {
      await playHandle('卡牌音效/${_pick(list)}.mp3', volume: 0.9);
      return;
    }
    if (_equipTypes.contains(key)) {
      await playHandle('卡牌音效/10【音效】装备.mp3', volume: 0.85);
    }
  }

  /// 受到伤害（自残音效）
  Future<void> playHurt() =>
      playHandle('卡牌音效/08【音效】自残.mp3', volume: 0.8);

  /// 【闪电】判定命中（黑桃 2~9 判定生效，目标真的吃到 3 点雷电伤害）。
  /// 出牌、放置、判定失效（移至下家）都不调用它。
  Future<void> playLightningStrike() =>
      playHandle('卡牌音效/09【音效】闪电.mp3', volume: 0.95);

  /// 护甲 / 防具吸收伤害：按属性区分雷盾 / 火盾 / 普通盾破
  Future<void> playShieldAbsorb({String nature = 'NORMAL', bool broken = false}) async {
    final n = nature.toUpperCase();
    final List<String> pool;
    if (n == 'THUNDER') {
      pool = _thunderShield;
    } else if (n == 'FIRE') {
      pool = _fireShield;
    } else {
      pool = _shieldBreak;
    }
    await playHandle('卡牌音效/${_pick(pool)}.mp3',
        volume: broken ? 0.95 : 0.7);
  }

  /// 连杀播报 / 特殊播报。
  /// [kills] 本次击杀后的连续击杀数；[damage] 单次伤害；[heal] 单次回复。
  Future<void> playBroadcast({int kills = 0, int damage = 0, int heal = 0}) async {
    String? file;
    if (heal >= 3) {
      file = '12【播报】医术高超';
    } else if (heal >= 2) {
      file = '11【播报】妙手回春';
    } else if (kills >= 7) {
      file = '07【播报】七连 诛天灭地';
    } else if (kills == 6) {
      file = '06【播报】六连 诛天灭地';
    } else if (kills == 5) {
      file = '05【播报】五连 诛天灭地';
    } else if (kills == 4) {
      file = '04【播报】四连 天下无敌';
    } else if (kills == 3) {
      file = '03【播报】三连 举世皆惊';
    } else if (kills == 2) {
      file = '02【播报】双连 一战成名';
    } else if (kills == 1) {
      file = '01【播报】一破 卧龙出山';
    } else if (damage >= 4) {
      // 单次造成 ≥4 点伤害：无双 · 万军取首
      file = '08【播报】无双 万军取首';
    } else if (damage >= 3) {
      // 单次造成 ≥3 点伤害：癫狂屠戮
      file = '09【播报】癫狂屠戮';
    } else if (kills < 0) {
      file = '10【播报】疯狂杀戮';
    }
    if (file == null) return;
    await playHandle('文字播报/$file.mp3', volume: 1.0);
  }

  /// 背景音乐（循环）。[key] 见 [bgmTracks]，传 null 停止。
  ///
  /// 全局严格单实例：MCI 的别名一旦 open 就占住设备，只把字段置空而不 close，
  /// 会留下「幽灵 BGM」——关掉音乐再打开时新旧两条别名同时响，就是双轨混响。
  /// 因此每次开启前一律 [_closeAllBgm]（stop + close 全部旧句柄），
  /// 并用 [_bgmToken] 作废掉那些「await 回来时已经过时」的并发开启。
  Future<void> playBgm(String? key) async {
    final settings = AppSettings.instance;
    final track = key == null ? null : bgmTracks[key];
    if (track == null || !settings.bgmEnabled || settings.bgmVolume <= 0) {
      stopBgm();
      return;
    }
    await init();
    if (!_ready || _mci == null) return;
    if (_bgmAlias != null && _currentBgmKey == key) return;
    final int token = ++_bgmToken;
    _closeAllBgm();
    final fileName = _handleFileNames.putIfAbsent(
        'bgm:$key', () => 'bgm${_handleFileNames.length}.mp3');
    final path = await _ensureAsset('$_handleDir/背景音乐/$track.mp3', fileName);
    if (path == null) return;
    // 期间可能又被 stopBgm() 或另一次 playBgm() 抢先，直接放弃本次开启
    if (token != _bgmToken) return;
    final alias = 'tkbgm${_aliasSeq++}';
    if (_mciSend('open "$path" type mpegvideo alias $alias') != 0) return;
    if (token != _bgmToken) {
      _mciSend('stop $alias');
      _mciSend('close $alias');
      return;
    }
    _bgmOpenAliases.add(alias);
    _mciSend(
        'setaudio $alias volume to ${(settings.bgmVolume.clamp(0.0, 1.0) * 1000).round()}');
    if (_mciSend('play $alias repeat') != 0) {
      _mciSend('stop $alias');
      _mciSend('close $alias');
      _bgmOpenAliases.remove(alias);
      return;
    }
    _bgmAlias = alias;
    _currentBgmKey = key;
    _lastBgmKey = key;
  }

  /// 仍处于 open 状态的 BGM 别名（用于彻底释放，避免双轨）。
  final Set<String> _bgmOpenAliases = <String>{};

  /// 每次 play/stop 自增，用于作废过时的异步开启。
  int _bgmToken = 0;

  /// 停掉并 close 所有已知的 BGM 句柄（含历史泄漏的），保证全局只剩一条。
  void _closeAllBgm() {
    final targets = <String>{..._bgmOpenAliases};
    final current = _bgmAlias;
    if (current != null) targets.add(current);
    for (final alias in targets) {
      _mciSend('stop $alias');
      _mciSend('close $alias');
    }
    _bgmOpenAliases.clear();
    _bgmAlias = null;
    _currentBgmKey = null;
  }

  String? _currentBgmKey;

  /// 最近一次场景曲（关闭背景音乐后仍记住，重新打开时恢复）
  String? _lastBgmKey;

  /// 设置面板改动「背景音乐开关 / 音量」后立即生效：
  /// 关闭或静音时直接 stop+close MCI 进程，避免音乐在后台继续播；
  /// 重新打开时恢复上一个场景曲，只调音量时原地 setaudio。
  Future<void> applyBgmSettings() async {
    final settings = AppSettings.instance;
    if (!settings.bgmEnabled || settings.bgmVolume <= 0) {
      stopBgm();
      return;
    }
    final alias = _bgmAlias;
    final key = _currentBgmKey ?? _lastBgmKey;
    if (key == null) return;
    if (alias != null && _currentBgmKey == key) {
      _mciSend(
          'setaudio $alias volume to ${(settings.bgmVolume.clamp(0.0, 1.0) * 1000).round()}');
      return;
    }
    await playBgm(key);
  }

  void stopBgm() {
    _bgmToken++; // 作废所有仍在 await 中的开启请求
    _closeAllBgm();
  }

  // ---------------------------------------------------------------- 兼容接口

  /// 语音已按需求整体关闭（只保留音效）；保留方法签名，避免调用点大改。
  Future<void> playVoice(String name) async {}

  /// 出牌语音（只播人声）：卡牌音效由 [playTypeSound] 负责，避免两套声音叠加。
  Future<void> playCard(String cardName) async {
    await playCardVoice(cardName);
  }

  /// 武将出场：语音关闭后不再发声（保留空实现供调用点复用）
  Future<void> playHeroIntro(String heroName) async {}
}
