-- 우리가 덧붙인 파일 (wowaddons tools/vendor/extra, GPL-3.0-or-later — 원본과 같은 라이선스).
-- 게임이 직접 아는 "퀘스트 줄거리"(C_QuestLine)로 지도 느낌표를 한 번 더 거른다.
-- 퀘스트 데이터(QuestieDB)는 클래식 기준이라 포에버에서 바뀐 연계(예: 배신 3504 → 포에버 신규 퀘스트)는 조건이 틀린다.
-- 게임은 자기 퀘스트 줄거리 중 "지금 이 지도에서 받을 수 있는 것"을 알려 준다 (블리자드 지도의 퀘스트 제안과 같은 정보).
--   그 퀘스트가 게임이 아는 줄거리에 속하는데, 지금 받을 수 있는 목록에 그 줄거리가 없으면 → 숨김 ("game-unavailable").
--   게임이 모르는 퀘스트(줄거리에 없음)·목록을 아직 못 받은 지도·회색 퀘스트는 건드리지 않는다 (틀리게 숨기지 않게).
--   /퀘핀 확인 [퀘스트 번호] : 게임이 이 지도에 대해 알려 준 것과 판정 근거
local _, ns = ...

local QL = C_QuestLine
if not (QL and QL.GetAvailableQuestLines and QL.GetQuestLineInfo and QL.RequestQuestLinesForMap) then return end

local REQUEST_GAP = 60      -- 같은 지도 목록 다시 묻기 최소 간격(초)
local FORCE_GAP = 5         -- 퀘스트를 받거나 끝냈을 때도 이보다 자주는 안 묻는다 (이벤트가 이벤트를 부르는 반복 방지)
local RETRY_UNKNOWN = 120   -- 게임이 줄거리를 모른다던 퀘스트 다시 물어보기(초)

local lineOf = {}           -- [questID] = questLineID | false (모름)
local triedAt = {}          -- [questID] = 모른다고 한 시각
local avail = {}            -- [mapID] = { lines = { [questLineID] = { [questID] = true } }, n = 줄 수, at = 시각 }
local requestedAt = {}      -- [mapID] = 물어본 시각

local function now() return GetTime and GetTime() or 0 end

local function inCombat()
    return InCombatLockdown and InCombatLockdown()
end

local function request(mapID, force)
    if not mapID or inCombat() then return end
    local t = requestedAt[mapID]
    if t and now() - t < (force and FORCE_GAP or REQUEST_GAP) then return end
    requestedAt[mapID] = now()
    pcall(QL.RequestQuestLinesForMap, mapID)
end

local function readMap(mapID)
    local ok, list = pcall(QL.GetAvailableQuestLines, mapID)
    if not ok or type(list) ~= "table" then return end
    local lines, n = {}, 0
    for _, info in ipairs(list) do
        if type(info) == "table" and info.questLineID then
            local l = lines[info.questLineID]
            if not l then
                l = {}
                lines[info.questLineID] = l
                n = n + 1
            end
            if info.questID then l[info.questID] = true end
        end
    end
    avail[mapID] = { lines = lines, n = n, at = now(), list = list }
end

local function lineFor(questID, mapID)
    local v = lineOf[questID]
    if v == false and now() - (triedAt[questID] or 0) > RETRY_UNKNOWN then v = nil end
    if v ~= nil then return v end
    local ok, info = pcall(QL.GetQuestLineInfo, questID, mapID, true)
    if ok and type(info) == "table" and info.questLineID then
        lineOf[questID] = info.questLineID
        return info.questLineID
    end
    lineOf[questID], triedAt[questID] = false, now()
    return false
end

local function trivial(questID)
    local fn = C_QuestLog and C_QuestLog.IsQuestTrivial
    if not fn then return false end
    local ok, v = pcall(fn, questID)
    return ok and v == true
end

-- true = 게임이 받을 수 있다고 함, false = 게임이 지금은 없다고 함, nil = 모름
local function GameSays(questID, data)
    local mapID = data and data.mapID
    if not mapID then return nil end
    local line = lineFor(questID, mapID)
    if not line then return nil end
    local a = avail[mapID]
    if not a then
        request(mapID)
        return nil
    end
    if a.n == 0 then return nil end          -- 목록이 비면 기능이 안 도는 것일 수도 있으니 판단하지 않음
    local l = a.lines[line]
    if l == nil then return false end
    if l[questID] then return true end
    return nil                               -- 같은 줄거리의 다른 단계가 열려 있음: 모름으로 둔다
end
ns.KGameSays = GameSays

local inner = ns.IsQuestAvailable
if inner then
    ns.IsQuestAvailable = function(questID, data, options)
        local ok, reason = inner(questID, data, options)
        if ok and reason ~= "npc-offered" and not trivial(questID) and GameSays(questID, data) == false then
            return false, "game-unavailable"
        end
        return ok, reason
    end
end

local function refresh(reason)
    if ns.RequestRefresh then ns.RequestRefresh(reason) end
end

local f = CreateFrame("Frame")
f:RegisterEvent("QUESTLINE_UPDATE")
f:RegisterEvent("QUEST_ACCEPTED")
f:RegisterEvent("QUEST_TURNED_IN")
f:RegisterEvent("QUEST_REMOVED")
f:RegisterEvent("PLAYER_LEVEL_UP")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function(_, event, requestRequired)
    if event == "QUESTLINE_UPDATE" then
        local any = false
        for mapID in pairs(requestedAt) do
            readMap(mapID)
            any = true
        end
        if requestRequired then
            for mapID in pairs(requestedAt) do request(mapID, true) end
        end
        if any then refresh("kgame") end
    elseif event == "PLAYER_ENTERING_WORLD" then
        local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        if mapID then C_Timer.After(2, function() request(mapID, true) end) end
    else
        -- 퀘스트를 받거나 끝내면 열리는 줄거리가 바뀐다: 물어본 지도를 다시 묻는다
        C_Timer.After(1, function()
            for mapID in pairs(requestedAt) do request(mapID, true) end
        end)
    end
end)

-- /퀘핀 확인 [번호] -------------------------------------------------------------------------
local function questName(id)
    local t = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
    if not t and ns.GetQuestTitle then t = ns.GetQuestTitle(id, true) end
    return t or ("#" .. id)
end

local function check(arg)
    local tag = "|cffffd100게임 퀘스트 확인:|r "
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local qid = tonumber(arg)
    local data = qid and ns.Quests and ns.Quests[qid]
    if data and data.mapID then mapID = data.mapID end
    if not mapID then print(tag .. "지금 지도를 모릅니다.") return end
    request(mapID, true)
    readMap(mapID)
    local a = avail[mapID]
    local mapName = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    mapName = mapName and mapName.name or tostring(mapID)
    if not a or a.n == 0 then
        print(tag .. mapName .. ": 게임이 알려 준 '받을 수 있는 퀘스트 줄거리'가 아직 없습니다 (몇 초 뒤 다시 입력해 보세요).")
    else
        print(tag .. ("%s: 게임이 지금 받을 수 있다고 한 줄거리 %d개"):format(mapName, a.n))
        local shown = 0
        for _, info in ipairs(a.list or {}) do
            if shown >= 12 then print("   …") break end
            print(("   %s (%s)%s — 줄거리: %s"):format(info.questName or questName(info.questID or 0), tostring(info.questID),
                info.isHidden and " |cff888888[회색]|r" or "", info.questLineName or "?"))
            shown = shown + 1
        end
    end
    if qid then
        local line = lineFor(qid, mapID)
        local inOk, inReason = false, "퀘스트 데이터에 없음"
        if inner and data then inOk, inReason = inner(qid, data, { skipLevelRequest = true }) end
        local says = GameSays(qid, data or { mapID = mapID })
        print(tag .. ("%s (%d): 데이터 판정 %s(%s) · 게임 줄거리 %s · 게임 판정 %s"):format(
            questName(qid), qid, inOk and "받을 수 있음" or "안 됨", tostring(inReason),
            line and tostring(line) or "모름(줄거리에 없음)",
            says == true and "|cff00ff00받을 수 있음|r" or says == false and "|cffff4040지금은 없음 → 숨김|r" or "모름"))
    else
        print("   |cffaaaaaa/퀘핀 확인 3504|r 처럼 번호를 붙이면 그 퀘스트의 판정 근거 (번호는 |cffaaaaaa/fqp why|r · 지도 느낌표 툴팁)")
    end
end

local prev = SlashCmdList.KQUESTLEARN
SlashCmdList.KQUESTLEARN = function(msg)
    local rest = strtrim(msg or ""):match("^확인%s*(.*)$")
    if rest then
        check(rest)
        return
    end
    if prev then return prev(msg) end
end
