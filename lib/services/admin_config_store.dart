import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/hero_tier.dart';
import '../models/skill_rarity.dart';

/// 管理员动态配置覆盖层（客户端内存镜像）。
///
/// 与服务端 `com.threekingdom.config.AdminConfigStore` 的 `admin_overrides.json` 一一对应：
/// - `heroTiers`：武将强度评级覆盖（图鉴 / 选将界面优先读取，缺项回退 [HeroTiers.of] 默认档）；
/// - `skillRarities`：技能七阶品阶覆盖（图鉴 / 技能详情 / 局内技能按钮优先读取，缺项回退默认品阶）；
/// - `testModeEnabled`：强化测试模式总开关（开启后局内自动浮现测试工具箱）。
///
/// 数据来源：`SocketService` 全局拦截 `ADMIN_CONFIG_SYNC`（新连接握手、登录、管理员保存后广播都会下发）。
/// 修改入口：大厅左侧栏【管理】面板 → 保存并同步 → `ADMIN_UPDATE_CONFIG` → 服务端落盘并广播。
class AdminConfigStore extends ChangeNotifier {
  AdminConfigStore._();

  static final AdminConfigStore instance = AdminConfigStore._();

  final Map<String, String> _heroTiers = <String, String>{};
  final Map<String, String> _skillRarities = <String, String>{};
  bool _testModeEnabled = false;
  bool _isAdmin = false;
  File? _cacheFile;
  bool _cacheEnabled = false;

  /// 启动时调用：从本地缓存恢复最近一次服务端下发的配置，并开启后续自动写盘。
  ///
  /// 缓存位于 `%APPDATA%/ThreeKingdomsLAN/admin_cache.json`（与 settings.json 同目录），
  /// 不会随客户端重建/更新/重启丢失；未收到服务端新配置时仍以它为最高优先级。
  Future<void> initLocalCache() async {
    if (_cacheEnabled) return;
    _cacheFile = _defaultCacheFile();
    try {
      final File f = _cacheFile!;
      if (f.existsSync()) {
        _applyJsonInternal(await f.readAsString());
      }
    } catch (_) {
      // 缓存读取失败：忽略，等待服务端 ADMIN_CONFIG_SYNC 覆盖
    }
    _cacheEnabled = true;
  }

  static File _defaultCacheFile() {
    final Map<String, String> env = Platform.environment;
    final String base = env['APPDATA'] ?? env['HOME'] ?? Directory.current.path;
    final String sep = Platform.pathSeparator;
    return File('$base${sep}ThreeKingdomsLAN${sep}admin_cache.json');
  }

  /// 测试专用：改用指定缓存文件（并尝试加载）；传 null 关闭本地缓存，避免污染真实用户目录。
  @visibleForTesting
  Future<void> useCacheFileForTesting(File? file) async {
    _cacheFile = file;
    _cacheEnabled = false;
    if (file != null && file.existsSync()) {
      try {
        _applyJsonInternal(file.readAsStringSync());
      } catch (_) {
        // 忽略损坏缓存
      }
    }
    _cacheEnabled = file != null;
  }

  /// 本会话是否已通过管理员认证（断开连接/退出时清除）。
  bool get isAdmin => _isAdmin;

  /// 强化测试模式是否开启（服务端统一下发）。
  bool get testModeEnabled => _testModeEnabled;

  Map<String, String> get heroTiers => Map<String, String>.unmodifiable(_heroTiers);

  Map<String, String> get skillRarities => Map<String, String>.unmodifiable(_skillRarities);

  /// 管理员鉴权状态变化（登录成功 / 断线失效）。
  void setAdmin(bool value) {
    if (_isAdmin == value) return;
    _isAdmin = value;
    notifyListeners();
  }

  /// 断线时调用：连接级管理员身份随连接失效（配置覆盖仍保留到下次同步）。
  void onDisconnected() {
    if (!_isAdmin) return;
    _isAdmin = false;
    notifyListeners();
  }

  /// 应用服务端下发的配置 JSON（`{testModeEnabled, heroTiers, skillRarities}`）。
  /// 同时写入本地缓存，供重启/重建后（服务端同步到达前）继续展示管理员设置的品阶。
  void applyJson(String data) {
    if (_applyJsonInternal(data) && _cacheEnabled) _persistCache();
  }

  bool _applyJsonInternal(String data) {
    try {
      final Object? root = jsonDecode(data);
      if (root is! Map) return false;
      _heroTiers
        ..clear()
        ..addAll(_stringMap(root['heroTiers']));
      _skillRarities
        ..clear()
        ..addAll(_stringMap(root['skillRarities']));
      final Object? tm = root['testModeEnabled'];
      _testModeEnabled = tm == true || tm.toString() == 'true';
      notifyListeners();
      return true;
    } catch (_) {
      // 畸形 JSON：保留旧值，不影响其它功能
      return false;
    }
  }

  void _persistCache() {
    final File? f = _cacheFile;
    if (!_cacheEnabled || f == null) return;
    try {
      f.parent.createSync(recursive: true);
      final File tmp = File('${f.path}.tmp');
      tmp.writeAsStringSync(
        jsonEncode(<String, Object>{
          'savedAt': DateTime.now().toIso8601String(),
          'testModeEnabled': _testModeEnabled,
          'heroTiers': _heroTiers,
          'skillRarities': _skillRarities,
        }),
        flush: true,
      );
      if (f.existsSync()) f.deleteSync();
      tmp.renameSync(f.path);
    } catch (_) {
      // 写缓存失败不影响游戏
    }
  }

  /// 管理面板本地修改（保存并同步前先更新本地镜像，让图鉴等立即预览效果）。
  void updateLocal({
    Map<String, String>? heroTiers,
    Map<String, String>? skillRarities,
    bool? testModeEnabled,
  }) {
    if (heroTiers != null) {
      _heroTiers
        ..clear()
        ..addAll(heroTiers);
    }
    if (skillRarities != null) {
      _skillRarities
        ..clear()
        ..addAll(skillRarities);
    }
    if (testModeEnabled != null) _testModeEnabled = testModeEnabled;
    notifyListeners();
  }

  /// 序列化为可提交给 `ADMIN_UPDATE_CONFIG` 的 JSON。
  String toJson() => jsonEncode(<String, Object>{
        'testModeEnabled': _testModeEnabled,
        'heroTiers': _heroTiers,
        'skillRarities': _skillRarities,
      });

  // ==================== 覆写查询 ====================

  /// 武将强度评级覆盖（无覆盖/无法识别 → null，调用方回退默认档）。
  HeroTier? tierOf(String heroName) => parseTier(_heroTiers[heroName.trim()]);

  /// 技能品阶覆盖（无覆盖/无法识别 → null，调用方回退默认品阶）。
  SkillRarity? rarityOf(String skillName) => parseRarity(_skillRarities[skillName.trim()]);

  static HeroTier? parseTier(String? raw) {
    if (raw == null) return null;
    final String s = raw.trim();
    if (s.isEmpty) return null;
    for (final HeroTier t in HeroTier.values) {
      if (t.tag.toLowerCase() == s.toLowerCase() || t.label == s) return t;
    }
    switch (s) {
      case '神':
      case '神将':
      case '最强':
      case '顶级':
      case '传说':
      case '传奇':
        return HeroTier.boss;
      case '强':
      case '强力':
      case '较强':
      case '史诗':
        return HeroTier.strong;
      case '中':
      case '中等':
      case '普通':
        return HeroTier.medium;
      case '弱':
      case '偏弱':
        return HeroTier.weak;
      case '废物':
      case '最弱':
      case '垫底':
        return HeroTier.trash;
    }
    return null;
  }

  static SkillRarity? parseRarity(String? raw) {
    if (raw == null) return null;
    final String s = raw.trim();
    if (s.isEmpty) return null;
    for (final SkillRarity r in SkillRarity.values) {
      if (r.key.toLowerCase() == s.toLowerCase() || r.label == s) return r;
    }
    return null;
  }

  static Map<String, String> _stringMap(Object? raw) {
    final Map<String, String> out = <String, String>{};
    if (raw is! Map) return out;
    raw.forEach((Object? k, Object? v) {
      if (k == null || v == null) return;
      final String key = k.toString().trim();
      final String val = v.toString().trim();
      if (key.isNotEmpty && val.isNotEmpty) out[key] = val;
    });
    return out;
  }
}
