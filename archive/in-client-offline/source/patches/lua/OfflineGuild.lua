local M = {}

-- 离线本地公会：只为已有真实 selfDetail.inGuild/guildName 的账号提供最小真实状态，
-- 让原 GuildWindow/GuildSupplyWindow 能打开；不伪造线上公会、真人成员或登录状态。
-- 数据出处规则：
--   真实数据：公会名（selfDetail.guildName）、账号 uin/名字/等级/头像（profile.actor）
--   本地模拟：guildUid/等级/经验/图标/创建时间/公告，集中存于 profile.guildLocal
--     并显式标注 localSimulation=true；缺失时初始化，来源不明的既有状态拒绝冒充
--   无法从真实回包得知的字段（createdGuild/appliedGuild/serviceId/公会战排名等）
--     一律取零值默认，不编造线上采集值
local GRT_NONE = 0
local GRT_LEADER = 1
local LEVEL_LIMIT_REFUSE_APPLY = -2
local LOCAL_GUILD_UID_BASE = 9007199254740992 -- 2^53：本地模拟 guildUid 起点，留出 64 位区间
local DEFAULT_ICON_ID = 70070201 -- 真实 BaseGuildHeadIcon 首行
local DEFAULT_GUILD_LEVEL = 1 -- 对应真实 BaseGuildLevelUp[70070101]
local LOCAL_NOTICE = "离线本地公会，无真人成员"

local function requireStore(store)
  if type(store) ~= "table" or type(store.load) ~= "function" or type(store.save) ~= "function" then
    error("OfflineGuild 需要带 load/save 的存档 store")
  end
end

local function loadProfile(store)
  local profile = store.load()
  if type(profile) ~= "table" then
    error("没有可读取的存档（不伪造公会数据）")
  end
  return profile
end

local function requireActor(profile)
  local actor = profile.actor
  if type(actor) ~= "table" then
    error("存档缺少 actor")
  end
  if type(actor.uin) ~= "number" or actor.uin % 1 ~= 0 or actor.uin < 1 then
    error("存档 actor.uin 无效（公会成员需要数字 uin）：" .. tostring(actor.uin))
  end
  return actor
end

-- 公会成员身份只认真实 selfDetail；inGuild=true 但缺真实公会名时拒绝编造
local function membership(profile)
  local detail = profile.selfDetail
  if type(detail) ~= "table" or detail.inGuild ~= true then
    return nil
  end
  if type(detail.guildName) ~= "string" or detail.guildName == "" then
    error("存档 selfDetail.inGuild=true 但缺少真实 guildName（不编造公会名）")
  end
  return detail.guildName
end

local function requireInteger(value, label, minimum)
  if type(value) ~= "number" or value % 1 ~= 0 or value < minimum then
    error(label .. "无效：" .. tostring(value))
  end
  return value
end

local function validateGuildLocal(state)
  if state.localSimulation ~= true then
    error("guildLocal 缺少 localSimulation=true 标记（来源不明，拒绝冒充本地模拟状态）")
  end
  requireInteger(state.guildUid, "guildLocal.guildUid", 1)
  requireInteger(state.level, "guildLocal.level", 1)
  requireInteger(state.exp, "guildLocal.exp", 0)
  requireInteger(state.activePoint, "guildLocal.activePoint", 0)
  requireInteger(state.activeLevel, "guildLocal.activeLevel", 0)
  requireInteger(state.iconId, "guildLocal.iconId", 1)
  requireInteger(state.createStamp, "guildLocal.createStamp", 1)
  if type(state.notice) ~= "string" then
    error("guildLocal.notice 无效：" .. tostring(state.notice))
  end
end

-- 本地模拟状态：首次访问初始化并落盘一次；既有状态只校验不改动
local function ensureGuildLocal(profile, actor)
  local state = profile.guildLocal
  if state == nil then
    state = {
      localSimulation = true,
      guildUid = LOCAL_GUILD_UID_BASE + actor.uin,
      level = DEFAULT_GUILD_LEVEL,
      exp = 0,
      activePoint = 0,
      activeLevel = 0,
      iconId = DEFAULT_ICON_ID,
      createStamp = os.time(),
      notice = LOCAL_NOTICE,
    }
    profile.guildLocal = state
    return state, true
  end
  if type(state) ~= "table" then
    error("guildLocal 存档无效：" .. tostring(state))
  end
  validateGuildLocal(state)
  return state, false
end

local function actorName(actor)
  return type(actor.name) == "string" and actor.name or ""
end

local function actorNumber(actor, field)
  local value = actor[field]
  if type(value) == "number" and value % 1 == 0 then
    return value
  end
  return 0
end

-- 成员列表只有真实账号自己（队长）；isOnline=false 不伪造登录状态，
-- joinStamp/activeStamp 取本地模拟创建时间，不冒充真实活跃历史
local function buildSelfMember(actor, state)
  return {
    uin = actor.uin,
    guildUid = state.guildUid,
    joinStamp = state.createStamp,
    roleType = GRT_LEADER,
    activePoint = 0,
    resetStamp = 0,
    activeStamp = state.createStamp,
    name = actorName(actor),
    level = actorNumber(actor, "level"),
    faceId = actorNumber(actor, "faceId"),
    isOnline = false,
    autoJoin = false,
  }
end

-- 字段集合与真实 Proto.lua GuildInfo 一致；levelLimit=-2 拒绝申请，
-- 本地不存在可申请真人；serviceId/公会战排名等无法得知的字段取零值
local function buildGuildInfo(actor, guildName, state)
  return {
    guildUid = state.guildUid,
    name = guildName,
    ownerUin = actor.uin,
    createStamp = state.createStamp,
    level = state.level,
    exp = state.exp,
    activePoint = state.activePoint,
    activeLevel = state.activeLevel,
    iconId = state.iconId,
    levelLimit = LEVEL_LIMIT_REFUSE_APPLY,
    memberCount = 1,
    notice = state.notice,
    resetStamp = 0,
    dayAverActivePointSum = 0,
    impeaching = false,
    impeachStamp = 0,
    applying = false,
    applyTimeout = 0,
    leaderName = actorName(actor),
    dayExp = 0,
    DayBeginLevel = state.level,
    unlockedHeadIds = {},
    lastGuildWarRank = 0,
    lastGuildWarActCnt = 0,
    policy = 0,
  }
end

function M.new(store)
  requireStore(store)
  local guild = {handlers = {}}

  -- 返回 profile 与公会上下文；无公会账号 ctx 为 nil（info=nil 走公会列表路线）
  local function loadContext()
    local profile = loadProfile(store)
    local guildName = membership(profile)
    if guildName == nil then
      return profile, nil
    end
    local actor = requireActor(profile)
    local state, created = ensureGuildLocal(profile, actor)
    if created then
      store.save(profile)
    end
    return profile, {actor = actor, guildName = guildName, state = state}
  end

  guild.handlers.GetMyGuildInfoReq = function(msg, _head)
    if msg ~= nil and type(msg) ~= "table" then
      error("公会信息请求无效：" .. tostring(msg))
    end
    msg = msg or {}
    if msg.withMember ~= nil and type(msg.withMember) ~= "boolean" then
      error("公会信息 withMember 必须是布尔值：" .. tostring(msg.withMember))
    end
    if msg.extData ~= nil and type(msg.extData) ~= "string" then
      error("公会信息 extData 必须是字符串：" .. tostring(msg.extData))
    end
    local _, ctx = loadContext()
    if ctx == nil then
      return {
        members = {},
        applicants = {},
        joinCdStamp = 0,
        roleType = GRT_NONE,
        createdGuild = false,
        appliedGuild = false,
      }
    end
    local response = {
      info = buildGuildInfo(ctx.actor, ctx.guildName, ctx.state),
      serviceId = "",
      -- withMember=false 也带上唯一真实成员：GuildData.GetGuildItemData 直接迭代
      -- members，缺表会让原窗口崩溃；真实服务器该分支行为无从得知，按安全超集返回
      members = {buildSelfMember(ctx.actor, ctx.state)},
      applicants = {},
      joinCdStamp = 0,
      roleType = GRT_LEADER,
      createdGuild = false,
      appliedGuild = false,
    }
    if msg.extData ~= nil then
      response.extData = msg.extData
    end
    return response
  end

  guild.handlers.GetMyGuildSimpleInfoReq = function(msg, _head)
    if msg ~= nil and type(msg) ~= "table" then
      error("公会简要信息请求无效：" .. tostring(msg))
    end
    local _, ctx = loadContext()
    if ctx == nil then
      return {guildUid = 0, guildName = "", roleType = GRT_NONE, notice = ""}
    end
    return {
      guildUid = ctx.state.guildUid,
      guildName = ctx.guildName,
      roleType = GRT_LEADER,
      notice = ctx.state.notice,
    }
  end

  guild.handlers.GetGuildMembersReq = function(msg, _head)
    if msg ~= nil and type(msg) ~= "table" then
      error("公会成员请求无效：" .. tostring(msg))
    end
    msg = msg or {}
    if msg.simplify ~= nil and type(msg.simplify) ~= "boolean" then
      error("公会成员 simplify 必须是布尔值：" .. tostring(msg.simplify))
    end
    local _, ctx = loadContext()
    if ctx == nil then
      return {guildUid = 0, memberUinLst = {}, members = {}, applicants = {}}
    end
    return {
      guildUid = ctx.state.guildUid,
      memberUinLst = {ctx.actor.uin},
      members = {buildSelfMember(ctx.actor, ctx.state)},
      applicants = {},
    }
  end

  guild.handlers.GetGuildWarScheduleReq = function(_msg)
    loadProfile(store)
    return {
      schedule = {seasonId = 0, phase = 0, state = 0, startStamp = 0, endStamp = 0},
      inGuild = false,
    }
  end

  return guild
end

return M
