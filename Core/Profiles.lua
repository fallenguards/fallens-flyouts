local _, ns = ...
-- luacheck: read globals geterrorhandler LOCALIZED_CLASS_NAMES_MALE LOCALIZED_CLASS_NAMES_FEMALE
-- luacheck: read globals MAX_ACCOUNT_MACROS time

-- Every flyout the player has made, in one list for the whole account (Your Flyouts), and where each character
-- has put them on its bars. A flyout is listed under General, its class or its character by what it holds, never
-- asked: an equipment set, an outfit or a macro of the character's own is the character's; a spell is the class's;
-- the rest (items, toys, mounts, pets) every character's. A flyout can be listed elsewhere by choice. Being listed
-- puts it on no bars: a character has a flyout on its bars only where it put it.
-- His words (2026-12-10): "what i really meant was like a grid of all your flyouts. and ability to have both
-- general, and char specific, class specific", "would be cumbersome to make ppl decide this every time they make a
-- flyout", and of the profiles this replaces: "im genuinely confused what our profiles even do".
-- The settings are a profile's: a named set of the settings for every flyout, which each character picks (its own at
-- first; its class's, everyone's, or one named). Flyouts are in no profile. His words (2026-12-10): "i think ppl asked
-- for profiles awhile back so maybe should keep that in then... but we need to make clear exactly what it's for, which
-- as far as i understand is just for saving default behavior???", and to that: "ok yes do that". Each flyout keeps
-- settings of its own besides.
local P = {}
ns.Profiles = P

local db, me
local listeners = {}
-- everyone's profile, the longest a name may be, and why a profile is not changed in a fight
local ALL, NAME_MAX = "Default", 32
local FIGHT = "Profiles change only out of a fight."
-- this character's flyouts on its bars (what the rest of the addon calls the list), and the view of the settings
-- it reads them through
local list, view = {}, nil
-- the flyouts known to be in the library already
local listed = {}
local SCOPES = { general = true, class = true, char = true }
-- what only one character can use: its equipment sets, its outfits, its macros
local CHAR_KINDS = { equipmentset = true, outfit = true, macro = true }

-- the addon sets it: true while changes must wait
P.Busy = function() return false end

local function Copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, item in pairs(v) do out[k] = Copy(item) end
    return out
end
P.Copy = Copy

local function Record() return db.chars[me.id] end
-- the profile this character is on: its settings (and, for an older release, the flyouts it held before the list)
local function Settings() return db.profiles[Record().profile] end
-- A new profile. Its empty list of flyouts is for an older release of the addon, which drops a profile with none.
local function Fresh() return { flyouts = {} } end

-- a listener that fails is reported; the rest are still told
local function Fire()
    for _, fn in ipairs(listeners) do xpcall(fn, geterrorhandler(), view) end
end

-- fn(data) after this character's flyouts are laid out anew from the saved data (an import, a test's swap)
function P.OnChange(fn) listeners[#listeners + 1] = fn end

-- the client may give no realm: then the name alone
function P.Own()
    if me.realm then return me.name .. " - " .. me.realm end
    return me.name
end
function P.Class() return me.class end
function P.ClassToken() return me.classToken end
function P.Me() return me end
-- this character's own saved record: what is true of it alone
function P.Mine() return Record() end
-- this character's flyouts and the account's settings, read and written as one table
function P.Data() return view end

-- Whether the addon's tooltips end with a hint in gray of what a click or a button does there: for the
-- whole account, as what a player knows does not change with the settings. On unless turned off.
function P.Hints() return not (db and db.hintsOff) end
function P.SetHints(on)
    if not db then return false end
    db.hintsOff = not on or nil
    return true
end
-- Whether deleting a flyout asks first: for the whole account, as the hints are; on until its window's box says not.
function P.DeleteAsks() return not (db and db.deleteAskOff) end
function P.SetDeleteAsks(on)
    if not db then return false end
    db.deleteAskOff = not on or nil
    return true
end

-- PROFILES: the settings for every flyout, by name. Each character is offered three, its own, its class's and
-- everyone's, made at their first pick, and any the player named.
function P.Profile() return Record().profile end
local function Standard()
    return { { name = P.Own(), kind = "own" }, { name = me.class, kind = "class" }, { name = ALL, kind = "all" } }
end
-- "own", "class" or "all" for this character's three
function P.ProfileKind(name)
    for _, entry in ipairs(Standard()) do
        if entry.name == name then return entry.kind end
    end
end
-- the three first, then the rest by name; each { name, kind, made }
function P.ProfileNames()
    local out, seen, rest = Standard(), {}, {}
    for _, entry in ipairs(out) do
        entry.made = db.profiles[entry.name] ~= nil
        seen[entry.name] = true
    end
    for name in pairs(db.profiles) do
        if not seen[name] then rest[#rest + 1] = name end
    end
    table.sort(rest, function(a, b) return a:lower() < b:lower() end)
    for _, name in ipairs(rest) do out[#out + 1] = { name = name, made = true } end
    return out
end
-- the characters on a profile, by name
function P.ProfileUsers(name)
    local out = {}
    for _, record in pairs(db.chars) do
        if type(record) == "table" and record.profile == name and record.name then out[#out + 1] = record.name end
    end
    table.sort(out)
    return out
end
-- a trimmed name, or nil and why not
function P.CheckProfileName(text, except)
    local name = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
    if name == "" then return nil, "Type a name." end
    if #name > NAME_MAX then return nil, ("Names are at most %d letters."):format(NAME_MAX) end
    local low = name:lower()
    for _, entry in ipairs(P.ProfileNames()) do
        if entry.name ~= except and entry.name:lower() == low then return nil, "A profile has that name already." end
    end
    return name
end
-- the settings of the one in use, to start another with
local function SettingsCopy()
    local out = Fresh()
    for key, value in pairs(Settings() or {}) do
        if key ~= "flyouts" then out[key] = Copy(value) end
    end
    return out
end
function P.UseProfile(name)
    if type(name) ~= "string" then return false end
    if name == P.Profile() then return true end
    if P.Busy() then return false, FIGHT end
    if not db.profiles[name] then
        -- one of the three, first picked: starts as the one in use
        if not P.ProfileKind(name) then return false end
        db.profiles[name] = SettingsCopy()
        db.moved[name] = nil
    end
    Record().profile = name
    Fire()
    return true
end
-- copy: of the one in use, else every setting as shipped. In use at once.
function P.NewProfile(text, copy)
    if P.Busy() then return nil, FIGHT end
    local name, why = P.CheckProfileName(text)
    if not name then return nil, why end
    db.profiles[name] = copy and SettingsCopy() or Fresh()
    db.moved[name] = nil
    P.UseProfile(name)
    return name
end
function P.RenameProfile(old, text)
    if P.Busy() then return nil, FIGHT end
    if not db.profiles[old] then return nil, "No such profile." end
    if P.ProfileKind(old) then return nil, "That profile keeps its name." end
    local name, why = P.CheckProfileName(text, old)
    if not name then return nil, why end
    if name == old then return name end
    db.profiles[name], db.profiles[old] = db.profiles[old], nil
    -- characters on it follow at their next login
    db.moved[old], db.moved[name] = name, nil
    if Record().profile == old then Record().profile = name end
    Fire()
    return name
end
-- a character on it goes back to its own, so that one stays
function P.DeleteProfile(name)
    if P.Busy() then return false, FIGHT end
    if not db.profiles[name] then return false, "No such profile." end
    if name == P.Own() then return false, "This character's own profile stays. Reset puts its settings back." end
    if name == P.Profile() then
        db.profiles[P.Own()] = db.profiles[P.Own()] or Fresh()
        Record().profile = P.Own()
    end
    db.profiles[name] = nil
    db.moved[name] = nil
    Fire()
    return true
end
-- the one in use takes another's settings
function P.CopyProfileFrom(name)
    if P.Busy() then return false, FIGHT end
    local from = db.profiles[name]
    if not from or name == P.Profile() then return false, "No such profile." end
    local into = Settings()
    for key in pairs(into) do
        if key ~= "flyouts" then into[key] = nil end
    end
    for key, value in pairs(from) do
        if key ~= "flyouts" then into[key] = Copy(value) end
    end
    Fire()
    return true
end
-- every setting of the one in use as shipped
function P.ResetProfile()
    if P.Busy() then return false, FIGHT end
    local into = Settings()
    for key in pairs(into) do
        if key ~= "flyouts" then into[key] = nil end
    end
    Fire()
    return true
end

-- a class's own word for it ("DRUID"), from its name in the client's language; nil for a word no class goes by
local TOKENS = { WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true, DEATHKNIGHT = true,
    SHAMAN = true, MAGE = true, WARLOCK = true, MONK = true, DRUID = true, DEMONHUNTER = true, EVOKER = true }
local function Token(name)
    if type(name) ~= "string" then return nil end
    for _, names in ipairs({ LOCALIZED_CLASS_NAMES_MALE, LOCALIZED_CLASS_NAMES_FEMALE }) do
        if type(names) == "table" then
            for token, shown in pairs(names) do
                if shown == name then return token end
            end
        end
    end
    local word = name:upper():gsub("%s", "")
    return TOKENS[word] and word or nil
end
P.Token = Token

-- a name no other flyout has, kept with it for good: what each character's placing of it goes by
local made = 0
local function NewId()
    made = made + 1
    local now = type(time) == "function" and time() or 0
    return ("%x-%x-%x"):format(now, made, math.random(0, 0xFFFFFF))
end

local function Sound(flyout)
    return type(flyout) == "table" and type(flyout.entries) == "table"
end

-- in the library, with a name of its own and whose it is: one made on this character's bars is taken in so
local function Adopt(flyout)
    if listed[flyout] then return end
    if type(flyout.uid) ~= "string" then flyout.uid = NewId() end
    flyout.class = flyout.class or me.classToken
    flyout.owner = flyout.owner or me.id
    db.library[#db.library + 1] = flyout
    listed[flyout] = true
end

P.Adopt = Adopt

-- every flyout, those made on the bars since the last look included
function P.Library()
    if not db then return {} end
    for _, flyout in ipairs(list) do Adopt(flyout) end
    return db.library
end

-- whether this character has it on its bars
function P.Placed(flyout)
    for _, own in ipairs(list) do
        if own == flyout then return true end
    end
    return false
end

-- Where it is listed by what it holds. A macro of the account's own (in the game's General Macros) is any
-- character's; one of the character's own, or one this character cannot find, is the character's.
local function AccountMacro(entry)
    local find = ns.Macros and ns.Macros.Find
    local place = find and find(entry)
    local most = tonumber(MAX_ACCOUNT_MACROS) or 120
    return type(place) == "number" and place <= most
end
function P.ScopeBy(flyout)
    if flyout.auto then return "general" end
    local scope = "general"
    local function Look(entry)
        if type(entry) ~= "table" then return end
        if CHAR_KINDS[entry.kind] and not (entry.kind == "macro" and AccountMacro(entry)) then scope = "char" end
        if entry.kind == "spell" and scope == "general" then scope = "class" end
    end
    Look(flyout.main)
    for _, entry in ipairs(flyout.entries or {}) do Look(entry) end
    return scope
end
-- where it is listed: its own choice, else by what it holds
function P.Scope(flyout)
    if SCOPES[flyout.scope] then return flyout.scope end
    return P.ScopeBy(flyout)
end
-- listed elsewhere by choice; nil lists it by what it holds again
function P.SetScope(flyout, scope)
    if scope ~= nil and not SCOPES[scope] then return false end
    Adopt(flyout)
    flyout.scope = scope
    -- the class or the character it is listed for is the one choosing
    if scope == "class" then flyout.class = me.classToken end
    if scope == "char" then flyout.owner = me.id end
    return true
end

-- The flyouts this character can see, by where they are listed: General, its class's, its own. One on this
-- character's bars is in its list whatever character or class it was made on.
function P.Views()
    local general, class, char = {}, {}, {}
    local here = {}
    for _, flyout in ipairs(list) do here[flyout] = true end
    for _, flyout in ipairs(P.Library()) do
        local scope = P.Scope(flyout)
        if scope == "general" then
            general[#general + 1] = flyout
        elseif scope == "class" then
            if here[flyout] or flyout.class == me.classToken then class[#class + 1] = flyout end
        elseif here[flyout] or flyout.owner == me.id then
            char[#char + 1] = flyout
        end
    end
    return general, class, char
end

-- whether a character other than this one has it on its bars
function P.ElsewhereOnBars(flyout)
    if type(flyout) ~= "table" or type(flyout.uid) ~= "string" then return false end
    for id, record in pairs(db.chars) do
        local placed = id ~= me.id and type(record) == "table" and record.placed
        if type(placed) == "table" and placed[flyout.uid] then return true end
    end
    return false
end

-- gone from the library, and so from every character's bars
function P.Remove(flyout)
    if type(flyout) ~= "table" then return end
    for i = #db.library, 1, -1 do
        if db.library[i] == flyout then table.remove(db.library, i) end
    end
    listed[flyout] = nil
    for i = #list, 1, -1 do
        if list[i] == flyout then table.remove(list, i) end
    end
end

-- Where this character has each of its flyouts, kept for its next login; one taken off its bars is no longer
-- kept as placed. Read at the logout, before the game keeps the saved data.
function P.Sync()
    if not db then return end
    P.Library()
    local placed = {}
    for _, flyout in ipairs(list) do
        if flyout.uid then placed[flyout.uid] = { host = flyout.host, slot = flyout.slot, at = flyout.at } end
    end
    Record().placed = placed
end

-- this character's list, laid out from the library and where it put each
local function Build()
    listed = {}
    for i = #db.library, 1, -1 do
        if not Sound(db.library[i]) then table.remove(db.library, i) end
    end
    list = {}
    local placed = type(Record().placed) == "table" and Record().placed or {}
    for _, flyout in ipairs(db.library) do
        listed[flyout] = true
        local spot = type(flyout.uid) == "string" and placed[flyout.uid]
        if type(spot) == "table" then
            flyout.host, flyout.slot, flyout.at = spot.host, spot.slot, spot.at
            list[#list + 1] = flyout
        end
    end
    view = setmetatable({ flyouts = list }, {
        __index = function(_, key) return Settings()[key] end,
        __newindex = function(_, key, value) Settings()[key] = value end,
    })
end

-- What a player can have made of a flyout of their own: its name, picture, tooltip, shape, controller's cross and
-- each setting of its own, as one line to tell two apart by
local OWN_FIELDS = { "name", "icon", "tip", "tipMode", "face", "side", "run", "mid", "scope", "showLast" }
local function Made(flyout)
    local out = {}
    for _, key in ipairs(OWN_FIELDS) do out[#out + 1] = tostring(flyout[key]) end
    local sets = {}
    for key, value in pairs(type(flyout.sets) == "table" and flyout.sets or {}) do
        sets[#sets + 1] = tostring(key) .. "=" .. tostring(value)
    end
    table.sort(sets)
    out[#out + 1] = table.concat(sets, ",")
    return table.concat(out, "|")
end

-- A kind that fills itself is one flyout for every character. Two of a kind (each profile had its own before the
-- list, 2026-12-10, and his account came out of it with two Food flyouts) become the first, placed wherever either was,
-- when nothing was made of either that the other lacks; one with a name, a picture or a setting of its own that the
-- first has not stays as it is, so that nothing a player made is lost by the change. His words (2026-12-10): "we arent
-- gonna be deleting stuff ppl have when they update right? on bars or otherwise?"
local function OneOfEachKind()
    local first = {}
    for i = 1, #db.library do
        local flyout = db.library[i]
        local kind = type(flyout) == "table" and flyout.auto
        if kind and first[kind] == nil then first[kind] = flyout end
    end
    for i = #db.library, 1, -1 do
        local flyout = db.library[i]
        local keep = type(flyout) == "table" and flyout.auto and first[flyout.auto]
        if keep and keep ~= flyout and Made(keep) == Made(flyout) then
            for _, record in pairs(db.chars) do
                local placed = type(record) == "table" and record.placed
                if type(placed) == "table" and flyout.uid and placed[flyout.uid] then
                    if keep.uid and not placed[keep.uid] then placed[keep.uid] = placed[flyout.uid] end
                    placed[flyout.uid] = nil
                end
            end
            table.remove(db.library, i)
        end
    end
end

-- laid out anew from the saved data, and everything told
function P.Reload()
    Build()
    Fire()
end

-- Profiles' flyouts became the list (2026-12-10), once: each profile's flyouts are each a flyout of the list, placed
-- for every character that was on that profile where it stood, and listed by what it holds for the class and the
-- character the profile was of. Each profile keeps its settings, and every character stays on the one it was on; the
-- flyouts the profiles held stay in them as they were, for an older release of the addon to read.
-- The profile a character was on, as its next login under the release before would have found it (P.Load): a
-- renamed one followed; one gone, the character's own, by its name (with any realm, if one profile alone has it).
-- Taken as saved, a character whose profile was renamed or deleted while it was away had nothing placed.
local function WasOn(record)
    local name = record.profile
    for _ = 1, 10 do
        if type(name) ~= "string" or db.profiles[name] or not db.moved[name] then break end
        name = db.moved[name]
    end
    if type(name) == "string" and db.profiles[name] then return name end
    if type(record.name) ~= "string" then return nil end
    if db.profiles[record.name] then return record.name end
    local found
    for profile in pairs(db.profiles) do
        if profile:find(record.name .. " - ", 1, true) == 1 then
            if found then return nil end
            found = profile
        end
    end
    return found
end

local function Migrate()
    db.library = {}
    local users, names, wasOn = {}, {}, {}
    for id, record in pairs(db.chars) do
        local was = type(record) == "table" and WasOn(record)
        if was then
            wasOn[id] = was
            users[was] = users[was] or {}
            table.insert(users[was], id)
        end
        if type(record) == "table" and record.name then names[id] = record.name end
    end
    local copies = {}
    for name, profile in pairs(db.profiles) do
        local on = users[name] or {}
        table.sort(on)
        -- the profile's own character, if it was one's own; else the first on it; else this one
        local owner
        for id, char in pairs(names) do
            if name == char or name:find(char .. " - ", 1, true) == 1 then owner = id end
        end
        owner = owner or on[1] or me.id
        local record = db.chars[owner]
        local class = record and Token(record.class) or Token(name) or me.classToken
        if record and record.classToken then class = record.classToken end
        copies[name] = {}
        for _, flyout in ipairs(profile.flyouts) do
            if Sound(flyout) then
                local copy = Copy(flyout)
                copy.uid, copy.class, copy.owner = NewId(), class, owner
                copy.lost = nil
                db.library[#db.library + 1] = copy
                table.insert(copies[name], copy)
            end
        end
    end
    for id, record in pairs(db.chars) do
        local mine = wasOn[id] and copies[wasOn[id]]
        if mine then
            record.placed = {}
            for _, copy in ipairs(mine) do
                record.placed[copy.uid] = { host = copy.host, slot = copy.slot, at = copy.at }
            end
        end
    end
end

-- THE CLICKS ON A FLYOUT'S BAR BUTTON, AS 1.6.0 KEPT THEM: a click each for opening the flyout (clickOpen: a mouse
-- button, with a key held named before it, or "other" for every click the two others left), for casting (clickCast,
-- or "none") and for its window (clickWin). Since then each mouse button has what it does (clickLeft, clickRight,
-- clickMiddle: "open", "cast", "win" or "none"; P.CLICK_DOES the three as shipped), and a click with Ctrl, Alt or
-- Shift held has what it does on whichever mouse button (clickCtrl, clickAlt, clickShift: one of those four, or
-- "same" for what the click does alone, as shipped).
-- What a table of settings holds of the old is read into the new, once, and the old goes: each button does what a
-- plain click of it did, and a key held what a click with it was set to (casting first, then its window, then
-- opening, where more than one had a click with that key). A profile keeps a word where it is not the one shipped.
-- A flyout's own settings (`base` given: the old words of the profile they went by, where they had none of their
-- own) keep it where it is not what that profile's came to.
P.CLICK_DOES = { clickLeft = "open", clickRight = "win", clickMiddle = "open" }
local CLICK_BUTTONS = { clickLeft = "LeftButton", clickRight = "RightButton", clickMiddle = "MiddleButton" }
local CLICK_HELD = { clickCtrl = "CTRL-", clickAlt = "ALT-", clickShift = "SHIFT-" }
local function Did(open, cast, win, button)
    if cast == button then return "cast" end
    if win == button then return "win" end
    if open == button or open == "other" then return "open" end
    return "none"
end
local function DidHeld(open, cast, win, held)
    local function With(click) return type(click) == "string" and click:sub(1, #held) == held end
    if With(cast) then return "cast" end
    if With(win) then return "win" end
    if With(open) then return "open" end
    return "same"
end
function P.ClicksNew(t, base)
    if type(t) ~= "table" then return false end
    if t.clickOpen == nil and t.clickCast == nil and t.clickWin == nil then return false end
    local function Old(from, key, shipped)
        local value = type(from) == "table" and from[key] or nil
        if type(value) ~= "string" then return shipped end
        return value
    end
    -- what the profile's came to (as shipped, where it kept none), and this table's over those
    local open, cast, win = Old(base, "clickOpen", "other"), Old(base, "clickCast", "none"),
        Old(base, "clickWin", "RightButton")
    local mine = { Old(t, "clickOpen", open), Old(t, "clickCast", cast), Old(t, "clickWin", win) }
    for key, button in pairs(CLICK_BUTTONS) do
        local does = Did(mine[1], mine[2], mine[3], button)
        local theirs = P.CLICK_DOES[key]
        if base ~= nil then theirs = Did(open, cast, win, button) end
        if t[key] == nil and does ~= theirs then t[key] = does end
    end
    for key, held in pairs(CLICK_HELD) do
        local does = DidHeld(mine[1], mine[2], mine[3], held)
        local theirs = "same"
        if base ~= nil then theirs = DidHeld(open, cast, win, held) end
        if t[key] == nil and does ~= theirs then t[key] = does end
    end
    t.clickOpen, t.clickCast, t.clickWin = nil, nil, nil
    return true
end

-- who: id (never repeats), name, realm, class, classToken
function P.Load(saved, who)
    db, me = saved, who
    if type(db.profiles) ~= "table" then db.profiles = {} end
    if type(db.chars) ~= "table" then db.chars = {} end
    if type(db.chars[who.id]) ~= "table" then db.chars[who.id] = {} end
    if type(db.moved) ~= "table" then db.moved = {} end
    local record = Record()
    record.name, record.class, record.classToken = who.name, who.class, who.classToken
    -- a damaged profile is passed over
    for name, profile in pairs(db.profiles) do
        if type(name) ~= "string" or type(profile) ~= "table" or type(profile.flyouts) ~= "table" then
            db.profiles[name] = nil
        end
    end
    if type(db.library) ~= "table" then Migrate() end
    -- one saved with an empty realm: the name alone (after the list is made, whose places go by the old name)
    local dashed = who.name .. " - "
    if not who.realm and db.profiles[dashed] and not db.profiles[who.name] then
        db.profiles[who.name], db.profiles[dashed] = db.profiles[dashed], nil
        db.moved[dashed] = who.name
    end
    -- the profile it is on: a renamed one followed; a new character, or one whose profile is gone, its own
    local name = record.profile
    for _ = 1, 10 do
        if name == nil or db.profiles[name] or not db.moved[name] then break end
        name = db.moved[name]
    end
    if type(name) ~= "string" or not db.profiles[name] then name = P.Own() end
    db.profiles[name] = db.profiles[name] or Fresh()
    record.profile = name
    -- The account's one set of settings, which the list had for a while before profiles were kept for them
    -- (2026-12-10): what of it the profile in use has no word on is taken into it, once, and it goes.
    if type(db.settings) == "table" then
        local into = db.profiles[name]
        for key, value in pairs(db.settings) do
            if key == "deleteAskOff" then
                db.deleteAskOff = db.deleteAskOff or value or nil
            elseif key ~= "flyouts" and into[key] == nil then
                into[key] = Copy(value)
            end
        end
    end
    db.settings = nil
    -- the clicks as 1.6.0 kept them, read into each button's own (P.ClicksNew): every flyout's own settings first, by
    -- the profile in use, then every profile's
    for _, flyout in ipairs(db.library) do
        if type(flyout) == "table" and P.ClicksNew(flyout.sets, db.profiles[name]) and next(flyout.sets) == nil then
            flyout.sets = nil
        end
    end
    for _, profile in pairs(db.profiles) do P.ClicksNew(profile) end
    OneOfEachKind()
    Build()
    return view
end
