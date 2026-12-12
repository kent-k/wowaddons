-- 길 안내(웨이포인트): 게임 기본 길 안내(지도 핀 + 화면 화살표·거리)를 쓴다.
--   /way 45.2 63.1 [설명]          지금 지역에
--   /way 엘윈 45.2 63.1            지역 이름 일부로 (한글)
--   /way                            지우기·사용법
--   지도 도우미 아이콘 Ctrl+클릭     그 자리로
local _, ns = ...
local KEY = ns.KEY

-- 길 안내·추적 대상 바꾸기는 블리자드 지도·추적 창 상태를 쓴다. 애드온 코드에서 그냥 부르면 그 상태가 오염(taint)돼
-- 전투 중 지도·퀘스트 추적 창이 막힐 수 있다 (ForeverQuestPins 1.3.1 이 같은 이유로 바꾼 방식을 따른다):
-- 보안 실행 경로가 있으면 그쪽으로 부르고, 전투 중에는 아예 바꾸지 않는다.
local function secureCall(fn, ...)
  if type(CreateSecureDelegate) == "function" then
    local ok, delegate = pcall(CreateSecureDelegate, fn)
    if ok and type(delegate) == "function" then return pcall(delegate, ...) end
  end
  if type(securecallfunction) == "function" then return pcall(securecallfunction, fn, ...) end
  return pcall(fn, ...)
end

local function inCombat()
  return InCombatLockdown and InCombatLockdown()
end

local function makePoint(mapID, x, y)
  if UiMapPoint and UiMapPoint.CreateFromCoordinates then
    return UiMapPoint.CreateFromCoordinates(mapID, x, y)
  end
  return { uiMapID = mapID, position = CreateVector2D(x, y) }
end

-- x, y 는 0~100
function ns.SetWaypoint(mapID, x, y, label)
  if not (C_Map and C_Map.SetUserWaypoint) then
    ns.say(ns.NG .. "이 클라이언트에는 길 안내 기능이 없습니다.|r")
    return false
  end
  if inCombat() then
    ns.say(ns.NG .. "전투 중에는 길 안내를 바꿀 수 없습니다. 전투가 끝난 뒤 다시 해 주세요.|r")
    return false
  end
  if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(mapID) then
    ns.say(ns.NG .. ns.MapName(mapID) .. " 지도에는 길 안내를 놓을 수 없습니다.|r")
    return false
  end
  local point = makePoint(mapID, x / 100, y / 100)
  local ok = secureCall(function() C_Map.SetUserWaypoint(point) end)
  if not ok then ns.say(ns.NG .. "길 안내를 놓지 못했습니다.|r") return false end
  if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
    secureCall(function() C_SuperTrack.SetSuperTrackedUserWaypoint(true) end)
  end
  ns.say(("길 안내: %s%s %.1f, %.1f  (지우기: %s/way|r)"):format(label and (label .. " — ") or "", ns.MapName(mapID), x, y, KEY))
  return true
end

local function clear()
  if inCombat() then return false end
  if C_Map and C_Map.ClearUserWaypoint then secureCall(function() C_Map.ClearUserWaypoint() end) end
  return true
end

local function findMap(q)
  q = q:gsub("%s", "")
  for id = 1411, 1458 do
    local info = C_Map.GetMapInfo(id)
    if info and info.name and info.name:gsub("%s", ""):find(q, 1, true) then return id end
  end
  for id in pairs(ns.ZoneLevels or {}) do
    local info = C_Map.GetMapInfo(id)
    if info and info.name and info.name:gsub("%s", ""):find(q, 1, true) then return id end
  end
end

SLASH_MAPKITWAY1 = "/way"
SLASH_MAPKITWAY2 = "/길"
SlashCmdList.MAPKITWAY = function(msg)
  msg = strtrim(msg or "")
  local x, y, rest = msg:match("^([%d%.]+)[,%s]+([%d%.]+)%s*(.*)$")
  local mapID
  if not x then
    local name
    name, x, y, rest = msg:match("^(%S+)%s+([%d%.]+)[,%s]+([%d%.]+)%s*(.*)$")
    if name then
      mapID = findMap(name)
      if not mapID then ns.say(ns.NG .. "'" .. name .. "' 지역을 찾지 못했습니다.|r") return end
    end
  end
  if not x then
    if C_Map and C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() then
      if clear() then ns.say("길 안내를 지웠습니다.") else ns.say(ns.NG .. "전투 중에는 길 안내를 지울 수 없습니다.|r") end
    end
    ns.say("길 안내 사용법:")
    print(ns.TAG .. "  " .. KEY .. "/way 45.2 63.1|r          지금 지역의 그 좌표로 (설명을 뒤에 붙여도 됨)")
    print(ns.TAG .. "  " .. KEY .. "/way 엘윈 45.2 63.1|r     지역 이름 일부로")
    print(ns.TAG .. "  " .. KEY .. "/way|r                    지우기")
    print(ns.TAG .. "  큰 지도에서 지도 도우미 아이콘을 " .. KEY .. "Ctrl+클릭|r 하면 그 자리로 길 안내")
    return
  end
  mapID = mapID or (C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
  if not mapID then ns.say(ns.NG .. "지금 지역을 모릅니다. 지역 이름을 같이 써 주세요.|r") return end
  ns.SetWaypoint(mapID, tonumber(x), tonumber(y), rest ~= "" and rest or nil)
end
