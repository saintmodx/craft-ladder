-- Craft Ladder: the main window's menu (left): the character's professions by group (main, secondary, a rogue's
-- class skills), each with its skill (the bar: the way to 300); then OTHER, the crafting professions it doesn't
-- have, folded away under a heading you click (ns.db.otherProfs); after them Disenchant (the account's, what's worth
-- disenchanting), and at the bottom Camp (the buffs a campfire gives). The groups scroll: all of them at once don't
-- fit the smallest window.
-- UI/Window.lua builds it and draws it again.
local _, ns = ...
local UI = ns.UI
local C = UI.C
local L = ns.L
local Window = ns.Window

local Menu = {}
ns.Menu = Menu

local MENU_W = Window.Shared.MENU_W

-- the headings are translated where they are drawn: this table is built before the saved language is known
local MENU_GROUPS = {
    { title = "PROFESSIONS", has = function(d) return not d.secondary and not d.class end },
    { title = "SECONDARY", has = function(d) return d.secondary end },
    { title = "CLASS", has = function(d) return d.class ~= nil end }, -- a rogue's Lockpicking and Poisons
}
local ENTRY_BAR = 36 -- leaves room for "141 / 225" inside the entry

local function paintEntry(e)
    if e.active then
        e:SetPanelColors(C.hover, C.selected)
    else
        e:SetPanelColors(e:IsMouseOver() and C.hover or C.panel2, e:IsMouseOver() and C.hover or C.panel2)
    end
    UI.SetColor(e.name, e.active and C.gold or C.text)
end

local function makeMenuEntry(parent, data)
    local e = CreateFrame("Button", nil, parent)
    e:SetSize(MENU_W - 12, 40)
    UI.Panel(e, C.panel2, C.panel2, 6, -4)
    e.icon = e:CreateTexture(nil, "ARTWORK")
    e.icon:SetSize(24, 24)
    e.icon:SetPoint("LEFT", 8, 0)
    e.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    e.icon:SetTexture(data.icon)
    e.name = UI.Label(e, 12)
    e.name:SetPoint("TOPLEFT", e.icon, "TOPRIGHT", 8, 2)
    e.name:SetText(data.name)
    e.bar = e:CreateTexture(nil, "ARTWORK")
    e.bar:SetSize(ENTRY_BAR, 4)
    e.bar:SetPoint("BOTTOMLEFT", e.icon, "BOTTOMRIGHT", 8, 2)
    e.bar:SetColorTexture(C.edge[1], C.edge[2], C.edge[3], 1)
    e.fill = e:CreateTexture(nil, "OVERLAY")
    e.fill:SetHeight(4)
    e.fill:SetPoint("LEFT", e.bar, "LEFT")
    e.fill:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 1)
    e.skill = UI.Label(e, 10, C.muted)
    e.skill:SetPoint("LEFT", e.bar, "RIGHT", 5, 0)
    e.data = data
    e.tooltip = { data.name, L["Show the %s ladder."]:format(data.name) }
    e:SetScript("OnEnter", function(self)
        paintEntry(self)
        UI.Tooltip(self, self.tooltip)
    end)
    e:SetScript("OnLeave", function(self)
        paintEntry(self)
        UI.HideTooltip()
    end)
    e:SetScript("OnClick", function()
        ns.SetProfession(data)
        Window.Refresh(true) -- a profession looked at before: drawn again
    end)
    return e
end

-- Shows the professions the character has (a rogue's class skills even before learning them), by group, the one
-- shown picked, then the ones it doesn't have under OTHER. Returns how many it shows.
function Menu.Render(frame, prof)
    local menu, me = frame.menu, ns.Player.Snap()
    local class = me and me.class or UnitClass and select(2, UnitClass("player"))
    for _, h in ipairs(menu.heads) do h:Hide() end
    for _, e in ipairs(menu.entries) do e:Hide() end
    menu.other:Hide()
    local y, n = -10, 0
    local function place(e, skill, maxSkill)
        e:SetPoint("TOPLEFT", 6, y)
        e:Show()
        e.skill:SetText(maxSkill > 0 and ("%d / %d"):format(skill, maxSkill) or L["not learned"])
        e.fill:SetWidth(math.max(1, ENTRY_BAR * math.min(skill, 300) / 300))
        e.fill:SetShown(skill > 0)
        e.active = e.data == prof
        paintEntry(e)
        y = y - 44
    end
    for g, group in ipairs(MENU_GROUPS) do
        local first = true
        for _, e in ipairs(menu.entries) do
            local skill, maxSkill = ns.Player.Skill(e.data)
            if group.has(e.data) and (maxSkill > 0 or e.data.class ~= nil and e.data.class == class) then
                if first then
                    menu.heads[g]:SetText(L[group.title]) -- here, not at build: the language can change
                    menu.heads[g]:SetPoint("TOPLEFT", 12, y)
                    menu.heads[g]:Show()
                    y, first = y - 16, false
                end
                place(e, skill, maxSkill)
                n = n + 1 -- only what it has: with none, Window shows the idle screen instead of a ladder
            end
        end
        if not first then y = y - 8 end
    end
    -- OTHER: the crafting professions the character doesn't have, so their ladder says what levelling one would
    -- cost (resale: what it makes is sold). The gathering ones are left out - their ladder is where to go, not what
    -- to spend - and so is another class's (a rogue's Lockpicking and Poisons), which it can never learn.
    local others = {}
    for _, e in ipairs(menu.entries) do
        if e.data.resale and e.data.class == nil and select(2, ns.Player.Skill(e.data)) == 0 then
            others[#others + 1] = e
        end
    end
    if #others > 0 then
        local open = ns.db.otherProfs
        menu.other.label:SetText((open and "- " or "+ ") .. L["OTHER"]) -- here: the language can change
        menu.other:SetPoint("TOPLEFT", 12, y)
        menu.other:Show()
        y = y - 16
        -- folded, the one you opened yourself stays visible (/craft <profession> or a click): it is the picked row
        for _, e in ipairs(others) do
            if open or e.data.key == ns.Player.Saved().tab then place(e, 0, 0) end
        end
        y = y - 8
    end
    -- Disenchant, after the professions: the whole account's, and there without an enchanter too - every row then
    -- says what Enchanting it needs, which is what makes learning it worth it
    menu.de.name:SetText(L["Disenchant"])
    menu.camp.name:SetText(L["Camp"])
    menu.de:SetShown(true)
    menu.de:SetPoint("TOPLEFT", 6, y)
    menu.de.active = ns.Player.Saved().tab == "disenchant" and not me
    paintEntry(menu.de)
    menu.scroll:SetContentHeight(-y + 50) -- Disenchant's own height and a little air under it
    menu.camp.active = ns.Player.Saved().tab == "camp" and not me
    menu.camp:SetShown(not me) -- Camp reads your bags and level: not for another character
    paintEntry(menu.camp)
    return n
end

-- The menu (left) in the window: an entry per profession, a heading per group (Menu.Render shows the character's).
-- zoom: Ctrl + the wheel scales the window instead of scrolling the menu (Window's).
function Menu.Build(frame, zoom)
    local menu = CreateFrame("Frame", nil, frame)
    menu:SetPoint("TOPLEFT", 12, -66)
    menu:SetPoint("BOTTOMLEFT", 12, 42)
    menu:SetWidth(MENU_W)
    UI.Panel(menu, C.panel, C.edge, 8)
    -- the groups scroll: thirteen professions and Disenchant don't fit the smallest window. Camp isn't in there, it
    -- stays at the menu's bottom.
    menu.scroll = UI.Scroll(menu)
    menu.scroll.onCtrlWheel = zoom
    menu.scroll:SetPoint("TOPLEFT", 0, -2)
    menu.scroll:SetPoint("BOTTOMRIGHT", -3, 50)
    local page = menu.scroll.child
    menu.entries, menu.heads = {}, {}
    for i, data in ipairs(ns.Professions) do menu.entries[i] = makeMenuEntry(page, data) end
    for i in ipairs(MENU_GROUPS) do
        menu.heads[i] = UI.Label(page, 10, C.muted) -- Menu.Render puts the words in: the language can change
    end
    -- OTHER's heading is a button: it folds the professions the character doesn't have away, and they start folded
    local other = CreateFrame("Button", nil, page)
    other:SetSize(MENU_W - 24, 14)
    other.label = UI.Label(other, 10, C.muted)
    other.label:SetPoint("LEFT")
    other.tooltip = { L["OTHER"], L["The crafting professions this character doesn't have. Open one to see what" ..
        " levelling it to 300 from nothing would cost, the trainer's fees for the ranks included, and what it sells."] }
    other:SetScript("OnEnter", function(self)
        UI.SetColor(self.label, C.gold)
        UI.Tooltip(self, self.tooltip)
    end)
    other:SetScript("OnLeave", function(self)
        UI.SetColor(self.label, C.muted)
        UI.HideTooltip()
    end)
    other:SetScript("OnClick", function()
        ns.db.otherProfs = not ns.db.otherProfs or nil
        Window.Refresh(true)
    end)
    menu.other = other
    -- Disenchant, after the last profession (Menu.Render places it): no skill of its own, the account's view
    local de = makeMenuEntry(page, { name = "Disenchant", icon = "Interface\\Icons\\INV_Enchant_Disenchant" })
    de.bar:Hide()
    de.fill:Hide()
    de.skill:SetText("")
    de.name:ClearAllPoints()
    de.name:SetPoint("LEFT", de.icon, "RIGHT", 8, 0)
    de.tooltip = { L["Disenchant"], L["What's worth disenchanting on your whole account: what every character's" ..
        " bags and bank hold, what the auction house lists for less than disenchanting it brings, and what your" ..
        " crafting professions make that's worth more disenchanted than sold."] }
    de:SetScript("OnClick", function()
        ns.Player.viewing = nil -- the account's view: yourself again
        ns.Player.Me().tab = "disenchant"
        Window.Refresh(true)
    end)
    menu.de = de
    -- Camp, at the bottom: no skill, its own view
    local camp = makeMenuEntry(menu, { name = "Camp", icon = ns.UI.ItemIcon(ns.CAMP.fires[1].item) })
    camp:SetPoint("BOTTOMLEFT", 6, 6)
    camp.bar:Hide()
    camp.fill:Hide()
    camp.skill:SetText("")
    camp.name:ClearAllPoints()
    camp.name:SetPoint("LEFT", camp.icon, "RIGHT", 8, 0)
    camp.tooltip = { L["Camp"], L["What each camp feature gives around a campfire, in the order your role wants" ..
        " them, and how to get it."] }
    camp:SetScript("OnClick", function()
        ns.Player.Saved().tab = "camp"
        Window.Refresh(true)
    end)
    menu.camp = camp
    frame.menu = menu
end
