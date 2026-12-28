local _, ns = ...
-- luacheck: read globals geterrorhandler LOCALIZED_CLASS_NAMES_MALE LOCALIZED_CLASS_NAMES_FEMALE
-- luacheck: read globals MAX_ACCOUNT_MACROS time issecretvalue

-- Your Flyouts: one account-wide list, filed under General, class or character by what each holds.
-- Profiles hold settings only, picked per character; each flyout keeps settings of its own too.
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

-- Never wiped: a flyout leaves the list or the bars only by a player action listed in P.HANDS.
-- P.Remove and P.TakenOff refuse any other cause; seen bars stay saved (P.Seen); deletes go to P.Bin.
P.HANDS = {
    x = "deleted from Your Flyouts or its window",
    icons = "its icons taken out until none but its button's own was left",
    letgo = "its ability lifted off its button by hand and let go of",
    unbind = "unbound and removed in Edit Action Bar",
    plain = "its ability put on its empty slot again by hand, as a plain button",
    kind = "its kind of the player's own deleted",
}
local BIN_MAX, BIN_DAYS = 50, 30
-- the flyouts (by uid) the player took off this character's bars, or deleted, this session
local taken = {}
-- where this character has had each of its flyouts this session (by uid), at its login and at each laying out since
local known = {}
-- this character's flyouts were laid out from the saved data in full
local built = false
local function Now() return type(time) == "function" and time() or 0 end
local function Refused(flyout, why)
    local main = type(flyout) == "table" and flyout.main
    if not ns.Log then return false end
    ns.Log(("REFUSED: the flyout of %s %s was to go by no hand of the player's (%s): it stays"):format(
        tostring(main and main.kind), tostring(main and main.id), tostring(why)))
    return false
end
-- Kept out of sight: a copy of the flyout, why it went, when, and where this character had it. The newest first, at
-- most BIN_MAX, each for BIN_DAYS.
-- What of a flyout is kept there: its plain words, numbers, true and false, and tables, a table met again on the way
-- down left out (a flyout's own may lead back to it), and no frame, function or word the game keeps secret. A false is
-- kept as false.
local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end
local function Keep(v, path)
    if Secret(v) then return nil end
    if type(v) ~= "table" then
        local kind = type(v)
        if kind == "string" or kind == "number" or kind == "boolean" then return v end
        return nil
    end
    if type(rawget(v, 0)) == "userdata" or path[v] then return nil end
    path[v] = true
    local out = {}
    for k, item in pairs(v) do
        if not Secret(k) and (type(k) == "string" or type(k) == "number") then out[k] = Keep(item, path) end
    end
    path[v] = nil
    return out
end
function P.Keep(v) return Keep(v, {}) end

-- Bin entries and snapshots are packed to one text line (S<len>:, N;, B1/B0, T ... E), as Core/Share.lua.
-- Smaller in the saved file and in memory; unpacked only when viewed or restored.
local PACK_DEPTH = 24
local function Packed(v, out, path, depth)
    if Secret(v) then return false end
    local kind = type(v)
    if kind == "string" then
        out[#out + 1] = "S" .. #v .. ":" .. v
    elseif kind == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return false end
        out[#out + 1] = (v % 1 == 0 and math.abs(v) < 2 ^ 53) and ("N%d;"):format(v) or ("N%.17g;"):format(v)
    elseif kind == "boolean" then
        out[#out + 1] = v and "B1" or "B0"
    elseif kind == "table" then
        if depth >= PACK_DEPTH or path[v] or type(rawget(v, 0)) == "userdata" then return false end
        path[v] = true
        out[#out + 1] = "T"
        for k, item in pairs(v) do
            local key = type(k)
            if not Secret(k) and (key == "string" or key == "number") then
                local mark = #out
                if not (Packed(k, out, path, depth + 1) and Packed(item, out, path, depth + 1)) then
                    for i = #out, mark + 1, -1 do out[i] = nil end
                end
            end
        end
        out[#out + 1] = "E"
        path[v] = nil
    else
        return false
    end
    return true
end
function P.Pack(v)
    local out = {}
    if not Packed(v, out, {}, 0) then return nil end
    return table.concat(out)
end
local function Unpacked(text, at, depth)
    local tag = text:sub(at, at)
    if tag == "S" then
        local colon = text:find(":", at + 1, true)
        local size = colon and tonumber(text:sub(at + 1, colon - 1))
        if not size or size < 0 or colon + size > #text then return nil end
        return text:sub(colon + 1, colon + size), colon + size + 1
    elseif tag == "N" then
        local semi = text:find(";", at + 1, true)
        local value = semi and tonumber(text:sub(at + 1, semi - 1))
        if not value then return nil end
        return value, semi + 1
    elseif tag == "B" then
        return text:sub(at + 1, at + 1) == "1", at + 2
    elseif tag == "T" and depth < PACK_DEPTH then
        local out = {}
        at = at + 1
        while text:sub(at, at) ~= "E" do
            local key, item
            key, at = Unpacked(text, at, depth + 1)
            if key == nil or type(key) == "table" or type(key) == "boolean" then return nil end
            item, at = Unpacked(text, at, depth + 1)
            if item == nil then return nil end
            out[key] = item
        end
        return out, at + 1
    end
    return nil
end
-- the table a packed text holds; nil for one that is not whole
function P.Unpack(text)
    if type(text) ~= "string" then return nil end
    local ok, value = pcall(Unpacked, text, 1, 0)
    if ok and type(value) == "table" then return value end
    return nil
end
-- where a flyout stands on this character's bars, as it is saved: its button, its slot, and the slots it has been on
local function Spot(flyout)
    return { host = flyout.host, slot = flyout.slot, at = flyout.at, stood = Copy(flyout.stood),
        specs = Copy(flyout.specs), offs = Copy(flyout.offs), left = Copy(flyout.left) }
end
-- Where each character has it: every one's saved place, and this one's where it stands now when it is on this
-- character's bars (a row not laid out for this character holds another's, or none).
local function Spots(flyout)
    local spots, uid = {}, flyout.uid
    if type(uid) ~= "string" then return spots end
    for id, record in pairs(db.chars) do
        local spot = type(record) == "table" and type(record.placed) == "table" and record.placed[uid]
        if type(id) == "string" and type(spot) == "table" then spots[id] = Keep(spot, {}) end
    end
    for _, own in ipairs(list) do
        if own == flyout and flyout.host then
            spots[me.id] = Spot(flyout)
        end
    end
    return spots
end
-- `before`: the flyout as it was before the change that did away with it (its last icon taken out), kept instead.
-- Each is kept packed (P.Pack): when, why, and the flyout with where each character had it.
function P.Bin(flyout, why, before)
    if type(flyout) ~= "table" or not db then return end
    if type(db.bin) ~= "table" then db.bin = {} end
    local pack = P.Pack({ flyout = before or flyout, spots = Spots(flyout) })
    if not pack then return end
    table.insert(db.bin, 1, { at = Now(), why = why, pack = pack })
    for i = #db.bin, BIN_MAX + 1, -1 do db.bin[i] = nil end
end
-- the one kept out of sight at `i` (newest first), unpacked: { flyout, spots, why, at }, or nil
function P.Binned(i)
    local kept = db and type(db.bin) == "table" and db.bin[i]
    if type(kept) ~= "table" then return nil end
    local whole = P.Unpack(kept.pack)
    if not (whole and type(whole.flyout) == "table") then return nil end
    whole.why, whole.at = kept.why, kept.at
    return whole
end
local function TidyBin()
    if type(db.bin) ~= "table" then
        db.bin = nil
        return
    end
    local now = Now()
    for i = #db.bin, 1, -1 do
        local kept = db.bin[i]
        local old = type(kept) == "table" and type(kept.at) == "number" and now > 0 and now - kept.at > BIN_DAYS * 86400
        if type(kept) ~= "table" or type(kept.pack) ~= "string" or old then table.remove(db.bin, i) end
    end
    for i = #db.bin, BIN_MAX + 1, -1 do db.bin[i] = nil end
end

-- Snapshots at the day's first login: the newest 5, plus one 5-12 days old and one 2-6 weeks old.
-- Kept inside the saved data: the game's one backup file is rewritten at every logout.
local DAY, SNAP_DAILY = 86400, 5
local function Snaps()
    local snaps = type(db.snapshots) == "table" and db.snapshots or {}
    db.snapshots = snaps
    snaps.daily = type(snaps.daily) == "table" and snaps.daily or {}
    return snaps
end
-- when one was taken (0 for one damaged)
local function Taken(snap) return type(snap) == "table" and type(snap.at) == "number" and snap.at or 0 end
-- the whole as it is now, packed (P.Pack): every flyout, where every character has each, and the kinds of the
-- player's own; how many flyouts, to be shown without unpacking it
local function Whole(why)
    local chars = {}
    for id, record in pairs(db.chars) do
        if type(id) == "string" and type(record) == "table" and type(record.placed) == "table" then
            chars[id] = { placed = record.placed, name = record.name }
        end
    end
    local pack = P.Pack({ library = db.library, chars = chars, mixes = db.mixes })
    return pack and { at = Now(), why = why, flyouts = #db.library, pack = pack } or nil
end
local function Snapshot()
    local now = Now()
    if now <= 0 or type(db.library) ~= "table" or #db.library == 0 then return end
    local snaps = Snaps()
    -- one that is not a packed one (damaged, or of a build before they were packed) is no snapshot to keep or to count
    for i = #snaps.daily, 1, -1 do
        local snap = snaps.daily[i]
        if type(snap) ~= "table" or type(snap.pack) ~= "string" then table.remove(snaps.daily, i) end
    end
    local today = math.floor(now / DAY)
    if math.floor(Taken(snaps.daily[1]) / DAY) == today or snaps.seen == today then return end
    snaps.seen = today
    local snap = Whole("day")
    -- Nothing changed since the newest: no copy of it again, so that the five are five different days of it and
    -- reach back further.
    local newest = snaps.daily[1]
    if not snap or (type(newest) == "table" and newest.pack == snap.pack) then return end
    table.insert(snaps.daily, 1, snap)
    local dropped = #snaps.daily > SNAP_DAILY and table.remove(snaps.daily) or nil
    if not dropped then return end
    -- the one leaving the newest 5 is the week's when the week's is a week older than it; the week's it replaces is
    -- the month's when the month's is a month older than that
    local week = type(snaps.week) == "table" and snaps.week or nil
    if week and Taken(dropped) - Taken(week) < 7 * DAY then return end
    snaps.week = dropped
    local month = type(snaps.month) == "table" and snaps.month or nil
    if week and (not month or Taken(week) - Taken(month) >= 30 * DAY) then snaps.month = week end
end
-- The whole as it is right before an import or a restore (`why`), in a place of its own (snapshots.before), so that
-- what either changed can be undone, whatever the day's snapshot missed.
function P.Before(why)
    if not db or type(db.library) ~= "table" or #db.library == 0 then return end
    Snaps().before = Whole(why) or Snaps().before
end
-- the snapshots there are, newest first: { at = time, why = "day", "import" or "restore", flyouts = how many,
-- snapshot }
function P.Snapshots()
    local out, snaps = {}, db and type(db.snapshots) == "table" and db.snapshots or {}
    local all = {}
    for _, snap in ipairs(type(snaps.daily) == "table" and snaps.daily or {}) do all[#all + 1] = snap end
    for _, key in ipairs({ "week", "month", "before" }) do
        if type(snaps[key]) == "table" then all[#all + 1] = snaps[key] end
    end
    for _, snap in ipairs(all) do
        if type(snap) == "table" and type(snap.pack) == "string" then
            out[#out + 1] = { at = Taken(snap), why = snap.why or "day", flyouts = tonumber(snap.flyouts) or 0,
                snapshot = snap }
        end
    end
    -- the newest first; of two at one time, the one right before an import or a restore first
    table.sort(out, function(x, y)
        if x.at ~= y.at then return x.at > y.at end
        return x.why ~= "day" and y.why == "day"
    end)
    return out
end
-- What this character has on its bars as the addon lays them out (F.Apply): each is known there from now on, and stays
-- saved there at the logout unless the player takes it off (P.Sync). One put back on the bars after the player took it
-- off is known there again.
function P.Seen()
    if not db then return end
    P.Library()
    for _, flyout in ipairs(list) do
        -- One picked up to be put on a bar has no button until it is set down: where it was stays known.
        if type(flyout.uid) == "string" and flyout.host then
            known[flyout.uid] = Spot(flyout)
            taken[flyout.uid] = nil
        end
    end
end
-- Off this character's bars by the player's hand (true), else refused (false): it stays on them.
function P.TakenOff(flyout, why)
    if not P.HANDS[why] then return Refused(flyout, why) end
    if type(flyout) == "table" and type(flyout.uid) == "string" then taken[flyout.uid] = true end
    return true
end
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

-- On this character's bars again by a place written for it (a code of bars taken): the place is kept at the next
-- save, whatever was let go of before.
function P.PutBack(uid)
    if type(uid) == "string" then taken[uid] = nil end
end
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

-- gone from the library, and so from every character's bars: by the player's hand only (P.HANDS), and kept out of
-- sight (P.Bin); true when it went
-- `before`: what it was before the change that did away with it (P.Bin)
function P.Remove(flyout, why, before)
    if type(flyout) ~= "table" then return false end
    if not P.HANDS[why] then return Refused(flyout, why) end
    -- only one of the player's flyouts: in Your Flyouts, or on these bars since the last look
    local mine = false
    for _, own in ipairs(db.library) do mine = mine or own == flyout end
    for _, own in ipairs(list) do mine = mine or own == flyout end
    if not mine then return false end
    P.Bin(flyout, why, before)
    if type(flyout.uid) == "string" then taken[flyout.uid] = true end
    for i = #db.library, 1, -1 do
        if db.library[i] == flyout then table.remove(db.library, i) end
    end
    listed[flyout] = nil
    for i = #list, 1, -1 do
        if list[i] == flyout then table.remove(list, i) end
    end
    return true
end

-- Where this character has each of its flyouts, kept for its next login. Read at the logout, before the game keeps
-- the saved data. What was saved is kept, and over it where each was last seen on these bars this session (P.Seen)
-- and where each stands now; a place goes only when the player took it off (P.TakenOff, P.Remove). No fault of the
-- addon's, and no login that failed half way, saves a flyout off the bars (NEVER WIPED, above). A place whose flyout
-- this login could not read (one kept out of sight as damaged) is kept too, for it to come back to.
function P.Sync()
    -- nothing is written from a laying out that did not finish (a fault at the login): what was saved stays
    if not (db and built) then return end
    P.Library()
    local placed = {}
    for uid, spot in pairs(type(Record().placed) == "table" and Record().placed or {}) do
        if type(uid) == "string" and type(spot) == "table" then placed[uid] = spot end
    end
    for uid, spot in pairs(known) do placed[uid] = Copy(spot) end
    for _, flyout in ipairs(list) do
        -- one in the hand, picked up to be put on a bar, is where it was until it is set down
        if type(flyout.uid) == "string" and flyout.host then
            placed[flyout.uid] = Spot(flyout)
        end
    end
    for uid in pairs(taken) do placed[uid] = nil end
    Record().placed = placed
end

-- this character's list, laid out from the library and where it put each
local function Build()
    built = false
    listed = {}
    -- A gap in the list (a fault, the saved data edited by hand) hides nothing after it: closed up, in order.
    local keys = {}
    for key in pairs(db.library) do
        if type(key) == "number" then keys[#keys + 1] = key end
    end
    if #keys ~= #db.library then
        table.sort(keys)
        local rows = {}
        for i, key in ipairs(keys) do rows[i] = db.library[key] end
        for _, key in ipairs(keys) do db.library[key] = nil end
        for i, row in ipairs(rows) do db.library[i] = row end
    end
    -- one that cannot be laid out (damaged) is kept out of sight, not dropped
    for i = #db.library, 1, -1 do
        if not Sound(db.library[i]) then
            if type(db.library[i]) == "table" then P.Bin(db.library[i], "damaged") end
            table.remove(db.library, i)
        end
    end
    list = {}
    local placed = type(Record().placed) == "table" and Record().placed or {}
    known = {}
    for uid, spot in pairs(placed) do
        if type(uid) == "string" and type(spot) == "table" then known[uid] = Copy(spot) end
    end
    for _, flyout in ipairs(db.library) do
        listed[flyout] = true
        local spot = type(flyout.uid) == "string" and placed[flyout.uid]
        if type(spot) == "table" then
            flyout.host, flyout.slot, flyout.at = spot.host, spot.slot, spot.at
            flyout.stood = Copy(spot.stood)
            flyout.specs, flyout.offs, flyout.left = Copy(spot.specs), Copy(spot.offs), Copy(spot.left)
            list[#list + 1] = flyout
        end
    end
    view = setmetatable({ flyouts = list }, {
        __index = function(_, key) return Settings()[key] end,
        __newindex = function(_, key, value) Settings()[key] = value end,
    })
    built = true
end

-- laid out anew from the saved data, and everything told
function P.Reload()
    Build()
    Fire()
end

-- Two flyouts alike but for where they stand
local PLACE = { host = true, slot = true, at = true, stood = true, specs = true, offs = true, lost = true,
    left = true }
local function Alike(a, b, depth)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    if (depth or 0) > 20 then return false end
    for key, value in pairs(a) do
        if not (depth == nil and PLACE[key]) and not Alike(value, b[key], (depth or 0) + 1) then return false end
    end
    for key, value in pairs(b) do
        if not (depth == nil and PLACE[key]) and a[key] == nil and value ~= nil then return false end
    end
    return true
end
-- Brings back from a snapshot (P.Snapshots) or a flyout kept out of sight (db.bin): each flyout Your Flyouts has not
-- now (by its uid), and where each character had it, on a button where that character has no flyout now (two the
-- snapshot had on one button, one waiting there for its ability, both come back). Nothing there now is changed or
-- taken away. `apart`: one whose uid is in Your Flyouts under another definition now (an import took it over) comes
-- back beside it, as a flyout of its own on no bars. Gives how many flyouts came back, and how many places on bars.
function P.Restore(snap, apart)
    if type(snap) == "table" and type(snap.pack) == "string" then snap = P.Unpack(snap.pack) end
    if not (db and type(snap) == "table") or P.Busy() then return 0, 0 end
    P.Sync()
    P.Before("restore")
    local have = {}
    for _, flyout in ipairs(db.library) do
        if type(flyout) == "table" and type(flyout.uid) == "string" then have[flyout.uid] = flyout end
    end
    local flyouts, spots = 0, 0
    for _, flyout in ipairs(type(snap.library) == "table" and snap.library or {}) do
        local now = Sound(flyout) and type(flyout.uid) == "string" and have[flyout.uid]
        local copy
        if Sound(flyout) and type(flyout.uid) == "string" and not now then
            copy = Copy(flyout)
        elseif now and apart and not Alike(now, flyout) then
            copy = Copy(flyout)
            copy.uid = NewId()
        end
        if copy then
            copy.host, copy.slot, copy.at, copy.stood, copy.lost = nil, nil, nil, nil, nil
            copy.specs, copy.offs, copy.left = nil, nil, nil
            P.ClicksSplit(copy.sets)
            P.PicksInner(copy.sets, {})
            db.library[#db.library + 1] = copy
            have[copy.uid], flyouts = copy, flyouts + 1
        end
    end
    for id, saved in pairs(type(snap.chars) == "table" and snap.chars or {}) do
        if type(id) == "string" and type(saved) == "table" and type(saved.placed) == "table" then
            -- a character whose record is gone (a fault) has it again, with these places
            if type(db.chars[id]) ~= "table" then db.chars[id] = { name = Keep(saved.name, {}) } end
            local record = db.chars[id]
            record.placed = type(record.placed) == "table" and record.placed or {}
            -- the buttons that hold a flyout of this character's now, before any brought back
            local hosts = {}
            for _, spot in pairs(record.placed) do
                if type(spot) == "table" and spot.host then hosts[spot.host] = true end
            end
            for uid, spot in pairs(saved.placed) do
                local free = type(spot) == "table" and not (spot.host and hosts[spot.host])
                if have[uid] and not record.placed[uid] and free then
                    record.placed[uid] = Copy(spot)
                    spots = spots + 1
                    if id == me.id then taken[uid] = nil end
                end
            end
        end
    end
    -- the kinds of the player's own it had that are gone now
    local mixes = type(snap.mixes) == "table" and type(snap.mixes.list) == "table" and snap.mixes.list or {}
    if #mixes > 0 then
        if type(db.mixes) ~= "table" then db.mixes = {} end
        if type(db.mixes.list) ~= "table" then db.mixes.list = {} end
        local kinds = {}
        for _, kind in ipairs(db.mixes.list) do
            if type(kind) == "table" then kinds[kind.id] = true end
        end
        for _, kind in ipairs(mixes) do
            if type(kind) == "table" and kind.id and not kinds[kind.id] then
                db.mixes.list[#db.mixes.list + 1] = Copy(kind)
                kinds[kind.id] = true
            end
        end
    end
    P.Reload()
    return flyouts, spots
end
-- A flyout kept out of sight (db.bin, newest first), brought back as from a snapshot of it alone, where each character
-- had it. One an import took over is in Your Flyouts still under its uid: it comes back beside that one.
function P.Unbin(i)
    local kept = P.Binned(i)
    if not kept then return 0, 0 end
    local chars, uid = {}, kept.flyout.uid
    for id, spot in pairs(type(uid) == "string" and type(kept.spots) == "table" and kept.spots or {}) do
        if type(spot) == "table" then chars[id] = { placed = { [uid] = spot } } end
    end
    local flyouts, spots = P.Restore({ library = { kept.flyout }, chars = chars }, true)
    if flyouts > 0 then table.remove(db.bin, i) end
    return flyouts, spots
end

-- One-time move of profiles' flyouts into the list; profiles keep theirs for older releases to read.
-- WasOn: a character's profile as P.Load would find it, following renames, else its own by name.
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
    -- Made whole first, then kept: the list is the sign that this was done, so a fault half way through leaves the
    -- profiles' flyouts to be read again at the next login.
    local library = {}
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
                library[#library + 1] = copy
                table.insert(copies[name], copy)
            end
        end
    end
    db.library = library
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

-- Until 1.10.0 a click with Ctrl, Alt or Shift held had one word for all three mouse buttons (clickCtrl, clickAlt,
-- clickShift). Each button has its own now (clickLeftCtrl, ...): that word is every button's.
function P.ClicksSplit(t)
    if type(t) ~= "table" then return false end
    local changed = false
    for held in pairs(CLICK_HELD) do
        local value = t[held]
        if value ~= nil then
            for button in pairs(CLICK_BUTTONS) do
                local key = button .. held:sub(#"click" + 1)
                if t[key] == nil then t[key] = value end
            end
            t[held], changed = nil, true
        end
    end
    return changed
end

-- Until 1.19.0 a flyout's keybind or a click on its button could be "pick": the flyout opened, and whatever was
-- picked next went on its button uncast. Since then a pick inside goes by what it is picked with (inKey, inLeft,
-- inRight, inMiddle: "show"; F.Inner). What a table of settings holds of the old is read into the new, once: that
-- keybind or click opens the flyout, and the pick that followed it shows: by its key for a keybind; for a click by
-- the left mouse button, or by that click's own button where a left click opens the flyout to cast from it.
-- `base`: the profile a flyout's own settings go by.
function P.PicksInner(t, base)
    if type(t) ~= "table" then return false end
    local changed = false
    local left = t.clickLeft
    if left == nil and type(base) == "table" then left = base.clickLeft end
    local leftOpens = (left or P.CLICK_DOES.clickLeft) == "open"
    local function Shows(key)
        if t[key] == nil then t[key] = "show" end
        changed = true
    end
    if t.keyShown == "pick" then
        -- (a flyout's own word for opening is false; a profile's is none)
        if base ~= nil then t.keyShown = false else t.keyShown = nil end
        Shows("inKey")
    end
    for _, held in ipairs({ "Ctrl", "Alt", "Shift" }) do
        if t["key" .. held] == "pick" then
            t["key" .. held] = "open"
            Shows("inKey")
        end
    end
    for button, inner in pairs({ clickLeft = "inLeft", clickRight = "inRight", clickMiddle = "inMiddle" }) do
        for _, held in ipairs({ "", "Ctrl", "Alt", "Shift" }) do
            if t[button .. held] == "pick" then
                t[button .. held] = "open"
                Shows(leftOpens and inner or "inLeft")
            end
        end
    end
    return changed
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
    -- the day's snapshot, of what the last logout saved, before anything of this login's touches it; one that fails
    -- (snapshots damaged in the saved data) stops nothing
    local snapped, fault = pcall(Snapshot)
    if not snapped and ns.Log then ns.Log("snapshot: not taken (" .. tostring(fault) .. ")") end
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
    -- Legacy account-wide settings: what the profile in use lacks is taken in once, then removed.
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
    for _, profile in pairs(db.profiles) do
        P.ClicksNew(profile)
        P.ClicksSplit(profile)
    end
    for _, flyout in ipairs(db.library) do
        if type(flyout) == "table" then P.ClicksSplit(flyout.sets) end
    end
    -- a keybind or click set to "pick": read into the picks inside (P.PicksInner), each flyout's own by the
    -- profile in use, then every profile's
    for _, flyout in ipairs(db.library) do
        if type(flyout) == "table" then P.PicksInner(flyout.sets, db.profiles[name]) end
    end
    for _, profile in pairs(db.profiles) do P.PicksInner(profile) end
    TidyBin()
    -- Two of one auto kind are both kept: nothing a player has is merged with another.
    Build()
    return view
end
