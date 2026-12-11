local M = {}

local MAX_TEAM_INDEX = 8
local TEAM_CARD_LIMIT_CONFIG = 70010008

local function clone(value, seen)
  if type(value) ~= "table" then
    return value
  end
  seen = seen or {}
  if seen[value] then
    return seen[value]
  end
  local result = {}
  seen[value] = result
  for key, item in pairs(value) do
    result[clone(key, seen)] = clone(item, seen)
  end
  return result
end

local function teamCardLimit()
  local config = TableData.GetConfig(TEAM_CARD_LIMIT_CONFIG, "BaseFixed")
  if not config or type(config.int_value) ~= "number" then
    error("缺少 BaseFixed 配置：" .. TEAM_CARD_LIMIT_CONFIG)
  end
  return config.int_value
end

local function defaultTeamName(teamId)
  return string.format("编队%d", teamId)
end

local function findTeam(teams, teamId)
  for index, info in ipairs(teams) do
    if type(info) == "table" and info.teamId == teamId then
      return info, index
    end
  end
  return nil, nil
end

local function teamNameTaken(teams, name, selfTeamId)
  for teamId = 1, MAX_TEAM_INDEX do
    if teamId ~= selfTeamId then
      local info = findTeam(teams, teamId)
      local existing = info and info.name or defaultTeamName(teamId)
      if existing == name then
        return true
      end
    end
  end
  return false
end

local function requireSequence(head)
  local sequence = type(head) == "table" and head.sequence or nil
  if sequence == nil or tostring(sequence) == "" then
    error("编队请求缺少 sequence，无法构造幂等键")
  end
  return tostring(sequence)
end

local function normalizeSession(value)
  local numeric = value
  if type(numeric) == "string" then
    numeric = tonumber(numeric)
  end
  if type(numeric) ~= "number" or numeric % 1 ~= 0 or numeric < 1 then
    error("编队事务会话无效：" .. tostring(value))
  end
  return tostring(math.tointeger(numeric) or numeric)
end

local function validateTeamId(teamId)
  if type(teamId) ~= "number" or teamId % 1 ~= 0 or teamId < 1 or teamId > MAX_TEAM_INDEX then
    error("编队编号无效：" .. tostring(teamId))
  end
end

local function validateName(name)
  if type(name) ~= "string" or name == "" then
    error("编队名称无效：" .. tostring(name))
  end
  if string.find(name, " ", 1, true) then
    error("编队名称不能包含空格")
  end
end

local function validateCardIds(cardIds)
  if type(cardIds) ~= "table" then
    error("编队卡牌列表缺失")
  end
  local count = 0
  for key in pairs(cardIds) do
    if type(key) ~= "number" or key % 1 ~= 0 or key < 1 then
      error("编队卡牌列表包含非法键：" .. tostring(key))
    end
    count = count + 1
  end
  if count ~= #cardIds then
    error("编队卡牌列表必须是连续数组")
  end
  local seen = {}
  for _, cardId in ipairs(cardIds) do
    if type(cardId) ~= "number" or cardId % 1 ~= 0 then
      error("编队卡牌编号无效：" .. tostring(cardId))
    end
    if seen[cardId] then
      error("编队卡牌重复：" .. tostring(cardId))
    end
    seen[cardId] = true
  end
  if #cardIds > teamCardLimit() then
    error("编队人数已达上限：" .. tostring(#cardIds))
  end
end

function M.new(store, session)
  if type(store) ~= "table" or type(store.settle_once) ~= "function" then
    error("OfflineTeam 需要带 settle_once 的存档 store")
  end
  local sessionKey
  if session ~= nil then
    sessionKey = normalizeSession(session)
  else
    local profile = store.load()
    local stored = type(profile) == "table" and profile.transactionSession or nil
    if stored ~= nil then
      sessionKey = normalizeSession(stored)
    else
      sessionKey = "1"
    end
  end
  local team = {handlers = {}}

  local function settle(requestName, head, mutator)
    local key = "team:" .. requestName .. ":" .. sessionKey .. ":" .. requireSequence(head)
    local _, result = store.settle_once(key, mutator)
    return result
  end

  local function applyTeamInfo(profile, teamId, name, cardIds)
    profile.teams = profile.teams or {}
    local info, index = findTeam(profile.teams, teamId)
    if cardIds == nil then
      cardIds = info and clone(info.cardIds or {}) or {}
    end
    local teamInfo = {
      uin = profile.actor.uin,
      teamId = teamId,
      name = name,
      cardIds = cardIds
    }
    if index then
      profile.teams[index] = teamInfo
    else
      table.insert(profile.teams, teamInfo)
    end
    profile.teamsDirty = true
    return {teamInfo = clone(teamInfo)}
  end

  team.handlers.SetCardTeamReq = function(msg, head)
    if type(msg) ~= "table" then
      error("编队请求为空")
    end
    validateTeamId(msg.teamId)
    validateName(msg.name)
    validateCardIds(msg.cardIds)
    local cardIds = clone(msg.cardIds)
    return settle("SetCardTeamReq", head, function(profile)
      if teamNameTaken(profile.teams or {}, msg.name, msg.teamId) then
        error("编队名称与其他编队重复：" .. msg.name)
      end
      local owned = {}
      for _, card in ipairs(profile.cardList or {}) do
        if type(card) == "table" and card.cardId ~= nil then
          owned[card.cardId] = true
        end
      end
      for _, cardId in ipairs(cardIds) do
        if not owned[cardId] then
          error("编队包含未拥有卡牌：" .. tostring(cardId))
        end
      end
      return applyTeamInfo(profile, msg.teamId, msg.name, cardIds)
    end)
  end

  team.handlers.ChangeCardTeamNameReq = function(msg, head)
    if type(msg) ~= "table" then
      error("编队改名请求为空")
    end
    validateTeamId(msg.teamId)
    validateName(msg.name)
    return settle("ChangeCardTeamNameReq", head, function(profile)
      if teamNameTaken(profile.teams or {}, msg.name, msg.teamId) then
        error("编队名称与其他编队重复：" .. msg.name)
      end
      return applyTeamInfo(profile, msg.teamId, msg.name, nil)
    end)
  end

  return team
end

return M
