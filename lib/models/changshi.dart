/// 十常侍（【党锢】结党）：常侍技能名 → 掌权宦官人名。
///
/// 与服务端 `ShiChangShiHero.CHANG_SHI_PERSON` 保持一致：
/// 服务端【结党】浮层里的候选 `hero` 字段是常侍牌（技能）名，而展示与立绘要用宦官人名；
/// 牌桌 SYNC_STATE 的 `SUBHERO` 段与技能表（SKILLS / OPPSKILLS）里也只出现技能名。
/// 这里集中做一次映射，避免各页面各自硬编码。
const Map<String, String> changShiSkillPersons = <String, String>{
  '滔乱': '张让',
  '鸩咽': '赵忠',
  '自谋': '孙璋',
  '广材': '毕岚',
  '谣诼': '夏恽',
  '宵赂': '韩悝',
  '窥机': '栗嵩',
  '叱吓': '段珪',
  '逆取': '郭胜',
  '妙语': '高望',
};

/// 十常侍十位宦官的展示名（顺序与服务端常侍牌池一致）。
const List<String> changShiPersonNames = <String>[
  '张让',
  '赵忠',
  '孙璋',
  '毕岚',
  '夏恽',
  '韩悝',
  '栗嵩',
  '段珪',
  '郭胜',
  '高望',
];

const Set<String> _changShiPersonSet = <String>{
  '张让',
  '赵忠',
  '孙璋',
  '毕岚',
  '夏恽',
  '韩悝',
  '栗嵩',
  '段珪',
  '郭胜',
  '高望',
};

const Set<String> changShiSkillNames = <String>{
  '滔乱',
  '鸩咽',
  '自谋',
  '广材',
  '谣诼',
  '宵赂',
  '窥机',
  '叱吓',
  '逆取',
  '妙语',
};

/// 把常侍技能名（或带括号的别名，如「张让（滔乱）」）解析成宦官人名。
///
/// 已经是常侍人名时原样返回；与十常侍无关的名字也原样返回，调用方无需再判空。
String changShiPersonOf(String raw) {
  final String name = raw.trim();
  if (name.isEmpty) return name;
  if (_changShiPersonSet.contains(name)) return name;
  final String? bySkill = changShiSkillPersons[name];
  if (bySkill != null) return bySkill;
  // 组合写法：「张让（滔乱）」「滔乱·张让」「【滔乱】」等：逐段识别，先认人名，再认技能名。
  final Iterable<String> pieces = name
      .split(RegExp(r'[·・/|、，,（）()【】\[\]\s]+'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty);
  for (final piece in pieces) {
    if (_changShiPersonSet.contains(piece)) return piece;
  }
  for (final piece in pieces) {
    final String? person = changShiSkillPersons[piece];
    if (person != null) return person;
  }
  return name;
}

/// 从技能名列表里按出现顺序提取已亮出的常侍宦官人名（去重）。
///
/// 服务端【党锢】结党时按「主将技能 → 副将技能」的顺序挂载技能，
/// 因此第一个就是主将（mainChangShi），第二个就是副将（subChangShi）。
List<String> changShiPersonsFromSkills(Iterable<String> skillNames) {
  final List<String> out = <String>[];
  for (final String raw in skillNames) {
    final String name = raw.trim();
    if (name.isEmpty) continue;
    String? person;
    if (_changShiPersonSet.contains(name)) {
      person = name;
    } else {
      person = changShiSkillPersons[name];
    }
    if (person == null) continue;
    if (!out.contains(person)) out.add(person);
  }
  return out;
}
