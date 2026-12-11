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

TableData = {}
local baseFixedConfigs = {[70010008] = {id = 70010008, int_value = 20}}
function TableData.GetConfig(id, tableName)
  if tableName == "BaseFixed" then
    return baseFixedConfigs[id]
  end
end

local profileModule = require("OfflineProfile")
local teamModule = require("OfflineTeam")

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

local function makeCardList(count)
  local cards = {}
  for index = 1, count do
    table.insert(cards, {
      cardUid = index,
      uin = 10001,
      cardId = 1000 + index,
      level = 1,
      quality = 0,
      grade = 0,
    })
  end
  return cards
end

local function newHarness(slot)
  local store = profileModule.new_store(slot)
  store.save({
    actor = {uin = 10001, name = "单机玩家", level = 1, exp = 0},
    items = {},
    cardList = makeCardList(30),
    badges = {},
    teams = {},
    sceneInfos = {},
  })
  local team = teamModule.new(store)
  return store, team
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

assertEqual(type(teamModule.new), "function", "OfflineTeam.new 存在")
do
  local _, probe = newHarness("team-probe")
  local names = {}
  for name in pairs(probe.handlers) do table.insert(names, name) end
  table.sort(names)
  assertEqual(serialize(names), serialize({"ChangeCardTeamNameReq", "SetCardTeamReq"}), "handlers 仅包含两个编队请求")
end

-- 场景 A：新建、覆盖、改名、清空、幂等、重启恢复
local store, team = newHarness("team-a")

local archivedSnapshot = {teams = {}}
local function getAllTeamsLikeBootstrap(profile)
  if not profile.teamsDirty then
    return archivedSnapshot
  end
  return {teams = profile.teams or {}}
end

assertTrue(getAllTeamsLikeBootstrap(store.load()) == archivedSnapshot, "写入前读取应回落到归档空快照")

local created = team.handlers.SetCardTeamReq(
  {teamId = 1, cardIds = {1001, 1002}, name = "编队1"},
  {sequence = 1}
)
assertEqual(created.teamInfo.uin, 10001, "新建 teamInfo.uin 取存档 actor.uin")
assertEqual(created.teamInfo.teamId, 1, "新建 teamInfo.teamId")
assertEqual(created.teamInfo.name, "编队1", "新建 teamInfo.name")
assertEqual(serialize(created.teamInfo.cardIds), serialize({1001, 1002}), "新建 teamInfo.cardIds")
assertEqual(created.teamInfo.createdStamp, nil, "不得编造协议外字段 createdStamp")
do
  local allowed = {uin = true, teamId = true, name = true, cardIds = true}
  for key in pairs(created.teamInfo) do
    assertTrue(allowed[key], "teamInfo 出现协议外字段：" .. tostring(key))
  end
end
do
  local profile = store.load()
  assertEqual(#profile.teams, 1, "新建后 teams 数量")
  assertEqual(profile.teamsDirty, true, "新建后 teamsDirty 置位")
  assertTrue(getAllTeamsLikeBootstrap(profile) ~= archivedSnapshot, "teamsDirty 阻止旧空快照")
  assertEqual(serialize(getAllTeamsLikeBootstrap(profile).teams), serialize(profile.teams), "dirty 后返回本地 teams")
end

local overwritten = team.handlers.SetCardTeamReq(
  {teamId = 1, cardIds = {1003}, name = "编队1"},
  {sequence = 2}
)
assertEqual(serialize(overwritten.teamInfo.cardIds), serialize({1003}), "覆盖同队卡牌")
assertEqual(#store.load().teams, 1, "覆盖不新增队伍")

local second = team.handlers.SetCardTeamReq(
  {teamId = 2, cardIds = {1004}, name = "先锋队"},
  {sequence = 3}
)
assertEqual(second.teamInfo.name, "先锋队", "第二队自定义名")
assertEqual(#store.load().teams, 2, "第二队落盘")

local renamed = team.handlers.ChangeCardTeamNameReq({teamId = 2, name = "主力"}, {sequence = 4})
assertEqual(renamed.teamInfo.uin, 10001, "改名 teamInfo.uin")
assertEqual(renamed.teamInfo.teamId, 2, "改名 teamInfo.teamId")
assertEqual(renamed.teamInfo.name, "主力", "改名生效")
assertEqual(serialize(renamed.teamInfo.cardIds), serialize({1004}), "改名保留原卡牌")
do
  local profile = store.load()
  assertEqual(#profile.teams, 2, "改名不新增队伍")
  assertEqual(profile.teams[2].name, "主力", "改名落盘")
end

local renamedFresh = team.handlers.ChangeCardTeamNameReq({teamId = 3, name = "后备"}, {sequence = 5})
assertEqual(renamedFresh.teamInfo.name, "后备", "未编队槽位可直接命名")
assertEqual(serialize(renamedFresh.teamInfo.cardIds), serialize({}), "未编队槽位命名为空阵容")
assertEqual(#store.load().teams, 3, "命名未编队槽位新增记录")

local cleared = team.handlers.SetCardTeamReq({teamId = 1, cardIds = {}, name = "编队1"}, {sequence = 6})
assertEqual(serialize(cleared.teamInfo.cardIds), serialize({}), "原客户端允许清空阵容（TeamWindow.DeleteTeam）")
assertEqual(#store.load().teams, 3, "清空阵容不删除队伍记录")

local replayCalls = 0
local replayed = team.handlers.SetCardTeamReq(
  {teamId = 1, cardIds = {1005}, name = "编队1"},
  {sequence = 6}
)
replayCalls = replayCalls + 1
assertEqual(serialize(replayed.teamInfo.cardIds), serialize({}), "同 seq 重发返回首次回执")
assertEqual(serialize(store.load().teams[1].cardIds), serialize({}), "同 seq 重发不重复修改")

do
  local crossSet = team.handlers.SetCardTeamReq({teamId = 4, cardIds = {1006}, name = "编队4"}, {sequence = 7})
  assertEqual(crossSet.teamInfo.teamId, 4, "跨请求同 seq 不受影响（SetCardTeamReq）")
  local crossRename = team.handlers.ChangeCardTeamNameReq({teamId = 4, name = "第四队"}, {sequence = 7})
  assertEqual(crossRename.teamInfo.name, "第四队", "幂等键包含请求名，跨请求不串")
end

local restartedStore = profileModule.new_store("team-a")
local restartedTeam = teamModule.new(restartedStore)
do
  local profile = restartedStore.load()
  assertEqual(#profile.teams, 4, "重启后恢复队伍数量")
  assertEqual(profile.teams[2].name, "主力", "重启后恢复改名")
  assertEqual(profile.teamsDirty, true, "重启后 teamsDirty 保留")
end
-- 注：未传 session 且存档无 transactionSession 时双方都回退到 session=1，
-- 因此这里验证的是“同一会话”的重启恢复，而非“任意重启同 seq 都必须返回旧结果”。
local restartedReplay = restartedTeam.handlers.SetCardTeamReq(
  {teamId = 1, cardIds = {1003}, name = "编队1"},
  {sequence = 2}
)
assertEqual(serialize(restartedReplay.teamInfo.cardIds), serialize({1003}), "同会话重启后同 seq 仍返回首次回执")
assertEqual(serialize(restartedStore.load().teams[1].cardIds), serialize({}), "同会话重启重发不回滚后续修改")

-- 场景 B：8 队上限与非法 teamId
local storeB, teamB = newHarness("team-b")
for teamId = 1, 8 do
  local rsp = teamB.handlers.SetCardTeamReq(
    {teamId = teamId, cardIds = {1000 + teamId}, name = "编队" .. teamId},
    {sequence = 100 + teamId}
  )
  assertEqual(rsp.teamInfo.teamId, teamId, "第 " .. teamId .. " 队可建")
end
assertEqual(#storeB.load().teams, 8, "8 队全部落盘")
expectRejected(storeB, function()
  teamB.handlers.SetCardTeamReq({teamId = 9, cardIds = {1001}, name = "第九队"}, {sequence = 200})
end, "teamId=9 超出上限")
expectRejected(storeB, function()
  teamB.handlers.SetCardTeamReq({teamId = 0, cardIds = {1001}, name = "零队"}, {sequence = 201})
end, "teamId=0 非法")
expectRejected(storeB, function()
  teamB.handlers.SetCardTeamReq({teamId = 1.5, cardIds = {1001}, name = "半队"}, {sequence = 202})
end, "teamId 非整数非法")
expectRejected(storeB, function()
  teamB.handlers.SetCardTeamReq({teamId = "1", cardIds = {1001}, name = "字符串队"}, {sequence = 203})
end, "teamId 非数字非法")
expectRejected(storeB, function()
  teamB.handlers.ChangeCardTeamNameReq({teamId = 9, name = "第九队"}, {sequence = 204})
end, "改名 teamId=9 非法")

-- 场景 C：卡牌数量、重复卡、未知卡、字段不合法
local storeC, teamC = newHarness("team-c")
local twentyCards = {}
for index = 1, 20 do table.insert(twentyCards, 1000 + index) end
local full = teamC.handlers.SetCardTeamReq({teamId = 1, cardIds = twentyCards, name = "编队1"}, {sequence = 1})
assertEqual(#full.teamInfo.cardIds, 20, "20 张卡（BaseFixed 70010008 上限）允许")
local twentyOneCards = {}
for index = 1, 21 do table.insert(twentyOneCards, 1000 + index) end
expectRejected(storeC, function()
  teamC.handlers.SetCardTeamReq({teamId = 2, cardIds = twentyOneCards, name = "编队2"}, {sequence = 2})
end, "21 张卡超出上限")
expectRejected(storeC, function()
  teamC.handlers.SetCardTeamReq({teamId = 2, cardIds = {1001, 1001}, name = "编队2"}, {sequence = 3})
end, "重复卡拒绝")
expectRejected(storeC, function()
  teamC.handlers.SetCardTeamReq({teamId = 2, cardIds = {1001, 9999}, name = "编队2"}, {sequence = 4})
end, "未拥有卡拒绝")
expectRejected(storeC, function()
  teamC.handlers.SetCardTeamReq({teamId = 2, cardIds = {1001.5}, name = "编队2"}, {sequence = 5})
end, "非整数卡号拒绝")
expectRejected(storeC, function()
  teamC.handlers.SetCardTeamReq({teamId = 2, cardIds = {"1001"}, name = "编队2"}, {sequence = 6})
end, "字符串卡号拒绝")
expectRejected(storeC, function()
  teamC.handlers.SetCardTeamReq({teamId = 2, name = "编队2"}, {sequence = 7})
end, "缺失 cardIds 的空请求拒绝")
expectRejected(storeC, function()
  teamC.handlers.SetCardTeamReq(nil, {sequence = 8})
end, "空消息拒绝")
expectRejected(storeC, function()
  teamC.handlers.SetCardTeamReq({teamId = 2, cardIds = {1001}}, {sequence = 9})
end, "缺失名称拒绝")
expectRejected(storeC, function()
  teamC.handlers.SetCardTeamReq({teamId = 2, cardIds = {1001}, name = ""}, {sequence = 10})
end, "空名称拒绝")
expectRejected(storeC, function()
  teamC.handlers.SetCardTeamReq({teamId = 2, cardIds = {1001}, name = "坏 名字"}, {sequence = 11})
end, "含空格名称拒绝")
expectRejected(storeC, function()
  teamC.handlers.ChangeCardTeamNameReq({teamId = 1, name = ""}, {sequence = 12})
end, "改名空名称拒绝")

-- 缺少 sequence 必须明确报错而不是共享幂等键
do
  local err = expectRejected(storeC, function()
    teamC.handlers.SetCardTeamReq({teamId = 3, cardIds = {1001}, name = "编队3"}, nil)
  end, "缺失 head 拒绝")
  assertTrue(err:find("sequence") ~= nil, "错误需指明 sequence：" .. err)
  expectRejected(storeC, function()
    teamC.handlers.SetCardTeamReq({teamId = 3, cardIds = {1001}, name = "编队3"}, {})
  end, "缺失 head.sequence 拒绝")
  expectRejected(storeC, function()
    teamC.handlers.ChangeCardTeamNameReq({teamId = 1, name = "新名"}, {sequence = ""})
  end, "空 sequence 拒绝")
end

-- 重名规则（镜像 TeamData.HaveSameName：与其他槽位有效名冲突即拒绝，含未命名槽位默认名）
local storeD, teamD = newHarness("team-d")
teamD.handlers.SetCardTeamReq({teamId = 1, cardIds = {1001}, name = "编队1"}, {sequence = 1})
teamD.handlers.SetCardTeamReq({teamId = 2, cardIds = {1002}, name = "主力"}, {sequence = 2})
expectRejected(storeD, function()
  teamD.handlers.SetCardTeamReq({teamId = 1, cardIds = {1001}, name = "主力"}, {sequence = 3})
end, "设队与其他队重名拒绝")
expectRejected(storeD, function()
  teamD.handlers.ChangeCardTeamNameReq({teamId = 1, name = "主力"}, {sequence = 4})
end, "改名与其他队重名拒绝")
expectRejected(storeD, function()
  teamD.handlers.ChangeCardTeamNameReq({teamId = 1, name = "编队3"}, {sequence = 5})
end, "改名与未命名槽位默认名冲突拒绝")
local selfNamed = teamD.handlers.SetCardTeamReq({teamId = 1, cardIds = {1002}, name = "编队1"}, {sequence = 6})
assertEqual(selfNamed.teamInfo.name, "编队1", "与本队现名一致不设冲突")

-- 场景 F：session 参与幂等键——主线每次启动把 transactionSession 单调 +1 后传入
local storeF = profileModule.new_store("team-f")
storeF.save({
  actor = {uin = 10001, name = "单机玩家"},
  cardList = makeCardList(10),
  teams = {},
})
local bootOne = teamModule.new(storeF, 1)
local firstBoot = bootOne.handlers.SetCardTeamReq({teamId = 1, cardIds = {1001}, name = "编队1"}, {sequence = 1})
assertEqual(serialize(firstBoot.teamInfo.cardIds), serialize({1001}), "session=1 首次设置")

local bootTwo = teamModule.new(storeF, 2)
local secondBoot = bootTwo.handlers.SetCardTeamReq({teamId = 1, cardIds = {1002}, name = "编队1"}, {sequence = 1})
assertEqual(serialize(secondBoot.teamInfo.cardIds), serialize({1002}), "不同 session 下同 seq 必须执行新操作而不是返回旧队伍")
assertEqual(serialize(storeF.load().teams[1].cardIds), serialize({1002}), "不同 session 下同 seq 新结果落盘")

local replayBootTwo = bootTwo.handlers.SetCardTeamReq({teamId = 1, cardIds = {1003}, name = "编队1"}, {sequence = 1})
assertEqual(serialize(replayBootTwo.teamInfo.cardIds), serialize({1002}), "同一新 session 重发仍幂等")
assertEqual(serialize(storeF.load().teams[1].cardIds), serialize({1002}), "同一新 session 重发不重复修改")

local bootOneAgain = teamModule.new(storeF, 1)
local oldReceipt = bootOneAgain.handlers.SetCardTeamReq({teamId = 1, cardIds = {1004}, name = "编队1"}, {sequence = 1})
assertEqual(serialize(oldReceipt.teamInfo.cardIds), serialize({1001}), "旧 session 同 seq 仍命中自己的首次回执")
assertEqual(serialize(storeF.load().teams[1].cardIds), serialize({1002}), "旧 session 重放不覆盖新 session 结果")

-- 场景 G：未传 session 时从 profile.transactionSession 获取，显式 session 优先
local storeG = profileModule.new_store("team-g")
storeG.save({
  actor = {uin = 10001, name = "单机玩家"},
  cardList = makeCardList(10),
  teams = {},
  transactionSession = 7,
})
local implied = teamModule.new(storeG)
implied.handlers.SetCardTeamReq({teamId = 1, cardIds = {1001}, name = "编队1"}, {sequence = 1})
local explicitSeven = teamModule.new(storeG, 7)
local sevenReplay = explicitSeven.handlers.SetCardTeamReq({teamId = 1, cardIds = {1002}, name = "编队1"}, {sequence = 1})
assertEqual(serialize(sevenReplay.teamInfo.cardIds), serialize({1001}), "显式 session=7 与回退解析命中同一幂等键")
local explicitEight = teamModule.new(storeG, 8)
local eightFresh = explicitEight.handlers.SetCardTeamReq({teamId = 1, cardIds = {1002}, name = "编队1"}, {sequence = 1})
assertEqual(serialize(eightFresh.teamInfo.cardIds), serialize({1002}), "显式 session 优先于存档值并重新执行")

-- 场景 H：无 transactionSession 时回退 session=1；session 必须为正整数
local storeH = profileModule.new_store("team-h")
storeH.save({
  actor = {uin = 10001, name = "单机玩家"},
  cardList = makeCardList(10),
  teams = {},
})
local defaulted = teamModule.new(storeH)
defaulted.handlers.SetCardTeamReq({teamId = 1, cardIds = {1001}, name = "编队1"}, {sequence = 1})
local explicitOne = teamModule.new(storeH, 1)
local oneReplay = explicitOne.handlers.SetCardTeamReq({teamId = 1, cardIds = {1002}, name = "编队1"}, {sequence = 1})
assertEqual(serialize(oneReplay.teamInfo.cardIds), serialize({1001}), "无 transactionSession 时默认 session=1")

for _, bad in ipairs({0, -1, 1.5, "abc", "0", "1.5", true, {}}) do
  local ok, err = pcall(teamModule.new, storeH, bad)
  assertEqual(ok, false, "非法 session 拒绝：" .. tostring(bad))
  assertEqual(type(err), "string", "非法 session 返回错误文本：" .. tostring(bad))
end
assertEqual(serialize(storeH.load().teams[1].cardIds), serialize({1001}), "非法 session 不触碰存档")

local stringSession = teamModule.new(storeH, "3")
stringSession.handlers.SetCardTeamReq({teamId = 2, cardIds = {1001}, name = "编队2"}, {sequence = 1})
local numericSession = teamModule.new(storeH, 3)
local normalizedReplay = numericSession.handlers.SetCardTeamReq({teamId = 2, cardIds = {1002}, name = "编队2"}, {sequence = 1})
assertEqual(serialize(normalizedReplay.teamInfo.cardIds), serialize({1001}), "字符串与数字 session 归一为同一幂等键")
assertEqual(serialize(storeH.load().teams[2].cardIds), serialize({1001}), "归一重发不重复修改")

-- BaseFixed 缺失时不得猜默认值
do
  local storeE, teamE = newHarness("team-e")
  local originalGetConfig = TableData.GetConfig
  TableData.GetConfig = function(_id, tableName)
    if tableName == "BaseFixed" then return nil end
    return originalGetConfig(_id, tableName)
  end
  local ok = pcall(function()
    teamE.handlers.SetCardTeamReq({teamId = 1, cardIds = {1001}, name = "编队1"}, {sequence = 1})
  end)
  TableData.GetConfig = originalGetConfig
  assertEqual(ok, false, "BaseFixed 缺失时拒绝而不是猜默认值")
  assertEqual(#storeE.load().teams, 0, "BaseFixed 缺失不落盘")
  local retry = teamE.handlers.SetCardTeamReq({teamId = 1, cardIds = {1001}, name = "编队1"}, {sequence = 1})
  assertEqual(retry.teamInfo.teamId, 1, "恢复配置后同 seq 可正常结算")
end

print("OFFLINE_TEAM_LUA_OK")
