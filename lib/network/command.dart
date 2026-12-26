// 与服务端 com.threekingdom.network.protocol.Command 保持一致
// ignore_for_file: constant_identifier_names
enum Command {
    CONNECT_SUCCESS,
    DISCONNECT,
    BROADCAST_MSG,

    // 注册：data = `用户名|密码`，回复 ACCOUNT_RESULT
    REGISTER,
    // 登录：data = `用户名|密码`，回复 ACCOUNT_RESULT
    LOGIN,
    // 账号结果：`OK|用户名|头像base64` 或 `FAIL|原因`
    ACCOUNT_RESULT,
    // 上传头像：data = 图片 base64，回复 AVATAR_RESULT
    UPDATE_AVATAR,
    // 头像上传结果：`OK` 或 `FAIL|原因`
    AVATAR_RESULT,
    // 请求某人头像：data = 用户名，回复 AVATAR
    GET_AVATAR,
    // 某人头像：`用户名|base64`
    AVATAR,

    CREATE_ROOM,
    JOIN_ROOM,
    LEAVE_ROOM,
    ROOM_SYNC,
    HERO_LIST,
    SELECT_HERO,
    TOGGLE_READY,
    ADD_AI,
    REMOVE_AI,
    START_GAME,
  /// 测试模式：给自己发一张牌（data 为空则从牌堆摸一张）
  TEST_GRANT_CARD,
  /// 测试模式：附身到某个座位（data = 座位 id，空则回到自己）
  TEST_POSSESS,
    // 房间玩法模式：IDENTITY / TEAM_2V2 / LANDLORD
    SET_MODE,

    // 2v2 固定席位换位：请求移到空席位（`SWITCH_SEAT:<targetIndex>`）
    SWITCH_SEAT,
    // 2v2 换位：请求与某位玩家交换席位（`SWAP_REQUEST:<targetPlayerId>`）
    SWAP_REQUEST,
    // 2v2 换位：被请求方答复（`SWAP_REPLY:<requesterId>:1|0`）
    SWAP_REPLY,
    // 2v2 换位：服务端投递给被请求方的确认条（`请求者id|请求者名|我的座位|对方座位|秒数`）
    SWAP_ASK,
    // 2v2 换位：结果广播（`1|说明` 成功 / `0|说明` 失败）
    SWAP_RESULT,

  /// 房间设置：房主自定义出牌/响应思考时间（秒）
  SET_ROOM_SETTING,
    /// 房间配置：房主配置将池档位与牌堆（`tiers=...|deck=...|packs=...`）
    SET_ROOM_CONFIG,
    // 抽将候选：`;` 分隔的武将序列化串（最多 3 名）
    HERO_CANDIDATES,
    // 重新抽取候选武将
    REROLL_HERO,
    // 大厅房间列表：`房间号|房间名|人数|上限|模式key|状态`，`;` 分隔
    ROOM_LIST,
    // 选将/抢地主阶段：`阶段key|说明|时限秒`（MAIN_PICK / OTHERS_PICK / ALL_PICK / BID）
    DRAFT_PHASE,
    // 选将亮将/预选：`玩家id|玩家名|武将名|阵营key`
    DRAFT_PICK,
    // 斗地主叫分询问（发给当前叫分者）
    LANDLORD_BID,
    // 叫分进度：`座位号|玩家id|玩家名|叫分|当前最高叫分|最高叫分者名`
    BID_STATE,
    // 地主确定：`玩家id|玩家名|叫分`
    LANDLORD_CHOSEN,
  DRAFT_DONE,
  DRAFT_READY,

    // 终局结算
    GAME_OVER,

    SYNC_STATE,
    // 结构化出牌广播：sourceId|sourceName|typeKey|suitKey|point|cardName|targetId:targetName,...
    CARD_PLAYED,
    // 手牌数量变化（别人摸牌/失去牌）：playerId|playerName|delta
    CARD_FLOW,
    // 明牌事件（过河拆桥/顺手牵羊/火攻）：ownerId|ownerName|typeKey|suitKey|point|cardName|action
    CARD_REVEALED,
  CARD_TRANSFER,

  /// 服务端等待某玩家响应（出闪/杀/无懈）：data = 玩家ID，空串表示清空。
  WAITING_RESPONSE,

  /// 【无懈可击】链式询问的生效状态角标：`targetId|targetName|trickName|ACTIVE|NEGATED|DONE`
  WUXIE_STATUS,

  /// 【无懈可击】独立抢答询问（不占用主询问栏）：`askId|秒数|已抵消标记|锦囊名|目标名|提示`
  WUXIE_ASK,

  /// 关闭某次无懈抢答（有人抢答成功 / 全员放弃 / 超时）：data = askId
  WUXIE_ASK_CLOSE,

  /// 客户端回传无懈抢答：`askId:cardUid`（cardUid 为手牌实例 ID，PASS = 放弃）
  RESPOND_WUXIE,
    ASK_ACTION,
    ASK_RESPONSE,
    /// 选将 / 选副将询问（【十常侍·结党】等双将技能）：
    /// data 与 `[[HEROPICK:...]]` 同构（`MODE|标题|提示|key~武将~副标题~技能1,技能2;...`），
    /// 也接受自由文本 `主将：张让（滔乱）|候选：赵忠,毕岚,段珪,郭胜`；
    /// 玩家点【确定】后回 RESPOND_CARD：HERO 模式回候选 key（缺省即武将名）。
    ASK_PICK_HERO,
    RESPOND_CARD,
  /// 技能转化出牌：`技能key|源手牌UID|目标牌名key|目标角色ID`（如 `WUSHENG|57|SHA|P_2`）
  USE_SKILL_CONVERT,
  // 通用技能特效：`类型|目标玩家ID|技能名`（如 `IMMUNE|P_2|义绝`）
  SHOW_EFFECT,
  SHOW_HAND,
  XINGSHANG_POOL,
    SHOW_JUDGE_RESULT,
    ASK_TARGET_ZONE,
    ASK_WU_GU,
    // 五谷丰登共享选牌台：pickerId#pickerName#ASK|PICK|SKIP|END#items
    WU_GU_POOL,
    // 手气卡：`剩余次数|idx#typeKey#suitKey#point#id#name#NONE;...`，回 RESPOND_CARD "1"/"0"
    ASK_LUCKY,

  /// 技能指定目标的光效线：`技能名|来源ID|来源名|目标ID|目标名`
  /// （【武圣】【协力】等不经过实体牌的技能，复用【杀】的贝塞尔光效）
  SKILL_TARGET_LINE,

  // ===== 管理员系统与强化测试模式（与 com.threekingdom.network.protocol.Command 同名同序）=====
  /// 管理员口令认证：data = 口令；回 `ADMIN_LOGIN_RESULT`
  ADMIN_LOGIN,
  /// 管理员认证结果：`OK|说明` 或 `FAIL|原因`
  ADMIN_LOGIN_RESULT,
  /// 管理员保存配置覆盖：data = `{testModeEnabled, heroTiers, skillRarities}` JSON
  ADMIN_UPDATE_CONFIG,
  /// 服务端下发的动态配置覆盖（新连接握手 / 登录 / 保存后广播）：data = 同上 JSON
  ADMIN_CONFIG_SYNC,
  /// 管理员操作回执：`OK|说明` 或 `FAIL|原因`
  ADMIN_RESULT,
  /// 强化测试指令（仅管理员 + testModeEnabled 放行），以下 data 均以 `playerId:` 开头
  DEBUG_GIVE_CARD,
  DEBUG_DAMAGE,
  DEBUG_LOSE_HP,
  DEBUG_RECOVER_HP,
  DEBUG_SET_HP,
  DEBUG_ADD_ARMOR,
  DEBUG_DRAW,
  DEBUG_TURN_OVER,
  DEBUG_ADD_MARK,
  DEBUG_SKIP_PHASE,
  DEBUG_SET_HERO,

  /// 握手协议版本不一致：服务端下发提示文本（请更新到最新版本），随后断开连接
  PROTOCOL_MISMATCH
}

extension CommandExtension on Command {
  String toCommandString() {
    return name;
  }

  static Command fromString(String str) {
    return Command.values.firstWhere(
      (e) => e.name == str,
      orElse: () => Command.BROADCAST_MSG,
    );
  }
}
