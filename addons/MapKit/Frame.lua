-- 큰 지도 옮기기·크기 조절, 전체 화면 지도의 검은 바탕 없애기.
-- 방식은 SimpleMap(MIT, https://github.com/miyankooo/SimpleMap)을 참고했다:
--   블리자드 패널 관리자가 지도를 열 때마다 제자리에 다시 붙이므로 SetPoint 뒤에 우리 위치를 다시 건다.
--   크기는 SetScale 로 바꾼다 (스크롤 영역 크기는 그대로라 확대/커서 계산이 안 깨진다).
--   블리자드 지도 표에는 값을 쓰지 않는다 (전투 중 차단 방지).
local _, ns = ...

local MIN_SCALE, MAX_SCALE = 0.5, 2.0
local db, grip, placing

local function mode()
  return (WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized()) and "full" or "small"
end

local function saved()
  db.mapPos = db.mapPos or {}
  db.mapScale = db.mapScale or {}
  return db.mapPos, db.mapScale
end

-- 위치는 UIParent 기준 왼쪽 위 모서리 (배율이 바뀌어도 그대로)
local function savePlace()
  local pos = saved()
  local s = WorldMapFrame:GetScale()
  local l, t = WorldMapFrame:GetLeft(), WorldMapFrame:GetTop()
  if l and t then pos[mode()] = { l * s, t * s } end
end

local function place()
  if placing or not ns.Enabled("unlock") then return end
  local pos = saved()
  local p = pos[mode()]
  if not p then return end
  placing = true
  local s = WorldMapFrame:GetScale()
  WorldMapFrame:ClearAllPoints()
  WorldMapFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1] / s, p[2] / s)
  placing = false
end

local function applyScale()
  local _, sc = saved()
  local s = ns.Enabled("unlock") and sc[mode()] or 1
  if math.abs(WorldMapFrame:GetScale() - s) > 0.001 then
    WorldMapFrame:SetScale(s)
  end
  place()
end

local function applyBlackout()
  local bf = WorldMapFrame.BlackoutFrame
  if not bf then return end
  local clear = ns.Enabled("noblack")
  if bf.Blackout then bf.Blackout:SetShown(not clear) end
  bf:EnableMouse(not clear)
end

-- 모서리를 끄는 동안: 누른 곳부터 움직인 만큼 배율을 바꾼다 (왼쪽 위 모서리는 고정)
local start
local function resizing()
  local x, y = GetCursorPosition()
  local ui = UIParent:GetEffectiveScale()
  x, y = x / ui, y / ui
  local w, h = WorldMapFrame:GetSize()
  local grow = ((x - start.x) / w + (start.y - y) / h) / 2
  local pos, sc = saved()
  local p = pos[mode()]
  local fit = MAX_SCALE
  if p then fit = math.min((UIParent:GetWidth() - p[1]) / w, p[2] / h) end
  sc[mode()] = math.max(MIN_SCALE, math.min(start.s + grow, MAX_SCALE, math.max(fit, MIN_SCALE)))
  WorldMapFrame:SetScale(sc[mode()])
  place()
end

function ns.ResetMapFrame()
  db.mapPos, db.mapScale = nil, nil
  WorldMapFrame:SetScale(1)
  -- 자리는 블리자드가 다음에 지도를 열 때 원래대로 붙인다
end

function ns.ApplyMapFrame()
  applyScale()
  applyBlackout()
  if grip then grip:SetShown(ns.Enabled("unlock")) end
end

function ns.SetupMapFrame(saveddb)
  db = saveddb
  local border = WorldMapFrame.BorderFrame
  WorldMapFrame:SetMovable(true)
  WorldMapFrame:SetClampedToScreen(true)
  hooksecurefunc(WorldMapFrame, "SetPoint", place)

  -- 제목 줄을 끌면 옮겨진다 (제목 줄 버튼들은 그대로 눌린다)
  local title = border and (border.TitleContainer or border.TitleBg)
  local handle = CreateFrame("Frame", nil, border or WorldMapFrame)
  if title then handle:SetAllPoints(title) else
    handle:SetPoint("TOPLEFT", WorldMapFrame, "TOPLEFT", 0, 0)
    handle:SetPoint("TOPRIGHT", WorldMapFrame, "TOPRIGHT", -60, 0)
    handle:SetHeight(22)
  end
  handle:SetFrameLevel((border or WorldMapFrame):GetFrameLevel())
  handle:EnableMouse(true)
  handle:RegisterForDrag("LeftButton")
  handle:SetScript("OnDragStart", function()
    if ns.Enabled("unlock") then WorldMapFrame:StartMoving() end
  end)
  handle:SetScript("OnDragStop", function()
    WorldMapFrame:StopMovingOrSizing()
    if ns.Enabled("unlock") then savePlace() end
  end)

  -- 오른쪽 아래 모서리 = 크기 조절
  grip = CreateFrame("Button", nil, border or WorldMapFrame)
  grip:SetSize(18, 18)
  grip:SetPoint("BOTTOMRIGHT", WorldMapFrame, "BOTTOMRIGHT", -4, 4)
  grip:SetFrameLevel((border or WorldMapFrame):GetFrameLevel() + 20)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("지도 크기")
    GameTooltip:AddLine("끌어서 크기 조절. 제목 줄을 끌면 옮겨집니다.", 1, 1, 1, true)
    GameTooltip:AddLine("되돌리기: /지도 초기화", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  grip:SetScript("OnLeave", GameTooltip_Hide)
  grip:SetScript("OnMouseDown", function()
    savePlace()
    local x, y = GetCursorPosition()
    local ui = UIParent:GetEffectiveScale()
    start = { x = x / ui, y = y / ui, s = WorldMapFrame:GetScale() }
    grip:SetScript("OnUpdate", resizing)
  end)
  grip:SetScript("OnMouseUp", function()
    grip:SetScript("OnUpdate", nil)
  end)

  -- 작은 지도 ↔ 전체 화면 지도 바꿀 때 그 모드의 배율·위치
  if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("WorldMapMaximized", applyScale, ns)
    EventRegistry:RegisterCallback("WorldMapMinimized", applyScale, ns)
  end
  WorldMapFrame:HookScript("OnShow", ns.ApplyMapFrame)
  ns.ApplyMapFrame()
end
