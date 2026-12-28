local _, ns = ...
-- luacheck: read globals UIParent GetTime GetBindingAction EnumerateFrames HasAction GetActionInfo GetActionText
-- luacheck: read globals issecretvalue GetNumMacros GetMacroInfo GetMacroSpell C_Spell C_MountJournal PlayerHasToy
-- luacheck: read globals C_PetJournal C_ToyBox C_EquipmentSet C_TransmogOutfitInfo C_ActionBar Constants
-- luacheck: read globals C_Item IsConsumableAction PlaceRaidMarker GetPetActionInfo GetPetActionSlotUsable

-- Action buttons, whoever made them, found by what they are.
local B = {}
ns.Bars = B

-- the game's own bars: button name to binding command
local CLIENT_BARS = {
    { "ActionButton", "ACTIONBUTTON" },
    { "MultiBarBottomLeftButton", "MULTIACTIONBAR1BUTTON" },
    { "MultiBarBottomRightButton", "MULTIACTIONBAR2BUTTON" },
    { "MultiBarRightButton", "MULTIACTIONBAR3BUTTON" },
    { "MultiBarLeftButton", "MULTIACTIONBAR4BUTTON" },
    { "MultiBar5Button", "MULTIACTIONBAR5BUTTON" },
    { "MultiBar6Button", "MULTIACTIONBAR6BUTTON" },
    { "MultiBar7Button", "MULTIACTIONBAR7BUTTON" },
}
local MODS = { "", "SHIFT-", "CTRL-", "ALT-", "CTRL-SHIFT-", "ALT-SHIFT-", "ALT-CTRL-", "ALT-CTRL-SHIFT-" }
local PAD_KEYS = {
    "PAD1", "PAD2", "PAD3", "PAD4", "PAD5", "PAD6", "PADDUP", "PADDRIGHT", "PADDDOWN", "PADDLEFT",
    "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER", "PADLSTICK", "PADRSTICK",
    "PADPADDLE1", "PADPADDLE2", "PADPADDLE3", "PADPADDLE4", "PADFORWARD", "PADBACK",
}
local OTHER_KEYS = {
    "-", "=", "[", "]", "\\", ";", "'", ",", ".", "/", "`", "SPACE", "TAB", "ENTER", "BACKSPACE", "DELETE", "INSERT",
    "HOME", "END", "PAGEUP", "PAGEDOWN", "UP", "DOWN", "LEFT", "RIGHT", "NUMPADDIVIDE", "NUMPADMULTIPLY",
    "NUMPADMINUS", "NUMPADPLUS", "NUMPADDECIMAL", "MOUSEWHEELUP", "MOUSEWHEELDOWN",
}
local BAR_BUTTON = 45
-- how many buttons along its bar a button looks for one to read the bar's run from
local NEIGHBORS = 11
-- the game's gamepad bind dialog shows copies of the console bar: no bar of anyone's
local DIALOG_COPIES = "^GamepadActionBarEditFrame"
-- and gamepad mode has bars of its own
local PAD_BARS = "^GamepadMainActionBarFrame"

local universe, keyMap, keyMapAt, inventory, inventoryAt

local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end

local function Plain(v)
    if type(v) ~= "number" or Secret(v) then return nil end
    return v
end
B.Plain = Plain

local function Universe()
    if universe then return universe end
    local base = {}
    for c = 65, 90 do base[#base + 1] = string.char(c) end
    for d = 0, 9 do
        base[#base + 1] = tostring(d)
        base[#base + 1] = "NUMPAD" .. d
    end
    for f = 1, 24 do base[#base + 1] = "F" .. f end
    for b = 3, 31 do base[#base + 1] = "BUTTON" .. b end
    for _, key in ipairs(OTHER_KEYS) do base[#base + 1] = key end
    for _, key in ipairs(PAD_KEYS) do base[#base + 1] = key end
    universe = {}
    for _, mod in ipairs(MODS) do
        for _, key in ipairs(base) do universe[#universe + 1] = mod .. key end
    end
    return universe
end

-- what every key does now: action to its keys
function B.KeyMap(fresh)
    local now = GetTime()
    if not fresh and keyMap and now - keyMapAt < 1 then return keyMap end
    keyMap, keyMapAt = {}, now
    for _, key in ipairs(Universe()) do
        local action = GetBindingAction(key, true)
        if action and action ~= "" then
            local keys = keyMap[action]
            if not keys then
                keys = {}
                keyMap[action] = keys
            end
            keys[#keys + 1] = key
        end
    end
    return keyMap
end

local function ClientCommand(name)
    for _, bar in ipairs(CLIENT_BARS) do
        local index = name:match("^" .. bar[1] .. "(%d+)$")
        if index then return bar[2] .. index end
    end
end

-- whether a name is a button of the game's own bars, by name alone
function B.Stock(name)
    return type(name) == "string" and ClientCommand(name) ~= nil
end

-- the number of one of the game's bars, by its buttons' name without theirs
function B.Number(stem)
    for n, bar in ipairs(CLIENT_BARS) do
        if bar[1] == stem then return n end
    end
end

-- The keys that press the game's own bar buttons by the game's own commands now, each with its button's name,
-- in the order of the bars. A key another addon has taken for a button of its own presses that button, and is
-- not among them. Read off the last reading of the keys (B.KeyMap).
function B.ClientKeys()
    local map, out = B.KeyMap(), {}
    for _, bar in ipairs(CLIENT_BARS) do
        for i = 1, 12 do
            local name = bar[1] .. i
            if type(_G[name]) == "table" then
                for _, key in ipairs(map[bar[2] .. i] or {}) do out[#out + 1] = { key = key, name = name } end
            end
        end
    end
    return out
end

function B.Slot(button)
    local slot = button.action
    if type(slot) ~= "number" or slot <= 0 then slot = button:GetAttribute("action") end
    if type(slot) == "number" and slot > 0 then return slot end
end

-- Every frame there is gets asked: only by the frame calls themselves, never by a frame's own field
-- of the same name. The game's spellbook entries have a GetName of their own (a spell's name), which
-- fails on an entry with no spell.
local FrameName, FrameIsType = UIParent.GetName, UIParent.IsObjectType
-- Probes a frame under pcall; one that errors is no action button.
-- IsForbidden can answer false for a forbidden frame, and any call on that frame errors.
local function Asked(frame)
    if frame:IsForbidden() then return false end
    -- the cheap and certain test first: anything but a check button is no action button
    if not FrameIsType(frame, "CheckButton") then return false end
    local name = FrameName(frame)
    return type(name) == "string" and frame:IsProtected() and not name:find(DIALOG_COPIES)
        and frame:GetAttribute("type") == "action" and B.Slot(frame) ~= nil
end
local function IsButton(frame)
    local ok, yes = pcall(Asked, frame)
    return ok and yes == true
end
B.IsButton = IsButton
-- one of the bind dialog's copies of a bar button, asked the same way
local function CopyAsked(frame)
    if frame:IsForbidden() or not FrameIsType(frame, "CheckButton") then return false end
    local name = FrameName(frame)
    return type(name) == "string" and name:find(DIALOG_COPIES) ~= nil
end

-- The copies of the bar's buttons that the game's bind dialog shows while it is up (the bar itself is
-- put away then), by the slot each stands for: its ID, which is what the dialog itself reads off it.
-- `seen`: only those in view.
local FrameID, FrameSeen = UIParent.GetID, UIParent.IsVisible
-- found once for each time the dialog comes up: walking every frame there is costs too much to repeat
local copyList
local function CopyList()
    if copyList and #copyList > 0 then return copyList end
    copyList = {}
    local frame = EnumerateFrames()
    while frame do
        local ok, copy = pcall(CopyAsked, frame)
        if ok and copy == true then copyList[#copyList + 1] = frame end
        frame = EnumerateFrames(frame)
    end
    return copyList
end
function B.ForgetCopies() copyList = nil end
function B.Copies(seen)
    local out = {}
    for _, frame in ipairs(CopyList()) do
        local slot = FrameID(frame)
        if type(slot) == "number" and slot > 0 and (not seen or FrameSeen(frame)) then out[slot] = frame end
    end
    return out
end
function B.Copy(slot) return B.Copies(true)[slot] end

-- whether a button is on the bars of the game's gamepad mode
function B.Pad(button)
    local name = button and button:GetName()
    return type(name) == "string" and name:find(PAD_BARS) ~= nil
end

-- every named action button there is, read now
local function Scan()
    local found = {}
    local frame = EnumerateFrames()
    while frame do
        if IsButton(frame) then found[#found + 1] = frame end
        frame = EnumerateFrames(frame)
    end
    table.sort(found, function(a, b) return a:GetName() < b:GetName() end)
    return found
end
-- the same, as last read if that was a moment ago
function B.All(fresh)
    local now = GetTime()
    if not fresh and inventory and now - inventoryAt < 5 then return inventory end
    inventory, inventoryAt = Scan(), now
    return inventory
end
-- what B.All last read, with no new reading; and a reading of the caller's own, which B.All does not keep
function B.Known() return inventory end
B.Scan = Scan
-- Whether a frame, or one it stands in, is a bar button that the last reading of them does not hold: one made
-- since, as a bar addon makes them while one plays. Asked of the frame under the mouse while something is
-- carried (UI/Drop.lua), so that the bar buttons need no reading anew at every pickup.
function B.Unread(frame)
    for _ = 1, 3 do
        if type(frame) ~= "table" then return false end
        if IsButton(frame) then
            for _, known in ipairs(inventory or {}) do
                if known == frame then return false end
            end
            return true
        end
        local ok, up = pcall(UIParent.GetParent, frame)
        frame = ok and up or nil
    end
    return false
end

-- a saved name back to its button, if it still is one
function B.Named(name)
    local frame = type(name) == "string" and _G[name]
    if type(frame) ~= "table" or type(frame.IsObjectType) ~= "function" then return nil end
    if not IsButton(frame) then return nil end
    return frame
end

-- A bar addon's button that turns its own pages (Bartender4's and ConsolePort's buttons, of LibActionButton; any
-- whose own secure code sets its "type" and "action" as a held modifier, a form or a page changes): by its name,
-- whatever its page in view holds now, an empty one too (its "type" is then another than "action", and it is no bar
-- button to IsButton). Gamepad mode's buttons too, which the game turns by their ID. Never one of its other bars.
local function PagedAsked(frame)
    if frame:IsForbidden() or not FrameIsType(frame, "CheckButton") then return false end
    local name = FrameName(frame)
    if type(name) ~= "string" or name:find(DIALOG_COPIES) then return false end
    for _, bar in ipairs(CLIENT_BARS) do
        if name:match("^" .. bar[1] .. "%d+$") then return false end
    end
    -- protected of itself, as a button made from a secure template is: the game runs a wrap of its code only so
    local _, explicit = frame:IsProtected()
    return explicit == true and type(frame:GetAttribute("type")) == "string"
end
function B.SelfPaged(name)
    local frame = type(name) == "string" and _G[name]
    if type(frame) ~= "table" or type(frame.IsObjectType) ~= "function" then return nil end
    local ok, yes = pcall(PagedAsked, frame)
    return (ok and yes) and frame or nil
end

-- the slot a button shows now: none where its page in view holds no ability (a bar addon's button keeps the "action"
-- of the page before it then, and says "empty" or "custom" in its "type")
function B.Shown(button)
    local kind = button and button:GetAttribute("type")
    if kind ~= nil and kind ~= "action" then return nil end
    return button and B.Slot(button)
end

-- a key may click the button itself or a helper child of it
local function Within(frame, host)
    for _ = 1, 3 do
        if type(frame) ~= "table" or type(frame.IsForbidden) ~= "function" or frame:IsForbidden() then return false end
        if frame == host then return true end
        frame = frame:GetParent()
    end
    return false
end

-- The keys that press this button now, worked out once per key reading (B.KeyMap) and cached.
-- The list given is the cached one: read it, never change it.
local keysOf, keysFrom
function B.Keys(host, fresh)
    local map = B.KeyMap(fresh)
    if keysFrom ~= map then keysOf, keysFrom = {}, map end
    if keysOf[host] then return keysOf[host] end
    local commands, keys = {}, {}
    local function Add(command)
        if type(command) == "string" and command ~= "" then commands[command] = true end
    end
    Add(host.commandName)
    Add(host:GetAttribute("commandName"))
    Add(ClientCommand(host:GetName()))
    for action, list in pairs(map) do
        local target = action:match("^CLICK (.-):")
        if commands[action] or (target and Within(_G[target], host)) then
            for _, key in ipairs(list) do keys[#keys + 1] = key end
        end
    end
    table.sort(keys)
    keysOf[host] = keys
    return keys
end

-- a button's size against the game's 45
function B.Size(host)
    local w = Plain(host:GetWidth())
    return w and w > 0 and w / BAR_BUTTON or 1
end

-- that, times the bar's own scale: for what sits beside the bar
function B.Scale(host)
    return host:GetEffectiveScale() / UIParent:GetEffectiveScale() * B.Size(host)
end

-- Bar runs up and down: read off the nearest other button of its bar, a
-- shown one first. A hidden one will do: an empty button is hidden at
-- times, and it is still in its place. Else the bar's shape.
function B.Tall(host)
    local stem, index = (host:GetName() or ""):match("^(.-)(%d+)$")
    local x, y = host:GetCenter()
    x, y = Plain(x), Plain(y)
    if stem and x and y then
        index = tonumber(index)
        local spare
        for away = 1, NEIGHBORS do
            for _, step in ipairs({ away, -away }) do
                local near = _G[stem .. (index + step)]
                if type(near) == "table" and near ~= host and near.GetCenter then
                    local nx, ny = near:GetCenter()
                    nx, ny = Plain(nx), Plain(ny)
                    if nx and ny and (nx ~= x or ny ~= y) then
                        local tall = math.abs(ny - y) > math.abs(nx - x)
                        if near:IsVisible() then return tall, "next button" end
                        if spare == nil then spare = tall end
                    end
                end
            end
        end
        if spare ~= nil then return spare, "a hidden button" end
    end
    local parent = host:GetParent()
    if parent and parent ~= UIParent then
        local w, h = Plain(parent:GetWidth()), Plain(parent:GetHeight())
        return w ~= nil and h ~= nil and h > w, "bar shape"
    end
    return false, "nothing"
end

-- the direction set for its bar, else away from the bar it sits in, toward the middle of the screen
function B.Way(host)
    local set = ns.Ways and ns.Ways.For(host)
    if set then return set, "as set" end
    local tall, from = B.Tall(host)
    local x, y = host:GetCenter()
    x, y = Plain(x), Plain(y)
    local scale = host:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local runs = (tall and "up and down" or "side to side") .. " by " .. from
    if tall then
        return x and x * scale > UIParent:GetWidth() / 2 and "LEFT" or "RIGHT", runs
    end
    return y and y * scale > UIParent:GetHeight() / 2 and "DOWN" or "UP", runs
end

-- where a flyout was laid out; a change lays it again
function B.PlaceText(way, x, y, width, scale)
    local function Whole(v) return math.floor(v + 0.5) end
    return ("%s %d %d %d %.2f"):format(way, Whole(x), Whole(y), Whole(width), scale)
end
function B.Placed(host)
    return B.PlaceText(B.Spot(host))
end

-- The same as numbers, for telling whether a button is still where its flyout was laid out for (F.Elsewhere): the way
-- the flyout opens, and the button's middle, width and scale.
function B.Spot(host)
    local x, y = host:GetCenter()
    local way, runs = B.Way(host)
    return way, Plain(x) or 0, Plain(y) or 0, Plain(host:GetWidth()) or 0, B.Scale(host), runs
end

-- Macros. A macro is known by its name and its text. Names are shared freely (a name of one space, to
-- keep it off the button, is common), and the text tells two of one name apart. A macro's entry is
-- { kind = "macro", id = name, text = text }. One with no text (older saved data, a flyout that fills
-- itself) goes by its name alone, as the first macro of that name.
local M = {}
ns.Macros = M
local ACCOUNT_MACROS = 120
local cache, memo

-- the macro list by place: { place, name, text, icon }
local function List()
    if cache then return cache end
    cache, memo = {}, setmetatable({}, { __mode = "k" })
    if not (GetNumMacros and GetMacroInfo) then return cache end
    local shared, own = GetNumMacros()
    local function Add(place)
        local name, icon, text = GetMacroInfo(place)
        if type(name) ~= "string" or Secret(name) then return end
        if Secret(text) or type(text) ~= "string" then text = nil end
        cache[#cache + 1] = { place = place, name = name, text = text, icon = icon }
    end
    for place = 1, shared or 0 do Add(place) end
    for place = ACCOUNT_MACROS + 1, ACCOUNT_MACROS + (own or 0) do Add(place) end
    return cache
end
M.List = List
-- the macro list is read afresh at the next asking
function M.Changed() cache, memo = nil, nil end

-- the entry for the macro at a place in the list
function M.Entry(place)
    if type(place) ~= "number" then return nil end
    for _, m in ipairs(List()) do
        if m.place == place then return { kind = "macro", id = m.name, text = m.text } end
    end
end

-- two macro entries are one macro: of one name, and of one text where both have a text
function M.Same(a, b)
    return a.id == b.id and (a.text == nil or b.text == nil or a.text == b.text)
end

-- The place in the list of an entry's macro, and how many macros have its name. By its name and text.
-- By its name alone for an entry with no text, and for one whose text no macro has any more while its
-- name is one macro's only (its text was changed while no one watched).
function M.Find(entry)
    List()
    local known = memo[entry]
    if known then return known[1], known[2] end
    local first, exact
    local count = 0
    for _, m in ipairs(cache) do
        if m.name == entry.id then
            count = count + 1
            first = first or m.place
            if not exact and entry.text ~= nil and m.text == entry.text then exact = m.place end
        end
    end
    local place = exact
    if not place and (entry.text == nil or count == 1) then place = first end
    memo[entry] = { place or false, count }
    return place or false, count
end

-- What a secure button is given to run an entry's macro: its name while no other macro has it (a name
-- stays right when the list shifts), else its place in the list.
function M.Run(entry)
    local place, count = M.Find(entry)
    if place and count > 1 then return place end
    return entry.id
end

-- what to ask the game about an entry's macro by: its place, or its name when it is not in the list
function M.Ref(entry) return M.Find(entry) or entry.id end

-- A name to show for an entry's macro. One with a blank name is named by the spell it stands for just
-- now, else by what its text casts first.
function M.Name(entry)
    local name = entry.id
    if type(name) == "string" and name:find("%S") then return name end
    local place = M.Find(entry)
    local spell = place and GetMacroSpell and GetMacroSpell(place)
    if spell and not Secret(spell) and C_Spell and C_Spell.GetSpellName then
        local known = C_Spell.GetSpellName(spell)
        if type(known) == "string" and not Secret(known) and known ~= "" then return known end
    end
    local text = entry.text
    if not text and place then
        for _, m in ipairs(cache) do
            if m.place == place then text = m.text end
        end
    end
    if type(text) ~= "string" then return nil end
    for line in text:gmatch("[^%c]+") do
        -- the first word (#showtooltip, /cast) and any conditions are left out
        local rest = line:gsub("^%s*[#/]%a+%s*", "")
        rest = rest:gsub("%b[]", "")
        rest = rest:match("^%s*([^;]-)%s*$")
        if rest and rest ~= "" then return rest end
    end
    return nil
end

-- The macro on a bar slot, as an entry. The game gives the macro's place in the list for the slot (seen
-- on Forever: "macro", 6, ""). Where it gives a spell or an item in its place (a macro that stands for
-- one just now), the macros of the slot's name are told apart by the spell they stand for; when that
-- leaves several of different texts, the entry has no text and goes by the name.
function M.OnSlot(slot)
    local kind, id, sub = GetActionInfo(slot)
    if kind ~= "macro" or Secret(id) or Secret(sub) then return nil end
    local name = GetActionText and GetActionText(slot)
    if type(name) ~= "string" or Secret(name) or name == "" then return nil end
    local list = List()
    local numbered = type(id) == "number" and sub ~= "spell" and sub ~= "item"
    if numbered then
        for _, m in ipairs(list) do
            if m.place == id and m.name == name then return { kind = "macro", id = name, text = m.text } end
        end
    end
    local text, several
    local found = false
    for _, m in ipairs(list) do
        if m.name == name then
            local fits = true
            if sub == "spell" and GetMacroSpell then
                local spell = GetMacroSpell(m.place)
                fits = not Secret(spell) and spell == id
            end
            if fits then
                if found and m.text ~= text then several = true end
                found, text = true, text or m.text
            end
        end
    end
    if several then text = nil end
    return { kind = "macro", id = name, text = text }
end

-- the kinds of their own a flyout holds besides spells, items and macros: mounts, battle pets and gear sets
-- (below)
local KINDS = {}
B.Kinds = KINDS

-- a slot's action as kind and id; a macro goes by its name, and by its text with it; a mount and a battle
-- pet as kinds of their own (the slot says "summonmount" and the mount's number, "summonpet" and the pet's)
-- Whether an item is used up by its use, as the game says of a bar slot holding it (it says so of a slot alone): by
-- item, true or false, kept from each slot read. A no is kept only once the item's data has come.
B.usedUp = {}
local function Learn(slot, id)
    local ask = C_ActionBar and C_ActionBar.IsConsumableAction or IsConsumableAction
    if not ask then
        B.usedUp[id] = false
        return
    end
    local eaten = ask(slot)
    if Secret(eaten) then return end
    if eaten == true then
        B.usedUp[id] = true
    elseif not C_Item.IsItemDataCachedByID or C_Item.IsItemDataCachedByID(id) == true then
        B.usedUp[id] = false
    end
end

local function Read(slot)
    local kind, id = GetActionInfo(slot)
    if Secret(kind) or Secret(id) then return nil end
    if kind == "item" and id and B.usedUp[id] == nil then Learn(slot, id) end
    if kind == "macro" then
        local entry = M.OnSlot(slot)
        if not entry then return nil end
        return kind, entry.id, entry.text
    end
    if kind == "summonmount" then
        kind = "mount"
    elseif kind == "summonpet" then
        kind = "battlepet"
    elseif B.BareGear(slot) then
        -- the game's Show Equipped Gear, which it carries as the outfit numbered 0
        kind, id = "outfit", 0
    end
    if KINDS[kind] and not KINDS[kind].Known(id) then return nil end
    return kind, id
end

-- Toys, mounts and battle pets: Known, Name, Icon, Usable, Tip, Macro, Pickup, each by its own calls.
-- Cursor: toy "item", mount "mount", pet "battlepet"; bar slots keep "summonmount" and "summonpet".

-- a mount by its number: its name, its spell, its picture and whether it can be summoned here and now
local function MountInfo(id)
    local MJ = C_MountJournal
    if type(id) ~= "number" or Secret(id) or not (MJ and MJ.GetMountInfoByID) then return nil end
    local ok, name, spell, icon, _, usable = pcall(MJ.GetMountInfoByID, id)
    if not ok or type(name) ~= "string" or Secret(name) or name == "" then return nil end
    return name, spell, icon, usable
end
-- the mount, in the mount journal, a spell is the summoning of; nil for a spell of no mount
function B.MountOfSpell(spell)
    local MJ = C_MountJournal
    if type(spell) ~= "number" or Secret(spell) or not (MJ and MJ.GetMountFromSpell) then return nil end
    local ok, id = pcall(MJ.GetMountFromSpell, spell)
    if not ok or type(id) ~= "number" or Secret(id) or not MountInfo(id) then return nil end
    return id
end
KINDS.mount = {
    Known = function(id) return MountInfo(id) ~= nil end,
    Name = function(id) return (MountInfo(id)) end,
    Icon = function(id) return (select(3, MountInfo(id))) end,
    Usable = function(id)
        local _, _, _, usable = MountInfo(id)
        return Secret(usable) or usable ~= false
    end,
    Tip = function(tip, id)
        local name, spell = MountInfo(id)
        if spell and not Secret(spell) and tip.SetMountBySpellID then return tip:SetMountBySpellID(spell) end
        if name then tip:SetText(name) end
    end,
    Macro = function(id)
        local name = MountInfo(id)
        return name and ("/cast " .. name) or nil
    end,
    -- by its place in the journal's list; none while the journal's search or filters leave it out
    Pickup = function(id)
        local MJ = C_MountJournal
        if not (MJ and MJ.GetNumDisplayedMounts and MJ.GetDisplayedMountInfo and MJ.Pickup) then return end
        for i = 1, MJ.GetNumDisplayedMounts() or 0 do
            if select(12, MJ.GetDisplayedMountInfo(i)) == id then return MJ.Pickup(i) end
        end
    end,
}

-- a battle pet by its GUID: the name it goes by (one given it, else its own) and its picture
local function PetInfo(guid)
    local PJ = C_PetJournal
    if type(guid) ~= "string" or Secret(guid) or not (PJ and PJ.GetPetInfoByPetID) then return nil end
    local ok, _, custom, _, _, _, _, _, name, icon = pcall(PJ.GetPetInfoByPetID, guid)
    if not ok then return nil end
    if type(custom) == "string" and not Secret(custom) and custom ~= "" then name = custom end
    if type(name) ~= "string" or Secret(name) or name == "" then return nil end
    return name, icon
end
KINDS.battlepet = {
    Known = function(guid) return PetInfo(guid) ~= nil end,
    Name = function(guid) return (PetInfo(guid)) end,
    Icon = function(guid) return (select(2, PetInfo(guid))) end,
    Usable = function(guid)
        local PJ = C_PetJournal
        if not (PJ and PJ.PetIsSummonable) then return true end
        local ok, can = pcall(PJ.PetIsSummonable, guid)
        return not ok or Secret(can) or can ~= false
    end,
    Tip = function(tip, guid)
        if tip.SetCompanionPet then return tip:SetCompanionPet(guid) end
        local name = PetInfo(guid)
        if name then tip:SetText(name) end
    end,
    Macro = function(guid) return "/summonpet " .. guid end,
    Pickup = function(guid)
        if C_PetJournal and C_PetJournal.PickupPet then C_PetJournal.PickupPet(guid) end
    end,
}

-- Target markers (the game's eight raid icons) and world markers (the eight set on the ground), each by its number in
-- the game. A click sets one, or takes it off again, by the game's own secure actions; world marker 0 clears them
-- all. Nothing picks one up: they are in the ready-made flyouts alone (Core/Auto.lua).
local MARKS, MARK_ICON, CLEAR_ICON = 8, 137000, "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
-- world marker n wears raid icon GROUND[n], where the game's words for it name no picture
local GROUND = { 6, 4, 3, 7, 1, 2, 5, 8 }
local function TargetMark(id)
    if type(id) ~= "number" or id < 1 or id > MARKS then return nil end
    local name = _G["RAID_TARGET_" .. id]
    return type(name) == "string" and name or nil
end
-- a world marker's name and picture, from the game's words for it (a picture, then its name in a color)
local function GroundMark(id)
    if not PlaceRaidMarker or type(id) ~= "number" then return nil end
    if id == 0 then return _G.REMOVE_WORLD_MARKERS or "Clear World Markers", CLEAR_ICON end
    local words = id >= 1 and id <= MARKS and _G["WORLD_MARKER" .. id]
    if type(words) ~= "string" then return nil end
    local icon = words:match("|T([^:|]+)")
    local name = words:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", "")
    return name, icon or (MARK_ICON + GROUND[id])
end
KINDS.marker = {
    Known = function(id) return TargetMark(id) ~= nil end,
    Name = TargetMark,
    Icon = function(id) return TargetMark(id) and MARK_ICON + id or nil end,
    Usable = function(id) return TargetMark(id) ~= nil end,
    Tip = function(tip, id) tip:SetText(TargetMark(id) or "") end,
    Casting = function(id) return "raidtarget", "marker", id end,
    Pickup = function() end,
}
KINDS.worldmarker = {
    Known = function(id) return GroundMark(id) ~= nil end,
    Name = function(id) return (GroundMark(id)) end,
    Icon = function(id) return (select(2, GroundMark(id))) end,
    Usable = function(id) return GroundMark(id) ~= nil end,
    Tip = function(tip, id) tip:SetText(GroundMark(id) or "") end,
    Casting = function(id)
        if id == 0 then return "worldmarker", "action", "clear" end
        return "worldmarker", "marker", id
    end,
    Pickup = function() end,
}

-- What is on the pet's action bar, by its slot there (1 to 10): the pet's commands, stances and abilities. The game
-- names a command by a word of its own and its picture by another (GetPetActionInfo; PetActionBar.lua). A click is
-- the game's own pet action. In the ready-made flyout alone (Core/Auto.lua).
local PET_SLOTS = 10
local function PetAction(slot)
    if type(slot) ~= "number" or slot < 1 or slot > PET_SLOTS or not GetPetActionInfo then return nil end
    local name, icon, token, _, _, _, spell = GetPetActionInfo(slot)
    if Secret(name) or type(name) ~= "string" or name == "" then return nil end
    if not Secret(token) and token then name, icon = _G[name] or name, _G[icon] or icon end
    if Secret(spell) or type(spell) ~= "number" then spell = nil end
    return name, icon, spell
end
KINDS.pet = {
    Known = function(slot) return PetAction(slot) ~= nil end,
    Name = function(slot) return (PetAction(slot)) end,
    Icon = function(slot) return (select(2, PetAction(slot))) end,
    Usable = function(slot)
        if not GetPetActionSlotUsable then return true end
        local can = GetPetActionSlotUsable(slot)
        return Secret(can) or can ~= false
    end,
    Tip = function(tip, slot)
        if tip.SetPetAction then return tip:SetPetAction(slot) end
        tip:SetText(PetAction(slot) or "")
    end,
    Casting = function(slot) return "pet", "action", slot end,
    -- the spell whose sweep its icon shows: an ability's own, none for a command
    Sweep = function(slot) return (select(3, PetAction(slot))) end,
    Pickup = function() end,
}

-- Equipment manager sets, by name; a click puts one on as /equipset does.
local function GearInfo(name)
    local ES = C_EquipmentSet
    if type(name) ~= "string" or Secret(name) or name == "" then return nil end
    if not (ES and ES.GetEquipmentSetID and ES.GetEquipmentSetInfo) then return nil end
    local ok, id = pcall(ES.GetEquipmentSetID, name)
    if not ok or type(id) ~= "number" or Secret(id) then return nil end
    local got, _, icon = pcall(ES.GetEquipmentSetInfo, id)
    if not got then return nil end
    return id, icon
end
KINDS.equipmentset = {
    Known = function(name) return GearInfo(name) ~= nil end,
    Name = function(name) return GearInfo(name) and name or nil end,
    Icon = function(name) return (select(2, GearInfo(name))) end,
    Usable = function(name) return GearInfo(name) ~= nil end,
    -- No worn border for a set (the game's bar gives none); a set that is gone shows only its name.
    -- Tooltip by set ID, as PaperDollFrame.lua asks: C_TooltipInfo.GetEquipmentSet rejects a name.
    Tip = function(tip, name)
        local id = GearInfo(name)
        if id and tip.SetEquipmentSet then return tip:SetEquipmentSet(id) end
        tip:SetText(name)
    end,
    Macro = function(name) return "/equipset " .. name end,
    Pickup = function(name)
        local id = GearInfo(name)
        if id and C_EquipmentSet.PickupEquipmentSet then C_EquipmentSet.PickupEquipmentSet(id) end
    end,
}

-- Transmog outfits by ID (cursor and slot type "outfit"); outfit 0 is Show Equipped Gear.
-- The game's "outfit" action goes by list position and takes off the outfit already worn.
local function OutfitSpell(which)
    local consts = Constants and Constants.TransmogOutfitDataConsts
    local spell = consts and consts[which]
    if type(spell) ~= "number" or Secret(spell) then return nil end
    return spell
end
-- its name, its picture, its place in the list, whether the game has it switched off just now (all but its own
-- during a transmog event of the game's), and for Show Equipped Gear its spell
local function OutfitInfo(id)
    local TO = C_TransmogOutfitInfo
    if type(id) ~= "number" or Secret(id) or not TO then return nil end
    if id == 0 then
        local spell = OutfitSpell("CLEAR_TRANSMOG_OUTFIT_MANUAL_SPELL_ID")
        local name = spell and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell)
        if type(name) ~= "string" or Secret(name) or name == "" then return nil end
        local ok, busy = pcall(TO.InTransmogEvent)
        return name, C_Spell.GetSpellTexture(spell), nil, ok and not Secret(busy) and busy == true, spell
    end
    if not TO.GetOutfitInfo then return nil end
    local ok, info = pcall(TO.GetOutfitInfo, id)
    if not ok or type(info) ~= "table" then return nil end
    local name, index, off = info.name, info.playerFacingOutfitIndex, info.isDisabled
    if type(name) ~= "string" or Secret(name) or name == "" then return nil end
    if type(index) ~= "number" or Secret(index) then index = nil end
    return name, info.icon, index, not Secret(off) and off == true
end
KINDS.outfit = {
    Known = function(id) return OutfitInfo(id) ~= nil end,
    Name = function(id) return (OutfitInfo(id)) end,
    Icon = function(id) return (select(2, OutfitInfo(id))) end,
    Usable = function(id)
        local name, _, _, off = OutfitInfo(id)
        return name ~= nil and not off
    end,
    Tip = function(tip, id)
        local name, _, _, _, spell = OutfitInfo(id)
        if spell then return tip:SetSpellByID(spell) end
        if name and tip.SetOutfit then return tip:SetOutfit(id) end
        if name then tip:SetText(name) end
    end,
    -- how an icon puts it on: the game's own action for it (F.Casting)
    Casting = function(id)
        local name, _, index = OutfitInfo(id)
        if id == 0 and name then return "outfit", "action", "clear" end
        return "outfit", "outfit-index", index
    end,
    -- the spell whose sweep its icon shows
    Sweep = function() return OutfitSpell("EQUIP_TRANSMOG_OUTFIT_MANUAL_SPELL_ID") end,
    Pickup = function(id)
        local TO = C_TransmogOutfitInfo
        if OutfitInfo(id) and TO.PickupOutfit then TO.PickupOutfit(id) end
    end,
}

-- whether a bar slot holds the game's Show Equipped Gear
function B.BareGear(slot)
    local ask = C_ActionBar and C_ActionBar.IsEquippedGearOutfitAction
    if not (ask and C_TransmogOutfitInfo) then return false end
    local ok, is = pcall(ask, slot)
    return ok and not Secret(is) and is == true
end

-- whether an item is a toy of the player's own: kept in the Toy Box, never in the bags
function B.OwnToy(id)
    if not PlayerHasToy or type(id) ~= "number" then return false end
    local ok, own = pcall(PlayerHasToy, id)
    return ok and not Secret(own) and own == true
end

-- whether a toy of the player's own can be used here and now, as the Toy Box asks it
function B.ToyUsable(id)
    if not (C_ToyBox and C_ToyBox.IsToyUsable) then return true end
    local ok, usable = pcall(C_ToyBox.IsToyUsable, id)
    return not ok or Secret(usable) or usable ~= false
end

-- what a button holds, if it can lead a flyout
function B.Action(button)
    local slot = B.Slot(button)
    if not slot or not HasAction(slot) then return nil end
    local kind, id, text = Read(slot)
    if (kind == "spell" or kind == "item" or kind == "macro" or KINDS[kind]) and id then
        return { kind = kind, id = id, text = text }
    end
end

-- what a bar slot holds, if it can go in a flyout
function B.ActionAt(slot)
    if type(slot) ~= "number" or not HasAction(slot) then return nil end
    local kind, id, text = Read(slot)
    if (kind == "spell" or kind == "item" or kind == "macro" or KINDS[kind]) and id then
        return { kind = kind, id = id, text = text }
    end
end

-- whether a slot holds an action
function B.HoldsAt(slot, main)
    if not slot or not HasAction(slot) then return false end
    local kind, id, text = Read(slot)
    if kind == nil or kind ~= main.kind or id ~= main.id then return false end
    return kind ~= "macro" or M.Same(main, { id = id, text = text })
end

function B.Holds(button, main)
    return B.HoldsAt(B.Slot(button), main)
end

-- Action Bar 1 of the game's own turns its twelve buttons to another page of slots: a druid's form, a
-- stance, stealth, the bar's page arrows. The game sets the bar's "actionpage" for it (its
-- ActionBarController, in a fight too), and button i stands then for slot (page - 1) * 12 + i (the
-- buttons' CalculateAction, which reads the page off the bar). A button some other addon gives a slot
-- of its own (an "action" of its own, as Dominos does) is not turned so.
local MAIN_BAR, MAIN_BUTTON, MAIN_COUNT = "MainActionBar", "ActionButton", 12
-- the most pages a slot of the bar can be on: its six own, the forms' and stances', a vehicle's, a
-- passing shapeshift's and an override bar's
local MAIN_PAGES = 14
B.MAIN_BAR, B.MAIN_BUTTON, B.MAIN_COUNT = MAIN_BAR, MAIN_BUTTON, MAIN_COUNT
-- What the game turns the bar's page by (its ActionBarController: a vehicle's bar, an override bar, a
-- passing shapeshift, the bar's own page, a form's or stance's bar), as a state driver's conditions: the
-- state changes whenever the page may have. The page itself is read off the bar.
B.PAGE_STATES = "[vehicleui]v;[overridebar]o;[shapeshift]t;[possessbar]p;[bar:2]2;[bar:3]3;[bar:4]4;[bar:5]5;"
    .. "[bar:6]6;[bonusbar:1]b1;[bonusbar:2]b2;[bonusbar:3]b3;[bonusbar:4]b4;[bonusbar:5]b5;1"

-- the bar, while it turns its buttons by its page
function B.MainBar()
    local bar = _G[MAIN_BAR]
    if type(bar) ~= "table" or type(bar.GetAttribute) ~= "function" then return nil end
    if not tonumber(bar:GetAttribute("actionpage")) then return nil end
    return bar
end

-- i, for the button of Action Bar 1 the bar turns by its page; nil for any other button
function B.MainIndex(name)
    if type(name) ~= "string" or not B.MainBar() then return nil end
    local i = tonumber(name:match("^" .. MAIN_BUTTON .. "(%d+)$"))
    if not i or i < 1 or i > MAIN_COUNT then return nil end
    local button = B.Named(name)
    if not button or button:GetAttribute("action") ~= nil then return nil end
    return i
end

-- the slots button i of the bar stands for on those of its pages that hold `main`
function B.PageSlots(i, main)
    local out = {}
    for page = 1, MAIN_PAGES do
        local slot = (page - 1) * MAIN_COUNT + i
        if B.HoldsAt(slot, main) then out[#out + 1] = slot end
    end
    return out
end

function B.Used(button)
    local slot = B.Slot(button)
    return button:IsVisible() and slot ~= nil and HasAction(slot)
end

-- First shown button holding an action, by name; `hidden` falls back to hidden game bars.
-- `apart`: buttons passed over, those that held a flyout lifted by hand (B.Holders).
function B.Find(main, buttons, hidden, apart)
    local clear
    for _, button in ipairs(buttons or B.All(true)) do
        if button:IsVisible() and B.Holds(button, main) then
            local name = button:GetName()
            if not (apart and apart[name]) then
                -- a see-through one only where no other holds it
                if not B.Clear(button) then return name end
                clear = clear or name
            end
        end
    end
    if clear then return clear end
    if not hidden or apart then return nil end
    for _, bar in ipairs(CLIENT_BARS) do
        for i = 1, 12 do
            local button = B.Named(bar[1] .. i)
            if button and B.Holds(button, main) then return button:GetName() end
        end
    end
    return nil
end

-- The first shown button that stands for a slot, by name: a bar addon's, for a button of the game's it hides, or
-- the game's own again once a bar addon is gone. With `hidden`, and none shown, a button of the game's own bars
-- that stands for it on a hidden bar.
function B.FindSlot(slot, buttons, hidden)
    if type(slot) ~= "number" then return nil end
    for _, button in ipairs(buttons or B.All(true)) do
        if button:IsVisible() and B.Slot(button) == slot then return button:GetName() end
    end
    if not hidden then return nil end
    for _, bar in ipairs(CLIENT_BARS) do
        for i = 1, 12 do
            local button = B.Named(bar[1] .. i)
            if button and B.Slot(button) == slot then return button:GetName() end
        end
    end
    return nil
end

-- A button nobody can see or use though its bar counts as shown: fully transparent, the mouse off.
function B.Clear(button)
    local alpha = Plain(button:GetEffectiveAlpha())
    return button:IsVisible() and alpha ~= nil and alpha < 0.01 and not button:IsMouseEnabled()
end
-- The bar addon's button in view for the slot of a clear button of the game's, by name; else nil.
function B.Twin(button, buttons)
    local slot = button and B.Stock(button:GetName()) and B.Clear(button) and B.Slot(button)
    if not slot then return nil end
    for _, one in ipairs(buttons or {}) do
        if one:IsVisible() and B.Slot(one) == slot and not B.Stock(one:GetName()) and not B.Clear(one) then
            return one:GetName()
        end
    end
    return nil
end

-- every button that holds an action right now, shown or not, as a set of names
function B.Holders(main, buttons)
    local out = {}
    for _, button in ipairs(buttons or B.All(true)) do
        local name = button:GetName()
        if name and B.Holds(button, main) then out[name] = true end
    end
    return out
end
