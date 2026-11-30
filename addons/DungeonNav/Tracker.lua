-- 던전 네비: 지금 있는 방 밝히기, 대략 내 위치(금색 점), 우두머리 표시·순서·자동 체크.
-- 블리자드는 인던 안 좌표를 애드온에 주지 않는다. 대신 게임이 알려 주는 것으로 위치를 추정한다
-- (Forever Dungeon Routes 와 그 플러그인 Player Marker 의 방식, 둘 다 MIT):
--   방 이름(서브존 글자)이 바뀌면 그 방 가운데 / 보스 전투가 시작·끝나면 그 보스 자리 / 로딩 화면 뒤 = 입구
-- 데이터는 Guide.lua (tools/fdr/gen_dungeon_guide.py 가 Forever Dungeon Routes 데이터에서 만든다).
local _, ns = ...

local secret = issecretvalue or function() return false end
local function safe(v)
  if secret(v) then return nil end
  return v
end

local KILL_KEEP = 2 * 60 * 60   -- 같은 인던에 이 시간 안에 다시 들어오면 잡은 우두머리 체크를 그대로 둔다

local state = {
  iid = nil,          -- 지금 인던 (instanceMapID)
  room = nil,         -- 지금 방 (Guide rooms 의 항목)
  roomName = nil,     -- 게임이 알려 준 방 이름 (데이터에 없어도)
  dot = nil,          -- { floor, x, y, how, fresh }
}

local function guide(iid) return ns.Guide and ns.Guide[iid] end

local function kills(iid)
  local db = ns.DB()
  db.kills = db.kills or {}
  local k = db.kills[iid]
  if not k then
    k = { t = time(), ids = {} }
    db.kills[iid] = k
  end
  return k
end

local function isKilled(iid, boss)
  local k = ns.DB().kills and ns.DB().kills[iid]
  if not k then return false end
  for _, e in ipairs(boss[6]) do
    if k.ids[e] then return true end
  end
  return false
end

function ns.ResetKills()
  local cur = ns.View()
  local iid = state.iid or cur
  local db = ns.DB()
  if db.kills and iid then db.kills[iid] = nil end
  if ns.OnView then ns.OnView() end
  if ns.RefreshSide then ns.RefreshSide() end
end

-- 날개(붉은십자군·혈투의 전장): 그 층이 속한 날개
local function wingOfFloor(g, floor)
  for _, w in ipairs(g.wings) do
    for _, fl in ipairs(w[3]) do
      if fl == floor then return w[1], w[2] end
    end
  end
end

-- 방의 주 층(가장 넓게 보이는 층)과 그 층에서의 가운데
local function roomPlace(room)
  local area = {}
  for _, b in ipairs(room[3]) do area[b[1]] = (area[b[1]] or 0) + b[4] * b[5] end
  local best, ba
  for fl, a in pairs(area) do
    if not ba or a > ba or (a == ba and fl < best) then best, ba = fl, a end
  end
  local su, sv, sum = 0, 0, 0
  for _, b in ipairs(room[3]) do
    if b[1] == best then
      local a = b[4] * b[5]
      su, sv, sum = su + b[2] * a, sv + b[3] * a, sum + a
    end
  end
  if sum == 0 then return nil end
  return best, su / sum, sv / sum
end

local function findRoom(g, text)
  if not g or type(text) ~= "string" or text == "" then return nil end
  for _, r in ipairs(g.rooms) do
    if r[1] == text or r[2] == text then return r end
  end
end

-- 지도 위에 그리기 ------------------------------------------------------------------------

local canvas = ns.canvas
local glows, markers, dot = {}, {}, nil
local layer = CreateFrame("Frame", nil, canvas)
layer:SetAllPoints(canvas)
layer:SetFrameLevel(canvas:GetFrameLevel() + 5)

local function px(u, v)
  local w, h = canvas:GetSize()
  return u * w, v * h
end

local function hideAll(list) for _, x in pairs(list) do x:Hide() end end

local function drawGlow(room, floor)
  hideAll(glows)
  if not room then return end
  local w = canvas:GetWidth()
  local scale = w / ns.MAP_W
  local n = 0
  for _, b in ipairs(room[3]) do
    if b[1] == floor then
      n = n + 1
      local line = glows[n]
      if not line then
        line = canvas:CreateLine(nil, "ARTWORK", nil, 7)
        line:SetTexture("Interface\\Buttons\\WHITE8X8")
        line:SetVertexColor(0.35, 0.85, 1)
        glows[n] = line
      end
      local cx, cy = px(b[2], b[3])
      local half = b[4] * scale / 2
      local dx, dy = math.cos(b[6]) * half, math.sin(b[6]) * half
      line:SetStartPoint("TOPLEFT", canvas, cx - dx, -(cy - dy))
      line:SetEndPoint("TOPLEFT", canvas, cx + dx, -(cy + dy))
      line:SetThickness(math.max(2, b[5] * scale))
      line:SetAlpha(0.28)
      line:Show()
    end
  end
end

local function markerEnter(self)
  local b, iid = self.boss, self.iid
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText(("%d. %s"):format(self.order, b[5]), 1, 0.82, 0)
  if b[7] then GameTooltip:AddLine("선택 (안 잡아도 됨)", 0.7, 0.7, 0.7) end
  if isKilled(iid, b) then GameTooltip:AddLine("잡음", 0.3, 1, 0.3) end
  if b[8] then GameTooltip:AddLine(b[8], 1, 1, 1, true) end
  GameTooltip:Show()
end

local function getMarker(i)
  local m = markers[i]
  if m then return m end
  m = CreateFrame("Frame", nil, layer)
  m:SetSize(20, 20)
  m:EnableMouse(true)
  m.icon = m:CreateTexture(nil, "ARTWORK")
  m.icon:SetAllPoints()
  m.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
  m.num = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  m.num:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", 4, -3)
  m.num:SetShadowOffset(1, -1)
  m.check = m:CreateTexture(nil, "OVERLAY")
  m.check:SetSize(14, 14)
  m.check:SetPoint("TOPRIGHT", m, "TOPRIGHT", 4, 4)
  m.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  m:SetScript("OnEnter", markerEnter)
  m:SetScript("OnLeave", GameTooltip_Hide)
  -- 클릭은 지도로 넘긴다 (별 표시·끌기가 그대로 되게)
  if m.SetPropagateMouseClicks then m:SetPropagateMouseClicks(true) end
  markers[i] = m
  return m
end

local function drawMarkers(iid, floor)
  hideAll(markers)
  local g = guide(iid)
  if not g or not ns.DB().showBosses then return end
  local wing = wingOfFloor(g, floor)
  local order, n = 0, 0
  for _, b in ipairs(g.bosses) do
    if b[1] == wing or #g.wings == 1 then
      order = order + 1
      if b[2] == floor and b[3] then
        n = n + 1
        local m = getMarker(n)
        m.boss, m.iid, m.order = b, iid, order
        local x, y = px(b[3], b[4])
        m:ClearAllPoints()
        m:SetPoint("CENTER", canvas, "TOPLEFT", x, -y)
        m.num:SetText(order)
        local killed = isKilled(iid, b)
        m.icon:SetDesaturated(killed)
        m.icon:SetAlpha(killed and 0.5 or (b[7] and 0.7 or 1))
        m:SetSize(b[7] and 16 or 20, b[7] and 16 or 20)
        m.check:SetShown(killed)
        m:Show()
      end
    end
  end
end

local function drawDot(iid, floor)
  if not dot then
    dot = layer:CreateTexture(nil, "OVERLAY", nil, 7)
    dot:SetTexture("Interface\\COMMON\\Indicator-Yellow")
    dot:SetSize(22, 22)
  end
  local d = state.dot
  if not d or state.iid ~= iid or d.floor ~= floor then dot:Hide() return end
  local x, y = px(d.x, d.y)
  dot:ClearAllPoints()
  dot:SetPoint("CENTER", canvas, "TOPLEFT", x, -y)
  dot:SetAlpha(d.fresh and 1 or 0.45)
  dot:Show()
end

function ns.OnView()
  local iid, floor = ns.View()
  if not iid then return end
  local here = state.iid == iid
  drawGlow(here and ns.DB().showRoom and state.room or nil, floor)
  drawMarkers(iid, floor)
  drawDot(iid, floor)
end

-- 아래 띠 글자 (좌표 대신)
function ns.StatusText()
  if state.room then
    return "|cff66ddff지금: " .. state.room[1] .. "|r"
  elseif state.roomName and state.roomName ~= "" then
    return "|cffaaaaaa지금: " .. state.roomName .. " (지도에 없는 곳)|r"
  elseif state.dot then
    return "|cffaaaaaa대략 위치 (" .. (state.dot.how or "") .. ")|r"
  end
  return "|cffaaaaaa인던 안 좌표는 막혀 있음 · 방 이름·보스로 추정|r"
end

-- 왼쪽 패널의 우두머리 목록
function ns.BossLines()
  local iid, floor = ns.View()
  local g = iid and guide(iid)
  if not g or not ns.DB().showBosses then return {} end
  local wing, wingName = wingOfFloor(g, floor)
  local L, done, total = {}, 0, 0
  for _, b in ipairs(g.bosses) do
    if b[1] == wing or #g.wings == 1 then
      local killed = isKilled(iid, b)
      if not b[7] then
        total = total + 1
        if killed then done = done + 1 end
      end
      local mark = killed and "|cff44ff44✓ " or (b[7] and "|cff888888  " or "|cffffffff  ")
      L[#L + 1] = mark .. (#L + 1) .. ". " .. b[5] .. (b[7] and " (선택)" or "") .. "|r"
    end
  end
  local head = ("|cffffd100우두머리 %d/%d|r"):format(done, total)
  if #g.wings > 1 and wingName then head = head .. " |cffaaaaaa" .. wingName .. "|r" end
  table.insert(L, 1, head)
  return L
end

-- 위치 추정 ------------------------------------------------------------------------------

local function follow(floor)
  local iid = ns.View()
  if iid == state.iid and ns.DB().followFloor ~= false then ns.ShowFloorIndex(floor) end
end

local function setDot(floor, x, y, how)
  state.dot = { floor = floor, x = x, y = y, how = how, fresh = true }
  follow(floor)
end

local function refresh()
  ns.OnView()
  if ns.RefreshSide then ns.RefreshSide() end
end

local function readRoom()
  local g = guide(state.iid)
  local text = safe(GetSubZoneText and GetSubZoneText())
  state.roomName = text
  local room = findRoom(g, text)
  if room ~= state.room then
    state.room = room
    if room then
      local fl, x, y = roomPlace(room)
      if fl then setDot(fl, x, y, "방 이름") end
    elseif state.dot then
      state.dot.fresh = false        -- 아는 방을 벗어났다: 지나온 자리로 흐리게
    end
  end
  refresh()
end

local function bossByEncounter(g, enc)
  if not g or not enc then return nil end
  for _, b in ipairs(g.bosses) do
    for _, e in ipairs(b[6]) do
      if e == enc then return b end
    end
  end
end

local function entered(iid, isReload)
  state.iid, state.room, state.roomName, state.dot = iid, nil, nil, nil
  if not iid then return end
  local k = ns.DB().kills and ns.DB().kills[iid]
  if k and not isReload and time() - (k.t or 0) > KILL_KEEP then ns.DB().kills[iid] = nil end
  local g = guide(iid)
  if g and not isReload and #g.entrances == 1 then   -- 입구가 하나면 들어오자마자 입구에 점
    local e = g.entrances[1]
    setDot(e[2], e[3], e[4], "입구")
  end
  C_Timer.After(0, readRoom)
  C_Timer.After(1, readRoom)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("ZONE_CHANGED")
ev:RegisterEvent("ZONE_CHANGED_INDOORS")
ev:RegisterEvent("ENCOUNTER_START")
ev:RegisterEvent("ENCOUNTER_END")
ev:RegisterEvent("BOSS_KILL")
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5)
  if not ns.DB() then return end
  local db = ns.DB()
  if db.showRoom == nil then db.showRoom = true end
  if db.showBosses == nil then db.showBosses = true end
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    local iid = ns.CurrentInstance()
    if iid ~= state.iid then
      entered(iid, event == "PLAYER_ENTERING_WORLD" and a2)
    else
      C_Timer.After(0, readRoom)
    end
    refresh()
  elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" then
    if state.iid then readRoom() end
  elseif state.iid then
    local enc = safe(a1)
    local g = guide(state.iid)
    local b = bossByEncounter(g, enc)
    if event == "ENCOUNTER_START" then
      -- 잡은 우두머리와 또 싸운다 = 인던이 새로 만들어졌다 → 체크를 지운다
      if b and isKilled(state.iid, b) then db.kills[state.iid] = nil end
      if b and b[2] then setDot(b[2], b[3], b[4], "보스 전투") end
    elseif event == "BOSS_KILL" or (event == "ENCOUNTER_END" and safe(a5) == 1) then
      if enc then
        local k = kills(state.iid)
        k.t = time()
        k.ids[enc] = true
        if b then for _, e in ipairs(b[6]) do k.ids[e] = true end end
        if b and b[2] then setDot(b[2], b[3], b[4], "보스 자리") end
      end
    end
    refresh()
  end
end)
