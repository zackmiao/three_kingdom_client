import 'hero_plugin.dart';
import 'moucaocao/moucaocao_plugin.dart';
import 'mouguanyu/mouguanyu_plugin.dart';
import 'mouhuangzhong/mouhuangzhong_plugin.dart';
import 'moucaoren/moucaoren_plugin.dart';
import 'moucaopi/moucaopi_plugin.dart';
import 'mouyujin/mouyujin_plugin.dart';
import 'mouzhangfei/mouzhangfei_plugin.dart';
import 'mouzhaoyun/mouzhaoyun_plugin.dart';
import 'simazhao/simazhao_plugin.dart';
import 'zhouchu/zhouchu_plugin.dart';

/// 武将客户端插件注册表（与服务端 `com.threekingdom.hero` 一一对应）。
///
/// 新增武将：在 `lib/heroes/<拼音>/` 下新建 `HeroPlugin` 常量，
/// 然后在本文件 `_registry` 里加一行即可。
class HeroPlugins {
  HeroPlugins._();

  static final Map<String, HeroPlugin> _registry = <String, HeroPlugin>{};

  static bool _ready = false;

  static void _ensureLoaded() {
    if (_ready) return;
    _ready = true;
    for (final p in <HeroPlugin>[
      simaZhaoPlugin,
      zhouChuPlugin,
      mouZhangFeiPlugin,
      mouCaoCaoPlugin,
      mouYuJinPlugin,
      mouCaoPiPlugin,
      mouGuanYuPlugin,
      mouHuangZhongPlugin,
    mouCaoRenPlugin,
      mouZhaoYunPlugin,
    ]) {
      _registry[p.name] = p;
    }
  }

  /// 注册（或覆盖）一个插件。
  static void register(HeroPlugin plugin) {
    _ensureLoaded();
    _registry[plugin.name] = plugin;
  }

  /// 按武将名取插件（未插件化的武将返回 null）。
  static HeroPlugin? of(String heroName) {
    _ensureLoaded();
    return _registry[heroName];
  }

  /// 已插件化的全部武将。
  static List<HeroPlugin> all() {
    _ensureLoaded();
    return _registry.values.toList();
  }

  /// 武将的专属提示（无则返回 null）。
  static String? noteOf(String heroName) => of(heroName)?.note;

  /// 武将的专属标记样式（未定义返回 null）。
  static HeroMarkSpec? markSpec(String heroName, String markName) {
    final p = of(heroName);
    if (p == null) return null;
    for (final m in p.marks) {
      if (markName.startsWith(m.markName)) return m;
    }
    return null;
  }
}
