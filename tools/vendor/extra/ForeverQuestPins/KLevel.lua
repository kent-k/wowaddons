-- 우리가 덧붙인 파일 (wowaddons tools/vendor/extra, GPL-3.0-or-later — 원본과 같은 라이선스).
-- 퀘스트 레벨대 고르기: 큰 지도 위쪽 [퀘스트 레벨: 전체] 버튼 → 최소·최대 레벨 슬라이더.
-- 정한 레벨대 밖의 퀘스트는 지도·툴팁에서 뺀다 (원본의 "내 레벨 기준 몇 아래/위" 설정과 함께 적용).
--   /퀘핀 레벨 20 30   20~30 레벨 퀘스트만     /퀘핀 레벨   전체로
-- 저장: ForeverQuestPinsDB.kLevel[캐릭터] = { min, max } (캐릭터별)
local _, ns = ...

local MAXLV = 60

local function Bucket(create)
    ForeverQuestPinsDB = ForeverQuestPinsDB or {}
    local key = ns.CharacterKey and ns.CharacterKey() or "?"
    ForeverQuestPinsDB.kLevel = type(ForeverQuestPinsDB.kLevel) == "table" and ForeverQuestPinsDB.kLevel or {}
    local b = ForeverQuestPinsDB.kLevel[key]
    if not b and create then
        b = {}
        ForeverQuestPinsDB.kLevel[key] = b
    end
    return b
end

local function Range()
    local b = Bucket(false)
    local lo, hi = b and b.min, b and b.max
    if lo == 1 then lo = nil end
    if hi == MAXLV then hi = nil end
    return lo, hi
end

local function QuestLevel(questID, data)
    local lv = ns.GetQuestDifficultyLevel and ns.GetQuestDifficultyLevel(questID)
    return lv or (data and data.minLevel)
end

local original = ns.IsQuestAvailable
if original then
    ns.IsQuestAvailable = function(questID, data, options)
        local ok, reason = original(questID, data, options)
        if ok then
            local lo, hi = Range()
            if lo or hi then
                local lv = QuestLevel(questID, data)
                if lv and ((lo and lv < lo) or (hi and lv > hi)) then
                    return false, "level-range"
                end
            end
        end
        return ok, reason
    end
end

local function Label()
    local lo, hi = Range()
    if not lo and not hi then return "퀘스트 레벨: 전체" end
    return ("퀘스트 레벨: %d ~ %d"):format(lo or 1, hi or MAXLV)
end

local button, panel

local function Apply(lo, hi)
    lo, hi = tonumber(lo), tonumber(hi)
    local b = Bucket(true)
    if lo and hi and lo > hi then lo, hi = hi, lo end
    b.min = lo and math.max(1, math.min(MAXLV, math.floor(lo))) or nil
    b.max = hi and math.max(1, math.min(MAXLV, math.floor(hi))) or nil
    if button then button:SetText(Label()) end
    if ns.RequestRefresh then ns.RequestRefresh("klevel") end
end

local function MakeSlider(parent, label, y, get, set)
    local s = CreateFrame("Slider", nil, parent, "OptionsSliderTemplate")
    s:SetPoint("TOP", parent, "TOP", 0, y)
    s:SetSize(200, 16)
    s:SetMinMaxValues(1, MAXLV)
    s:SetValueStep(1)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    if s.Low then s.Low:SetText("1") end
    if s.High then s.High:SetText(tostring(MAXLV)) end
    local text = s:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    text:SetPoint("BOTTOM", s, "TOP", 0, 3)
    s.Sync = function(self)
        self.syncing = true
        local v = get()
        self:SetValue(v)
        text:SetText(label .. ": " .. v)
        self.syncing = false
    end
    s:SetScript("OnValueChanged", function(self, v)
        if self.syncing then return end
        v = math.floor(v + 0.5)
        text:SetText(label .. ": " .. v)
        set(v)
    end)
    return s
end

local function MakePanel()
    panel = CreateFrame("Frame", nil, button, "BackdropTemplate")
    panel:SetSize(240, 132)
    panel:SetPoint("TOP", button, "BOTTOM", 0, -2)
    panel:SetFrameStrata("DIALOG")
    if panel.SetBackdrop then
        panel:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
        panel:SetBackdropColor(0, 0, 0, 0.9)
    end
    panel:EnableMouse(true)
    local lowS, highS
    lowS = MakeSlider(panel, "최소 레벨", -24, function() local lo = Range(); return lo or 1 end, function(v)
        local _, hi = Range()
        Apply(v, math.max(v, hi or MAXLV))
        highS:Sync()
    end)
    highS = MakeSlider(panel, "최대 레벨", -64, function() local _, hi = Range(); return hi or MAXLV end, function(v)
        local lo = Range()
        Apply(math.min(v, lo or 1), v)
        lowS:Sync()
    end)
    local function quick(text, x, fn)
        local q = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        q:SetSize(70, 20)
        q:SetPoint("BOTTOM", panel, "BOTTOM", x, 10)
        q:SetText(text)
        q:SetScript("OnClick", function() fn(); lowS:Sync(); highS:Sync() end)
    end
    quick("전체", -76, function() Apply(nil, nil) end)
    quick("내 레벨±3", 0, function()
        local me = UnitLevel("player") or 1
        Apply(me - 3, me + 3)
    end)
    quick("닫기", 76, function() panel:Hide() end)
    panel.Sync = function() lowS:Sync(); highS:Sync() end
    panel:Hide()
end

local function MakeButton()
    if button or not WorldMapFrame then return end
    local host = WorldMapFrame.ScrollContainer or WorldMapFrame
    button = CreateFrame("Button", "ForeverQuestPinsKLevelButton", host, "UIPanelButtonTemplate")
    button:SetSize(150, 20)
    button:SetPoint("TOP", host, "TOP", 0, -6)
    button:SetFrameLevel(host:GetFrameLevel() + 20)
    button:SetText(Label())
    button:SetScript("OnClick", function()
        if not panel then MakePanel() end
        if panel:IsShown() then panel:Hide() else panel.Sync(); panel:Show() end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("받을 수 있는 퀘스트 — 레벨대", 1, 1, 1)
        GameTooltip:AddLine("이 레벨대의 퀘스트만 지도에 ! 로 보입니다. 퀘스트 레벨 기준.", 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine("/퀘핀 레벨 20 30 · /퀘핀 레벨 (전체)", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_LOGIN" or name == "Blizzard_WorldMap" then
        if WorldMapFrame then pcall(MakeButton) end
    end
end)

-- /퀘핀 레벨 … 은 KLearn 의 /퀘핀 앞에서 가로챈다
local prev = SlashCmdList.KQUESTLEARN
SlashCmdList.KQUESTLEARN = function(msg)
    local rest = strtrim(msg or ""):match("^레벨%s*(.*)$")
    if rest then
        local lo, hi = rest:match("^(%d+)%s*[~%-%s]%s*(%d+)$")
        if lo then
            Apply(lo, hi)
        else
            Apply(nil, nil)
        end
        print("|cffffd100받을 수 있는 퀘스트:|r " .. Label() .. "  (|cffaaaaaa/퀘핀 레벨 20 30|r · |cffaaaaaa/퀘핀 레벨|r = 전체)")
        if panel and panel:IsShown() then panel.Sync() end
        return
    end
    if prev then return prev(msg) end
end
