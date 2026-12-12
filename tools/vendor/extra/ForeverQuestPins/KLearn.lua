-- 우리가 덧붙인 파일 (wowaddons tools/vendor/extra, GPL-3.0-or-later — 원본과 같은 라이선스).
-- 퀘스트 데이터(QuestieDB, 클래식 기준)와 포에버 실제 퀘스트가 어긋나는 것을 NPC 와 말을 걸어 본 결과로 바로잡는다.
--  1) 지도엔 있는데 실제로 없는 퀘스트: NPC 와 대화했는데 데이터상 그 NPC 가 줄 퀘스트를 안 주면
--     그 캐릭터에서 숨긴다 ("npc-not-offered"). 3레벨 오르거나 선행 퀘스트를 끝내면 다시 보인다
--     (데이터상 레벨 조건은 이미 넘었는데도 안 준 것이라, 한 레벨 올랐다고 다시 띄우면 또 헛걸음한다).
--  2) 실제로 있는데 지도에 없는 퀘스트: NPC 가 준 퀘스트 위치를 저장해 다음 접속에도 지도에 남긴다
--     (원본은 이번 접속 동안만 기억함). 퀘스트 인사 창(QUEST_GREETING)에서 준 퀘스트도 기억한다 (원본은 빠뜨림).
-- 저장: ForeverQuestPinsDB.kLearn = { offers = {[퀘스트]={npc,지도,x,y}}, notOffered = {[캐릭터]={[퀘스트]=레벨}} }
local _, ns = ...

local function Store()
    ForeverQuestPinsDB = ForeverQuestPinsDB or {}
    local s = ForeverQuestPinsDB.kLearn
    if type(s) ~= "table" then
        s = {}
        ForeverQuestPinsDB.kLearn = s
    end
    s.offers = s.offers or {}
    s.notOffered = s.notOffered or {}
    return s
end

local function CharBucket(create)
    local key = ns.CharacterKey and ns.CharacterKey()
    if not key then return nil end
    local s = Store()
    if create and not s.notOffered[key] then s.notOffered[key] = {} end
    return s.notOffered[key]
end

local function PlayerLevel()
    local ok, lvl = pcall(UnitLevel, "player")
    if ok and type(lvl) == "number" and not (issecretvalue and issecretvalue(lvl)) then return lvl end
    return nil
end

local function Refresh(reason)
    if ns.RequestRefresh then ns.RequestRefresh(reason) end
end

-- 1) 안 주는 퀘스트 숨기기 -----------------------------------------------------------

local RECHECK_LEVELS = 3

local function NotOffered(questID)
    local b = CharBucket(false)
    local lvl = b and b[questID]
    if not lvl then return false end
    local me = PlayerLevel()
    if me and (me < lvl or me >= lvl + RECHECK_LEVELS) then   -- 3레벨 오르면 다시 확인해 보도록 보여 준다
        b[questID] = nil
        return false
    end
    return true
end

local originalAvailable = ns.IsQuestAvailable
if originalAvailable then
    ns.IsQuestAvailable = function(questID, data, options)
        local ok, reason = originalAvailable(questID, data, options)
        if ok and reason ~= "npc-offered" and NotOffered(questID) then
            return false, "npc-not-offered"
        end
        return ok, reason
    end
end

-- NPC → 그 NPC 가 준다고 데이터에 적힌 퀘스트 (처음 쓸 때 한 번 만든다)
local starterIndex
local function QuestsOfNpc(npcID)
    if not starterIndex then
        starterIndex = {}
        for questID, data in pairs(ns.Quests or {}) do
            if type(data) == "table" then
                if data.qg then
                    local t = starterIndex[data.qg] or {}
                    t[#t + 1] = questID
                    starterIndex[data.qg] = t
                end
                for _, npc in ipairs(data.qgs or {}) do
                    local t = starterIndex[npc] or {}
                    t[#t + 1] = questID
                    starterIndex[npc] = t
                end
            end
        end
    end
    return starterIndex[npcID]
end

local function CurrentNpc()
    local guid = UnitGUID and UnitGUID("npc")
    return ns.NpcIDFromGUID and ns.NpcIDFromGUID(guid), guid
end

-- 이 NPC 가 지금 준 퀘스트 목록(offered)과 데이터를 비교
local function Judge(npcID, offered)
    if not npcID then return end
    local list = QuestsOfNpc(npcID)
    if not list then return end
    local lvl = PlayerLevel()
    if not lvl then return end
    local b = CharBucket(true)
    if not b then return end
    local changed = false
    for _, questID in ipairs(list) do
        if offered[questID] then
            if b[questID] then b[questID] = nil; changed = true end
        elseif not b[questID] and originalAvailable then
            local data = ns.Quests[questID]
            local ok, reason = originalAvailable(questID, data, { skipLevelRequest = true })
            if ok and reason ~= "npc-offered" then
                b[questID] = lvl
                changed = true
            end
        end
    end
    if changed then Refresh("klearn-not-offered") end
end

-- 2) 준 퀘스트 위치 기억 -------------------------------------------------------------

local function Remember(questID)
    questID = tonumber(questID)
    if not questID or questID <= 0 then return end
    local offer = ns.lastOffer
    if not offer or not (offer.mapID and offer.x and offer.y) then return end
    local data = ns.Quests and ns.Quests[questID]
    -- 데이터에 없거나, 위치가 없거나, 다른 NPC 라고 적혀 있을 때만 (새로 안 것만 저장)
    local known = data and data.mapID and data.x and data.y
        and (not offer.qg or (ns.NpcListsQuestStarter and ns.NpcListsQuestStarter(offer.qg, questID, data)))
    if known then return end
    Store().offers[questID] = { offer.qg, offer.mapID, math.floor(offer.x * 10 + 0.5) / 10, math.floor(offer.y * 10 + 0.5) / 10 }
end

local function Replay()
    if not ns.NoteOfferedQuest then return end
    local saved = ns.lastOffer
    local n = 0
    for questID, o in pairs(Store().offers) do
        if type(o) == "table" then
            local wasOffered = ns.offeredQuestIDs and ns.offeredQuestIDs[questID]
            ns.lastOffer = { qg = o[1], mapID = o[2], x = o[3], y = o[4] }
            pcall(ns.NoteOfferedQuest, questID)
            -- 위치만 채우고 "지금 NPC 가 주는 중" 표시는 남기지 않는다 (선행·레벨 판정을 그대로 받게)
            if ns.offeredQuestIDs and not wasOffered then ns.offeredQuestIDs[questID] = nil end
            n = n + 1
        end
    end
    ns.lastOffer = saved
    if n > 0 then
        starterIndex = nil
        Refresh("klearn-replay")
    end
end

-- 이벤트 -------------------------------------------------------------------------------

local lastListAt = {}      -- [npc GUID] = 목록 창(대화·인사)을 본 시각

local function OnList(kind)
    local npcID, guid = CurrentNpc()
    if guid then lastListAt[guid] = GetTime() end
    if ns.CaptureOfferContext then pcall(ns.CaptureOfferContext) end
    local offered = {}
    if kind == "gossip" then
        local list = C_GossipInfo and C_GossipInfo.GetAvailableQuests and C_GossipInfo.GetAvailableQuests()
        for _, info in ipairs(type(list) == "table" and list or {}) do
            local id = tonumber(info.questID or info.questId)
            if id then offered[id] = true; Remember(id) end
        end
    else
        local count = GetNumAvailableQuests and GetNumAvailableQuests() or 0
        for i = 1, count do
            local ok, _, _, _, _, id = pcall(GetAvailableQuestInfo, i)
            id = ok and tonumber(id)
            if id then
                offered[id] = true
                Remember(id)
                if ns.NoteOfferedQuest then pcall(ns.NoteOfferedQuest, id) end   -- 원본이 인사 창은 안 챙김
            end
        end
        if count > 0 then Refresh("klearn-greeting") end
    end
    Judge(npcID, offered)
end

local function OnDetail()
    local npcID, guid = CurrentNpc()
    if not npcID then return end                     -- 아이템으로 시작하는 퀘스트 등
    if ns.CaptureOfferContext then pcall(ns.CaptureOfferContext) end
    local id = GetQuestID and tonumber(GetQuestID())
    if not id or id <= 0 then return end
    Remember(id)
    -- 목록 없이 바로 퀘스트 창이 뜬 경우만 = 그 NPC 가 줄 수 있는 퀘스트가 이것 하나
    if guid and lastListAt[guid] and GetTime() - lastListAt[guid] < 120 then return end
    if QuestGetAutoAccept and QuestGetAutoAccept() then return end
    Judge(npcID, { [id] = true })
end

-- 선행 퀘스트를 끝내면 그걸 기다리던 퀘스트 숨김을 푼다
local function OnTurnedIn(doneID)
    local b = CharBucket(false)
    if not b or not next(b) then return end
    local changed = false
    for questID in pairs(b) do
        local data = ns.Quests and ns.Quests[questID]
        if data then
            for _, key in ipairs({ "sourceQuests", "sourceQuestGroup", "sourceQuestSingle" }) do
                for _, src in ipairs(data[key] or {}) do
                    if src == doneID then b[questID] = nil; changed = true end
                end
            end
        end
    end
    if changed then Refresh("klearn-prereq") end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("GOSSIP_SHOW")
f:RegisterEvent("QUEST_GREETING")
f:RegisterEvent("QUEST_DETAIL")
f:RegisterEvent("QUEST_TURNED_IN")
-- 회색(낮은 레벨) 퀘스트도 기본으로 보이기. 기존 사용자도 한 번은 켜 준다 (그 뒤 /fqp trivial 로 끈 건 존중)
if ns.defaults then ns.defaults.showTrivial = true end

f:SetScript("OnEvent", function(_, event, a)
    if event == "PLAYER_LOGIN" then
        local s = Store()
        if not s.trivialOn and ns.SetOption then
            s.trivialOn = true
            pcall(ns.SetOption, "showTrivial", true)
        end
        pcall(Replay)
    elseif event == "GOSSIP_SHOW" then
        C_Timer.After(0, function() pcall(OnList, "gossip") end)
    elseif event == "QUEST_GREETING" then
        C_Timer.After(0, function() pcall(OnList, "greeting") end)
    elseif event == "QUEST_DETAIL" then
        C_Timer.After(0, function() pcall(OnDetail) end)
    elseif event == "QUEST_TURNED_IN" then
        pcall(OnTurnedIn, tonumber(a))
    end
end)

-- /fqp unhide all 은 이 숨김도 같이 푼다
local originalUnhide = ns.UnhideFromSlash
if originalUnhide then
    ns.UnhideFromSlash = function(arg, ...)
        local id = tonumber(arg)
        local b = CharBucket(false)
        if b then
            if id then b[id] = nil elseif tostring(arg):lower() == "all" then wipe(b) end
        end
        return originalUnhide(arg, ...)
    end
end

-- /퀘핀 : 이 보정이 한 일 보기·지우기
SLASH_KQUESTLEARN1 = "/퀘핀"
SlashCmdList.KQUESTLEARN = function(msg)
    msg = strtrim(msg or "")
    local b = CharBucket(false) or {}
    local s = Store()
    if msg == "지우기" then
        wipe(b)
        Refresh("klearn-clear")
        print("|cffffd100받을 수 있는 퀘스트:|r NPC 가 안 줘서 숨긴 퀘스트를 모두 다시 보입니다.")
        return
    end
    local hidden, learned = 0, 0
    for _ in pairs(b) do hidden = hidden + 1 end
    for _ in pairs(s.offers) do learned = learned + 1 end
    print(("|cffffd100받을 수 있는 퀘스트 보정:|r NPC 가 안 줘서 숨긴 퀘스트 %d개 · NPC 가 줘서 새로 기억한 퀘스트 %d개"):format(hidden, learned))
    for questID in pairs(b) do
        local title = ns.GetQuestTitle and ns.GetQuestTitle(questID, true)
        print(("   숨김: %s (%d)"):format(title or "?", questID))
    end
    print("   |cffaaaaaa/퀘핀 레벨 20 30|r 이 레벨대 퀘스트만 (지도 위 버튼으로도) · |cffaaaaaa/퀘핀 지우기|r 숨김 모두 풀기 · |cffaaaaaa/퀘핀 확인 번호|r 게임이 그 퀘스트를 받을 수 있다고 하는지 · |cffaaaaaa/fqp why 번호|r 퀘스트가 왜 보이는지/숨었는지 · |cffaaaaaa/fqp trivial|r 낮은 레벨(회색) 퀘스트 끄기·켜기")
end
