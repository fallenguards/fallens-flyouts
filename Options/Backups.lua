local _, ns = ...
-- luacheck: read globals CreateFrame UIParent InCombatLockdown C_Timer Settings date FallensFlyoutsDB

-- Backups page (/ff backups): deleted flyouts kept 30 days and snapshots, each restored by one click.
-- A restore only adds back what is missing, so it asks nothing first.
local B = {}
ns.BackupsUI = B
local P = ns.Profiles

local TEXT = {
    title = "Backups",
    intro = "Copies of your flyouts that the addon keeps for you. Restore brings back only what is missing: nothing "
        .. "you have now is changed or removed.",
    binHead = "Deleted flyouts",
    binNote = "Each is kept for 30 days.",
    snapHead = "Snapshots",
    snapNote = "All your flyouts and where each character has them on its bars: one a day when they changed (the 5 "
        .. "newest and two older ones), and one right before each import or restore.",
    none = "None.",
    restore = "Restore",
    flyout = "Flyout",
    flyouts = "%d flyouts",
    oneFlyout = "1 flyout",
    -- why one was deleted (P.HANDS, and what else keeps one out of sight)
    why = {
        x = "Deleted",
        icons = "Its icons taken out",
        letgo = "Dragged off the bars",
        unbind = "Unbound and removed",
        kind = "Its automatic kind deleted",
        damaged = "Could not be read",
        import = "Replaced by an import",
    },
    kinds = { day = "Daily", import = "Before an import", restore = "Before a restore" },
    note = "%s, %s",
    back = "Restored: %d in Your Flyouts, %d on bars.",
    nothing = "Nothing was missing: all of it is here already.",
    fight = "Flyouts change only out of a fight.",
}
B.TEXT = TEXT

local EDGE, GAP, LINE = 16, 8, 22
-- a row: as tall as the icon picker's buttons, its icon, the room between its parts, its Restore button's width
local ROW_H, ICON, ROW_GAP, BUTTON_W = 36, 32, 6, 100
-- the question mark the game shows for a picture it has not
local UNKNOWN = 134400

local page, built
-- the rows, each kind made once and used again at every look
local binRows, snapRows = {}, {}

-- a time as the player reads it: Dec 14, 8:15 PM
local function When(at)
    if type(at) ~= "number" or at <= 0 or type(date) ~= "function" then return "" end
    local text = date("%b %d, %I:%M %p", at) or ""
    return (text:gsub(" 0(%d)", " %1"))
end

local function Name(flyout)
    if type(flyout.name) == "string" and flyout.name ~= "" then return flyout.name end
    local lead = type(flyout.main) == "table" and flyout.main or (type(flyout.entries) == "table" and flyout.entries[1])
    local ok, name = pcall(function() return lead and ns.Flyouts.Name(lead) end)
    if ok and type(name) == "string" and name ~= "" then return name end
    return TEXT.flyout
end

local function Picture(flyout)
    if flyout.icon then return flyout.icon end
    local lead = type(flyout.main) == "table" and flyout.main or (type(flyout.entries) == "table" and flyout.entries[1])
    local ok, icon = pcall(function() return lead and ns.Flyouts.Icon(lead) end)
    return ok and icon or UNKNOWN
end

local function Count(n) return n == 1 and TEXT.oneFlyout or TEXT.flyouts:format(n or 0) end

-- what a restore did, said on the page under its words
local function Said(flyouts, spots)
    page.said:SetText(flyouts + spots > 0 and TEXT.back:format(flyouts, spots) or TEXT.nothing)
    page.said:Show()
end

local function Restore(row)
    if InCombatLockdown() then return ns.Warn(TEXT.fight) end
    local flyouts, spots
    if row.bin then
        flyouts, spots = P.Unbin(row.bin)
    elseif row.snapshot then
        flyouts, spots = P.Restore(row.snapshot)
    end
    if not flyouts then return end
    Said(flyouts, spots)
    B.Refresh()
end

-- one row: its picture (a deleted flyout's), its name and a gray note under it, and Restore at its right
local function Row(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(ROW_H)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON, ICON)
    row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.name:SetJustifyH("LEFT")
    row.note = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    row.note:SetJustifyH("LEFT")
    row.go = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.go:SetText(TEXT.restore)
    row.go:SetSize(BUTTON_W, LINE)
    row.go:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.go:SetScript("OnClick", function() Restore(row) end)
    row.name:SetPoint("RIGHT", row.go, "LEFT", -ROW_GAP, 0)
    row.note:SetPoint("RIGHT", row.go, "LEFT", -ROW_GAP, 0)
    return row
end

-- the row's words, with its picture at its left or none
local function Lay(row, picture, name, note)
    row.name:ClearAllPoints()
    row.note:ClearAllPoints()
    if picture then
        row.icon:SetTexture(picture)
        row.icon:Show()
        row.name:SetPoint("BOTTOMLEFT", row.icon, "RIGHT", ROW_GAP, 1)
    else
        row.icon:Hide()
        row.name:SetPoint("BOTTOMLEFT", row, "LEFT", 0, 1)
    end
    row.name:SetPoint("RIGHT", row.go, "LEFT", -ROW_GAP, 0)
    row.note:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
    row.note:SetPoint("RIGHT", row.go, "LEFT", -ROW_GAP, 0)
    row.name:SetText(name)
    row.note:SetText(note)
end

-- a heading, the only gold on the page, with the game's line under it (ns.OptionsRule)
local function Heading(content, text, font)
    local head = content:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
    head:SetJustifyH("LEFT")
    head:SetText(text)
    ns.OptionsRule(head)
    return head
end

local function Words(content, font, text)
    local line = content:CreateFontString(nil, "ARTWORK", font)
    line:SetJustifyH("LEFT")
    line:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
    line:SetText(text or "")
    return line
end

function B.Build()
    if built then return end
    built = true
    if ns.Start then ns.Start() end
    local content = ns.OptionsScroller(page)
    page.head = Heading(content, TEXT.title, "GameFontNormalLarge")
    page.head:SetPoint("TOPLEFT", content, "TOPLEFT", EDGE, -EDGE)
    page.intro = Words(content, "GameFontHighlight", TEXT.intro)
    page.intro:SetPoint("TOPLEFT", page.head, "BOTTOMLEFT", 0, -GAP * 2)
    page.said = Words(content, "GameFontHighlight")
    page.said:SetPoint("TOPLEFT", page.intro, "BOTTOMLEFT", 0, -GAP)
    page.said:Hide()
    page.binHead = Heading(content, TEXT.binHead)
    page.binNote = Words(content, "GameFontDisableSmall", TEXT.binNote)
    page.binNote:SetPoint("TOPLEFT", page.binHead, "BOTTOMLEFT", 0, -GAP * 1.5)
    page.binNone = Words(content, "GameFontHighlight", TEXT.none)
    page.snapHead = Heading(content, TEXT.snapHead)
    page.snapNote = Words(content, "GameFontDisableSmall", TEXT.snapNote)
    page.snapNote:SetPoint("TOPLEFT", page.snapHead, "BOTTOMLEFT", 0, -GAP * 1.5)
    page.snapNone = Words(content, "GameFontHighlight", TEXT.none)
    page.content = content
end

-- the rows of one part under `above`, as many as there are; the lowest thing of the part
local function Part(rows, list, above, none, fill)
    local content = page.content
    for i, item in ipairs(list) do
        rows[i] = rows[i] or Row(content)
        local row = rows[i]
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, i == 1 and -GAP or -2)
        row:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
        fill(row, item, i)
        row:Show()
        above = row
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    none:ClearAllPoints()
    if #list == 0 then
        none:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -GAP)
        none:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
        none:Show()
        return none
    end
    none:Hide()
    return above
end

function B.Refresh()
    if not built then return end
    local db = FallensFlyoutsDB
    local kept = {}
    for i = 1, type(db) == "table" and type(db.bin) == "table" and #db.bin or 0 do
        local one = P.Binned(i)
        if one then kept[#kept + 1] = { at = one.at, why = one.why, flyout = one.flyout, index = i } end
    end
    page.binHead:ClearAllPoints()
    page.binHead:SetPoint("TOPLEFT", page.said:IsShown() and page.said or page.intro, "BOTTOMLEFT", 0, -GAP * 3)
    local last = Part(binRows, kept, page.binNote, page.binNone, function(row, one)
        row.bin, row.snapshot = one.index, nil
        Lay(row, Picture(one.flyout), Name(one.flyout), TEXT.note:format(TEXT.why[one.why] or TEXT.why.x, When(one.at)))
    end)
    page.snapHead:ClearAllPoints()
    page.snapHead:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -GAP * 3)
    page.last = Part(snapRows, P.Snapshots(), page.snapNote, page.snapNone, function(row, snap)
        row.bin, row.snapshot = nil, snap.snapshot
        Lay(row, nil, When(snap.at), TEXT.note:format(TEXT.kinds[snap.why] or TEXT.kinds.day, Count(snap.flyouts)))
    end)
    C_Timer.After(0, B.Fit)
end

function B.Fit()
    if page.content then ns.OptionsFit(page, page.last) end
end

B.binRows, B.snapRows = binRows, snapRows

page = CreateFrame("Frame")
page:Hide()
page.name = TEXT.title
page:SetScript("OnShow", function()
    B.Build()
    page.said:Hide()
    B.Refresh()
    ns.OptionsPageShown(page)
end)
page:SetScript("OnHide", ns.OptionsPageHidden)
B.page = page

-- listed by Options/Auto.lua after the Profiles page, before Feedback
function B.Register()
    if Settings and Settings.RegisterCanvasLayoutSubcategory and ns.OptionsCategory then
        B.category = Settings.RegisterCanvasLayoutSubcategory(ns.OptionsCategory, page, TEXT.title)
    end
end

-- /ff backups
function B.Open()
    if InCombatLockdown() then return ns.Warn(TEXT.fight) end
    local sub = B.category
    if sub and sub.GetID and Settings.OpenToCategory then
        Settings.OpenToCategory(sub:GetID())
    else
        ns.OpenOptions()
    end
end
