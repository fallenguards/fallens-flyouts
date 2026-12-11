local _, ns = ...
-- luacheck: read globals CreateFrame InCombatLockdown UIParent UnitExists UnitCanAssist C_UnitAuras C_Spell C_Item
-- luacheck: read globals C_SpellBook GetTime QueryCastSequence SPELL_FAILED_AURA_BOUNCED issecretvalue C_Timer
-- luacheck: read globals geterrorhandler UnitCanAttack UnitIsDead IsModifiedClick GetModifiedClick C_CVar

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
local ATTRS = { "spell", "item", "macro", "toy", "macrotext", "outfit-index", "action", "unit" }
-- the game's own picks of a unit on a button of the kind: its Self Cast and Focus Cast keys and its Mouseover Cast
local CHECKS = { "checkselfcast", "checkfocuscast", "checkmouseovercast" }
-- A help or harm flyout's caster, at each press: its choice read as the game's /cast reads one (SlashCommands.lua:
-- SecureCmdOptionParse, then CastSpellByName with the unit it names), the spell picked and that unit set for this
-- press.
-- With the mouse on the flyout's own bar button there is no unit under the mouse to it, whatever the game says of
-- one: its choice with no word of the unit under the mouse ("ffhhbar") is read then. The game's Self Cast key held
-- with the mouse on a bar button makes the player the unit under the mouse, and the game leaves that so after the key
-- is let go, until the mouse moves: read on his client (/ffdev hhkeys, 2026-12-10: "under the mouse: a unit" from the
-- key's press on, his mouse on the button all the while), so the helpful one stayed. His words: "while im still
-- hovering cursor over icon, it won't update until i stop hovering, even after ive let go of my self cast key. while
-- targeting enemy, it keeps showing the help". (Its bar button: the frame its arrow is on, as the code that shuts a
-- flyout finds it.)
local HH_PICK = [[
    local when = self:GetAttribute("ffhh")
    if when then
        local mine = self:GetAttribute("ffindex")
        local grip = mine and owner:GetFrameRef("grip" .. mine)
        local bar = grip and owner:GetAttribute("hostof" .. mine) and grip:GetParent()
        if bar and bar:IsUnderMouse(true) then when = self:GetAttribute("ffhhbar") or when end
        local pick, unit = SecureCmdOptionParse(when)
        self:SetAttribute("spell", pick and self:GetAttribute("ff" .. pick) or nil)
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
        self:SetAttribute("item", icon and icon:GetAttribute("item") or nil)
        self:SetAttribute("macro", icon and icon:GetAttribute("macro") or nil)
        self:SetAttribute("toy", icon and icon:GetAttribute("toy") or nil)
        self:SetAttribute("macrotext", icon and icon:GetAttribute("macrotext") or nil)
        self:SetAttribute("outfit-index", icon and icon:GetAttribute("outfit-index") or nil)
        if icon then
            self:SetAttribute("action", icon:GetAttribute("action"))
        else
            self:SetAttribute("action", slot)
        end
    end
]]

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

-- HELP OR HARM. A flyout of two spells, one the game calls helpful and one harmful, whose key casts the helpful one on
-- a friend and the harmful one on an enemy, as a [help]/[harm] macro does, with no macro written. A player's idea,
-- passed on by him (2026-12-10): "making help/harm macros without having to write them ... put a help spell on a
-- flyout, then a harm spell. then go to advanced settings and check option to make it a help/harm. the option should
-- be grayed out unless the conditions are met ... the point is it uses our intuitive flyouts to make making and
-- editing these thigns much easier." Then: "with no target cast helpful on self. thats normal wow behavior. should
-- not need a setting", and "make sure it works alongside ... focus mods and self cast mods ... set through default
-- ui". Its key clicks the flyout's caster, as one casting its icons in turn does, the two never at once.
-- Its two spells, the helpful one first, where the flyout holds exactly those; nil otherwise.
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
-- Ticked, and not holding such two spells (a third icon dropped in, or two of one kind): anything may still be put in
-- and taken out, for setting it up, but until it holds its two again or the box is unticked its key and the click set
-- for casting cast nothing and say why in red, and its bar button and icons are red (Core/Flyouts.lua), its tooltip
-- saying why. His words (2026-12-10): "make the entire flyout, including the base button, red and brick it so it can't
-- be used once that's done until it's rectified ... allowing dropping in and whatnot might be better for the sake of
-- organizing and setting up", and of a key that would open the flyout meanwhile and a line of words: "that sounds
-- like a recipe for disaster, and people thinking the addon is bugged. a red key is much more clear."
function F.HelpHarmBroken(flyout) return F.HelpHarm(flyout) and F.HelpHarmSpells(flyout) == nil end
-- And its caster set so (Next): what its red and its words go by. In a fight a caster stays as the fight found it, so
-- an icon put in or taken out there changes neither what its key does nor how it looks until the fight is over.
function F.HelpHarmDead(flyout)
    local turn = type(flyout) == "table" and turns[flyout] or nil
    return turn ~= nil and turn.hhText == false
end
F.HELP_HARM_BROKEN = "\"Help a friend, harm an enemy\" is on, and this flyout does not hold exactly two spells, one "
    .. "helpful and one harmful. Its key casts nothing until it does."
-- its key casts rather than opens it: its icons in turn, or help or harm (ticked, whatever it holds)
function F.KeyCasts(flyout) return F.InOrder(flyout) or F.HelpHarm(flyout) end
-- Its keybind casts what its bar button shows (the setting, F.KeyShown in Core/Flyouts.lua), and it is not one of
-- those two, whose key casts what they say. A player's ask on CurseForge (2026-12-11): "a setting for a flyout's key
-- to cast the icon shown on its button, instead of opening the flyout ... I keep my mounts in a flyout and want the
-- bound key to summon the mount shown on the button. The flyout would still open on a click".
function F.KeyShownOn(flyout)
    return type(flyout) == "table" and F.KeyShown(flyout) and not F.KeyCasts(flyout)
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
-- Its choice between its two, in the words of a /cast: the game's Self Cast key first and its Focus Cast key next (the
-- keys set in the game's options), then the unit under the mouse where the game's Mouseover Cast is on, then the
-- target; with none, the helpful one on the player, as the game casts a helpful spell with no target. With "help" and
-- "harm" for its two spells, whose names come with it; its caster reads it at each press as the game's /cast does
-- (HH_PICK). A /cast naming the spells is one macro line, and the game reads no more of a line than 255 letters: with
-- Renew and Shadow Word: Pain the last part, the one with no target, was past them. His words (2026-12-10): "trying to
-- hit it when not targeting anyone yet isn't casting the renew on myself. it's not doing anything."
function F.HelpHarmText(flyout)
    local help, harm = F.HelpHarmSpells(flyout)
    if not (help and harm) then return nil end
    -- Each is cast as its icon in the flyout casts it (F.Casting): by the spell's own number, so the rank that was put
    -- in and no other. By its name the game casts the highest rank known.
    local function Casts(entry)
        local how, attribute, casts = F.Casting(entry)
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
-- the unit a press of a flyout's bar button's ability lands on, for its range: a help or harm flyout's by its
-- choice, any other's the target, as the game's bar asks of the ability in a slot
function F.FaceUnit(unit)
    local flyout = unit and unit.flyout
    if F.HelpHarmOn(flyout) then return select(2, F.HelpHarmNow(flyout)) end
    return "target"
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

-- the caster cast this icon (none: nothing), as an icon of the flyout casts it (Lay), the game's keys and Mouseover
-- Cast picking its unit as on a bar button
local function Arm(caster, entry)
    local how, attribute, casts
    if entry then how, attribute, casts = F.Casting(entry) end
    caster:SetAttribute("type", how)
    for _, name in ipairs(ATTRS) do caster:SetAttribute(name, nil) end
    caster:SetAttribute("ffhh", nil)
    for _, name in ipairs(CHECKS) do caster:SetAttribute(name, true) end
    if entry then caster:SetAttribute(attribute, casts) end
end
-- the caster and the button its bar button's click is handed to (Caster), each set the same
local function ArmBoth(unit, entry)
    Arm(unit.caster, entry)
    if unit.clicker then Arm(unit.clicker, entry) end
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
    if F.HelpHarm(flyout) then return (F.HelpHarmNow(flyout)) end
    local turn = Turn(flyout)
    local i = turn.pick
    if turn.text then i = turn.shown or (turn.list and turn.list[1]) or i end
    return i and flyout.entries[i] or nil
end

-- a cast that went off is the one set: the turn moves on past it (out of a fight)
local function Went(spell)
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
        turn.at = turn.pick % #flyout.entries + 1
        Next(unit)
    end)
end

-- the last press of a caster: when, and whose
local pressedAt, pressedBy = nil, nil

-- The game tells when a unit comes under the mouse (UPDATE_MOUSEOVER_UNIT), and nothing when it leaves. So while one
-- is there that a help or harm flyout's /cast would land on (the game's Mouseover Cast on), it is read again at each
-- drawn frame, and the flyout's button looked at again once the unit is gone or is another kind. His words
-- (2026-12-10): "i stop mousing over them and it doesnt go back to the help icon even though it is casting the help".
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
    "UNIT_SPELLCAST_SUCCEEDED", "UI_ERROR_MESSAGE", "PLAYER_FOCUS_CHANGED", "UPDATE_MOUSEOVER_UNIT",
    "MODIFIER_STATE_CHANGED", "CVAR_UPDATE", "UPDATE_BINDINGS" }
-- heard only while a flyout on the bars casts its icons in turn
local listening = false
local function Listen(on)
    if on == listening then return end
    listening = on
    if not on then hovered:Hide() end
    for _, event in ipairs(EVENTS) do
        if on then pcall(events.RegisterEvent, events, event) else events:UnregisterEvent(event) end
    end
end

-- The clicker: a button of the addon's that a click on a flyout's bar button, where its settings give that click to
-- casting (F.Click), is handed to by the bar button (HOST_WRAP, Core/Flyouts.lua), acting at the release as the
-- game's bar buttons do for the mouse. Every flyout laid out has one: one whose key casts has it set as its caster is
-- (Next); any other has it told at the click what the icon used last casts (HOST_WRAP). His words (2026-12-10):
-- "many are probably frustrated by the inability to left click to cast spell when using the sequencing setting."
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
    root:WrapScript(caster, "OnClick", HH_PICK .. SHOWN_PICK .. [[
        local shown = owner:GetAttribute("open")
        if down and shown and owner:GetAttribute("other" .. shown) and not owner:GetAttribute("binding") then
            armed, held, picked, own = nil, nil, nil, nil
]] .. F.SHUT .. F.BIND .. [[
        end
    ]])
    caster:SetScript("PostClick", function(_, _, down)
        if down then pressedAt, pressedBy = GetTime(), unit.flyout end
        -- help or harm without its two spells: nothing was cast, and it says why
        if down and F.HelpHarmDead(unit.flyout) then ns.Warn(F.HELP_HARM_BROKEN) end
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
    O.Clicker(unit)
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
    local casts = F.KeyCasts(unit.flyout)
    -- its keybind casts what its button shows: the same button, told what that is at each press (SHOWN_PICK)
    local on = (casts or F.KeyShownOn(unit.flyout)) and Caster(unit) ~= nil
    local shown = on and not casts or nil
    root:SetAttribute("caster" .. unit.index, on and unit.caster:GetName() or nil)
    root:SetAttribute("keyshown" .. unit.index, shown)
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
