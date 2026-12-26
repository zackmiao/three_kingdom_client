import 'dart:io';

import 'package:flutter/material.dart';
import '../../models/changshi.dart';
import '../../models/hero_model.dart';
import '../../services/hero_video.dart';

/// 武将名 -> assets/heroes 下的文件名（ASCII，避免中文路径在打包/各平台上的兼容问题）
const Map<String, String> heroAssetIds = {
  '刘备': 'liubei',
  '曹操': 'caocao',
  '孙权': 'sunquan',
  '周处': 'zhouchu',
  '谋关羽': 'mou_guanyu',
  '谋袁绍': 'mou_yuanshao',
  '谋吕布': 'mou_lvbu',
  '谋华雄': 'mou_huaxiong',
  '谋张飞': 'mou_zhangfei',
  '谋赵云': 'mou_zhaoyun',
  '谋甄姬': 'mou_zhenji',
  '谋大乔': 'mou_daqiao',
  '谋田豫': 'mou_tianyu',
  '谋黄忠': 'mou_huangzhong',
  '谋陈宫': 'mou_chengong',
  '谋曹操': 'mou_caocao',
  '谋周瑜': 'mou_zhouyu',
  '谋曹仁': 'mou_caoren',
  '谋于禁': 'mou_yujin',
  '谋贾诩': 'mou_jiaxu',
  '谋郭嘉': 'mou_guojia',
  '神荀彧': 'shen_xunyu',
  '神郭嘉': 'shen_guojia',
  '谋马超': 'mou_machao',
  '谋曹丕': 'mou_caopi',
  '谋张角': 'mou_zhangjiao',
  '谋吕蒙': 'mou_lvmeng',
  '傅佥': 'fuqian',
  '界徐盛': 'jiexusheng',
  '公孙康': 'gongsunkang',
  '曹髦': 'caomao',
  '裴秀': 'peixiu',
  '神鲁肃': 'shenlusu',
  '司马师': 'simashi',
  '十常侍': 'shichangshi',
  '杨彪': 'yangbiao',
  '文鸯': 'wenyang',
  '刘焉': 'liuyan',
  '星黄忠': 'xinghuangzhong',
  '神甘宁': 'shenganning',
  '花鬘': 'huaman',
  '界曹操': 'jiecaocao',
  '神吕蒙': 'shenlvmeng',
  '神太史慈': 'shentaishici',
  '神孙策': 'shensunce',
  '神陆逊': 'shenluxun',
  '麴义': 'quyi',
  '武·陆逊': 'wuluxun',
  '武·皇甫嵩': 'wuhuangfusong',
  '武·张飞': 'wuzhangfei',
  '武·关羽': 'wuguanyu',
  '武·陆抗': 'wulukang',
  '武·诸葛亮': 'wuzhugeliang',
  '势·邓艾': 'shidengai',
  // 十常侍·【党锢】结党后亮出的主/副将常侍（子目录原画）。
  // 结党浮层候选里的 hero 字段是常侍牌（技能）名，`[changShiPersonOf]` 会解析成人名再查表。
  '张让': 'shichangshi/zhangrang',
  '赵忠': 'shichangshi/zhaozhong',
  '孙璋': 'shichangshi/sunzhang',
  '毕岚': 'shichangshi/bilan',
  '夏恽': 'shichangshi/xiayun',
  '韩悝': 'shichangshi/hankui',
  '栗嵩': 'shichangshi/lisong',
  '段珪': 'shichangshi/duangui',
  '郭胜': 'shichangshi/guosheng',
  '高望': 'shichangshi/gaowang',
  // 使命前（火计/看破）用基础立绘；使命成功（觉醒）后切到第二形态立绘，
  // 由 TableSeatCard 按公开标记「观星」切换（两张图已按手杀原画顺序对调）。
  '谋诸葛亮': 'mou_zhugeliang_2',
  '谋诸葛亮·觉醒': 'mou_zhugeliang',
};

/// 武将将面立绘。找不到图片时退化为势力色渐变 + 姓名首字。
///
/// 若 `assets/heroes/<id>.mp4` 存在（见 [HeroVideoSupport]），右下角显示 ▶ 角标，
/// 点击/长按立绘即用系统播放器播放该视频（Windows 端唯一零依赖的 mp4 方案）。
class HeroPortrait extends StatefulWidget {
  final String hero;
  final BoxFit fit;
  final bool showFallbackText;

  /// 可选：解码宽度（像素）。候选列表预热与卡片渲染传同一值以命中同一份缓存。
  final int? cacheWidth;

  /// 武将名（或常侍技能名）→ assets/heroes 下的文件 id。
  ///
  /// 支持三种写法：`张让`、`张让（滔乱）`、`滔乱`（十常侍结党候选里 hero 字段即技能名）。
  /// 配置型自制武将的立绘覆盖（heroName → 路径/id）。由 CustomHeroConfigLoader 登记。
  static final Map<String, String> _customPortraits = <String, String>{};

  /// 登记配置型武将立绘：支持 `assets/...` 资源路径、磁盘绝对路径，
  /// 或 `assets/heroes/` 下的文件名/id（省略扩展名时按 `.jpg` 处理）。
  static void registerCustomPortrait(String hero, String portrait) {
    if (hero.trim().isEmpty || portrait.trim().isEmpty) return;
    _customPortraits[hero.trim()] = portrait.trim();
  }

  static void clearCustomPortraits() => _customPortraits.clear();

  static String? customPortraitOf(String hero) => _customPortraits[hero];

  static String? assetIdOf(String hero) {
    final String? direct = heroAssetIds[hero];
    if (direct != null) return direct;
    final String person = changShiPersonOf(hero);
    if (person != hero) return heroAssetIds[person];
    return null;
  }

  const HeroPortrait({
    super.key,
    required this.hero,
    this.fit = BoxFit.cover,
    this.showFallbackText = true,
    this.cacheWidth,
  });

  @override
  State<HeroPortrait> createState() => _HeroPortraitState();
}

class _HeroPortraitState extends State<HeroPortrait> {
  @override
  void initState() {
    super.initState();
    HeroVideoSupport.ensureLoaded().then((_) {
      if (!mounted) return;
      final id = HeroPortrait.assetIdOf(widget.hero);
      if (id != null && HeroVideoSupport.has(id)) setState(() {});
    });
  }

  Widget _fallback() {
    final color = HeroModel.forceColor(_forceOf(widget.hero));
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.85), Colors.black87],
        ),
      ),
      child: widget.showFallbackText
          ? Center(
              child: Text(
                widget.hero.isNotEmpty
                    ? widget.hero.substring(widget.hero.length - 1)
                    : '武',
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white70),
              ),
            )
          : null,
    );
  }

  Future<void> _play() async {
    final id = HeroPortrait.assetIdOf(widget.hero);
    if (id == null) return;
    final ok = await HeroVideoSupport.open(HeroVideoSupport.keyOf(id));
    if (!ok && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('该武将的视频文件不存在或系统播放器无法打开')),
      );
    }
  }

  /// 配置型自制武将立绘：配置字段优先，其次使用服务端 HERO_LIST 下发的 `#PORTRAIT:`。
  Widget _buildCustomPortrait(String raw) {
    final String p = raw.trim();
    Widget errorBuilder(BuildContext context, Object error, StackTrace? stack) => _fallback();
    if (p.startsWith('assets/')) {
      return Image.asset(
        p,
        fit: widget.fit,
        alignment: Alignment.topCenter,
        cacheWidth: widget.cacheWidth,
        errorBuilder: errorBuilder,
      );
    }
    if (File(p).isAbsolute) {
      return Image.file(
        File(p),
        fit: widget.fit,
        alignment: Alignment.topCenter,
        cacheWidth: widget.cacheWidth,
        errorBuilder: errorBuilder,
      );
    }
    final bool hasExt = p.endsWith('.jpg') || p.endsWith('.jpeg') || p.endsWith('.png') || p.endsWith('.webp');
    return Image.asset(
      'assets/heroes/${hasExt ? p : '$p.jpg'}',
      fit: widget.fit,
      alignment: Alignment.topCenter,
      cacheWidth: widget.cacheWidth,
      errorBuilder: errorBuilder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? custom = HeroPortrait.customPortraitOf(widget.hero) ??
        HeroCatalog.instance.byName(widget.hero)?.customPortrait;
    if (custom != null && custom.trim().isNotEmpty) {
      return _buildCustomPortrait(custom);
    }
    final id = HeroPortrait.assetIdOf(widget.hero);
    if (id == null) return _fallback();
    final portrait = Image.asset(
      'assets/heroes/$id.jpg',
      fit: widget.fit,
      alignment: Alignment.topCenter,
      cacheWidth: widget.cacheWidth,
      errorBuilder: (context, error, stack) => _fallback(),
    );
    if (!HeroVideoSupport.has(id)) return portrait;
    return GestureDetector(
      onTap: _play,
      onLongPress: _play,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(child: portrait),
          Positioned(
            right: 6,
            bottom: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xCC0C0905),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0x99D4AF37)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_arrow, size: 12, color: Color(0xFFFFD54F)),
                  SizedBox(width: 2),
                  Text('MP4',
                      style: TextStyle(
                          color: Color(0xFFFFD54F),
                          fontSize: 9,
                          fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 仅用于图片缺失时的配色推测
  static String _forceOf(String hero) {
    const shu = ['刘备', '关羽', '张飞', '赵云', '黄忠', '周处', '诸葛亮'];
    const wei = ['曹操', '张辽', '甄姬', '田豫', '夏侯', '郭嘉', '荀彧'];
    const wu = ['孙权', '大乔', '小乔', '周瑜', '陆逊', '黄盖'];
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
}
