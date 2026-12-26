local _, ns = ...
-- luacheck: read globals time

-- Export codes: the flyouts of the parts picked (General, class, character) and their bar spots.
-- Import updates known flyouts and adds the rest; the code is parsed as data, never run, and checked.
local S = {}
ns.Share = S
local P = ns.Profiles

local HEAD = "FallensFlyouts:1:"
-- what a code may hold at the most: how deep tables go, how long a text is, how many things a table has
local DEPTH, LETTERS, ITEMS = 8, 2048, 400
-- the kinds an icon can be, and what each flyout keeps that is this computer's or this session's alone
local KINDS = { spell = true, item = true, macro = true, mount = true, battlepet = true, equipmentset = true,
    outfit = true }
local LOCAL = { host = true, slot = true, at = true, stood = true, specs = true, offs = true,
    left = true, lost = true, have = true, number = true, last = true }
-- the sides of its button a flyout can open from, and run along
local WAYS = { UP = true, DOWN = true, LEFT = true, RIGHT = true }

-- TEXT: a table as a run of letters. A string: S, its length, a colon, itself. A number: N, it, a semicolon. True and
-- false: B1, B0. A table: T, each key and its value, E.
local function Write(value, out, depth)
    local kind = type(value)
    if kind == "string" then
        out[#out + 1] = "S" .. #value .. ":" .. value
    elseif kind == "number" then
        out[#out + 1] = ("N%.17g;"):format(value)
    elseif kind == "boolean" then
        out[#out + 1] = value and "B1" or "B0"
    elseif kind == "table" and depth < DEPTH then
        out[#out + 1] = "T"
        for key, item in pairs(value) do
            local keyKind, itemKind = type(key), type(item)
            if (keyKind == "string" or keyKind == "number") and (itemKind == "string" or itemKind == "number"
                or itemKind == "boolean" or itemKind == "table") then
                Write(key, out, depth + 1)
                Write(item, out, depth + 1)
            end
        end
        out[#out + 1] = "E"
    end
end

-- the letters back into a table; nil for anything that is not written so
local function Read(text, at, depth)
    local tag = text:sub(at, at)
    if tag == "S" then
        local colon = text:find(":", at + 1, true)
        local size = colon and tonumber(text:sub(at + 1, colon - 1))
        if not size or size < 0 or size > LETTERS or size % 1 ~= 0 then return nil end
        local value = text:sub(colon + 1, colon + size)
        if #value ~= size then return nil end
        return value, colon + size + 1
    elseif tag == "N" then
        local semi = text:find(";", at + 1, true)
        local value = semi and tonumber(text:sub(at + 1, semi - 1))
        if not value or value ~= value or value == math.huge or value == -math.huge then return nil end
        return value, semi + 1
    elseif tag == "B" then
        local bit = text:sub(at + 1, at + 1)
        if bit ~= "1" and bit ~= "0" then return nil end
        return bit == "1", at + 2
    elseif tag == "T" then
        if depth >= DEPTH then return nil end
        local out, count = {}, 0
        at = at + 1
        while text:sub(at, at) ~= "E" do
            local key, item
            key, at = Read(text, at, depth + 1)
            if key == nil or type(key) == "table" or type(key) == "boolean" then return nil end
            item, at = Read(text, at, depth + 1)
            if item == nil then return nil end
            count = count + 1
            if count > ITEMS then return nil end
            out[key] = item
        end
        return out, at + 1
    end
    return nil
end

-- Base 64, so that the code is letters, digits, plus and slash alone, which an edit box keeps as they are
local LETTERS64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VALUE = {}
for i = 1, 64 do VALUE[LETTERS64:sub(i, i)] = i - 1 end
local function Encode(raw)
    local out = {}
    for i = 1, #raw, 3 do
        local a, b, c = raw:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local d1, d2 = math.floor(n / 262144), math.floor(n / 4096) % 64
        local d3, d4 = math.floor(n / 64) % 64, n % 64
        out[#out + 1] = LETTERS64:sub(d1 + 1, d1 + 1) .. LETTERS64:sub(d2 + 1, d2 + 1)
            .. (b and LETTERS64:sub(d3 + 1, d3 + 1) or "=") .. (c and LETTERS64:sub(d4 + 1, d4 + 1) or "=")
    end
    return table.concat(out)
end
local function Decode(code)
    code = code:gsub("[%s]", "")
    if #code % 4 ~= 0 then return nil end
    local out = {}
    for i = 1, #code, 4 do
        local chunk = code:sub(i, i + 3)
        local pad = chunk:find("=", 1, true)
        if pad and (pad < 3 or (pad == 3 and chunk:sub(4, 4) ~= "=") or i + 3 < #code) then return nil end
        local n = 0
        for k = 1, 4 do
            local letter = chunk:sub(k, k)
            local v = letter == "=" and 0 or VALUE[letter]
            if v == nil then return nil end
            n = n * 64 + v
        end
        local a, b, c = math.floor(n / 65536), math.floor(n / 256) % 256, n % 256
        out[#out + 1] = string.char(a)
        if not pad or pad > 3 then out[#out + 1] = string.char(b) end
        if not pad then out[#out + 1] = string.char(c) end
    end
    return table.concat(out)
end
S.Encode, S.Decode = Encode, Decode

-- an icon as it may be kept: its kind, its id, and the little it carries besides (a macro's text, its key)
local function Entry(entry, inner)
    if type(entry) ~= "table" or not KINDS[entry.kind] then return nil end
    local id = entry.id
    if type(id) ~= "number" and type(id) ~= "string" then return nil end
    local out = { kind = entry.kind, id = id }
    if type(entry.text) == "string" then out.text = entry.text end
    if type(entry.key) == "string" then out.key = entry.key end
    if type(entry.pad) == "string" then out.pad = entry.pad end
    if type(entry.spot) == "number" then out.spot = entry.spot end
    -- a flyout of its own: its side and its icons, each checked, none of them holding another
    local nest = not inner and entry.nest
    if type(nest) == "table" and type(nest.entries) == "table" then
        local icons = {}
        for _, one in ipairs(nest.entries) do icons[#icons + 1] = Entry(one, true) end
        if #icons > 1 then
            out.nest = { nested = true, side = WAYS[nest.side] and nest.side or nil, entries = icons }
        end
    end
    return out
end

local function Copy(value, depth)
    if type(value) ~= "table" then return value end
    if depth >= DEPTH then return nil end
    local out = {}
    for key, item in pairs(value) do out[key] = Copy(item, depth + 1) end
    return out
end

-- A flyout as a code holds it, or as it is kept from one: what is this computer's alone left out, its icons each
-- checked, one with none left (that fills itself from nothing) refused. Nil for one that is not a flyout.
local function Flyout(flyout)
    if type(flyout) ~= "table" or type(flyout.entries) ~= "table" then return nil end
    local out = {}
    for key, value in pairs(flyout) do
        if type(key) == "string" and not LOCAL[key] then out[key] = Copy(value, 1) end
    end
    local entries = {}
    for _, entry in ipairs(flyout.entries) do entries[#entries + 1] = Entry(entry) end
    out.entries = entries
    if type(flyout.all) == "table" then
        local all = {}
        for _, entry in ipairs(flyout.all) do all[#all + 1] = Entry(entry) end
        out.all = all
    end
    out.main = Entry(flyout.main) or entries[1]
    if flyout.first ~= nil then out.first = Entry(flyout.first) end
    if not out.main and not flyout.auto then return nil end
    if out.auto ~= nil and type(out.auto) ~= "string" then return nil end
    -- one that fills itself, of a kind this release does not know: nothing to fill it
    if out.auto ~= nil and ns.Auto and ns.Auto.Kind and not ns.Auto.Kind(out.auto) then return nil end
    for _, key in ipairs({ "uid", "class", "owner", "name", "scope", "tip", "tipMode" }) do
        if out[key] ~= nil and type(out[key]) ~= "string" then out[key] = nil end
    end
    -- the rest of its own fields, each of its kind or left out (a code can come from anyone, damaged or made by hand)
    if out.icon ~= nil and type(out.icon) ~= "number" and type(out.icon) ~= "string" then out.icon = nil end
    if not WAYS[out.side] then out.side, out.run, out.mid = nil, nil, nil end
    if out.run ~= nil and not WAYS[out.run] then out.run, out.mid = nil, nil end
    for _, key in ipairs({ "mid", "face", "cross", "dpadFirst", "order", "soonest", "helpHarm" }) do
        if out[key] ~= nil and type(out[key]) ~= "boolean" then out[key] = nil end
    end
    if out.sets ~= nil and type(out.sets) ~= "table" then out.sets = nil end
    for key, value in pairs(out.sets or {}) do
        local plain = type(value) == "boolean" or type(value) == "number" or type(value) == "string"
        if type(key) ~= "string" or not plain then out.sets[key] = nil end
    end
    -- a code made by 1.6.0: its clicks, read into each mouse button's own (Core/Profiles.lua, P.ClicksNew)
    if out.sets and P.ClicksNew(out.sets, {}) and next(out.sets) == nil then out.sets = nil end
    P.ClicksSplit(out.sets)
    return out
end

-- a kind of the player's own that fills itself: the kind is the player's alone, and its flyout stays out of a code
local function OwnKind(flyout)
    local kind = flyout.auto and ns.Auto and ns.Auto.Kind and ns.Auto.Kind(flyout.auto)
    return kind ~= nil and kind.own == true
end

-- The parts a code can hold: General, each class with flyouts listed under it, each character with flyouts of its
-- own or on its bars. Each { key, kind, name, count }.
function S.Parts()
    local db = FallensFlyoutsDB or {}
    local general, classes, chars, counts = 0, {}, {}, {}
    for _, flyout in ipairs(P.Library()) do
        if not OwnKind(flyout) then
            local scope = P.Scope(flyout)
            if scope == "general" then
                general = general + 1
            elseif scope == "class" and flyout.class then
                counts["class:" .. flyout.class] = (counts["class:" .. flyout.class] or 0) + 1
                classes[flyout.class] = true
            elseif scope == "char" and flyout.owner then
                counts["char:" .. flyout.owner] = (counts["char:" .. flyout.owner] or 0) + 1
                chars[flyout.owner] = true
            end
        end
    end
    P.Sync()
    for id, record in pairs(db.chars or {}) do
        if type(record) == "table" and type(record.placed) == "table" and next(record.placed) then chars[id] = true end
    end
    local out = { { key = "general", kind = "general", count = general } }
    local list = {}
    for token in pairs(classes) do list[#list + 1] = token end
    table.sort(list)
    for _, token in ipairs(list) do
        out[#out + 1] = { key = "class:" .. token, kind = "class", token = token, count = counts["class:" .. token] }
    end
    list = {}
    for id in pairs(chars) do list[#list + 1] = id end
    table.sort(list, function(a, b)
        local ra, rb = db.chars[a] or {}, db.chars[b] or {}
        return tostring(ra.name or a) < tostring(rb.name or b)
    end)
    for _, id in ipairs(list) do
        local record = db.chars[id] or {}
        out[#out + 1] = { key = "char:" .. id, kind = "char", id = id, name = record.name, class = record.class,
            count = counts["char:" .. id] or 0 }
    end
    return out
end

-- The code of the parts picked (`picked[key]` true), and how many flyouts it holds; nil when it holds nothing.
function S.Export(picked)
    local db = FallensFlyoutsDB or {}
    P.Sync()
    local flyouts, uids, left = {}, {}, 0
    for _, flyout in ipairs(P.Library()) do
        local scope = P.Scope(flyout)
        local take = (scope == "general" and picked.general) or (scope == "class" and picked["class:" .. tostring(
            flyout.class)]) or (scope == "char" and picked["char:" .. tostring(flyout.owner)])
        if take and OwnKind(flyout) then
            left = left + 1
        elseif take then
            local copy = Flyout(flyout)
            if copy then
                flyouts[#flyouts + 1] = copy
                uids[copy.uid or ""] = true
            end
        end
    end
    local chars = {}
    for key in pairs(picked) do
        local id = picked[key] and key:match("^char:(.+)$")
        local record = id and db.chars[id]
        if type(record) == "table" then
            local placed = {}
            for uid, spot in pairs(type(record.placed) == "table" and record.placed or {}) do
                if uids[uid] and type(spot) == "table" then
                    placed[uid] = { host = spot.host, slot = spot.slot, at = spot.at }
                end
            end
            chars[id] = { name = record.name, class = record.class, placed = placed }
        end
    end
    if #flyouts == 0 then return nil, 0, left end
    local out = {}
    Write({ flyouts = flyouts, chars = chars }, out, 0)
    return HEAD .. Encode(table.concat(out)), #flyouts, left
end

-- What a code holds, read and checked; nil and nothing else for one that is not a code of these.
function S.Read(code)
    if type(code) ~= "string" then return nil end
    code = code:gsub("^%s+", ""):gsub("%s+$", "")
    if code:sub(1, #HEAD) ~= HEAD then return nil end
    local raw = Decode(code:sub(#HEAD + 1))
    if not raw then return nil end
    local ok, payload, at = pcall(Read, raw, 1, 0)
    if not ok or type(payload) ~= "table" or at ~= #raw + 1 or type(payload.flyouts) ~= "table" then return nil end
    local flyouts = {}
    for _, flyout in ipairs(payload.flyouts) do
        local kept = Flyout(flyout)
        if kept then flyouts[#flyouts + 1] = kept end
    end
    local chars = {}
    for id, record in pairs(type(payload.chars) == "table" and payload.chars or {}) do
        if type(id) == "string" and type(record) == "table" then
            local placed = {}
            for uid, spot in pairs(type(record.placed) == "table" and record.placed or {}) do
                if type(uid) == "string" and type(spot) == "table" and type(spot.host) == "string" then
                    placed[uid] = { host = spot.host, slot = tonumber(spot.slot), at = tonumber(spot.at) }
                end
            end
            chars[id] = { name = type(record.name) == "string" and record.name or nil,
                class = type(record.class) == "string" and record.class or nil, placed = placed }
        end
    end
    if #flyouts == 0 then return nil end
    return { flyouts = flyouts, chars = chars }
end

-- What a code read holds, to show before it is taken: the flyouts by where they are listed, and the characters of
-- this account it has the bars of. { total, general, classes = { [token] = n }, chars = { [name] = n }, here = n }
function S.Inspect(payload)
    local db = FallensFlyoutsDB or {}
    local out = { total = #payload.flyouts, general = 0, classes = {}, own = 0, here = 0 }
    for _, flyout in ipairs(payload.flyouts) do
        local scope = P.Scope(flyout)
        if scope == "general" then
            out.general = out.general + 1
        elseif scope == "class" then
            local token = flyout.class or "?"
            out.classes[token] = (out.classes[token] or 0) + 1
        else
            out.own = out.own + 1
        end
    end
    for id in pairs(payload.chars) do
        if type(db.chars[id]) == "table" then out.here = out.here + 1 end
    end
    return out
end

-- two values alike, tables by what they hold
local function Alike(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for key, value in pairs(a) do
        if not Alike(value, b[key]) then return false end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

-- A flyout's own words, whole: where it stands left out, and the items it hides just now among its icons
local function Told(flyout)
    local out = {}
    for key, value in pairs(flyout) do
        if not LOCAL[key] then out[key] = value end
    end
    if type(out.all) == "table" then out.entries, out.all = out.all, nil end
    return out
end
-- Takes a code read: each flyout the list holds already (by its own name) brought up to date, each other added; one
-- listed for a character not of this account is listed for this one; each character of this account the code has
-- the bars of gets its flyouts where they were, where nothing of its own is on that button. Gives how many were
-- added, brought up to date, and put on bars.
function S.Take(payload)
    local db = FallensFlyoutsDB
    P.Sync()
    -- what it was right before, for the restore (NEVER WIPED, Core/Profiles.lua)
    P.Before("import")
    local library = P.Library()
    local byUid = {}
    for _, flyout in ipairs(library) do
        if flyout.uid then byUid[flyout.uid] = flyout end
    end
    local me = P.Me()
    local added, updated, placed = 0, 0, 0
    for _, flyout in ipairs(payload.flyouts) do
        if flyout.owner and type(db.chars[flyout.owner]) ~= "table" then flyout.owner = me.id end
        local have = flyout.uid and byUid[flyout.uid]
        if have then
            -- What it held before is kept out of sight first, when the code's differs (NEVER WIPED, Core/Profiles.lua):
            -- an old code taken over a flyout changed since brings back nothing lost.
            if not Alike(Told(have), Told(flyout)) then P.Bin(have, "import") end
            for key in pairs(have) do
                if not LOCAL[key] then have[key] = nil end
            end
            for key, value in pairs(flyout) do have[key] = value end
            updated = updated + 1
        else
            if not flyout.uid then flyout.uid = ("%x-import-%x"):format(type(time) == "function" and time() or 0,
                math.random(0, 0xFFFFFF)) end
            library[#library + 1] = flyout
            byUid[flyout.uid] = flyout
            added = added + 1
        end
    end
    for id, record in pairs(payload.chars) do
        local here = db.chars[id]
        if type(here) == "table" then
            here.placed = type(here.placed) == "table" and here.placed or {}
            -- A button holding this character's flyout keeps it; two from the code on one button both go there:
            -- one on it, the other waiting there for its ability.
            local taken = {}
            for _, spot in pairs(here.placed) do
                if type(spot) == "table" and spot.host then taken[spot.host] = true end
            end
            for uid, spot in pairs(record.placed) do
                if byUid[uid] and not here.placed[uid] and not taken[spot.host] then
                    here.placed[uid] = spot
                    placed = placed + 1
                end
            end
        end
    end
    P.Reload()
    return added, updated, placed
end
