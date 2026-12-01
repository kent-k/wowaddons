-- 던전 네비: 이번 판 기록 — 진행 시간, 우두머리마다 잡은 시각(구간), 얻은 경험치·시간당 경험치·레벨업까지 남은 시간.
-- 인던에 새로 들어오면 시작, 선택 아닌 우두머리를 다 잡으면 끝. /reload 나 2시간 안에 같은 인던에 다시 들어오면 이어 간다.
-- 잡은 우두머리와 다시 싸우면(새 인던) 새로 시작한다. 기록은 DungeonNavDB.run 에 남는다.
local _, ns = ...

local KEEP = 2 * 60 * 60
local secret = issecretvalue or function() return false end
local function num(fn, ...)
  local ok, v = pcall(fn, ...)
  if ok and type(v) == "number" and not secret(v) then return v end
end

local function clock(sec)
  sec = math.max(0, math.floor(sec or 0))
  local h, m, s = math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60
  if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
  return ("%d:%02d"):format(m, s)
end

local function comma(n)
  local s = tostring(math.floor(n or 0))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end

local lastXP, lastMax, lastLvl

local function readXP()
  lastXP, lastMax, lastLvl = num(UnitXP, "player"), num(UnitXPMax, "player"), num(UnitLevel, "player")
end

local function run(iid)
  local r = ns.DB() and ns.DB().run
  if r and (not iid or r.iid == iid) then return r end
end

function ns.RunEnter(iid, isReload)
  local db = ns.DB()
  local r = db.run
  if r and r.iid == iid and (isReload or (not r.done and time() - (r.last or r.start) < KEEP)) then
    r.last = time()
    readXP()
    return
  end
  db.run = { iid = iid, start = time(), last = time(), xp = 0, splits = {} }
  readXP()
end

function ns.RunReset(iid)
  ns.DB().run = nil
  ns.RunEnter(iid, false)
end

-- 아직 남은 (선택 아닌) 우두머리가 있나 — 날개가 여럿이면 잡은 우두머리의 날개만 본다
local function allDone(iid, wing)
  local g = ns.Guide and ns.Guide[iid]
  local k = ns.DB().kills and ns.DB().kills[iid]
  if not g or not k then return false end
  for _, b in ipairs(g.bosses) do
    if not b[7] and (b[1] == wing or #g.wings == 1) then
      local dead = false
      for _, e in ipairs(b[6]) do if k.ids[e] then dead = true end end
      if not dead then return false end
    end
  end
  return true
end

function ns.RunBossKilled(iid, b)
  local r = run(iid)
  if not r then return end
  local t = time() - r.start
  r.splits[#r.splits + 1] = { b[5], t }
  r.last = time()
  if not r.done and allDone(iid, b[1]) then
    r.done = t
    local d = ns.Dungeons[iid]
    ns.Say(("|cff44ff44%s 완료!|r 걸린 시간 %s · 경험치 +%s"):format(d and d.name or "던전", clock(t), comma(r.xp)))
  end
end

function ns.RunSplit(iid, name)
  local r = run(iid)
  if not r then return nil end
  for _, s in ipairs(r.splits) do
    if s[1] == name then return clock(s[2]) end
  end
end

function ns.RunLines(iid)
  local r = run(iid)
  if not r or ns.DB().showRun == false then return {} end
  local L = {}
  local el = r.done or (time() - r.start)
  L[1] = (r.done and "|cff44ff44완료 " or "|cffffd100진행 ") .. clock(el) .. "|r"
  if r.xp > 0 then
    local perHour = el > 30 and r.xp / el * 3600 or nil
    local s = "|cffffffff경험치 +" .. comma(r.xp) .. "|r"
    if perHour then s = s .. " |cffaaaaaa(시간당 " .. comma(perHour) .. ")|r" end
    L[2] = s
    local cur, max = num(UnitXP, "player"), num(UnitXPMax, "player")
    if perHour and cur and max and max > cur and perHour > 0 then
      L[3] = "|cffaaaaaa레벨업까지 약 " .. clock((max - cur) / perHour * 3600) .. " (이 속도로)|r"
    end
  end
  return L
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_XP_UPDATE")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(_, event)
  if not ns.DB() then return end
  if event == "PLAYER_ENTERING_WORLD" then readXP() return end
  local cur, max, lvl = num(UnitXP, "player"), num(UnitXPMax, "player"), num(UnitLevel, "player")
  local r = run()
  local inside = ns.CurrentInstance()
  if r and inside == r.iid and not r.done and cur and lastXP then
    local gain
    if lvl and lastLvl and lvl > lastLvl then
      gain = ((lastMax or 0) - lastXP) + cur          -- 레벨이 올랐다: 지난 레벨 남은 만큼 + 새 레벨에서 얻은 만큼
    else
      gain = cur - lastXP
    end
    if gain > 0 and gain < 1000000 then r.xp = r.xp + gain end
  end
  lastXP, lastMax, lastLvl = cur, max, lvl
end)

-- 지도 창이 열려 있고 인던 안이면 1초마다 왼쪽 패널 시간을 새로
C_Timer.NewTicker(1, function()
  local r = run()
  if r and not r.done and ns.frame:IsShown() and ns.CurrentInstance() == r.iid and ns.RefreshSide then ns.RefreshSide() end
end)
