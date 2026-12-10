local _, ns = ...
-- luacheck: read globals UIParent CreateFrame InCombatLockdown issecretvalue Enum
-- luacheck: read globals IconSelectorPopupFrameTemplateMixin IconSelectorPopupFrameIconFilterTypes
-- luacheck: read globals InputUtil SmartNavigation
-- luacheck: read globals IconDataProviderMixin IconDataProviderExtraType CreateAndInitFromMixin GenerateClosure
-- luacheck: read globals C_SpellBook C_Spell C_Item C_Container GetNumMacros GetMacroInfo NUM_BAG_SLOTS GameTooltip
-- luacheck: read globals hooksecurefunc geterrorhandler GetCursorInfo C_Timer
-- luacheck: globals FallensFlyouts_TooltipHint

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
    resetLast = "It shows the last used ability again: \"Show the last used ability on its button\" is on.",
    tabIcon = "Icon and name",
    tabAdvanced = "Advanced settings",
    tipHead = "Tooltip",
    tipModes = { ability = "The ability on the button", name = "Name only", text = "Text of your own" },
    tipNotes = {
        ability = "The bar button shows the tooltip of the ability on it.",
        name = "The bar button shows only this flyout's name, as a macro with just an icon does. With no name it "
            .. "shows nothing.",
        text = "The bar button shows what you write here, under the flyout's name if it has one.",
    },
    tipPrompt = "Tooltip text",
    -- the Advanced side's parts for this flyout alone
    default = "Default (%s)",
    opensHead = "Opens",
    opens = "Direction:",
    opensNote = "Or drag the icon that shows past the end of the open flyout.",
    opensTip = "Which way this flyout opens from its button: straight out from a side, or lying along it. A way "
        .. "that would run off the screen cannot be picked.",
    -- His ask (2026-12-09): a flyout "more akin to a castsequence", its key pressed again and again going through
    -- its buffs and passing over those the target has; this flyout's alone (Core/Order.lua)
    order = "Its key casts its icons in turn",
    orderTip = "Each press of this flyout's key casts its next icon instead of opening it, as /castsequence does. "
        .. "Out of combat it skips any buff the target already has (or you have, with no friendly target). A click "
        .. "on its button still opens the flyout.",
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
    padHead = "Controller",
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
local ADV_X, ADV_Y, ADV_GAP, TIP_W, TIP_H = 24, 79, 8, 470, 90
-- what the tooltip can be, in the order its drop down lists them, and the drop down's width
local TIP_MODES, TIP_DROP = { "ability", "name", "text" }, 220
-- The Advanced side's parts for this flyout alone, under the tooltip's part with its box: where each heading
-- stands, from a heading down to its row's words, the width of a row's drop down; an icon of the keys' row,
-- the room between two and from the heading down to them
local OPENS_Y, KEYS_Y, PAD_Y, PART_GAP, PART_DROP = 200, 270, 332, 15, 240
-- the words under the row of the way it opens: how far under its heading
local NOTE_DOWN = 50
local KEY_SLOT, KEY_GAP, KEYS_DOWN = 32, 6, 8
-- the box for whether its key casts its icons in turn
local ORDER_BOX = 26
-- the shapes a flyout can take, by their names in the turn's own list (UI/Turn.lua), a side's four together; and
-- a controller's crosses: "rule" stands for no word of the flyout's own
local SHAPES = { "UPUP", "UPLEFT", "UPRIGHT", "UPRIGHTmid", "RIGHTRIGHT", "RIGHTUP", "RIGHTDOWN", "RIGHTDOWNmid",
    "DOWNDOWN", "DOWNLEFT", "DOWNRIGHT", "DOWNRIGHTmid", "LEFTLEFT", "LEFTUP", "LEFTDOWN", "LEFTDOWNmid" }
local FACES = { "rule", "dpad", "face" }

-- the "?" icon, as for a macro: the ability's own icon
local QUESTION = 134400

local popup, target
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
-- key casts its icons in turn (nil while its box is not clicked); `keys`, its icons' keys as they were when the
-- window came up, put back at Cancel.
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

-- The game's icon list, narrowed to a search while one is typed.
local Provider = {}
Provider.__index = Provider

local function NewProvider()
    local self = setmetatable({}, Provider)
    self.base = CreateAndInitFromMixin(IconDataProviderMixin, IconDataProviderExtraType.Spellbook)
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

function Provider:GetIndexOfIcon(icon)
    if not self.found then return self.base:GetIndexOfIcon(icon) end
    for i, other in ipairs(self.found) do
        if other == icon then return i end
    end
end

function Provider:SetIconTypes(types)
    self.base:SetIconTypes(types)
    self.files = nil
    self:Search(self.text)
end

function Provider:Release() self.base:Release() end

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

-- The last one used is one of the choices of what the bar button shows, the first of the row, and the flyout's
-- own icons are the others: one place says it for this flyout. The default for all flyouts stays the setting.
-- His words and snip of the row (2026-12-03): "i feel like first choice here should be \"Last used spell\" and
-- it should be separated from the rest of the first row items a bit to indicate it's special", "like we already
-- offer that setting generally. but good on individual basis too yes?", "but how to prevent it from being
-- confusing then".
-- Whether the button shows the last one used, as the window stands: by what is picked in it, else by this
-- flyout's own word on it, else by the default for all flyouts, the setting.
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
    local list = popup.IconSelector
    if list.ClearAllPoints and list.SetPoint and list.SetHeight then
        local down = any and ROW or 0
        list:ClearAllPoints()
        list:SetPoint("TOPLEFT", popup, "TOPLEFT", GRID_X, -(GRID_Y + down))
        list:SetHeight(GRID_H - down)
    end
end

-- One side of the window is up: the icons (1), as the window always was, or Advanced (2). The name box, the
-- icon picked and Okay and Cancel are the window's own on both.
-- A player's ask, passed on by him (2026-11-30): "when hovering over the initial button on the flyout, it's
-- showing the tooltip for whatever was there before turned into a flyout. You already allow changing the icon
-- & button text, can you have it so you can also set the shown tooltip text". His own, of the window: "maybe
-- have tabs on the side, and have an \"Advanced settings\" cogwheel tab", "for things like tooltip info".
-- The game's window shows its list, its words over it and its kinds again at every change of the cursor (its
-- UpdateStateFromCursorType, run on CURSOR_CHANGED), or a drop area in their place while an item or a spell is
-- carried: on the icons' side they are as the game has them, on the Advanced side all of them stay away.
-- His snip (2026-11-30), the icons over the Advanced side: "why is main page showing in the advanced one? not
-- sure what initiated it".
local function Side(n)
    side = n
    local icons = n == 1
    for i, tab in ipairs(tabs) do tab:SetChecked(i == n) end
    IconSelectorPopupFrameTemplateMixin.UpdateStateFromCursorType(popup)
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
    advanced:SetShown(not icons)
    -- a key waited for on the Advanced side is waited for no more once the other side is up
    local K = ns.Keys
    local waiting = icons and K and K.Waiting()
    if waiting and waiting.flyout == target then K.Stop() end
end
I.Side = Side

-- What the bar button's tooltip is to be, picked on the Advanced side: the note says what that one does, and the
-- box for words of one's own shows for that one alone.
-- His words (2026-11-30): "but the advanced tootlip has no way to show nothing like a regular macro with just
-- icon selected does?"
local function TipMode(mode)
    tipMode = mode
    advanced.note:SetText(TEXT.tipNotes[mode])
    advanced.box:SetShown(mode == "text")
    advanced.drop:GenerateMenu()
end
I.TipMode = TipMode

-- The last one used on its button: a default every flyout goes by (the setting itself, on the settings page)
-- and this flyout's own choice over it, in this window.
-- His words (2026-11-30): "the advanced settings should also let one pick whether to show last used ability
-- from the flyout ... like we do in our settings menu (ofc they should be syncd). and allow picking whether true
-- for this specific flyout or all flyouts. aka allow an exception to be made for a specific flyout from its
-- advanced settings."
-- Of one drop down of Off, This flyout only and All flyouts for it (2026-11-30): "is this going to be too
-- confusing for users? i feel like we should have a general default for all flyouts, but then also be able to
-- override for individual flyouts. but be able to control the general flyout behavior from there too."
-- This flyout's own choice is made in the row of its icons (Marks). The default for all flyouts was set here
-- too, on the Advanced side, until 2026-12-06: the one thing in this window that was not this flyout's own, the
-- same setting as a box of the settings page under another name. His words then: "it seems arbitrary currently
-- whats in settings and whats in the advanced options of right click menu", and "it feels natural to me that one
-- would be able to edit all settings specific to the right-clicked flyout in the advanced settings". So the
-- Advanced side holds what is this flyout's own, all of it, and nothing that is every flyout's: its tooltip, the
-- way it opens, its icons' keys, and which of a controller's crosses picks its icons. The default stays the
-- settings page's.

-- THE WAY IT OPENS. The shapes are the turn's own (UI/Turn.lua: the grip on an open flyout, and Turn on the
-- settings page, step through the same). The one the bar would give it anyway is its default, and reads so.
-- Picked here, set at Okay.
local function Shape()
    return picks.shape or (target and ns.Turn and ns.Turn.Key(target)) or nil
end
local function PickShape(key)
    picks.shape = key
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
        if key == rule then words = TEXT.default:format(words) end
        local radio = root:CreateRadio(words, IsOn, PickShape, key)
        -- one that would run off the screen is not to be picked, as the grip passes it over
        if radio and radio.SetEnabled and not fits[key] and Shape() ~= key then radio:SetEnabled(false) end
    end
end

-- A CONTROLLER'S CROSS. Which of its two picks this flyout's icons: its own word on it, or none, and then it goes
-- by the settings' rule for its button ("Default", naming what that gives it now). Picked here, set at Okay.
local function Face()
    if picks.face then return picks.face end
    if not target or target.face == nil then return "rule" end
    return target.face and "face" or "dpad"
end
local function PickFace(key)
    picks.face = key
    advanced.pad:GenerateMenu()
end
local function FillFaces(_, root)
    local function IsOn(key) return Face() == key end
    for _, key in ipairs(FACES) do
        local words = TEXT.faces[key]
        if key == "rule" then
            words = TEXT.default:format(target and F.FaceRule(target) and TEXT.faces.face or TEXT.faces.dpad)
        end
        root:CreateRadio(words, IsOn, PickFace, key)
    end
end

-- ITS ICONS' KEYS. Each icon with its key written on it as on a bar button; a click and then a key, as on the
-- settings page (UI/Keys.lua, K.Listen), and the right button gives the icon its spot's key back. A key counts
-- from the moment it is pressed, as it does there; Cancel puts back the keys the window came up with, as the
-- game's Cancel does in its Quick Keybind Mode.
local function KeysFill()
    if not (advanced and advanced.keys) then return end
    local entries = target and not target.kindId and target.entries or {}
    local waiting = ns.Keys and ns.Keys.Waiting()
    local says = ""
    for i, button in ipairs(advanced.keys) do
        local entry = entries[i]
        button.entry = entry
        button:SetShown(entry ~= nil)
        if entry then
            Draw(button, F.Icon(entry))
            local key, pad = F.Picked(target, i)
            local listening = waiting ~= nil and waiting.flyout == target and waiting.i == i
            button.key:SetText(ns.Arrange.KeyName(key, pad))
            Mark(button, listening)
            if listening then says = ns.Arrange.TEXT.keysWait:format(F.Name(entry)) end
        end
    end
    advanced.keysWait:SetText(says)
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
    GameTooltip:Show()
end

-- The parts as the window stands, and what Okay and Cancel make of them.
-- A controller's part is there only while a controller is the input in use (F.PadInUse, what the icons' own key
-- labels go by). With the mouse in use it is not, and the row of the way it opens says how the mouse does it on the
-- flyout itself. His words (2026-12-06): "shouldn't we only show the controller part for ppl with detected
-- controller? and shouldnt we indicate, for those not using controller, that they can just drag by the edge icon
-- that appears beyond end of flyout to change orientation, somehow, succintly?"
-- It went first by whether the game had a controller to name (its support on, and a device of its own count).
-- On his client the game names one with none turned on: "i mean you're showing controller settings even when i
-- dont have a controller turned on".
local function Parts()
    advanced.opens:GenerateMenu()
    advanced.pad:GenerateMenu()
    advanced.opens:SetEnabled(target ~= nil and not target.kindId and F.UnitOf(target) ~= nil)
    local pad = (F.PadInUse()) == true
    advanced.opensNote:SetShown(not pad)
    advanced.padHead:SetShown(pad)
    advanced.padLabel:SetShown(pad)
    advanced.pad:SetShown(pad)
    KeysFill()
end
-- the input in use changed with the window up: the two follow, once the game's word of it has been taken in
do
    local changed = CreateFrame("Frame")
    pcall(changed.RegisterEvent, changed, "GAME_PAD_ACTIVE_CHANGED")
    changed:SetScript("OnEvent", function()
        C_Timer.After(0, function()
            if popup and popup:IsShown() and target and advanced then Parts() end
        end)
    end)
end
-- At Okay: what was picked is taken out of the window before it is put away, and set after (Set). The keys
-- pressed stay.
local function Taken()
    local shape, face, order = picks.shape, picks.face, picks.order
    picks.shape, picks.face, picks.keys, picks.order = nil, nil, nil, nil
    return shape, face, order
end
local function Set(flyout, shape, face, order)
    if order ~= nil and order ~= F.InOrder(flyout) then
        local ok, why = F.SetInOrder(flyout, order)
        if not ok and why then ns.Warn(why) end
    end
    if shape and ns.Turn and shape ~= ns.Turn.Key(flyout) then
        local ok, why = ns.Turn.Give(flyout, shape)
        if not ok and why then ns.Warn(why) end
    end
    if face then
        local on = nil
        if face ~= "rule" then on = face == "face" end
        if on ~= flyout.face then
            local ok, why = F.SetFace(flyout, on)
            if not ok and why then ns.Warn(why) end
        end
    end
end
-- the window put away with no Okay: the keys are as they were when it came up
local function Dropped(flyout)
    local kept = picks.keys
    picks.shape, picks.face, picks.keys, picks.order = nil, nil, nil, nil
    if not (kept and flyout) then return end
    local now, changed = F.Keys(flyout), false
    for i, was in ipairs(kept) do
        local is = now[i]
        if not is or is.entry ~= was.entry or is.key ~= was.key or is.pad ~= was.pad then changed = true end
    end
    if changed then F.SetKeys(flyout, kept) end
end
I.PickShape, I.PickFace, I.KeyClick = PickShape, PickFace, KeyClick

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

-- The game's template's own OnShow and OnHide, all but one line each. They count the game's icon windows
-- shown, in a variable of the template's file (IconSelectorPopupFramesShown, SharedUIPanelTemplates.lua), and
-- every bar button reads that count at the start of a drag (IsAnyIconSelectorPopupFrameShown, in its
-- OnDragStart). Counted by this window, the count was the addon's from then on, and in a fight the game
-- refused the pickup of every drag off a bar. His error (2026-11-23), dragging a flyout's bar button in a
-- fight: "[ADDON_ACTION_BLOCKED] AddOn 'FallensFlyouts' tried to call the protected function
-- 'PickupAction()'". This window is never counted: an ability dragged off a bar while it is open is picked
-- up as by any drag, where the game's own windows have it copied.
local function TemplateShow(self)
    self:RegisterEvent("CURSOR_CHANGED")
    self:RegisterEvent("GLOBAL_MOUSE_UP")
    self.BorderBox.SelectedIconArea.SelectedIconButton:SetIconSelector(self)
    self.BorderBox.IconSelectorEditBox:SetIconSelector(self)
    self:UpdateStateFromCursorType()
end
local function TemplateHide(self)
    self:UnregisterEvent("CURSOR_CHANGED")
    self:UnregisterEvent("GLOBAL_MOUSE_UP")
    if InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() then
        if self.iconSelectorFooter then self.iconSelectorFooter:HideAndDeactivateBindings() end
        SmartNavigation:LeaveFocusGroup()
        if self.oldButton then
            SmartNavigation:SelectButton(self.oldButton)
            self.oldButton = nil
        end
    end
end

local function OnShow(self)
    side = 1
    picks.shape, picks.face, picks.order = nil, nil, nil
    advanced.order:SetChecked(F.InOrder(target))
    picks.keys = target.kindId == nil and F.Keys(target) or nil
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
    TipMode(F.TipMode(target))
    Parts()
    Side(1)
end

local function OnHide(self)
    TemplateHide(self)
    if self.iconDataProvider then
        self.iconDataProvider:Release()
        self.iconDataProvider = nil
    end
    -- a key waited for on the Advanced side is waited for no more, and with no Okay the keys are as they were
    local K = ns.Keys
    local waiting = K and K.Waiting()
    if waiting and waiting.flyout == target then K.Stop() end
    Dropped(target)
    target, pending, chose = nil, nil, nil
end

-- Okay with nothing picked or typed changes nothing. The name in the box is the flyout's from then on.
-- One of the flyout's own, picked in the row, goes onto the bar button itself; an icon of the game's
-- list is drawn over the button's.
local function Okay(self)
    local flyout, icon, opened, picked, way = target, Chosen(), self.opened, pending, chose
    local name = self.BorderBox.IconSelectorEditBox:GetText()
    local words, mode = tipBox:GetText(), tipMode
    local shape, face, order = Taken()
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
    -- whether its key casts its icons in turn, the way it opens and a controller's cross, where another was picked
    Set(flyout, shape, face, order)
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

-- Back to the default: the button's own ability and icon, and no word of this flyout's own on the last one used,
-- so it goes by the default for all flyouts again.
local function Reset()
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
end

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

-- The Advanced side's parts for this flyout alone, under the tooltip's. Each has a heading that names it, in the
-- look of the tooltip's; a part of one row has the row's words ending in a colon and the game's drop down beside
-- them, the drop downs in one column (as he settled a row of this side, 2026-11-30: of two rows with no heading,
-- "these aren't clearly related to the same thing ... there's nothing indicating these are related").
local function BuildParts()
    local function Head(words, y)
        local head = advanced:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        head:SetPoint("TOPLEFT", advanced, "TOPLEFT", 0, -y)
        head:SetText(words)
        return head
    end
    local function Label(words, head)
        local label = advanced:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -PART_GAP)
        label:SetText(words)
        return label
    end
    local function Drop(label, column, fill, tip)
        local drop = CreateFrame("DropdownButton", nil, advanced, "WowStyle1DropdownTemplate")
        drop:SetPoint("LEFT", label, "LEFT", column, 0)
        drop:SetWidth(PART_DROP)
        drop:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        drop:HookScript("OnLeave", HideTip)
        drop:SetupMenu(fill)
        return drop
    end
    advanced.opensHead = Head(TEXT.opensHead, OPENS_Y)
    advanced.opensLabel = Label(TEXT.opens, advanced.opensHead)
    -- under the row, in the look of the tooltip part's own note: what the mouse does on the flyout itself
    advanced.opensNote = advanced:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    advanced.opensNote:SetPoint("TOPLEFT", advanced, "TOPLEFT", 0, -(OPENS_Y + NOTE_DOWN))
    advanced.opensNote:SetWidth(TIP_W)
    advanced.opensNote:SetJustifyH("LEFT")
    advanced.opensNote:SetWordWrap(false)
    advanced.opensNote:SetText(TEXT.opensNote)
    advanced.padHead = Head(TEXT.padHead, PAD_Y)
    advanced.padLabel = Label(TEXT.pad, advanced.padHead)
    -- one column for the two drop downs: past the longer of the two rows' words
    local column = math.max(advanced.opensLabel:GetStringWidth(), advanced.padLabel:GetStringWidth()) + ADV_GAP
    advanced.opens = Drop(advanced.opensLabel, column, FillShapes, TEXT.opensTip)
    advanced.pad = Drop(advanced.padLabel, column, FillFaces, TEXT.padTip)
    -- Whether its key casts its icons in turn, in place of opening it: the game's own box, on the Opens heading's line
    -- where the drop downs' column starts (the side has no room for a row of its own). Picked here, set at Okay.
    local order = CreateFrame("CheckButton", nil, advanced, "UICheckButtonTemplate")
    -- a little smaller than the template's 32, to stand clear of the drop down under it
    order:SetSize(ORDER_BOX, ORDER_BOX)
    order:SetPoint("LEFT", advanced.opensHead, "LEFT", column, 0)
    local orderText = order.Text or order.text
    if not orderText then
        orderText = order:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        orderText:SetPoint("LEFT", order, "RIGHT", 2, 0)
    end
    orderText:SetText(TEXT.order)
    order:SetScript("OnClick", function(self) picks.order = self:GetChecked() and true or false end)
    order:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(TEXT.order)
        GameTooltip:AddLine(TEXT.orderTip, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    order:SetScript("OnLeave", HideTip)
    advanced.order = order
    -- the keys: the flyout's icons in a row, each in the game's own icon button with its key in the corner, as a
    -- bar button has its; beside the heading, what is waited for
    advanced.keysHead = Head(TEXT.keysHead, KEYS_Y)
    advanced.keysWait = advanced:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    advanced.keysWait:SetPoint("LEFT", advanced.keysHead, "RIGHT", ADV_GAP * 2, 0)
    advanced.keysWait:SetPoint("RIGHT", advanced, "RIGHT")
    advanced.keysWait:SetJustifyH("LEFT")
    advanced.keysWait:SetWordWrap(false)
    advanced.keys = {}
    for i = 1, F.MAX do
        local button = CreateFrame("Button", nil, advanced, "SelectorButtonTemplate")
        button.i = i
        button:SetSize(KEY_SLOT, KEY_SLOT)
        button:SetPoint("TOPLEFT", advanced.keysHead, "BOTTOMLEFT", (i - 1) * (KEY_SLOT + KEY_GAP), -KEYS_DOWN)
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
        advanced.keys[i] = button
    end
end

local function Build()
    if popup then return end
    popup = CreateFrame("Frame", NAME, UIParent, "IconSelectorPopupFrameTemplate")
    popup:Hide()
    popup:SetFrameStrata("HIGH")
    popup:SetToplevel(true)
    popup:ClearAllPoints()
    popup:SetPoint("CENTER", UIParent, "CENTER")
    popup:EnableMouse(true)
    popup:SetMovable(true)
    popup:SetClampedToScreen(true)
    popup:RegisterForDrag("LeftButton")
    popup:SetScript("OnDragStart", popup.StartMoving)
    popup:SetScript("OnDragStop", popup.StopMovingOrSizing)
    popup.Update, popup.OkayButton_OnClick = Update, Okay
    -- at a change of the cursor the side that is up is laid again, not the game's icon parts over it
    popup.UpdateStateFromCursorType = function() Side(side or 1) end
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
        local made, tab = pcall(CreateFrame, "CheckButton", nil, popup, "RightSideTabTemplate")
        if not made or not tab then
            tab = CreateFrame("CheckButton", nil, popup)
            tab:SetSize(32, 32)
        end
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
        tab:HookScript("OnClick", function() Side(i) end)
        tabs[i] = tab
    end
    -- the Advanced side: words for the tooltip of the flyout's bar button, in the game's own box for several lines
    advanced = CreateFrame("Frame", nil, popup.BorderBox)
    advanced:SetPoint("TOPLEFT", popup, "TOPLEFT", ADV_X, -ADV_Y)
    advanced:SetSize(TIP_W, GRID_H)
    advanced:Hide()
    advanced.head = advanced:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    advanced.head:SetPoint("TOPLEFT")
    advanced.head:SetText(TEXT.tipHead)
    -- what the tooltip is: the game's drop down, as on the settings pages
    advanced.drop = CreateFrame("DropdownButton", nil, advanced, "WowStyle1DropdownTemplate")
    advanced.drop:SetPoint("TOPLEFT", advanced.head, "BOTTOMLEFT", 0, -ADV_GAP)
    advanced.drop:SetWidth(TIP_DROP)
    advanced.drop:SetupMenu(function(_, root)
        local function IsOn(mode) return tipMode == mode end
        for _, mode in ipairs(TIP_MODES) do root:CreateRadio(TEXT.tipModes[mode], IsOn, TipMode, mode) end
    end)
    advanced.note = advanced:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    advanced.note:SetPoint("TOPLEFT", advanced.drop, "BOTTOMLEFT", 0, -ADV_GAP)
    advanced.note:SetWidth(TIP_W)
    advanced.note:SetJustifyH("LEFT")
    local made, scroll = pcall(CreateFrame, "ScrollFrame", nil, advanced, "InputScrollFrameTemplate")
    tipBox = made and scroll and scroll.EditBox or nil
    if tipBox then
        -- its border lies 5 outside it
        scroll:SetPoint("TOPLEFT", advanced.note, "BOTTOMLEFT", 5, -(ADV_GAP + 5))
        scroll:SetSize(TIP_W - 10, TIP_H)
        tipBox:SetWidth(TIP_W - 28)
        if tipBox.Instructions then
            tipBox.Instructions:SetWidth(TIP_W - 28)
            tipBox.Instructions:SetText(TEXT.tipPrompt)
        end
    else
        tipBox = CreateFrame("EditBox", nil, advanced, "InputBoxTemplate")
        tipBox:SetPoint("TOPLEFT", advanced.note, "BOTTOMLEFT", 5, -ADV_GAP)
        tipBox:SetSize(TIP_W - 10, SEARCH_H)
        scroll = tipBox
    end
    -- the box as a whole (the game's has a frame of its own around it), shown for words of one's own alone
    advanced.box = scroll
    tipBox:SetAutoFocus(false)
    tipBox:SetMaxLetters(F.TIP_LETTERS)
    BuildParts()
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
function I.Open(flyout)
    if not flyout then return end
    Build()
    popup:Hide()
    target = flyout
    popup:Show()
end

-- the flyout the window is open for, if it is up
function I.Target() return popup and popup:IsShown() and target or nil end

-- A hint at the foot of the game's own tooltip for a flyout's bar button, in gray, as the icons of a
-- flyout have theirs: how to open this window, by the right-click a mouse gives it or by RB in Edit Flyout
-- with a controller. Added after the game has filled the tooltip in, so on any bar's buttons. In a fight the
-- mouse's hint alone (Edit Flyout is out of one only), and none where hints are turned off.
-- His words (2026-11-24): "for flyouts, can we have a message at bottom of the tooltip in gray like \"Right
-- click to change icon/name. Turn hint off in settings.\" and then obv add ability to hide in settings?",
-- "maybe right click to change tooltip/name. since icon doesnt really represent fact that it does/can
-- reprsent cd too", "what is the gamepad equivalent of right click to change/select icon etc? we need to
-- allow them to too.", and "i feel like we should switch show/hide background to lb and have rb be the one
-- to open this to be more consistent with mouse, esp for ppl that frequently swap btwn mouse keyboard and
-- controller". Then, of "(its icon, tooltip and cooldown) and its name" struck through in his snip: "nix
-- this red text".
do
    local HINT = {
        mouse = "Right-click to change what this button shows.",
        pad = "In Edit Flyout, RB changes what this button shows.",
        off = "Hints can be turned off in /ff.",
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
        if mode == "name" then
            -- the name alone, as the game shows a macro that has only an icon; none, and no tooltip at all
            if not title then return tip:Hide() end
            tip:SetText(title)
        elseif mode == "text" then
            if title then
                tip:SetText(title)
                tip:AddLine(F.Tip(flyout), 1, 1, 1, true)
            else
                tip:SetText(F.Tip(flyout), 1, 1, 1, 1, true)
            end
        elseif last then
            F.FillTip(tip, last)
        end
        -- the mouse's way is open in a fight too; the pad's (Edit Flyout) is out of one only
        local pad = F.PadInUse()
        if not (ns.Profiles and ns.Profiles.Hints()) or (pad and InCombatLockdown()) then
            if mode ~= "ability" or last then tip:Show() end
            return
        end
        tip:AddLine(pad and HINT.pad or HINT.mouse, GRAY, GRAY, GRAY, true)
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
