-- 다음 정류장에서 내리기: 비행 중 화면 위쪽에 버튼. 누르면 다음 비행 조련사에서 내린다 (TaxiRequestEarlyLanding).
-- 블리자드 버튼이 안 나오는 경우가 많아서. 비행 출발 때(TakeTaxiNode) 경로의 정류장 이름을 기억해 툴팁에 보여 준다.
-- 배·비행선은 멈출 수 없다 (게임에 방법이 없음). (아이디어: MeioNextStop, MeioNeiz, MIT — 코드는 직접 짬)
local _, ns = ...

local route = {}         -- 이번 비행의 정류장 이름 (출발지 다음부터)
local button

local function buildRoute(slot)
  wipe(route)
  if not (GetNumRoutes and TaxiGetNodeSlot and TaxiNodeName) then return end
  local ok, n = pcall(GetNumRoutes, slot)
  if not ok or type(n) ~= "number" then return end
  for i = 1, n do
    local okS, s = pcall(TaxiGetNodeSlot, slot, i, false)
    local name = okS and s and TaxiNodeName(s)
    if name and name ~= "" then route[#route + 1] = name:match("^([^,]+)") or name end
  end
end

local function makeButton()
  if button then return end
  button = CreateFrame("Button", "QoLKitNextStop", UIParent, "UIPanelButtonTemplate")
  button:SetSize(180, 26)
  button:SetPoint("TOP", UIParent, "TOP", 0, -150)
  button:SetText("다음 정류장에서 내리기")
  button:SetFrameStrata("HIGH")
  button:SetMovable(true)
  button:RegisterForDrag("LeftButton")
  button:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self:StartMoving() end end)
  button:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    QoLKitDB.nextStopPos = { p, rp, x, y }
  end)
  local pos = QoLKitDB.nextStopPos
  if pos then button:ClearAllPoints(); button:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) end
  button:SetScript("OnClick", function(self)
    if UnitOnTaxi("player") and TaxiRequestEarlyLanding then
      TaxiRequestEarlyLanding()
      self:SetText("다음 정류장에서 내립니다")
      self:Disable()
      ns.say("다음 비행 조련사에서 내립니다.")
    end
  end)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("다음 정류장에서 내리기 (편의 모음)", 1, 1, 1)
    if #route > 1 then
      GameTooltip:AddLine("이번 경로: " .. table.concat(route, " → "), 0.8, 0.8, 0.8, true)
    end
    GameTooltip:AddLine("누르면 다음 비행 조련사에 내립니다. Shift+끌기 = 옮기기", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", GameTooltip_Hide)
  button:Hide()
end

local function update()
  if not ns.Enabled("nextstop") then if button then button:Hide() end return end
  local on = UnitOnTaxi and UnitOnTaxi("player")
  if on then
    makeButton()
    button:SetText("다음 정류장에서 내리기")
    button:Enable()
    button:Show()
  elseif button then
    button:Hide()
  end
end

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function() C_Timer.After(0.3, update) end)
local hooked = false

ns.AddModule({
  key = "nextstop",
  title = "다음 정류장에서 내리기",
  desc = "비행 중 화면 위쪽에 [다음 정류장에서 내리기] 버튼. 누르면 다음 비행 조련사에서 내립니다 (배·비행선은 안 됨).",
  help = "비행 중 다음 정류장에서 내리기 버튼",
  onEnable = function()
    f:RegisterEvent("PLAYER_CONTROL_LOST")
    f:RegisterEvent("PLAYER_CONTROL_GAINED")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("TAXIMAP_CLOSED")
    if not hooked and TakeTaxiNode then
      hooked = true
      hooksecurefunc("TakeTaxiNode", function(slot) pcall(buildRoute, slot) end)
    end
    update()
  end,
  onDisable = function()
    f:UnregisterAllEvents()
    if button then button:Hide() end
  end,
})
