// 提示文案清洗 + 牌面文字标签解析（【讨灭】底部提示去协议串、【景略】选牌牌面渲染）。
import 'package:flutter_test/flutter_test.dart';
import 'package:three_kingdom_client/models/card_label.dart';
import 'package:three_kingdom_client/models/prompt_text.dart';

void main() {
  group('cleanAskPrompt', () {
    test('剥掉 [[COUNT:0-2]] 这类结构化标记', () {
      expect(cleanAskPrompt('请选择至多 2 张牌[[COUNT:0-2]]'), '请选择至多 2 张牌');
    });

    test('【讨灭】选项载荷不再堆进底部提示', () {
      const raw =
          '【讨灭】张三 拥有「讨灭」标记，请选择：|0~令此伤害 +1|1~获得其区域内一张牌，并可将此牌交给另一名角色|2~背水：同时执行 1 与 2（移去其「讨灭」标记，且本次伤害不再令其获得标记）';
      expect(cleanAskPrompt(raw), '【讨灭】张三 拥有「讨灭」标记，请选择');
    });

    test('|CAND| / |TRICK| / |LIMIT: / |ORDER: 整段隐去', () {
      expect(
        cleanAskPrompt('【景略】请选择要标记为「死士」的牌|CAND|12~仁王盾【草花K】,13~杀【黑桃7】'),
        '【景略】请选择要标记为「死士」的牌',
      );
      expect(
        cleanAskPrompt('【佐幸】选择一张锦囊|TRICK|NAN_MAN_RU_QIN~南蛮入侵'),
        '【佐幸】选择一张锦囊',
      );
      expect(cleanAskPrompt('【看破】选择牌名|LIMIT:2'), '【看破】选择牌名');
      expect(cleanAskPrompt('【观星】排列星牌|ORDER:1,2,3'), '【观星】排列星牌');
    });

    test('保留人类可读的确认句（0 = 放弃，1 = 确认）', () {
      expect(
        cleanAskPrompt('【讨灭】是否转移伤害？0 = 放弃，1 = 转移'),
        '【讨灭】是否转移伤害？0 = 放弃，1 = 转移',
      );
    });

    test('空 / null → 空串', () {
      expect(cleanAskPrompt(null), '');
      expect(cleanAskPrompt(''), '');
    });
  });

  group('parsePromptOptions / isCardPickPromptData', () {
    test('让节「选择要获得的牌类型」三个枚举选项全部解析', () {
      const raw = '【让节】请选择要获得的牌类型：0 = 基本牌，1 = 锦囊牌，2 = 装备牌';
      final opts = parsePromptOptions(raw);
      expect(opts.map((o) => o.key).toList(), <String>['0', '1', '2']);
      expect(opts.map((o) => o.label).toList(), <String>['基本牌', '锦囊牌', '装备牌']);
      // 「装备牌」是牌类型枚举，不是具体牌 → 必须走可点击的文字选项条
      expect(isCardPickPromptData(raw), isFalse);
    });

    test('|0~…|1~… 选项尾串同样可解析且不与 = 格式重复', () {
      const raw =
          '【讨灭】请选择：0 = 伤害 +1，1 = 夺牌，2 = 背水|0~伤害 +1|1~夺牌|2~背水';
      final opts = parsePromptOptions(raw);
      expect(opts.map((o) => o.key).toList(), <String>['0', '1', '2']);
      expect(opts.map((o) => o.label).toList(), <String>['伤害 +1', '夺牌', '背水']);
    });

    test('具体选牌询问才判为 card pick', () {
      expect(
        isCardPickPromptData('【破降】请选择：0 = 手牌 · ♠5 杀，1 = 手牌 · ♥K 闪'),
        isTrue,
      );
      expect(isCardPickPromptData('【某】请选择：0 = 装备 · 青釭剑，1 = 手牌 · 桃'), isTrue);
      // 普通文字分支（含「手牌」字样但不是实体牌选项）不算
      expect(isCardPickPromptData('【雌雄双股剑】是否发动：0 = 弃置一张手牌，1 = 让他摸一张牌'), isFalse);
      expect(isCardPickPromptData('【宵赂】请选择：0 = 弃置 2 张手牌，1 = 将 2 张手牌交给一名其他角色'), isFalse);
    });

    test('askChoice 的文字选项里即使带【牌名】或花色符号也不能判成选牌', () {
      // 谋张辽·登锋：|0~…|1~你从牌堆中获得一张【杀】|2~背水：失去1点体力
      const denfeng =
          '【登锋】请选择一项：|0~选择其装备区里至多两张牌，令其获得之|1~你从牌堆中获得一张【杀】|2~背水：失去1点体力';
      expect(parsePromptOptions(denfeng).length, 3);
      expect(isCardPickPromptData(denfeng), isFalse);

      // 谋周瑜·反间：四个花色 —— 必须渲染成四枚可点选项（卡牌）
      const fanjian = '【反间】请声明一种花色：|0~♠ 黑桃|1~♥ 红桃|2~♣ 草花|3~♦ 方片';
      expect(parsePromptOptions(fanjian).map((o) => o.label).toList(),
          <String>['♠ 黑桃', '♥ 红桃', '♣ 草花', '♦ 方片']);
      expect(isCardPickPromptData(fanjian), isFalse);

      // 谋贾诩·乱武 升级选项
      const luanwu = '【乱武】鸦裔选择升级一项技能：|0~升级【帷幕】|1~升级【完杀】';
      expect(isCardPickPromptData(luanwu), isFalse);
    });
  });

  group('parseCardLabel', () {
    test('解析装备与基本牌标签', () {
      expect(parseCardLabel('仁王盾【草花K】'), ('仁王盾', '♣', 'K', false));
      expect(parseCardLabel('杀【黑桃7】'), ('杀', '♠', '7', false));
      expect(parseCardLabel('闪【红桃J】'), ('闪', '♥', 'J', true));
      expect(parseCardLabel('桃【方片10】'), ('桃', '♦', '10', true));
      expect(parseCardLabel('桃【方片A】'), ('桃', '♦', 'A', true));
    });

    test('无法解析返回 null', () {
      expect(parseCardLabel('杀'), isNull);
      expect(parseCardLabel('杀【红桃1】'), isNull);
    });
  });
}
