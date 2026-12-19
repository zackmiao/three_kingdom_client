// 牌面资源完整性守卫：
//   1) assets/cards 下每张 PNG 都能被真实解码（不是 0 字节 / 不是坏图）；
//   2) 每张图都有足够体积（> 20KB），避免「占位符 / 纯色块」混进发布包；
//   3) 战功册里点名缺失的 6 张武器牌（寒冰剑 / 雌雄双股剑 / 方天画戟 /
//      麒麟弓 / 古锭刀 / 朱雀羽扇）一个都不能少。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

const List<String> kWeaponKeys = [
  'HAN_BING_JIAN',
  'CI_XIONG_SHUANG_GU_JIAN',
  'FANG_TIAN_HUA_JI',
  'QI_LIN_GONG',
  'GU_DING_DAO',
  'ZHU_QUE_YU_SHAN',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final dir = Directory('assets/cards');
  final pngs = dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.toLowerCase().endsWith('.png'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  test('assets/cards 目录存在且牌面数量充足', () {
    expect(dir.existsSync(), isTrue);
    expect(pngs.length, greaterThanOrEqualTo(37));
  });

  test('每张牌面都有足够体积（非占位符）', () {
    for (final f in pngs) {
      final size = f.lengthSync();
      expect(size, greaterThan(20000),
          reason: '${f.path} 只有 $size 字节，疑似占位图');
    }
  });

  test('每张牌面都可以被真正解码成图片', () async {
    for (final f in pngs) {
      final bytes = f.readAsBytesSync();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, greaterThan(100), reason: f.path);
      expect(frame.image.height, greaterThan(100), reason: f.path);
      codec.dispose();
    }
  });

  test('六张武器牌牌面齐全', () {
    for (final key in kWeaponKeys) {
      final f = File('assets/cards/$key.png');
      expect(f.existsSync(), isTrue, reason: '缺少 $key 牌面');
    }
  });
}
