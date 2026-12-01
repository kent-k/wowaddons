-- 던전 네비 (DungeonNav)
-- 인던에 들어가면 그 던전 지도(게임 데이터의 지도 그림)를 자동으로 띄운다.
-- 블리자드가 인던 안 좌표를 애드온에 주지 않으므로, 내 위치는 Tracker.lua 가 방 이름·보스 전투로 추정하고,
-- 지도를 클릭해 직접 별로 표시할 수도 있다.

local ADDON, ns = ...
local TAG = "|cffffd100[던전 네비]|r "
local OK, NG, DIM, KEY = "|cff44ff44", "|cffff5555", "|cffaaaaaa", "|cffffff00"

local MAP_W, MAP_H = 1002, 668      -- 지도 그림 중 실제로 보이는 영역 (타일 4x3 = 1024x768 중)
local MIN_W, MAX_W = 300, 1400
local DEFAULTS = { width = 640, alpha = 1, autoOpen = true, lastFloor = {}, pins = {}, welcomed = false, questPanel = true,
  showRoom = true, showBosses = true, showRoute = true, showParty = true, precise = true, showRun = true, followFloor = true, kills = {} }

local db                             -- DungeonNavDB
local current, floorIdx              -- 지금 보여 주는 던전 ID / 층 번호
local autoOpened = false
local lastInstance                   -- 마지막으로 들어가 있던 인던 ID (새로 들어오면 표시를 지운다)

local function say(msg) print(TAG .. msg) end

-- 포에버 신규 던전(Guide.lua)을 목록에 넣고, 던전·공격대를 레벨 순으로 다시 줄 세운다
for iid, d in pairs(ns.NewDungeons or {}) do
  if not ns.Dungeons[iid] then ns.Dungeons[iid] = d end
end
do
  local order = {}
  for iid in pairs(ns.Dungeons) do order[#order + 1] = iid end
  local function lv(iid) return (ns.Levels and ns.Levels[iid] and ns.Levels[iid][1]) or 99 end
  table.sort(order, function(a, b)
    local ra, rb = ns.Dungeons[a].kind == "raid", ns.Dungeons[b].kind == "raid"
    if ra ~= rb then return not ra end
    if lv(a) ~= lv(b) then return lv(a) < lv(b) end
    return a < b
  end)
  ns.DungeonOrder = order
end

local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
local VERSION = getMeta(ADDON, "Version") or "?"
local function versionText()
  if VERSION:find("@project%-version@") then return NG .. "빌드 안 됨|r" end
  return OK .. VERSION .. "|r"
end

-- 지도 창 ------------------------------------------------------------------

local f = CreateFrame("Frame", "DungeonNavFrame", UIParent, "BasicFrameTemplateWithInset")
f:Hide()
f:SetFrameStrata("HIGH")
f:SetClampedToScreen(true)
f:SetMovable(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", f.StartMoving)
f:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local point, _, rel, x, y = self:GetPoint()
  db.point = { point, rel, x, y }
end)
tinsert(UISpecialFrames, "DungeonNavFrame")   -- ESC 로 닫기

f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
f.title:SetPoint("TOP", 0, -5)

-- 지도 그림 (타일 12장)
local canvas = CreateFrame("Frame", nil, f)
canvas:SetPoint("TOPLEFT", 8, -28)
canvas:SetClipsChildren(true)
local bg = canvas:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints()
bg:SetColorTexture(0.03, 0.03, 0.03, 1)
local tiles = {}
for i = 1, 12 do
  tiles[i] = canvas:CreateTexture(nil, "ARTWORK")
end
-- 신규 던전: 게임 미니맵 그림 조각 (지도 그림이 없는 층)
local pieces = {}
local function drawPieces(list)
  for _, t in ipairs(pieces) do t:Hide() end
  if not list then return end
  local scale = canvas:GetWidth() / MAP_W
  for i, p in ipairs(list) do
    local t = pieces[i]
    if not t then
      t = canvas:CreateTexture(nil, "ARTWORK")
      pieces[i] = t
    end
    t:SetDrawLayer("ARTWORK", math.max(-8, math.min(7, p[14] or 0)))
    t:SetTexture(p[1])
    t:SetTexCoord(p[6], p[7], p[8], p[9], p[10], p[11], p[12], p[13])
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", canvas, "TOPLEFT", p[2] * scale, -p[3] * scale)
    t:SetSize(math.max(1, p[4] * scale), math.max(1, p[5] * scale))
    t:Show()
  end
end

local arrow = canvas:CreateTexture(nil, "OVERLAY")
arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
arrow:SetSize(28, 28)
arrow:Hide()

-- 내 위치 표시 (지도 클릭으로 직접 찍는 별)
local pin = canvas:CreateTexture(nil, "OVERLAY")
pin:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
pin:SetSize(22, 22)
pin:Hide()

-- 아래 띠: [<] 층 이름 [>]   [목록]          안내
local prevBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
prevBtn:SetSize(28, 22)
prevBtn:SetText("<")
prevBtn:SetPoint("BOTTOMLEFT", 10, 8)

local floorText = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
floorText:SetPoint("LEFT", prevBtn, "RIGHT", 6, 0)
floorText:SetWidth(110)

local nextBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
nextBtn:SetSize(28, 22)
nextBtn:SetText(">")
nextBtn:SetPoint("LEFT", floorText, "RIGHT", 6, 0)

local listBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
listBtn:SetSize(64, 22)
listBtn:SetText("목록")
listBtn:SetPoint("LEFT", nextBtn, "RIGHT", 10, 0)

local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
hint:SetPoint("BOTTOMRIGHT", -24, 13)   -- 오른쪽 끝은 크기 손잡이 자리
hint:SetJustifyH("RIGHT")

local posText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
posText:SetPoint("BOTTOMRIGHT", hint, "TOPRIGHT", 0, 2)
posText:SetJustifyH("RIGHT")

local function layout()
  local w = math.floor(db.width)
  local h = math.floor(w * MAP_H / MAP_W)
  local tile = w / MAP_W * 256
  canvas:SetSize(w, h)
  for i, t in ipairs(tiles) do
    t:SetSize(tile, tile)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", ((i - 1) % 4) * tile, -math.floor((i - 1) / 4) * tile)
  end
  f:SetSize(w + 16, h + 28 + 40)
  f:SetAlpha(db.alpha)
  floorText:SetWidth(w >= 360 and 110 or 70)
  -- 아래 띠 안내: 창이 좁으면 줄이거나 숨긴다 (버튼과 겹치지 않게)
  if w >= 860 then
    hint:SetText("클릭: 내 위치 표시   우클릭: 지우기   휠: 층   모서리 끌기/Ctrl+휠: 크기   Alt+휠: 투명도")
  elseif w >= 600 then
    hint:SetText("클릭: 위치  우클릭: 지우기  휠: 층  모서리: 크기")
  else
    hint:SetText("")
  end
end

-- 지금 층의 내 위치 표시를 그린다
local function showPin()
  local p = current and db.pins[current] and db.pins[current][floorIdx]
  if not p then pin:Hide() return end
  local w, h = canvas:GetSize()
  pin:ClearAllPoints()
  pin:SetPoint("CENTER", canvas, "TOPLEFT", p[1] * w, -p[2] * h)
  pin:Show()
end

-- 지도 크기 바꾸기 (모서리 손잡이, Ctrl+휠, /던전 크기 공통)
local function setWidth(w)
  db.width = math.max(MIN_W, math.min(MAX_W, math.floor(w)))
  layout()
  local d = current and ns.Dungeons[current]
  drawPieces(d and d.floors[floorIdx or 1] and d.floors[floorIdx or 1].pieces)
  showPin()
  notifyView()
end

-- 오른쪽 아래 모서리 손잡이: 끌어서 크기 조절 (왼쪽 위는 제자리에 둔다)
local grip = CreateFrame("Button", nil, f)
grip:SetSize(16, 16)
grip:SetPoint("BOTTOMRIGHT", -3, 3)
grip:SetFrameLevel(f:GetFrameLevel() + 10)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
grip:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText("끌어서 지도 크기 바꾸기")
  GameTooltip:AddLine("지도 위에서 Ctrl+휠, 또는 /던전 크기 400 으로도 됩니다.", 1, 1, 1, true)
  GameTooltip:Show()
end)
grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
grip:SetScript("OnMouseDown", function(self)
  -- 크기가 바뀌어도 왼쪽 위가 움직이지 않게 기준점을 왼쪽 위로 바꾼다
  local l, t = f:GetLeft(), f:GetTop()
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
  self.startX = GetCursorPosition() / f:GetEffectiveScale()
  self.startW = db.width
  self:SetScript("OnUpdate", function()
    local x = GetCursorPosition() / f:GetEffectiveScale()
    setWidth(self.startW + (x - self.startX))
  end)
end)
grip:SetScript("OnMouseUp", function(self)
  self:SetScript("OnUpdate", nil)
  local point, _, rel, x, y = f:GetPoint()
  db.point = { point, rel, x, y }
end)

local function notifyView()
  if ns.OnView then ns.OnView() end
end

local function showFloor()
  local d = ns.Dungeons[current]
  if not d then return end
  floorIdx = math.max(1, math.min(floorIdx or 1, #d.floors))
  local fl = d.floors[floorIdx]
  for i, t in ipairs(tiles) do
    if fl.tiles then t:SetTexture(fl.tiles[i]); t:Show() else t:Hide() end
  end
  drawPieces(fl.pieces)
  f.title:SetText(d.name .. (fl.name ~= "" and ("  -  " .. fl.name) or ""))
  local multi = #d.floors > 1
  floorText:SetText(multi and (fl.name ~= "" and fl.name or (floorIdx .. "층")) .. (" (%d/%d)"):format(floorIdx, #d.floors) or "한 층짜리")
  prevBtn:SetEnabled(multi and floorIdx > 1)
  nextBtn:SetEnabled(multi and floorIdx < #d.floors)
  db.lastFloor[current] = floorIdx
  showPin()
  notifyView()
  if ns.RefreshSide then ns.RefreshSide() end
end

local function open(id, floor)
  if not ns.Dungeons[id] then return false end
  current = id
  floorIdx = floor or db.lastFloor[id] or 1
  layout()
  showFloor()
  f:Show()
  return true
end

local function changeFloor(delta)
  local d = ns.Dungeons[current]
  if not d then return end
  floorIdx = math.max(1, math.min(#d.floors, floorIdx + delta))
  showFloor()
end

prevBtn:SetScript("OnClick", function() changeFloor(-1) end)
nextBtn:SetScript("OnClick", function() changeFloor(1) end)

canvas:EnableMouseWheel(true)
canvas:SetScript("OnMouseWheel", function(_, delta)
  if IsControlKeyDown() then
    setWidth(db.width + delta * 40)
  elseif IsAltKeyDown() then
    db.alpha = math.max(0.2, math.min(1, db.alpha + delta * 0.1))
    f:SetAlpha(db.alpha)
  else
    changeFloor(-delta)   -- 휠을 아래로 굴리면 다음 층
  end
end)

-- 지도 클릭: 왼쪽 = 내 위치 표시, 오른쪽 = 지우기, 끌기 = 창 이동 ----------------

local dragging = false
canvas:EnableMouse(true)
canvas:RegisterForDrag("LeftButton")
canvas:SetScript("OnDragStart", function() dragging = true; f:StartMoving() end)
canvas:SetScript("OnDragStop", function()
  f:GetScript("OnDragStop")(f)
  dragging = false
end)
canvas:SetScript("OnMouseUp", function(self, button)
  if dragging or not current then return end
  if button == "RightButton" then
    if db.pins[current] then db.pins[current][floorIdx] = nil end
    showPin()
  elseif button == "LeftButton" then
    local cx, cy = GetCursorPosition()
    local s = self:GetEffectiveScale()
    local w, h = self:GetSize()
    local x = (cx / s - self:GetLeft()) / w
    local y = (self:GetTop() - cy / s) / h
    if x < 0 or x > 1 or y < 0 or y > 1 then return end
    db.pins[current] = db.pins[current] or {}
    db.pins[current][floorIdx] = { x, y }
    showPin()
  end
end)

-- 내 위치 화살표 (좌표를 받을 수 있을 때만) --------------------------------------

local artFloorCache = {}   -- [uiMapID] = 이 던전의 층 번호 또는 false

-- 게임이 알려 주는 지도(uiMapID)의 그림이 우리 층 그림과 같은지 첫 타일로 맞춰 본다
local function floorForUiMap(uiMapID)
  local key = current .. ":" .. uiMapID
  if artFloorCache[key] ~= nil then return artFloorCache[key] end
  local found = false
  local ok, tex = pcall(C_Map.GetMapArtLayerTextures, uiMapID, 1)
  if ok and type(tex) == "table" and tex[1] then
    for i, fl in ipairs(ns.Dungeons[current].floors) do
      if fl.tiles and fl.tiles[1] == tex[1] then found = i break end
    end
  end
  artFloorCache[key] = found
  return found
end

local posState   -- 마지막 안내 상태 (같은 글을 매번 다시 쓰지 않게)
local function setPosState(state, text)
  if posState == state and posText:GetText() == text then return end
  posState = state
  posText:SetText(text)
end

local function updateArrow()
  if not (C_Map and C_Map.GetBestMapForUnit and current) then arrow:Hide() return end
  local _, _, _, _, _, _, _, iid = GetInstanceInfo()
  if iid ~= current then
    arrow:Hide()
    setPosState("away", "")
    return
  end
  local uiMapID = C_Map.GetBestMapForUnit("player")
  local pos = uiMapID and C_Map.GetPlayerMapPosition(uiMapID, "player")
  local x, y
  if pos then x, y = pos:GetXY() end
  if not x or (x == 0 and y == 0) then
    arrow:Hide()
    setPosState("blocked", ns.StatusText and ns.StatusText() or "인던 안 좌표는 블리자드가 막음 · 클릭으로 위치 표시")
    return
  end
  local fi = floorForUiMap(uiMapID)
  if not fi then
    arrow:Hide()
    setPosState("nomatch", "내 위치: 좌표는 있으나 지도 그림이 달라 표시 안 함")
    return
  end
  if fi ~= floorIdx then floorIdx = fi; showFloor() end   -- 내가 있는 층으로 자동 전환
  local w, h = canvas:GetSize()
  arrow:ClearAllPoints()
  arrow:SetPoint("CENTER", canvas, "TOPLEFT", x * w, -y * h)
  local facing = GetPlayerFacing and GetPlayerFacing()
  if facing then arrow:SetRotation(facing) end
  arrow:Show()
  setPosState("ok", OK .. "내 위치 표시 중|r")
end

local elapsed = 0
f:SetScript("OnUpdate", function(_, dt)
  elapsed = elapsed + dt
  if elapsed < 0.1 then return end
  elapsed = 0
  updateArrow()
end)

-- 던전 목록 패널 -------------------------------------------------------------

local list
local function buildList()
  list = CreateFrame("Frame", "DungeonNavListFrame", f, "BasicFrameTemplateWithInset")
  list:SetPoint("TOPLEFT", f, "TOPRIGHT", -2, 0)
  list:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", -2, 0)
  list:SetWidth(250)
  list:Hide()
  local t = list:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  t:SetPoint("TOP", 0, -5)
  t:SetText("던전 목록")

  local scroll = CreateFrame("ScrollFrame", nil, list, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 8, -28)
  scroll:SetPoint("BOTTOMRIGHT", -28, 8)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(210, 10)
  scroll:SetScrollChild(content)

  local y = 0
  local lastKind
  for _, id in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[id]
    if d.kind ~= lastKind then
      lastKind = d.kind
      local h = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      h:SetPoint("TOPLEFT", 2, -y - 4)
      h:SetText(d.kind == "raid" and "— 공격대 —" or "— 던전 —")
      y = y + 20
    end
    local b = CreateFrame("Button", nil, content)
    b:SetSize(210, 18)
    b:SetPoint("TOPLEFT", 0, -y)
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    local label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", 6, 0)
    local lv = ns.Levels and ns.Levels[id]
    local lvText = lv and (lv[1] == lv[2] and (" " .. lv[1]) or (" " .. lv[1] .. "-" .. lv[2])) or ""
    label:SetText(d.name .. DIM .. lvText .. (#d.floors > 1 and (" (" .. #d.floors .. "층)") or "") .. "|r"
      .. (d.floors[1] and d.floors[1].pieces and " |cff66ccff신규|r" or ""))
    b:SetScript("OnClick", function()
      autoOpened = false
      open(id)
    end)
    y = y + 18
  end
  content:SetHeight(y + 4)
end

local function toggleList()
  if not list then buildList() end
  list:SetShown(not list:IsShown())
end
listBtn:SetScript("OnClick", toggleList)

-- 열기/닫기 -----------------------------------------------------------------

local function currentInstance()
  local _, instType, _, _, _, _, _, iid = GetInstanceInfo()
  if (instType == "party" or instType == "raid") and ns.Dungeons[iid] then return iid end
end

-- 다른 애드온(지도 도우미)에서 던전 지도 열기. 인스턴스 mapID, 지도가 있으면 true
function DungeonNav_Open(id)
  return open(id)
end

function DungeonNav_Toggle()
  if f:IsShown() then f:Hide() return end
  local iid = currentInstance()
  if iid then open(iid) return end
  if current then open(current) return end
  open(ns.DungeonOrder[1])
  toggleList()
  say("인던 밖이라 목록을 열었습니다. 보고 싶은 던전을 고르세요.")
end
BINDING_HEADER_DUNGEONNAV = "던전 네비"
BINDING_NAME_DUNGEONNAV_TOGGLE = "던전 지도 열기/닫기"

-- 던전 퀘스트 목록 (지도 창 왼쪽) ----------------------------------------------------
-- 퀘스트 목록은 지역 머리글 아래에 묶이고, 던전 퀘스트는 던전 이름 머리글 아래에 들어간다.
-- 지금 인던 이름과 같은 머리글 아래 퀘스트만 보여 준다.

local questBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
questBtn:SetSize(64, 22)
questBtn:SetText("보스·퀘")
questBtn:SetPoint("LEFT", listBtn, "RIGHT", 6, 0)

local qp = CreateFrame("Frame", "DungeonNavQuestFrame", f, "BasicFrameTemplateWithInset")
qp:SetPoint("TOPRIGHT", f, "TOPLEFT", 2, 0)
qp:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", 2, 0)
qp:SetWidth(230)
qp:Hide()
qp.title = qp:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
qp.title:SetPoint("TOP", 0, -5)
qp.title:SetText("우두머리 · 퀘스트")
qp.text = qp:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
qp.text:SetPoint("TOPLEFT", 12, -30)
qp.text:SetPoint("RIGHT", -12, 0)
qp.text:SetJustifyH("LEFT")
qp.text:SetJustifyV("TOP")
qp.text:SetSpacing(2)

local function squash(s) return (s or ""):gsub("%s", "") end

-- 퀘스트 목록 읽기 (옛 API / 새 API)
local function questEntries()
  local list = {}
  if GetNumQuestLogEntries and GetQuestLogTitle then
    local n = GetNumQuestLogEntries()
    for i = 1, n do
      local title, level, _, isHeader, isCollapsed, isComplete = GetQuestLogTitle(i)
      list[#list + 1] = { index = i, title = title, level = level, header = isHeader, collapsed = isCollapsed, complete = isComplete == 1 or isComplete == true }
    end
  elseif C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
      local q = C_QuestLog.GetInfo(i)
      if q then
        list[#list + 1] = { index = i, title = q.title, level = q.level, header = q.isHeader, collapsed = q.isCollapsed,
          complete = q.questID and C_QuestLog.IsComplete and C_QuestLog.IsComplete(q.questID) }
      end
    end
  end
  return list
end

local function objectives(index)
  local out = {}
  if GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
    for j = 1, (GetNumQuestLeaderBoards(index) or 0) do
      local text, _, finished = GetQuestLogLeaderBoard(j, index)
      if text then out[#out + 1] = { text = text, done = finished } end
    end
  end
  return out
end

local function dungeonQuests()
  local name = GetInstanceInfo()
  local want = { squash(name) }
  if current and ns.Dungeons[current] then want[2] = squash(ns.Dungeons[current].name) end
  local found, collapsed, quests = false, false, {}
  local inside = false
  for _, e in ipairs(questEntries()) do
    if e.header then
      local h = squash(e.title)
      inside = false
      for _, w in ipairs(want) do
        if w ~= "" and (h == w or h:find(w, 1, true) or w:find(h, 1, true)) then inside = true end
      end
      if inside then found = true; collapsed = e.collapsed and true or false end
    elseif inside then
      e.objectives = objectives(e.index)
      quests[#quests + 1] = e
    end
  end
  return found, collapsed, quests
end

local function refreshQuests()
  if not qp:IsShown() then return end
  local found, collapsed, quests = dungeonQuests()
  local L = {}
  if ns.BossLines then
    for _, line in ipairs(ns.BossLines()) do L[#L + 1] = line end
    if #L > 0 then L[#L + 1] = " " end
  end
  L[#L + 1] = "|cffffd100퀘스트|r"
  if not currentInstance() then
    L[#L + 1] = "|cffaaaaaa인던 안에서 그 던전의 퀘스트를 보여 줍니다.|r"
  elseif not found then
    L[#L + 1] = "|cffaaaaaa퀘스트 목록에 이 던전 퀘스트가 없습니다.|r"
    L[#L + 1] = " "
    L[#L + 1] = "|cffaaaaaa(퀘스트 목록에서 던전 이름 아래 묶인 퀘스트만 보여 줍니다)|r"
  elseif collapsed then
    L[#L + 1] = "|cffffd100퀘스트 목록에서 이 던전 묶음이 접혀 있습니다.|r"
    L[#L + 1] = "퀘스트 목록(L)을 열고 던전 이름 옆 [+] 를 눌러 펼치면 여기에 보입니다."
  elseif #quests == 0 then
    L[#L + 1] = "|cffaaaaaa이 던전 퀘스트가 없습니다.|r"
  else
    for _, q in ipairs(quests) do
      local color = q.complete and "|cff44ff44" or "|cffffd100"
      L[#L + 1] = color .. "[" .. tostring(q.level or "?") .. "] " .. (q.title or "?") .. (q.complete and "  (완료)" or "") .. "|r"
      for _, o in ipairs(q.objectives or {}) do
        L[#L + 1] = "   " .. (o.done and "|cff888888" or "|cffffffff") .. "- " .. o.text .. "|r"
      end
      L[#L + 1] = " "
    end
  end
  qp.text:SetText(table.concat(L, "\n"))
end

local function setQuestShown(on)
  db.questPanel = on
  qp:SetShown(on)
  refreshQuests()
end
questBtn:SetScript("OnClick", function() setQuestShown(not qp:IsShown()) end)
questBtn:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:SetText("우두머리 · 퀘스트", 1, 1, 1)
  GameTooltip:AddLine("지도 왼쪽에 이 던전 우두머리 순서(잡으면 자동 체크)와, 퀘스트 목록에서 이 던전 퀘스트·목표 진행도를 보여 줍니다.", nil, nil, nil, true)
  GameTooltip:Show()
end)
questBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
f:HookScript("OnShow", function()
  qp:SetShown(db.questPanel and (currentInstance() ~= nil or (ns.Guide and ns.Guide[current] ~= nil)))
  refreshQuests()
end)
ns.RefreshSide = refreshQuests
local qev = CreateFrame("Frame")
qev:RegisterEvent("QUEST_LOG_UPDATE")
qev:SetScript("OnEvent", refreshQuests)

local function onZoneChanged()
  local iid = currentInstance()
  if iid ~= lastInstance then
    if iid and db.pins[iid] then db.pins[iid] = nil end   -- 새로 들어온 인던: 지난번 위치 표시는 지운다
    lastInstance = iid
    if iid == current then showPin() end
  end
  if iid then
    if db.autoOpen and (current ~= iid or not f:IsShown()) then
      open(iid)
      autoOpened = true
      say(("%s 지도를 열었습니다. 닫기: ESC 또는 %s/던전|r, 자동 열기 끄기: %s/던전 자동|r"):format(ns.Dungeons[iid].name, KEY, KEY))
    end
  elseif autoOpened then
    f:Hide()            -- 인던에서 나오면 자동으로 연 지도는 닫는다
    autoOpened = false
  end
end

-- 명령어 ---------------------------------------------------------------------

local function showHelp()
  say("버전 " .. versionText())
  local lines = {
    "|cffffd100인던에 들어가면 지도가 자동으로 뜹니다.|r 보스 위치(해골)와 구역 이름이 그림에 있습니다.",
    "  " .. KEY .. "/던전|r            지도 열기/닫기 (인던 밖이면 목록)",
    "  " .. KEY .. "/던전 목록|r       던전 목록 열기",
    "  " .. KEY .. "/던전 <이름>|r     이름 일부로 열기  예) " .. KEY .. "/던전 검은바위|r",
    "  " .. KEY .. "/던전 자동|r       인던 들어갈 때 자동으로 열기 켜기/끄기 (지금: " .. (db.autoOpen and OK .. "켜짐|r" or NG .. "꺼짐|r") .. ")",
    "  " .. KEY .. "/던전 크기 400|r   지도 크기 바꾸기 (" .. MIN_W .. "~" .. MAX_W .. ", 창 오른쪽 아래 모서리를 끌어도 됨)",
    "  " .. KEY .. "/던전 초기화|r     창 위치/크기/투명도 되돌리기",
    "  " .. KEY .. "/던전 보스초기화|r 우두머리 체크 지우기",
    "  " .. KEY .. "/던전 동선|r · " .. KEY .. "/던전 보스|r · " .. KEY .. "/던전 방|r · " .. KEY .. "/던전 따라가기|r  추천 동선 / 우두머리 / 지금 방 / 내 위치 층 따라가기 켜고 끄기",
    "  " .. KEY .. "/던전 기록|r       이번 판 기록(진행 시간·보스 구간·경험치) 켜고 끄기",
    "  " .. KEY .. "/던전 정밀|r       정밀 위치 켜고 끄기 (다른 것을 추적해서 멈췄을 때 다시 켜기)",
    "  " .. KEY .. "/던전 파티|r       파티원 위치(그 사람도 던전 네비나 Forever Dungeon Routes 를 쓸 때) 켜고 끄기",
    "  " .. KEY .. "/던전 도움말|r     이 안내",
    "|cffffd100[퀘스트] 버튼:|r 인던 안에서 그 던전의 퀘스트와 목표 진행도를 지도 왼쪽에 보여 줍니다.",
    "|cffffd100지도 위에서:|r 클릭 = 내 위치에 별 표시, 우클릭 = 지우기, 휠 = 층 바꾸기, Ctrl+휠 = 크기, Alt+휠 = 투명도, 끌기 = 이동",
    "|cffffd100내 위치:|r 블리자드가 인던 안 좌표를 막아서, 게임이 알려 주는 방 이름·보스 전투·우두머리가 보일 때(이름표·대상)·입구로 대략 위치(금색 점)를 찍고 지금 방을 밝힙니다. 방 이름이 없는 곳에선 점이 흐려집니다. 아래 띠에 다음 우두머리",
    "|cffffd100정밀 위치:|r 던전 지도 창을 열어 두면, 게임 추적 표시를 잠깐 빌려 위치를 아는 비행 지점들까지의 거리를 재고 그걸로 내 위치를 계산해 화살표로 보여 줍니다(오차 몇 야드). 추적하던 퀘스트는 창을 닫거나 인던을 나가면 되돌립니다. 직접 다른 걸 추적하면 멈춥니다",
    "|cffffd100파티원:|r 파티원이 던전 네비나 Forever Dungeon Routes 를 쓰면 그 사람이 있는 방이 주황색으로 밝고 이름이 뜹니다",
    "|cffffd100우두머리:|r 지도에 해골 + 순서 번호, 마우스를 올리면 공략 메모. 잡으면 자동으로 체크. " .. KEY .. "/던전 보스초기화|r 로 체크 지우기",
    "|cffffd100추천 동선:|r 입구(초록 동그라미)에서 마지막 우두머리까지 초록에서 빨강으로 바뀌는 선과 화살표, 곁길은 점선. 파란 네모 = 다른 층(누르면 이동), 느낌표 = 메모",
    "|cffffd100신규 던전:|r 포에버 신규 던전 9곳은 게임에 지도 그림이 없어 게임 미니맵 그림을 이어 붙여 보여 줍니다. 목록에 레벨과 함께 나옵니다",
    "|cffffd100직접 표시:|r 지도 클릭 = 별 표시(층마다 하나, 인던에 새로 들어오면 지워짐), 우클릭 = 지우기",
    "|cffffd100단축키:|r ESC > 설정 > 단축키 > 던전 네비 에서 지정할 수 있습니다.",
  }
  for _, l in ipairs(lines) do print(TAG .. l) end
end

local function findByName(q)
  for _, id in ipairs(ns.DungeonOrder) do
    if ns.Dungeons[id].name:find(q, 1, true) then return id end
  end
end

local function slash(msg)
  msg = strtrim(msg or "")
  local lower = msg:lower()
  if msg == "" then
    DungeonNav_Toggle()
  elseif lower == "도움말" or lower == "help" or lower == "?" then
    showHelp()
  elseif lower == "목록" or lower == "list" then
    if not f:IsShown() then DungeonNav_Toggle() end
    if not list or not list:IsShown() then toggleList() end
  elseif lower == "자동" or lower == "auto" then
    db.autoOpen = not db.autoOpen
    say("인던 들어갈 때 자동 열기: " .. (db.autoOpen and OK .. "켜짐|r" or NG .. "꺼짐|r"))
  elseif lower:match("^크기") or lower:match("^size") then
    local n = tonumber(msg:match("(%d+)"))
    if n then
      setWidth(n)
      say(("지도 너비: %d (가능한 범위 %d~%d)"):format(db.width, MIN_W, MAX_W))
    else
      say(("지도 너비는 지금 %d 입니다. 예) %s/던전 크기 400|r  (범위 %d~%d, 창 오른쪽 아래 모서리를 끌어도 됩니다)"):format(db.width, KEY, MIN_W, MAX_W))
    end
  elseif lower == "방" or lower == "room" then
    db.showRoom = not db.showRoom
    say("지금 있는 방 밝히기: " .. (db.showRoom and OK .. "켜짐|r" or NG .. "꺼짐|r"))
    if ns.OnView then ns.OnView() end
  elseif lower == "보스" or lower == "boss" then
    db.showBosses = not db.showBosses
    say("우두머리 표시·목록: " .. (db.showBosses and OK .. "켜짐|r" or NG .. "꺼짐|r"))
    if ns.OnView then ns.OnView() end
    if ns.RefreshSide then ns.RefreshSide() end
  elseif lower == "기록" or lower == "run" then
    db.showRun = not db.showRun
    say("이번 판 기록(시간·경험치): " .. (db.showRun and OK .. "켜짐|r" or NG .. "꺼짐|r"))
    if ns.RefreshSide then ns.RefreshSide() end
  elseif lower == "정밀" or lower == "precise" then
    if db.precise == false or (ns.Locator and ns.Locator.held) then
      db.precise = true
      say("정밀 위치: " .. OK .. "켜짐|r  (지도 창을 열어 두면 비행 지점까지 거리로 위치를 계산합니다)")
      if ns.UpdateLocator then ns.UpdateLocator(true) end
    else
      db.precise = false
      say("정밀 위치: " .. NG .. "꺼짐|r  (추적 표시를 원래대로 돌려 둡니다)")
      if ns.UpdateLocator then ns.UpdateLocator() end
    end
  elseif lower == "파티" or lower == "party" then
    db.showParty = not db.showParty
    say("파티원 위치: " .. (db.showParty and OK .. "켜짐|r" or NG .. "꺼짐|r"))
    if ns.OnView then ns.OnView() end
  elseif lower == "동선" or lower == "route" then
    db.showRoute = not db.showRoute
    say("추천 동선: " .. (db.showRoute and OK .. "켜짐|r" or NG .. "꺼짐|r"))
    if ns.OnView then ns.OnView() end
  elseif lower == "따라가기" or lower == "follow" then
    db.followFloor = (db.followFloor == false)
    say("내 위치 층으로 지도 자동 전환: " .. (db.followFloor and OK .. "켜짐|r" or NG .. "꺼짐|r"))
  elseif lower == "보스초기화" or lower == "bossreset" then
    if ns.ResetKills then ns.ResetKills() end
    say("우두머리 체크를 지웠습니다.")
  elseif lower == "초기화" or lower == "reset" then
    db.width, db.alpha, db.point = DEFAULTS.width, DEFAULTS.alpha, nil
    f:ClearAllPoints()
    f:SetPoint("CENTER")
    layout()
    showPin()
    say("창 위치/크기/투명도를 되돌렸습니다.")
  else
    local id = findByName(msg)
    if id then
      autoOpened = false
      open(id)
    else
      say(NG .. "'" .. msg .. "' 던전을 찾지 못했습니다.|r " .. KEY .. "/던전 목록|r 으로 확인하세요.")
    end
  end
end

-- Tracker.lua 가 쓰는 것
ns.frame, ns.canvas = f, canvas
ns.MAP_W, ns.MAP_H = MAP_W, MAP_H
ns.CurrentInstance = currentInstance
function ns.View() return current, floorIdx end
function ns.ShowFloorIndex(i)
  if not current or not ns.Dungeons[current] then return end
  if i and i ~= floorIdx then floorIdx = i; showFloor() end
end
function ns.Say(msg) say(msg) end
function ns.DB() return db end

SLASH_DUNGEONNAV1 = "/던전"
SLASH_DUNGEONNAV2 = "/dn"
SLASH_DUNGEONNAV3 = "/dungeonnav"
SlashCmdList.DUNGEONNAV = slash

-- 시작 -----------------------------------------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:SetScript("OnEvent", function(_, event, arg1, arg2)
  if event == "ADDON_LOADED" then
    if arg1 ~= ADDON then return end
    DungeonNavDB = DungeonNavDB or {}
    db = DungeonNavDB
    for k, v in pairs(DEFAULTS) do
      if db[k] == nil then db[k] = type(v) == "table" and {} or v end
    end
    f:ClearAllPoints()
    if db.point then
      f:SetPoint(db.point[1], UIParent, db.point[2], db.point[3], db.point[4])
    else
      f:SetPoint("CENTER")
    end
    layout()
  elseif event == "PLAYER_ENTERING_WORLD" then
    if arg1 then   -- 처음 접속(isInitialLogin)일 때만 안내
      if not db.welcomed then
        db.welcomed = true
        say("설치 감사합니다! 인던에 들어가면 지도가 자동으로 뜹니다. 사용법: " .. KEY .. "/던전 도움말|r")
      else
        say("버전 " .. versionText() .. " 로드됨. 도움말: " .. KEY .. "/던전 도움말|r")
      end
    end
    if arg2 then lastInstance = currentInstance() end   -- /reload 는 새로 들어온 것이 아니므로 표시를 지우지 않는다
    onZoneChanged()
  else
    onZoneChanged()
  end
end)
