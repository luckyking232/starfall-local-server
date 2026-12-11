-- Local practice data for the existing Arena/Formation services.
local Arena = {}
local ARENA, TEMPLATE, BURST = 5, 50300101, 1001
local NPC_BASE = 9007199254810000
local NPC_LEVELS = {1, 40, 90}
local VERSION = "50300101:1"
local MIN_UNIT_UID = 10000
local MAX_BATTLE_SEQUENCE = 0x3fffffff

local function copy(value)
  if type(value) ~= "table" then return value end
  local result = {}
  for key, field in pairs(value) do result[key] = copy(field) end
  return result
end

local function integer(value)
  if type(value) == "number" and math.type(value) == "integer" then return value end
  if type(value) ~= "string" or not value:match("^%d+$") then return end
  local parsed = tonumber(value)
  if math.type(parsed) == "integer" and tostring(parsed) == value then return parsed end
end

local function same(left, right)
  if type(left) ~= "table" or type(right) ~= "table" then return left == right end
  for key, value in pairs(left) do
    if not same(value, right[key]) then return false end
  end
  for key in pairs(right) do
    if left[key] == nil then return false end
  end
  return true
end

local function sortedUnits(positions, makeUnit)
  local units = {}
  for uid, pos in pairs(positions) do units[#units + 1] = makeUnit(uid, pos) end
  table.sort(units, function(left, right) return left.pos < right.pos end)
  return units
end

local function checksum(text)
  local hash = 2166136261
  for i = 1, #text do hash = ((hash ~ text:byte(i)) * 16777619) & 0xffffffff end
  return hash
end

local function recordUid(slot, uin, seq)
  assert(integer(seq) and seq > 0 and seq <= MAX_BATTLE_SEQUENCE, "本地战斗序号超出可存储范围")
  return 0x4000000000000000 | (checksum(slot .. ":" .. uin) << 30) | seq
end

local function pack(bytes)
  return (bytes:gsub(".", function(c) return ("%02x"):format(c:byte()) end))
end

local function unpackHex(record)
  assert(record.schemaVersion == 1 and record.bytesEncoding == "hex"
    and type(record.storedData) == "string" and integer(record.byteLength) and record.byteLength > 0
    and record.byteLength == #record.storedData / 2 and not record.storedData:find("[^0-9a-f]"),
    "本地对练战报载荷损坏")
  local bytes = record.storedData:gsub("..", function(pair) return string.char(tonumber(pair, 16)) end)
  assert(checksum(bytes) == record.checksum, "本地对练战报校验值不符")
  return bytes
end

function Arena.new(options)
  local store, slot, session, getConfig = options.store, options.slot, options.session, options.config
  local arena = {handlers = {}}

  local function config(id, name)
    return assert(getConfig(id, name), "本地对练缺少配置 " .. name .. " " .. tostring(id))
  end

  local function profile()
    local current = assert(store.load(), "本地对练存档不可用")
    assert(current.transactionSession == session, "本地对练会话已结束")
    return current
  end

  function arena.check_session() profile() end

  local function localData(current)
    return current.localArena or {}
  end

  local function sameReservation(candidate, claim)
    return candidate and candidate.preparedSeqId == claim.preparedSeqId
      and same(candidate.identity, claim.identity) and same(candidate.initData, claim.initData)
  end

  function arena.check_reservation(claim, previousRevision)
    local revision = store.revision()
    if revision ~= previousRevision then
      assert(sameReservation(localData(profile()).pending, claim), "当前本地对练预约已变更")
    end
    return revision
  end

  local function npcRank(uin)
    local id = integer(uin)
    if id and NPC_LEVELS[id - NPC_BASE] then return id - NPC_BASE end
  end
  arena.npc_rank = npcRank

  local function uidConflicts(current, uin, template)
    local used = {[uin] = true}
    for index in ipairs(template.card_list) do used[uin * 10 + index] = true end
    assert(not used[integer(current.actor.uin)], "本地对练 NPC 身份与玩家冲突")
    for _, card in ipairs(current.cardList or {}) do
      assert(not used[integer(card.cardUid)], "本地对练 NPC 身份与现有卡牌冲突")
    end
    for _, item in ipairs(current.items or {}) do
      assert(not used[integer(item.itemUid)], "本地对练 NPC 身份与现有物品冲突")
    end
  end

  local function npc(rank, current, withCards)
    local level = assert(NPC_LEVELS[rank], "该本地 NPC 已失效，请重新选择")
    local uin = NPC_BASE + rank
    local template = config(TEMPLATE, "BaseArenaLevel")
    uidConflicts(current, uin, template)
    local face = config(template.card_list[1], "BaseCard").fashion_id
    config(face, "BaseFashion")
    local info = {uin = uin, level = level, faceId = face,
      name = ("本地 NPC · 等级 %d"):format(level), randNameId = 0, cardCount = #template.card_list}
    if not withCards then return info end
    local cards, team = {}, {uin = uin, unitList = {}, burstId = BURST, leaderCardId = template.card_list[1],
      burstOrderSetting = {}, allSealIds = {}, sealBigAttrs = {}, attrItemIds = {}}
    local actor = {actor = {uin = uin}}
    for index, cardId in ipairs(template.card_list) do
      local card = {cardUid = uin * 10 + index, uin = uin, cardId = cardId, level = level, quality = 0,
        grade = 0, fashionId = config(cardId, "BaseCard").fashion_id, skill2Level = {}}
      cards[index] = card
      team.unitList[index] = options.buildUnit(card, template.card_site[index], actor, team)
    end
    return info, cards, team, template.arena_map_id
  end

  local function match(current)
    local opponents, ranks = {}, {}
    for rank in ipairs(NPC_LEVELS) do
      local info = npc(rank, current)
      info.cardCount = nil
      opponents[rank] = {rank = rank, info = info}
      ranks[rank] = rank
    end
    return {opponents = opponents, opponentRanks = ranks, level = config(TEMPLATE, "BaseArenaLevel").level}
  end

  local function historyRank(current)
    return current.arenaInfo and current.arenaInfo.historyHighRank or 0
  end

  local function unlocked(row, current)
    return not row.use_rank or (historyRank(current) > 0 and historyRank(current) <= row.use_rank)
  end

  local function mapConfig(arenaMapId, current)
    local row = config(arenaMapId, "BaseArenaMap")
    assert(unlocked(row, current), "该竞技地图需要已验证的原解锁记录")
    if arenaMapId ~= config(TEMPLATE, "BaseArenaLevel").arena_map_id then
      local owned
      for _, item in ipairs(current.items or {}) do
        local itemConfig = getConfig(item.itemId, "BaseItem")
        if itemConfig and itemConfig.type == 301 and integer(item.uin) == integer(current.actor.uin)
            and tonumber(itemConfig.effect_value) == arenaMapId
            and item.count > 0 and (not item.expireStamp or item.expireStamp == 0 or item.expireStamp > options.now()) then
          owned = true
          break
        end
      end
      assert(owned, "该竞技地图不在本地存档库存")
    end
    return row, config(row.map_id, "BaseMap")
  end

  local function formation(input, current, arenaMapId, defense, cleanup)
    assert(type(input) == "table", "缺少本地对练编队")
    local row, map = mapConfig(arenaMapId, current)
    local player = config(current.actor.level, "BasePlayerLevelUp")
    local roleSites, buildSites, cards, items = {}, {}, {}, {}
    local cardPositions, buildPositions, selected, usedPositions = {}, {}, {}, {}
    for index, pos in ipairs(map.role_site) do roleSites[pos] = map.role_site_type[index] end
    for _, pos in ipairs(map.building_site or {}) do buildSites[pos] = true end
    for _, card in ipairs(current.cardList or {}) do cards[assert(integer(card.cardUid))] = card end
    for _, item in ipairs(current.items or {}) do items[assert(integer(item.itemUid))] = item end

    local function editorPos(pos)
      assert(integer(pos) and pos > 0 and pos % 100 >= 1 and pos % 100 <= map.size[2]
        and pos // 100 >= 1 and pos // 100 <= map.size[1], "竞技编队站位无效")
      if not defense then return pos end
      return (map.size[1] + 1 - pos // 100) * 100 + pos % 100
    end

    local function place(uid, pos)
      assert(not usedPositions[pos] and not cardPositions[uid] and not buildPositions[uid], "竞技编队位置或实体重复")
      usedPositions[pos] = true
    end

    local count, leader = 0, input.leaderCardId or 0
    local hasLeader = leader == 0
    for rawUid, pos in pairs(input.cardUid2Pos or {}) do
      local uid = integer(rawUid)
      local card = uid and cards[uid]
      if card or not cleanup then
        assert(card and integer(card.uin) == integer(current.actor.uin), "竞技编队卡牌不在当前存档")
        local job = config(card.cardId, "BaseCard").type
        local mask = roleSites[editorPos(pos)]
        assert(mask and integer(job) and job >= 1 and mask & (1 << (job - 1)) ~= 0, "竞技编队职业站位无效")
        place(uid, pos)
        cardPositions[uid], selected[uid] = pos, job
        count = count + 1
        if card.cardId == leader then hasLeader = true end
      end
    end
    assert(count <= math.min(player.arrange_num, row.role_num), "竞技编队超过当前上阵卡数")
    assert(hasLeader or cleanup, "竞技编队队长必须已上阵")

    local cost, buildings = 0, {}
    for rawUid, pos in pairs(input.buildUid2Pos or {}) do
      local uid = integer(rawUid)
      local item = uid and items[uid]
      local descriptor = item and getConfig(item.itemId, "BaseItem")
      if descriptor and descriptor.type == 302 and integer(item.uin) == integer(current.actor.uin) and item.count > 0
          and (not item.expireStamp or item.expireStamp == 0 or item.expireStamp > options.now()) then
        local building = config(tonumber(descriptor.effect_value), "BaseBuilding")
        assert(unlocked(building, current), "该竞技建筑需要已验证的原解锁记录")
        assert(buildSites[editorPos(pos)], "竞技建筑站位无效")
        place(uid, pos)
        cost = cost + building.cost
        buildPositions[uid], buildings[uid] = pos, building
      elseif not cleanup then
        error("竞技建筑不在当前存档库存", 0)
      end
    end
    assert(cost <= player.cost_num, "竞技建筑超过当前费用限制")

    local orders, jobs = {}, {}
    local function array(value)
      if value == nil then return {} end
      assert(type(value) == "table", "竞技总攻顺序需要原数组")
      local count = 0
      for key in pairs(value) do
        assert(integer(key) and type(key) == "number" and key >= 1 and key <= #value, "竞技总攻顺序数组无效")
        count = count + 1
      end
      assert(count == #value, "竞技总攻顺序数组有缺项")
      return value
    end
    for _, order in ipairs(array(input.burstOrderSetting)) do
      local job = integer(order.job)
      assert(job and job >= 1 and job <= 5 and not jobs[job], "竞技总攻职业顺序无效")
      jobs[job] = true
      local list, seen = {}, {}
      for _, rawUid in ipairs(array(order.cardList)) do
        local uid = integer(rawUid)
        if uid and selected[uid] or not cleanup then
          assert(uid and selected[uid] == job and not seen[uid], "竞技总攻引用的卡牌或职业无效")
          seen[uid] = true
          list[#list + 1] = uid
        end
      end
      orders[#orders + 1] = {job = job, cardList = list}
    end
    table.sort(orders, function(left, right) return left.job < right.job end)
    local snapshot = {cardUid2Pos = cardPositions, buildUid2Pos = buildPositions,
      leaderCardId = hasLeader and leader or 0, burstOrderSetting = orders}
    return snapshot, cards, buildings, count
  end

  local function target(context, rank, current)
    local selected = context.choice
    assert(selected and selected.version == VERSION and selected.rank == rank
      and selected.npcUin == NPC_BASE + rank, "本地对练选择已过期，请重新选择对手")
    npc(rank, current)
    return selected
  end

  local function contextIdentity(context, choice, intent)
    return {slot = slot, originSession = session, arenaViewId = context.id, choiceId = choice.id,
      confirmId = intent.id, matchVersion = choice.version, rank = choice.rank, npcUin = choice.npcUin}
  end

  function arena.handlers.ArenaGetAllReq()
    local current = profile()
    return {matchInfo = match(current), historyHighRank = historyRank(current),
      rewardPhase = current.arenaInfo and current.arenaInfo.rewardPhase or 0}
  end

  function arena.handlers.ArenaGetMatchReq()
    return {matchInfo = match(profile())}
  end

  function arena.handlers.ArenaGetTopRankReq()
    return {rankList = match(profile()).opponents}
  end

  function arena.choice(rank, id)
    local info = npc(rank, profile())
    return {id = id, rank = rank, npcUin = info.uin, version = VERSION}
  end

  function arena.handlers.ArenaGetOpponentFormationReq(msg, context)
    local current = profile()
    local selection = target(context, msg.opponentRank, current)
    assert(not msg.isSvr and (not msg.opponentUin or msg.opponentUin == 0 or msg.opponentUin == selection.npcUin),
      "本地对练对手身份无效")
    local info, _, team, map = npc(selection.rank, current, true)
    local dto = {cardList = team.unitList, buildingList = {}, burstId = team.burstId, mapId = map,
      leaderCardId = team.leaderCardId, burstOrderSetting = team.burstOrderSetting, allSealIds = {},
      sealBigAttrs = {}, handBookGrowId = 0, attrItemIds = {}}
    return {formation = dto, opponentRank = selection.rank, fightUin = info.uin, matchInfo = match(current)}
  end

  function arena.handlers.GetStagePrepareInfoReq(msg, context)
    local current = profile()
    target(context, assert(integer(msg.stageId)), current)
    local info = formation(localData(current).attack or {}, current, config(TEMPLATE, "BaseArenaLevel").arena_map_id,
      false, true)
    info.uid, info.uin, info.sceneType, info.stageId = ARENA, current.actor.uin, ARENA, msg.stageId
    return {info = info}
  end

  function arena.handlers.SaveStagePrepareInfoReq(msg, context)
    local current = profile()
    target(context, context.choice and context.choice.rank, current)
    local data = localData(current)
    local attack = formation(msg, current, config(TEMPLATE, "BaseArenaLevel").arena_map_id, false, false)
    if not same(data.attack, attack) then
      data.attack, current.localArena = attack, data
      store.save(current)
    end
    return {}
  end

  function arena.handlers.ArenaGetAllDefenseReq()
    local current = profile()
    local saved = localData(current).defense
    local map = saved and saved.arenaMapId or config(TEMPLATE, "BaseArenaLevel").arena_map_id
    local defense = formation(saved or {}, current, map, true, true)
    defense.arenaMapId, defense.formationType = map, 0
    return {defenseFormation = defense, formationType = 0}
  end

  function arena.handlers.ArenaSetDefenseReq(msg)
    local current = profile()
    local input = assert(msg.defenseFormation, "缺少竞技防守编队")
    local map = assert(integer(input.arenaMapId), "竞技防守地图无效")
    local defense, _, _, count = formation(input, current, map, true, false)
    local data = localData(current)
    if count == 0 and data.defense then
      local previous = formation(data.defense, current, data.defense.arenaMapId, true, true)
      assert(not next(previous.cardUid2Pos), "竞技防守必须保留至少一张卡")
    end
    defense.arenaMapId, defense.formationType = map, 0
    if not same(data.defense, defense) then
      data.defense, current.localArena = defense, data
      store.save(current)
    end
    return {}
  end

  function arena.handlers.GetOtherDetailInfoReq(msg)
    local rank = assert(npcRank(msg.targetUin), "该人物没有本地 NPC 资料")
    local info, cards = npc(rank, profile(), true)
    return {info = info, displayCards = cards, hideResource = true}
  end

  function arena.handlers.GetOtherCardInfoReq(msg)
    local rank = assert(npcRank(msg.targetUin), "该人物没有本地 NPC 资料")
    local _, cards = npc(rank, profile(), true)
    for _, card in ipairs(cards) do
      if card.cardUid == integer(msg.cardUid) then
        return {cardInfo = card, badgeInfos = {}, allSealIds = {}, sealBigAttrs = {}, attrItemIds = {}, handBookGrowId = 0}
      end
    end
    error("该卡牌不属于选中的本地 NPC", 0)
  end

  function arena.prepare(msg, head, context, preflight)
    local current = profile()
    local selection = target(context, assert(integer(msg.stageId)), current)
    local confirmation = assert(context.confirmation, "请先确认本次本地 NPC 对练")
    assert(not msg.arenaForceRank and not msg.quickBattle and not msg.simulate
      and integer(msg.arenaOpponentUin) == selection.npcUin and msg.prepareStoreSceneType == ARENA,
      "本地对练的对手或布阵槽已失效")
    local identity = contextIdentity(context, selection, confirmation)
    local data = localData(current)
    local old = data.pending
    if old and old.originSession == session and old.networkSequence == head.sequence then
      assert(same(old.identity, identity) and same(old.request, msg), "备战重试与原请求不一致")
      local response = preflight({initData = old.initData, initMd5 = ""})
      confirmation.preparedSeqId = old.preparedSeqId
      return response
    end
    assert(not confirmation.preparedSeqId, "本次确认已使用，请重新选择并确认")
    local attack, cards, buildings, count = formation(msg, current, config(TEMPLATE, "BaseArenaLevel").arena_map_id,
      false, false)
    assert(count > 0, "本地对练需要至少一张已上阵卡牌")
    local uin = assert(integer(current.actor.uin), "玩家 UIN 无法无损编码")
    local seqId = assert(integer(current.nextBattleSeqId), "本地战斗序号无效")
    recordUid(slot, uin, seqId)
    local info, _, right, map = npc(selection.rank, current, true)
    local left = options.actorFields(current)
    left.uin, left.burstId, left.leaderCardId, left.burstOrderSetting = uin, BURST, attack.leaderCardId,
      copy(attack.burstOrderSetting)
    left.unitList = sortedUnits(attack.cardUid2Pos, function(uid, pos)
      assert(uid >= MIN_UNIT_UID, "该卡牌 UID 无法用于原竞技单位")
      return options.buildUnit(cards[uid], pos, current, left)
    end)
    for _, unit in ipairs(sortedUnits(attack.buildUid2Pos, function(uid, pos)
      assert(uid >= MIN_UNIT_UID, "该建筑 UID 无法用于原竞技单位")
      return {uid = uid, uin = uin, id = buildings[uid].id, pos = pos}
    end)) do left.unitList[#left.unitList + 1] = unit end
    local initData = {seqId = seqId, stageId = selection.rank, sceneType = ARENA, mapId = map, limitFrame = 5400,
      enemyUin = info.uin, actorLeft = left, actorRight = right, neutral = {uin = 0, unitList = {}},
      randomSeeds = options.randomSeeds(seqId)}
    local response = preflight({initData = initData, initMd5 = ""})
    data.attack, current.localArena = attack, data
    data.pending = {identity = identity, preparedSeqId = seqId, originSession = session, request = copy(msg),
      initData = initData, networkSequence = head.sequence}
    current.nextBattleSeqId = seqId + 1
    store.save(current)
    confirmation.preparedSeqId = seqId
    return response
  end

  local function transactionKey(seq)
    return "arena:" .. slot .. ":" .. tostring(seq)
  end

  local function recordFor(current, battleUid)
    local records = localData(current).records
    assert(type(records) == "table", "本地对练战报不存在或战报索引损坏")
    local record = records[tostring(battleUid)] or records[battleUid]
    assert(type(record) == "table" and record.battleUid == battleUid and record.slot == slot
      and record.uin == integer(current.actor.uin) and record.sceneType == ARENA and type(record.win) == "boolean"
      and math.type(record.battleSeqId) == "integer"
      and recordUid(slot, record.uin, record.battleSeqId) == battleUid, "本地对练战报不存在或不属于当前槽")
    local receipts = current.processed_transactions
    local receipt = type(receipts) == "table" and receipts[transactionKey(record.battleSeqId)]
    local ref = type(receipt) == "table" and receipt.result
    local identity = type(ref) == "table" and ref.identity
    local rank = npcRank(record.targetId)
    assert(type(identity) == "table" and ref.battleUid == battleUid and ref.win == record.win
      and identity.npcUin == record.targetId and identity.matchVersion == record.matchVersion
      and rank and rank == record.stageId and identity.rank == record.stageId
      and identity.slot == slot and identity.originSession == record.originSession
      and integer(record.stamp) and type(record.opponent) == "table" and record.opponent.uin == record.targetId,
      "本地对练战报索引损坏")
    return record, ref
  end

  function arena.claim_challenge(msg, context)
    local current = profile()
    local selection = target(context, assert(integer(msg.stageId)), current)
    local confirmation = assert(context.confirmation, "没有本次已确认的本地对练预约")
    local seq = integer(msg.seqId)
    assert(seq and seq == confirmation.preparedSeqId and msg.sceneType == ARENA and msg.win == false
      and not msg.abort and msg.battleData and msg.battleData.initData, "本地对练请求与预约不一致")
    local identity = contextIdentity(context, selection, confirmation)
    local key = transactionKey(seq)
    local receipt = current.processed_transactions and current.processed_transactions[key]
    if receipt then
      local record, ref = recordFor(current, receipt.result.battleUid)
      assert(same(ref.identity, identity) and record.battleSeqId == seq, "本地对练回执不属于本次预约")
      return {identity = identity, preparedSeqId = seq, record = record, bytes = unpackHex(record)}
    end
    local pending = localData(current).pending
    assert(pending and pending.preparedSeqId == seq and same(pending.identity, identity), "本地对练预约已过期")
    return pending
  end

  function arena.ensure_current(claim, context)
    local current = profile()
    local selection = target(context, claim.identity.rank, current)
    local confirmation = assert(context.confirmation, "本地对练确认已失效")
    assert(confirmation.preparedSeqId == claim.preparedSeqId and
      same(contextIdentity(context, selection, confirmation), claim.identity), "本地对练预约已失效")
    return current
  end

  function arena.record_metadata(claim, context, win)
    local current = arena.ensure_current(claim, context)
    local uin = assert(integer(current.actor.uin))
    local id = recordUid(slot, uin, claim.preparedSeqId)
    return {battleUid = id, uin = uin, targetId = claim.identity.npcUin, sceneType = ARENA, win = win,
      stamp = options.now(), battleSeqId = claim.preparedSeqId}
  end

  function arena.commit_challenge(claim, context, metadata, bytes)
    arena.ensure_current(claim, context)
    local hex = pack(bytes)
    return store.settle_once(transactionKey(claim.preparedSeqId), function(current)
      local data = localData(current)
      local pending = data.pending
      assert(current.transactionSession == session and integer(current.actor.uin) == metadata.uin
        and metadata.battleSeqId == claim.preparedSeqId and sameReservation(pending, claim),
        "本地对练提交时预约已变更")
      local opponent = npc(claim.identity.rank, current)
      data.records = data.records or {}
      data.recordOrder = data.recordOrder or {}
      local id = tostring(metadata.battleUid)
      assert(not data.records[id], "本地对练记录 ID 已存在")
      local record = {battleUid = metadata.battleUid, uin = metadata.uin, targetId = metadata.targetId,
        sceneType = ARENA, win = metadata.win, stamp = metadata.stamp, battleSeqId = metadata.battleSeqId,
        opponent = opponent, stageId = claim.identity.rank, matchVersion = claim.identity.matchVersion,
        slot = slot, originSession = session, schemaVersion = 1, bytesEncoding = "hex", byteLength = #bytes,
        storedData = hex, checksum = checksum(bytes)}
      data.records[id], data.recordOrder[#data.recordOrder + 1] = record, record.battleUid
      data.pending = nil
      current.localArena = data
      return {battleUid = record.battleUid, win = record.win, identity = copy(claim.identity)}
    end)
  end

  function arena.handlers.ArenaGetRecordReq(_, _, validate, diagnose)
    local current = profile()
    local data = localData(current)
    local order = data.recordOrder
    local records, indices, seen = {}, {}, {}
    local damaged = false
    local function invalid(index, uid, reason)
      damaged = true
      diagnose(index, uid, reason)
    end
    if order == nil then order = {} end
    if type(order) ~= "table" then
      invalid("recordOrder", order, "战报索引不是列表")
      order = {}
    end
    for index, uid in pairs(order) do
      if math.type(index) == "integer" and index >= 1 then
        indices[#indices + 1] = index
      else
        invalid(index, uid, "战报索引位置无效")
      end
    end
    table.sort(indices)
    if #indices == 0 and data.records ~= nil and (type(data.records) ~= "table" or next(data.records)) then
      invalid("recordOrder", nil, "已有战报缺少对应列表索引")
    end
    local previous = 0
    for _, index in ipairs(indices) do
      if index > previous + 1 then invalid(previous + 1, nil, "战报索引位置缺失") end
      previous = index
      local uid = integer(order[index])
      local ok, entry = pcall(function()
        assert(uid, "战报索引 ID 无效")
        assert(not seen[uid], "战报索引重复")
        seen[uid] = true
        local record = recordFor(current, uid)
        local row = {opponent = record.opponent, isWin = record.win,
          battleUid = record.battleUid, stamp = record.stamp, isDefend = false}
        validate(record, unpackHex(record), row)
        return row
      end)
      if ok then records[#records + 1] = entry
      else invalid(index, order[index], entry) end
    end
    assert(#records > 0 or not damaged, "本地对练战报索引或载荷损坏，没有可读取的战报")
    -- Read physical index order first so a later duplicate cannot move an older record.
    for index = 1, #records // 2 do
      local opposite = #records - index + 1
      records[index], records[opposite] = records[opposite], records[index]
    end
    return {records = records}
  end

  function arena.read_record(battleUid)
    local record = recordFor(profile(), assert(integer(battleUid), "本地对练战报 ID 无效"))
    return record, unpackHex(record)
  end

  return arena
end

return Arena
