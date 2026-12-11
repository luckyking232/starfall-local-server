local root = arg[1]
package.path = root .. "/patches/lua/?.lua;" .. package.path

local files = {
  ["/mem/archive/EnterGameRsp.pb"] = "enter-wire",
  ["/mem/archive/GetSceneInfoRsp.pb"] = "scene-wire",
  ["/mem/archive/GetSceneInfoHomeRsp.pb"] = "home-scene-wire",
  ["/mem/archive/GetAllCardsRsp.pb"] = "cards-wire",
  ["/mem/archive/GetChapterStageRsp.pb"] = "chapter-wire",
  ["/mem/archive/GetChapterStage50000102Rsp.pb"] = "chapter-two-wire",
  ["/mem/archive/GetItemsRsp.pb"] = "items-wire",
  ["/mem/archive/GetAllBadgesRsp.pb"] = "badges-wire",
  ["/mem/archive/GetCardAllTeamRsp.pb"] = "teams-wire",
  ["/mem/archive/GetAllCardFashionRsp.pb"] = "fashion-wire",
  ["/mem/archive/GetGuideProgressRsp.pb"] = "guide-wire",
  ["/mem/archive/GetShopInfoRsp.pb"] = "shop-wire",
  ["/mem/archive/GetChapterStage50000103Rsp.pb"] = "chapter-three-wire",
  ["/mem/archive/GetChapterStage50000202Rsp.pb"] = "chapter-tower-wire",
  ["/mem/archive/GetAllShowFashionRsp.pb"] = "show-fashion-wire",
  ["/mem/archive/GetSelfDetailInfoRsp.pb"] = "self-detail-wire",
  ["/mem/archive/GetCardClickedStoryEventsRsp.pb"] = "clicked-wire",
  ["/mem/archive/GetAllFinishedPlotsRsp.pb"] = "plots-wire",
  ["/mem/archive/GetStoryListRsp.pb"] = "story-wire",
  ["/mem/archive/GetCommonTaskInfoRsp.pb"] = "task-wire",
  ["/mem/archive/GetSupplyInfoRsp.pb"] = "supply-wire",
  ["/mem/archive/GetActivityAllRsp.pb"] = "activity-wire",
  ["/mem/archive/GetStoryMonsterListRsp.pb"] = "story-monster-wire",
  ["/mem/archive/GetSealWearInfoRsp.pb"] = "seal-wire",
  ["/mem/archive/GetGachaInfoRsp.pb"] = "gacha-wire",
  ["/mem/archive/GetActorSignInRsp.pb"] = "signin-wire",
  ["/mem/archive/GetFeatureScheduleRsp.pb"] = "feature-wire",
  ["/mem/archive/GetWorldBossAllInfoRsp.pb"] = "worldboss-wire",
  ["/mem/archive/ArenaGetAllRsp.pb"] = "arena-wire",
}
local reads = {}
io.open = function(path, mode)
  assert(mode == "rb", "wire must be read in binary mode")
  local body = files[path]
  if not body then return nil, "missing" end
  reads[path] = (reads[path] or 0) + 1
  return {
    read = function(_self, format)
      assert(format == "a", "read complete response")
      return body
    end,
    close = function(_self) end,
  }
end
local decoded = {
  EnterGameRsp = {actorExist = true, actor = {uin = 54321001, name = "archive"}},
  GetSceneInfoRsp = {sceneInfos = {{sceneType = 1, currentChapter = 50000103, curChapterInfo = {chapterId = 50000103}}}},
  GetSceneInfoHomeRsp = {sceneInfos = {
    {sceneType = 2, currentChapter = 50000202, curChapterInfo = {chapterId = 50000202}},
    {sceneType = 1, currentChapter = 50000103, curChapterInfo = {chapterId = 50000103}},
  }},
  GetAllCardsRsp = {cardList = {{cardUid = 800000000000000009, attributes = {[40000102] = 2715}}}},
  GetChapterStageRsp = {sceneChapters = {{chapterId = 50000101, stageOpenProgress = 50110109, stages = {
    {uin = 54321001, stageId = 50110101},
    {uin = 54321001, stageId = 50110102},
    {uin = 54321001, stageId = 50110109},
  }}}},
  GetChapterStage50000102Rsp = {sceneChapters = {{chapterId = 50000102, stageOpenProgress = 50110201, stages = {}}}},
  GetChapterStage50000103Rsp = {sceneChapters = {{chapterId = 50000103, stageOpenProgress = 50110301, stages = {
    {uin = 54321001, stageId = 50110301},
  }}}},
  GetChapterStage50000202Rsp = {sceneChapters = {{chapterId = 50000202, stageOpenProgress = 50220101, stages = {}}}},
  GetItemsRsp = {items = {{itemId = 21000004, count = 184}}},
  GetAllBadgesRsp = {badges = {{badgeUid = 42, badgeId = 60000001}}},
  GetCardAllTeamRsp = {teams = {{teamId = 7, cardIds = {10000119}}}},
  GetAllCardFashionRsp = {ownFashions = {[12001191] = 1772361631}},
  GetAllShowFashionRsp = {fashionIds = {}},
  GetSelfDetailInfoRsp = {currentStage = 50110109, winCount = 7, killMobCount = 9, hideResource = false,
    totalCardCount = 3, displayCards = {10000119}, inGuild = false, guildName = "", city = ""},
  GetGuideProgressRsp = {finishedGuides = {1, 2, 3}},
  GetCardClickedStoryEventsRsp = {infos = {{cardId = 10000119, eventIds = {11, 12}}}},
  GetAllFinishedPlotsRsp = {plotIdLst = {101, 102}},
  GetStoryListRsp = {storyList = {201}, staredSoundLst = {202}, soundPlaylist = {203}},
  GetCommonTaskInfoRsp = {taskList = {{taskId = 301, progress = 1}}, dailyRewards = {1}, totalRewards = {2},
    refreshStamp = 1700000000},
  GetSupplyInfoRsp = {rewarded = {401}},
  GetActivityAllRsp = {signInAct = {{curDay = 3}}, stageAct = {}, searchAct = {}, turnAct = {}, dropAct = {}},
  GetStoryMonsterListRsp = {storyMonsterIds = {501}, clickedStoryEventId = {502}},
  GetSealWearInfoRsp = {wearInfos = {{job = 1, sealIds = {601}, bigSealLevel = 2}}},
  GetGachaInfoRsp = {openList = {[7001] = 1700000000}, poolList = {{poolId = 7001}}, dailyGachaCount = {},
    totalGachaCount = {[7001] = 5}, dailyFreeCount = {}},
  GetActorSignInRsp = {signStat = 1, isTodaySignIn = true, allDay = 2},
  GetFeatureScheduleRsp = {dailyTask = {taskList = {}}, arena = {curSeason = 3}},
  GetWorldBossAllInfoRsp = {schedule = {state = 1}, Info = {fightCount = 2}},
  ArenaGetAllRsp = {curSeason = 4, fightNum = 5, rewardList = {1, 2}, seasonStat = 1},
  GetShopInfoRsp = {shopList = {{typeId = 1, isOpen = true}}},
}
local byBody = {}
for path, body in pairs(files) do
  byBody[body] = path:match("([^/]+)%.pb$")
end
local chapterAliases = {
  GetChapterStage50000102Rsp = true,
  GetChapterStage50000103Rsp = true,
  GetChapterStage50000202Rsp = true,
}
package.preload["pb"] = function()
  return {decode = function(name, body)
    local alias = byBody[body]
    if alias == "GetSceneInfoHomeRsp" then
      assert(name == "GetSceneInfoRsp", "home scene must use the original response schema")
    elseif chapterAliases[alias] then
      assert(name == "GetChapterStageRsp", "chapter alias must use the original response schema")
    else
      assert(body == files["/mem/archive/" .. name .. ".pb"], "decode original bytes")
    end
    return decoded[alias]
  end}
end
Application = {persistentDataPath = "/mem"}

local archive = require("OfflineArchive").new("/mem/archive")
assert(archive.available == true, "complete archive must be available")
assert(archive:response("GetSceneInfoRsp")._offlineRawBody == "scene-wire", "wire bytes preserved")
assert(archive:response("GetSceneInfoHomeRsp")._offlineRawBody == "home-scene-wire", "home scene uses real schema alias")
assert(archive:response("MissingRsp") == nil, "missing response is explicit")
local profile = {actor = {uin = 10001}, cardList = {}, sceneInfos = {}}
archive:seed_profile(profile)
assert(profile.actor.uin == 54321001, "real actor imported")
assert(profile.sceneInfos[1].curChapterInfo.chapterId == 50000103, "chapter detail imported")
assert(profile.sceneInfos[2].curChapterInfo.chapterId == 50000202, "optional tower scene imported")
assert(profile.cardList[1].attributes[40000102] == 2715, "attribute map imported")
profile.actor.name = "offline-change"
archive:seed_profile(profile)
assert(profile.actor.name == "offline-change", "existing local actor must not be reset")
assert(#profile.sceneInfos == 2, "supplemental import must be idempotent")
assert(archive:seed_profile({}).actor.name == "archive", "later profiles do not mutate archive cache")
assert(reads["/mem/archive/GetSceneInfoRsp.pb"] == 1, "validated archive cached")

assert(profile.items[1].count == 184, "items imported")
assert(profile.badges[1].badgeUid == 42, "badges imported")
assert(profile.teams[1].teamId == 7, "teams imported")
assert(profile.ownFashions[12001191] == 1772361631, "card fashions imported")
assert(type(profile.fashionIds) == "table" and #profile.fashionIds == 0, "empty fashion ids are valid data")
assert(profile.selfDetail.winCount == 7, "self detail imported")
assert(profile.selfDetail.selfDetail == nil, "self detail is a direct snapshot without wrapper")
assert(profile.finishedGuides[2] == 2, "guide progress imported")
assert(profile.infos[1].cardId == 10000119, "clicked story events imported")
assert(profile.plotIdLst[1] == 101, "finished plots imported")
assert(profile.storyData.storyList[1] == 201, "story list kept")
assert(profile.storyData.staredSoundLst[1] == 202, "stared sounds kept")
assert(profile.storyData.soundPlaylist[1] == 203, "sound playlist kept")
assert(profile.commonTask.taskList[1].taskId == 301, "common task imported")
assert(profile.commonTask.refreshStamp == 1700000000, "common task refresh kept")
assert(profile.supply.rewarded[1] == 401, "supply imported")
assert(profile.activityAll.signInAct[1].curDay == 3, "activity imported")
assert(profile.storyMonster.storyMonsterIds[1] == 501, "story monster imported")
assert(profile.wearInfos[1].job == 1, "seal wear imported")
assert(profile.gachaInfo.totalGachaCount[7001] == 5, "gacha info imported")
assert(profile.actorSignIn.signStat == 1, "actor sign-in imported")
assert(profile.featureSchedule.arena.curSeason == 3, "feature schedule imported")
assert(profile.worldBoss.Info.fightCount == 2, "world boss imported")
assert(profile.arenaInfo.fightNum == 5, "arena info imported")
assert(profile.shopList[1].typeId == 1, "shop list imported")
assert(profile.manorSimple == nil, "missing archive file is skipped without error")
assert(profile.chapters[50000101].chapterId == 50000101, "base chapter stored")
assert(profile.chapters[50000102].chapterId == 50000102, "chapter two stored")
assert(profile.chapters[50000103].chapterId == 50000103, "chapter three stored")
assert(profile.chapters[50000202].chapterId == 50000202, "tower chapter stored")
assert(archive:response("GetChapterStage50000102Rsp")._offlineRawBody == "chapter-two-wire", "chapter alias wire preserved")
assert(archive:chapter_response(50000101)._offlineRawBody == "chapter-wire", "chapter one uses base response")
assert(archive:chapter_response(50000102)._offlineRawBody == "chapter-two-wire", "chapter two wire preserved")
assert(archive:chapter_response(50000103)._offlineRawBody == "chapter-three-wire", "chapter three wire preserved")
assert(archive:chapter_response(50000202)._offlineRawBody == "chapter-tower-wire", "tower chapter wire preserved")
assert(archive:chapter_response(50000999) == nil, "missing chapter response is explicit")

profile.items[1].count = 1
profile.chapters[50000102].stageOpenProgress = 50110299
profile.shopList[1].isOpen = false
archive:seed_profile(profile)
assert(profile.items[1].count == 1, "local item change must not be reset")
assert(profile.chapters[50000102].stageOpenProgress == 50110299, "local chapter change must not be reset")
assert(profile.shopList[1].isOpen == false, "local shop change must not be reset")

local dirtyProfile = {actor = {uin = 10001}, itemsDirty = true, chapterDirty = true}
archive:seed_profile(dirtyProfile)
assert(dirtyProfile.items == nil, "dirty items must not be imported")
assert(dirtyProfile.chapters == nil, "dirty chapters must not be imported")
assert(dirtyProfile.itemsDirty == true and dirtyProfile.chapterDirty == true, "dirty flags are never cleared")
assert(dirtyProfile.badges[1].badgeUid == 42, "clean fields still import")

local jsonProfile = {actor = {uin = 10001}, chapters = {["50000102"] = {chapterId = 50000102, stageOpenProgress = 50110203}}}
archive:seed_profile(jsonProfile)
assert(jsonProfile.chapters["50000102"].stageOpenProgress == 50110203, "string keyed local chapter kept")
assert(jsonProfile.chapters[50000102] == nil, "no duplicate numeric chapter key")
assert(jsonProfile.chapters[50000101].chapterId == 50000101, "missing chapters still fill")

local legacy = {
  actor = {uin = 10001},
  archiveImported = true,
  cardList = {{cardUid = 555, attributes = {}}},
  sceneInfos = {{sceneType = 1, currentChapter = 50000101, curChapterInfo = {chapterId = 50000101}}},
  items = {{itemId = 21000004, count = 100}},
  badges = {},
  teams = {},
}
archive:seed_profile(legacy)
assert(legacy.items[1].count == 184, "legacy placeholder items migrate once")
assert(legacy.badges[1].badgeUid == 42, "legacy empty badges migrate once")
assert(legacy.teams[1].teamId == 7, "legacy empty teams migrate once")
assert(legacy.actor.uin == 10001, "legacy actor is not reset")
assert(legacy.cardList[1].cardUid == 555, "legacy cards are not reset")
assert(legacy.sceneInfos[1].curChapterInfo.chapterId == 50000101, "legacy scenes are not reset")
assert(legacy.archiveExtendedImported == true, "migration marker is written")
legacy.items[1].count = 50
archive:seed_profile(legacy)
assert(legacy.items[1].count == 50, "migrated fields stay local afterwards")
assert(legacy.badges[1].badgeUid == 42, "steady state keeps imported data")
legacy.badgesDirty = true
legacy.badges = {}
archive:seed_profile(legacy)
assert(#legacy.badges == 0, "dirty badges never roll back to archive")
assert(legacy.badgesDirty == true, "dirty flag survives repeated seeds")

local legacyDirty = {
  actor = {uin = 10001},
  archiveImported = true,
  items = {{itemId = 21000004, count = 100}},
  itemsDirty = true,
}
archive:seed_profile(legacyDirty)
assert(legacyDirty.items[1].count == 100, "dirty placeholder items are kept")
assert(legacyDirty.itemsDirty == true, "dirty flag is never cleared")
assert(legacyDirty.badges[1].badgeUid == 42, "clean fields still migrate")
assert(legacyDirty.archiveExtendedImported == true, "marker is written after the whole merge")

files["/mem/archive/GetManorInfoSimpleRsp.pb"] = "manor-wire"
byBody["manor-wire"] = "GetManorInfoSimpleRsp"
decoded.GetManorInfoSimpleRsp = {manorInfo = {mapId = 7, mapLevel = 2}}
local extended = require("OfflineArchive").new("/mem/archive")
extended:seed_profile(profile)
assert(profile.manorSimple.manorInfo.mapId == 7, "missing optional file is collected later")
assert(profile.items[1].count == 1, "steady state never overwrites local items")

local incomplete = require("OfflineArchive").new("/mem/incomplete")
assert(incomplete.available == false, "partial archive cannot select account profile")
assert(incomplete:response("GetSceneInfoRsp") == nil, "partial archive cannot create mixed identity")

archive.active = false
assert(archive:response("GetSceneInfoRsp") == nil, "research slot cannot replay real account cards or scenes")
assert(archive:chapter_response(50000101) == nil, "research slot cannot replay chapter wire")
local research = {
  actor = {uin = 10001},
  cardList = {},
  sceneInfos = {{sceneType = 1, currentChapter = 50000101, currentStage = 50110102}},
}
assert(archive:seed_research_profile(research) == true, "research chapter initialized")
assert(research.actor.uin == 10001, "research actor is not imported")
assert(#research.cardList == 0, "research cards are not imported")
assert(research.items == nil, "research items are not imported")
assert(research.badges == nil, "research badges are not imported")
assert(research.teams == nil, "research teams are not imported")
assert(research.shopList == nil, "research shop is not imported")
assert(research.chapters == nil, "research chapter map is not imported")
assert(research.archiveExtendedImported == nil, "research profile gets no migration marker")
assert(research.sceneInfos[1].curChapterInfo.chapterId == 50000101, "real chapter schema reused")
assert(research.sceneInfos[1].curChapterInfo.stageOpenProgress == 50110102, "research stage is explicit")
assert(#research.sceneInfos[1].curChapterInfo.stages == 1, "only the research predecessor is passed")
assert(research.sceneInfos[1].curChapterInfo.stages[1].stageId == 50110101, "real predecessor stage")
assert(research.sceneInfos[1].curChapterInfo.stages[1].uin == 10001, "research stage owner")
assert(research.sceneInfos[2].sceneType == 2, "research home tower data available")
archive:seed_research_profile(research)
assert(#research.sceneInfos[1].curChapterInfo.stages == 1, "research initialization is idempotent")
archive.active = true

print("OFFLINE_ARCHIVE_LUA_OK")
