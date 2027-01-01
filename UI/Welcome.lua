local _, ns = ...
-- luacheck: globals FallensFlyoutsDB
-- luacheck: read globals CreateFrame UIParent InCombatLockdown C_Timer OKAY GamepadMainActionBarFrame
-- luacheck: read globals DEFAULT_CHAT_FRAME C_AddOns EventRegistry strsplit geterrorhandler GameTooltip
-- luacheck: read globals GAMEMENU_OPTIONS ADDONS

-- What someone sees who has just installed the addon, once: a small window of the game's own kind (the
-- flat panel its Loot Rolls window is made of, so it wears this client's art and is dragged like it)
-- with a line on how a flyout is made and, under it, the flyouts that fill themselves, in a row, to be
-- put on a bar from there. It is gone for good once it is closed with Okay or its x.
local W = {}
ns.Welcome = W
local Auto, Art = ns.Auto, ns.Art

local NAME = "FallensFlyoutsWelcome"
-- The window: its margin at the sides, the room its title bar takes and the room under its last row,
-- the gap between its parts, how far apart the icons stand in icons (as on the settings page), the
-- room for a name under an icon, its Okay button, and how far down the screen it first stands.
local EDGE, TITLE, FOOT, GAP, APART, NAME_H = 18, 34, 14, 12, 1.9, 16
local OKAY_W, OKAY_H, FROM_TOP = 96, 22, 140
-- the heading's toggle, as the game's settings list has it, and how far in what it opens stands
local TOGGLE, SET_IN = 22, 26
-- The heading's fixed-height scroll view (ns.OptionsScroller), with room for its scroll bar.
local VIEW_H, BAR_ROOM = 250, 24
-- a reset button's width, after a row's drop down
local RESET_ROOM = 18
-- the keybind and click rows' two columns: the room their headings take, how far over the first row those stand, the
-- gap between the columns, and the line down the middle of it
local COLUMN_H, COLUMN_UP, COLUMN_GAP, DIVIDER_W, DIVIDER_ALPHA = 20, 4, 20, 1.5, 0.25
-- the room a slider's value takes at its right, kept inside the window; how far in from its box a slider stands
local VALUE_ROOM, SLIDER_IN = 80, 30
-- the width of the drop down that goes with a box
local CHOICE_W = 140
-- how long after the login it comes up: the bars are placed by then
local WAIT = 4
-- kept with the saved data: still to be shown, or closed by the player
local OWED, DONE = "owed", "done"
local TEXT = {
    title = "Fallen's Flyouts",
    make = "To make a flyout, drag a spell, item, macro, gear set, pet, mount, and more onto the \"+\" of another "
        .. "spot on your action bars.",
    -- in the game's gamepad mode nothing is dragged
    makePad = "To make a flyout, bind an ability onto a button that already holds one and choose Add to Flyout.",
    -- With the mouse: the grip at an open flyout's far end (UI/Turn.lua); in gamepad mode, the Controller page.
    turn = "To turn a flyout, open it and drag the arrows at its far end.",
    turnPad = "To turn a flyout, press \"Turn\" under \"Arrange a flyout\" on the Controller page of the settings.",
    -- %s: the click set to open a flyout's window (I.WinClick); none set, the Your Flyouts page.
    icon = "%s a flyout's bar button for its icon, name, and settings of its own.",
    iconListed = "Right-click a flyout on the Your Flyouts page of the settings for its icon, name, and settings of "
        .. "its own.",
    auto = "Each one keeps itself filled with what you have of that kind. Drag one onto an action bar, or click it "
        .. "and then a bar button.",
    -- Optional setup: the presets and the cooldown setting only; the rest is in the settings.
    setup = "Optional setup",
    -- First in it: each flyout can have settings of its own.
    each = "You can change these for individual flyouts by %s their flyout button and going to the \"%s\" tab.",
    eachListed = "You can change these for individual flyouts by right-clicking them on the Your Flyouts page of "
        .. "the settings and going to the \"%s\" tab.",
    -- A second heading under it: every ready-made flyout, to look through and pick up.
    autos = "Automatic flyouts",
    own = "You can also make your own from any mix of kinds on the \"Automatic Flyouts\" page of the settings.",
    buttons = "Flyout buttons",
    last = "Show the last used ability on its button",
    lastTip = "A flyout's bar button shows the icon you picked from it last, with its cooldown and tooltip, until "
        .. "you pick another.",
    more = "You can change these and more at any time. Press Escape, then choose %s, %s, and Fallen's Flyouts, "
        .. "or type /ff.",
}
W.TEXT, W.OWED, W.DONE = TEXT, OWED, DONE

local frame, waiting

-- Whether the bars of the game's gamepad mode are on the screen. Their frame is there at all times
-- and the game shows it in that mode; it is not ours, so it is asked through a plain frame's own call.
local function PadMode()
    local bar = GamepadMainActionBarFrame
    return type(bar) == "table" and UIParent.IsVisible(bar) == true
end

W.PadMode = PadMode

local function Seen()
    if FallensFlyoutsDB then FallensFlyoutsDB.welcome = DONE end
end

-- closed by the player: for good
local function Dismiss()
    Seen()
    if frame then frame:Hide() end
end

local function Build()
    if frame then return frame end
    frame = CreateFrame("Frame", NAME, UIParent, "DefaultPanelFlatTemplate")
    frame:Hide()
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    -- dragged by any part of it that is no button, as the game's own windows of this kind are
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    local title = frame.TitleContainer and frame.TitleContainer.TitleText
    if not title then
        title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOP", frame, "TOP", 0, -GAP / 2)
    end
    title:SetText(TEXT.title)
    frame.title = title
    frame.close = CreateFrame("Button", nil, frame, "UIPanelCloseButtonDefaultAnchors")
    frame.close:SetScript("OnClick", Dismiss)

    local step = Art.ICON * APART
    local shown = Auto.Shown(true)
    -- the row of presets sets the width; what the heading opens stands in from the rest by SET_IN
    local cells = ns.AutoUI.Cells(shown, step, frame)
    local row = Art.ICON + GAP * 2 + math.max(0, cells[#cells] - step)
    for i = 2, #shown do row = row + (cells[i - 1] + cells[i]) / 2 end
    -- (or the widest of the keybind and click rows: its words, then each of its two columns' drop down and reset)
    local probe = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    probe:Hide()
    for _, key in ipairs(ns.Arrange.CLICK_ROWS) do
        probe:SetText(ns.Icon.TEXT[key])
        row = math.max(row, (probe:GetStringWidth() or 0) + GAP + ns.Arrange.ClickW() + GAP / 2 + RESET_ROOM
            + COLUMN_GAP + ns.Arrange.InnerW() + GAP / 2 + RESET_ROOM)
    end
    local wide = row + SET_IN + BAR_ROOM
    frame.wide = wide
    local function Line(font, above, gap, width)
        local line = frame:CreateFontString(nil, "ARTWORK", font)
        if above then
            line:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -gap)
        else
            line:SetPoint("TOPLEFT", frame, "TOPLEFT", EDGE, -TITLE)
        end
        line:SetWidth(width or wide)
        line:SetJustifyH("LEFT")
        return line
    end
    frame.make = Line("GameFontHighlight")
    frame.turn = Line("GameFontHighlight", frame.make, GAP)
    frame.icon = Line("GameFontHighlight", frame.turn, GAP)
    -- "Optional setup": a heading with the toggle the game's settings list opens its groups with, shut at
    -- first, so that what comes before it reads as all there is to do; opened, the settings most would look at
    local setup = CreateFrame("Button", nil, frame)
    setup:SetPoint("TOPLEFT", frame.icon, "BOTTOMLEFT", 0, -GAP)
    setup:SetSize(wide, TOGGLE)
    setup.toggle = CreateFrame("Button", nil, setup)
    setup.toggle:SetSize(TOGGLE, TOGGLE)
    setup.toggle:SetPoint("LEFT")
    setup.toggle:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight", "ADD")
    setup.label = setup:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    setup.label:SetPoint("LEFT", setup.toggle, "RIGHT", 4, 0)
    setup.label:SetText(TEXT.setup)
    local function Flip() W.Setup(not frame.setupOpen) end
    setup:SetScript("OnClick", Flip)
    setup.toggle:SetScript("OnClick", Flip)
    frame.setup = setup
    -- what it opens: a part of the window of one height, and what scrolls in it, as wide as the row of presets
    local view = CreateFrame("Frame", nil, frame)
    view:SetPoint("TOPLEFT", setup, "BOTTOMLEFT", SET_IN, -GAP)
    view:SetSize(row + BAR_ROOM, VIEW_H)
    view:Hide()
    frame.view = view
    local optional = ns.OptionsScroller(view)
    optional:SetSize(row, 1)
    frame.optional = optional
    frame.each = optional:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.each:SetPoint("TOPLEFT", optional, "TOPLEFT")
    frame.each:SetWidth(row)
    frame.each:SetJustifyH("LEFT")
    -- Each part under its own heading: opening and closing, then flyout buttons.
    local words, F = ns.Arrange.TEXT, ns.Flyouts
    local function Tip(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        -- (a row of what a flyout's keybind or a click does: what its choice does now, UI/Icon.lua I.ActionTip)
        local key = self.tipRow and ns.Arrange.ModKey(self.tipKey) or self.tipKey
        GameTooltip:SetText(self.tipRow and ns.Icon.RowWords(key, true) or self.title)
        for _, line in ipairs(key and ns.Icon.ActionTip(key, nil) or { self.tip }) do
            GameTooltip:AddLine(line, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end
    local function NoTip() GameTooltip:Hide() end
    -- The game's own check box, as the settings page has it, with its tip. Ticked, it is the setting; refused, it
    -- shows what the setting still is. The settings page, if it is there, shows the same.
    local function Box(name, tip, set)
        local box = CreateFrame("CheckButton", nil, optional, "UICheckButtonTemplate")
        local text = box.Text or box.text
        if not text then
            text = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            text:SetPoint("LEFT", box, "RIGHT", GAP / 2, 0)
        end
        text:SetText(name)
        box.words, box.title, box.tip = text, name, tip
        box:SetScript("OnClick", function(self)
            local ok, why = set(self:GetChecked() and true or false)
            if not ok and why then ns.Warn(why) end
            W.Sync()
            ns.Arrange.Boxes()
        end)
        box:SetScript("OnEnter", Tip)
        box:SetScript("OnLeave", NoTip)
        return box
    end
    local A, IT = ns.Arrange, ns.Icon.TEXT
    -- A flyout's style first, as on the settings page (A.BuildStyle)
    frame.styleHead = optional:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    frame.styleHead:SetPoint("TOPLEFT", frame.each, "BOTTOMLEFT", 0, -GAP)
    frame.styleHead:SetText(words.styleHead)
    frame.styleLabel = optional:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.styleLabel:SetText(IT.style)
    frame.style = ns.List.Drop(optional)
    frame.style:SetWidth(A.DropW())
    frame.style.title, frame.style.tipKey = IT.styleName, "style"
    frame.style:HookScript("OnEnter", Tip)
    frame.style:HookScript("OnLeave", NoTip)
    frame.style:SetupMenu(A.FillStyle("style"))
    frame.styleTall = GAP + A.CLICK_STEP
    -- Then keybind and click actions: the settings page's rows (A.BuildClicks), each with its reset button.
    frame.clicksHead = optional:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    frame.clicksHead:SetPoint("TOPLEFT", frame.styleHead, "BOTTOMLEFT", 0, -frame.styleTall)
    frame.clicksHead:SetText(words.clicksHead)
    frame.clicks, frame.clickLabels, frame.resets = {}, {}, {}
    frame.inner, frame.innerResets = {}, {}
    local clickRows, labelW = { "modifier" }, frame.styleLabel:GetStringWidth() or 0
    for _, key in ipairs(A.CLICK_ROWS) do clickRows[#clickRows + 1] = key end
    for _, key in ipairs(clickRows) do
        local label = optional:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        -- (each row's words are its own whatever key is held: the columns' headings say which)
        label:SetText(IT[key])
        labelW = math.max(labelW, label:GetStringWidth() or 0)
        frame.clickLabels[key] = label
    end
    -- (in the same column as the rows under it)
    frame.style:SetPoint("TOPLEFT", frame.styleHead, "BOTTOMLEFT", labelW + GAP, -GAP / 2)
    frame.styleLabel:SetPoint("LEFT", frame.style, "LEFT", -(labelW + GAP), 0)
    for i, key in ipairs(clickRows) do
        local drop = ns.List.Drop(optional)
        drop:SetWidth(A.ClickW())
        -- the key held first, then the two columns' headings, then the four
        drop:SetPoint("TOPLEFT", frame.clicksHead, "BOTTOMLEFT", labelW + GAP,
            -GAP / 2 - (i - 1) * A.CLICK_STEP - (i > 1 and COLUMN_H or 0))
        frame.clickLabels[key]:SetPoint("LEFT", drop, "LEFT", -(labelW + GAP), 0)
        drop.title = IT[key .. "Name"]
        drop.tipKey, drop.tipRow = key, key ~= "modifier"
        drop:HookScript("OnEnter", Tip)
        drop:HookScript("OnLeave", NoTip)
        drop:SetupMenu(key == "modifier" and A.FillMod or A.FillClick(key))
        frame.clicks[key] = drop
        if key ~= "modifier" then
            frame.resets[key] = A.ResetButton(optional, key)
            frame.resets[key]:SetPoint("LEFT", drop, "RIGHT", GAP / 2, 0)
            -- the second column: the same key or click on an ability inside an open flyout, with its own reset
            local inner = A.INNER_OF[key]
            local within = ns.List.Drop(optional)
            within:SetWidth(A.InnerW())
            within:SetPoint("LEFT", frame.resets[key], "RIGHT", COLUMN_GAP, 0)
            within.innerRow = inner
            within:HookScript("OnEnter", A.InnerTip)
            within:HookScript("OnLeave", NoTip)
            if within.SetMotionScriptsWhileDisabled then within:SetMotionScriptsWhileDisabled(true) end
            if within.SetDefaultText then within:SetDefaultText(IT.keySame) end
            within:SetupMenu(A.FillInner(inner))
            frame.inner[inner] = within
            frame.innerResets[inner] = A.ResetButton(optional, inner)
            frame.innerResets[inner]:SetPoint("LEFT", within, "RIGHT", GAP / 2, 0)
        end
    end
    frame.colButton = optional:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    frame.colButton:SetPoint("BOTTOMLEFT", frame.clicks.keyShown, "TOPLEFT", 0, COLUMN_UP)
    frame.colInner = optional:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    frame.colInner:SetPoint("BOTTOMLEFT", frame.inner.inKey, "TOPLEFT", 0, COLUMN_UP)
    -- a line down between the two columns, from their headings to the last row
    frame.divider = optional:CreateTexture(nil, "ARTWORK")
    frame.divider:SetColorTexture(1, 1, 1, DIVIDER_ALPHA)
    frame.divider:SetWidth(DIVIDER_W)
    frame.divider:SetPoint("TOP", frame.resets.keyShown, "TOPRIGHT", COLUMN_GAP / 2, COLUMN_H)
    frame.divider:SetPoint("BOTTOM", frame.resets.clickMiddle, "BOTTOMRIGHT", COLUMN_GAP / 2, -4)
    frame.clicksTall = GAP / 2 + #clickRows * A.CLICK_STEP + COLUMN_H + GAP / 2
    -- Opening and closing: the settings page's boxes and slider, with its text and tips (Options/Arrange.lua).
    frame.closingHead = optional:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    frame.closingHead:SetPoint("TOPLEFT", frame.clicksHead, "BOTTOMLEFT", 0, -frame.clicksTall)
    frame.closingHead:SetText(words.closing)
    frame.hover = Box(words.hover, words.hoverTip, F.SetHover)
    frame.hover:SetPoint("TOPLEFT", frame.closingHead, "BOTTOMLEFT", -4, -GAP / 4)
    frame.away = Box(words.away, words.awayTip, F.SetAway)
    frame.away:SetPoint("TOPLEFT", frame.hover, "BOTTOMLEFT")
    frame.other = Box(words.other, words.otherTip, F.SetOther)
    frame.other:SetPoint("TOPLEFT", frame.away, "BOTTOMLEFT")
    frame.keep = Box(words.keep, words.keepTip, F.SetKeep)
    frame.keep:SetPoint("TOPLEFT", frame.other, "BOTTOMLEFT")
    -- Close a flyout left open: a box like the other two, its slider under it, active only while ticked (W.Sync).
    frame.waitOn = Box(words.close, words.closeTip, function(on)
        return F.SetCloseAfter(on and F.CloseTime() or 0)
    end)
    frame.waitOn:SetPoint("TOPLEFT", frame.keep, "BOTTOMLEFT")
    -- the choice that goes with a box, under it and there only while it is ticked (W.Sync)
    local function Under(box, text, tip, fill)
        local line = CreateFrame("Frame", nil, optional)
        line:SetPoint("TOPLEFT", box, "BOTTOMLEFT", SLIDER_IN, 0)
        local label = line:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        label:SetPoint("LEFT", line, "LEFT")
        label:SetText(text)
        local drop = ns.List.Drop(line)
        drop:SetWidth(CHOICE_W)
        drop:SetPoint("LEFT", label, "RIGHT", GAP, 0)
        drop.title, drop.tip = text, tip
        drop:HookScript("OnEnter", Tip)
        drop:HookScript("OnLeave", NoTip)
        drop:SetupMenu(fill)
        line:SetSize(row - SLIDER_IN, math.max(A.CLICK_STEP, drop:GetHeight() or 0))
        line.drop, line.label = drop, label
        return line
    end
    frame.hoverWith = Under(frame.hover, words.hoverWith, words.hoverWithTip, A.FillHoverWith)
    frame.keepExcept = Under(frame.keep, words.keepExcept, words.keepExceptTip, A.FillKeepExcept)
    -- (frame.wait: frame.close is the window's own x)
    local unnamed
    frame.wait, unnamed = ns.OptionsSlider(optional, "", 1, F.WAIT_HIGH, 1, function(seconds)
        if frame.syncing then return end
        local ok, why = F.SetCloseAfter(seconds)
        if not ok and why then ns.Warn(why) end
        W.Sync()
        ns.Arrange.Boxes()
    end, function(value)
        return words.seconds:format(math.floor((tonumber(value) or 0) + 0.5))
    end)
    unnamed:Hide()
    frame.wait:ClearAllPoints()
    frame.wait:SetPoint("TOPLEFT", frame.waitOn, "BOTTOMLEFT", SLIDER_IN, 0)
    frame.wait:SetWidth(math.min(frame.wait:GetWidth() or row, row - SLIDER_IN - VALUE_ROOM))
    if frame.wait.Slider and frame.wait.Slider.HookScript then
        frame.wait.Slider.title, frame.wait.Slider.tip = words.close, words.closeTip
        frame.wait.Slider:HookScript("OnEnter", Tip)
        frame.wait.Slider:HookScript("OnLeave", NoTip)
    end
    -- the flyouts' bar buttons: the setting the settings page has under General, the same box
    frame.buttonsHead = optional:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    frame.buttonsHead:SetPoint("TOPLEFT", frame.waitOn, "BOTTOMLEFT", 4, -((frame.wait:GetHeight() or 0) + GAP))
    frame.buttonsHead:SetText(TEXT.buttons)
    frame.last = Box(TEXT.last, TEXT.lastTip, F.SetShowLast)
    frame.last:SetPoint("TOPLEFT", frame.buttonsHead, "BOTTOMLEFT", -4, -GAP / 4)
    -- "Automatic flyouts": a second heading of the same kind under the first, shut at first; opened, every
    -- ready-made flyout this character is offered, as on their settings page: picked up by a drag or a click
    local autos = CreateFrame("Button", nil, frame)
    autos:SetSize(wide, TOGGLE)
    autos.toggle = CreateFrame("Button", nil, autos)
    autos.toggle:SetSize(TOGGLE, TOGGLE)
    autos.toggle:SetPoint("LEFT")
    autos.toggle:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight", "ADD")
    autos.label = autos:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    autos.label:SetPoint("LEFT", autos.toggle, "RIGHT", 4, 0)
    autos.label:SetText(TEXT.autos)
    local function FlipAutos() W.Autos(not frame.autosOpen) end
    autos:SetScript("OnClick", FlipAutos)
    autos.toggle:SetScript("OnClick", FlipAutos)
    frame.autos = autos
    local held = CreateFrame("Frame", nil, frame)
    held:SetPoint("TOPLEFT", autos, "BOTTOMLEFT", SET_IN, -GAP)
    held:SetSize(row, 1)
    held:Hide()
    frame.autosHeld = held
    frame.auto = held:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.auto:SetPoint("TOPLEFT", held, "TOPLEFT")
    frame.auto:SetWidth(row)
    frame.auto:SetJustifyH("LEFT")
    frame.auto:SetText(TEXT.auto)
    -- All of them, in lines no wider than the window and in columns: every place one width, as wide as the longest
    -- word of a name asks and the icons' step at least. A name of more words than fit takes two lines.
    local all = Auto.Shown()
    local small = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    small:Hide()
    local place = step
    for _, kind in ipairs(all) do
        for word in kind.name:gmatch("%S+") do
            small:SetText(word)
            place = math.max(place, (small:GetStringWidth() or 0) + GAP)
        end
    end
    local across = math.max(1, math.floor(row / place))
    local lineTall = Art.ICON + NAME_H * 2 + GAP
    frame.icons = {}
    for i, kind in ipairs(all) do
        local column, line = (i - 1) % across, math.floor((i - 1) / across)
        local button = ns.AutoUI.Icon(kind, held)
        button:SetPoint("TOPLEFT", frame.auto, "BOTTOMLEFT", column * place + (place - Art.ICON) / 2,
            -GAP - line * lineTall)
        button.label:SetWidth(place)
        button.label:SetJustifyH("CENTER")
        if button.label.SetWordWrap then button.label:SetWordWrap(true) end
        if button.label.SetMaxLines then button.label:SetMaxLines(2) end
        frame.icons[i] = button
    end
    frame.autoLines, frame.autoLineTall, frame.autoAcross = math.ceil(#all / across), lineTall, across
    -- under them, that one's own can be made in the settings (the Automatic Flyouts page, Make Your Own)
    frame.own = held:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.own:SetPoint("TOPLEFT", frame.auto, "BOTTOMLEFT", 0, -GAP - frame.autoLines * lineTall)
    frame.own:SetWidth(row)
    frame.own:SetJustifyH("LEFT")
    frame.own:SetText(TEXT.own)
    frame.okay = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.okay:SetSize(OKAY_W, OKAY_H)
    frame.okay:SetText(OKAY)
    -- in the middle of its row, as the What's New window has its own
    frame.okay:SetPoint("BOTTOM", frame, "BOTTOM", 0, FOOT)
    frame.okay:SetScript("OnClick", Dismiss)
    -- at the end of what it opens: these and more can be changed any time, and the way to the settings, in the
    -- game's own words
    frame.more = optional:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    frame.more:SetPoint("TOPLEFT", frame.last, "BOTTOMLEFT", 4, -GAP)
    frame.more:SetWidth(row)
    frame.more:SetJustifyH("LEFT")
    frame.more:SetText(TEXT.more:format(GAMEMENU_OPTIONS or "Options", ADDONS or "AddOns"))
    return frame
end

-- as high as its words run to at this client's size of text, with "Optional setup" shut or open
local function Fit()
    local function Tall(line) return line:GetStringHeight() or 0 end
    local height = TITLE + Tall(frame.make) + GAP + Tall(frame.turn) + GAP + Tall(frame.icon) + GAP
        + TOGGLE
    -- what the heading opens is as high as it always is; what it holds is as high as its parts, and scrolls in it
    local holds = Tall(frame.each) + GAP + Tall(frame.styleHead) + frame.styleTall
        + Tall(frame.clicksHead) + frame.clicksTall
        + (frame.hoverWith:IsShown() and frame.hoverWith:GetHeight() or 0)
        + (frame.keepExcept:IsShown() and frame.keepExcept:GetHeight() or 0)
        + Tall(frame.closingHead) + GAP / 4 + (frame.hover:GetHeight() or 0)
        + (frame.away:GetHeight() or 0)
        + (frame.other:GetHeight() or 0) + (frame.keep:GetHeight() or 0) + (frame.waitOn:GetHeight() or 0)
        + (frame.wait:IsShown() and frame.wait:GetHeight() or 0)
        + GAP + Tall(frame.buttonsHead) + GAP / 4 + (frame.last:GetHeight() or 0)
        + GAP + Tall(frame.more)
    frame.optional:SetHeight(holds)
    local scroll = frame.view.scroll
    if scroll and scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
    if frame.setupOpen then height = height + GAP + VIEW_H end
    -- the second heading under it, and its flyouts while it is open
    local autosTall = Tall(frame.auto) + GAP + frame.autoLines * frame.autoLineTall + Tall(frame.own)
    frame.autosHeld:SetHeight(autosTall)
    height = height + GAP + TOGGLE
    if frame.autosOpen then height = height + GAP + autosTall end
    height = height + GAP + OKAY_H + FOOT
    frame:SetSize(frame.wide + EDGE * 2, height)
end

W.TOGGLE_ART = { open = "common-button-dropdown-open", closed = "common-button-dropdown-closed",
    openDown = "common-button-dropdown-openpressed", closedDown = "common-button-dropdown-closedpressed" }
W.TOGGLE_FILE = { open = "Interface\\Buttons\\UI-MinusButton-Up", closed = "Interface\\Buttons\\UI-PlusButton-Up",
    openDown = "Interface\\Buttons\\UI-MinusButton-Down", closedDown = "Interface\\Buttons\\UI-PlusButton-Down" }
-- A heading's toggle, open or shut, as the game's settings list draws its own; clients without that art (TBC
-- Anniversary) get the template's plus and minus.
local function Toggled(toggle, open)
    if Art.Known(W.TOGGLE_ART.closed) then
        toggle:SetNormalTexture(open and W.TOGGLE_ART.open or W.TOGGLE_ART.closed)
        toggle:SetPushedTexture(open and W.TOGGLE_ART.openDown or W.TOGGLE_ART.closedDown)
    else
        toggle:SetNormalTexture(open and W.TOGGLE_FILE.open or W.TOGGLE_FILE.closed)
        toggle:SetPushedTexture(open and W.TOGGLE_FILE.openDown or W.TOGGLE_FILE.closedDown)
    end
end
-- The two headings as they are: one open at a time, the second under what the first opens, and the window refit.
local function Headings()
    Toggled(frame.setup.toggle, frame.setupOpen)
    Toggled(frame.autos.toggle, frame.autosOpen)
    frame.view:SetShown(frame.setupOpen)
    frame.autosHeld:SetShown(frame.autosOpen)
    frame.autos:ClearAllPoints()
    if frame.setupOpen then
        frame.autos:SetPoint("TOPLEFT", frame.view, "BOTTOMLEFT", -SET_IN, -GAP)
    else
        frame.autos:SetPoint("TOPLEFT", frame.setup, "BOTTOMLEFT", 0, -GAP)
    end
    Fit()
end
-- "Optional setup" opened or shut
function W.Setup(open)
    if not frame then return end
    frame.setupOpen = open and true or false
    if frame.setupOpen then frame.autosOpen = false end
    Headings()
end
-- "Automatic flyouts" opened or shut
function W.Autos(open)
    if not frame then return end
    frame.autosOpen = open and true or false
    if frame.autosOpen then frame.setupOpen = false end
    Headings()
end

function W.Owed() return FallensFlyoutsDB ~= nil and FallensFlyoutsDB.welcome == OWED end
function W.Frame() return frame end

-- Its boxes and its slider as the settings are now: as it comes up, after each change made in it, and when one of
-- them is changed on the settings page while it is up.
-- the two lines that tell of a flyout's window, naming the click set to open it now
local function WindowWords()
    local I = ns.Icon
    local named, _, doing = nil, nil, nil
    if I and I.WinClick then named, _, doing = I.WinClick(nil) end
    local tab = I and I.TEXT and I.TEXT.tabAdvanced or ""
    if not named then return TEXT.iconListed, TEXT.eachListed:format(tab) end
    return TEXT.icon:format(named), TEXT.each:format(doing, tab)
end
-- (the settings' home page says the same of a flyout's window)
W.WindowWords = WindowWords
function W.Sync()
    if not frame then return end
    local F = ns.Flyouts
    local icon, each = WindowWords()
    frame.icon:SetText(icon)
    frame.each:SetText(each)
    -- What its keybind and each click do, on a flyout's button and on an ability inside one: each drop down as the
    -- setting is now, and its reset button; the two columns' headings say which key the rows are for.
    local A, AT = ns.Arrange, ns.Arrange.TEXT
    local with = A.Mod() and ns.Icon.TEXT.mods[A.Mod()]
    frame.colButton:SetText(with and AT.colHeld:format(AT.colButton, with) or AT.colButton)
    frame.colInner:SetText(with and AT.colHeld:format(AT.colInner, with) or AT.colInner)
    frame.style:GenerateMenu()
    for _, drop in pairs(frame.clicks) do drop:GenerateMenu() end
    for inner, drop in pairs(frame.inner) do
        drop:SetEnabled(A.InnerKey(inner) ~= nil)
        drop:GenerateMenu()
    end
    A.ResetsOf(frame.resets)
    A.ResetsOf(frame.innerResets)
    frame.last:SetChecked(F.ShowLast())
    frame.hover:SetChecked(F.Hover() and true or false)
    frame.away:SetChecked(F.Away())
    frame.other:SetChecked(F.Other())
    frame.keep:SetChecked(F.Keep() and true or false)
    -- a ticked box's own choice under it, the next box under that
    for _, part in ipairs({ { frame.hover, frame.hoverWith, frame.away, F.Hover() },
        { frame.keep, frame.keepExcept, frame.waitOn, F.Keep() } }) do
        local box, choice, after, on = part[1], part[2], part[3], part[4] and true or false
        choice:SetShown(on)
        choice.drop:GenerateMenu()
        after:ClearAllPoints()
        after:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, on and -choice:GetHeight() or 0)
    end
    -- a flyout left open: its box, and its slider under it only while the box is ticked; what follows moves up
    local timed = F.CloseAfter() ~= nil
    frame.waitOn:SetChecked(timed)
    frame.syncing = true
    frame.wait:SetValue(F.CloseTime())
    frame.syncing = nil
    frame.wait:SetShown(timed)
    frame.buttonsHead:ClearAllPoints()
    frame.buttonsHead:SetPoint("TOPLEFT", frame.waitOn, "BOTTOMLEFT", 4,
        -((timed and frame.wait:GetHeight() or 0) + GAP))
    Fit()
end

-- the window, up now; not in a fight, where nothing can be put on a bar
function W.Show()
    if InCombatLockdown() then return false end
    Build()
    frame.make:SetText(PadMode() and TEXT.makePad or TEXT.make)
    frame.turn:SetText(PadMode() and TEXT.turnPad or TEXT.turn)
    W.Sync()
    -- where it first stands, with "Optional setup" shut; dragged or opened, it stays so until it is closed
    if not frame:IsShown() then
        frame:ClearAllPoints()
        frame:SetPoint("TOP", UIParent, "TOP", 0, -FROM_TOP)
        frame.autosOpen = false
        W.Setup(false)
    else
        Fit()
    end
    frame:Show()
    return true
end

-- taken down without a word from the player: still owed
function W.Hide()
    if frame then frame:Hide() end
end

-- Shown when it is owed. In a fight it waits for the fight's end.
function W.Check()
    if not W.Owed() then return false end
    if InCombatLockdown() then
        waiting = true
        return false
    end
    waiting = nil
    return W.Show()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function()
    if waiting then W.Check() end
end)

-- Another addon that walks a new player through a setup of its own says so before the login: a new install then
-- owes no window and has no news to hear. The call names no addon.
local held
FallensFlyoutsAPI = FallensFlyoutsAPI or {}
function FallensFlyoutsAPI.HoldWelcome() held = true end

ns.OnStart(function()
    local db = FallensFlyoutsDB
    -- judged once: saved data that holds a flyout is not a new install
    if db.welcome ~= OWED and db.welcome ~= DONE then
        local has = false
        if type(db.library) == "table" and #db.library > 0 then has = true end
        for _, profile in pairs(db.profiles or {}) do
            local flyouts = type(profile) == "table" and profile.flyouts
            if type(flyouts) == "table" and #flyouts > 0 then has = true end
        end
        db.welcome = has and DONE or OWED
    end
    if db.welcome == OWED and held then db.welcome, db.seenVersion = DONE, W.Version() end
    if db.welcome == OWED then C_Timer.After(WAIT, W.Check) end
end)

-- After an update, once per account: a chat line with the icon, name and a What's New link.
-- W.CHANGES mirrors CHANGELOG.md (tools/changes.py, a test checks); controllers use Feedback's What's New.
do
    local ICON = "|TInterface\\AddOns\\FallensFlyouts\\media\\icon:16:16|t"
    local LINK = "addon:FallensFlyouts:changes"
    local SAY = {
        thanks = "%s Thanks for updating Fallen's Flyouts to v%s. %s's what changed.",
        here = "Here",
        title = "What's New in Fallen's Flyouts",
        none = "Nothing is written down for this version.",
    }
    W.UPDATE = SAY
    -- the link's own color, as the game draws a link that opens a window of its own
    local LINK_COLOR = "|cff71d5ff"
    -- the window: its width and its greatest height, and how long after the login the line comes, under the
    -- game's own lines
    local NEWS_W, NEWS_H, SAY_AFTER = 560, 440, 6

    function W.Version()
        local get = C_AddOns and C_AddOns.GetAddOnMetadata
        local ok, version = pcall(get, "FallensFlyouts", "Version")
        return ok and type(version) == "string" and version or "?"
    end

    -- whether version a comes after version b, number by number
    local function Newer(a, b)
        local x, y = {}, {}
        for n in tostring(a):gmatch("%d+") do x[#x + 1] = tonumber(n) end
        for n in tostring(b):gmatch("%d+") do y[#y + 1] = tonumber(n) end
        for i = 1, math.max(#x, #y) do
            local p, q = x[i] or 0, y[i] or 0
            if p ~= q then return p > q end
        end
        return false
    end
    W.Newer = Newer

    -- what changed after `from` up to the version in use (or `upTo`), newest first; without `from`, that
    -- version's alone
    function W.Since(from, upTo)
        local now, out = upTo or W.Version(), {}
        for _, entry in ipairs(W.CHANGES or {}) do
            local notLater = not Newer(entry.version, now)
            local after = from and Newer(entry.version, from) or (not from and entry.version == now)
            if notLater and after then out[#out + 1] = entry end
        end
        return out
    end

    -- The chat line. `as`: the version it names when not the one in use (a dev preview).
    function W.Announce(from, as)
        local link = ("|H%s:%s:%s|h%s[%s]|r|h"):format(LINK, from or "", as or "", LINK_COLOR, SAY.here)
        DEFAULT_CHAT_FRAME:AddMessage(SAY.thanks:format(ICON, as or W.Version(), link))
    end

    local news
    -- What's New list spacing: marker, indent, line and version gaps, scroll bar inset.
    local MARK, INDENT, LINE_GAP, VERSION_GAP, BAR_EDGE = "-", 14, 4, 10, 6
    -- the window's height besides its list: the title above it, and the Okay row below it
    local AROUND = (TITLE - EDGE) + FOOT + OKAY_H + GAP
    W.NEWS_AROUND = AROUND
    local function BuildNews()
        if news then return news end
        news = CreateFrame("Frame", "FallensFlyoutsWhatsNew", UIParent, "DefaultPanelFlatTemplate")
        news:Hide()
        news:SetFrameStrata("DIALOG")
        news:SetToplevel(true)
        news:SetMovable(true)
        news:SetClampedToScreen(true)
        news:EnableMouse(true)
        news:RegisterForDrag("LeftButton")
        news:SetScript("OnDragStart", function(self) self:StartMoving() end)
        news:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        news:SetSize(NEWS_W, NEWS_H)
        -- Opaque ground under the panel art, whose own ground lets the world show through.
        local ground = news:CreateTexture(nil, "BACKGROUND", nil, -8)
        if news.Bg then
            ground:SetAllPoints(news.Bg)
        else
            ground:SetPoint("TOPLEFT", news, "TOPLEFT", 4, -4)
            ground:SetPoint("BOTTOMRIGHT", news, "BOTTOMRIGHT", -4, 4)
        end
        ground:SetColorTexture(0, 0, 0, 1)
        news.ground = ground
        local title = news.TitleContainer and news.TitleContainer.TitleText
        if not title then
            title = news:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            title:SetPoint("TOP", news, "TOP", 0, -GAP / 2)
        end
        title:SetText(SAY.title)
        news.close = CreateFrame("Button", nil, news, "UIPanelCloseButtonDefaultAnchors")
        news.close:SetScript("OnClick", function() news:Hide() end)
        news.okay = CreateFrame("Button", nil, news, "UIPanelButtonTemplate")
        news.okay:SetSize(OKAY_W, OKAY_H)
        news.okay:SetText(OKAY)
        -- Okay centered in its row.
        news.okay:SetPoint("BOTTOM", news, "BOTTOM", 0, FOOT)
        news.okay:SetScript("OnClick", function() news:Hide() end)
        -- what changed scrolls, as the settings pages do
        news.page = CreateFrame("Frame", nil, news)
        news.page:SetPoint("TOPLEFT", news, "TOPLEFT", 0, -TITLE + EDGE)
        news.page:SetPoint("BOTTOMRIGHT", news, "BOTTOMRIGHT", 0, FOOT + OKAY_H + GAP)
        news.content = ns.OptionsScroller(news.page)
        -- the scroll bar inside the dark ground, as far from its top as from its bottom
        local bar = news.page.bar
        if bar then
            bar:ClearAllPoints()
            bar:SetPoint("TOPRIGHT", ground, "TOPRIGHT", -BAR_EDGE, -BAR_EDGE)
            bar:SetPoint("BOTTOMRIGHT", ground, "BOTTOMRIGHT", -BAR_EDGE, BAR_EDGE)
        end
        news.rows, news.marks = {}, {}
        return news
    end

    -- what changed, as the rows of a list: each version's heading, each part's heading, and each line
    function W.ChangesRows(entries)
        local rows = {}
        for _, entry in ipairs(entries) do
            rows[#rows + 1] = { head = true, version = true,
                text = ("|cffffd100v%s|r  |cff9d9d9d%s|r"):format(entry.version, entry.date or "") }
            for _, part in ipairs(entry.parts) do
                rows[#rows + 1] = { head = true, text = "|cffffd100" .. part.name .. "|r" }
                for _, item in ipairs(part.items) do rows[#rows + 1] = { text = item } end
            end
        end
        if #rows == 0 then rows[1] = { head = true, text = SAY.none } end
        return rows
    end
    -- the same as words, a row to a line
    function W.ChangesText(entries)
        local out = {}
        for _, row in ipairs(W.ChangesRows(entries)) do out[#out + 1] = (row.head and "" or MARK .. " ") .. row.text end
        return table.concat(out, "\n")
    end

    -- Rows wrap under their own start; the window grows to NEWS_H, then scrolls (no bar until needed).
    local function LayNews(rows)
        local content = news.content
        local wide = content:GetWidth() or 0
        if wide < 200 then wide = NEWS_W - 24 end
        local y = -GAP
        for i, row in ipairs(rows) do
            local words, mark = news.rows[i], news.marks[i]
            if not words then
                words = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
                words:SetJustifyH("LEFT")
                words:SetSpacing(2)
                mark = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
                news.rows[i], news.marks[i] = words, mark
            end
            if row.version and i > 1 then y = y - VERSION_GAP end
            local x = row.head and EDGE or EDGE + INDENT
            words:ClearAllPoints()
            words:SetPoint("TOPLEFT", content, "TOPLEFT", x, y)
            words:SetWidth(wide - x - EDGE)
            words:SetText(row.text)
            words:Show()
            mark:ClearAllPoints()
            mark:SetPoint("TOPLEFT", content, "TOPLEFT", EDGE, y)
            mark:SetText(MARK)
            mark:SetShown(not row.head)
            y = y - (words:GetStringHeight() or 12) - LINE_GAP
        end
        for i = #rows + 1, #news.rows do
            news.rows[i]:Hide()
            news.marks[i]:Hide()
        end
        local tall = math.ceil(-y - LINE_GAP + GAP)
        content:SetHeight(tall)
        news:SetHeight(math.min(NEWS_H, tall + AROUND))
        local scroll = news.page.scroll
        if scroll and scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
    end
    W.NEWS_H = NEWS_H

    -- the window, with what changed since `from`
    function W.ShowChanges(from, upTo)
        BuildNews()
        local entries = W.Since(from, upTo)
        local rows = W.ChangesRows(entries)
        news.said = W.ChangesText(entries)
        if not news:IsShown() then
            news:ClearAllPoints()
            news:SetPoint("TOP", UIParent, "TOP", 0, -FROM_TOP)
        end
        news:Show()
        LayNews(rows)
        -- once more when the window has its width
        C_Timer.After(0, function() LayNews(rows) end)
        return news
    end
    function W.News() return news end
    -- what the window says, as words
    function W.NewsText() return news and news.said or "" end

    -- the link clicked in chat (the game hands an addon's links on through its event registry)
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("SetItemRef", function(_, link)
            local kind, addon, what, from, as = strsplit(":", tostring(link))
            if kind == "addon" and addon == "FallensFlyouts" and what == "changes" then
                xpcall(W.ShowChanges, geterrorhandler(), from ~= "" and from or nil, as ~= "" and as or nil)
            end
        end, W)
    end

    -- Once for the account, after the window above has judged whether this is someone new.
    ns.OnStart(function()
        local db = FallensFlyoutsDB
        local now, seen = W.Version(), db.seenVersion
        db.seenVersion = now
        if db.welcome == OWED or seen == now then return end
        -- an older version put back: nothing new to tell
        if seen and not Newer(now, seen) then return end
        C_Timer.After(SAY_AFTER, function() W.Announce(seen) end)
    end)
end

-- What changed in each version, newest first: CHANGELOG.md's, written here by tools/changes.py.
-- BEGIN generated: changes (tools/changes.py, from CHANGELOG.md)
W.CHANGES = {
    { version = "1.26.0", date = "2027-01-02", parts = {
        { name = "Added", items = {
            "New \"Casts on tap, opens on hold\" choice for \"Keybind action\" on the General page, for a flyout " ..
                "where you mostly use the ability on its button but want the rest one key away. A tap of the " ..
                "flyout's key casts the ability its button shows. Held a moment longer, the flyout opens, so you " ..
                "can press another ability's key, or on a radial flyout point the mouse at one and let go. Let go " ..
                "with nothing picked and it closes with nothing cast. For one flyout, right-click its button and " ..
                "set \"Keybind action\" on the \"Settings (this flyout)\" tab.",
            "New \"Health Potions\" and \"Mana Potions\" on the Automatic Flyouts page: ready-made flyouts of the " ..
                "potions in your bags that give health, and of those that give mana.",
            "Flyouts you make under \"Make Your Own\" on the Automatic Flyouts page can be narrowed to the " ..
                "items you mean, for when a ready-made kind holds more than you want. Type words in \"Must say\" " ..
                "and only items whose name or tooltip holds one of them go in, such as protection for your " ..
                "protection potions. \"Must not say\" keeps items out. \"Holds now\" shows what the flyout would " ..
                "hold as you type, and a click on an item there leaves that one out. The gear on one of yours " ..
                "changes what it holds, and a new \"Any usable item\" kind reaches items the other kinds do not.",
        } },
        { name = "Fixed", items = {
            "After a login or /reload in the middle of a fight, a flyout key set to \"Casts the ability shown\" " ..
                "casts the ability on its button. Before, on bars other than Action Bar 1 it could do nothing " ..
                "until the fight ended.",
        } },
    } },
    { version = "1.25.0", date = "2026-12-31", parts = {
        { name = "Added", items = {
            "New \"Remake conjured items\" setting on the General page, for mages and warlocks who keep a Mana " ..
                "Gem, a Healthstone or conjured food or water in a flyout made by hand. With it on, when you run " ..
                "out of the item, its icon casts the spell that makes it, if your character knows that spell, and " ..
                "uses the item again once you have one. If you use up your last one in a fight, the icon changes " ..
                "when the fight ends. For one flyout, right-click its button and set \"Remake conjured items\" on " ..
                "the \"Settings (this flyout)\" tab.",
        } },
    } },
    { version = "1.24.0", date = "2026-12-31", parts = {
        { name = "Added", items = {
            "New \"Pet Commands\" automatic flyout on the Automatic Flyouts page, for characters with a pet. It " ..
                "puts everything on your pet's action bar (Attack, Follow, Stay, its stances and its abilities) " ..
                "on one bar button. When you switch pets or change what is on that bar, the flyout changes with " ..
                "it.",
            "New \"Item count size\" setting on the General page, for when the numbers on item icons are hard " ..
                "to read. It makes the numbers that show how many you have larger or smaller, from 50% to 200%. " ..
                "For one flyout, right-click its button and set \"Item counts\" on the \"Settings (this flyout)\" " ..
                "tab.",
        } },
    } },
    { version = "1.23.0", date = "2026-12-30", parts = {
        { name = "Added", items = {
            "New \"Professions\" automatic flyout on the Automatic Flyouts page. It puts your professions on " ..
                "one bar button, along with what goes with them, such as Smelting, Disenchant and the cooking " ..
                "campfire, so they no longer take a button each. A profession you learn later is added by itself.",
            "New \"Hearthstones\" automatic flyout. It holds your Hearthstone, the toys you own that take its " ..
                "place, and Astral Recall if you are a shaman. A new hearthstone toy is added by itself.",
        } },
        { name = "Fixed", items = {
            "With a bar addon such as Bartender4, two flyouts saved on the same bar button caused a small " ..
                "stutter every second and closed any open flyout right away. The flyouts now stay open and the " ..
                "stutter is gone.",
        } },
    } },
    { version = "1.22.0", date = "2026-12-29", parts = {
        { name = "Added", items = {
            "New \"Target Markers\" automatic flyout on the Automatic Flyouts page. It puts the eight target " ..
                "markers (skull, cross and the rest) on one bar button, so you can mark targets for your group " ..
                "without the right-click menu. Each icon sets its marker on your target or takes it off again, " ..
                "and with no target the marker goes on you. Drag it onto an action bar like the other automatic " ..
                "flyouts.",
            "New \"World Markers\" automatic flyout, on game versions that have world markers. It holds the " ..
                "eight world markers and one icon that clears them all. Each icon sets its marker on the ground " ..
                "or takes it off again.",
        } },
    } },
    { version = "1.21.0", date = "2026-12-29", parts = {
        { name = "Added", items = {
            "New \"Hide spells I have not learned\" setting on the General page, off by default. A flyout can " ..
                "hold a spell your character does not have, such as a talent from your other spec or a spell an " ..
                "alt sharing your profile has not trained yet. Until now it showed grayed. With the setting on, " ..
                "it is left out of the flyout and comes back by itself once the character has it. For one flyout, " ..
                "right-click its button and set \"Spells not learned\" on the \"Settings (this flyout)\" tab.",
        } },
    } },
    { version = "1.20.0", date = "2026-12-29", parts = {
        { name = "Added", items = {
            "New \"Standard flyout\", \"Dark\", \"Class color\" and \"Custom\" choices for \"Ring style\" under " ..
                "\"Size and background\" on the General page. \"Standard flyout\" gives a ring the see-through dark " ..
                "background and thin gray border of a \"Standard\" flyout. \"Dark\" is a black background with a " ..
                "thin gray border, and \"Class color\" a black background with a border in your class color. For " ..
                "one flyout, right-click its button and set \"Ring style\" on the \"Settings (this flyout)\" tab.",
            "The \"Custom\" ring style has colors of your own. With it picked, a \"Ring colors\" row appears " ..
                "under \"Ring style\", with a color and an opacity each for the background and the border.",
            "New \"Show a ring's border\" setting beside \"Ring style\". With it off, a ring keeps its background " ..
                "and has no border around it. It does not apply to the \"Gamepad\" and \"No background\" ring " ..
                "styles. For one flyout, right-click its button and set \"Ring border\" on the \"Settings (this " ..
                "flyout)\" tab.",
        } },
    } },
    { version = "1.19.0", date = "2026-12-28", parts = {
        { name = "Added", items = {
            "New \"Flyout's inner abilities\" column under \"Keybind and clicks\" on the General page. It sets " ..
                "what a key or a click does on an ability inside an open flyout: \"Casts it\", as before, or \"Puts " ..
                "it on the button\", which shows it on the flyout's button and casts nothing. \"Modifier\" applies " ..
                "to its clicks too, and each flyout can have its own on its \"Settings (this flyout)\" tab.",
            "New \"Copy from another spec or character\" section on the Your Flyouts page. Pick another spec or " ..
                "character in \"Copy bars from\" and press Copy, and its flyouts go on the same buttons of the bars " ..
                "you are on. A button that holds something else is left as it is.",
            "New FAQ page in the settings, with answers to common questions and a search box. /ff faq opens " ..
                "it.",
            "The first-install window has a new \"Automatic flyouts\" section that lists every automatic " ..
                "flyout, ready to drag onto a bar.",
            "A code from \"Export and import\" can now hold one character's bars alone. Tick that character " ..
                "alone in \"Include\" and pick its bars in the list that appears under it.",
        } },
        { name = "Changed", items = {
            "\"Keybind and clicks\" on the General page is now a table with two columns, \"Flyout button\" and " ..
                "\"Flyout's inner abilities\". Each choice in its lists has a tooltip that says what it does.",
            "\"Chooses the ability shown\" is no longer a choice for \"Keybind action\" and the click actions. " ..
                "\"Puts it on the button\" in the new column replaces it. If you had it set, that keybind or click " ..
                "now opens the flyout, and \"Puts it on the button\" is set for you in the new column.",
        } },
    } },
    { version = "1.18.0", date = "2026-12-27", parts = {
        { name = "Added", items = {
            "New \"Chooses the ability shown\" choice for \"Keybind action\" and the click actions. On a flyout " ..
                "that shows the last used ability on its button, it opens the flyout so you can choose the " ..
                "ability the button shows, and the icon you pick is not cast.",
            "New \"Casts a random icon\" choice for \"Keybind action\" and the click actions. It casts one of the " ..
                "flyout's icons at random without opening the flyout, and never the same icon twice in a row.",
            "New \"Nested flyouts\" setting on the General page. With it on, an icon in a flyout can hold a " ..
                "flyout of its own, which opens sideways from it. Out of combat, drag an ability onto the + " ..
                "beside an icon of an open flyout to make one. This works with the \"Standard\" flyout style.",
        } },
        { name = "Changed", items = {
            "A flyout icon you lack the mana, rage or energy for now takes the same color as your action bar " ..
                "buttons when another addon colors them. Before, it was always the game's own blue.",
        } },
    } },
    { version = "1.17.0", date = "2026-12-25", parts = {
        { name = "Added", items = {
            "You can now make a new flyout in combat. Drag a spell, item or macro onto the + of a bar button, " ..
                "as you do out of combat. This works with the \"Standard\" flyout style, for up to two new flyouts " ..
                "per fight in each direction your flyouts open.",
            "In combat, dragging an ability onto a flyout's + or over an open flyout now shows where the " ..
                "ability will go, as out of combat. The icons move apart where it will go in, and an icon it will " ..
                "replace lights up.",
        } },
        { name = "Fixed", items = {
            "In combat, an icon dragged out of a flyout now goes where you let go of it. Before, letting go " ..
                "did nothing and you had to click again to place it.",
            "In combat, a flyout you have open now stays in front of your action bars while you drag an " ..
                "ability to it. Before, the bars covered it.",
            "In combat, clicking an icon in a flyout with an ability on your cursor no longer casts that icon " ..
                "and drops the ability. If it came out of that flyout, the click puts it back in. Otherwise it " ..
                "stays on your cursor and a red line tells you to drag it in.",
            "Moving a flyout's button to another slot in combat now takes the flyout along when another " ..
                "flyout starts with the same ability. Before, it could stay behind until combat ended.",
        } },
    } },
    { version = "1.16.1", date = "2026-12-24", parts = {
        { name = "Fixed", items = {
            "Fixed a \"FontString:SetPoint()\" error on a flyout button that shows the last used ability, seen " ..
                "on action bars from other addons.",
        } },
    } },
    { version = "1.16.0", date = "2026-12-24", parts = {
        { name = "Added", items = {
            "New \"Flyout direction\" setting on the General page. It sets the default direction your flyouts " ..
                "open in, for all action bars or bar by bar. You can still change a single flyout by hovering " ..
                "over it while it is open and dragging the icon that appears at its end.",
            "You can now lock a single flyout, so nothing dragged onto it changes it. Right-click its button " ..
                "and set \"Lock\" on the \"Settings (this flyout)\" tab. You can still lock them all at once with " ..
                "\"Lock flyouts\" on the General page or /ff lock.",
        } },
    } },
    { version = "1.15.0", date = "2026-12-24", parts = {
        { name = "Added", items = {
            "New \"Quest Items\" automatic flyout. It holds the quest items in your bags that you can use. Drag " ..
                "it onto a bar from the Automatic Flyouts page.",
        } },
        { name = "Fixed", items = {
            "Flyouts no longer disappear when another addon covers the game's action bars with its own and " ..
                "leaves the game's bars invisible underneath. Ones that already disappeared this way come back to " ..
                "their buttons.",
            "After you take a flyout off your bars, dragging its spell from the spellbook back to the same " ..
                "button no longer brings the flyout back.",
        } },
    } },
    { version = "1.14.1", date = "2026-12-23", parts = {
        { name = "Fixed", items = {
            "Flyouts on another addon's action bars no longer disappear when you log in and that addon's " ..
                "buttons take a few seconds to load. Ones that already disappeared this way come back to their " ..
                "buttons.",
        } },
    } },
    { version = "1.14.0", date = "2026-12-23", parts = {
        { name = "Added", items = {
            "New \"Keep a flyout open when another opens\" setting on the General page, so several flyouts can " ..
                "be open at once. It is off by default, and a flyout can have its own choice in its window. While " ..
                "it is on, the keys and controller buttons for icons inside flyouts are off, and you pick the " ..
                "icons with the mouse. The keys you set are kept and work again when you turn it off.",
        } },
        { name = "Fixed", items = {
            "In gamepad mode, using one of the addon's drop downs no longer leads to \"Fallen's Flyouts has " ..
                "been blocked from an action only available to the Blizzard UI\" and controller bars that stop " ..
                "working until a reload.",
            "On a controller's action bars, flyouts now appear on their buttons as soon as you change the " ..
                "bar's page, instead of a moment later.",
        } },
    } },
    { version = "1.13.0", date = "2026-12-21", parts = {
        { name = "Added", items = {
            "New \"Number icons left to right\" setting on the Keybindings page. A flyout that opens to the " ..
                "left then reads 1, 2, 3 from its left end. It is off by default, and each flyout can have its " ..
                "own choice in its window.",
        } },
        { name = "Changed", items = {
            "On action bars with round or rounded buttons, the icons inside a flyout now have the same shape " ..
                "as the button it opens from.",
        } },
        { name = "Fixed", items = {
            "Flyouts no longer go missing after you switch talent specs or loadouts. When you switch back, " ..
                "each one is on the button it had in that spec.",
            "Removing a flyout in one talent spec or loadout no longer removes it from the others.",
            "Setting a \"Default flyout binds\" key, such as Q or E, no longer takes that key off your action " ..
                "bars. It picks an icon only while a flyout is open. A bar key that was already lost has to be " ..
                "set again once.",
            "An icon you choose for a flyout now has the same shape as the rest of your action bar's buttons, " ..
                "instead of staying square.",
        } },
    } },
    { version = "1.12.0", date = "2026-12-20", parts = {
        { name = "Added", items = {
            "New \"Lock flyouts\" setting on the General page, or type /ff lock and /ff unlock. While locked, " ..
                "nothing dragged onto a flyout is added to it or swapped in, in combat too, and no + appears. A " ..
                "flyout's own icons can still be moved and dragged off.",
        } },
        { name = "Fixed", items = {
            "Pressing a flyout's icon for an aspect, form, stealth or any other spell that is already on now " ..
                "turns it off, as it does on an action bar.",
            "While one of those spells is on, its icon in the flyout now changes the way the action bar's " ..
                "does, and so does the icon of a macro that casts it.",
            "With \"Show the last used ability on its button\" on, turning one of those spells off now shows " ..
                "the turn-off icon on the button. Turning it on shows the spell's own icon.",
            "Opening Edit Mode after right-clicking a flyout no longer causes party frame errors.",
        } },
    } },
    { version = "1.11.0", date = "2026-12-18", parts = {
        { name = "Added", items = {
            "Fallen's Flyouts now runs on Classic Era (Season of Discovery and Hardcore too), TBC " ..
                "Anniversary, and MoP Classic.",
            "A new \"Reset All Settings\" button at the top of the settings puts every setting back to its " ..
                "default. Your flyouts stay, with their own settings and keybinds.",
            "A flyout's \"Settings (this flyout)\" tab has a \"Reset Settings\" button for that flyout alone, and " ..
                "a search box.",
        } },
        { name = "Changed", items = {
            "A flyout's keybind and each click on its button now offer the same five choices. A click can " ..
                "cast its icons in sequence while the keybind opens the flyout, and the keybind can open the " ..
                "editor or do nothing.",
            "\"Casts its icons in turn\" is now named \"Casts its icons in sequence\".",
            "Settings search now looks for what you type as a whole. It also finds a setting by one of its " ..
                "choices and shows which one, like \"Keybind action -> Casts its icons in sequence\".",
        } },
        { name = "Fixed", items = {
            "Spamming a keybind set to \"Casts its icons in sequence\" could start a spell with a cast time a " ..
                "second time before moving on. It now moves to the next icon as soon as the cast begins.",
            "The red out-of-range tint on a flyout now checks whoever the cast will land on. That is you with " ..
                "the Self Cast key held, your focus with the Focus Cast key held, or your mouseover with " ..
                "Mouseover Cast on.",
            "Conjured items that do not stack, such as Mana Gems and Healthstones, now show their count on a " ..
                "flyout's icons and on its button, as they do on an action bar.",
        } },
    } },
    { version = "1.10.1", date = "2026-12-17", parts = {
        { name = "Fixed", items = {
            "On a controller, B picks the icon on the right of a flyout that uses the face buttons again. In " ..
                "1.10.0 that icon was on the D-pad's right. Cast from the flyout or press its button again to " ..
                "close it.",
        } },
    } },
    { version = "1.10.0", date = "2026-12-17", parts = {
        { name = "Added", items = {
            "New radial flyouts. A flyout can now open as a ring of icons around its button, at your mouse, " ..
                "or at the center of the screen. Pick one under \"Flyout style\" in the settings.",
            "Hold a radial flyout's key, point the mouse toward an icon, and let go to cast it. A click on " ..
                "its button opens it too.",
            "Radial flyouts have their own looks. \"Ring style\" changes the background, \"Ring radius\" moves " ..
                "the icons in or out, and \"Center icon\" resizes or hides the one in the middle.",
            "A flyout's keybind can do something different with Shift, Ctrl, or Alt held. Pick the key under " ..
                "\"Modifier\". The flyout then uses that key combination instead of whatever it was bound to.",
            "The arrow on a flyout's button can now be hidden, or shown only on mouseover. Look for \"Flyout " ..
                "indicator\".",
            "Every settings page has a search box at the top right.",
        } },
        { name = "Changed", items = {
            "Each mouse button now has its own Shift, Ctrl, and Alt actions. Before, one action covered all " ..
                "three buttons.",
            "Casting a flyout's icons in turn is now a choice under \"Keybind action\", and you can set it for " ..
                "every flyout at once.",
            "With \"Hide items I have none of\" on, those items now show grayed out while you edit a flyout or " ..
                "drag something.",
            "Tooltip hints can now be turned off for a single flyout.",
            "On a controller, B now closes a flyout instead of picking an icon on some of them.",
        } },
        { name = "Fixed", items = {
            "A click set to \"Casts the ability shown\" now runs macros too. It did nothing when the ability " ..
                "shown was a macro.",
            "A flyout's button showing the last item you used now shows how many you have. The number could " ..
                "be missing.",
            "The settings pages no longer start expanded in the Options list after every reload.",
        } },
    } },
    { version = "1.9.3", date = "2026-12-16", parts = {
        { name = "Fixed", items = {
            "Flyouts on ConsolePort and Bartender4 buttons that change while a trigger or modifier is held " ..
                "are ready the moment it's held, instead of a second later.",
            "With L2 held and a flyout open, its icons' D-pad and face buttons can no longer close it instead " ..
                "of casting.",
            "Flyouts made on the game's action bars before Bartender4 was turned on can no longer stay hidden " ..
                "from its button for the same slot.",
            "Hidden drop-down menus in the settings can no longer leave their arrows behind.",
        } },
    } },
    { version = "1.9.2", date = "2026-12-15", parts = {
        { name = "Added", items = {
            "A \"Backups\" page, also opened with \"/ff backups\", brings back flyouts deleted in the last 30 " ..
                "days, and your flyouts as they were on recent days.",
            "\"Open a flyout on mouseover\" has a new \"Only while holding\" option for Alt, Ctrl, or Shift.",
            "\"Keep a flyout open after casting from it\" can let a right-click or a left-click close the " ..
                "flyout.",
        } },
        { name = "Fixed", items = {
            "Flyouts on the gamepad bar's top row can no longer open behind its trigger buttons.",
        } },
    } },
    { version = "1.9.1", date = "2026-12-14", parts = {
        { name = "Changed", items = {
            "A flyout whose ability is taken off the bars waits on its button again, as it did before 1.9.0.",
        } },
        { name = "Fixed", items = {
            "Flyouts can no longer disappear after logging in.",
        } },
    } },
    { version = "1.9.0", date = "2026-12-14", parts = {
        { name = "Added", items = {
            "With a controller, a flyout's window now has the game's hint bar under it, the D-pad moves " ..
                "around it, and A, X, Y, and B do what the hint bar says.",
            "With a controller, RB in \"Edit Flyout\" opens a flyout's window right away, over Edit Action Bar.",
            "A flyout's \"Settings (this flyout)\" tab has a row each for \"Ctrl-click action\", \"Alt-click " ..
                "action\", and \"Shift-click action\".",
        } },
        { name = "Changed", items = {
            "With a controller, new flyouts pick with the D-pad wherever their button is, unless \"New flyouts " ..
                "pick with\" says otherwise. Flyouts you have keep how they pick.",
            "The selected icon in \"Edit Flyout\" is easier to see.",
            "Edit Action Bar shows a flyout's button with the same icon as the action bar.",
            "A flyout whose ability is taken off the bars is now removed, instead of waiting on its button " ..
                "for the ability to come back.",
        } },
        { name = "Fixed", items = {
            "A flyout unbound in Edit Action Bar can no longer come back when its ability is bound to the " ..
                "same button again.",
        } },
    } },
    { version = "1.8.3", date = "2026-12-13", parts = {
        { name = "Fixed", items = {
            "A flyout with \"Its key casts its icons in turn\" can no longer raise an error when its target's " ..
                "buffs change near a fight.",
        } },
    } },
    { version = "1.8.2", date = "2026-12-12", parts = {
        { name = "Changed", items = {
            "\"/ff status\" opens the status report in a window of its own, ready to copy, and \"/ff feedback\" " ..
                "opens the Feedback page.",
        } },
        { name = "Fixed", items = {
            "Conjured Crystal Water is in the Drink flyout, not the Food one.",
            "A bar button can no longer stop showing its cooldown after the flyout on it is removed.",
        } },
    } },
    { version = "1.8.1", date = "2026-12-12", parts = {
        { name = "Added", items = {
            "An open flyout's icons have the green border of equipped items, as the action bars do.",
        } },
        { name = "Fixed", items = {
            "With \"Show the last used ability on its button\" on, a flyout's button showing an equipped item " ..
                "can no longer be missing the green border.",
            "Items you can equip are no longer grayed out in a flyout as if they could not be used.",
        } },
    } },
    { version = "1.8.0", date = "2026-12-12", parts = {
        { name = "Added", items = {
            "A new setting, \"Keep a flyout open after casting from it\", leaves a flyout open after a cast, so " ..
                "you can cast several in a row.",
            "A new setting, \"Automatically keybind flyouts\", can be turned off so an open flyout's icons take " ..
                "no keys.",
        } },
        { name = "Changed", items = {
            "\"Automatic Flyouts\" has its own page in the settings again.",
            "\"Flyout keybindings\" is now on its own page, \"Keybindings\".",
        } },
        { name = "Fixed", items = {
            "Renaming the macro of an automatic flyout can no longer stop it from working.",
        } },
    } },
    { version = "1.7.0", date = "2026-12-11", parts = {
        { name = "Added", items = {
            "A new setting, \"Keybind action\", lets a flyout's keybind cast the ability its button shows " ..
                "instead of opening the flyout.",
            "A new setting, \"Scroll on its button to change the ability shown\", changes the ability a " ..
                "flyout's button shows with the mouse wheel, without opening the flyout.",
            "A new setting, \"Modifier-click actions\", sets what a click on a flyout's button does with Ctrl, " ..
                "Alt, or Shift held.",
            "Each keybind and click setting now has a button beside it that resets it to the default.",
        } },
        { name = "Changed", items = {
            "The click settings are now \"Left-click action\", \"Right-click action\", and \"Middle-click action\", " ..
                "each with a list of what that click does. Clicks set in 1.6.0 carry over.",
            "The \"Advanced settings\" tab of a flyout's window is now \"Settings (this flyout)\".",
            "The General page now says where to change settings for a single flyout.",
            "The first-install window's \"Optional setup\" now opens with the keybind and click settings.",
            "Headings on the settings pages now have a line under them.",
            "Flyouts now use less CPU, most of all in combat.",
        } },
        { name = "Fixed", items = {
            "The \"Flyout size\" and \"Background opacity\" sliders no longer stutter while dragged.",
        } },
    } },
    { version = "1.6.0", date = "2026-12-10", parts = {
        { name = "Added", items = {
            "A new setting, \"Help a friend, harm an enemy\", in a flyout's \"Advanced settings\" tab. A flyout " ..
                "of one helpful and one harmful spell casts the right one from its key, with no macro to write.",
            "New settings under \"Clicks on a flyout's button\" choose which click opens a flyout, which casts, " ..
                "and which opens its window.",
            "A new setting, \"When all are up, renew the one ending first\", for a flyout whose key casts its " ..
                "icons in turn.",
            "Profiles now have their own page in the settings.",
        } },
        { name = "Changed", items = {
            "The key on a flyout's bar button now turns red by the range of the ability it shows.",
            "A flyout's bar button now lights up while the ability it shows is being cast.",
            "A flyout whose key casts now looks pressed when you press its key.",
            "\"Flyout keys\" is now \"Flyout keybindings\", and \"Default flyout binds\" is set apart from your " ..
                "flyouts.",
            "Each \"Default\" in a flyout's \"Advanced settings\" tab now says where to change it.",
        } },
        { name = "Fixed", items = {
            "A macro that uses a trinket or other item now shows its cooldown in a flyout.",
            "A spell you have not learned now shows gray in a flyout.",
            "Icon keys in a flyout's \"Advanced settings\" tab no longer overlap.",
        } },
    } },
    { version = "1.5.0", date = "2026-12-10", parts = {
        { name = "Added", items = {
            "\"Your Flyouts\", a new page of the settings, lists every flyout you have made, under General, " ..
                "your class, or your character. Drag one from there onto any character's bars, or hover it for " ..
                "the x that deletes it.",
            "Export and Import on \"Your Flyouts\" turn the flyouts you pick into a code, to take to another " ..
                "computer or give to someone.",
            "A new setting, \"Open a flyout on mouseover\". A flyout opened this way closes when the mouse " ..
                "leaves, and a click on its button keeps it open.",
            "A new setting, \"Show keys on flyout icons\", hides the keys on flyout icons.",
            "A new setting, \"Right-click window opacity\".",
            "A flyout's \"Advanced settings\" tab now has its own choice for every setting, each starting on " ..
                "\"Default\".",
            "A new setting, \"Its key casts its icons in turn\", in a flyout's \"Advanced settings\" tab, skips " ..
                "buffs you already have.",
        } },
        { name = "Changed", items = {
            "Profiles now hold only the settings, under \"Profile\" on the General page. Flyouts are no longer " ..
                "in profiles: every one is on \"Your Flyouts\", and each character keeps its own on its bars.",
            "A flyout no longer moves to another button that holds the same ability.",
            "The key, count, and cooldown timer on flyout icons now match the bar button's, scaled to the " ..
                "icon.",
            "The right-click window is now nearly opaque.",
            "The turn grip shows the game's four arrows on Forever too.",
        } },
        { name = "Fixed", items = {
            "Festering Strike (Retail), and any other spell that turns into another, now casts from a flyout.",
            "A mount in a flyout now summons.",
            "Items in a flyout no longer show gray with no count when opened soon after logging in.",
            "The right-click window now opens and closes without a hitch.",
            "Pressing a flyout's turn grip no longer shuts it when \"Click elsewhere to shut a flyout\" is on.",
        } },
    } },
    { version = "1.4.0", date = "2026-12-08", parts = {
        { name = "Added", items = {
            "A new setting, \"Press another ability's key to shut a flyout\", shuts an open flyout when you " ..
                "press the key of another action bar button.",
            "The first-install window's \"Optional setup\" now offers the settings that close a flyout.",
        } },
        { name = "Changed", items = {
            "The settings that close a flyout now stand together under \"Closing a flyout\".",
            "\"Close a flyout left open\" is now a checkbox, with its slider beside it.",
            "A spell dropped on an icon in a flyout now takes its place at once.",
            "A flyout now opens a gap for a spell you are carrying only where you hold it between two icons.",
        } },
        { name = "Fixed", items = {
            "Hovering a gear set in a flyout no longer raises an error.",
        } },
    } },
    { version = "1.3.0", date = "2026-12-08", parts = {
        { name = "Added", items = {
            "A new setting, \"Click elsewhere to shut a flyout\", shuts an open flyout on a click anywhere " ..
                "else.",
            "A new slider, \"Close a flyout left open\", closes an open flyout by itself after 1 to 5 seconds.",
        } },
        { name = "Fixed", items = {
            "Automatic flyouts now work on every character, also when their macro is dragged from the macro " ..
                "window.",
            "Automatic flyouts no longer come up short or empty after a login until the bags change.",
            "A flyout's bar button with \"Show the last used ability on its button\" no longer flashes a blue " ..
                "star.",
        } },
    } },
    { version = "1.2.1", date = "2026-12-06", parts = {
        { name = "Fixed", items = {
            "Transmog outfits can now go in flyouts, like mounts and gear sets.",
        } },
    } },
    { version = "1.2.0", date = "2026-12-06", parts = {
        { name = "Added", items = {
            "A flyout's \"Advanced settings\" tab now sets the direction it opens and its icon keys, and, while " ..
                "a controller is in use, which buttons pick its icons.",
        } },
        { name = "Changed", items = {
            "\"Show the last one used on its button\" is now named \"Show the last used ability on its button\". " ..
                "Its \"Default for all flyouts\" row has left the \"Advanced settings\" tab.",
        } },
        { name = "Fixed", items = {
            "Hovering enemies no longer drops frames when a flyout's bar button is hidden or gone and a " ..
                "mouseover macro is on the bars.",
        } },
    } },
    { version = "1.1.12", date = "2026-12-04", parts = {
        { name = "Changed", items = {
            "The right-click window of a flyout's bar button now has \"Last used ability\" as the first choice " ..
                "in its row of icons, in place of the \"This flyout\" drop down on the \"Advanced settings\" tab.",
            "An ability or icon picked in that window now stays on the button, also with \"Show the last one " ..
                "used on its button\" on.",
            "\"Reset to default icon\" now also puts the flyout back on the \"Default for all flyouts\".",
        } },
        { name = "Fixed", items = {
            "A spell dropped on a flyout's bar button takes that spot, and the flyout comes onto the cursor " ..
                "with its own spell to set down elsewhere, as on any bar button.",
            "A flyout moved to another slot no longer jumps to a second button that holds the same spell.",
            "A flyout picked up from its bar button now shows the same icon on the cursor as it did on the " ..
                "bar.",
            "\"Cancel\" in Quick Keybind Mode now also undoes the flyout keys set in it.",
            "Mouse buttons 3 and up and the mouse wheel can now be a flyout icon's key, set under \"Flyout " ..
                "keys\" in the settings or in Quick Keybind Mode.",
            "In Quick Keybind Mode, a mouse button can now be set as the key of a flyout's own bar button.",
            "A long key name on a flyout icon is now cut at the icon's edge, as on the game's own bar " ..
                "buttons.",
        } },
    } },
    { version = "1.1.11", date = "2026-12-02", parts = {
        { name = "Added", items = {
            "A flyout's \"Advanced settings\" tab has \"Make flyout icon the last used ability\", for \"This " ..
                "flyout\" and as the \"Default for all flyouts\".",
        } },
    } },
    { version = "1.1.10", date = "2026-11-30", parts = {
        { name = "Added", items = {
            "The right-click window of a flyout's bar button has an \"Advanced settings\" tab, where the " ..
                "button's tooltip can be the ability's, the flyout's name only, or text of your own.",
        } },
        { name = "Changed", items = {
            "\"Hide items I have none of\" is now off unless you tick it, so in a flyout you made by hand an " ..
                "item you have none of stays, grayed. Automatic flyouts are unchanged and still show only what is " ..
                "in your bags.",
        } },
        { name = "Fixed", items = {
            "A flyout removed by dragging its button off the bars no longer comes back when that spell is put " ..
                "on a bar again.",
            "A spell dropped on a flyout's own bar button now just swaps the button's spell, as on any bar " ..
                "button, and the flyout stays where it is.",
            "Dragging everything else off a flyout always ends it now, also when it still held an item you " ..
                "have none of.",
            "Adding to a button whose old flyout had nothing left to show now keeps the button's own item in " ..
                "the flyout.",
            "A \"forbidden object\" error that could come up at random no longer does.",
        } },
    } },
    { version = "1.1.9", date = "2026-11-26", parts = {
        { name = "Added", items = {
            "\"Show the last one used on its button\" in /ff makes a flyout's bar button show the icon you " ..
                "picked from it last.",
        } },
    } },
    { version = "1.1.8", date = "2026-11-24", parts = {
        { name = "Added", items = {
            "Mages have \"Portals\" and \"Teleports\" preset flyouts, each holding the ones you know.",
        } },
        { name = "Fixed", items = {
            "The + on a bar button no longer shows through windows over the bars.",
        } },
    } },
    { version = "1.1.7", date = "2026-11-24", parts = {
        { name = "Added", items = {
            "Gear sets go in flyouts, like mounts and pets.",
            "Adding to a flyout shows where it goes. Bring a spell or item to a button's + or onto an open " ..
                "flyout, then let go between two icons to insert it or on an icon to replace it.",
            "A \"Default flyout binds\" bar in /ff sets the keys every flyout picks with, above each flyout's " ..
                "own keys.",
            "A Feedback page in the settings has \"Report a Bug\", \"Suggest an Idea\", and \"What's New\". Reports " ..
                "come with your setup filled in, and /ff status opens the page.",
            "\"Match Base Icon Size\", \"Show the flyout background\", and \"Background opacity\" settings.",
            "A hint at the foot of a flyout button's tooltip says how to change what it shows. You can turn " ..
                "hints off in /ff.",
            "With a controller, RB in \"Edit Flyout\" changes a flyout button's icon and name, and LB shows or " ..
                "hides the background.",
        } },
        { name = "Changed", items = {
            "Inside a flyout, let go of an icon on another to swap the two, or between two icons to insert " ..
                "it.",
            "A right-click on a flyout icon casts it, so [button:2] macros work. Drag an icon off to take it " ..
                "off.",
            "With a controller, a new flyout picks with the other cross from its button's, so one on the " ..
                "D-pad picks with the face buttons. The \"New flyouts pick with\" setting on the Controller page " ..
                "changes this, and flyouts you have keep how they pick.",
            "Settings only a controller needs have their own Controller page.",
        } },
    } },
    { version = "1.1.6", date = "2026-11-23", parts = {
        { name = "Added", items = {
            "Mounts and battle pets go in a flyout. Drag one from the Mounts or Pet Journal tab of the " ..
                "Collections window, or off a bar, onto a bar button's plus, as you would a spell: its icon in " ..
                "the flyout summons it, shows its tooltip, and grays out where it cannot be used, as on a bar. A " ..
                "mount or a pet on a bar button can be the first of a flyout too. In combat they are refused with " ..
                "a word in red; add them out of combat.",
        } },
        { name = "Fixed", items = {
            "Toys work in flyouts as on a bar. A toy added to a flyout (a hearthstone toy, say) vanished from " ..
                "it at once, and dropped again it was refused with \"That is in the flyout already.\": \"Hide items " ..
                "I have none of\" took it for an item you had none of, since toys are kept in the Toy Box, never " ..
                "in the bags. A toy of your own now shows in its flyout, in color where it can be used, with the " ..
                "toy's own tooltip, and a click uses it as from the Toy Box. Until now it showed the tooltip of " ..
                "the item that teaches the toy (\"Use: Adds this toy to your Toy Box.\"). Dragged out of a flyout, " ..
                "a toy is picked up as from the Toy Box.",
        } },
    } },
    { version = "1.1.5", date = "2026-11-23", parts = {
        { name = "Added", items = {
            "A setting, off unless turned on, under Arrange a flyout in the settings (/ff): Press a flyout's " ..
                "key again for the last one used. With a flyout open, pressing its key again casts the icon you " ..
                "picked from it last and shuts it, in combat too. A key that is also one of the flyout's own " ..
                "picks stays that pick.",
        } },
        { name = "Fixed", items = {
            "A flyout on Action Bar 1 follows the bar at once when a druid's form, a stance or stealth turns " ..
                "the bar to another page, in combat too. Each page is a bar of its own: a flyout made out of form " ..
                "is on its button only out of form, even where the form's page holds the same ability in that " ..
                "place, and one made in Bear Form only in Bear Form. Until now a flyout caught up only about a " ..
                "second after each shift, and in combat not until the fight was over: in between, a click on its " ..
                "button cast the button's ability, or opened the other page's flyout.",
            "In combat the plus for adding to a flyout stands where it does out of combat, past the tip of " ..
                "the flyout's arrow, and a drop there adds to the flyout. It stood on the arrow itself, pulled " ..
                "down onto the button's edge.",
            "Dragging an ability off a bar in combat could be refused, with an error naming Fallen's Flyouts " ..
                "(\"tried to call the protected function 'PickupAction()'\"), once the flyout icon window (a " ..
                "right-click on a flyout's bar button) had been open in that session. The icon window no longer " ..
                "touches what the game's bar buttons check at the start of a drag. While it is open, an ability " ..
                "dragged off a bar is picked up as by any drag.",
        } },
    } },
    { version = "1.1.4", date = "2026-11-23", parts = {
        { name = "Added", items = {
            "Automatic flyouts of your own. On the Automatic Flyouts page of the settings, tick the kinds one " ..
                "flyout should hold (Food and Drink together, say) and press Create: it joins a row of yours on " ..
                "that page, is dragged onto a bar like the ready-made ones, and keeps itself filled the same way, " ..
                "each kind's best first. Besides the seven ready-made kinds the list has the game's other kinds " ..
                "of consumable. Right-click one of yours on that page to give it an icon and a name of its own, " ..
                "as you would a flyout on a bar: its macro takes them too. The x on its corner deletes it.",
            "A flyout can be given a name, as a macro can. Right-click the flyout's bar button: the icon " ..
                "window has a name box, sixteen letters as for a macro, and the name is written on the button " ..
                "where a macro's name stands. The window's search has a box of its own now, beside Choose an " ..
                "Icon.",
            "An ability dropped on an icon of a flyout takes that icon's place, as on a bar slot: the icon " ..
                "casts it from then on, on its spot and with its key, and the one it held comes onto the cursor. " ..
                "In combat too. A click sets it down the same way out of combat. Until now a drop on an icon did " ..
                "nothing.",
            "Flyout keys, in the settings (/ff): every flyout has a bar there, with its picture and name, " ..
                "that opens as a section of the game's Keybindings options does, to a row for each of its icons " ..
                "with the key that picks it. Click a key and press another to give that icon a key of its own in " ..
                "that flyout; right-click gives it its spot's key back.",
        } },
        { name = "Changed", items = {
            "The Fallen's Flyouts section of the game's Keybindings options is now only the twelve rows for " ..
                "the spots of every flyout. The heading and six rows it had for each of eight flyouts, used or " ..
                "not, are gone: they made eight look like a limit, which it is not. A key for one icon of one " ..
                "flyout is set in the addon's settings, under Flyout keys, or as before by hovering the icon in " ..
                "Quick Keybind Mode, and the section says so. A key already set on one of the old rows goes on " ..
                "working: it is that icon's own key now.",
            "The window someone sees after a first install says that a right-click on a flyout's bar button " ..
                "gives the flyout an icon and a name of its own.",
        } },
        { name = "Fixed", items = {
            "A flyout's bar button dragged to another bar slot in combat takes its flyout along at once: its " ..
                "arrow, its keys and a click on the button all open it there. Until now the flyout stayed on the " ..
                "old button until combat ended. A flyout whose button was dropped on, its ability left on the " ..
                "cursor, follows that ability to the button it is set down on.",
            "An icon dragged out of its flyout in combat leaves it at once: the icons after it move up a " ..
                "spot, and a flyout left with only its button's own ability is no flyout any more, as out of " ..
                "combat. Let go over another icon of the same flyout, it takes that icon's spot. An icon with a " ..
                "key of its own keeps that key wherever it goes; the others take the keys of the spots they stand " ..
                "on. Until now nothing in a flyout could be changed until combat ended. Out of combat it lifts " ..
                "and slides as before. A flyout that fills itself, and one whose icons stand around its button, " ..
                "keep their icons in combat.",
            "A flyout's icon shows when its ability is out of range of the target, as a bar button does: its " ..
                "key turns red, and an icon with no key shows the game's range dot. Where the bars are set up to " ..
                "tint a whole button out of range, the flyout's icons take that same tint. Until now a flyout " ..
                "showed no range at all.",
            "An ability can be added to a flyout in combat: drag it onto the plus, which stands on the " ..
                "flyout's arrow in combat. It takes the next spot, with its key, at once. Until now nothing could " ..
                "be added until combat ended. A flyout that fills itself, and one whose icons stand around its " ..
                "button, take none in combat, and a new flyout is still made out of combat.",
            "The plus for adding to a flyout stands on the side that flyout opens from. For a flyout turned " ..
                "to open another way it stood on the bar's usual side.",
        } },
    } },
    { version = "1.1.3", date = "2026-11-22", parts = {
        { name = "Added", items = {
            "A first login with the addon shows a small window, once: one line on how a flyout is made, and " ..
                "the preset flyouts that keep themselves filled from your bags (Food, Drink, Potions and the " ..
                "rest) in a row, each ready to be dragged onto a bar from there. It is one of the game's own " ..
                "windows in look and can be dragged about. Okay or its x closes it for good. Anyone who already " ..
                "has a flyout never sees it.",
        } },
        { name = "Fixed", items = {
            "Holding a flyout's key to keep it open did not work when that key was also one of the flyout's " ..
                "own pick keys (a flyout on the 1 button, say): it shut after the first pick. Such a key can now " ..
                "be held like any other. While it is down it keeps the flyout open, and once let go it is its " ..
                "icon's key again.",
            "The key text of a bar button lying under an open flyout showed through the flyout's icon. A " ..
                "flyout is now drawn over the bar buttons' texts as well as the buttons.",
            "An error in another addon that listens to this one could stop flyouts being laid out and " ..
                "followed: a flyout then stayed on a button whose ability had been dragged off. Such an error is " ..
                "now reported and stops nothing.",
            "A flyout's icons did not say how many of an item there are. Each icon now shows it in its " ..
                "corner, as a bar button does: the number in the bags for anything used up or stacked, and a " ..
                "spell's charges or uses.",
            "The settings page was taller than the game's Options window, so its last check boxes hung out " ..
                "under it. The page now scrolls inside the window, with the game's own scroll bar, and a " ..
                "controller's cursor scrolls it too.",
        } },
        { name = "Changed", items = {
            "An open flyout's keys are always the flyout's. With Fallen's Modifier Keys, a key set as a " ..
                "modifier there used to be skipped, so icons began at 2: they begin at 1 again, and the modifier " ..
                "key is left alone only while it is being held down. This needs the Fallen's Modifier Keys " ..
                "release that comes out alongside this one.",
            "A flyout now holds up to twelve, up from six, picked with the bar's own twelve keys: 1 to 9, 0, " ..
                "- and =. The game's Keybindings options have a row for each of the twelve spots of every flyout. " ..
                "In gamepad mode a ninth to twelfth icon stand on a third ring around the button; no pad button " ..
                "picks that ring, so there they are picked by key or by a click.",
            "The settings page says, over Arrange a flyout, that none of it is needed with a mouse: a flyout " ..
                "is made by dragging a spell, item or macro onto a bar button, where the + appears. That section " ..
                "is for a controller.",
        } },
        { name = "Removed", items = {
            "Set Keys is gone from the settings page. A key for an icon inside a flyout is set the game's own " ..
                "ways: in its Keybindings options, or by hovering the icon in Quick Keybind Mode and pressing the " ..
                "key.",
        } },
    } },
    { version = "1.1.2", date = "2026-11-21", parts = {
        { name = "Fixed", items = {
            "The game's mouseover casting was ignored by a flyout's icons: a heal picked from a flyout went " ..
                "to the target, not to the friend under the mouse as it does from a bar button. A flyout's icons " ..
                "now obey it as the bar's own buttons do, with its key where one is set, and the focus cast key " ..
                "as well.",
        } },
    } },
    { version = "1.1.1", date = "2026-11-21", parts = {
        { name = "Added", items = {
            "In gamepad mode a flyout opens around its button, each icon on the side its pad button is: the " ..
                "first above the button on D-pad up, then right, down and left. A fifth and sixth stand a step " ..
                "further out and take the face buttons of their sides. A check box under Arrange a flyout in the " ..
                "settings (/ff) turns this off, and a flyout given a shape of its own keeps it.",
            "The face buttons can pick before the D-pad: a check box under Arrange a flyout sets it for every " ..
                "flyout, and in gamepad mode, right after Add to Flyout, the same button swaps it for the flyout " ..
                "just made (the hint bar names it: Use Face Buttons, Use D-Pad).",
            "A button whose flyout opens around it is marked by four small dots at its corner, laid out like " ..
                "the pad's buttons, in place of the arrow: an arrow there looked like a D-pad direction to press.",
            "A flyout that opens around its button has a round background with a rim behind it, so an open " ..
                "flyout is seen at a glance. A check box under Arrange a flyout turns it off; in gamepad mode the " ..
                "hint bar does too (Hide Background, Show Background).",
            "In gamepad mode, binding an ability onto a taken button shows the flyout in place, around that " ..
                "button: its icons and the pad button that picks each. It changes at once when the face buttons, " ..
                "the D-pad or the background are swapped there.",
            "Edit Flyout, in gamepad mode: in Edit Action Bar, pick up a button that has a flyout and the " ..
                "hint bar offers Edit Flyout. The ability goes back on its button and the flyout editor is up at " ..
                "once, there in Edit Action Bar, around that button. In it the D-pad puts the selected icon on " ..
                "that side of the button, whether an icon is there or not (one that is there changes places with " ..
                "it), and the same side again puts it on the outer ring. Each icon stays where it is put. The " ..
                "hint bar names the rest: select the next icon, take it off, pick with the face buttons or the " ..
                "D-pad, show or hide the background, done.",
            "In gamepad mode, the buttons shown in Bind to Action Bar and Edit Action Bar wear the flyout " ..
                "mark too, so the buttons that have flyouts can be told there.",
            "The icon window (right-click a flyout's button) has a row of the flyout's own icons over the " ..
                "game's list. Pick one and it goes onto the bar button itself, so its icon, tooltip and cooldown " ..
                "are there to see without opening the flyout. What was on the button stays in the flyout.",
            "Reset to default icon, in the same window: the button gets back the ability it had, and any icon " ..
                "picked for it is taken off.",
            "A flyout lying along a side of its button can be centered on the button. Drag its grip to the " ..
                "middle of that side of the button and it snaps there; the Turn button under Arrange a flyout in " ..
                "the settings steps through the centered shapes too.",
        } },
        { name = "Changed", items = {
            "A flyout now goes with its button when the button is thrown away. Drag the button off the bar " ..
                "and let go, or unbind it in gamepad mode, and its flyout is removed: it no longer comes back " ..
                "when the same spell is put on a bar again. Moving the button to another spot keeps its flyout, " ..
                "as before.",
            "Turning a flyout by its grip is steadier: a shape takes over only when the mouse is clearly " ..
                "nearer to it and has stayed there a moment, so the flyout no longer jumps through every shape " ..
                "passed on the way.",
            "Macros that cast ranks of one spell are kept in rank order in a flyout, Rank 1 first, as the " ..
                "spells themselves are.",
        } },
        { name = "Fixed", items = {
            "Macros that share a name were taken for one and the same macro. This is common: many players " ..
                "name their macros with a single space to keep the name off the button. A second such macro " ..
                "dropped on the first was refused with \"That is in the flyout already.\", and a flyout could show " ..
                "or run the wrong one. Macros are now told apart by their text as well as their name.",
            "A macro's icon in a flyout now shows the tooltip its bar button would: the spell or the item the " ..
                "macro stands for. It used to show only the macro's name.",
            "A macro with a blank name is listed in the game's Keybindings options by what it casts.",
            "An error from the spellbook while the addon looked for bar buttons (\"attempt to index a nil " ..
                "value\" in the game's spellbook code).",
            "Flyouts showed through windows that were over the action bars. A flyout is now in the same layer " ..
                "as its bar, so such a window covers it too.",
            "The arrow on a flyout's button could stay dimmed after a click.",
            "In gamepad mode the mark on a flyout's button was sized late when its group grew or shrank. It " ..
                "keeps the button's size at every moment now.",
            "A flyout lying along a side of its button had no edge at its near end. It is closed at both ends " ..
                "now.",
            "A spell dragged out of a flyout had to be clicked onto a bar spot. Letting go over the spot now " ..
                "places it, as with a spell dragged from anywhere else.",
        } },
    } },
    { version = "1.1.0", date = "2026-11-21", parts = {
        { name = "Added", items = {
            "Automatic flyouts, on a page of their own in the settings (/ff): Food, Drink, Potions, Elixirs, " ..
                "Flasks, Scrolls and Bandages. Drag one onto an action bar and it fills itself with what is in " ..
                "your bags, the best first, and keeps up as your bags change: the last of something used up, it " ..
                "is gone; more of it or something new in your bags, it is back. Each sits on your bar as a macro " ..
                "with an icon of its own. Nothing on a bar changes in a fight, so a flyout catches up when the " ..
                "fight ends. /ff food, /ff drink and so on put one on your cursor from chat.",
            "A flyout can be turned: out of combat, with the mouse on an open flyout, a grip appears at its " ..
                "far end. Drag the grip to where the flyout should end and it snaps there as you go: straight out " ..
                "from any side of its button, or lying along a side as a row or a column. Let go and it stays; " ..
                "drag it back and it opens the bar's own way again. With no mouse, the Turn button under Arrange " ..
                "a flyout in the settings steps through the same shapes.",
            "Ranks of one spell in the same flyout are kept in rank order, Rank 1 first, whichever of them " ..
                "the button holds. Other icons stay where you put them. A check box under Arrange a flyout in the " ..
                "settings (/ff) turns this off.",
        } },
        { name = "Changed", items = {
            "Flyouts you make by hand now leave out the items you have none of, and take them back, each in " ..
                "its old place, when you have some again. Untick Hide items I have none of under Arrange a flyout " ..
                "in the settings to keep them in place, grayed, as before.",
            "The Fallen's Flyouts section of the game's Keybindings options is laid out by flyout: each " ..
                "flyout on your bars, up to eight of them, has a heading, with a row for each of its spots. A key " ..
                "set on a row picks that spot while its flyout is open. Under them are rows for the spots of " ..
                "every flyout alike. A flyout on a bar of gamepad mode says so in its heading, and a flyout whose " ..
                "ability is on no bar keeps a heading only while a key is set under it.",
            "The rows there that set an extra key to open a flyout are gone: a flyout opens with its bar " ..
                "button's own key.",
        } },
        { name = "Fixed", items = {
            "A flyout on an upright bar opened along the bar, not to the side, while the buttons beside its " ..
                "own were empty and hidden.",
            "A key given to a flyout's bar button in the moment after the addon had bound its own keys was " ..
                "not taken up until keys changed again.",
            "Shift-dragging an icon out of a flyout cast it first. A mouse click on an icon now casts when " ..
                "the button is let go, as on the game's own flyouts; the keys still cast on the press.",
            "A spell's tooltip in a flyout now shows its rank.",
            "On a controller, the button that opened a flyout while a shoulder was held only shut it when " ..
                "pressed again. It now picks the spot it stands for, as a plain key does.",
        } },
    } },
    { version = "1.0.0", date = "2026-11-21", parts = {
        { name = "Added", items = {
            "Your own flyouts on any action bar button: pick up a spell, an item or a macro and drop it on " ..
                "the plus that appears on a button. Up to six on each button, and as many flyouts as you like.",
            "Open a flyout with the button's key or a click, then press 1 to 6 to cast. It works in combat.",
            "Hold the button's key to keep the flyout open and press as many as you like; it closes when you " ..
                "let go.",
            "Controller support: pick with the D-pad and face buttons, shown with your controller's own " ..
                "symbols.",
            "The game's own flyout look and size, with cooldowns and out-of-mana dimming on every icon. A " ..
                "size setting makes them bigger or smaller.",
            "Your own key for any icon in a flyout: use Set Keys in the settings or the game's Quick Keybind " ..
                "Mode, hover the icon and press a key. A flyout's keys only count while it is open, so your " ..
                "normal keybinds are never changed.",
            "A section of its own in the game's Keybindings options: a key for each flyout, and the keys that " ..
                "pick each icon of an open one. Hover a flyout's row there and its bar button lights up.",
            "A flyout follows its ability when you move it to another button.",
            "Shift-drag an icon to move it inside its flyout: it lifts, the others slide out of its way, and " ..
                "it lands where you let go. Drag it out of the flyout to take it off.",
            "In gamepad mode, binding or moving an ability onto a button that already has one still replaces " ..
                "it, and the game's hint bar then names both ways on: Add to Flyout, which keeps the old ability " ..
                "on the button and stacks the new one into its flyout, or Swap Out.",
            "No mouse drag needed: the settings (/ff) have an Arrange section where you pick an icon and then " ..
                "the place it goes, made for a controller's cursor.",
            "Right-click an icon to take it off a flyout. Right-click the button to pick an icon for the " ..
                "flyout.",
            "Profiles for a character, a class or everyone, in the settings (/ff).",
        } },
    } },
}
-- END generated: changes
