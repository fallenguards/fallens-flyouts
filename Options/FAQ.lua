local _, ns = ...
-- luacheck: read globals CreateFrame InCombatLockdown Settings

-- FAQ page (/ff faq): what players ask, and how each is done. A box over the questions narrows them as it is typed in.
-- A setting named in an answer is in quotes, word for word as its page shows it (a test holds each to that). Each
-- question asks how, so that its answer begins with the doing.
local Q = {}
ns.FAQUI = Q

-- how a setting for every flyout is set for one flyout alone: said in every answer that names one
local ONE = " For one flyout, right-click its button and set %s on the \"Settings (this flyout)\" tab."

local TEXT = {
    title = "FAQ",
    head = "Frequently asked questions",
    search = "Search the questions",
    none = "No question matches.",
    fight = "The settings open only out of a fight.",
    -- each: the question, its answer, and words to find it by that neither holds
    list = {
        { q = "How do I make a flyout?",
            a = "Drag a spell, item, macro, mount, pet or gear set onto the \"+\" that shows on a bar button that "
                .. "already holds something. To add more, drag onto the flyout's \"+\" again.",
            find = "create new add stack" },
        { q = "How do I change which way a flyout opens?",
            a = "For all of them, or bar by bar, set \"Flyout direction\" on the General page. For one flyout, "
                .. "open it and drag the arrows at its far end, or right-click its button and set \"Direction\" on "
                .. "the \"Settings (this flyout)\" tab.",
            find = "left right up down orientation turn sideways" },
        { q = "How do I make a flyout's button show the ability I used last?",
            a = "Turn on \"Show the last used ability on its button\" on the General page. With \"Scroll on its "
                .. "button to change the ability shown\", the mouse wheel changes it too. For one flyout, right-click "
                .. "its button and pick \"Last used ability\", the first choice in its row of icons. Its mouse wheel "
                .. "is \"Mouse wheel action\" on the \"Settings (this flyout)\" tab.",
            find = "main icon swap replace remember" },
        { q = "How do I make one click use what the button shows, and another click open the flyout?",
            a = "Under \"Keybind and clicks\" on the General page, in the \"Flyout button\" column, set "
                .. "\"Left-click action\" to \"Casts the ability shown\" and \"Right-click action\" to \"Opens the "
                .. "flyout\". To choose what the button shows without casting it, see the next answer."
                .. ONE:format("the same rows under \"Flyout button\""),
            find = "left right mouse potion food drink use list" },
        { q = "How do I pick an ability from a flyout without casting it?",
            a = "Under \"Keybind and clicks\", in the \"Flyout's inner abilities\" column, set a click to "
                .. "\"Puts it on the button\". That click then puts the ability on the flyout's button and casts "
                .. "nothing. The flyout's button then shows the ability you put there."
                .. ONE:format("the same rows under \"Flyout's inner abilities\""),
            find = "select choose rotate chosen" },
        { q = "How do I make a flyout's key cast something instead of opening it?",
            a = "Under \"Keybind and clicks\" on the General page, set \"Keybind action\" to \"Casts the "
                .. "ability shown\", \"Casts its icons in sequence\" or \"Casts a random icon\"."
                .. ONE:format("\"Keybind action\""),
            find = "castsequence macro mount random keybind" },
        { q = "How do I make a flyout's key cast on a tap and open the flyout when held?",
            a = "Under \"Keybind and clicks\" on the General page, set \"Keybind action\" to \"Casts on tap, opens "
                .. "on hold\". A tap of the key then casts the ability the button shows, as the key is let go. Held a "
                .. "moment longer, the flyout opens while the key stays down: press another ability's key, or "
                .. "let go to close it with nothing cast."
                .. ONE:format("\"Keybind action\""),
            find = "tap hold press release quick long" },
        { q = "How do I copy my flyouts to my other spec, or to another character?",
            a = "On the Your Flyouts page, pick the spec or character in \"Copy bars from\" and press Copy. Its "
                .. "flyouts go on the same buttons of the bars you are on.",
            find = "dual spec talents paste alt" },
        { q = "How do I move my flyouts to another computer, or give them to a friend?",
            a = "\"Export and import\" on the Your Flyouts page makes a code of them, and takes one in.",
            find = "share string account backup" },
        { q = "How do I stop a dragged ability from changing my flyouts?",
            a = "\"Lock flyouts\" on the General page, or /ff lock, locks them all. To lock one, right-click its "
                .. "button and set \"Lock\" on the \"Settings (this flyout)\" tab.",
            find = "accident overwrite protect unlock" },
        { q = "How do I keep a flyout open so that I can cast several things from it?",
            a = "Turn on \"Keep a flyout open after casting from it\" on the General page. Its key, a click on "
                .. "its button or Escape closes it." .. ONE:format("\"Casting from it\""),
            find = "buffs spam sticky" },
        { q = "How do I keep several flyouts open at once?",
            a = "Turn on \"Keep a flyout open when another opens\" on the General page."
                .. ONE:format("\"Another flyout opens\""),
            find = "multiple many simultaneously" },
        { q = "How do I make a flyout close by itself?",
            a = "On the General page, \"Close a flyout left open\" closes it after the time you set, \"Click "
                .. "elsewhere to shut a flyout\" at a click off it, and \"Press another ability's key to shut a "
                .. "flyout\" at another key."
                .. ONE:format("\"Left open\", \"Click elsewhere\" or \"Another ability's key\""),
            find = "auto close timer seconds outside" },
        { q = "How do I make a flyout open when my mouse is over its button?",
            a = "Turn on \"Open a flyout on mouseover\" on the General page. It can ask for Alt, Ctrl or Shift "
                .. "held with it." .. ONE:format("\"On mouseover\""),
            find = "hover modifier" },
        { q = "How do I change the keys that pick the abilities in a flyout?",
            a = "On the Keybindings page, set the key for each spot of every flyout, or a key of its own for one "
                .. "ability of one flyout. For one flyout, its keys are also under \"Icon keys\" on the \"Settings "
                .. "(this flyout)\" tab of the window a right-click on its button opens.",
            find = "1 2 3 rebind hotkey mouse button" },
        { q = "How do I hide the keys on the abilities, or give them none?",
            a = "On the Keybindings page, \"Show keys on flyout icons\" hides the keys shown, and with "
                .. "\"Automatically keybind flyouts\" off the abilities have no keys and are picked with the mouse."
                .. ONE:format("\"Keys on icons\" or \"Automatic keybinds\""),
            find = "legibility text numbers" },
        { q = "How do I make a flyout that fills itself with my food, potions or quest items?",
            a = "The Automatic Flyouts page has ready-made flyouts that keep themselves filled with what you "
                .. "have. Drag one onto a bar. You can make your own there from any mix of kinds.",
            find = "consumables bags autobar preset professions hearthstone markers" },
        { q = "How do I make a flyout of only some of my items, such as my health potions?",
            a = "The Automatic Flyouts page has \"Health Potions\" and \"Mana Potions\" ready-made. For anything "
                .. "else, under \"Make Your Own\" there, tick a kind and type a word its items say in \"Must say\", "
                .. "such as protection for your protection potions. \"Holds now\" shows what it would hold, and a "
                .. "click on an item there leaves that one out.",
            find = "filter words narrow custom only some exclude leave out healing mana potion" },
        { q = "How do I make the item counts on the icons easier to read?",
            a = "Raise \"Item count size\" on the General page." .. ONE:format("\"Item counts\""),
            find = "stack number quantity font text larger bigger" },
        { q = "How do I change a flyout's icon, or give it a name?",
            a = "Right-click its bar button. Its editor opens, with its icon, its name and settings of its own.",
            find = "rename picture macro window" },
        { q = "How do I give one flyout settings of its own?",
            a = "Right-click its bar button and go to the \"Settings (this flyout)\" tab. A setting left on "
                .. "Default follows the General page.",
            find = "separate single one only different" },
        { q = "How do I make a flyout a ring instead of a row?",
            a = "Set \"Flyout style\" on the General page to \"Radial at its button\" or \"Radial at the "
                .. "mouse\"." .. ONE:format("\"Flyout style\""),
            find = "radial circle wheel pie" },
        { q = "How do I use it with a controller?",
            a = "Bind an ability onto a button that already holds one and choose Add to Flyout. The Controller "
                .. "page has the settings for it.",
            find = "gamepad pad d-pad" },
        { q = "My flyouts are gone. How do I get them back?",
            a = "The Backups page keeps each deleted flyout for 30 days, and a snapshot of all of them for each "
                .. "day they changed. \"Restore\" brings back only what is missing.",
            find = "disappeared lost deleted reset recover" },
    },
}
Q.TEXT = TEXT

local EDGE, GAP = 16, 8
local BOX_W, BOX_H = 240, 20
-- the page's name in the game's list of the addon's pages: green, as a page of help
local LISTED = "|cff40e040%s|r"

local page, built
local rows = {}

-- The questions that hold every word typed, in their own order; all of them with nothing typed.
function Q.Find(text)
    local words = {}
    for word in tostring(text or ""):lower():gmatch("%S+") do words[#words + 1] = word end
    local out = {}
    for i, entry in ipairs(TEXT.list) do
        entry.all = entry.all or (entry.q .. " " .. entry.a .. " " .. (entry.find or "")):lower()
        local fits = true
        for _, word in ipairs(words) do fits = fits and entry.all:find(word, 1, true) ~= nil end
        if fits then out[#out + 1] = i end
    end
    return out
end

-- the page scrolls as far as its last question in view
function Q.Fit()
    if page.content and page.last then ns.OptionsFit(page, page.last) end
end

-- The questions the box's words leave, each under the one before; a line where none is left.
function Q.Refresh()
    if not built then return end
    local shown = {}
    for _, i in ipairs(Q.Find(page.box:GetText())) do shown[i] = true end
    local above = page.under
    for i, row in ipairs(rows) do
        row.q:SetShown(shown[i] == true)
        row.a:SetShown(shown[i] == true)
        if shown[i] then
            row.q:ClearAllPoints()
            row.q:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -GAP * 2)
            row.q:SetPoint("RIGHT", page.content, "RIGHT", -EDGE, 0)
            above = row.a
        end
    end
    page.none:SetShown(above == page.under)
    page.last = above == page.under and page.none or above
    Q.Fit()
end

local function Words(parent, font, text)
    local line = parent:CreateFontString(nil, "ARTWORK", font)
    line:SetJustifyH("LEFT")
    line:SetText(text or "")
    return line
end

function Q.Build()
    if built then return end
    built = true
    if ns.Start then ns.Start() end
    local content = ns.OptionsScroller(page)
    page.content = content
    page.head = Words(content, "GameFontNormalLarge", TEXT.head)
    page.head:SetPoint("TOPLEFT", content, "TOPLEFT", EDGE, -EDGE)
    ns.OptionsRule(page.head)
    -- the game's search box, else its plain one
    local made, box = pcall(CreateFrame, "EditBox", nil, content, "SearchBoxTemplate")
    if not made or not box then
        box = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
        box:SetScript("OnEscapePressed", box.ClearFocus)
    end
    box:SetSize(BOX_W, BOX_H)
    box:SetAutoFocus(false)
    box:SetPoint("TOPLEFT", page.head, "BOTTOMLEFT", 4, -GAP * 2.5)
    if box.Instructions then box.Instructions:SetText(TEXT.search) end
    box:HookScript("OnTextChanged", function() Q.Refresh() end)
    page.box = box
    -- what the questions hang under: at the page's own left edge, under the box
    page.under = CreateFrame("Frame", nil, content)
    page.under:SetSize(1, 1)
    page.under:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -4, 0)
    for i, entry in ipairs(TEXT.list) do
        local q = Words(content, "GameFontNormal", entry.q)
        local a = Words(content, "GameFontHighlight", entry.a)
        a:SetPoint("TOPLEFT", q, "BOTTOMLEFT", 0, -GAP / 2)
        a:SetPoint("RIGHT", content, "RIGHT", -EDGE, 0)
        rows[i] = { q = q, a = a }
    end
    page.none = Words(content, "GameFontDisable", TEXT.none)
    page.none:SetPoint("TOPLEFT", page.under, "BOTTOMLEFT", 0, -GAP * 2)
    page.rows = rows
    Q.Refresh()
end

page = CreateFrame("Frame")
page:Hide()
page.name = LISTED:format(TEXT.title)
page:SetScript("OnShow", function()
    Q.Build()
    Q.Refresh()
    ns.OptionsPageShown(page)
end)
page:SetScript("OnHide", ns.OptionsPageHidden)
Q.page = page

-- listed by Options/Auto.lua after Backups, before Feedback
function Q.Register()
    if Settings and Settings.RegisterCanvasLayoutSubcategory and ns.OptionsCategory then
        Q.category = Settings.RegisterCanvasLayoutSubcategory(ns.OptionsCategory, page, page.name)
    end
end

-- /ff faq
function Q.Open()
    if InCombatLockdown() then return ns.Warn(TEXT.fight) end
    local sub = Q.category
    if sub and sub.GetID and Settings.OpenToCategory then
        Settings.OpenToCategory(sub:GetID())
    else
        ns.OpenOptions()
    end
end
