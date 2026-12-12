-- 전문기술 비서 (ProfKit) — 본섭(한밤) 전문기술: 이번 주 지식, 아직 안 주운 보물(길 안내), 지식 책, 집중력, 안 쓴 지식.
-- 데이터는 Data.lua (MIT 오픈소스 두 곳에서 옮김, LICENSE-data.txt).
-- 전문기술은 이름이 아니라 번호(skillLine)로 찾는다: 원본들은 영어 이름으로 찾아서 한국어 게임에서 안 맞았다.
-- 전투 정보는 쓰지 않는다 (12.1 제한과 무관). 길 안내만 블리자드 상태를 쓰므로 전투 중엔 거절한다.
local ADDON, ns = ...
local TAG = "|cffffd100[전문기술 비서]|r "
local OK, NG, DIM, KEY, GOLD, YEL = "|cff44ff44", "|cffff5555", "|cffaaaaaa", "|cffffff00", "|cffffd100", "|cffffee66"
local function say(m) print(TAG .. m) end
local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
local VERSION = getMeta(ADDON, "Version") or "?"
local ICON_DONE = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t"
local ICON_TODO = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14|t"

-- 배우지 않은 전문기술 이름 (전체 보기용). 배운 것은 게임이 준 이름을 쓴다
local NAME_KO = {
  [171] = "연금술", [164] = "대장기술", [333] = "마법부여", [202] = "기계공학", [182] = "약초채집",
  [773] = "주문각인", [755] = "보석세공", [165] = "가죽세공", [186] = "채광", [393] = "무두질", [197] = "재봉술",
}

-- 주간 지식 묶음 (Data.lua ns.Weekly 의 키)
local GROUPS = {
  { key = "quest",      unique = true, label = "주간 전문기술 퀘스트" },
  { key = "treasures",  label = "야외 보물에서 나오는 주간 지식 아이템" },
  { key = "disenchant", label = "마력 추출로 나오는 주간 지식 아이템" },
  { key = "gathering",  label = "채집으로 나오는 주간 지식 아이템" },
}

local db

local function done(q)
  local ok, v = pcall(C_QuestLog.IsQuestFlaggedCompleted, q)
  return ok and v == true
end

-- 한밤 하위 전문기술(예: 한밤 재봉술) 번호: 그 전문기술의 하위 줄 중 번호가 가장 큰 것 = 최신 확장팩
local childOf = {}
local function midnightChild(base)
  if childOf[base] then return childOf[base] end
  if not (C_TradeSkillUI and C_TradeSkillUI.GetAllProfessionTradeSkillLines) then return nil end
  local ok, lines = pcall(C_TradeSkillUI.GetAllProfessionTradeSkillLines)
  local best
  if ok and type(lines) == "table" then
    for _, id in ipairs(lines) do
      local okI, info = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, id)
      if okI and type(info) == "table" and info.parentProfessionID == base and (not best or id > best) then best = id end
    end
  end
  childOf[base] = best          -- 못 찾으면 다음에 다시 (접속 직후엔 목록이 비어 있을 수 있음)
  return best
end

local function myProfessions(all)
  local list = {}
  if all then
    for skill in pairs(ns.Treasures) do list[#list + 1] = { skill = skill, name = NAME_KO[skill] or tostring(skill) } end
    table.sort(list, function(a, b) return a.name < b.name end)
    local mine = {}
    for _, p in ipairs(myProfessions(false)) do mine[p.skill] = p end
    for i, p in ipairs(list) do if mine[p.skill] then list[i] = mine[p.skill] else p.unlearned = true end end
    return list
  end
  local p1, p2 = GetProfessions()
  for _, idx in ipairs({ p1 or 0, p2 or 0 }) do
    if idx > 0 then
      local name, icon, _, _, _, _, skill = GetProfessionInfo(idx)
      if skill and (ns.Treasures[skill] or ns.Weekly[skill]) then
        list[#list + 1] = { skill = skill, name = name or NAME_KO[skill], icon = icon }
      end
    end
  end
  return list
end

local function currency(id)
  if not (id and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo) then return nil end
  local ok, ci = pcall(C_CurrencyInfo.GetCurrencyInfo, id)
  return ok and ci or nil
end

-- 전문기술 하나의 지금 상태
local function status(p)
  local s = { skill = p.skill, name = p.name, icon = p.icon, unlearned = p.unlearned }
  local child = not p.unlearned and midnightChild(p.skill)
  if child then
    local ok, info = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, child)
    if ok and type(info) == "table" and (info.maxSkillLevel or 0) > 0 then
      s.level, s.max, s.childName = info.skillLevel, info.maxSkillLevel, info.professionName
    end
    if C_TradeSkillUI.GetConcentrationCurrencyID then
      local okc, cid = pcall(C_TradeSkillUI.GetConcentrationCurrencyID, child)
      local ci = okc and cid and cid > 0 and currency(cid)
      if ci and (ci.maxQuantity or 0) > 0 then s.conc, s.concMax = ci.quantity, ci.maxQuantity end
    end
  end
  if not p.unlearned then
    local ci = currency(ns.KnowledgeCurrency[p.skill])
    if ci then s.unspent = ci.quantity end
    if not s.unspent and child and C_ProfSpecs and C_ProfSpecs.GetCurrencyInfoForSkillLine then
      local ok, info = pcall(C_ProfSpecs.GetCurrencyInfoForSkillLine, child)
      if ok and type(info) == "table" then s.unspent = info.numAvailable end
    end
  end
  local w = ns.Weekly[p.skill] or {}
  s.weekly, s.weeklyLeft = {}, 0
  for _, g in ipairs(GROUPS) do
    local ids = w[g.key]
    if ids and #ids > 0 then
      local n, total = 0, g.unique and 1 or #ids
      for _, q in ipairs(ids) do if done(q) then n = n + 1 end end
      n = math.min(n, total)
      s.weekly[#s.weekly + 1] = { label = g.label, n = n, total = total }
      s.weeklyLeft = s.weeklyLeft + (total - n)
    end
  end
  s.treasures, s.treasureTotal = {}, #(ns.Treasures[p.skill] or {})
  for _, t in ipairs(ns.Treasures[p.skill] or {}) do if not done(t.q) then s.treasures[#s.treasures + 1] = t end end
  s.books, s.bookTotal = {}, #(ns.Books[p.skill] or {})
  for _, b in ipairs(ns.Books[p.skill] or {}) do if not done(b.q) then s.books[#s.books + 1] = b end end
  return s
end

-- 이름들 (게임 언어로) -----------------------------------------------------------------------
local wantItems = {}
local function itemName(id, fallback)
  local n = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
  if n then return n end
  if not wantItems[id] and C_Item and C_Item.RequestLoadItemDataByID then
    wantItems[id] = true
    pcall(C_Item.RequestLoadItemDataByID, id)
  end
  return fallback
end

local function mapName(id)
  local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
  return info and info.name or ("지도 " .. id)
end

local function factionText(b)
  local name, level = b.factionEn, nil
  local MF = C_MajorFactions
  if MF and MF.GetMajorFactionData then
    local okD, data = pcall(MF.GetMajorFactionData, b.faction)
    if okD and type(data) == "table" and data.name then name = data.name end
  end
  if MF and MF.GetCurrentRenownLevel then
    local okL, v = pcall(MF.GetCurrentRenownLevel, b.faction)
    level = okL and tonumber(v) or nil
  end
  local have = level and ((level >= b.renown and OK or NG) .. " (지금 " .. level .. ")|r") or ""
  return ("%s 명성 %d%s"):format(name, b.renown, have)
end

local function currencyText(b)
  local ci = currency(b.currency)
  local name = ci and ci.name or b.currencyEn
  return ("%s%s"):format(name, ci and (DIM .. " (가진 것 " .. (ci.quantity or 0) .. ")|r") or "")
end

local function resetText()
  local sec = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset and C_DateAndTime.GetSecondsUntilWeeklyReset()
  if type(sec) ~= "number" or sec <= 0 then return "" end
  local d, h = math.floor(sec / 86400), math.floor(sec % 86400 / 3600)
  return d > 0 and ("초기화까지 %d일 %d시간"):format(d, h) or ("초기화까지 %d시간 %d분"):format(h, math.floor(sec % 3600 / 60))
end

-- 길 안내 -------------------------------------------------------------------------------------
local function secureCall(fn)
  if type(CreateSecureDelegate) == "function" then
    local ok, delegate = pcall(CreateSecureDelegate, fn)
    if ok and type(delegate) == "function" then return pcall(delegate) end
  end
  if type(securecallfunction) == "function" then return pcall(securecallfunction, fn) end
  return pcall(fn)
end

local function setWaypoint(map, x, y, label)
  if InCombatLockdown and InCombatLockdown() then
    say(NG .. "전투 중에는 길 안내를 바꿀 수 없습니다. 전투가 끝난 뒤 다시 눌러 주세요.|r")
    return
  end
  if not (C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then return end
  if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(map) then
    say(NG .. mapName(map) .. " 지도에는 길 안내를 놓을 수 없습니다.|r")
    return
  end
  local point = UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100)
  if not secureCall(function() C_Map.SetUserWaypoint(point) end) then
    say(NG .. "길 안내를 놓지 못했습니다.|r")
    return
  end
  if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
    secureCall(function() C_SuperTrack.SetSuperTrackedUserWaypoint(true) end)
  end
  say(("길 안내: %s — %s %.1f, %.1f  %s(화면 위 화살표를 따라가세요. 지우기: 지도에서 핀 클릭)|r"):format(label, mapName(map), x, y, DIM))
end

-- 창 -------------------------------------------------------------------------------------------
local win, rows, showAll = nil, {}, false
local ROW_H, WIDTH = 20, 520

local function row(i)
  local r = rows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, win.content)
  r:SetSize(WIDTH, ROW_H)
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  r.text:SetPoint("LEFT", 4, 0)
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r.btn = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
  r.btn:SetSize(72, 18)
  r.btn:SetPoint("RIGHT", -4, 0)
  r.btn:SetText("길 안내")
  r.btn:SetScript("OnClick", function(self) if self.go then self.go() end end)
  rows[i] = r
  return r
end

local refresh

local function buildWindow()
  win = CreateFrame("Frame", "ProfKitFrame", UIParent, "BasicFrameTemplateWithInset")
  win:SetSize(WIDTH + 50, 500)
  win:SetPoint("CENTER")
  win:SetFrameStrata("HIGH")
  win:SetClampedToScreen(true)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  tinsert(UISpecialFrames, "ProfKitFrame")
  local title = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  title:SetPoint("TOP", 0, -5)
  title:SetText("전문기술 비서 — 지식·보물·지식 책  " .. DIM .. VERSION .. "|r")

  local sc = CreateFrame("ScrollFrame", "ProfKitScroll", win, "UIPanelScrollFrameTemplate")
  sc:SetPoint("TOPLEFT", 12, -30)
  sc:SetPoint("BOTTOMRIGHT", -32, 64)
  win.content = CreateFrame("Frame", nil, sc)
  win.content:SetSize(WIDTH, 10)
  sc:SetScrollChild(win.content)

  win.allBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  win.allBtn:SetSize(150, 22)
  win.allBtn:SetPoint("BOTTOMLEFT", 14, 34)
  win.allBtn:SetScript("OnClick", function() showAll = not showAll refresh() end)

  win.loginBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  win.loginBtn:SetSize(170, 22)
  win.loginBtn:SetPoint("LEFT", win.allBtn, "RIGHT", 8, 0)
  win.loginBtn:SetScript("OnClick", function() db.loginSummary = not db.loginSummary refresh() end)

  local tip = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  tip:SetPoint("BOTTOMLEFT", 16, 12)
  tip:SetWidth(WIDTH)
  tip:SetJustifyH("LEFT")
  tip:SetText("지식 포인트는 전문기술 창(K) > [전문화] 탭에서 씁니다. 보물은 한 번만, 주간 지식은 매주 초기화. ESC: 닫기")
  win:SetScript("OnShow", function() refresh() end)
end

refresh = function()
  if not win or not win:IsShown() then return end
  local lines = {}
  local function add(text, go) lines[#lines + 1] = { text = text, go = go } end
  local profs = myProfessions(showAll)
  if #profs == 0 then
    add(DIM .. "한밤 데이터가 있는 주 전문기술을 배우지 않았습니다. [모든 전문기술 보기]로 전체를 볼 수 있습니다.|r")
  end
  local reset = resetText()
  for _, p in ipairs(profs) do
    local s = status(p)
    local head = GOLD .. s.name .. "|r"
    if s.unlearned then head = head .. DIM .. "  (배우지 않음)|r" end
    if s.level then head = head .. DIM .. ("   %s %d/%d|r"):format(s.childName or "한밤", s.level, s.max) end
    add(head)
    local info = {}
    if (s.unspent or 0) > 0 then info[#info + 1] = YEL .. "안 쓴 지식 " .. s.unspent .. "|r " .. DIM .. "(전문화 탭에서 쓰기)|r" end
    if s.conc then info[#info + 1] = ("집중력 %d/%d"):format(s.conc, s.concMax) end
    if #info > 0 then add("   " .. table.concat(info, "   ")) end
    if #s.weekly > 0 then
      add("   " .. GOLD .. "이번 주 지식|r " .. DIM .. reset .. "|r")
      for _, w in ipairs(s.weekly) do
        add(("      %s %s  %s%d/%d|r"):format(w.n >= w.total and ICON_DONE or ICON_TODO, w.label, w.n >= w.total and OK or YEL, w.n, w.total))
      end
    end
    if s.treasureTotal > 0 then
      add(("   %s보물|r %s(한 번만 주울 수 있음)|r  남은 %d/%d"):format(GOLD, DIM, #s.treasures, s.treasureTotal))
      if #s.treasures == 0 then add("      " .. ICON_DONE .. OK .. " 모두 주웠습니다|r") end
      for _, t in ipairs(s.treasures) do
        local name = itemName(t.item, t.en)
        add(("      · %s  %s— %s %.1f, %.1f|r"):format(name, DIM, mapName(t.map), t.x, t.y),
          function() setWaypoint(t.map, t.x, t.y, name) end)
      end
    end
    if s.bookTotal > 0 then
      add(("   %s지식 책|r %s(상인에게 구매)|r  남은 %d/%d"):format(GOLD, DIM, #s.books, s.bookTotal))
      if #s.books == 0 then add("      " .. ICON_DONE .. OK .. " 모두 샀습니다|r") end
      for _, b in ipairs(s.books) do
        local name = itemName(b.item, b.en)
        local need = b.faction and factionText(b) or b.currency and currencyText(b) or ""
        add(("      · %s  %s— %s (%s)|r"):format(name, DIM, b.vendor, mapName(b.map)),
          function() setWaypoint(b.map, b.x, b.y, b.vendor) end)
        if need ~= "" then add("          " .. DIM .. "필요: |r" .. need) end
      end
    end
    add(" ")
  end
  for i, l in ipairs(lines) do
    local r = row(i)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r.text:SetText(l.text)
    r.text:SetWidth(l.go and (WIDTH - 90) or (WIDTH - 8))
    r.btn.go = l.go
    r.btn:SetShown(l.go ~= nil)
    r:Show()
  end
  for i = #lines + 1, #rows do rows[i]:Hide() end
  win.content:SetHeight(math.max(10, #lines * ROW_H))
  win.allBtn:SetText(showAll and "내 전문기술만 보기" or "모든 전문기술 보기")
  win.loginBtn:SetText("접속 요약: " .. (db.loginSummary and "켜짐" or "꺼짐"))
end

local function toggle()
  if not win then buildWindow() end
  if win:IsShown() then win:Hide() else win:Show() end
end

-- 접속 요약 (한 줄) -------------------------------------------------------------------------------
local function summary()
  local parts = {}
  for _, p in ipairs(myProfessions(false)) do
    local s = status(p)
    local bits = {}
    if s.weeklyLeft > 0 then bits[#bits + 1] = "이번 주 지식 " .. s.weeklyLeft .. "개 남음" end
    if #s.treasures > 0 then bits[#bits + 1] = "보물 " .. #s.treasures end
    if #s.books > 0 then bits[#bits + 1] = "지식 책 " .. #s.books end
    if (s.unspent or 0) > 0 then bits[#bits + 1] = YEL .. "안 쓴 지식 " .. s.unspent .. "|r" end
    parts[#parts + 1] = s.name .. ": " .. (#bits > 0 and table.concat(bits, " · ") or (OK .. "다 챙김|r"))
  end
  if #parts == 0 then return end
  say(DIM .. VERSION .. "|r  " .. table.concat(parts, "  |  ") .. "  — " .. KEY .. "/전문|r")
end

-- 이벤트 -----------------------------------------------------------------------------------------
local pending = false
local function refreshSoon()
  if pending or not (win and win:IsShown()) then return end
  pending = true
  C_Timer.After(0.3, function() pending = false refresh() end)
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "CURRENCY_DISPLAY_UPDATE", "SKILL_LINES_CHANGED",
  "ITEM_DATA_LOAD_RESULT", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "LOOT_CLOSED" }) do
  pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    ProfKitDB = type(ProfKitDB) == "table" and ProfKitDB or {}
    db = ProfKitDB
    if db.loginSummary == nil then db.loginSummary = true end
    C_Timer.After(6, function()
      if db.loginSummary then pcall(summary) end
    end)
    return
  end
  refreshSoon()
end)

SLASH_PROFKIT1 = "/전문"
SLASH_PROFKIT2 = "/전문기술"
SLASH_PROFKIT3 = "/profkit"
SlashCmdList.PROFKIT = function(msg)
  msg = strtrim(msg or "")
  if msg == "전체" or msg == "all" then showAll = true elseif msg ~= "" then showAll = false end
  if msg == "도움말" or msg == "help" then
    say("버전 " .. VERSION .. " — 한밤 전문기술의 이번 주 지식, 아직 안 주운 보물(길 안내), 지식 책, 집중력, 안 쓴 지식")
    print(TAG .. "  " .. KEY .. "/전문|r 창 열기·닫기 · " .. KEY .. "/전문 전체|r 배우지 않은 전문기술까지 · 창의 [길 안내] = 그 자리로 화살표")
    return
  end
  toggle()
end

function ProfKit_OnAddonCompartmentClick()
  toggle()
end
