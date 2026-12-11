local path = CS.UnityEngine.Application.persistentDataPath .. "/offline_ui_probe.txt"
local function log(kind, detail)
  local file = io.open(path, "a")
  if file then
    file:write(kind .. " " .. tostring(detail) .. "\n")
    file:close()
  end
end
local installed
local function installGestureProbe(formation)
  if installed == formation then
    return
  end
  installed = formation
  log("module", tostring(formation))
  local originalInit = formation.InitSwipeGesture
  formation.InitSwipeGesture = function(head, cardInfo, buildingInfo)
    log("init", tostring(cardInfo and cardInfo.cardId or buildingInfo and buildingInfo.id))
    local gesture = formation.GetSwipeGesture(head)
    gesture.onBegin:Add(function()
      log("begin", tostring(gesture.position.x) .. "," .. tostring(gesture.position.y))
    end)
    gesture.onMove:Add(function()
      log("move", tostring(gesture.position.x) .. "," .. tostring(gesture.position.y))
    end)
    gesture.onEnd:Add(function()
      log("end", tostring(gesture.position.x) .. "," .. tostring(gesture.position.y))
    end)
    return originalInit(head, cardInfo, buildingInfo)
  end
  local agent = DragDropManager.inst.dragAgent
  local function point(context)
    return tostring(context.data and context.data.x) .. "," .. tostring(context.data and context.data.y) .. " touch=" .. tostring(context.data and context.data.touchId)
  end
  CS.FairyGUI.Stage.inst.onTouchMove:Add(function(context)
    log("stageMove", point(context))
  end)
  CS.FairyGUI.Stage.inst.onTouchEnd:Add(function(context)
    log("stageEnd", point(context))
  end)
  agent.onTouchMove:Add(function(context)
    log("agentTouchMove", point(context))
  end)
  agent.onTouchEnd:Add(function(context)
    log("agentTouchEnd", point(context))
  end)
  agent.onDragMove:Add(function(context)
    log("agentDragMove", point(context))
  end)
  agent.onDragEnd:Add(function(context)
    log("agentDragEnd", point(context))
  end)
  local methods = typeof(CS.FairyGUI.DragDropManager):GetMethods()
  for i = 0, methods.Length - 1 do
    if methods[i].Name == "StartDrag" then
      log("startDragMethod", methods[i])
    end
  end
  local originalStart = formation.OnDragStart
  formation.OnDragStart = function(context, cardInfo, buildingInfo, touchId)
    log("dragStart", point(context))
    local ok, err = xpcall(function()
      originalStart(context, cardInfo, buildingInfo, touchId)
    end, debug.traceback)
    log("startState", tostring(ok) .. " " .. tostring(err) .. " manager=" .. tostring(DragDropManager.inst.dragging) .. " agent=" .. tostring(agent.dragging) .. " parent=" .. tostring(agent.parent) .. " stage=" .. tostring(agent.onStage) .. " object=" .. tostring(CS.FairyGUI.GObject.draggingObject))
    if not ok then
      error(err)
    end
  end
  local originalMove = formation.OnDragMove
  formation.OnDragMove = function(context)
    local target = CS.FairyGUI.GRoot.inst.touchTarget
    log("dragMove", point(context) .. " target=" .. tostring(target and target.name) .. "/" .. tostring(target and target.gameObjectName))
    return originalMove(context)
  end
  local originalEnd = formation.OnDragEnd
  formation.OnDragEnd = function(context)
    local target = CS.FairyGUI.GRoot.inst.touchTarget
    log("dragEnd", point(context) .. " target=" .. tostring(target and target.name) .. "/" .. tostring(target and target.gameObjectName))
    return originalEnd(context)
  end
end
local previousRequire = require
require = function(name)
  local module = previousRequire(name)
  if name == "FormationWindow" then
    installGestureProbe(module)
  end
  return module
end
local action = io.open(CS.UnityEngine.Application.persistentDataPath .. "/offline_ui_probe_action.txt", "rb")
if action then
  action:close()
  local originalEnterHome = ActorMgr.EnterHome
  ActorMgr.EnterHome = function(...)
    originalEnterHome(...)
    LeanTween.delayedCall(3, function()
      log("openFormation", "50110307")
      local ok, err = xpcall(function()
        ld("Formation", function()
          FormationMgr.TryOpenFormationWindow({sceneType = 1, stageId = 50110307})
        end)
      end, debug.traceback)
      log("openResult", tostring(ok) .. " " .. tostring(err))
    end)
  end
end
