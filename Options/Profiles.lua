local _, ns = ...
-- luacheck: globals SLASH_FALLENSFLYOUTS1 SLASH_FALLENSFLYOUTS2 SlashCmdList StaticPopupDialogs
-- luacheck: globals FallensFlyouts_OnAddonCompartmentClick
-- luacheck: read globals CreateFrame Settings StaticPopup_Show InCombatLockdown C_Timer
-- luacheck: read globals OKAY CANCEL YES NO GameTooltip SettingsPanel SmartNavigation
-- luacheck: read globals MenuInputContext hooksecurefunc SmartNavigation_AddJumpNavigationOverride
-- luacheck: read globals SMART_NAV_INPUT_DIRECTION
-- luacheck: read globals SmartNavigation_MarkFrameIgnored SmartNavigation_ClearIgnoreStatus ScrollUtil
-- luacheck: read globals GetBuildInfo GetLocale GetPhysicalScreenSize UnitClass UnitLevel C_GamePad C_AddOns
-- luacheck: read globals date UIParent CLOSE
-- luacheck: read globals MinimalSliderWithSteppersMixin CreateMinimalSliderFormatter

-- Options pages: the home page, then General, Your Flyouts, Controller, Profiles and Feedback.
-- /ff and /flyouts open General.
local P = ns.Profiles
local UI = {}
ns.ProfileUI = UI

local TITLE = "Fallen's Flyouts"
local EDGE, GAP, LINE = 16, 8, 22
-- the scroll bar: the room kept for it at the page's right, how far it stands from what scrolls and
-- from the page's top and bottom; and how far a turn of the wheel goes where the game's bar is missing
local BAR_ROOM, BAR_GAP, BAR_INSET, WHEEL = 24, 8, 4, 30
-- how far down the General page its reset button stands
local RESET_DOWN = 5
-- floors: each grows to the text it holds
local DROP_FLOOR, BUTTON_FLOOR, CHROME = 200, 70, 40

local TEXT = {
    general = "General",
    -- A profile holds the settings for every flyout, and no flyouts.
    profiles = "Profiles",
    intro = "A profile is a set of the settings on the General and Controller pages. Each character uses one. "
        .. "Flyouts are not in profiles: they are on the Your Flyouts page.",
    own = "%s (this character)",
    class = "%s (this class)",
    all = "%s (every character)",
    onlyMe = "Only this character uses it.",
    users = "Used by %s.",
    askNew = "Name the new profile. Its settings start as shipped.",
    askCopy = "Name the new profile. It starts with this one's settings.",
    askRename = "A new name for the profile %s.",
    askDelete = "Delete the profile %s? Characters on it go back to their own.",
    askReset = "Put every setting of the profile %s back as shipped?",
    askCopyFrom = "Replace the settings of %s with those of %s?",
    -- the button over the General page
    resetAll = "Reset All Settings",
    resetAllTip = "Puts every setting back to its default. Your flyouts stay.",
    askResetAll = "Reset every setting to its default?\n\nYour flyouts stay, with their own settings and keybinds.",
    askResetShared = "\n\nThe profile %s is also used by %s.",
    -- /ff lock, /ff unlock
    lockedNow = "Flyouts are locked. Dragging onto them changes nothing until you type /ff unlock.",
    unlockedNow = "Flyouts are unlocked.",
    unlockedBut = "Flyouts are unlocked, except the ones locked in their own settings.",
    noOthers = "There is no other profile to copy from.",
    -- the home page: what a flyout is made and kept with, and where the rest is
    homeIntro = "General holds the settings for every flyout. Your Flyouts lists each flyout you have made, to put "
        .. "on a bar from there. Automatic Flyouts fill themselves from your bags. Keybindings sets the keys that pick "
        .. "the icons of an open flyout.",
    fight = "The options open out of a fight.",
    sizeHead = "Size and background",
    size = "Flyout size",
    sizeNote = "100% is the size of the game's own flyouts.",
    count = "Item count size",
    countTip = "How large the number on an item's icon is, the one that says how many you have. Raise it if the "
        .. "numbers are hard to read.",
    match = "Match Base Icon Size",
    matchTip = "Makes a flyout's icons as large as the icon of the bar button it opens from.",
    back = "Show the flyout background",
    backTip = "The game's flyout background behind the icons, and the one behind a ring of icons. Off, the icons "
        .. "stand on their own.",
    alpha = "Background opacity",
    -- the window a right-click on a flyout's bar button opens (UI/Icon.lua, I.Opacity)
    window = "Right-click window opacity",
    windowTip = "How solid the black behind a flyout's window is: the one with its icon, name, and own settings.",
    percent = "%d%%",
}
-- Sliders: the game's MinimalSliderWithSteppersTemplate; ends and step in percent, label room, width.
local SIZE_LOW, SIZE_HIGH, SIZE_STEP = 50, 200, 5
local ALPHA_LOW, ALPHA_HIGH, ALPHA_STEP = 0, 100, 5
-- the right-click window's opacity goes no lower than half: below that its words are lost over the world
local WINDOW_LOW = 50
local NAME_W, SLIDER_W = 170, 250
UI.TEXT = TEXT
-- how far in from the background's box its opacity slider's name stands, under it
local ALPHA_IN = 4

local panel, category, home, profiles
-- the size the slider has come to, in percent, while the flyouts are not yet laid out at it (UI.SetSize)
local sizeTo, sizeTurn = nil, 0

local Warn = ns.Warn

-- a name popup's box, under whichever name this client gives it
local function Box(dialog)
    if dialog.GetEditBox then return dialog:GetEditBox() end
    local name = dialog.GetName and dialog:GetName()
    return dialog.EditBox or dialog.editBox or (name and _G[name .. "EditBox"])
end

-- a refused name keeps the box open
local function Named(dialog, data)
    local box = Box(dialog)
    local name, why = data.run(box and box:GetText())
    if name then return false end
    Warn(why)
    return true
end

StaticPopupDialogs.FALLENSFLYOUTS_NAME = {
    text = "%s",
    button1 = OKAY,
    button2 = CANCEL,
    hasEditBox = 1,
    maxLetters = 32,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
    preferredIndex = 3,
    OnShow = function(self, data)
        local box = Box(self)
        if not box then return end
        box:SetText(data and data.start or "")
        box:HighlightText()
    end,
    OnAccept = Named,
    EditBoxOnEnterPressed = function(self, data)
        local dialog = self:GetParent()
        if not Named(dialog, data) then dialog:Hide() end
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
}

StaticPopupDialogs.FALLENSFLYOUTS_CONFIRM = {
    text = "%s",
    button1 = YES,
    button2 = NO,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
    preferredIndex = 3,
    OnAccept = function(_, data)
        local ok, why = data()
        if ok == false then Warn(why) end
    end,
}

-- Every setting of the profile in use as shipped, asked first; whoever else is on it is named.
function UI.ResetAll()
    if P.Busy() then return Warn(ns.Flyouts.TEXT.fight) end
    local me, others = P.Me(), {}
    for _, name in ipairs(P.ProfileUsers(P.Profile())) do
        if not (me and name == me.name) then others[#others + 1] = name end
    end
    local text = TEXT.askResetAll
    if #others > 0 then text = text .. TEXT.askResetShared:format(P.Profile(), table.concat(others, ", ")) end
    ns.OptionsConfirm(text, function()
        -- (a size the slider has just come to is not laid out after it)
        sizeTo = nil
        return P.ResetProfile()
    end)
end

local function AskName(text, start, run)
    StaticPopup_Show("FALLENSFLYOUTS_NAME", text, nil, { start = start, run = run })
end

local function Confirm(text, run)
    StaticPopup_Show("FALLENSFLYOUTS_CONFIRM", text, nil, run)
end
ns.OptionsConfirm = Confirm

function UI.Label(entry)
    if entry.kind == "own" then return TEXT.own:format(entry.name) end
    if entry.kind == "class" then return TEXT.class:format(entry.name) end
    if entry.kind == "all" then return TEXT.all:format(entry.name) end
    return entry.name
end

local function IsOn(name) return name == P.Profile() end

function UI.Pick(name)
    local ok, why = P.UseProfile(name)
    if not ok then Warn(why) end
end

-- the rows: every character's three, then the rest
function UI.Fill(_, root)
    for _, entry in ipairs(P.ProfileNames()) do
        root:CreateRadio(UI.Label(entry), IsOn, UI.Pick, entry.name)
    end
end

-- every made profile but the one in use
local function Others()
    local out = {}
    for _, entry in ipairs(P.ProfileNames()) do
        if entry.made and entry.name ~= P.Profile() then out[#out + 1] = entry end
    end
    return out
end

local function CopyFromMenu(owner)
    local others = Others()
    if #others == 0 then return Warn(TEXT.noOthers) end
    local choices = {}
    for i, entry in ipairs(others) do
        choices[i] = { UI.Label(entry), function()
            Confirm(TEXT.askCopyFrom:format(P.Profile(), entry.name),
                function() return P.CopyProfileFrom(entry.name) end)
        end }
    end
    ns.List.Buttons(owner, choices)
end

local BUTTONS = {
    { key = "new", label = "New", tip = "A new profile for this character, every setting as shipped.",
        run = function() AskName(TEXT.askNew, "", function(text) return P.NewProfile(text, false) end) end },
    { key = "copy", label = "Copy", tip = "A new profile that starts with this one's settings.",
        run = function() AskName(TEXT.askCopy, "", function(text) return P.NewProfile(text, true) end) end },
    { key = "from", label = "Copy From", tip = "Replaces this profile's settings with another profile's.",
        run = CopyFromMenu },
    { key = "rename", label = "Rename", tip = "Renames the profile in use.",
        run = function()
            local old = P.Profile()
            AskName(TEXT.askRename:format(old), old, function(text) return P.RenameProfile(old, text) end)
        end },
    { key = "delete", label = "Delete",
        tip = "Deletes the profile in use. Characters on it go back to their own.",
        run = function()
            local old = P.Profile()
            Confirm(TEXT.askDelete:format(old), function() return P.DeleteProfile(old) end)
        end },
    { key = "reset", label = "Reset", tip = "Puts every setting of the profile in use back as shipped.",
        run = function() Confirm(TEXT.askReset:format(P.Profile()), function() return P.ResetProfile() end) end },
}

local function ShowTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.label)
    GameTooltip:AddLine(self.tip, 1, 1, 1, true)
    GameTooltip:Show()
end

local function HideTip() GameTooltip:Hide() end

-- wide enough for the longest row
local function DropWidth()
    local widest = 0
    for _, entry in ipairs(P.ProfileNames()) do
        profiles.measure:SetText(UI.Label(entry))
        widest = math.max(widest, profiles.measure:GetStringWidth() or 0)
    end
    return math.max(DROP_FLOOR, widest + CHROME)
end

-- how long the size's slider rests before the flyouts are laid out at it (UI.SetSize)
local SIZE_REST = 0.2

function UI.Refresh()
    -- the Profiles page: the one in use, who else is on it, and what may be done with it
    if profiles and profiles.built then
        local active = P.Profile()
        profiles.dropdown:SetWidth(DropWidth())
        profiles.dropdown:GenerateMenu()
        local users = P.ProfileUsers(active)
        if #users > 1 then
            profiles.users:SetText(TEXT.users:format(table.concat(users, ", ")))
        else
            profiles.users:SetText(TEXT.onlyMe)
        end
        profiles.rename:SetEnabled(P.ProfileKind(active) == nil)
        profiles.delete:SetEnabled(active ~= P.Own())
    end
    if not (panel and panel.built) then return end
    -- the size and the background belong to the profile in use
    local F = ns.Flyouts
    -- (a size the slider has come to and the flyouts are not yet laid out at stays on the slider)
    local percent = sizeTo or math.floor(F.Size() * 100 + 0.5)
    panel.syncing = true
    panel.slider:SetValue(percent)
    panel.count:SetValue(math.floor(F.CountSize() * 100 + 0.5))
    panel.opacity:SetValue(math.floor(F.BackAlpha() * 100 + 0.5))
    panel.syncing = nil
    panel.back:SetChecked(F.Back())
    -- opacity only while the background is shown; what is under it moves up
    local shown = F.Back()
    panel.opacity:SetShown(shown)
    panel.alphaLabel:SetShown(shown)
    panel.foot:ClearAllPoints()
    if shown then
        panel.foot:SetPoint("TOPLEFT", panel.alphaLabel, "BOTTOMLEFT", 0, -GAP)
    else
        panel.foot:SetPoint("TOPLEFT", panel.back, "BOTTOMLEFT", ALPHA_IN, -GAP)
    end
    if ns.Icon and ns.Icon.Opacity then
        panel.syncing = true
        panel.window:SetValue(math.floor(ns.Icon.Opacity() * 100 + 0.5))
        panel.syncing = nil
    end
    ns.Arrange.Refresh()
    UI.Fit()
end

-- What a page holds is as tall as it is, down to its lowest control: the scroll goes that far.
local function Fit(page, last)
    local content = page.content
    if not (content and last) then return end
    local top, bottom = content:GetTop(), last:GetBottom()
    if not (top and bottom) then return end
    content:SetHeight(math.max(1, top - bottom + EDGE))
    if page.scroll.UpdateScrollChildRect then page.scroll:UpdateScrollChildRect() end
end
ns.OptionsFit = Fit
function UI.Fit()
    -- (its rows first: a wrapped line's height is known only once the page has its width)
    if panel.arrange then ns.Arrange.LayGeneral() end
    Fit(panel, panel.arrange and panel.arrange.pageEnd)
end

-- A page scrolls inside the game's window (this one, and any other of the addon's): what it holds can
-- be taller than the window, and nothing of it is drawn outside. The game's own slim scroll bar, there
-- only when there is somewhere to scroll to; a controller's cursor scrolls the frame by itself.
local function Scroller(page)
    local scroll = CreateFrame("ScrollFrame", nil, page)
    scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -BAR_ROOM, 0)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(math.max(1, scroll:GetWidth() or 1), 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(_, width) content:SetWidth(math.max(1, width or 1)) end)
    if ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar then
        local bar = CreateFrame("EventFrame", nil, page, "MinimalScrollBar")
        bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", BAR_GAP, -BAR_INSET)
        bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", BAR_GAP, BAR_INSET)
        ScrollUtil.InitScrollFrameWithScrollBar(scroll, bar)
        bar:SetHideIfUnscrollable(true)
        page.bar = bar
    else
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, turn)
            local to = self:GetVerticalScroll() - turn * WHEEL
            self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), to)))
        end)
    end
    page.scroll, page.content = scroll, content
    return content
end
ns.OptionsScroller = Scroller

-- Size from the slider in percent: shown at once, laid out after SIZE_REST of rest or when hidden.
-- `now`: lay out at once. A size relays every flyout, so drag steps never do.
function UI.SizeNow()
    local percent = sizeTo
    sizeTo = nil
    if not percent then return end
    local ok, why = ns.Flyouts.SetSize(percent / 100)
    if not ok then Warn(why) end
    UI.Refresh()
end
function UI.SetSize(percent, now)
    if panel.syncing then return end
    sizeTo = math.max(SIZE_LOW, math.min(SIZE_HIGH, math.floor(percent / SIZE_STEP + 0.5) * SIZE_STEP))
    sizeTurn = sizeTurn + 1
    if now then return UI.SizeNow() end
    local turn = sizeTurn
    C_Timer.After(SIZE_REST, function()
        if turn == sizeTurn then UI.SizeNow() end
    end)
end

-- The size of the items' numbers from its slider, in percent: the numbers alone are drawn anew.
function UI.SetCount(percent)
    if panel.syncing then return end
    percent = math.max(SIZE_LOW, math.min(SIZE_HIGH, math.floor(percent / SIZE_STEP + 0.5) * SIZE_STEP))
    local ok, why = ns.Flyouts.SetCountSize(percent / 100)
    if not ok then Warn(why) end
    ns.Arrange.CountRefresh()
end

-- The background's opacity from its slider, in percent: drawn on the flyouts as they stand (F.SetBackAlpha), so
-- nothing is laid out and nothing else on the page is drawn anew for a step of it.
function UI.SetOpacity(percent)
    if panel.syncing then return end
    percent = math.max(ALPHA_LOW, math.min(ALPHA_HIGH, math.floor(percent / ALPHA_STEP + 0.5) * ALPHA_STEP))
    local ok, why = ns.Flyouts.SetBackAlpha(percent / 100)
    if not ok then Warn(why) end
end

-- The right-click window's opacity from its slider, in percent: drawn on that window alone, so nothing else on the
-- page is drawn anew for a step of it.
function UI.SetWindow(percent)
    if panel.syncing or not (ns.Icon and ns.Icon.SetOpacity) then return end
    percent = math.max(WINDOW_LOW, math.min(ALPHA_HIGH, math.floor(percent / ALPHA_STEP + 0.5) * ALPHA_STEP))
    ns.Icon.SetOpacity(percent / 100)
end

-- the background shown or not, from its check box
function UI.SetBack(on)
    local ok, why = ns.Flyouts.SetBack(on)
    if not ok then Warn(why) end
    UI.Refresh()
end

-- Headings are the only gold on a page, with the game's divider under them; row text is white.
-- The divider art is the one that sets the default binds apart (Options/Arrange.lua).
local RULE_ART, RULE_FILE = "Options_HorizontalDivider", "Interface/Common/UI-TooltipDivider-Transparent"
local RULE_H, RULE_DOWN = 2, 4
function ns.OptionsRule(head)
    local parent = head:GetParent()
    local rule = parent:CreateTexture(nil, "ARTWORK")
    if ns.Art.Known(RULE_ART) then rule:SetAtlas(RULE_ART) else rule:SetTexture(RULE_FILE) end
    rule:SetHeight(RULE_H)
    rule:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -RULE_DOWN)
    rule:SetPoint("RIGHT", parent, "RIGHT", -EDGE, 0)
    head.rule = rule
    return head
end
-- Drop downs get step arrows: the game refuses addon menus gamepad focus (SetPreferredGamepadInteractTarget).
-- Under the controller the cursor goes to the arrows (`menuOnly` ones are skipped); room per arrow:
ns.OPTIONS_STEP_ROOM = 15
local STEP_GAP = 4
local stepped = {}
function ns.OptionsTurn(drop, way)
    if not (drop and drop:IsEnabled()) then return end
    if drop.GenerateMenu then drop:GenerateMenu() end
    local menu = drop.GetMenuDescription and drop:GetMenuDescription()
    if not (menu and menu.EnumerateElementDescriptions) then return end
    local radios, at = {}, nil
    for _, choice in menu:EnumerateElementDescriptions() do
        if choice.IsRadio and choice:IsRadio() and choice:CanSelect() then
            radios[#radios + 1] = choice
            if not at and choice:IsSelected() then at = #radios end
        end
    end
    if #radios == 0 then return end
    local to = at and ((at - 1 + way) % #radios + 1) or (way > 0 and 1 or #radios)
    drop:Pick(radios[to], MenuInputContext and MenuInputContext.MouseWheel or nil)
end
function ns.OptionsSteps(drop, menuOnly)
    stepped[#stepped + 1] = drop
    if menuOnly then
        drop.menuOnly = true
        return drop
    end
    local parent = drop:GetParent()
    local function Arrow(atlas, w, h, way)
        local arrow = CreateFrame("Button", nil, parent)
        arrow:SetSize(w, h)
        arrow:EnableMouse(true)
        local art = arrow:CreateTexture(nil, "BACKGROUND")
        art:SetAllPoints()
        if ns.Art.Known(atlas) then art:SetAtlas(atlas) end
        arrow.art = art
        arrow:SetScript("OnClick", function() ns.OptionsTurn(drop, way) end)
        return arrow
    end
    drop.back = Arrow("Minimal_SliderBar_Button_Left", 11, 19, -1)
    drop.back:SetPoint("RIGHT", drop, "LEFT", -STEP_GAP, 0)
    drop.forward = Arrow("Minimal_SliderBar_Button_Right", 9, 18, 1)
    drop.forward:SetPoint("LEFT", drop, "RIGHT", STEP_GAP, 0)
    -- out of use, its arrows too
    hooksecurefunc(drop, "SetEnabled", function(_, on)
        drop.back:SetEnabled(on)
        drop.forward:SetEnabled(on)
        drop.back:SetAlpha(on and 1 or 0.5)
        drop.forward:SetAlpha(on and 1 or 0.5)
    end)
    -- hidden with it: the arrows sit on its parent, so a drop down hidden while its option is off would leave them
    local function Follow()
        local shown = drop:IsShown()
        drop.back:SetShown(shown)
        drop.forward:SetShown(shown)
    end
    hooksecurefunc(drop, "SetShown", Follow)
    hooksecurefunc(drop, "Show", Follow)
    hooksecurefunc(drop, "Hide", Follow)
    Follow()
    return drop
end
-- under the controller the drop downs take no press (their arrows do); with the mouse they do as ever
function ns.OptionsPadDrops()
    local F = ns.Flyouts
    local pad = F and F.PadInUse and F.PadInUse() and true or false
    for _, drop in ipairs(stepped) do drop:EnableMouse(not pad) end
end

-- a check box's words in white, at their own size
function ns.OptionsWhite(label)
    if label and label.SetFontObject then label:SetFontObject("GameFontHighlightSmall") end
    return label
end

-- The game's slider with its steppers, its value at its right (in percent, or as `say` puts it); `run` is told
-- each value it is moved to. A row: its name, then the slider.
local function Slider(content, name, low, high, step, run, say)
    local label = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetText(name)
    local slider = CreateFrame("Frame", nil, content, "MinimalSliderWithSteppersTemplate")
    slider:SetWidth(SLIDER_W)
    slider:SetPoint("LEFT", label, "LEFT", NAME_W, 0)
    local right = MinimalSliderWithSteppersMixin.Label.Right
    slider:Init(low, low, high, (high - low) / step, {
        [right] = CreateMinimalSliderFormatter(right, say or function(value) return TEXT.percent:format(value) end),
    })
    slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value) run(value) end,
        slider)
    slider.label = label
    -- (its value in white too)
    if slider.RightText and slider.RightText.SetFontObject then slider.RightText:SetFontObject("GameFontHighlight") end
    return slider, label
end
ns.OptionsSlider = Slider

-- a button of a page: its words, its tip and what a click does (spec), kept on the page by its key
local function Make(page, content, spec)
    local button = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    button:SetText(spec.label)
    button:SetSize(math.max(BUTTON_FLOOR, (button:GetTextWidth() or 0) + CHROME / 2), LINE)
    button.label, button.tip = spec.label, spec.tip
    button:SetScript("OnClick", spec.run)
    button:SetScript("OnEnter", ShowTip)
    button:SetScript("OnLeave", HideTip)
    page[spec.key] = button
    return button
end

-- a profile changed: both pages follow, told once however many of them are built
local listening = false
local function Listen()
    if listening then return end
    listening = true
    P.OnChange(UI.Refresh)
end

-- The Profiles page: the profile this character is on, who else is on it, and making, copying, renaming, deleting
-- and resetting one.
function UI.BuildProfiles()
    if profiles.built then return end
    ns.Start()
    local content = Scroller(profiles)
    local head = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    head:SetPoint("TOPLEFT", content, "TOPLEFT", EDGE, -EDGE)
    head:SetText(TEXT.profiles)
    ns.OptionsRule(head)
    local intro = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    intro:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -GAP)
    intro:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
    intro:SetJustifyH("LEFT")
    intro:SetText(TEXT.intro)
    profiles.head, profiles.intro = head, intro
    profiles.measure = profiles:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    profiles.measure:Hide()

    local dropdown = ns.List.Drop(content)
    dropdown:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", ns.OPTIONS_STEP_ROOM, -GAP * 2)
    dropdown:SetWidth(DropWidth())
    dropdown:SetupMenu(UI.Fill)
    ns.OptionsSteps(dropdown)
    profiles.dropdown = dropdown

    local users = content:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    users:SetPoint("TOPLEFT", dropdown, "BOTTOMLEFT", 0, -GAP)
    users:SetJustifyH("LEFT")
    profiles.users = users

    local last
    for _, spec in ipairs(BUTTONS) do
        local button = Make(profiles, content, spec)
        if last then
            button:SetPoint("LEFT", last, "RIGHT", GAP / 2, 0)
        else
            button:SetPoint("TOPLEFT", users, "BOTTOMLEFT", 0, -GAP * 2)
        end
        last = button
    end
    profiles.built = true
    Listen()
end
-- it scrolls as far as its row of buttons
function UI.FitProfiles() Fit(profiles, profiles.new) end

function UI.Build()
    if panel.built then return end
    ns.Start()
    -- everything the page holds hangs on this, and scrolls with it
    local content = Scroller(panel)
    -- at its top, the page's first line and how a flyout opens; then what each click on its bar button does
    -- (Options/Arrange.lua)
    -- (over what scrolls, level with the search box at the other end: Options/Search.lua)
    Make(panel, panel, { key = "resetAll", label = TEXT.resetAll, tip = TEXT.resetAllTip, run = UI.ResetAll })
    panel.resetAll:SetPoint("TOPLEFT", panel, "TOPLEFT", EDGE, -RESET_DOWN)
    local each = ns.Arrange.BuildEach(panel, content)
    local styled = ns.Arrange.BuildStyle(panel, content, each)
    local clicks = ns.Arrange.BuildClicks(panel, content, styled)
    local sizeHead = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    sizeHead:SetPoint("TOPLEFT", clicks, "BOTTOMLEFT", 0, -GAP * 2.5)
    sizeHead:SetText(TEXT.sizeHead)
    ns.OptionsRule(sizeHead)
    -- the size, and beside it a button for the bar's own icon size
    local sizeLabel
    panel.slider, sizeLabel = Slider(content, TEXT.size, SIZE_LOW, SIZE_HIGH, SIZE_STEP, UI.SetSize)
    local match = Make(panel, content, { key = "match", label = TEXT.match, tip = TEXT.matchTip,
        run = function() UI.SetSize(ns.Flyouts.BarSize() * 100, true) end })
    match:SetPoint("LEFT", panel.slider, "RIGHT", GAP * 5, 0)
    local sizeNote = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    sizeNote:SetText(TEXT.sizeNote)
    local countLabel
    panel.count, countLabel = Slider(content, TEXT.count, SIZE_LOW, SIZE_HIGH, SIZE_STEP, UI.SetCount)
    -- the background: shown or not, and how opaque
    local back = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
    local backText = back.Text or back.text
    if not backText then
        backText = back:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        backText:SetPoint("LEFT", back, "RIGHT", GAP / 2, 0)
    end
    backText:SetText(TEXT.back)
    ns.OptionsWhite(backText)
    back.label, back.tip = TEXT.back, TEXT.backTip
    back:SetScript("OnClick", function(self) UI.SetBack(self:GetChecked() and true or false) end)
    back:SetScript("OnEnter", ShowTip)
    back:SetScript("OnLeave", HideTip)
    panel.back = back
    local alphaLabel
    panel.opacity, alphaLabel = Slider(content, TEXT.alpha, ALPHA_LOW, ALPHA_HIGH, ALPHA_STEP, UI.SetOpacity)
    -- the right-click window's opacity, a slider with a tip of its own
    local windowLabel
    panel.window, windowLabel = Slider(content, TEXT.window, WINDOW_LOW, ALPHA_HIGH, ALPHA_STEP, UI.SetWindow)
    for slider, words in pairs({ [panel.window] = { TEXT.window, TEXT.windowTip },
        [panel.count] = { TEXT.count, TEXT.countTip } }) do
        if slider.Slider and slider.Slider.HookScript then
            slider.Slider.label, slider.Slider.tip = words[1], words[2]
            slider.Slider:HookScript("OnEnter", ShowTip)
            slider.Slider:HookScript("OnLeave", HideTip)
        end
    end
    -- The sliders stand in one column, past the longest of their names.
    local names = math.max(NAME_W, (windowLabel:GetStringWidth() or 0) + GAP * 2)
    for _, slider in ipairs({ panel.slider, panel.count, panel.opacity, panel.window }) do
        slider:ClearAllPoints()
        slider:SetPoint("LEFT", slider.label, "LEFT", names, 0)
    end
    -- Rows top to bottom, like kinds grouped: the sliders, then the background box and its slider.
    -- Each row: frame, kind, and offset in and down from the row before (the suite checks the grouping).
    panel.stack = {
        { frame = sizeLabel, kind = "slider", x = 0, down = -GAP * 3 },
        { frame = sizeNote, kind = "note", x = 0, down = -GAP * 2 },
        { frame = countLabel, kind = "slider", x = 0, down = -GAP * 3 },
        { frame = windowLabel, kind = "slider", x = 0, down = -GAP * 3 },
        { frame = back, kind = "check", x = -4, down = -GAP * 2 },
        { frame = alphaLabel, kind = "slider", with = back, x = ALPHA_IN, down = -GAP * 2 },
    }
    panel.alphaLabel = alphaLabel
    local above = sizeHead
    for _, row in ipairs(panel.stack) do
        row.frame:SetPoint("TOPLEFT", above, "BOTTOMLEFT", row.x, row.down)
        above = row.frame
    end
    -- under it: General and Flyout keybindings (Options/Arrange.lua), under the last row
    local foot = CreateFrame("Frame", nil, content)
    foot:SetSize(1, 1)
    foot:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -GAP)
    panel.foot = foot
    -- under the size and background, how a flyout looks: a ring's look, radius and mark, or the arrow (Arrange.lua)
    local looks = ns.Arrange.BuildLooks(panel, content, foot)
    ns.Arrange.Build(panel, looks, content)
    panel.built = true
    Listen()
end

function ns.OpenOptions()
    if InCombatLockdown() then return ns.Warn(TEXT.fight) end
    local page = UI.generalCategory or category
    if page and Settings.OpenToCategory then Settings.OpenToCategory(page:GetID()) end
end

-- With a controller, as FlickChat's page does it. The game's own rows
-- stay under an addon's page and its cursor would stop on them: they are
-- marked as not the cursor's while this page is up. Out of a fight only.
local hushed = false
local function Hush(on)
    local list = SettingsPanel and SettingsPanel.Container and SettingsPanel.Container.SettingsList
    if not list or not SmartNavigation_MarkFrameIgnored or not SmartNavigation_ClearIgnoreStatus then return end
    if InCombatLockdown() then
        -- a giving back owed is tried again until it is done
        if not on and hushed then
            C_Timer.After(1, function()
                if not panel:IsVisible() then Hush(false) end
            end)
        end
        return
    end
    if on and not hushed and not list.smartNavigationIgnored then
        hushed = true
        SmartNavigation_MarkFrameIgnored(list)
    elseif not on and hushed then
        hushed = false
        SmartNavigation_ClearIgnoreStatus(list)
    end
end

panel = CreateFrame("Frame")
panel:Hide()
panel.name = TEXT.general
-- A page of ours came up: the controller's cursor read the window before
-- the page's buttons were built, so it is asked again. Any page of the addon's.
function ns.OptionsPageShown(page)
    ns.OptionsPadDrops()
    if ns.Search then ns.Search.On(page) end
    C_Timer.After(0, function()
        if not page:IsVisible() then return end
        Hush(true)
        local cursor = SmartNavigation
        if cursor and cursor.UpdateParent and not InCombatLockdown() then cursor:UpdateParent(page) end
    end)
end
function ns.OptionsPageHidden() Hush(false) end

panel:SetScript("OnShow", function()
    UI.Build()
    UI.Refresh()
    -- measured again once the game has placed the page in its window
    C_Timer.After(0, UI.Fit)
    ns.OptionsPageShown(panel)
end)
panel:SetScript("OnHide", ns.OptionsPageHidden)
-- a size the slider had come to is not lost with the page
panel:HookScript("OnHide", function() UI.SizeNow() end)
UI.panel = panel

-- The Profiles page, listed by Options/Auto.lua after the Controller page and before Feedback.
profiles = CreateFrame("Frame")
profiles:Hide()
profiles.name = TEXT.profiles
profiles:SetScript("OnShow", function()
    UI.BuildProfiles()
    UI.Refresh()
    -- measured again once the game has placed the page in its window
    C_Timer.After(0, UI.FitProfiles)
    ns.OptionsPageShown(profiles)
end)
profiles:SetScript("OnHide", ns.OptionsPageHidden)
UI.profiles = profiles
function UI.RegisterProfiles()
    if Settings and Settings.RegisterCanvasLayoutSubcategory and ns.OptionsCategory then
        UI.profilesCategory = Settings.RegisterCanvasLayoutSubcategory(ns.OptionsCategory, profiles, TEXT.profiles)
    end
end

-- The home page: the addon's name, what makes and turns a flyout and what a right-click on one opens (the words
-- of the first-install window), and where the rest is.
home = CreateFrame("Frame")
home:Hide()
home.name = TITLE
-- The first-install line naming the click that opens a flyout's window, filled in as set now.
local function HomeIcon()
    local get = ns.Welcome and ns.Welcome.WindowWords
    local ok, icon = false, nil
    if get then ok, icon = pcall(get) end
    if ok and type(icon) == "string" then return icon end
    return ""
end
local function BuildHome()
    if home.built then return end
    home.built = true
    ns.Start()
    local content = Scroller(home)
    local words = ns.Welcome and ns.Welcome.TEXT or {}
    local above
    local function Line(text, font, gap)
        local line = content:CreateFontString(nil, "ARTWORK", font)
        if above then
            line:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -gap)
        else
            line:SetPoint("TOPLEFT", content, "TOPLEFT", EDGE, -EDGE)
        end
        line:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
        line:SetJustifyH("LEFT")
        line:SetText(text or "")
        above = line
        return line
    end
    local pad = ns.Welcome and ns.Welcome.PadMode and ns.Welcome.PadMode()
    -- (no line under it: the version stands right under the addon's name, as one with it)
    home.title = Line(TITLE, "GameFontNormalLarge")
    home.version = Line(ns.Welcome and ns.Welcome.Version and ns.Welcome.Version() or "", "GameFontDisable", GAP / 2)
    home.make = Line(pad and words.makePad or words.make, "GameFontHighlight", GAP * 2)
    home.turn = Line(pad and words.turnPad or words.turn, "GameFontHighlight", GAP)
    home.icon = Line(HomeIcon(), "GameFontHighlight", GAP)
    home.intro = Line(TEXT.homeIntro, "GameFontHighlight", GAP * 2)
end
home:SetScript("OnShow", function()
    BuildHome()
    -- the click as it is set now
    home.icon:SetText(HomeIcon())
    C_Timer.After(0, function() Fit(home, home.intro) end)
    ns.OptionsPageShown(home)
end)
home:SetScript("OnHide", ns.OptionsPageHidden)
UI.home = home

-- With a controller the small button that opens and shuts the addon's pages in the game's list is reached as by the
-- mouse: D-pad left from the addon's row goes onto it and right goes back, A presses it. (The game's cursor passes it
-- by: to it the row stands left of the button, and right enters the page.) The list's rows are made anew at each such
-- press: the new row's is taken then, and the cursor put back on it. This page is up while the cursor is on the row.
do
    local listed, row, on
    home:HookScript("OnUpdate", function()
        local cursor = SmartNavigation
        if not (SmartNavigation_AddJumpNavigationOverride and cursor.GetCurrentButton) then return end
        local list = SettingsPanel.CategoryList
        local at = cursor:GetCurrentButton()
        -- (none with the mouse in use; for a moment none as the list is made anew)
        if not (list and (at or on)) or InCombatLockdown() then return end
        if list.elementList ~= listed or not row then
            listed, row = list.elementList, list:GetSelectedCategoryButton()
            local toggle = row and row.Toggle
            if not toggle then return end
            local way = SMART_NAV_INPUT_DIRECTION
            SmartNavigation_AddJumpNavigationOverride(row, way.LEFT, toggle)
            SmartNavigation_AddJumpNavigationOverride(toggle, way.RIGHT, row)
            if on then
                cursor:SetTargetButtonForFrame(SettingsPanel, toggle)
                at = toggle
            end
        end
        on = at == row.Toggle
    end)
    home:HookScript("OnHide", function() listed, row, on = nil, nil, nil end)
end

-- The game's list draws the small button that opens and shuts an addon's pages with art a client of the classic kind
-- lacks: there its minus stays, open or shut. On such a client the addon's own row wears a plus while its pages are
-- shut and the minus while they are open. Its two pictures alone are set, looked at while the game's options are up;
-- a row the game has since given to another addon gets the game's minus back.
do
    local ours = setmetatable({}, { __mode = "k" })
    local function Wear(toggle, open)
        local files = ns.Welcome.TOGGLE_FILE
        toggle:SetNormalTexture(open and files.open or files.closed)
        toggle:SetPushedTexture(open and files.openDown or files.closedDown)
        local worn = toggle.GetNormalTexture and toggle:GetNormalTexture()
        return worn and worn.GetTexture and worn:GetTexture() or true
    end
    -- whether this client lacks the game's art for it
    function UI.ListPlain()
        local art = ns.Welcome and ns.Welcome.TOGGLE_ART
        return art ~= nil and not ns.Art.Known(art.closed)
    end
    function UI.ListToggle()
        local list = SettingsPanel and SettingsPanel.CategoryList
        local box = list and list.ScrollBox
        if not (category and box and box.ForEachFrame) then return end
        box:ForEachFrame(function(row)
            local toggle = row.Toggle
            if not (toggle and row.GetElementData) then return end
            local data = row:GetElementData()
            local own = type(data) == "table" and type(data.data) == "table" and data.data.category == category
            if own then
                local open = category:IsExpanded() == true
                local worn = toggle.GetNormalTexture and toggle:GetNormalTexture()
                local now = worn and worn.GetTexture and worn:GetTexture()
                local was = ours[row]
                -- (set again when the game has drawn its own over it)
                if not was or was.open ~= open or was.art ~= now then
                    ours[row] = { open = open, art = Wear(toggle, open) }
                end
            elseif ours[row] then
                ours[row] = nil
                Wear(toggle, true)
            end
        end)
    end
    if type(SettingsPanel) == "table" and SettingsPanel.HookScript then
        local watch = CreateFrame("Frame", nil, SettingsPanel)
        watch:SetScript("OnUpdate", function(self)
            if not UI.ListPlain() then return self:SetScript("OnUpdate", nil) end
            UI.ListToggle()
        end)
    end
end

if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    category = Settings.RegisterCanvasLayoutCategory(home, TITLE)
    Settings.RegisterAddOnCategory(category)
    -- for the pages under this one: General first
    ns.OptionsCategory = category
    if Settings.RegisterCanvasLayoutSubcategory then
        UI.generalCategory = Settings.RegisterCanvasLayoutSubcategory(category, panel, TEXT.general)
    end
end

-- its row in the game's addon list at the minimap
function FallensFlyouts_OnAddonCompartmentClick() ns.OpenOptions() end

SLASH_FALLENSFLYOUTS1 = "/ff"
SLASH_FALLENSFLYOUTS2 = "/flyouts"
-- /ff status: the status report in a window, ready to copy; /ff feedback: the Feedback page; /ff backups: the
-- Backups page; /ff lock and /ff unlock (F.SetLocked); anything else, the settings
SlashCmdList.FALLENSFLYOUTS = function(msg)
    local word = type(msg) == "string" and msg:lower():match("^%s*(%a+)%s*$")
    if word == "status" and ns.FeedbackUI then return ns.FeedbackUI.ShowStatus() end
    if word == "feedback" and ns.FeedbackUI then return ns.FeedbackUI.Open() end
    if word == "faq" and ns.FAQUI then return ns.FAQUI.Open() end
    if word == "backups" and ns.BackupsUI then return ns.BackupsUI.Open() end
    if word == "lock" or word == "unlock" then
        local ok, why = ns.Flyouts.SetLocked(word == "lock")
        if not ok then return ns.Warn(why) end
        -- the box under General, with the page built
        if ns.Arrange and ns.Arrange.Boxes then ns.Arrange.Boxes() end
        if word == "lock" then return ns.Note(TEXT.lockedNow) end
        return ns.Note(ns.Flyouts.AnyOn(ns.Flyouts.Locked) and TEXT.unlockedBut or TEXT.unlockedNow)
    end
    ns.OpenOptions()
end

-- Feedback page: a bug report or idea to GitHub with game details, What's New, and /ff status.
-- All game buttons a controller cursor reaches. Issues are public: no character, realm, profile or macro names.
do
    local FB = {}
    ns.FeedbackUI = FB
    local ISSUES = "https://github.com/fallenguards/fallens-flyouts/issues/new"
    -- the most letters of other addons' names a link carries: a browser takes a link of some length only
    local MAX_ADDONS = 600
    local SAY = {
        title = "Feedback",
        intro = "Something not working, or an idea? Tell us on GitHub. These buttons fill in the details of "
            .. "your game for you: you only say what happened, or what you would like.",
        bug = "Report a Bug",
        bugTip = "A link to a new bug report on GitHub, the Status below already in it.",
        idea = "Suggest an Idea",
        ideaTip = "A link to a new idea on GitHub, the Status below already in it.",
        news = "What's New",
        newsTip = "What changed in this version of Fallen's Flyouts.",
        copy = "Press Ctrl+C to copy this link, then open it in your browser.",
        statusHead = "Status",
        statusNote = "Everything the addon knows of your setup, with nothing of who you are. Report a Bug and "
            .. "Suggest an Idea put it in the report for you (on a very large setup, as much as a link holds). "
            .. "/ff status shows it in a window of its own, ready to copy.",
        -- the window /ff status opens (FB.ShowStatus)
        shownTitle = "Fallen's Flyouts Status",
        shownHow = "Press Ctrl+C to copy it, then paste it into your report. Nothing in it says who you are.",
        select = "Select All",
        fight = "The options open out of a fight.",
    }
    FB.TEXT = SAY

    -- what the game kept the addon from doing this session
    local blocked = {}
    local watch = CreateFrame("Frame")
    watch:RegisterEvent("ADDON_ACTION_BLOCKED")
    watch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    watch:SetScript("OnEvent", function(_, event, addon, func)
        if addon ~= "FallensFlyouts" then return end
        blocked[#blocked + 1] = ("%s %s %s%s"):format(date("%H:%M:%S"),
            event == "ADDON_ACTION_FORBIDDEN" and "forbidden" or "blocked", tostring(func),
            InCombatLockdown() and " (in combat)" or "")
    end)

    -- the other addons on, each with its version, by name; `limit`: the most letters
    local function AddonsOn(limit)
        local names = {}
        local count = C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns() or 0
        for i = 1, count do
            local name = C_AddOns.GetAddOnInfo(i)
            if type(name) == "string" and name ~= "FallensFlyouts" and not name:find("^Blizzard_")
                and C_AddOns.IsAddOnLoaded(i) then
                local ok, version = pcall(C_AddOns.GetAddOnMetadata, i, "Version")
                names[#names + 1] = (ok and type(version) == "string" and version ~= "") and (name .. " " .. version)
                    or name
            end
        end
        table.sort(names)
        if not limit then return names end
        local out, length = {}, 0
        for _, name in ipairs(names) do
            if length + #name > limit then
                out[#out + 1] = "..."
                break
            end
            out[#out + 1] = name
            length = length + #name + 2
        end
        return out
    end

    -- the settings that are not as shipped
    local function Changed()
        local F = ns.Flyouts
        local out = {}
        local function Note(on, words) if on then out[#out + 1] = words end end
        Note(F.Size() ~= 1, ("size %d%%"):format(math.floor(F.Size() * 100 + 0.5)))
        Note(F.CountSize() ~= 1, ("item count size %d%%"):format(math.floor(F.CountSize() * 100 + 0.5)))
        Note(F.Hiding(), "hide items I have none of: on")
        Note(F.HidingSpells(), "hide spells not learned: on")
        Note(F.Conjures(), "remake conjured items: on")
        Note(not F.Ranked(), "spell ranks in order: off")
        Note(F.Twice(), "press a flyout's key again for the last one used: on")
        Note(F.ShowLast(), "show the last used ability on its button: on")
        Note(F.KeyAction() ~= "open", "keybind action: " .. F.KeyAction())
        for _, key in ipairs(F.InnerAll()) do
            Note(F.Inner(nil, key) == "show", key .. ": puts it on the button")
        end
        Note(F.Locked(), "locked (/ff lock)")
        local Ways = ns.Ways
        Note(Ways.Of() ~= Ways.AUTO, "flyouts open: " .. Ways.Of():lower())
        for _, bar in ipairs(Ways.Bars()) do
            local way = Ways.Of(bar.key)
            Note(way ~= nil, ("flyouts of %s open: %s"):format(bar.key, tostring(way):lower()))
        end
        for _, key in ipairs({ "clickLeft", "clickRight", "clickMiddle" }) do
            Note(F.Click(nil, key) ~= F.CLICK_KEYS[key], key .. ": " .. F.Click(nil, key))
        end
        for _, mod in ipairs(F.MODS) do
            Note(F.KeyMod(nil, mod) ~= "same", "keybind with " .. mod .. ": " .. F.KeyMod(nil, mod))
            for _, key in ipairs({ "clickLeft", "clickRight", "clickMiddle" }) do
                Note(F.Click(nil, key .. mod) ~= "same", key .. " with " .. mod .. ": " .. F.Click(nil, key .. mod))
            end
        end
        Note(F.Away(), "click elsewhere to shut a flyout: on")
        Note(F.Other(), "press another ability's key to shut a flyout: on")
        Note(F.Hover(), "open a flyout on mouseover: " .. (F.Hover() == true and "on" or ("with " .. tostring(F.Hover())
            .. " held")))
        Note(not F.ShowKeys(), "show keys on flyout icons: off")
        Note(not F.Bind(), "automatically keybind flyouts: off")
        Note(F.FromLeft(), "number icons left to right: on")
        Note(F.Keep(), "keep a flyout open after casting from it: " .. (F.Keep() == true and "on"
            or F.Keep() == "RightCloses" and "on, a right-click closes it" or "on, a left-click closes it"))
        Note(F.Pin(), "keep a flyout open when another opens: on")
        Note(F.CloseAfter() ~= nil, "close a flyout left open: after " .. tostring(F.CloseAfter()) .. " sec")
        Note(not F.Around(), "open around the button in gamepad mode: off")
        Note(F.Cross() ~= "dpad", "new flyouts pick with: " .. F.Cross())
        Note(F.Faces(), "flyouts made before 1.1.7 pick with the face buttons")
        Note(F.Style() ~= "standard", "flyout style: " .. tostring(F.Style()))
        Note(F.Ring() ~= "forever", "ring style: " .. tostring(F.Ring()))
        Note(not F.Back(), "flyout background: off")
        Note(F.BackAlpha() < 1, ("background opacity %d%%"):format(math.floor(F.BackAlpha() * 100 + 0.5)))
        local window = ns.Icon and ns.Icon.Opacity and ns.Icon.Opacity()
        Note(window ~= nil and window ~= ns.Icon.OPACITY,
            ("right-click window opacity %d%%"):format(math.floor((window or 0) * 100 + 0.5)))
        Note(not P.Hints(), "hints in tooltips: off")
        return out
    end

    -- a flyout in a line: its button, what leads it, what it holds, how it opens
    local function FlyoutLine(flyout)
        local F = ns.Flyouts
        local counts, own, kinds = {}, 0, {}
        for _, entry in ipairs(F.Full(flyout)) do
            counts[entry.kind] = (counts[entry.kind] or 0) + 1
            if entry.key or entry.pad then own = own + 1 end
        end
        for kind, n in pairs(counts) do kinds[#kinds + 1] = kind .. " " .. n end
        table.sort(kinds)
        local main = flyout.main
        local lead = main and (main.kind == "macro" and "a macro" or (tostring(main.kind) .. " " .. tostring(main.id)))
            or "nothing"
        local unit = F.UnitOf(flyout)
        local shape = unit and (unit.circle and ("radial, " .. tostring(unit.circle))
            or unit.radial and "around its button" or ("opens " .. tostring(unit.side) .. ", runs "
            .. tostring(unit.way))) or "not laid out"
        -- its own words on the settings for every flyout, from its Advanced side
        local sets = {}
        for _, key in ipairs(F.SETS or {}) do
            local value = F.Own(flyout, key)
            if value ~= nil then sets[#sets + 1] = key .. " " .. tostring(value) end
        end
        local where = tostring(flyout.host ~= "" and flyout.host or "?")
        local held = ns.Bars.Named(flyout.host)
        return ("%s: led by %s; %d icons (%s); %s%s%s%s%s%s%s%s"):format(where,
            lead, #F.Full(flyout), table.concat(kinds, ", "), shape,
            own > 0 and ("; " .. own .. " own keys") or "",
            flyout.auto and ("; fills itself (" .. tostring(flyout.auto) .. ")") or "",
            F.Sleeps(flyout) and "; on another page of its bar" or "",
            held and (not held:IsVisible() and "; its button is hidden"
                or ns.Bars.Clear(held) and "; its button is see-through") or "",
            F.InOrder(flyout) and "; it casts its icons in turn" or "",
            F.HelpHarmOn(flyout) and "; its key casts help or harm"
                or (F.HelpHarmBroken(flyout) and "; help or harm without its two spells, its key casts nothing" or ""),
            #sets > 0 and ("; its own settings: " .. table.concat(sets, ", ")) or "")
    end

    -- Everything, line by line. `cut`, for a link that would be too long (FB.Link): "addons", the other addons
    -- past MAX_ADDONS letters left out; "flyouts", the line of each flyout too. What was left out is said.
    function FB.Text(cut)
        local F = ns.Flyouts
        local lines = {}
        local function Add(text) lines[#lines + 1] = text end
        local version, build, _, toc = GetBuildInfo()
        Add("Fallen's Flyouts " .. (ns.Welcome and ns.Welcome.Version() or "?"))
        Add(("Client: %s (build %s, interface %s), %s"):format(tostring(version), tostring(build), tostring(toc),
            GetLocale and GetLocale() or "?"))
        local w, h = 0, 0
        if GetPhysicalScreenSize then w, h = GetPhysicalScreenSize() end
        Add(("Display: %sx%s, UI scale %.2f"):format(tostring(w), tostring(h), UIParent:GetEffectiveScale()))
        local _, class = UnitClass("player")
        Add(("Character: %s, level %s%s"):format(tostring(class), tostring(UnitLevel and UnitLevel("player") or "?"),
            InCombatLockdown() and ", in combat" or ""))
        local pad = C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled()
        Add(("Input: %s%s"):format(F.PadInUse() and "a controller" or "mouse and keyboard",
            pad and ", controller support on" or ""))
        Add(("Bars locked: %s"):format(F.BarsLocked() and "yes" or "no"))
        local NAME_OF = { own = "this character's own", class = "this class's", all = "every character's" }
        Add(("Profile: %s, of %d"):format(NAME_OF[P.ProfileKind(P.Profile()) or ""] or "one named by the player",
            #P.ProfileNames()))
        local changed = Changed()
        Add("Settings changed: " .. (#changed > 0 and table.concat(changed, "; ") or "none, all as shipped"))
        local list = F.List() or {}
        local _, used = F.Units()
        local general, classes, char = P.Views()
        Add(("Flyouts: %d in Your Flyouts (General %d, class %d, character %d), %d on this character's bars, %d laid "
            .. "on a button"):format(#P.Library(), #general, #classes, #char, #list, used or 0))
        if cut ~= "flyouts" then
            for _, flyout in ipairs(list) do Add("    " .. FlyoutLine(flyout)) end
        end
        local hid = {}
        for what, seen in pairs(F.hid or {}) do
            if seen then hid[#hid + 1] = what end
        end
        table.sort(hid)
        Add("Values the game kept secret this session: " .. (#hid > 0 and table.concat(hid, ", ") or "none"))
        Add("Kept from the addon by the game this session: "
            .. (#blocked > 0 and table.concat(blocked, "; ") or "nothing"))
        local others = AddonsOn(cut and MAX_ADDONS or nil)
        Add(("Other addons on (%d): %s"):format(#AddonsOn(), #others > 0 and table.concat(others, ", ") or "none"))
        local left = {}
        if cut == "flyouts" and #list > 0 then left[#left + 1] = "the line of each flyout" end
        if others[#others] == "..." then left[#left + 1] = "some of the other addons" end
        if #left > 0 then
            Add(("Left out of this link for its length: %s. /ff status in the game shows all of it."):format(
                table.concat(left, " and ")))
        end
        return table.concat(lines, "\n")
    end

    local function Encode(s)
        s = tostring(s):gsub("\r?\n", "\r\n")
        s = s:gsub("([^%w%-%.%_%~ ])", function(c) return ("%%%02X"):format(c:byte()) end)
        return (s:gsub(" ", "+"))
    end

    -- A new GitHub issue from that form, the status in its Details.
    -- GitHub takes about 6,400 letters in such a link: past LINK_MOST, extra addons go, then flyout lines.
    local LINK_MOST = 6000
    function FB.Link(template)
        local url
        for _, cut in ipairs({ false, "addons", "flyouts" }) do
            url = ("%s?template=%s&details=%s"):format(ISSUES, template, Encode(FB.Text(cut or nil)))
            if #url <= LINK_MOST then return url end
        end
        return url
    end

    local page = CreateFrame("Frame")
    page:Hide()
    page.name = SAY.title
    FB.page = page
    FB.panel = page

    -- the link, in a box ready to copy; typing in it puts the link back
    local function ShowLink(template)
        local url = FB.Link(template)
        page.url = url
        page.copy:Show()
        page.link:Show()
        page.link:SetText(url)
        page.link:SetFocus()
        page.link:SetCursorPosition(0)
        page.link:HighlightText()
        FB.Fit()
    end

    function FB.Build()
        if page.built then return end
        ns.Start()
        local content = ns.OptionsScroller(page)
        local head = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        head:SetPoint("TOPLEFT", content, "TOPLEFT", EDGE, -EDGE)
        head:SetText(SAY.title)
        ns.OptionsRule(head)
        local intro = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        intro:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -GAP)
        intro:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
        intro:SetJustifyH("LEFT")
        intro:SetText(SAY.intro)
        local last
        for _, spec in ipairs({
            { key = "bug", label = SAY.bug, tip = SAY.bugTip, run = function() ShowLink("bug_report.yml") end },
            { key = "idea", label = SAY.idea, tip = SAY.ideaTip, run = function() ShowLink("feature_request.yml") end },
            { key = "news", label = SAY.news, tip = SAY.newsTip, run = function()
                if ns.Welcome then ns.Welcome.ShowChanges() end
            end },
        }) do
            local button = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
            button:SetText(spec.label)
            button:SetSize(math.max(BUTTON_FLOOR, (button:GetTextWidth() or 0) + CHROME / 2), LINE)
            button.label, button.tip = spec.label, spec.tip
            button:SetScript("OnClick", spec.run)
            button:SetScript("OnEnter", ShowTip)
            button:SetScript("OnLeave", HideTip)
            if last then
                button:SetPoint("LEFT", last, "RIGHT", GAP / 2, 0)
            else
                button:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -GAP * 2)
            end
            page[spec.key] = button
            last = button
        end
        page.copy = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        page.copy:SetPoint("TOPLEFT", page.bug, "BOTTOMLEFT", 0, -GAP * 2)
        page.copy:SetText(SAY.copy)
        page.copy:Hide()
        page.link = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
        page.link:SetPoint("TOPLEFT", page.copy, "BOTTOMLEFT", 6, -GAP)
        page.link:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
        page.link:SetHeight(LINE)
        page.link:SetAutoFocus(false)
        -- uncapped: a capped box would cut the details off the end of the link
        page.link:SetMaxLetters(0)
        page.link:SetMaxBytes(0)
        page.link:SetScript("OnTextChanged", function(self, typed)
            if typed then
                self:SetText(page.url or "")
                self:HighlightText()
            end
        end)
        page.link:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        page.link:Hide()
        local statusHead = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        statusHead:SetPoint("TOPLEFT", page.copy, "BOTTOMLEFT", 0, -GAP * 3 - LINE)
        statusHead:SetText(SAY.statusHead)
        ns.OptionsRule(statusHead)
        local note = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        note:SetPoint("TOPLEFT", statusHead, "BOTTOMLEFT", 0, -GAP)
        note:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
        note:SetJustifyH("LEFT")
        note:SetText(SAY.statusNote)
        page.select = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        page.select:SetText(SAY.select)
        page.select:SetSize(math.max(BUTTON_FLOOR, (page.select:GetTextWidth() or 0) + CHROME / 2), LINE)
        page.select:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -GAP * 2)
        page.select:SetScript("OnClick", function()
            page.status:SetFocus()
            page.status:HighlightText()
        end)
        -- the report: a box of the game's own to select from and copy, as long as its words
        page.status = CreateFrame("EditBox", nil, content)
        page.status:SetMultiLine(true)
        page.status:SetAutoFocus(false)
        page.status:SetFontObject("GameFontHighlightSmall")
        page.status:SetPoint("TOPLEFT", page.select, "BOTTOMLEFT", 0, -GAP)
        page.status:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
        page.status:SetScript("OnTextChanged", function(self, typed)
            if typed then self:SetText(page.text or "") end
        end)
        page.status:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        page.measure = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        page.measure:SetPoint("TOPLEFT", page.status, "TOPLEFT")
        page.measure:SetPoint("RIGHT", page.status, "RIGHT")
        page.measure:SetJustifyH("LEFT")
        page.measure:SetAlpha(0)
        page.built = true
    end

    -- the page scrolls as far as its report
    function FB.Fit()
        if not page.built then return end
        page.measure:SetText(page.text or "")
        page.status:SetHeight(math.max(LINE, (page.measure:GetStringHeight() or 0) + GAP))
        ns.OptionsFit(page, page.status)
    end

    -- read afresh each time the page is up
    function FB.Refresh()
        if not page.built then return end
        page.text = FB.Text(false)
        page.status:SetText(page.text)
        FB.Fit()
    end

    page:SetScript("OnShow", function()
        FB.Build()
        FB.Refresh()
        C_Timer.After(0, FB.Fit)
        ns.OptionsPageShown(page)
    end)
    page:SetScript("OnHide", ns.OptionsPageHidden)

    -- listed by Options/Auto.lua after its own page, the Controller page and the Profiles page
    function FB.Register()
        if Settings and Settings.RegisterCanvasLayoutSubcategory and ns.OptionsCategory then
            FB.category = Settings.RegisterCanvasLayoutSubcategory(ns.OptionsCategory, page, SAY.title)
        end
    end

    -- /ff status: a window with the text selected for Ctrl+C, on the flat panel What's New uses.
    -- Works in a fight (nothing in it is guarded); Escape in its box hides it.
    local SHOWN_W, SHOWN_H, SHOWN_EDGE, SHOWN_FOOT, SHOWN_TOP = 560, 400, 16, 14, 30
    local shown
    local function Picked()
        shown.box:SetFocus()
        shown.box:HighlightText()
    end
    local function BuildShown()
        if shown then return shown end
        shown = CreateFrame("Frame", "FallensFlyoutsStatus", UIParent, "DefaultPanelFlatTemplate")
        shown:Hide()
        shown:SetFrameStrata("DIALOG")
        shown:SetToplevel(true)
        shown:SetMovable(true)
        shown:SetClampedToScreen(true)
        shown:EnableMouse(true)
        shown:RegisterForDrag("LeftButton")
        shown:SetScript("OnDragStart", function(self) self:StartMoving() end)
        shown:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        shown:SetSize(SHOWN_W, SHOWN_H)
        -- opaque, as What's New is
        local ground = shown:CreateTexture(nil, "BACKGROUND", nil, -8)
        if shown.Bg then
            ground:SetAllPoints(shown.Bg)
        else
            ground:SetPoint("TOPLEFT", shown, "TOPLEFT", 4, -4)
            ground:SetPoint("BOTTOMRIGHT", shown, "BOTTOMRIGHT", -4, 4)
        end
        ground:SetColorTexture(0, 0, 0, 1)
        local title = shown.TitleContainer and shown.TitleContainer.TitleText
        if not title then
            title = shown:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            title:SetPoint("TOP", shown, "TOP", 0, -GAP / 2)
        end
        title:SetText(SAY.shownTitle)
        shown.close = CreateFrame("Button", nil, shown, "UIPanelCloseButtonDefaultAnchors")
        shown.close:SetScript("OnClick", function() shown:Hide() end)
        shown.how = shown:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        shown.how:SetPoint("TOPLEFT", shown, "TOPLEFT", SHOWN_EDGE, -SHOWN_TOP)
        shown.how:SetPoint("RIGHT", shown, "RIGHT", -SHOWN_EDGE, 0)
        shown.how:SetJustifyH("LEFT")
        shown.how:SetText(SAY.shownHow)
        -- the two buttons at its foot: Select All again, should the words be picked away; and Close
        shown.select = CreateFrame("Button", nil, shown, "UIPanelButtonTemplate")
        shown.select:SetText(SAY.select)
        shown.select:SetSize(math.max(BUTTON_FLOOR, (shown.select:GetTextWidth() or 0) + CHROME / 2), LINE)
        shown.select:SetPoint("BOTTOMLEFT", shown, "BOTTOMLEFT", SHOWN_EDGE, SHOWN_FOOT)
        shown.select:SetScript("OnClick", Picked)
        shown.okay = CreateFrame("Button", nil, shown, "UIPanelButtonTemplate")
        shown.okay:SetText(CLOSE or "Close")
        shown.okay:SetSize(math.max(BUTTON_FLOOR, (shown.okay:GetTextWidth() or 0) + CHROME / 2), LINE)
        shown.okay:SetPoint("BOTTOMRIGHT", shown, "BOTTOMRIGHT", -SHOWN_EDGE, SHOWN_FOOT)
        shown.okay:SetScript("OnClick", function() shown:Hide() end)
        -- the report, in a box of the game's own that scrolls as the settings pages do, as long as its words
        shown.page = CreateFrame("Frame", nil, shown)
        shown.page:SetPoint("TOPLEFT", shown.how, "BOTTOMLEFT", 0, -GAP)
        shown.page:SetPoint("BOTTOMRIGHT", shown, "BOTTOMRIGHT", -SHOWN_EDGE / 2, SHOWN_FOOT + LINE + GAP)
        local content = ns.OptionsScroller(shown.page)
        shown.box = CreateFrame("EditBox", nil, content)
        shown.box:SetMultiLine(true)
        shown.box:SetAutoFocus(false)
        shown.box:SetFontObject("GameFontHighlightSmall")
        shown.box:SetPoint("TOPLEFT", content, "TOPLEFT")
        shown.box:SetPoint("RIGHT", content, "RIGHT", -GAP, 0)
        shown.box:SetScript("OnTextChanged", function(self, typed)
            if typed then
                self:SetText(shown.text or "")
                self:HighlightText()
            end
        end)
        shown.box:SetScript("OnEscapePressed", function() shown:Hide() end)
        shown.measure = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        shown.measure:SetPoint("TOPLEFT", shown.box, "TOPLEFT")
        shown.measure:SetPoint("RIGHT", shown.box, "RIGHT")
        shown.measure:SetJustifyH("LEFT")
        shown.measure:SetAlpha(0)
        return shown
    end
    -- read afresh each time; up already, it is read again
    function FB.ShowStatus()
        BuildShown()
        shown.text = FB.Text(false)
        shown.box:SetText(shown.text)
        shown.measure:SetText(shown.text)
        shown.box:SetHeight(math.max(LINE, (shown.measure:GetStringHeight() or 0) + GAP))
        local scroll = shown.page.scroll
        if scroll and scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        if not shown:IsShown() then
            shown:ClearAllPoints()
            shown:SetPoint("CENTER", UIParent, "CENTER")
        end
        shown:Show()
        if scroll and scroll.SetVerticalScroll then scroll:SetVerticalScroll(0) end
        shown.box:SetCursorPosition(0)
        Picked()
        return shown
    end

    -- /ff feedback (and the Feedback page's own place in the game's options)
    function FB.Open()
        if InCombatLockdown() then return ns.Warn(SAY.fight) end
        local sub = FB.category
        if sub and sub.GetID and Settings.OpenToCategory then
            Settings.OpenToCategory(sub:GetID())
        else
            ns.OpenOptions()
        end
    end
end
