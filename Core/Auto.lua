local _, ns = ...
-- luacheck: globals FallensFlyoutsDB
-- luacheck: read globals C_Container C_Item C_Spell C_Timer Enum CreateFrame InCombatLockdown UnitLevel issecretvalue
-- luacheck: read globals CreateMacro GetMacroInfo PickupMacro ClearCursor NUM_TOTAL_EQUIPPED_BAG_SLOTS NUM_BAG_SLOTS
-- luacheck: read globals DeleteMacro EditMacro GetFlyoutInfo GetFlyoutSlotInfo IsPlayerSpell UnitClass UnitFactionGroup
-- luacheck: read globals C_QuestLog GetQuestLogSpecialItemInfo GetNumQuestLogEntries
-- luacheck: read globals WOW_PROJECT_ID WOW_PROJECT_BURNING_CRUSADE_CLASSIC PetHasActionBar geterrorhandler

-- Auto flyouts fill from the bags by kind; each sits on the bar as one of the addon's macros.
-- A custom kind combines several kinds (food and drink, say) in one flyout, narrowed where the player says so by
-- words its items must or must not say and by items left out of it. Another addon can give a kind of its own
-- (FallensFlyoutsAPI.AutoKind).
local A = {}
ns.Auto = A
local F = ns.Flyouts

-- the game's numbers for a consumable and its kinds, should its own lists be missing
local CONSUMABLE = 0
-- and for a quest item
local QUEST = 12
local SUB = { Potion = 1, Elixir = 2, Flasksphials = 3, Scroll = 4, Fooddrink = 5, Bandage = 7 }
-- the game numbers its kinds of consumable from 0; this far they are asked for where its list is missing
local SUB_LAST = 12
-- a kind the game keeps only for old items says so in its name
local OLD = "OBSOLETE"
-- Food and drink are one kind to the game. They are told apart by what using one casts: a drink casts a spell
-- with this spell's name ("Drink", in the client's own language), or with its icon.
local DRINK = 430
-- a line of a macro the game passes over: it says the macro is ours, and of which kind
local MARK = "#fallensflyouts "
-- how many names are tried for a kind's macro when someone else's has the first
local NAMES = 3
-- how long word on items is waited for before the flyouts are worked out again
local WORD = 0.3
-- A kind of the player's own: what its id begins with, how many there may be (one row of the settings
-- page), the most letters a macro's name takes, and the icon of one whose parts have none (the game's
-- question mark).
local MIX, MIX_MOST, NAME_MOST, NO_ICON = "mix", 7, 16, 134400
-- how many words of each sort a kind of the player's own keeps, and the most letters of all of them typed
local WORDS_MOST, WORDS_LONG = 8, 80
-- the quest cup, or a note where the client has no cup
local QUEST_ICON = WOW_PROJECT_ID ~= nil and WOW_PROJECT_ID == WOW_PROJECT_BURNING_CRUSADE_CLASSIC and 134331 or 236669
-- Each kind: bar name, icon, the game's item subtype; `drink` marks the two that share one.
-- Quest items (`quest`) go by the game's word on each item, not by a subtype, and only those that can be used.
-- Mage portals and teleports are spells read from the game's own flyouts (`flyouts`), one per faction.
-- Markers are the game's own, always all of them (`fixed`: their icon kind, `list`: their numbers; `needs`: a call
-- the client must have). `more`: offered on the settings page, not in the first-install window.
-- A kind of things listed by number holds those the character has: `spells` (each by its name here, the one of that
-- name the character knows: a profession's own rank, none that is passive), `items` in the bags, `toys` owned.
-- The pet's bar (`pets`): what its ten slots hold now, for a class that has a pet or anyone with a pet's bar.
-- Professions: each with what goes with it (Disenchant, Milling, Prospecting, Smelting, the campfire, Survey).
-- Hearthstones: the stone, the toys that take its place, and a shaman's Astral Recall.
-- Health and mana potions (`gives`): the potions that give one or the other, by item from the client's own tables
-- (Core/Potions.lua).
local KINDS = {
    { id = "food", name = "Food", icon = 133952, sub = "Fooddrink", drink = false },
    { id = "drink", name = "Drink", icon = 132793, sub = "Fooddrink", drink = true },
    { id = "potions", name = "Potions", icon = 134829, sub = "Potion" },
    { id = "healthpotions", name = "Health Potions", icon = 134834, gives = "health", more = true },
    { id = "manapotions", name = "Mana Potions", icon = 134856, gives = "mana", more = true },
    { id = "elixirs", name = "Elixirs", icon = 134843, sub = "Elixir" },
    { id = "flasks", name = "Flasks", icon = 134842, sub = "Flasksphials" },
    { id = "scrolls", name = "Scrolls", icon = 134938, sub = "Scroll" },
    { id = "bandages", name = "Bandages", icon = 133685, sub = "Bandage" },
    { id = "quest", name = "Quest Items", icon = QUEST_ICON, quest = true, usable = true },
    { id = "portals", name = "Portals", flyouts = { Alliance = 248, Horde = 249 }, class = "MAGE" },
    { id = "teleports", name = "Teleports", flyouts = { Alliance = 250, Horde = 251 }, class = "MAGE" },
    { id = "markers", name = "Target Markers", icon = 137008, fixed = "marker", list = { 1, 2, 3, 4, 5, 6, 7, 8 },
        more = true },
    { id = "worldmarkers", name = "World Markers", icon = 137006, fixed = "worldmarker",
        list = { 1, 2, 3, 4, 5, 6, 7, 8, 0 }, needs = "PlaceRaidMarker", more = true },
    { id = "pet", name = "Pet Commands", icon = 132152, fixed = "pet", list = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 },
        pets = true, more = true },
    { id = "professions", name = "Professions", more = true, spells = { 2259, 2018, 7411, 13262, 4036, 45357, 51005,
        25229, 31252, 2108, 3908, 2575, 2656, 2366, 8613, 2550, 818, 3273, 7620, 78670, 80451 } },
    { id = "hearthstones", name = "Hearthstones", icon = 134414, more = true, items = { 6948 }, spells = { 556 },
        toys = { 110560, 140192, 54452, 64488, 93672, 142542, 162973, 163045, 165669, 165670, 165802, 166746, 166747,
            168907, 172179, 180290, 182773, 183716, 184353, 188952, 190196, 190237, 193588, 200630, 206195, 208704,
            209035, 210455, 212337, 228940, 235016, 236687, 245970, 246565, 257736, 263933, 265100, 281136, 281615,
            288912 } },
}
local TEXT = {
    fight = "Flyouts change only out of a fight.",
    full = "Your macro list is full: the flyout needs one macro of its own.",
    none = "Tick at least one kind first.",
    most = "There is room for no more flyouts of your own. Delete one first.",
    more = " +%d",
    both = "%s/%s",
    usable = "Any usable item",
}
A.KINDS, A.TEXT, A.MARK, A.MIX_MOST = KINDS, TEXT, MARK, MIX_MOST

local byId = {}
for _, kind in ipairs(KINDS) do byId[kind.id] = kind end
-- the kinds a flyout of the player's own can hold: the ones above, then the game's other kinds of
-- consumable, each under the game's own name
local parts, partOf
-- the kinds of the player's own, and the saved list they were read from
local mixes, mixesOf

-- the items the game still owes word on: the lists are worked out again when it comes
local owed, queued = {}, false
-- the level a level-up just named: the game's own answer can lag behind it
local grown = 0
local events = CreateFrame("Frame")

local function Hidden(v) return issecretvalue ~= nil and issecretvalue(v) end

-- The spells of a kind the game keeps in flyouts of its own, in the game's order, this side's first, each
-- once (both sides' teleports hold Dalaran); with `known`, those this character knows.
local function Spells(kind, known)
    local out, seen, ids = {}, {}, {}
    if not (kind.flyouts and GetFlyoutInfo and GetFlyoutSlotInfo) then return out end
    local side = UnitFactionGroup and UnitFactionGroup("player")
    if kind.flyouts[side] then ids[1] = kind.flyouts[side] end
    local others = {}
    for name, id in pairs(kind.flyouts) do
        if name ~= side then others[#others + 1] = id end
    end
    table.sort(others)
    for _, id in ipairs(others) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do
        local ok, _, _, slots = pcall(GetFlyoutInfo, id)
        for slot = 1, (ok and not Hidden(slots) and type(slots) == "number") and slots or 0 do
            local got, spell, _, isKnown = pcall(GetFlyoutSlotInfo, id, slot)
            if got and not Hidden(spell) and type(spell) == "number" and not seen[spell] then
                local mine = not Hidden(isKnown) and isKnown == true
                if not mine and IsPlayerSpell then
                    local has = IsPlayerSpell(spell)
                    mine = not Hidden(has) and has == true
                end
                if mine or not known then
                    seen[spell] = true
                    out[#out + 1] = spell
                end
            end
        end
    end
    return out
end

-- The spells of a kind listed by number that this character knows, in the list's order (`all`: every one the client
-- has a name for). A spell is asked for by its name, as a macro would: the game answers with the one the character has.
-- `wears`: a spell so found whose own picture is another than the listed one's wears the listed one's. A client's own
-- profession spells can share one stand-in picture; the listed spell has the profession's.
local wears = {}
local function Named(kind, all)
    local out, seen = {}, {}
    for _, base in ipairs(kind.spells or {}) do
        local name = C_Spell.GetSpellName(base)
        local found = base
        if not all then
            found = not Hidden(name) and type(name) == "string" and C_Spell.GetSpellIDForSpellIdentifier
                and C_Spell.GetSpellIDForSpellIdentifier(name) or nil
            if Hidden(found) or type(found) ~= "number" then found = nil end
            local mine = found and IsPlayerSpell and IsPlayerSpell(found)
            if Hidden(mine) or mine ~= true then found = nil end
            local passive = found and C_Spell.IsSpellPassive and C_Spell.IsSpellPassive(found)
            if not Hidden(passive) and passive == true then found = nil end
        elseif Hidden(name) or type(name) ~= "string" or name == "" then
            found = nil
        end
        if found and not seen[found] then
            seen[found] = true
            out[#out + 1] = found
            if found ~= base then
                local listed, own = C_Spell.GetSpellTexture(base), C_Spell.GetSpellTexture(found)
                local known = not Hidden(listed) and type(listed) == "number" and not Hidden(own)
                wears[found] = known and listed ~= own and listed or nil
            end
        end
    end
    return out
end

-- a kind of spells takes the icon of the first it holds, else of the first of this side's (or of its list)
local function Dress(kind)
    if kind.icon and kind.icon ~= NO_ICON then return end
    if not kind.flyouts and not kind.spells then return end
    local first = Spells(kind, true)[1] or Spells(kind)[1] or Named(kind)[1] or Named(kind, true)[1]
    local icon = first and (wears[first] or C_Spell.GetSpellTexture(first))
    kind.icon = (not Hidden(icon) and type(icon) == "number") and icon or NO_ICON
end

-- the icon of a flyout's entry, a spell's or an item's
local function EntryIcon(entry)
    if not entry then return nil end
    local icon
    if entry.picture then
        icon = entry.picture
    elseif entry.kind == "spell" then
        icon = C_Spell.GetSpellTexture(entry.id)
    elseif C_Item.GetItemIconByID then
        icon = C_Item.GetItemIconByID(entry.id)
    end
    if Hidden(icon) or type(icon) ~= "number" then return nil end
    return icon
end

-- whether this character has a use for a kind: a mage's are a mage's alone, some need a call of the client's, and
-- the pet's bar a pet
local PET_CLASSES = { HUNTER = true, WARLOCK = true, DEATHKNIGHT = true }
function A.Fits(kind)
    if kind and kind.needs and _G[kind.needs] == nil then return false end
    if kind and kind.pets then
        local _, class = UnitClass("player")
        if PET_CLASSES[class] then return true end
        local bar = PetHasActionBar and PetHasActionBar()
        return not Hidden(bar) and bar == true
    end
    if not (kind and kind.class) then return kind ~= nil end
    local _, class = UnitClass("player")
    return class == kind.class
end

local function Sub(name)
    local list = Enum and Enum.ItemConsumableSubclass
    return list and list[name] or SUB[name]
end

local function Consumable()
    return Enum and Enum.ItemClass and Enum.ItemClass.Consumable or CONSUMABLE
end

-- The kinds that can be ticked for a flyout of the player's own. The game's other kinds of consumable
-- are asked for by number and named by the game; one the shipped kinds stand for is left out, and so
-- is one the game has no name for or keeps only for old items.
function A.Parts()
    if parts then return parts end
    parts, partOf = {}, {}
    local taken, last = {}, SUB_LAST
    for _, kind in ipairs(KINDS) do
        -- (the game's own sets are whole as they are: no part of a flyout of the player's own)
        if not kind.fixed then parts[#parts + 1] = kind end
        taken[Sub(kind.sub) or -1] = true
    end
    for _, n in pairs(Enum and Enum.ItemConsumableSubclass or {}) do
        if type(n) == "number" and n > last then last = n end
    end
    if C_Item.GetItemSubClassInfo then
        for n = 0, last do
            local name = not taken[n] and C_Item.GetItemSubClassInfo(Consumable(), n)
            if not Hidden(name) and type(name) == "string" and name ~= "" and not name:find(OLD, 1, true) then
                -- of these only what can be used goes in: the game files things under them that cannot
                parts[#parts + 1] = { id = "sub" .. n, name = name, num = n, usable = true }
            end
        end
    end
    -- every item in the bags that has a use, whatever the game files it under: for words to narrow
    parts[#parts + 1] = { id = "usable", name = TEXT.usable, any = true, usable = true }
    for _, part in ipairs(parts) do partOf[part.id] = part end
    return parts
end

-- the shipped kinds offered to this character, each with its icon; `brief`: those of the first-install window
function A.Shown(brief)
    A.Parts()
    local out = {}
    for _, kind in ipairs(KINDS) do
        if A.Fits(kind) and not (brief and kind.more) then
            Dress(kind)
            out[#out + 1] = kind
        end
    end
    return out
end

function A.Part(id)
    A.Parts()
    return partOf[id]
end

-- as much of a name as fits in `room`, in whole letters
local function Short(name, room)
    if #name <= room then return name end
    local cut = room
    -- not through the middle of a letter of several bytes
    while cut > 0 and (name:byte(cut + 1) or 0) >= 128 and (name:byte(cut + 1) or 0) < 192 do cut = cut - 1 end
    return (name:sub(1, cut):gsub("%s+$", ""))
end

-- a name for a kind of the player's own, short enough for a macro: its one part's, both of two where
-- they fit, else the first and how many more
local function Title(ids, say)
    -- (narrowed by words: the first of them, its first letter a capital where it is a plain one)
    if say and say[1] then return Short(say[1]:sub(1, 1):upper() .. say[1]:sub(2), NAME_MOST) end
    local first, second = partOf[ids[1]], partOf[ids[2]]
    local name = first and first.name or MIX
    if #ids == 1 then return Short(name, NAME_MOST) end
    if #ids == 2 and second and #TEXT.both:format(name, second.name) <= NAME_MOST then
        return TEXT.both:format(name, second.name)
    end
    local more = TEXT.more:format(#ids - 1)
    return Short(name, NAME_MOST - #more) .. more
end

-- The words typed for a kind of the player's own, apart at commas, in small letters.
local function Words(text)
    local out = {}
    for word in (type(text) == "string" and text or ""):gmatch("[^,]+") do
        word = word:match("^%s*(.-)%s*$"):lower()
        if word ~= "" and #out < WORDS_MOST then out[#out + 1] = word end
    end
    return out
end
-- as typed, trimmed and no longer than is kept; nil for none
local function Typed(text)
    text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
    if text == "" then return nil end
    return Short(text, WORDS_LONG)
end
-- what a thing of a flyout is known by among those left out: "item:118"
local function OutKey(entry) return (entry.kind or "item") .. ":" .. entry.id end
-- the things left out, saved as a list of those keys, as a set
local function Outs(list)
    local out = {}
    for _, key in ipairs(type(list) == "table" and list or {}) do
        if type(key) == "string" then out[key] = true end
    end
    return out
end

-- a saved kind of the player's own as a kind like the shipped ones; nil for one whose parts are all gone
local function Own(saved)
    if type(saved) ~= "table" or type(saved.id) ~= "string" or type(saved.parts) ~= "table" then return nil end
    A.Parts()
    local ids, icon = {}, type(saved.icon) == "number" and saved.icon or nil
    for _, id in ipairs(saved.parts) do
        local part = partOf[id]
        if part then
            ids[#ids + 1] = id
            Dress(part)
            if part.icon ~= NO_ICON then icon = icon or part.icon end
        end
    end
    if #ids == 0 then return nil end
    local say, never = Words(saved.say), Words(saved.never)
    return { id = saved.id, name = saved.name or Title(ids, say), icon = icon or NO_ICON, parts = ids, own = true,
        say = say, never = never, out = Outs(saved.out), said = Typed(saved.say), nevered = Typed(saved.never) }
end

-- The kinds of the player's own, kept for the whole account as their macros are:
-- FallensFlyoutsDB.mixes = { next = n, list = { { id = "mix1", name = "Food/Drink", parts = { "food", "drink" },
-- say = "well fed", never = "alcohol", out = { "item:4536" } } } } (the last three only where given)
local function Mixes()
    local db = FallensFlyoutsDB
    if type(db) ~= "table" then return {} end
    if type(db.mixes) ~= "table" then db.mixes = {} end
    if type(db.mixes.list) ~= "table" then db.mixes.list = {} end
    if mixes and mixesOf == db.mixes.list then return mixes end
    -- read anew: the saved data is another than last time
    for _, kind in ipairs(mixes or {}) do byId[kind.id] = nil end
    mixes, mixesOf = {}, db.mixes.list
    for _, saved in ipairs(mixesOf) do
        local kind = Own(saved)
        if kind and not byId[kind.id] then
            mixes[#mixes + 1] = kind
            byId[kind.id] = kind
        end
    end
    return mixes
end
function A.Mixes() return Mixes() end

function A.Kind(id)
    Mixes()
    return byId[id]
end

-- Item facts kept once known: the game stops answering for items nothing has asked about.
local said = { drinks = {}, used = {}, levels = {}, text = {} }
-- the potions that give health, and those that give mana, on this client, by item; read once
local gives
local function Gives(what, item)
    if not gives then
        gives = {}
        for kind, by in pairs(ns.POTIONS or {}) do
            gives[kind] = {}
            for id in (by[WOW_PROJECT_ID] or ""):gmatch("%d+") do gives[kind][tonumber(id)] = true end
        end
        ns.POTIONS = nil
    end
    return gives[what] ~= nil and gives[what][item] == true
end
A.Gives = Gives
-- a text of the game's hidden in a fight kept an item's words from being read: read again when the fight ends
local veiled = false

-- Drink or not, by the cast spell's name, else its icon; nil until the game says.
-- Conjured Crystal Water casts Drink (22734) with icon 132805, unlike the other waters' 132794.
local function Drinks(item)
    local _, spell = C_Item.GetItemSpell(item)
    if Hidden(spell) or type(spell) ~= "number" then return said.drinks[item] end
    local name, drinkName = C_Spell.GetSpellName(spell), C_Spell.GetSpellName(DRINK)
    if not Hidden(name) and not Hidden(drinkName) and type(name) == "string" and name ~= "" and name == drinkName then
        said.drinks[item] = true
        return true
    end
    local texture, drink = C_Spell.GetSpellTexture(spell), C_Spell.GetSpellTexture(DRINK)
    if Hidden(texture) or Hidden(drink) or texture == nil or drink == nil then return said.drinks[item] end
    said.drinks[item] = texture == drink
    return texture == drink
end

-- the items the quest log has a button for, by number
local function LogItems()
    local out = {}
    -- the older clients have the count under another name
    local rows = C_QuestLog and C_QuestLog.GetNumQuestLogEntries or GetNumQuestLogEntries
    if not (GetQuestLogSpecialItemInfo and rows) then return out end
    local count = rows()
    for i = 1, (not Hidden(count) and type(count) == "number") and count or 0 do
        local ok, link = pcall(GetQuestLogSpecialItemInfo, i)
        local id = ok and not Hidden(link) and type(link) == "string" and tonumber(link:match("item:(%d+)"))
        if id then out[id] = true end
    end
    return out
end

-- whether what is in a bag slot is a quest item to the game
local function QuestSlot(bag, slot)
    if not C_Container.GetContainerItemQuestInfo then return false end
    local ok, info = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
    local is = ok and type(info) == "table" and info.isQuestItem
    return not Hidden(is) and is == true
end

-- Every different item in the bags. Second, asked for with `quest`: those that are quest items.
local function Bags(quest)
    local seen, out, quests = {}, {}, quest and LogItems() or {}
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local id = C_Container.GetContainerItemID(bag, slot)
            if not Hidden(id) and type(id) == "number" and not seen[id] then
                seen[id] = true
                out[#out + 1] = id
                if quest and QuestSlot(bag, slot) then quests[id] = true end
            end
        end
    end
    return out, quests
end

-- a number the game gave, or 0 for one it kept back or does not have yet
local function Count(v)
    if Hidden(v) or type(v) ~= "number" then return 0 end
    return v
end

-- Requests an item's data; returns its name, or nil until the game loads it.
-- What an item casts is unknown until GET_ITEM_INFO_RECEIVED, and food is told from drink by it.
local function Ask(item)
    if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, item) end
    return (C_Item.GetItemInfo(item))
end

-- While word is owed on an item the lists are worked out again by themselves, a few times at growing waits, in
-- case an item is loaded and no word of it comes. `looks` counts them since the bags last changed, so that an
-- item the game never loads is not looked for without end.
local AGAIN = { 0.5, 1, 2, 4, 8, 16 }
local looks, again = 0, false
local function Owes()
    pcall(events.RegisterEvent, events, "GET_ITEM_INFO_RECEIVED")
    if again or looks >= #AGAIN then return end
    looks, again = looks + 1, true
    C_Timer.After(AGAIN[looks], function()
        again = false
        A.Refresh()
    end)
end

-- What a thing says, in small letters: an item its name and its tooltip's lines, a spell its name. nil until the
-- game has an item's data (it is asked for), or while some of it is kept back.
local function Says(entry)
    if entry.kind == "spell" then
        local name = C_Spell.GetSpellName(entry.id)
        if Hidden(name) or type(name) ~= "string" then return nil end
        return name:lower()
    end
    if entry.kind ~= nil and entry.kind ~= "item" then return "" end
    local item = entry.id
    if said.text[item] then return said.text[item] end
    local lines, whole = F.ItemLines(item)
    if not lines then
        if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, item) end
        return nil
    end
    if not whole then
        veiled = true
        return nil
    end
    said.text[item] = table.concat(lines, "\n"):lower()
    return said.text[item]
end
-- Whether what a thing says passes a kind's words: none of those it must not say, and one of those it must, where
-- any are given.
local function Passes(text, kind)
    for _, word in ipairs(kind.never or {}) do
        if text:find(word, 1, true) then return false end
    end
    if not kind.say or #kind.say == 0 then return true end
    for _, word in ipairs(kind.say) do
        if text:find(word, 1, true) then return true end
    end
    return false
end

-- The items of one part among `bags` that a character of level `mine` can use, the best first.
-- Second: the game owes word on one of them.
local function Found(part, bags, mine, quests)
    if part.outside then
        -- another addon's: what its call gives now, each a spell, an item or a macro by number or name
        local all = {}
        local ok, list = xpcall(part.outside, geterrorhandler())
        for _, one in ipairs(ok and type(list) == "table" and list or {}) do
            local kind, id = type(one) == "table" and one.kind or nil, type(one) == "table" and one.id or nil
            if (kind == "item" or kind == "spell") and type(id) == "number" then
                all[#all + 1] = { kind = kind, id = id }
            end
        end
        return all, false
    end
    if part.fixed then
        local all, own = {}, ns.Bars.Kinds[part.fixed]
        for _, id in ipairs(part.list) do
            if own and own.Known(id) then all[#all + 1] = { kind = part.fixed, id = id } end
        end
        return all, false
    end
    if part.items or part.toys or part.spells then
        local all = {}
        for _, item in ipairs(part.items or {}) do
            local count = C_Item.GetItemCount(item)
            if not Hidden(count) and type(count) == "number" and count > 0 then all[#all + 1] = { id = item } end
        end
        for _, toy in ipairs(part.toys or {}) do
            if ns.Bars.OwnToy(toy) then all[#all + 1] = { id = toy } end
        end
        for _, spell in ipairs(Named(part)) do
            all[#all + 1] = { kind = "spell", id = spell, picture = wears[spell] }
        end
        return all, false
    end
    if part.flyouts then
        local spells = {}
        for _, spell in ipairs(Spells(part, true)) do spells[#spells + 1] = { kind = "spell", id = spell } end
        return spells, false
    end
    local want = part.num or Sub(part.sub)
    local found, short = {}, false
    for _, item in ipairs(bags) do
        local _, _, _, _, _, class, sub = C_Item.GetItemInfoInstant(item)
        local fits
        if part.quest then
            fits = quests[item] == true or (not Hidden(class) and class == QUEST)
        elseif part.any then
            fits = true
        elseif part.gives then
            fits = Gives(part.gives, item)
        else
            fits = not Hidden(class) and not Hidden(sub) and class == Consumable() and sub == want
        end
        if fits and part.drink ~= nil then
            local _, spell = C_Item.GetItemSpell(item)
            local drinks = Drinks(item)
            -- the game says nothing of it just now: it is asked about, and owed if it never said
            if Hidden(spell) or spell == nil then Ask(item) end
            if drinks == nil then owed[item], short = true, true end
            fits = drinks ~= nil and drinks == part.drink
        end
        if fits and part.usable then
            local _, spell = C_Item.GetItemSpell(item)
            if not Hidden(spell) and spell ~= nil then said.used[item] = true end
            fits = said.used[item] == true
            -- nothing to use, or an item the game has yet to load: that one is owed
            if not fits and Ask(item) == nil then owed[item], short = true, true end
        end
        if fits then
            local name, _, _, level, needs = C_Item.GetItemInfo(item)
            local was = said.levels[item]
            if name ~= nil then
                said.levels[item] = { Count(level), Count(needs) }
            elseif was then
                level, needs = was[1], was[2]
            else
                owed[item], short = true, true
            end
            needs = Count(needs)
            -- one for a higher level than this character's is left out
            if mine == 0 or needs <= mine then
                found[#found + 1] = { id = item, level = Count(level), needs = needs }
            end
        end
    end
    table.sort(found, function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        if a.needs ~= b.needs then return a.needs > b.needs end
        return a.id > b.id
    end)
    return found, short
end

-- The items of a kind in the bags that this character can use (for a kind of spells, the ones it knows), as a
-- flyout's entries: the best
-- first, and for a kind of the player's own each part's in the order the parts were ticked. As many
-- as a flyout holds. Second: the game owes word on one of them.
-- Third, asked for with `left`: the things its words let in that were left out of it (A.Preview shows them).
local function EntriesOf(kind, left)
    A.Parts()
    local mine = math.max(Count(UnitLevel("player")), grown)
    local of = { kind }
    if kind.parts then
        of = {}
        for _, part in ipairs(kind.parts) do of[#of + 1] = partOf[part] end
    end
    local quest = false
    for _, part in ipairs(of) do quest = quest or part.quest == true end
    local bags, quests = Bags(quest)
    local lists, take, short, room, had = {}, {}, false, F.MAX, {}
    -- (of the player's own: its words, and what was left out of it)
    local worded = (kind.say and #kind.say > 0) or (kind.never and #kind.never > 0)
    local lefts = {}
    for i, part in ipairs(of) do
        local found, owes = Found(part, bags, mine, quests)
        -- an item of two parts (a quest item that is a potion too) is in the first of them alone
        local list = {}
        for _, one in ipairs(found) do
            local key = (one.kind or "item") .. one.id
            if not had[key] then
                had[key] = true
                local text = worded and Says(one) or ""
                if text == nil then
                    -- what it says is not known yet: owed, as an item the game has yet to load
                    if (one.kind or "item") == "item" then owed[one.id] = true end
                    short = true
                elseif not worded or Passes(text, kind) then
                    if kind.out and kind.out[OutKey(one)] then
                        lefts[#lefts + 1] = { kind = one.kind or "item", id = one.id, picture = one.picture }
                    else
                        list[#list + 1] = one
                    end
                end
            end
        end
        lists[i], take[i], short = list, 0, short or owes
    end
    -- the room is shared out one at a time, so that no part is crowded out by one before it
    local gave = true
    while room > 0 and gave do
        gave = false
        for i, found in ipairs(lists) do
            if room > 0 and take[i] < #found then
                take[i], room, gave = take[i] + 1, room - 1, true
            end
        end
    end
    local entries = {}
    for i, found in ipairs(lists) do
        for n = 1, take[i] do
            entries[#entries + 1] = { kind = found[n].kind or "item", id = found[n].id, picture = found[n].picture }
        end
    end
    -- whoever asked (a flyout laid out, the bags changed): the word is waited for
    if short then Owes() end
    return entries, short, left and lefts or nil
end
function A.Entries(id)
    local kind = A.Kind(id)
    if not kind then return {}, false end
    return EntriesOf(kind)
end
-- What a kind of the player's own would hold now, before it is made or changed: the ticked parts, the words typed and
-- the things left out (a list of keys as A.OutKey gives). Its entries; whether word is owed; those left out that its
-- words let in.
function A.Preview(ids, say, never, out)
    A.Parts()
    local list = {}
    for _, id in ipairs(type(ids) == "table" and ids or {}) do
        if partOf[id] then list[#list + 1] = id end
    end
    if #list == 0 then return {}, false, {} end
    return EntriesOf({ id = "", parts = list, say = Words(say), never = Words(never), out = Outs(out) }, true)
end
A.OutKey = OutKey

-- the names a kind's macro may go by: its own, then numbered ones
local function Names(kind)
    local names = { kind.name }
    for n = 2, NAMES do names[n] = kind.name .. " " .. n end
    return names
end

-- whether a macro's text marks it as this kind's: the mark and the kind's id, and no more of an id after
local function Marked(body, kind)
    local mark = MARK .. kind.id
    if type(body) ~= "string" or body:find(mark, 1, true) ~= 1 then return false end
    return not body:sub(#mark + 1, #mark + 1):find("%w")
end

-- A kind's macro, known by its marker line whatever it is named.
-- Tries `hint` first, then the kind's own names, then every macro (the macro window can rename it).
function A.Macro(id, hint)
    local kind = A.Kind(id)
    if not kind then return nil end
    if type(hint) == "string" then
        local _, _, body = GetMacroInfo(hint)
        if Marked(body, kind) then return hint end
    end
    for _, name in ipairs(Names(kind)) do
        local _, _, body = GetMacroInfo(name)
        if Marked(body, kind) then return name end
    end
    for _, macro in ipairs(ns.Macros.List()) do
        if Marked(macro.text, kind) then return macro.name end
    end
    return nil
end

-- makes it if there is none, under the first of its names that no other macro has
local function Make(kind)
    local have = A.Macro(kind.id)
    if have then return have end
    Dress(kind)
    for _, name in ipairs(Names(kind)) do
        if not GetMacroInfo(name) then
            local ok, index = pcall(CreateMacro, name, kind.icon or NO_ICON, MARK .. kind.id, false)
            if ok and index then return name end
            return nil
        end
    end
    return nil
end

-- The flyout of a kind on this character's bars, made if it is not there. It
-- sits wherever its macro is on the bars, as any flyout sits with its ability.
local function Flyout(kind, name)
    local list = F.List()
    if not list then return nil end
    for _, flyout in ipairs(list) do
        if flyout.auto == kind.id then
            flyout.main = { kind = "macro", id = name }
            return flyout
        end
    end
    -- One of the kind in Your Flyouts already, of another character's bars: that one, on these bars too, so that a kind
    -- is one flyout there and not one for each character.
    for _, flyout in ipairs(ns.Profiles.Library()) do
        if flyout.auto == kind.id then
            flyout.main = { kind = "macro", id = name }
            flyout.host, flyout.slot, flyout.at = "", nil, nil
            list[#list + 1] = flyout
            return flyout
        end
    end
    local flyout = { host = "", main = { kind = "macro", id = name }, auto = kind.id, entries = {}, cross = true,
        dpadFirst = true }
    list[#list + 1] = flyout
    return flyout
end

-- Puts a kind's macro on the cursor, to be dropped on a bar. Out of a fight.
function A.Pick(id)
    local kind = A.Kind(id)
    if not (kind and A.Fits(kind)) then return false end
    if InCombatLockdown() then return false, TEXT.fight end
    local name = Make(kind)
    if not name then return false, TEXT.full end
    if not Flyout(kind, name) then return false end
    ClearCursor()
    -- dropped on a bar, the bar's change has the flyout look for its button
    PickupMacro(name)
    return true, name
end

-- Kind macros are account-wide, flyouts per profile: a kind macro on a bar gets its flyout here.
-- `slot`: the one slot that changed, or every slot when nil; in a fight it waits (`late`).
local SLOTS = 180
local late, soon = false, false
function A.Adopt(slot)
    local list = F.List()
    if not list then return false end
    if InCombatLockdown() then
        late = true
        return false
    end
    if type(slot) ~= "number" or slot < 1 then slot = nil end
    local made = false
    for at = slot or 1, slot or SLOTS do
        local action = ns.Bars.ActionAt(at)
        local text = action and action.kind == "macro" and action.text
        if type(text) == "string" and text:find(MARK, 1, true) == 1 then
            local kind = A.Kind(text:sub(#MARK + 1):match("^%w+"))
            local have
            for _, flyout in ipairs(list) do
                if kind ~= nil and flyout.auto == kind.id then have = flyout end
            end
            if kind and A.Fits(kind) then
                if not have then
                    if A.Macro(kind.id) == action.id then
                        Flyout(kind, action.id)
                        made = true
                    end
                elseif type(have.main) == "table" and have.main.id ~= action.id
                    and A.Macro(kind.id, have.main.id) == action.id then
                    -- its macro renamed in the game's macro window: the flyout goes by the new name, and back on
                    -- the button (a fresh entry: what was found of the old name is not asked again)
                    have.main = { kind = "macro", id = action.id }
                    made = true
                end
            end
        end
    end
    if made then
        -- as a bar's change does for one picked and dropped: the flyout looks for its button
        F.Moved()
        F.Follow()
    end
    return made
end

-- every slot, once whatever told of the change has been heard by all (the macro list is read anew by then)
local function AdoptSoon()
    if soon then return end
    soon = true
    C_Timer.After(0, function()
        soon = false
        A.Adopt()
    end)
end
-- a profile taken into use may hold no flyout for a macro that is on the bars
ns.OnStart(function() ns.Profiles.OnChange(AdoptSoon) end)

-- the ticked parts that there are, each once, in their order
local function Ticked(ids)
    A.Parts()
    local list, seen = {}, {}
    for _, id in ipairs(type(ids) == "table" and ids or {}) do
        if partOf[id] and not seen[id] then
            seen[id] = true
            list[#list + 1] = id
        end
    end
    return list
end
-- the things left out as the list that is saved, in order; nil for none
local function OutList(out)
    local list = {}
    for _, key in ipairs(type(out) == "table" and out or {}) do
        if type(key) == "string" then list[#list + 1] = key end
    end
    table.sort(list)
    return #list > 0 and list or nil
end
-- what tells two kinds of the player's own apart: parts, words and the things left out
local function Sign(ids, say, never, out)
    return table.concat(ids, " ") .. "|" .. table.concat(Words(say), ",") .. "|" .. table.concat(Words(never), ",")
        .. "|" .. table.concat(OutList(out) or {}, " ")
end

-- A kind of the player's own that holds the ticked parts, in their order, narrowed where given by the words its
-- things must say (`say`: one of them is enough) and must not say (`never`), typed apart at commas, and by the things
-- left out of it (`out`: a list of keys). The same again gives the kind there is already. Second: why not.
function A.Mix(ids, say, never, out)
    if InCombatLockdown() then return nil, TEXT.fight end
    local list = Ticked(ids)
    if #list == 0 then return nil, TEXT.none end
    local db = FallensFlyoutsDB
    if type(db) ~= "table" then return nil end
    local own = Mixes()
    local sign = Sign(list, say, never, out)
    for i, kind in ipairs(own) do
        local saved = mixesOf[i]
        if saved and saved.id == kind.id and Sign(kind.parts, saved.say, saved.never, saved.out) == sign then
            return kind
        end
    end
    if #own >= MIX_MOST then return nil, TEXT.most end
    local n = tonumber(db.mixes.next) or 1
    db.mixes.next = n + 1
    local saved = { id = MIX .. n, parts = list, say = Typed(say), never = Typed(never), out = OutList(out) }
    saved.name = Title(list, Words(saved.say))
    db.mixes.list[#db.mixes.list + 1] = saved
    local kind = Own(saved)
    own[#own + 1] = kind
    byId[kind.id] = kind
    -- parts with no icon of their own, or narrowed by words: the icon of the best the bags hold of it now
    if kind.icon == NO_ICON or #kind.say > 0 then
        local icon = EntryIcon(A.Entries(kind.id)[1])
        if icon then saved.icon, kind.icon = icon, icon end
    end
    return kind
end

-- A kind of the player's own changed where it stands: other parts, words or things left out. Its macro, its name
-- where the player gave it one, its icon and its flyouts stay as they are.
function A.Remix(id, ids, say, never, out)
    if InCombatLockdown() then return nil, TEXT.fight end
    local kind = A.Kind(id)
    if not (kind and kind.own) then return nil end
    local list = Ticked(ids)
    if #list == 0 then return nil, TEXT.none end
    local saved, at
    for i, one in ipairs(mixesOf or {}) do
        if one.id == id then saved, at = one, i end
    end
    if not saved then return nil end
    -- (a name that was its parts' or its words' own follows them)
    local named = saved.name ~= nil and saved.name ~= Title(kind.parts, kind.say)
    saved.parts, saved.say, saved.never, saved.out = list, Typed(say), Typed(never), OutList(out)
    if not named then saved.name = Title(list, Words(saved.say)) end
    local fresh = Own(saved)
    if not fresh then return nil end
    if not named then
        local macro = A.Macro(id)
        if macro and EditMacro and macro ~= fresh.name and not GetMacroInfo(fresh.name) then
            pcall(EditMacro, macro, fresh.name)
        end
    end
    for key in pairs(kind) do kind[key] = nil end
    for key, value in pairs(fresh) do kind[key] = value end
    mixes[at] = kind
    A.Refresh()
    return kind
end

-- Renames or re-icons a custom kind, with its macro and flyouts.
-- `name`: nil keeps it, "" restores the kinds' name; `icon`: nil keeps it, false restores its own.
function A.Restyle(id, name, icon)
    if InCombatLockdown() then return false, TEXT.fight end
    local kind = A.Kind(id)
    if not (kind and kind.own) then return false end
    local saved
    for _, one in ipairs(mixesOf or {}) do
        if one.id == id then saved = one end
    end
    if not saved then return false end
    local macro = A.Macro(id)
    if type(name) == "string" then
        -- as the game does with a macro's name
        local clean = name:gsub('"', ""):match("^%s*(.-)%s*$")
        if clean == "" then
            saved.name = nil
        else
            saved.name = Short(clean, NAME_MOST)
        end
        kind.name = saved.name or Title(kind.parts)
    end
    if icon == false then
        saved.icon = nil
        local fresh = Own(saved)
        kind.icon = fresh and fresh.icon or NO_ICON
        -- no icon of its own kinds: the icon of the best the bags hold of them, as when it was made
        if kind.icon == NO_ICON then
            local found = EntryIcon(A.Entries(id)[1])
            if found then saved.icon, kind.icon = found, found end
        end
    elseif type(icon) == "number" then
        saved.icon, kind.icon = icon, icon
    end
    if macro and EditMacro then
        -- the first of its names that no other macro has (its own present name among them)
        local to = macro
        for _, one in ipairs(Names(kind)) do
            if one == macro or not GetMacroInfo(one) then
                to = one
                break
            end
        end
        pcall(EditMacro, macro, to, kind.icon)
    end
    A.Refresh()
    return true
end

-- Does away with a kind of the player's own: its macro, its flyouts on every character, and the kind.
function A.Unmix(id)
    if InCombatLockdown() then return false, TEXT.fight end
    local kind = A.Kind(id)
    if not (kind and kind.own) then return false end
    local name = A.Macro(id)
    if name and DeleteMacro then pcall(DeleteMacro, name) end
    for i = #mixesOf, 1, -1 do
        if mixesOf[i].id == id then table.remove(mixesOf, i) end
    end
    for i = #mixes, 1, -1 do
        if mixes[i].id == id then table.remove(mixes, i) end
    end
    byId[id] = nil
    -- its flyouts go with it, on every character: by the player's hand, here and nowhere else
    local gone = {}
    for _, flyout in ipairs(ns.Profiles.Library() or {}) do
        if type(flyout) == "table" and flyout.auto == id then gone[#gone + 1] = flyout end
    end
    for _, flyout in ipairs(gone) do F.Forget(flyout, "kind") end
    if #gone > 0 then F.Apply() end
    A.Refresh()
    return true
end

local function Alike(a, b)
    if #a ~= #b then return false end
    for i, entry in ipairs(a) do
        if entry.kind ~= b[i].kind or entry.id ~= b[i].id then return false end
    end
    return true
end

-- The bags changed, or word on an item came: a flyout whose list would read
-- otherwise now is laid again. In a fight that waits for the fight's end.
function A.Refresh()
    local list = F.List()
    if not list then return false end
    Mixes()
    local changed = false
    owed = {}
    for i = #list, 1, -1 do
        local flyout = list[i]
        if flyout.auto and byId[flyout.auto] then
            local entries = A.Entries(flyout.auto)
            if not Alike(entries, flyout.entries or {}) then changed = true end
            -- its macro renamed (a kind of the player's own given a name, or any kind's in the game's macro
            -- window): the flyout goes by the new name
            local macro = not InCombatLockdown()
                and A.Macro(flyout.auto, type(flyout.main) == "table" and flyout.main.id or nil)
            if macro and type(flyout.main) == "table" and flyout.main.kind == "macro" and flyout.main.id ~= macro then
                flyout.main.id, changed = macro, true
            end
        elseif type(flyout.auto) == "string" then
            -- Of a kind that cannot be read here (of the player's own made of kinds another client has, or its saved
            -- word damaged; or another addon's that is not loaded): kept as it is. Only the player doing away with the
            -- kind takes its flyouts (A.Unmix);
            -- it was deleted here, by no hand (NEVER WIPED, Core/Profiles.lua).
            A.keptSaid = A.keptSaid or {}
            if not A.keptSaid[flyout.auto] then
                A.keptSaid[flyout.auto] = true
                ns.Log(("auto: the flyout of kind %s, a kind not read here, is kept as it is"):format(flyout.auto))
            end
        elseif F.Hides(flyout) then
            -- one made by hand: it shows what the player has of it
            if not Alike(F.Held(flyout), flyout.entries or {}) then changed = true end
        end
        -- (a conjured item used up, or made again: its icon makes it, or uses it)
        if not flyout.auto and F.Remade(flyout) then changed = true end
    end
    -- word on items is listened for only while some is owed, and only for those
    if next(owed) then
        pcall(events.RegisterEvent, events, "GET_ITEM_INFO_RECEIVED")
    else
        pcall(events.UnregisterEvent, events, "GET_ITEM_INFO_RECEIVED")
        looks = 0
    end
    -- an open flyout is not shut for it: it is laid out once that is shut
    if changed then F.ApplyLater() end
    return changed
end

-- whether a flyout in use holds a kind of spells (`what`: "flyouts") or quest items ("quest"), alone or among a kind
-- of the player's own
local function Holds(what)
    for _, flyout in ipairs(F.List() or {}) do
        local kind = flyout.auto and A.Kind(flyout.auto)
        if kind and kind[what] then return true end
        for _, id in ipairs(kind and kind.parts or {}) do
            local part = A.Part(id)
            if part and part[what] then return true end
        end
    end
    return false
end

-- a quest taken or gone changes which items the quest log has a button for
local QUESTS = { QUEST_ACCEPTED = true, QUEST_REMOVED = true }
for event in pairs(QUESTS) do pcall(events.RegisterEvent, events, event) end
-- a spell learned is looked for in the flyouts of spells; a kind's macro is looked for on the bars when a
-- slot changes, when the macro list does, at the login, and after a fight in which a slot changed
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "SPELLS_CHANGED", "ACTIONBAR_SLOT_CHANGED",
    "UPDATE_MACROS", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "TOYS_UPDATED", "NEW_TOY_ADDED",
    "PET_BAR_UPDATE", "UNIT_PET" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, item)
    if not ns.started then return end
    -- a slot that changed is looked at alone: the game tells of one at every hover of some macros
    if event == "ACTIONBAR_SLOT_CHANGED" and type(item) == "number" and item >= 1 then return A.Adopt(item) end
    if event == "ACTIONBAR_SLOT_CHANGED" or event == "UPDATE_MACROS" or event == "PLAYER_ENTERING_WORLD" then
        return AdoptSoon()
    end
    if event == "PLAYER_REGEN_ENABLED" then
        if late then
            late = false
            A.Adopt()
        end
        -- (an item's words were kept back in the fight: read now)
        if veiled then
            veiled = false
            A.Refresh()
        end
        return
    end
    if event == "SPELLS_CHANGED" and not (Holds("flyouts") or Holds("spells") or Holds("outside")) then return end
    if (event == "TOYS_UPDATED" or event == "NEW_TOY_ADDED") and not (Holds("toys") or Holds("outside")) then return end
    if event == "PET_BAR_UPDATE" or event == "UNIT_PET" then
        if not Holds("pets") then return end
        -- (what a slot of the pet's bar shows can change with the slots in use the same)
        F.Repicture("pet")
    end
    if QUESTS[event] and not Holds("quest") then return end
    -- word on an item comes for every item anyone asks about: only one this waits for counts
    if event == "GET_ITEM_INFO_RECEIVED" and not owed[item] then return end
    if event == "PLAYER_LEVEL_UP" then grown = Count(item) end
    if event ~= "GET_ITEM_INFO_RECEIVED" and not QUESTS[event] then
        -- the bags or the character changed: what is owed is looked for anew
        looks = 0
        return A.Refresh()
    end
    -- they come one at a time: once they have stopped coming (and the quest log has caught up)
    if queued then return end
    queued = true
    C_Timer.After(WORD, function()
        queued = false
        A.Refresh()
    end)
end)

-- A kind another addon gives (an extension of this one): `give()` answers what it holds now, a list of
-- { kind = "item" or "spell", id = number }, in order; the flyout keeps up as the bags and the spells change, and
-- when the other addon says so (A.Refresh). It sits on the bar as a macro of the addon's, as every kind does. Its id
-- is letters and digits, and none of this addon's own. Given again, it takes the place of the one before.
function A.Outside(id, name, icon, give)
    if type(id) ~= "string" or not id:find("^%w+$") or id:find("^" .. MIX .. "%d+$") then return false end
    if type(name) ~= "string" or name == "" or type(give) ~= "function" then return false end
    Mixes()
    local have = byId[id]
    if have and not have.outside then return false end
    byId[id] = { id = id, name = Short(name, NAME_MOST), icon = type(icon) == "number" and icon or NO_ICON,
        outside = give }
    if ns.started then
        AdoptSoon()
        A.Refresh()
    end
    return true
end
-- Does away with one: its macro and its flyouts on every character go with it, as with a kind of the player's own.
function A.Inside(id)
    if InCombatLockdown() then return false, TEXT.fight end
    local kind = byId[id]
    if not (kind and kind.outside) then return false end
    local name = A.Macro(id)
    if name and DeleteMacro then pcall(DeleteMacro, name) end
    byId[id] = nil
    local gone = {}
    for _, flyout in ipairs(ns.Profiles.Library() or {}) do
        if type(flyout) == "table" and flyout.auto == id then gone[#gone + 1] = flyout end
    end
    for _, flyout in ipairs(gone) do F.Forget(flyout, "kind") end
    if #gone > 0 then F.Apply() end
    A.Refresh()
    return true
end
-- luacheck: globals FallensFlyoutsAPI
-- Promised names: AutoKind(id, name, icon, give), AutoPick(id) (its macro on the cursor, to be dropped on a bar),
-- AutoRefresh() (what a kind holds has changed), AutoRemove(id).
FallensFlyoutsAPI = FallensFlyoutsAPI or {}
function FallensFlyoutsAPI.AutoKind(id, name, icon, give) return A.Outside(id, name, icon, give) end
function FallensFlyoutsAPI.AutoPick(id)
    local kind = A.Kind(id)
    if not (kind and kind.outside) then return false end
    return A.Pick(id)
end
function FallensFlyoutsAPI.AutoRefresh() return A.Refresh() end
function FallensFlyoutsAPI.AutoRemove(id) return A.Inside(id) end
