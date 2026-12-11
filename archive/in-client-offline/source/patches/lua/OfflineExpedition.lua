local expedition = {handlers = {}}

function expedition.is_scene(sceneType)
  return sceneType == 6
end

function expedition.battle_unavailable()
  return {_offlineDisabledReason = "原远征关卡和波次待核对"}
end

function expedition.settlement_unavailable()
  -- A saved experimental success can start a second wave through nextInitData.
  return {_offlineDisabledReason = "原远征结算待核对，旧实验暂不回放"}
end

expedition.handlers.GetExpeditionInfoReq = function()
  return {_offlineDisabledReason = "原远征章关和轮换待核对"}
end

expedition.handlers.GetExpeditionRewardReq = function()
  -- BaseExpeditionReward defines star thresholds without prize contents.
  return {_offlineDisabledReason = "原远征奖品待核对，暂无法领取"}
end

return expedition
