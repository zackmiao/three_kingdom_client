import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 牌面素材「能否被 Flutter 解码」的自检。
///
/// 之前 `equip_card_art_test.dart` 只断言了 `AssetImage.assetName` 与字节数，
/// 并不能证明这张 PNG 真的能被解码器渲染 —— 如果解码失败，`CardFace` 会落到
/// `errorBuilder` 的「画出来的兜底卡面」，看起来就是「这张牌没有牌面」。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const keys = <String>[
    'SHA', 'FIRE_SHA', 'THUNDER_SHA', 'SHAN', 'TAO', 'JIU',
    'GUO_HE_CHAI_QIAO', 'SHUN_SHOU_QIAN_YANG', 'WU_ZHONG_SHENG_YOU', 'DUEL',
    'WU_XIE_KE_JI', 'NAN_MAN_RU_QIN', 'WAN_JIAN_QI_FA', 'TAO_YUAN_JIE_YI',
    'WU_GU_FENG_DENG', 'HUO_GONG', 'TIE_SUO_LIAN_HUAN',
    'LE_BU_SI_SHU', 'BING_LIANG_CUN_DUAN', 'SHAN_DIAN',
    'ZHU_GE_LIAN_NU', 'ZHANG_BA_SHE_MAO', 'QING_GANG_JIAN', 'GUAN_SHI_FU',
    'BA_GUA_ZHEN', 'REN_WANG_DUN', 'BAI_YIN_SHI_ZI', 'TENG_JIA',
    'DEFENSIVE_HORSE', 'OFFENSIVE_HORSE',
    'HORSE_CHITU', 'HORSE_DILU', 'HORSE_JUYING', 'HORSE_ZHUAHUANG',
    'HORSE_ZIXING', 'HORSE_DAYUAN',
  ];

  for (final key in keys) {
    test('牌面可以解码：$key', () async {
      final data = await rootBundle.load('assets/cards/$key.png');
      expect(data.lengthInBytes, greaterThan(20000),
          reason: '$key 素材过小，可能不是完整牌面');

      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      // 素材来源已换成 QSanguosha 官方原画（200×290），旧的本地重绘是 200×281；
      // 这里只锁定「同一张卡面的比例」与「不小于 200 宽」，不锁死像素高度。
      expect(frame.image.width, 200, reason: '$key 宽度异常');
      expect(frame.image.height, inInclusiveRange(275, 300),
          reason: '$key 高度异常');
      expect(frame.image.width / frame.image.height, closeTo(200 / 290, 0.035),
          reason: '$key 卡面比例异常（应为 200:290 竖版）');
      frame.image.dispose();
      codec.dispose();
    });
  }
}
