local _, ns = ...
-- luacheck: globals SlashCmdList
-- luacheck: read globals CreateFrame Settings GameTooltip StaticPopup_Show C_Timer C_Spell C_Item
-- luacheck: read globals UIParent

-- Automatic Flyouts page: one icon per kind to drag onto a bar, custom kinds below.
-- A custom kind ticks several kinds in a list to make one flyout of them all, narrowed by words its items must or
-- must not say and by items left out of it; what it would hold now is shown as it is put together.
local UI = {}
ns.AutoUI = UI
local Auto, Art = ns.Auto, ns.Art

local EDGE, GAP = 16, 8
-- how far apart the icons stand, in icons, so that their names fit under them
local APART = 1.9
-- the list of kinds to tick and the button beside it: the list's width, the button's height, its least
-- width and the room about its word; and the room a name takes under an icon
local DROP_W, LINE, BUTTON_FLOOR, CHROME, NAME_H = 220, 22, 70, 20, 16
-- the x on each of the player's own: its size, and how far past the icon's corner its middle stands
local CLOSE, CLOSE_OUT = 18, 2
-- the gear on each, at its other upper corner; the most letters a words box takes; how see-through one left out is
local GEAR, GEAR_FILE, WORDS, LEFT_OUT = 16, "Interface\\Buttons\\UI-OptionsButton", 80, 0.35
local TEXT = {
    title = "Automatic Flyouts",
    intro = "Each of these fills itself and keeps up as your bags and your spells change. Those of items hold the "
        .. "best first.",
    how = "Drag one onto an action bar. Or click it, then click a bar button.",
    fight = "Nothing on a bar changes in a fight: a flyout catches up when the fight ends.",
    slash = "The same from chat: /ff food, /ff drink and so on.",
    tip = "A flyout of the %s in your bags.",
    questTip = "A flyout of the quest items in your bags that you can use.",
    spellTip = "A flyout of the %s you know.",
    spells = "Portals and Teleports hold the ones you know.",
    -- the kinds whose contents are the game's own, always the same
    fixed = "The marker flyouts always hold all of the game's markers.",
    petTip = "A flyout of what is on your pet's action bar: its commands, its stances and its abilities.",
    professionsTip = "A flyout of your professions and what goes with them, such as Smelting or Disenchant.",
    hearthstonesTip = "A flyout of your Hearthstone and the toys you own that take its place.",
    healthpotionsTip = "A flyout of the potions in your bags that give health.",
    manapotionsTip = "A flyout of the potions in your bags that give mana.",
    markersTip = "A flyout of the eight target markers. Each sets its marker on your target, or takes it off again.",
    worldmarkersTip = "A flyout of the eight world markers, and one that clears them all. Each sets its marker on the "
        .. "ground, or takes it off again.",
    macro = "It sits on your bar as a macro named %s.",
    ownHead = "Make Your Own",
    ownIntro = "Tick the kinds one flyout should hold, then press Create. Words narrow it to the items you mean. "
        .. "Yours appear in the row below.",
    kinds = "Kinds",
    ticked = "In this order: %s",
    noneTicked = "Nothing is ticked yet.",
    say = "Must say",
    sayTip = "Only items whose name or tooltip holds these words go in, such as \"protection\" for your protection "
        .. "potions. With several, separated by commas, one of them is enough.",
    never = "Must not say",
    neverTip = "Items whose name or tooltip holds any of these words stay out. Separate several with commas.",
    holds = "Holds now",
    holdsNone = "Nothing in your bags fits.",
    leaveTip = "Click to leave it out of this flyout.",
    backTip = "Left out of this flyout. Click to put it back.",
    create = "Create",
    createTip = "Makes a flyout that holds every ticked kind, in the order ticked, each kind's best first.",
    save = "Save",
    saveTip = "Your flyout %s holds this from now on, where it is on your bars.",
    cancel = "Cancel",
    ownTip = "A flyout of your own: %s.",
    ownSay = "Only what says: %s",
    ownNever = "Nothing that says: %s",
    ownOut = "Left out by hand: %d",
    delete = "Right-click to change its icon or name. The gear changes what it holds, the x deletes it.",
    deleteTip = "Delete this flyout.",
    changeTip = "Change what this flyout holds.",
    askDelete = "Delete your flyout %s? Its macro goes with it.",
    ownNote = "Each of yours uses one of your general macros. Right-click one to change its icon or name; its gear "
        .. "changes what it holds and its x deletes it.",
}
UI.TEXT = TEXT

local panel
-- the kinds ticked for a flyout of the player's own, in the order they were ticked; the things left out of it by a
-- click, each by its key; and the one of the player's own being changed, if any
local order, outs, editing = {}, {}, nil

-- picks a kind's macro up, to be dropped on a bar
function UI.Pick(id)
    local ok, why = Auto.Pick(id)
    if not ok and why then ns.Warn(why) end
    return ok
end

-- the names of kinds, in the order given
local function PartNames(ids)
    local names = {}
    for _, id in ipairs(ids) do
        local part = Auto.Part(id)
        names[#names + 1] = part and part.name or id
    end
    return table.concat(names, ", ")
end

-- what a preset's tooltip says of it
local function Words(kind)
    if TEXT[kind.id .. "Tip"] then return TEXT[kind.id .. "Tip"] end
    if kind.quest then return TEXT.questTip end
    return kind.flyouts and TEXT.spellTip or TEXT.tip
end

local function ShowTip(self)
    local kind = self.kind
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(kind.name)
    if kind.own then
        GameTooltip:AddLine(TEXT.ownTip:format(PartNames(kind.parts)), 1, 1, 1, true)
        -- (narrowed: its words as typed, and how many things were left out of it)
        if kind.said then GameTooltip:AddLine(TEXT.ownSay:format(kind.said), 1, 1, 1, true) end
        if kind.nevered then GameTooltip:AddLine(TEXT.ownNever:format(kind.nevered), 1, 1, 1, true) end
        local left = 0
        for _ in pairs(kind.out or {}) do left = left + 1 end
        if left > 0 then GameTooltip:AddLine(TEXT.ownOut:format(left), 1, 1, 1, true) end
    else
        GameTooltip:AddLine(Words(kind):format(kind.name:lower()), 1, 1, 1, true)
    end
    GameTooltip:AddLine(TEXT.macro:format(Auto.Macro(kind.id) or kind.name), 1, 1, 1, true)
    if kind.own then GameTooltip:AddLine(TEXT.delete, 0.6, 0.6, 0.6, true) end
    GameTooltip:Show()
end
local function HideTip() GameTooltip:Hide() end

-- one of the player's own done away with, once it is said again that it is meant
function UI.AskDelete(kind)
    StaticPopup_Show("FALLENSFLYOUTS_CONFIRM", TEXT.askDelete:format(kind.name), nil, function()
        local ok, why = Auto.Unmix(kind.id)
        UI.Refresh()
        return ok, why
    end)
end

-- the icon and the name a button shows are its kind's
function UI.Dress(button, kind)
    button.kind = kind
    button.icon:SetTexture(kind.icon)
    button.label:SetText(kind.name)
end

-- an icon dressed as a flyout's own, with the kind's name under it; on the page, or on `parent`
function UI.Icon(kind, parent)
    local button = CreateFrame("Button", nil, parent or panel)
    button:SetSize(Art.ICON, Art.ICON)
    button.back = button:CreateTexture(nil, "BACKGROUND", nil, -1)
    button.back:SetAtlas(Art.NAMES.back)
    button.back:SetAllPoints()
    button.icon = button:CreateTexture(nil, "BACKGROUND")
    button.icon:SetAllPoints()
    Art.Dress(button, button.icon)
    button:SetNormalAtlas(Art.NAMES.frame)
    button:SetHighlightAtlas(Art.NAMES.frameOver)
    local frame, over = button:GetNormalTexture(), button:GetHighlightTexture()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT")
    frame:SetSize(Art.FRAME, Art.FRAME)
    over:ClearAllPoints()
    over:SetPoint("TOPLEFT")
    over:SetSize(Art.OVER_W, Art.OVER_H)
    button.label = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    button.label:SetPoint("TOP", button, "BOTTOM", 0, -GAP / 2)
    UI.Dress(button, kind)
    button:RegisterForDrag("LeftButton")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnDragStart", function(self) UI.Pick(self.kind.id) end)
    -- any is picked up with the left button; the right one gives one of the player's own its icon and name,
    -- as a flyout's are set from its bar button (its x deletes it)
    button:SetScript("OnClick", function(self, which)
        if which == "RightButton" then
            if self.kind.own and ns.Icon then ns.Icon.OpenKind(self.kind) end
            return
        end
        UI.Pick(self.kind.id)
    end)
    button:SetScript("OnEnter", ShowTip)
    button:SetScript("OnLeave", HideTip)
    return button
end

-- how wide a place each preset's icon takes in a row: as its name asks, and `step` at the least
function UI.Cells(kinds, step, holder)
    local probe, out = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall"), {}
    probe:Hide()
    for i, kind in ipairs(kinds) do
        probe:SetText(kind.name)
        out[i] = math.max(step, (probe:GetStringWidth() or 0) + GAP)
    end
    return out
end

local Gear
-- The game's close button on a custom kind: deletes it after a confirm.
local function Remove(button)
    local made, x = pcall(CreateFrame, "Button", nil, button, "UIPanelCloseButtonNoScripts")
    if not made or not x then x = CreateFrame("Button", nil, button, "UIPanelCloseButton") end
    x:SetSize(CLOSE, CLOSE)
    x:ClearAllPoints()
    x:SetPoint("CENTER", button, "TOPRIGHT", CLOSE_OUT, CLOSE_OUT)
    x:SetFrameLevel(button:GetFrameLevel() + 2)
    x:SetScript("OnClick", function() UI.AskDelete(button.kind) end)
    x:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(TEXT.deleteTip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    x:SetScript("OnLeave", HideTip)
    return x
end

-- The gear on a custom kind: takes it up to be changed.
function Gear(button)
    local gear = CreateFrame("Button", nil, button)
    gear:SetSize(GEAR, GEAR)
    gear:SetPoint("CENTER", button, "TOPLEFT", -CLOSE_OUT, CLOSE_OUT)
    gear:SetFrameLevel(button:GetFrameLevel() + 2)
    gear:SetNormalTexture(GEAR_FILE)
    gear:SetHighlightTexture(GEAR_FILE, "ADD")
    gear:SetScript("OnClick", function() UI.Change(button.kind) end)
    gear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(TEXT.changeTip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", HideTip)
    return gear
end

local function IsTicked(id)
    for _, have in ipairs(order) do
        if have == id then return true end
    end
    return false
end

-- a kind ticked, or its tick taken off
function UI.Tick(id)
    for i, have in ipairs(order) do
        if have == id then
            table.remove(order, i)
            return UI.Refresh()
        end
    end
    order[#order + 1] = id
    UI.Refresh()
end
function UI.Ticked() return order end

-- the list: every kind a flyout of the player's own can hold, each with a box to tick
function UI.Fill(_, root)
    for _, part in ipairs(Auto.Parts()) do
        if Auto.Fits(part) then root:CreateCheckbox(part.name, IsTicked, UI.Tick, part.id) end
    end
end

-- the words typed, as each box has them
local function Typed()
    return panel.say and panel.say:GetText() or "", panel.never and panel.never:GetText() or ""
end
-- nothing ticked, typed or left out, and none being changed
local function Clear()
    order, outs, editing = {}, {}, nil
    if panel.say then
        panel.say:SetText("")
        panel.never:SetText("")
    end
    if panel.drop.GenerateMenu then panel.drop:GenerateMenu() end
end

-- the ticked kinds, with the words typed and the things left out, become a flyout of the player's own (or the one
-- being changed holds them from now on), and the ticks are taken off
function UI.Create()
    local say, never = Typed()
    local kind, why
    if editing then
        kind, why = Auto.Remix(editing, order, say, never, outs)
    else
        kind, why = Auto.Mix(order, say, never, outs)
    end
    if not kind then
        if why then ns.Warn(why) end
        return nil
    end
    Clear()
    UI.Refresh()
    return kind
end
-- one of the player's own taken up to be changed: its kinds ticked, its words in the boxes, what it leaves out
function UI.Change(kind)
    if not (kind and kind.own) then return end
    Clear()
    editing = kind.id
    for i, id in ipairs(kind.parts) do order[i] = id end
    for key in pairs(kind.out or {}) do outs[#outs + 1] = key end
    table.sort(outs)
    panel.say:SetText(kind.said or "")
    panel.never:SetText(kind.nevered or "")
    if panel.drop.GenerateMenu then panel.drop:GenerateMenu() end
    UI.Refresh()
end
function UI.Cancel()
    Clear()
    UI.Refresh()
end
function UI.Changing() return editing end
-- a thing of what it would hold left out, or put back
function UI.Leave(key)
    for i, have in ipairs(outs) do
        if have == key then
            table.remove(outs, i)
            return UI.Refresh()
        end
    end
    outs[#outs + 1] = key
    UI.Refresh()
end

-- one of the things it would hold now: its picture, dressed as a flyout's icon; a click leaves it out or puts it back
local function Held(i)
    local button = panel.shows[i]
    if button then return button end
    button = CreateFrame("Button", nil, panel.content)
    button:SetSize(Art.ICON, Art.ICON)
    button.back = button:CreateTexture(nil, "BACKGROUND", nil, -1)
    button.back:SetAtlas(Art.NAMES.back)
    button.back:SetAllPoints()
    button.icon = button:CreateTexture(nil, "BACKGROUND")
    button.icon:SetAllPoints()
    Art.Dress(button, button.icon)
    button:SetNormalAtlas(Art.NAMES.frame)
    local frame = button:GetNormalTexture()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT")
    frame:SetSize(Art.FRAME, Art.FRAME)
    button:SetScript("OnClick", function(self) UI.Leave(self.key) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.entry.kind == "spell" then
            GameTooltip:SetSpellByID(self.entry.id)
        elseif GameTooltip.SetItemByID then
            GameTooltip:SetItemByID(self.entry.id)
        else
            GameTooltip:SetHyperlink("item:" .. self.entry.id)
        end
        GameTooltip:AddLine(self.left and TEXT.backTip or TEXT.leaveTip, 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", HideTip)
    panel.shows[i] = button
    return button
end
-- the picture of a thing of a flyout
local function Picture(entry)
    if entry.picture then return entry.picture end
    if entry.kind == "spell" then return C_Spell.GetSpellTexture(entry.id) end
    return C_Item.GetItemIconByID and C_Item.GetItemIconByID(entry.id) or nil
end

-- what the page holds is as tall as it is, down to its last line: the scroll goes that far
function UI.Fit()
    if panel.built then ns.OptionsFit(panel, panel.note) end
end

function UI.Refresh()
    if not panel.built then return end
    panel.ticked:SetText(#order > 0 and TEXT.ticked:format(PartNames(order)) or TEXT.noneTicked)
    panel.create:SetEnabled(#order > 0)
    panel.create:SetText(editing and TEXT.save or TEXT.create)
    panel.cancel:SetShown(editing ~= nil)
    local room = (panel.content:GetWidth() or 0) - EDGE * 2
    -- What it would hold now: the things its kinds and words let in, then those left out of it, seen through. A row
    -- too long for the page wraps; one row's room is kept whatever it holds, so that nothing under it jumps at a tick.
    local say, never = Typed()
    local entries, short, lefts = Auto.Preview(order, say, never, outs)
    local shown, across = 0, Art.ICON + GAP
    local from = panel.holdsFrom
    local span = math.max(across, room - from)
    local function Show(entry, left)
        shown = shown + 1
        local button = Held(shown)
        button.entry, button.key, button.left = entry, Auto.OutKey(entry), left
        button.icon:SetTexture(Picture(entry))
        button.icon:SetDesaturated(left)
        button:SetAlpha(left and LEFT_OUT or 1)
        local at = shown - 1
        local per = math.max(1, math.floor(span / across))
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", panel.holds, "TOPLEFT", from + (at % per) * across,
            GAP / 2 - math.floor(at / per) * (Art.ICON + GAP))
        button:Show()
    end
    for _, entry in ipairs(entries) do Show(entry, false) end
    for _, entry in ipairs(lefts or {}) do Show(entry, true) end
    for i = shown + 1, #panel.shows do panel.shows[i]:Hide() end
    panel.none:SetShown(#order > 0 and shown == 0)
    local per = math.max(1, math.floor(span / across))
    local lines = math.max(1, math.ceil(shown / per))
    panel.create:ClearAllPoints()
    panel.create:SetPoint("TOPLEFT", panel.holds, "BOTTOMLEFT", 0, -(GAP + lines * (Art.ICON + GAP) - LINE / 2))
    -- word on an item is owed: looked at again once it has had time to come
    if short and not panel.again and panel:IsVisible() then
        panel.again = true
        C_Timer.After(0.5, function()
            panel.again = nil
            if panel:IsVisible() then UI.Refresh() end
        end)
    end
    -- Each name gets a slot as wide as itself; a row too long for the page wraps.
    local own = Auto.Mixes()
    local step, row = Art.ICON * APART, Art.ICON + NAME_H + GAP * 3
    local x, rows = 0, 1
    for i, kind in ipairs(own) do
        local button = panel.own[i]
        if not button then
            button = UI.Icon(kind, panel.content)
            button.remove = Remove(button)
            button.change = Gear(button)
            panel.own[i] = button
        end
        UI.Dress(button, kind)
        local wide = math.max(step, (button.label:GetStringWidth() or 0) + GAP * 2)
        if x > 0 and room > 0 and x + wide > room then
            x, rows = 0, rows + 1
        end
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", panel.create, "BOTTOMLEFT", x + (wide - Art.ICON) / 2, -(GAP * 2 + (rows - 1) * row))
        x = x + wide
        button:Show()
    end
    for i = #own + 1, #panel.own do panel.own[i]:Hide() end
    -- the words under the row, under its last line
    panel.note:ClearAllPoints()
    panel.note:SetPoint("TOPLEFT", panel.create, "BOTTOMLEFT", 0, -(GAP * 2 + rows * row - GAP))
    panel.note:SetPoint("RIGHT", panel.content, "RIGHT", -EDGE, 0)
    UI.Fit()
end

function UI.Build()
    if panel.built then return end
    ns.Start()
    -- the page scrolls inside the game's window, as the addon's first page does: nothing is drawn outside
    local content = ns.OptionsScroller(panel)
    local function Line(text, font, above, gap)
        local line = content:CreateFontString(nil, "ARTWORK", font)
        if above then
            line:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -gap)
        else
            line:SetPoint("TOPLEFT", content, "TOPLEFT", EDGE, -EDGE)
        end
        line:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
        line:SetJustifyH("LEFT")
        line:SetText(text)
        return line
    end
    local head = ns.OptionsRule(Line(TEXT.title, "GameFontNormalLarge"))
    panel.top = head
    local shown, spells, fixed = Auto.Shown(), false, false
    for _, kind in ipairs(shown) do
        spells = spells or kind.flyouts ~= nil
        fixed = fixed or kind.fixed ~= nil
    end
    local words = TEXT.intro
    if spells then words = words .. " " .. TEXT.spells end
    if fixed then words = words .. " " .. TEXT.fixed end
    local intro = Line(words, "GameFontHighlight", head, GAP)
    local how = Line(TEXT.how, "GameFontHighlight", intro, GAP)
    panel.icons = {}
    -- a row too long for the page wraps
    local cells = UI.Cells(shown, Art.ICON * APART, content)
    local room, x, first = (content:GetWidth() or 0) - EDGE * 2, GAP, 1
    for i, kind in ipairs(shown) do
        local button = UI.Icon(kind, content)
        local on = i > 1 and (cells[i - 1] + cells[i]) / 2 or 0
        x = x + on
        if i == 1 then
            button:SetPoint("TOPLEFT", how, "BOTTOMLEFT", GAP, -GAP * 3)
        elseif room > 0 and x + (Art.ICON + cells[i]) / 2 > room then
            button:SetPoint("TOPLEFT", panel.icons[first], "BOTTOMLEFT", 0, -(NAME_H + GAP * 2))
            first, x = i, GAP
        else
            button:SetPoint("LEFT", panel.icons[i - 1], "LEFT", on, 0)
        end
        panel.icons[i] = button
    end
    local fight = content:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    fight:SetPoint("TOPLEFT", panel.icons[first], "BOTTOMLEFT", -GAP, -GAP * 5)
    fight:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
    fight:SetJustifyH("LEFT")
    fight:SetText(TEXT.fight)
    local slash = Line(TEXT.slash, "GameFontDisable", fight, GAP)

    -- the player's own: a list of kinds to tick, a button that makes a flyout of them, and their row
    local ownHead = ns.OptionsRule(Line(TEXT.ownHead, "GameFontNormalLarge", slash, GAP * 3))
    local ownIntro = Line(TEXT.ownIntro, "GameFontHighlight", ownHead, GAP)
    local drop = ns.List.Drop(content)
    drop:SetPoint("TOPLEFT", ownIntro, "BOTTOMLEFT", 0, -GAP * 2)
    drop:SetWidth(DROP_W)
    if drop.SetDefaultText then drop:SetDefaultText(TEXT.kinds) end
    drop:SetupMenu(UI.Fill)
    -- kinds to tick: no one choice before or after (ns.OptionsSteps)
    ns.OptionsSteps(drop, true)
    panel.drop = drop
    panel.ticked = Line("", "GameFontHighlight", drop, GAP)
    -- The words its things must say, and must not: a box each, their words in one column as wide as the longest of
    -- them and of the row under them. A change is seen at once in what it would hold.
    local probe, labels = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight"), 0
    probe:Hide()
    for _, says in ipairs({ TEXT.say, TEXT.never, TEXT.holds }) do
        probe:SetText(says)
        labels = math.max(labels, probe:GetStringWidth() or 0)
    end
    local function Box(says, tip, above, gap)
        local label = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -gap)
        label:SetText(says)
        local box = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
        box:SetAutoFocus(false)
        box:SetSize(DROP_W, LINE)
        box:SetMaxLetters(WORDS)
        box:SetPoint("LEFT", label, "LEFT", labels + GAP * 2, 0)
        box:SetScript("OnTextChanged", function() UI.Refresh() end)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        box:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        box:SetScript("OnLeave", HideTip)
        return label, box
    end
    local sayLabel, neverLabel
    sayLabel, panel.say = Box(TEXT.say, TEXT.sayTip, panel.ticked, GAP * 2)
    neverLabel, panel.never = Box(TEXT.never, TEXT.neverTip, sayLabel, GAP * 2)
    panel.sayLabel, panel.neverLabel = sayLabel, neverLabel
    -- what it would hold now, in a row from the boxes' left edge on
    panel.holds = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    panel.holds:SetPoint("TOPLEFT", neverLabel, "BOTTOMLEFT", 0, -GAP * 3)
    panel.holds:SetText(TEXT.holds)
    panel.holdsFrom = labels + GAP * 2
    panel.none = content:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    panel.none:SetPoint("LEFT", panel.holds, "LEFT", panel.holdsFrom, 0)
    panel.none:SetText(TEXT.holdsNone)
    panel.shows = {}
    local create = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    create:SetText(TEXT.create)
    -- (as wide as the longer of the two words it wears)
    local widest = create:GetTextWidth() or 0
    create:SetText(TEXT.save)
    widest = math.max(widest, create:GetTextWidth() or 0)
    create:SetText(TEXT.create)
    create:SetSize(math.max(BUTTON_FLOOR, widest + CHROME), LINE)
    create:SetPoint("TOPLEFT", panel.holds, "BOTTOMLEFT", 0, -(GAP + Art.ICON + GAP - LINE / 2))
    create:SetScript("OnClick", UI.Create)
    create:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local kind = editing and Auto.Kind(editing)
        GameTooltip:SetText(kind and TEXT.saveTip:format(kind.name) or TEXT.createTip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    create:SetScript("OnLeave", HideTip)
    panel.create = create
    local cancel = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    cancel:SetText(TEXT.cancel)
    cancel:SetSize(math.max(BUTTON_FLOOR, (cancel:GetTextWidth() or 0) + CHROME), LINE)
    cancel:SetPoint("LEFT", create, "RIGHT", GAP, 0)
    cancel:SetScript("OnClick", UI.Cancel)
    cancel:Hide()
    panel.cancel = cancel
    panel.own = {}
    -- under the row, whether or not it holds any yet
    local note = content:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    note:SetPoint("TOPLEFT", panel.create, "BOTTOMLEFT", 0, -(GAP * 2 + Art.ICON + NAME_H + GAP * 2))
    note:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
    note:SetJustifyH("LEFT")
    note:SetText(TEXT.ownNote)
    panel.note = note
    panel.built = true
    UI.Refresh()
end

panel = CreateFrame("Frame")
panel:Hide()
panel.name = TEXT.title
panel:SetScript("OnShow", function()
    UI.Build()
    UI.Refresh()
    -- measured once the game has placed the page in its window
    C_Timer.After(0, UI.Fit)
    if ns.OptionsPageShown then ns.OptionsPageShown(panel) end
end)
panel:SetScript("OnHide", function()
    if ns.OptionsPageHidden then ns.OptionsPageHidden() end
end)
UI.panel = panel

-- The pages under the addon's, after General: Your Flyouts (Options/Library.lua), this one, Keybindings and the
-- Controller page (Options/Arrange.lua), then Profiles (Options/Profiles.lua), Backups (Options/Backups.lua), the
-- FAQ (Options/FAQ.lua) and Feedback (Options/Profiles.lua)
if ns.LibraryUI and ns.LibraryUI.Register then ns.LibraryUI.Register() end
if Settings and Settings.RegisterCanvasLayoutSubcategory and ns.OptionsCategory then
    UI.category = Settings.RegisterCanvasLayoutSubcategory(ns.OptionsCategory, panel, TEXT.title)
end
if ns.KeysUI then ns.KeysUI.Register() end
if ns.ControllerUI then ns.ControllerUI.Register() end
if ns.ProfileUI and ns.ProfileUI.RegisterProfiles then ns.ProfileUI.RegisterProfiles() end
if ns.BackupsUI then ns.BackupsUI.Register() end
if ns.FAQUI then ns.FAQUI.Register() end
if ns.FeedbackUI then ns.FeedbackUI.Register() end

-- /ff food and the like: the kind's macro on the cursor; anything else is the settings as before
local open = SlashCmdList.FALLENSFLYOUTS
SlashCmdList.FALLENSFLYOUTS = function(msg)
    local id = type(msg) == "string" and msg:lower():match("^%s*(%a+)%s*$")
    if id and Auto.Kind(id) and Auto.Fits(Auto.Kind(id)) then return UI.Pick(id) end
    if open then return open(msg) end
end
