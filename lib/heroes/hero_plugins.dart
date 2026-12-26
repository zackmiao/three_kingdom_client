import '../services/feature_flags.dart';
import 'hero_plugin.dart';
import 'moucaocao/moucaocao_plugin.dart';
import 'mouguanyu/mouguanyu_plugin.dart';
import 'mouhuangzhong/mouhuangzhong_plugin.dart';
import 'moulvmeng/moulvmeng_plugin.dart';
import 'moumachao/moumachao_plugin.dart';
import 'mouguojia/mouguojia_plugin.dart';
import 'shenxunyu/shenxunyu_plugin.dart';
import 'moucaoren/moucaoren_plugin.dart';
import 'moucaopi/moucaopi_plugin.dart';
import 'mouyujin/mouyujin_plugin.dart';
import 'mouzhangfei/mouzhangfei_plugin.dart';
import 'mouzhaoyun/mouzhaoyun_plugin.dart';
import 'simazhao/simazhao_plugin.dart';
import 'zhouchu/zhouchu_plugin.dart';
import 'fuqian/fuqian_plugin.dart';
import 'jiexusheng/jiexusheng_plugin.dart';
import 'mouzhugeliang/mouzhugeliang_plugin.dart';
import 'shenguojia/shenguojia_plugin.dart';
import 'gongsunkang/gongsunkang_plugin.dart';
import 'caomao/caomao_plugin.dart';
import 'peixiu/peixiu_plugin.dart';
import 'shenlusu/shenlusu_plugin.dart';
import 'simashi/simashi_plugin.dart';
import 'shichangshi/shichangshi_plugin.dart';
import 'mouzhenji/mouzhenji_plugin.dart';
import 'moudaqiao/moudaqiao_plugin.dart';
import 'yangbiao/yangbiao_plugin.dart';
import 'wenyang/wenyang_plugin.dart';
import 'liuyan/liuyan_plugin.dart';
import 'xinghuangzhong/xinghuangzhong_plugin.dart';
import 'shenganning/shenganning_plugin.dart';
import 'huaman/huaman_plugin.dart';
import 'mouchengong/mouchengong_plugin.dart';
import 'liubei/liubei_plugin.dart';
import 'caocao/caocao_plugin.dart';
import 'sunquan/sunquan_plugin.dart';
import 'mouyuanshao/mouyuanshao_plugin.dart';
import 'moulvbu/moulvbu_plugin.dart';
import 'mouhuaxiong/mouhuaxiong_plugin.dart';
import 'moutianyu/moutianyu_plugin.dart';
import 'mouzhouyu/mouzhouyu_plugin.dart';
import 'moujiaxu/moujiaxu_plugin.dart';
import 'mouzhangjiao/mouzhangjiao_plugin.dart';
import 'jiecaocao/jiecaocao_plugin.dart';
import 'shenlvmeng/shenlvmeng_plugin.dart';
import 'shentaishici/shentaishici_plugin.dart';
import 'shensunce/shensunce_plugin.dart';
import 'quyi/quyi_plugin.dart';
import 'shenluxun/shenluxun_plugin.dart';
import 'wuluxun/wuluxun_plugin.dart';
import 'wuhuangfusong/wuhuangfusong_plugin.dart';
import 'wuZhangFei/wuzhangfei_plugin.dart';
import 'wuguanyu/wuguanyu_plugin.dart';
import 'wulukang/wulukang_plugin.dart';
import 'wuzhugeliang/wuzhugeliang_plugin.dart';
import 'shidengai/shidengai_plugin.dart';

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
      mouLvMengPlugin,
      mouMaChaoPlugin,
      mouGuoJiaPlugin,
      shenXunYuPlugin,
      mouCaoRenPlugin,
      mouZhaoYunPlugin,
  fuQianPlugin,
      jieXuShengPlugin,
      mouZhugeLiangPlugin,
      shenGuoJiaPlugin,
      gongSunKangPlugin,
      caoMaoPlugin,
      peiXiuPlugin,
      shenLuSuPlugin,
      siMaShiPlugin,
      shiChangShiPlugin,
      mouZhenJiPlugin,
      mouDaQiaoPlugin,
      yangBiaoPlugin,
      wenYangPlugin,
      liuYanPlugin,
      xingHuangZhongPlugin,
      shenGanNingPlugin,
      huaManPlugin,
      mouChengGongPlugin,
      liuBeiPlugin,
      caoChaoPlugin,
      sunQuanPlugin,
      mouYuanShaoPlugin,
      mouLvBuPlugin,
      mouHuaXiongPlugin,
      mouTianYuPlugin,
      mouZhouYuPlugin,
      mouJiaXuPlugin,
      mouZhangJiaoPlugin,
      jieCaoCaoPlugin,
      shenLvMengPlugin,
      shenTaiShiCiPlugin,
      shenSunCePlugin,
      quYiPlugin,
      shenLuXunPlugin,
      wuLuXunPlugin,
      wuHuangfuSongPlugin,
      wuZhangFeiPlugin,
      wuGuanYuPlugin,
      wuLuKangPlugin,
      wuZhuGeLiangPlugin,
      shiDengAiPlugin,
    ]) {
      _registry[p.name] = p;
    }
  }

  /// 是否已注册该武将的插件（忽略 FeatureFlags；供配置型武将注册前查重）。
  static bool isKnown(String heroName) {
    _ensureLoaded();
    return _registry.containsKey(heroName);
  }

  /// 注册（或覆盖）一个插件。
  static void register(HeroPlugin plugin) {
    _ensureLoaded();
    _registry[plugin.name] = plugin;
  }

  /// 按武将名取插件（未插件化的武将返回 null）。
  ///
  /// 模块开关：`config/feature_flags.json` 里把 `hero.<武将名>` 设为 false，
  /// 该武将的客户端插件（档案 / 技能说明 / 标记样式）即视为未启用，
  /// 图鉴、选将、提示等入口都不会拿到它，但不影响其他武将。
  static HeroPlugin? of(String heroName) {
    _ensureLoaded();
    if (!FeatureFlags.instance.isEnabled('hero.$heroName')) return null;
    return _registry[heroName];
  }

  /// 已插件化且已启用的全部武将。
  static List<HeroPlugin> all() {
    _ensureLoaded();
    return _registry.values
        .where((p) => FeatureFlags.instance.isEnabled('hero.${p.name}'))
        .toList();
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
