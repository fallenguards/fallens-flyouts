local _, ns = ...
-- luacheck: read globals time HasAction PlaceAction ClearCursor GetCursorInfo InCombatLockdown C_SpecializationInfo

-- Export codes: the flyouts of the parts picked (General, class, character) and their bar spots, or the flyouts on
-- the bars of one character in one talent spec with their slots (S.Specs, S.Bars).
-- Import updates known flyouts and adds the rest; the code is parsed as data, never run, and checked.
local S = {}
ns.Share = S
local P = ns.Profiles

local HEAD = "FallensFlyouts:1:"
-- the highest bar slot a code may name
local SLOT_MOST = 1000
-- what a code may hold at the most: how deep tables go, how long a text is, how many things a table has
local DEPTH, LETTERS, ITEMS = 8, 2048, 400
-- the kinds an icon can be, and what each flyout keeps that is this computer's or this session's alone
local KINDS = { spell = true, item = true, macro = true, mount = true, battlepet = true, equipmentset = true,
    outfit = true, marker = true, worldmarker = true, pet = true }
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
    P.PicksInner(out.sets, {})
    return out
end

-- a kind of the player's own that fills itself: the kind is the player's alone, and its flyout stays out of a code
local function OwnKind(flyout)
    local kind = flyout.auto and ns.Auto and ns.Auto.Kind and ns.Auto.Kind(flyout.auto)
    return kind ~= nil and kind.own == true
end

-- The slot a saved place stands on in one talent spec; for the spec "" (a client with none), where it stands.
local function SlotOf(spot, spec)
    if type(spot) ~= "table" then return nil end
    local slot
    if spec == "" then
        slot = spot.at or spot.slot
    else
        slot = type(spot.specs) == "table" and spot.specs[spec]
    end
    return type(slot) == "number" and slot or nil
end
-- The talent specs a character has flyouts on the bars of, each { key, count }, in order; on a client with no
-- specs, the one "" for its bars as they are. `own`: kinds of the player's own counted too (they leave no code).
-- `synced`: this character's places are written already.
function S.Specs(id, own, synced)
    local db = FallensFlyoutsDB or {}
    if not synced then P.Sync() end
    local record = type(db.chars) == "table" and db.chars[id]
    local spots = type(record) == "table" and type(record.placed) == "table" and record.placed or {}
    local counts, plain = {}, 0
    for _, flyout in ipairs(P.Library()) do
        local spot = flyout.uid and (own or not OwnKind(flyout)) and spots[flyout.uid]
        if type(spot) == "table" then
            if SlotOf(spot, "") then plain = plain + 1 end
            for key in pairs(type(spot.specs) == "table" and spot.specs or {}) do
                local stands = type(key) == "string" and key ~= "" and SlotOf(spot, key)
                if stands then counts[key] = (counts[key] or 0) + 1 end
            end
        end
    end
    local out = {}
    for key, count in pairs(counts) do out[#out + 1] = { key = key, count = count } end
    table.sort(out, function(a, b) return a.key < b.key end)
    if #out == 0 and plain > 0 then out[1] = { key = "", count = plain } end
    return out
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
-- `bars` { id, spec }: in place of the parts, the flyouts on that character's bars in that talent spec, with the
-- slot each stands on there.
function S.Export(picked, bars)
    local db = FallensFlyoutsDB or {}
    P.Sync()
    local owner = bars and type(db.chars) == "table" and db.chars[bars.id]
    local spots = type(owner) == "table" and type(owner.placed) == "table" and owner.placed or nil
    if bars and not spots then return nil, 0, 0 end
    local flyouts, uids, left, slots = {}, {}, 0, {}
    for _, flyout in ipairs(P.Library()) do
        local scope = P.Scope(flyout)
        local take
        if bars then
            take = flyout.uid and SlotOf(spots[flyout.uid], bars.spec)
        else
            take = (scope == "general" and picked.general) or (scope == "class" and picked["class:" .. tostring(
                flyout.class)]) or (scope == "char" and picked["char:" .. tostring(flyout.owner)])
        end
        if take and OwnKind(flyout) then
            left = left + 1
        elseif take then
            local copy = Flyout(flyout)
            if copy then
                flyouts[#flyouts + 1] = copy
                uids[copy.uid or ""] = true
                if bars then slots[copy.uid] = take end
            end
        end
    end
    local chars = {}
    for key in pairs(bars and {} or picked) do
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
    local whole = { flyouts = flyouts, chars = chars }
    if bars then
        whole.bars = { id = bars.id, spec = bars.spec, name = owner.name, class = owner.class, slots = slots }
    end
    Write(whole, out, 0)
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
    -- one spec's bars: each flyout's slot there, whole numbers in reach alone
    local bars
    local told = payload.bars
    if type(told) == "table" and type(told.slots) == "table" then
        local slots, any = {}, false
        for uid, slot in pairs(told.slots) do
            slot = tonumber(slot)
            if type(uid) == "string" and slot and slot >= 1 and slot <= SLOT_MOST and slot % 1 == 0 then
                slots[uid], any = slot, true
            end
        end
        if any then
            bars = { slots = slots, id = type(told.id) == "string" and told.id or nil,
                spec = type(told.spec) == "string" and told.spec or nil,
                name = type(told.name) == "string" and told.name or nil,
                class = type(told.class) == "string" and told.class or nil }
        end
    end
    return { flyouts = flyouts, chars = chars, bars = bars }
end

-- Whether this character can put an ability on a bar: a spell it has, a macro it can find, a mount, pet, gear set
-- or outfit it has; an item always.
function S.Can(entry)
    if type(entry) ~= "table" then return false end
    local kind = ns.Bars.Kinds[entry.kind]
    if kind then return kind.Known(entry.id) == true end
    if entry.kind == "spell" then return not ns.Flyouts.Unlearned(entry.id) end
    if entry.kind == "macro" then return ns.Macros.Find(entry) ~= nil end
    return entry.kind == "item"
end

-- One spec's bars from a code, onto the bars of this character in the spec in use. Each flyout whose first ability
-- this character has goes to the button of the slot it stood on, where a button in view stands for that slot, the
-- slot is empty or holds that ability already, and no other flyout is that button's. Nothing is put over what a
-- slot holds. `go`: do it (out of a fight, the code's flyouts in the list already); else it is counted alone.
-- Gives { total, placed, cannot, skipped, there, elsewhere, name, spec }; nil for a code with no bars. Of `placed`,
-- `there` stood on their button already; of `skipped`, `elsewhere` are on these bars on another button.
function S.Bars(payload, go)
    local bars = type(payload) == "table" and payload.bars
    local F, B = ns.Flyouts, ns.Bars
    if not (bars and F and B) then return nil end
    local out = { total = 0, placed = 0, cannot = 0, skipped = 0, there = 0, elsewhere = 0, name = bars.name,
        spec = bars.spec }
    local db, me = FallensFlyoutsDB or {}, P.Me()
    local record = me and type(db.chars) == "table" and db.chars[me.id]
    go = go and type(record) == "table" and not InCombatLockdown()
    if go then record.placed = type(record.placed) == "table" and record.placed or {} end
    local byUid = {}
    for _, flyout in ipairs(P.Library()) do
        if flyout.uid then byUid[flyout.uid] = flyout end
    end
    local buttons, spec, given = B.Known() or B.All(true), F.Spec(), {}
    for _, flyout in ipairs(payload.flyouts) do
        local uid = flyout.uid
        local slot = uid and bars.slots[uid]
        if slot then
            out.total = out.total + 1
            local mine = byUid[uid] or flyout
            local main = mine.main or flyout.main
            local name = B.FindSlot(slot, buttons, false)
            -- on these bars now: on that very button it is there already; on another it stays where it is
            local unit = byUid[uid] and F.UnitOf(mine)
            local at = unit and unit.host and unit.host:GetName()
            local same = main ~= nil and B.HoldsAt(slot, main)
            local why
            if not main or not S.Can(main) then
                why = "cannot: its first ability is not this character's"
                out.cannot = out.cannot + 1
            elseif at and at == name then
                why = "there already"
                out.placed, given[slot] = out.placed + 1, true
                out.there = out.there + 1
            elseif at then
                why = "left alone: on these bars already, on " .. at
                out.elsewhere = out.elsewhere + 1
            elseif not name then
                why = "left alone: no button in view stands for that slot"
            elseif given[slot] or F.SlotTaken(mine, name, slot) then
                why = "left alone: that button has another flyout"
            elseif HasAction(slot) and not same then
                why = "left alone: the slot holds something else"
            end
            if why then
                if why:find("^left") then out.skipped = out.skipped + 1 end
                if go then
                    ns.Log(("bars code: %s, slot %d (%s): %s"):format(main and F.Name(main) or "?", slot,
                        tostring(name), why))
                end
            else
                local put = true
                if go and not same then
                    ClearCursor()
                    F.Pickup(main)
                    local now = ns.Drop and ns.Drop.Carried()
                    put = now ~= nil and F.Same(now, main)
                    if put then
                        PlaceAction(slot)
                        put = GetCursorInfo() == nil or B.HoldsAt(slot, main)
                    end
                    ClearCursor()
                end
                if not put then
                    out.cannot = out.cannot + 1
                else
                    out.placed, given[slot] = out.placed + 1, true
                end
                if go then
                    ns.Log(("bars code: %s, slot %d (%s): %s"):format(F.Name(main), slot, tostring(name),
                        not put and "cannot: the game put nothing on the cursor for it"
                        or same and "put on its button, which held its ability already"
                        or "its ability put on the empty slot, and it on its button"))
                end
                if go and put then
                    -- its place on these bars, this spec's slot with those of the others it has
                    local spot = type(record.placed[uid]) == "table" and record.placed[uid] or {}
                    spot.host, spot.at, spot.slot = name, slot, F.SlotOn(B.Named(name))
                    if spec then
                        spot.specs = type(spot.specs) == "table" and spot.specs or {}
                        spot.specs[spec] = slot
                        if type(spot.offs) == "table" then
                            spot.offs[spec] = nil
                            if next(spot.offs) == nil then spot.offs = nil end
                        end
                    end
                    local stood = { slot }
                    for _, was in ipairs(type(spot.stood) == "table" and spot.stood or {}) do
                        if was ~= slot and #stood < (F.STOOD or 10) then stood[#stood + 1] = was end
                    end
                    spot.stood = stood
                    record.placed[uid] = spot
                    P.PutBack(uid)
                end
            end
        end
    end
    return out
end

-- One spec's bars of a character of this account, as S.Bars reads a code's: the flyouts themselves, each with the
-- slot it stands on there. No code is made, and kinds of the player's own are in.
function S.BarsOf(id, spec)
    local db = FallensFlyoutsDB or {}
    P.Sync()
    local owner = type(db.chars) == "table" and db.chars[id]
    local spots = type(owner) == "table" and type(owner.placed) == "table" and owner.placed
    if not spots then return nil end
    local flyouts, slots = {}, {}
    for _, flyout in ipairs(P.Library()) do
        local slot = flyout.uid and SlotOf(spots[flyout.uid], spec)
        if slot then
            flyouts[#flyouts + 1] = flyout
            slots[flyout.uid] = slot
        end
    end
    if #flyouts == 0 then return nil end
    return { flyouts = flyouts, chars = {},
        bars = { id = id, spec = spec, name = owner.name, class = owner.class, slots = slots } }
end

-- A talent group's name where the game has two groups of one class's trees: the tree most of the group's points are
-- in, as the game names it. This character's are read from the game and kept with its record, for another character
-- to name them by; a group with no points spent, or a client that says nothing of it, has none.
function S.NoteSpecs()
    local db, me = FallensFlyoutsDB, P.Me()
    local record = me and type(db) == "table" and type(db.chars) == "table" and db.chars[me.id]
    local info = C_SpecializationInfo
    if type(record) ~= "table" or type(info) ~= "table" then return end
    if type(info.GetSpecializationInfo) ~= "function" then return end
    local names = {}
    for group = 1, 2 do
        local best, most = nil, 0
        for index = 1, 4 do
            local ok, name, spent = pcall(function()
                local _, n, _, _, _, _, points = info.GetSpecializationInfo(index, false, false, nil, nil, group)
                if type(n) == "string" and n ~= "" and type(points) == "number" then return n, points end
            end)
            if ok and name and spent > most then best, most = name, spent end
        end
        if best then names["g" .. group] = best end
    end
    record.specNames = next(names) ~= nil and names or nil
end
-- the name kept for a character's talent group ("g1", "g2"), nil with none
function S.SpecNamed(id, key)
    local db = FallensFlyoutsDB or {}
    local record = type(db.chars) == "table" and db.chars[id]
    local names = type(record) == "table" and record.specNames
    return type(names) == "table" and type(names[key]) == "string" and names[key] or nil
end

-- Whose bars this character can copy: each character's each talent spec with flyouts on its bars, this
-- character's first, its spec in use left out. Each { key, id, spec, name, class, count, specs, mine }.
function S.Sources()
    S.NoteSpecs()
    local me, F = P.Me(), ns.Flyouts
    local now = F and F.Spec and F.Spec() or ""
    local mine, others = {}, {}
    for _, part in ipairs(S.Parts()) do
        if part.kind == "char" then
            local own = me ~= nil and part.id == me.id
            local specs = S.Specs(part.id, true, true)
            for _, spec in ipairs(specs) do
                if not (own and (spec.key == now or spec.key == "")) then
                    local list = own and mine or others
                    list[#list + 1] = { key = part.id .. "|" .. spec.key, id = part.id, spec = spec.key,
                        name = part.name, class = part.class, count = spec.count, specs = specs, mine = own }
                end
            end
        end
    end
    for _, source in ipairs(others) do mine[#mine + 1] = source end
    return mine
end

-- Those bars onto this character's in the spec in use, as S.Bars puts a code's; `go` false counts alone. Each is
-- the same flyout, on these bars too: nothing joins the list or leaves it.
function S.Copy(id, spec, go)
    local payload = S.BarsOf(id, spec)
    if not payload then return nil end
    go = go and not InCombatLockdown()
    local out = S.Bars(payload, go)
    if go then P.Reload() end
    return out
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
    -- one spec's bars: how many would go on this character's now, counted and nothing done
    out.bars = S.Bars(payload, false)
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
-- added, brought up to date, and put on bars; for a code of one spec's bars, what went on this character's (S.Bars).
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
    local bars = S.Bars(payload, true)
    P.Reload()
    return added, updated, placed, bars
end
