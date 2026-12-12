local _, ns = ...
-- luacheck: read globals CreateFrame GameTooltip GetBindingText Settings C_Timer StaticPopup_Show InCombatLockdown
-- luacheck: read globals CANCEL
-- luacheck: globals StaticPopupDialogs

-- What the settings say of flyouts: on the addon's own page, General (the settings for every flyout) and
-- Flyout keybindings; on the Controller page (at the foot of this file), what only a controller needs, the settings
-- of gamepad mode and a way to arrange a flyout without a drag: pick an icon, then the place it goes.
-- His words (2026-11-24), of the settings page's "Arrange a flyout": "this is a very confusing section. if
-- we have a section only relevant to console players, then 1: it should be cleanly separated (aka like
-- another tab in the dropdown like automatic flyouts are) and 2, it should be clearly labelled as such...
-- i have no idea what i'm looking at there, and why things like keep a spell ranks in order button etc
-- are under arrange a flyout."
local A = {}
ns.Arrange = A
local F, Art, Binds = ns.Flyouts, ns.Art, ns.Binds

local EDGE, GAP, LINE, BUTTON_FLOOR, CHROME = 16, 8, 22, 70, 20
-- how far in from its box the slider of a flyout left open stands, under it (as UI/Welcome.lua has it)
local SLIDER_IN = 30
-- The keys of each flyout, as the game's Keybindings options show a section: a banner that opens and
-- shuts, and under it a row for each key. The banner's art and its measures are the game's own
-- (SettingsExpandableSectionTemplate), and so are a row's (KeyBindingFrameBindingTemplate): its height,
-- how far in its text starts, the text's room, and the key button's size. The key button itself is the
-- game's (KeyBindingFrameBindingButtonTemplate).
local BANNER = { left = "Options_ListExpand_Left", middle = "_Options_ListExpand_Middle",
    shut = "Options_ListExpand_Right", open = "Options_ListExpand_Right_Expanded" }
local BANNER_H, BANNER_IN, BANNER_UP, BANNER_ICON = 30, 21, 2, 18
local ROW_H, ROW_IN, ROW_TOP, LABEL_W, KEY_W, KEY_H, ROW_ICON, FOOT = 25, 37, 6, 170, 160, 22, 18, 1
local KEY_BUTTON = "KeyBindingFrameBindingButtonTemplate"
-- the line under the words over the list that says what key is waited for: one line high always
local WAIT_H = 14
-- Between the bar of every flyout's spots and the flyouts' own bars: the game's line across its options pages (else
-- its tooltips' line), how thick, how far under the bar above it, and how far its heading stands under it.
local SPLIT_ART, SPLIT_FILE = "Options_HorizontalDivider", "Interface/Common/UI-TooltipDivider-Transparent"
local SPLIT_LINE, SPLIT_DOWN, SPLIT_GAP, SPLIT_TEXT = 2, 12, 10, 14
-- how much the picked icon grows, as a held one does
local GROW = 1.25
local TEXT = {
    keysHead = "Flyout keybindings",
    -- the page they stand on, in the game's list of the addon's pages
    keysPage = "Keybindings",
    clicksHead = "Keybind and clicks on a flyout's button",
    -- First on the General page, in the red of the line that answers it in a flyout's window ("For this flyout
    -- only..."): the settings here are every flyout's, and each flyout can have its own. His words (2026-12-11):
    -- "i feel like we need some obvious indication somewhere in our main settings window that people can tune
    -- flyouts individually through the menus opened via each flyout". In the words he settled for the first-install
    -- window (UI/Welcome.lua): "for individual flyouts", "their flyout button".
    -- The click it names is the one set to open a flyout's window, for every flyout (UI/Icon.lua, I.WinClick), and
    -- it follows that setting as it is changed. With no click set to, the way that is always there: the Your
    -- Flyouts page, where a right-click on a flyout opens its window. His words (2026-12-11): "what if someone
    -- changes the rigth click action to seomthing else lol. yet we hardcode \"right click\" in that message."
    each = "These settings are for every flyout. You can change them for individual flyouts by %s their flyout "
        .. "button and going to the \"%s\" tab.",
    eachListed = "These settings are for every flyout. You can change them for individual flyouts by right-clicking "
        .. "them on the Your Flyouts page and going to the \"%s\" tab.",
    -- The small button after each of those rows that gives the row back what the addon ships with, saying what that
    -- is; grayed, and saying so, while the row has it. His snip and words (2026-12-11): "can we have revert button
    -- icons here that reset to default addon shipped setting for each individually in case ppl wanna go back but dont
    -- remember what they were set to?"
    reset = "Reset to default",
    resetTo = "Default: %s",
    resetIs = "Already the default.",
    keysNote = "Every flyout picks its icons with the keys of their spots: set those under Default flyout binds. A "
        .. "flyout's own bar gives an icon a key of its own in that flyout. Click a key and press the new one; "
        .. "right-click gives the usual one back.",
    -- the spots of every flyout, above each flyout's own. His words (2026-11-24): "why call it every flyout.
    -- why not \"Default flyout binds\""
    every = "Default flyout binds",
    -- over the flyouts' own bars, under the line that sets them apart from that one
    yours = "Your flyouts",
    spot = "Spot %d",
    spotTip = "Click, then press the key that picks this spot of every open flyout. Right-click gives it its "
        .. "usual key, %s.",
    spotWait = "Press a key for spot %d of every flyout. Escape leaves it as it is.",
    keysWait = "Press a key for %s. Escape leaves it as it is.",
    keysNone = "No flyout is on the bars.",
    keyPress = "Press a key",
    keyTip = "Click, then press the key that picks this icon while its flyout is open. Right-click gives it "
        .. "its spot's key back.",
    keyOwn = "This is the icon's own key in this flyout.",
    keySpot = "This is the key of its spot, the same in every flyout.",
    -- A player's ask (issue 3): "a way to not display the keybinds in the flyouts to gain legibility"
    -- A player's comment on CurseForge (2026-12-11): "Could you make it so keybinds are a toggle for flyouts? I
    -- really only want this for abilities that dont need keybinds." His words (2026-12-12): "maybe they mean the binds
    -- that are auto-created. like we could have a toggle to not automatically bind at all i guess", and "i don't like
    -- negative-wording toggles though. so it should be more like \"Automatically keybind flyouts\", enabled by default,
    -- but you can turn it off."
    bind = "Automatically keybind flyouts",
    bindTip = "While a flyout is open, its icons are picked with the keys under Default flyout binds, or keys of their "
        .. "own. Off, they are picked with the mouse, and those keys keep their usual use. In gamepad mode the "
        .. "controller's buttons still pick them.",
    -- why a key's row is out of use: the setting off for every flyout, or for this one in its window
    bindNeeds = "Needs \"Automatically keybind flyouts\".",
    bindOwn = "\"Automatic keybinds\" is off for this flyout, in its window's \"Settings (this flyout)\".",
    keysShow = "Show keys on flyout icons",
    keysShowTip = "Each icon of an open flyout shows the key that picks it, or its controller button. Off, the "
        .. "keys still pick the icons. Quick Keybind Mode shows them all the same.",
    general = "General",
    -- What shuts an open flyout has a heading of its own, under General: the two boxes for it and the slider.
    -- His words (2026-12-08), with those spread among General's boxes: "why don't we group all things related to
    -- closing a flyout better though? stop maaking a mess of the settings."
    -- (2026-12-09) Opening it on mouseover joins them, first: the first-install window was to offer it, and his yes to
    -- it standing under this heading, renamed, there and here.
    closing = "Opening and closing a flyout",
    -- the Controller page: its name in the game's list, and its first words, for nobody to take it for the
    -- way a flyout is made
    pad = "Controller",
    live = "Only for playing with a controller, in the game's gamepad mode. With a mouse and keyboard none of "
        .. "this page is needed: drag a spell, item, toy, mount or macro onto a bar button, where the + appears, "
        .. "and it becomes a flyout.",
    padHead = "Gamepad mode",
    head = "Arrange a flyout",
    note = "Pick an icon, then pick the place it goes. No drag needed.",
    none = "No flyout is on the bars.",
    which = "%d of %d: %s",
    held = "Now pick the place for %s.",
    prev = "Previous",
    next = "Next",
    off = "Take Off",
    prevTip = "The flyout before this one.",
    nextTip = "The next flyout.",
    offTip = "Takes the picked icon off the flyout.",
    turn = "Turn",
    turnTip = "Turns the flyout to open another way: to each side of its button, straight out or lying along it.",
    ranks = "Keep a spell's ranks in order",
    ranksTip = "Ranks of one spell in a flyout stay in rank order, Rank 1 first.",
    hide = "Hide items I have none of",
    -- His words (2026-11-30), on the automatic flyouts showing only what is in the bags whatever this is set to:
    -- "the checkbox tooltip for that hide items setting should state that"
    hideTip = "Flyouts you make by hand leave out items you have none of, and take them back when you have some "
        .. "again. Off, they stay, grayed. Automatic flyouts always show only what is in your bags.",
    around = "Open around the button in gamepad mode",
    aroundTip = "On the bars of gamepad mode a flyout opens around its button, each icon on the side its pad "
        .. "button is: up, right, down, left. Off, it opens as a strip.",
    twice = "Press a flyout's key again for the last one used",
    -- His words (2026-11-24), of a flyout on 1: "the tooltip/warning doesn't say what that behavior will be at
    -- all". A key that is one of the flyout's icon keys stays that icon's (BIND in Core/Flyouts.lua).
    twiceTip = "With a flyout open, pressing its key again casts the icon you picked from it last, and shuts "
        .. "it. If its key is also one of its icon keys (a flyout on 1, say), that key still picks its own icon: "
        .. "1 then 1 casts the first icon.",
    -- what the setting costs, in red in its tooltip and in the question before it is turned on
    twiceWarn = "Its key no longer shuts an open flyout: Escape (B on a controller) or a click on its bar "
        .. "button does.",
    twiceAsk = "%s\n\n%s\n\n|cffff2020%s|r",
    twiceOn = "Turn On",
    last = "Show the last used ability on its button",
    lastTip = "A flyout's bar button shows the icon you picked from it last, with its cooldown and tooltip, until "
        .. "you pick another.",
    -- A player's ask (issue 2): "option to close an open flyout by clicking anywhere else on screen, including
    -- other action bar buttons". The game's own menus shut so, and the click still does what it was for.
    -- In a fight the click on the world is taken by the addon, which does its work as far as the game lets it
    -- (F.AwayWrap in Core/Flyouts.lua tells of it).
    -- Players' asks (2026-11-24): "a timeout function that automatically closes the flyout if no spell is
    -- selected after a couple of seconds. Maybe a setting to customize how long it should stay open before
    -- closing itself?"; (2026-12-07): "close automatically a couple seconds after it opens (lets say you can set
    -- the amount of seconds it takes for it to close automatically if the spell inside the flyout has not been
    -- pressed.)". It was one slider, its name before it, "Never" at its low end and whole seconds after. His words
    -- (2026-12-08), of that name standing in the first-install window as a heading does: "why the hell is \"close
    -- a flyout left open\" its own category SEPARATE from closing a flyout? why not just make it another checkbox
    -- that, when checked, makes the slider moveable to a time?" So: a box as the other two, and its slider, one
    -- to five seconds, which moves only while the box is ticked.
    close = "Close a flyout left open",
    closeTip = "An open flyout closes by itself when nothing is picked from it for the time set. The mouse over "
        .. "the flyout, or its key held down, keeps it open.",
    seconds = "%d sec",
    -- A player's comment on CurseForge (2026-12-11): "I've selected \"Click elsewhere to shut a flyout\"... I've
    -- put 6 buffs into one flyout but the flyout closes each time I apply a buff... I was hoping to be able to open
    -- a flyout.. apply all buffs then close it by clicking elsewhere". His words (2026-12-12): "and yes keep a
    -- flyout open after casting from it".
    keep = "Keep a flyout open after casting from it",
    keepTip = "Casting from an open flyout leaves it open, so you can cast several in a row. Its keybind, a click on "
        .. "its button, or Escape closes it, as do the other closing settings that are on.",
    away = "Click elsewhere to shut a flyout",
    awayTip = "With a flyout open, a left or right click anywhere off it shuts it, and the click still does what "
        .. "it would. In combat, that one click on the game world targets what is under the mouse (left) or turns "
        .. "the camera while held (right), and does no more.",
    -- A player's ask (2026-12-08): with a flyout open and nothing wanted from it, the key of a different ability
    -- pressed, and the flyout "closes by itself". The key still does what it does (F.OTHER in Core/Flyouts.lua).
    other = "Press another ability's key to shut a flyout",
    otherTip = "With a flyout open, pressing the key of another action bar button shuts it, and that button is "
        .. "used as its key always uses it. Keys that move you, turn the camera, or pick a target shut nothing. "
        .. "With Press and Hold Casting on, that one press does not repeat while held.",
    -- A player's ask (issue 2): "a nice to have would be to have the option to open the flyout on mouseover as well."
    -- Opened so, it shuts once the mouse leaves it, its arrow and its button (F.HOVER in Core/Flyouts.lua).
    hover = "Open a flyout on mouseover",
    hoverTip = "Moving the mouse onto a flyout's bar button or its arrow opens the flyout. Opened this way, it "
        .. "closes when the mouse leaves it and its button. Click the button to keep it open.",
    -- A player's ask on CurseForge (2026-12-10): "Let me mouse wheel to cycle between flyout options without flying
    -- out." Under the box it goes with, and out of use while that one is off.
    wheel = "Scroll on its button to change the ability shown",
    wheelTip = "With the mouse on a flyout's bar button, the mouse wheel changes the ability the button shows to the "
        .. "next one in the flyout, or the one before, without opening it. A keybind or click set to cast the ability "
        .. "shown casts that one. While the mouse is on such a button the wheel does not zoom the camera.",
    wheelNeeds = "Needs \"Show the last used ability on its button\".",
    hints = "Show hints in tooltips",
    hintsTip = "A gray line at the foot of a flyout's tooltips says what a click or a button does there: the "
        .. "click on its bar button that changes what the button shows and its name, a drag to move an icon. For "
        .. "every character on this account.",
    iconName = "Icon and Name",
    iconNameTip = "Opens this flyout's window, which changes what its bar button shows (its icon, tooltip and "
        .. "cooldown) and its name. RB does the same in Edit Flyout.",
    plate = "Round background behind it",
    plateTip = "A flyout that opens around its button has a round plate behind it, so an open flyout is "
        .. "seen at a glance.",
    faces = "New flyouts pick with",
    facesTip = "On a controller, which of the pad's crosses picks the icons of a flyout made from now on. "
        .. "The other cross from its button: a flyout on a face button picks with the D-pad, and one on the "
        .. "D-pad with the face buttons; one on any other button picks with the D-pad. Flyouts made before "
        .. "keep how they pick. Any flyout can be swapped as it is made in gamepad mode, or in Edit Flyout.",
    cross = { opposite = "The other cross from its button", dpad = "The D-pad", face = "The face buttons",
        same = "The same cross as its button" },
}
A.TEXT = TEXT
-- The drop downs of what a flyout's keybind and each click on its bar button do, in their order (the keybind's, then
-- the left, the right and the middle mouse button's), their width and the room from one to the next
local CLICK_ROWS, CLICK_W, CLICK_STEP = { "keyShown", "clickLeft", "clickRight", "clickMiddle" }, 200, 30
-- (the first-install window has the same rows: UI/Welcome.lua)
A.CLICK_ROWS, A.CLICK_W, A.CLICK_STEP = CLICK_ROWS, CLICK_W, CLICK_STEP
-- One of them: what it can do (UI/Icon.lua: the keybind opens the flyout or casts, a click any of I.ClickChoices), the
-- one set ticked. A pick is every flyout's at once.
function A.FillClick(key)
    return function(_, root)
        local I = ns.Icon
        local choices, now, set
        if key == "keyShown" then
            choices = { { false, I.TEXT.doesOpen }, { true, I.TEXT.doesCast } }
            now, set = function() return F.KeyShown() end, F.SetKeyShown
        else
            choices = I.ClickChoices()
            now, set = function() return F.Click(nil, key) end, function(value) return F.SetClick(key, value) end
        end
        for _, choice in ipairs(choices) do
            root:CreateRadio(choice[2], function(value) return now() == value end, function(value)
                local ok, why = set(value)
                if not ok and why then ns.Warn(why) end
                A.Refresh()
            end, choice[1])
        end
    end
end

-- The General page's first line (TEXT.each), naming the click that opens a flyout's window as the settings for every
-- flyout have it now
function A.EachText()
    local I = ns.Icon
    local _, _, doing = I.WinClick(nil)
    if doing then return TEXT.each:format(doing, I.TEXT.tabAdvanced) end
    return TEXT.eachListed:format(I.TEXT.tabAdvanced)
end

-- A click with Ctrl, Alt or Shift held (F.HELD), one drop down for the three: the keys, each with a menu of its own of
-- what a click with it does (UI/Icon.lua, I.HeldChoices), the one set ticked. A pick is every flyout's at once.
function A.FillHeld(_, root)
    local I = ns.Icon
    for _, key in ipairs(F.HELD) do
        local keyed = root:CreateButton(I.TEXT.heldKeys[key])
        for _, choice in ipairs(I.HeldChoices()) do
            keyed:CreateRadio(choice[2], function(value) return F.Click(nil, key) == value end, function(value)
                local ok, why = F.SetClick(key, value)
                if not ok and why then ns.Warn(why) end
                A.Refresh()
            end, choice[1])
        end
    end
end

-- the addon's page, the Keybindings page and the Controller page, and the part of each that scrolls: what is built
-- hangs on that
local panel, holder, padPage, padHolder, keysPage, keysHolder
-- The widgets of the General page and the Keybindings page, by name: one table, each page filling in its own when it
-- is built, so that what reads them (A.Boxes, A.KeysRefresh) has them wherever they stand.
local W = {}
local at, held = 1, nil

-- THE RESET BUTTON OF A ROW of those: what the addon ships with for the row, in the row's own words; whether the row
-- has that now; and the row given it back. (The row for a click with a key held is three settings: all of them.)
function A.ResetWords(key)
    local IT = ns.Icon.TEXT
    if key == "keyShown" then return IT.doesOpen end
    if key == "held" then return IT.none end
    for _, choice in ipairs(ns.Icon.ClickChoices()) do
        if choice[1] == F.CLICK_KEYS[key] then return choice[2] end
    end
end
function A.ResetIs(key)
    if key == "keyShown" then return not F.KeyShown() end
    if key == "held" then
        for _, one in ipairs(F.HELD) do
            if F.Click(nil, one) ~= "same" then return false end
        end
        return true
    end
    return F.Click(nil, key) == F.CLICK_KEYS[key]
end
function A.Reset(key)
    local ok, why = true, nil
    if key == "keyShown" then
        ok, why = F.SetKeyShown(false)
    elseif key == "held" then
        for _, one in ipairs(F.HELD) do
            if ok then ok, why = F.SetClick(one, "same") end
        end
    else
        ok, why = F.SetClick(key, F.CLICK_KEYS[key])
    end
    if not ok and why then ns.Warn(why) end
    A.Refresh()
end
-- The game's art for it, the first this client has: an arrow turning back, else the two arrows of its refresh button
local RESET_ART = { "common-icon-undo", "transmog-icon-revert-small", "transmog-icon-revert", "UI-RefreshButton" }
local RESET_FILE = "Interface\\Buttons\\UI-RefreshButton"
local RESET_SIZE, RESET_DIM = 18, 0.4
local function ResetTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(TEXT.reset)
    GameTooltip:AddLine(TEXT.resetTo:format(tostring(A.ResetWords(self.key))), 1, 1, 1, true)
    if not self:IsEnabled() then GameTooltip:AddLine(TEXT.resetIs, 1, 0.125, 0.125, true) end
    GameTooltip:Show()
end
function A.ResetButton(parent, key)
    local button = CreateFrame("Button", nil, parent)
    button.key = key
    button:SetSize(RESET_SIZE, RESET_SIZE)
    button.art = button:CreateTexture(nil, "ARTWORK")
    button.art:SetAllPoints()
    for _, atlas in ipairs(RESET_ART) do
        if not button.shows and Art.Known(atlas) then
            button.art:SetAtlas(atlas)
            button.shows = atlas
        end
    end
    if not button.shows then
        button.art:SetTexture(RESET_FILE)
        button.shows = RESET_FILE
    end
    if button.SetHighlightTexture then
        button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    end
    -- (out of use it still shows its tip, which says why)
    if button.SetMotionScriptsWhileDisabled then button:SetMotionScriptsWhileDisabled(true) end
    button:SetScript("OnClick", function(self) A.Reset(self.key) end)
    button:SetScript("OnEnter", ResetTip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end
-- each in use while its row is not as shipped, and grayed while it is (`buttons`: by their rows' keys)
function A.ResetsOf(buttons)
    for key, button in pairs(buttons or {}) do
        local is = A.ResetIs(key)
        button:SetEnabled(not is)
        button.art:SetDesaturated(is)
        button.art:SetAlpha(is and RESET_DIM or 1)
    end
end
function A.Resets()
    A.ResetsOf(W.resets)
end

-- the flyouts on the bars, in the order they are laid
local function Flyouts()
    local out = {}
    local units, used = F.Units()
    for f = 1, used do out[#out + 1] = units[f].flyout end
    return out
end

local function Current()
    local list = Flyouts()
    at = math.max(1, math.min(#list, at))
    return list[at], #list
end

-- a key as the game writes it, or the pad's symbol while the pad is the input in use
local function KeyName(key, pad)
    local text = F.PadInUse() and pad and F.PadText(pad) or ""
    if text == "" and key then text = GetBindingText and GetBindingText(key) or key end
    return text or ""
end
A.KeyName = KeyName

-- which flyouts' banners are open: by the flyout, for as long as it is one; EVERY for the spots of every
-- flyout
local opened = setmetatable({}, { __mode = "k" })
local EVERY = {}
opened[EVERY] = nil
local Banner, Row, Split

-- a flyout's own picture and name: those it was given, else its button's ability's
local function Face(flyout)
    local lead = flyout.main or flyout.entries[1]
    return flyout.icon or (lead and F.Icon(lead)) or nil, flyout.name or (lead and F.Name(lead)) or ""
end

-- The keys section: a banner for each flyout on the bars, and under an open one a row for each icon.
-- Each stands under the one before it, so the list is as long as it has to be.
function A.KeysRefresh()
    local w = W
    if not w.banners then return end
    local waiting = ns.Keys and ns.Keys.Waiting()
    local list = Flyouts()
    local last, drop = w.keysWait, -GAP
    local function Under(frame, down)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, down)
        frame:SetPoint("RIGHT", keysHolder, "RIGHT", -EDGE, 0)
        frame:Show()
        last = frame
    end
    -- First the keys of every flyout's spots, the same rows as the game's key menu has, so that every key is
    -- here in one place.
    -- His words (2026-11-24): "we need to provide ability to change the default flyout keybinds in our settings
    -- menu next to the specific flyout ones too (above them) so ppl can access everything in one place. while we
    -- can't do that in the keybindings menu itself due to limitations, we can at least put a message there (if
    -- there isn't already) that ... they should view our \"/ff\" settings to see full keybinding
    -- functionality", and "maybe dont mention api. no one using it will know what that means".
    -- That bar is no flyout's, and is told apart from the flyouts' own: it has no picture, its name standing where
    -- a flyout's picture does, and a line of the game's with a heading under it sets the flyouts' bars off from it.
    -- His snip and words (2026-12-10): "we need some form of visual difference and/or separation btwn the dfeault
    -- binds and all the others. right now it just looks like another flyout."
    local every = w.every
    if not every then
        every = Banner()
        every.every = true
        every.icon:Hide()
        every.text:ClearAllPoints()
        every.text:SetPoint("LEFT", BANNER_IN, BANNER_UP)
        w.every = every
    end
    every.text:SetText(TEXT.every)
    local all = opened[EVERY] == true
    every.open = all
    every.right:SetAtlas(all and BANNER.open or BANNER.shut, true)
    Under(every, drop)
    drop = -GAP / 2
    for i = 1, F.MAX do
        local row = every.rows[i]
        if all then
            row = row or Row(every, i)
            every.rows[i] = row
            row.icon:SetTexture(nil)
            row.label:SetText(TEXT.spot:format(i))
            local key, pad = Binds.Pick(i)
            local listening = waiting ~= nil and waiting.spot == true and waiting.i == i
            row.key:SetText(listening and TEXT.keyPress or KeyName(key or F.KEYS[i], pad or F.PADS[i]))
            row.key.tip = TEXT.spotTip:format(KeyName(F.KEYS[i], F.PADS[i]))
            A.KeyUsable(row.key, F.AnyOn(F.Bind), TEXT.bindNeeds)
            row.key.waiting = listening
            if row.key.SetSelected then row.key:SetSelected(listening) end
            Under(row, i == 1 and -ROW_TOP or 0)
        elseif row then
            row:Hide()
        end
    end
    -- the line and its heading, while there is a flyout's bar to stand under them
    w.split = w.split or Split()
    if #list > 0 then
        Under(w.split, -SPLIT_DOWN)
    else
        w.split:Hide()
    end
    for n, flyout in ipairs(list) do
        local banner = w.banners[n] or Banner()
        w.banners[n] = banner
        banner.flyout = flyout
        local icon, name = Face(flyout)
        banner.icon:SetTexture(icon)
        banner.text:SetText(name)
        local open = opened[flyout] == true
        banner.open = open
        banner.right:SetAtlas(open and BANNER.open or BANNER.shut, true)
        Under(banner, drop)
        drop = -GAP / 2
        for i = 1, F.MAX do
            local row = banner.rows[i]
            local entry = open and flyout.entries[i] or nil
            if entry then
                row = row or Row(banner, i)
                banner.rows[i] = row
                row.icon:SetTexture(F.Icon(entry))
                row.label:SetText(F.Name(entry))
                local key, pad, own = F.Picked(flyout, i)
                local listening = waiting ~= nil and waiting.flyout == flyout and waiting.i == i
                row.key:SetText(listening and TEXT.keyPress or KeyName(key, pad))
                row.key.tip = TEXT.keyTip .. "\n" .. (own and TEXT.keyOwn or TEXT.keySpot)
                A.KeyUsable(row.key, F.Bind(flyout), F.Own(flyout, "bind") == false and TEXT.bindOwn or TEXT.bindNeeds)
                -- lit as the game lights a key it is waiting to be given
                row.key.waiting = listening
                if row.key.SetSelected then row.key:SetSelected(listening) end
                Under(row, i == 1 and -ROW_TOP or 0)
            elseif row then
                row:Hide()
            end
        end
    end
    for n = #list + 1, #w.banners do
        local banner = w.banners[n]
        banner.flyout = nil
        banner:Hide()
        for _, row in pairs(banner.rows) do row:Hide() end
    end
    -- The words over the list stay as they are while a key is waited for; what is waited for is said on a
    -- line of its own under them, as high when empty as when not, so that nothing under it moves. Words of
    -- another length in their place moved the very rows being set. His words (2026-11-23): "can you stop
    -- hiding the \"The game's Keybindings options set a key for ....\" message when i click a bind to set
    -- in the settings? it's moving the page around and is a pain in the ass", and "you can just have the
    -- 2nd message show underneath or something idk... but you're moving the region i'm keybinding".
    w.keysNote:SetText(#list == 0 and TEXT.keysNone or TEXT.keysNote)
    local says = ""
    if waiting and waiting.spot then
        says = TEXT.spotWait:format(waiting.i)
    elseif waiting and waiting.flyout and waiting.flyout.entries[waiting.i] then
        says = TEXT.keysWait:format(F.Name(waiting.flyout.entries[waiting.i]))
    end
    w.keysWait:SetText(says)
    -- what stands under the list hangs on its last line
    w.keysFoot:ClearAllPoints()
    w.keysFoot:SetPoint("TOPLEFT", last, "BOTTOMLEFT")
end

-- A key's button in use, or grayed with why in red in its tip: with "Automatically keybind flyouts" off (`bound`)
-- its icons take no keys, but in gamepad mode the controller's buttons still pick them, and are set here.
function A.KeyUsable(button, bound, why)
    local on = bound or F.PadInUse()
    button:SetEnabled(on)
    button.warn = not on and why or nil
    if button.SetMotionScriptsWhileDisabled then button:SetMotionScriptsWhileDisabled(true) end
end

-- a press on a flyout's banner opens or shuts its rows
function A.KeysToggle(flyout)
    if not flyout then return end
    local K = ns.Keys
    local was = K and K.Waiting()
    if was and (was.flyout == flyout or (flyout == EVERY and was.spot)) then K.Stop() end
    opened[flyout] = not opened[flyout] or nil
    A.Refresh()
end
function A.KeysOpen(flyout) return opened[flyout == "every" and EVERY or flyout] == true end

-- The page's boxes and its slider as the settings are now, and nothing else of the page: for a setting changed
-- somewhere else while the page is there (the first-install window has some of the same, UI/Welcome.lua).
function A.Boxes()
    local w = W
    -- (the Keybindings page's boxes, with that page built)
    if w.bind then w.bind:SetChecked(F.Bind()) end
    if w.keysShow then w.keysShow:SetChecked(F.ShowKeys()) end
    -- the General page's, with that page built
    if not w.ranks then return end
    w.ranks:SetChecked(F.Ranked())
    w.hide:SetChecked(F.Hiding())
    w.twice:SetChecked(F.Twice())
    w.last:SetChecked(F.ShowLast())
    -- the wheel changes the one a button shows: out of use, saying why, while no button shows the last one used
    w.wheel:SetChecked(F.Wheel())
    w.wheel:SetEnabled(F.ShowLast())
    w.wheel.warn = not F.ShowLast() and TEXT.wheelNeeds or nil
    -- (its words grayed with it: white, they would read as in use)
    if w.wheel.words then
        local shade = F.ShowLast() and 1 or 0.5
        w.wheel.words:SetTextColor(shade, shade, shade)
    end
    w.away:SetChecked(F.Away())
    w.other:SetChecked(F.Other())
    w.hover:SetChecked(F.Hover())
    w.keep:SetChecked(F.Keep())
    w.hints:SetChecked(ns.Profiles.Hints())
    -- a flyout left open: its box, and its slider at the time kept for it, to be moved only with the box ticked
    local timed = F.CloseAfter() ~= nil
    w.closeOn:SetChecked(timed)
    w.syncing = true
    w.close:SetValue(F.CloseTime())
    w.syncing = nil
    w.close:SetEnabled(timed)
end

function A.Refresh()
    local w = ((panel and panel.arrange) or (keysPage and keysPage.arrange)) and W
    if w then
        A.KeysRefresh()
        A.Boxes()
        for _, drop in pairs(w.clicks or {}) do drop:GenerateMenu() end
        -- (the page's first line names the click that opens a flyout's window, as it is set now)
        if w.each then w.each:SetText(A.EachText()) end
        A.Resets()
    end
    -- the first-install window, if it is up, has the same rows
    if ns.Welcome then ns.Welcome.Sync() end
    local p = padPage and padPage.arrange
    if p then
        local flyout, count = Current()
        if flyout and held and not flyout.entries[held] then held = nil end
        if not flyout then held = nil end
        p.which:SetText(flyout and TEXT.which:format(at, count, F.Name(flyout.main)) or TEXT.none)
        p.prev:SetEnabled(count > 1)
        p.next:SetEnabled(count > 1)
        p.turn:SetEnabled(flyout ~= nil and F.UnitOf(flyout) ~= nil)
        p.off:SetEnabled(held ~= nil)
        p.icon:SetEnabled(flyout ~= nil)
        p.around:SetChecked(F.Around())
        p.faces:GenerateMenu()
        p.plate:SetChecked(F.Plate())
        for i, button in ipairs(p.icons) do
            local entry = flyout and flyout.entries[i]
            button:SetShown(entry ~= nil)
            if entry then button.icon:SetTexture(F.Icon(entry)) end
            -- the picked one grows and keeps its ring
            button:SetScale(held == i and GROW or 1)
            button.ring:SetShown(held == i)
        end
        local picked = held and flyout and F.Name(flyout.entries[held])
        p.status:SetText(picked and TEXT.held:format(picked) or TEXT.note)
    end
    if panel and panel.arrange and ns.ProfileUI and ns.ProfileUI.Fit then ns.ProfileUI.Fit() end
    if keysPage and keysPage.arrange and ns.KeysUI then ns.KeysUI.Fit() end
    if p and ns.ControllerUI then ns.ControllerUI.Fit() end
end

-- A click on the key of icon i of a flyout: the left button waits for the key it is to have, or stops
-- waiting; the right button gives the icon its spot's key back. `key`: the button clicked.
function A.Key(flyout, i, button, key)
    local K = ns.Keys
    if not (flyout and flyout.entries[i] and K) then return end
    local was = K.Waiting()
    K.Stop()
    if button == "RightButton" then
        F.SetKey(flyout, i, nil, true)
        local ok, why = F.SetKey(flyout, i, nil, false)
        if not ok and why then ns.Warn(why) end
    elseif not (was and was.flyout == flyout and was.i == i) then
        local ok, why = K.Listen(flyout, i, keysHolder, A.Refresh, key)
        if not ok and why then ns.Warn(why) end
    end
    A.Refresh()
end

-- A click on the key of spot i of every flyout: the left button waits for the key it is to have, or stops
-- waiting; the right button gives it its usual key back.
function A.SpotKey(i, button, key)
    local K = ns.Keys
    if not K then return end
    local was = K.Waiting()
    K.Stop()
    if button == "RightButton" then
        local ok, why = Binds.SetPick(i, nil, nil)
        if not ok and why then ns.Warn(why) end
    elseif not (was and was.spot and was.i == i) then
        local ok, why = K.ListenSpot(i, keysHolder, A.Refresh, key)
        if not ok and why then ns.Warn(why) end
    end
    A.Refresh()
end

-- a press on icon i: picks it up, puts it down, or moves the picked one there
function A.Pick(i)
    local flyout = Current()
    if not (flyout and flyout.entries[i]) then return end
    if not held then
        held = i
    elseif held == i then
        held = nil
    else
        local ok, why = F.Move(flyout, held, i)
        if not ok and why then ns.Warn(why) end
        held = nil
    end
    A.Refresh()
end

-- the picked icon off its flyout
function A.TakeOff()
    local flyout = Current()
    local unit, i = flyout and held and F.UnitOf(flyout), held
    held = nil
    if unit then F.TakeOff(unit, i) end
    A.Refresh()
end

function A.Step(by)
    if ns.Keys then ns.Keys.Stop() end
    local _, count = Current()
    if count > 0 then at = (at - 1 + by) % count + 1 end
    held = nil
    A.Refresh()
end

function A.Held() return held end
function A.At() return at end

-- the game's red for a warning
local WARN_R, WARN_G, WARN_B = 1, 0.125, 0.125
local function ShowTip(self)
    -- a row of what a flyout's keybind or a click does: what its choice does now (UI/Icon.lua, I.ActionTip)
    local lines = self.tipKey and ns.Icon.ActionTip(self.tipKey, nil) or { self.tip }
    if not lines[1] then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(lines[1], 1, 1, 1, 1, true)
    for i = 2, #lines do GameTooltip:AddLine(lines[i], 1, 1, 1, true) end
    if self.warn then GameTooltip:AddLine(self.warn, WARN_R, WARN_G, WARN_B, true) end
    GameTooltip:Show()
end
local function HideTip() GameTooltip:Hide() end

-- the Controller page's buttons
local function Button(label, tip, run)
    local button = CreateFrame("Button", nil, padHolder, "UIPanelButtonTemplate")
    button:SetText(label)
    button:SetSize(math.max(BUTTON_FLOOR, (button:GetTextWidth() or 0) + CHROME), LINE)
    button.tip = tip
    button:SetScript("OnClick", run)
    button:SetScript("OnEnter", ShowTip)
    button:SetScript("OnLeave", HideTip)
    return button
end

-- an icon dressed as a flyout's own, pressed to pick it or its place
local function Icon(i)
    local button = CreateFrame("Button", nil, padHolder)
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
    button.ring = button:CreateTexture(nil, "OVERLAY")
    button.ring:SetAtlas(Art.NAMES.frameOver)
    button.ring:SetSize(Art.OVER_W, Art.OVER_H)
    button.ring:SetPoint("TOPLEFT")
    button.ring:Hide()
    button:SetScript("OnClick", function() A.Pick(i) end)
    return button
end

-- a flyout's banner: the game's own section art, with the flyout's picture before its name
function Banner()
    local banner = CreateFrame("Button", nil, keysHolder)
    banner:Hide()
    banner:SetHeight(BANNER_H)
    banner.left = banner:CreateTexture(nil, "BACKGROUND")
    banner.left:SetAtlas(BANNER.left, true)
    banner.left:SetPoint("TOPLEFT")
    banner.right = banner:CreateTexture(nil, "BACKGROUND")
    banner.right:SetAtlas(BANNER.shut, true)
    banner.right:SetPoint("TOPRIGHT")
    banner.middle = banner:CreateTexture(nil, "BACKGROUND")
    banner.middle:SetAtlas(BANNER.middle, true)
    banner.middle:SetPoint("TOPLEFT", banner.left, "TOPRIGHT")
    banner.middle:SetPoint("TOPRIGHT", banner.right, "TOPLEFT")
    banner.icon = banner:CreateTexture(nil, "ARTWORK")
    banner.icon:SetSize(BANNER_ICON, BANNER_ICON)
    banner.icon:SetPoint("LEFT", BANNER_IN, BANNER_UP)
    banner.text = banner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    banner.text:SetPoint("LEFT", banner.icon, "RIGHT", GAP, 0)
    banner.text:SetJustifyH("LEFT")
    banner.rows = {}
    banner:SetScript("OnClick", function(self) A.KeysToggle(self.every and EVERY or self.flyout) end)
    return banner
end

-- what sets the flyouts' own bars off from the bar of every flyout's spots: a line across, and a heading under it
function Split()
    local split = CreateFrame("Frame", nil, keysHolder)
    split:Hide()
    split:SetHeight(SPLIT_LINE + SPLIT_GAP + SPLIT_TEXT)
    split.line = split:CreateTexture(nil, "ARTWORK")
    if Art.Known(SPLIT_ART) then split.line:SetAtlas(SPLIT_ART) else split.line:SetTexture(SPLIT_FILE) end
    split.line:SetHeight(SPLIT_LINE)
    split.line:SetPoint("TOPLEFT")
    split.line:SetPoint("TOPRIGHT")
    split.text = split:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    split.text:SetPoint("BOTTOMLEFT")
    split.text:SetJustifyH("LEFT")
    split.text:SetText(TEXT.yours)
    return split
end

-- a row under a banner: an icon's picture and name, and its key as the game's own key button
function Row(banner, i)
    local row = CreateFrame("Frame", nil, keysHolder)
    row:Hide()
    row:SetHeight(ROW_H)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_ICON, ROW_ICON)
    row.icon:SetPoint("LEFT", ROW_IN, 0)
    row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.label:SetPoint("LEFT", row.icon, "RIGHT", GAP, 0)
    row.label:SetWidth(LABEL_W)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    -- the game's key button; a client without it gets the game's plain button
    local made, key = pcall(CreateFrame, "Button", nil, row, KEY_BUTTON)
    if not made then key = CreateFrame("Button", nil, row, "UIPanelButtonTemplate") end
    row.key = key
    key:SetSize(KEY_W, KEY_H)
    key:SetPoint("LEFT", row.label, "RIGHT", GAP, 0)
    key:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    key:SetScript("OnClick", function(self, button)
        if banner.every then return A.SpotKey(i, button, self) end
        A.Key(banner.flyout, i, button, self)
    end)
    -- while it waits, a mouse button other than the left and the right pressed on it is the key
    key:SetScript("OnMouseDown", function(self, button)
        if ns.Keys then ns.Keys.Mouse(self, button) end
    end)
    key:SetScript("OnEnter", ShowTip)
    key:SetScript("OnLeave", HideTip)
    return row
end

-- built under the last control of the page, when the page is
-- the check box: ranks of one spell kept in rank order, or left as they are put
function A.Ranks(on)
    local ok, why = F.SetRanked(on)
    if not ok and why then ns.Warn(why) end
    A.Refresh()
end

-- the flyout shown here takes its next shape
function A.Turn()
    local flyout = Current()
    if flyout and ns.Turn then
        local ok, why = ns.Turn.Next(flyout)
        if not ok and why then ns.Warn(why) end
    end
    A.Refresh()
end

-- the other check box: items the player has none of are left out of flyouts, or stay grayed
function A.Hide(on)
    local ok, why = F.SetHiding(on)
    if not ok and why then ns.Warn(why) end
    A.Refresh()
end

-- A box whose setting lays nothing out shows what the setting is now, taken or refused, and nothing else on the
-- page is drawn anew for it: the whole page drawn at each tick was part of a hitch at each. His words
-- (2026-12-08): "why stutter so much when change setting".
local function Shows(name, on)
    if W[name] then W[name]:SetChecked(on) end
    -- the first-install window, if it is up, has some of the same boxes
    if ns.Welcome then ns.Welcome.Sync() end
end

-- the hints at the foot of the addon's tooltips, for the whole account
function A.Hints(on)
    ns.Profiles.SetHints(on)
    Shows("hints", ns.Profiles.Hints())
end

-- the icon and name window for the flyout shown on the Controller page
function A.IconName()
    local flyout = Current()
    if flyout and ns.Icon then ns.Icon.Open(flyout) end
end

-- a flyout's key pressed again while it is open casts the icon picked last from it, or only shuts it
function A.Twice(on)
    local ok, why = F.SetTwice(on)
    if not ok and why then ns.Warn(why) end
    Shows("twice", F.Twice())
end

-- a flyout left open closes by itself after the slider's time, in seconds (the slider moves only with its box
-- ticked: A.CloseOn)
function A.Close(seconds)
    local w = W
    if w.syncing then return end
    local ok, why = F.SetCloseAfter(seconds)
    if ok then
        -- the first-install window, if it is up, has the same slider
        if ns.Welcome then ns.Welcome.Sync() end
        return
    end
    -- refused (in a fight): it says why, and the slider goes back to the time that is set. Nothing else on the
    -- page turns on this setting, so the page is not drawn anew at each step of the slider.
    if why then ns.Warn(why) end
    if not w.close then return end
    w.syncing = true
    w.close:SetValue(F.CloseTime())
    w.syncing = nil
end

-- A flyout left open closes by itself, after the time its slider stands at, or stays open until it is shut: the
-- box for it. Nothing is laid out for it, and of the page only the box and its slider are set.
function A.CloseOn(on)
    local ok, why = F.SetCloseAfter(on and F.CloseTime() or 0)
    if not ok and why then ns.Warn(why) end
    A.Boxes()
    if ns.Welcome then ns.Welcome.Sync() end
end

-- a click anywhere off an open flyout shuts it, or only its button, its key and Escape do
function A.Away(on)
    local ok, why = F.SetAway(on)
    if not ok and why then ns.Warn(why) end
    Shows("away", F.Away())
end

-- the key of another bar button shuts an open flyout, or only its button, its key and Escape do
function A.Other(on)
    local ok, why = F.SetOther(on)
    if not ok and why then ns.Warn(why) end
    Shows("other", F.Other())
end

-- the mouse moved onto a flyout's bar button opens the flyout, or only a click and its key do
function A.Hover(on)
    local ok, why = F.SetHover(on)
    if not ok and why then ns.Warn(why) end
    Shows("hover", F.Hover())
end

-- the mouse wheel on a flyout's bar button changes the ability it shows, or does nothing there
function A.Wheel(on)
    local ok, why = F.SetWheel(on)
    if not ok and why then ns.Warn(why) end
    A.Boxes()
end

-- a flyout stays open after a cast from it, or shuts as the game's own do
function A.Keep(on)
    local ok, why = F.SetKeep(on)
    if not ok and why then ns.Warn(why) end
    Shows("keep", F.Keep())
end

-- the icons of an open flyout take keys, or only the mouse and a controller's buttons pick them: the rows of keys go
-- in or out of use with it
function A.Bind(on)
    local ok, why = F.SetBind(on)
    if not ok and why then ns.Warn(why) end
    A.Refresh()
end

-- the icons of an open flyout show their keys, or none
function A.KeysShow(on)
    F.SetShowKeys(on)
    Shows("keysShow", F.ShowKeys())
end

-- Ticked on, it asks first, saying in red what it costs: the key that opened a flyout no longer shuts it.
-- His words (2026-11-24): "with the double click to cast last setting, i just realized that goes against
-- the flow of the key toggling the flyout in the first place. so i think we need a popup warning in red
-- text, and tooltip for it in red text, that lets the user know they will no longer be able to close the
-- flyout with the same key immediately after opening it, and that they'll have to use esc or whatever
-- instead."
-- The game's own question, once per tick; turned off, it is off at once.
StaticPopupDialogs.FALLENSFLYOUTS_TWICE = {
    text = "%s",
    button1 = TEXT.twiceOn,
    button2 = CANCEL,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
    preferredIndex = 3,
    OnAccept = function() A.Twice(true) end,
    -- the box shows it is still off
    OnCancel = function() Shows("twice", F.Twice()) end,
}
function A.AskTwice(on)
    if on and not F.Twice() and not InCombatLockdown() then
        Shows("twice", F.Twice())
        return StaticPopup_Show("FALLENSFLYOUTS_TWICE", TEXT.twiceAsk:format(TEXT.twice, TEXT.twiceTip,
            TEXT.twiceWarn))
    end
    A.Twice(on)
end

-- the controller's two: flyouts around the button in gamepad mode, and which of its crosses picks first
function A.Around(on)
    local ok, why = F.SetAround(on)
    if not ok and why then ns.Warn(why) end
    A.Refresh()
end
-- the four ways a new flyout's cross is chosen, as the drop down lists them
function A.Cross(cross)
    local ok, why = F.SetCross(cross)
    if not ok and why then ns.Warn(why) end
    A.Refresh()
end
function A.FillCross(_, root)
    local function IsOn(cross) return F.Cross() == cross end
    for _, cross in ipairs({ "opposite", "dpad", "face", "same" }) do
        root:CreateRadio(TEXT.cross[cross], IsOn, A.Cross, cross)
    end
end
function A.Plate(on)
    local ok, why = F.SetPlate(on)
    if not ok and why then ns.Warn(why) end
    A.Refresh()
end

-- A player's ask, passed on by him (2026-11-25): "someone requested the flyout icon to change to be whatever
-- the last-casted spell from the flyout is."
function A.Last(on)
    local ok, why = F.SetShowLast(on)
    if not ok and why then ns.Warn(why) end
    A.Refresh()
    -- the first-install window, if it is up, has the same box
    if ns.Welcome then ns.Welcome.Sync() end
end

-- the game's own check box, after another on its line or under one, with its words and its tip
local function Check(parent, text, tip, run, after, under)
    local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    if under then
        box:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, -GAP / 2)
    else
        box:SetPoint("LEFT", after, "RIGHT", GAP * 2, 0)
    end
    local label = box.Text or box.text
    if not label then
        label = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:SetPoint("LEFT", box, "RIGHT", GAP / 2, 0)
    end
    label:SetText(text)
    -- its words in white, a heading being the only gold on a page (Options/Profiles.lua, ns.OptionsRule tells why)
    ns.OptionsWhite(label)
    box.words = label
    box.tip = tip
    box:SetScript("OnClick", function(self) run(self:GetChecked() and true or false) end)
    box:SetScript("OnEnter", ShowTip)
    box:SetScript("OnLeave", HideTip)
    return box, label
end

-- a heading as the page's others, `down` under what is above it
local function Head(parent, text, above, down)
    local head = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    head:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, down)
    head:SetText(text)
    return ns.OptionsRule(head)
end

-- a flyout changed elsewhere shows here at once, on whichever page is up
local watching = false
local function Watch()
    if watching then return end
    watching = true
    F.Watch(function(what)
        if what == "laid" and ((panel and panel:IsVisible()) or (padPage and padPage:IsVisible())) then A.Refresh() end
    end)
end

-- At the top of the addon's General page: what a flyout's keybind does (F.KeyShown) and what a click of each mouse
-- button on its bar button does (F.Click), the game's drop downs under a heading of their own, each with its words
-- before it in one column: "Keybind action:", "Left-click action:", "Right-click action:", "Middle-click action:".
-- Each flyout's own word on them is in its window. His words (2026-12-10): "maybe we should allow all of those to be
-- changed. make sure the ui change for it is good", "these options for bindings are of course GENERAL settings, yes?",
-- and of where they stand: "put the \"clicks on a flyout's button\" at the top of the general page"; then, of a drop
-- down of clicks for each thing done (2026-12-11): "maybe like... \"Keybind action:\", \"Left-click action:\",
-- \"Right-click action\"? just trying to make it more intuitive and less jumbled."
-- Gives back what the next part of the page stands under: a mark at the heading's edge, under the last drop down.
function A.BuildClicks(page, scrolled)
    if page.clicksPart then return page.clicksPart.foot end
    local on = scrolled or page
    local IT = ns.Icon.TEXT
    -- first, as wide as the page: these are every flyout's, and where one flyout's own are set
    local each = on:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    each:SetPoint("TOPLEFT", on, "TOPLEFT", EDGE, -EDGE)
    each:SetPoint("RIGHT", on, "RIGHT", -EDGE, 0)
    each:SetJustifyH("LEFT")
    each:SetTextColor(WARN_R, WARN_G, WARN_B)
    each:SetText(A.EachText())
    local head = on:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    head:SetPoint("TOPLEFT", each, "BOTTOMLEFT", 0, -GAP * 2)
    head:SetText(TEXT.clicksHead)
    ns.OptionsRule(head)
    local part = { head = head, each = each, clicks = {}, labels = {}, resets = {} }
    -- the rows: the keybind's and the three mouse buttons', then the one for a click with a key held
    local rows = {}
    for i, key in ipairs(CLICK_ROWS) do rows[i] = key end
    rows[#rows + 1] = "held"
    local labelW = 0
    for _, key in ipairs(rows) do
        local label = on:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:SetText(IT[key])
        labelW = math.max(labelW, label:GetStringWidth() or 0)
        part.labels[key] = label
    end
    for i, key in ipairs(rows) do
        local drop = CreateFrame("DropdownButton", nil, on, "WowStyle1DropdownTemplate")
        drop:SetWidth(CLICK_W)
        drop:SetPoint("TOPLEFT", head, "BOTTOMLEFT", labelW + GAP * 2, -GAP - (i - 1) * CLICK_STEP)
        part.labels[key]:SetPoint("LEFT", drop, "LEFT", -(labelW + GAP * 2), 0)
        drop.tipKey = key
        drop:HookScript("OnEnter", ShowTip)
        drop:HookScript("OnLeave", HideTip)
        if key == "held" then
            -- (what it reads is the whole of the three: the game would join each menu's own pick)
            if drop.SetSelectionText then drop:SetSelectionText(function() return ns.Icon.HeldText(nil) end) end
            drop:SetupMenu(A.FillHeld)
        else
            drop:SetupMenu(A.FillClick(key))
        end
        part.clicks[key] = drop
        -- after it, the button that gives the row back what the addon ships with
        part.resets[key] = A.ResetButton(on, key)
        part.resets[key]:SetPoint("LEFT", drop, "RIGHT", GAP, 0)
    end
    ns.Log("general: its rows' reset buttons wear " .. tostring(part.resets.keyShown.shows))
    part.foot = CreateFrame("Frame", nil, on)
    part.foot:SetSize(FOOT, FOOT)
    part.foot:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -(GAP + #rows * CLICK_STEP))
    page.clicksPart = part
    return part.foot
end

-- On the addon's page, under the size: General, the settings for every flyout; what opens and shuts a flyout, under
-- a heading of its own. (The keys of each flyout are on the Keybindings page: A.BuildKeys.)
function A.Build(page, above, scrolled)
    if page.arrange then return end
    panel, holder = page, scrolled or page
    local w = W
    local general = Head(holder, TEXT.general, above, -GAP * 3)
    -- Two columns at fixed places, each row a pair on one subject: the second column starts past the widest
    -- box and words of the first, measured at this client's size of text, so every row lines up.
    -- His snip (2026-11-25): "ugly. pls have fixed columns, not this mess where one option appears direcrtly asfter
    -- another causing misalignment"
    -- The boxes stand in groups, each under its heading and all in the same two columns: General, then what shuts
    -- an open flyout (TEXT.closing tells why that has a heading of its own).
    local groups = {
        { head = general, rows = {
            { { "ranks", TEXT.ranks, TEXT.ranksTip, A.Ranks }, { "hide", TEXT.hide, TEXT.hideTip, A.Hide } },
            { { "twice", TEXT.twice, TEXT.twiceTip, A.AskTwice }, { "last", TEXT.last, TEXT.lastTip, A.Last } },
            -- (under the box for the last one used, which it goes with)
            { { "hints", TEXT.hints, TEXT.hintsTip, A.Hints }, { "wheel", TEXT.wheel, TEXT.wheelTip, A.Wheel } },
        } },
        { text = TEXT.closing, rows = {
            -- what opens a flyout first, then what shuts it
            { { "hover", TEXT.hover, TEXT.hoverTip, A.Hover } },
            { { "away", TEXT.away, TEXT.awayTip, A.Away }, { "other", TEXT.other, TEXT.otherTip, A.Other } },
            -- the box for a flyout left open, its slider under it (further down); beside it, a flyout kept open
            { { "closeOn", TEXT.close, TEXT.closeTip, A.CloseOn }, { "keep", TEXT.keep, TEXT.keepTip, A.Keep } },
        } },
    }
    local cells, widest = {}, 0
    for g, group in ipairs(groups) do
        for r, row in ipairs(group.rows) do
            for c, spec in ipairs(row) do
                local box, label = Check(holder, spec[2], spec[3], spec[4], nil, general)
                w[spec[1]] = box
                cells[#cells + 1] = { box = box, group = g, row = r, column = c }
                if c == 1 then widest = math.max(widest, (box:GetWidth() or 0) + (label:GetStringWidth() or 0)) end
            end
        end
    end
    local second, step = widest + GAP * 4, (w.ranks:GetHeight() or 0) + GAP / 2
    for _, cell in ipairs(cells) do
        local group = groups[cell.group]
        -- a heading after the first stands under the last row of the group before it, at the same edge
        if not group.head then group.head = Head(holder, group.text, groups[cell.group - 1].last, -GAP * 2.5) end
        cell.box:ClearAllPoints()
        cell.box:SetPoint("TOPLEFT", group.head, "BOTTOMLEFT", cell.column == 1 and 0 or second,
            -GAP - (cell.row - 1) * step)
        if cell.column == 1 then group.last = cell.box end
    end
    w.closing = groups[2].head
    w.twice.warn = TEXT.twiceWarn
    -- (out of use it still shows its tip, which says why)
    if w.wheel.SetMotionScriptsWhileDisabled then w.wheel:SetMotionScriptsWhileDisabled(true) end
    -- A flyout left open closes by itself: the box for it is the last of the group's, and under it, in from it, stands
    -- the game's slider for the time, one to five seconds, with no name of its own (the box has it), as in the
    -- first-install window. The slider moves only while the box is ticked (A.Boxes), and tells of itself as the box
    -- does. It stood beside the box where the second column starts, and so under the box of that column. His snip
    -- and words (2026-12-09): "slider looks ilke it belongs to the checkbox above it. you need to bring these
    -- together or put the slider under the close a flyout left open box".
    local unnamed
    w.close, unnamed = ns.OptionsSlider(holder, "", 1, F.WAIT_HIGH, 1, A.Close, function(value)
        return TEXT.seconds:format(math.floor((tonumber(value) or 0) + 0.5))
    end)
    unnamed:Hide()
    w.close:ClearAllPoints()
    w.close:SetPoint("TOPLEFT", w.closeOn, "BOTTOMLEFT", SLIDER_IN, 0)
    w.close.tip = TEXT.closeTip
    if w.close.Slider and w.close.Slider.HookScript then
        w.close.Slider.tip = TEXT.closeTip
        w.close.Slider:HookScript("OnEnter", ShowTip)
        w.close.Slider:HookScript("OnLeave", HideTip)
    end
    -- the clicks on a flyout's button, built at the page's top before this (A.BuildClicks)
    local top = page.clicksPart or {}
    w.clicks, w.clickLabels, w.clicksHead, w.each = top.clicks or {}, top.labels or {}, top.head, top.each
    w.resets = top.resets or {}
    -- the page ends under the slider, as far down as it reaches
    w.foot = CreateFrame("Frame", nil, holder)
    w.foot:SetSize(FOOT, FOOT)
    w.foot:SetPoint("TOPLEFT", w.closeOn, "BOTTOMLEFT", 0, -(w.close:GetHeight() or 0))
    panel.arrange = w
    Watch()
    A.Refresh()
end

-- THE KEYBINDINGS PAGE: the keys that pick each flyout's icons, a page of its own after Automatic Flyouts, as the game
-- keeps its own Keybindings apart from its options. They stood under General's settings. His words (2026-12-12): "i
-- feel like we should have an extra tab here solely for \"Keybindings\" to put the flyout keybindings section in.
-- since those aren't really settings? idk"
function A.BuildKeys(page, scrolled)
    if page.arrange then return end
    keysPage, keysHolder = page, scrolled or page
    local w = W
    local keysHead = keysHolder:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    keysHead:SetPoint("TOPLEFT", keysHolder, "TOPLEFT", EDGE, -EDGE)
    keysHead:SetText(TEXT.keysHead)
    ns.OptionsRule(keysHead)
    w.keysHead = keysHead
    w.keysNote = keysHolder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    w.keysNote:SetPoint("TOPLEFT", keysHead, "BOTTOMLEFT", 0, -GAP)
    w.keysNote:SetPoint("RIGHT", keysHolder, "RIGHT", -EDGE, 0)
    w.keysNote:SetJustifyH("LEFT")
    w.keysNote:SetText(TEXT.keysNote)
    -- whether the icons take keys, then whether they show them: boxes of the keys' own group, under its words and
    -- over the list
    w.bind = Check(keysHolder, TEXT.bind, TEXT.bindTip, A.Bind, nil, w.keysNote)
    w.bind:ClearAllPoints()
    w.bind:SetPoint("TOPLEFT", w.keysNote, "BOTTOMLEFT", 0, -GAP / 2)
    w.keysShow = Check(keysHolder, TEXT.keysShow, TEXT.keysShowTip, A.KeysShow, nil, w.bind)
    w.keysWait = keysHolder:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    w.keysWait:SetPoint("TOPLEFT", w.keysShow, "BOTTOMLEFT", 0, -GAP / 2)
    w.keysWait:SetPoint("RIGHT", keysHolder, "RIGHT", -EDGE, 0)
    w.keysWait:SetHeight(WAIT_H)
    w.keysWait:SetJustifyH("LEFT")
    w.keysWait:SetWordWrap(false)
    -- a banner for each flyout, made as there are flyouts (A.KeysRefresh); the page ends under its last line
    w.banners = {}
    w.keysFoot = CreateFrame("Frame", nil, keysHolder)
    w.keysFoot:SetSize(FOOT, FOOT)
    w.keysFoot:SetPoint("TOPLEFT", w.keysWait, "BOTTOMLEFT")
    -- the page put away ends a wait for a key
    keysHolder:HookScript("OnHide", function() if ns.Keys then ns.Keys.Stop() end end)
    page.arrange = w
    Watch()
    A.Refresh()
end

-- The Controller page: what it is for, first; the settings of gamepad mode; then arranging a flyout
-- without a drag.
function A.BuildPad(page, scrolled)
    if page.arrange then return end
    padPage, padHolder = page, scrolled or page
    local p = {}
    local title = padHolder:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", padHolder, "TOPLEFT", EDGE, -EDGE)
    title:SetText(TEXT.pad)
    ns.OptionsRule(title)
    -- as wide as the page, on as many lines as it takes
    p.live = padHolder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    p.live:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -GAP)
    p.live:SetPoint("RIGHT", padHolder, "RIGHT", -EDGE, 0)
    p.live:SetJustifyH("LEFT")
    p.live:SetText(TEXT.live)
    local padHead = Head(padHolder, TEXT.padHead, p.live, -GAP * 3)
    p.around = Check(padHolder, TEXT.around, TEXT.aroundTip, A.Around, nil, padHead)
    p.around:ClearAllPoints()
    p.around:SetPoint("TOPLEFT", padHead, "BOTTOMLEFT", 0, -GAP)
    p.plate = Check(padHolder, TEXT.plate, TEXT.plateTip, A.Plate, nil, p.around)
    -- which cross picks the icons of a flyout made from now on: the game's drop down, its words over it
    local crossLabel = padHolder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    crossLabel:SetPoint("TOPLEFT", p.plate, "BOTTOMLEFT", 0, -GAP)
    crossLabel:SetText(TEXT.faces)
    p.faces = CreateFrame("DropdownButton", nil, padHolder, "WowStyle1DropdownTemplate")
    p.faces:SetPoint("TOPLEFT", crossLabel, "BOTTOMLEFT", 0, -GAP / 2)
    p.faces:SetWidth(260)
    p.faces.tip = TEXT.facesTip
    p.faces:HookScript("OnEnter", ShowTip)
    p.faces:HookScript("OnLeave", HideTip)
    p.faces:SetupMenu(A.FillCross)
    local head = Head(padHolder, TEXT.head, p.faces, -GAP * 3)
    p.status = padHolder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    p.status:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -GAP)
    p.status:SetJustifyH("LEFT")
    p.prev = Button(TEXT.prev, TEXT.prevTip, function() A.Step(-1) end)
    p.prev:SetPoint("TOPLEFT", p.status, "BOTTOMLEFT", 0, -GAP * 2)
    p.next = Button(TEXT.next, TEXT.nextTip, function() A.Step(1) end)
    p.next:SetPoint("LEFT", p.prev, "RIGHT", GAP / 2, 0)
    -- for those with no mouse to pull a flyout's grip
    p.turn = Button(TEXT.turn, TEXT.turnTip, A.Turn)
    p.turn:SetPoint("LEFT", p.next, "RIGHT", GAP / 2, 0)
    p.which = padHolder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    p.which:SetPoint("LEFT", p.turn, "RIGHT", GAP, 0)
    p.icons = {}
    for i = 1, F.MAX do
        local button = Icon(i)
        if i == 1 then
            button:SetPoint("TOPLEFT", p.prev, "BOTTOMLEFT", GAP / 2, -GAP * 2)
        else
            button:SetPoint("LEFT", p.icons[i - 1], "RIGHT", Art.NEXT * 2, 0)
        end
        p.icons[i] = button
    end
    p.off = Button(TEXT.off, TEXT.offTip, A.TakeOff)
    p.off:SetPoint("TOPLEFT", p.icons[1], "BOTTOMLEFT", -GAP / 2, -GAP * 2)
    -- the icon and name window for the flyout shown here, as a right-click on its bar button opens it
    p.icon = Button(TEXT.iconName, TEXT.iconNameTip, A.IconName)
    p.icon:SetPoint("LEFT", p.off, "RIGHT", GAP / 2, 0)
    padPage.arrange = p
    Watch()
    A.Refresh()
end

-- The Controller page, under the addon's own in the game's options beside Automatic Flyouts: what only a
-- controller needs, said so in its name and in its first words (A.BuildPad). Listed by Options/Auto.lua,
-- right after its own page, so that it stands after Automatic Flyouts.
do
    local UI = {}
    ns.ControllerUI = UI
    local page = CreateFrame("Frame")
    page:Hide()
    page.name = TEXT.pad
    UI.panel = page

    function UI.Build()
        if page.built then return end
        ns.Start()
        A.BuildPad(page, ns.OptionsScroller(page))
        page.built = true
    end

    -- it scrolls as far as its lowest control
    function UI.Fit()
        if page.built then ns.OptionsFit(page, page.arrange and page.arrange.off) end
    end

    function UI.Register()
        if Settings and Settings.RegisterCanvasLayoutSubcategory and ns.OptionsCategory then
            Settings.RegisterCanvasLayoutSubcategory(ns.OptionsCategory, page, TEXT.pad)
        end
    end

    page:SetScript("OnShow", function()
        UI.Build()
        A.Refresh()
        -- measured once the game has placed the page in its window
        C_Timer.After(0, UI.Fit)
        if ns.OptionsPageShown then ns.OptionsPageShown(page) end
    end)
    page:SetScript("OnHide", function()
        if ns.OptionsPageHidden then ns.OptionsPageHidden() end
    end)
end

-- The Keybindings page (A.BuildKeys), listed by Options/Auto.lua after Automatic Flyouts and before Controller.
do
    local UI = {}
    ns.KeysUI = UI
    local page = CreateFrame("Frame")
    page:Hide()
    page.name = TEXT.keysPage
    UI.panel = page

    function UI.Build()
        if page.built then return end
        ns.Start()
        A.BuildKeys(page, ns.OptionsScroller(page))
        page.built = true
    end

    -- it scrolls as far as the last line of its list
    function UI.Fit()
        if page.built then ns.OptionsFit(page, page.arrange and page.arrange.keysFoot) end
    end

    function UI.Register()
        if Settings and Settings.RegisterCanvasLayoutSubcategory and ns.OptionsCategory then
            UI.category = Settings.RegisterCanvasLayoutSubcategory(ns.OptionsCategory, page, TEXT.keysPage)
        end
    end

    page:SetScript("OnShow", function()
        UI.Build()
        A.Refresh()
        -- measured once the game has placed the page in its window
        C_Timer.After(0, UI.Fit)
        if ns.OptionsPageShown then ns.OptionsPageShown(page) end
    end)
    page:SetScript("OnHide", function()
        if ns.OptionsPageHidden then ns.OptionsPageHidden() end
    end)
end
