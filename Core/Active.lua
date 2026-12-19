local _, ns = ...
-- luacheck: read globals WOW_PROJECT_ID issecretvalue C_UnitAuras C_Secrets C_ActionBar C_Spell CreateFrame
-- luacheck: read globals UnitIsUnit GetNumShapeshiftForms GetShapeshiftFormInfo GetActionInfo GetActionTexture

-- The spells that wear another picture on the bar while they are on (an aspect, a form, stealth), and which are on.
-- Told by the player's own buff. A bar slot is asked only where a buff cannot tell, and only while it holds that spell:
-- a macro's slot shows whichever spell the macro has come to.
local A = {}
ns.Active = A

-- [spell] = its picture while on; [spell] = the spells of which a player has one on at a time
local pictures, sets = {}, {}
for _, list in ipairs(ns.ON_PICTURES[WOW_PROJECT_ID] or {}) do
    local set = list[3] and {}
    for id in list[2]:gmatch("%d+") do
        id = tonumber(id)
        pictures[id] = list[1]
        if set then
            set[#set + 1] = id
            sets[id] = set
        end
    end
end
ns.ON_PICTURES = nil

-- of a set's spells, the one on as last known: for a fight in which the game keeps buffs from addons
local known = {}

local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) end

-- the player's own buff: true, false, or nil where the game keeps it from addons; and whether another's was found in
-- its place (another paladin's aura of the same rank)
local function Buff(id)
    if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return nil end
    if C_Secrets and C_Secrets.ShouldSpellAuraBeSecret then
        local hidden = C_Secrets.ShouldSpellAuraBeSecret(id)
        if Secret(hidden) or hidden then return nil end
    end
    local aura = C_UnitAuras.GetPlayerAuraBySpellID(id)
    if Secret(aura) then return nil end
    if not aura then return false end
    local from = aura.sourceUnit
    if Secret(from) or from == nil or UnitIsUnit(from, "player") then return true end
    return false, true
end

local function Form(id)
    for i = 1, GetNumShapeshiftForms and GetNumShapeshiftForms() or 0 do
        local _, active, _, spell = GetShapeshiftFormInfo(i)
        if not Secret(active) and not Secret(spell) and active and spell == id then return true end
    end
    return false
end

-- as a bar slot that holds the spell right now shows it: true, false, or nil with no such slot
local function Slot(id)
    local slots = C_ActionBar and C_ActionBar.FindSpellActionButtons and C_ActionBar.FindSpellActionButtons(id)
    local read = C_ActionBar and C_ActionBar.GetActionTexture or GetActionTexture
    for _, slot in ipairs(type(slots) == "table" and slots or {}) do
        local _, holds, how = GetActionInfo(slot)
        if not Secret(holds) and holds == id and how == "spell" then
            local shown = read(slot)
            if not Secret(shown) then
                if shown == pictures[id] then return true end
                if shown == C_Spell.GetSpellTexture(id) then return false end
            end
        end
    end
    return nil
end

local function Know(id, on)
    for _, other in ipairs(on and sets[id] or {}) do known[other] = nil end
    known[id] = on or nil
end

function A.On(id)
    if not pictures[id] then return false end
    local on, others = Buff(id)
    if on == nil then
        on = Form(id) or Slot(id)
        if on == nil then on = known[id] == true end
    elseif not on and (others or not sets[id]) then
        -- (one whose buff goes by another number, a shot that repeats, an aura beside another paladin's)
        on = Form(id) or Slot(id) == true
    end
    if sets[id] then Know(id, on) end
    return on
end

-- the picture a spell has on the bar while it is on, whether it is now or not; nil for a spell with none
function A.Wears(id) return pictures[id] end
-- whether a cast of the first can take the place of the second: both of one set, or both of none
function A.Alike(id, other) return pictures[id] ~= nil and sets[id] == sets[other] end
-- that picture while it is on, nil while it is off
function A.Picture(id) return A.On(id) and pictures[id] or nil end

-- What is on is kept up for a fight that hides the buffs: read at the login and as buffs change, and a cast of a set's
-- spell puts it on and the others off.
local function Read(from)
    local ids = {}
    for id in pairs(from) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do A.On(id) end
end
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterUnitEvent("UNIT_AURA", "player")
events:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
events:SetScript("OnEvent", function(_, event, _, _, id, sent)
    if event == "PLAYER_ENTERING_WORLD" then return Read(sets) end
    if event == "UNIT_AURA" then return Read(known) end
    if event == "UNIT_SPELLCAST_SENT" then
        if not Secret(sent) then ns.Flyouts.Sent(sent) end
        return
    end
    if Secret(id) or not sets[id] then return end
    Know(id, true)
    ns.Flyouts.Looks("UNIT_AURA")
end)
