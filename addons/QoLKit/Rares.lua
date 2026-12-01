-- 희귀 몹 알림: 이름표(가까이 오면)·대상·마우스오버로 희귀 몹이 보이면 경보음 + 화면 가운데 글자 + 채팅에 위치,
-- 전투 중이 아니면 [대상 잡기] 버튼. 본 희귀 몹은 기록해 /희귀 로 목록 (어디서, 몇 번, 언제).
-- (아이디어: MeioRares, MeioNeiz, MIT — 코드는 직접 짬)
local _, ns = ...
local KEY, DIM = ns.KEY, ns.DIM

local secret = issecretvalue or function() return false end
local function safe(fn, ...)
  local ok, v = pcall(fn, ...)
  if ok and not secret(v) then return v end
end

local recent = {}        -- [이름] = 마지막 알림 시각 (같은 몹은 5분에 한 번)
local button

local function place()
  local zone = (GetRealZoneText and GetRealZoneText()) or ""
  local m = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local ok, p = pcall(function() return m and C_Map.GetPlayerMapPosition(m, "player") end)
  if ok and p then
    local x, y = p:GetXY()
    if x and (x > 0 or y > 0) then return zone, x * 100, y * 100, m end
  end
  return zone
end

local function targetButton(name)
  if InCombatLockdown() then return end
  if not button then
    button = CreateFrame("Button", "QoLKitRareTarget", UIParent, "SecureActionButtonTemplate,UIPanelButtonTemplate")
    button:SetSize(200, 26)
    button:SetPoint("TOP", UIParent, "TOP", 0, -190)
    button:SetAttribute("type", "macro")
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:Hide()
  end
  button:SetAttribute("macrotext", "/target " .. name)
  button:SetText("대상 잡기: " .. name)
  button:Show()
  C_Timer.After(15, function() if button and not InCombatLockdown() then button:Hide() end end)
end

local function check(unit)
  if not ns.Enabled("rares") then return end
  local c = safe(UnitClassification, unit)
  if c ~= "rare" and c ~= "rareelite" then return end
  if safe(UnitIsDead, unit) or not safe(UnitCanAttack, "player", unit) then return end
  local name = safe(UnitName, unit)
  if type(name) ~= "string" or name == "" then return end
  local now = GetTime()
  if recent[name] and now - recent[name] < 300 then return end
  recent[name] = now
  local level = safe(UnitLevel, unit)
  local kind = (c == "rareelite") and "희귀 정예" or "희귀"
  local zone, x, y, mapID = place()
  -- 기록
  QoLKitDB.rares = QoLKitDB.rares or {}
  local r = QoLKitDB.rares[name] or { n = 0 }
  r.n, r.t, r.zone, r.x, r.y, r.map, r.level, r.kind = r.n + 1, time(), zone, x, y, mapID, level, kind
  QoLKitDB.rares[name] = r
  -- 알림
  if QoLKitDB.rareSound ~= false then
    local kit = SOUNDKIT and SOUNDKIT.RAID_WARNING
    if kit then pcall(PlaySound, kit) end
  end
  local text = ("%s 발견: %s%s"):format(kind, name, (type(level) == "number" and level > 0) and (" (" .. level .. ")") or "")
  if RaidNotice_AddMessage and RaidWarningFrame then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.4, b = 1 })
  end
  ns.say(("|cffff66ff%s|r  %s%s  %s(%d번째)|r"):format(text, zone ~= "" and zone or "",
    x and ("  %.1f, %.1f"):format(x, y) or "", DIM, r.n))
  targetButton(name)
end

local function list()
  local rows = {}
  for name, r in pairs(QoLKitDB.rares or {}) do rows[#rows + 1] = { name, r } end
  table.sort(rows, function(a, b) return (a[2].t or 0) > (b[2].t or 0) end)
  if #rows == 0 then ns.say("아직 본 희귀 몹이 없습니다. 보이면 알려 드립니다.") return end
  ns.say(("본 희귀 몹 %d마리 (최근 순):"):format(#rows))
  for i = 1, math.min(#rows, 15) do
    local name, r = rows[i][1], rows[i][2]
    local ago = time() - (r.t or 0)
    local agoText = ago < 3600 and (math.floor(ago / 60) .. "분 전") or ago < 86400 and (math.floor(ago / 3600) .. "시간 전") or (math.floor(ago / 86400) .. "일 전")
    print(ns.TAG .. ("  %s %s%s|r  %s%s  %s · %d번"):format(name, DIM, r.kind or "", r.zone or "",
      r.x and (" %.1f, %.1f"):format(r.x, r.y) or "", agoText, r.n or 1))
  end
  print(ns.TAG .. "  " .. KEY .. "/희귀 소리|r 경보음 켜기/끄기   " .. KEY .. "/희귀 지우기|r 기록 지우기   켜고 끄기: " .. KEY .. "/편의|r")
end

SLASH_QOLKITRARE1 = "/희귀"
SLASH_QOLKITRARE2 = "/rares"
SlashCmdList.QOLKITRARE = function(msg)
  msg = strtrim(msg or ""):lower()
  if msg == "소리" or msg == "sound" then
    QoLKitDB.rareSound = (QoLKitDB.rareSound == false)
    ns.say("희귀 몹 경보음: " .. (QoLKitDB.rareSound and (ns.OK .. "켬|r") or (ns.NG .. "끔|r")))
  elseif msg == "지우기" or msg == "clear" then
    QoLKitDB.rares = {}
    ns.say("희귀 몹 기록을 지웠습니다.")
  else
    list()
  end
end

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event, unit)
  if event == "NAME_PLATE_UNIT_ADDED" then check(unit)
  elseif event == "PLAYER_TARGET_CHANGED" then check("target")
  elseif event == "UPDATE_MOUSEOVER_UNIT" then check("mouseover")
  elseif event == "PLAYER_REGEN_DISABLED" and button then button:Hide() end
end)

ns.AddModule({
  key = "rares",
  title = "희귀 몹 알림",
  desc = "희귀 몹이 이름표·대상·마우스오버로 보이면 경보음과 화면 글자, 채팅에 위치. 전투 중이 아니면 [대상 잡기] 버튼. " .. KEY .. "/희귀|r = 본 희귀 몹 목록",
  help = "희귀 몹이 보이면 알림 (/희귀 목록)",
  onEnable = function()
    for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_REGEN_DISABLED" }) do
      pcall(f.RegisterEvent, f, e)
    end
  end,
  onDisable = function()
    f:UnregisterAllEvents()
    if button and not InCombatLockdown() then button:Hide() end
  end,
})
