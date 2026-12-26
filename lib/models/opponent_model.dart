class OpponentModel {
  final String id;
  final String name;
  final String hero;
  final int hp;
  final int maxHp;
  final int handCount;
  final String equips;
  final String judges;
  final String marks; // 专属标记数据
  final String role; // MAIN / LOYAL / REBEL / TRAITOR / HIDDEN
  final bool alive;
  final int distance;
  final int armor;
  final bool flipped;
  final int wineBonus;
  /// 当前势力（WEI / QUN / SHU / WU / SHEN），随【篡权】等技能实时变化。
  final String faction;
  /// 护盾值（先于护甲承伤）。
  final int shield;
  /// 武将牌上扣置的牌数量（【弑龙】【成务】）。
  final int exileCount;

  /// 濒死中（体力为 0 但尚未判定阵亡），客户端在卡面写「濒死」而不是「阵亡」。
  final bool dying;

  /// 座位号（1 起，由服务端下发）：牌桌按「上家在右、下家在左」的顺时针顺序摆位，
  /// 每个武将框旁还会标注「N 号位」。
  final int seatNo;

  /// 副将名（双将，如【十常侍·结党】）：服务端可把 `hero` 直接写成 `张让·赵忠`，
  /// 也可通过追加字段 / SYNC_STATE 的 `SUBHERO:` 段单独下发。
  final String subHero;

  /// 休整（移出游戏，下轮回归）：卡面蒙灰盖印章，且不能成为任何牌 / 技能的目标。
  final bool resting;

  /// 【通用使命技失败】已失败的使命技名（服务端 OPPONENTS 第 23 位，逗号分隔或 `-`）。
  final List<String> failedMissions;

  /// 【防御距离技能加成】其他角色计算与该角色的距离 +X（服务端 OPPONENTS 第 24 位，
  /// 如公孙康【据辽】、星黄忠【势敌·阴】）。不含防御马本身的 +y。
  final int extraDefDistance;

  OpponentModel({
    required this.id,
    required this.name,
    required this.hero,
    required this.hp,
    required this.maxHp,
    required this.handCount,
    required this.equips,
    required this.judges,
    required this.marks,
    this.role = "HIDDEN",
    this.alive = true,
    this.distance = 1,
    this.armor = 0,
    this.flipped = false,
    this.wineBonus = 0,
    this.faction = "",
    this.shield = 0,
    this.exileCount = 0,
    this.dying = false,
    this.seatNo = 0,
    this.subHero = '',
    this.resting = false,
    this.failedMissions = const <String>[],
    this.extraDefDistance = 0,
  });

  static OpponentModel? parse(String token) {
    if (token.trim().isEmpty) return null;
    final p = token.split('#');
    if (p.length < 8) return null;
    // 追加字段（下标 20 起）：20 = 副将名，21 = 休整标志，22 = 失败使命技列表（逗号分隔），
    // 23 = 技能提供的防御距离加成 extraDefDistance（可选，老服务端省略视为 0）。
    String subHero = '';
    bool resting = false;
    String failedRaw = '';
    int extraDefDistance = 0;
    for (int i = 20; i < p.length; i++) {
      final String t = p[i].trim();
      if (i == 20) {
        // 兼容旧式宽荣写法：`#1` 直接表示休整（新格式第 20 位是副将名或 `-`）
        if (t == '1') {
          resting = true;
        } else if (t.isNotEmpty && t != '-' && t != '0') {
          subHero = t;
        }
        continue;
      }
      if (i == 21) {
        if (t == '1') {
          resting = true;
        } else if (t.isNotEmpty && t != '-' && t != '0' && subHero.isEmpty) {
          subHero = t;
        }
        continue;
      }
      if (i == 22) {
        if (t.isNotEmpty && t != '-') failedRaw = t;
        continue;
      }
      if (i == 23) {
        extraDefDistance = int.tryParse(t) ?? 0;
        if (extraDefDistance < 0) extraDefDistance = 0;
        continue;
      }
      if (t.isEmpty || t == '-') continue;
      if (t == '1') {
        resting = true;
        continue;
      }
      if (t == '0') continue;
      if (subHero.isEmpty) subHero = t;
    }
    final List<String> failedMissions = failedRaw.isEmpty
        ? const <String>[]
        : failedRaw
            .split(RegExp(r'[,，;；]'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
    // 兼容：休整也允许以公开标记 `休整` 下发
    if (!resting) {
      final String marks = p.length > 8 ? p[8] : '';
      if (marks.contains('休整')) resting = true;
    }
    return OpponentModel(
      id: p[0],
      name: p[1],
      hero: p[2],
      hp: int.tryParse(p[3]) ?? 4,
      maxHp: int.tryParse(p[4]) ?? 4,
      handCount: int.tryParse(p[5]) ?? 0,
      equips: p[6],
      judges: p[7],
      marks: p.length > 8 ? p[8] : "",
      role: p.length > 9 ? p[9] : "HIDDEN",
      alive: p.length > 10 ? p[10] == "1" : true,
      distance: p.length > 11 ? (int.tryParse(p[11]) ?? 1) : 1,
      armor: p.length > 12 ? (int.tryParse(p[12]) ?? 0) : 0,
      flipped: p.length > 13 && p[13] == "1",
      wineBonus: p.length > 14 ? (int.tryParse(p[14]) ?? 0) : 0,
      faction: p.length > 15 ? p[15].trim() : "",
      shield: p.length > 16 ? (int.tryParse(p[16]) ?? 0) : 0,
      exileCount: p.length > 17 ? (int.tryParse(p[17]) ?? 0) : 0,
      dying: p.length > 18 && p[18].trim() == '1',
      seatNo: p.length > 19 ? (int.tryParse(p[19]) ?? 0) : 0,
      subHero: subHero,
      resting: resting,
      failedMissions: failedMissions,
      extraDefDistance: extraDefDistance,
    );
  }

  /// 身份中文名（隐藏身份返回问号）
  String get roleLabel {
    switch (role) {
      case "MAIN":
        return "主公";
      case "LOYAL":
        return "忠臣";
      case "REBEL":
        return "反贼";
      case "TRAITOR":
        return "内奸";
      case "WARM":
        return "暖方";
      case "COLD":
        return "冷方";
      case "LORD":
        return "地主";
      case "FARMER":
        return "农民";
      default:
        return "？";
    }
  }
}
