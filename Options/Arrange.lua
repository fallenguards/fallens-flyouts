local _, ns = ...
-- luacheck: read globals CreateFrame GameTooltip GetBindingText Settings C_Timer StaticPopup_Show InCombatLockdown
-- luacheck: read globals CANCEL ALT_KEY CTRL_KEY SHIFT_KEY NONE_KEY NONE ColorPickerFrame OpacitySliderFrame
-- luacheck: read globals IsMouseButtonDown
-- luacheck: globals StaticPopupDialogs

-- Flyout settings: General and Flyout keybindings on the addon's page; controller-only ones on Controller.
-- The Controller page (end of file) also arranges a flyout without a drag: pick an icon, then its place.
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
    clicksHead = "Keybind and clicks",
    -- its two columns, and each with the key "Modifier" picks held
    colButton = "Flyout button",
    colInner = "Flyout's inner abilities",
    colHeld = "%s, %s held",
    styleHead = "Flyout style",
    percentOf = "%d%%",
    -- the Custom ring style's colors as a list, where the game's color window is not opened (gamepad mode)
    colors = { "Black", "Dark gray", "Gray", "White", "Gold", "Bronze", "Red", "Orange", "Green", "Teal", "Blue",
        "Purple" },
    opacityOf = "Opacity %d%%",
    -- a ring opened by its key closes as the key is let go (F.RingShut); every flyout's style a Radial one only
    ringShut = "Close a ring when its key is let go",
    ringRim = "Show a ring's border",
    ringRimTip = "The \"Gamepad\" ring style's wheel is one drawing and stays whole.",
    ringRimNot = "Not for the \"Gamepad\" and \"No background\" ring styles.",
    ringShutNot = "Only while \"Keybind action\" is \"Opens the flyout\".",
    ringNeeds = "Needs \"Show the flyout background\".",
    ringShutTip = "A ring opened by holding its key closes as the key is let go, casting the icon the mouse points "
        .. "at. A ring opened by a click stays open.",
    -- the last part of the General page: the direction flyouts open in by default (Core/Ways.lua)
    wayHead = "Flyout direction",
    wayNote = "Automatic opens flyouts toward the middle of the screen. Bars that run side to side open them up or "
        .. "down, and vertical bars open them left or right.",
    -- (the grip's picture, then the tab's name)
    wayOwn = "You can also turn a single flyout. Put your mouse on it while it is open and drag "
        .. "the%s that appears at its end, or pick a \"Direction\" on its \"%s\" tab. It keeps "
        .. "that direction whatever is set here.",
    wayPad = "In gamepad mode every bar has the same direction.",
    -- General page heading, in the red of "For this flyout only...": each flyout can have its own settings.
    -- %s names the click set to open a flyout's window (I.WinClick), else the Your Flyouts right-click.
    each = "These settings are for every flyout. You can change them for individual flyouts by %s their flyout "
        .. "button and going to the \"%s\" tab.",
    eachListed = "These settings are for every flyout. You can change them for individual flyouts by right-clicking "
        .. "them on the Your Flyouts page and going to the \"%s\" tab.",
    -- Per-row reset button: restores the shipped value and names it; grayed while the row has it.
    reset = "Reset to default",
    resetTo = "Default: %s",
    resetIs = "Already the default.",
    keysNote = "Every flyout picks its icons with the keys of their spots: set those under Default flyout binds. A "
        .. "flyout's own bar gives an icon a key of its own in that flyout. Click a key and press the new one; "
        .. "right-click gives the usual one back.",
    -- The spots of every flyout, above each flyout's own.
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
    -- Automatically keybind flyouts (F.Bind).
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
    fromLeft = "Number icons left to right",
    fromLeftTip = "The icons of a flyout that opens to the left read 1, 2, 3 from its left end. Off, 1 is the icon "
        .. "next to its button.",
    general = "General",
    -- Mouseover opening first, then the closing boxes and slider, under one heading.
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
    turnNot = "Not for a flyout that opens as a ring (\"Flyout style\").",
    turnTip = "Turns the flyout to open another way: to each side of its button, straight out or lying along it.",
    ranks = "Keep a spell's ranks in order",
    ranksTip = "Ranks of one spell in a flyout stay in rank order, Rank 1 first.",
    hide = "Hide items I have none of",
    hideTip = "Flyouts you make by hand leave out items you have none of, and take them back when you have some "
        .. "again. They show, grayed, while the flyout's window is open. Off, they always show, grayed. Automatic "
        .. "flyouts always show only what is in your bags.",
    hideSpells = "Hide spells I have not learned",
    hideSpellsTip = "A flyout can hold spells this character does not have, such as a talent from your other spec or "
        .. "a spell an alt has not trained yet. On, they are left out until the character has them. Off, they show "
        .. "grayed. They always show while the flyout's window is open.",
    conjure = "Remake conjured items",
    conjureTip = "When you run out of a conjured item in a flyout you made by hand, such as a Mana Gem, a "
        .. "Healthstone or conjured food or water, a press of its icon casts the spell that makes it, if this "
        .. "character knows that spell. Once you have the item again, the icon uses it. If you run out in a fight, "
        .. "the icon changes when the fight ends.",
    around = "Open around the button in gamepad mode",
    aroundTip = "On the bars of gamepad mode a flyout opens around its button, each icon on the side its pad "
        .. "button is: up, right, down, left. Off, it opens as a strip.",
    twice = "Press a flyout's key again for the last one used",
    -- A key that is also one of the flyout's icon keys stays that icon's (BIND in Core/Flyouts.lua).
    twiceTip = "With a flyout open, pressing its key again casts the icon you picked from it last, and shuts "
        .. "it. If its key is also one of its icon keys (a flyout on 1, say), that key still picks its own icon: "
        .. "1 then 1 casts the first icon.",
    -- what the setting costs, in red in its tooltip and in the question before it is turned on
    twiceWarn = "Its key no longer shuts an open flyout: Escape (B on a controller) or a click on its bar "
        .. "button does.",
    twiceAsk = "%s\n\n%s\n\n|cffff2020%s|r",
    -- why it is grayed: no flyout's key opens it, so its key is never pressed again on an open one
    twiceNot = "Only while \"Keybind action\" is \"Opens the flyout\".",
    wheelTurn = "Not while the keybind or a click is set to \"Casts its icons in sequence\": the button shows the "
        .. "icon cast next.",
    twiceOn = "Turn On",
    last = "Show the last used ability on its button",
    lastTip = "A flyout's bar button shows the icon you picked from it last, with its cooldown and tooltip, until "
        .. "you pick another.",
    -- Click-away keeps the click's own work; in a fight F.AwayWrap (Core/Flyouts.lua) handles it.
    -- Close a flyout left open: a box like the others, its 1 to 5 s slider active only while ticked.
    close = "Close a flyout left open",
    closeTip = "An open flyout closes by itself when nothing is picked from it for the time set. The mouse over "
        .. "the flyout, or its key held down, keeps it open.",
    seconds = "%d sec",
    keep = "Keep a flyout open after casting from it",
    -- Shown only while Keep is ticked: the one click that still shuts it.
    -- Placed with the closing settings, worded as a cast from the flyout, apart from the button's clicks.
    keepExcept = "Except a cast by:",
    keepExceptTip = "A cast from the open flyout by this click closes it as usual. Its icons' keys keep it open either "
        .. "way.",
    keepNone = "None",
    keepRight = "Right-click",
    keepLeft = "Left-click",
    keepTip = "Casting from an open flyout leaves it open, so you can cast several in a row. Its keybind, a click on "
        .. "its button, or Escape closes it, as do the other closing settings that are on.",
    pin = "Keep a flyout open when another opens",
    pinTip = "Several flyouts can be open at once. Each stays open until you press its own key or click its button. "
        .. "The other settings that close a flyout do not apply to it. Those open when you log out are open when you "
        .. "log in. Not for a flyout that opens as a ring.",
    -- what it costs, in red: in its tip and in the question before it is turned on
    pinWarn = "While this is on, the keys and controller buttons for icons inside flyouts are off, as several open "
        .. "flyouts would conflict over them. You pick the icons with the mouse. The keys you set are kept, and work "
        .. "again when you turn this off.",
    -- in short, under its box on the page
    pinNote = "The keys and controller buttons for icons inside flyouts are off while this is on.",
    -- the same for one flyout, in its window
    pinWarnOwn = "While this is on, the keys and controller buttons for this flyout's icons are off. You pick them "
        .. "with the mouse. The keys you set are kept, and work again when you turn this off.",
    pinOn = "Turn On Anyway",
    pinKeys = "Off while \"Keep a flyout open when another opens\" is on for this flyout.",
    pinBar = "%s |cffff2020(keys off)|r",
    away = "Click elsewhere to shut a flyout",
    awayTip = "With a flyout open, a left or right click anywhere off it shuts it, and the click still does what "
        .. "it would. In combat, that one click on the game world targets what is under the mouse (left) or turns "
        .. "the camera while held (right), and does no more.",
    -- The key still does its own work (F.OTHER in Core/Flyouts.lua).
    other = "Press another ability's key to shut a flyout",
    otherTip = "With a flyout open, pressing the key of another action bar button shuts it, and that button is "
        .. "used as its key always uses it. Keys that move you, turn the camera, or pick a target shut nothing. "
        .. "With Press and Hold Casting on, that one press does not repeat while held.",
    -- A player's ask (issue 2): "a nice to have would be to have the option to open the flyout on mouseover as well."
    -- Opened so, it shuts once the mouse leaves it, its arrow and its button (F.HOVER in Core/Flyouts.lua).
    hover = "Open a flyout on mouseover",
    hoverTip = "Moving the mouse onto a flyout's bar button or its arrow opens the flyout. Opened this way, it "
        .. "closes when the mouse leaves it and its button. Click the button to keep it open.",
    -- A player's ask (issue 9): "an option to open on mouseover only while a modifier (Shift, say) is held as the
    -- mouse enters the button". Beside the box, there only while it is ticked; the keys as the game's own options
    -- name them (its Self Cast Key).
    hoverWith = "Only while holding:",
    hoverWithTip = "A flyout opens on mouseover only while this key is held as the mouse moves onto its button. With "
        .. "None it opens any time.",
    -- Under the box it depends on, and disabled while that one is off.
    wheel = "Scroll on its button to change the ability shown",
    wheelTip = "With the mouse on a flyout's bar button, the mouse wheel changes the ability the button shows to the "
        .. "next one in the flyout, or the one before, without opening it. A keybind or click set to cast the ability "
        .. "shown casts that one. While the mouse is on such a button the wheel does not zoom the camera.",
    wheelNeeds = "Needs \"Show the last used ability on its button\".",
    -- /ff lock as a box, for players who never type it (F.SetLocked)
    lock = "Lock flyouts",
    lockTip = "A locked flyout takes nothing dragged onto it, and no + appears. Its own icons can still be moved and "
        .. "dragged off. Typing /ff lock or /ff unlock does the same. A flyout can have its own choice in its window.",
    nests = "Nested flyouts",
    nestsTip = "An icon in a flyout can hold a flyout of its own, which opens sideways from it. Drag an ability onto "
        .. "the + beside an icon of an open flyout to make one.",
    hints = "Show hints in tooltips",
    hintsTip = "A gray line at the foot of a flyout's tooltips says what a click or a button does there: the "
        .. "click on its bar button that changes what the button shows and its name, a drag to move an icon. For "
        .. "every character on this account.",
    iconName = "Icon and Name",
    iconNameTip = "Opens this flyout's window, which changes what its bar button shows (its icon, tooltip and "
        .. "cooldown) and its name. RB does the same in Edit Flyout.",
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
-- the room the two columns' headings take over the first of those rows, and how far over it they stand
local COLUMN_H, COLUMN_UP = 20, 4
-- the gap between the columns, and the line down the middle of it: its width, its strength, how far under the last row
local COLUMN_GAP, DIVIDER_W, DIVIDER_ALPHA, DIVIDER_PAST = 20, 1.5, 0.25, 4
-- (the first-install window has the same rows: UI/Welcome.lua)
A.CLICK_ROWS, A.CLICK_W, A.CLICK_STEP = CLICK_ROWS, CLICK_W, CLICK_STEP
-- Those drop downs and the ones of how a flyout opens and looks are one width: as wide as the longest choice any of
-- them has, so that none is cut short, and no wider. DROP_ROOM: its arrow and the room round its words.
local DROP_ROOM = 40
local dropW
function A.DropW()
    if dropW then return dropW end
    local IT = ns.Icon.TEXT
    local probe = CreateFrame("Frame"):CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    probe:Hide()
    local widest = 0
    local function Take(words)
        if type(words) ~= "string" then return end
        probe:SetText(words)
        widest = math.max(widest, probe:GetStringWidth() or 0)
    end
    for _, list in ipairs({ IT.styles, IT.rings, IT.hubs, IT.indicators, IT.ringMarks }) do
        for _, words in pairs(list) do Take(words) end
    end
    for _, key in ipairs({ "doesOpen", "doesCast", "doesTap", "doesTurn", "doesRandom", "doesWin", "doesNone",
        "doesSame", "keySame", "innerCast", "innerShow" }) do
        Take(IT[key])
    end
    for _, mod in pairs(IT.mods) do Take(IT.modSet:format(mod)) end
    dropW = math.ceil(widest) + DROP_ROOM
    return dropW
end
-- The key "Modifier" picks over those rows (one of F.MODS; nil for none): what they are for now, here and in the
-- first-install window
local rowMod
function A.ModKey(key) return F.ModKey(key, rowMod) end
function A.Mod() return rowMod end
function A.FillMod(_, root)
    for _, choice in ipairs(ns.Icon.ModChoices(nil)) do
        root:CreateRadio(choice[2], function(value) return (rowMod or false) == value end, function(value)
            rowMod = value or nil
            A.Refresh()
        end, choice[1])
    end
end
-- One of them: what it can do (UI/Icon.lua: any of I.ClickChoices, the keybind's and each click's the same; with a
-- key held, those or the same as without), the one set ticked. A pick is every flyout's at once.
function A.FillClick(row)
    return function(_, root)
        local I, key = ns.Icon, A.ModKey(row)
        local mod = F.MOD_OF[key]
        local choices, now, set
        if row == "keyShown" and mod then
            choices = I.KeyHeldChoices()
            now, set = function() return F.KeyMod(nil, mod) end, function(value) return F.SetKeyMod(mod, value) end
        elseif row == "keyShown" then
            choices = I.KeyChoices()
            now, set = function() return F.KeyAction() end, function(value) return F.SetKeyAction(nil, value) end
        else
            choices = mod and I.HeldChoices() or I.ClickChoices()
            now, set = function() return F.Click(nil, key) end, function(value) return F.SetClick(key, value) end
        end
        local says = {}
        for _, pair in ipairs(I.ActionWords(row)) do says[pair[1]] = pair[2] end
        for _, choice in ipairs(choices) do
            ns.List.Tip(root:CreateRadio(choice[2], function(value) return now() == value end, function(value)
                local ok, why = set(value)
                if not ok and why then ns.Warn(why) end
                A.Refresh()
            end, choice[1]), choice[2], says[choice[2]])
        end
    end
end

-- THE SECOND COLUMN of those rows: the same key or click on an ability inside an open flyout (F.Inner). Each row
-- of the first by the setting it has there; its width; its choices for the key "Modifier" picks (a key has none
-- with one held); its tooltip.
A.INNER_OF = { keyShown = "inKey", clickLeft = "inLeft", clickRight = "inRight", clickMiddle = "inMiddle" }
-- the first column, and "Modifier" over it: as wide as the longest thing a keybind or click can do, no wider
local clickW, innerW
function A.ClickW()
    if clickW then return clickW end
    local IT = ns.Icon.TEXT
    local probe = CreateFrame("Frame"):CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    probe:Hide()
    local widest = 0
    local function Take(words)
        probe:SetText(words)
        widest = math.max(widest, probe:GetStringWidth() or 0)
    end
    for _, key in ipairs({ "doesOpen", "doesCast", "doesTap", "doesTurn", "doesRandom", "doesWin", "doesNone",
        "doesSame", "keySame" }) do
        Take(IT[key])
    end
    for _, mod in pairs(IT.mods) do Take(IT.modSet:format(mod)) end
    clickW = math.ceil(widest) + DROP_ROOM
    return clickW
end
function A.InnerW()
    if innerW then return innerW end
    local IT = ns.Icon.TEXT
    local probe = CreateFrame("Frame"):CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    probe:Hide()
    local widest = 0
    for _, key in ipairs({ "innerCast", "innerShow", "doesSame", "keySame" }) do
        probe:SetText(IT[key])
        widest = math.max(widest, probe:GetStringWidth() or 0)
    end
    innerW = math.ceil(widest) + DROP_ROOM
    return innerW
end
function A.InnerKey(row)
    if not rowMod then return row end
    return F.INNER_HELD[row] and row .. rowMod or nil
end
function A.FillInner(row)
    return function(_, root)
        local key = A.InnerKey(row)
        if not key then return end
        local I = ns.Icon
        -- (each choice says what it does where the mouse is on it)
        local says = {}
        for _, pair in ipairs(I.ActionWords(row)) do says[pair[1]] = pair[2] end
        for _, choice in ipairs(rowMod and I.InnerHeldChoices() or I.InnerChoices()) do
            ns.List.Tip(root:CreateRadio(choice[2], function(value) return F.Inner(nil, key) == value end,
                function(value)
                    local ok, why = F.SetInner(key, value)
                    if not ok and why then ns.Warn(why) end
                    A.Refresh()
                end, choice[1]), choice[2], says[choice[2]])
        end
    end
end
function A.InnerTip(self)
    local key = A.InnerKey(self.innerRow)
    local lines = key and ns.Icon.ActionTip(key, nil) or { ns.Icon.TEXT.innerKeyHeld }
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(lines[1], 1, 1, 1, 1, true)
    for i = 2, #lines do GameTooltip:AddLine(lines[i], 1, 1, 1, true) end
    GameTooltip:Show()
end

-- The General page's first line (TEXT.each), naming the click that opens a flyout's window as the settings for every
-- flyout have it now
function A.EachText()
    local I = ns.Icon
    local _, _, doing = I.WinClick(nil)
    if doing then return TEXT.each:format(doing, I.TEXT.tabAdvanced) end
    return TEXT.eachListed:format(I.TEXT.tabAdvanced)
end

-- the addon's page, the Keybindings page and the Controller page, and the part of each that scrolls: what is built
-- hangs on that
local panel, holder, padPage, padHolder, keysPage, keysHolder
-- The widgets of the General page and the Keybindings page, by name: one table, each page filling in its own when it
-- is built, so that what reads them (A.Boxes, A.KeysRefresh) has them wherever they stand.
local W = {}
local at, held = 1, nil

-- THE RESET BUTTON OF A ROW of those: what the addon ships with for the row, in the row's own words; whether the row
-- has that now; and the row given it back. (A row of the keybind or a click: for the key "Modifier" picks.)
function A.ResetWords(row)
    local IT = ns.Icon.TEXT
    if row == "spread" then return TEXT.percentOf:format(100) end
    if F.INNER_TOLD[row] then return A.Mod() and IT.doesSame or IT.innerCast end
    local key = A.ModKey(row)
    if F.MOD_OF[key] then return row == "keyShown" and IT.keySame or IT.doesSame end
    if row == "keyShown" then return IT.doesOpen end
    for _, choice in ipairs(ns.Icon.ClickChoices()) do
        if choice[1] == F.CLICK_KEYS[key] then return choice[2] end
    end
end
function A.ResetIs(row)
    if row == "spread" then return F.RingSpread() == 1 end
    if F.INNER_TOLD[row] then
        -- (a key with one held has no word: nothing to give back)
        local inner = A.InnerKey(row)
        return inner == nil or F.Inner(nil, inner) == (A.Mod() and "same" or "cast")
    end
    local key = A.ModKey(row)
    local mod = F.MOD_OF[key]
    if row == "keyShown" then
        if mod then return F.KeyMod(nil, mod) == "same" end
        return F.KeyAction() == "open"
    end
    return F.Click(nil, key) == (mod and "same" or F.CLICK_KEYS[key])
end
function A.Reset(row)
    local ok, why
    local key = A.ModKey(row)
    local mod = F.MOD_OF[key]
    if row == "spread" then
        ok, why = F.SetRingSpread(1)
    elseif F.INNER_TOLD[row] then
        local inner = A.InnerKey(row)
        if not inner then return end
        ok, why = F.SetInner(inner, A.Mod() and "same" or "cast")
    elseif row == "keyShown" and mod then
        ok, why = F.SetKeyMod(mod, "same")
    elseif row == "keyShown" then
        ok, why = F.SetKeyAction(nil, "open")
    else
        ok, why = F.SetClick(key, mod and "same" or F.CLICK_KEYS[key])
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
    -- What the keys are for is there only while some flyout's icons take keys, or a controller (whose buttons pick
    -- them, and are set here) is the input in use: the words over the list, Show keys, the default binds, and the bar
    -- of each flyout that takes them. With none, the box that turns them on stands under the heading alone.
    local padIn = F.PadInUse()
    local keyed = padIn or F.AnyOn(F.BindSet)
    w.keysNote:SetShown(keyed)
    w.keysShow:SetShown(keyed)
    w.fromLeft:SetShown(keyed)
    w.bind:ClearAllPoints()
    w.bind:SetPoint("TOPLEFT", keyed and w.keysNote or w.keysHead, "BOTTOMLEFT", 0, keyed and -GAP / 2 or -GAP)
    w.keysWait:ClearAllPoints()
    w.keysWait:SetPoint("TOPLEFT", keyed and w.fromLeft or w.bind, "BOTTOMLEFT", 0, -GAP / 2)
    w.keysWait:SetPoint("RIGHT", keysHolder, "RIGHT", -EDGE, 0)
    local taking = {}
    for _, flyout in ipairs(list) do
        if padIn or F.BindSet(flyout) then taking[#taking + 1] = flyout end
    end
    local last, drop = w.keysWait, -GAP
    local function Under(frame, down)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, down)
        frame:SetPoint("RIGHT", keysHolder, "RIGHT", -EDGE, 0)
        frame:Show()
        last = frame
    end
    -- Default flyout binds first, the same rows as the game's key menu, so every key is in one place.
    -- That bar has no picture, its name in the picture's place, and a game divider with a heading under it.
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
    local all = keyed and opened[EVERY] == true
    every.open = all
    every.right:SetAtlas(all and BANNER.open or BANNER.shut, true)
    if keyed then
        Under(every, drop)
        drop = -GAP / 2
    else
        every:Hide()
    end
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
            A.KeyUsable(row.key, F.AnyOn(F.BindSet), TEXT.bindNeeds)
            row.key.waiting = listening
            if row.key.SetSelected then row.key:SetSelected(listening) end
            Under(row, i == 1 and -ROW_TOP or 0)
        elseif row then
            row:Hide()
        end
    end
    -- the line and its heading, while there is a flyout's bar to stand under them
    w.split = w.split or Split()
    if #taking > 0 then
        Under(w.split, -SPLIT_DOWN)
    else
        w.split:Hide()
    end
    for n, flyout in ipairs(taking) do
        local banner = w.banners[n] or Banner()
        w.banners[n] = banner
        banner.flyout = flyout
        local icon, name = Face(flyout)
        banner.icon:SetTexture(icon)
        -- (kept open beside others, its icons take none: said on its bar, and why on each key)
        local pinned = F.PinOn(flyout)
        banner.text:SetText(pinned and TEXT.pinBar:format(name) or name)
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
                local why = F.Own(flyout, "bind") == false and TEXT.bindOwn or TEXT.bindNeeds
                A.KeyUsable(row.key, F.Bind(flyout), pinned and TEXT.pinKeys or why, pinned)
                -- lit as the game lights a key it is waiting to be given
                row.key.waiting = listening
                if row.key.SetSelected then row.key:SetSelected(listening) end
                Under(row, i == 1 and -ROW_TOP or 0)
            elseif row then
                row:Hide()
            end
        end
    end
    for n = #taking + 1, #w.banners do
        local banner = w.banners[n]
        banner.flyout = nil
        banner:Hide()
        for _, row in pairs(banner.rows) do row:Hide() end
    end
    -- Heading text stays put while a key is awaited; the wait note has its own fixed-height line.
    -- So the rows being set never move.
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
-- `never`: nor are the controller's (F.Pin).
function A.KeyUsable(button, bound, why, never)
    local on = not never and (bound or F.PadInUse()) or false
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

-- The General page's boxes in their two columns, each row's shown boxes from the first column on: a box with no use on
-- this client is not there, and the box beside it takes its place (A.Build makes the cells).
function A.LayGeneral()
    local w = W
    if not w.cells then return end
    -- rows under the mouseover box stand lower by its choice's line while that is shown
    -- (and by the red line under the box beside it, for flyouts kept open)
    local down = w.hoverWith and w.hoverWith:IsShown() and (w.hoverWith.row:GetHeight() or 0) or 0
    if w.pinWarn then
        w.pinWarn:SetShown(F.Pin())
        if F.Pin() then down = math.max(down, (w.pinWarn:GetStringHeight() or 0) + GAP / 2) end
    end
    local taken = {}
    for _, cell in ipairs(w.cells) do
        local shown = cell.shown == nil or cell.shown() == true
        cell.box:SetShown(shown)
        if shown then
            local place = cell.group .. ":" .. cell.row
            taken[place] = (taken[place] or 0) + 1
            cell.box:ClearAllPoints()
            cell.box:SetPoint("TOPLEFT", cell.head, "BOTTOMLEFT", taken[place] == 1 and 0 or w.cellSecond,
                -GAP - (cell.row - 1) * w.cellStep - ((cell.group == 2 and cell.row > 1) and down or 0))
        end
    end
end

-- Whether any flyout's key opens it: the setting for every flyout, or one on the bars of its own (its key pressed
-- again on an open flyout is nothing where none does)
function A.KeyOpens()
    if F.KeyAction() == "open" then return true end
    local units, used = F.Units()
    for f = 1, used do
        local flyout = units[f].flyout
        if flyout and F.KeyAction(flyout) == "open" and not F.HelpHarm(flyout) then return true end
    end
    return false
end

-- The page's boxes and its slider as the settings are now, and nothing else of the page: for a setting changed
-- somewhere else while the page is there (the first-install window has some of the same, UI/Welcome.lua).
function A.Boxes()
    local w = W
    -- (the Keybindings page's boxes, with that page built)
    if w.bind then w.bind:SetChecked(F.Bind()) end
    if w.keysShow then w.keysShow:SetChecked(F.ShowKeys()) end
    if w.fromLeft then w.fromLeft:SetChecked(F.FromLeft()) end
    -- the General page's, with that page built
    if not w.ranks then return end
    A.LayGeneral()
    w.ranks:SetChecked(F.Ranked())
    w.hide:SetChecked(F.Hiding())
    w.hideSpells:SetChecked(F.HidingSpells())
    w.conjure:SetChecked(F.Conjures())
    if w.nests then w.nests:SetChecked(F.Nests()) end
    w.twice:SetChecked(F.Twice())
    -- Its key pressed again is nothing where no flyout's key opens it: grayed, saying why in red where it says what it
    -- costs otherwise. A feature of its own, so it stays in sight to be found.
    local opens = A.KeyOpens()
    w.twice:SetEnabled(opens)
    w.twice.warn = opens and TEXT.twiceWarn or TEXT.twiceNot
    if w.twice.words then
        local shade = opens and 1 or 0.5
        w.twice.words:SetTextColor(shade, shade, shade)
    end
    w.last:SetChecked(F.ShowLast())
    -- the wheel changes the one a button shows: out of use, saying why, while no button shows the last one used
    w.wheel:SetChecked(F.Wheel())
    -- (nor while every flyout casts its icons in turn, by its key or a click: the button shows the one cast next)
    local turning = F.KeyAction() == "turn" or F.Turned(nil)
    w.wheel:SetEnabled(F.ShowLast() and not turning)
    w.wheel.warn = (not F.ShowLast() and TEXT.wheelNeeds) or (turning and TEXT.wheelTurn) or nil
    -- (its words grayed with it: white, they would read as in use)
    if w.wheel.words then
        local shade = (F.ShowLast() and not turning) and 1 or 0.5
        w.wheel.words:SetTextColor(shade, shade, shade)
    end
    w.away:SetChecked(F.Away())
    w.other:SetChecked(F.Other())
    w.pin:SetChecked(F.Pin())
    w.hover:SetChecked(F.Hover() and true or false)
    w.ringShut:SetChecked(F.RingShut())
    if w.ringRim then w.ringRim:SetChecked(F.RingRim()) end
    -- (nothing to a key that casts rather than opens)
    w.ringShut:SetEnabled(opens)
    w.ringShut.warn = not opens and TEXT.ringShutNot or nil
    if w.ringShut.words then
        local shade = opens and 1 or 0.5
        w.ringShut.words:SetTextColor(shade, shade, shade)
    end
    local ring = ns.Icon.RingLetGo(nil)
    w.keep.note = ring and ns.Icon.TEXT.keepRing or nil
    w.twice.note = ring and ns.Icon.TEXT.twiceRing or nil
    if w.hoverWith then
        w.hoverWith:SetShown(F.Hover() and true or false)
        w.hoverWith.label:SetShown(F.Hover() and true or false)
        w.hoverWith:GenerateMenu()
        A.LayClosing()
    end
    w.keep:SetChecked(F.Keep() and true or false)
    if w.keepExcept then
        w.keepExcept:SetShown(F.Keep() and true or false)
        w.keepExcept.label:SetShown(F.Keep() and true or false)
        w.keepExcept:GenerateMenu()
    end
    w.hints:SetChecked(ns.Profiles.Hints())
    w.lock:SetChecked(F.Locked())
    -- A flyout left open: its box, and under it its slider at the time kept for it, there only while the box is ticked
    -- (a setting of a mode not in use is not shown); the page ends that much higher without it.
    local timed = F.CloseAfter() ~= nil
    w.closeOn:SetChecked(timed)
    w.syncing = true
    w.close:SetValue(F.CloseTime())
    w.syncing = nil
    w.close:SetShown(timed)
    if w.foot then
        w.foot:ClearAllPoints()
        local down = math.max(timed and w.close:GetHeight() or 0, F.Keep() and w.keepExcept.row:GetHeight() or 0)
        w.foot:SetPoint("TOPLEFT", w.closeOn, "BOTTOMLEFT", 0, -down)
    end
end

function A.Refresh()
    local w = ((panel and panel.arrange) or (keysPage and keysPage.arrange)) and W
    if w then
        A.KeysRefresh()
        A.Boxes()
        A.ClicksRefresh()
        A.StyleRefresh()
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
        local unit = flyout and F.UnitOf(flyout)
        p.turn:SetEnabled(unit ~= nil and unit.circle == nil)
        p.turn.warn = unit and unit.circle and TEXT.turnNot or nil
        p.off:SetEnabled(held ~= nil)
        p.icon:SetEnabled(flyout ~= nil)
        p.around:SetChecked(F.Around())
        p.faces:GenerateMenu()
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
    local lines = self.tipKey and ns.Icon.ActionTip(self.tipRow and A.ModKey(self.tipKey) or self.tipKey, nil)
        or { self.tip }
    if not lines[1] then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    -- a row with a name of its own (Flyout style, Ring style): that as the title, every line under it
    if self.tipTitle then
        GameTooltip:SetText(self.tipTitle)
        for i = 1, #lines do GameTooltip:AddLine(lines[i], 1, 1, 1, true) end
    else
        GameTooltip:SetText(lines[1], 1, 1, 1, 1, true)
        for i = 2, #lines do GameTooltip:AddLine(lines[i], 1, 1, 1, true) end
    end
    if self.note then GameTooltip:AddLine(self.note, 1, 1, 1, true) end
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

-- flyouts inside flyouts, off as shipped
function A.Nests(on)
    local ok, why = F.SetNests(on)
    if not ok and why then ns.Warn(why) end
    A.Refresh()
end

-- the other check box: items the player has none of are left out of flyouts, or stay grayed
function A.Hide(on)
    local ok, why = F.SetHiding(on)
    if not ok and why then ns.Warn(why) end
    A.Refresh()
end

-- its twin for spells: those the character has not learned
function A.HideSpells(on)
    local ok, why = F.SetHidingSpells(on)
    if not ok and why then ns.Warn(why) end
    A.Refresh()
end

-- a conjured item of none: its icon makes it
function A.Conjure(on)
    local ok, why = F.SetConjures(on)
    if not ok and why then ns.Warn(why) end
    A.Refresh()
end

-- A box for a setting with no layout shows its state alone; the page is not redrawn.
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

-- /ff lock and /ff unlock, for the profile (refused in a fight: the box shows what holds)
function A.Lock(on)
    local ok, why = F.SetLocked(on)
    if not ok and why then ns.Warn(why) end
    Shows("lock", F.Locked())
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

-- a flyout stays open when another is opened, or shuts as the game's own do
function A.Pin(on)
    local ok, why = F.SetPin(on)
    if not ok and why then ns.Warn(why) end
    -- the red line under the group with it, and the page as long as it is now
    A.Refresh()
end

-- Asked first, its cost in red, at each tick on; turning it off asks nothing.
StaticPopupDialogs.FALLENSFLYOUTS_PIN = {
    text = "%s",
    button1 = TEXT.pinOn,
    button2 = CANCEL,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
    preferredIndex = 3,
    OnAccept = function() A.Pin(true) end,
    OnCancel = function() Shows("pin", F.Pin()) end,
}
function A.AskPin(on)
    if on and not F.Pin() and not InCombatLockdown() then
        Shows("pin", F.Pin())
        return StaticPopup_Show("FALLENSFLYOUTS_PIN", TEXT.twiceAsk:format(TEXT.pin, TEXT.pinTip, TEXT.pinWarn))
    end
    A.Pin(on)
end

-- the mouse moved onto a flyout's bar button opens the flyout, or only a click and its key do
-- a ring opened by its key closes as the key is let go, or stays open
function A.RingRim(on)
    local ok, why = F.SetRingRim(on and true or false)
    if not ok and why then ns.Warn(why) end
    A.Boxes()
end
function A.RingShut(on)
    local ok, why = F.SetRingShut(on and true or false)
    if not ok and why then ns.Warn(why) end
    A.Boxes()
end
function A.Hover(on)
    local ok, why = F.SetHover(on)
    if not ok and why then ns.Warn(why) end
    Shows("hover", F.Hover() and true or false)
    A.Boxes()
end
-- The rows of "Opening and closing a flyout" under the mouseover box stand lower by its choice's line while that is
-- shown (A.Build's Under), and close up under the box again while it is not: no room kept for what is not there.
function A.LayClosing()
    local w = W
    if not (w.cells and w.hoverWith) then return end
    A.LayGeneral()
    if ns.ProfileUI and ns.ProfileUI.Fit and panel and panel.arrange then ns.ProfileUI.Fit() end
end
-- the key a mouseover wants held (F.HOVER_KEYS), or none (true), as the game's own options list such keys
function A.HoverKeys()
    return { { "ALT", ALT_KEY or "Alt Key" }, { "CTRL", CTRL_KEY or "Ctrl Key" }, { "SHIFT", SHIFT_KEY or "Shift Key" },
        { true, NONE_KEY or NONE or "None" } }
end
function A.FillHoverWith(_, root)
    for _, choice in ipairs(A.HoverKeys()) do
        root:CreateRadio(choice[2], function(value) return F.Hover() == value end, function(value)
            local ok, why = F.SetHover(value)
            if not ok and why then ns.Warn(why) end
            A.Boxes()
            ns.Welcome.Sync()
        end, choice[1])
    end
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
    Shows("keep", F.Keep() and true or false)
    A.Boxes()
end
-- the one click that shuts a kept-open flyout all the same (F.KEEP_EXCEPT), or none (true)
function A.KeepChoices()
    return { { true, TEXT.keepNone }, { "RightCloses", TEXT.keepRight }, { "LeftCloses", TEXT.keepLeft } }
end
function A.FillKeepExcept(_, root)
    for _, choice in ipairs(A.KeepChoices()) do
        root:CreateRadio(choice[2], function(value) return F.Keep() == value end, function(value)
            local ok, why = F.SetKeep(value)
            if not ok and why then ns.Warn(why) end
            A.Boxes()
            ns.Welcome.Sync()
        end, choice[1])
    end
end

-- the icons of an open flyout take keys, or only the mouse and a controller's buttons pick them: the rows of keys go
-- in or out of use with it
function A.Bind(on)
    local ok, why = F.SetBind(on)
    if not ok and why then ns.Warn(why) end
    A.Refresh()
end

-- a flyout that runs to the left is numbered from its left end, or from its button
function A.FromLeft(on)
    local ok, why = F.SetFromLeft(on)
    if not ok and why then ns.Warn(why) end
    A.Refresh()
end

-- the icons of an open flyout show their keys, or none
function A.KeysShow(on)
    F.SetShowKeys(on)
    Shows("keysShow", F.ShowKeys())
end

-- Turning double press on asks first, in red: the key that opened the flyout then can't shut it.
-- The game's dialog, at each tick on; turning it off asks nothing.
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
    for _, cross in ipairs({ "dpad", "face", "opposite", "same" }) do
        root:CreateRadio(TEXT.cross[cross], IsOn, A.Cross, cross)
    end
end

-- The Show last used box.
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

-- Flyout style, first on the page: how a flyout opens off the gamepad bars (F.Style). Under "Size and background",
-- how one looks (LOOK_ROWS): a ring's look, radius, center icon and mark, or the arrow of one opening in a row, by
-- every flyout's style alone (a flyout's own Radial style has its rows in its window). Each row only where it has a
-- use; the style's heading not with its row away. One live picture stands right of the look rows.
local STYLE_ROWS, LOOK_ROWS = { "style" }, { "ring", "ringColors", "spread", "hub", "indicator", "ringMark" }
local stylePage
-- the picture: a sample bar button; always the bag icon, so only the settings change in it
local SAMPLE_ICON = "Interface\\Icons\\INV_Misc_Bag_10"
-- the radius slider lays the flyouts out this long after it stops (each of its steps at once made the page stutter)
local SPREAD_WAIT = 0.3
local spreadAsked = 0
-- a row's middle, under its top: where a drop down's or a slider's middle stands
local ROW_MID = 13
local function SampleIcon(owner, size)
    local button = CreateFrame("Button", nil, owner)
    button:SetSize(size, size)
    button:EnableMouse(false)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.icon:SetTexture(SAMPLE_ICON)
    Art.Dress(button, button.icon)
    Art.EntryLook(button, false)
    return button
end
-- The picture: a sample bar button by the indicator's row, with the arrow (flyouts in a row) or a ring's dots where
-- they are set, as the indicator says. As large as a bar button, its arrow and dots drawn at their sizes on one.
function A.SampleBuild(on)
    local button = SampleIcon(on, Art.ICON)
    button:SetScale(Art.BUTTON / Art.ICON)
    local less = Art.ICON / Art.BUTTON
    button.arrow = button:CreateTexture(nil, "OVERLAY")
    Art.Set(button.arrow, Art.NAMES.arrow, Art.TURN.UP.arrow, 18 * less, 7 * less)
    button.arrow:SetPoint("TOP", button, "TOP", 0, 4 * less)
    button.dots = Art.Dots(button)
    button.less = less
    -- an item's number, as large on it as the flyout icons' are on theirs (A.SampleCount)
    button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    button.count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT")
    button.count:SetText("20")
    button.alpha, button.held = 0, 0
    return button
end
-- its arrow or dots as faded as they are now
local function SampleMark(button)
    local on = button.alpha > 0
    button.arrow:SetShown(not button.radial and on)
    button.arrow:SetAlpha(button.alpha)
    Art.LayDots(button.dots, button, button.radial and on, button.less, button.spot)
    Art.FadeDots(button.dots, button.alpha)
end
-- an indicator shown on mouseover: the mouse on the sample fades it in and out, as on a flyout's button (F.MarkFade)
local function SampleHover(button, elapsed)
    local wanted = button:IsMouseOver()
    if wanted ~= button.wanted then button.wanted, button.held = wanted, 0 end
    button.held = button.held + elapsed
    local alpha = F.MarkFade(button.alpha, wanted, button.held, elapsed)
    if alpha == button.alpha then return end
    button.alpha = alpha
    SampleMark(button)
end
-- the number on the sample, at the size set for every flyout or for `flyout`
function A.SampleCount(button, flyout)
    if button.count.SetTextScale then button.count:SetTextScale(button.less * F.CountSize(flyout)) end
end
function A.CountRefresh()
    local part = stylePage and stylePage.lookPart
    if part then A.SampleCount(part.sample) end
end
-- `by`: the indicator's drop down, whose row the sample stands in: at the right edge of `page`, or `out` from the drop
-- down. `flyout`: as that one is marked (nil: every flyout).
function A.SampleLay(button, radial, by, flyout, out, page)
    button:ClearAllPoints()
    button:SetShown(by ~= nil)
    if not by then return end
    A.SampleCount(button, flyout)
    if page then
        -- (the row, from the drop down to the page's edge)
        local row = button.row or CreateFrame("Frame", nil, page)
        button.row = row
        row:SetHeight(by:GetHeight() or LINE)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", by, "TOPLEFT", 0, 0)
        row:SetPoint("RIGHT", page, "RIGHT", -EDGE, 0)
        button:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    else
        button:SetPoint("LEFT", by.forward or by, "RIGHT", out / button:GetScale(), 0)
    end
    local mode = F.Indicator(flyout)
    local hover = mode == "hover" or mode == "anyhover"
    if not hover then button.alpha = mode == "shown" and 1 or 0 elseif not button.hover then button.alpha = 0 end
    button.hover, button.radial, button.spot = hover, radial, F.RingMark(flyout)
    button:SetScript("OnUpdate", hover and SampleHover or nil)
    SampleMark(button)
end
-- the bar the direction is chosen for now; nil: every one
local wayBar
local function BarWords(bar, bars)
    local IT = ns.Icon.TEXT
    local words = IT.barName:format(bar.n)
    for _, other in ipairs(bars) do
        if other ~= bar and other.n == bar.n then
            words = IT.barTwin:format(words, (bar.key:gsub(":%d+$", "")))
            break
        end
    end
    local own = ns.Ways.Of(bar.key)
    return own and IT.barSet:format(words, IT.ways[own]) or words
end
function A.PickBar(key)
    wayBar = key or nil
    A.StyleRefresh()
end
function A.WayBar() return wayBar end
local function FillBars(_, root)
    local bars, there = ns.Ways.Bars(), false
    for _, bar in ipairs(bars) do there = there or bar.key == wayBar end
    if not there then wayBar = nil end
    local function IsOn(key) return (not A.PadBars() and wayBar or false) == key end
    root:CreateRadio(ns.Icon.TEXT.allBars, IsOn, A.PickBar, false)
    for _, bar in ipairs(bars) do root:CreateRadio(BarWords(bar, bars), IsOn, A.PickBar, bar.key) end
end
local function FillWays(_, root)
    local Ways, IT = ns.Ways, ns.Icon.TEXT
    -- (the bars of gamepad mode go by the one for every bar)
    local bar = not A.PadBars() and wayBar or nil
    local function IsOn(way) return (Ways.Of(bar) or Ways.SAME) == way end
    local function Pick(way)
        local ok, why = Ways.Set(bar, way)
        if not ok and why then ns.Warn(why) end
        A.Refresh()
    end
    if bar then root:CreateRadio(IT.waySame, IsOn, Pick, Ways.SAME) end
    for _, way in ipairs(Ways.LIST) do root:CreateRadio(IT.ways[way], IsOn, Pick, way) end
end
-- Whether any flyout opens in a row, which is what the direction is for: by the setting for every flyout, or its own
local function AnyRow()
    if A.PadBars() then
        if not F.Around() then return true end
    elseif F.Style() == "standard" then
        return true
    end
    local units, used = F.Units()
    for f = 1, used do
        local unit = units[f]
        if unit.flyout and not unit.radial and not unit.circle then return true end
    end
    return false
end
-- The last part of the page: what Automatic does and how one flyout is turned, then one line that reads as a sentence,
-- its bar and its direction chosen in it. On a page too narrow for it the direction stands under the bar.
local waysPart
function A.BuildWays(page, scrolled, above)
    if waysPart then return waysPart.foot end
    local on, IT = scrolled or page, ns.Icon.TEXT
    local part = { above = above, on = on, rows = {} }
    part.head = Head(on, TEXT.wayHead, above, -GAP * 2.5)
    part.note = on:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    part.note:SetPoint("TOPLEFT", part.head, "BOTTOMLEFT", 0, -GAP)
    part.note:SetPoint("RIGHT", on, "RIGHT", -EDGE, 0)
    part.note:SetJustifyH("LEFT")
    part.note:SetText(TEXT.wayNote .. "\n\n" .. TEXT.wayOwn:format(ns.Icon.GripMark(), IT.tabAdvanced))
    local bars = { IT.allBars, IT.barSet:format(IT.barName:format(8), IT.ways.AUTO) }
    local ways = { IT.waySame }
    for _, words in pairs(IT.ways) do ways[#ways + 1] = words end
    for _, key in ipairs({ "wayBar", "way" }) do
        local label = on:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        local widest = 0
        for _, words in ipairs(key == "way" and ways or bars) do
            label:SetText(words)
            widest = math.max(widest, label:GetStringWidth() or 0)
        end
        label:SetText(IT[key])
        local drop = ns.List.Drop(on)
        drop:SetWidth(math.ceil(widest) + DROP_ROOM)
        drop:HookScript("OnEnter", ShowTip)
        drop:HookScript("OnLeave", HideTip)
        drop.tipKey, drop.tipTitle = key, IT[key .. "Name"]
        drop:SetupMenu(key == "way" and FillWays or FillBars)
        if drop.SetMotionScriptsWhileDisabled then drop:SetMotionScriptsWhileDisabled(true) end
        ns.OptionsSteps(drop)
        part.rows[key] = { label = label, drop = drop }
    end
    local bar, way = part.rows.wayBar, part.rows.way
    bar.label:SetPoint("LEFT", part.note, "BOTTOMLEFT", 0, -GAP * 1.5 - ROW_MID)
    bar.drop:SetPoint("LEFT", bar.label, "RIGHT", GAP + ns.OPTIONS_STEP_ROOM, 0)
    part.foot = CreateFrame("Frame", nil, on)
    part.foot:SetSize(FOOT, FOOT)
    page.styleRows = page.styleRows or {}
    page.styleRows.wayBar, page.styleRows.way = bar, way
    page.waysPart, waysPart = part, part
    A.WaysRefresh()
    return part.foot
end
function A.WaysRefresh()
    local part = waysPart
    if not part then return end
    local shown, pad = AnyRow(), A.PadBars()
    part.head:SetShown(shown)
    if part.head.rule then part.head.rule:SetShown(shown) end
    part.note:SetShown(shown)
    for _, row in pairs(part.rows) do
        row.label:SetShown(shown)
        row.drop:SetShown(shown)
        row.drop:GenerateMenu()
    end
    local bar, way = part.rows.wayBar, part.rows.way
    bar.drop:SetEnabled(not pad)
    bar.drop.warn = pad and TEXT.wayPad or nil
    local step = GAP + ns.OPTIONS_STEP_ROOM
    local wide = (bar.label:GetStringWidth() or 0) + bar.drop:GetWidth() + (way.label:GetStringWidth() or 0)
        + way.drop:GetWidth() + step * 4 + EDGE * 2
    local room = part.on:GetWidth() or 0
    part.two = room > 0 and wide > room
    way.label:ClearAllPoints()
    way.drop:ClearAllPoints()
    if part.two then
        way.drop:SetPoint("TOPLEFT", bar.drop, "BOTTOMLEFT", 0, -GAP / 2)
        way.label:SetPoint("RIGHT", way.drop, "LEFT", -step, 0)
    else
        way.label:SetPoint("LEFT", bar.drop, "RIGHT", step, 0)
        way.drop:SetPoint("LEFT", way.label, "RIGHT", step, 0)
    end
    part.foot:ClearAllPoints()
    if shown then
        part.foot:SetPoint("TOPLEFT", part.note, "BOTTOMLEFT", 0,
            -GAP * 1.5 - ROW_MID * 2 - (part.two and ROW_MID * 2 + GAP / 2 or 0))
    else
        part.foot:SetPoint("TOPLEFT", part.above, "BOTTOMLEFT", 0, 0)
    end
end
function A.FillStyle(key)
    return function(_, root)
        local IT = ns.Icon.TEXT
        local keys, words, now, set = F.STYLES, IT.styles, F.Style, F.SetStyle
        if key == "ring" then keys, words, now, set = F.RINGS, IT.rings, F.Ring, F.SetRing end
        if key == "ringMark" then
            keys, words, now, set = {}, IT.ringMarks, F.RingMark, F.SetRingMark
            for _, choice in ipairs(ns.Icon.MarkChoices()) do keys[#keys + 1] = choice[1] end
        end
        if key == "indicator" then keys, words, now, set = F.INDICATORS, IT.indicators, F.Indicator, F.SetIndicator end
        if key == "hub" then keys, words, now, set = F.HUBS, IT.hubs, F.Hub, F.SetHub end
        for _, choice in ipairs(keys) do
            root:CreateRadio(words[choice], function(value) return now() == value end, function(value)
                local ok, why = set(value)
                if not ok and why then ns.Warn(why) end
                A.Refresh()
            end, choice)
        end
    end
end
-- The radius slider moved: the picture and the reset at once, the flyouts once it has stopped
local function SpreadMoved(part, value)
    if part.syncing then return end
    local ok, why = F.SetRingSpread((tonumber(value) or 100) / 100, true)
    if not ok and why then ns.Warn(why) end
    A.ResetsOf({ spread = part.rows.spread.drop.reset })
    spreadAsked = spreadAsked + 1
    local mine = spreadAsked
    C_Timer.After(SPREAD_WAIT, function()
        if mine == spreadAsked and not InCombatLockdown() then F.Apply() end
    end)
end
-- The Custom ring style's colors (F.RingColor): a swatch each for the background and the border. A click opens the
-- game's color window; in gamepad mode a list of the addon's own, as that window opened by an addon there takes the
-- controller's keys the way the game's menus do (ColorPickerFrame.lua, OnShow).
local SWATCH, SWATCH_EDGE = 16, 1
local COLORS = { { 0, 0, 0 }, { 0.2, 0.2, 0.2 }, { 0.5, 0.5, 0.5 }, { 1, 1, 1 }, { 1, 0.82, 0 }, { 0.43, 0.36, 0.28 },
    { 0.8, 0.1, 0.1 }, { 1, 0.5, 0 }, { 0.1, 0.7, 0.2 }, { 0, 0.6, 0.6 }, { 0.1, 0.4, 0.9 }, { 0.6, 0.2, 0.8 } }
local OPACITIES = { 1, 0.75, 0.5, 0.25, 0 }
function A.SwatchesSync(pair)
    for _, part in ipairs({ "fill", "rim" }) do
        local r, g, b = F.RingColor(part)
        pair[part].color:SetColorTexture(r, g, b)
    end
end
local colorWarned
local function SetColor(part, r, g, b, alpha)
    local ok, why = F.SetRingColor(part, r, g, b, alpha)
    -- (the color window sends every step of a drag: said once)
    if not ok and why and colorWarned ~= why then ns.Warn(why) end
    colorWarned = not ok and why or nil
    local row = stylePage and stylePage.styleRows and stylePage.styleRows.ringColors
    if row then A.SwatchesSync(row.drop) end
    return ok
end
local function ColorRows(part)
    local function Near(a, b) return math.abs(a - b) < 0.01 end
    local r, g, b, alpha = F.RingColor(part)
    local rows = {}
    for i, color in ipairs(COLORS) do
        rows[#rows + 1] = { text = TEXT.colors[i], kind = "radio",
            on = Near(r, color[1]) and Near(g, color[2]) and Near(b, color[3]),
            pick = function()
                local _, _, _, now = F.RingColor(part)
                SetColor(part, color[1], color[2], color[3], now)
            end }
    end
    rows[#rows + 1] = { kind = "line" }
    for _, share in ipairs(OPACITIES) do
        rows[#rows + 1] = { text = TEXT.opacityOf:format(share * 100), kind = "radio", on = Near(alpha, share),
            pick = function()
                local nr, ng, nb = F.RingColor(part)
                SetColor(part, nr, ng, nb, share)
            end }
    end
    return rows
end
function A.PickColor(part, owner)
    if ns.List.Pad() then return ns.List.Open(owner, function() return ColorRows(part) end) end
    local picker = ColorPickerFrame
    if not (picker and picker.SetupColorPickerAndShow) then return end
    local r, g, b, alpha = F.RingColor(part)
    -- (the Classic clients' window has a slider of how see-through, the others' of how opaque)
    local inverse = picker.Content == nil and OpacitySliderFrame ~= nil
    local ready = false
    local function Take()
        -- (the window sends the color while it is set up, before its opacity is)
        if not ready then return end
        local nr, ng, nb = picker:GetColorRGB()
        local now = picker:GetColorAlpha()
        if inverse then now = 1 - now end
        SetColor(part, nr, ng, nb, now)
    end
    picker:SetupColorPickerAndShow({
        r = r, g = g, b = b, hasOpacity = true, opacity = inverse and 1 - alpha or alpha,
        swatchFunc = Take, opacityFunc = Take,
        -- (the window takes any click outside it for a cancel: that click keeps the pick)
        cancelFunc = function()
            if IsMouseButtonDown() and not picker:IsMouseOver() then return end
            SetColor(part, r, g, b, alpha)
        end,
    })
    ready = true
end
local function Swatch(pair, part)
    local IT = ns.Icon.TEXT
    local button = CreateFrame("Button", nil, pair)
    button.part = part
    button.edge = button:CreateTexture(nil, "BACKGROUND")
    button.edge:SetSize(SWATCH, SWATCH)
    button.edge:SetPoint("LEFT")
    button.edge:SetColorTexture(1, 1, 1)
    button.color = button:CreateTexture(nil, "ARTWORK")
    button.color:SetPoint("TOPLEFT", button.edge, "TOPLEFT", SWATCH_EDGE, -SWATCH_EDGE)
    button.color:SetPoint("BOTTOMRIGHT", button.edge, "BOTTOMRIGHT", -SWATCH_EDGE, SWATCH_EDGE)
    button.words = button:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    button.words:SetPoint("LEFT", button.edge, "RIGHT", GAP / 2, 0)
    button.words:SetText(IT.ringParts[part])
    button:SetSize(SWATCH + GAP / 2 + (button.words:GetStringWidth() or 0), LINE)
    button:SetScript("OnClick", function(self) A.PickColor(self.part, self) end)
    button.tipKey, button.tipTitle = "ringColors", IT.ringColorsName
    button:SetScript("OnEnter", ShowTip)
    button:SetScript("OnLeave", HideTip)
    return button
end
function A.Swatches(on)
    local pair = CreateFrame("Frame", nil, on)
    pair:SetSize(A.DropW(), LINE)
    pair.fill = Swatch(pair, "fill")
    pair.fill:SetPoint("LEFT")
    pair.rim = Swatch(pair, "rim")
    pair.rim:SetPoint("LEFT", pair.fill, "RIGHT", GAP * 2, 0)
    return pair
end
-- the rows of a part (its keys), each its words, its drop down (or slider) and the words' own tip, into `rows`
local function MakeRows(part, on, keys, rows)
    local IT = ns.Icon.TEXT
    for _, key in ipairs(keys) do
        local label = on:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:SetText(IT[key])
        part.labelW = math.max(part.labelW, label:GetStringWidth() or 0)
        local drop
        if key == "spread" then
            -- the game's slider with its own steps, in a drop down's place; 100% to 300%; its reset past its value
            drop = ns.OptionsSlider(on, "", F.SPREAD_LOW * 100, F.SPREAD_HIGH * 100, 10, function(value)
                SpreadMoved(part, value)
            end, function(value) return TEXT.percentOf:format(math.floor((tonumber(value) or 100) + 0.5)) end)
            drop.label:Hide()
            drop:SetWidth(A.DropW())
            drop.reset = A.ResetButton(on, "spread")
            drop.reset:SetPoint("LEFT", drop.RightText or drop, "RIGHT", GAP, 0)
        elseif key == "ringColors" then
            drop = A.Swatches(on)
        else
            drop = ns.List.Drop(on)
            drop:SetWidth(A.DropW())
            drop:HookScript("OnEnter", ShowTip)
            drop:HookScript("OnLeave", HideTip)
            drop:SetupMenu(A.FillStyle(key))
            if drop.SetMotionScriptsWhileDisabled then drop:SetMotionScriptsWhileDisabled(true) end
            -- its step arrows, and no menu under the pad (ns.OptionsSteps)
            ns.OptionsSteps(drop)
        end
        drop.tipKey, drop.tipTitle = key, IT[key .. "Name"]
        -- the row's words show its tip too
        local over = CreateFrame("Frame", nil, on)
        over:SetAllPoints(label)
        over:EnableMouse(true)
        over.tipKey, over.tipTitle = key, drop.tipTitle
        over:SetScript("OnEnter", ShowTip)
        over:SetScript("OnLeave", HideTip)
        rows[key] = { label = label, drop = drop, over = over }
    end
    for _, key in ipairs(keys) do
        local row = rows[key]
        row.label:SetPoint("LEFT", row.drop, "LEFT", -(part.labelW + GAP * 2 + ns.OPTIONS_STEP_ROOM), 0)
    end
    part.foot = CreateFrame("Frame", nil, on)
    part.foot:SetSize(FOOT, FOOT)
end
-- The page's first line, as wide as the page: these are every flyout's, and where one flyout's own are set. Gives back
-- a mark under it for the parts after it.
function A.BuildEach(page, scrolled)
    if page.eachMark then return page.eachMark end
    local on = scrolled or page
    local each = on:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    each:SetPoint("TOPLEFT", on, "TOPLEFT", EDGE, -EDGE)
    each:SetPoint("RIGHT", on, "RIGHT", -EDGE, 0)
    each:SetJustifyH("LEFT")
    each:SetTextColor(WARN_R, WARN_G, WARN_B)
    each:SetText(A.EachText())
    local mark = CreateFrame("Frame", nil, on)
    mark:SetSize(FOOT, FOOT)
    mark:SetPoint("TOPLEFT", each, "BOTTOMLEFT", 0, 0)
    page.eachLine, page.eachMark = each, mark
    return mark
end
-- Flyout style under `above`, with its heading; gives back what the next part stands under
function A.BuildStyle(page, scrolled, above)
    if page.stylePart then return page.stylePart.foot end
    local on = scrolled or page
    page.styleRows = page.styleRows or {}
    local part = { above = above, rows = page.styleRows, labelW = 0, keys = STYLE_ROWS, down = GAP * 2 }
    part.head = on:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    part.head:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -GAP * 2)
    part.head:SetText(TEXT.styleHead)
    ns.OptionsRule(part.head)
    MakeRows(part, on, STYLE_ROWS, part.rows)
    -- right of it, with a Radial style picked: whether a ring closes as its key is let go, the usual way to use one
    local drop = part.rows.style.drop
    W.ringShut = Check(on, TEXT.ringShut, TEXT.ringShutTip, A.RingShut, drop.forward or drop)
    W.ringShut.words:SetPoint("RIGHT", on, "RIGHT", -EDGE, 0)
    W.ringShut.words:SetJustifyH("LEFT")
    -- (out of use it still shows its tip, which says why)
    if W.ringShut.SetMotionScriptsWhileDisabled then W.ringShut:SetMotionScriptsWhileDisabled(true) end
    page.stylePart, stylePage = part, page
    A.StyleRefresh()
    return part.foot
end
-- The look rows under `above` (the size and background), no heading, the picture right of them
function A.BuildLooks(page, scrolled, above)
    if page.lookPart then return page.lookPart.foot end
    local on = scrolled or page
    page.styleRows = page.styleRows or {}
    local part = { above = above, rows = page.styleRows, labelW = 0, keys = LOOK_ROWS, down = GAP }
    MakeRows(part, on, LOOK_ROWS, part.rows)
    -- right of "Ring style": whether a ring's background has its border
    local ringDrop = part.rows.ring.drop
    W.ringRim = Check(on, TEXT.ringRim, TEXT.ringRimTip, A.RingRim, ringDrop.forward or ringDrop)
    W.ringRim.words:SetPoint("RIGHT", on, "RIGHT", -EDGE, 0)
    W.ringRim.words:SetJustifyH("LEFT")
    -- (out of use it still shows its tip, which says why)
    if W.ringRim.SetMotionScriptsWhileDisabled then W.ringRim:SetMotionScriptsWhileDisabled(true) end
    part.sample = A.SampleBuild(on)
    page.lookPart, stylePage = part, page
    A.StyleRefresh()
    return part.foot
end
-- One part's rows laid as the settings are now, each at a row's height under the one before it
local function LayPart(part, shows)
    local n = 0
    local y = part.down
    local from = part.head or part.above
    local first
    for _, key in ipairs(part.keys) do
        local row = part.rows[key]
        row.drop:SetShown(shows[key])
        row.label:SetShown(shows[key])
        row.over:SetShown(shows[key])
        if row.drop.reset then row.drop.reset:SetShown(shows[key]) end
        if shows[key] then
            -- each row's control on the line's middle, a slider as a drop down (its frame is the taller)
            row.drop:ClearAllPoints()
            row.drop:SetPoint("LEFT", from, "BOTTOMLEFT", part.labelW + GAP * 2 + ns.OPTIONS_STEP_ROOM,
                -(y + ROW_MID))
            if key == "spread" then
                part.syncing = true
                row.drop:SetValue(F.RingSpread() * 100)
                part.syncing = nil
                A.ResetsOf({ spread = row.drop.reset })
            elseif key == "ringColors" then
                A.SwatchesSync(row.drop)
            else
                row.drop:GenerateMenu()
            end
            first = first or row.drop
            n = n + 1
            y = y + CLICK_STEP
        end
    end
    if part.head then
        part.head:SetShown(n > 0)
        if part.head.rule then part.head.rule:SetShown(n > 0) end
    end
    part.foot:ClearAllPoints()
    if n > 0 then
        part.foot:SetPoint("TOPLEFT", from, "BOTTOMLEFT", 0, -y)
    else
        part.foot:SetPoint("TOPLEFT", part.above, "BOTTOMLEFT", 0, 0)
    end
    return first, n
end
-- the bars of gamepad mode are the ones in use
function A.PadBars() return ns.Welcome ~= nil and ns.Welcome.PadMode ~= nil and ns.Welcome.PadMode() == true end
-- some flyout on the bars has the Custom ring style as its own
local function OwnCustom()
    for _, flyout in ipairs(Flyouts()) do
        if F.Own(flyout, "ring") == "custom" then return true end
    end
    return false
end
function A.StyleRefresh()
    A.WaysRefresh()
    local page = stylePage
    if not page then return end
    local pad = A.PadBars()
    local radial = (not pad and F.Style() ~= "standard") or (pad and F.Around())
    local shows = {
        style = not pad,
        ring = radial,
        -- (its colors are also those of a flyout whose own ring style is Custom)
        ringColors = F.Back() and ((radial and F.Ring() == "custom") or OwnCustom()),
        spread = not pad and F.Style() ~= "standard",
        -- (not where a ring's middle is its bar button: around it with nothing over it)
        hub = not pad and F.Style() ~= "standard" and not F.HubIsButton(),
        -- (what marks a flyout's button, either way; where a ring's dots stand, for rings)
        indicator = true,
        ringMark = radial,
    }
    -- a ring's look is its background's: out of use, saying why, with none shown
    local ring = page.styleRows and page.styleRows.ring
    if ring then
        ring.drop:SetEnabled(F.Back())
        ring.drop.warn = not F.Back() and TEXT.ringNeeds or nil
        ring.over.warn = ring.drop.warn
    end
    if page.stylePart then
        LayPart(page.stylePart, shows)
        W.ringShut:SetShown(not pad and F.Style() ~= "standard")
    end
    local part = page.lookPart
    if not part then return end
    local first = LayPart(part, shows)
    -- the border's box with its row, and of use on a look that has a border of its own
    local look = F.Ring()
    W.ringRim:SetShown(part.rows.ring.drop:IsShown())
    W.ringRim:SetChecked(F.RingRim())
    local edged = look ~= "gamepad" and look ~= "none"
    W.ringRim:SetEnabled(edged)
    W.ringRim.warn = not edged and TEXT.ringRimNot or nil
    local shade = edged and 1 or 0.5
    W.ringRim.words:SetTextColor(shade, shade, shade)
    -- the sample button in the indicator's row, at the page's right edge
    A.SampleLay(part.sample, radial, first and part.rows.indicator.drop or nil, nil, nil, part.sample:GetParent())
end

-- those rows as they are now: their words for the key picked, and the red line under them
local clicksPart
function A.ClicksRefresh()
    local part = clicksPart
    if not part then return end
    local IT = ns.Icon.TEXT
    -- the two columns' headings say which key the rows are for
    local with = rowMod and IT.mods[rowMod]
    part.colButton:SetText(with and TEXT.colHeld:format(TEXT.colButton, with) or TEXT.colButton)
    part.colInner:SetText(with and TEXT.colHeld:format(TEXT.colInner, with) or TEXT.colInner)
    part.modifier:GenerateMenu()
    for _, drop in pairs(part.clicks) do drop:GenerateMenu() end
    local inner = part.inner
    for row, drop in pairs(inner.drops) do
        drop:SetEnabled(A.InnerKey(row) ~= nil)
        drop:GenerateMenu()
    end
    A.ResetsOf(inner.resets)
    local warn = ns.Icon.ClicksWarn(nil)
    part.warn:SetText(warn or "")
    part.warn:SetShown(warn ~= nil)
    part.foot:ClearAllPoints()
    if warn then
        part.foot:SetPoint("TOPLEFT", part.warn, "BOTTOMLEFT", 0, 0)
    else
        part.foot:SetPoint("TOPLEFT", part.head, "BOTTOMLEFT", 0, -part.tall)
    end
end
-- Top of General: the key held ("Modifier"), then a table of four rows (the keybind and the three mouse buttons) in
-- two columns: what each does on a flyout's button, and on an ability inside an open flyout.
-- Returns the anchor the next part of the page stands under.
function A.BuildClicks(page, scrolled, above)
    if page.clicksPart then return page.clicksPart.inner.foot end
    local on = scrolled or page
    local IT = ns.Icon.TEXT
    -- under the page's first line, or under what stands below it (Flyout style)
    A.BuildEach(page, scrolled)
    local each = page.eachLine
    local head = on:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    head:SetPoint("TOPLEFT", above or each, "BOTTOMLEFT", 0, above and -GAP * 2.5 or -GAP * 2)
    head:SetText(TEXT.clicksHead)
    ns.OptionsRule(head)
    local part = { head = head, each = each, clicks = {}, labels = {}, resets = {} }
    local inner = { drops = {}, resets = {} }
    -- each row's words are its own whatever key is held: the columns' headings say which
    local rows = { "modifier" }
    for _, key in ipairs(CLICK_ROWS) do rows[#rows + 1] = key end
    local labelW = 0
    for _, key in ipairs(rows) do
        local label = on:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:SetText(IT[key])
        labelW = math.max(labelW, label:GetStringWidth() or 0)
        part.labels[key] = label
    end
    -- (room at a drop down's left for the game's step arrow: ns.OptionsSteps)
    local left = labelW + GAP + ns.OPTIONS_STEP_ROOM
    for i, key in ipairs(rows) do
        local drop = ns.List.Drop(on)
        drop:SetWidth(A.ClickW())
        -- the key held first, then the columns' headings, then the four
        drop:SetPoint("TOPLEFT", head, "BOTTOMLEFT", left, -GAP - (i - 1) * CLICK_STEP - (i > 1 and COLUMN_H or 0))
        part.labels[key]:SetPoint("LEFT", drop, "LEFT", -left, 0)
        drop.tipKey, drop.tipRow = key, key ~= "modifier"
        drop:HookScript("OnEnter", ShowTip)
        drop:HookScript("OnLeave", HideTip)
        drop:SetupMenu(key == "modifier" and A.FillMod or A.FillClick(key))
        ns.OptionsSteps(drop)
        if key == "modifier" then
            part.modifier = drop
        else
            part.clicks[key] = drop
            -- after it, the button that gives the row back what the addon ships with
            part.resets[key] = A.ResetButton(on, key)
            part.resets[key]:SetPoint("LEFT", drop.forward or drop, "RIGHT", GAP, 0)
            -- the second column
            local within = ns.List.Drop(on)
            within:SetWidth(A.InnerW())
            -- (past the line between the two columns, which stands in the middle of this gap)
            within:SetPoint("LEFT", part.resets[key], "RIGHT", COLUMN_GAP + ns.OPTIONS_STEP_ROOM, 0)
            within.innerRow = A.INNER_OF[key]
            within:HookScript("OnEnter", A.InnerTip)
            within:HookScript("OnLeave", HideTip)
            -- (out of use it still shows its tip, which says why)
            if within.SetMotionScriptsWhileDisabled then within:SetMotionScriptsWhileDisabled(true) end
            if within.SetDefaultText then within:SetDefaultText(IT.keySame) end
            within:SetupMenu(A.FillInner(A.INNER_OF[key]))
            ns.OptionsSteps(within)
            inner.drops[A.INNER_OF[key]] = within
            inner.resets[A.INNER_OF[key]] = A.ResetButton(on, A.INNER_OF[key])
            inner.resets[A.INNER_OF[key]]:SetPoint("LEFT", within.forward or within, "RIGHT", GAP, 0)
        end
    end
    -- a line down between the two columns, from their headings to the last row: each column's resets are its own
    part.divider = on:CreateTexture(nil, "ARTWORK")
    part.divider:SetColorTexture(1, 1, 1, DIVIDER_ALPHA)
    part.divider:SetWidth(DIVIDER_W)
    part.divider:SetPoint("TOP", part.resets.keyShown, "TOPRIGHT", COLUMN_GAP / 2, COLUMN_H)
    part.divider:SetPoint("BOTTOM", part.resets.clickMiddle, "BOTTOMRIGHT", COLUMN_GAP / 2, -DIVIDER_PAST)
    part.colButton = on:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    part.colButton:SetPoint("BOTTOMLEFT", part.clicks.keyShown, "TOPLEFT", 0, COLUMN_UP)
    part.colInner = on:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    part.colInner:SetPoint("BOTTOMLEFT", inner.drops.inKey, "TOPLEFT", 0, COLUMN_UP)
    ns.Log("general: its rows' reset buttons wear " .. tostring(part.resets.keyShown.shows))
    -- in red under them, what they leave undone (I.ClicksWarn); the next part stands under it while it is there
    part.warn = on:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    part.tall = GAP + #rows * CLICK_STEP + COLUMN_H
    part.warn:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -part.tall)
    part.warn:SetPoint("RIGHT", on, "RIGHT", -EDGE, 0)
    part.warn:SetJustifyH("LEFT")
    part.warn:SetTextColor(WARN_R, WARN_G, WARN_B)
    part.foot = CreateFrame("Frame", nil, on)
    part.foot:SetSize(FOOT, FOOT)
    inner.foot = part.foot
    part.inner = inner
    page.clicksPart, clicksPart = part, part
    A.ClicksRefresh()
    return inner.foot
end

-- On the addon's page, under the size: General, the settings for every flyout; what opens and shuts a flyout, under
-- a heading of its own. (The keys of each flyout are on the Keybindings page: A.BuildKeys.)
function A.Build(page, above, scrolled)
    if page.arrange then return end
    panel, holder = page, scrolled or page
    local w = W
    local general = Head(holder, TEXT.general, above, -GAP * 3)
    -- Two fixed columns, the second past the first's widest box at this client's text size.
    -- Boxes are grouped under headings: General, then closing (see TEXT.closing).
    local groups = {
        { head = general, rows = {
            { { "ranks", TEXT.ranks, TEXT.ranksTip, A.Ranks }, { "hide", TEXT.hide, TEXT.hideTip, A.Hide } },
            { { "twice", TEXT.twice, TEXT.twiceTip, A.AskTwice }, { "last", TEXT.last, TEXT.lastTip, A.Last } },
            -- (under the box for the last one used, which it goes with)
            { { "hints", TEXT.hints, TEXT.hintsTip, A.Hints }, { "wheel", TEXT.wheel, TEXT.wheelTip, A.Wheel } },
            { { "lock", TEXT.lock, TEXT.lockTip, A.Lock }, { "nests", TEXT.nests, TEXT.nestsTip, A.Nests } },
            { { "hideSpells", TEXT.hideSpells, TEXT.hideSpellsTip, A.HideSpells },
                { "conjure", TEXT.conjure, TEXT.conjureTip, A.Conjure } },
        } },
        { text = TEXT.closing, rows = {
            -- what opens a flyout first, then what shuts it (a ring's closing as its key is let go stands by
            -- "Flyout style": A.BuildStyle)
            { { "hover", TEXT.hover, TEXT.hoverTip, A.Hover }, { "pin", TEXT.pin, TEXT.pinTip, A.AskPin } },
            { { "away", TEXT.away, TEXT.awayTip, A.Away }, { "other", TEXT.other, TEXT.otherTip, A.Other } },
            -- the box for a flyout left open, its slider under it (further down); beside it, a flyout kept open
            { { "closeOn", TEXT.close, TEXT.closeTip, A.CloseOn }, { "keep", TEXT.keep, TEXT.keepTip, A.Keep } },
        } },
    }
    local cells, widest = {}, 0
    -- a box only some clients have a use for: there only on those (A.LayGeneral)
    local only = { ranks = F.HasRanks }
    for g, group in ipairs(groups) do
        for r, row in ipairs(group.rows) do
            for c, spec in ipairs(row) do
                local box, label = Check(holder, spec[2], spec[3], spec[4], nil, general)
                w[spec[1]] = box
                cells[#cells + 1] = { box = box, group = g, row = r, column = c, shown = only[spec[1]] }
                if c == 1 then widest = math.max(widest, (box:GetWidth() or 0) + (label:GetStringWidth() or 0)) end
            end
        end
    end
    local second, step = widest + GAP * 4, (w.ranks:GetHeight() or 0) + GAP / 2
    for _, cell in ipairs(cells) do
        local group = groups[cell.group]
        -- a heading after the first stands under the last row of the group before it, at the same edge
        if not group.head then group.head = Head(holder, group.text, groups[cell.group - 1].last, -GAP * 2.5) end
        cell.head = group.head
        cell.box:ClearAllPoints()
        cell.box:SetPoint("TOPLEFT", group.head, "BOTTOMLEFT", cell.column == 1 and 0 or second,
            -GAP - (cell.row - 1) * step)
        if cell.column == 1 then group.last = cell.box end
    end
    w.closing = groups[2].head
    -- (laid again as boxes and their choices come and go: A.LayGeneral)
    w.cells, w.cellSecond, w.cellStep = cells, second, step
    w.twice.warn, w.pin.warn = TEXT.twiceWarn, TEXT.pinWarn
    -- (out of use it still shows its tip, which says why)
    if w.wheel.SetMotionScriptsWhileDisabled then w.wheel:SetMotionScriptsWhileDisabled(true) end
    if w.twice.SetMotionScriptsWhileDisabled then w.twice:SetMotionScriptsWhileDisabled(true) end
    -- Autoclose slider under the group's last box, indented and unnamed (the box names it).
    -- Shown only while the box is ticked (A.Boxes); 1 to 5 seconds.
    local unnamed
    w.close, unnamed = ns.OptionsSlider(holder, "", 1, F.WAIT_HIGH, 1, A.Close, function(value)
        return TEXT.seconds:format(math.floor((tonumber(value) or 0) + 0.5))
    end)
    unnamed:Hide()
    w.close:ClearAllPoints()
    w.close:SetPoint("TOPLEFT", w.closeOn, "BOTTOMLEFT", SLIDER_IN, 0)
    -- Slider and value kept within the first column, measured at this client's text size.
    local longest = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    longest:SetText(TEXT.seconds:format(F.WAIT_HIGH))
    w.closeValueW = longest:GetStringWidth() or 0
    longest:Hide()
    local room = second - SLIDER_IN - w.closeValueW - GAP * 3
    w.close:SetWidth(math.max(SLIDER_IN * 3, math.min(w.close:GetWidth() or room, room)))
    w.close.tip = TEXT.closeTip
    if w.close.Slider and w.close.Slider.HookScript then
        w.close.Slider.tip = TEXT.closeTip
        w.close.Slider:HookScript("OnEnter", ShowTip)
        w.close.Slider:HookScript("OnLeave", HideTip)
    end
    -- the clicks on a flyout's button, built at the page's top before this (A.BuildClicks)
    local top = page.clicksPart or {}
    w.clicks, w.clickLabels, w.clicksHead, w.each = top.clicks or {}, top.labels or {}, top.head, top.each
    w.resets, w.modifier, w.warn = top.resets or {}, top.modifier, top.warn
    -- Sub-choices (mouseover key, keep-open closing click) sit under their boxes like the slider, equal width.
    local CHOICE_W = 140
    local line = w.close:GetHeight() or 0
    local function Under(box, text, tip, fill)
        local row = CreateFrame("Frame", nil, holder)
        row:SetPoint("TOPLEFT", box, "BOTTOMLEFT", SLIDER_IN, 0)
        local label = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        label:SetText(text)
        label:SetPoint("LEFT", row, "LEFT", 0, 0)
        local drop = ns.List.Drop(holder)
        drop:SetWidth(CHOICE_W)
        drop:SetPoint("LEFT", label, "RIGHT", GAP + ns.OPTIONS_STEP_ROOM, 0)
        drop.label, drop.tip, drop.row = label, tip, row
        drop:HookScript("OnEnter", ShowTip)
        drop:HookScript("OnLeave", HideTip)
        drop:SetupMenu(fill)
        ns.OptionsSteps(drop)
        row:SetSize(FOOT, math.max(line, drop:GetHeight() or 0))
        return drop
    end
    w.hoverWith = Under(w.hover, TEXT.hoverWith, TEXT.hoverWithTip, A.FillHoverWith)
    w.keepExcept = Under(w.keep, TEXT.keepExcept, TEXT.keepExceptTip, A.FillKeepExcept)
    -- the page ends under the slider's line, or the kept-open choice's, as far down as either reaches
    w.foot = CreateFrame("Frame", nil, holder)
    w.foot:SetSize(FOOT, FOOT)
    w.foot:SetPoint("TOPLEFT", w.closeOn, "BOTTOMLEFT", 0, -math.max(line, w.keepExcept.row:GetHeight() or 0))
    -- in red right under its own box while flyouts are kept open beside others: their icons take no keys
    -- (A.LayGeneral)
    w.pinWarn = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    w.pinWarn:SetPoint("TOPLEFT", w.pin.words, "BOTTOMLEFT", 0, -GAP / 2)
    w.pinWarn:SetPoint("RIGHT", holder, "RIGHT", -EDGE, 0)
    w.pinWarn:SetJustifyH("LEFT")
    w.pinWarn:SetTextColor(WARN_R, WARN_G, WARN_B)
    w.pinWarn:SetText(TEXT.pinNote)
    -- the page's last part, and where the page ends
    w.pageEnd = A.BuildWays(page, scrolled, w.foot)
    panel.arrange = w
    Watch()
    A.Refresh()
end

-- Keybindings page: each flyout's icon keys, apart from settings as the game keeps its own.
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
    w.fromLeft = Check(keysHolder, TEXT.fromLeft, TEXT.fromLeftTip, A.FromLeft, nil, w.keysShow)
    w.keysWait = keysHolder:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    w.keysWait:SetPoint("TOPLEFT", w.fromLeft, "BOTTOMLEFT", 0, -GAP / 2)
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
    -- (the round background behind such a flyout is "Ring style" on the General page, with a radial flyout's: one
    -- setting for every ring of icons)
    -- which cross picks the icons of a flyout made from now on: the game's drop down, its words over it
    local crossLabel = padHolder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    crossLabel:SetPoint("TOPLEFT", p.around, "BOTTOMLEFT", 0, -GAP)
    crossLabel:SetText(TEXT.faces)
    p.crossLabel = crossLabel
    p.faces = ns.List.Drop(padHolder)
    p.faces:SetPoint("TOPLEFT", crossLabel, "BOTTOMLEFT", ns.OPTIONS_STEP_ROOM, -GAP / 2)
    p.faces:SetWidth(260)
    p.faces.tip = TEXT.facesTip
    p.faces:HookScript("OnEnter", ShowTip)
    p.faces:HookScript("OnLeave", HideTip)
    p.faces:SetupMenu(A.FillCross)
    ns.OptionsSteps(p.faces)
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
    if p.turn.SetMotionScriptsWhileDisabled then p.turn:SetMotionScriptsWhileDisabled(true) end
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
            UI.category = Settings.RegisterCanvasLayoutSubcategory(ns.OptionsCategory, page, TEXT.pad)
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
