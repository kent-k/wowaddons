-- The list window (/autorank list): every button and Click Casting spell below the top rank
-- you know, kept ones marked, with Upgrade per row and Upgrade all (every row but pinned
-- ones, as /autorank all). Writing a bar is only allowed out of combat, so the buttons are
-- off while it lasts.
local _, ns = ...

local WIDTH, HEIGHT, ROW = 440, 330, 36
local GREEN, MUTED, RED = "|cff80ff80", "|cff999999", "|cffff8080"
local KEPT = {
    pinned = "kept: you placed this rank",
    low = "kept: lower than your old top rank",
}
local window, content, empty, status, all
local rows = {}

local function Tip(owner, title, text)
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    GameTooltip:SetText(title)
    GameTooltip:AddLine(text, 1, 1, 1, true)
    GameTooltip:Show()
end

local function Icon(id)
    local ok, tex = pcall(C_Spell.GetSpellTexture, id)
    return ok and tex or 134400
end

local function Title(e)
    local top = e.top
    local to = top.name == e.name and ("rank %d"):format(top.rank)
        or (top.rank > 0 and ("%s rank %d"):format(top.name, top.rank) or top.name)
    local from = e.rank > 0 and ("%s rank %d"):format(e.name, e.rank) or e.name
    return ("%s %s-> %s|r"):format(from, GREEN, to)
end

local function Row(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame("Frame", nil, content)
    r:SetHeight(ROW)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
    r:SetPoint("RIGHT")
    r.entry = nil
    if i % 2 == 0 then
        local bg = r:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(1, 1, 1, 0.04)
    end
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(26, 26)
    r.icon:SetPoint("LEFT", 4, 0)
    r.button = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.button:SetSize(76, 22)
    r.button:SetPoint("RIGHT", -4, 0)
    r.button:SetText("Upgrade")
    r.button:SetScript("OnClick", function() ns.UpgradeOne(r.entry) end)
    r.button:SetScript("OnEnter", function(self)
        local e = r.entry
        local text = ("Put %s here."):format(e.top.rank > 0
            and ("%s rank %d"):format(e.top.name, e.top.rank) or e.top.name)
        if e.kept == "pinned" then text = text .. " This also unpins it." end
        Tip(self, "Upgrade", text .. " Out of combat only.")
    end)
    r.button:SetScript("OnLeave", GameTooltip_Hide)
    r.title = r:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    r.title:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 0)
    r.title:SetPoint("RIGHT", r.button, "LEFT", -6, 0)
    r.title:SetJustifyH("LEFT")
    r.title:SetWordWrap(false)
    r.sub = r:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 0)
    r.sub:SetPoint("RIGHT", r.button, "LEFT", -6, 0)
    r.sub:SetJustifyH("LEFT")
    r.sub:SetWordWrap(false)
    rows[i] = r
    return r
end

local function Refresh()
    if not (window and window:IsShown()) then return end
    local list = ns.Outdated()
    for i, e in ipairs(list) do e.order = i end
    table.sort(list, function(a, b)
        if (a.kept == nil) ~= (b.kept == nil) then return a.kept == nil end
        return a.order < b.order
    end)
    local combat = InCombatLockdown()
    local open = 0
    for i, e in ipairs(list) do
        local r = Row(i)
        r.entry = e
        r.icon:SetTexture(Icon(e.id))
        r.title:SetText(Title(e))
        r.sub:SetText(ns.Where(e) .. " - " .. (e.kept and MUTED .. KEPT[e.kept] .. "|r"
            or GREEN .. "can move up|r"))
        r.button:SetEnabled(not combat)
        r:Show()
        if e.kept ~= "pinned" then open = open + 1 end
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    content:SetHeight(math.max(1, #list * ROW))
    empty:SetShown(#list == 0)
    all:SetText(("Upgrade all (%d)"):format(open))
    all:SetEnabled(open > 0 and not combat)
    if combat then
        status:SetText(RED .. "In combat: bars can't change until it ends.|r")
    elseif #list > 0 then
        status:SetText(MUTED .. ns.Plural(#list - open, "pinned", "pinned") .. ", "
            .. open .. " for Upgrade all|r")
    else
        status:SetText("")
    end
end

local refreshQueued = false
local function QueueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.2, function() refreshQueued = false; Refresh() end)
end

local EVENTS = { "ACTIONBAR_SLOT_CHANGED", "SPELLS_CHANGED", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED" }

local function Place()
    window:ClearAllPoints()
    local p = ns.db().listPos
    if type(p) == "table" and p[1] then
        window:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
    else
        window:SetPoint("CENTER")
    end
end

local function Create()
    window = CreateFrame("Frame", "MeioAutoRankList", UIParent, "ButtonFrameTemplate")
    if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(window) end
    if window.SetTitle then window:SetTitle("MeioAutoRank") end
    window:SetSize(WIDTH, HEIGHT)
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) self:StartMoving() end)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        ns.db().listPos = { point, rel, x, y }
    end)
    tinsert(UISpecialFrames, window:GetName())
    Place()

    local hint = window:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 14, -32)
    hint:SetPoint("RIGHT", -14, 0)
    hint:SetJustifyH("LEFT")
    hint:SetText("Buttons and Click Casting spells below the top rank you know.")

    window.Inset:ClearAllPoints()
    window.Inset:SetPoint("TOPLEFT", 8, -52)
    window.Inset:SetPoint("BOTTOMRIGHT", -8, 34)
    local scroll = CreateFrame("ScrollFrame", nil, window.Inset, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", -26, 4)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(WIDTH - 54, 1)
    scroll:SetScrollChild(content)
    window.content = content
    scroll:SetScript("OnSizeChanged", function(_, w) content:SetWidth(w) end)

    empty = window.Inset:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    empty:SetPoint("CENTER")
    empty:SetText("Every button has the top rank you know.")

    all = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    all:SetSize(130, 22)
    all:SetPoint("BOTTOMRIGHT", -10, 7)
    all:SetScript("OnClick", function() ns.UpgradeAll() end)
    window.upgradeAll = all
    all:SetScript("OnEnter", function(self)
        Tip(self, "Upgrade all", "Raise every row but pinned ones to your top rank, like "
            .. "/autorank all. A pinned row has its own Upgrade. Out of combat only.")
    end)
    all:SetScript("OnLeave", GameTooltip_Hide)
    status = window:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 14, 13)
    status:SetPoint("RIGHT", all, "LEFT", -8, 0)
    status:SetJustifyH("LEFT")

    window:SetScript("OnShow", function(self)
        for _, ev in ipairs(EVENTS) do self:RegisterEvent(ev) end
        Refresh()
    end)
    window:SetScript("OnHide", function(self) self:UnregisterAllEvents() end)
    window:SetScript("OnEvent", QueueRefresh)
    window:Hide()
end

function ns.ShowList()
    if not window then Create() end
    window:Show()
    Refresh()
end
function ns.ToggleList()
    if window and window:IsShown() then window:Hide() else ns.ShowList() end
end
function ns.ResetList()
    ns.db().listPos = nil
    if window then Place() end
end
ns.RefreshList = QueueRefresh
