-- 지도 도우미: 큰 지도에 출구(어디로 이어지는지)·배/비행선 아이콘, 설정, 명령어
local ADDON, ns = ...
ns.TAG = "|cff66ccff[지도 도우미]|r "
ns.OK, ns.NG, ns.DIM, ns.KEY = "|cff44ff44", "|cffff5555", "|cffaaaaaa", "|cffffff00"
local OK, NG, DIM, KEY = ns.OK, ns.NG, ns.DIM, ns.KEY
local function say(msg) print(ns.TAG .. msg) end
ns.say = say

local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
ns.VERSION = (meta and meta(ADDON, "Version")) or "?"

local DEFAULTS = { reveal = true, tint = true, exits = true, travel = true }
local db

local ICON = {
  exit = 136431,        -- interface/minimap/minimaparrow (위쪽을 가리킴 → 돌려서 씀)
  boat = 1686581,       -- interface/icons/inv_misc_anchor
  zeppelin = 136456,    -- interface/minimap/tracking/flightmaster
  tram = 136222,        -- interface/icons/spell_shadow_teleport
}
local KIND_TEXT = { boat = "배", zeppelin = "비행선", tram = "지하철" }

function ns.MapName(id)
  local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
  return (info and info.name) or ("지역 " .. tostring(id))
end

local function names(ids)
  local t = {}
  for i, id in ipairs(ids) do t[i] = ns.MapName(id) end
  return table.concat(t, ", ")
end

-- 지도 아이콘 -------------------------------------------------------------------------

MapKitPinMixin = CreateFromMixins(MapCanvasPinMixin)

function MapKitPinMixin:OnLoad()
  pcall(self.UseFrameLevelType, self, "PIN_FRAME_LEVEL_AREA_POI")
  pcall(self.SetScalingLimits, self, 1, 1.0, 1.25)
end

function MapKitPinMixin:OnAcquired(info)
  self.info = info
  self:SetPosition(info.x / 100, info.y / 100)
  self.Icon:SetTexture(ICON[info.kind])
  self.Icon:SetRotation(0)
  self.Icon:SetTexCoord(0, 1, 0, 1)
  self.Label:ClearAllPoints()
  if info.kind == "exit" then
    self:SetSize(24, 24)
    -- 지도 가운데에서 바깥쪽을 가리키게 (화살표 그림은 위쪽 = 0)
    local a = math.atan2(50 - info.y, info.x - 50)
    self.Icon:SetRotation(a - math.pi / 2)
    self.Icon:SetVertexColor(1, 0.85, 0.2)
    self.Label:SetText(names(info.to))
    if info.y > 80 then self.Label:SetPoint("BOTTOM", self, "TOP", 0, 0)
    else self.Label:SetPoint("TOP", self, "BOTTOM", 0, 0) end
    self.Label:Show()
  else
    self:SetSize(20, 20)
    self.Icon:SetVertexColor(1, 1, 1)
    if info.kind ~= "zeppelin" then self.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    self.Label:Hide()
  end
end

function MapKitPinMixin:OnMouseEnter()
  local info = self.info
  if not info then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  if info.kind == "exit" then
    GameTooltip:SetText("출구 → " .. names(info.to), 1, 0.85, 0.2)
    GameTooltip:AddLine("이쪽으로 가면 나오는 지역입니다 (대략 위치).", 1, 1, 1, true)
  else
    GameTooltip:SetText((KIND_TEXT[info.kind] or "탈것") .. " 타는 곳", 1, 1, 1)
    GameTooltip:AddLine("→ " .. names(info.to), 0.4, 1, 0.4, true)
  end
  GameTooltip:AddLine("누르면 " .. ns.MapName(info.to[1]) .. " 지도로 넘어갑니다.", 0.6, 0.6, 0.6, true)
  GameTooltip:Show()
end

function MapKitPinMixin:OnMouseLeave()
  GameTooltip:Hide()
end

function MapKitPinMixin:OnClick(button)
  if button == "LeftButton" and self.info and self.info.to[1] then
    self:GetMap():SetMapID(self.info.to[1])
  end
end

-- 지도에 아이콘을 채우는 데이터 제공자 ----------------------------------------------------

local Provider = CreateFromMixins(MapCanvasDataProviderMixin)

function Provider:RemoveAllData()
  self:GetMap():RemoveAllPinsByTemplate("MapKitPinTemplate")
end

function Provider:OnMapChanged()
  self:RefreshAllData()
end

function Provider:RefreshAllData()
  self:RemoveAllData()
  local map = self:GetMap()
  local id = map:GetMapID()
  if not id or not db then return end
  if db.exits and ns.Exits[id] then
    for _, e in ipairs(ns.Exits[id]) do
      map:AcquirePin("MapKitPinTemplate", { kind = "exit", x = e[1], y = e[2], to = e[3] })
    end
  end
  if db.travel then
    for _, t in ipairs(ns.GameTransports[id] or {}) do
      local x, y, z, _, to = t[1], t[2], t[3], t[4], t[5]
      if #to > 0 then
        map:AcquirePin("MapKitPinTemplate", { kind = (math.abs(z) >= 50) and "zeppelin" or "boat", x = x, y = y, to = to })
      end
    end
    for _, t in ipairs(ns.ManualTransports) do
      local kind, a, b = t[1], t[2], t[3]
      if a[1] == id then map:AcquirePin("MapKitPinTemplate", { kind = kind, x = a[2], y = a[3], to = { b[1] } }) end
      if b[1] == id then map:AcquirePin("MapKitPinTemplate", { kind = kind, x = b[2], y = b[3], to = { a[1] } }) end
    end
  end
end

function ns.RefreshPins()
  if WorldMapFrame and WorldMapFrame:IsShown() then Provider:RefreshAllData() end
end

-- 큰 지도 왼쪽 위 체크 상자 ----------------------------------------------------------------

local boxes = {}
local BOXES = {
  { "reveal", "안 가 본 곳 보이기" },
  { "exits", "출구" },
  { "travel", "배·비행선" },
}

local function buildBoxes()
  local holder = WorldMapFrame.ScrollContainer or WorldMapFrame
  local f = CreateFrame("Frame", nil, WorldMapFrame)
  f:SetPoint("TOPLEFT", holder, "TOPLEFT", 6, -6)
  f:SetSize(130, #BOXES * 20 + 4)
  f:SetFrameStrata("HIGH")
  for i, b in ipairs(BOXES) do
    local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    cb:SetSize(20, 20)
    cb:SetPoint("TOPLEFT", 0, -(i - 1) * 20)
    local t = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    t:SetPoint("LEFT", cb, "RIGHT", 1, 0)
    t:SetText(b[2])
    t:SetShadowOffset(1, -1)
    cb:SetScript("OnClick", function(self) ns.Set(b[1], self:GetChecked() and true or false) end)
    cb:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(b[2])
      GameTooltip:AddLine("지도 도우미 — /지도 도움말", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", GameTooltip_Hide)
    boxes[b[1]] = cb
  end
end

local function syncBoxes()
  for k, cb in pairs(boxes) do cb:SetChecked(db[k] and true or false) end
end

-- 설정 -----------------------------------------------------------------------------------

local LABEL = { reveal = "안 가 본 곳 보이기", tint = "안 가 본 곳 푸르게", exits = "출구 화살표", travel = "배·비행선 아이콘" }

function ns.Set(key, value)
  db[key] = value
  say(LABEL[key] .. ": " .. (value and (OK .. "켬|r") or (NG .. "끔|r")))
  syncBoxes()
  if key == "reveal" or key == "tint" then
    if ns.RedrawReveal then ns.RedrawReveal() end
  else
    ns.RefreshPins()
  end
end

function ns.Enabled(key) return db and db[key] end

local function onoff(v) return v and (OK .. "켬|r") or (NG .. "끔|r") end

local function help()
  say("버전 " .. ns.VERSION .. " — 큰 지도(M)에 안 가 본 곳까지 다 보이고, 출구와 배·비행선 타는 곳을 표시합니다.")
  print(ns.TAG .. "  " .. KEY .. "/지도 안개|r   안 가 본 곳 보이기  지금 " .. onoff(db.reveal))
  print(ns.TAG .. "  " .. KEY .. "/지도 색|r     안 가 본 곳을 살짝 푸르게  지금 " .. onoff(db.tint))
  print(ns.TAG .. "  " .. KEY .. "/지도 출구|r   지도 가장자리 출구 화살표  지금 " .. onoff(db.exits))
  print(ns.TAG .. "  " .. KEY .. "/지도 탈것|r   배·비행선·지하철 아이콘  지금 " .. onoff(db.travel))
  print(ns.TAG .. "  아이콘에 마우스를 올리면 어디로 가는지 나오고, 누르면 그 지역 지도로 넘어갑니다.")
  print(ns.TAG .. "  큰 지도 왼쪽 위 체크 상자로도 켜고 끌 수 있습니다.")
  print(ns.TAG .. "  " .. DIM .. "출구 위치는 대략입니다. 틀린 곳은 큰 지도 아래 '마우스 좌표'(편의 모음)를 알려 주세요.|r")
end

SLASH_MAPKIT1 = "/지도"
SLASH_MAPKIT2 = "/mapkit"
SlashCmdList.MAPKIT = function(msg)
  msg = strtrim(msg or ""):lower()
  if msg == "안개" or msg == "fog" or msg == "reveal" then ns.Set("reveal", not db.reveal)
  elseif msg == "색" or msg == "tint" then ns.Set("tint", not db.tint)
  elseif msg == "출구" or msg == "exit" or msg == "exits" then ns.Set("exits", not db.exits)
  elseif msg == "탈것" or msg == "travel" then ns.Set("travel", not db.travel)
  else help() end
end

-- 시작 -----------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 ~= ADDON then return end
    MapKitDB = MapKitDB or {}
    db = MapKitDB
    for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = v end end
  elseif event == "PLAYER_LOGIN" then
    if WorldMapFrame and WorldMapFrame.AddDataProvider then
      WorldMapFrame:AddDataProvider(Provider)
      buildBoxes()
      WorldMapFrame:HookScript("OnShow", syncBoxes)
      if ns.HookReveal then ns.HookReveal() end
    else
      say(NG .. "큰 지도를 찾지 못했습니다. 이 클라이언트에서는 동작하지 않습니다.|r")
      return
    end
    if not db.welcomed then
      db.welcomed = true
      say("설치 감사합니다! 큰 지도(M)를 열면 안 가 본 곳까지 다 보이고, 출구·배·비행선이 표시됩니다. 사용법: " .. KEY .. "/지도|r")
    else
      say(("버전 %s 로드됨. 사용법: %s/지도|r"):format(ns.VERSION, KEY))
    end
  end
end)
