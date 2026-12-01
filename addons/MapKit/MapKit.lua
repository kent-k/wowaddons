-- 지도 도우미: 큰 지도에 출구·배/비행선·던전 입구·비행 조련사·영혼의 치유사 아이콘, 지역 레벨, 설정, 명령어
local ADDON, ns = ...
ns.TAG = "|cff66ccff[지도 도우미]|r "
ns.OK, ns.NG, ns.DIM, ns.KEY = "|cff44ff44", "|cffff5555", "|cffaaaaaa", "|cffffff00"
local OK, NG, DIM, KEY = ns.OK, ns.NG, ns.DIM, ns.KEY
local function say(msg) print(ns.TAG .. msg) end
ns.say = say

local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
ns.VERSION = (meta and meta(ADDON, "Version")) or "?"

-- 설정: 순서대로 지도 체크 상자에 나온다
local OPTIONS = {
  { "reveal", "안 가 본 곳 보이기", true },
  { "exits", "출구 화살표", true },
  { "travel", "배·비행선·지하철", true },
  { "dungeons", "던전·공격대 입구", true },
  { "flights", "비행 조련사", true },
  { "spirits", "영혼의 치유사", false },
  { "auction", "경매장", true },
  { "bank", "은행", true },
  { "inn", "여관 주인", true },
  { "repair", "수리 상인", true },
  { "mail", "우편함", true },
  { "trainers", "내 직업 훈련사 (특성 초기화)", true },
  { "profs", "전문기술 훈련사", false },
  { "fishing", "낚시 숙련도", true },
  { "levels", "지역 레벨", true },
  { "tint", "안 가 본 곳 푸르게", true },
  { "unlock", "지도 옮기기·크기 조절", true },
  { "noblack", "전체 지도 검은 바탕 없애기", true },
}
local LABEL = {}
for _, o in ipairs(OPTIONS) do LABEL[o[1]] = o[2] end
local db

-- 아이콘: 게임에 있는 아틀라스를 먼저 쓰고, 없으면 그림 파일
local ICON = {
  exit = { nil, 136431 },                                  -- interface/minimap/minimaparrow (위쪽 → 돌려서 씀)
  boat = { "TaxiNode_Continent_Neutral", 1686581 },        -- 배 / inv_misc_anchor
  zeppelin = { "TaxiNode_Continent_Horde", 136456 },       -- 비행선 / tracking/flightmaster
  tram = { "TaxiNode_Continent_Alliance", 136222 },        -- 지하철 / spell_shadow_teleport
  dungeon = { "Dungeon", 136222 },
  raid = { "Raid", 136222 },
  flight = { "TaxiNode_Neutral", 136456 },
  spirit = { nil, "Interface\\Icons\\Spell_Holy_Resurrection" },
  auction = { nil, 136452 },   -- interface/minimap/tracking/auctioneer
  bank = { nil, 136453 },      -- tracking/banker
  class = { nil, 136455 },     -- tracking/class
  prof = { nil, 136463 },      -- tracking/profession
  inn = { nil, 136458 },       -- tracking/innkeeper
  repair = { nil, 136465 },    -- tracking/repair
  mail = { nil, 136459 },      -- tracking/mailbox
}
local KIND_TEXT = { boat = "배", zeppelin = "비행선", tram = "지하철" }

local function hasAtlas(name)
  return name and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

local function setIcon(tex, kind, atlas)
  local a, file = (ICON[kind] or {})[1], (ICON[kind] or {})[2]
  atlas = atlas or a
  tex:SetRotation(0)
  if hasAtlas(atlas) then
    tex:SetAtlas(atlas)
    return true
  end
  tex:SetTexture(file)
  tex:SetTexCoord(0, 1, 0, 1)
  return false
end

function ns.MapName(id)
  local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
  return (info and info.name) or ("지역 " .. tostring(id))
end

local function names(ids)
  local t = {}
  for i, id in ipairs(ids) do t[i] = ns.MapName(id) end
  return table.concat(t, ", ")
end

local function instanceName(id)
  local n = GetRealZoneText and GetRealZoneText(id)
  if n and n ~= "" then return n end
end

local function levelText(lv)
  if not lv then return nil end
  if lv[1] == lv[2] then return "레벨 " .. lv[1] end
  return ("레벨 %d~%d"):format(lv[1], lv[2])
end

-- 지도 아이콘 -------------------------------------------------------------------------
-- 블리자드 지도 핀 시스템(AddDataProvider)에 끼어들지 않고, 지도 그림(캔버스) 위에 우리 버튼을 직접 올린다.
-- 블리자드 지도 표에 값을 쓰면 전투 중 차단 오류가 날 수 있어서다.

local holder, pool, used, pins = nil, {}, 0, {}
local lastMap, lastW, lastScale

local function pinEnter(self)
  local info = self.info
  if not info then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  local k = info.kind
  if k == "exit" then
    GameTooltip:SetText("출구 → " .. names(info.to), 1, 0.85, 0.2)
    local lv = levelText(ns.ZoneLevels[info.to[1]])
    if lv then GameTooltip:AddLine(lv, 1, 1, 1) end
    GameTooltip:AddLine("이쪽으로 가면 나오는 지역입니다 (대략 위치).", 0.8, 0.8, 0.8, true)
    GameTooltip:AddLine("누르면 " .. ns.MapName(info.to[1]) .. " 지도로 넘어갑니다.", 0.6, 0.6, 0.6, true)
  elseif k == "dungeon" or k == "raid" then
    GameTooltip:SetText(info.name, 1, 0.82, 0)
    GameTooltip:AddLine((k == "raid") and "공격대" or "던전", 1, 1, 1)
    local lv = levelText(ns.DungeonLevels[info.id])
    if lv then GameTooltip:AddLine(lv, 1, 1, 1) end
    GameTooltip:AddLine("입구 근처 (유령이 되살아나는 곳)", 0.8, 0.8, 0.8)
    if DungeonNav_Open then GameTooltip:AddLine("누르면 던전 네비로 던전 지도를 엽니다.", 0.6, 0.6, 0.6, true) end
  elseif k == "flight" then
    GameTooltip:SetText(info.name or "비행 조련사", 1, 1, 1)
    GameTooltip:AddLine("비행 조련사", 0.4, 1, 0.4)
  elseif k == "spirit" then
    GameTooltip:SetText("영혼의 치유사", 0.6, 0.8, 1)
  elseif k == "auction" then
    GameTooltip:SetText("경매장", 1, 0.82, 0)
    GameTooltip:AddLine(info.name, 1, 1, 1)
  elseif k == "bank" then
    GameTooltip:SetText("은행", 1, 0.82, 0)
    GameTooltip:AddLine(info.name, 1, 1, 1)
  elseif k == "inn" then
    GameTooltip:SetText("여관", 1, 0.82, 0)
    GameTooltip:AddLine(info.name, 1, 1, 1)
    GameTooltip:AddLine("귀환석 위치 정하기, 휴식", 0.8, 0.8, 0.8)
  elseif k == "mail" then
    GameTooltip:SetText("우편함", 1, 0.82, 0)
  elseif k == "repair" then
    GameTooltip:SetText("수리", 1, 0.82, 0)
    GameTooltip:AddLine(info.name, 1, 1, 1)
    if info.sub then GameTooltip:AddLine(info.sub, 0.4, 1, 0.4) end
  elseif k == "class" or k == "prof" then
    GameTooltip:SetText(info.name, 1, 1, 1)
    if info.sub then GameTooltip:AddLine(info.sub, 0.4, 1, 0.4) end
    if k == "class" then GameTooltip:AddLine("기술 배우기, 특성 초기화 (말 걸어서)", 0.8, 0.8, 0.8, true) end
  else
    GameTooltip:SetText((KIND_TEXT[k] or "탈것") .. " 타는 곳", 1, 1, 1)
    GameTooltip:AddLine("→ " .. names(info.to), 0.4, 1, 0.4, true)
    GameTooltip:AddLine("누르면 " .. ns.MapName(info.to[1]) .. " 지도로 넘어갑니다.", 0.6, 0.6, 0.6, true)
  end
  GameTooltip:AddLine("Ctrl+클릭: 여기로 길 안내", 0.5, 0.8, 1)
  GameTooltip:Show()
end

local function pinClick(self, button)
  local info = self.info
  if button ~= "LeftButton" or not info then return end
  if IsControlKeyDown() and ns.SetWaypoint then          -- Ctrl+클릭: 그 자리로 길 안내
    local label = info.name or (info.to and ns.MapName(info.to[1]) and ("→ " .. ns.MapName(info.to[1]))) or nil
    ns.SetWaypoint(WorldMapFrame:GetMapID(), info.x, info.y, label)
    return
  end
  if info.kind == "dungeon" or info.kind == "raid" then
    if DungeonNav_Open then DungeonNav_Open(info.id) end
  elseif info.to and info.to[1] then
    WorldMapFrame:SetMapID(info.to[1])
  end
end

local function acquire()
  used = used + 1
  local b = pool[used]
  if not b then
    b = CreateFrame("Button", nil, holder)
    b.Icon = b:CreateTexture(nil, "ARTWORK")
    b.Icon:SetAllPoints()
    b.Label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.Label:SetShadowOffset(1, -1)
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnEnter", pinEnter)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:SetScript("OnClick", pinClick)
    pool[used] = b
  end
  return b
end

local function style(b, info)
  b.info = info
  b.Icon:SetVertexColor(1, 1, 1)
  b.Label:ClearAllPoints()
  b.Label:Hide()
  local atlased = setIcon(b.Icon, info.kind, info.atlas)
  if info.kind == "exit" then
    b:SetSize(24, 24)
    -- 지도 가운데에서 바깥쪽을 가리키게 (화살표 그림은 위쪽 = 0)
    b.Icon:SetRotation(math.atan2(50 - info.y, info.x - 50) - math.pi / 2)
    b.Icon:SetVertexColor(1, 0.85, 0.2)
    b.Label:SetText(names(info.to))
    if info.y > 80 then b.Label:SetPoint("BOTTOM", b, "TOP", 0, 0)
    else b.Label:SetPoint("TOP", b, "BOTTOM", 0, 0) end
    b.Label:Show()
  elseif info.kind == "spirit" then
    b:SetSize(14, 14)
    b.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  elseif info.kind == "flight" or info.kind == "auction" or info.kind == "bank" or info.kind == "class" or info.kind == "prof"
    or info.kind == "inn" or info.kind == "repair" or info.kind == "mail" then
    b:SetSize(16, 16)
  else
    b:SetSize(20, 20)
    if not atlased then b.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  end
end

-- 확대해도 아이콘은 비슷한 크기로 (캔버스 배율의 반대로)
local function canvasScale()
  local sc = WorldMapFrame.ScrollContainer
  local ok, v = pcall(function() return sc:GetCanvasScale() end)
  return (ok and v and v > 0) and v or 1
end

local function layout()
  local w, h = holder:GetWidth(), holder:GetHeight()
  local cs = canvasScale()
  local s = math.min(1.6, math.max(0.6, 1 / cs))
  lastW, lastScale = w, cs
  for i = 1, used do
    local b = pool[i]
    b:SetScale(s)
    b:ClearAllPoints()
    b:SetPoint("CENTER", holder, "TOPLEFT", b.info.x / 100 * w / s, -b.info.y / 100 * h / s)
  end
end

local function myFactionOK(f)
  -- Enum.FlightPathFaction: 0 중립, 1 호드, 2 얼라이언스
  if not f or f == 0 then return true end
  local mine = UnitFactionGroup("player")
  return (f == 1 and mine == "Horde") or (f == 2 and mine == "Alliance")
end

local function collect(id)
  wipe(pins)
  local function add(info) pins[#pins + 1] = info end
  if db.spirits then
    local s = ns.SpiritHealers[id]
    if s then for i = 1, #s, 2 do add({ kind = "spirit", x = s[i], y = s[i + 1] }) end end
  end
  if db.flights and C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap then
    local ok, nodes = pcall(C_TaxiMap.GetTaxiNodesForMap, id)
    for _, n in ipairs(ok and nodes or {}) do
      local p = n.position
      local x, y = p and p.x, p and p.y
      if x and myFactionOK(n.faction) then
        add({ kind = "flight", x = x * 100, y = y * 100, name = n.name, atlas = n.atlasName })
      end
    end
  end
  local npcs = ns.Npcs and ns.Npcs[id]
  if npcs and (db.auction or db.bank or db.trainers or db.profs or db.inn or db.repair or db.mail) then
    local _, myClass = UnitClass("player")
    local myFac = (UnitFactionGroup("player") == "Horde") and "H" or "A"
    for _, n in ipairs(npcs) do
      local x, y, kind, cls, grade, fac, name, sub = n[1], n[2], n[3], n[4], n[5], n[6], n[7], n[8]
      if fac and fac:find(myFac, 1, true) then
        if (kind == "auction" and db.auction)
          or (kind == "bank" and db.bank)
          or (kind == "class" and db.trainers and cls == myClass)
          or (kind == "prof" and db.profs)
          or (kind == "inn" and db.inn)
          or (kind == "repair" and db.repair)
          or (kind == "mail" and db.mail) then
          add({ kind = kind, x = x, y = y, name = name, sub = sub, grade = grade })
        end
      end
    end
  end
  if db.dungeons then
    for _, d in ipairs(ns.Dungeons[id] or {}) do
      local name = not ns.HIDDEN_INSTANCES[d[3]] and instanceName(d[3])
      if name then add({ kind = (d[4] == 1) and "raid" or "dungeon", x = d[1], y = d[2], id = d[3], name = name }) end
    end
  end
  if db.travel then
    for _, t in ipairs(ns.GameTransports[id] or {}) do
      local x, y, z, _, to = t[1], t[2], t[3], t[4], t[5]
      -- 배는 물 높이(0), 비행선은 탑 위
      if #to > 0 then add({ kind = (z >= 20) and "zeppelin" or "boat", x = x, y = y, to = to }) end
    end
    for _, t in ipairs(ns.ManualTransports) do
      local kind, a, b = t[1], t[2], t[3]
      if a[1] == id then add({ kind = kind, x = a[2], y = a[3], to = { b[1] } }) end
      if b[1] == id then add({ kind = kind, x = b[2], y = b[3], to = { a[1] } }) end
    end
  end
  if db.exits and ns.Exits[id] then
    for _, e in ipairs(ns.Exits[id]) do add({ kind = "exit", x = e[1], y = e[2], to = e[3] }) end
  end
end

local function refresh()
  for i = 1, used do pool[i]:Hide() end
  used = 0
  local id = WorldMapFrame:GetMapID()
  lastMap = id
  if not id or not db then return end
  collect(id)
  for _, info in ipairs(pins) do
    local b = acquire()
    style(b, info)
    b:Show()
  end
  layout()
  if ns.UpdateLevelText then ns.UpdateLevelText(id) end
end

-- 다음 프레임에 다시 채운다 (설정을 바꿨을 때)
function ns.RefreshPins()
  lastMap = nil
end

local function buildHolder()
  local canvas = WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
  if not canvas then return end
  holder = CreateFrame("Frame", nil, canvas)
  holder:SetAllPoints(canvas)
  holder:SetFrameLevel(canvas:GetFrameLevel() + 1000)
  -- 지도가 열려 있는 동안만 돈다: 지역이 바뀌면 다시 채우고, 확대/크기가 바뀌면 다시 놓는다
  holder:SetScript("OnUpdate", function()
    local id = WorldMapFrame:GetMapID()
    if id ~= lastMap then
      refresh()
    elseif holder:GetWidth() ~= lastW or canvasScale() ~= lastScale then
      layout()
    end
  end)
end

-- 큰 지도 왼쪽 위: [지도 도우미] 버튼 → 체크 상자 목록, 옆에 지역 레벨 ------------------------------

local panel, levelFS, boxes = nil, nil, {}

function ns.UpdateLevelText(id)
  if not levelFS then return end
  local parts = {}
  local lv = db.levels and levelText(ns.ZoneLevels[id])
  if lv then parts[#parts + 1] = lv end
  local fish = db.fishing and ns.FishingLevels[id]
  if fish then parts[#parts + 1] = "낚시 " .. fish end
  levelFS:SetText(#parts > 0 and (ns.MapName(id) .. "  " .. table.concat(parts, "  ·  ")) or "")
end

local function syncBoxes()
  for k, cb in pairs(boxes) do cb:SetChecked(db[k] and true or false) end
end

local function buildPanel()
  local area = WorldMapFrame.ScrollContainer or WorldMapFrame
  local top = CreateFrame("Frame", nil, WorldMapFrame)
  top:SetPoint("TOPLEFT", area, "TOPLEFT", 6, -6)
  top:SetSize(200, 22)
  top:SetFrameStrata("HIGH")

  local btn = CreateFrame("Button", nil, top, "UIPanelButtonTemplate")
  btn:SetSize(92, 20)
  btn:SetPoint("TOPLEFT")
  btn:SetText("지도 도우미")
  levelFS = top:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  levelFS:SetPoint("LEFT", btn, "RIGHT", 8, 0)
  levelFS:SetShadowOffset(1, -1)

  panel = CreateFrame("Frame", nil, top, "BackdropTemplate")
  panel:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 0, -2)
  panel:SetSize(190, #OPTIONS * 20 + 10)
  if panel.SetBackdrop then
    panel:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    panel:SetBackdropColor(0, 0, 0, 0.75)
  end
  panel:Hide()
  for i, o in ipairs(OPTIONS) do
    local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    cb:SetSize(20, 20)
    cb:SetPoint("TOPLEFT", 4, -5 - (i - 1) * 20)
    local t = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    t:SetPoint("LEFT", cb, "RIGHT", 1, 0)
    t:SetText(o[2])
    cb:SetScript("OnClick", function(self) ns.Set(o[1], self:GetChecked() and true or false) end)
    boxes[o[1]] = cb
  end
  btn:SetScript("OnClick", function()
    panel:SetShown(not panel:IsShown())
    db.panelOpen = panel:IsShown()
  end)
  btn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("지도 도우미")
    GameTooltip:AddLine("눌러서 표시할 것 고르기. 명령어: /지도", 1, 1, 1)
    GameTooltip:AddLine("지도 옮기기 = 제목 줄 끌기, 크기 = 오른쪽 아래 모서리 끌기", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  btn:SetScript("OnLeave", GameTooltip_Hide)
  panel:SetShown(db.panelOpen and true or false)
end

-- 설정 -----------------------------------------------------------------------------------

function ns.Set(key, value)
  db[key] = value
  say(LABEL[key] .. ": " .. (value and (OK .. "켬|r") or (NG .. "끔|r")))
  syncBoxes()
  if key == "reveal" or key == "tint" then
    if ns.RedrawReveal then ns.RedrawReveal() end
  elseif key == "unlock" or key == "noblack" then
    if ns.ApplyMapFrame then ns.ApplyMapFrame() end
  else
    ns.RefreshPins()
  end
end

function ns.Enabled(key) return db and db[key] end

local function onoff(v) return v and (OK .. "켬|r") or (NG .. "끔|r") end

local CMD = {
  { "안개", "reveal" }, { "출구", "exits" }, { "탈것", "travel" }, { "던전", "dungeons" },
  { "비행", "flights" }, { "치유사", "spirits" }, { "레벨", "levels" }, { "색", "tint" },
  { "경매장", "auction" }, { "은행", "bank" }, { "여관", "inn" }, { "수리", "repair" }, { "우편함", "mail" }, { "훈련사", "trainers" }, { "전문기술", "profs" }, { "낚시", "fishing" },
  { "이동", "unlock" }, { "바탕", "noblack" },
}
local ALIAS = { fog = "reveal", exit = "exits", travel = "travel", dungeon = "dungeons", flight = "flights",
  spirit = "spirits", level = "levels", auction = "auction", bank = "bank", inn = "inn", repair = "repair", mail = "mail", trainer = "trainers", prof = "profs", fishing = "fishing", tint = "tint", move = "unlock", black = "noblack" }

local function help()
  say("버전 " .. ns.VERSION .. " — 큰 지도(M)에 안 가 본 곳까지 다 보이고, 출구·탈것·던전 입구·비행 조련사를 표시합니다.")
  for _, c in ipairs(CMD) do
    print(ns.TAG .. ("  %s/지도 %s|r  %s  지금 %s"):format(KEY, c[1], LABEL[c[2]], onoff(db[c[2]])))
  end
  print(ns.TAG .. "  " .. KEY .. "/지도 초기화|r  지도 위치·크기 되돌리기")
  print(ns.TAG .. "  지도 옮기기 = 제목 줄 끌기, 크기 = 오른쪽 아래 모서리 끌기 (작은 지도·전체 지도 따로 기억).")
  print(ns.TAG .. "  아이콘에 마우스를 올리면 설명, 누르면 그 지역 지도로 (던전은 던전 네비 지도).")
  print(ns.TAG .. "  큰 지도 왼쪽 위 [지도 도우미] 버튼으로도 켜고 끌 수 있습니다.")
  print(ns.TAG .. "  " .. DIM .. "출구·배 위치 일부는 대략입니다. 틀린 곳은 큰 지도 아래 '마우스 좌표'(편의 모음)를 알려 주세요.|r")
end

SLASH_MAPKIT1 = "/지도"
SLASH_MAPKIT2 = "/mapkit"
SlashCmdList.MAPKIT = function(msg)
  msg = strtrim(msg or ""):lower()
  local key = ALIAS[msg]
  for _, c in ipairs(CMD) do if c[1] == msg then key = c[2] end end
  if msg == "초기화" or msg == "reset" then
    if ns.ResetMapFrame and WorldMapFrame then ns.ResetMapFrame() end
    say("지도 크기를 되돌렸습니다. 위치는 지도를 닫았다 다시 열면 원래 자리로 갑니다.")
  elseif key then
    ns.Set(key, not db[key])
  else
    help()
  end
end

-- 시작 -----------------------------------------------------------------------------------
-- 큰 지도(Blizzard_WorldMap)는 처음 열 때 로드될 수 있어서, 로드된 뒤에 붙인다

local setupDone
local function setup()
  if setupDone or not WorldMapFrame or not db then return end
  setupDone = true
  buildHolder()
  buildPanel()
  WorldMapFrame:HookScript("OnShow", function()
    syncBoxes()
    ns.RefreshPins()
  end)
  if ns.HookReveal then ns.HookReveal() end
  if ns.SetupMapFrame then ns.SetupMapFrame(db) end
end

local function worldMapLoaded()
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  if not WorldMapFrame then return false end
  return not f or f("Blizzard_WorldMap") or WorldMapFrame.GetCanvas ~= nil
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == "Blizzard_WorldMap" then setup() return end
    if arg1 ~= ADDON then return end
    MapKitDB = MapKitDB or {}
    db = MapKitDB
    for _, o in ipairs(OPTIONS) do if db[o[1]] == nil then db[o[1]] = o[3] end end
    if worldMapLoaded() then setup() end
  elseif event == "PLAYER_LOGIN" then
    if worldMapLoaded() then setup() end
    if not db.welcomed then
      db.welcomed = true
      say("설치 감사합니다! 큰 지도(M)를 열면 안 가 본 곳까지 다 보이고, 출구·탈것·던전 입구가 표시됩니다. 사용법: " .. KEY .. "/지도|r")
    else
      say(("버전 %s 로드됨. 사용법: %s/지도|r"):format(ns.VERSION, KEY))
    end
  end
end)
