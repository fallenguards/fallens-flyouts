local _, ns = ...
-- luacheck: read globals GetBindingKey IsBindingForGamePad SETTINGS_QUICK_KEYBIND_BUTTON InCombatLockdown
-- luacheck: read globals SetBinding SaveBindings GetCurrentBindingSet GetBindingAction

-- Key menu rows for the twelve spots of an open flyout (Bindings.xml); per-icon keys live in /ff.
-- Legacy per-flyout rows stay declared, hidden, so a key set on one carries over to its icon.
local B = {}
ns.Binds = B

-- the rows of the spots of every flyout: as many as a flyout holds
B.PICKS = 12
-- the rows of before: the flyouts that had a heading, and the spots under each
B.SLOTS, B.PLACES = 8, 6
local SPOT, PICK = "FALLENSFLYOUTS_F", "FALLENSFLYOUTS_PICK"
B.SPOT, B.PICK = SPOT, PICK
B.CATEGORY = "BINDING_HEADER_FALLENSFLYOUTS"
-- A line of the key menu is one line, 580 wide: each of these fits.
local TEXT = {
    header = "Fallen's Flyouts",
    help = "Keys for the icons inside your flyouts, the same for every flyout.",
    help2 = "They work while a flyout is open. With none set here they are 1 to 9, 0, - and =.",
    pick = "Spot %d of every flyout",
    -- Key menu footer: every key is in /ff; %s gets the game's own name for its mode.
    one = "All flyout keys, these and the keys of one flyout, are in the addon's settings: /ff.",
    one2 = "Or use %s above: open the flyout, hover an icon, press the key.",
    quick = "Quick Keybind Mode",
}
B.TEXT = TEXT

-- the command of spot i of the flyout that had heading n, in the rows of before
local function Command(n, i) return SPOT .. n .. "S" .. i end
B.Command = Command

-- the game reads a row's texts from globals of these names
_G[B.CATEGORY] = TEXT.header
_G.PREFACE_FALLENSFLYOUTS_HELP = TEXT.help
_G.PREFACE_FALLENSFLYOUTS_HELP2 = TEXT.help2
_G.PREFACE_FALLENSFLYOUTS_ONE = TEXT.one
_G.PREFACE_FALLENSFLYOUTS_ONE2 = TEXT.one2:format(SETTINGS_QUICK_KEYBIND_BUTTON or TEXT.quick)
for i = 1, B.PICKS do _G["BINDING_NAME_" .. PICK .. i] = TEXT.pick:format(i) end

local function IsPad(key)
    if IsBindingForGamePad then return IsBindingForGamePad(key) == true end
    return key:find("PAD", 1, true) ~= nil
end

-- the key and the pad button a row holds
local function Held(command)
    if not GetBindingKey then return nil end
    local key, pad
    local one, two = GetBindingKey(command)
    if one then
        if IsPad(one) then pad = one else key = one end
    end
    if two then
        if IsPad(two) then pad = pad or two else key = key or two end
    end
    return key, pad
end

-- the keys of the spots set in the addon's settings: { [i] = { key, pad } }, the profile's
local function Own()
    local data = ns.Profiles.Data()
    return data and data.spotKeys
end

-- the key and the pad button set for spot i of every flyout, if any: in the settings, else in the game's key menu
function B.Pick(i)
    local own = Own()
    local one = own and own[i] or {}
    local key, pad = Held(PICK .. i)
    return one.key or key, one.pad or pad
end

-- Spot i of every flyout set to `key` (a pad button where `pad`), from the addon's settings. Kept by the addon and
-- bound only while a flyout is open, as 1 to = are: whatever the key does in the game's keys, it still does.
-- No key: spot i has its usual key again. A key one of the rows in the game's key menu holds is let go there.
function B.SetPick(i, key, pad)
    if InCombatLockdown() then return false, ns.Flyouts.TEXT.fight end
    local data = ns.Profiles.Data()
    if not data then return false end
    local own = data.spotKeys or {}
    local kind = pad and "pad" or "key"
    local loose = {}
    local had, hadPad = Held(PICK .. i)
    if key == nil then
        own[i] = nil
        loose[1] = had
        loose[#loose + 1] = hadPad
    else
        -- a key picks one spot
        for at, one in pairs(own) do
            if one[kind] == key then one[kind] = nil end
            if not (one.key or one.pad) then own[at] = nil end
        end
        own[i] = own[i] or {}
        own[i][kind] = key
        if pad then loose[1] = hadPad else loose[1] = had end
        local was = GetBindingAction and GetBindingAction(key)
        if type(was) == "string" and was:find("^" .. PICK .. "%d+$") then loose[#loose + 1] = key end
    end
    data.spotKeys = next(own) and own or nil
    if SetBinding and #loose > 0 then
        for _, one in ipairs(loose) do SetBinding(one) end
        if SaveBindings and GetCurrentBindingSet then SaveBindings(GetCurrentBindingSet()) end
    end
    ns.Flyouts.KeysAfresh()
    return true
end

-- the key and the pad button once set on row i under heading n, in the rows of before, if any
function B.Spot(n, i)
    if not n then return nil end
    return Held(Command(n, i))
end

-- the rows' keys as one string: it changes when the menu changes one
function B.State()
    if not GetBindingKey then return "" end
    local parts = {}
    for i = 1, B.PICKS do parts[#parts + 1] = table.concat({ GetBindingKey(PICK .. i) }, " ") end
    return table.concat(parts, "|")
end
