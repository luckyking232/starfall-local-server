local root, itemCase = arg[1], arg[2]
local bootSession = 1
package.path = root .. "/patches/lua/?.lua;" .. package.path

local names = {
  "EnterGameReq", "GetItemsReq", "GetAllCardsReq", "GetAllBadgesReq",
  "GetCardAllTeamReq", "GetStoryListReq", "GetSceneInfoReq", "GetChapterStageReq", "FetchSceneChapterRewardReq",
  "GetOpenStagesReq", "GetGuideProgressReq",
  "HeartBeatReq", "GetCardClickedStoryEventsReq", "GetAllFinishedPlotsReq",
  "GetCommonTaskInfoReq", "GetSupplyInfoReq", "GetActivityAllReq",
  "GetStoryMonsterListReq", "GetSealWearInfoReq", "CheckFeatureOpenReq", "WearSealReq", "TakeoffSealReq", "CompositeSealReq",
  "SealBigLevelupReq", "SealBigQualityUpReq", "SealBigAddUpReq",
  "PrepareBattleReq", "ChallengeStageReq", "HeartBeatRsp",
  "GetGachaInfoReq", "GetAllCardFashionReq", "GetCarnivalInfoReq",
  "GetShopInfoReq", "GetSelfDetailInfoReq", "SetCardTeamReq", "ChangeCardTeamNameReq",
  "LevelupCardReq", "ChangeCardFashionReq", "GetEnergyRecoverInfoReq",
  "BuyCountResourceReq", "ExchangeEnergyReq", "BuyShopGoodsReq",
  "QualityUpCardReq", "LevelupCardSkillReq", "CommonTaskRewardReq", "CommonTaskReplaceReq",
  "GradeUpCardReq", "MultiGradeUpCardReq", "WearBadgeReq", "TakeoffBadgeReq",
  "LevelupBadgeReq", "SetBadgeLockStateReq", "DoGachaReq", "GetGachaRecordsReq",
  "ActivitySignInReq", "ActorSignInReq", "RewardSupplyReq",
  "GetMyGuildInfoReq", "GetMyGuildSimpleInfoReq", "GetGuildMembersReq", "GetExpeditionInfoReq",
  "GetManorInfoReq", "ManorReportPositionReq", "GetAllMailsReq", "FetchMailAttachmentReq", "DeleteMailReq", "MarkMailReadReq",
  "GetPurchaseProductsReq", "PurchaseBuyReq", "PurchaseGetReq", "CreatePayOrderReq",
  "GetGiftInfoReq", "GetGiftRewardReq", "MonthCardDailyRewardReq", "BuyGiftReq",
  "ManorTriggerEventReq", "GetDispatchInfoReq", "StartDispatchInfoReq", "RewardDispatchInfoReq", "CancelDispatchInfoReq",
  "GetFeatureScheduleReq", "BuffStageGetInfoReq", "BuffStageRewardReq",
  "SaveSettingsReq", "SetProfileShowResourceReq", "SyncItemsReq", "ChangeNameReq", "UseItemReq", "SaleItemReq", "BatchUseItemsReq"
}
local ids = {
  EnterGameReq = 1002, GetItemsReq = 1301, GetAllCardsReq = 1401,
  GetAllBadgesReq = 1701, GetCardAllTeamReq = 1406, GetStoryListReq = 1114,
  GetSceneInfoReq = 1501, GetChapterStageReq = 1502, FetchSceneChapterRewardReq = 1506, GetOpenStagesReq = 1507,
  GetGuideProgressReq = 1119, HeartBeatReq = 1105,
  GetCardClickedStoryEventsReq = 1413, GetAllFinishedPlotsReq = 1123,
  GetCommonTaskInfoReq = 11001, GetSupplyInfoReq = 13001, GetActivityAllReq = 10801,
  GetStoryMonsterListReq = 1310, GetSealWearInfoReq = 2401, WearSealReq = 2402, TakeoffSealReq = 2403, CompositeSealReq = 2404,
  SealBigLevelupReq = 2405, SealBigQualityUpReq = 2406, SealBigAddUpReq = 2407,
  CheckFeatureOpenReq = 1120, PrepareBattleReq = 1901, ChallengeStageReq = 1503,
  HeartBeatRsp = 101105, GetGachaInfoReq = 10501, GetAllCardFashionReq = 1411,
  GetCarnivalInfoReq = 10401, GetShopInfoReq = 10201, GetSelfDetailInfoReq = 1124,
  SetCardTeamReq = 1407, ChangeCardTeamNameReq = 1408,
  LevelupCardReq = 1402, ChangeCardFashionReq = 1409,
  GetEnergyRecoverInfoReq = 1127, BuyCountResourceReq = 1303, ExchangeEnergyReq = 1309,
  BuyShopGoodsReq = 10202, QualityUpCardReq = 1403, LevelupCardSkillReq = 1404,
  CommonTaskRewardReq = 11003, CommonTaskReplaceReq = 11002,
  GradeUpCardReq = 1405, MultiGradeUpCardReq = 1416,
  WearBadgeReq = 1702, TakeoffBadgeReq = 1703, LevelupBadgeReq = 1704, SetBadgeLockStateReq = 1706,
  DoGachaReq = 10502, GetGachaRecordsReq = 10504,
  ActivitySignInReq = 10802, ActorSignInReq = 1108, RewardSupplyReq = 13002,
  GetMyGuildInfoReq = 10001, GetGuildMembersReq = 10004, GetMyGuildSimpleInfoReq = 10027, GetExpeditionInfoReq = 10701,
  GetManorInfoReq = 2101, ManorReportPositionReq = 2103,
  GetAllMailsReq = 1801, FetchMailAttachmentReq = 1802, DeleteMailReq = 1803, MarkMailReadReq = 1804,
  GetPurchaseProductsReq = 10603, PurchaseBuyReq = 10601, PurchaseGetReq = 10602, CreatePayOrderReq = 10607,
  GetGiftInfoReq = 12001, GetGiftRewardReq = 12003, MonthCardDailyRewardReq = 10605, BuyGiftReq = 12002,
  ManorTriggerEventReq = 2102, GetDispatchInfoReq = 17001, StartDispatchInfoReq = 17002,
  RewardDispatchInfoReq = 17003, CancelDispatchInfoReq = 17004,
  GetFeatureScheduleReq = 1510, BuffStageGetInfoReq = 14001, BuffStageRewardReq = 14002,
  SaveSettingsReq = 1116, SetProfileShowResourceReq = 1126, SyncItemsReq = 1302, ChangeNameReq = 1115,
  UseItemReq = 1304, SaleItemReq = 1305, BatchUseItemsReq = 1311
}
Proto = {MsgIdByName = ids, MsgNameByID = {}, MsgName = {}}
for _, name in ipairs(names) do
  local id = ids[name]
  Proto.MsgNameByID[id] = name
  if name:match("Req$") then
    local response = name:sub(1, -4) .. "Rsp"
    Proto.MsgNameByID[id + 100000] = response
    Proto.MsgName[response] = response
  end
  Proto.MsgName[name] = name
end
Proto.MsgName.EventNotifyRsp = "EventNotifyRsp"
Proto.MsgNameByID[999999] = "EventNotifyRsp"
Proto.MsgIdByName.CardUpdateNotify = 401
Proto.MsgNameByID[401] = "CardUpdateNotify"
Proto.MsgName.CardUpdateNotify = "CardUpdateNotify"
ProtoEnum = {RET_CODE = {RC_OK = 0}}

package.preload["pb"] = function()
  return {
    option = function() end,
    encode = function(_name, value) return value end,
    decode = function(_name, value) return value end,
  }
end
package.preload["Protoc"] = function()
  return {load = function() end}
end
package.preload["Proto"] = function()
  return Proto
end
local savedProfile = nil
local savedRevision = 0
local profileStore = {
  load = function() return savedProfile end,
  save = function(profile)
    savedProfile = profile
    savedRevision = savedRevision + 1
    return savedRevision
  end,
  revision = function() return savedRevision end,
  settle_once = function(key, mutator)
    savedProfile.processed_transactions = savedProfile.processed_transactions or {}
    local receipt = savedProfile.processed_transactions[key]
    if receipt then return false, receipt.result end
    local response = mutator(savedProfile)
    savedProfile.processed_transactions[key] = {result = response}
    savedRevision = savedRevision + 1
    return true, response
  end,
}
package.preload["OfflineProfile"] = function()
  return {new_store = function(_slot) return profileStore end}
end
package.preload["OfflineBattle"] = function()
  return {new = function(store)
    return {
      handlers = {},
      initialize_profile = function()
        savedProfile = store.load()
        return savedProfile
      end,
    }
  end}
end
package.preload["OfflineTeam"] = function()
  return {new = function(_store, session)
    assert(session == bootSession, "team receives persistent boot session")
    local function saveTeam(msg)
      local info = {uin = savedProfile.actor.uin, teamId = msg.teamId, name = msg.name, cardIds = msg.cardIds or {}}
      savedProfile.teams = {info}
      savedProfile.teamsDirty = true
      return {teamInfo = info}
    end
    return {handlers = {
      SetCardTeamReq = function(msg, _head) return saveTeam(msg) end,
      ChangeCardTeamNameReq = function(msg, _head)
        msg.cardIds = savedProfile.teams[1].cardIds
        return saveTeam(msg)
      end,
    }}
  end}
end
package.preload["OfflineGrowth"] = function()
  return {new = function(_store, session)
    assert(session == bootSession, "growth receives persistent boot session")
    return {handlers = {
      LevelupCardReq = function(msg, _head)
        savedProfile.cardList[1].level = 41
        savedProfile.cardsDirty = true
        return {updateInfo = {cardId = msg.cardId, basic = {[1] = 41, [6] = 1958}, syncKey = 1}}
      end,
      ChangeCardFashionReq = function(msg, _head)
        savedProfile.cardList[1].fashionId = msg.fashionId
        savedProfile.cardsDirty = true
        return {updateInfo = {cardId = msg.cardId, basic = {[8] = msg.fashionId}, syncKey = 2}}
      end,
      QualityUpCardReq = function(msg, _head)
        return {updateInfo = {cardId = msg.cardId, basic = {[2] = 1, [6] = 1958}, syncKey = 2}}
      end,
      LevelupCardSkillReq = function(msg, _head)
        return {updateInfo = {cardId = msg.cardId, basic = {[6] = 1958}, skill2Level = {[msg.skillId] = 2}, syncKey = 2}}
      end,
      GradeUpCardReq = function(msg, _head)
        return {updateInfo = {cardId = msg.cardId, basic = {[5] = 3, [6] = 1958}, syncKey = 2}}
      end,
      MultiGradeUpCardReq = function(msg, _head)
        return {updateInfo = {cardId = msg.cardId, basic = {[5] = 5, [6] = 1958}, syncKey = 2}}
      end,
    }}
  end}
end
package.preload["OfflineEnergy"] = function()
  return {new = function(_store, session)
    assert(session == bootSession, "energy receives persistent boot session")
    local energy = {handlers = {}, syncCalls = 0}
    function energy.sync_time()
      energy.syncCalls = energy.syncCalls + 1
      return {
        curEnergy = 184, energyRecoverLimit = 184, curBuyTimes = 0,
        maxBuyTimes = 8, nextRecoverStamp = 0, recoverDoneStamp = 0,
      }
    end
    energy.handlers.GetEnergyRecoverInfoReq = function(_msg, _head)
      return {info = energy.sync_time()}
    end
    energy.handlers.BuyCountResourceReq = function(msg, _head)
      savedProfile.energyRecover = msg.count
      savedProfile.items[1].count = 284
      profileStore.save(savedProfile)
      return {timesType = 1, cntResources = {[1] = msg.count}}
    end
    energy.handlers.ExchangeEnergyReq = function(_msg, _head) return {} end
    return energy
  end}
end
package.preload["OfflineBadges"] = function()
  return {new = function(_store, session)
    assert(session == bootSession, "badges receives persistent boot session")
    return {handlers = {
      WearBadgeReq = function(_msg, _head)
        savedProfile.badgesDirty = true
        savedProfile.cardsDirty = true
        return {badgeInfos = {{badgeUid = 42}}, cardInfos = {{cardId = 10000117, power = 1958}}}
      end,
      TakeoffBadgeReq = function(_msg, _head)
        return {badgeInfo = {{badgeUid = 42}}, cardInfo = {cardId = 10000117}}
      end,
      LevelupBadgeReq = function(_msg, _head)
        return {badgeInfo = {badgeUid = 42, level = 2}, cardInfo = {cardId = 10000117}}
      end,
      SetBadgeLockStateReq = function(msg, _head)
        return {badgeUid = msg.badgeUid, locked = msg.locked}
      end,
    }}
  end}
end
package.preload["OfflineShop"] = function()
  return {new = function(_store, session)
    assert(session == bootSession, "shop receives persistent boot session")
    return {handlers = {
      BuyShopGoodsReq = function(msg, _head)
        savedProfile.shopDirty = true
        savedProfile.itemsDirty = true
        return {
          goods = {{tupleType = 1, itemId = 21000001, count = 5000, uid = 42}},
          shop = {typeId = 1, goods = {{gridId = msg.gridId, boughtNum = msg.num}}},
        }
      end,
    }}
  end}
end
local progressCalls = {}
package.preload["OfflineProgress"] = function()
  return {new = function(_store, _tasks)
    local tracked = {
      LevelupCardReq = true, QualityUpCardReq = true, LevelupCardSkillReq = true,
      BuyShopGoodsReq = true, PrepareBattleReq = true, BuyCountResourceReq = true,
    }
    return {record = function(requestName, _msg, _response, _head)
      if tracked[requestName] then
        table.insert(progressCalls, requestName)
        return true
      end
      return false
    end}
  end}
end
package.preload["OfflineTasks"] = function()
  return {new = function(_store, session)
    assert(session == bootSession, "tasks receives persistent boot session")
    local tasks = {handlers = {}, syncCalls = 0, loginEvents = 0}
    function tasks.sync_time()
      tasks.syncCalls = tasks.syncCalls + 1
      return savedProfile.commonTask
    end
    function tasks.record_event(condition, _itemId, count)
      assert(condition == 500 and count == 1, "only the real login event is emitted at boot")
      tasks.loginEvents = tasks.loginEvents + 1
      return {supported = true}
    end
    tasks.handlers.CommonTaskRewardReq = function(_msg, _head)
      savedProfile.commonTaskDirty = true
      return {
        goods = {{item = {tupleType = 1, itemId = 21000015, count = 20, uid = 42}, changeItem = {}, isNew = false}},
        dailyRewards = {1}, totalRewards = {}, taskList = {}, refreshStamp = 123,
      }
    end
    tasks.handlers.CommonTaskReplaceReq = function(_msg, _head)
      return {taskList = {{index = 1, task = {taskId = 70053102}}}, refreshStamp = 123}
    end
    return tasks
  end}
end
package.preload["OfflineGacha"] = function()
  return {new = function(_store, session)
    assert(session == bootSession, "gacha receives persistent boot session")
    return {
      handlers = {
        DoGachaReq = function(_msg, _head)
          return {_offlineDisabledReason = "招募出卡分配待核对，暂挂"}
        end,
        GetGachaRecordsReq = function(_msg, _head)
          return {records = {{poolId = 24000002, recordId = 1, index = 1, timestamp = 123, uin = 10001, gachaDrop = {}}}}
        end,
      },
    }
  end}
end
package.preload["OfflineSupplies"] = function()
  return {new = function(_store, session)
    assert(session == bootSession, "supplies receives persistent boot session")
    return {
      sync_time = function() end,
      handlers = {
        ActivitySignInReq = function(_msg, _head)
          savedProfile.activityDirty = true
          return {rewards = {{tupleType = 1, itemId = 21000001, count = 20, uid = 42}}, signInAct = {curDay = 10, isTodaySignIn = true}}
        end,
        ActorSignInReq = function(_msg, _head)
          savedProfile.actorSignInDirty = true
          return {signStat = 10001, isTodaySignIn = true, reward = {tupleType = 1, itemId = 21000004, count = 60, uid = 42}, allDay = 1}
        end,
        RewardSupplyReq = function(_msg, _head)
          savedProfile.supplyDirty = true
          return {reward = {{item = {tupleType = 1, itemId = 21000004, count = 60, uid = 42}, changeItem = {}, isNew = false}}, rewarded = {70073101}}
        end,
      },
    }
  end}
end
package.preload["OfflineGuild"] = function()
  return {new = function(_store)
    return {handlers = {
      GetMyGuildInfoReq = function(msg, _head)
        return {
          info = {guildUid = 88, name = "本地公会", memberCount = 1, notice = "离线本地公会，无真人成员"},
          serviceId = "", members = {{uin = 10001, isOnline = false}}, applicants = {},
          roleType = 1, createdGuild = false, appliedGuild = false, extData = msg.extData,
        }
      end,
      GetMyGuildSimpleInfoReq = function(_msg, _head)
        return {guildUid = 88, guildName = "本地公会", roleType = 1, notice = "离线本地公会，无真人成员"}
      end,
      GetGuildMembersReq = function(_msg, _head)
        return {guildUid = 88, memberUinLst = {10001}, members = {{uin = 10001, isOnline = false}}, applicants = {}}
      end,
    }}
  end}
end
package.preload["OfflineExploration"] = function()
  return {new = function(_store, oldPlayer)
    local archiveCase = itemCase ~= nil
    if itemCase and itemCase:match("^collection%-") then archiveCase = itemCase == "collection-migration" end
    assert(oldPlayer == archiveCase, "exploration receives the actual archive mode")
    return {
      localSimulation = true,
      reconstructed = true,
      initialize_profile = function() end,
      handlers = {
        GetManorInfoReq = function(_msg)
          return {
            manorInfo = {mapId = 75000001, coordinate = "-3:-31", actCoordinates = {}},
            allEvents = {{eventId = 76201103}}, actionValueRecoverStamp = 0,
            plotValueRecoverStamp = 0, featureSchedules = {},
          }
        end,
        ManorReportPositionReq = function(_msg) return {} end,
        ManorTriggerEventReq = function(msg)
          return {event = {eventId = msg.eventId, mapId = 75000001, gridId = msg.gridId, coordinate = "-17:21"},
            actionValueRecoverStamp = 0, plotValueRecoverStamp = 0}
        end,
      },
    }
  end}
end
package.preload["OfflineFrost"] = function()
  return {new = function(_store, session)
    assert(session == bootSession, "frost receives persistent boot session")
    local frost = {localSimulation = true}
    frost.initialize_profile = function() end
    frost.get_info = function()
      return {
        chapterId = 50004001, endStamp = 2000000000,
        stages = {{stageId = 50190001, buffLayer = 0, targets = {[1001] = 0}, openStamp = 0, score = 0, isUnLock = true}},
        chapterTarget = 0, buffList = {[46600001] = 0}, openStages = {50190001}, highScore = {},
      }
    end
    frost.handlers = {
      BuffStageGetInfoReq = function(_msg) return frost.get_info() end,
      BuffStageRewardReq = function(msg, _head)
        savedProfile.frostReward = {stage = msg.rewardStage, id = msg.rewardId}
        return {
          rewards = {{item = {tupleType = 1, itemId = 21000001, count = 20, uid = 100001}, changeItem = {}, isNew = true}},
          stage = {stageId = msg.rewardStage, targets = {[msg.rewardId] = 2}}, chapterTarget = 0,
        }
      end,
    }
    return frost
  end}
end
package.preload["OfflineMail"] = function()
  return {new = function(_store)
    return {
      localSimulation = true,
      initialize_profile = function() end,
      handlers = {
        GetAllMailsReq = function(_msg) return {mailSeq = 1, mails = {{mailUid = 1, attachment = ""}}} end,
        FetchMailAttachmentReq = function(_msg) return {fetchedUidLst = {1}, items = {}} end,
        DeleteMailReq = function(_msg) return {} end,
        MarkMailReadReq = function(_msg) return {} end,
      },
    }
  end}
end
package.preload["OfflinePurchase"] = function()
  return {new = function(_store, session)
    assert(session == bootSession, "purchase receives persistent boot session")
    return {
      localSimulation = true,
      localFree = true,
      realPaymentDisabled = true,
      initialize_profile = function()
        savedProfile.localPurchase = {localSimulation = true, localFree = true}
      end,
      handlers = {
        GetPurchaseProductsReq = function(_msg)
          return {list = {{id = 25000201, productType = 3, endStamp = -1, shelfArea = 1, newTag = false}}, shopLabels = {}}
        end,
        PurchaseGetReq = function(_msg)
          return {limitRecord = {}, monthCardDay = {}, monthCardReward = {}, isBought = false}
        end,
        PurchaseBuyReq = function(msg, _head)
          savedProfile.localPurchaseRequest = msg.id
          return {reward = {{tupleType = 1, itemId = 21090002, count = 1, uid = 100001}},
            limitRecord = {[msg.id] = 1}, monthCardDay = {}, isBought = true}
        end,
        CreatePayOrderReq = function(_msg) error("真实支付已禁用") end,
        GetGiftInfoReq = function(_msg)
          return {gifts = {{giftId = 27000100, getStamp = 1, rewards = {}, boughtNum = 1}}, canRewards = {27100101}}
        end,
        BuyGiftReq = function(msg)
          savedProfile.localGiftRequest = msg.giftId
          return {goods = {{item = {tupleType = 1, itemId = 21000001, count = 20, uid = 100003}, changeItem = {}, isNew = true}},
            gifts = {{giftId = msg.giftId, getStamp = 1, rewards = {}, boughtNum = 1}}, canRewards = {}}
        end,
        GetGiftRewardReq = function(_msg)
          return {goods = {{item = {tupleType = 1, itemId = 21090001, count = 1, uid = 100002}, changeItem = {}, isNew = true}},
            gifts = {{giftId = 27000100, getStamp = 1, rewards = {27100101}, boughtNum = 1}}, canRewards = {}}
        end,
        MonthCardDailyRewardReq = function(_msg)
          return {reward = {{tupleType = 1, itemId = 21000001, count = 150, uid = 1},
            {tupleType = 1, itemId = 21110003, count = 2, uid = 2}}, monthCardReward = {[1] = true}}
        end,
      },
    }
  end}
end
package.preload["OfflineDispatch"] = function()
  return {new = function(_store, session)
    assert(session == bootSession, "dispatch receives persistent boot session")
    return {
      localSimulation = true,
      initialize_profile = function() end,
      handlers = {
        GetDispatchInfoReq = function(_msg) return {groups = {}, level = 1, exp = 0} end,
        StartDispatchInfoReq = function(msg)
          return {groups = {{groupId = msg.groupId, rewardId = msg.rewardId, cards = msg.cards,
            overStamp = 14400, isExtra = msg.extraPos > 0}}}
        end,
        RewardDispatchInfoReq = function(_msg)
          return {drops = {{item = {tupleType = 1, itemId = 21000022, count = 50, uid = 0}, changeItem = {}, isNew = false}},
            groups = {}, level = 1, exp = 50}
        end,
        CancelDispatchInfoReq = function(_msg) return {groups = {}} end,
      },
    }
  end}
end
package.preload["OfflineArchive"] = function()
  return {new = function(_root)
    return {
      available = false,
      active = false,
      responses = {},
      load = function(name)
        assert(name == "EnterGameRsp")
        return {data = {settings = '{"archive":1}'}}
      end,
      response = function(self, name)
        if not self.active then return nil end
        return self.responses[name]
      end,
      seed_profile = function(_self, _profile) error("incomplete archive cannot seed") end,
      seed_research_profile = function(_self, _profile) return false end,
    }
  end}
end

local delayed = {}
local responses = {}
local waiterCalls = {}
Net = {
  msgSequence = 1,
  isConnect = false,
  isReconnect = false,
  isReconnectOk = false,
  resendEnable = false,
  AddListener = function() end,
  LuaMsgDispatcher = function(command, envelope)
    table.insert(responses, {command = command, envelope = envelope})
  end,
}
function Net.OnConnected()
  Net.isConnect = true
  LoginService.EnterGameReq()
end
package.preload["Net"] = function() return Net end

package.preload["MsgWaiter"] = function()
  MsgWaiter = function(waitName, sendName, timeout, sequence, callback, errorCallback)
    table.insert(waiterCalls, {
      waitName = waitName, sendName = sendName, sequence = sequence,
      callback = callback, errorCallback = errorCallback,
    })
  end
  return {
    HideWaitingWindow = function() end,
    ShowWaitingWindow = function() end,
  }
end

LoginData = {
  openId = nil,
  token = nil,
  ClearData = function()
    LoginData.openId = nil
    LoginData.token = nil
    LoginData.serverTime = 0
    LoginData.gameTimescale = 1
    LoginData.nextRefreshDaySec = 0
  end,
  SaveLoginData = function(value)
    LoginData.openId = value.openId
    LoginData.token = value.token
  end,
  SetSeverTime = function(value) LoginData.serverTime = value end,
  GetCurServerTime = function() return LoginData.serverTime end,
  SetSeverVersion = function(value) LoginData.svrVersion = value end,
  SetTimeScale = function(value) LoginData.gameTimescale = value end,
  SetRefreshDaySec = function(value) LoginData.nextRefreshDaySec = value end,
  SaveTimezoneOffset = function(value) LoginData.timezoneOffset = value end,
}
LoginMgr = {
  canTouch = false,
  InitLoginStatus = function() LoginMgr.initialized = true end,
}
LoginService = {}
function LoginService.EnterGameReq()
  Net.Send("EnterGameReq", {
    token = LoginData.token,
    openId = LoginData.openId,
  })
end
function LoginService.DealEnterGameRsp(_msg)
  ActorMgr.EnterHome()
end
package.preload["LoginWindow"] = function() return {} end
LeanTween = {
  delayedCall = function(_seconds, callback)
    table.insert(delayed, callback)
    return 1
  end,
}
ActorMgr = {necessaryInfoSuccess = false, EnterHome = function() end}
RedDotData = {Init = function() end}
ActorData = {
  ClearData = function() end,
  cardList = {},
  SaveItemData = function(data)
    ActorData.savedItems = data.items
    ActorData.itemSyncs = (ActorData.itemSyncs or 0) + 1
  end,
  GetItems = function() return ActorData.savedItems or {} end,
  GetCardList = function() return ActorData.cardList end,
  UpdateCard = function(data)
    for _, card in ipairs(data.addCardList or {}) do
      local found = false
      for index, existing in ipairs(ActorData.cardList) do
        if existing.cardUid == card.cardUid then
          ActorData.cardList[index] = card
          found = true
          break
        end
      end
      if not found then table.insert(ActorData.cardList, card) end
    end
    ActorData.cardSyncKey = data.syncKey
  end,
}
dofile(root .. "/outputs/game-source-134405/CardData.lua")
dofile(root .. "/outputs/game-source-134405/ActorService.lua")
RedDotMgr = {UpdateNode = function(_kind) RedDotMgr.cardUpdates = (RedDotMgr.cardUpdates or 0) + 1 end}
RED_DOT_DATA_TYPE = {CARD = "card"}
SettingUtil = {ParseSetting = function() end}
WindowMsgEnum = {Common = {E_MSG_ITEM_CHANGE = "item-change", E_MSG_CARD_CHANGE = "card-change"}}
UIMgr = {
  CloseWindow = function() end,
  IsWindowOpen = function() return false end,
  SendBroadcastMessage = function(_self, message)
    if message == "card-change" then
      UIMgr.lastCardMessage = message
    else
      UIMgr.lastItemMessage = message
    end
  end,
}
UIUtil = {ChangeLoginScreenEffectIn = function(callback) callback() end}
FloatTipsUtil = {ShowWarnTips = function(text) FloatTipsUtil.lastText = text end}
function ld(_name, callback)
  if callback then callback() end
end
GuildMgr = {GetServiceId = function() return "" end}
function requireSensitiveWord() end
GuideMgr = {jumpNewHand = false}
CS = {UnityEngine = {Application = {persistentDataPath = "/mem"}}}

local function flush()
  local current = delayed
  delayed = {}
  for _, callback in ipairs(current) do callback() end
end

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error((message or "assertion failed") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
  end
end

local worldBossCase = itemCase and itemCase:match("^world%-boss%-(.+)$")
if worldBossCase then
  dofile(root .. "/tests/lua/offline_world_boss_test.lua")(root, worldBossCase, arg[3], arg[4], flush, assertEqual)
  return
end

local arenaCase = itemCase and itemCase:match("^arena%-(.+)$")
if arenaCase then
  dofile(root .. "/tests/lua/offline_arena_test.lua")(root, arenaCase, arg[3], arg[4], flush, assertEqual)
  return
end

local battleRewardCase = itemCase and itemCase:match("^battle%-reward%-(.+)$")
if battleRewardCase then
  dofile(root .. "/tests/lua/offline_battle_reward_evidence_test.lua")(
    root, battleRewardCase, arg[3], responses, assertEqual)
  return
end

local gachaCase = itemCase and itemCase:match("^gacha%-(.+)$")
if gachaCase then
  dofile(root .. "/tests/lua/offline_gacha_wire_test.lua")(
    root, gachaCase, arg[3], responses, assertEqual)
  return
end

local collectionCase = itemCase and itemCase:match("^collection%-(.+)$")
if collectionCase then
  dofile(root .. "/tests/lua/offline_card_collection_test.lua")(
    root, collectionCase, arg[3], assertEqual)
  return
end

local expeditionCase = itemCase and itemCase:match("^expedition%-(.+)$")
if expeditionCase then
  dofile(root .. "/tests/lua/offline_expedition_test.lua")(
    root, expeditionCase, arg[3], responses, assertEqual)
  return
end

local mini2Case = itemCase and itemCase:match("^historical%-mini2%-(.+)$")
local mini1Case = itemCase and itemCase:match("^historical%-mini1%-(.+)$")
local marketCase = itemCase and itemCase:match("^historical%-market%-(.+)$")
if mini2Case or mini1Case or marketCase then
  dofile(root .. "/tests/lua/offline_historical_mini2_test.lua")(
    root, mini2Case or mini1Case or marketCase, arg[3], assertEqual, arg[4], mini1Case ~= nil, marketCase ~= nil)
  return
end

local musicCase = itemCase and itemCase:match("^music%-(.+)$")
if musicCase then
  dofile(root .. "/tests/lua/offline_music_preferences_test.lua")(root, musicCase, arg[3], assertEqual, function(session)
    bootSession = session
  end)
  print("OFFLINE_MUSIC_PREFERENCES_OK " .. musicCase)
  return
end

if itemCase then
  local source = root .. "/outputs/game-source-134405/"
  local badgeCase = itemCase:match("^badge%-(.+)$")
  local ownedCardCase = itemCase:match("^owned%-card%-(.+)$")
  Json = dofile(source .. "Json.lua")
  Application = CS.UnityEngine.Application
  local savedFiles = {}
  CS.System = {IO = {
    Directory = {CreateDirectory = function() end},
    File = {
      Exists = function(path) return savedFiles[path] ~= nil end,
      ReadAllText = function(path) return assert(savedFiles[path]) end,
      WriteAllText = function(path, text) savedFiles[path] = text end,
      Copy = function(from, to) savedFiles[to] = assert(savedFiles[from]) end,
      Delete = function(path) savedFiles[path] = nil end,
    },
  }}
  local archivedKey = 418719183602225007
  local archivedCurrencyId = 21000001
  local realOpen = io.open
  local archiveBodies = {
    EnterGameRsp = {actorExist = true, actor = {uin = 109, name = "Archive", level = 1, changeNameCount = 1}},
    GetSceneInfoRsp = {sceneInfos = {{sceneType = 1, curChapterInfo = {chapterId = 50000101}}}},
    GetAllCardsRsp = {cardList = {{cardUid = 418719183602225006, cardId = 102}}},
    GetItemsRsp = {items = {{uin = 109, itemUid = 1, itemId = archivedCurrencyId, count = 340}}, syncKey = archivedKey},
  }
  io.open = function(path, mode)
    local archiveName = path:match("^/mem/StarfallOffline/archive/(%w+)%.pb$")
    if mode == "rb" and archiveBodies[archiveName] then
      return {read = function() return "archived:" .. archiveName end, close = function() end}
    end
    if (badgeCase or ownedCardCase) and path:sub(1, 5) ~= "/mem/" then return realOpen(path, mode) end
    return nil
  end
  require("pb").decode = function(name, body)
    if type(body) == "string" then
      assert(body == "archived:" .. name, "archive body has the expected schema")
      return archiveBodies[name]
    end
    return body
  end
  package.preload["OfflineProfile"] = nil
  package.preload["OfflineArchive"] = nil
  TableData = {GetConfig = function(id, name)
    if name == "BaseFixed" and id == 70010010 then return {array_value = "1:21000001:300"} end
    if name == "BaseItem" and id == archivedCurrencyId then return {type = 1} end
  end}
  local bagSourceUid = 9007199254741093
  if itemCase == "bag-consumers" then
    package.path = source .. "?.lua;" .. package.path
    TableData = require("TableData")
    archiveBodies.GetItemsRsp.items = {
      {uin=109,itemUid=1,itemId=21000001,count=340,expireStamp=0},
      {uin=109,itemUid=bagSourceUid,itemId=21000002,count=2,expireStamp=0},
      {uin=109,itemUid=bagSourceUid+1,itemId=21000311,count=2,expireStamp=0},
      {uin=109,itemUid=bagSourceUid+2,itemId=21000313,count=1,expireStamp=0},
      {uin=109,itemUid=bagSourceUid+3,itemId=21090101,count=1,expireStamp=0},
    }
  elseif badgeCase or ownedCardCase then
    package.path = source .. "?.lua;" .. package.path
    TableData = require("TableData")
    COMMON_ITEM_ID = {GAME_COIN = 21000003, ENERGY = 21000004}
    local testCS, stdoutPrint = CS, print
    CS = nil
    require("Util")
    CS, print = testCS, stdoutPrint
    ProtoEnum.ATTR_ID = {HP = 40000101, MAX_HP = 40000102}
    if badgeCase then package.preload["OfflineBadges"] = nil end
    package.preload["OfflineEnergy"] = nil
    CS.System.IO = dofile(root .. "/tests/lua/offline_badge_evidence_boundary_test.lua").disk_io(arg[3])
  elseif itemCase == "chapter-reward-consumers" then
    package.path = source .. "?.lua;" .. package.path
    TableData = require("TableData")
    archiveBodies.GetSceneInfoRsp = {sceneInfos = {{sceneType = 1, currentChapter = 50000102,
      currentStage = 50110201, rewardedChapter = 0,
      curChapterInfo = {chapterId = 50000102, stageOpenProgress = 50110201, stages = {}}}}}
  end
  UIMgr.HideWindow = function() end
  WinResConfig = {NetCheckWindow = {name = "NetCheck"}}
  UILayer = {NetCheck = 1}
  OpenWindow = function() end
  local waiter = dofile(source .. "MsgWaiter.lua")
  package.loaded["MsgWaiter"] = waiter
  dofile(source .. "ActorData.lua")

  local capture = Net.LuaMsgDispatcher
  local consumedSyncs = 0
  local bagObserved, extraListeners
  Net.LuaMsgDispatcher = function(command, envelope)
    capture(command, envelope)
    local name = Proto.MsgNameByID[command]
    local head = envelope.head
    if bagObserved then bagObserved(name, envelope) end
    local alreadyDelivered, callback = waiter.ReceiveMsg(command, head.sequence, head.retCode)
    if alreadyDelivered or head.retCode ~= 0 then return end
    if name == "GetItemsRsp" then
      ActorService.DealGetItemsRsp(require("pb").decode(name, envelope.body))
    elseif name == "SyncItemsRsp" then
      consumedSyncs = consumedSyncs + 1
      ActorService.DealSyncItemsRsp(envelope.body)
    end
    if extraListeners and extraListeners[name] then extraListeners[name](require("pb").decode(name, envelope.body)) end
    if callback then callback(require("pb").decode(name, envelope.body)) end
  end

  local offline = require("OfflineBootstrap")
  assert(offline.archive.active, "the real archive reader activated the archive slot")
  ActorService.GetItemsReq()
  flush()
  assertEqual(ActorData.GetItemSyncKey(), archivedKey, "initial unchanged inventory replays the original archive key")

  local sequence = Net.msgSequence
  ActorService.SyncItemsReq()
  assertEqual(consumedSyncs, 0, "the first synchronization has not reached the original consumer")
  if itemCase == "sync-interleave" then
    ActorService.ChangeNameReq("Renamed")
    assertEqual(ActorData.GetItemCount(archivedCurrencyId), 40, "same-frame paid rename updated the real item cache")
    assertEqual(offline.store.load().items[1].count, 40, "same-frame spend persisted")
    flush()
    assertEqual(consumedSyncs, 1, "the earlier first reply reached the original consumer")
    assertEqual(ActorData.GetItemCount(archivedCurrencyId), 40, "first delayed synchronization must not undo a newer spend")
    assertEqual(ActorData.GetItemSyncKey(), offline.store.load().itemSyncKey, "latest sync key remains authoritative")

    local revision = offline.store.revision()
    Net.Send("SyncItemsReq", {syncKey = archivedKey}, nil, nil, sequence, true)
    flush()
    assertEqual(consumedSyncs, 1, "the real waiter discards a response already consumed for this sequence")
    assertEqual(offline.store.revision(), revision, "a retransmission does not settle the key again")
  elseif itemCase == "archive-item-restart" then
    flush()
    local synchronizedKey = ActorData.GetItemSyncKey()
    assertEqual(synchronizedKey, offline.store.load().itemSyncKey, "item sync key persisted before restart")
    assert(synchronizedKey ~= archivedKey and not offline.store.load().itemsDirty, "sync did not change item ownership")

    bootSession = 2
    waiter.Destroy()
    package.loaded["OfflineBootstrap"] = nil
    local restarted = require("OfflineBootstrap")
    assert(restarted.archive.active and restarted.transactionSession == 2, "real archive and store reopened")
    ActorService.GetItemsReq()
    flush()
    assertEqual(ActorData.GetItemCount(archivedCurrencyId), 340, "restarted inventory retains the archived quantity")
    assertEqual(ActorData.GetItemSyncKey(), synchronizedKey, "restarted inventory must not restore the historical archive key")
  elseif itemCase == "bag-consumers" then
    flush()
    require("BagService")
    assertEqual(ActorData.GetItemCount(21000002),2,"original archive import includes exact int64 source UID")
    bagObserved=function(name,envelope)
      if name=="UseItemRsp" and envelope.head.retCode==0 then
        assertEqual(ActorData.GetItemCount(21000002),0,"real ActorData removes spent source before callback dispatch")
        assertEqual(ActorData.GetItemCount(21000001),580,"real inventory is already updated before callback dispatch")
      end
    end
    BagService.UseItemReq(tostring(bagSourceUid),2,nil)
    flush()
    assertEqual(responses[#responses].envelope.body.items[1].item.count,240,"real sender receives actual DropTuple")
    local rev=offline.store.revision()
    UIMgr.lastItemMessage=nil
    BagService.UseItemReq(bagSourceUid+3,1,nil)
    flush()
    assertEqual(responses[#responses].envelope.head.retCode,-1000,"unknown pool rejected on real consumer path")
    assertEqual(offline.store.revision(),rev,"rejected real path has no persisted write")
    assertEqual(UIMgr.lastItemMessage,nil,"rejected real path has no inventory broadcast")
    local sourceProto=dofile(source.."Proto.lua")
    for name,value in pairs(sourceProto.MsgName) do Proto.MsgName[name]=value end
    extraListeners={}
    Net.AddListener=function(name,listener) extraListeners[name]=listener end
    Net.RemoveListener=function() end
    AbyssExploreMgr={Exists=function() return true end}
    WinResConfig.AbyssShopWindow={name="AbyssShop"}
    WindowMsgEnum.AbyssShopWindow={ITEMS_SOLD="items-sold"}
    local refreshes=0
    UIMgr.SendWindowMessage=function(_,window,message)
      assertEqual(window,"AbyssShop","original exploration listener targets the actual shop")
      assertEqual(message,"items-sold","original listener emits inventory refresh")
      assertEqual(ActorData.GetItemCount(21000301),2,"real exploration inventory updated before listener")
      assertEqual(ActorData.GetItemCount(21000302),1,"all batch awards updated before listener")
      refreshes=refreshes+1
    end
    local service=dofile(source.."AbyssExploreService.lua")
    service.Init()
    service.SellItemsReq({[bagSourceUid+1]=2,[bagSourceUid+2]=1})
    flush()
    assertEqual(refreshes,1,"unchanged exploration success listener refreshed once")
    assertEqual(ActorData.GetItemCount(21000311),0,"real consumer deleted first batch source")
    assertEqual(ActorData.GetItemCount(21000313),0,"real consumer deleted second batch source")
    ActorService.GetItemsReq()
    flush()
    assertEqual(ActorData.GetItemCount(21000001),580,"real full read does not restore archived balance")
    bagObserved,extraListeners=nil,nil
    bootSession=2
    waiter.Destroy()
    dofile(source.."ActorData.lua") -- A fresh runtime module, as in a process restart.
    package.loaded["OfflineBootstrap"]=nil
    local restarted=require("OfflineBootstrap")
    ActorService.GetItemsReq()
    flush()
    assertEqual(restarted.transactionSession,2,"real profile reopened in new boot session")
    assertEqual(ActorData.GetItemCount(21000002),0,"restart keeps consumed source deleted")
    assertEqual(ActorData.GetItemCount(21000001),580,"restart retains earned currency")
    assertEqual(ActorData.GetItemCount(21000301),2,"restart retains exploration exchange")
  elseif ownedCardCase then
    flush()
    dofile(root .. "/tests/lua/offline_owned_card_choice_test.lua").check(ownedCardCase, offline, flush, responses, assertEqual)
  elseif badgeCase then
    flush()
    extraListeners = {}
    Net.AddListener = function(name, listener) extraListeners[name] = listener end
    dofile(root .. "/tests/lua/offline_badge_evidence_boundary_test.lua").check(
      badgeCase, offline, flush, responses, assertEqual)
  elseif itemCase == "chapter-reward-consumers" then
    flush()
    assertEqual(offline.store.load().sceneDirty, nil, "archive initially uses historical scene body")
    extraListeners = {}
    Net.AddListener = function(name, listener) extraListeners[name] = listener end
    WindowMsgEnum.Adventure = {REFRESH_MAP = "refresh-map"}
    WinResConfig.AdventureWindow = {name = "adventure"}
    WinResConfig.GetItemTipsWindow = {name = "item-tips"}
    UIMgr.SendWindowMessage = function() end
    RedDotMgr = {UpdateNode = function() end}
    RED_DOT_DATA_TYPE = {ADVENTURE = "adventure"}
    ProtoEnum.TUPLE_TYPE = {ITEM = 1, CARD = 2, BADGE = 3, BGM = 4, T_FASHION = 5}
    GetItemTips = require("GetItemTips")
    require("AdventureData")
    require("AdventureService")
    local shown = 0
    OpenWindow = function(name, _, items, keepOrder)
      if name == WinResConfig.NetCheckWindow.name then return end
      assertEqual(name, "item-tips", "original consumer opens the reward window")
      assertEqual(keepOrder, true, "original selection preserves reward order")
      assertEqual(#items, 3, "original consumer receives all ItemTuple awards")
      assertEqual(items[1].count, 500, "original reward tip sees the chapter award")
      assertEqual(ActorData.GetItemCount(21000001), 840, "cache is synchronized before the reward listener")
      assertEqual(ActorData.GetItemCount(21000003), 20000, "coin cache is synchronized before listener")
      assertEqual(ActorData.GetItemCount(21010001), 10000, "experience item cache is synchronized before listener")
      shown = shown + 1
    end
    AdventureService.GetSceneInfoReq({1})
    flush()
    assertEqual(AdventureData.GetSceneData(1).rewardedChapter, 0, "real client reads original archived scene")
    local revision, energySyncs = offline.store.revision(), offline.energy.syncCalls
    AdventureService.FetchSceneChapterRewardReq(50000101, 1)
    assertEqual(ActorData.GetItemCount(21000001), 840, "chapter award updates inventory before delayed reply")
    flush()
    assertEqual(responses[#responses].command, 101506, "response uses original message number")
    assertEqual(responses[#responses].envelope.head.retCode, 0, "original chapter RPC is routed")
    assertEqual(shown, 1, "original GetItemTips consumed reward once")
    assertEqual(AdventureData.GetSceneData(1).rewardedChapter, 50000101, "original AdventureData saved claim marker")
    assertEqual(offline.store.revision(), revision + 1, "original chain uses one persistent write")
    assertEqual(offline.energy.syncCalls, energySyncs, "claim never triggers independent energy advance")

    revision = offline.store.revision()
    AdventureService.FetchSceneChapterRewardReq(50000101, 2)
    flush()
    assertEqual(responses[#responses].envelope.head.retCode, -1000, "other scene explicitly deferred")
    assert(FloatTipsUtil.lastText:find("场景", 1, true), "other scene uses the specific unavailable notice")
    assertEqual(next(responses[#responses].envelope.body), nil, "unavailable detail stays out of protocol body")
    assertEqual(offline.store.revision(), revision, "failed claim did not save")
    assertEqual(offline.energy.syncCalls, energySyncs, "failed claim never advances energy time")
    assertEqual(shown, 1, "failure does not open a reward window")

    bootSession = 2
    waiter.Destroy()
    AdventureData.ClearData()
    dofile(source .. "ActorData.lua")
    package.loaded["OfflineBootstrap"] = nil
    local restarted = require("OfflineBootstrap")
    AdventureService.GetSceneInfoReq({1})
    ActorService.GetItemsReq()
    flush()
    assertEqual(restarted.transactionSession, 2, "archive profile reopened in new boot session")
    assertEqual(AdventureData.GetSceneData(1).rewardedChapter, 50000101, "cold query retains chapter claim")
    assertEqual(AdventureData.GetSceneData(1).currentStage, 50110201, "cold query retains current stage")
    assertEqual(ActorData.GetItemCount(21000001), 840, "cold query retains currency award")
  else
    error("unknown item case")
  end
  print("OFFLINE_ITEM_DELIVERY_OK " .. itemCase)
  return
end

local offline = require("OfflineBootstrap")

assertEqual(type(offline), "table", "offline module")
assertEqual(LoginData.openId, "offline-local", "local openId")
assertEqual(LoginData.token, "offline-token", "local token")

offline.startLogin()
assertEqual(LoginData.timezoneOffset, 0, "timezone offset initialized before connect")
assertEqual(LoginData.serverTime > 0, true, "server time initialized before connect")
assertEqual(LoginData.gameTimescale, 1, "game timescale initialized before connect")
assertEqual(LoginData.nextRefreshDaySec > LoginData.serverTime, true, "refresh day initialized")
assertEqual(GuideMgr.jumpNewHand, true, "research slice skips incompatible guide")
assertEqual(#waiterCalls, 1, "waiter registered before response")
assertEqual(waiterCalls[1].sendName, "EnterGameReq", "enter waiter")
assertEqual(#responses, 0, "response must be asynchronous")
flush()
assertEqual(#responses, 1, "enter response")
assertEqual(responses[1].command, 101002, "enter response command")
assertEqual(responses[1].envelope.head.retCode, 0, "enter retCode")
assertEqual(responses[1].envelope.body.actorExist, true, "actor exists")
assertEqual(responses[1].envelope.body.actor.name, "单机玩家", "local actor name")

Net.Send("GetItemsReq", {})
flush()
assertEqual(#responses, 2, "items response")
assertEqual(responses[2].command, 101301, "items response command")
assertEqual(#responses[2].envelope.body.items, 1, "new profile stamina")
assertEqual(responses[2].envelope.body.items[1].count, 100, "initial stamina count")

Net.Send("CheckFeatureOpenReq", {featureIds = {10, 20}})
flush()
assertEqual(#responses, 3, "feature response")
assertEqual(responses[3].envelope.body.featureIds[2], 20, "feature echo")
assertEqual(#responses[3].envelope.body.openFeatureIds, 0, "new profile closed features")

Net.Send("ChallengeStageReq", {})
flush()
assertEqual(#responses, 4, "unimplemented response")
assertEqual(responses[4].envelope.head.retCode, -1000, "unimplemented uses an offline-specific error, not a server account error")
assertEqual(FloatTipsUtil.lastText, "离线功能尚未实现：ChallengeStageReq", "unimplemented message names the real reason")
assertEqual(offline.unimplemented[1], "ChallengeStageReq", "unimplemented recorded")

Net.Send("GetGachaInfoReq", {})
flush()
assertEqual(#responses, 5, "gacha empty success")
assertEqual(responses[5].envelope.head.retCode, 0, "gacha retCode")
Net.Send("GetAllCardFashionReq", {})
flush()
assertEqual(#responses, 6, "fashion empty success")
assertEqual(responses[6].envelope.head.retCode, 0, "fashion retCode")
Net.Send("GetCarnivalInfoReq", {})
flush()
assertEqual(#responses, 7, "carnival empty success")
assertEqual(responses[7].envelope.head.retCode, 0, "carnival retCode")

offline.archive.available = true
offline.archive.active = true
offline.archive.responses = {
  EnterGameRsp = {_offlineRawBody = "enter-wire"},
  GetSceneInfoRsp = {_offlineRawBody = "scene-wire"},
  GetAllCardsRsp = {_offlineRawBody = "cards-wire"},
}
Net.Send("GetSceneInfoReq", {sceneTypes = {1}})
flush()
assertEqual(responses[8].envelope.body, "scene-wire", "unchanged scene uses exact archived wire")
savedProfile.sceneDirty = true
savedProfile.sceneInfos[1].curChapterInfo = {chapterId = 50000103, stages = {}}
Net.Send("GetSceneInfoReq", {sceneTypes = {1}})
flush()
assertEqual(responses[9].envelope.body.curChapterInfo, nil, "scene is wrapped in sceneInfos")
assertEqual(responses[9].envelope.body.sceneInfos[1].curChapterInfo.chapterId, 50000103, "changed scene uses local profile")
Net.Send("GetSceneInfoReq", {sceneTypes = {2}})
flush()
assert(responses[10].envelope.body ~= "scene-wire", "mainline archive cannot answer another scene")
Net.Send("GetAllCardsReq", {})
flush()
assertEqual(responses[11].envelope.body, "cards-wire", "unchanged cards use exact archived wire")
Net.Send("EnterGameReq", {})
flush()
assertEqual(responses[12].envelope.body.actor.name, "单机玩家", "login always uses current local actor")
assert(responses[12].envelope.body ~= "enter-wire", "login must not replay stale actor")

Proto.MsgIdByName.GetLimitChallengeInfoReq = 18001
Proto.MsgNameByID[118001] = "GetLimitChallengeInfoRsp"
Net.Send("GetLimitChallengeInfoReq", {})
flush()
assertEqual(responses[13].envelope.head.retCode, 0, "inactive local limited activity is not an RPC failure")
assertEqual(responses[13].envelope.body.activityId, 0, "no invented limited activity")
assertEqual(#responses[13].envelope.body.passStages, 0, "no invented limited stages")
assertEqual(#responses[13].envelope.body.tasks, 0, "no invented limited tasks")

offline.archive.responses.GetSceneInfoHomeRsp = {_offlineRawBody = "home-scene-wire"}
offline.archive.responses.GetChapterStageRsp = {_offlineRawBody = "chapter-wire"}
savedProfile.sceneDirty = false
savedProfile.sceneInfos[2] = {sceneType = 2, curChapterInfo = {chapterId = 50000202}}
Net.Send("GetSceneInfoReq", {sceneTypes = {2, 1}})
flush()
assertEqual(responses[14].envelope.body, "home-scene-wire", "home scene response uses exact archived wire")
savedProfile.sceneDirty = true
savedProfile.sceneInfos[2] = nil
Net.Send("GetSceneInfoReq", {sceneTypes = {2}})
flush()
assertEqual(responses[15].envelope.head.retCode, -1, "missing scene type is explicit")
Proto.MsgIdByName.GetChapterStageReq = 1502
Proto.MsgNameByID[101502] = "GetChapterStageRsp"
Net.Send("GetChapterStageReq", {chapterIds = {50000101}})
flush()
assertEqual(responses[16].envelope.body, "chapter-wire", "first chapter uses exact archived wire")

offline.archive.responses.GetItemsRsp = {_offlineRawBody = "items-wire"}
savedProfile.itemsDirty = false
Net.Send("GetItemsReq", {})
flush()
assertEqual(responses[17].envelope.body, "items-wire", "unchanged items use exact archived wire")
savedProfile.items[1].count = 95
savedProfile.itemsDirty = true
Net.Send("GetItemsReq", {})
flush()
assertEqual(responses[18].envelope.body.items[1].count, 95, "spent stamina never replays old archive")

offline.archive.responses.GetShopInfoRsp = {_offlineRawBody = "shop-wire"}
Net.Send("GetShopInfoReq", {types = {1, 2, 7}})
flush()
assertEqual(responses[19].envelope.body, "shop-wire", "shop archive preserves all protobuf fields")

offline.archive.responses.GetSelfDetailInfoRsp = {_offlineRawBody = "self-detail-wire"}
savedProfile.selfDetail = {currentStage = 50110307, winCount = 9, killMobCount = 12}
savedProfile.sceneDirty = false
Net.Send("GetSelfDetailInfoReq", {})
flush()
assertEqual(responses[20].envelope.body, "self-detail-wire", "unchanged detail uses exact archived wire")
savedProfile.sceneDirty = true
savedProfile.sceneInfos[1].currentStage = 50110307
Net.Send("GetSelfDetailInfoReq", {})
flush()
assertEqual(responses[21].envelope.body.currentStage, 50110307, "detail follows real current stage")
assertEqual(responses[21].envelope.body.winCount, 9, "detail preserves archived win count")
assertEqual(responses[21].envelope.body.killMobCount, 12, "detail preserves archived kill count")

offline.archive.responses.GetChapterStage50000102Rsp = {_offlineRawBody = "chapter-two-wire"}
savedProfile.chapterDirty = false
Net.Send("GetChapterStageReq", {chapterIds = {50000102}})
flush()
assertEqual(responses[22].envelope.body, "chapter-two-wire", "second chapter uses exact archived wire")
savedProfile.chapterDirty = true
savedProfile.chapters = {[50000102] = {chapterId = 50000102, stageOpenProgress = 50110204}}
Net.Send("GetChapterStageReq", {chapterIds = {50000102}})
flush()
assertEqual(responses[23].envelope.body.sceneChapters[1].stageOpenProgress, 50110204, "changed chapter uses local state")

savedProfile.sceneDirty = false
savedProfile.selfDetailDirty = true
savedProfile.selfDetail.winCount = 10
Net.Send("GetSelfDetailInfoReq", {})
flush()
assertEqual(responses[24].envelope.body.winCount, 10, "detail dirty state prevents stale wire replay")
Net.Send("CheckFeatureOpenReq", {featureIds = {30, 40}})
flush()
assertEqual(responses[25].envelope.body.openFeatureIds[2], 40, "veteran mode opens all system entries")

offline.archive.responses.GetCardAllTeamRsp = {_offlineRawBody = "empty-teams-wire"}
savedProfile.teamsDirty = false
Net.Send("GetCardAllTeamReq", {})
flush()
assertEqual(responses[26].envelope.body, "empty-teams-wire", "real empty team archive remains valid")
Net.Send("SetCardTeamReq", {teamId = 1, cardIds = {10000227}, name = "主力"})
flush()
assertEqual(responses[27].envelope.body.teamInfo.cardIds[1], 10000227, "team save response forwarded")
Net.Send("GetCardAllTeamReq", {})
flush()
assertEqual(responses[28].envelope.body.teams[1].teamId, 1, "saved team prevents empty archive replay")
Net.Send("ChangeCardTeamNameReq", {teamId = 1, name = "二队"})
flush()
assertEqual(responses[29].envelope.body.teamInfo.name, "二队", "team rename forwarded")
assertEqual(responses[29].envelope.body.teamInfo.cardIds[1], 10000227, "team rename preserves cards")

savedProfile.cardList[1] = {cardId = 10000117, level = 40}
savedProfile.cardsDirty = false
Net.Send("LevelupCardReq", {cardId = 10000117, itemUid2Count = {[42] = 1}})
flush()
assertEqual(responses[30].envelope.body.updateInfo.basic[1], 41, "level-up incremental response forwarded")
Net.Send("GetAllCardsReq", {})
flush()
assertEqual(responses[31].envelope.body.cardList[1].level, 41, "level-up prevents old card archive replay")
Net.Send("ChangeCardFashionReq", {cardId = 10000117, fashionId = 12001191})
flush()
assertEqual(responses[32].envelope.body.updateInfo.basic[8], 12001191, "fashion incremental response forwarded")

local originalTime = os.time
os.time = function() return 1700000000 end
Net.Send("HeartBeatReq", {})
flush()
os.time = originalTime
local nextReset = require("OfflineTime").next_daily_reset(1700000000)
assertEqual(responses[33].envelope.body.nextRreshDaySec, nextReset, "heartbeat uses actual next 05:00")
assert(responses[33].envelope.body.nextRreshDaySec ~= 1700086400, "heartbeat must not add a flat day")
assert(offline.energy.syncCalls > 0, "energy recovery is synchronized with requests")
Net.Send("GetEnergyRecoverInfoReq", {})
flush()
assertEqual(responses[34].envelope.body.info.energyRecoverLimit, 184, "energy recovery cap")
assertEqual(responses[34].envelope.body.info.maxBuyTimes, 8, "energy buy count cap")
Net.Send("BuyCountResourceReq", {timesType = 1, count = 1})
flush()
assertEqual(responses[35].envelope.body.cntResources[1], 1, "energy buy count response")
assert(ActorData.itemSyncs and ActorData.itemSyncs > 0, "successful purchase refreshes original item cache")
assertEqual(ActorData.savedItems[1].count, 284, "original cache reads updated energy")
assertEqual(UIMgr.lastItemMessage, "item-change", "item change broadcast sent")
Net.Send("ExchangeEnergyReq", {items = {[42] = 1}})
flush()
assertEqual(responses[36].envelope.head.retCode, 0, "energy exchange forwarded")
Net.Send("BuyShopGoodsReq", {gridId = 23110101, num = 1})
flush()
assertEqual(responses[37].envelope.body.goods[1].count, 5000, "shop grants real item tuple")
assertEqual(responses[37].envelope.body.shop.goods[1].boughtNum, 1, "shop purchase count updated")
Net.Send("QualityUpCardReq", {cardId = 10000117})
flush()
assertEqual(responses[38].envelope.body.updateInfo.basic[2], 1, "quality-up incremental response")
Net.Send("LevelupCardSkillReq", {cardId = 10000117, skillId = 41011101})
flush()
assertEqual(responses[39].envelope.body.updateInfo.skill2Level[41011101], 2, "skill-up incremental response")
assertEqual(offline.tasks.loginEvents, 1, "one actual login event is recorded")
assert(offline.tasks.syncCalls > 0, "daily task state is synchronized at boot")
Net.Send("CommonTaskRewardReq", {rewardType = 0, rewardId = 1})
flush()
assertEqual(responses[40].envelope.body.goods[1].item.count, 20, "task reward drop tuple")
assertEqual(responses[40].envelope.body.dailyRewards[1], 1, "daily reward persisted in response")
Net.Send("CommonTaskReplaceReq", {index = 1, refreshStamp = 123})
flush()
assertEqual(responses[41].envelope.body.taskList[1].task.taskId, 70053102, "task replacement response")
Net.Send("GradeUpCardReq", {cardId = 10000117})
flush()
assertEqual(responses[42].envelope.body.updateInfo.basic[5], 3, "grade-up incremental response")
Net.Send("MultiGradeUpCardReq", {cardId = 10000117})
flush()
assertEqual(responses[43].envelope.body.updateInfo.basic[5], 5, "multi-grade-up incremental response")
Net.Send("WearBadgeReq", {badgeUidLst = {42}, cardId = 10000117})
flush()
assertEqual(responses[44].envelope.body.badgeInfos[1].badgeUid, 42, "wear badge plural response fields")
assertEqual(responses[44].envelope.body.cardInfos[1].power, 1958, "wear badge card update")
Net.Send("TakeoffBadgeReq", {badgeUidLst = {42}, cardId = 10000117})
flush()
assertEqual(responses[45].envelope.body.badgeInfo[1].badgeUid, 42, "takeoff badge singular response fields")
assertEqual(responses[45].envelope.body.cardInfo.cardId, 10000117, "takeoff card singular field")
Net.Send("LevelupBadgeReq", {badgeUid = 42, itemUid2Count = {[43] = 1}})
flush()
assertEqual(responses[46].envelope.body.badgeInfo.level, 2, "badge level-up response")
Net.Send("SetBadgeLockStateReq", {badgeUid = 42, locked = true})
flush()
assertEqual(responses[47].envelope.body.locked, true, "badge lock response")
savedProfile.badgeSyncKey = 7
savedProfile.cardSyncKey = 3
savedProfile.badgesDirty = true
savedProfile.cardsDirty = true
Net.Send("GetAllBadgesReq", {})
flush()
assertEqual(responses[48].envelope.body.syncKey, 7, "badge sync key follows local mutations")
Net.Send("GetAllCardsReq", {})
flush()
assertEqual(responses[49].envelope.body.syncKey, 3, "card sync key follows local mutations")
assertEqual(progressCalls[1], "LevelupCardReq", "successful growth emits consumption event")
local shopEvent = false
for _, name in ipairs(progressCalls) do
  if name == "BuyShopGoodsReq" then shopEvent = true end
end
assert(shopEvent, "successful shop purchase emits consumption event")
for _, name in ipairs(progressCalls) do
  assert(name ~= "GetAllCardsReq", "read-only request must not advance tasks")
end
Net.Send("DoGachaReq", {gachaMode = 24001021})
flush()
assertEqual(responses[50].command, 110502, "gacha refusal uses the ordinary response without a card notification")
assertEqual(responses[50].envelope.head.retCode, -1000, "gacha refusal uses the evidence error path")
Net.Send("GetGachaRecordsReq", {poolId = 24000002})
flush()
assertEqual(responses[51].envelope.body.records[1].recordId, 1, "local gacha record can be read")
assert(FloatTipsUtil.lastText:find("分配待核对", 1, true) ~= nil, "gacha explains the evidence boundary")
Net.Send("ActivitySignInReq", {activityId = 70060410})
flush()
assertEqual(responses[52].envelope.body.signInAct.curDay, 10, "activity sign-in response")
assertEqual(responses[52].envelope.body.rewards[1].itemId, 21000001, "activity sign-in reward item")
Net.Send("ActorSignInReq", {})
flush()
assertEqual(responses[53].envelope.body.reward.itemId, 21000004, "guild supply sign-in reward")
assertEqual(responses[53].envelope.body.allDay, 1, "guild supply sign-in day count")
Net.Send("RewardSupplyReq", {rewardId = 70073101, isRedeem = false})
flush()
assertEqual(responses[54].envelope.body.reward[1].item.itemId, 21000004, "supply reward energy")
assertEqual(responses[54].envelope.body.rewarded[1], 70073101, "supply rewarded list")
Net.Send("GetMyGuildInfoReq", {withMember = true, extData = "guild-entry"})
flush()
assertEqual(responses[55].envelope.head.retCode, 0, "local guild entry must have a real handler")
assertEqual(responses[55].envelope.body.extData, "guild-entry", "guild entry extData preserved")
assertEqual(responses[55].envelope.body.info.notice, "离线本地公会，无真人成员", "guild clearly labelled local")
assertEqual(responses[55].envelope.body.members[1].isOnline, false, "local guild does not fake an online member")
Net.Send("GetMyGuildSimpleInfoReq", {})
flush()
assertEqual(responses[56].envelope.body.guildUid, 88, "local guild simple entry")
Net.Send("GetGuildMembersReq", {simplify = true})
flush()
assertEqual(responses[57].envelope.body.memberUinLst[1], 10001, "local guild only contains the real player")
Net.Send("GetExpeditionInfoReq", {})
flush()
assertEqual(responses[58].envelope.head.retCode, -1000, "original expedition awaits evidence")
assertEqual(next(responses[58].envelope.body), nil, "bootstrap does not fabricate expedition records")
Net.Send("GetManorInfoReq", {mapId = 75000001})
flush()
assertEqual(responses[59].envelope.head.retCode, 0, "local exploration entry is wired")
assertEqual(responses[59].envelope.body.manorInfo.mapId, 75000001, "exploration returns the real map")
assertEqual(responses[59].envelope.body.allEvents[1].eventId, 76201103, "original dispatch remains wired")
Net.Send("ManorReportPositionReq", {mapId = 75000001, coordinate = "-2:-29"})
flush()
assertEqual(responses[60].envelope.head.retCode, 0, "position reporting is wired")
assertEqual(offline.exploration.localSimulation, true, "exploration marked as local simulation")
Net.Send("GetAllMailsReq", {mailSeq = 0})
flush()
assertEqual(responses[61].envelope.body.mailSeq, 1, "local mail list is wired")
assertEqual(responses[61].envelope.body.mails[1].mailUid, 1, "local mail entry is wired")
Net.Send("FetchMailAttachmentReq", {mailUid = 1})
flush()
assertEqual(responses[62].envelope.body.fetchedUidLst[1], 1, "local attachment claim is wired")
Net.Send("DeleteMailReq", {mailUid = 1})
flush()
assertEqual(responses[63].envelope.head.retCode, 0, "local mail deletion is wired")
Net.Send("MarkMailReadReq", {mailUid = 1})
flush()
assertEqual(responses[64].envelope.head.retCode, 0, "local read marker is wired")
assertEqual(offline.mail.localSimulation, true, "local mail is marked as local simulation")
Net.Send("GetPurchaseProductsReq", {productTypes = {3}, platformType = 1})
flush()
assertEqual(responses[65].envelope.body.list[1].id, 25000201, "local paid pack catalog is wired")
assertEqual(responses[65].envelope.body.list[1].shelfArea, 1, "local paid pack shelf is wired")
Net.Send("PurchaseBuyReq", {id = 25000201})
flush()
assertEqual(responses[66].envelope.body.reward[1].itemId, 21090002, "local paid pack reward is wired")
assertEqual(responses[66].envelope.body.limitRecord[25000201], 1, "local paid pack limit is wired")
assertEqual(savedProfile.localPurchaseRequest, 25000201, "purchase reaches the local handler")
Net.Send("PurchaseGetReq", {})
flush()
assertEqual(responses[67].envelope.head.retCode, 0, "local purchase records are wired")
Net.Send("CreatePayOrderReq", {productBaseId = 25000201})
flush()
assertEqual(responses[68].envelope.head.retCode, -1, "real payment is explicitly rejected")
assertEqual(savedProfile.payOrders, nil, "no real payment order is created")
assertEqual(offline.purchase.localFree, true, "paid packs are explicitly local and free")
assertEqual(offline.purchase.realPaymentDisabled, true, "real payment is disabled")
Net.Send("GetGiftInfoReq", {})
flush()
assertEqual(responses[69].envelope.body.gifts[1].giftId, 27000100, "first gift info is wired")
assertEqual(responses[69].envelope.body.canRewards[1], 27100101, "first gift available reward is wired")
Net.Send("GetGiftRewardReq", {gitfId = 27000100, stepId = 0})
flush()
assertEqual(responses[70].envelope.body.goods[1].item.itemId, 21090001, "first gift reward is wired")
assertEqual(responses[70].envelope.body.gifts[1].rewards[1], 27100101, "first gift claimed step is wired")
Net.Send("MonthCardDailyRewardReq", {cardType = 1})
flush()
assertEqual(responses[71].envelope.body.reward[1].count, 150, "monthly daily opal is wired")
assertEqual(responses[71].envelope.body.reward[2].itemId, 21110003, "monthly daily second item is wired")
assertEqual(responses[71].envelope.body.monthCardReward[1], true, "monthly daily state is wired")
Net.Send("BuyGiftReq", {giftId = 27000502})
flush()
assertEqual(responses[72].envelope.body.goods[1].item.itemId, 21000001, "daily free gift is wired")
assertEqual(responses[72].envelope.body.goods[1].item.count, 20, "daily free gift count is wired")
assertEqual(savedProfile.localGiftRequest, 27000502, "daily gift reaches the local handler")
Net.Send("ManorTriggerEventReq", {eventId = 76201103, gridId = 75101103, mapSubId = 7})
flush()
assertEqual(responses[73].envelope.body.event.eventId, 76201103, "dispatch event trigger is wired")
assertEqual(responses[73].envelope.body.event.coordinate, "-17:21", "dispatch event coordinate is wired")
Net.Send("GetDispatchInfoReq", {})
flush()
assertEqual(responses[74].envelope.body.level, 1, "dispatch info is wired")
assertEqual(responses[74].envelope.body.exp, 0, "dispatch exp is wired")
Net.Send("StartDispatchInfoReq", {groupId = 70073301, rewardId = 70075001, cards = {10000117}, extraPos = 0})
flush()
assertEqual(responses[75].envelope.body.groups[1].groupId, 70073301, "dispatch start is wired")
assertEqual(responses[75].envelope.body.groups[1].rewardId, 70075001, "dispatch reward id is wired")
Net.Send("RewardDispatchInfoReq", {groupId = 70073301})
flush()
assertEqual(responses[76].envelope.body.drops[1].item.itemId, 21000022, "dispatch settlement is wired")
assertEqual(responses[76].envelope.body.exp, 50, "dispatch settlement exp is wired")
Net.Send("CancelDispatchInfoReq", {groupId = 70073301})
flush()
assertEqual(responses[77].envelope.head.retCode, 0, "dispatch cancel is wired")
assertEqual(offline.dispatch.localSimulation, true, "dispatch is marked local")

Net.Send("GetFeatureScheduleReq", {})
flush()
assertEqual(responses[#responses].envelope.body.buffStage.chapterId, 50004001, "schedule returns the real frost chapter")
assertEqual(responses[#responses].envelope.body.buffStage.openStages[1], 50190001, "schedule exposes the real first frost stage")
Net.Send("BuffStageGetInfoReq", {})
flush()
assertEqual(responses[#responses].envelope.body.stages[1].targets[1001], 0, "frost info does not fabricate target completion")
Net.Send("BuffStageRewardReq", {rewardStage = 50190001, rewardId = 1001})
flush()
assertEqual(responses[#responses].envelope.body.rewards[1].item.count, 20, "frost target reward is wired")
assertEqual(responses[#responses].envelope.body.stage.targets[1001], 2, "frost reward state is wired")
assertEqual(savedProfile.frostReward.id, 1001, "reward reaches the frost handler")
assertEqual(offline.frost.localSimulation, true, "frost is marked as local reconstruction")

Json = dofile(root .. "/outputs/game-source-134405/Json.lua")
Net.Send("EnterGameReq", {})
flush()
assertEqual(responses[#responses].envelope.body.settings, '{"archive":1}', "existing archive settings are the fallback")
local settings = '{ "local": 1, "other": 0 }'
Net.Send("SaveSettingsReq", {settings = settings, opType = 7, value = "1"})
flush()
assertEqual(responses[#responses].envelope.head.retCode, 0, "SaveSettings is wired through the live handler table")
Net.Send("EnterGameReq", {})
flush()
assertEqual(responses[#responses].envelope.body.settings, settings, "EnterGame returns stored settings")
local previousWinCount = savedProfile.selfDetail.winCount
Net.Send("SetProfileShowResourceReq", {hideResource = true})
flush()
assertEqual(responses[#responses].envelope.head.retCode, 0, "profile change routes to local transaction")
Net.Send("GetSelfDetailInfoReq", {})
flush()
assertEqual(responses[#responses].envelope.body.hideResource, true, "profile change is visible in self detail")
assertEqual(responses[#responses].envelope.body.winCount, previousWinCount, "profile change retains the archive's counters")
local syncsBefore = ActorData.itemSyncs
Net.Send("SyncItemsReq", {syncKey = 0})
flush()
assertEqual(responses[#responses].envelope.head.retCode, 0, "SyncItems routes to local transaction")
assertEqual(responses[#responses].envelope.body.cliReq, true, "the item response goes through the client pull path")
assertEqual(ActorData.itemSyncs, syncsBefore, "direct cache replacement does not run before item-sync dispatch")

package.path = root .. "/outputs/game-source-134405/?.lua;" .. package.path
TableData = require("TableData")
local testCS, stdoutPrint = CS, print
CS = nil
require("Util")
CS, print = testCS, stdoutPrint
local sealListeners = {}
Net.AddListener = function(name, listener) sealListeners[name] = listener end
local captureResponse = Net.LuaMsgDispatcher
Net.LuaMsgDispatcher = function(command, envelope)
  captureResponse(command, envelope)
  local listener = sealListeners[Proto.MsgNameByID[command]]
  if listener and envelope.head.retCode == 0 then
    local body = SimpleCopy(envelope.body)
    listener(body)
    for _, waiting in ipairs(waiterCalls) do
      if waiting.sequence == envelope.head.sequence and waiting.callback then waiting.callback(body) end
    end
  end
end
assert(not SealMgr and not package.loaded.SealWindow, "bootstrap leaves the original seal modules to their loader")
require("LoadModule")
ld("Seal")
local readEquipped = SealData.GetEquippedSealsInfoByJob
local encodeBeforeSeal = require("pb").encode
require("pb").encode = function(name, body)
  if name == "WearSealReq" then
    assertEqual(SealData.GetEquippedSealsInfoByJob, readEquipped, "getter is restored before the request enters the wire")
  end
  return encodeBeforeSeal(name, body)
end
savedProfile.items = {
  {itemUid = 901, uin = savedProfile.actor.uin, itemId = 21171101, count = 3},
  {itemUid = 902, uin = savedProfile.actor.uin, itemId = 21171104, count = 2},
  {itemUid = 903, uin = savedProfile.actor.uin, itemId = 21000003, count = 2000},
  {itemUid = 904, uin = savedProfile.actor.uin, itemId = 21171102, count = 2, expireStamp = os.time() - 300},
  {itemUid = 905, uin = savedProfile.actor.uin, itemId = 21171103, count = 1},
}
SealService.GetEquippedSealInfoReq()
flush()
assertEqual(#responses[#responses].envelope.body.wearInfos, 4, "real local seal route always provides complete job rows")
assertEqual(SealData.GetEquippedSealsInfoByJob, readEquipped, "getter remains original after the lazy load")
local wearCallbacks = 0
local function onWearSuccess() wearCallbacks = wearCallbacks + 1 end
SealMgr.EquipSeal(1, 21171101, onWearSuccess)
assertEqual(#SealData.GetEquippedSealsInfoByJob(1).sealIds, 0, "sending a wear request does not change the original cache")
assertEqual(savedProfile.wearInfos[1].sealIds[1], 21171101, "the request uses and settles the edited list copy")
assertEqual(SealData.GetEquippedSealsInfoByJob, readEquipped, "getter is restored before asynchronous delivery")
flush()
assertEqual(responses[#responses].envelope.body.wearInfo.sealIds[1], 21171101, "real wear request routes through the seal module")
assertEqual(wearCallbacks, 1, "real success callback after the seal response listener")
assertEqual(SealData.GetEquippedSealsInfoByJob(1).sealIds[1], 21171101, "real response installs the equipment")
local function assertSealAttributesMatch(expected)
  local ids = SealData.GetAllSealIds()
  local big = SealData.GetSealBigAttrs()
  local battleIds, battleBig = require("OfflineSeals").battle_fields(savedProfile)
  assertEqual(CardData.GetAllSealAttrList(ids, 1, big)[40000103], expected, "original SealData attributes")
  assertEqual(CardData.GetAllSealAttrList(battleIds, 1, battleBig)[40000103], expected, "persisted Prepare attributes")
end
assertSealAttributesMatch(25)
local expiredVisible = false
for _, row in ipairs(SealData.GetAllSeals(true)) do
  if row.itemUid == 904 then expiredVisible = true end
end
assert(expiredVisible, "original inventory picker includes positive expired seals")
local sealRevision = savedRevision
SealMgr.EquipSeal(1, 21171102, onWearSuccess)
assertEqual(offline.lastRequest.body.sealIds[1], 21171102, "original manager applies the replacement only to the request")
assertEqual(SealData.GetEquippedSealsInfoByJob, readEquipped, "read interface is restored after a rejected send")
assertSealAttributesMatch(25)
flush()
assertEqual(responses[#responses].envelope.head.retCode, -1, "backend rejects an expired item selected in the original picker")
assertEqual(wearCallbacks, 1, "expired item never calls the original success callback")
assertEqual(savedRevision, sealRevision, "expired wear leaves the persisted revision unchanged")
assertSealAttributesMatch(25)
local sequenceBeforeException = Net.msgSequence
assertEqual(pcall(SealMgr.EquipSeal, 1, -1, onWearSuccess), false, "original selector reports a model lookup exception")
assertEqual(SealData.GetEquippedSealsInfoByJob, readEquipped, "a selector exception still restores the getter")
assertEqual(Net.msgSequence, sequenceBeforeException, "a failed construction never sends the request")
assertSealAttributesMatch(25)
local sealEnergyCalls = offline.energy.syncCalls
local sealItemSyncs = ActorData.itemSyncs
local errorsBeforePending = #(offline.handlerErrors or {})
local unimplementedBeforePending = #offline.unimplemented
local didComposite = false
SealService.CompositeSealReq(21171104, 2, false, function() didComposite = true end)
flush()
assertEqual(responses[#responses].envelope.head.retCode, -1000, "pending seal branch uses the local unavailable code")
assertEqual(next(responses[#responses].envelope.body), nil, "disabled metadata is not included in protobuf body")
assert(FloatTipsUtil.lastText:find("成功率低于100%", 1, true), "the existing UI tip shows the pending reason")
assertEqual(savedRevision, sealRevision, "pending request does not save the profile")
assertEqual(offline.energy.syncCalls, sealEnergyCalls, "pending seal request does not even advance energy time")
assertEqual(ActorData.itemSyncs, sealItemSyncs, "pending request does not publish inventory")
assertEqual(#offline.unimplemented, unimplementedBeforePending, "a partially supported request has a handler")
assertEqual(#(offline.handlerErrors or {}), errorsBeforePending, "unsupported evidence is returned as a known condition")
assertEqual(didComposite, false, "the original synthesis success callback is skipped for a pending condition")
assertSealAttributesMatch(25)
SealService.MainSealLevelUpReq(1, 2, function() error("pending first growth must not call success") end)
flush()
assertEqual(responses[#responses].envelope.head.retCode, -1000, "initial growth remains pending via the real SealService")
assert(FloatTipsUtil.lastText:find("首次成长", 1, true), "the existing UI tip shows the growth reason")
assertEqual(savedRevision, sealRevision, "pending growth leaves equipment and growth unchanged")
assertSealAttributesMatch(25)
Net.Send("CompositeSealReq", {sealId = 21171101, count = 3})
flush()
assertEqual(responses[#responses].envelope.head.retCode, -1, "ordinary request errors keep the existing response code")
assertEqual(savedRevision, sealRevision, "invalid request does not save the profile")
Net.Send("CompositeSealReq", {sealId = 21171101, count = 2})
flush()
assertEqual(responses[#responses].envelope.head.retCode, 0, "guaranteed recipe reaches the real handler")
assertEqual(responses[#responses].envelope.body.gainItems[1].itemId, 21171102, "item tuple supplies the configured output")
assertEqual(ActorData.savedItems[1].count, 1, "original inventory cache reflects the consumption immediately")
assertEqual(ActorData.savedItems[#ActorData.savedItems].itemId, 21171102, "original inventory cache receives the output immediately")
SealMgr.EquipSeal(1, 21171103, onWearSuccess)
assertEqual(SealData.GetEquippedSealsInfoByJob(1).sealIds[1], 21171101, "cache still uses the last accepted response until delivery")
flush()
assertEqual(wearCallbacks, 2, "valid replacement reaches the original success callback")
assertSealAttributesMatch(70)

do
  local settle = profileStore.settle_once
  profileStore.settle_once = function(key, mutator)
    -- Isolate committed rows from older results as the real profile store does.
    savedProfile = SimpleCopy(savedProfile)
    return settle(key, mutator)
  end
  local firstJob = savedProfile.wearInfos[1]
  firstJob.bigSealLevel, firstJob.bigSealQuality, firstJob.bigSealAddUpLevel = 14, 0, 1
  savedProfile.items = {}
  for i, id in ipairs({21171101, 21000003, 21000501, 21000511, 21000521, 21030501, 21020005}) do
    savedProfile.items[i] = {itemUid = i, uin = savedProfile.actor.uin, itemId = id, count = 100000, expireStamp = 0}
  end
  local deliveries = {}
  local function queueSeal(read, ...)
    local sequence = Net.msgSequence
    read(...)
    assertEqual(#delayed, 1, "each original request schedules one delivery")
    deliveries[#deliveries + 1] = {sequence = sequence, callback = table.remove(delayed)}
    return sequence
  end
  local wearSequence = queueSeal(SealService.EquipSealReq, 1, {21171101})
  queueSeal(SealService.GetEquippedSealInfoReq)
  local levelSequence = queueSeal(SealService.MainSealLevelUpReq, 1, 15)
  local qualitySequence = queueSeal(SealService.MainSealBreakthroughReq, 1)
  queueSeal(SealService.MainSealAmplifyReq, 1)
  queueSeal(SealService.TakeoffSealReq, 1, 21171101)
  assertEqual(savedProfile.wearInfos[1].bigSealAddUpLevel, 2, "all growth requests commit before delivery")
  local revision = savedRevision
  for i = #deliveries, 1, -1 do
    local delivery = deliveries[i]
    delivery.callback()
    local head = responses[#responses].envelope.head
    assertEqual(head.sequence, delivery.sequence, "delivery kept the original request sequence")
    assertEqual(head.retCode, 0, "all original seal delivery types remain genuine successes")
    local row = SealData.GetEquippedSealsInfoByJob(1)
    assertEqual(#row.sealIds, 0, "reordered seal reply retains the current wear state")
    assertEqual(row.bigSealLevel, 15, "reordered seal reply retains the current level")
    assertEqual(row.bigSealQuality, 1, "reordered seal reply retains the current quality")
    assertEqual(row.bigSealAddUpLevel, 2, "reordered seal reply retains the current amplification")
  end
  assertEqual(savedRevision, revision, "reordered projection does not alter the persisted revision")
  local receipt = savedProfile.processed_transactions
  local key = "seal:%s:" .. offline.transactionSession .. ":%s"
  assertEqual(receipt[key:format("WearSealReq", wearSequence)].result.wearInfo.sealIds[1], 21171101,
    "wear receipt keeps the originally committed seal")
  assertEqual(receipt[key:format("SealBigLevelupReq", levelSequence)].result.info.bigSealQuality, 0,
    "level receipt keeps the originally committed quality")
  assertEqual(receipt[key:format("SealBigQualityUpReq", qualitySequence)].result.info.bigSealAddUpLevel, 1,
    "quality receipt keeps the originally committed amplification")
  profileStore.settle_once = settle
end

require("BagService")
savedProfile.items = {
  {itemUid = 910, uin = savedProfile.actor.uin, itemId = 21000002, count = 2, expireStamp = 0},
  {itemUid = 911, uin = savedProfile.actor.uin, itemId = 21000001, count = 10, expireStamp = 0},
  {itemUid = 912, uin = savedProfile.actor.uin, itemId = 21090101, count = 1, expireStamp = 0},
}
local bagEnergyCalls, bagItemSyncs = offline.energy.syncCalls, ActorData.itemSyncs
local bagRevision = savedRevision
BagService.UseItemReq(912, 1, nil)
flush()
assertEqual(responses[#responses].envelope.head.retCode, -1000, "unknown loot pool is explicitly unavailable")
assertEqual(next(responses[#responses].envelope.body), nil, "bag metadata stays out of the protobuf body")
assert(FloatTipsUtil.lastText:find("掉落池", 1, true), "bag missing-rule reason is visible")
assertEqual(savedRevision, bagRevision, "deferred bag request does not create a receipt or revision")
assertEqual(offline.energy.syncCalls, bagEnergyCalls, "bag refusal never advances energy time")
assertEqual(ActorData.itemSyncs, bagItemSyncs, "bag refusal never publishes inventory")
BagService.SaleItemReq(910, 1)
flush()
assertEqual(responses[#responses].envelope.head.retCode, -1000, "missing sale price is explicitly unavailable")
assertEqual(savedRevision, bagRevision, "sale refusal is read only")
BagService.UseItemReq(910, 2, nil)
flush()
local bagReply = responses[#responses].envelope
assertEqual(bagReply.head.retCode, 0, "original BagService reaches the wired transaction")
assertEqual(bagReply.body.items[1].item.itemId, 21000001, "original callback receives a DropTuple")
assertEqual(bagReply.body.items[1].item.count, 240, "actual granted quantity")
local function cachedBagCount(id)
  local n = 0
  for _, row in ipairs(ActorData.GetItems()) do if row.itemId == id then n = n + row.count end end
  return n
end
assertEqual(cachedBagCount(21000002), 0, "fully used stack is removed from dispatched inventory cache")
assertEqual(cachedBagCount(21000001), 250, "inventory cache refreshes before the response callback")
assertEqual(offline.energy.syncCalls, bagEnergyCalls, "ordinary bag items do not trigger unrelated recovery writes")

print("OFFLINE_BOOTSTRAP_LUA_OK")
