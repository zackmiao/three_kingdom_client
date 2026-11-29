import 'package:flutter/material.dart';
import '../hero_plugin.dart';

/// 司马昭（自定义 5 血 · 魏/群双势力）
const HeroPlugin simaZhaoPlugin = HeroPlugin(
  name: '司马昭',
  skills: [
    '镇主',
    '昭然',
    '篡权',
    '挟征',
    '弑龙',
    '推弑',
    '筹伐',
    '成务',
    '朽政',
    '掌政',
    '谦吞',
    '怠攻',
    '昭心',
  ],
  note: '【镇主】【昭然】【篡权】由【挟征】或【篡权】授予后才会出现；'
      '武将牌上的扣置牌显示为「扣:N」金标。',
  marks: [
    HeroMarkSpec('社', '社', Color(0xFFC9A227)),
    HeroMarkSpec('弑', '弑', Color(0xFFD32F2F)),
    HeroMarkSpec('颂', '颂', Color(0xFF7E57C2)),
    HeroMarkSpec('挟征·一级', '挟征Ⅰ', Color(0xFF8D6E63)),
    HeroMarkSpec('挟征·二级', '挟征Ⅱ', Color(0xFF6D4C41)),
    HeroMarkSpec('专政光环', '专政', Color(0xFFFFB300)),
    HeroMarkSpec('群起光环', '群起', Color(0xFFAB47BC)),
  ],
  buttons: [
    HeroButtonSpec(
      id: 'xiuzheng',
      label: '朽政',
      protocol: 'XIUTHREE',
      tip: '四选一：从武将牌堆里挑一张转化打出',
    ),
    HeroButtonSpec(
      id: 'cuanquan',
      label: '篡权',
      protocol: 'CUANQUAN',
      tip: '光环二选一：专政 / 群起',
    ),
  ],
);
