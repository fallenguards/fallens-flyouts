local _, ns = ...
-- luacheck: read globals UIParent CreateFrame InCombatLockdown issecretvalue Enum ALT_KEY CTRL_KEY SHIFT_KEY
-- luacheck: read globals IconSelectorPopupFrameTemplateMixin IconSelectorPopupFrameIconFilterTypes
-- luacheck: read globals ValidIconSelectorCursorTypes C_XMLUtil
-- luacheck: read globals IconDataProviderMixin IconDataProviderIconType GenerateClosure
-- luacheck: read globals GetLooseMacroIcons GetLooseMacroItemIcons GetMacroIcons GetMacroItemIcons
-- luacheck: read globals C_SpellBook C_Spell C_Item C_Container GetNumMacros GetMacroInfo NUM_BAG_SLOTS GameTooltip
-- luacheck: read globals GetModifiedClick hooksecurefunc geterrorhandler GetCursorInfo C_Timer StaticPopup_Show CANCEL
-- luacheck: read globals GetNumSpellTabs GetSpellTabInfo GetSpellBookItemName GetSpellBookItemTexture BOOKTYPE_SPELL
-- luacheck: globals FallensFlyouts_TooltipHint StaticPopupDialogs

-- The game's own icon window, for the icon a flyout shows on its bar button.
local I = {}
ns.Icon = I
local F = ns.Flyouts

local NAME = "FallensFlyoutsIconPopup"
local ACCOUNT_MACROS, SEARCH_LETTERS = 120, 40
-- the search box: its height, the room between it and what stands at its sides, and where it stands and
-- how wide it is in a window whose own words are not to be found
local SEARCH_H, SEARCH_GAP, SEARCH_X, SEARCH_Y, SEARCH_W = 20, 12, 130, 73, 190
-- the client lists icons by number, so names come from what the character has
local TEXT = {
    name = "Name on the button (optional)",
    search = "Search spells, items, macros",
    own = "Click to put this one on the bar button: its icon, tooltip and cooldown show there.",
    lastPick = "Last used ability",
    lastPickTip = "Click to have the bar button show the one you used from this flyout last: its icon, tooltip and "
        .. "cooldown show there.",
    reset = "Reset to default icon",
    resetTip = "Back to the button's own ability and its icon.",
    -- over the choices while its keybind casts (in turn, or help or harm)
    nextShown = "Its button shows the icon cast next, not one picked here.",
    resetLast = "It shows the last used ability again: \"Show the last used ability on its button\" is on.",
    tabIcon = "Icon and name",
    tabAdvanced = "Settings (this flyout)",
    tipHead = "Tooltip",
    -- where Your Flyouts lists it, and deleting it from there (Options/Library.lua)
    listHead = "Your Flyouts",
    listed = "Listed under",
    listedTip = "Where the Your Flyouts page lists this flyout. It starts where what it holds puts it: General for "
        .. "every character, its class, or its character alone. Where it is listed puts it on no bars.",
    general = "General",
    delete = "Delete",
    deleteTip = "Deletes this flyout. It goes from Your Flyouts and from every character's bars.",
    tipModes = { ability = "The ability on the button", name = "Name only", text = "Text of your own" },
    hintsRow = "Hints:",
    hintsShown = "Shown",
    hintsHidden = "Hidden",
    tipNotes = {
        ability = "The bar button shows the tooltip of the ability on it.",
        name = "The bar button shows only this flyout's name, else the name of the ability it shows. Hints still "
            .. "show under it unless they are turned off.",
        text = "The bar button shows what you write here, under the flyout's name if it has one.",
    },
    -- Each Advanced part is this flyout's own; "Default" follows the setting for every flyout.
    -- Where to change defaults is said over the side and in each drop down's tip.
    only = "For this flyout only. \"Default\" follows the setting for every flyout: change those on the General "
        .. "page (/ff).",
    default = "Default (%s)",
    -- the button over them
    resetAll = "Reset Settings",
    resetAllTip = "Puts every setting of this flyout back to \"Default\". Its icons, name, and icon keys stay.",
    askResetAll = "Reset every setting of this flyout to its default?\n\nIts icons, name, and icon keys stay.",
    -- One row each for the keybind and each mouse button (F.KeyShown, F.Click), as on Options/Arrange.lua.
    clicksHead = "Keybind and clicks",
    -- its two groups: what is done to the flyout's own button, and to an ability inside it while it is open (F.Inner)
    buttonHead = "Flyout button",
    innerHead = "Flyout's inner abilities",
    inKey = "Keybind action:",
    inLeft = "Left-click action:",
    inRight = "Right-click action:",
    inMiddle = "Middle-click action:",
    inKeyName = "Keybind action (inner abilities)",
    inLeftName = "Left-click action (inner abilities)",
    inRightName = "Right-click action (inner abilities)",
    inMiddleName = "Middle-click action (inner abilities)",
    innerCast = "Casts it",
    innerShow = "Puts it on the button",
    innerBy = { inKey = "Pressing the key of an ability inside an open flyout",
        inLeft = "Left-clicking an ability inside an open flyout",
        inRight = "Right-clicking an ability inside an open flyout",
        inMiddle = "Middle-clicking an ability inside an open flyout" },
    innerTip = { cast = "%s casts it.",
        show = "%s puts it on the flyout button without casting it. The flyout button casts it from there, by the "
            .. "keybind or a click set to \"Casts the ability shown\"." },
    innerAt = "\"Keybind and clicks\"",
    -- why an inner ability's key has no row with Ctrl, Alt or Shift held
    innerKeyHeld = "An ability's key with Ctrl, Alt or Shift held is another key to the game.",
    keyShown = "Keybind action:",
    clickLeft = "Left-click action:",
    clickRight = "Right-click action:",
    clickMiddle = "Middle-click action:",
    keyShownName = "Keybind action",
    clickLeftName = "Left-click action",
    clickRightName = "Right-click action",
    clickMiddleName = "Middle-click action",
    -- what one of them does
    doesOpen = "Opens the flyout",
    doesCast = "Casts the ability shown",
    doesTap = "Casts on tap, opens on hold",
    doesRandom = "Casts a random icon",
    doesWin = "Opens the editor",
    doesNone = "Does nothing",
    -- A keybind or a click with Ctrl, Alt or Shift held: "Modifier" picks which the rows under it are for.
    modifier = "Modifier:",
    modifierName = "Modifier",
    modifierTip = "The keybind and click rows under it are for this key held down with them.",
    mods = { Ctrl = "Ctrl", Alt = "Alt", Shift = "Shift" },
    modSet = "%s (in use)",
    modRow = "%s + %s",
    modClick = "%s-%s",
    -- a keybind with a key held
    keySame = "Not used",
    keyModOpenTip = "Pressing a flyout's keybind with %s held opens the flyout.",
    keyModCastTip = "Pressing a flyout's keybind with %s held casts the ability its bar button shows.",
    keyModTapTip = "A tap of a flyout's keybind with %s held casts the ability its bar button shows, as the key is let "
        .. "go. Held a moment longer, the flyout opens while the key stays down: press another ability's key, "
        .. "or let go to close it with nothing cast.",
    keyModTurnTip = "Each press of a flyout's keybind with %s held casts its next icon in turn, as a /castsequence "
        .. "macro does.",
    keyModRandomTip = "Pressing a flyout's keybind with %s held casts one of its icons at random. With more than "
        .. "one, it is never the same icon twice in a row.",
    keyModWinTip = "Pressing a flyout's keybind with %s held opens the editor.",
    keyModNoneTip = "Pressing a flyout's keybind with %s held does nothing.",
    keyModTakes = "The flyout has that key combination, over anything else it is bound to.",
    keyModSameTip = "A flyout's keybind with %s held is not the flyout's: it does what it is bound to.",
    selfCast = "%s is the game's Self Cast key, so this casts on you.",
    focusCast = "%s is the game's Focus Cast key, so this casts at your focus.",
    -- a click on an inner ability set to put it on the button, with that key held: nothing is cast
    selfCastLost = "%s is the game's Self Cast key. This click casts nothing, so it does not cast on you.",
    focusCastLost = "%s is the game's Focus Cast key. This click casts nothing, so it does not cast at your focus.",
    -- under the rows, in red
    noOpen = "Nothing opens a flyout now. Set its keybind or a click to \"Opens the flyout\".",
    noOpenPad = "With a controller, only its keybind opens a flyout. Set it, alone or with a modifier, to \"Opens the "
        .. "flyout\".",
    noWin = "No click is set to \"Opens the editor\". To edit a flyout, right-click it on \"Your Flyouts\" (/ff).",
    doesSame = "Same as without",
    -- Tooltip text for the choice a row has now (I.ActionTip), one line each.
    clickBy = { clickLeft = "Left-clicking a flyout's bar button", clickRight = "Right-clicking a flyout's bar button",
        clickMiddle = "Middle-clicking a flyout's bar button" },
    clickByMod = { clickLeft = "left-clicking a flyout's bar button",
        clickRight = "right-clicking a flyout's bar button", clickMiddle = "middle-clicking a flyout's bar button" },
    doesTip = { open = "%s opens the flyout.", cast = "%s casts the ability it shows, without opening the flyout.",
        turn = "%s casts its next icon in turn, as a /castsequence macro does. The button shows the icon cast next.",
        random = "%s casts one of the flyout's icons at random, without opening the flyout. With more than one, it "
            .. "is never the same icon twice in a row.",
        win = "%s opens the editor, where its icon, name, and own settings are set.",
        none = "%s does nothing.", same = "%s does the same as the click alone." },
    keyOpenTip = "Pressing a flyout's keybind opens the flyout.",
    keyCastTip = "Pressing a flyout's keybind casts the ability its bar button shows, without opening the flyout.",
    keyTapTip = "A tap of a flyout's keybind casts the ability its bar button shows, as the key is let go. Held a "
        .. "moment longer, the flyout opens while the key stays down: press another ability's key, or let go to "
        .. "close it with nothing cast.",
    doesTurn = "Casts its icons in sequence",
    keyTurnTip = "Each press of a flyout's keybind casts its next icon in turn instead of opening it, as a "
        .. "/castsequence macro does.",
    keyRandomTip = "Pressing a flyout's keybind casts one of its icons at random, without opening the flyout. With "
        .. "more than one, it is never the same icon twice in a row.",
    keyWinTip = "Pressing a flyout's keybind opens the editor, where its icon, name, and own settings are set.",
    keyNoneTip = "Pressing a flyout's keybind does nothing.",
    heldOrder = "With more than one held, Ctrl goes before Alt, and Alt before Shift.",
    wheelName = "Mouse wheel action",
    wheelOnTip = "Scrolling on a flyout's bar button changes the ability it shows to the next one in the flyout, or "
        .. "the one before, without opening it.",
    wheelOffTip = "Scrolling on a flyout's bar button does nothing to the flyout.",
    keybindNot = "Not with \"Help a friend, harm an enemy\". That says what "
        .. "its keybind casts.",
    -- the mouse wheel on its bar button (F.Wheel): its row with the clicks, and why it is out of use where it is
    wheel = "Mouse wheel action:",
    wheelOn = "Changes the ability shown",
    wheelOff = "Does nothing",
    wheelNeeds = "Only for a flyout whose button shows the last used ability.",
    wheelNot = "Not while its keybind or a click is set to \"Casts its icons in sequence\", or with \"Help a "
        .. "friend, harm an enemy\".",
    twiceNot = "Only for a flyout whose keybind opens it.",
    -- How a flyout opens off the bars of gamepad mode, and how a ring of its icons looks (F.Style, F.Ring): on the
    -- General page under "Flyout style" and in a flyout's own window, each tooltip saying what its choice does.
    style = "Flyout style:",
    styleName = "Flyout style",
    styles = { standard = "Standard", button = "Radial at its button", mouse = "Radial at the mouse",
        center = "Radial at screen center" },
    styleTips = {
        standard = "A flyout opens as the game's own do, its icons in a row out from its button.",
        button = "A flyout opens as a ring of its icons around its button.",
        mouse = "A flyout opens as a ring of its icons with the mouse at its middle.",
        center = "A flyout opens as a ring of its icons in the middle of the screen.",
    },
    ring = "Ring style:",
    ringName = "Ring style",
    -- (first line of its tip: which flyouts the look is for)
    ringFor = "Only for flyouts that open as a ring: a Radial flyout style, or around their button in gamepad mode.",
    -- what letting go of a ring's key does (F.RingShut); a Radial style only
    ringShut = "On key release:",
    ringShutName = "On key release",
    ringShuts = { [true] = "Close the ring", [false] = "Keep the ring open" },
    ringShutTips = {
        [true] = "Letting go of a ring's key closes the ring, casting the icon the mouse points at. A ring opened by a "
            .. "click stays open.",
        [false] = "Letting go of a ring's key without pointing at an icon leaves the ring open for a click or a number "
            .. "key.",
    },
    ringShutAt = "\"Close a ring when its key is let go\"",
    -- how far out a ring's icons stand (F.RingSpread): 100% the tightest fit
    spread = "Ring radius:",
    spreadName = "Ring radius",
    spreadTip = "How far from its middle a ring's icons stand. 100% is as close as they fit.",
    spreadAt = "\"Ring radius\"",
    -- a ring's center icon (F.Hub): not for a ring around its button with nothing over it (the button is its middle)
    hub = "Center icon:",
    hubName = "Center icon",
    hubs = { icons = "Same size as its icons", button = "Bar button size", hidden = "Hidden" },
    hubTip = "The flyout's own icon at the middle of its ring.",
    hubAt = "\"Center icon\"",
    -- the marks on a flyout's button: where a ring's dots stand, or none; the arrow shown or not
    ringMark = "Indicator position:",
    ringMarkName = "Indicator position",
    ringMarks = { TOPLEFT = "Top left", TOP = "Top", TOPRIGHT = "Top right", LEFT = "Left", CENTER = "Middle",
        RIGHT = "Right", BOTTOMLEFT = "Bottom left", BOTTOM = "Bottom", BOTTOMRIGHT = "Bottom right" },
    ringMarkTip = "Where a ring flyout's four dots stand on its button.",
    ringMarkAt = "\"Indicator position\"",
    indicator = "Flyout indicator:",
    indicatorName = "Flyout indicator",
    indicators = { shown = "Shown", hover = "On mouseover of its button",
        anyhover = "On mouseover of any button", hidden = "Hidden" },
    indicatorTip = "What marks a bar button that has a flyout: the arrow of one that opens in a row, the four dots "
        .. "of a ring.",
    indicatorAt = "\"Flyout indicator\"",
    rings = { forever = "Forever", flyout = "Standard flyout", dark = "Dark", class = "Class color",
        gamepad = "Gamepad", classic = "Classic", custom = "Custom", none = "No background" },
    ringTips = {
        forever = "A ring of icons stands on a dark round plate with a light rim.",
        flyout = "A ring of icons stands on the see-through dark background and thin gray border of a Standard "
            .. "flyout.",
        dark = "A ring of icons stands on a black round plate with a thin gray border.",
        class = "A ring of icons stands on a black round plate with a rim in your class color.",
        custom = "A ring of icons stands on a round plate in the colors set beside \"Ring colors\" on the General "
            .. "page.",
        gamepad = "A ring of icons stands on the game's own gamepad wheel, which lights the icon the mouse is "
            .. "on.",
        classic = "A ring of icons wears the classic action bar's frames, on a dark plate with a gold rim.",
        none = "A ring of icons stands on its own, with nothing behind it.",
    },
    -- the custom ring style's two colors (F.RingColor), each a swatch that opens the color window
    ringColors = "Ring colors:",
    ringColorsName = "Ring colors",
    ringColorsTip = "The background and border of a ring in the Custom ring style. Each has its own opacity.",
    ringParts = { fill = "Background", rim = "Border" },
    styleAt = "\"Flyout style\"",
    ringAt = "\"Ring style\"",
    ringRim = "Ring border:",
    ringRimName = "Ring border",
    ringRimTip = "The \"Gamepad\" ring style's wheel is one drawing and stays whole.",
    ringRimAt = "\"Show a ring's border\"",
    -- Click names for I.WinClick: as an order ("Right-click to...") and as a doing ("by right-clicking...").
    clickNames = { clickLeft = "Left-click", clickRight = "Right-click", clickMiddle = "Middle-click" },
    clickDoing = { clickLeft = "left-clicking", clickRight = "right-clicking", clickMiddle = "middle-clicking" },
    opens = "Direction:",
    -- Followed by the grip icon's picture (I.GripMark).
    opensNote = "Or put your mouse on the open flyout and drag the icon that appears at its end.",
    closingHead = "Opening and closing",
    looksHead = "Size and background",
    iconsHead = "Icons",
    on = "On",
    off = "Off",
    -- each of the settings the settings page has for every flyout: its words here, and its choices' words where they
    -- are not on and off
    hover = "On mouseover:",
    -- on only with a key held (issue 9): the key as the game's own options name it
    hoverWith = "Only with %s",
    twice = "Its key again:",
    twiceShuts = "Shuts it",
    twiceLast = "Casts the last used",
    away = "Click elsewhere:",
    keep = "Casting from it:",
    keepShuts = "Shuts it",
    keepOpen = "Keeps it open",
    -- open but for one click that shuts it all the same (issue 8)
    keepRight = "Open, a right-click shuts it",
    keepLeft = "Open, a left-click shuts it",
    pin = "Another flyout opens:",
    -- why the other closing settings are out of use
    pinNot = "Not while \"Another flyout opens\" is \"Keeps it open\".",
    bind = "Automatic keybinds:",
    fromLeft = "Numbered:",
    fromButton = "From its button",
    fromLeftOn = "Left to right",
    -- why its icons' keys are out of use (KeysFill)
    pinKeys = "Not while \"Another flyout opens\" is \"Keeps it open\": its icons take no keys.",
    keysOff = "Off while \"Automatic keybinds\" is off for this flyout.",
    other = "Another ability's key:",
    close = "Left open:",
    size = "Size:",
    countSize = "Item counts:",
    countName = "Item count size",
    back = "Background:",
    none = "None",
    keys = "Keys on icons:",
    shown = "Shown",
    hidden = "Hidden",
    hide = "Items I have none of:",
    hideSpells = "Spells not learned:",
    conjure = "Remake conjured items:",
    grayed = "Grayed",
    ranks = "Spell ranks:",
    inOrder = "In rank order",
    asPlaced = "As placed",
    lock = "Lock:",
    lockName = "Lock this flyout",
    lockTip = "Locked, this flyout takes nothing dragged onto it, and no + appears on it. Its own icons can still be "
        .. "moved and dragged off.",
    lockOn = "Locked",
    lockOff = "Unlocked",
    -- the direction flyouts open in by default, on the General page (Core/Ways.lua)
    -- (one line that reads as a sentence: Flyouts on <bar> open <direction>)
    wayBar = "Flyouts on",
    wayBarName = "Action bar",
    wayBarTip = "The action bar to choose the direction for.",
    way = "open",
    wayName = "Flyout direction",
    wayTip = "The direction flyouts on that action bar open from their buttons.",
    ways = { AUTO = "Automatic", UP = "Up", DOWN = "Down", LEFT = "Left", RIGHT = "Right" },
    allBars = "All action bars",
    barName = "Action Bar %d",
    -- two bars of one number, from two addons
    barTwin = "%s, %s",
    barSet = "%s (%s)",
    waySame = "Same as all bars",
    percent = "%d%%",
    seconds = "%d sec",
    -- last in a drop down's tip: where the setting its "Default" follows is
    defaultAt = "\"Default\" follows %s on the General page (/ff).",
    defaultKeys = "\"Default\" follows %s on the Keybindings page (/ff).",
    defaultPad = "\"Default\" follows \"%s\" on the Controller page (/ff).",
    -- a flyout on a bar of gamepad mode opens so while it has no direction of its own
    shapeAround = "Around its button",
    ringNeeds = "Not while this flyout's \"Background\" is \"None\".",
    keepRing = "A ring opened by holding its key closes as the key is let go either way.",
    twiceRing = "A ring opened by holding its key closes as the key is let go, so this is for one opened by a click.",
    wayAt = "\"Flyout direction\"",
    clicksAt = "\"Keybind and clicks\"",
    sizeAt = "\"Flyout size\"",
    countAt = "\"Item count size\"",
    backAt = "\"Show the flyout background\" and \"Background opacity\"",
    opensTip = "Which way this flyout opens from its button: straight out from a side, or lying along it. A way "
        .. "that would run off the screen cannot be picked.",
    -- Cast in turn, this flyout's alone (Core/Order.lua).
    order = "Its key casts its icons in turn",
    orderTip = "Each press of this flyout's key casts its next icon instead of opening it, as /castsequence does. "
        .. "Out of combat it skips any buff the target already has (or you have, with no friendly target). A click "
        .. "on its button still opens the flyout.",
    -- Grayed unless the flyout holds one helpful and one harmful spell (Core/Order.lua).
    helpHarm = "Help a friend, harm an enemy",
    helpHarmTip = "Each press of this flyout's key casts its helpful spell on a friend and its harmful spell on an "
        .. "enemy, as a [help]/[harm] macro does, with no macro to write. With no target it casts the helpful one "
        .. "on you. It goes by the game's Self Cast, Focus Cast, and Mouseover Cast keys as your bar buttons do. A "
        .. "click on its button still opens the flyout.",
    helpHarmNeeds = "This flyout needs exactly two spells, one helpful and one harmful.",
    helpHarmNot = "Not while this flyout's \"Keybind action\" is \"Casts its icons in sequence\". Pick another "
        .. "action to use it.",
    soonest = "When all are up, renew the one ending first",
    soonestTip = "With every buff of this flyout already on the target (or on you, with no friendly target), each "
        .. "press of its key out of combat casts the one with the least time left. Otherwise it casts them in turn.",
    shapes = {
        UPUP = "Up", RIGHTRIGHT = "Right", DOWNDOWN = "Down", LEFTLEFT = "Left",
        UPLEFT = "Along the top, to the left", UPRIGHT = "Along the top, to the right",
        UPRIGHTmid = "Along the top, centered",
        RIGHTUP = "Along the right side, upward", RIGHTDOWN = "Along the right side, downward",
        RIGHTDOWNmid = "Along the right side, centered",
        DOWNLEFT = "Along the bottom, to the left", DOWNRIGHT = "Along the bottom, to the right",
        DOWNRIGHTmid = "Along the bottom, centered",
        LEFTUP = "Along the left side, upward", LEFTDOWN = "Along the left side, downward",
        LEFTDOWNmid = "Along the left side, centered",
    },
    keysHead = "Icon keys",
    -- Beside the heading while no key is awaited: what the icons under it are for.
    keysHow = "Click an icon, then press a key for it. Right-click resets it.",
    pad = "Picks icons with:",
    padTip = "Which of a controller's crosses picks this flyout's icons while it is open.",
    faces = { dpad = "D-pad", face = "Face buttons" },
}
I.TEXT = TEXT
local BANK = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
-- The game's icon list in its window, as its template places it; and the row of the flyout's own icons
-- over it: how high, how far in its first icon stands, the gap between icons, the room over them.
local GRID_X, GRID_Y, GRID_W, GRID_H = 21, 97, 494, 361
local ROW, ROW_IN, ROW_GAP, ROW_TOP, SLOT = 52, 9, 12, 2, 36
-- The row's first choice, the last one used: its picture, how much further than a gap the flyout's own icons
-- stand from it, and the least gap between two icons; a row too long for that is drawn smaller as a whole.
local LAST_ART, ROW_APART, ROW_TIGHT = "Interface\\Icons\\INV_Misc_PocketWatch_01", 20, 4
local DIVIDER = "Interface/Common/UI-TooltipDivider-Transparent"
local DIVIDER_H, DIVIDER_UP = 8, 2
-- the reset button: at the window's bottom left, as high as Cancel
local RESET_X, RESET_Y, RESET_H, RESET_PAD = 12, 13, 22, 30

-- The window's tabs, the game's own of its spellbook's side (RightSideTabTemplate): where the first hangs on the
-- window's right edge and the room between two; the cog of the second. The Advanced side: where it starts in
-- the window, the room between its parts, and its box for a tooltip's words.
local TAB_X, TAB_Y, TAB_GAP = -2, -40, 17
local COG = "Interface\\Icons\\INV_Misc_Gear_01"
local ADV_X, ADV_Y, ADV_GAP, TIP_W = 24, 79, 8, 470
-- the row over the Settings side, with its reset button and its search box: its height, and the button's
local TOP_H, TOP_BUTTON = 28, 22
-- what the tooltip can be, in the order its drop down lists them, and the drop down's width; the box for words of
-- one's own, under it
local TIP_MODES, TIP_DROP, TIP_BOX_H = { "ability", "name", "text" }, 190, 60
-- The Advanced side's column: as wide as the side less the game's scroll bar beside it (ns.OptionsScroller); a
-- heading's height to the first row under it, and the room over a heading after a part; a row's height; a drop down's
-- width and height (WowStyle1DropdownTemplate's); the room between a row's words and its drop down.
local CONTENT_W, HEAD_H, HEAD_ABOVE, ROW_H = TIP_W - 24, 18, 8, 27
local DROP_W, DROP_H, LABEL_GAP = 220, 24, 8
-- the room under the red line of the keybind's and clicks' rows
local WARN_GAP = 6
-- how far right of the indicator's drop down its sample button stands, and the smallest it is drawn
local SAMPLE_OUT, SAMPLE_LEAST = 12, 24
-- the line over the icons of a flyout whose keybind casts: under the name box, clear of the list of kinds
-- (under the window's divider; while it is there, everything under it stands CASTS_ROOM lower)
local CASTS_Y, CASTS_W, CASTS_ROOM = 70, 330, 16
-- the game's red, for the line over the side
local RED_R, RED_G, RED_B = 1, 0.125, 0.125
-- Key icons are SelectorButtonTemplate at 36 with 45-wide art: gap and insets give the art room.
-- KEYS_ROW: how many fit across the side.
local KEY_SLOT, KEY_GAP, KEYS_DOWN, KEY_IN, KEY_UNDER = 36, 12, 8, 5, 6
local KEYS_ROW = math.floor((CONTENT_W - KEY_IN + KEY_GAP) / (KEY_SLOT + KEY_GAP))
-- the size of the boxes of what its key casts (renewing the one ending first, help or harm)
local ORDER_BOX = 26
-- the shapes a flyout can take, by their names in the turn's own list (UI/Turn.lua), a side's four together; and
-- a controller's crosses: "rule" stands for no word of the flyout's own
local SHAPES = { "UPUP", "UPLEFT", "UPRIGHT", "UPRIGHTmid", "RIGHTRIGHT", "RIGHTUP", "RIGHTDOWN", "RIGHTDOWNmid",
    "DOWNDOWN", "DOWNLEFT", "DOWNRIGHT", "DOWNRIGHTmid", "LEFTLEFT", "LEFTUP", "LEFTDOWN", "LEFTDOWNmid" }
local FACES = { "rule", "dpad", "face" }

-- the "?" icon, as for a macro: the ability's own icon
local QUESTION = 134400
-- icons the client names by file alone, and the "?" as its own list gives it
local ICON_FOLDER = "INTERFACE\\ICONS\\"
local QUESTION_FILE = ICON_FOLDER .. "INV_MISC_QUESTIONMARK"

local popup, target
-- How this opening of the window was asked for (I.Open): `over`, raised over the game's gamepad Edit Action Bar, which
-- is still up under it; `closed`, run once the window goes.
local how
-- the row, the reset button, the search box, and the icon of the flyout picked in the row
local own, reset, search, pending
-- What the bar button is to show, as picked in the window: "last" (the last one used), "own" (the one of the
-- row in `pending`) or "picture" (one of the game's list); nil while nothing is picked.
local chose
-- the two tabs, the Advanced side, its box for the tooltip's words, which side is up, and what the tooltip is
-- to be as picked in the window
local tabs, advanced, tipBox, side, tipMode
-- The Advanced side's parts for this flyout alone, as picked in the window: `shape`, the way it opens (a name of
-- SHAPES; nil while none is picked); `face`, a controller's cross (one of FACES; nil likewise); `order`, whether its
-- key casts its icons in turn (nil while its box is not clicked); `sets`, its own word on each setting for every
-- flyout, by the setting's key (F.SETS), F.DEFAULT for none (a key is there only once its drop down is picked);
-- `keys`, its icons' keys as they were when the window came up, put back at Cancel.
local picks = {}

local function Usable(text)
    if issecretvalue and issecretvalue(text) then return false end
    return type(text) == "string" and text ~= ""
end

-- names this character can search by: its spells, bag items and macros
local function Named(flyout)
    local out = {}
    local function Add(name, icon)
        if Usable(name) and icon then out[#out + 1] = { name = name:lower(), icon = icon } end
    end
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
        for line = 1, C_SpellBook.GetNumSpellBookSkillLines() or 0 do
            local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
            local offset = info and info.itemIndexOffset or 0
            for slot = offset + 1, offset + (info and info.numSpellBookItems or 0) do
                local item = C_SpellBook.GetSpellBookItemInfo(slot, BANK)
                if item then Add(item.name, item.iconID) end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName and GetSpellBookItemTexture then
        -- a client of the classic kind: its spellbook by tabs, every rank a place of its own
        local book = BOOKTYPE_SPELL or "spell"
        for tab = 1, GetNumSpellTabs() or 0 do
            local _, _, offset, count = GetSpellTabInfo(tab)
            for slot = (offset or 0) + 1, (offset or 0) + (count or 0) do
                Add(GetSpellBookItemName(slot, book), GetSpellBookItemTexture(slot, book))
            end
        end
    end
    if C_Container and C_Container.GetContainerNumSlots then
        for bag = 0, NUM_BAG_SLOTS or 4 do
            for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if info and info.itemID then Add(C_Item.GetItemNameByID(info.itemID), info.iconFileID) end
            end
        end
    end
    local account, mine = GetNumMacros()
    for i = 1, account or 0 do Add(GetMacroInfo(i)) end
    for i = ACCOUNT_MACROS + 1, ACCOUNT_MACROS + (mine or 0) do Add(GetMacroInfo(i)) end
    -- what is in the flyout itself
    for _, entry in ipairs(flyout and flyout.entries or {}) do
        local name = entry.id
        if entry.kind == "spell" then
            name = C_Spell.GetSpellName and C_Spell.GetSpellName(entry.id)
        elseif entry.kind == "item" then
            name = C_Item.GetItemNameByID(entry.id)
        elseif ns.Bars.Kinds[entry.kind] then
            name = ns.Bars.Kinds[entry.kind].Name(entry.id)
        end
        Add(name, F.Icon(entry))
    end
    return out
end

-- Every icon of the client: the "?" first, the spellbook's, then each kind's. A list of the addon's own:
-- the game's (IconDataProviderMixin) is one for all its windows, and built by addon code it taints Edit Mode.
local Icons = {}
Icons.__index = Icons
-- the client's icons by kind, read once for the session
local byKind
local function Kinds()
    if byKind then return byKind end
    local is = IconDataProviderIconType
    local spells, items = {}, {}
    GetLooseMacroIcons(spells)
    GetLooseMacroItemIcons(items)
    GetMacroIcons(spells)
    GetMacroItemIcons(items)
    byKind = { [is.Spell] = spells, [is.Item] = items, all = { is.Spell, is.Item } }
    return byKind
end
local function NewIcons(spellbook)
    local self = setmetatable({ types = Kinds().all, extraIcons = {} }, Icons)
    if spellbook then
        -- the client's own reading of the spellbook, into a table of this list's
        local seen = {}
        IconDataProviderMixin.FillOutExtraIconsMapWithSpells(self, seen)
        IconDataProviderMixin.FillOutExtraIconsMapWithTalents(self, seen)
        for icon in pairs(seen) do self.extraIcons[#self.extraIcons + 1] = icon end
    end
    return self
end
function Icons:SetIconTypes(types) self.types = types or byKind.all end
function Icons:ShouldShowExtraIcons()
    for _, kind in ipairs(self.types) do
        if kind == IconDataProviderIconType.Spell then return true end
    end
    return false
end
function Icons:GetNumIcons()
    local count = 1 + (self:ShouldShowExtraIcons() and #self.extraIcons or 0)
    for _, kind in ipairs(self.types) do count = count + #byKind[kind] end
    return count
end
function Icons:GetIconByIndex(index)
    if index == 1 then return QUESTION_FILE end
    index = index - 1
    if self:ShouldShowExtraIcons() then
        if index <= #self.extraIcons then return self.extraIcons[index] end
        index = index - #self.extraIcons
    end
    for _, kind in ipairs(self.types) do
        local icon = byKind[kind][index]
        -- (a file's number, or its name alone)
        if icon ~= nil then return tonumber(icon) or ICON_FOLDER .. icon end
        index = index - #byKind[kind]
    end
    return nil
end
function Icons:GetIndexOfIcon(icon)
    if icon == QUESTION then return 1 end
    for i = 1, self:GetNumIcons() do
        if self:GetIconByIndex(i) == icon then return i end
    end
    return nil
end

-- That list, narrowed to a search while one is typed.
local Provider = {}
Provider.__index = Provider

-- The list without the spellbook's icons, held for the session.
local anchor
-- Remember only icons looked up. The held list has tens of thousands of others. Its positions stay fixed,
-- with the spellbook's icons added separately at each opening.
local where = {}
local function Position(icon)
    if icon == nil then return nil end
    local at = where[icon]
    if at == nil then
        at = anchor:GetIndexOfIcon(icon)
        where[icon] = at or false
    end
    return at or nil
end

local function NewProvider()
    anchor = anchor or NewIcons(false)
    local self = setmetatable({}, Provider)
    -- this opening's own: the icons of the spellbook as they are now, before the kept list
    self.base = NewIcons(true)
    self.all = true
    return self
end

function Provider:GetNumIcons()
    if self.found then return #self.found end
    return self.base:GetNumIcons()
end

function Provider:GetIconByIndex(index)
    if self.found then return self.found[index] end
    return self.base:GetIconByIndex(index)
end

-- Where an icon stands, as the game's own search would say: the "?" first, then the spellbook's, then the kept list's.
-- With only some kinds of icon picked the game's own search does it.
function Provider:GetIndexOfIcon(icon)
    if self.found then
        for i, other in ipairs(self.found) do
            if other == icon then return i end
        end
        return nil
    end
    local base = self.base
    if not (anchor and self.all) then return base:GetIndexOfIcon(icon) end
    if icon == QUESTION or icon == anchor:GetIconByIndex(1) then return 1 end
    local extras = base.ShouldShowExtraIcons and base:ShouldShowExtraIcons() and base.extraIcons or {}
    for i, other in ipairs(extras) do
        if other == icon then return 1 + i end
    end
    local at = Position(icon)
    return at and #extras + at or nil
end

function Provider:SetIconTypes(types)
    -- every kind (the window's own list of kinds: All) or some
    self.all = types == nil or #types >= 2
    self.base:SetIconTypes(types)
    self.files = nil
    self:Search(self.text)
end

-- icons the client lists by file name, lowered once
function Provider:Files()
    if self.files then return self.files end
    local files = {}
    for i = 1, self.base:GetNumIcons() do
        local icon = self.base:GetIconByIndex(i)
        if type(icon) == "string" then
            files[#files + 1] = { name = (icon:match("[^\\/]+$") or icon):lower(), icon = icon }
        end
    end
    self.files = files
    return files
end

function Provider:Search(text)
    text = type(text) == "string" and text:lower():match("^%s*(.-)%s*$") or ""
    self.text = text
    if text == "" then
        self.found = nil
        return
    end
    local found, seen = {}, {}
    local function Add(icon)
        if icon and not seen[icon] then
            seen[icon] = true
            found[#found + 1] = icon
        end
    end
    self.named = self.named or Named(target)
    for _, entry in ipairs(self.named) do
        if entry.name:find(text, 1, true) then Add(entry.icon) end
    end
    -- a spell or item number
    local id = tonumber(text)
    if id then
        Add((C_Spell.GetSpellTexture(id)))
        Add(C_Item.GetItemIconByID(id))
    end
    for _, entry in ipairs(self:Files()) do
        if entry.name:find(text, 1, true) then Add(entry.icon) end
    end
    self.found = found
end

-- narrows the window's icons to a search; returns how many are left
function I.Search(text)
    local provider = popup and popup.iconDataProvider
    if not provider then return 0 end
    provider:Search(text)
    popup.IconSelector:UpdateSelections()
    popup:ReevaluateSelectedIcon()
    return provider:GetNumIcons()
end

local function Chosen() return popup.BorderBox.SelectedIconArea.SelectedIconButton:GetIconTexture() end

-- a row button's icon and its mark, by whatever the game's template gave it
local function Draw(button, icon)
    if button.SetIconTexture then return button:SetIconTexture(icon) end
    button.art:SetTexture(icon)
end
local function Mark(button, on)
    if button.SelectedTexture then button.SelectedTexture:SetShown(on) end
end

-- the picture of the one used from a flyout last, while the flyout still holds it
local function LastIcon(flyout)
    local last = flyout.last
    if type(last) ~= "table" then return nil end
    for _, entry in ipairs(flyout.entries or {}) do
        if F.Same(entry, last) then return F.Icon(entry) end
    end
end
-- the picture a flyout's bar button shows: with the last one used on, that one's once there is one
local function Shows(flyout, last)
    local icon = (last and LastIcon(flyout)) or flyout.icon
    if icon then return icon end
    local entry = flyout.main or flyout.entries[1]
    return entry and F.Icon(entry) or QUESTION
end

-- "Last used" leads the icon row as one choice of what the bar button shows.
-- LastOn: by the pick in the window, else this flyout's own setting, else the default.
local function LastOn()
    if chose then return chose == "last" end
    if target.showLast ~= nil then return target.showLast == true end
    return F.ShowLast()
end
-- One of the row is marked, the one the bar button shows: the last one used, or the one it holds (the one
-- picked for it, once one is). A picture picked in the game's list leaves the row with none.
local function Marks()
    local last, lead = LastOn(), F.Leading(target)
    Mark(own.last, last)
    for _, button in ipairs(own.buttons) do
        local entry, on = button.entry, false
        if entry and not last and chose == "own" then
            on = entry == pending
        elseif entry and not last and not chose then
            on = lead ~= nil and F.Same(entry, lead)
        end
        Mark(button, on)
    end
end
local function Preview(icon)
    popup.BorderBox.SelectedIconArea.SelectedIconButton:SetIconTexture(icon)
    popup:SetSelectedIconText()
end

-- One of the flyout's own icons picked in the row: Okay puts it on the bar button.
local function Pick(entry)
    pending, chose = entry, "own"
    Marks()
    Preview(F.Icon(entry))
end
I.Pick = Pick
-- The row's first choice picked: Okay has the bar button show the last one used, for this flyout.
local function PickLast()
    pending, chose = nil, "last"
    Marks()
    Preview(Shows(target, true))
end
I.PickLast = PickLast

-- The icons' side from its top down: the line that says none picked there shows (own.casts), while that is so; under
-- it the game's "Choose an Icon", the search box and the kinds; the row; the game's list, as high as is left.
function I.Shove()
    local push = own.casts:IsShown() and CASTS_ROOM or 0
    local border = popup.BorderBox
    I.homes = I.homes or {}
    for _, key in ipairs({ "IconSelectionText", "IconTypeDropdown" }) do
        local part = border[key]
        if type(part) == "table" and part.GetPoint and part.SetPoint then
            -- where the game's window has it, read once
            local home = I.homes[key]
            if not home then
                home = { part:GetPoint(1) }
                I.homes[key] = home
            end
            if home[1] then
                part:ClearAllPoints()
                part:SetPoint(home[1], home[2], home[3], home[4] or 0, (home[5] or 0) - push)
            end
        end
    end
    -- One line through the three: "Choose an Icon" stands on the middle of the kinds' drop down, the tallest of them
    -- (the game's window has the words a little lower), and the search box stands on the words' middle (SearchBox).
    local words, kinds = border.IconSelectionText, border.IconTypeDropdown
    local at, by = I.homes.IconSelectionText, I.homes.IconTypeDropdown
    local tall = type(kinds) == "table" and kinds.GetHeight and kinds:GetHeight() or 0
    if at and by and at[1] == "TOPLEFT" and by[1] == "TOPRIGHT" and tall > 0 then
        words:ClearAllPoints()
        words:SetPoint("LEFT", at[2], "TOPLEFT", at[4] or 0, (by[5] or 0) - tall / 2 - push)
    end
    own:ClearAllPoints()
    own:SetPoint("TOPLEFT", popup, "TOPLEFT", GRID_X, -(GRID_Y + push))
    local list = popup.IconSelector
    if list.ClearAllPoints and list.SetPoint and list.SetSize then
        local down = (own.any and ROW or 0) + push
        list:ClearAllPoints()
        list:SetPoint("TOPLEFT", popup, "TOPLEFT", GRID_X, -(GRID_Y + down))
        -- (its width too: a client of the classic kind gives the game's list none, and it ran off as one row)
        list:SetSize(GRID_W, GRID_H - down)
    end
end

-- The row: the last one used first, then, set apart from it, the flyout's icons; the one the bar button shows is
-- marked. The game's list starts under it. A flyout that fills itself has its button's own for the second, and
-- no more: what is in it is not for its button.
local function Fill()
    pending, chose = nil, nil
    local any = target ~= nil and target.kindId == nil
    local entries = {}
    if any then entries = target.auto and { target.main } or target.entries end
    -- the usual gap, or less where that many would run past the game's list; and the whole row drawn smaller
    -- where the least gap is too much still
    local n, room, gap, scale = #entries, GRID_W - 2 * ROW_IN, ROW_GAP, 1
    if n > 0 then gap = math.min(ROW_GAP, (room - (n + 1) * SLOT - ROW_APART) / n) end
    if gap < ROW_TIGHT then
        gap = ROW_TIGHT
        scale = room / ((n + 1) * SLOT + n * gap + ROW_APART)
    end
    own.strip:SetScale(scale)
    own.strip:ClearAllPoints()
    own.strip:SetPoint("TOPLEFT", own, "TOPLEFT", ROW_IN / scale, -ROW_TOP / scale)
    for i, button in ipairs(own.buttons) do
        local entry = entries[i]
        button.entry = entry
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", own.strip, "TOPLEFT", SLOT + ROW_APART + gap + (i - 1) * (SLOT + gap), 0)
        button:SetShown(entry ~= nil)
        if entry then Draw(button, F.Icon(entry)) end
    end
    own.any = any
    own:SetShown(any)
    if any then Marks() end
    I.Shove()
end

-- Two sides: icons (1) or Advanced (2); the name box, picked icon, Okay and Cancel are on both.
-- UpdateStateFromCursorType (OnEvent on Classic clients) shows parts by the cursor; Advanced hides them.
function I.CursorState(frame)
    local game = IconSelectorPopupFrameTemplateMixin.UpdateStateFromCursorType
    if game then return game(frame) end
    local kind = GetCursorInfo()
    local carried = false
    for _, one in ipairs(ValidIconSelectorCursorTypes or {}) do
        if kind == one then carried = true end
    end
    local border = frame.BorderBox
    border.IconDragArea:SetShown(carried)
    border.IconSelectionText:SetShown(not carried)
    border.IconTypeDropdown:SetShown(not carried)
    frame.IconSelector:SetShown(not carried)
end
-- The tab down the window's side: the game's spellbook's of today where this client has it, else the classic
-- spellbook's (all a client of the classic kind has), else a plain button of that size.
I.TABS, I.CLASSIC_TAB = { "RightSideTabTemplate", "SpellBookSkillLineTabTemplate" }, "SpellBookSkillLineTabTemplate"
function I.TabTemplate()
    local X = C_XMLUtil
    for _, name in ipairs(I.TABS) do
        if not (X and X.GetTemplateInfo) or X.GetTemplateInfo(name) then return name end
    end
end
local function Side(n)
    local entering = n == 2 and side ~= 2
    side = n
    local icons = n == 1
    for i, tab in ipairs(tabs) do tab:SetChecked(i == n) end
    I.CursorState(popup)
    if not icons then
        local border = popup.BorderBox
        for _, key in ipairs({ "IconDragArea", "IconSelectionText", "IconTypeDropdown" }) do
            local part = border[key]
            if type(part) == "table" and part.SetShown then part:SetShown(false) end
        end
        if popup.IconSelector.SetShown then popup.IconSelector:SetShown(false) end
    end
    search:SetShown(icons)
    reset:SetShown(icons)
    own:SetShown(icons and own.any == true)
    own.casts:SetShown(icons and target ~= nil and not target.kindId and F.KeyCasts(target))
    I.Shove()
    if entering then advanced.Fill() end
    advanced:SetShown(not icons)
    -- a key waited for on the Advanced side is waited for no more once the other side is up
    local K = ns.Keys
    local waiting = icons and K and K.Waiting()
    if waiting and waiting.flyout == target then K.Stop() end
end
I.Side = Side

-- Tooltip mode picked on the Advanced side: the note explains it; the text box shows for "text" only.
local function TipMode(mode)
    tipMode = mode
    advanced.note:SetText(TEXT.tipNotes[mode])
    advanced.drop:GenerateMenu()
    -- the box for words of one's own under the drop down, for that one alone: the parts under it move for it
    if I.Lay then I.Lay() end
end
I.TipMode = TipMode

-- Show last used: the setting is the default; this flyout's own choice is made in its icon row (Marks).
-- The Advanced side holds only this flyout's own settings, nothing that is every flyout's.

-- Advanced picks apply at once, an open flyout staying open; Cancel restores `picks.was` (Came).
-- Okay keeps them (Taken). Nothing changes in a fight, and the game's red text says so.
local function Warned(ok, why)
    if not ok and why then ns.Warn(why) end
    return ok
end

-- THE WAY IT OPENS. The shapes are the turn's own (UI/Turn.lua: the grip on an open flyout, and Turn on the
-- settings page, step through the same). The one the bar would give it anyway is its default, and reads so.
local function Shape()
    return target and ns.Turn and ns.Turn.Key(target) or nil
end
local function PickShape(key)
    if target and ns.Turn and key ~= Shape() then Warned(ns.Turn.Give(target, key)) end
    advanced.opens:GenerateMenu()
end
local function FillShapes(_, root)
    local unit = target and not target.kindId and F.UnitOf(target) or nil
    local fits = {}
    for _, shape in ipairs(unit and ns.Turn and ns.Turn.Shapes(unit) or {}) do fits[shape.key] = shape.fits end
    local rule = unit and unit.barWay and (unit.barWay .. unit.barWay) or nil
    local function IsOn(key) return Shape() == key end
    for i, key in ipairs(SHAPES) do
        if i > 1 and i % 4 == 1 and root.CreateDivider then root:CreateDivider() end
        local words = TEXT.shapes[key]
        if key == rule then
            words = TEXT.default:format(unit.pad and F.Around() and TEXT.shapeAround or words)
        end
        local radio = root:CreateRadio(words, IsOn, PickShape, key)
        -- one that would run off the screen is not to be picked, as the grip passes it over
        if radio and radio.SetEnabled and not fits[key] and Shape() ~= key then radio:SetEnabled(false) end
    end
end

-- A CONTROLLER'S CROSS. Which of its two picks this flyout's icons: its own word on it, or none, and then it goes
-- by the settings' rule for its button ("Default", naming what that gives it now, and not listed again by itself).
local function Face()
    if not target or target.face == nil then return "rule" end
    return target.face and "face" or "dpad"
end
local function PickFace(key)
    if target then
        local on = nil
        if key ~= "rule" then on = key == "face" end
        if on ~= target.face then Warned(F.SetFace(target, on)) end
    end
    advanced.pad:GenerateMenu()
end
local function FillFaces(_, root)
    local rule = target and F.FaceRule(target) and "face" or "dpad"
    local function IsOn(key)
        local now = Face()
        if key == "rule" then return now == "rule" or now == rule end
        return now == key
    end
    root:CreateRadio(TEXT.default:format(TEXT.faces[rule]), IsOn, PickFace, "rule")
    for _, key in ipairs(FACES) do
        if key ~= "rule" and key ~= rule then root:CreateRadio(TEXT.faces[key], IsOn, PickFace, key) end
    end
end

-- Per-flyout drop downs: "Default" first, naming the general value, then the other choices.
-- Spec: F.SETS key, part (1 opening, 2 closing, 3 icons), row, label, choices, `every`, `page` or name/tip.
local function Choices(on, off) return { { true, on or TEXT.on }, { false, off or TEXT.off } } end
local function Percents(low, high, step, none)
    local out = {}
    if none then out[1] = { 0, TEXT.none } end
    for p = low, high, step do out[#out + 1] = { p / 100, TEXT.percent:format(p) } end
    return out
end
local SECONDS = { { 0, TEXT.off } }
for s = 1, F.WAIT_HIGH or 5 do SECONDS[#SECONDS + 1] = { s, TEXT.seconds:format(s) } end
-- What a flyout's keybind and a click of a mouse button on its bar button can do (F.KeyAction, F.Click), as each
-- row's drop down lists them: the same for all of them
local function ClickChoices()
    return { { "open", TEXT.doesOpen }, { "cast", TEXT.doesCast }, { "turn", TEXT.doesTurn },
        { "random", TEXT.doesRandom }, { "win", TEXT.doesWin }, { "none", TEXT.doesNone } }
end
-- and its keybind: those, and a cast on a tap, which a key alone can do (held, another key picks)
local function KeyChoices()
    local out = {}
    for _, choice in ipairs(ClickChoices()) do
        out[#out + 1] = choice
        if choice[1] == "cast" then out[#out + 1] = { "tap", TEXT.doesTap } end
    end
    return out
end
-- what a pick of an icon inside an open flyout can do (F.Inner)
local function InnerChoices() return { { "cast", TEXT.innerCast }, { "show", TEXT.innerShow } } end
-- and with a key held: what the click does alone, or one of those
local function InnerHeldChoices()
    return { { "same", TEXT.doesSame }, { "cast", TEXT.innerCast }, { "show", TEXT.innerShow } }
end
-- A click by its setting's key, as a name ("Right-click", "Shift-right-click") and as the doing of it
local function ClickName(key, doing)
    local base = F.MOD_BASE[key] or key
    local words = (doing and TEXT.clickDoing or TEXT.clickNames)[base]
    local mod = F.MOD_OF[key]
    if not mod then return words end
    return TEXT.modClick:format(TEXT.mods[mod], words:sub(1, 1):lower() .. words:sub(2))
end
-- The click that opens a flyout's window (nil: by the settings for every flyout), by its name ("Right-click"), its
-- setting's key, and the doing of it ("right-clicking"): the right mouse button where it does, else the left, else
-- the middle, else one of them with Ctrl, Alt or Shift held; nil where no click does.
local function WinClick(flyout)
    for m = 0, #F.MODS do
        for _, base in ipairs({ "clickRight", "clickLeft", "clickMiddle" }) do
            local key = F.ModKey(base, F.MODS[m])
            if F.Click(flyout, key) == "win" then return ClickName(key), key, ClickName(key, true) end
        end
    end
    return nil
end
-- what a click with a key held can be set to: what the click does alone, or one of those
local function HeldChoices()
    local out = { { "same", TEXT.doesSame } }
    for _, choice in ipairs(ClickChoices()) do out[#out + 1] = choice end
    return out
end
-- and a keybind with one held
local function KeyHeldChoices()
    local out = { { "same", TEXT.keySame } }
    for _, choice in ipairs(KeyChoices()) do out[#out + 1] = choice end
    return out
end
-- The choices of "Modifier": none, then Shift, Ctrl and Alt, each said to be in use where something is set for it
local function ModChoices(flyout)
    local out = { { false, TEXT.none } }
    for _, mod in ipairs({ "Shift", "Ctrl", "Alt" }) do
        local used = F.KeyMod(flyout, mod) ~= "same"
        for key in pairs(F.CLICK_KEYS) do used = used or F.Click(flyout, key .. mod) ~= "same" end
        out[#out + 1] = { mod, used and TEXT.modSet:format(TEXT.mods[mod]) or TEXT.mods[mod] }
    end
    return out
end
-- a row's words, for the setting it is of now
local function RowWords(key, name)
    local base = F.MOD_BASE[key] or key
    local words = TEXT[name and base .. "Name" or base]
    local mod = F.MOD_OF[key]
    return mod and TEXT.modRow:format(TEXT.mods[mod], words) or words
end
I.ClickChoices, I.WinClick, I.HeldChoices, I.KeyHeldChoices = ClickChoices, WinClick, HeldChoices, KeyHeldChoices
I.KeyChoices = KeyChoices
I.InnerChoices, I.InnerHeldChoices = InnerChoices, InnerHeldChoices
I.ModChoices, I.RowWords = ModChoices, RowWords
-- What stands in red under those rows: nothing opens a flyout (with a controller, its keybind alone can), or no click
-- opens a flyout's window. nil with both seen to.
function I.ClicksWarn(flyout)
    local out = {}
    if not F.CanOpen(flyout) then
        out[#out + 1] = TEXT.noOpen
    elseif F.PadInUse() and not F.CanOpen(flyout, true) then
        out[#out + 1] = TEXT.noOpenPad
    end
    -- (its keybind, alone or with a key held, opens its window as well as a click does)
    local keyed = F.KeyAction(flyout) == "win" and not (flyout and F.HelpHarm(flyout))
    for _, mod in ipairs(F.MODS) do keyed = keyed or F.KeyMod(flyout, mod) == "win" end
    if not WinClick(flyout) and not keyed then out[#out + 1] = TEXT.noWin end
    return #out > 0 and table.concat(out, "\n") or nil
end
-- The lines of a row's tooltip that say what its choice does now, for `flyout` (nil: the setting for every flyout):
-- what its keybind, a click of a mouse button, a click with a key held (each key set to something of its own) or the
-- mouse wheel does on a flyout's bar button. The same in a flyout's window, on the General page and in the
-- first-install window.
-- Each choice of such a row with the line its tooltip has for it, whatever its choice is now: what a search looks
-- through, and names the choice by. { { choice's words, its tooltip's line }, ... }
function I.ActionWords(key)
    local base = F.MOD_BASE[key] or key
    if base == "keyShown" then
        return { { TEXT.doesOpen, TEXT.keyOpenTip }, { TEXT.doesCast, TEXT.keyCastTip },
            { TEXT.doesTap, TEXT.keyTapTip }, { TEXT.doesTurn, TEXT.keyTurnTip },
            { TEXT.doesRandom, TEXT.keyRandomTip }, { TEXT.doesWin, TEXT.keyWinTip },
            { TEXT.doesNone, TEXT.keyNoneTip } }
    end
    if TEXT.clickBy[base] then
        local clicks = {}
        for i, choice in ipairs(ClickChoices()) do
            clicks[i] = { choice[2], TEXT.doesTip[choice[1]]:format(TEXT.clickBy[base]) }
        end
        return clicks
    end
    if TEXT.innerBy[base] then
        return { { TEXT.innerCast, TEXT.innerTip.cast:format(TEXT.innerBy[base]) },
            { TEXT.innerShow, TEXT.innerTip.show:format(TEXT.innerBy[base]) } }
    end
    if base == "wheel" then return { { TEXT.wheelOn, TEXT.wheelOnTip }, { TEXT.wheelOff, TEXT.wheelOffTip } } end
    local lists = { style = { TEXT.styles, TEXT.styleTips }, ring = { TEXT.rings, TEXT.ringTips },
        ringShut = { TEXT.ringShuts, TEXT.ringShutTips } }
    local out = {}
    for choice, line in pairs(lists[base] and lists[base][2] or {}) do
        out[#out + 1] = { lists[base][1][choice], line }
    end
    return out
end
-- what a row of the keybind or a click is set to do now, for `flyout` (nil: the setting for every flyout)
function I.Does(key, flyout)
    local mod, base = F.MOD_OF[key], F.MOD_BASE[key]
    if key == "keyShown" then return F.KeyAction(flyout) end
    if F.INNER_TOLD[base or key] then return F.Inner(flyout, key) end
    if mod and base == "keyShown" then return F.KeyMod(flyout, mod) end
    if mod or F.CLICK_KEYS[key] then return F.Click(flyout, key) end
    return nil
end
function I.ActionTip(key, flyout)
    if key == "keyShown" then
        local tips = { turn = TEXT.keyTurnTip, cast = TEXT.keyCastTip, tap = TEXT.keyTapTip,
            random = TEXT.keyRandomTip, win = TEXT.keyWinTip, none = TEXT.keyNoneTip }
        return { tips[F.KeyAction(flyout)] or TEXT.keyOpenTip }
    end
    local inner = F.MOD_BASE[key] or key
    if F.INNER_TOLD[inner] then
        local does, held, by = F.Inner(flyout, key), F.MOD_OF[key], TEXT.innerBy[inner]
        if held then by = TEXT.modClick:format(TEXT.mods[held], by:sub(1, 1):lower() .. by:sub(2)) end
        local out = { (TEXT.innerTip[does] or TEXT.doesTip.same):format(by) }
        if held and does ~= "same" then out[#out + 1] = TEXT.heldOrder end
        -- where that key is the game's own for a cast: whom the cast goes on, or that this click casts nothing
        if held and GetModifiedClick then
            local shows = (does == "same" and F.Inner(flyout, inner) or does) == "show"
            if GetModifiedClick("SELFCAST") == held:upper() then
                out[#out + 1] = (shows and TEXT.selfCastLost or TEXT.selfCast):format(TEXT.mods[held])
            end
            if GetModifiedClick("FOCUSCAST") == held:upper() then
                out[#out + 1] = (shows and TEXT.focusCastLost or TEXT.focusCast):format(TEXT.mods[held])
            end
        end
        return out
    end
    if key == "style" then return { TEXT.styleTips[F.Style(flyout)] } end
    if key == "ring" then return { TEXT.ringFor, TEXT.ringTips[F.Ring(flyout)] } end
    if key == "ringColors" then return { TEXT.ringColorsTip } end
    if key == "ringShut" then return { TEXT.ringShutTips[F.RingShut(flyout)] } end
    if key == "ringMark" then return { TEXT.ringMarkTip } end
    if key == "hub" then return { TEXT.hubTip } end
    if key == "spread" then return { TEXT.spreadTip } end
    if key == "indicator" then return { TEXT.indicatorTip } end
    if key == "way" then return { TEXT.wayTip } end
    if key == "wayBar" then return { TEXT.wayBarTip } end
    if key == "wheel" then return { F.Wheel(flyout) and TEXT.wheelOnTip or TEXT.wheelOffTip } end
    if key == "modifier" then return { TEXT.modifierTip } end
    local mod, base = F.MOD_OF[key], F.MOD_BASE[key]
    if not mod then
        local does = F.Click(flyout, key)
        local line, by = TEXT.doesTip[does], TEXT.clickBy[key]
        return line and by and { line:format(by) } or {}
    end
    -- with a key held: what it does, and where that key is the game's own for a cast, whom it casts on
    local held, out = TEXT.mods[mod], {}
    local does = base == "keyShown" and F.KeyMod(flyout, mod) or F.Click(flyout, key)
    if base == "keyShown" then
        local tips = { open = TEXT.keyModOpenTip, cast = TEXT.keyModCastTip, tap = TEXT.keyModTapTip,
            turn = TEXT.keyModTurnTip, random = TEXT.keyModRandomTip, win = TEXT.keyModWinTip,
            none = TEXT.keyModNoneTip }
        out[1] = (tips[does] or TEXT.keyModSameTip):format(held)
        if does ~= "same" then out[2] = TEXT.keyModTakes end
    else
        out[1] = TEXT.doesTip[does]:format(TEXT.modClick:format(held, TEXT.clickByMod[base]))
        if does ~= "same" then out[2] = TEXT.heldOrder end
    end
    if (does == "cast" or does == "turn" or does == "random") and GetModifiedClick then
        if GetModifiedClick("SELFCAST") == mod:upper() then out[#out + 1] = TEXT.selfCast:format(held) end
        if GetModifiedClick("FOCUSCAST") == mod:upper() then out[#out + 1] = TEXT.focusCast:format(held) end
    end
    return out
end
-- choices by their names in a list, each with its words
local function OfList(keys, words)
    local out = {}
    for i, key in ipairs(keys) do out[i] = { key, words[key] } end
    return out
end
-- a ring mark's spots by their words, then Hidden
function I.MarkChoices()
    local out = {}
    for _, spot in ipairs(ns.Art.MARK_ORDER) do out[#out + 1] = { spot, TEXT.ringMarks[spot] } end
    return out
end
local function ClickSpec(key, row)
    return { key = key, part = 4, row = row, words = RowWords(key), choices = F.MOD_OF[key] and HeldChoices()
        or ClickChoices(), name = RowWords(key, true), action = true, at = TEXT.clicksAt,
        every = function() return F.Click(nil, key) end }
end
local SET_SPECS = {
    { key = "hover", part = 1, row = 1, words = TEXT.hover, page = "hover", every = function() return F.Hover() end,
        choices = { { true, TEXT.on }, { "ALT", TEXT.hoverWith:format(ALT_KEY or "Alt Key") },
            { "CTRL", TEXT.hoverWith:format(CTRL_KEY or "Ctrl Key") },
            { "SHIFT", TEXT.hoverWith:format(SHIFT_KEY or "Shift Key") }, { false, TEXT.off } } },
    { key = "twice", part = 1, row = 3, words = TEXT.twice, page = "twice",
        choices = { { false, TEXT.twiceShuts }, { true, TEXT.twiceLast } }, every = function() return F.Twice() end },
    { key = "away", part = 2, row = 1, words = TEXT.away, choices = Choices(), page = "away",
        every = function() return F.Away() end },
    { key = "other", part = 2, row = 2, words = TEXT.other, choices = Choices(), page = "other",
        every = function() return F.Other() end },
    { key = "close", part = 2, row = 3, words = TEXT.close, choices = SECONDS, page = "close",
        every = function() return F.CloseAfter() or 0 end },
    { key = "keep", part = 2, row = 4, words = TEXT.keep, page = "keep",
        choices = { { false, TEXT.keepShuts }, { true, TEXT.keepOpen }, { "RightCloses", TEXT.keepRight },
            { "LeftCloses", TEXT.keepLeft } }, every = function() return F.Keep() end },
    { key = "size", part = 3, row = 3, words = TEXT.size, choices = Percents(50, 200, 10),
        name = "Flyout size", tip = "How large this flyout's icons are. 100% is the size of the game's own flyouts, "
            .. "150% that of the icons on the action bars.", at = TEXT.sizeAt, every = function() return F.Size() end },
    { key = "back", part = 3, row = 4, words = TEXT.back, choices = Percents(25, 100, 25, true),
        name = "Flyout background", tip = "How opaque the game's flyout background behind this flyout's icons is, "
            .. "or none.", at = TEXT.backAt, every = function() return F.Back() and F.BackAlpha() or 0 end },
    { key = "bind", part = 3, row = 5, words = TEXT.bind, choices = Choices(), page = "bind", keysPage = true,
        every = function() return F.Bind() end },
    { key = "keys", part = 3, row = 6, words = TEXT.keys, choices = Choices(TEXT.shown, TEXT.hidden),
        page = "keysShow", keysPage = true, every = function() return F.ShowKeys() end },
    { key = "hide", part = 3, row = 7, words = TEXT.hide, page = "hide",
        choices = { { false, TEXT.grayed }, { true, TEXT.hidden } }, every = function() return F.Hiding() end },
    { key = "hideSpells", part = 3, row = 7, words = TEXT.hideSpells, page = "hideSpells",
        choices = { { false, TEXT.grayed }, { true, TEXT.hidden } }, every = function() return F.HidingSpells() end },
    { key = "conjure", part = 3, row = 7, words = TEXT.conjure, choices = Choices(), page = "conjure",
        every = function() return F.Conjures() end },
    { key = "ranks", part = 3, row = 8, words = TEXT.ranks, choices = Choices(TEXT.inOrder, TEXT.asPlaced),
        page = "ranks", every = function() return F.Ranked() end },
    { key = "keyShown", part = 4, row = 1, words = TEXT.keyShown, name = TEXT.keyShownName, action = true,
        choices = KeyChoices(), at = TEXT.clicksAt, every = function() return F.KeyAction() end },
    ClickSpec("clickLeft", 2),
    ClickSpec("clickRight", 3),
    ClickSpec("clickMiddle", 4),
    { key = "inKey", part = 4, row = 6, words = TEXT.inKey, name = TEXT.inKeyName, action = true,
        choices = InnerChoices(), at = TEXT.innerAt, every = function() return F.Inner(nil, "inKey") end },
    { key = "inLeft", part = 4, row = 7, words = TEXT.inLeft, name = TEXT.inLeftName, action = true,
        choices = InnerChoices(), at = TEXT.innerAt, every = function() return F.Inner(nil, "inLeft") end },
    { key = "inRight", part = 4, row = 8, words = TEXT.inRight, name = TEXT.inRightName, action = true,
        choices = InnerChoices(), at = TEXT.innerAt, every = function() return F.Inner(nil, "inRight") end },
    { key = "inMiddle", part = 4, row = 9, words = TEXT.inMiddle, name = TEXT.inMiddleName, action = true,
        choices = InnerChoices(), at = TEXT.innerAt, every = function() return F.Inner(nil, "inMiddle") end },
    { key = "wheel", part = 4, row = 5, words = TEXT.wheel, choices = Choices(TEXT.wheelOn, TEXT.wheelOff),
        name = TEXT.wheelName, action = true, page = "wheel", every = function() return F.Wheel() end },
    { key = "style", part = 3, row = 9, words = TEXT.style, name = TEXT.styleName, action = true, at = TEXT.styleAt,
        choices = OfList(F.STYLES, TEXT.styles), every = function() return F.Style() end },
    { key = "ring", part = 3, row = 10, words = TEXT.ring, name = TEXT.ringName, action = true, at = TEXT.ringAt,
        choices = OfList(F.RINGS, TEXT.rings), every = function() return F.Ring() end },
    { key = "ringRim", part = 3, row = 10, words = TEXT.ringRim, name = TEXT.ringRimName, tip = TEXT.ringRimTip,
        at = TEXT.ringRimAt, choices = { { true, TEXT.shown }, { false, TEXT.hidden } },
        every = function() return F.RingRim() end },
    { key = "ringShut", part = 3, row = 11, words = TEXT.ringShut, name = TEXT.ringShutName, action = true,
        at = TEXT.ringShutAt, choices = OfList({ true, false }, TEXT.ringShuts),
        every = function() return F.RingShut() end },
    { key = "spread", part = 3, row = 15, words = TEXT.spread, name = TEXT.spreadName, action = true,
        at = TEXT.spreadAt, choices = Percents(100, 300, 25), every = function() return F.RingSpread() end },
    { key = "hub", part = 3, row = 14, words = TEXT.hub, name = TEXT.hubName, action = true, at = TEXT.hubAt,
        choices = OfList(F.HUBS, TEXT.hubs), every = function() return F.Hub() end },
    { key = "ringMark", part = 3, row = 12, words = TEXT.ringMark, name = TEXT.ringMarkName, action = true,
        at = TEXT.ringMarkAt, choices = I.MarkChoices(), every = function() return F.RingMark() end },
    { key = "indicator", part = 3, row = 13, words = TEXT.indicator, name = TEXT.indicatorName, action = true,
        at = TEXT.indicatorAt, choices = OfList(F.INDICATORS, TEXT.indicators),
        every = function() return F.Indicator() end },
    { key = "countSize", part = 3, row = 3, words = TEXT.countSize, choices = Percents(50, 200, 10),
        name = TEXT.countName, tip = "How large the number on an item's icon is, the one that says how many you "
            .. "have.", at = TEXT.countAt, every = function() return F.CountSize() end },
    -- its tooltip hints (F.HintsOn): the General page's "Show hints in tooltips" is its Default
    { key = "hints", part = 1, row = 2, words = TEXT.hintsRow, page = "hints",
        choices = { { true, TEXT.hintsShown }, { false, TEXT.hintsHidden } },
        every = function() return ns.Profiles.Hints() end },
    { key = "fromLeft", part = 3, row = 16, words = TEXT.fromLeft, page = "fromLeft", keysPage = true,
        choices = { { false, TEXT.fromButton }, { true, TEXT.fromLeftOn } },
        every = function() return F.FromLeft() end },
    { key = "pin", part = 2, row = 5, words = TEXT.pin, page = "pin",
        choices = { { false, TEXT.keepShuts }, { true, TEXT.keepOpen } }, every = function() return F.Pin() end },
    { key = "lock", part = 3, row = 17, words = TEXT.lock, name = TEXT.lockName, tip = TEXT.lockTip, page = "lock",
        choices = { { true, TEXT.lockOn }, { false, TEXT.lockOff } }, every = function() return F.Locked() end },
}
-- the keybind's and the clicks' with Ctrl, Alt or Shift held: the same rows, for the one "Modifier" picks
for _, mod in ipairs(F.MODS) do
    local key = F.ModKey("keyShown", mod)
    SET_SPECS[#SET_SPECS + 1] = { key = key, part = 4, row = 1, words = RowWords(key), name = RowWords(key, true),
        action = true, choices = KeyHeldChoices(), at = TEXT.clicksAt,
        every = function() return F.KeyMod(nil, mod) end }
    for row, base in ipairs({ "clickLeft", "clickRight", "clickMiddle" }) do
        SET_SPECS[#SET_SPECS + 1] = ClickSpec(F.ModKey(base, mod), row + 1)
    end
    for row, base in ipairs({ "inLeft", "inRight", "inMiddle" }) do
        local held = base .. mod
        SET_SPECS[#SET_SPECS + 1] = { key = held, part = 4, row = row + 6, words = RowWords(held),
            name = RowWords(held, true), action = true, choices = InnerHeldChoices(), at = TEXT.innerAt,
            every = function() return F.Inner(nil, held) end }
    end
end
local SPEC = {}
for _, spec in ipairs(SET_SPECS) do SPEC[spec.key] = spec end
I.SET_SPECS = SET_SPECS
-- a value's words: its choice's; a size or a time of the setting for every flyout that is no choice here, as it is
local function Say(spec, value)
    for _, choice in ipairs(spec.choices) do
        if choice[1] == value then return choice[2] end
    end
    if type(value) ~= "number" then return tostring(value) end
    if spec.key == "close" then return TEXT.seconds:format(value) end
    return TEXT.percent:format(math.floor(value * 100 + 0.5))
end
-- what the flyout holds for a setting: its own word, else F.DEFAULT
local function Value(key)
    -- what its keybind does: its own word on in-turn and on the ability shown, as one (F.KeyActionOwn)
    if key == "keyShown" then return (target and F.KeyActionOwn(target)) or F.DEFAULT end
    local its = target and F.Own(target, key)
    if its ~= nil then return its end
    return F.DEFAULT
end
-- and what that comes to
local function Comes(key)
    local value = Value(key)
    if value == F.DEFAULT then return SPEC[key].every() end
    return value
end
I.Value = Value
-- a setting picked: the flyout's at once
local function SetPicked(key, value)
    if target and key == "keyShown" then
        Warned(F.SetKeyAction(target, value))
    elseif target then
        Warned(F.SetSets(target, { [key] = value }))
    end
    if not (advanced and advanced.sets) then return end
    advanced.sets[key]:GenerateMenu()
    -- a keybind or click: what is in use of "Modifier", and the red line under the rows
    if key == "keyShown" or F.CLICK_KEYS[key] or F.MOD_OF[key] or key == "indicator" or key == "hover" then
        advanced.modifier:GenerateMenu()
        if I.Lay then I.Lay() end
    end
    -- what its keybind does picked: the rows that go by it are in or out of use at once
    if (key == "keyShown" or key == "back" or key == "pin" or key == "style") and advanced.KeyBoxes then
        advanced.KeyBoxes()
        -- (the box of its in-turn casting under the row is there only while it casts in turn)
        if I.Lay then I.Lay() end
    end
    -- its style picked: the rows that go by it (its ring's look, the way it opens) there or not at once; what marks
    -- its button: the sample by that row
    if (key == "style" or key == "indicator" or key == "ringMark") and I.Lay then I.Lay() end
    -- its icons given keys or none: their part and the row of keys on them there or not at once
    if (key == "bind" or key == "pin") and advanced.KeysFill then
        advanced.KeysFill()
        if I.Lay then I.Lay() end
    end
end
-- Double press asks first, in red, as its box on the settings page does (Options/Arrange.lua).
local function PickSet(data)
    local spec, value = data.spec, data.value
    local words = ns.Arrange and ns.Arrange.TEXT
    local key = spec.key
    if (key == "twice" or key == "pin") and words and not Comes(key)
        and (value == true or (value == F.DEFAULT and spec.every())) then
        local which = key == "pin" and "FALLENSFLYOUTS_PIN_OWN" or "FALLENSFLYOUTS_TWICE_OWN"
        StaticPopupDialogs[which] = StaticPopupDialogs[which] or {
            text = "%s",
            button1 = words[key .. "On"],
            button2 = CANCEL,
            timeout = 0,
            whileDead = 1,
            hideOnEscape = 1,
            preferredIndex = 3,
            OnAccept = function(_, picked) SetPicked(key, picked) end,
        }
        StaticPopup_Show(which, words.twiceAsk:format(words[key], words[key .. "Tip"],
            key == "pin" and words.pinWarnOwn or words.twiceWarn), nil, value)
        -- the drop down shows what the flyout has still
        advanced.sets[key]:GenerateMenu()
        return
    end
    SetPicked(spec.key, value)
end
I.PickSet = PickSet
local function FillSet(spec)
    return function(_, root)
        local every = spec.every()
        -- its own word the same as the setting for every flyout reads as Default, the one row for that value
        local function IsOn(data)
            local value = Value(spec.key)
            if data.value == F.DEFAULT then return value == F.DEFAULT or value == every end
            return value == data.value
        end
        -- (a choice of what a keybind or click does says what it does where the mouse is on it)
        local says = {}
        for _, pair in ipairs(spec.action and I.ActionWords(spec.key) or {}) do says[pair[1]] = pair[2] end
        local default = TEXT.default:format(Say(spec, every))
        ns.List.Tip(root:CreateRadio(default, IsOn, PickSet, { spec = spec, value = F.DEFAULT }), default,
            says[Say(spec, every)])
        for _, choice in ipairs(spec.choices) do
            if choice[1] ~= every then
                ns.List.Tip(root:CreateRadio(choice[2], IsOn, PickSet, { spec = spec, value = choice[1] }), choice[2],
                    says[choice[2]])
            end
        end
    end
end
-- the gray of a tip's last line, as the hints at a tooltip's foot have it
local AT_GRAY = 0.6
-- The turn grip's picture, to stand in a line of text after a space: the art the grip itself wears (UI/Turn.lua), at a
-- letter's height.
local GRIP_MARK = 14
function I.GripMark()
    local kind, art = "file", nil
    if ns.Turn and ns.Turn.GripArt then kind, art = ns.Turn.GripArt() end
    if not art then return "" end
    if kind == "atlas" then return (" |A:%s:%d:%d|a"):format(art, GRIP_MARK, GRIP_MARK) end
    return (" |T%s:%d:%d|t"):format(art, GRIP_MARK, GRIP_MARK)
end
-- Whether a flyout (nil: one by the settings for every flyout) is a ring its key opens and, let go, closes
function I.RingLetGo(flyout)
    if not F.RingShut(flyout) or F.KeyAction(flyout) ~= "open" or (flyout and F.HelpHarm(flyout)) then return false end
    local unit = flyout and F.UnitOf(flyout)
    if unit then return unit.circle ~= nil end
    return F.Style(flyout) ~= "standard"
end
-- the settings that one kept open beside others does not go by (F.Pin), and whether the window's is one
I.PIN_OVER = { twice = true, away = true, other = true, close = true, keep = true, bind = true }
function I.PinnedNow() return target ~= nil and F.PinOn(target) end
-- the tip of a setting's drop down: the settings page's name for it and its tip, what it costs in red, and where the
-- setting its "Default" follows is
local function SetTip(self, spec)
    local words = ns.Arrange and ns.Arrange.TEXT or {}
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(spec.name or words[spec.page] or spec.words)
    -- a pick set to go on its button: of no use on a flyout whose button does not show the last one used, or shows
    -- what a turn or help or harm casts next
    local chooses = target and F.INNER_TOLD[F.MOD_BASE[spec.key] or spec.key]
        and F.Inner(target, spec.key) == "show"
    if spec.action then
        -- what its choice does now for this flyout; out of use, why (below) in its place
        local off = target and ((spec.key == "keyShown" and F.HelpHarm(target))
            or (spec.key == "ring" and not F.Back(target))
            or (spec.key == "wheel" and (F.KeyCasts(target) or not F.ShowsLast(target)))
            or (chooses and (F.KeyCasts(target) or not F.ShowsLast(target))))
        for _, line in ipairs(off and {} or I.ActionTip(spec.key, target)) do
            GameTooltip:AddLine(line, 1, 1, 1, true)
        end
    else
        local tip = spec.tip or words[(spec.page or "") .. "Tip"]
        if tip then GameTooltip:AddLine(tip, 1, 1, 1, true) end
    end
    if spec.key == "twice" and words.twiceWarn then GameTooltip:AddLine(words.twiceWarn, 1, 0.125, 0.125, true) end
    if spec.key == "pin" and words.pinWarnOwn then GameTooltip:AddLine(words.pinWarnOwn, 1, 0.125, 0.125, true) end
    -- a row out of use: why
    if spec.key == "twice" and target and (F.KeyAction(target) ~= "open" or F.HelpHarm(target)) then
        GameTooltip:AddLine(TEXT.twiceNot, 1, 0.125, 0.125, true)
    elseif spec.key == "ring" and target and not F.Back(target) then
        GameTooltip:AddLine(TEXT.ringNeeds, 1, 0.125, 0.125, true)
    elseif I.PIN_OVER[spec.key] and I.PinnedNow() then
        GameTooltip:AddLine(spec.key == "bind" and TEXT.pinKeys or TEXT.pinNot, 1, 0.125, 0.125, true)
    elseif (spec.key == "keep" or spec.key == "twice") and target and I.RingLetGo(target) then
        GameTooltip:AddLine(spec.key == "keep" and TEXT.keepRing or TEXT.twiceRing, 1, 1, 1, true)
    elseif spec.key == "keyShown" and target and F.HelpHarm(target) then
        GameTooltip:AddLine(TEXT.keybindNot, 1, 0.125, 0.125, true)
    elseif chooses and F.KeyCasts(target) then
        GameTooltip:AddLine(TEXT.wheelNot, 1, 0.125, 0.125, true)
    elseif chooses and not F.ShowsLast(target) then
        GameTooltip:AddLine(TEXT.wheelNeeds, 1, 0.125, 0.125, true)
    elseif spec.key == "wheel" and target and F.KeyCasts(target) then
        GameTooltip:AddLine(TEXT.wheelNot, 1, 0.125, 0.125, true)
    elseif spec.key == "wheel" and target and not F.ShowsLast(target) then
        GameTooltip:AddLine(TEXT.wheelNeeds, 1, 0.125, 0.125, true)
    end
    -- where its "Default" is set: the settings page's own name for it
    local at = spec.at or (words[spec.page] and ('"' .. words[spec.page] .. '"'))
    if at then
        GameTooltip:AddLine((spec.keysPage and TEXT.defaultKeys or TEXT.defaultAt):format(at), AT_GRAY, AT_GRAY,
            AT_GRAY, true)
    end
    GameTooltip:Show()
end


-- ITS ICONS' KEYS. Each icon with its key written on it as on a bar button; a click and then a key, as on the
-- settings page (UI/Keys.lua, K.Listen), and the right button gives the icon its spot's key back. A key counts
-- from the moment it is pressed, as it does there; Cancel puts back the keys the window came up with, as the
-- game's Cancel does in its Quick Keybind Mode.
local function KeysFill()
    if not (advanced and advanced.keys) then return end
    local entries = target and not target.kindId and target.entries or {}
    local waiting = ns.Keys and ns.Keys.Waiting()
    -- what the icons are for, until a key is waited for
    local says = #entries > 0 and TEXT.keysHow or ""
    -- With "Automatic keybinds" off for it its icons take no keys, and their part is not there (Lay); but in gamepad
    -- mode the controller's buttons still pick them, and are set here.
    local usable = target ~= nil and not I.PinnedNow() and (F.Bind(target) or F.PadInUse())
    -- the part is as tall as its rows of icons
    local rows = math.max(1, math.ceil(#entries / KEYS_ROW))
    advanced.keysPart.h = HEAD_H + KEYS_DOWN + rows * KEY_SLOT + (rows - 1) * KEY_GAP + KEY_UNDER
    for i, button in ipairs(advanced.keys) do
        local entry = entries[i]
        button.entry = entry
        button:SetShown(entry ~= nil and usable)
        if entry then
            Draw(button, F.Icon(entry))
            local key, pad = F.Picked(target, i)
            local listening = waiting ~= nil and waiting.flyout == target and waiting.i == i
            button.key:SetText(ns.Arrange.KeyName(key, pad))
            button:SetEnabled(usable)
            Mark(button, listening)
            if listening then says = ns.Arrange.TEXT.keysWait:format(F.Name(entry)) end
        end
    end
    advanced.keysWait:SetText(usable and says or "")
end
local function KeyClick(self, button)
    local K = ns.Keys
    if not (target and self.entry and K) then return end
    local was = K.Waiting()
    K.Stop()
    if button == "RightButton" then
        F.SetKey(target, self.i, nil, true)
        local ok, why = F.SetKey(target, self.i, nil, false)
        if not ok and why then ns.Warn(why) end
    elseif not (was and was.flyout == target and was.i == self.i) then
        local ok, why = K.Listen(target, self.i, advanced, KeysFill, self)
        if not ok and why then ns.Warn(why) end
    end
    KeysFill()
end
local function KeyTip(self)
    if not (self.entry and target) then return end
    local _, _, mine = F.Picked(target, self.i)
    local words = ns.Arrange.TEXT
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(F.Name(self.entry))
    GameTooltip:AddLine(words.keyTip, 1, 1, 1, true)
    GameTooltip:AddLine(mine and words.keyOwn or words.keySpot, 1, 1, 1, true)
    if not (F.Bind(target) or F.PadInUse()) then GameTooltip:AddLine(TEXT.keysOff, 1, 0.125, 0.125, true) end
    GameTooltip:Show()
end

-- The side's parts stacked in one column, each under the one before it that is shown: a box or a row there for one
-- choice alone takes its room only while it is there, and what is under it moves down for it (BuildParts makes the
-- list). The column scrolls in the game's own way, as far as its last part.
local function Lay()
    local content = advanced and advanced.content
    if not content then return end
    -- the red line under the rows of its keybind and clicks, as high as its words
    local warn = target and not target.kindId and I.ClicksWarn(target) or nil
    advanced.warn:SetText(warn or "")
    advanced.warnPart.h = warn and (advanced.warn:GetStringHeight() or 0) + WARN_GAP or 0
    advanced.pinPart.h = (advanced.pinWarn:GetStringHeight() or 0) + WARN_GAP
    local y, first = 0, true
    for _, item in ipairs(advanced.stack) do
        local shown = item.shown == nil or item.shown()
        item.frame:SetShown(shown)
        if item.drop then item.drop:SetShown(shown) end
        if shown then
            if item.head and not first then y = y + HEAD_ABOVE end
            item.frame:ClearAllPoints()
            if item.drop then
                item.drop:ClearAllPoints()
                item.drop:SetPoint("TOPLEFT", content, "TOPLEFT", advanced.dropX, -y)
                item.frame:SetPoint("LEFT", content, "TOPLEFT", 0, -(y + DROP_H / 2))
            else
                item.frame:SetPoint("TOPLEFT", content, "TOPLEFT", item.x or 0, -(y + (item.down or 0)))
            end
            y = y + item.h
            first = false
        end
    end
    content:SetHeight(math.max(1, y))
    -- by the indicator's row, a sample button marked as this flyout's is: a bar button's size, or what there is room
    -- for
    local by = advanced.sets.indicator
    local size = math.min(ns.Art.BUTTON, CONTENT_W - advanced.dropX - DROP_W - SAMPLE_OUT)
    local fits = by:IsShown() and size >= SAMPLE_LEAST
    if fits then advanced.sample:SetScale(size / ns.Art.ICON) end
    ns.Arrange.SampleLay(advanced.sample, advanced.Ringed(), fits and by or nil, target, SAMPLE_OUT)
    local scroll = advanced.view and advanced.view.scroll
    if scroll and scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
end
I.Lay = Lay

-- Controller row only while a controller is the input in use (F.PadInUse), not merely detected.
-- With the mouse, a line under the opening row says how the mouse turns the flyout.
local function Parts()
    advanced.note:SetText(TEXT.tipNotes[tipMode])
    advanced.drop:GenerateMenu()
    advanced.opens:GenerateMenu()
    advanced.pad:GenerateMenu()
    for _, drop in pairs(advanced.sets) do drop:GenerateMenu() end
    advanced.modifier:GenerateMenu()
    advanced.scope:GenerateMenu()
    advanced.opens:SetEnabled(target ~= nil and not target.kindId and F.UnitOf(target) ~= nil)
    -- its key pressed again is nothing to a flyout whose key casts its icons in turn
    advanced.KeyBoxes()
    KeysFill()
    Lay()
end
-- the input in use changed with the window up: the parts follow, once the game's word of it has been taken in
do
    local changed = CreateFrame("Frame")
    pcall(changed.RegisterEvent, changed, "GAME_PAD_ACTIVE_CHANGED")
    changed:SetScript("OnEvent", function()
        C_Timer.After(0, function()
            if popup and popup:IsShown() and target and side == 2 then Parts() end
        end)
    end)
end
-- What the window came up with, for Cancel to put back: the flyout's own words on the settings, whether its key casts
-- its icons in turn, its shape, its controller's cross and its icons' keys.
local function Came(flyout)
    if not flyout or flyout.kindId then return nil end
    local sets = {}
    for _, key in ipairs(F.SETS) do sets[key] = F.Own(flyout, key) end
    return { sets = sets, order = flyout.order, soonest = F.Soonest(flyout), helpHarm = F.HelpHarm(flyout),
        side = flyout.side, run = flyout.run, mid = flyout.mid,
        face = flyout.face, keys = F.Keys(flyout), scope = flyout.scope }
end
-- At Okay: what was picked stays as it is
local function Taken() picks.was = nil end
-- the window put away with no Okay: the flyout is as it was when the window came up
local function Dropped(flyout)
    local was = picks.was
    picks.was = nil
    if not (was and flyout) then return end
    local now, changed = F.Keys(flyout), false
    for i, one in ipairs(was.keys) do
        local is = now[i]
        if not is or is.entry ~= one.entry or is.key ~= one.key or is.pad ~= one.pad then changed = true end
    end
    if changed then F.SetKeys(flyout, was.keys) end
    local sets, any = {}, false
    for _, key in ipairs(F.SETS) do
        if F.Own(flyout, key) ~= was.sets[key] then
            if was.sets[key] == nil then sets[key] = F.DEFAULT else sets[key] = was.sets[key] end
            any = true
        end
    end
    if any then Warned(F.SetSets(flyout, sets)) end
    if flyout.order ~= was.order then
        flyout.order = was.order
        F.Apply()
    end
    if F.HelpHarm(flyout) ~= was.helpHarm then Warned(F.SetHelpHarm(flyout, was.helpHarm)) end
    if F.Soonest(flyout) ~= was.soonest then Warned(F.SetSoonest(flyout, was.soonest)) end
    if flyout.side ~= was.side or flyout.run ~= was.run or flyout.mid ~= was.mid then
        Warned(F.SetShape(flyout, was.side, was.run, nil, was.mid))
    end
    if flyout.face ~= was.face then Warned(F.SetFace(flyout, was.face)) end
    if flyout.scope ~= was.scope then
        ns.Profiles.SetScope(flyout, was.scope)
        if ns.LibraryUI and ns.LibraryUI.Refresh then ns.LibraryUI.Refresh() end
    end
end
I.PickShape, I.PickFace, I.KeyClick = PickShape, PickFace, KeyClick

-- THE ROW OVER THE SETTINGS SIDE, as over the settings pages: a button that resets them, and a search box.
-- Every setting of the flyout back to "Default", at once as any pick is: Cancel puts them back. Its icons, its name,
-- its icons' keys and where it is listed are no settings of that kind.
function I.ResetSettings()
    local flyout = target
    if not flyout or flyout.kindId then return end
    if InCombatLockdown() then return ns.Warn(F.TEXT.fight) end
    local sets = {}
    for _, key in ipairs(F.SETS) do sets[key] = F.DEFAULT end
    Warned(F.SetKeyAction(flyout, F.DEFAULT))
    Warned(F.SetSets(flyout, sets))
    if F.HelpHarm(flyout) then Warned(F.SetHelpHarm(flyout, false)) end
    if F.Soonest(flyout) then Warned(F.SetSoonest(flyout, false)) end
    if flyout.side ~= nil then Warned(F.SetShape(flyout, nil)) end
    if flyout.face ~= nil then Warned(F.SetFace(flyout, nil)) end
    advanced.mod, tipMode = false, TIP_MODES[1]
    Parts()
end
local function AskReset()
    local flyout = target
    if not flyout then return end
    if InCombatLockdown() then return ns.Warn(F.TEXT.fight) end
    ns.OptionsConfirm(TEXT.askResetAll, function()
        if popup:IsShown() and target == flyout then I.ResetSettings() end
    end)
end
-- What the search box looks through: each row there now, by its own words, its tooltip and its choices. A ring's rows,
-- not there for a flyout that is none, lead to its style.
local RING_ROWS = { ring = true, ringShut = true, spread = true, hub = true, ringMark = true }
local function Findable()
    local out, page = {}, ns.Arrange.TEXT
    local function Bare(words) return (tostring(words or ""):gsub(":$", "")) end
    local function Add(name, tip, more, frame, words)
        if not (frame and frame:IsShown()) then return end
        out[#out + 1] = { name = Bare(name), tip = tip, more = more, on = advanced.view,
            at = function() return frame, words end }
    end
    for _, spec in ipairs(SET_SPECS) do
        local key = spec.key
        local more = {}
        for _, choice in ipairs(spec.choices) do more[#more + 1] = tostring(choice[2]) end
        local tip = spec.tip or page[(spec.page or "") .. "Tip"]
        if spec.action then tip = function() return table.concat(I.ActionTip(key, target), " ") end end
        if advanced.sets[key]:IsShown() then
            Add(spec.words, tip, more, advanced.sets[key], advanced.labels[key])
            out[#out].also = tostring(spec.name or page[spec.page] or "")
            if spec.action then out[#out].find = I.ActionWords(key) end
        elseif RING_ROWS[key] and advanced.sets.style:IsShown() then
            out[#out + 1] = { name = Bare(spec.words), tip = tip, more = more, on = advanced.view,
                also = tostring(spec.name or page[spec.page] or ""), find = I.ActionWords(key),
                at = function() return advanced.sets.style, advanced.labels.style, ns.Search.TEXT.ring end }
        end
    end
    Add(TEXT.opens, TEXT.opensTip, nil, advanced.opens, advanced.opensLabel)
    Add(TEXT.modifier, TEXT.modifierTip, F.MODS, advanced.modifier, advanced.modifierLabel)
    Add(TEXT.soonest, TEXT.soonestTip, nil, advanced.soonest, advanced.soonest.label)
    Add(TEXT.helpHarm, TEXT.helpHarmTip, nil, advanced.helpHarm, advanced.helpHarm.label)
    local modes = {}
    for i, mode in ipairs(TIP_MODES) do modes[i] = TEXT.tipModes[mode] end
    Add(TEXT.tipHead, nil, modes, advanced.drop, advanced.head)
    Add(TEXT.pad, TEXT.padTip, nil, advanced.pad, advanced.padLabel)
    Add(TEXT.keysHead, nil, "keybinds", advanced.keys[1], advanced.keysHead)
    Add(TEXT.listed, TEXT.listedTip, nil, advanced.scope, advanced.listLabel)
    Add(TEXT.delete, TEXT.deleteTip, nil, advanced.delete)
    return out
end
function I.BuildTop()
    local button = CreateFrame("Button", nil, advanced, "UIPanelButtonTemplate")
    button:SetText(TEXT.resetAll)
    button:SetSize(math.max(90, (button:GetTextWidth() or 0) + 30), TOP_BUTTON)
    button:SetPoint("TOPLEFT", advanced, "TOPLEFT", 0, 0)
    button:SetScript("OnClick", AskReset)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(TEXT.resetAll)
        GameTooltip:AddLine(TEXT.resetAllTip, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    advanced.resetAll = button
    advanced.finder = ns.Search.Window(advanced, advanced.view, Findable)
    -- nothing typed is kept for the next flyout, or for this side the next time it is up
    advanced:HookScript("OnHide", advanced.finder.Clear)
end

-- Window backdrop opacity: profile setting, 95% by default, 50% at least (the template has 80%).
I.OPACITY, I.OPACITY_LOW = 0.95, 0.5
function I.Opacity()
    local data = ns.Profiles.Data()
    local alpha = data and tonumber(data.windowAlpha) or I.OPACITY
    return math.max(I.OPACITY_LOW, math.min(1, alpha))
end
local function Shade()
    if popup and popup.BG and popup.BG.SetColorTexture then popup.BG:SetColorTexture(0, 0, 0, I.Opacity()) end
end
-- Drawn alone, in a fight too: nothing is laid out for it.
function I.SetOpacity(alpha)
    local data = ns.Profiles.Data()
    if not data then return false end
    alpha = math.max(I.OPACITY_LOW, math.min(1, tonumber(alpha) or I.OPACITY))
    data.windowAlpha = alpha ~= I.OPACITY and alpha or nil
    Shade()
    return true
end

-- the window opens on the icon the button shows now
local function Update(self)
    local icon = Shows(target, F.ShowsLast(target))
    local button = self.BorderBox.SelectedIconArea.SelectedIconButton
    self.IconSelector:SetSelectedIndex(self:GetIndexOfIcon(icon))
    button:SetIconTexture(icon)
    self.opened = button:GetIconTexture()
    self.IconSelector:SetSelectionsDataProvider(GenerateClosure(self.GetIconByIndex, self),
        GenerateClosure(self.GetNumIcons, self))
    self.IconSelector:ScrollToSelectedIndex()
    self:SetSelectedIconText()
    Fill()
end

-- The template's OnShow and OnHide without the IconSelectorPopupFramesShown count.
-- Counted by addon code, that count taints every bar drag, and a fight blocks PickupAction.
local function TemplateShow(self)
    self:RegisterEvent("CURSOR_CHANGED")
    self:RegisterEvent("GLOBAL_MOUSE_UP")
    self.BorderBox.SelectedIconArea.SelectedIconButton:SetIconSelector(self)
    self.BorderBox.IconSelectorEditBox:SetIconSelector(self)
    self:UpdateStateFromCursorType()
end
-- The template's OnHide also takes the game's navigator out of the window, in the game's gamepad mode: this window is
-- never given to the game's navigator (driven from addon code it taints the game's bindings), so there is nothing of
-- the game's to undo here. The pad has this window through Fallen's Flyouts' own (ns.IconPad, UI/PadBind.lua).
local function TemplateHide(self)
    self:UnregisterEvent("CURSOR_CHANGED")
    self:UnregisterEvent("GLOBAL_MOUSE_UP")
end

local function OnShow(self)
    -- as opaque as set, for the profile in use now
    Shade()
    side = 1
    -- what Cancel puts back
    picks.was = Came(target)
    TemplateShow(self)
    self.iconDataProvider = NewProvider()
    self:SetIconFilter(IconSelectorPopupFrameIconFilterTypes.All)
    self:Update()
    self.IconSelector:SetSelectedCallback(function(_, icon)
        -- an icon of the game's list: nothing of the row is picked any more
        pending, chose = nil, "picture"
        if own.any then Marks() end
        self.BorderBox.SelectedIconArea.SelectedIconButton:SetIconTexture(icon)
        self:SetSelectedIconText()
    end)
    -- the reset button sits level with Cancel, wherever this client's window has it
    local cancel = self.BorderBox.CancelButton
    local up, high = RESET_Y, RESET_H
    if cancel and cancel.GetBottom and self.GetBottom and cancel:GetBottom() and self:GetBottom() then
        up, high = cancel:GetBottom() - self:GetBottom(), cancel:GetHeight()
    end
    reset:ClearAllPoints()
    reset:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", RESET_X, up)
    reset:SetSize((reset.GetTextWidth and reset:GetTextWidth() or 0) + RESET_PAD, high)
    -- the flyout's name, ready to be typed over, as the game's own window has a macro's
    local box = self.BorderBox.IconSelectorEditBox
    box:SetText(target.name or "")
    box:HighlightText()
    box:SetFocus()
    search:SetText("")
    self.BorderBox.OkayButton:Enable()
    -- the icons' side first; the tabs for a flyout on the bars (a kind of the settings page has no bar button
    -- of its own to give a tooltip), the first wearing the icon its button shows now
    for _, tab in ipairs(tabs) do tab:SetShown(target.kindId == nil) end
    tabs[1].art:SetTexture(self.opened)
    tipBox:SetText(target.tip or "")
    advanced.mod = false
    -- Okay on the icon side still keeps this flyout's tooltip. Fill the controls when the tab opens.
    tipMode = F.TipMode(target)
    Side(1)
    -- the pad's own buttons for the window, in the game's gamepad mode
    if ns.IconPad then ns.IconPad.Shown() end
end

local function OnHide(self)
    if ns.IconPad then ns.IconPad.Hidden() end
    TemplateHide(self)
    if self.iconDataProvider then
        -- The list draws itself on show, ahead of this window's code: shut, it keeps a resting list
        -- built on the held one, so a quick reopen never draws from nil.
        self.iconDataProvider = setmetatable({ base = anchor, all = true }, Provider)
    end
    -- a key waited for on the Advanced side is waited for no more, and with no Okay the keys are as they were
    local K = ns.Keys
    local waiting = K and K.Waiting()
    if waiting and waiting.flyout == target then K.Stop() end
    Dropped(target)
    target, pending, chose = nil, nil, nil
    F.SetBare("window", nil)
    -- back where it was, and whatever opened it is told the window is gone (after Okay, once what was picked is set)
    local was = how
    how = nil
    self:SetFrameStrata("HIGH")
    if was and was.closed then
        if was.confirming then
            was.waited = true
        else
            xpcall(was.closed, geterrorhandler())
        end
    end
end

-- Okay with nothing picked or typed changes nothing. The name in the box is the flyout's from then on.
-- One of the flyout's own, picked in the row, goes onto the bar button itself; an icon of the game's
-- list is drawn over the button's.
local function Okay(self)
    local flyout, icon, opened, picked, way = target, Chosen(), self.opened, pending, chose
    local name = self.BorderBox.IconSelectorEditBox:GetText()
    local words, mode = tipBox:GetText(), tipMode
    Taken()
    IconSelectorPopupFrameTemplateMixin.OkayButton_OnClick(self)
    if not flyout then return end
    -- a kind of the player's own (from the settings page): its name and icon, kept with the kind
    if flyout.kindId then
        local pick = nil
        if icon ~= opened then pick = icon end
        if pick == QUESTION then pick = false end
        local ok, why = ns.Auto.Restyle(flyout.kindId, name, pick)
        if not ok and why then ns.Warn(why) end
        if ns.AutoUI then ns.AutoUI.Refresh() end
        return
    end
    local named, whyNot = F.SetName(flyout, name)
    if not named and whyNot then ns.Warn(whyNot) end
    F.SetTip(flyout, mode, words)
    -- What the button shows, where that was picked: the last one used, one of the flyout's own, or a picture.
    -- Each is this flyout's own word on the last one used too: on for the first, off for the others, so what was
    -- picked is what shows whatever the default is.
    if not way and icon ~= opened then way = "picture" end
    if way == "last" then
        F.SetShowsLast(flyout, true)
    elseif way == "own" then
        F.SetShowsLast(flyout, false)
        if flyout.auto then
            -- the button of a flyout that fills itself holds its own already: no picture over it
            F.SetIcon(flyout, nil)
        else
            local ok, why = F.Lead(flyout, picked)
            if not ok and why then ns.Warn(why) end
        end
    elseif way == "picture" then
        F.SetShowsLast(flyout, false)
        F.SetIcon(flyout, icon)
    end
end
-- Work that shuts the window and then sets on the flyout what was picked, whatever opened the window told it is gone
-- only once the work is done: told at the shutting, the flyout editor came back drawn with the icon the flyout had
-- before. Okay is such (the window shuts first, the game's Okay), and Reset to default icon.
local function Settling(work)
    return function(...)
        local asked = how
        if asked then asked.confirming = true end
        xpcall(work, geterrorhandler(), ...)
        if not asked then return end
        asked.confirming = nil
        if asked.waited and asked.closed then
            asked.waited = nil
            xpcall(asked.closed, geterrorhandler())
        end
    end
end
local Confirm = Settling(Okay)

-- Back to the default: the button's own ability and icon, and no word of this flyout's own on the last one used,
-- so it goes by the default for all flyouts again.
local Reset = Settling(function()
    local flyout = target
    popup:CancelButton_OnClick()
    if not flyout then return end
    local ok, why
    if flyout.kindId then
        ok, why = ns.Auto.Restyle(flyout.kindId, nil, false)
        if ns.AutoUI then ns.AutoUI.Refresh() end
    else
        F.SetShowsLast(flyout, nil)
        ok, why = F.Reset(flyout)
    end
    if not ok and why then ns.Warn(why) end
end)

local function RowTip(self)
    if not self.entry then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(F.Name(self.entry))
    GameTooltip:AddLine(TEXT.own, 1, 1, 1, true)
    GameTooltip:Show()
end
local function LastTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(TEXT.lastPick)
    GameTooltip:AddLine(TEXT.lastPickTip, 1, 1, 1, true)
    GameTooltip:Show()
end
local function HideTip() GameTooltip:Hide() end

-- The search: the game's own search box, between "Choose an Icon" and the list of kinds.
local function SearchBox()
    local border = popup.BorderBox
    local made, box = pcall(CreateFrame, "EditBox", nil, border, "SearchBoxTemplate")
    if not made or not box then box = CreateFrame("EditBox", nil, border, "InputBoxTemplate") end
    box:SetAutoFocus(false)
    box:SetMaxLetters(SEARCH_LETTERS)
    box:SetHeight(SEARCH_H)
    local words, kinds = border.IconSelectionText, border.IconTypeDropdown
    if kinds then ns.List.Guard(kinds) end
    if words and kinds then
        box:SetPoint("LEFT", words, "RIGHT", SEARCH_GAP, 0)
        box:SetPoint("RIGHT", kinds, "LEFT", -SEARCH_GAP, 0)
    else
        box:SetPoint("TOPLEFT", popup, "TOPLEFT", SEARCH_X, -SEARCH_Y)
        box:SetWidth(SEARCH_W)
    end
    if box.Instructions and box.Instructions.SetText then box.Instructions:SetText(TEXT.search) end
    -- behind the box's own handling of its text (its prompt and its clear button)
    box:HookScript("OnTextChanged", function(self) I.Search(self:GetText()) end)
    return box
end

-- The row over the game's list, cut off from it by a line: the last one used first, then the flyout's own icons.
local function BuildRow()
    local row = CreateFrame("Frame", nil, popup)
    row:SetPoint("TOPLEFT", popup, "TOPLEFT", GRID_X, -GRID_Y)
    row:SetSize(GRID_W, ROW)
    if popup.IconSelector.GetFrameLevel then row:SetFrameLevel(popup.IconSelector:GetFrameLevel() + 1) end
    -- its icons stand on a strip of their own, so that a row too long is drawn smaller as a whole (Fill)
    row.strip = CreateFrame("Frame", nil, row)
    row.strip:SetSize(GRID_W - 2 * ROW_IN, SLOT)
    row.strip:SetPoint("TOPLEFT", row, "TOPLEFT", ROW_IN, -ROW_TOP)
    local function Slot(at, click, tip)
        local button = CreateFrame("Button", nil, row.strip, "SelectorButtonTemplate")
        button:SetSize(SLOT, SLOT)
        button:SetPoint("TOPLEFT", row.strip, "TOPLEFT", at, 0)
        if not button.SetIconTexture then
            button.art = button:CreateTexture(nil, "ARTWORK")
            button.art:SetAllPoints()
        end
        button:SetScript("OnClick", click)
        button:SetScript("OnEnter", tip)
        button:SetScript("OnLeave", HideTip)
        return button
    end
    -- the last one used, in the game's own icon button as the rest
    row.last = Slot(0, function() PickLast() end, LastTip)
    Draw(row.last, LAST_ART)
    row.buttons = {}
    for i = 1, F.MAX do
        row.buttons[i] = Slot(SLOT + ROW_APART + ROW_GAP + (i - 1) * (SLOT + ROW_GAP), function(self)
            if self.entry then Pick(self.entry) end
        end, RowTip)
    end
    row.line = row:CreateTexture(nil, "ARTWORK")
    row.line:SetTexture(DIVIDER)
    row.line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, DIVIDER_UP)
    row.line:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, DIVIDER_UP)
    row.line:SetHeight(DIVIDER_H)
    return row
end

-- Advanced parts in one scrolling column: Tooltip, Opening, Closing, Icons, Icon keys, each headed.
-- Labels end in a colon; drop downs share one column past the longest label.
local function BuildParts(content)
    local stack, labels = {}, {}
    local function Head(words, more)
        local head = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        head:SetText(words)
        stack[#stack + 1] = { frame = head, h = HEAD_H + (more or 0), head = true, kind = "head" }
        return head
    end
    -- a row: its words, and the drop down; the mouse on either shows the row's tip
    local function Row(words, fill, tip, shown)
        local label = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        label:SetText(words)
        local drop = ns.List.Drop(content)
        drop:SetWidth(DROP_W)
        drop:HookScript("OnEnter", tip)
        drop:HookScript("OnLeave", HideTip)
        -- (out of use it still shows its tip, which says why)
        if drop.SetMotionScriptsWhileDisabled then drop:SetMotionScriptsWhileDisabled(true) end
        drop:SetupMenu(fill)
        local over = CreateFrame("Frame", nil, content)
        over:SetAllPoints(label)
        over:EnableMouse(true)
        over:SetScript("OnEnter", tip)
        over:SetScript("OnLeave", HideTip)
        label.over = over
        stack[#stack + 1] = { frame = label, drop = drop, h = ROW_H, shown = shown, kind = "drop" }
        labels[#labels + 1] = label
        return label, drop
    end
    local function Plain(tip)
        return function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end
    local function Pad() return (F.PadInUse()) == true end
    -- Opening direction tooltip: what it is, and with the mouse, what the mouse does on the flyout.
    local function OpensTip(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(TEXT.opensTip, 1, 1, 1, 1, true)
        if not Pad() then GameTooltip:AddLine(TEXT.opensNote .. I.GripMark(), 1, 1, 1, true) end
        GameTooltip:AddLine(TEXT.defaultAt:format(TEXT.wayAt), AT_GRAY, AT_GRAY, AT_GRAY, true)
        GameTooltip:Show()
    end
    local function PadTip(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(TEXT.padTip, 1, 1, 1, 1, true)
        local faces = ns.Arrange and ns.Arrange.TEXT and ns.Arrange.TEXT.faces
        if faces then GameTooltip:AddLine(TEXT.defaultPad:format(faces), AT_GRAY, AT_GRAY, AT_GRAY, true) end
        GameTooltip:Show()
    end
    advanced.sets, advanced.labels, advanced.mod = {}, {}, false
    -- `shown`: there only while it says so (Lay)
    local function Set(key, shown)
        local spec = SPEC[key]
        advanced.labels[key], advanced.sets[key] = Row(spec.words, FillSet(spec), function(self) SetTip(self, spec) end,
            shown)
    end
    -- Its icons take keys, or a controller (whose buttons pick them) is the input in use: the rows of its icons' keys
    -- are there only then.
    local function Keyed()
        return target ~= nil and not I.PinnedNow() and (F.Bind(target) or F.PadInUse() == true)
    end

    -- The parts stand in the order of the General page's. First how it opens: its style, off the bars of gamepad mode
    -- (there it opens around its button as those bars say), and the way it opens while it is no ring. (A setting of a
    -- mode not in use is not shown, nor a heading with no row under it.)
    local function Ringed()
        local unit = target and F.UnitOf(target)
        if unit then return unit.radial == true end
        return target ~= nil and F.Style(target) ~= "standard"
    end
    advanced.Ringed = Ringed
    local function Styled()
        local unit = target and F.UnitOf(target)
        return target ~= nil and not target.kindId and not (unit and unit.pad)
    end
    advanced.styleHead = Head(ns.Arrange.TEXT.styleHead)
    stack[#stack].shown = function() return Styled() or not Ringed() end
    Set("style", Styled)
    -- what letting go of its key does: a ring of a Radial style only (the gamepad bars' dials pick by the pad), whose
    -- key opens it
    Set("ringShut", function()
        if target == nil or target.kindId or F.KeyAction(target) ~= "open" or F.HelpHarm(target) then return false end
        local unit = F.UnitOf(target)
        if unit then return unit.circle ~= nil end
        return F.Style(target) ~= "standard"
    end)
    advanced.opensLabel, advanced.opens = Row(TEXT.opens, FillShapes, OpensTip, function() return not Ringed() end)

    -- Its bar button, a row for each thing done to it and what that does: its keybind (F.KeyShown), a click of the
    -- left, the right and the middle mouse button (F.Click), each alone or with the key "Modifier" picks held, and the
    -- mouse wheel (F.Wheel).
    advanced.clicksHead = Head(TEXT.clicksHead)
    advanced.modifierLabel, advanced.modifier = Row(TEXT.modifier, function(_, root)
        for _, choice in ipairs(ModChoices(target)) do
            root:CreateRadio(choice[2], function(mod) return advanced.mod == mod end, function(mod)
                advanced.mod = mod
                advanced.modifier:GenerateMenu()
                I.Lay()
            end, choice[1])
        end
    end, Plain(TEXT.modifierTip))
    advanced.buttonHead = Head(TEXT.buttonHead)
    for m = 0, #F.MODS do
        local mod = F.MODS[m] or false
        local function Picked() return advanced.mod == mod end
        for _, base in ipairs({ "keyShown", "clickLeft", "clickRight", "clickMiddle" }) do
            Set(F.ModKey(base, F.MODS[m]), Picked)
        end
    end
    Set("wheel")
    -- in red, what those leave undone (I.ClicksWarn)
    advanced.warn = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    advanced.warn:SetWidth(CONTENT_W)
    advanced.warn:SetJustifyH("LEFT")
    advanced.warn:SetTextColor(RED_R, RED_G, RED_B)
    stack[#stack + 1] = { frame = advanced.warn, h = 0, kind = "note",
        shown = function() return (advanced.warn:GetText() or "") ~= "" end }
    advanced.warnPart = stack[#stack]
    -- an ability inside it: what a pick of one does, by its key and by each mouse button, alone or with the key
    -- "Modifier" picks held (F.Inner; a key has none with one held)
    advanced.innerHead = Head(TEXT.innerHead)
    for m = 0, #F.MODS do
        local mod = F.MODS[m] or false
        local function Picked() return advanced.mod == mod end
        for _, key in ipairs(F.INNER_KEYS) do
            if not mod then
                Set(key, Picked)
            elseif F.INNER_HELD[key] then
                Set(key .. mod, Picked)
            end
        end
    end
    -- With all its buffs up, the one ending first: a part of casting in turn.
    local soonest = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
    soonest:SetSize(ORDER_BOX, ORDER_BOX)
    local soonestText = soonest.Text or soonest.text
    if not soonestText then
        soonestText = soonest:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        soonestText:SetPoint("LEFT", soonest, "RIGHT", 2, 0)
    end
    if soonestText.SetFontObject then soonestText:SetFontObject("GameFontHighlightSmall") end
    soonestText:SetText(TEXT.soonest)
    soonest.label = soonestText
    soonest:SetScript("OnClick", function(self)
        if target then Warned(F.SetSoonest(target, self:GetChecked() and true or false)) end
        self:SetChecked(F.Soonest(target))
    end)
    soonest:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(TEXT.soonest)
        GameTooltip:AddLine(TEXT.soonestTip, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    soonest:SetScript("OnLeave", HideTip)
    -- usable or grayed, its words with it
    function advanced.Usable(box, on)
        box:SetEnabled(on)
        if box.label then box.label:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.5) end
    end
    advanced.soonest = soonest
    -- there only while its key casts its icons in turn (Keybind action), which it is a part of
    stack[#stack + 1] = { frame = soonest, h = ROW_H, kind = "check",
        shown = function() return target ~= nil and F.InOrder(target) end }
    -- Help a friend, harm an enemy: the game's own box, grayed unless the flyout holds exactly a helpful spell and a
    -- harmful one, and while its key casts its icons in turn (the two never stand at once); its tip says which.
    local helpHarm = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
    helpHarm:SetSize(ORDER_BOX, ORDER_BOX)
    local helpHarmText = helpHarm.Text or helpHarm.text
    if not helpHarmText then
        helpHarmText = helpHarm:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        helpHarmText:SetPoint("LEFT", helpHarm, "RIGHT", 2, 0)
    end
    if helpHarmText.SetFontObject then helpHarmText:SetFontObject("GameFontHighlightSmall") end
    helpHarmText:SetText(TEXT.helpHarm)
    helpHarm.label = helpHarmText
    helpHarm:SetScript("OnClick", function(self)
        if target then Warned(F.SetHelpHarm(target, self:GetChecked() and true or false)) end
        advanced.KeyBoxes()
    end)
    -- (a box put out of use still shows its tip, which says why it is out of use)
    if helpHarm.SetMotionScriptsWhileDisabled then helpHarm:SetMotionScriptsWhileDisabled(true) end
    helpHarm:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(TEXT.helpHarm)
        GameTooltip:AddLine(TEXT.helpHarmTip, 1, 1, 1, true)
        if target and target.order == true then
            GameTooltip:AddLine(TEXT.helpHarmNot, 1, 0.125, 0.125, true)
        elseif target and not F.HelpHarmSpells(target) then
            GameTooltip:AddLine(TEXT.helpHarmNeeds, 1, 0.125, 0.125, true)
        end
        GameTooltip:Show()
    end)
    helpHarm:SetScript("OnLeave", HideTip)
    advanced.helpHarm = helpHarm
    stack[#stack + 1] = { frame = helpHarm, h = ROW_H, kind = "check" }
    -- the boxes of what its key does, as the flyout stands: its key pressed again is nothing to one whose key casts
    function advanced.KeyBoxes()
        soonest:SetChecked(F.Soonest(target))
        advanced.Usable(soonest, F.InOrder(target))
        helpHarm:SetChecked(F.HelpHarm(target))
        -- (ticked, it can always be unticked: one that no longer holds its two spells is put right that way too)
        -- (in turn by its own word only: ticked, it stands over in-turn set for every flyout)
        advanced.Usable(helpHarm, target ~= nil and target.order ~= true
            and (F.HelpHarmSpells(target) ~= nil or F.HelpHarm(target)))
        advanced.sets.twice:SetEnabled(not (target and (F.KeyAction(target) ~= "open" or F.HelpHarm(target))))
        -- what its keybind does: not while help or harm (a box of its own) has its key
        advanced.sets.keyShown:SetEnabled(target ~= nil and not F.HelpHarm(target))
        -- (its key pressed again has a reason of its own to be out of use, above)
        for key in pairs(I.PIN_OVER) do
            if I.PinnedNow() then
                advanced.sets[key]:SetEnabled(false)
            elseif key ~= "twice" then
                advanced.sets[key]:SetEnabled(true)
            end
        end
        -- the mouse wheel changes the one its button shows: for a flyout whose button shows the last one used
        advanced.sets.wheel:SetEnabled(target ~= nil and F.ShowsLast(target) and not F.KeyCasts(target))
        -- a ring's look is its background's
        advanced.sets.ring:SetEnabled(target ~= nil and F.Back(target))
    end

    -- its size and background, then how it looks: a ring's look while it is one, and what marks its button
    advanced.looksHead = Head(TEXT.looksHead)
    Set("size")
    Set("countSize")
    Set("back")
    Set("ring", function() return target ~= nil and not target.kindId and Ringed() end)
    Set("ringRim", function() return target ~= nil and not target.kindId and Ringed() end)
    -- how far out its icons stand: a ring of its style
    Set("spread", function()
        if target == nil or target.kindId then return false end
        local unit = F.UnitOf(target)
        if unit then return unit.circle ~= nil end
        return F.Style(target) ~= "standard"
    end)
    -- its center icon: a ring of its style whose middle is not its bar button
    Set("hub", function()
        if target == nil or target.kindId then return false end
        local unit = F.UnitOf(target)
        local circled = (unit and unit.circle ~= nil) or (not unit and F.Style(target) ~= "standard")
        return circled and not F.HubIsButton(target)
    end)
    -- what marks its button (the arrow, or a ring's dots), and where a ring's dots stand
    Set("indicator", function() return target ~= nil and not target.kindId end)
    Set("ringMark", function() return target ~= nil and not target.kindId and Ringed() end)

    -- its icons: ranks, items of none, keys on them, and a controller's cross
    advanced.iconsHead = Head(TEXT.iconsHead)
    -- (one that fills itself has neither: its order and what it leaves out are its kind's)
    local function ByHand() return target ~= nil and not target.auto end
    -- (only where the client's spells have ranks)
    Set("ranks", function() return ByHand() and F.HasRanks() end)
    Set("hide", ByHand)
    Set("hideSpells", ByHand)
    Set("conjure", ByHand)
    Set("lock", ByHand)
    Set("bind")
    Set("keys", Keyed)
    -- (only one that runs to the left is numbered either way)
    Set("fromLeft", function()
        local unit = target ~= nil and F.UnitOf(target)
        return unit and unit.way == "LEFT" and not unit.radial and not unit.circle and F.Bind(target)
    end)
    advanced.padLabel, advanced.pad = Row(TEXT.pad, FillFaces, PadTip, Pad)

    -- what opens it, then what shuts it
    advanced.closingHead = Head(TEXT.closingHead)
    Set("hover")
    Set("twice")
    Set("away")
    Set("other")
    Set("close")
    Set("keep")
    -- (a strip alone: not a ring, nor one around its button)
    Set("pin", function() return target ~= nil and not Ringed() end)
    -- in red under it, what it costs, while it is on
    advanced.pinWarn = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    advanced.pinWarn:SetWidth(CONTENT_W)
    advanced.pinWarn:SetJustifyH("LEFT")
    advanced.pinWarn:SetTextColor(RED_R, RED_G, RED_B)
    advanced.pinWarn:SetText(ns.Arrange.TEXT.pinWarnOwn)
    stack[#stack + 1] = { frame = advanced.pinWarn, h = 0, kind = "note", shown = I.PinnedNow }
    advanced.pinPart = stack[#stack]

    -- the tooltip: its drop down, what the pick does beside it, and for words of one's own the box for them under it
    advanced.head = Head(TEXT.tipHead)
    advanced.drop = ns.List.Drop(content)
    advanced.drop:SetWidth(TIP_DROP)
    advanced.drop:SetupMenu(function(_, root)
        local function IsOn(mode) return tipMode == mode end
        for _, mode in ipairs(TIP_MODES) do root:CreateRadio(TEXT.tipModes[mode], IsOn, TipMode, mode) end
    end)
    stack[#stack + 1] = { frame = advanced.drop, h = ROW_H, kind = "drop" }
    -- (its hints, under the tooltip's own drop down: shown or not for this flyout)
    Set("hints")
    advanced.note = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    advanced.note:SetPoint("LEFT", advanced.drop, "RIGHT", ADV_GAP * 2, 0)
    advanced.note:SetWidth(CONTENT_W - TIP_DROP - ADV_GAP * 2)
    advanced.note:SetJustifyH("LEFT")
    local made, scroll = pcall(CreateFrame, "ScrollFrame", nil, content, "InputScrollFrameTemplate")
    tipBox = made and scroll and scroll.EditBox or nil
    local boxH = SEARCH_H
    if tipBox then
        -- its border lies 5 outside it
        scroll:SetSize(CONTENT_W - 10, TIP_BOX_H)
        tipBox:SetWidth(CONTENT_W - 28)
        if tipBox.Instructions then
            tipBox.Instructions:SetWidth(CONTENT_W - 28)
            tipBox.Instructions:SetText(TEXT.tipNotes.text)
        end
        boxH = TIP_BOX_H
    else
        tipBox = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
        tipBox:SetSize(CONTENT_W - 10, SEARCH_H)
        scroll = tipBox
    end
    -- the box as a whole (the game's has a frame of its own around it), there for words of one's own alone
    advanced.box = scroll
    tipBox:SetAutoFocus(false)
    tipBox:SetMaxLetters(F.TIP_LETTERS)
    stack[#stack + 1] = { frame = scroll, x = 5, down = 5, h = boxH + 16, kind = "box",
        shown = function() return tipMode == "text" end }

    -- the keys: the flyout's icons in a row, each in the game's own icon button with its key in the corner, as a
    -- bar button has its; beside the heading, what is waited for
    advanced.keysHead = Head(TEXT.keysHead, KEYS_DOWN + KEY_SLOT + KEY_UNDER)
    advanced.keysPart = stack[#stack]
    advanced.keysPart.shown = Keyed
    advanced.Keyed = Keyed
    advanced.keysWait = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    advanced.keysWait:SetPoint("LEFT", advanced.keysHead, "RIGHT", ADV_GAP * 2, 0)
    advanced.keysWait:SetWidth(CONTENT_W - 100)
    advanced.keysWait:SetJustifyH("LEFT")
    advanced.keysWait:SetWordWrap(false)
    advanced.keys = {}
    advanced.KeysFill = KeysFill
    for i = 1, F.MAX do
        local button = CreateFrame("Button", nil, content, "SelectorButtonTemplate")
        button.i = i
        button:SetSize(KEY_SLOT, KEY_SLOT)
        local column, line = (i - 1) % KEYS_ROW, math.floor((i - 1) / KEYS_ROW)
        button:SetPoint("TOPLEFT", advanced.keysHead, "BOTTOMLEFT", KEY_IN + column * (KEY_SLOT + KEY_GAP),
            -KEYS_DOWN - line * (KEY_SLOT + KEY_GAP))
        if not button.SetIconTexture then
            button.art = button:CreateTexture(nil, "ARTWORK")
            button.art:SetAllPoints()
        end
        button.key = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
        button.key:SetPoint("TOPRIGHT", -1, -2)
        button.key:SetWidth(KEY_SLOT - 2)
        button.key:SetJustifyH("RIGHT")
        button.key:SetWordWrap(false)
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        button:SetScript("OnClick", KeyClick)
        -- while it waits, a mouse button other than the left and the right pressed on it is the key
        button:SetScript("OnMouseDown", function(self, pressed)
            if ns.Keys then ns.Keys.Mouse(self, pressed) end
        end)
        button:SetScript("OnEnter", KeyTip)
        button:SetScript("OnLeave", HideTip)
        -- (out of use it still shows its tip, which says why)
        if button.SetMotionScriptsWhileDisabled then button:SetMotionScriptsWhileDisabled(true) end
        advanced.keys[i] = button
    end

    -- Your Flyouts: where it is listed, Default (where what it holds puts it) first, and its deletion. Not for a
    -- kind of the player's own that fills itself, nor for one of the flyouts of that kind.
    local function Listed() return target ~= nil and not target.kindId and not target.auto end
    local P = ns.Profiles
    local function ScopeName(key)
        if key == "class" then return P.Class() or key end
        if key == "char" then return P.Me() and P.Me().name or key end
        return TEXT.general
    end
    local function PickScope(key)
        if not target then return end
        P.SetScope(target, key ~= F.DEFAULT and key or nil)
        if ns.LibraryUI and ns.LibraryUI.Refresh then ns.LibraryUI.Refresh() end
        advanced.scope:GenerateMenu()
    end
    advanced.listHead = Head(TEXT.listHead)
    stack[#stack].shown = Listed
    advanced.listLabel, advanced.scope = Row(TEXT.listed, function(_, root)
        if not target then return end
        local by = P.ScopeBy(target)
        local function IsOn(key)
            local picked = target.scope
            if key == F.DEFAULT then return picked == nil or picked == by end
            return picked == key
        end
        root:CreateRadio(TEXT.default:format(ScopeName(by)), IsOn, PickScope, F.DEFAULT)
        for _, key in ipairs({ "general", "class", "char" }) do
            if key ~= by then root:CreateRadio(ScopeName(key), IsOn, PickScope, key) end
        end
    end, Plain(TEXT.listedTip), Listed)
    advanced.delete = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    advanced.delete:SetText(TEXT.delete)
    advanced.delete:SetSize(math.max(90, (advanced.delete:GetTextWidth() or 0) + 30), 22)
    advanced.delete:SetScript("OnClick", function()
        local flyout = target
        if not flyout then return end
        -- asked first in the window Your Flyouts asks with, unless the player said not to (Options/Library.lua)
        ns.LibraryUI.AskDelete(flyout, function()
            if popup and popup:IsShown() and target == flyout then
                picks.was = nil
                popup:Hide()
            end
        end)
    end)
    advanced.delete:SetScript("OnEnter", Plain(TEXT.deleteTip))
    advanced.delete:SetScript("OnLeave", HideTip)
    stack[#stack + 1] = { frame = advanced.delete, h = ROW_H + 4, down = 2, kind = "button", shown = Listed }

    advanced.sample = ns.Arrange.SampleBuild(content)
    -- every drop down past the longest words
    local widest = 0
    for _, label in ipairs(labels) do widest = math.max(widest, label:GetStringWidth() or 0) end
    advanced.dropX = widest + LABEL_GAP
    -- The default action includes its name in parentheses. Give those choices the rest of their row.
    for key, drop in pairs(advanced.sets) do
        if key == "keyShown" or F.CLICK_KEYS[key] or F.MOD_OF[key] or key == "wheel" then
            drop:SetWidth(CONTENT_W - advanced.dropX)
        end
    end
    advanced.stack = stack
end

local function Build()
    if popup then return end
    popup = CreateFrame("Frame", NAME, UIParent, "IconSelectorPopupFrameTemplate")
    popup:Hide()
    popup:SetFrameStrata("HIGH")
    popup:SetToplevel(true)
    popup:ClearAllPoints()
    popup:SetPoint("CENTER", UIParent, "CENTER")
    -- the game's list as large as Forever's window has it (a client of the classic kind gives it no size)
    if popup.IconSelector and popup.IconSelector.SetSize then popup.IconSelector:SetSize(GRID_W, GRID_H) end
    popup:EnableMouse(true)
    popup:SetMovable(true)
    popup:SetClampedToScreen(true)
    popup:RegisterForDrag("LeftButton")
    popup:SetScript("OnDragStart", popup.StartMoving)
    popup:SetScript("OnDragStop", popup.StopMovingOrSizing)
    popup.Update, popup.OkayButton_OnClick = Update, Confirm
    -- at a change of the cursor the side that is up is laid again, not the game's icon parts over it
    popup.UpdateStateFromCursorType = function() Side(side or 1) end
    -- (a client of the classic kind shows the game's parts at a cursor change in the window's OnEvent itself: that
    -- word comes here, the rest go to the game's)
    popup:SetScript("OnEvent", function(self, event, ...)
        if event == "CURSOR_CHANGED" then return self:UpdateStateFromCursorType() end
        return IconSelectorPopupFrameTemplateMixin.OnEvent(self, event, ...)
    end)
    -- An ability carried and let go on the window gives its icon (the game's own doing, which takes it off the
    -- cursor): a picture picked, as one clicked in the game's list is.
    local take = IconSelectorPopupFrameTemplateMixin.SetIconFromMouse
    if take then
        popup.SetIconFromMouse = function(self)
            local carried = GetCursorInfo()
            take(self)
            if carried and not GetCursorInfo() and target then
                pending, chose = nil, "picture"
                if own.any then Marks() end
            end
        end
    end
    popup:SetScript("OnShow", OnShow)
    popup:SetScript("OnHide", OnHide)
    -- The window's name box holds the flyout's name, as it holds a macro's in the game's own use of
    -- this window: sixteen letters, written on the bar button. A flyout needs none, so Okay stays lit
    -- with the box empty (the game's own handler would put it out).
    local box = popup.BorderBox.IconSelectorEditBox
    popup.BorderBox.EditBoxHeaderText:SetText(TEXT.name)
    box:SetMaxLetters(F.NAME_LETTERS)
    box:SetScript("OnTextChanged", function() popup.BorderBox.OkayButton:Enable() end)
    box:SetScript("OnEnterPressed", function() popup:OkayButton_OnClick() end)
    box:SetScript("OnEscapePressed", function() popup:CancelButton_OnClick() end)
    search = SearchBox()
    own = BuildRow()
    -- one line over the choices: none of them shows while its keybind casts
    own.casts = popup.BorderBox:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    own.casts:SetPoint("TOPLEFT", popup, "TOPLEFT", ADV_X, -CASTS_Y)
    own.casts:SetWidth(CASTS_W)
    own.casts:SetJustifyH("LEFT")
    own.casts:SetWordWrap(false)
    own.casts:SetTextColor(RED_R, RED_G, RED_B)
    own.casts:SetText(TEXT.nextShown)
    -- and a way back to the button's own
    reset = CreateFrame("Button", nil, popup.BorderBox, "UIPanelButtonTemplate")
    reset:SetText(TEXT.reset)
    reset:SetScript("OnClick", Reset)
    reset:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(TEXT.resetTip, 1, 1, 1, 1, true)
        -- with the default on, the flyout shows the last one used again
        if target and not target.kindId and F.ShowLast() then GameTooltip:AddLine(TEXT.resetLast, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    reset:SetScript("OnLeave", HideTip)
    -- the tabs, down the window's right side as down the spellbook's
    tabs = {}
    for i, spec in ipairs({ { TEXT.tabIcon }, { TEXT.tabAdvanced, COG } }) do
        local template = I.TabTemplate()
        local made, tab = pcall(CreateFrame, "CheckButton", nil, popup, template)
        if not made or not tab then
            template, tab = nil, CreateFrame("CheckButton", nil, popup)
            tab:SetSize(32, 32)
        end
        tab.tabTemplate = template
        if i == 1 then
            tab:SetPoint("TOPLEFT", popup, "TOPRIGHT", TAB_X, TAB_Y)
        else
            tab:SetPoint("TOPLEFT", tabs[i - 1], "BOTTOMLEFT", 0, -TAB_GAP)
        end
        tab.art = tab.Icon
        if not tab.art then
            tab.art = tab:CreateTexture(nil, "ARTWORK")
            tab.art:SetAllPoints()
        end
        tab.art:SetTexture(spec[2])
        -- the game's tab shows this as its tooltip
        tab.tooltip = spec[1]
        if template == I.CLASSIC_TAB then
            -- (its own click turns the spellbook's pages: here a click turns the window's side alone; and it is made
            -- hidden)
            tab:SetScript("OnClick", function() Side(i) end)
            tab:Show()
        else
            tab:HookScript("OnClick", function() Side(i) end)
        end
        tabs[i] = tab
    end
    -- Advanced side: a red line over it says it is this flyout's own and where the defaults are;
    -- then the parts, in a scrolling column.
    advanced = CreateFrame("Frame", nil, popup.BorderBox)
    advanced:SetPoint("TOPLEFT", popup, "TOPLEFT", ADV_X, -ADV_Y)
    advanced:SetSize(TIP_W, GRID_H)
    advanced:Hide()
    advanced.only = advanced:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    advanced.only:SetPoint("TOPLEFT", advanced, "TOPLEFT", 0, -TOP_H)
    advanced.only:SetWidth(TIP_W)
    advanced.only:SetJustifyH("LEFT")
    advanced.only:SetTextColor(RED_R, RED_G, RED_B)
    advanced.only:SetText(TEXT.only)
    advanced.view = CreateFrame("Frame", nil, advanced)
    advanced.view:SetPoint("TOPLEFT", advanced.only, "BOTTOMLEFT", 0, -ADV_GAP)
    advanced.view:SetPoint("BOTTOMRIGHT", advanced, "BOTTOMRIGHT")
    advanced.content = ns.OptionsScroller(advanced.view)
    BuildParts(advanced.content)
    I.BuildTop()
    advanced.Fill = Parts
    I.popup, I.own, I.reset, I.search = popup, own, reset, search
    I.tabs, I.advanced, I.tipBox = tabs, advanced, tipBox
end

-- The icon window for a kind of the player's own that fills itself, from its right-click on the settings
-- page: its name and its icon, as a flyout's are set from its bar button.
function I.OpenKind(kind)
    if not (kind and kind.own) then return end
    I.Open({ kindId = kind.id, auto = kind.id, icon = kind.icon, name = kind.name, entries = {} })
end

-- the icon window for one flyout
-- In a fight too: the window is no frame the game guards, and what it sets is drawn (the picture, the name) or
-- kept (the tooltip, the last one used). One of the flyout's own icons chosen for the button shows at once and is
-- put on the button itself when the fight is over (F.Lead).
-- `asked`: { over = true } for the window over the game's gamepad Edit Action Bar, whose dim stays behind it (the
-- game's dialog stands at HIGH); `closed`, a call made once the window goes (the flyout editor comes back with it).
function I.Open(flyout, asked)
    if not flyout then return end
    Build()
    popup:Hide()
    target, how = flyout, asked
    F.SetBare("window", not flyout.kindId and flyout or nil)
    popup:SetFrameStrata(asked and asked.over and "FULLSCREEN_DIALOG" or "HIGH")
    popup:Show()
end

-- the flyout the window is open for, if it is up
function I.Target() return popup and popup:IsShown() and target or nil end

-- Gray hint at the foot of a flyout bar button's tooltip: right-click, or RB in Edit Flyout.
-- Added after the game fills the tooltip, on any bar; in a fight the mouse hint only; none with hints off.
do
    local HINT = {
        mouse = "Right-click to change what this button shows.",
        -- with another mouse button opening its window (F.Click): that one's name first
        click = "%s to change what this button shows.",
        pad = "In Edit Flyout, RB changes what this button shows.",
        off = "Turn hints off with \"Show hints in tooltips\" in /ff.",
    }
    I.HINT = HINT
    local GRAY = 0.6
    local function Hint(tip)
        local owner = tip:GetOwner()
        local name = owner and owner.GetName and owner:GetName()
        if type(name) ~= "string" then return end
        local flyout, unit = F.At(name)
        if not flyout then return end
        -- Words of the player's own for this button (F.Tip, from the window's Advanced side) are its tooltip,
        -- under the flyout's name where it has one. Else a button showing the last one used (F.ShowLast) has
        -- that one's tooltip. In a fight too.
        local mode, title = F.TipMode(flyout), flyout.name
        if type(title) ~= "string" or title == "" then title = nil end
        local last = mode == "ability" and unit and F.LastEntry(unit)
        -- A flyout that cannot be used as it stands (help or harm without its two spells: its button is red and its
        -- key casts nothing, Core/Order.lua) says why in red, last of its tooltip's own lines and whatever the tooltip.
        local broken = F.HelpHarmDead ~= nil and F.HelpHarmDead(flyout) and F.HELP_HARM_BROKEN or nil
        if mode == "name" then
            -- the name alone: the flyout's, else the name of the ability its button shows
            local shown = (unit and F.LastEntry(unit)) or flyout.main or flyout.entries[1]
            local named = title or (shown and F.Name(shown)) or nil
            if type(named) ~= "string" or named == "" then named = nil end
            if named then
                tip:SetText(named)
            elseif broken then
                tip:SetText(broken, 1, 0.125, 0.125, 1, true)
                broken = nil
            else
                return tip:Hide()
            end
        elseif mode == "text" then
            if title then
                tip:SetText(title)
                tip:AddLine(F.Tip(flyout), 1, 1, 1, true)
            else
                tip:SetText(F.Tip(flyout), 1, 1, 1, 1, true)
            end
        elseif last then
            F.FillTip(tip, last, flyout)
        end
        local said = broken ~= nil or mode == "name"
        if broken then tip:AddLine(broken, 1, 0.125, 0.125, true) end
        -- the mouse's way is open in a fight too; the pad's (Edit Flyout) is out of one only
        local pad = F.PadInUse()
        if not F.HintsOn(flyout) or (pad and InCombatLockdown()) then
            if mode ~= "ability" or last or said then tip:Show() end
            return
        end
        -- the mouse button that opens its window; with none set to, there is nothing for the mouse to be told
        local words = HINT.mouse
        local named, key = I.WinClick(flyout)
        if named and key ~= "clickRight" then words = HINT.click:format(named) end
        if not pad and not named then
            if mode ~= "ability" or last or said then tip:Show() end
            return
        end
        tip:AddLine(pad and HINT.pad or words, GRAY, GRAY, GRAY, true)
        tip:AddLine(HINT.off, GRAY, GRAY, GRAY, true)
        tip:Show()
    end
    -- Listened to once in a session, and what it runs is the copy of the addon loaded last: the test
    -- client loads the addon again at each login of one session, and the listeners stay.
    local first = FallensFlyouts_TooltipHint == nil
    FallensFlyouts_TooltipHint = Hint
    if first and GameTooltip and GameTooltip.SetAction then
        hooksecurefunc(GameTooltip, "SetAction", function(tip)
            xpcall(FallensFlyouts_TooltipHint, geterrorhandler(), tip)
        end)
    end
end
