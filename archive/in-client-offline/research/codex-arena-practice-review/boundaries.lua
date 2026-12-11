local root = assert(arg[1])
local source = root .. "/outputs/game-source-134405/"
local patch = root .. "/patches/lua/"
package.path = patch .. "?.lua;" .. source .. "?.lua;" .. package.path

local function noop() end

local function staleWindowInit()
  local UI = require("OfflineArenaUI")
  local ui = UI.new({})
  ArenaData = {Info = {snapshot = true}}
  ArenaMgr = {}
  local requests = {}
  function ld() end
  ArenaService = {
    ArenaGetOpponentFormationRsp = function() ld("Formation") end,
    ArenaGetAllDefenseRsp = function() ld("Formation") end,
    ArenaGetAllReq = function() requests[#requests + 1] = ui.scope() or "archived" end,
  }
  ARENA_ENUM = {BATTLE_NUM_ICON = 1, UPDATE_ENEMY_CD = 2}
  TableData = {GetConfig = function() return {array_value = {}, int_value = 1} end}
  RedDotMgr = {RemoveNode = noop}
  ResourceManager = {DestroyGameObject = noop}
  SoundUtil = {PlayMusic = noop}
  WinResConfig = {ArenaWindow = {name = "ArenaWindow", package = "Arena", comName = "ArenaWindow"}}
  local window = dofile(source .. "ArenaWindow.lua")
  local renders = {}
  GetArena_ArenaWindowUis = function(com)
    renders[#renders + 1] = com.generation
    return {Main = {BattleInfo = {root = {}}}}
  end
  window.LoadBgTexture, window.UpdateTextDisplay = noop, noop
  window.GetBuyNum = function() return 0 end
  ui.install("ArenaWindow", window)

  local callbacks = {}
  local function open(generation)
    window.OnInit({SetViewAsync = function(_, _, _, callback) callbacks[generation] = callback end})
    return ui.scope()
  end
  local old = open(1)
  window.OnClose()
  local current = open(2)
  assert(old ~= current)
  callbacks[1]({Center = noop, generation = 1})
  print(("closed generation rendered=%s 10101=%d inherited new owner=%s")
    :format(tostring(renders[1]), #requests, tostring(requests[1] == current)))
  assert(not requests[1] and not renders[1], "stale SetViewAsync callback overwrote window state and sent 10101")
end

local function corruptRecordIndex()
  local actor, slot, sequence, session = 9007199254741001, "default", 1, 2
  local crc = 2166136261
  local binding = slot .. ":" .. actor
  for index = 1, #binding do crc = ((crc ~ binding:byte(index)) * 16777619) & 0xffffffff end
  local goodUid = 0x4000000000000000 | (crc << 30) | sequence
  local badUid = goodUid + 1
  local npc = 9007199254810001
  local current = {
    actor = {uin = actor},
    transactionSession = session,
    localArena = {
      recordOrder = {goodUid},
      records = {[tostring(goodUid)] = {battleUid = goodUid, slot = slot, uin = actor, win = true,
        sceneType = 5, battleSeqId = sequence, targetId = npc, matchVersion = "50300101:1", stageId = 1,
        originSession = 1, opponent = {uin = npc}}},
    },
    processed_transactions = {["arena:" .. slot .. ":" .. sequence] = {result = {
      battleUid = goodUid, win = true, identity = {npcUin = npc, matchVersion = "50300101:1", rank = 1,
        slot = slot, originSession = 1},
    }}},
  }
  local arena = require("OfflineArena").new({store = {load = function() return current end},
    slot = slot, session = session})
  assert(arena.handlers.ArenaGetRecordReq().records[1].battleUid == goodUid)
  current.localArena.recordOrder[2] = badUid
  local ok, result = pcall(arena.handlers.ArenaGetRecordReq)
  print(("existing valid record=%d damaged index=%d 10103 ok=%s result=%s")
    :format(goodUid, badUid, tostring(ok), tostring(result)))
  assert(ok and result.records[1].battleUid == goodUid, "one damaged index conceals the pre-existing valid record")
end

local function lateCommittedReply()
  local player, npc = 9007199254741001, 9007199254810001
  local left, right = {uid = player * 10 + 1, id = 10000101, uin = player},
    {uid = npc * 10 + 1, id = 10000101, uin = npc}
  local input = {sceneType = 5, seqId = 1, stageId = 1, enemyUin = npc, randomSeeds = {42}, limitFrame = 5400,
    actorLeft = {uin = player, unitList = {left}}, actorRight = {uin = npc, unitList = {right}}}
  local unit = {uid = left.uid, camp = 1, unitInfo = {id = left.id}}
  local complete = {initData = input, totalFrame = 10, unitDamage = {unit}, skillInfos = {}, unitRecords = {unit},
    teamState1 = {uin = player, cardStates = {left}}, teamState2 = {uin = npc, cardStates = {right}}}
  local record = {sceneType = 5, stageId = 1, battleSeqId = 1, targetId = npc, uin = player,
    stamp = 123, battleUid = 4611686018427387905, win = true}
  local choice, confirmation = {}, {}
  local context = {choice = choice, confirmation = confirmation}
  local visible, dispatches, releases = true, 0, 0
  local queue = {}
  local name = "ChallengeStageReq"
  local waiter = {waitMsgTable = {{sequence = 55, sendMsgName = name}}}
  function waiter.ReceiveMsg()
    releases = releases + 1
    table.remove(waiter.waitMsgTable, 1)
  end
  local wire = {saved = complete}
  local function encode(kind, value)
    wire[kind] = value
    return kind
  end
  local send = require("OfflineArenaTransport").new({
    arena = {claim_challenge = function() return {record = record, bytes = "saved"} end},
    ui = {scope = function() return context end,
      current = function(owner, target, intent)
        return owner == context and target == choice and intent == confirmation
      end,
      formation_open = function() return visible end, request_panel = noop},
    net = {LuaMsgDispatcher = function()
      dispatches = dispatches + 1
      table.remove(waiter.waitMsgTable, 1)
    end},
    proto = {MsgIdByName = {[name] = 1503}, MsgNameByID = {[101503] = "ChallengeStageRsp"}},
    pb = {encode = encode, decode = function(_, bytes) return wire[bytes] end},
    waiter = function() return waiter end,
    defer = function(callback) queue[#queue + 1] = callback end,
    trace = noop, warn = noop,
  })
  send.handle(name, {battleData = {initData = input}}, {sequence = 55})
  assert(#queue == 1 and dispatches == 0 and releases == 0)
  visible = false
  queue[1]()
  print(("formation visible=%s committed reply dispatches=%d releases=%d"):format(visible, dispatches, releases))
  assert(dispatches == 0 and releases == 1, "committed retry can launch playback after the formation is gone")
end

local failures = 0
for _, test in ipairs({staleWindowInit, corruptRecordIndex, lateCommittedReply}) do
  local ok, errorMessage = pcall(test)
  if not ok then
    io.stderr:write(tostring(errorMessage), "\n")
    failures = failures + 1
  end
end
os.exit(failures == 0)
