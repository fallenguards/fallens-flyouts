local _, ns = ...
-- luacheck: read globals UIParent CreateFrame InCombatLockdown issecretvalue Enum
-- luacheck: read globals IconSelectorPopupFrameTemplateMixin IconSelectorPopupFrameIconFilterTypes
-- luacheck: read globals InputUtil SmartNavigation
-- luacheck: read globals IconDataProviderMixin IconDataProviderExtraType CreateAndInitFromMixin GenerateClosure
-- luacheck: read globals C_SpellBook C_Spell C_Item C_Container GetNumMacros GetMacroInfo NUM_BAG_SLOTS GameTooltip
-- luacheck: read globals hooksecurefunc geterrorhandler GetCursorInfo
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
    resetLast = "It shows the last used ability again, the default for all flyouts.",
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
    lastHead = "Make flyout icon the last used ability",
    lastAll = "Default for all flyouts:",
    lastOn = "On",
    lastOff = "Off",
    lastAllTip = "What a flyout's bar button shows until you pick for that flyout in its row of icons. This is "
        .. "\"Show the last one used on its button\" in the settings.",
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
-- The last one used on the Advanced side, the default every flyout goes by: where its heading stands, under the
-- tooltip's part with its box, the width of its drop down, and its choices in order
local LAST_Y, LAST_DROP = 200, 150
-- from the heading down to the row's words
local LAST_GAP = 15
local LAST_ALLS = { "on", "off" }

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
-- the default every flyout goes by for the last one used, as picked in the window (true or false)
local lastAll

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
-- flyout's own word on it, else by the default as the window has it.
local function LastOn()
    if chose then return chose == "last" end
    if target.showLast ~= nil then return target.showLast == true end
    return lastAll == true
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

-- The last one used on its button: a default every flyout goes by (the setting itself, in step with the
-- settings page) and this flyout's own choice over it, both set from this window.
-- His words (2026-11-30): "the advanced settings should also let one pick whether to show last used ability
-- from the flyout ... like we do in our settings menu (ofc they should be syncd). and allow picking whether true
-- for this specific flyout or all flyouts. aka allow an exception to be made for a specific flyout from its
-- advanced settings."
-- Of one drop down of Off, This flyout only and All flyouts for it (2026-11-30): "is this going to be too
-- confusing for users? i feel like we should have a general default for all flyouts, but then also be able to
-- override for individual flyouts. but be able to control the general flyout behavior from there too."
-- The default is set here, on the Advanced side; this flyout's own choice is made in the row of its icons (Marks).
local function LastWord(on) return on and TEXT.lastOn or TEXT.lastOff end
-- the default as picked in the window; a flyout going by it shows it in its row
local function LastAll(key)
    lastAll = key == "on"
    advanced.lastAll:GenerateMenu()
    if target and own.any then Marks() end
end
I.LastAll = LastAll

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
    lastAll = F.ShowLast()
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
    advanced.lastAll:GenerateMenu()
    Side(1)
end

local function OnHide(self)
    TemplateHide(self)
    if self.iconDataProvider then
        self.iconDataProvider:Release()
        self.iconDataProvider = nil
    end
    target, pending, chose = nil, nil, nil
end

-- Okay with nothing picked or typed changes nothing. The name in the box is the flyout's from then on.
-- One of the flyout's own, picked in the row, goes onto the bar button itself; an icon of the game's
-- list is drawn over the button's.
local function Okay(self)
    local flyout, icon, opened, picked, way = target, Chosen(), self.opened, pending, chose
    local name = self.BorderBox.IconSelectorEditBox:GetText()
    local words, mode = tipBox:GetText(), tipMode
    local all = lastAll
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
    -- the default for all flyouts, where it is another than it was
    if all ~= F.ShowLast() then
        local ok, why = F.SetShowLast(all)
        if not ok and why then ns.Warn(why) end
    end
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
    -- The last one used: a heading that names what is set, as the tooltip's part has, and under it the default
    -- every flyout goes by, its words and the game's drop down. This flyout's own choice is in the row of its
    -- icons on the other side: one place for each.
    -- Of two rows with no heading (2026-11-30): "these aren't clearly related to the same thing. \"Default for
    -- all flyouts\" default for what? there's nothing indicating these are related."
    advanced.lastHead = advanced:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    advanced.lastHead:SetPoint("TOPLEFT", advanced, "TOPLEFT", 0, -LAST_Y)
    advanced.lastHead:SetText(TEXT.lastHead)
    advanced.lastAllLabel = advanced:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    advanced.lastAllLabel:SetPoint("TOPLEFT", advanced.lastHead, "BOTTOMLEFT", 0, -LAST_GAP)
    advanced.lastAllLabel:SetText(TEXT.lastAll)
    advanced.lastAll = CreateFrame("DropdownButton", nil, advanced, "WowStyle1DropdownTemplate")
    local column = advanced.lastAllLabel:GetStringWidth() + ADV_GAP
    advanced.lastAll:SetPoint("LEFT", advanced.lastAllLabel, "LEFT", column, 0)
    advanced.lastAll:SetWidth(LAST_DROP)
    advanced.lastAll:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(TEXT.lastAllTip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    advanced.lastAll:HookScript("OnLeave", HideTip)
    advanced.lastAll:SetupMenu(function(_, root)
        local function IsOn(key) return (key == "on") == (lastAll == true) end
        for _, key in ipairs(LAST_ALLS) do root:CreateRadio(LastWord(key == "on"), IsOn, LastAll, key) end
    end)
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
