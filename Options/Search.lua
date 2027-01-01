local _, ns = ...
-- luacheck: read globals CreateFrame GameTooltip Settings C_Timer InCombatLockdown

-- The search box at the top right of each of the addon's settings pages: what is typed is looked for in every page's
-- settings, by name, tooltip and choices. A click on one goes to it, its page opened and the setting lit a moment.
local S = {}
ns.Search = S
local F, A, I = ns.Flyouts, ns.Arrange, ns.Icon

local TEXT = {
    prompt = "Search settings",
    none = "No setting of that name.",
    byChoice = "%s -> %s",
    ring = "Needs a Radial \"Flyout style\"",
    row = "Needs a flyout of the Standard style",
    fight = "The options open out of a fight.",
}
S.TEXT = TEXT
-- the row the box stands in over each page, the box in it, and the room the page's scroll bar takes
local ROOM, BOX_W, BOX_H, BOX_DOWN, BAR_ROOM = 30, 200, 20, 6, 24
-- the list of what is found: its edge, a row's height, and the least letters looked for
local EDGE, GAP, ROW_H, LEAST = 16, 8, 24, 2
-- the light on a setting gone to: how far past it, how long it stays and how long it fades, and its color
local PAST, STAY, FADE, GLOW = 4, 0.7, 0.9, { 1, 0.82, 0, 0.3 }

local page, going
-- The box over the settings pages (below) and the one over a flyout's window (S.Window), each: `box`, `list`, the
-- `page` under the list, `find` (what is found for a text) and `go` (what a click on one does).
local main = {}

-- WHAT CAN BE FOUND. Each: `name`; `tip`, its tooltip's words; `more`, its choices, each its own words (a list), or
-- words to find it by (a text; `also`: such words beside a list); `find`, each choice with its tooltip's line
-- (I.ActionWords); `on`, its page; `open`, that page's place in the game's list; `at`, the control it goes to now and
-- the words beside it (none: the page's top), with why it is not there while it is not.
local function Joined(words, keys)
    local out = {}
    for _, key in ipairs(keys) do out[#out + 1] = tostring(words[key]) end
    return out
end
local function Plain(words) return (tostring(words or ""):gsub(":$", "")) end
local entries
local function Gather()
    if entries then return entries end
    local out = {}
    local P, K, C, U = ns.ProfileUI, ns.KeysUI, ns.ControllerUI, ns.AutoUI
    for _, pages in ipairs({ P, K, C, U }) do pages.Build() end
    local function Add(on, open, name, tip, more, at)
        if not (on and type(name) == "string" and name ~= "") then return end
        out[#out + 1] = { name = name, tip = tip, more = more, on = on, open = open, at = at }
        return out[#out]
    end
    local IT, AT, PT = I.TEXT, A.TEXT, P.TEXT
    local general = P.panel
    local w = general.arrange
    local function Adds(...) return Add(general, function() return P.generalCategory end, ...) end
    -- how a flyout opens and looks: a row not there for the style in use goes to the style's
    local choices = { style = Joined(IT.styles, F.STYLES), ring = Joined(IT.rings, F.RINGS),
        hub = Joined(IT.hubs, F.HUBS), indicator = Joined(IT.indicators, F.INDICATORS),
        ringMark = Joined(IT.ringMarks, ns.Art.MARK_ORDER), way = Joined(IT.ways, ns.Ways.LIST) }
    local rows = general.styleRows
    for _, key in ipairs({ "style", "way", "wayBar", "ring", "spread", "hub", "indicator", "ringMark" }) do
        local one = Adds(IT[key .. "Name"], function() return table.concat(I.ActionTip(key), " ") end, choices[key],
            function()
                local row = rows[key]
                if row.drop:IsShown() then return row.drop, row.label end
                return rows.style.drop, rows.style.label, (key == "way" or key == "wayBar") and TEXT.row or TEXT.ring
            end)
        one.find = I.ActionWords(key)
        if key == "way" or key == "wayBar" then one.also = "default direction orientation action bar" end
    end
    -- its keybind and clicks
    local does = Joined(IT, { "doesOpen", "doesCast", "doesTap", "doesTurn", "doesRandom", "doesWin", "doesNone" })
    Adds(IT.modifierName, IT.modifierTip, Joined(IT.mods, F.MODS), function()
        return w.modifier, w.clickLabels.modifier
    end)
    for _, key in ipairs(A.CLICK_ROWS) do
        Adds(IT[key .. "Name"], function() return table.concat(I.ActionTip(key), " ") end,
            does,
            function() return w.clicks[key], w.clickLabels[key] end).find = I.ActionWords(key)
    end
    -- the same for an ability inside an open flyout: the second column of those rows
    for _, row in ipairs(A.CLICK_ROWS) do
        local key = A.INNER_OF[row]
        local one = Adds(IT[key .. "Name"], function() return table.concat(I.ActionTip(key), " ") end,
            Joined(IT, { "innerCast", "innerShow" }), function()
                local part = general.clicksPart
                return part and part.inner.drops[key], part and part.labels[row]
            end)
        one.find, one.also = I.ActionWords(key), "choose chosen select inside inner"
    end
    -- the size and the background
    Adds(PT.resetAll, PT.resetAllTip)
    Adds(PT.size, PT.sizeNote, nil, function() return general.slider, general.slider.label end)
    Adds(PT.match, PT.matchTip, nil, function() return general.match end)
    Adds(PT.window, PT.windowTip, nil, function() return general.window, general.window.label end)
    Adds(PT.back, PT.backTip, nil, function() return general.back, general.back.Text end)
    Adds(PT.alpha, nil, nil, function()
        if general.opacity:IsShown() then return general.opacity, general.opacity.label end
        return general.back, general.back.Text, AT.ringNeeds
    end)
    -- the boxes, and the choices under two of them
    local more = { pin = "several multiple at once stay", conjure = "conjure create mage warlock soulstone" }
    for _, key in ipairs({ "hide", "hideSpells", "conjure", "twice", "last", "hints", "wheel", "lock", "nests", "hover",
        "ringShut", "ringRim", "away", "other", "closeOn", "keep", "pin" }) do
        local check = w[key]
        Adds(check.words:GetText(), check.tip, more[key], function()
            if check:IsShown() then return check, check.words end
            return rows.style.drop, rows.style.label, TEXT.ring
        end)
    end
    if F.HasRanks() then Adds(AT.ranks, AT.ranksTip, nil, function() return w.ranks, w.ranks.words end) end
    local keys = {}
    for i, choice in ipairs(A.HoverKeys()) do keys[i] = choice[2] end
    Adds(AT.hover .. ": " .. Plain(AT.hoverWith):lower(), AT.hoverWithTip, keys, function()
        if w.hoverWith:IsShown() then return w.hoverWith, w.hoverWith.label end
        return w.hover, w.hover.words
    end)
    Adds(AT.keep .. ": " .. Plain(AT.keepExcept):lower(), AT.keepExceptTip, { AT.keepRight }, function()
        if w.keepExcept:IsShown() then return w.keepExcept, w.keepExcept.label end
        return w.keep, w.keep.words
    end)
    -- the keys of an open flyout's icons
    local function Addk(...) Add(K.panel, function() return K.category end, ...) end
    Addk(AT.bind, AT.bindTip, nil, function() return w.bind, w.bind.words end)
    Addk(AT.keysShow, AT.keysShowTip, nil, function() return w.keysShow, w.keysShow.words end)
    Addk(AT.fromLeft, AT.fromLeftTip, "reverse invert order numbers direction right", function()
        return w.fromLeft, w.fromLeft.words
    end)
    Addk(AT.keysHead, AT.keysNote, AT.every .. " " .. AT.yours .. " keybinds", function() return w.keysHead end)
    -- a controller's
    local p = C.panel.arrange
    local function Addc(...) Add(C.panel, function() return C.category end, ...) end
    Addc(AT.around, AT.aroundTip, nil, function() return p.around, p.around.words end)
    Addc(AT.faces, AT.facesTip, Joined(AT.cross, { "dpad", "face", "opposite", "same" }), function()
        return p.faces, p.crossLabel
    end)
    Addc(AT.head, AT.note .. " " .. AT.turnTip, AT.turn .. " " .. AT.off, function() return p.prev, p.off end)
    -- the other pages, each as a whole, and what one of them makes
    local UT, L, B, FB = U.TEXT, ns.LibraryUI, ns.BackupsUI, ns.FeedbackUI
    local auto = {}
    for i, kind in ipairs(ns.Auto.Shown()) do auto[i] = kind.name end
    Add(U.panel, function() return U.category end, UT.title, UT.intro, auto)
    Add(U.panel, function() return U.category end, UT.ownHead, UT.ownIntro,
        table.concat({ UT.create, UT.say, UT.never, UT.holds, "words filter narrow leave out" }, " "), function()
            return U.panel.create
        end)
    Add(L.panel, function() return L.category end, L.TEXT.page, L.TEXT.pageIntro, "delete")
    Add(L.panel, function() return L.category end, L.TEXT.shareHead, L.TEXT.shareIntro)
    Add(P.profiles, function() return P.profilesCategory end, PT.profiles, PT.intro, "copy rename delete reset")
    Add(B.page, function() return B.category end, B.TEXT.title, B.TEXT.snapNote, B.TEXT.binHead)
    Add(FB.page, function() return FB.category end, FB.TEXT.title, FB.TEXT.intro,
        FB.TEXT.bug .. " " .. FB.TEXT.idea .. " " .. FB.TEXT.news .. " " .. FB.TEXT.statusHead)
    entries = out
    return out
end

local function Tip(entry)
    local tip = entry.tip
    if type(tip) == "function" then tip = tip() end
    return type(tip) == "string" and tip or nil
end
-- the choice of one found that what is typed is found by: the one holding the whole of it, else the most of its words
local function Choice(entry, whole, words)
    local best, most = nil, 0
    for _, choice in ipairs(type(entry.more) == "table" and entry.more or {}) do
        local low = tostring(choice):lower()
        if low:find(whole, 1, true) then return choice end
        local n = 0
        for _, word in ipairs(words) do
            if low:find(word, 1, true) then n = n + 1 end
        end
        if n > most then best, most = choice, n end
    end
    return best
end
-- What is typed is looked for as it stands, and word by word. Found: by its name or its choices holding every word, in
-- any order; by its tooltip only where that holds the whole of what is typed (single words scattered through a tooltip
-- find nothing). First those named so, the ones beginning with it before the rest; then by a choice; then by a tooltip.
-- Gives those found and, for each found by a choice of it and not by its name, that choice.
-- (`among`: these; else every page's)
function S.Find(text, among)
    local words = {}
    for word in tostring(text or ""):lower():gmatch("%S+") do words[#words + 1] = word end
    local found, by = {}, {}
    if #words == 0 then return found, by end
    local whole = table.concat(words, " ")
    for at, entry in ipairs(among or Gather()) do
        local name, more = entry.name:lower(), entry.more or ""
        if type(more) == "table" then more = table.concat(more, " ") end
        more = (more .. " " .. (entry.also or "")):lower()
        local named, listed = true, true
        for _, word in ipairs(words) do
            local inName = name:find(word, 1, true) ~= nil
            named = named and inName
            listed = listed and (inName or more:find(word, 1, true) ~= nil)
        end
        local rank, choice
        if name:find(whole, 1, true) == 1 then
            rank = 1
        elseif named then
            rank = name:find(whole, 1, true) and 2 or 3
        elseif listed then
            rank = more:find(whole, 1, true) and 4 or 5
            choice = Choice(entry, whole, words)
        else
            -- by the tooltip's line of one of its choices, then by its tooltip as it is now
            for _, part in ipairs(entry.find or {}) do
                if not rank and tostring(part[2]):lower():find(whole, 1, true) then rank, choice = 6, part[1] end
            end
            if not rank and (Tip(entry) or ""):lower():find(whole, 1, true) then rank = 6 end
        end
        if rank then
            found[#found + 1] = { entry = entry, rank = rank, at = at }
            by[entry] = choice
        end
    end
    table.sort(found, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.at < b.at
    end)
    for i, one in ipairs(found) do found[i] = one.entry end
    return found, by
end

-- The light on a setting, under it and its words: one on each page, faded out by a frame of its own
local fade = CreateFrame("Frame")
fade:Hide()
fade:SetScript("OnUpdate", function(self, elapsed)
    self.t = self.t + elapsed
    local left = 1 - math.max(0, self.t - STAY) / FADE
    if left > 0 then return self.glow:SetAlpha(math.min(1, left)) end
    self.glow:Hide()
    self:Hide()
end)
local function Light(entry)
    if fade.glow then fade.glow:Hide() end
    local on, content = entry.on, entry.on.content
    local scroll = on.scroll
    if not (content and scroll) then return end
    local frame, words
    if entry.at then frame, words = entry.at() end
    if not frame then return scroll:SetVerticalScroll(0) end
    local left, right, top, bottom
    for _, one in ipairs({ frame, words }) do
        local l, r, t, b = one:GetLeft(), one:GetRight(), one:GetTop(), one:GetBottom()
        if l and r and t and b then
            left, right = math.min(left or l, l), math.max(right or r, r)
            top, bottom = math.max(top or t, t), math.min(bottom or b, b)
        end
    end
    local x, y = content:GetLeft(), content:GetTop()
    if not (left and x and y) then return end
    scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScrollRange() or 0, y - top - ROOM)))
    on.glow = on.glow or content:CreateTexture(nil, "BACKGROUND")
    local glow = on.glow
    glow:SetColorTexture(GLOW[1], GLOW[2], GLOW[3], GLOW[4])
    glow:ClearAllPoints()
    glow:SetPoint("TOPLEFT", content, "TOPLEFT", left - x - PAST, top - y + PAST)
    glow:SetSize(right - left + PAST * 2, top - bottom + PAST * 2)
    glow:SetAlpha(1)
    glow:Show()
    fade.t, fade.glow = 0, glow
    fade:Show()
end
S.Light = Light

-- goes to one: on this page at once, on another once the game has put that one up
function S.Go(entry)
    if entry.on ~= page and InCombatLockdown() then return ns.Warn(TEXT.fight) end
    main.box:SetText("")
    main.box:ClearFocus()
    S.Show()
    if entry.on == page then return Light(entry) end
    local sub = entry.open()
    if not (sub and sub.GetID and Settings and Settings.OpenToCategory) then return end
    going = entry
    Settings.OpenToCategory(sub:GetID())
end

-- a page while the list is over it: there still, unseen and out of the mouse's reach (hidden, it would end what it does
-- as it is put away)
local function Cover(one, on)
    local under = one.page
    if not under then return end
    under.scroll:SetAlpha(on and 0 or 1)
    if under.bar then under.bar:SetAlpha(on and 0 or 1) end
end
local function RowTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.entry.name)
    local tip = Tip(self.entry)
    if tip then GameTooltip:AddLine(tip, 1, 1, 1, true) end
    GameTooltip:Show()
end
local function Row(one, i)
    local list = one.list
    local row = list.rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, list.content)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", list.content, "TOPLEFT", EDGE, -GAP - (i - 1) * ROW_H)
    row:SetPoint("RIGHT", list.content, "RIGHT", -EDGE, 0)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.where = row:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    row.where:SetPoint("RIGHT", row, "RIGHT", -GAP, 0)
    row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.name:SetPoint("LEFT", row, "LEFT", GAP, 0)
    row.name:SetPoint("RIGHT", row.where, "LEFT", -GAP, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row:SetScript("OnClick", function(self) one.go(self.entry) end)
    row:SetScript("OnEnter", RowTip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    list.rows[i] = row
    return row
end
-- the list for what is typed now; too little typed, the page again
local function Show(one)
    local box, list = one.box, one.list
    local text = box:GetText() or ""
    local on = one.page ~= nil and #text:gsub("%s", "") >= LEAST
    Cover(one, on)
    list:SetShown(on)
    if not on then return end
    local found, by = one.find(text)
    list.content:SetHeight(math.max(1, #found) * ROW_H + 2 * GAP)
    list.scroll:SetVerticalScroll(0)
    for i = 1, math.max(#list.rows, #found) do
        local row, entry = Row(one, i), found[i]
        row.entry = entry
        row:SetShown(entry ~= nil)
        if entry then
            local needs = entry.at and select(3, entry.at())
            -- (found by a choice of it: that choice after its name)
            local choice = by and by[entry]
            row.name:SetText(choice and TEXT.byChoice:format(entry.name, tostring(choice)) or entry.name)
            row.where:SetText(needs or entry.on.name or "")
        end
    end
    list.none:SetShown(#found == 0)
end
function S.Show() Show(main) end

local function Build(one, over)
    if one.box then return end
    local made, box = pcall(CreateFrame, "EditBox", nil, over, "SearchBoxTemplate")
    if not made or not box then box = CreateFrame("EditBox", nil, over, "InputBoxTemplate") end
    box:SetSize(BOX_W, BOX_H)
    box:SetAutoFocus(false)
    if box.Instructions then box.Instructions:SetText(TEXT.prompt) end
    local list = CreateFrame("Frame", nil, over)
    one.box, one.list = box, list
    box:HookScript("OnTextChanged", function() Show(one) end)
    box:SetScript("OnEnterPressed", function()
        local first = list:IsShown() and list.rows[1]
        if first and first.entry then one.go(first.entry) end
    end)
    box:SetScript("OnEscapePressed", function(self)
        if self:GetText() ~= "" then self:SetText("") else self:ClearFocus() end
    end)
    list:Hide()
    list.rows = {}
    -- Results scroll independently of the settings behind them.
    list:EnableMouse(true)
    ns.OptionsScroller(list)
    list.none = list:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    list.none:SetPoint("TOPLEFT", list, "TOPLEFT", EDGE + GAP, -GAP * 2)
    list.none:SetText(TEXT.none)
end

-- The box for one window of settings: at the top right of `over`, its list over `view` (which scrolls), looking through
-- what `gather` gives at each asking. One picked is scrolled to and lit. Gives back its `box`, `list` and `Clear`.
function S.Window(over, view, gather)
    local one = { page = view }
    function one.find(text) return S.Find(text, gather()) end
    function one.Clear()
        one.box:SetText("")
        one.box:ClearFocus()
        Show(one)
    end
    function one.go(entry)
        one.Clear()
        Light(entry)
    end
    Build(one, over)
    one.box:SetPoint("TOPRIGHT", over, "TOPRIGHT", 0, 0)
    one.list:SetAllPoints(view)
    one.list:SetFrameLevel((view.scroll:GetFrameLevel() or 1) + 50)
    return one
end

-- A page of the addon's came up (ns.OptionsPageShown): the box goes over its top right, what it scrolls under it
function S.On(shown)
    if not (shown and shown.scroll) then return end
    if page then Cover(main, false) end
    page, main.page = shown, shown
    main.find, main.go = S.Find, S.Go
    Build(main, shown)
    local box, list = main.box, main.list
    S.box, S.list = box, list
    shown.scroll:SetPoint("TOPLEFT", shown, "TOPLEFT", 0, -ROOM)
    box:SetParent(shown)
    box:ClearAllPoints()
    box:SetPoint("TOPRIGHT", shown, "TOPRIGHT", -BAR_ROOM, -BOX_DOWN)
    box:SetText("")
    box:Show()
    list:SetParent(shown)
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT", shown, "TOPLEFT", 0, -ROOM)
    list:SetPoint("BOTTOMRIGHT", shown, "BOTTOMRIGHT")
    list:SetFrameLevel((shown.scroll:GetFrameLevel() or 1) + 50)
    S.Show()
    if not going then return end
    local entry = going
    going = nil
    -- once the page has been measured
    if entry.on == shown then
        C_Timer.After(0, function() if page == shown and shown:IsVisible() then Light(entry) end end)
    end
end
