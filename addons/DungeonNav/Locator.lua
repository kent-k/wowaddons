-- 던전 네비: 정밀 위치 (인던 안)
--
-- 인던 안에서 게임은 좌표를 주지 않지만, 내비게이션(추적 표시)은 추적 중인 지점까지의 거리를 알려 준다
-- (C_Navigation.GetDistance). 위치를 아는 비행 지점(World.lua 의 ns.Anchors)을 하나씩 돌아가며 추적해
-- 거리를 모으고, 최근 거리들로 삼변측량(최소제곱)해서 내 위치(x, y, z)를 구한다.
-- 원리는 Dungeon Maps(KullThran)가 보여 준 방법이다. 코드는 직접 짰다.
--
-- 지켜야 할 것:
--   · 사용자가 추적하던 것(퀘스트·지점)은 시작할 때 기억했다가 끝나면 되돌린다.
--   · 사용자가 다른 것을 추적하면 멈춘다 (빼앗지 않는다). 큰 지도가 열려 있으면 멈춘다 (지도 표시가 깜빡임).
--   · 측정하는 동안 화면의 추적 표시는 숨긴다.
--   · 거리가 비밀 값이면 멈춘다.
local _, ns = ...

local PIN = (Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode) or 2
local ACTIVE = 8          -- 돌아가며 쓰는 기준점 수
local SETTLE = 0.12       -- 기준점을 바꾼 뒤 기다리는 시간(초)
local TIMEOUT = 0.9       -- 이 안에 거리가 안 오면 실패
local WINDOW = 2.5        -- 이 시간(초) 안의 거리만 계산에 쓴다
local GOOD_RMS = 6        -- 잔차(야드)가 이보다 작으면 믿을 만한 위치
local Z_WEIGHT = 0.02     -- 높이는 먼 기준점으로 거의 안 잡혀서 약하게 붙잡는다

local secret = issecretvalue or function() return false end
local function call(fn, ...)
  if not fn then return nil end
  local ok, a, b = pcall(fn, ...)
  if not ok or secret(a) then return nil end
  return a, b
end

local L = {}
ns.Locator = L

local running, iid = false, nil
local active, pool, mine = {}, {}, {}
local idx, cur, switchAt, baseline = 0, nil, 0, nil
local reads = {}            -- [기준점] = { d, t }
local est                   -- { x, y, z }
local fix                   -- { x, y, z, rms, n, t }
local saved                 -- 사용자가 추적하던 것
local why = nil             -- 멈춘 이유 (아래 띠 글자)
local contScore = {}

-- 화면 추적 표시 숨기기 ------------------------------------------------------------------
local hideMarker, hooked = false, false
local function markerHidden(on)
  hideMarker = on
  local f = SuperTrackedFrame
  if type(f) ~= "table" or not f.SetAlpha then return end
  if not hooked then
    hooked = true
    local inside = false
    hooksecurefunc(f, "SetAlpha", function(self)
      if hideMarker and not inside then
        inside = true
        self:SetAlpha(0)
        inside = false
      end
    end)
  end
  f:SetAlpha(on and 0 or 1)
end

-- 사용자 추적 기억/되돌리기 -------------------------------------------------------------
local ST = C_SuperTrack
local function remember()
  if not ST then return nil end
  local s = {}
  s.quest = call(ST.GetSuperTrackedQuestID)
  s.waypoint = call(ST.IsSuperTrackingUserWaypoint)
  local kind, id = call(ST.GetSuperTrackedMapPin)
  if kind and id and not (kind == PIN and mine[id]) then s.kind, s.id = kind, id end
  return s
end

local function restore()
  if not ST then return end
  local kind, id = call(ST.GetSuperTrackedMapPin)
  if kind == PIN and id and mine[id] then pcall(ST.ClearSuperTrackedMapPin) end
  local s = saved
  saved = nil
  if not s then return end
  if s.kind then pcall(ST.SetSuperTrackedMapPin, s.kind, s.id)
  elseif s.waypoint then pcall(ST.SetSuperTrackedUserWaypoint, true)
  elseif s.quest and s.quest ~= 0 then pcall(ST.SetSuperTrackedQuestID, s.quest) end
end

-- 기준점 고르기: 던전 가운데에서 본 방향이 고르게 퍼지도록 (방향 8칸에 하나씩) ----------------------
local function center(id)
  local fw = ns.FloorWorld and ns.FloorWorld[id]
  if not fw then return nil end
  local sx, sy, n = 0, 0, 0
  for _, r in pairs(fw) do sx, sy, n = sx + (r[1] + r[3]) / 2, sy + (r[2] + r[4]) / 2, n + 1 end
  if n == 0 then return nil end
  return sx / n, sy / n
end

local function choose(cx, cy)
  local all = {}
  for _, a in ipairs(ns.Anchors or {}) do
    all[#all + 1] = { id = a[1], x = a[2], y = a[3], z = a[4], c = a[5], ang = math.atan2(a[3] - cy, a[2] - cx), good = 0, miss = 0 }
  end
  local chosen, used = {}, {}
  for k = 0, ACTIVE - 1 do
    local want = -math.pi + (k + 0.5) * 2 * math.pi / ACTIVE
    local best, bd
    for i, a in ipairs(all) do
      if not used[i] then
        local d = math.abs(((a.ang - want + math.pi) % (2 * math.pi)) - math.pi)
        if not bd or d < bd then best, bd = i, d end
      end
    end
    if best then used[best] = true; chosen[#chosen + 1] = all[best] end
  end
  local rest = {}
  for i, a in ipairs(all) do if not used[i] then rest[#rest + 1] = a end end
  return chosen, rest
end

local function replace(a)
  a.dead = true
  contScore[a.c] = (contScore[a.c] or 0) - 1
  local pick, ps
  for i, b in ipairs(pool) do
    local sc = contScore[b.c] or 0
    if not pick or sc > ps then pick, ps = i, sc end
  end
  for i, b in ipairs(active) do
    if b == a then
      local r = pick and table.remove(pool, pick)
      if r then active[i] = r; mine[r.id] = true end
      return
    end
  end
end

-- 삼변측량 (가우스-뉴턴, 미지수 x y z) ----------------------------------------------------
local function solve3(A, b)
  local a11, a12, a13, a21, a22, a23, a31, a32, a33 = A[1], A[2], A[3], A[4], A[5], A[6], A[7], A[8], A[9]
  local det = a11 * (a22 * a33 - a23 * a32) - a12 * (a21 * a33 - a23 * a31) + a13 * (a21 * a32 - a22 * a31)
  if math.abs(det) < 1e-9 then return nil end
  local x = (b[1] * (a22 * a33 - a23 * a32) - a12 * (b[2] * a33 - a23 * b[3]) + a13 * (b[2] * a32 - a22 * b[3])) / det
  local y = (a11 * (b[2] * a33 - a23 * b[3]) - b[1] * (a21 * a33 - a23 * a31) + a13 * (a21 * b[3] - b[2] * a31)) / det
  local z = (a11 * (a22 * b[3] - b[2] * a32) - a12 * (a21 * b[3] - b[2] * a31) + b[1] * (a21 * a32 - a22 * a31)) / det
  return x, y, z
end

local function trilaterate(now)
  local ms = {}
  for a, r in pairs(reads) do
    if now - r.t <= WINDOW then ms[#ms + 1] = { a = a, d = r.d } end
  end
  if #ms < 4 then return end
  local x, y, z = est[1], est[2], est[3]
  local z0 = est[3]
  local rms
  for _ = 1, 8 do
    local A = { 0, 0, 0, 0, 0, 0, 0, 0, 0 }
    local b = { 0, 0, 0 }
    local ss = 0
    for _, m in ipairs(ms) do
      local dx, dy, dz = x - m.a.x, y - m.a.y, z - m.a.z
      local r = math.sqrt(dx * dx + dy * dy + dz * dz)
      if r > 0 then
        local j1, j2, j3 = dx / r, dy / r, dz / r
        local res = r - m.d
        ss = ss + res * res
        A[1], A[2], A[3] = A[1] + j1 * j1, A[2] + j1 * j2, A[3] + j1 * j3
        A[5], A[6], A[9] = A[5] + j2 * j2, A[6] + j2 * j3, A[9] + j3 * j3
        b[1], b[2], b[3] = b[1] - j1 * res, b[2] - j2 * res, b[3] - j3 * res
      end
    end
    A[4], A[7], A[8] = A[2], A[3], A[6]
    A[9] = A[9] + Z_WEIGHT                       -- 높이는 이전 값 쪽으로 약하게
    b[3] = b[3] - Z_WEIGHT * (z - z0)
    local ddx, ddy, ddz = solve3(A, b)
    if not ddx then return end
    x, y, z = x + ddx, y + ddy, z + ddz
    rms = math.sqrt(ss / #ms)
    if math.abs(ddx) + math.abs(ddy) < 0.05 then break end
  end
  est = { x, y, z }
  -- 화면에는 부드럽게 (튀는 값은 반만 반영)
  if fix and now - fix.t < 2 then
    x, y = fix.x + (x - fix.x) * 0.6, fix.y + (y - fix.y) * 0.6
  end
  fix = { x = x, y = y, z = z, rms = rms or 99, n = #ms, t = now }
  if ns.OnPreciseFix and fix.rms <= GOOD_RMS then ns.OnPreciseFix(iid, x, y, fix.rms) end
end

-- 측정 반복 -----------------------------------------------------------------------------
local function track(a, now)
  cur, switchAt = a, now
  baseline = call(C_Navigation.GetDistance)
  if not pcall(ST.SetSuperTrackedMapPin, PIN, a.id) then cur = nil end
end

local function nextAnchor(now)
  for _ = 1, #active do
    idx = idx % #active + 1
    local a = active[idx]
    if a and not a.dead then return track(a, now) end
  end
end

local function ours()
  local kind, id = call(ST.GetSuperTrackedMapPin)
  return kind == PIN and id ~= nil and mine[id] == true
end

local function step(now)
  if not cur then return nextAnchor(now) end
  local el = now - switchAt
  if el < SETTLE then return end
  if el > 0.3 and not ours() and not call(ST.IsSuperTrackingAnything) then
    -- 게임이 이 기준점 추적을 받아 주지 않았다 (다른 대륙 등): 실패로 치고 다음 기준점
    cur.miss = cur.miss + 1
    if cur.good == 0 and cur.miss >= 2 then replace(cur) end
    return nextAnchor(now)
  end
  if el > 0.3 and not ours() then
    -- 사용자가 다른 것을 추적했다: 빼앗지 않고 멈춘다 (되돌리지도 않는다 — 사용자가 고른 것을 그대로 둔다)
    why = "다른 것을 추적 중이라 정밀 위치 멈춤 (/던전 정밀 로 다시 켜기)"
    saved = nil
    L.held = true
    L.Stop(true)
    return
  end
  local d = call(C_Navigation.GetDistance)
  if d == nil then
    local ok, raw = pcall(C_Navigation.GetDistance)
    if ok and secret(raw) then why = "거리가 막혀 있어 정밀 위치를 못 씀"; L.held = true; L.Stop(true); return end
  end
  if type(d) ~= "number" or d <= 0 then
    if el > TIMEOUT then
      cur.miss = cur.miss + 1
      if cur.good == 0 and cur.miss >= 2 then replace(cur) end
      nextAnchor(now)
    end
    return
  end
  if baseline and math.abs(d - baseline) < 0.05 and el < 0.5 then return end   -- 아직 이전 기준점 거리
  if cur.good == 0 then contScore[cur.c] = (contScore[cur.c] or 0) + 1 end
  cur.good, cur.miss = cur.good + 1, 0
  reads[cur] = { d = d, t = now }
  trilaterate(now)
  nextAnchor(now)
end

local driver = CreateFrame("Frame")
driver:Hide()
local blocked = 0
driver:SetScript("OnUpdate", function()
  local now = GetTime()
  if WorldMapFrame and WorldMapFrame:IsShown() then
    if saved ~= "paused" then
      restore(); markerHidden(false); cur = nil
      saved = "paused"
    end
    why = "큰 지도가 열려 있어 잠시 멈춤"
    return
  elseif saved == "paused" then
    saved = remember()
    markerHidden(true)
    why = nil
  end
  if now < blocked then return end
  local ok = pcall(step, now)
  if not ok then blocked = now + 1 end
end)

-- 밖에서 쓰는 것 ------------------------------------------------------------------------

function L.Available(id)
  return ST and ST.SetSuperTrackedMapPin and C_Navigation and C_Navigation.GetDistance
    and ns.Anchors and #ns.Anchors >= 4 and ns.FloorWorld and ns.FloorWorld[id] and true or false
end

function L.Start(id, force)
  if not L.Available(id) then return false end
  if force then L.held = false end
  if L.held then return false end
  if running and iid == id then return true end
  if running then L.Stop() end
  local cx, cy = center(id)
  if not cx then return false end
  iid, running, why = id, true, nil
  est, fix, reads, mine, contScore = { cx, cy, 0 }, nil, {}, {}, {}
  active, pool = choose(cx, cy)
  for _, a in ipairs(active) do mine[a.id] = true end
  for _, a in ipairs(pool) do mine[a.id] = true end
  saved = remember()
  markerHidden(true)
  idx, cur = 0, nil
  driver:Show()
  return true
end

-- keepReason: 멈춘 이유 글자를 남길지
function L.Stop(keepReason)
  if not running then return end
  running = false
  driver:Hide()
  if saved ~= "paused" then restore() end
  saved = nil
  markerHidden(false)
  cur, fix = nil, nil
  if not keepReason then why = nil end
end

function L.Running() return running end

function L.Status()
  if not running then return why end
  if fix and GetTime() - fix.t < 3 and fix.rms <= GOOD_RMS then
    return ("정밀 위치 (오차 약 %d야드)"):format(math.max(1, math.floor(fix.rms + 0.5)))
  end
  return why or "정밀 위치 찾는 중..."
end

-- 세계 좌표 → 그 던전의 층과 지도 좌표 (지금 보는 층을 먼저)
function L.ToFloor(id, x, y, prefer)
  local fw = ns.FloorWorld and ns.FloorWorld[id]
  if not fw then return nil end
  local function conv(r)
    local u, v
    if r[7] then
      local f = r[7]
      u, v = f[1] * x + f[2] * y + f[3], f[4] * x + f[5] * y + f[6]
    else
      u, v = (r[4] - y) / (r[4] - r[2]), (r[3] - x) / (r[3] - r[1])
    end
    return u, v
  end
  if prefer and fw[prefer] then
    local u, v = conv(fw[prefer])
    if u >= 0 and u <= 1 and v >= 0 and v <= 1 then return prefer, u, v end
  end
  for fl, r in pairs(fw) do
    local u, v = conv(r)
    if u >= 0 and u <= 1 and v >= 0 and v <= 1 then return fl, u, v end
  end
end
