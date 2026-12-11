-- Host wire adapter for the integer, map and nested message fields used by these fixtures.
-- Field numbers/types come from the original Proto.Schema. The APK uses its native pb module.
local function wire_codec(schema)
  local fields = {}
  for name, body in schema:gmatch("message%s+(%w+)%s*%{(.-)%}") do
    local message = {}
    for line in body:gmatch("[^\n]+") do
      local spec, key, number = line:match("^%s*(.-)%s+([%w_]+)%s*=%s*(%d+)%s*;")
      if spec then
        local kind, subtype = spec:match("^map%s*<%s*(%w+)%s*,%s*(%w+)%s*>$")
        if kind then
          local entry = name .. "." .. key
          fields[entry] = {{name = "key", number = 1, kind = kind}, {name = "value", number = 2, kind = subtype}}
          table.insert(message, {name = key, number = tonumber(number), kind = entry, map = true})
        else
          local repeated = spec:match("^repeated%s+(%w+)$")
          table.insert(message, {name = key, number = tonumber(number), kind = repeated or spec, repeated = repeated ~= nil})
        end
      end
    end
    fields[name] = message
  end

  local function varint(value)
    local parts = {}
    while (value & ~0x7f) ~= 0 do
      parts[#parts + 1] = string.char((value & 0x7f) | 0x80)
      value = value >> 7
    end
    parts[#parts + 1] = string.char(value)
    return table.concat(parts)
  end
  local function read_varint(data, index)
    local value = 0
    for shift = 0, 63, 7 do
      local byte = assert(data:byte(index), "truncated protobuf varint")
      index = index + 1
      value = value | ((byte & 0x7f) << shift)
      if byte < 0x80 then return value, index end
    end
    error("invalid protobuf varint")
  end
  local integers = {int32 = true, int64 = true, uint32 = true, uint64 = true}
  local encode
  local function encode_field(field, value)
    local kind = field.kind
    if integers[kind] or kind == "bool" then
      if kind == "bool" then value = value and 1 or 0 end
      return varint(field.number << 3) .. varint(assert(math.tointeger(value), field.name))
    end
    local bytes = (kind == "bytes" or kind == "string") and value or encode(kind, value)
    return varint((field.number << 3) | 2) .. varint(#bytes) .. bytes
  end
  encode = function(name, value)
    local parts = {}
    for _, field in ipairs(assert(fields[name], name)) do
      local member = value[field.name]
      if field.map then
        for key, item in pairs(member or {}) do
          parts[#parts + 1] = encode_field(field, {key = key, value = item})
        end
      elseif field.repeated then
        for _, item in ipairs(member or {}) do parts[#parts + 1] = encode_field(field, item) end
      elseif member ~= nil then
        parts[#parts + 1] = encode_field(field, member)
      end
    end
    return table.concat(parts)
  end

  local function decode(name, data)
    assert(type(data) == "string", name .. " must cross a bytes boundary")
    local byNumber, result = {}, {}
    for _, field in ipairs(assert(fields[name], name)) do
      byNumber[field.number] = field
      if field.repeated or field.map then
        result[field.name] = {}
      elseif integers[field.kind] then
        result[field.name] = 0
      elseif field.kind == "bool" then
        result[field.name] = false
      end
    end
    local index = 1
    while index <= #data do
      local tag, value
      tag, index = read_varint(data, index)
      local field, wire = byNumber[tag >> 3], tag & 7
      if wire == 0 then
        value, index = read_varint(data, index)
        if field and field.kind == "bool" then value = value ~= 0 end
      elseif wire == 2 then
        local size
        size, index = read_varint(data, index)
        assert(index + size <= #data + 1, "truncated protobuf bytes")
        value, index = data:sub(index, index + size - 1), index + size
        if field and fields[field.kind] then value = decode(field.kind, value) end
      else
        error("unexpected wire type " .. wire)
      end
      if field then
        if field.map then
          result[field.name][value.key] = value.value
        elseif field.repeated then
          table.insert(result[field.name], value)
        else
          result[field.name] = value
        end
      end
    end
    return result
  end
  return {option = function() end, encode = encode, decode = decode}
end

return function(root, case, directory, responses, eq)
  local source = root .. "/outputs/game-source-134405/"
  package.path = source .. "?.lua;" .. package.path
  Json = dofile(source .. "Json.lua")
  TableData = require("TableData")
  Proto = dofile(source .. "Proto.lua")
  ProtoEnum.TUPLE_TYPE = {CARD = 2}
  RED_DOT_DATA_TYPE.GACHA = "gacha"
  COMMON_ITEM_ID = {ENERGY = 21000004}
  T = tostring
  PrintTable, printError, printWarning = function() end, function() end, function() end
  Assets = {GetFullVersion = function() return "test" end}
  ActorData.GetLevel = function() return 1 end
  CardData.CalculatorCardAttr = function() return {} end

  local pb = wire_codec(Proto.Schema)
  local drawBodies, drawEnvelopes = 0, 0
  local encode = pb.encode
  pb.encode = function(name, value)
    if name == "DoGachaRsp" then drawBodies = drawBodies + 1 end
    if name == "Msg" and value.head.cmd == 110502 then drawEnvelopes = drawEnvelopes + 1 end
    return encode(name, value)
  end
  package.loaded.pb = pb
  require("Protoc").load = function() return true end
  package.preload.MsgWaiter = nil
  for name in pairs(package.preload) do
    if name:match("^Offline") and name ~= "OfflineMail" then package.preload[name] = nil end
  end

  local scheduled, tips, windows = {}, {}, {}
  local waiting, effects, goldChanges = false, 0, 0
  local itemChanges, cardChanges = 0, 0
  LeanTween.delayedCall = function(delay, callback)
    table.insert(scheduled, {delay = delay, order = #scheduled + 1, callback = callback})
  end
  local function flush()
    local pending = scheduled
    scheduled = {}
    table.sort(pending, function(a, b)
      if a.delay == b.delay then return a.order < b.order end
      return a.delay < b.delay
    end)
    for _, entry in ipairs(pending) do entry.callback() end
  end
  FloatTipsUtil.ShowWarnTips = function(text) table.insert(tips, text) end
  WinResConfig = {NetCheckWindow = {name = "NetCheck"}, LotteryWindow = {name = "Lottery"},
    LotteryRecordWindow = {name = "LotteryRecord"}, LotteryPaintingShowWindow = {name = "LotteryPainting"}}
  UILayer = {NetCheck = 1}
  WindowMsgEnum.LotteryWindow = {UPDATE_GOLD = "gold", UPDATE_LIST = "list"}
  OpenWindow = function(name, _, argument)
    if name == "NetCheck" then
      waiting = true
    else
      table.insert(windows, {name = name, argument = argument})
    end
  end
  UIMgr.IsWindowOpen = function(_, name) return name == "NetCheck" and waiting end
  UIMgr.HideWindow = function(_, name)
    eq(name, "NetCheck", "original waiting window")
    waiting = false
  end
  UIMgr.SendWindowMessage = function(_, _, message) if message == "gold" then goldChanges = goldChanges + 1 end end
  UIMgr.SendBroadcastMessage = function(_, message)
    if message == "item-change" then itemChanges = itemChanges + 1 end
    if message == "card-change" then cardChanges = cardChanges + 1 end
  end
  LotteryEffect = {ShowLotteryScene = function() effects = effects + 1 end}
  if case:match("^replay%-corrupt%-pool") then
    ResourceManager = {Instantiate = function()
      effects = effects + 1
      return {}
    end}
    LuaUtil = {SetLotteryEffectGroup = function() end}
    dofile(source .. "LotteryEffect.lua")
  end
  table.equal = function(left, right)
    for key, value in pairs(left) do if right[key] ~= value then return false end end
    for key in pairs(right) do if left[key] == nil then return false end end
    return true
  end

  local disk = dofile(root .. "/tests/lua/offline_badge_evidence_boundary_test.lua").disk_io(directory)
  Application = CS.UnityEngine.Application
  CS.System = {IO = disk}
  CS.LuaSocketManager = {Singleton = {
    InitLua = function() end,
    Send = function() error("local gacha must not send to a socket") end,
  }}
  local hostTime = os.time
  local now = 1700000000
  os.time = function(date) return date and hostTime(date) or now end
  LoginData.serverTime = now
  local pool, mode, cardId, uid = 24000092, 24001921, 10000224, 9007199254741093
  local fashionId = TableData.GetConfig(cardId, "BaseCard").fashion_id
  local card = {cardUid = uid, cardId = cardId, uin = 10001, level = 1, grade = 0, power = 1000,
    fashionId = fashionId, ownFashionIds = {[fashionId] = now - 600}}
  local tuple = {tupleType = 2, itemId = cardId, count = 1, uid = uid}
  local archiveCase = case:match("^snapshot%-") ~= nil
  local archiveBody = pb.encode("GetGachaInfoRsp", {
    poolList = {{poolId = pool, floorCount = 37, floorMax = 70, isReach = true}},
    openList = {[pool] = -1},
  }) .. string.char(0x98, 0x06, 0x07) -- Unknown field 99, proving raw archive bytes survive.
  if archiveCase then
    local bodies = {
      GetGachaInfoRsp = archiveBody,
      EnterGameRsp = pb.encode("EnterGameRsp", {actorExist = true, actor = {uin = 10001, level = 1}}),
      GetSceneInfoRsp = pb.encode("GetSceneInfoRsp", {sceneInfos = {{sceneType = 1, curChapterInfo = {chapterId = 50000101}}}}),
      GetAllCardsRsp = pb.encode("GetAllCardsRsp", {cardList = {card}}),
    }
    local open = io.open
    io.open = function(path, fileMode)
      local archiveName = path:match("^/mem/StarfallOffline/archive/(%w+)%.pb$")
      if fileMode == "rb" and archiveName then
        if not bodies[archiveName] then return nil end
        return {read = function() return bodies[archiveName] end, close = function() end}
      end
      return open(path, fileMode)
    end
  end

  Net = dofile(source .. "Net.lua")
  local originalDispatch = Net.LuaMsgDispatcher
  Net.LuaMsgDispatcher = function(command, bytes)
    local envelope = pb.decode("Msg", bytes)
    eq(envelope.head.cmd, command, "wire envelope command")
    envelope.drawBodies, envelope.drawEnvelopes = drawBodies, drawEnvelopes
    table.insert(responses, envelope)
    originalDispatch(command, bytes)
  end
  local waiter = require("MsgWaiter")
  dofile(source .. "LotteryData.lua")
  LotteryData.Info = {poolList = {}, openList = {}}
  dofile(source .. "LotteryService.lua")
  Net.AddListener("CardUpdateNotify", ActorService.DealCardUpdateNotify)
  local offline = require("OfflineBootstrap")
  local store, Profile = offline.store, require("OfflineProfile")
  local profile = store.load()
  local slot = archiveCase and "archive" or "default"
  eq(offline.archive.active, archiveCase, "archive selection")
  local energyRate = TableData.GetConfig(70010002, "BaseFixed").int_value
  profile.items = {
    {itemId = 21000004, count = 5, itemUid = 1, uin = 10001},
    {itemId = 21100001, count = 20, itemUid = 2, uin = 10001},
  }
  profile.itemsDirty = true
  profile.energyState = {lastSettleStamp = now - energyRate, nextRecoverStamp = now, recoverDoneStamp = 0}
  profile.energyRecoverDay, profile.energyRecover = "2023-11-13", 2
  local resident = 24000002
  profile.gachaInfo = {openList = {[resident] = -1}, poolList = {{poolId = resident, floorCount = 12, floorMax = 70}},
    dailyGachaCount = {[24001021] = 2}, totalGachaCount = {[24001021] = 4}, dailyFreeCount = {[24001021] = 1}}
  profile.gachaDirty = case ~= "snapshot-archive"
  if case == "snapshot-empty" then profile.gachaInfo = {openList = {}, poolList = {}} end
  local legacy = {
    drops = {{item = tuple, changeItem = {}, isNew = true}},
    poolInfo = {{poolId = pool, floorCount = 5, floorMax = 70}}, poolId = pool,
    openList = {}, dailyGachaCount = {[mode] = 1}, totalGachaCount = {[mode] = 5}, dailyFreeCount = {},
  }
  profile.gachaState = {localSimulation = true, rngSeed = 12345, rngCounter = 31, floors = {[11] = 29},
    targetCount = {[1] = 1}, records = {["1"] = {
      {poolId = pool, gachaDrop = {tuple}, timestamp = now - 600, uin = 10001, index = 4, recordId = 18},
      {poolId = 24000093, gachaDrop = {tuple}, timestamp = now - 300, uin = 10001, index = 5, recordId = 19},
    }}}
  profile.processed_transactions = {["unrelated:receipt"] = {result = {amount = 13}, settled_at = now - 10}}
  local sequence = Net.msgSequence
  local receiptKey = "gacha:DoGachaReq:" .. offline.transactionSession .. ":" .. sequence
  local replay = case:match("^replay%-") ~= nil
  local corruptReplay = case:match("^replay%-corrupt%-") ~= nil
  local duplicateReplay = case:match("^replay%-duplicate") ~= nil
  if replay then
    profile.cardList, profile.cardSyncKey = {card}, 13
    if case == "replay-corrupt-empty" then
      legacy.drops = {}
    elseif case == "replay-corrupt-item" then
      legacy = {drops = {{}}, poolInfo = {}, poolId = resident}
    elseif case == "replay-corrupt-card" then
      legacy.drops[1].item = {tupleType = 2, itemId = 2147483647, count = 1, uid = uid}
    elseif case == "replay-corrupt-later-item" then
      legacy.drops[2] = {}
    elseif case == "replay-corrupt-sparse-drops" then
      legacy.drops[3] = {}
    elseif case == "replay-corrupt-tuple-type" then
      legacy.drops[1].item = {tupleType = 1, itemId = cardId, count = 1, uid = uid}
    elseif case == "replay-corrupt-count" then
      legacy.drops[1].item = {tupleType = 2, itemId = cardId, count = 0, uid = uid}
    elseif case == "replay-corrupt-uid" then
      legacy.drops[1].item = {tupleType = 2, itemId = cardId, count = 1, uid = 0}
    elseif case == "replay-corrupt-change-item" then
      legacy.drops[2] = {item = tuple, isNew = false, changeItem = {false}}
    elseif case == "replay-corrupt-pool" then
      legacy.poolId = 0
    elseif case == "replay-corrupt-pool-row" then
      legacy.poolId = 2147483647
    elseif case == "replay-corrupt-response-map" then
      legacy.totalGachaCount[mode] = false
    elseif case == "replay-corrupt-control-field" then
      legacy._offlineDisabledReason = true
    elseif duplicateReplay then
      legacy.drops[1].isNew = false
      for index, change in ipairs(TableData.GetConfig(cardId, "BaseCard").change_item) do
        local itemId, amount = change:match("^1:(%d+):(%d+)$")
        local conversion = {tupleType = 1, itemId = assert(tonumber(itemId)), count = tonumber(amount), uid = uid + index}
        if case == "replay-duplicate-default-uid" then
          if index == 1 then conversion.uid = nil else conversion.uid = 0 end
        end
        legacy.drops[1].changeItem[index] = conversion
        table.insert(profile.items, {
          itemId = conversion.itemId, count = conversion.count, itemUid = conversion.uid, uin = 10001,
        })
      end
    end
    profile.processed_transactions[receiptKey] = {result = legacy, settled_at = now - 600}
    if case == "replay-existing-cache" then
      ActorData.cardList = {card}
      CardData.SaveOneFashion(fashionId)
    end
  end
  store.save(profile)
  store.save(profile)
  if case == "replay-corrupt-sparse-drops" then
    local cold = Profile.new_store(slot).load()
    local drops = cold.processed_transactions[receiptKey].result.drops
    eq(drops[1].item.uid, uid, "cold receipt retains the valid first card")
    eq(drops[2], nil, "cold receipt retains the gap")
    eq(type(drops[3]), "table", "cold receipt retains the invalid item after the gap")
  end
  local primary = "/mem/StarfallOffline/" .. slot .. "/profile.json"
  local before, backup, revision = disk.File.ReadAllText(primary), disk.File.ReadAllText(primary .. ".bak"), store.revision()
  local calls, writes = 0, 0
  local sync, write = offline.energy.sync_time, disk.File.WriteAllText
  offline.energy.sync_time = function()
    calls = calls + 1
    return sync()
  end
  disk.File.WriteAllText = function(...)
    writes = writes + 1
    return write(...)
  end
  local function unchanged()
    local cold = Profile.new_store(slot)
    local loaded = cold.load()
    local receipts = 0
    for _ in pairs(loaded.processed_transactions) do receipts = receipts + 1 end
    assert(disk.File.ReadAllText(primary) == before and disk.File.ReadAllText(primary .. ".bak") == backup,
      ("wire request wrote profile/backup: revision %d -> %d, energy %d, day buys %d, receipts %d, RNG %d"):format(
        revision, cold.revision(), loaded.items[1].count, loaded.energyRecover, receipts, loaded.gachaState.rngCounter))
    eq(cold.revision(), revision, "cold revision")
    eq(receipts, replay and 2 or 1, "persisted transaction count")
    eq(loaded.gachaState.rngCounter, 31, "persisted RNG counter")
    eq(calls, 0, "outer energy synchronization")
    eq(writes, 0, "actual disk writes")
    eq(itemChanges, 0, "no inventory success broadcast")
    eq(ActorData.itemSyncs, nil, "no inventory success sync")
  end
  local function receive(command, code, expectedSequence)
    eq(#waiter.waitMsgTable, 1, "original sender is waiting")
    eq(waiting, true, "original waiter displays its window")
    flush()
    eq(#waiter.waitMsgTable, 0, "original waiter consumes the response")
    eq(waiting, false, "original waiter releases input")
    unchanged()
    local envelope = responses[#responses]
    eq(envelope.head.cmd, command, "original response message number")
    eq(envelope.head.sequence, expectedSequence, "same sequence on wire")
    eq(envelope.head.retCode, code, "original envelope return code")
    return envelope.body
  end

  if case == "new-draw" or case == "unknown-mode" then
    local rejectedMode = case == "new-draw" and 24001021 or 99999999
    LotteryService.DoGachaReq(rejectedMode)
    local sent = pb.decode("Msg", offline.lastRequest)
    eq(sent.head.cmd, 10502, "original draw command")
    eq(sent.head.sequence, sequence, "original draw sequence")
    eq(pb.decode("DoGachaReq", sent.body).gachaMode, rejectedMode, "original mode on wire")
    eq(receive(110502, case == "new-draw" and -1000 or -1, sequence), "", "refusal carries no success fields")
    eq(#responses, 1, "nothing but draw refusal")
    eq(effects, 0, "draw effect not started")
    eq(goldChanges, 0, "success listener not called")
    eq(cardChanges, 0, "no card notification")
    eq(#windows, 0, "no result window")
    if case == "new-draw" then
      assert(tips[#tips]:find("分配待核对", 1, true), tips[#tips])
      LotteryService.DoGachaReq(rejectedMode)
      receive(110502, -1000, sequence + 1)
      eq(effects, 0, "retry also does not start effects")
    end
  elseif case == "records" then
    LotteryService.GetGachaRecordsReq(1)
    receive(110504, 0, sequence)
    eq(#windows, 1, "original opens historical records")
    eq(windows[1].name, "LotteryRecord", "original record window")
    local history = windows[1].argument
    eq(#history, 2, "original record count")
    eq(history[1].poolId, pool, "actual first pool")
    eq(history[2].poolId, 24000093, "actual second pool")
    eq(history[1].timestamp, now - 600, "original timestamp")
    eq(history[2].recordId, 19, "saved order")
    eq(history[1].gachaDrop[1].uid, uid, "int64 historical UID")
  elseif archiveCase then
    LotteryService.GetGachaInfoReq(false)
    local bytes = receive(110501, 0, sequence)
    assert(tips[#tips]:find("概率", 1, true) and tips[#tips]:find("记录", 1, true), tips[#tips])
    if case == "snapshot-archive" then
      eq(bytes, archiveBody, "raw archive priority")
      eq(LotteryData.Info.poolList[1].floorCount, 37, "original archived floor")
      eq(LotteryData.Info.openList[pool], -1, "original archived open list")
    elseif case == "snapshot-local" then
      eq(LotteryData.Info.poolList[1].floorCount, 12, "dirty local floor overrides archive")
      eq(LotteryData.Info.openList[resident], -1, "original local open list")
    else
      eq(#LotteryData.Info.poolList, 0, "legally empty dirty local pool")
      eq(next(LotteryData.Info.openList), nil, "empty open list")
    end
  elseif corruptReplay then
    LotteryService.DoGachaReq(mode)
    eq(receive(110502, -1000, sequence), "", "corrupt receipt cannot supply successful drops")
    eq(#responses, 1, "corrupt receipt does not notify any card")
    eq(effects, 0, "corrupt receipt does not start animation")
    eq(goldChanges, 0, "corrupt receipt does not reach the success listener")
    eq(cardChanges, 0, "no runtime card broadcast")
    eq(CardData.GetCardDataByUid(uid), nil, "no card added to the runtime cache")
    eq(CardData.FashionIsContain(fashionId), nil, "no fashion added to the runtime cache")
    eq(#windows, 0, "no results window")
    assert(tips[#tips]:find("回执不完整", 1, true), tips[#tips])
  elseif replay then
    if case == "replay-new-cache" then eq(CardData.GetCardDataByUid(uid), nil, "initial runtime cache miss") end
    LotteryService.DoGachaReq(mode)
    local bytes = receive(110502, 0, sequence)
    local notifyCount = case == "replay-new-cache" and 1 or 0
    eq(#responses, notifyCount + 1, "old receipt cache notification count")
    if notifyCount == 1 then
      eq(responses[1].head.cmd, 401, "original card update notification")
      eq(responses[1].drawBodies, 1, "success body encoded before the notification")
      eq(responses[1].drawEnvelopes, 1, "success envelope encoded before the notification")
      local notify = pb.decode("CardUpdateNotify", responses[1].body)
      eq(notify.addCardList[1].cardUid, uid, "exact int64 UID in notification")
      eq(notify.syncKey, 13, "saved card cache version")
    end
    local rsp = pb.decode("DoGachaRsp", bytes)
    eq(rsp.drops[1].item.uid, uid, "legacy result UID")
    eq(rsp.drops[1].item.itemId, cardId, "legacy result card")
    eq(rsp.poolInfo[1].floorCount, 5, "legacy result floor count")
    eq(rsp.totalGachaCount[mode], 5, "legacy result draw count")
    eq(effects, 1, "original success listener consumes the old receipt")
    if duplicateReplay then
      local conversions = legacy.drops[1].changeItem
      assert(#conversions > 0, "the original card has duplicate conversion rewards")
      eq(rsp.drops[1].isNew, false, "duplicate retains its original flag")
      eq(#rsp.drops[1].changeItem, #conversions, "duplicate reward count")
      for index, change in ipairs(rsp.drops[1].changeItem) do
        eq(change.itemId, conversions[index].itemId, "original conversion item")
        eq(change.count, conversions[index].count, "original conversion amount")
        eq(change.uid, conversions[index].uid or 0, "original conversion UID or wire default")
      end
      eq(CardData.GetCardDataByUid(uid), nil, "a duplicate does not add a runtime card")
    else
      eq(CardData.GetCardDataByUid(uid).power, 1000, "original consumer exposes saved card")
      eq(CardData.FashionIsContain(fashionId) ~= nil, true, "saved fashion visible in runtime")
    end
    Net.Send("DoGachaReq", {gachaMode = mode}, nil, nil, sequence, true)
    flush()
    unchanged()
    eq(#responses, notifyCount + 2, "resend returns original wire receipt without a second notification")
    eq(drawBodies, 2, "each legacy response uses its prepared body once")
    eq(drawEnvelopes, 2, "each legacy response uses its prepared envelope once")
    eq(cardChanges, notifyCount, "runtime card broadcast deduplicated")
    eq(#ActorData.GetCardList(), duplicateReplay and 0 or 1, "runtime card never duplicates")
    eq(effects, 1, "original waiter suppresses repeated animation")
  else
    error("unknown wire case " .. case)
  end
  print("OFFLINE_GACHA_WIRE_OK " .. case)
end
