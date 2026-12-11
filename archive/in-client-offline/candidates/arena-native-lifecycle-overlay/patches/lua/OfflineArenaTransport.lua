local Transport = {}
local SCENE = 5
local REFUSAL = -1000
local DEFERRED = "原竞技计次、排位与运营规则待核对"
-- The normal retry chain runs at 5, 8, 11 seconds and offers reconnect at 14.
-- Reserve the final interval for clearing our own waiter even on a long fight.
local DEADLINE = 11
local STEP_BUDGET = {maxSteps = 32, maxSeconds = 0.01}
local explicitArena = {
  ArenaGetMatchReq = true, ArenaGetOpponentFormationReq = true, ArenaGetTopRankReq = true,
  ArenaGetRecordReq = true, ArenaResetFightNumReq = true, ArenaRefreshFightCDReq = true,
  ArenaGetRankRewardReq = true, ArenaFightReq = true, ArenaSwitchRankReq = true,
  ArenaUpdateActorMirrorReq = true, ArenaSaveBattleRecordReq = true,
}
local RANK_ONLY = {ArenaResetFightNumReq = true, ArenaRefreshFightCDReq = true, ArenaGetRankRewardReq = true}

local function default(value)
  if value == nil or value == false or value == "" or value == 0 then return true end
  if type(value) ~= "table" then return false end
  for key, field in pairs(value) do
    if type(key) == "number" or not default(field) then return false end
  end
  return true
end

local function equivalent(left, right)
  if left == nil then return default(right) end
  if right == nil then return default(left) end
  if type(left) ~= "table" or type(right) ~= "table" then return left == right end
  for key, value in pairs(left) do
    if not equivalent(value, right[key]) then return false end
  end
  for key, value in pairs(right) do
    if left[key] == nil and not default(value) then return false end
  end
  return true
end

local function requireInteger(value, label)
  assert(math.type(value) == "integer", "竞技战报字段无效：" .. label)
end

local function checkTeam(team, input)
  assert(team and input and type(input.unitList) == "table" and team.uin == input.uin
    and type(team.cardStates) == "table", "竞技战报双方身份或状态缺失")
  requireInteger(input.uin, "UIN")
  local initial, present = {}, {}
  for _, unit in ipairs(input.unitList) do
    requireInteger(unit.uid, "初始单位 UID")
    assert(unit.uin == input.uin and not initial[unit.uid], "竞技战报单位身份不一致")
    initial[unit.uid] = unit
  end
  for _, unit in ipairs(team.cardStates) do
    requireInteger(unit.uid, "单位状态 UID")
    assert(initial[unit.uid] and initial[unit.uid].id == unit.id and not present[unit.uid],
      "竞技战报单位状态不一致")
    present[unit.uid] = true
  end
  return initial
end

local function checkRecord(data, metadata)
  local input = assert(data and data.initData, "竞技战报缺少初始编队")
  assert(input.sceneType == SCENE and input.seqId == metadata.battleSeqId and input.stageId == metadata.stageId
    and input.enemyUin == metadata.targetId and input.actorLeft.uin == metadata.uin
    and input.actorRight.uin == metadata.targetId and #input.randomSeeds > 0,
    "竞技战报和保存的索引不一致")
  local left, right = checkTeam(data.teamState1, input.actorLeft), checkTeam(data.teamState2, input.actorRight)
  assert(next(left) and next(right), "竞技战报缺少初始单位")
  requireInteger(data.totalFrame, "帧数")
  assert(data.totalFrame > 0 and data.totalFrame <= input.limitFrame + 1 and type(data.unitDamage) == "table"
    and #data.unitDamage > 0 and type(data.skillInfos) == "table" and type(data.unitRecords) == "table"
    and #data.unitRecords > 0,
    "竞技战报统计或时间轴不完整")
  for _, list in ipairs({data.unitDamage, data.unitRecords}) do
    for _, row in ipairs(list) do
      requireInteger(row.uid, "统计单位 UID")
      local unit = left[row.uid] or right[row.uid]
      if unit then
        assert(row.camp == (left[row.uid] and 1 or 2) and row.unitInfo
          and (list ~= data.unitDamage or row.unitInfo.id == unit.id),
          "竞技战报统计单位不一致")
      end
    end
  end
end

function Transport.new(options)
  local arena, ui, net, codec, proto = options.arena, options.ui, options.net, options.pb, options.proto
  local send = {}
  local active, solver
  local viewRequests = setmetatable({}, {__mode = "k"})

  function send.handles(name, msg)
    if name == "PrepareBattleReq" or name == "ChallengeStageReq" then return msg.sceneType == SCENE end
    if name == "GetStagePrepareInfoReq" then return msg.sceneType == SCENE or msg.prepareStoreSceneType == SCENE end
    if name == "SaveStagePrepareInfoReq" then return msg.prepareStoreSceneType == SCENE end
    if name == "ArenaGetAllDefenseReq" then return not msg.formationType or msg.formationType == 0 end
    if name == "ArenaSetDefenseReq" then return not msg.defenseFormation or not msg.defenseFormation.formationType
      or msg.defenseFormation.formationType == 0 end
    if name == "GetOtherDetailInfoReq" or name == "GetOtherCardInfoReq" then
      return arena.npc_rank(msg.targetUin) ~= nil
    end
    if name == "ArenaGetAllReq" then return ui.scope() ~= nil end
    if name == "GetBattleRecordReq" then return ui.record_open() end
    return explicitArena[name] == true
  end

  local function response(name)
    local id = proto.MsgIdByName[name] + 100000
    return id, assert(proto.MsgNameByID[id], "竞技响应消息未注册")
  end

  local function checkedEncode(name, body, allowEmpty)
    local bytes = codec.encode(name, body)
    assert(type(bytes) == "string" and (allowEmpty or #bytes > 0), "竞技协议编码失败：" .. name)
    local roundtrip = codec.decode(name, bytes)
    assert(type(roundtrip) == "table" and equivalent(body, roundtrip), "竞技协议往返不一致：" .. name)
    return bytes, roundtrip
  end

  local function envelope(id, sequence, retCode, bytes)
    return checkedEncode("Msg", {head = {cmd = id, sequence = sequence, retCode = retCode}, body = bytes})
  end

  local function reply(name, head, body)
    local id, responseName = response(name)
    local bytes = checkedEncode(responseName, body, true)
    return envelope(id, head.sequence, 0, bytes)
  end

  local function hasWaiter(name, sequence)
    for _, row in ipairs(options.waiter().waitMsgTable) do
      if row.sequence == sequence and row.sendMsgName == name then return row end
    end
    return false
  end

  local function release(name, sequence)
    if hasWaiter(name, sequence) then
      options.waiter().ReceiveMsg(response(name), sequence, REFUSAL)
    end
  end
  send.release = release

  local function warn(reason)
    options.trace("arenaUnavailable", reason)
    options.warn(reason)
  end

  local function refuse(name, sequence, reason)
    release(name, sequence)
    warn(reason)
  end

  local function resultRecord(claim, context, result)
    assert(type(result) == "table" and type(result.win) == "boolean" and result.seqId == claim.preparedSeqId
      and result.stageId == claim.identity.rank and result.sceneType == SCENE, "原竞技计算没有产生完整结果")
    local data = result.battleData
    assert(data and equivalent(data.initData, claim.initData), "原竞技结果与冻结布阵不一致")
    local record = arena.record_metadata(claim, context, result.win)
    record.stageId = result.stageId
    checkRecord(data, record)
    local bytes, roundtrip = checkedEncode("BattleCompleteData", data)
    checkRecord(roundtrip, record)
    return record, bytes, roundtrip
  end

  local function wireRecord(record, bytes)
    return {battleUid = record.battleUid, uin = record.uin, targetId = record.targetId, sceneType = record.sceneType,
      win = record.win, stamp = record.stamp, data = bytes, battleSeqId = record.battleSeqId}
  end

  local function decodedRecord(record, bytes)
    local data = codec.decode("BattleCompleteData", bytes)
    checkRecord(data, record)
    return data
  end

  local function readRecord(record, bytes)
    return wireRecord(record, bytes), decodedRecord(record, bytes)
  end

  local function validateRecordRow(record, bytes, row)
    decodedRecord(record, bytes)
    checkedEncode("ArenaBattleRecord", row)
  end

  local function traceInvalidRecord(index, uid, reason)
    options.trace("arenaRecordInvalid", ("index=%q battleUid=%q reason=%q")
      :format(tostring(index), tostring(uid), tostring(reason)))
  end

  local function challengeResponse(record, data)
    return {stageId = data.initData.stageId, sceneType = SCENE, win = record.win, battleData = data,
      FirstItemDrops = {}, itemDrops = {}, activityDrops = {}}
  end

  local challenge = "ChallengeStageReq"
  local update
  local function detach(job)
    if active == job then
      active = nil
      options.updates().RemoveUpdateHandler(update)
    end
  end

  local function stop(job, reason, notify)
    detach(job)
    if job.task then job.task.cancel(reason) end
    for _, sequence in ipairs(job.waiters) do release(challenge, sequence) end
    if notify then warn(reason) end
  end

  function send.cancel(reason)
    if active then stop(active, reason, false) end
  end

  local function eligible(job)
    for _, sequence in ipairs(job.waiters) do
      if hasWaiter(challenge, sequence) then return sequence end
    end
  end

  local function publish(job, sequence, bytes)
    local id = response(challenge)
    for _, wanted in ipairs(job.waiters) do
      if wanted ~= sequence then release(challenge, wanted) end
    end
    if not ui.current(job.context, job.choice, job.confirmation) or job.confirmation.delivered
        or not ui.formation_open(job.confirmation) or not hasWaiter(challenge, sequence) then
      release(challenge, sequence)
      return
    end
    local current, reason = pcall(arena.ensure_current, job.claim, job.context)
    if not current then
      refuse(challenge, sequence, tostring(reason))
      return
    end
    local ok, detail = pcall(net.LuaMsgDispatcher, id, bytes)
    -- A consumed waiter may already have entered the original battle listener.
    if not hasWaiter(challenge, sequence) then job.confirmation.delivered = true end
    if not ok then
      release(challenge, sequence)
      warn("本地对练战果已保存，原播放未完成：" .. tostring(detail))
    end
  end

  local function schedulePublish(job, sequence, bytes)
    options.defer(function() publish(job, sequence, bytes) end)
  end

  update = function()
    local job = active
    if not job then return end
    local context = job.context
    if not ui.current(context, job.choice, job.confirmation) or not ui.formation_open(job.confirmation) then
      stop(job, "本地对练窗口已离开", false)
      return
    end
    local sequence = eligible(job)
    if not sequence then
      stop(job, "本地对练等待已失效", false)
      return
    end
    if options.clock() - job.created >= DEADLINE then
      stop(job, "本地对练计算超时，请重新选择对手", true)
      return
    end
    local ok, failure = pcall(function()
      job.profileRevision = arena.check_reservation(job.claim, job.profileRevision)
      if not job.task then
        solver = solver or options.new_solver()
        job.task = solver.start(job.claim.initData)
      end
      local state = job.task.step(STEP_BUDGET)
      if state.status == "pending" then return end
      assert(state.status == "complete", "本地对练计算失败：" .. tostring(state.error or state.status))
      local codecStart = options.clock()
      local record, recordBytes, data = resultRecord(job.claim, context, state.result)
      local bytes = reply(challenge, {sequence = sequence}, challengeResponse(record, data))
      reply("GetBattleRecordReq", {sequence = sequence}, {record = wireRecord(record, recordBytes)})
      local commitStart = options.clock()
      local ok, committed = pcall(arena.commit_challenge, job.claim, context, record, recordBytes)
      if not ok or not committed then
        -- A primary copy can succeed before the filesystem reports an error.
        -- Recovery trusts only the already committed, codec-verified payload.
        local recovered, actual, binary = pcall(arena.read_record, record.battleUid)
        assert(recovered and actual.battleSeqId == record.battleSeqId
          and binary == recordBytes, ok and "本地对练战果提交未完成" or committed)
        local restored, restoredData = readRecord(actual, binary)
        bytes = reply(challenge, {sequence = sequence}, challengeResponse(restored, restoredData))
      end
      local commitEnd = options.clock()
      options.trace("arenaResult", ("frame=%d bytes=%d init=%.6f load=%.6f maxStep=%.6f maxBatch=%.6f codec=%.6f save=%.6f wall=%.6f")
        :format(data.totalFrame, #recordBytes, state.stats.initSeconds, state.stats.loadSeconds,
          state.stats.maxStepSeconds, state.stats.maxBatchSeconds, commitStart - codecStart,
          commitEnd - commitStart, commitEnd - job.created))
      detach(job)
      schedulePublish(job, sequence, bytes)
    end)
    if not ok then stop(job, tostring(failure), true) end
  end

  local function enqueue(msg, head, context)
    local claim = arena.claim_challenge(msg, context)
    local data, record
    if claim.record then
      record, data = readRecord(claim.record, claim.bytes)
    end
    local init = data and data.initData or claim.initData
    assert(equivalent(init, msg.battleData.initData), "1503 初始化数据与本地对练预约不一致")
    assert(equivalent({initData = init}, msg.battleData), "1503 含有未授权的客户端战果")
    if context.confirmation.delivered then
      release(challenge, head.sequence)
      return
    end
    if record then
      local job = {context = context, choice = context.choice, confirmation = context.confirmation, claim = claim,
        waiters = {head.sequence}}
      local bytes = reply(challenge, head, challengeResponse(record, data))
      schedulePublish(job, head.sequence, bytes)
      return
    end
    if active then
      assert(active.context == context and active.confirmation == context.confirmation
        and active.claim.preparedSeqId == claim.preparedSeqId, "已有另一场本地对练正在准备")
      if not active.subscribed[head.sequence] then
        active.subscribed[head.sequence] = true
        active.waiters[#active.waiters + 1] = head.sequence
      end
      return
    end
    local job = {context = context, choice = context.choice, confirmation = context.confirmation,
      claim = claim, created = options.clock(), profileRevision = arena.check_reservation(claim),
      waiters = {head.sequence}, subscribed = {[head.sequence] = true}}
    active = job
    options.updates().AddUpdateHandler(update)
  end

  function send.handle(name, msg, head, encodeError)
    local waiter = hasWaiter(name, head.sequence)
    if not waiter then return end
    local request = viewRequests[waiter]
    if not request then
      local owner = ui.scope()
      request = {owner = owner, choice = owner and owner.choice, confirmation = owner and owner.confirmation,
        panel = ui.request_panel(name, msg)}
      viewRequests[waiter] = request
    end
    local context, choice, confirmation, panel = request.owner, request.choice, request.confirmation, request.panel
    local ok, failure = pcall(function()
      assert(not encodeError, "本地对练请求无法编码")
      assert(not RANK_ONLY[name], DEFERRED)
      assert(ui.current(context, choice, confirmation) and ui.panel_current(panel), "原本地对练窗口或资料已失效")
      if name == challenge then
        assert(confirmation and ui.formation_open(confirmation), "本地对练布阵已离开")
        enqueue(msg, head, context)
        return
      end
      local bytes
      if name == "PrepareBattleReq" then
        local began, encoded = options.clock()
        bytes = arena.prepare(msg, head, context, function(body)
          local responseBody = reply(name, head, body)
          encoded = options.clock()
          return responseBody
        end)
        options.trace("arenaPrepare", ("buildAndCodec=%.6f save=%.6f"):format(encoded - began, options.clock() - encoded))
      elseif name == "GetBattleRecordReq" then
        local saved, binary = arena.read_record(msg.battleUid)
        local record = readRecord(saved, binary)
        bytes = reply(name, head, {record = record})
      elseif name == "ArenaGetRecordReq" then
        local body = arena.handlers[name](msg, context, validateRecordRow, traceInvalidRecord)
        bytes = reply(name, head, body)
      else
        if name == "GetStagePrepareInfoReq" then
          assert(msg.sceneType == SCENE and msg.prepareStoreSceneType == SCENE, "竞技备战场景与布阵槽不一致")
        end
        local handler = assert(arena.handlers[name], DEFERRED)
        local body = handler(msg, context)
        bytes = reply(name, head, body)
      end
      local id = response(name)
      options.defer(function()
        if not hasWaiter(name, head.sequence) then return end
        if not ui.current(context, choice, confirmation) or not ui.panel_current(panel) then
          release(name, head.sequence)
          ui.fail_panel(name, panel)
          return
        end
        local delivered, detail = pcall(function()
          arena.check_session()
          ui.deliver(context, panel, name, function() net.LuaMsgDispatcher(id, bytes) end)
        end)
        if not delivered then
          refuse(name, head.sequence, tostring(detail))
          ui.fail_panel(name, panel)
        end
      end)
    end)
    if not ok then
      if name == challenge and active and active.context == context and active.subscribed[head.sequence] then
        warn(tostring(failure))
        return
      end
      options.defer(function()
        if hasWaiter(name, head.sequence) then
          refuse(name, head.sequence, tostring(failure))
          ui.fail_panel(name, panel)
        end
      end)
    end
  end

  return send
end

return Transport
