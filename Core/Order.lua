local _, ns = ...
-- luacheck: read globals CreateFrame InCombatLockdown UIParent UnitExists UnitCanAssist C_UnitAuras C_Spell C_Item
-- luacheck: read globals C_SpellBook GetTime QueryCastSequence SPELL_FAILED_AURA_BOUNCED issecretvalue C_Timer
-- luacheck: read globals geterrorhandler

-- A flyout whose key casts its icons in turn: "Its key casts its icons in turn", ticked in the flyout's own
-- Advanced settings. His ask (2026-12-09): "would it be possible to have a toggle to make a flyout into something
-- more akin to a castsequence? ... multiple buffs on priest (say fortitude, divine spirit, shadow protection). hit
-- flyout keybind multiple times to cycle through them. however, if target already has one of the buffs, skip over
-- them." And of where it stands: "this option should go in the advanced settings of a flyout menu btw, not general
-- settings. since you wouldn't make this the default for everything."
--
-- Its keys click a button of the addon's, its caster, in place of opening the flyout (BIND in Core/Flyouts.lua). A
-- click on its bar button or its arrow still opens it, for an icon picked by hand. Its bar button shows the icon
-- its key casts next: its picture, cooldown and tooltip (F.LastEntry).
-- OUT OF A FIGHT the addon's own code sets what the caster casts: the icon at the flyout's place in its turn, or
-- the first after it whose buff the unit it lands on does not have (a friendly target, else the player), by the
-- buff's name. Its place moves on to the next icon when the one set goes off (the game's word that it was cast,
-- from the caster or from anywhere, as the game's own /castsequence goes by), and back to the first at a change of
-- target. A buff whose stronger one the unit has under another name (the game says "A more powerful spell is
-- already active" at the press) is passed over too, until the target changes or a buff of that unit ends.
-- IN A FIGHT addon code may set nothing on a secure button, and the secure code may not read buffs (the restricted
-- environment has no call for them: RestrictedEnvironment.lua, on both clients). As the fight begins, in the moment
-- before the game calls it one, the caster is given the game's own /castsequence of the flyout's spells and items,
-- from the one next in turn round to the one before it: the game moves on through it as each goes off and starts
-- it over when the fight ends (CastSequenceManager.lua: "reset=combat"). Nothing is passed over in a fight. A macro,
-- toy, mount, gear set or outfit cannot stand in a /castsequence and is left out of it; with fewer than two that
-- can, the key casts in the fight the one that was next as it began.
local F = ns.Flyouts
local O = {}
ns.Order = O

local CASTER = "FallensFlyoutsCaster"
-- how long after a press of its key the game's word that a stronger buff stands is taken as that press's
local BOUNCE_WAIT = 0.5
-- what a caster may have been told to cast, cleared before each new one (as Lay clears an icon's)
local ATTRS = { "spell", "item", "macro", "toy", "macrotext", "outfit-index", "action" }

-- Each flyout's turn, for the session: `at` its place, `pick` the icon set on its caster, `had` icons passed over for
-- a stronger buff the game named; in a fight `text` its /castsequence, `list` the icons of it in its order and
-- `shown` the one the game says is next.
local turns = setmetatable({}, { __mode = "k" })
local function Turn(flyout)
    local turn = turns[flyout]
    if not turn then
        turn = { at = 1, had = {} }
        turns[flyout] = turn
    end
    return turn
end
O.Turn = Turn

-- this flyout's own word: its key casts its icons in turn, or opens it as every flyout's does
function F.InOrder(flyout) return type(flyout) == "table" and flyout.order == true end
function F.SetInOrder(flyout, on)
    if InCombatLockdown() then return false, F.TEXT.fight end
    if not flyout then return false end
    on = on and true or nil
    if flyout.order == on then return true end
    flyout.order = on
    turns[flyout] = nil
    -- its keys are bound afresh, to its caster or to its arrow; open, it is left open (its window sets this at once)
    local unit = F.UnitOf(flyout)
    local shown = unit ~= nil and F.Open() == unit
    F.Apply()
    unit = F.UnitOf(flyout)
    if shown and unit then F.Show(unit.index) end
    return true
end

-- the unit a helpful icon lands on, as the game picks it with no key held: a friendly target, else the player
local function Lands()
    if UnitExists("target") and UnitCanAssist("player", "target") then return "target" end
    return "player"
end

-- the name of the buff an icon gives: a spell's own, an item's spell's
local function BuffName(entry)
    local name
    if entry.kind == "spell" and C_Spell.GetSpellName then
        name = C_Spell.GetSpellName(entry.id)
    elseif entry.kind == "item" and C_Item.GetItemSpell then
        name = C_Item.GetItemSpell(entry.id)
    end
    if issecretvalue and issecretvalue(name) then return nil end
    if type(name) == "string" and name ~= "" then return name end
end

-- the buff of that name on the unit as the game gives it, nil where it has none
local function Aura(unit, name)
    if not (name and C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return nil end
    local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, name, "HELPFUL")
    if ok and type(aura) == "table" then return aura end
    return nil
end
local function Has(unit, name) return Aura(unit, name) ~= nil end

-- the icon its key is to cast now, out of a fight: from its place on, the first not passed over
local function Pick(flyout)
    local entries, turn = flyout.entries or {}, Turn(flyout)
    local n = #entries
    if n == 0 then return nil end
    if turn.at > n then turn.at = 1 end
    local on = Lands()
    for step = 0, n - 1 do
        local i = (turn.at - 1 + step) % n + 1
        if not (turn.had[i] or Has(on, BuffName(entries[i]))) then return i end
    end
    -- Every one of them there already. With "When all are up, renew the one ending first" ticked for the flyout: the
    -- one whose buff has the least time left (one with no end, or whose end the game keeps back, is not counted).
    -- Else, or with none counted: the one at its place, again.
    if F.Soonest(flyout) then
        local best, least
        for i = 1, n do
            local aura = not turn.had[i] and Aura(on, BuffName(entries[i])) or nil
            local ends = aura and aura.expirationTime
            if issecretvalue and issecretvalue(ends) then ends = nil end
            if type(ends) == "number" and ends > 0 and (not least or ends < least) then best, least = i, ends end
        end
        if best then return best end
    end
    return turn.at
end

-- the caster cast this icon (none: nothing), as an icon of the flyout casts it (Lay)
local function Arm(caster, entry)
    local how, attribute, casts
    if entry then how, attribute, casts = F.Casting(entry) end
    caster:SetAttribute("type", how)
    for _, name in ipairs(ATTRS) do caster:SetAttribute(name, nil) end
    if entry then caster:SetAttribute(attribute, casts) end
end
-- the caster and the button its bar button's click is handed to (Caster), each set the same
local function ArmBoth(unit, entry)
    Arm(unit.caster, entry)
    if unit.clicker then Arm(unit.clicker, entry) end
end

-- What the key casts, worked out again out of a fight and set where it changed; `fresh`: set whatever it was.
local function Next(unit, fresh)
    if InCombatLockdown() or not (unit and unit.caster and F.InOrder(unit.flyout)) then return end
    local flyout = unit.flyout
    local turn = Turn(flyout)
    local i = Pick(flyout)
    local entry = i and flyout.entries[i]
    if not fresh and i == turn.pick and entry == turn.armed then return end
    turn.pick, turn.armed = i, entry
    ArmBoth(unit, entry)
    ns.Log(("order: flyout %d casts %s next (%s)"):format(unit.index, entry and F.Name(entry) or "nothing",
        tostring(i)))
    F.Face(unit)
end

-- every flyout on the bars whose key casts its icons in turn
local function Each(fn)
    local units, used = F.Units()
    for f = 1, used or 0 do
        local unit = units[f]
        if unit and unit.caster and unit.flyout and F.InOrder(unit.flyout) then fn(unit) end
    end
end

-- The icon as the game's /castsequence names it: an item by its number; a spell by its name, and with its rank
-- where the name alone is another rank's. The game's own reading of a name (C_Spell.GetSpellIDForSpellIdentifier,
-- what its /castsequence goes by to know a cast as its own) must give this spell, or it is left out.
local function Named(entry)
    if entry.kind == "item" then return "item:" .. entry.id end
    if entry.kind ~= "spell" or not C_Spell.GetSpellName then return nil end
    local name = C_Spell.GetSpellName(entry.id)
    if issecretvalue and issecretvalue(name) then return nil end
    if type(name) ~= "string" or name == "" then return nil end
    local read = C_Spell.GetSpellIDForSpellIdentifier
    if not read then return name end
    local base = C_SpellBook and C_SpellBook.FindBaseSpellByID
    local function Gives(text)
        local ok, id = pcall(read, text)
        if not ok or type(id) ~= "number" then return false end
        return id == entry.id or (base ~= nil and base(id) == base(entry.id))
    end
    if Gives(name) then return name end
    local rank = C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(entry.id)
    if type(rank) == "string" and rank ~= "" and Gives(name .. "(" .. rank .. ")") then
        return name .. "(" .. rank .. ")"
    end
    return nil
end

-- As a fight begins (addon code may still set the caster): the game's /castsequence, from the one next in turn on.
local function Fight(unit)
    local flyout, turn = unit.flyout, Turn(unit.flyout)
    local entries = flyout.entries or {}
    local n, from = #entries, turn.pick or 1
    local names, list = {}, {}
    for step = 0, n - 1 do
        local i = (from - 1 + step) % n + 1
        local name = entries[i] and Named(entries[i])
        if name then
            names[#names + 1] = name
            list[#list + 1] = i
        end
    end
    turn.shown = nil
    if #names < 2 then
        turn.text, turn.list = nil, nil
        return
    end
    turn.text, turn.list = "reset=combat " .. table.concat(names, ", "), list
    for _, caster in ipairs({ unit.caster, unit.clicker }) do
        caster:SetAttribute("type", "macro")
        for _, name in ipairs(ATTRS) do caster:SetAttribute(name, nil) end
        caster:SetAttribute("macrotext", "/castsequence " .. turn.text)
    end
    ns.Log(("order: flyout %d in a fight: /castsequence %s"):format(unit.index, turn.text))
    F.Face(unit)
end

-- In a fight, after a cast: the one the game's /castsequence says is next, on the bar button.
local function Shown(unit)
    local turn = Turn(unit.flyout)
    if not (turn.text and turn.list and QueryCastSequence) then return end
    local ok, index = pcall(QueryCastSequence, turn.text)
    local i = ok and type(index) == "number" and turn.list[index] or turn.list[1]
    if i ~= turn.shown then
        turn.shown = i
        F.Face(unit)
    end
end

-- the icon a flyout's bar button shows: the one its key casts next
function F.OrderNext(unit)
    local flyout = unit and unit.flyout
    if not flyout then return nil end
    local turn = Turn(flyout)
    local i = turn.pick
    if turn.text then i = turn.shown or (turn.list and turn.list[1]) or i end
    return i and flyout.entries[i] or nil
end

-- a cast that went off is the one set: the turn moves on past it (out of a fight)
local function Went(spell)
    Each(function(unit)
        local flyout, turn = unit.flyout, Turn(unit.flyout)
        local entry = turn.pick and flyout.entries[turn.pick]
        if not entry then return end
        local its
        if entry.kind == "spell" then
            its = entry.id
        elseif entry.kind == "item" and C_Item.GetItemSpell then
            its = select(2, C_Item.GetItemSpell(entry.id))
        end
        if not its then return end
        local base = C_SpellBook and C_SpellBook.FindBaseSpellByID
        if spell ~= its and not (base and base(spell) == base(its)) then return end
        turn.at = turn.pick % #flyout.entries + 1
        Next(unit)
    end)
end

-- the last press of a caster: when, and whose
local pressedAt, pressedBy = nil, nil

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, a, b, c)
    if event == "PLAYER_REGEN_DISABLED" then
        if not InCombatLockdown() then Each(Fight) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        -- the fight's /castsequence is over: the turn goes on from the one it had come to
        Each(function(unit)
            local turn = Turn(unit.flyout)
            if turn.text and turn.shown then turn.at = turn.shown end
            turn.text, turn.list, turn.shown = nil, nil, nil
            Next(unit, true)
        end)
    elseif InCombatLockdown() then
        if event == "UNIT_SPELLCAST_SUCCEEDED" and a == "player" then
            -- the game's own /castsequence moves on in this same word: read once it has
            C_Timer.After(0, function() Each(Shown) end)
        end
    elseif event == "PLAYER_TARGET_CHANGED" then
        Each(function(unit)
            local turn = Turn(unit.flyout)
            turn.at, turn.had = 1, {}
            Next(unit)
        end)
    elseif event == "UNIT_AURA" then
        if a ~= "player" and a ~= "target" then return end
        -- a buff gone from the unit: one passed over for a stronger buff may be cast again
        local gone = type(b) ~= "table" or b.isFullUpdate
            or (b.removedAuraInstanceIDs ~= nil and #b.removedAuraInstanceIDs > 0)
        local on = Lands()
        if a ~= on then return end
        Each(function(unit)
            if gone then Turn(unit.flyout).had = {} end
            Next(unit)
        end)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if a == "player" and type(c) == "number" then Went(c) end
    elseif event == "UI_ERROR_MESSAGE" then
        -- the game would not cast it: the unit has a stronger buff of the kind. That one is passed over.
        if b ~= SPELL_FAILED_AURA_BOUNCED or not pressedAt or GetTime() - pressedAt > BOUNCE_WAIT then return end
        local by = pressedBy
        pressedAt, pressedBy = nil, nil
        Each(function(unit)
            if unit.flyout ~= by then return end
            local turn = Turn(unit.flyout)
            if turn.pick then turn.had[turn.pick] = true end
            Next(unit)
        end)
    end
end)
local EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "UNIT_AURA",
    "UNIT_SPELLCAST_SUCCEEDED", "UI_ERROR_MESSAGE" }
-- heard only while a flyout on the bars casts its icons in turn
local listening = false
local function Listen(on)
    if on == listening then return end
    listening = on
    for _, event in ipairs(EVENTS) do
        if on then pcall(events.RegisterEvent, events, event) else events:UnregisterEvent(event) end
    end
end

-- The caster: a secure button of the addon's, off the screen, of the kind an icon of a flyout is, with the game's
-- self cast, focus cast and Mouseover Cast as on its bar buttons. Its key pressed shuts an open flyout where "Press
-- another ability's key to shut a flyout" is on, as another bar button's key does (F.OTHER), and casts.
local function Caster(unit)
    if unit.caster then return unit.caster end
    local root = F.root
    if InCombatLockdown() or not root then return nil end
    local caster = CreateFrame("Button", CASTER .. unit.index, UIParent, "SecureActionButtonTemplate")
    caster:SetSize(1, 1)
    caster:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -8, 8)
    caster:RegisterForClicks("AnyDown", "AnyUp")
    caster:SetAttribute("useOnKeyDown", true)
    caster:SetAttribute("checkselfcast", true)
    caster:SetAttribute("checkfocuscast", true)
    caster:SetAttribute("checkmouseovercast", true)
    -- (the open flyout's own word on that setting, else the one for every flyout)
    root:WrapScript(caster, "OnClick", [[
        local shown = owner:GetAttribute("open")
        if down and shown and owner:GetAttribute("other" .. shown) and not owner:GetAttribute("binding") then
            armed, held, picked, own = nil, nil, nil, nil
]] .. F.SHUT .. F.BIND .. [[
        end
    ]])
    caster:SetScript("PostClick", function(_, _, down)
        if down then pressedAt, pressedBy = GetTime(), unit.flyout end
        -- Its bar button looks pressed while its key is down, as at the game's own press of a bar key
        -- (ActionButtonDown, ActionButtonUp), and as the key of another ability's bar button does (F.OTHER). His
        -- words (2026-12-10): "it's "dull" when clicked without any highlight etc currently."
        local bar = unit.host
        if type(bar) ~= "table" or type(bar.SetButtonState) ~= "function" then return end
        local state = bar:GetButtonState()
        if down and state == "NORMAL" then
            bar:SetButtonState("PUSHED")
        elseif not down and state == "PUSHED" then
            bar:SetButtonState("NORMAL")
        end
    end)
    unit.caster = caster
    -- The same for a click on its bar button that its settings give to casting (F.Click): a button of the addon's,
    -- handed that click by the bar button (HOST_WRAP), acting at the release as the game's bar buttons do for the
    -- mouse. His words (2026-12-10): "many are probably frustrated by the inability to left click to cast spell when
    -- using the sequencing setting."
    local clicker = CreateFrame("Button", CASTER .. unit.index .. "Click", UIParent, "SecureActionButtonTemplate")
    clicker:SetSize(1, 1)
    clicker:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -8, 8)
    clicker:RegisterForClicks("AnyUp")
    clicker:SetAttribute("useOnKeyDown", false)
    clicker:SetAttribute("checkselfcast", true)
    clicker:SetAttribute("checkfocuscast", true)
    clicker:SetAttribute("checkmouseovercast", true)
    clicker:SetScript("PostClick", function() pressedAt, pressedBy = GetTime(), unit.flyout end)
    root:SetFrameRef("clicker" .. unit.index, clicker)
    unit.clicker = clicker
    return caster
end

-- With every one of its buffs up, its key renews the one with the least time left: this flyout's own word, off as
-- shipped, out of a fight (Pick). His ask (2026-12-10): "can we have smart buffing for the buff ones? like we already
-- check for which ones active, but if all active already, switch to one with least time remaining first or
-- something?", then "as an option at least".
function F.Soonest(flyout) return type(flyout) == "table" and flyout.soonest == true end
function F.SetSoonest(flyout, on)
    if InCombatLockdown() then return false, F.TEXT.fight end
    if not flyout then return false end
    on = on and true or nil
    if flyout.soonest == on then return true end
    flyout.soonest = on
    local unit = F.UnitOf(flyout)
    if unit and unit.flyout == flyout then Next(unit) end
    return true
end

-- at each layout of a flyout, out of a fight (Lay): its keys go to its caster or to its arrow, and the caster is set
function F.OrderLay(unit)
    local root = F.root
    if not root or InCombatLockdown() then return end
    local on = F.InOrder(unit.flyout) and Caster(unit) ~= nil
    root:SetAttribute("caster" .. unit.index, on and unit.caster:GetName() or nil)
    if on then
        local turn = Turn(unit.flyout)
        -- the icons may stand otherwise now: none is passed over for a stronger buff any more
        turn.had = {}
        Next(unit, true)
    end
    local any = false
    Each(function() any = true end)
    Listen(any)
end

O.Next, O.Pick, O.Named = Next, Pick, Named
