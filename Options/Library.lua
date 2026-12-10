local _, ns = ...
-- luacheck: read globals CreateFrame GameTooltip C_Spell C_Item issecretvalue

-- Your Flyouts: every flyout made, in the game's own icon picker grid, under General, this character's class or
-- this character, picked from a drop down. Each shows its own picture and, on it, the name given it, as its bar
-- button does; the mouse on one lists what it holds. A left click or a drag picks it up to put on a bar of this
-- character's, a right click opens the window its bar button's right-click opens.
-- His words (2026-12-10): "why is it not gridstlye like our icon selection? why is it so far apart. why does it
-- need text UNDER it... it should have only whatever text is put on the flyout itself if any... and it should be
-- extremely easy, via dropdown, to go from general->class->character", "we need some indication of its contents.
-- and why is left click oepning the menu on it that right click shuold?"
local L = {}
ns.LibraryUI = L
local P = ns.Profiles

local TEXT = {
    none = "None yet.",
    general = "General",
    on = "On this character's bars.",
    off = "Not on this character's bars. Drag it onto a bar button to put it there.",
    holds = "Holds:",
    whyGeneral = "Listed under General: what it holds is for every character.",
    whyClass = "Listed under %s: it holds %s spells.",
    whyChar = "Listed under %s: it holds an equipment set, an outfit, or a macro of this character's.",
    whyChosen = "Listed under %s, as picked in its window.",
    whyAuto = "Listed under General: it fills itself from what each character has.",
    hint = "Left-click or drag it onto a bar button. Right-click for its window.",
    flyout = "Flyout",
}
L.TEXT = TEXT

-- the game's icon picker (ScrollBoxSelectorMixin): its buttons, how many to a row, the room between them and about
-- them; the name on a flyout as its bar button has it
local SLOT, STRIDE, SPACE, PAD = 36, 10, 10, 5
local GAP, DROP_W, NONE_H = 8, 220, 20
local NAME_FONT, NAME_UP = "GameFontHighlightSmallOutline", 2
local VIEWS = { "general", "class", "char" }

local page

-- an icon's name, as the addon's windows name it
local function EntryName(entry)
    local name
    if entry.kind == "spell" and C_Spell and C_Spell.GetSpellName then
        name = C_Spell.GetSpellName(entry.id)
    elseif entry.kind == "item" and C_Item and C_Item.GetItemNameByID then
        name = C_Item.GetItemNameByID(entry.id)
    elseif entry.kind == "macro" and ns.Macros and ns.Macros.Name then
        name = ns.Macros.Name(entry)
    elseif ns.Bars and ns.Bars.Kinds and ns.Bars.Kinds[entry.kind] then
        local ok, got = pcall(ns.Bars.Kinds[entry.kind].Name, entry.id)
        name = ok and got or nil
    end
    -- a value the game keeps secret is asked about first, and compared with nothing
    if issecretvalue and issecretvalue(name) then return tostring(entry.id) end
    if type(name) ~= "string" or name == "" then return tostring(entry.id) end
    return name
end

local function EntryIcon(entry)
    local ok, icon = pcall(ns.Flyouts.Icon, entry)
    return ok and icon or nil
end

-- what a flyout shows: the picture picked for it, else its first icon's
local function Picture(flyout)
    if flyout.icon then return flyout.icon end
    local lead = flyout.main or (type(flyout.entries) == "table" and flyout.entries[1])
    return lead and EntryIcon(lead) or 134400
end

-- the names the drop down gives each part: General, this character's class, this character
local function ViewName(key)
    local me = P.Me()
    if key == "class" then return P.Class() or key end
    if key == "char" then return me and me.name or key end
    return TEXT.general
end

local function Why(flyout)
    if flyout.auto then return TEXT.whyAuto end
    local scope = P.Scope(flyout)
    local name = ViewName(scope)
    if flyout.scope then return TEXT.whyChosen:format(name) end
    if scope == "class" then return TEXT.whyClass:format(name, name) end
    if scope == "char" then return TEXT.whyChar:format(name) end
    return TEXT.whyGeneral
end

local function Tip(self)
    local flyout = self.flyout
    if not flyout then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local lead = flyout.main or (flyout.entries and flyout.entries[1])
    GameTooltip:SetText(flyout.name or (lead and EntryName(lead)) or TEXT.flyout, 1, 1, 1)
    GameTooltip:AddLine(TEXT.holds, 1, 0.82, 0)
    for _, entry in ipairs(ns.Flyouts.Full and ns.Flyouts.Full(flyout) or flyout.entries or {}) do
        local icon = EntryIcon(entry)
        GameTooltip:AddLine((icon and ("|T" .. tostring(icon) .. ":16:16|t ") or "") .. EntryName(entry), 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(P.Placed(flyout) and TEXT.on or TEXT.off, 1, 1, 1, true)
    GameTooltip:AddLine(Why(flyout), 0.6, 0.6, 0.6, true)
    if not (ns.Profiles.Hints and not ns.Profiles.Hints()) then
        GameTooltip:AddLine(TEXT.hint, 0.6, 0.6, 0.6, true)
    end
    GameTooltip:Show()
end

-- picked up to be put on a bar: one that fills itself as its kind's macro, any other as its own ability
function L.Pick(flyout)
    if not flyout then return false end
    if flyout.auto and ns.AutoUI and ns.AutoUI.Pick then return ns.AutoUI.Pick(flyout.auto) end
    local ok, why = ns.Flyouts.PutOnBar(flyout)
    if not ok and why then ns.Warn(why) end
    return ok
end

local function Click(self, which)
    if not self.flyout then return end
    if which == "RightButton" then
        if ns.Icon and ns.Icon.Open then ns.Icon.Open(self.flyout) end
        return
    end
    L.Pick(self.flyout)
end

-- one of the game's icon picker buttons, the flyout's name on it as on its bar button
local function Slot(parent)
    local button = CreateFrame("Button", nil, parent, "SelectorButtonTemplate")
    button:SetSize(SLOT, SLOT)
    if not button.SetIconTexture then
        button.art = button:CreateTexture(nil, "ARTWORK")
        button.art:SetAllPoints()
    end
    button.name = button:CreateFontString(nil, "OVERLAY", NAME_FONT)
    button.name:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, NAME_UP)
    button.name:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, NAME_UP)
    button.name:SetWordWrap(false)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function(self) L.Pick(self.flyout) end)
    button:SetScript("OnClick", Click)
    button:SetScript("OnEnter", Tip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end

local function Art(button)
    if button.SetIconTexture then return button.Icon end
    return button.art
end

-- the flyouts of each part, General, class and character
local function Parts()
    local general, class, char = P.Views()
    return { general = general, class = class, char = char }
end

-- the part picked last on this character, else the first that holds any, class first
local function Picked(parts)
    local mine = P.Mine()
    if mine and parts[mine.libraryView] then return mine.libraryView end
    for _, key in ipairs({ "class", "general", "char" }) do
        if #parts[key] > 0 then return key end
    end
    return "class"
end

function L.Refresh()
    if not (page and page.drop) then return end
    local parts = Parts()
    page.parts = parts
    page.pick = Picked(parts)
    local shown = parts[page.pick]
    for i, flyout in ipairs(shown) do
        local button = page.slots[i] or Slot(page.content)
        page.slots[i] = button
        local col, row = (i - 1) % STRIDE, math.floor((i - 1) / STRIDE)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", page.drop, "BOTTOMLEFT", PAD + col * (SLOT + SPACE),
            -(GAP * 2 + row * (SLOT + SPACE)))
        local picture = Picture(flyout)
        if button.SetIconTexture then button:SetIconTexture(picture) else button.art:SetTexture(picture) end
        button.name:SetText(type(flyout.name) == "string" and flyout.name or "")
        button.flyout = flyout
        -- on this character's bars: in full color; not on them: grayed, as a button the game cannot use now
        local placed = P.Placed(flyout)
        local art = Art(button)
        if art and art.SetDesaturated then art:SetDesaturated(not placed) end
        if art then art:SetAlpha(placed and 1 or 0.6) end
        button:Show()
    end
    for i = #shown + 1, #page.slots do
        page.slots[i]:Hide()
        page.slots[i].flyout = nil
    end
    page.none:SetShown(#shown == 0)
    local rows = math.ceil(#shown / STRIDE)
    page.foot:ClearAllPoints()
    page.foot:SetPoint("TOPLEFT", page.drop, "BOTTOMLEFT", 0,
        -(GAP * 2 + (#shown == 0 and NONE_H or rows * (SLOT + SPACE) - SPACE)))
    if page.drop.GenerateMenu then page.drop:GenerateMenu() end
    if L.Fitted then L.Fitted() end
end

-- the drop down and the grid on a page, under `above`; what comes after hangs on the frame given back
function L.Build(content, above)
    page = { content = content, slots = {} }
    local drop = CreateFrame("DropdownButton", nil, content, "WowStyle1DropdownTemplate")
    drop:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -GAP * 2)
    drop:SetWidth(DROP_W)
    drop:SetupMenu(function(_, root)
        for _, key in ipairs(VIEWS) do
            local n = page.parts and #page.parts[key] or 0
            root:CreateRadio(("%s (%d)"):format(ViewName(key), n), function(pick) return page.pick == pick end,
                function(pick)
                    local mine = P.Mine()
                    if mine then mine.libraryView = pick end
                    L.Refresh()
                end, key)
        end
    end)
    page.drop = drop
    page.none = content:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    page.none:SetPoint("TOPLEFT", drop, "BOTTOMLEFT", 0, -GAP * 2)
    page.none:SetText(TEXT.none)
    page.foot = CreateFrame("Frame", nil, content)
    page.foot:SetSize(1, 1)
    L.page = page
    L.Refresh()
    -- kept up as flyouts are made, put on bars or taken off them
    ns.Flyouts.Watch(function(what)
        if what == "laid" and content:IsVisible() then L.Refresh() end
    end)
    return page.foot
end
