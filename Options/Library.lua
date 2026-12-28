local _, ns = ...
-- luacheck: read globals CreateFrame GameTooltip C_Spell C_Item issecretvalue UIParent CANCEL UISpecialFrames
-- luacheck: read globals InCombatLockdown LOCALIZED_CLASS_NAMES_MALE MenuResponse C_Timer Settings

-- Your Flyouts: every flyout in the game's icon picker grid, by General, class or character.
-- Left click or drag picks one up for a bar; right click opens its window; hover lists its contents.
local L = {}
ns.LibraryUI = L
local P = ns.Profiles

local TEXT = {
    page = "Your Flyouts",
    pageIntro = "Every flyout you have made. Drag one onto a bar button to put it on this character's bars.",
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
    -- Delete: the x shown on hover, then a window that asks first.
    deleteTip = "Delete this flyout",
    askDelete = "Delete this flyout? It goes from Your Flyouts and from every character's bars.",
    delete = "Delete",
    dontAsk = "Don't show this again",
    -- another spec's or character's bars onto these, in a press (Core/Share.lua, S.Copy)
    copyHead = "Copy from another spec or character",
    copyIntro = "Puts the flyouts on another spec's or another character's bars onto this character's bars, on the "
        .. "same buttons. A button that holds something else is left as it is.",
    copyName = "Copy bars from:",
    copyPick = "No bars to copy",
    copyGo = "Copy",
    copyRow = "%s, %s (%d)",
    copyRowPlain = "%s (%d)",
    copyNone = "No other spec or character has flyouts on its bars.",
    copyWill = "%d of %d will go on the same buttons.",
    copyDone = "%d of %d went on the same buttons.",
    copyThere = " %d already there.",
    copyElsewhere = " %d already on these bars, on other buttons.",
    -- what a copy is, in red under the row
    copyWarn = "A copied flyout is the same flyout on both bars, not a second one. Add, remove or move its icons "
        .. "here, or change its name, icon or settings, and it changes there too. Taking it off these bars leaves "
        .. "it on the others.",
    -- a code of them, to another computer or another player (Core/Share.lua)
    shareHead = "Export and import",
    shareIntro = "A code of your flyouts, to take them to another computer or give them to someone. On the same "
        .. "characters, it puts them on the same bars. For a code of one character's bars alone, tick that "
        .. "character alone in Include and pick its bars in the list that appears under it.",
    -- the list under Include, with one character ticked alone: what of it the code holds
    barsOwn = "Flyouts listed under it",
    barsOn = "On its bars (%d)",
    barsOnSpec = "On its bars, %s (%d)",
    specGroup = "talent spec %d",
    specNth = "spec %d",
    specLoadout = "%s, loadout %d",
    -- a code of one character's bars, read before it is taken
    codeBars = " They are the flyouts on %s's bars, with their buttons.",
    barsFrom = " They are the flyouts on %s's bars.",
    barsFromOne = " They are the flyouts on one character's bars.",
    barsGo = " On this character %d of %d will go on the same buttons.",
    barsCannot = " %d cannot, as this character does not have the first ability.",
    barsSkipped = " %d will be left alone, as the button holds something else or is not in view.",
    include = "Include",
    includeName = "Include:",
    everything = "Everything",
    toggleAll = "Toggle All",
    some = "%d of %d",
    nothing = "Nothing picked",
    export = "Export",
    import = "Import",
    exportTitle = "Export flyouts",
    importTitle = "Import flyouts",
    exportHint = "Copy this code with Ctrl+C. Paste it into Import on the other computer.",
    importHint = "Paste a code with Ctrl+V, then press Import.",
    codeHolds = "It holds %d flyouts.",
    leftOut = " %d of your own automatic kinds are left out: a kind of your own stays with this account.",
    empty = "There are no flyouts in what is picked.",
    bad = "That is not a code of flyouts this addon can read.",
    reads = "It holds %d flyouts: %s.",
    bars = " It has where %d of your characters keep them on their bars.",
    close = "Close",
}
L.TEXT = TEXT

-- the game's icon picker (ScrollBoxSelectorMixin): its buttons, how many to a row, the room between them and about
-- them; the name on a flyout as its bar button has it
local SLOT, STRIDE, SPACE, PAD = 36, 10, 10, 5
-- the x on one, as on the player's own on the Automatic Flyouts part (Options/Auto.lua): its size, how far past the
-- corner its middle stands; the window that asks: its width, its margins, the room between its parts
local CLOSE, CLOSE_OUT = 18, 2
-- the window a code is shown or pasted in: its width and height, margins, where its words start, its box, its buttons
local SHARE_W, SHARE_H, SHARE_EDGE, SHARE_TOP, SHARE_BOX_H = 460, 300, 20, 40, 150
-- the height of its words the window has room for; with more, it grows by the rest
local SHARE_SAYS_H = 28
local SHARE_BUTTON_W, SHARE_BUTTON_H = 110, 22
-- the Include list no taller than this, the rest scrolling as the game's long menus do
local INCLUDE_H = 300
local ASK_W, ASK_EDGE, ASK_GAP, ASK_BUTTON_W, ASK_BUTTON_H, ASK_BOX = 360, 20, 10, 110, 22, 26
local GAP, DROP_W, NONE_H = 8, 220, 20
-- how far a drop down's name stands under the top of its row, to sit level with the drop down's middle
local NAME_DOWN = 6
local BARS_W = 320
-- the drop down of whose bars to copy, and a warning's red
local COPY_W = 280
local WARN_R, WARN_G, WARN_B = 1, 0.125, 0.125
local NAME_FONT, NAME_UP = "GameFontHighlightSmallOutline", 2
local VIEWS = { "general", "class", "char" }

local page, ask, share
-- the parts of a code picked (Core/Share.lua's keys); each part is in until it is taken out
local picked = {}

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
    -- Tooltip anchored right of the corner x, not over it.
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT", CLOSE / 2 + CLOSE_OUT, 0)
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

-- whether a delete asks first: on unless the player said not to
local function Asks() return P.DeleteAsks() end
-- Asking turned off by its own box stays off; no other control turns it back on.
function L.SetAsks(on) P.SetDeleteAsks(on) end
L.Asks = Asks

local function Delete(flyout, after)
    local ok, why = ns.Flyouts.Delete(flyout)
    if not ok and why then ns.Warn(why) end
    if ok and after then after() end
    L.Refresh()
    return ok
end

-- Confirm window on StaticPopupBaseTemplate, since the game's popups have no box to tick.
-- Text, a don't-ask-again box, Delete and Cancel; Escape shuts it.
local function BuildAsk()
    if ask then return ask end
    local made, frame = pcall(CreateFrame, "Frame", "FallensFlyoutsDeleteAsk", UIParent, "StaticPopupBaseTemplate")
    if not made or not frame then
        made, frame = pcall(CreateFrame, "Frame", "FallensFlyoutsDeleteAsk", UIParent, "DefaultPanelFlatTemplate")
    end
    if not made or not frame then frame = CreateFrame("Frame", "FallensFlyoutsDeleteAsk", UIParent) end
    frame:Hide()
    -- the template takes the keyboard for its own popups' keys; this one leaves every key to the game, Escape too
    frame:EnableKeyboard(false)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -135)
    frame.text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.text:SetPoint("TOP", frame, "TOP", 0, -ASK_EDGE)
    frame.text:SetWidth(ASK_W - ASK_EDGE * 2)
    frame.text:SetText(TEXT.askDelete)
    frame.box = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    frame.box:SetSize(ASK_BOX, ASK_BOX)
    frame.box:SetPoint("TOPLEFT", frame.text, "BOTTOMLEFT", 0, -ASK_GAP)
    local label = frame.box.Text or frame.box.text
    if not label then
        label = frame.box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:SetPoint("LEFT", frame.box, "RIGHT", 2, 0)
    end
    label:SetText(TEXT.dontAsk)
    frame.yes = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.yes:SetSize(ASK_BUTTON_W, ASK_BUTTON_H)
    frame.yes:SetText(TEXT.delete)
    frame.yes:SetPoint("BOTTOMRIGHT", frame, "BOTTOM", -ASK_GAP / 2, ASK_EDGE)
    frame.no = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.no:SetSize(ASK_BUTTON_W, ASK_BUTTON_H)
    frame.no:SetText(CANCEL)
    frame.no:SetPoint("BOTTOMLEFT", frame, "BOTTOM", ASK_GAP / 2, ASK_EDGE)
    frame.yes:SetScript("OnClick", function()
        local flyout, after = frame.flyout, frame.after
        if frame.box:GetChecked() then L.SetAsks(false) end
        frame.flyout, frame.after = nil, nil
        frame:Hide()
        if flyout then Delete(flyout, after) end
    end)
    frame.no:SetScript("OnClick", function()
        frame.flyout, frame.after = nil, nil
        frame:Hide()
    end)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "FallensFlyoutsDeleteAsk") end
    ask = frame
    L.ask = frame
    return frame
end

-- Deleted, asked first unless the player said not to; `after`, once it is gone (the window that asked shuts)
function L.AskDelete(flyout, after)
    if not flyout then return end
    if not Asks() then return Delete(flyout, after) end
    local frame = BuildAsk()
    frame.flyout, frame.after = flyout, after
    frame.box:SetChecked(false)
    local tall = frame.text:GetStringHeight() or 0
    frame:SetSize(ASK_W, ASK_EDGE + tall + ASK_GAP + ASK_BOX + ASK_GAP + ASK_BUTTON_H + ASK_EDGE)
    frame:Show()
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
    -- the x, the game's small close button on its top right corner, there while the mouse is on the flyout or on it
    local made, x = pcall(CreateFrame, "Button", nil, button, "UIPanelCloseButtonNoScripts")
    if not made or not x then x = CreateFrame("Button", nil, button, "UIPanelCloseButton") end
    x:SetSize(CLOSE, CLOSE)
    x:ClearAllPoints()
    x:SetPoint("CENTER", button, "TOPRIGHT", CLOSE_OUT, CLOSE_OUT)
    x:SetFrameLevel(button:GetFrameLevel() + 2)
    x:Hide()
    x:SetScript("OnClick", function() L.AskDelete(button.flyout) end)
    x:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(TEXT.deleteTip, 1, 1, 1)
        GameTooltip:Show()
    end)
    x:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        if not button:IsMouseOver() then self:Hide() end
    end)
    button.remove = x
    button:SetScript("OnEnter", function(self)
        Tip(self)
        self.remove:Show()
    end)
    button:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        if not self.remove:IsMouseOver() then self.remove:Hide() end
    end)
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

-- Whether a part of a code is picked: each is until it is taken out
local function Included(key) return picked[key] ~= false end

-- The character ticked alone for a code (its part), nil with more or other parts ticked: its bars can be picked.
local function Alone()
    -- (nothing unticked yet: every part is in, and no list is read for it)
    if next(picked) == nil then return nil end
    local one
    for _, part in ipairs(ns.Share.Parts()) do
        if Included(part.key) then
            if one or part.kind ~= "char" then return nil end
            one = part
        end
    end
    return one
end
-- whose bars are picked, and the talent spec of them (nil: the flyouts listed under the character, as ever)
local barsOf, barsSpec
-- A talent spec as the list names it. Of a client with two talent groups: the tree most of its points are in, as kept
-- for that character (`id`; ns.Share.SpecNamed), else the game's words for the first and the second. Else this
-- character's own by the game's name for it, else by its number; a loadout by its order among that spec's.
local function SpecName(key, specs, own, id)
    local group = tonumber(key:match("^g(%d+)$"))
    local kept = group and id and ns.Share.SpecNamed(id, key)
    if kept then return kept end
    local first, second = _G.TALENT_SPEC_PRIMARY, _G.TALENT_SPEC_SECONDARY
    if group == 1 and type(first) == "string" then return first end
    if group == 2 and type(second) == "string" then return second end
    if group then return TEXT.specGroup:format(group) end
    local index, config = key:match("^s(%d+):?(%d*)$")
    if not index then return key end
    local name = TEXT.specNth:format(tonumber(index))
    local info = _G.C_SpecializationInfo
    local get = type(info) == "table" and info.GetSpecializationInfo or _G.GetSpecializationInfo
    if own and type(get) == "function" then
        local ok, _, real = pcall(get, tonumber(index))
        if ok and type(real) == "string" and real ~= "" then name = real end
    end
    if config == "" then return name end
    local nth = 1
    for _, other in ipairs(specs or {}) do
        if other.key < key and other.key:find("^s" .. index .. ":") then nth = nth + 1 end
    end
    return TEXT.specLoadout:format(name, nth)
end

local function PartName(part)
    if part.kind == "general" then return TEXT.general end
    if part.kind == "class" then
        local names = LOCALIZED_CLASS_NAMES_MALE
        return type(names) == "table" and names[part.token] or part.token
    end
    return part.name or part.id
end

-- The window a code is shown in to copy, or pasted in to take: the game's flat panel, a box of the game's own for the
-- code, what it holds under it, and its buttons. Escape shuts it.
local function BuildShare()
    if share then return share end
    local made, frame = pcall(CreateFrame, "Frame", "FallensFlyoutsShare", UIParent, "DefaultPanelFlatTemplate")
    if not made or not frame then frame = CreateFrame("Frame", "FallensFlyoutsShare", UIParent) end
    frame:Hide()
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetSize(SHARE_W, SHARE_H)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    frame.title = frame.TitleContainer and frame.TitleContainer.TitleText
    if not frame.title then
        frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        frame.title:SetPoint("TOP", frame, "TOP", 0, -GAP)
    end
    frame.close = CreateFrame("Button", nil, frame, "UIPanelCloseButtonDefaultAnchors")
    frame.close:SetScript("OnClick", function() frame:Hide() end)
    frame.hint = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.hint:SetPoint("TOPLEFT", frame, "TOPLEFT", SHARE_EDGE, -SHARE_TOP)
    frame.hint:SetWidth(SHARE_W - SHARE_EDGE * 2)
    frame.hint:SetJustifyH("LEFT")
    local ok, scroll = pcall(CreateFrame, "ScrollFrame", nil, frame, "InputScrollFrameTemplate")
    local box
    if ok and scroll and scroll.EditBox then
        box = scroll.EditBox
        -- its border lies 5 outside it
        scroll:SetSize(SHARE_W - SHARE_EDGE * 2 - 10, SHARE_BOX_H)
        scroll:SetPoint("TOPLEFT", frame.hint, "BOTTOMLEFT", 5, -GAP - 5)
        box:SetWidth(SHARE_W - SHARE_EDGE * 2 - 28)
        if scroll.CharCount then scroll.CharCount:Hide() end
    else
        box = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
        box:SetSize(SHARE_W - SHARE_EDGE * 2, 20)
        box:SetPoint("TOPLEFT", frame.hint, "BOTTOMLEFT", 0, -GAP)
        scroll = box
    end
    box:SetMaxLetters(0)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", function() frame:Hide() end)
    frame.box, frame.scroll = box, scroll
    frame.says = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.says:SetPoint("TOPLEFT", scroll, "BOTTOMLEFT", -5, -GAP - 5)
    frame.says:SetWidth(SHARE_W - SHARE_EDGE * 2)
    frame.says:SetJustifyH("LEFT")
    frame.take = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.take:SetSize(SHARE_BUTTON_W, SHARE_BUTTON_H)
    frame.take:SetText(TEXT.import)
    frame.take:SetPoint("BOTTOMRIGHT", frame, "BOTTOM", -GAP / 2, SHARE_EDGE)
    frame.shut = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.shut:SetSize(SHARE_BUTTON_W, SHARE_BUTTON_H)
    frame.shut:SetText(TEXT.close)
    frame.shut:SetScript("OnClick", function() frame:Hide() end)
    -- What a pasted code holds, read as it is pasted; the code shown to copy stays as it is.
    box:SetScript("OnTextChanged", function(self, typed)
        if frame.mode == "export" then
            if typed and self:GetText() ~= frame.code then
                self:SetText(frame.code or "")
                self:HighlightText()
            end
            return
        end
        local payload = ns.Share.Read(self:GetText())
        frame.payload = payload
        frame.take:SetEnabled(payload ~= nil)
        if not payload then
            frame.says:SetText(self:GetText():find("%S") and TEXT.bad or "")
            L.ShareFit(frame)
            return
        end
        local seen = ns.Share.Inspect(payload)
        local parts = {}
        if seen.general > 0 then parts[#parts + 1] = ("%s %d"):format(TEXT.general, seen.general) end
        local tokens = {}
        for token in pairs(seen.classes) do tokens[#tokens + 1] = token end
        table.sort(tokens)
        for _, token in ipairs(tokens) do
            parts[#parts + 1] = ("%s %d"):format(PartName({ kind = "class", token = token }), seen.classes[token])
        end
        if seen.own > 0 then parts[#parts + 1] = ("%s %d"):format(ViewName("char"), seen.own) end
        local says = TEXT.reads:format(seen.total, table.concat(parts, ", "))
            .. (seen.here > 0 and TEXT.bars:format(seen.here) or "")
        -- a code of one character's bars: what will go on this character's, said before Import is pressed
        local bars = seen.bars
        if bars then
            says = says .. (bars.name and TEXT.barsFrom:format(bars.name) or TEXT.barsFromOne)
                .. TEXT.barsGo:format(bars.placed, bars.total)
            if bars.cannot > 0 then says = says .. TEXT.barsCannot:format(bars.cannot) end
            if bars.skipped > 0 then says = says .. TEXT.barsSkipped:format(bars.skipped) end
        end
        frame.says:SetText(says)
        L.ShareFit(frame)
    end)
    frame.take:SetScript("OnClick", function()
        local payload = frame.payload
        if not payload then return end
        if InCombatLockdown() then return ns.Warn(ns.Flyouts.TEXT and ns.Flyouts.TEXT.fight) end
        ns.Share.Take(payload)
        frame:Hide()
        L.Refresh()
    end)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "FallensFlyoutsShare") end
    share = frame
    L.share = frame
    return frame
end

-- as tall as its words need: what it says can run past the two lines it has room for
function L.ShareFit(frame)
    local tall = frame.says.GetStringHeight and frame.says:GetStringHeight() or 0
    frame:SetHeight(SHARE_H + math.max(0, tall - SHARE_SAYS_H))
end

function L.Export()
    local want = {}
    for _, part in ipairs(ns.Share.Parts()) do want[part.key] = Included(part.key) end
    -- one character ticked alone and its bars picked: the flyouts on those, with their buttons
    local one = barsSpec ~= nil and Alone()
    local bars = one and one.id == barsOf and { id = one.id, spec = barsSpec } or nil
    local code, count, left = ns.Share.Export(want, bars)
    if not code then return ns.Warn(TEXT.empty) end
    local frame = BuildShare()
    frame.mode, frame.code = "export", code
    frame.title:SetText(TEXT.exportTitle)
    frame.hint:SetText(TEXT.exportHint)
    frame.says:SetText(TEXT.codeHolds:format(count) .. (left > 0 and TEXT.leftOut:format(left) or "")
        .. (bars and TEXT.codeBars:format(PartName(one)) or ""))
    L.ShareFit(frame)
    frame.take:Hide()
    frame.shut:ClearAllPoints()
    frame.shut:SetPoint("BOTTOM", frame, "BOTTOM", 0, SHARE_EDGE)
    frame:Show()
    frame.box:SetText(code)
    frame.box:SetFocus()
    frame.box:HighlightText()
end

function L.Import()
    local frame = BuildShare()
    frame.mode, frame.code, frame.payload = "import", nil, nil
    frame.title:SetText(TEXT.importTitle)
    frame.hint:SetText(TEXT.importHint)
    frame.says:SetText("")
    L.ShareFit(frame)
    frame.take:Show()
    frame.take:SetEnabled(false)
    frame.shut:ClearAllPoints()
    frame.shut:SetPoint("BOTTOMLEFT", frame, "BOTTOM", GAP / 2, SHARE_EDGE)
    frame:Show()
    frame.box:SetText("")
    frame.box:SetFocus()
end

-- Export parts, each with a box, under Toggle All; the drop down reads Everything or the count picked.
-- No search box: keys typed in a menu search reach the game's keybinds.
local function FillInclude(_, root)
    -- Fixed height with a scroll, as the game's long menus have.
    if root.SetScrollMode then root:SetScrollMode(INCLUDE_H) end
    local parts = ns.Share.Parts()
    root:CreateButton(TEXT.toggleAll, function()
        local all = true
        for _, part in ipairs(parts) do all = all and Included(part.key) end
        for _, part in ipairs(parts) do picked[part.key] = not all end
        L.BarsShow()
        return MenuResponse and MenuResponse.Refresh
    end)
    root:CreateDivider()
    for _, part in ipairs(parts) do
        root:CreateCheckbox(PartName(part), function(key) return Included(key) end,
            function(key)
                picked[key] = not Included(key)
                L.BarsShow()
            end, part.key)
    end
end
-- One character ticked alone: what of it the code holds, the flyouts listed under it or those on its bars in one
-- talent spec.
local function FillBars(_, root)
    local one = Alone()
    if not one then return end
    root:CreateRadio(TEXT.barsOwn, function() return barsSpec == nil end, function() barsSpec = nil end)
    local specs = ns.Share.Specs(one.id)
    local me = P.Me()
    for _, spec in ipairs(specs) do
        local text = spec.key == "" and TEXT.barsOn:format(spec.count)
            or TEXT.barsOnSpec:format(SpecName(spec.key, specs, me and me.id == one.id, one.id), spec.count)
        root:CreateRadio(text, function(key) return barsSpec == key end, function(key) barsSpec = key end, spec.key)
    end
end
-- That list is there only with one character ticked alone that has flyouts on its bars; what hangs under the
-- section hangs under it then.
function L.BarsShow()
    if not (page and page.bars) then return end
    local one = Alone()
    local shown = one ~= nil and #ns.Share.Specs(one.id) > 0
    if not shown or barsOf ~= one.id then barsSpec = nil end
    barsOf = shown and one.id or nil
    page.bars:SetShown(shown)
    page.after:ClearAllPoints()
    page.after:SetPoint("TOPLEFT", shown and page.bars or page.include, "BOTTOMLEFT", 0, 0)
    if shown and page.bars.GenerateMenu then page.bars:GenerateMenu() end
    if L.Fitted then L.Fitted() end
end
local function IncludeText()
    local parts = ns.Share.Parts()
    local n = 0
    for _, part in ipairs(parts) do
        if Included(part.key) then n = n + 1 end
    end
    if n == #parts then return TEXT.everything end
    if n == 0 then return TEXT.nothing end
    return TEXT.some:format(n, #parts)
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
        page.slots[i].remove:Hide()
        page.slots[i].flyout = nil
    end
    page.none:SetShown(#shown == 0)
    local rows = math.ceil(#shown / STRIDE)
    page.foot:ClearAllPoints()
    page.foot:SetPoint("TOPLEFT", page.drop, "BOTTOMLEFT", 0,
        -(GAP * 2 + (#shown == 0 and NONE_H or rows * (SLOT + SPACE) - SPACE)))
    if page.drop.GenerateMenu then page.drop:GenerateMenu() end
    if L.BarsShow then L.BarsShow() end
    if L.CopyShow then L.CopyShow() end
    if L.Fitted then L.Fitted() end
end

-- COPY: another spec's or character's bars onto these. `copy.key` is whose are picked, `copy.said` what the last
-- press did, shown until another is picked or the page is left.
local copy = {}
local function CopyName(source)
    local who = source.name or source.id
    if source.spec == "" then return TEXT.copyRowPlain:format(who, source.count) end
    return TEXT.copyRow:format(who, SpecName(source.spec, source.specs, source.mine, source.id), source.count)
end
-- What a count of S.Bars says: how many go (or went) on, then those there already, those that cannot, those left.
local function CopySays(seen, went)
    local says = (went and TEXT.copyDone or TEXT.copyWill):format(seen.placed - seen.there, seen.total)
    if seen.there > 0 then says = says .. TEXT.copyThere:format(seen.there) end
    if seen.elsewhere > 0 then says = says .. TEXT.copyElsewhere:format(seen.elsewhere) end
    if seen.cannot > 0 then says = says .. TEXT.barsCannot:format(seen.cannot) end
    local left = seen.skipped - seen.elsewhere
    if left > 0 then says = says .. TEXT.barsSkipped:format(left) end
    return says
end
-- The row as things are: the first of the list picked till another is, what a press would do, and Copy lit only
-- while something would go on.
function L.CopyShow()
    if not (page and page.copy) then return end
    local sources, from = ns.Share.Sources(), nil
    for _, source in ipairs(sources) do
        if source.key == copy.key then from = source end
    end
    from = from or sources[1]
    if not from or from.key ~= copy.key then copy.said = nil end
    copy.key, copy.source = from and from.key, from
    page.copy:SetEnabled(from ~= nil)
    if page.copy.GenerateMenu then page.copy:GenerateMenu() end
    local seen = from and ns.Share.Copy(from.id, from.spec, false)
    page.copySays:SetText(copy.said or seen and CopySays(seen) or TEXT.copyNone)
    page.copyGo:SetEnabled(seen ~= nil and seen.placed - seen.there > 0)
end
function L.Copy()
    local from = copy.source
    if not from then return end
    if InCombatLockdown() then return ns.Warn(ns.Flyouts.TEXT and ns.Flyouts.TEXT.fight) end
    local went = ns.Share.Copy(from.id, from.spec, true)
    copy.said = went and CopySays(went, true) or nil
    L.Refresh()
end
-- what the last press did is said no longer once the page is left
function L.CopyUnsaid() copy.said = nil end
-- Its heading, a line on what it does, the row, what a press would do, and the warning; what comes after hangs
-- under the warning, which is given back.
function L.BuildCopy(content, above)
    local head = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    head:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -GAP * 3)
    head:SetText(TEXT.copyHead)
    ns.OptionsRule(head)
    local intro = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    intro:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -GAP)
    intro:SetPoint("RIGHT", content, "RIGHT", -GAP * 2, 0)
    intro:SetJustifyH("LEFT")
    intro:SetText(TEXT.copyIntro)
    local name = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    name:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -GAP * 2 - NAME_DOWN)
    name:SetText(TEXT.copyName)
    local drop = ns.List.Drop(content)
    drop:SetPoint("LEFT", name, "RIGHT", GAP + ns.OPTIONS_STEP_ROOM, 0)
    drop:SetWidth(COPY_W)
    if drop.SetDefaultText then drop:SetDefaultText(TEXT.copyPick) end
    drop:SetupMenu(function(_, root)
        for _, source in ipairs(ns.Share.Sources()) do
            root:CreateRadio(CopyName(source), function(key) return copy.key == key end, function(key)
                copy.key, copy.said = key, nil
                L.CopyShow()
            end, source.key)
        end
    end)
    ns.OptionsSteps(drop)
    local go = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    go:SetSize(SHARE_BUTTON_W, SHARE_BUTTON_H)
    go:SetText(TEXT.copyGo)
    go:SetPoint("LEFT", drop, "RIGHT", GAP + ns.OPTIONS_STEP_ROOM, 0)
    go:SetScript("OnClick", L.Copy)
    local says = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    says:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -GAP * 2 - NAME_DOWN)
    says:SetPoint("RIGHT", content, "RIGHT", -GAP * 2, 0)
    says:SetJustifyH("LEFT")
    local warn = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    warn:SetPoint("TOPLEFT", says, "BOTTOMLEFT", 0, -GAP)
    warn:SetPoint("RIGHT", content, "RIGHT", -GAP * 2, 0)
    warn:SetJustifyH("LEFT")
    warn:SetTextColor(WARN_R, WARN_G, WARN_B)
    warn:SetText(TEXT.copyWarn)
    page.copyHead, page.copyName, page.copy, page.copyGo, page.copySays, page.copyWarn = head, name, drop, go, says,
        warn
    return warn
end

-- the drop down and the grid on a page, under `above`; what comes after hangs on the frame given back
function L.Build(content, above)
    page = { content = content, slots = {} }
    local drop = ns.List.Drop(content)
    drop:SetPoint("TOPLEFT", above, "BOTTOMLEFT", ns.OPTIONS_STEP_ROOM, -GAP * 2)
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
    ns.OptionsSteps(drop)
    page.drop = drop
    page.none = content:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    page.none:SetPoint("TOPLEFT", drop, "BOTTOMLEFT", -ns.OPTIONS_STEP_ROOM, -GAP * 2)
    page.none:SetText(TEXT.none)
    page.foot = CreateFrame("Frame", nil, content)
    page.foot:SetSize(1, 1)
    -- another spec's or character's bars copied in a press, over the codes
    local copied = L.BuildCopy(content, page.foot)
    -- Export and import: a heading, a line on what a code is for, what it holds, and the two buttons
    local head = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    head:SetPoint("TOPLEFT", copied, "BOTTOMLEFT", 0, -GAP * 3)
    head:SetText(TEXT.shareHead)
    ns.OptionsRule(head)
    local intro = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    intro:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -GAP)
    intro:SetPoint("RIGHT", content, "RIGHT", -GAP * 2, 0)
    intro:SetJustifyH("LEFT")
    intro:SetText(TEXT.shareIntro)
    -- the drop down's name, in front of it: the drop down itself reads what is picked
    local includeName = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    includeName:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -GAP * 2 - NAME_DOWN)
    includeName:SetText(TEXT.includeName)
    local include = ns.List.Drop(content)
    include:SetPoint("LEFT", includeName, "RIGHT", GAP, 0)
    include:SetWidth(DROP_W)
    -- boxes to tick: no one choice before or after (ns.OptionsSteps)
    ns.OptionsSteps(include, true)
    if include.SetDefaultText then include:SetDefaultText(TEXT.include) end
    -- One summary text: SetSelectionTranslator output is joined once per ticked box.
    if include.SetSelectionText then include:SetSelectionText(function() return IncludeText() end) end
    include:SetupMenu(FillInclude)
    local export = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    export:SetSize(SHARE_BUTTON_W, SHARE_BUTTON_H)
    export:SetText(TEXT.export)
    export:SetPoint("LEFT", include, "RIGHT", GAP, 0)
    export:SetScript("OnClick", L.Export)
    local import = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    import:SetSize(SHARE_BUTTON_W, SHARE_BUTTON_H)
    import:SetText(TEXT.import)
    import:SetPoint("LEFT", export, "RIGHT", GAP / 2, 0)
    import:SetScript("OnClick", L.Import)
    page.shareHead, page.include, page.export, page.import = head, include, export, import
    page.includeName = includeName
    -- under Include, with one character ticked alone: its own flyouts, or its bars in one talent spec
    local bars = ns.List.Drop(content)
    bars:SetPoint("TOPLEFT", include, "BOTTOMLEFT", 0, -GAP)
    -- (wider than Include: a spec's name and a loadout's stand in it)
    bars:SetWidth(BARS_W)
    ns.OptionsSteps(bars)
    bars:SetupMenu(FillBars)
    bars:Hide()
    page.bars = bars
    page.after = CreateFrame("Frame", nil, content)
    page.after:SetSize(1, 1)
    page.after:SetPoint("TOPLEFT", include, "BOTTOMLEFT", 0, 0)
    L.page = page
    L.Refresh()
    -- kept up as flyouts are made, put on bars or taken off them
    ns.Flyouts.Watch(function(what)
        if what == "laid" and content:IsVisible() then L.Refresh() end
    end)
    return page.after
end

-- Your Flyouts page: the grid and its export codes, after General.
do
    local EDGE = 16
    local panel = CreateFrame("Frame")
    panel:Hide()
    panel.name = TEXT.page
    L.panel = panel

    function L.BuildPage()
        if panel.built then return end
        ns.Start()
        -- the page scrolls inside the game's window: nothing is drawn outside
        local content = ns.OptionsScroller(panel)
        local top = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        top:SetPoint("TOPLEFT", content, "TOPLEFT", EDGE, -EDGE)
        top:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
        top:SetJustifyH("LEFT")
        top:SetText(TEXT.page)
        ns.OptionsRule(top)
        local intro = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        intro:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -GAP)
        intro:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
        intro:SetJustifyH("LEFT")
        intro:SetText(TEXT.pageIntro)
        panel.top, panel.intro = top, intro
        L.Fitted = L.Fit
        panel.built = true
        panel.foot = L.Build(content, intro)
    end

    -- it scrolls as far as its last row
    function L.Fit()
        if panel.built and panel.foot then ns.OptionsFit(panel, panel.foot) end
    end

    function L.Register()
        if Settings and Settings.RegisterCanvasLayoutSubcategory and ns.OptionsCategory then
            L.category = Settings.RegisterCanvasLayoutSubcategory(ns.OptionsCategory, panel, TEXT.page)
        end
    end

    panel:SetScript("OnShow", function()
        L.BuildPage()
        L.Refresh()
        -- measured once the game has placed the page in its window
        C_Timer.After(0, L.Fit)
        if ns.OptionsPageShown then ns.OptionsPageShown(panel) end
    end)
    panel:SetScript("OnHide", function()
        L.CopyUnsaid()
        if ns.OptionsPageHidden then ns.OptionsPageHidden() end
    end)
end
