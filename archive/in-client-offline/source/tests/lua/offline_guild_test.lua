local root = arg[1]
package.path = root .. "/patches/lua/?.lua;" .. package.path

local files = {}
local directories = {}
local function clone(value, seen)
  if type(value) ~= "table" then return value end
  seen = seen or {}
  if seen[value] then return seen[value] end
  local result = {}
  seen[value] = result
  for key, item in pairs(value) do result[clone(key, seen)] = clone(item, seen) end
  return result
end

Json = dofile(root .. "/outputs/game-source-134405/Json.lua")

CS = {
  System = {
    IO = {
      Directory = {
        CreateDirectory = function(path) directories[path] = true end,
        Exists = function(path) return directories[path] == true end,
      },
      File = {
        Exists = function(path) return files[path] ~= nil end,
        ReadAllText = function(path)
          if files[path] == nil then error("missing file") end
          return files[path]
        end,
        WriteAllText = function(path, text) files[path] = text end,
        Copy = function(source, target, overwrite)
          if files[target] ~= nil and not overwrite then error("target exists") end
          files[target] = files[source]
        end,
        Delete = function(path) files[path] = nil end,
      },
    },
  },
}
Application = {persistentDataPath = "/mem"}

local profileModule = require("OfflineProfile")
local guildModule = require("OfflineGuild")

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error((message or "assertion failed") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
  end
end

local function assertTrue(value, message)
  if not value then
    error(message or "assertion failed")
  end
end

local function serialize(value)
  if type(value) ~= "table" then
    return tostring(value)
  end
  local keys = {}
  for key in pairs(value) do table.insert(keys, key) end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for _, key in ipairs(keys) do
    table.insert(parts, tostring(key) .. "=" .. serialize(value[key]))
  end
  return "{" .. table.concat(parts, ",") .. "}"
end

-- 真实 Proto.lua（game-source-134405）字段集合：
-- GuildInfo / GuildMember / GetMyGuildInfoRsp / GetMyGuildSimpleInfoRsp / GetGuildMembersRsp
local GUILD_INFO_FIELDS = {
  guildUid = true, name = true, ownerUin = true, createStamp = true,
  level = true, exp = true, activePoint = true, activeLevel = true,
  iconId = true, levelLimit = true, memberCount = true, notice = true,
  resetStamp = true, dayAverActivePointSum = true, impeaching = true,
  impeachStamp = true, applying = true, applyTimeout = true,
  leaderName = true, dayExp = true, DayBeginLevel = true,
  unlockedHeadIds = true, lastGuildWarRank = true, lastGuildWarActCnt = true,
  policy = true,
}
local GUILD_MEMBER_FIELDS = {
  uin = true, guildUid = true, joinStamp = true, roleType = true,
  activePoint = true, resetStamp = true, activeStamp = true, name = true,
  level = true, faceId = true, isOnline = true, autoJoin = true,
}
local MY_GUILD_INFO_RSP_FIELDS = {
  info = true, serviceId = true, members = true, impeachInfo = true,
  applicants = true, joinCdStamp = true, extData = true, roleType = true,
  createdGuild = true, appliedGuild = true,
}
local SIMPLE_INFO_RSP_FIELDS = {guildUid = true, guildName = true, roleType = true, notice = true}
local MEMBERS_RSP_FIELDS = {guildUid = true, memberUinLst = true, members = true, applicants = true}

local GRT_LEADER = 1
local GRT_NONE = 0
local TWO_53 = 9007199254740992
local LOCAL_NOTICE = "离线本地公会，无真人成员"

-- 与 build/device-offline-seed-extended 真实归档解码一致：
-- EnterGameRsp.actor：uin=54321001 name=南波图 level=21 faceId=12001181 exp=50 createStamp=1772361222
-- GetSelfDetailInfoRsp：inGuild=true guildName="BOT专用"（真实在公会账号）
local REAL_ACTOR = {
  uin = 54321001, name = "南波图", level = 21, exp = 50,
  faceId = 12001181, createStamp = 1772361222,
}
local REAL_SELF_DETAIL = {
  currentStage = 50110306, winCount = 50, killMobCount = 201,
  hideResource = true, totalCardCount = 41, displayCards = {},
  inGuild = true, guildName = "BOT专用", city = "",
}

local function newHarness(slot, options)
  options = options or {}
  local store = profileModule.new_store(slot)
  local profile = {
    actor = clone(options.actor or REAL_ACTOR),
    items = {},
    cardList = {},
    badges = {},
    teams = {},
    sceneInfos = {},
  }
  if options.selfDetail ~= false then
    profile.selfDetail = clone(options.selfDetail or REAL_SELF_DETAIL)
  end
  if options.guildLocal ~= nil then
    profile.guildLocal = clone(options.guildLocal)
  end
  store.save(profile)
  return store, guildModule.new(store)
end

local function expectRejected(store, fn, message)
  local revisionBefore = store.revision()
  local snapshotBefore = serialize(store.load())
  local ok, err = pcall(fn)
  assertEqual(ok, false, message .. "（应被拒绝）")
  assertEqual(type(err), "string", message .. "（应返回错误文本）")
  assertEqual(store.revision(), revisionBefore, message .. "（存档版本不得变化）")
  assertEqual(serialize(store.load()), snapshotBefore, message .. "（存档内容不得变化）")
  return err
end

local function assertOnlyFields(tbl, allowed, label)
  for key in pairs(tbl) do
    assertTrue(allowed[key], label .. "出现协议外字段：" .. tostring(key))
  end
end

-- ============ 模块形状 ============
assertEqual(type(guildModule.new), "function", "OfflineGuild.new 存在")
do
  local _, probe = newHarness("guild-probe")
  local names = {}
  for name in pairs(probe.handlers) do table.insert(names, name) end
  table.sort(names)
  assertEqual(serialize(names),
    serialize({"GetGuildMembersReq", "GetGuildWarScheduleReq", "GetMyGuildInfoReq", "GetMyGuildSimpleInfoReq"}),
    "handlers 恰好四个公会查询请求")
  for _, name in ipairs(names) do
    assertEqual(type(probe.handlers[name]), "function", name .. " 是函数")
  end
end
do
  local ok = pcall(function() return guildModule.new(nil) end)
  assertEqual(ok, false, "缺 store 拒绝")
  local ok2 = pcall(function() return guildModule.new({}) end)
  assertEqual(ok2, false, "无 load/save 的 store 拒绝")
end

-- ============ 场景 1：在公会账号——GetMyGuildInfoRsp 完整协议字段与真实数据 ============
do
  local storeA, guildA = newHarness("guild-info")
  local revision0 = storeA.revision()
  local rsp = guildA.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  assertEqual(storeA.revision(), revision0 + 1, "首次查询初始化本地公会状态落盘一次")
  assertOnlyFields(rsp, MY_GUILD_INFO_RSP_FIELDS, "GetMyGuildInfoRsp")
  assertEqual(rsp.info ~= nil, true, "在公会账号 info 非空（否则进不了 GuildWindow）")
  assertOnlyFields(rsp.info, GUILD_INFO_FIELDS, "GuildInfo")
  for field in pairs(GUILD_INFO_FIELDS) do
    assertTrue(rsp.info[field] ~= nil, "GuildInfo 缺协议字段（原窗口需要）：" .. field)
  end
  -- 真实数据保留
  assertEqual(rsp.info.name, "BOT专用", "真实 guildName 保留")
  assertEqual(rsp.info.ownerUin, 54321001, "ownerUin 为真实账号 uin")
  assertEqual(rsp.info.leaderName, "南波图", "leaderName 为真实角色名")
  -- 本地模拟字段可溯源到 guildLocal
  local persisted = storeA.load().guildLocal
  assertEqual(persisted.localSimulation, true, "guildLocal 显式标注 localSimulation")
  assertEqual(rsp.info.guildUid, persisted.guildUid, "guildUid 来自本地模拟状态")
  assertEqual(math.type(rsp.info.guildUid), "integer", "guildUid 为整数")
  assertTrue(rsp.info.guildUid > TWO_53, "本地 guildUid 使用 64 位区间（>2^53）")
  assertEqual(rsp.info.createStamp, persisted.createStamp, "createStamp 来自本地模拟状态")
  assertTrue(rsp.info.createStamp > 0, "createStamp 为正")
  assertEqual(rsp.info.level, 1, "本地初始公会等级 1")
  assertEqual(rsp.info.exp, 0, "本地初始公会经验 0")
  assertEqual(rsp.info.iconId, 70070201, "本地图标取真实 BaseGuildHeadIcon 首行")
  assertEqual(rsp.info.notice, LOCAL_NOTICE, "公告明确标注离线本地公会")
  assertEqual(rsp.info.policy, 0, "活动方针未设置（不编造）")
  assertEqual(rsp.info.memberCount, 1, "成员数=1（仅真实账号自己）")
  assertEqual(rsp.info.levelLimit, -2, "加入限制=拒绝申请（不接受真人申请）")
  assertEqual(rsp.info.impeaching, false, "不在弹劾中")
  assertEqual(rsp.info.applying, false, "不在申请中")
  assertEqual(rsp.info.activePoint, 0, "活跃值本地初始 0")
  assertEqual(rsp.info.activeLevel, 0, "活跃等级本地初始 0")
  assertEqual(rsp.info.dayExp, 0, "当日经验本地初始 0")
  assertEqual(rsp.info.DayBeginLevel, 1, "当日开始等级=本地初始等级")
  assertEqual(serialize(rsp.info.unlockedHeadIds), serialize({}), "解锁头像为空（未知不编造）")
  assertEqual(rsp.info.lastGuildWarRank, 0, "无上期公会战排名（不编造）")
  assertEqual(rsp.info.lastGuildWarActCnt, 0, "无上期公会战参与数（不编造）")
  assertEqual(rsp.info.resetStamp, 0, "重置时间本地初始 0")
  assertEqual(rsp.info.dayAverActivePointSum, 0, "日人均活跃本地初始 0")
  assertEqual(rsp.info.impeachStamp, 0, "弹劾时间 0")
  assertEqual(rsp.info.applyTimeout, 0, "申请过期 0")
  -- 回包顶层字段
  assertEqual(rsp.roleType, GRT_LEADER, "roleType=队长（本地公会唯一真实成员）")
  assertEqual(rsp.serviceId, "", "serviceId 为空（离线无公会服务节点，不编造）")
  assertEqual(rsp.joinCdStamp, 0, "无退出重进 CD")
  assertEqual(rsp.createdGuild, false, "createdGuild 无法从真实回包得知，本地默认 false")
  assertEqual(rsp.appliedGuild, false, "appliedGuild 无法从真实回包得知，本地默认 false")
  assertEqual(rsp.impeachInfo, nil, "未弹劾不带弹劾信息")
  assertEqual(rsp.extData, nil, "未请求不带 extData")
  assertEqual(#rsp.applicants, 0, "无申请者（不虚构真人申请）")
  -- 成员：仅真实账号自己，无虚构真人
  assertEqual(#rsp.members, 1, "成员列表仅 1 条")
  local member = rsp.members[1]
  assertOnlyFields(member, GUILD_MEMBER_FIELDS, "GuildMember")
  for field in pairs(GUILD_MEMBER_FIELDS) do
    assertTrue(member[field] ~= nil, "GuildMember 缺协议字段：" .. field)
  end
  assertEqual(member.uin, 54321001, "成员是真实账号自己")
  assertEqual(member.guildUid, rsp.info.guildUid, "成员 guildUid 一致")
  assertEqual(member.name, "南波图", "成员名为真实角色名")
  assertEqual(member.level, 21, "成员等级为真实等级")
  assertEqual(member.faceId, 12001181, "成员头像为真实 faceId")
  assertEqual(member.roleType, GRT_LEADER, "成员角色=队长")
  assertEqual(member.isOnline, false, "不伪造在线登录状态")
  assertEqual(member.autoJoin, false, "非自动加入")
  assertEqual(member.activePoint, 0, "成员活跃值本地初始 0")
  assertEqual(member.joinStamp, persisted.createStamp, "joinStamp 来自本地模拟状态")
  assertEqual(member.activeStamp, persisted.createStamp, "activeStamp 来自本地模拟状态")
  assertEqual(member.resetStamp, 0, "成员重置时间 0")
  -- 幂等：再次查询不重复落盘，回包稳定
  local revisionAfter = storeA.revision()
  local rsp2 = guildA.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 2})
  assertEqual(storeA.revision(), revisionAfter, "重复查询不再写存档")
  assertEqual(serialize(rsp2), serialize(rsp), "重复查询回包一致（模拟字段不随响应漂移）")
end

-- ============ 场景 2：withMember=false 与 extData 透传 ============
do
  local storeB, guildB = newHarness("guild-extdata")
  local rsp = guildB.handlers.GetMyGuildInfoReq({withMember = false, extData = "ActorInfoWindow"}, {sequence = 1})
  assertEqual(rsp.extData, "ActorInfoWindow", "extData 按协议透传（ActorInfoWindow 刷新依赖）")
  assertEqual(type(rsp.members), "table", "withMember=false 仍带 members 表（防 GuildData 迭代 nil）")
  assertEqual(#rsp.members, 1, "withMember=false 成员仍仅真实账号")
  local rsp2 = guildB.handlers.GetMyGuildInfoReq({withMember = true, extData = ""}, {sequence = 2})
  assertEqual(rsp2.extData, "", "空 extData 原样透传")
  local rsp3 = guildB.handlers.GetMyGuildInfoReq(nil, {sequence = 3})
  assertEqual(rsp3.info ~= nil, true, "空消息按默认查询处理")
end

-- ============ 场景 3：GetMyGuildSimpleInfoRsp——真实公会名与本地公告 ============
do
  local storeC, guildC = newHarness("guild-simple")
  local infoRsp = guildC.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  local rsp = guildC.handlers.GetMyGuildSimpleInfoReq({}, {sequence = 2})
  assertOnlyFields(rsp, SIMPLE_INFO_RSP_FIELDS, "GetMyGuildSimpleInfoRsp")
  assertEqual(serialize({guildUid = rsp.guildUid, guildName = rsp.guildName,
    roleType = rsp.roleType, notice = rsp.notice}),
    serialize(rsp), "简要信息恰好四个协议字段")
  assertEqual(rsp.guildUid, infoRsp.info.guildUid, "简要 guildUid 与公会信息一致")
  assertEqual(rsp.guildName, "BOT专用", "简要信息保留真实公会名")
  assertEqual(rsp.roleType, GRT_LEADER, "简要 roleType=队长")
  assertEqual(rsp.notice, LOCAL_NOTICE, "简要公告标注离线本地公会")
end

-- ============ 场景 4：GetGuildMembersRsp——无虚构真人成员 ============
do
  local storeD, guildD = newHarness("guild-members")
  local infoRsp = guildD.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  local rsp = guildD.handlers.GetGuildMembersReq({}, {sequence = 2})
  assertOnlyFields(rsp, MEMBERS_RSP_FIELDS, "GetGuildMembersRsp")
  assertEqual(serialize({guildUid = rsp.guildUid, memberUinLst = rsp.memberUinLst,
    members = rsp.members, applicants = rsp.applicants}),
    serialize(rsp), "成员回包恰好四个协议字段")
  assertEqual(rsp.guildUid, infoRsp.info.guildUid, "成员回包 guildUid 一致")
  assertEqual(serialize(rsp.memberUinLst), serialize({54321001}), "uin 列表仅真实账号")
  assertEqual(#rsp.members, 1, "成员仅真实账号自己")
  assertEqual(rsp.members[1].uin, 54321001, "成员 uin 真实")
  assertEqual(rsp.members[1].isOnline, false, "不伪造成员在线状态")
  assertEqual(#rsp.applicants, 0, "无虚构申请者")
  local rsp2 = guildD.handlers.GetGuildMembersReq({simplify = true}, {sequence = 3})
  assertEqual(serialize(rsp2), serialize(rsp), "simplify 请求同样返回完整真实成员")
end

-- ============ 场景 5：无公会账号——info=nil 走公会列表，不虚构已加入 ============
do
  local noGuildDetail = {
    currentStage = 50110102, winCount = 3, killMobCount = 10,
    hideResource = false, totalCardCount = 5, displayCards = {},
    inGuild = false, guildName = "", city = "",
  }
  local storeE, guildE = newHarness("guild-none", {selfDetail = noGuildDetail})
  local revision0 = storeE.revision()
  local rsp = guildE.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  assertEqual(rsp.info, nil, "无公会 info=nil（EnterGuild 进 GuildListWindow）")
  assertOnlyFields(rsp, MY_GUILD_INFO_RSP_FIELDS, "无公会 GetMyGuildInfoRsp")
  assertEqual(rsp.roleType, GRT_NONE, "无公会 roleType=0")
  assertEqual(rsp.joinCdStamp, 0, "无公会 joinCdStamp=0")
  assertEqual(rsp.createdGuild, false, "无公会 createdGuild=false")
  assertEqual(rsp.appliedGuild, false, "无公会 appliedGuild=false")
  assertEqual(#rsp.members, 0, "无公会成员为空")
  assertEqual(#rsp.applicants, 0, "无公会申请者空")
  assertEqual(storeE.revision(), revision0, "无公会查询不写存档")
  assertEqual(storeE.load().guildLocal, nil, "无公会不虚构本地公会状态")

  local simple = guildE.handlers.GetMyGuildSimpleInfoReq({}, {sequence = 2})
  assertOnlyFields(simple, SIMPLE_INFO_RSP_FIELDS, "无公会简要回包")
  assertEqual(simple.guildUid, 0, "无公会 guildUid=0（ChatMgr 依赖 0 判定）")
  assertEqual(simple.guildName, "", "无公会 guildName 空")
  assertEqual(simple.roleType, GRT_NONE, "无公会 roleType=0")
  assertEqual(simple.notice, "", "无公会公告空")

  local members = guildE.handlers.GetGuildMembersReq({}, {sequence = 3})
  assertOnlyFields(members, MEMBERS_RSP_FIELDS, "无公会成员回包")
  assertEqual(members.guildUid, 0, "无公会成员回包 guildUid=0")
  assertEqual(#members.memberUinLst, 0, "无公会 uin 列表空")
  assertEqual(#members.members, 0, "无公会成员空（ChatData 迭代安全）")
  assertEqual(#members.applicants, 0, "无公会申请者空")

  -- 完全没有 selfDetail 的存档：同样按无公会处理，不猜
  local storeE2, guildE2 = newHarness("guild-nodetail", {selfDetail = false})
  local rsp2 = guildE2.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  assertEqual(rsp2.info, nil, "无 selfDetail 按无公会处理（不猜测已加入）")
  assertEqual(storeE2.load().guildLocal, nil, "无 selfDetail 不虚构本地公会状态")
end

-- ============ 场景 6：真实数据校验——inGuild 与 guildName 不一致明确拒绝 ============
do
  local storeF, guildF = newHarness("guild-noname", {
    selfDetail = {inGuild = true, guildName = ""},
  })
  local err = expectRejected(storeF, function()
    guildF.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  end, "inGuild=true 但 guildName 为空拒绝")
  assertTrue(err:find("guildName") ~= nil or err:find("存档") ~= nil,
    "错误需指明真实公会名缺失：" .. err)
  assertEqual(storeF.load().guildLocal, nil, "拒绝后不写本地公会状态")

  local storeF2, guildF2 = newHarness("guild-badname", {
    selfDetail = {inGuild = true, guildName = 123},
  })
  expectRejected(storeF2, function()
    guildF2.handlers.GetMyGuildSimpleInfoReq({}, {sequence = 1})
  end, "guildName 非字符串拒绝而不是编造")

  local storeF3, guildF3 = newHarness("guild-baduin", {
    actor = {uin = "not-a-number", name = "南波图", level = 21, faceId = 12001181},
  })
  local err3 = expectRejected(storeF3, function()
    guildF3.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  end, "actor.uin 非数字拒绝（公会 uin 必须为数字）")
  assertTrue(err3:find("uin") ~= nil, "错误需指明 uin：" .. err3)
end

-- ============ 场景 7：64 位 UID——超 2^53 不截断 ============
do
  local storeG, guildG = newHarness("guild-biguid")
  local rsp = guildG.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  assertTrue(rsp.info.guildUid > TWO_53, "默认本地 guildUid 落在 64 位区间")
  assertEqual(math.type(rsp.info.guildUid), "integer", "默认 guildUid 为整数")
  local reloaded = storeG.load().guildLocal.guildUid
  assertEqual(reloaded, rsp.info.guildUid, "64 位 guildUid 落盘往返不截断")

  -- 注入既有本地模拟状态：2^53+1 原样透传
  local injected = {
    localSimulation = true,
    guildUid = TWO_53 + 1,
    level = 3, exp = 120, activePoint = 40, activeLevel = 2,
    iconId = 70070203, createStamp = 1760000000,
    notice = "离线本地公会，无真人成员",
  }
  local storeG2, guildG2 = newHarness("guild-injected", {guildLocal = injected})
  local revision0 = storeG2.revision()
  local rsp2 = guildG2.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  assertEqual(storeG2.revision(), revision0, "已有本地状态不再初始化")
  assertEqual(rsp2.info.guildUid, TWO_53 + 1, "既有 64 位 guildUid 不截断")
  assertEqual(math.type(rsp2.info.guildUid), "integer", "既有 guildUid 保持整数")
  assertEqual(rsp2.info.level, 3, "既有本地等级保留")
  assertEqual(rsp2.info.exp, 120, "既有本地经验保留")
  assertEqual(rsp2.info.activePoint, 40, "既有本地活跃值保留")
  assertEqual(rsp2.info.activeLevel, 2, "既有本地活跃等级保留")
  assertEqual(rsp2.info.iconId, 70070203, "既有本地图标保留")
  assertEqual(rsp2.info.createStamp, 1760000000, "既有本地创建时间保留")
  assertEqual(rsp2.info.DayBeginLevel, 3, "当日开始等级跟随既有本地等级")
  local simple2 = guildG2.handlers.GetMyGuildSimpleInfoReq({}, {sequence = 2})
  assertEqual(simple2.guildUid, TWO_53 + 1, "简要回包 64 位 guildUid 不截断")
  local members2 = guildG2.handlers.GetGuildMembersReq({}, {sequence = 3})
  assertEqual(members2.guildUid, TWO_53 + 1, "成员回包 64 位 guildUid 不截断")
  assertEqual(members2.members[1].guildUid, TWO_53 + 1, "成员条目 64 位 guildUid 不截断")
end

-- ============ 场景 8：localSimulation 强制标注——来源不明状态拒绝冒充 ============
do
  local base = {
    guildUid = TWO_53 + 7, level = 1, exp = 0, activePoint = 0, activeLevel = 0,
    iconId = 70070201, createStamp = 1760000000, notice = "离线本地公会，无真人成员",
  }
  local noMark = clone(base)
  local storeH, guildH = newHarness("guild-nomark", {guildLocal = noMark})
  local err = expectRejected(storeH, function()
    guildH.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  end, "缺 localSimulation 标记拒绝（不冒充本地模拟）")
  assertTrue(err:find("localSimulation") ~= nil, "错误需指明 localSimulation：" .. err)

  local falseMark = clone(base)
  falseMark.localSimulation = false
  local storeH2, guildH2 = newHarness("guild-falsemark", {guildLocal = falseMark})
  expectRejected(storeH2, function()
    guildH2.handlers.GetMyGuildSimpleInfoReq({}, {sequence = 1})
  end, "localSimulation=false 拒绝")

  local badLevel = clone(base)
  badLevel.localSimulation = true
  badLevel.level = 0
  local storeH3, guildH3 = newHarness("guild-badlevel", {guildLocal = badLevel})
  expectRejected(storeH3, function()
    guildH3.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  end, "本地等级非法拒绝而不是猜")

  local badUid = clone(base)
  badUid.localSimulation = true
  badUid.guildUid = "x"
  local storeH4, guildH4 = newHarness("guild-baduid", {guildLocal = badUid})
  expectRejected(storeH4, function()
    guildH4.handlers.GetGuildMembersReq({}, {sequence = 1})
  end, "本地 guildUid 非法拒绝")

  local badNotice = clone(base)
  badNotice.localSimulation = true
  badNotice.notice = 5
  local storeH5, guildH5 = newHarness("guild-badnotice", {guildLocal = badNotice})
  expectRejected(storeH5, function()
    guildH5.handlers.GetMyGuildSimpleInfoReq({}, {sequence = 1})
  end, "本地公告非字符串拒绝")

  local badStamp = clone(base)
  badStamp.localSimulation = true
  badStamp.createStamp = -1
  local storeH6, guildH6 = newHarness("guild-badstamp", {guildLocal = badStamp})
  expectRejected(storeH6, function()
    guildH6.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  end, "本地创建时间非法拒绝")
end

-- ============ 场景 9：重启后 localSimulation 状态保留 ============
do
  local storeI, guildI = newHarness("guild-restart")
  local first = guildI.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  local revisionAfterInit = storeI.revision()
  local persisted = storeI.load().guildLocal
  assertEqual(persisted.localSimulation, true, "初始化后 localSimulation 落盘")

  -- 模拟重启：同一槽位新 store 实例 + 新模块实例
  local storeI2 = profileModule.new_store("guild-restart")
  local guildI2 = guildModule.new(storeI2)
  local replay = guildI2.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  assertEqual(storeI2.revision(), revisionAfterInit, "重启后不再重复初始化")
  assertEqual(serialize(replay), serialize(first), "重启后回包一致（模拟状态保留）")
  assertEqual(replay.info.guildUid, first.info.guildUid, "重启后 guildUid 保留")
  assertEqual(replay.info.createStamp, first.info.createStamp, "重启后 createStamp 保留")
  assertEqual(replay.info.notice, LOCAL_NOTICE, "重启后本地公告保留")
  local persisted2 = storeI2.load().guildLocal
  assertEqual(persisted2.localSimulation, true, "重启后 localSimulation 标记保留")
  assertEqual(persisted2.guildUid, persisted.guildUid, "重启后本地 guildUid 不漂移")

  local simple = guildI2.handlers.GetMyGuildSimpleInfoReq({}, {sequence = 2})
  assertEqual(simple.guildUid, first.info.guildUid, "重启后简要信息一致")
end

-- ============ 场景 10：非法输入与缺存档 ============
do
  local storeJ, guildJ = newHarness("guild-invalid")
  expectRejected(storeJ, function()
    guildJ.handlers.GetMyGuildInfoReq("x", {sequence = 1})
  end, "非表消息拒绝")
  expectRejected(storeJ, function()
    guildJ.handlers.GetMyGuildInfoReq(123, {sequence = 2})
  end, "数字消息拒绝")
  expectRejected(storeJ, function()
    guildJ.handlers.GetMyGuildInfoReq({withMember = "yes"}, {sequence = 3})
  end, "withMember 非布尔拒绝")
  expectRejected(storeJ, function()
    guildJ.handlers.GetMyGuildInfoReq({extData = 123}, {sequence = 4})
  end, "extData 非字符串拒绝")
  expectRejected(storeJ, function()
    guildJ.handlers.GetGuildMembersReq({simplify = "yes"}, {sequence = 5})
  end, "simplify 非布尔拒绝")
  expectRejected(storeJ, function()
    guildJ.handlers.GetMyGuildSimpleInfoReq("x", {sequence = 6})
  end, "简要信息非表消息拒绝")

  -- 空存档（从未 save）：明确报错而不是伪造公会
  local emptyStore = profileModule.new_store("guild-empty")
  local guildK = guildModule.new(emptyStore)
  local ok, err = pcall(function()
    return guildK.handlers.GetMyGuildInfoReq({withMember = true}, {sequence = 1})
  end)
  assertEqual(ok, false, "无存档拒绝而不是伪造公会")
  assertTrue(tostring(err):find("存档") ~= nil, "错误需指明存档：" .. tostring(err))
  local ok2, err2 = pcall(function()
    return guildK.handlers.GetMyGuildSimpleInfoReq({}, {sequence = 2})
  end)
  assertEqual(ok2, false, "无存档简要信息同样拒绝")
  local _ = err2
  local ok3 = pcall(function()
    return guildK.handlers.GetGuildMembersReq({}, {sequence = 3})
  end)
  assertEqual(ok3, false, "无存档成员列表同样拒绝")
end

do
  local store, guild = newHarness("guild-war-schedule")
  local revision = store.revision()
  local rsp = guild.handlers.GetGuildWarScheduleReq({})
  assertOnlyFields(rsp, {schedule = true, inGuild = true}, "GetGuildWarScheduleRsp")
  assertOnlyFields(rsp.schedule, {seasonId = true, phase = true, state = true, startStamp = true, endStamp = true}, "GuildWarSchedule")
  assertEqual(rsp.schedule.state, 0, "local guild war is explicitly unscheduled")
  assertEqual(rsp.schedule.seasonId, 0, "no fabricated guild war season")
  assertEqual(rsp.inGuild, false, "no fabricated guild war participation")
  assertEqual(store.revision(), revision, "schedule query must not write the profile")
end

print("OFFLINE_GUILD_LUA_OK")
