local _, ns = ...
-- luacheck: globals SlashCmdList
-- luacheck: read globals CreateFrame Settings GameTooltip StaticPopup_Show C_Timer
-- luacheck: read globals UIParent

-- Automatic Flyouts page: one icon per kind to drag onto a bar, custom kinds below.
-- A custom kind ticks several kinds in a list to make one flyout of them all.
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
    markersTip = "A flyout of the eight target markers. Each sets its marker on your target, or takes it off again.",
    worldmarkersTip = "A flyout of the eight world markers, and one that clears them all. Each sets its marker on the "
        .. "ground, or takes it off again.",
    macro = "It sits on your bar as a macro named %s.",
    ownHead = "Make Your Own",
    ownIntro = "Tick the kinds one flyout should hold, then press Create. Yours appear in the row below.",
    kinds = "Kinds",
    ticked = "In this order: %s",
    noneTicked = "Nothing is ticked yet.",
    create = "Create",
    createTip = "Makes a flyout that holds every ticked kind, in the order ticked, each kind's best first.",
    ownTip = "A flyout of your own: %s.",
    delete = "Right-click to change its icon or name. The x deletes it.",
    deleteTip = "Delete this flyout.",
    askDelete = "Delete your flyout %s? Its macro goes with it.",
    ownNote = "Each of yours uses one of your general macros. Right-click one to change its icon or name; its x "
        .. "deletes it.",
}
UI.TEXT = TEXT

local panel
-- the kinds ticked for a flyout of the player's own, in the order they were ticked
local order = {}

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

-- the ticked kinds become a flyout of the player's own, and the ticks are taken off
function UI.Create()
    local kind, why = Auto.Mix(order)
    if not kind then
        if why then ns.Warn(why) end
        return nil
    end
    order = {}
    if panel.drop.GenerateMenu then panel.drop:GenerateMenu() end
    UI.Refresh()
    return kind
end

-- what the page holds is as tall as it is, down to its last line: the scroll goes that far
function UI.Fit()
    if panel.built then ns.OptionsFit(panel, panel.note) end
end

function UI.Refresh()
    if not panel.built then return end
    panel.ticked:SetText(#order > 0 and TEXT.ticked:format(PartNames(order)) or TEXT.noneTicked)
    panel.create:SetEnabled(#order > 0)
    -- Each name gets a slot as wide as itself; a row too long for the page wraps.
    local own = Auto.Mixes()
    local step, row = Art.ICON * APART, Art.ICON + NAME_H + GAP * 3
    local room = (panel.content:GetWidth() or 0) - EDGE * 2
    local x, rows = 0, 1
    for i, kind in ipairs(own) do
        local button = panel.own[i]
        if not button then
            button = UI.Icon(kind, panel.content)
            button.remove = Remove(button)
            panel.own[i] = button
        end
        UI.Dress(button, kind)
        local wide = math.max(step, (button.label:GetStringWidth() or 0) + GAP * 2)
        if x > 0 and room > 0 and x + wide > room then
            x, rows = 0, rows + 1
        end
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", panel.ticked, "BOTTOMLEFT", x + (wide - Art.ICON) / 2, -(GAP * 2 + (rows - 1) * row))
        x = x + wide
        button:Show()
    end
    for i = #own + 1, #panel.own do panel.own[i]:Hide() end
    -- the words under the row, under its last line
    panel.note:ClearAllPoints()
    panel.note:SetPoint("TOPLEFT", panel.ticked, "BOTTOMLEFT", 0, -(GAP * 2 + rows * row - GAP))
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
    local create = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    create:SetText(TEXT.create)
    create:SetSize(math.max(BUTTON_FLOOR, (create:GetTextWidth() or 0) + CHROME), LINE)
    create:SetPoint("LEFT", drop, "RIGHT", GAP, 0)
    create:SetScript("OnClick", UI.Create)
    create:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(TEXT.createTip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    create:SetScript("OnLeave", HideTip)
    panel.create = create
    panel.ticked = Line("", "GameFontHighlight", drop, GAP)
    panel.own = {}
    -- under the row, whether or not it holds any yet
    local note = content:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    note:SetPoint("TOPLEFT", panel.ticked, "BOTTOMLEFT", 0, -(GAP * 2 + Art.ICON + NAME_H + GAP * 2))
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
