local support = require("OfflineBattleSupport")
local copy, integer, same, equivalent = support.copy, support.integer, support.same, support.equivalent
local WorldBoss = {SCENE = 34, LABEL = "冻结期次 · 本地模拟", DEFERRED = "原每日奖励资格与领取规则待核对"}
local SCENE, FIRST_ROW, LAST_PHASE = WorldBoss.SCENE, 50700000, 9
local FIGHT, SEED_COUNT = 2, 4096

local function bounded(value, low, high)
  return math.type(value) == "integer" and value >= low and value <= high
end

local function list(value, label)
  assert(type(value) == "table", "本地战报缺少" .. label)
  local count = 0
  for key in pairs(value) do
    assert(bounded(key, 1, #value), "本地战报数组无效")
    count = count + 1
  end
  assert(count == #value, "本地战报数组有缺项")
  return value
end

local function finite(value)
  if type(value) == "number" then
    assert(value == value and value ~= math.huge and value ~= -math.huge, "本地战报数值无效")
  elseif type(value) == "table" then
    for _, field in pairs(value) do finite(field) end
  end
end

local function checkReport(data, init, monsters)
  assert(type(data) == "table" and type(data.initData) == "table"
    and equivalent(data.initData, init) and #data.initData.randomSeeds == SEED_COUNT,
    "世界 BOSS 战报与冻结备战不一致")
  assert(bounded(data.totalDamage, 0, 0x7fffffff) and bounded(data.totalFrame, 1, init.limitFrame + 1)
    and bounded(data.killMobCount or 0, 0, 0x7fffffff), "世界 BOSS 伤害或战斗帧数无效")
  finite(data)

  local initial, expectedRight, rightTotal = {}, {}, 0
  for _, unit in ipairs(init.actorLeft.unitList) do initial[unit.uid] = unit end
  for _, id in ipairs(monsters.monster_list) do
    expectedRight[id] = (expectedRight[id] or 0) + 1
    rightTotal = rightTotal + 1
  end
  local sides, stateIds = {data.teamState1, data.teamState2}, {}
  for camp = 1, 2 do
    local team = sides[camp]
    assert(type(team) == "table" and team.uin == (camp == 1 and init.actorLeft.uin or 0), "世界 BOSS 战报双方身份无效")
    local states = list(team.cardStates, "末态")
    assert(#states == (camp == 1 and #init.actorLeft.unitList or rightTotal), "世界 BOSS 战报末态不完整")
    for _, unit in ipairs(states) do
      assert(bounded(unit.uid, 1, math.maxinteger) and not stateIds[unit.uid] and bounded(unit.hp, 0, math.maxinteger)
        and bounded(unit.maxHp, 1, math.maxinteger), "世界 BOSS 战报单位末态无效")
      if camp == 1 then
        assert(initial[unit.uid] and initial[unit.uid].id == unit.id, "世界 BOSS 战报我方单位无效")
      else
        assert(not initial[unit.uid] and (expectedRight[unit.id] or 0) > 0, "世界 BOSS 战报原魔物无效")
        expectedRight[unit.id] = expectedRight[unit.id] - 1
      end
      stateIds[unit.uid] = {camp = camp, id = unit.id}
    end
  end
  local damage, axis = list(data.unitDamage, "单位伤害"), list(data.unitRecords, "时间轴")
  assert(#damage > 0 and #axis > 0, "世界 BOSS 战报统计或时间轴不完整")
  for _, rows in ipairs({damage, axis}) do
    local seen = {}
    for _, row in ipairs(rows) do
      assert(bounded(row.uid, 1, math.maxinteger) and bounded(row.camp, 1, 2) and not seen[row.uid]
        and type(row.unitInfo) == "table" and bounded(row.unitInfo.id, 1, 0x7fffffff), "世界 BOSS 战报统计单位无效")
      local known = stateIds[row.uid]
      assert(not known or row.camp == known.camp and (rows == axis or row.unitInfo.id == known.id),
        "世界 BOSS 战报统计与末态不一致")
      seen[row.uid] = true
      if rows == axis then
        for _, skill in ipairs(list(row.skillInfos or {}, "单位技能")) do
          assert(bounded(skill.id, 1, 0x7fffffff) and bounded(skill.frame or 0, 0, data.totalFrame + 1),
            "世界 BOSS 战报时间轴技能无效")
        end
      else
        for _, value in ipairs({row.damage or 0, row.damaged or 0, row.treat or 0, row.treated or 0}) do
          assert(math.type(value) == "integer", "世界 BOSS 战报单位伤害无效")
        end
      end
    end
  end
  for _, key in ipairs({"skillInfos", "manuallySkillInfos", "manuallySkillDamage"}) do
    list(data[key] or {}, key)
  end
end

function WorldBoss.new(options)
  local store, slot, session, getConfig = options.store, options.slot, options.session, options.config
  local boss = {}
  local prepared, abandoned = {}, nil

  local function config(id, name)
    return assert(getConfig(id, name), "世界 BOSS 缺少原配置 " .. name .. " " .. tostring(id))
  end

  local function profile()
    local current = assert(store.load(), "世界 BOSS 存档不可用")
    assert(current.transactionSession == session, "世界 BOSS 会话已结束")
    return current, current.localWorldBoss or {}
  end

  local function phaseOf(data)
    local phase = data.phase or 1
    assert(bounded(phase, 1, LAST_PHASE), "本地世界 BOSS 期次损坏")
    return phase
  end

  local function stageFor(phase)
    local row = config(FIRST_ROW + phase, "BaseWorldBoss")
    local chapter = config(row.chapter_id, "BaseChapter")
    local stage = config(chapter.stages[1], "BaseStage")
    assert(row.phase == phase and stage.chapter_id == row.chapter_id and stage.chapter_type == SCENE
      and stage.map_id == 10710 and stage.limit_frame == 5400 and #stage.monster_group_list == 1,
      "世界 BOSS 原期次或关卡不一致")
    return row, stage
  end

  function boss.selection()
    local _, data = profile()
    return phaseOf(data), data.viewVersion or 0
  end

  function boss.select(phase)
    assert(bounded(phase, 1, LAST_PHASE), "冻结期次须为 1 至 9")
    stageFor(phase)
    local current, data = profile()
    if phase == phaseOf(data) then return false end
    data.phase, data.viewVersion, data.pending = phase, (data.viewVersion or 0) + 1, nil
    current.localWorldBoss = data
    store.save(current)
    return true
  end

  local function bestFor(data)
    return (data.best or {})[tostring(phaseOf(data))]
  end

  local function schedule(data)
    local phase = phaseOf(data)
    return {seasonId = FIRST_ROW + phase, phase = phase, state = FIGHT, startStamp = 0, endStamp = 0, settle = 0}
  end

  function boss.schedule()
    local _, data = profile()
    return {schedule = schedule(data)}
  end

  function boss.info()
    local current, data = profile()
    local projection = schedule(data)
    local best = bestFor(data)
    return {schedule = projection,
      Info = {uin = current.actor.uin, seasonId = projection.seasonId, leftDailyRewardCnt = 0,
        fetchedDailyRewardCnt = 0, dailyResetStamp = 0, formation = best and best.formation}}
  end

  function boss.rank(startIndex)
    assert(bounded(startIndex, 0, 0x7fffffff), "本地成绩起始位置无效")
    local current, data = profile()
    local best, actor = bestFor(data), current.actor
    local result = {startIndex = startIndex, totalRank = best and 1 or 0, schedule = schedule(data), rankList = {}}
    if startIndex == 0 then
      result.rank, result.rankRatio, result.damage = 0, 0, best and best.formation.damage or 0
      if best then
        result.rankList[1] = {rank = 1, uin = actor.uin, name = actor.name, level = actor.level,
          actorHead = actor.actorHead or {}, damage = result.damage}
      end
    end
    return result
  end

  local function checkRequest(msg, stage)
    assert(msg.sceneType == SCENE and msg.prepareStoreSceneType == SCENE and msg.stageId == stage.id
      and (msg.quickBattle == nil or msg.quickBattle == false) and not msg.simulate
      and (not msg.extData or msg.extData == "") and (not msg.guildWarCompensateUid or msg.guildWarCompensateUid == 0)
      and (not msg.specialArray or not next(msg.specialArray)) and not msg.guildWarData
      and (not msg.arenaOpponentUin or msg.arenaOpponentUin == 0) and not msg.arenaForceRank,
      "世界 BOSS 备战场景、关卡或期次已失效")
  end

  local function formation(input, current, stage, cleanup)
    return support.formation(input, current, {config = config, getConfig = getConfig, now = options.now,
      map = config(stage.map_id, "BaseMap"), label = "世界 BOSS", buildingAllowed = function(building)
        local arena = current.arenaInfo
        assert(not building.use_rank or arena and arena.historyHighRank and arena.historyHighRank > 0
          and arena.historyHighRank <= building.use_rank, "该建筑需要原解锁记录")
      end,
    }, cleanup)
  end

  function boss.formation(msg)
    local current, data = profile()
    local _, stage = stageFor(phaseOf(data))
    checkRequest(msg, stage)
    local info = formation(data.attack or {}, current, stage, true)
    info.uid, info.uin, info.sceneType, info.stageId = SCENE, current.actor.uin, SCENE, stage.id
    return {info = info, quickBattle = false}
  end

  function boss.save_formation(msg, preflight)
    local current, data = profile()
    local _, stage = stageFor(phaseOf(data))
    local attack = formation(msg, current, stage)
    local response = preflight({})
    if not same(data.attack, attack) then
      data.attack, current.localWorldBoss = attack, data
      store.save(current)
    end
    return response
  end

  local function snapshot(left, cards)
    local result = {}
    for _, unit in ipairs(left.unitList) do
      if cards[unit.uid] then
        result[#result + 1] = {cardUid = unit.uid, uin = unit.uin, cardId = unit.id, level = unit.level,
          quality = unit.quality, grade = unit.grade, fashionId = unit.fashionId, position = unit.pos}
      end
    end
    return result
  end

  local function prepareResponse(pending)
    return {initData = pending.initData, initMd5 = pending.initMd5}
  end

  local function receiptKey(seq)
    return "worldBoss:" .. slot .. ":" .. tostring(seq)
  end

  function boss.prepare(msg, networkSequence, view, preflight)
    local current, data = profile()
    local phase = phaseOf(data)
    local row, stage = stageFor(phase)
    checkRequest(msg, stage)
    assert(bounded(networkSequence, 0, 0xffffffff), "世界 BOSS 请求序号无效")
    local identity = {slot = slot, session = session, phase = phase, viewVersion = data.viewVersion or 0,
      view = view, uin = integer(current.actor.uin), stageId = stage.id}
    local old = prepared[networkSequence]
    local pending = data.pending
    if not old and pending and pending.networkSequence == networkSequence and pending.identity.session == session then
      old = pending
    end
    if old then
      assert(same(old.identity, identity) and equivalent(old.request, msg), "世界 BOSS 备战重送与原请求冲突")
      local stillPending = pending and old.initData.seqId == pending.initData.seqId
      return preflight(prepareResponse(old)), old.initData.seqId, not stillPending or abandoned == old.initData.seqId
    end
    local seq = assert(integer(current.nextBattleSeqId), "世界 BOSS 备战序号无效")
    assert(seq > 0 and seq < math.maxinteger and identity.uin and identity.uin > 0, "世界 BOSS 身份或备战序号无效")
    local attack, cards, buildings, count = formation(msg, current, stage)
    assert(count > 0, "世界 BOSS 需要至少一张已上阵卡牌")
    local left = options.actorFields(current)
    left.uin, left.leaderCardId, left.burstOrderSetting, left.burstId, left.unitList =
      identity.uin, attack.leaderCardId, attack.burstOrderSetting, config(1001, "BaseBurst").id, {}
    local function append(positions, create)
      for uid, pos in pairs(positions) do
        -- Automatic battle entities start at 10001 and summons add 100000.
        assert(uid > 0x7fffffff, "自有单位 UID 与原棋格或自动生成区冲突")
        local unit = create(uid, pos)
        unit.uid, unit.uin = uid, identity.uin
        left.unitList[#left.unitList + 1] = unit
      end
    end
    append(attack.cardUid2Pos, function(uid, pos) return options.buildUnit(cards[uid], pos, current, left) end)
    append(attack.buildUid2Pos, function(uid, pos) return {id = buildings[uid].id, pos = pos} end)
    table.sort(left.unitList, function(a, b) return a.pos < b.pos end)
    local init = {seqId = seq, sceneType = SCENE, stageId = stage.id, mapId = stage.map_id, extData = tostring(row.id),
      limitFrame = stage.limit_frame, quickBattle = false, randomSeeds = options.randomSeeds(seq), actorLeft = left,
      actorRight = {uin = 0, monsterGroupId = stage.monster_group_list[1], unitList = {}},
      neutral = {uin = 0, unitList = {}}}
    assert(#init.randomSeeds == SEED_COUNT, "世界 BOSS 种子数无效")
    -- The frozen client accepts an empty initMd5 and does not send it back on its normal live path.
    pending = {identity = identity, networkSequence = networkSequence, request = copy(msg), initData = init,
      initMd5 = "", cards = snapshot(left, cards)}
    local response = preflight(prepareResponse(pending))
    data.attack, data.pending, current.localWorldBoss, current.nextBattleSeqId = attack, pending, data, seq + 1
    local ok, failure = pcall(store.save, current)
    if not ok then
      local _, recovered = profile()
      assert(same(recovered.pending, pending), failure)
    end
    prepared[networkSequence] = pending
    return response, seq, false
  end

  local function validateResult(msg, init, codec)
    local monsters = config(init.actorRight.monsterGroupId, "BaseMonsterGroup")
    checkReport(msg.battleData, init, monsters)
    local costTime = math.ceil(msg.battleData.totalFrame / 30)
    assert(msg.costTime == costTime and type(msg.clientVersion or "") == "string"
      and (msg.initMd5 == nil or msg.initMd5 == ""), "世界 BOSS 战报耗时、版本或备战摘要无效")
    local bytes, roundtrip = support.checked_encode(codec, "BattleCompleteData", msg.battleData, false, "世界 BOSS")
    checkReport(roundtrip, init, monsters)
    return bytes, roundtrip
  end

  local function verifiedRecord(current, data, key, msg, codec)
    local receipt = current.processed_transactions and current.processed_transactions[key]
    local record = (data.records or {})[tostring(msg.seqId)]
    if not receipt and not record then return end
    assert(type(record) == "table" and receipt and receipt.result and receipt.result.seqId == msg.seqId
      and receipt.result.checksum == record.checksum and record.identity.slot == slot
      and record.identity.uin == integer(current.actor.uin) and record.identity.stageId == msg.stageId
      and record.win == msg.win and record.costTime == msg.costTime and record.clientVersion == (msg.clientVersion or "")
      and not msg.abort, "世界 BOSS 结算回执与本次战报冲突")
    local stored = support.unpack_hex(record, "世界 BOSS ")
    local saved = codec.decode("BattleCompleteData", stored)
    local row, stage = stageFor(record.identity.phase)
    local init = saved and saved.initData
    assert(init and init.seqId == msg.seqId and init.sceneType == SCENE and init.stageId == stage.id
      and init.mapId == stage.map_id and init.limitFrame == stage.limit_frame and init.extData == tostring(row.id)
      and init.actorLeft.uin == record.identity.uin and init.actorRight.uin == 0
      and init.actorRight.monsterGroupId == stage.monster_group_list[1], "世界 BOSS 战报索引损坏")
    local bytes = validateResult(msg, init, codec)
    assert(bytes == stored, "世界 BOSS 结算重送战报与原回执冲突")
    return saved, record
  end

  local function challengeResponse(msg, battleData)
    return {stageId = msg.stageId, sceneType = SCENE, win = msg.win, battleData = battleData,
      FirstItemDrops = {}, itemDrops = {}, activityDrops = {}}
  end

  function boss.settle(msg, preflight, codec, liveSequence)
    local current, data = profile()
    local seq = msg.seqId
    assert(bounded(seq, 1, math.maxinteger) and msg.sceneType == SCENE
      and (msg.win == nil or type(msg.win) == "boolean")
      and (msg.abort == nil or type(msg.abort) == "boolean"), "世界 BOSS 战报身份无效")
    if msg.win == nil then
      msg = copy(msg)
      msg.win = false
    end
    local key = receiptKey(seq)
    local saved = verifiedRecord(current, data, key, msg, codec)
    if saved then return preflight(challengeResponse(msg, saved)), true end
    local pending = data.pending
    local origin = pending and pending.identity
    assert(origin and origin.slot == slot and origin.session == session and origin.phase == phaseOf(data)
      and origin.viewVersion == (data.viewVersion or 0) and origin.uin == integer(current.actor.uin)
      and origin.stageId == msg.stageId and pending.initData.seqId == seq and liveSequence == seq and abandoned ~= seq,
      "世界 BOSS 备战已过期或不属于当前存档")
    if msg.abort then
      assert(msg.battleData and equivalent(msg.battleData.initData, pending.initData),
        "世界 BOSS 退出与原备战不一致")
      abandoned = seq
      return nil, false, "原中途退出的奖励和成绩资格待核对"
    end
    local bytes, decoded = validateResult(msg, pending.initData, codec)
    local response = preflight(challengeResponse(msg, decoded))
    local checksum = support.checksum(bytes)
    local ok, applied = pcall(store.settle_once, key, function(latest)
      local state = latest.localWorldBoss
      assert(state and same(state.pending, pending) and latest.transactionSession == session,
        "世界 BOSS 提交时备战已失效")
      state.records, state.best = state.records or {}, state.best or {}
      local id = tostring(seq)
      assert(not state.records[id], "世界 BOSS 结算记录已存在")
      state.records[id] = {identity = copy(origin), win = msg.win, costTime = msg.costTime,
        clientVersion = msg.clientVersion or "", schemaVersion = 1, bytesEncoding = "hex", byteLength = #bytes,
        storedData = support.pack(bytes), checksum = checksum}
      local best = bestFor(state)
      if not best or decoded.totalDamage > best.formation.damage then
        state.best[tostring(origin.phase)] = {seqId = seq,
          formation = {battleTime = msg.costTime, damage = decoded.totalDamage, cardInfoList = copy(pending.cards)}}
      end
      state.pending = nil
      return {seqId = seq, checksum = checksum}
    end)
    if not ok or not applied then
      local latest, state = profile()
      local recovered = verifiedRecord(latest, state, key, msg, codec)
      assert(recovered, ok and "世界 BOSS 战报未提交" or applied)
    end
    return response, false, nil, #bytes
  end

  return boss
end

return WorldBoss
