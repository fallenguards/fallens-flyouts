local _, ns = ...
-- luacheck: read globals CreateFrame InCombatLockdown UIParent UnitExists UnitCanAssist C_UnitAuras C_Spell C_Item
-- luacheck: read globals C_SpellBook GetTime QueryCastSequence SPELL_FAILED_AURA_BOUNCED issecretvalue C_Timer
-- luacheck: read globals geterrorhandler UnitCanAttack UnitIsDead IsModifiedClick GetModifiedClick C_CVar

-- In-turn flyouts ("Its key casts its icons in turn"): the key clicks a caster button instead of opening.
-- Out of a fight buffs the unit has are skipped; in one it is the game's /castsequence (reset=combat).
local F = ns.Flyouts
local O = {}
ns.Order = O

local CASTER = "FallensFlyoutsCaster"
-- how long after a press of its key the game's word that a stronger buff stands is taken as that press's
local BOUNCE_WAIT = 0.5
-- what a caster may have been told to cast, cleared before each new one (as Lay clears an icon's)
local ATTRS = { "spell", "*spell*", "item", "macro", "toy", "macrotext", "outfit-index", "action", "marker", "unit" }
-- the game's own picks of a unit on a button of the kind: its Self Cast and Focus Cast keys and its Mouseover Cast
local CHECKS = { "checkselfcast", "checkfocuscast", "checkmouseovercast" }
-- Help/harm caster per press: choice read as /cast does (SecureCmdOptionParse, CastSpellByName).
-- With the mouse on its own bar button "ffhhbar" is read: Self Cast leaves the player as mouseover there.
local HH_PICK = [[
    local when = self:GetAttribute("ffhh")
    if when then
        local mine = self:GetAttribute("ffindex")
        local grip = mine and owner:GetFrameRef("grip" .. mine)
        local bar = grip and owner:GetAttribute("hostof" .. mine) and grip:GetParent()
        if bar and bar:IsUnderMouse(true) then when = self:GetAttribute("ffhhbar") or when end
        local pick, unit = SecureCmdOptionParse(when)
        self:SetAttribute("spell", pick and self:GetAttribute("ff" .. pick) or nil)
        self:SetAttribute("*spell*", nil)
        self:SetAttribute("unit", unit)
    end
]]
-- A flyout whose keybind casts what its bar button shows (F.KeyShown): its caster, at each press, is told by the
-- secure code what that is, so in a fight too. Where its button shows the last one used and there is one: what that
-- icon casts, as the click set for casting is told it (HOST_WRAP, Core/Flyouts.lua). Otherwise what the bar button's
-- own slot holds, as the game's key for that button uses it.
local SHOWN_PICK = [[
    if self:GetAttribute("ffshown") then
        local mine = self:GetAttribute("ffindex")
        local last = mine and owner:GetAttribute("showslast" .. mine) and owner:GetAttribute("last" .. mine)
        local icon = last and owner:GetFrameRef(last)
        local bar = mine and owner:GetAttribute("hostof" .. mine)
        local slot = bar and owner:GetAttribute("slot-" .. bar)
        self:SetAttribute("type", icon and icon:GetAttribute("type") or (not icon and slot and "action") or nil)
        self:SetAttribute("spell", icon and icon:GetAttribute("spell") or nil)
        self:SetAttribute("*spell*", icon and icon:GetAttribute("*spell*") or nil)
        self:SetAttribute("item", icon and icon:GetAttribute("item") or nil)
        self:SetAttribute("macro", icon and icon:GetAttribute("macro") or nil)
        self:SetAttribute("toy", icon and icon:GetAttribute("toy") or nil)
        self:SetAttribute("macrotext", icon and icon:GetAttribute("macrotext") or nil)
        self:SetAttribute("outfit-index", icon and icon:GetAttribute("outfit-index") or nil)
        self:SetAttribute("marker", icon and icon:GetAttribute("marker") or nil)
        if icon then
            self:SetAttribute("action", icon:GetAttribute("action"))
        else
            self:SetAttribute("action", slot)
        end
    end
]]

-- Each flyout's turn, for the session: `at` its place, `pick` the icon set on its caster, `had` icons passed over for
-- a stronger buff the game named; `cast` the one being cast now (its place `at`, its icon `entry`, the game's `guid`
-- for the cast); in a fight `text` its /castsequence, `list` the icons of it in its order and `shown` the one the game
-- says is next.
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

-- its keybind's word is its icons in turn: its own word, true or false, else the profile's (help or harm, a box of
-- its own, never goes in turn by the profile)
local function KeyTurn(flyout)
    if flyout.order ~= nil then return flyout.order == true end
    if flyout.helpHarm == true or F.Own(flyout, "keyShown") ~= nil then return false end
    local data = ns.Profiles and ns.Profiles.Data()
    return data ~= nil and data.order == true
end
-- A flyout casts its icons in turn where its keybind is set to, or a click on its button, or either with a key held
-- (F.Turned). Help or harm stands over the clicks and the keys held.
function F.InOrder(flyout)
    if type(flyout) ~= "table" then return false end
    if KeyTurn(flyout) then return true end
    return flyout.helpHarm ~= true and F.Turned(flyout)
end
function F.SetInOrder(flyout, on)
    if InCombatLockdown() then return false, F.TEXT.fight end
    if not flyout then return false end
    on = on and true or nil
    if flyout.order == on then return true end
    flyout.order = on
    -- the two ways its key casts never stand at once (help or harm, below)
    if on then flyout.helpHarm = nil end
    turns[flyout] = nil
    -- its keys are bound afresh, to its caster or to its arrow; open, it is left open (its window sets this at once)
    local unit = F.UnitOf(flyout)
    local shown = unit ~= nil and F.Open() == unit
    F.Apply()
    unit = F.UnitOf(flyout)
    if shown and unit then F.Show(unit.index) end
    return true
end

-- Help or harm: two spells cast as a [help]/[harm] macro would, with no macro written.
-- Returns its two spells, the helpful one first, when the flyout holds exactly those; else nil.
function F.HelpHarmSpells(flyout)
    local entries = type(flyout) == "table" and flyout.entries
    if type(entries) ~= "table" or #entries ~= 2 then return nil end
    local helpful, harmful = C_Spell.IsSpellHelpful, C_Spell.IsSpellHarmful
    if not (helpful and harmful) then return nil end
    local help, harm
    for _, entry in ipairs(entries) do
        if entry.kind ~= "spell" then return nil end
        local isHelp, isHarm = helpful(entry.id), harmful(entry.id)
        if issecretvalue and (issecretvalue(isHelp) or issecretvalue(isHarm)) then return nil end
        if isHelp == true and isHarm ~= true then
            help = help == nil and entry or false
        elseif isHarm == true and isHelp ~= true then
            harm = harm == nil and entry or false
        end
    end
    if help and harm then return help, harm end
    return nil
end
-- ticked for this flyout (kept whatever it holds), and on: ticked and holding such two spells
-- (casting in turn has the word where saved data, a code taken in, says both)
function F.HelpHarm(flyout)
    return type(flyout) == "table" and flyout.helpHarm == true and flyout.order ~= true
end
function F.HelpHarmOn(flyout) return F.HelpHarm(flyout) and F.HelpHarmSpells(flyout) ~= nil end
-- Ticked but not holding its two spells: key and cast click do nothing, and the flyout is drawn red.
-- Icons can still be added and removed while setting it up; the tooltip says why.
function F.HelpHarmBroken(flyout) return F.HelpHarm(flyout) and F.HelpHarmSpells(flyout) == nil end
-- And its caster set so (Next): what its red and its words go by. In a fight a caster stays as the fight found it, so
-- an icon put in or taken out there changes neither what its key does nor how it looks until the fight is over.
function F.HelpHarmDead(flyout)
    local turn = type(flyout) == "table" and turns[flyout] or nil
    return turn ~= nil and turn.hhText == false
end
F.HELP_HARM_BROKEN = "\"Help a friend, harm an enemy\" is on, and this flyout does not hold exactly two spells, one "
    .. "helpful and one harmful. Its key casts nothing until it does."
-- its caster is set by a turn or by help or harm (ticked, whatever it holds): its button shows what that casts next
function F.KeyCasts(flyout) return F.InOrder(flyout) or F.HelpHarm(flyout) end
-- Key casts what the bar button shows (F.KeyShown), unless the flyout is in-turn or help/harm.
function F.KeyShownOn(flyout)
    return type(flyout) == "table" and F.KeyShown(flyout) and not F.KeyCasts(flyout)
end
-- What a flyout's keybind does ("Keybind action"): "open" it, "cast" the ability shown, "tap" (open while its key is
-- held, and cast the ability shown as the key is let go with nothing picked), "turn" (its icons in turn), "random",
-- "win" (its window) or "none"; its own word, else the profile's. Help or harm stands over it (F.KeyCasts). keyShown
-- holds true for "cast", and the word itself for "tap", "random", "win" and "none".
F.KEY_ACTIONS = { "open", "cast", "tap", "turn", "random", "win", "none" }
local KEY_WORDS = { win = true, none = true, random = true, tap = true }
local function KeyWord(shown)
    if shown == true then return "cast" end
    return KEY_WORDS[shown] and shown or "open"
end
function F.KeyAction(flyout)
    local data = ns.Profiles and ns.Profiles.Data()
    if flyout == nil then
        if data and data.order == true then return "turn" end
        return KeyWord(data and data.keyShown)
    end
    if type(flyout) == "table" and KeyTurn(flyout) then return "turn" end
    local own = F.Own(flyout, "keyShown")
    if own ~= nil then return KeyWord(own) end
    return KeyWord(data and data.keyShown)
end
-- its own word on it, or nil for the profile's
function F.KeyActionOwn(flyout)
    if type(flyout) ~= "table" then return nil end
    if flyout.order == true then return "turn" end
    local shown = F.Own(flyout, "keyShown")
    if flyout.order == false or shown ~= nil then return KeyWord(shown) end
    return nil
end
-- Its keybind alone clicks its caster: help or harm, or set to cast (in one that casts its icons in turn, what its
-- button shows is the next of them).
function F.KeyClicks(flyout)
    if type(flyout) ~= "table" then return false end
    if F.HelpHarm(flyout) then return true end
    local does = F.KeyAction(flyout)
    return does == "turn" or does == "cast" or does == "random"
end
-- `flyout` nil: the profile's. F.DEFAULT gives a flyout the profile's again.
function F.SetKeyAction(flyout, value)
    if InCombatLockdown() then return false, F.TEXT.fight end
    if flyout == nil then
        local data = ns.Profiles and ns.Profiles.Data()
        if not data then return false end
        if value == "turn" then data.order = true else data.order = nil end
        if value == "cast" then
            data.keyShown = true
        elseif KEY_WORDS[value] then
            data.keyShown = value
        else
            data.keyShown = nil
        end
        for one in pairs(turns) do turns[one] = nil end
        F.Apply()
        return true
    end
    local sets = type(flyout.sets) == "table" and flyout.sets or {}
    if value == F.DEFAULT then
        flyout.order, sets.keyShown = nil, nil
    elseif value == "turn" then
        flyout.order, flyout.helpHarm, sets.keyShown = true, nil, nil
    else
        flyout.order = false
        if KEY_WORDS[value] then sets.keyShown = value else sets.keyShown = value == "cast" end
    end
    flyout.sets = next(sets) ~= nil and sets or nil
    turns[flyout] = nil
    -- its keys bound afresh, to its caster or to its arrow; open, it is left open (its window sets this at once)
    local unit = F.UnitOf(flyout)
    local shown = unit ~= nil and F.Open() == unit
    F.Apply()
    unit = F.UnitOf(flyout)
    if shown and unit then F.Show(unit.index) end
    return true
end
function F.SetHelpHarm(flyout, on)
    if InCombatLockdown() then return false, F.TEXT.fight end
    if not flyout then return false end
    on = on and true or nil
    if flyout.helpHarm == on then return true end
    flyout.helpHarm = on
    -- the two ways its key casts never stand at once
    if on then flyout.order = nil end
    turns[flyout] = nil
    local unit = F.UnitOf(flyout)
    local shown = unit ~= nil and F.Open() == unit
    F.Apply()
    unit = F.UnitOf(flyout)
    if shown and unit then F.Show(unit.index) end
    return true
end
-- A spell by its name alone, as a macro's /cast takes it: the highest rank the player knows.
local function Called(entry)
    local name = C_Spell.GetSpellName and C_Spell.GetSpellName(entry.id)
    if issecretvalue and issecretvalue(name) then return nil end
    if type(name) == "string" and name ~= "" then return name end
    return nil
end
-- The game's Mouseover Cast, as its bar buttons go by it: off; on with no key (""); or on with its key ("alt,").
local function MouseCast()
    if not (C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("enableMouseoverCast") == "1") then return nil end
    local key = GetModifiedClick and GetModifiedClick("MOUSEOVERCAST")
    if type(key) ~= "string" or key == "NONE" or key == "" then return "" end
    return "mod:" .. key:lower() .. ","
end
-- Help/harm as /cast text: Self Cast key, Focus Cast key, mouseover, target; else help on self.
-- Kept short: the game reads no more than 255 letters of a macro line.
function F.HelpHarmText(flyout)
    local help, harm = F.HelpHarmSpells(flyout)
    if not (help and harm) then return nil end
    -- Each is cast as its icon in the flyout casts it (F.Casting): by the spell's own number, so the rank that was put
    -- in and no other. By its name the game casts the highest rank known.
    local function Casts(entry)
        local how, attribute, casts = F.Casting(entry, flyout)
        if how == "spell" and attribute == "spell" then return casts end
        return Called(entry)
    end
    local h, x = Casts(help), Casts(harm)
    if not (h and x) then return nil end
    -- (`bare`: with no word of the unit under the mouse, for when the mouse is on the flyout's own bar button)
    local function Text(bare)
        local parts = { "[mod:SELFCAST,@player]help", "[mod:FOCUSCAST,@focus,help,nodead]help",
            "[mod:FOCUSCAST,@focus,harm,nodead]harm" }
        local mouse = not bare and MouseCast() or nil
        if mouse then
            parts[#parts + 1] = "[@mouseover," .. mouse .. "help,nodead]help"
            parts[#parts + 1] = "[@mouseover," .. mouse .. "harm,nodead]harm"
        end
        parts[#parts + 1] = "[help]help"
        parts[#parts + 1] = "[harm]harm"
        parts[#parts + 1] = "[@player]help"
        return table.concat(parts, ";")
    end
    return Text(false), h, x, Text(true)
end
-- whether the mouse is on the flyout's own bar button (a reading the game keeps back in a fight is taken as no)
local function OnItsButton(flyout)
    local unit = F.UnitOf and F.UnitOf(flyout)
    local host = unit and unit.host
    if type(host) ~= "table" or type(host.IsMouseOver) ~= "function" then return false end
    local ok, on = pcall(host.IsMouseOver, host)
    if not ok or (issecretvalue and issecretvalue(on)) then return false end
    return on == true
end
-- Which of its two it casts now, as its /cast picks (for its bar button to show): the helpful one or the harmful one.
-- (a word the game keeps back in a fight is taken as no)
local function Says(ask, ...)
    if not ask then return false end
    local word = ask(...)
    if issecretvalue and issecretvalue(word) then return false end
    return word == true
end
local function Aimed(unit)
    if Says(UnitExists, unit) and not Says(UnitIsDead, unit) then
        if Says(UnitCanAssist, "player", unit) then return "help" end
        if Says(UnitCanAttack, "player", unit) then return "harm" end
    end
    return nil
end
-- and the unit it lands on
function F.HelpHarmNow(flyout)
    local help, harm = F.HelpHarmSpells(flyout)
    if not help then return nil end
    local function Of(way) return way == "harm" and harm or help end
    if IsModifiedClick and IsModifiedClick("SELFCAST") then return help, "player" end
    if IsModifiedClick and IsModifiedClick("FOCUSCAST") and Aimed("focus") then return Of(Aimed("focus")), "focus" end
    -- (the unit under the mouse, but none with the mouse on its own bar button: HH_PICK tells why)
    local mouse = MouseCast()
    if mouse and (mouse == "" or (IsModifiedClick and IsModifiedClick("MOUSEOVERCAST"))) and Aimed("mouseover")
        and not OnItsButton(flyout) then
        return Of(Aimed("mouseover")), "mouseover"
    end
    if Says(UnitExists, "target") then
        if Says(UnitCanAssist, "player", "target") then return help, "target" end
        if Says(UnitCanAttack, "player", "target") then return harm, "target" end
    end
    return help, "player"
end
-- the unit a press of a flyout's bar button's ability (`entry`) lands on, for its range: a help or harm flyout's by
-- its choice, any other's as the game picks it for the ability (F.LandsOn)
function F.FaceUnit(unit, entry)
    local flyout = unit and unit.flyout
    if F.HelpHarmOn(flyout) then return select(2, F.HelpHarmNow(flyout)) end
    return F.LandsOn(entry, F.CastWay())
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

-- one that can be cast at all: no item the player has none of, no spell not learned
local function Able(entry, flyout)
    return entry ~= nil and not F.Lacks(entry, flyout) and not (entry.kind == "spell" and F.Unlearned(entry.id))
end

-- the icon its key is to cast now, out of a fight: from its place on, the first not passed over
-- (`past`: the one being cast now, taken as cast: the one after it)
local function Pick(flyout, past)
    local entries, turn = flyout.entries or {}, Turn(flyout)
    local n = #entries
    if n == 0 then return nil end
    if turn.at > n then turn.at = 1 end
    local from = past and past % n + 1 or turn.at
    local on = Lands()
    local again
    for step = 0, n - 1 do
        local i = (from - 1 + step) % n + 1
        if Able(entries[i], flyout) then
            if not (i == past or turn.had[i] or Has(on, BuffName(entries[i]))) then return i end
            again = again or i
        end
    end
    -- Every one of them there already. With "When all are up, renew the one ending first" ticked for the flyout: the
    -- one whose buff has the least time left (one with no end, or whose end the game keeps back, is not counted).
    -- Else, or with none counted: the one at its place, again.
    if F.Soonest(flyout) then
        local best, least
        for i = 1, n do
            local aura = i ~= past and not turn.had[i] and Able(entries[i], flyout)
                and Aura(on, BuffName(entries[i])) or nil
            local ends = aura and aura.expirationTime
            if issecretvalue and issecretvalue(ends) then ends = nil end
            if type(ends) == "number" and ends > 0 and (not least or ends < least) then best, least = i, ends end
        end
        if best then return best end
    end
    return again or from
end

-- the caster cast this icon (none: nothing), as an icon of the flyout casts it (Lay), the game's keys and Mouseover
-- Cast picking its unit as on a bar button
local function Arm(caster, entry, flyout)
    local how, attribute, casts
    if entry then how, attribute, casts = F.Casting(entry, flyout) end
    caster:SetAttribute("type", how)
    for _, name in ipairs(ATTRS) do caster:SetAttribute(name, nil) end
    caster:SetAttribute("ffhh", nil)
    for _, name in ipairs(CHECKS) do caster:SetAttribute(name, true) end
    if entry then caster:SetAttribute(attribute, casts) end
end
-- the caster and the button its bar button's click is handed to (Caster), each set the same
local function ArmBoth(unit, entry)
    Arm(unit.caster, entry, unit.flyout)
    if unit.clicker then Arm(unit.clicker, entry, unit.flyout) end
end

-- What the key casts, worked out again out of a fight and set where it changed; `fresh`: set whatever it was.
local function Next(unit, fresh)
    if InCombatLockdown() or not (unit and unit.caster and F.KeyCasts(unit.flyout)) then return end
    local flyout = unit.flyout
    -- help or harm without its two spells: the caster casts nothing (F.HelpHarmBroken)
    if F.HelpHarmBroken(flyout) then
        local turn = Turn(flyout)
        if fresh or turn.hhText ~= false then
            turn.hhText = false
            for _, caster in ipairs({ unit.caster, unit.clicker }) do
                caster:SetAttribute("type", nil)
                for _, name in ipairs(ATTRS) do caster:SetAttribute(name, nil) end
                caster:SetAttribute("ffhh", nil)
            end
            ns.Log(("order: flyout %d help or harm: not its two spells, its key casts nothing"):format(unit.index))
        end
        F.Face(unit)
        return
    end
    -- help or harm: its choice and its two spells, set again where they changed (the caster picks at each press)
    if F.HelpHarmOn(flyout) then
        local turn = Turn(flyout)
        local text, h, x, bare = F.HelpHarmText(flyout)
        local now = text and (text .. "|" .. tostring(h) .. "|" .. tostring(x))
        if fresh or now ~= turn.hhText then
            turn.hhText = now
            for _, caster in ipairs({ unit.caster, unit.clicker }) do
                for _, name in ipairs(ATTRS) do caster:SetAttribute(name, nil) end
                -- the game's keys and Mouseover Cast are in its choice already: the caster does not pick again
                for _, name in ipairs(CHECKS) do caster:SetAttribute(name, nil) end
                caster:SetAttribute("ffhelp", h)
                caster:SetAttribute("ffharm", x)
                caster:SetAttribute("ffhh", text)
                caster:SetAttribute("ffhhbar", bare)
                caster:SetAttribute("ffindex", unit.index)
                caster:SetAttribute("type", text and "spell" or nil)
            end
            ns.Log(("order: flyout %d help or harm: %s; help %s, harm %s"):format(unit.index, tostring(text),
                tostring(h), tostring(x)))
        end
        F.Face(unit)
        return
    end
    local turn = Turn(flyout)
    -- The game takes a press a moment before a cast is over and casts it right after. So while an icon is being cast
    -- its key has the one after it already; the bar button shows the one being cast until it is done.
    local cast = turn.cast
    if cast and flyout.entries[cast.at] ~= cast.entry then cast, turn.cast = nil, nil end
    local i = cast and cast.at or Pick(flyout)
    local set = cast and Pick(flyout, i) or i
    local entry = set and flyout.entries[set]
    if not fresh and i == turn.pick and entry == turn.armed then return end
    turn.pick, turn.set, turn.armed = i, set, entry
    ArmBoth(unit, entry)
    ns.Log(("order: flyout %d casts %s next (%s)%s"):format(unit.index, entry and F.Name(entry) or "nothing",
        tostring(set), cast and (", %s being cast (%d)"):format(F.Name(cast.entry), i) or ""))
    F.Face(unit)
end

-- every flyout on the bars whose key casts its icons in turn
local function Each(fn)
    local units, used = F.Units()
    for f = 1, used or 0 do
        local unit = units[f]
        if unit and unit.caster and unit.flyout and F.KeyCasts(unit.flyout) then fn(unit) end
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
    -- help or harm: its caster stands as it is, picking at each press
    if F.HelpHarm(unit.flyout) then return end
    local flyout, turn = unit.flyout, Turn(unit.flyout)
    local entries = flyout.entries or {}
    -- (one being cast as it begins is taken as cast)
    if turn.cast then turn.cast, turn.pick = nil, turn.set end
    local n, from = #entries, turn.pick or 1
    local names, list = {}, {}
    for step = 0, n - 1 do
        local i = (from - 1 + step) % n + 1
        local name = Able(entries[i], flyout) and Named(entries[i])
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
    if F.HelpHarm(flyout) then return (F.HelpHarmNow(flyout)) end
    local turn = Turn(flyout)
    local i = turn.pick
    if turn.text then i = turn.shown or (turn.list and turn.list[1]) or i end
    return i and flyout.entries[i] or nil
end

-- fn(unit, turn) for every flyout in turn whose icon set now casts this spell (out of a fight)
local function EachOf(spell, fn)
    Each(function(unit)
        if F.HelpHarm(unit.flyout) then return end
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
        fn(unit, turn)
    end)
end
-- a cast of the one set has begun: its key has the one after it from now on
local function Began(guid, spell)
    if issecretvalue and issecretvalue(guid) then guid = nil end
    EachOf(spell, function(unit, turn)
        turn.cast = { at = turn.pick, entry = unit.flyout.entries[turn.pick], guid = guid }
        Next(unit)
    end)
end
-- a cast that went off is the one set: the turn moves on past it
local function Went(spell)
    EachOf(spell, function(unit, turn)
        turn.cast = nil
        turn.at = turn.pick % #unit.flyout.entries + 1
        Next(unit)
    end)
end
-- A cast is over: one that did not go off (stopped, interrupted) is the one set again. Looked at a frame on, the
-- game's word that it went off having come by then.
local function Ended(guid)
    if issecretvalue and issecretvalue(guid) then guid = nil end
    C_Timer.After(0, function()
        if InCombatLockdown() then return end
        Each(function(unit)
            local turn = Turn(unit.flyout)
            if turn.cast and turn.cast.guid == guid then
                turn.cast = nil
                Next(unit)
            end
        end)
    end)
end

-- the last press of a caster: when, and whose
local pressedAt, pressedBy = nil, nil

-- UPDATE_MOUSEOVER_UNIT fires on arrival only: polled each frame while a help/harm unit is hovered.
local hovered = CreateFrame("Frame")
hovered:Hide()
local hoveredWay
local function FaceHelpHarm()
    local any = false
    Each(function(unit)
        if F.HelpHarmOn(unit.flyout) then
            any = true
            F.Face(unit)
        end
    end)
    return any
end
hovered:SetScript("OnUpdate", function(self)
    local way = Aimed("mouseover")
    if way == hoveredWay then return end
    hoveredWay = way
    if not (FaceHelpHarm() and way) then self:Hide() end
end)
local function Hovered(any)
    hoveredWay = any and MouseCast() and Aimed("mouseover") or nil
    if hoveredWay then hovered:Show() else hovered:Hide() end
end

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
    elseif event == "PLAYER_FOCUS_CHANGED" or event == "UPDATE_MOUSEOVER_UNIT" or event == "MODIFIER_STATE_CHANGED"
        or (event == "PLAYER_TARGET_CHANGED" and InCombatLockdown()) then
        -- what a help or harm flyout's button shows follows the unit its /cast would land on, in a fight too
        local any = FaceHelpHarm()
        if event == "UPDATE_MOUSEOVER_UNIT" then Hovered(any) end
    elseif event == "CVAR_UPDATE" then
        -- the game's Mouseover Cast turned on or off: a help or harm flyout's choice follows it
        if a == "enableMouseoverCast" then Each(Next) end
    elseif event == "BAG_UPDATE_DELAYED" or event == "SPELLS_CHANGED" then
        -- an item run out or come by, a spell learned: the next one that can be cast (read once the flyouts have it)
        C_Timer.After(0, function() Each(Next) end)
    elseif event == "UPDATE_BINDINGS" then
        -- the key Mouseover Cast wants held is kept with the game's key bindings: the choice follows it
        Each(function(unit)
            if F.HelpHarm(unit.flyout) then Next(unit) end
        end)
    elseif InCombatLockdown() then
        if event == "UNIT_SPELLCAST_SUCCEEDED" and a == "player" then
            -- the game's own /castsequence moves on in this same word: read once it has
            C_Timer.After(0, function() Each(Shown) end)
        end
    elseif event == "PLAYER_TARGET_CHANGED" then
        Each(function(unit)
            local turn = Turn(unit.flyout)
            turn.at, turn.had, turn.cast = 1, {}, nil
            Next(unit)
        end)
    elseif event == "UNIT_AURA" then
        if a ~= "player" and a ~= "target" then return end
        -- A buff gone from the unit: one passed over for a stronger buff may be cast again.
        -- Secret values (in or near a fight) are tested first and count as gone.
        local gone = type(b) ~= "table"
        if not gone then
            local full, removed = b.isFullUpdate, b.removedAuraInstanceIDs
            if issecretvalue and (issecretvalue(full) or issecretvalue(removed)) then
                gone = true
            else
                gone = full == true or (type(removed) == "table" and #removed > 0)
            end
        end
        local on = Lands()
        if a ~= on then return end
        Each(function(unit)
            if gone then Turn(unit.flyout).had = {} end
            Next(unit)
        end)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if a == "player" and type(c) == "number" then Went(c) end
    elseif event == "UNIT_SPELLCAST_START" then
        if a == "player" and type(c) == "number" then Began(b, c) end
    elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_INTERRUPTED" then
        if a == "player" then Ended(b) end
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
    "UNIT_SPELLCAST_SUCCEEDED", "UI_ERROR_MESSAGE", "PLAYER_FOCUS_CHANGED", "UPDATE_MOUSEOVER_UNIT",
    "MODIFIER_STATE_CHANGED", "CVAR_UPDATE", "UPDATE_BINDINGS", "BAG_UPDATE_DELAYED", "SPELLS_CHANGED" }
-- (of the player's own casts alone)
local OWN_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_INTERRUPTED" }
-- heard only while a flyout on the bars casts its icons in turn
local listening = false
local function Listen(on)
    if on == listening then return end
    listening = on
    if not on then hovered:Hide() end
    for _, event in ipairs(EVENTS) do
        if on then pcall(events.RegisterEvent, events, event) else events:UnregisterEvent(event) end
    end
    for _, event in ipairs(OWN_EVENTS) do
        if on then pcall(events.RegisterUnitEvent, events, event, "player") else events:UnregisterEvent(event) end
    end
end

-- The clicker: an addon button a casting click on the bar button is handed to (HOST_WRAP), on release.
-- A key-casting flyout sets it as its caster (Next); any other tells it at the click.
function O.Clicker(unit)
    if unit.clicker then return unit.clicker end
    local root = F.root
    if InCombatLockdown() or not root then return nil end
    local clicker = CreateFrame("Button", CASTER .. unit.index .. "Click", UIParent, "SecureActionButtonTemplate")
    clicker:SetSize(1, 1)
    clicker:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -8, 8)
    clicker:RegisterForClicks("AnyUp")
    clicker:SetAttribute("useOnKeyDown", false)
    for _, name in ipairs(CHECKS) do clicker:SetAttribute(name, true) end
    clicker:SetScript("PreClick", function(_, _, down) F.PressLast(unit, down) end)
    clicker:SetScript("PostClick", function()
        pressedAt, pressedBy = GetTime(), unit.flyout
        if F.HelpHarmDead(unit.flyout) then ns.Warn(F.HELP_HARM_BROKEN) end
    end)
    root:WrapScript(clicker, "OnClick", HH_PICK)
    root:SetFrameRef("clicker" .. unit.index, clicker)
    unit.clicker = clicker
    return clicker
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
    -- A key set to cast one of its icons at random clicks it by the name "ffany" (BIND): at each press it is told
    -- which one, in a fight too.
    root:WrapScript(caster, "OnClick", HH_PICK .. SHOWN_PICK .. [[
        if button == "ffany" and down and not self:GetAttribute("ffhh") then
            local mine, by = self:GetAttribute("ffindex"), self
            if mine then
]] .. F.ANY .. [[
                if icon then
]] .. F.ARM_ANY .. [[
                end
            end
        end
        local shown = owner:GetAttribute("open")
        if down and shown and owner:GetAttribute("other" .. shown) and not owner:GetAttribute("binding") then
            armed, held, picked, own = nil, nil, nil, nil
]] .. F.SHUT .. F.BIND .. [[
        end
    ]])
    caster:SetScript("PreClick", function(_, _, down) F.PressLast(unit, down) end)
    caster:SetScript("PostClick", function(_, _, down)
        if down then pressedAt, pressedBy = GetTime(), unit.flyout end
        -- help or harm without its two spells: nothing was cast, and it says why
        if down and F.HelpHarmDead(unit.flyout) then ns.Warn(F.HELP_HARM_BROKEN) end
        -- Bar button looks pressed while its key is down, as ActionButtonDown and ActionButtonUp do.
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
    O.Clicker(unit)
    return caster
end

-- With all its buffs up, the key renews the one with least time left (per flyout, off; out of a fight).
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
    local casts = F.KeyCasts(unit.flyout)
    -- its keybind casts what its button shows: the same button, told what that is at each press (SHOWN_PICK)
    -- (or a click on its button does, or either with a key held: then its keys alone still do their own)
    local keyed = F.KeyClicks(unit.flyout)
    local on = (casts or keyed or F.KeyModCasts(unit.flyout)) and Caster(unit) ~= nil
    local shown = on and not casts or nil
    root:SetAttribute("caster" .. unit.index, on and keyed and unit.caster:GetName() or nil)
    root:SetAttribute("mcaster" .. unit.index, on and unit.caster:GetName() or nil)
    root:SetAttribute("keyshown" .. unit.index, shown)
    -- one that casts its icons in turn, or by help or harm: a click set to cast is its clicker's as that stands
    root:SetAttribute("inturn" .. unit.index, on and casts or nil)
    -- its keybind set to its window or to nothing: its keys click its arrow by that name (OPENER_WRAP)
    local does = F.KeyAction(unit.flyout)
    root:SetAttribute("kbtn" .. unit.index, not keyed and (does == "win" or does == "none") and does or nil)
    -- its keybind set to cast on a tap: its keys click its arrow by names of their own (OPENER_WRAP, F.TAP)
    root:SetAttribute("keytap" .. unit.index, not keyed and does == "tap" or nil)
    -- its keybind set to cast one of its icons at random: its keys click its caster by that name
    root:SetAttribute("cbtn" .. unit.index, on and keyed and not casts and does == "random" and "ffany" or nil)
    if unit.caster then
        unit.caster:SetAttribute("ffshown", shown)
        unit.caster:SetAttribute("ffindex", unit.index)
    end
    if shown then
        -- nothing of a turn, or of help or harm, is left on it
        ArmBoth(unit, nil)
    elseif on then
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
