local _, ns = ...
-- luacheck: read globals UIParent CreateFrame GetTime InCombatLockdown C_Timer C_Spell C_Item GetMacroInfo
-- luacheck: read globals SetOverrideBindingClick ClearOverrideBindings GameTooltip C_GamePad GetBindingText
-- luacheck: read globals issecretvalue C_CVar C_Container GetMacroSpell GetMacroItem IsUsableItem geterrorhandler
-- luacheck: read globals C_SpellBook Enum hooksecurefunc
-- luacheck: read globals Settings IsModifiedClick GetModifiedClick PickupSpell PickupItem PickupMacro IsMouseButtonDown
-- luacheck: read globals PlaceAction ClearCursor GetCursorInfo GetActionInfo
-- luacheck: read globals IsBindingForGamePad GetBindingKey GetNumBindings GetBinding ACTIONBAR_HOTKEY_FONT_COLOR
-- luacheck: read globals RED_FONT_COLOR RANGE_INDICATOR UnitExists C_ActionBar IsActionInRange IsUsableAction
-- luacheck: read globals RegisterStateDriver C_ToyBox C_MountJournal IsControlKeyDown IsAltKeyDown IsShiftKeyDown

-- Flyouts on bar buttons. One secure root owns every key.
local F = {}
ns.Flyouts = F
local P, Bars, Art, Binds, Macros = ns.Profiles, ns.Bars, ns.Art, ns.Binds, ns.Macros

-- A flyout holds as many as a bar has buttons, and picks with the bar's own keys: twelve, for those
-- with a mouse of twelve buttons as much as for the keyboard's number row.
local MAX = 12
local KEYS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" }
local PADS = { "PADDUP", "PADDRIGHT", "PADDDOWN", "PADDLEFT", "PAD4", "PAD3" }
-- Pad buttons go by where an icon sits: the two ends take the D-pad along
-- the flyout's line (top is up, bottom is down), the ones between the rest.
-- the D-pad by where an icon lies, then the face buttons for places past it
local PAD_PAST = { "PAD4", "PAD3" }
local PAD_UPRIGHT = { first = "PADDUP", last = "PADDDOWN", between = { "PADDRIGHT", "PADDLEFT" }, past = PAD_PAST }
local PAD_LEVEL = { first = "PADDLEFT", last = "PADDRIGHT", between = { "PADDUP", "PADDDOWN" }, past = PAD_PAST }
-- the D-pad has four directions
local DPAD = 4
-- The pad's two crosses of four, each from the top round by the right, and the button on the same side
-- of the other cross. A flyout around its button has its icons in that order, on those sides.
local DPAD_RING = { "PADDUP", "PADDRIGHT", "PADDDOWN", "PADDLEFT" }
local FACE_RING = { "PAD4", "PAD2", "PAD1", "PAD3" }
local PADS_ALL = { "PADDUP", "PADDRIGHT", "PADDDOWN", "PADDLEFT", "PAD4", "PAD3", "PAD2", "PAD1" }
local OTHER_CROSS = { PADDUP = "PAD4", PADDRIGHT = "PAD2", PADDDOWN = "PAD1", PADDLEFT = "PAD3",
    PAD4 = "PADDUP", PAD2 = "PADDRIGHT", PAD1 = "PADDDOWN", PAD3 = "PADDLEFT" }
-- the ways the four of a ring lie from the button, and the room between the button and a ring
local RING = { { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }
local RING_GAP = 6
-- how far the round plate behind them reaches past the outmost icons
local PLATE_PAD = 7
-- the pad symbol's size on a flyout icon
local GLYPH = 11
-- a controller's label style, as the game's key strings end
local PAD_STYLES = { Letters = "_LTR", Shapes = "_SHP", Reverse = "_REV" }
local CLOSE_KEYS = { "ESCAPE", "PAD2" }
local ROOT, OPENER = "FallensFlyoutsRoot", "FallensFlyoutsOpener"
local MENU, ENTRY = "FallensFlyoutsMenu", "FallensFlyoutsEntry"
-- the game's arrow: 18 by 7, 4 out when shut, 2 when open
local ARROW_W, ARROW_H, ARROW_OUT, ARROW_OPEN, GRIP_W, GRIP_H, GRIP_OUT = 18, 7, 4, 2, 30, 14, 3
-- how many levels over its bar button the grip stands
local GRIP_OVER = 10
-- flyout size against the game's own, as a setting
local SIZE_MIN, SIZE_MAX = 0.5, 2
local TEXT = {
    fight = "Flyouts change only out of a fight.",
    full = "That flyout is full.",
    twice = "That is in the flyout already.",
    -- picked up from Your Flyouts: the ability that leads it is one this character cannot pick up
    place = "This character cannot pick up %s to put the flyout on a bar.",
    noPick = "That one cannot be picked up just now.",
    noLead = "That button's action cannot lead a flyout.",
    auto = "That flyout fills itself.",
    mount = "Mounts, pets, gear sets, and outfits go in a flyout out of combat.",
    how = "Drag",
    howHeld = "%s-drag",
    remove = "%s to move it, or off the flyout to take it off.",
    removeLast = "%s to move it, or off the flyout to take it off, and the flyout with it: nothing else was added.",
    it = "It",
}
F.MAX, F.KEYS, F.PADS, F.CLOSE_KEYS, F.TEXT = MAX, KEYS, PADS, CLOSE_KEYS, TEXT
-- how much further out than its own size the arrow takes a drop (the plus stands there in a fight)
F.GRIP_REACH = 8
-- The middle of an icon's place, this far either side of its middle as a part of the place: something held
-- there is on the icon (it takes its place, or trades places with it), and beyond it, on the rim, is beside it.
-- One number for the addon's own code out of a fight (UI/Move.lua) and for the secure code in one (F.WHERE).
F.INNER = 0.25

-- the open one hides; every key goes back to its opener
local SHUT = [[
    do
        local open = owner:GetAttribute("open")
        if open then
            owner:GetFrameRef("menu" .. open):Hide()
            owner:SetAttribute("open", nil)
        end
        -- none is open by the mouse moved onto its button (F.HOVER)
        hovered = nil
        -- the two mouse buttons, taken for a press on the world in a fight (F.AwayWrap), are the game's again
        local away = owner:GetFrameRef("away")
        if away then away:ClearBindings() end
        -- and the frames set round the mouse to tell when it is free are put away
        for i = 1, owner:GetAttribute("sensors") or 0 do owner:GetFrameRef("sense" .. i):Hide() end
        local spot = owner:GetFrameRef("spot")
        if spot then spot:Hide() end
    end
]]
-- Four frames set round the mouse where it is now, with a gap of a few pixels at the mouse itself: left of it,
-- right of it, over it and under it, out past every edge of the screen. The mouse moved onto any of them says it
-- is free (F.AwayWrap tells of them, and F.SENSED is what is run then). On F: this file has no room for a local.
F.AROUND = [[
    if owner:GetAttribute("sensors") == 4 then
        local gap, far = 2, 10000
        local side = owner:GetFrameRef("sense1")
        side:ClearAllPoints()
        side:SetPoint("TOPRIGHT", "$cursor", -gap, far)
        side:SetPoint("BOTTOMLEFT", "$cursor", -far, -far)
        side:Show()
        side = owner:GetFrameRef("sense2")
        side:ClearAllPoints()
        side:SetPoint("TOPLEFT", "$cursor", gap, far)
        side:SetPoint("BOTTOMRIGHT", "$cursor", far, -far)
        side:Show()
        side = owner:GetFrameRef("sense3")
        side:ClearAllPoints()
        side:SetPoint("BOTTOMLEFT", "$cursor", -gap, gap)
        side:SetPoint("TOPRIGHT", "$cursor", gap, far)
        side:Show()
        side = owner:GetFrameRef("sense4")
        side:ClearAllPoints()
        side:SetPoint("TOPLEFT", "$cursor", -gap, -gap)
        side:SetPoint("BOTTOMRIGHT", "$cursor", gap, -far)
        side:Show()
    end
]]
-- A button of the addon's set where the mouse rests, in the gap those four leave: a press made with the mouse not
-- moved at all lands on it (F.AwayWrap makes it). It lies under every other frame, so a press on a window or on a
-- bar is theirs. On F: this file has no room for a local.
F.SPOT = [[
    local spot = owner:GetFrameRef("spot")
    if spot then
        spot:ClearAllPoints()
        spot:SetPoint("CENTER", "$cursor", 0, 0)
        spot:Show()
    end
]]
-- In a fight the left and the right mouse button are the addon's while a flyout is open, for a press on the
-- world (F.AWAY, F.AwayWrap): as keys they click a button of the addon's that shuts the flyout. Out of a fight
-- they are never taken: the game's own word of a press shuts the flyout there. Not in the game's Quick Keybind
-- Mode: a flyout is opened there to have keys set for its icons.
local SHOW = [[
    owner:SetAttribute("open", mine)
    owner:GetFrameRef("menu" .. mine):Show()
    if owner:GetAttribute("away" .. mine) and not owner:GetAttribute("binding") and PlayerInCombat() then
        -- At once only where the mouse is known to be free, with no button of it held down on the world
        -- (F.AwayWrap tells why): with the mouse on the flyout's arrow or its bar button, or with a unit under
        -- the mouse, which the game counts none while a mouse button is held. With the mouse anywhere else the
        -- two are taken when it is seen to be free: the frames set round it are told of its first movement, and
        -- for a press made before it moves at all the button is set where it rests.
        local grip = owner:GetFrameRef("grip" .. mine)
        local host = owner:GetAttribute("hostof" .. mine) and grip:GetParent()
        if grip:IsUnderMouse(true) or (host and host:IsUnderMouse(true)) or UnitExists("mouseover") then
            local away = owner:GetFrameRef("away")
            away:SetBindingClick(true, "BUTTON1", away:GetName(), "LeftButton")
            away:SetBindingClick(true, "BUTTON2", away:GetName(), "RightButton")
        else
]] .. F.AROUND .. F.SPOT .. [[
        end
    end
    -- Left open, it closes by itself after the time set (F.BEAT): the game's passes are asked for from here on.
    -- Asking runs one pass at once: it is counted as the half pass that the wait for the first real one comes to.
    -- The frame's attribute is given a value first, so that the game's setting of it at each pass is a change.
    -- Opened by the mouse moved onto its button (F.HOVER), it closes once the mouse has left it (the same passes).
    local beat = (owner:GetAttribute("autoclose" .. mine) or (hovered == mine and owner:GetAttribute("hoverclose")))
        and not owner:GetAttribute("binding") and owner:GetFrameRef("beat")
    if beat and RegisterUnitWatch then
        beats, beatMods = -1, nil
        beat:SetAttribute("statehidden", true)
        RegisterUnitWatch(beat)
    end
]]
-- openers, each key with the click name that says whether it may be held;
-- then the open one's shut keys, then its picks (listed by Rebind)
-- The root's attributes this reads are read by our key layers addon too, in
-- its own snippets: open, units, opener<f>, okeys<f>, okey<f>_<i>,
-- obtn<f>_<i>, pkeys<f>, pkey<f>_<i>, pentry<f>_<i>, ckeys, ckey<i>. Their
-- names and meanings stay as they are (a tracked test holds them).
-- Of that addon's root (frame ref "layers") this reads: layer and lkey<layer>_<KEY>, for the opener
-- keys; and hdown_<KEY>, true from the press of a modifier key that is HELD until it is let go. A key
-- held down so is that addon's: its release has to end the layer there. Up, and in every other state
-- of a layer, an open flyout's keys are the flyout's (agreed with its chat, 2026-11-22).
local BIND = [[
    owner:ClearBindings()
    local layers = owner:GetFrameRef("layers")
    local layer = layers and layers:GetAttribute("layer")
    -- With "Press another ability's key to shut a flyout" on, the keys of the game's own bar buttons click a
    -- button of the addon's while a flyout is open (F.OTHER tells of it). Bound first: a key that is also a
    -- flyout's own, a shut key or one of the open flyout's picks is bound again below, and stays that. Not the
    -- key of a button that holds a flyout of the game's own: that one opens at its button, by the game alone.
    -- The key pressed last (`otherkey`) is the addon's button's until it is let go, the flyout shut by then. (A
    -- name no other code here has: this is run inside the code of an opener's click too, which has a `kept` of
    -- its own.) The setting is the open flyout's: its own word on it, else the one for every flyout (F.SetsLay).
    do
        local other, shown = owner:GetFrameRef("other"), owner:GetAttribute("open")
        if other and shown and owner:GetAttribute("other" .. shown) and not owner:GetAttribute("binding")
            and not owner:GetAttribute("petbattle") then
            for i = 1, owner:GetAttribute("akeys") or 0 do
                local key = owner:GetAttribute("akey" .. i)
                local slot = owner:GetAttribute("slot-" .. owner:GetAttribute("abtn" .. i))
                if slot and GetActionInfo(slot) ~= "flyout"
                    and not (layer and layers:GetAttribute("lkey" .. layer .. "_" .. key))
                    and not (layers and layers:GetAttribute("hdown_" .. key)) then
                    owner:SetBindingClick(true, key, other:GetName(), "k" .. i)
                end
            end
        elseif other and otherkey then
            owner:SetBindingClick(true, owner:GetAttribute("akey" .. otherkey), other:GetName(), "k" .. otherkey)
        end
    end
    for f = 1, owner:GetAttribute("units") or 0 do
        local name = owner:GetAttribute("opener" .. f)
        -- a flyout whose key casts its icons in turn: its keys click the button that casts them (Core/Order.lua)
        local caster = owner:GetAttribute("caster" .. f)
        for i = 1, owner:GetAttribute("okeys" .. f) or 0 do
            local at = f .. "_" .. i
            local key = owner:GetAttribute("okey" .. at)
            if not (layer and layers:GetAttribute("lkey" .. layer .. "_" .. key)) then
                local how = caster and "LeftButton" or owner:GetAttribute("obtn" .. at)
                owner:SetBindingClick(true, key, caster or name, how)
            end
        end
    end
    local open = owner:GetAttribute("open")
    if open then
        local name = owner:GetAttribute("opener" .. open)
        for i = 1, owner:GetAttribute("ckeys") or 0 do
            local key = owner:GetAttribute("ckey" .. i)
            if not (layers and layers:GetAttribute("hdown_" .. key)) then
                owner:SetBindingClick(true, key, name, "tap")
            end
        end
        for i = 1, owner:GetAttribute("pkeys" .. open) or 0 do
            local at = open .. "_" .. i
            local key = owner:GetAttribute("pkey" .. at)
            -- `own`: the key that is held down to keep this flyout open, when it is one of its picks too
            if key ~= own and not (layers and layers:GetAttribute("hdown_" .. key)) then
                owner:SetBindingClick(true, key, owner:GetAttribute("pentry" .. at), "Key")
            end
        end
        -- With the setting on (twice), the flyout's own key pressed again, once it is let go of, casts the
        -- icon picked last from it: a player's ask (2026-11-23), "double tapping a flyout keybind hits the
        -- last used spell from it". A key that is one of its picks stays that pick's.
        -- (Not for a flyout whose key casts its icons in turn: its key is that.)
        local last = owner:GetAttribute("twice" .. open) and held ~= open and not owner:GetAttribute("caster" .. open)
            and owner:GetAttribute("last" .. open)
        local icon = last and owner:GetFrameRef(last)
        if icon and icon:IsShown() then
            for i = 1, owner:GetAttribute("okeys" .. open) or 0 do
                local key = owner:GetAttribute("okey" .. open .. "_" .. i)
                local pick
                for p = 1, owner:GetAttribute("pkeys" .. open) or 0 do
                    if owner:GetAttribute("pkey" .. open .. "_" .. p) == key then pick = true end
                end
                if key and not pick and not (layers and layers:GetAttribute("hdown_" .. key)) then
                    owner:SetBindingClick(true, key, last, "Key")
                end
            end
        end
    end
]]
-- A press opens its flyout or shuts the open one. Held, it stays open
-- through every pick and shuts on letting go; a "tap" click cannot be held.
-- A key that is one of its flyout's own picks can be held too (it used to be a tap: "holding a key to
-- keep a flyout open so can spam button is not working. it still just closes the flyout after the
-- first press of in-flyout key press", 2026-11-22). Its click is named "own<i>", i its place among the
-- opener's keys: while it is down it stays the opener's, so that its release comes here whichever way
-- the client sends a release, and it is its icon's key from the moment it is let go.
local OPENER_WRAP = [[
    local mine = self:GetAttribute("ffindex")
    if not down then
        if held == mine then
            held = nil
            local kept = own
            own = nil
            if picked then
                picked = nil
]] .. SHUT .. BIND .. [[
            elseif kept or owner:GetAttribute("twice" .. mine) then
]] .. BIND .. [[
            end
        end
        return false
    end
    -- Open by the mouse moved onto it (F.HOVER): a click with the mouse on the arrow keeps it open, as one opened by
    -- that click, and it no longer shuts for the mouse leaving it.
    if hovered == mine and owner:GetAttribute("open") == mine and self:IsUnderMouse(true) then
        hovered = nil
        return false
    end
    armed, picked = nil, nil
    local was = owner:GetAttribute("open")
]] .. SHUT .. [[
    if was ~= mine then
]] .. SHOW .. [[
        if button ~= "tap" then held = mine else held = nil end
        local at = strmatch(button, "^own(%d+)$")
        own = at and owner:GetAttribute("okey" .. mine .. "_" .. at) or nil
    else
        held, own = nil, nil
    end
]] .. BIND .. [[
    return false
]]
-- a click on the bar button itself does the same, on its release;
-- a button with no flyout, or a full cursor, goes to the bar as ever.
-- The right button is left to the icon window.
-- Every bar button's click is wrapped with this ahead of any fight, not only a flyout's own button:
-- the game wraps nothing in a fight, so a flyout dragged to another button in one could be opened there
-- by its key and its arrow only, and a click cast the button's ability ("it's no longer a flyout in its
-- new spot, until combat ends...", 2026-11-22). On a button with no flyout it lets the click through.
-- While a flyout has lost its button in a fight (`adrift`) it also says what the button held, and
-- CLICK_AFTER looks at the button once the game has dealt with the click.
-- A full cursor in a fight. Out of one the addon's own code says so (`carrying`); in one it may tell this code
-- nothing, and a click that was to set an ability down on a flyout's button opens the flyout. His words
-- (2026-12-03): "dragging ability ONTO the main flyout button to replace the flyout position when the button
-- dragging there does not work in combat. it just opens the flyout." The game's macro condition [cursor] was
-- tried for it (b470dc2) and is no use: on his client it answers "empty" in a fight whatever is carried, to the
-- addon's code and to the game's own state driver alike (seen 2026-12-04; out of a fight both follow the cursor
-- at once). A click's body is told nothing of the cursor (Wrapped_Click); only a drag's is (Wrapped_Drag).
local HOST_WRAP = [[
    local mine = owner:GetAttribute("host-" .. self:GetName())
    -- With "Click elsewhere to shut a flyout" on, a press of the mouse on a bar button with no flyout shuts the
    -- open one, and the button does what it does (F.AWAY tells why this is done here). The mouse is on the
    -- button: a key that clicks it, as some bars' keys do, shuts nothing by that setting.
    -- With "Press another ability's key to shut a flyout" on, such a key shuts the open one, and the button
    -- does what it does: a click with the mouse not on the button, or one that is no mouse button's. (The keys
    -- of the game's own bar buttons click no button, and come by the addon's own: F.OTHER.)
    -- (Each the open flyout's: its own word on it, else the one for every flyout.)
    local shown = owner:GetAttribute("open")
    if not mine and shown and not owner:GetAttribute("binding") then
        local on = self:IsUnderMouse(true)
        local main = button == "LeftButton" or button == "RightButton"
        local mouse = on and (main or button == "MiddleButton" or strmatch(button, "^Button%d+$"))
        if (on and main and owner:GetAttribute("away" .. shown))
            or (not mouse and owner:GetAttribute("other" .. shown)) then
            armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. BIND .. [[
        end
    end
    if not mine or owner:GetAttribute("carrying") then
        if not mine and owner:GetAttribute("adrift") and PlayerInCombat() then
            local slot = owner:GetAttribute("slot-" .. self:GetName())
            local kind, id
            if slot then kind, id = GetActionInfo(slot) end
            return nil, tostring(kind) .. ":" .. tostring(id)
        end
        return
    end
    -- In the game's Quick Keybind Mode a mouse button other than the left and the right pressed on a bar button
    -- is the key being set for that button: the button's own click takes it and casts nothing (QuickKeybind.lua,
    -- QuickKeybindButtonOnClick; ActionButton.lua, OnClick). So it goes on to the game, on a flyout's button as on
    -- any other (UI/Keys.lua, K.Host).
    if owner:GetAttribute("binding") and button ~= "LeftButton" and button ~= "RightButton" and button ~= "Key"
        and not PlayerInCombat() then
        return
    end
    -- What this click does, by the flyout's settings (F.ClickDoes reads them the same for the window): the left, the
    -- right and the middle mouse button each have their own, "open", "cast", "win" or "none".
    -- As shipped the right opens its window (the addon's own code, HostClicked) and the other two the flyout. Any
    -- other click opens the flyout, as a click on the game's own flyout button does.
    local does = "open"
    if button == "LeftButton" then
        does = owner:GetAttribute("clkleft" .. mine) or "open"
    elseif button == "RightButton" then
        does = owner:GetAttribute("clkright" .. mine) or "win"
    elseif button == "MiddleButton" then
        does = owner:GetAttribute("clkmiddle" .. mine) or "open"
    end
    -- With Ctrl, Alt or Shift held, what a click with that key is set to do, on whichever of the three mouse buttons:
    -- the first of them held that has a word of its own (none: the click does what it does alone).
    if button == "LeftButton" or button == "RightButton" or button == "MiddleButton" then
        local over = (IsControlKeyDown() and owner:GetAttribute("clkctrl" .. mine))
            or (IsAltKeyDown() and owner:GetAttribute("clkalt" .. mine))
            or (IsShiftKeyDown() and owner:GetAttribute("clkshift" .. mine))
        if over then does = over end
    end
    -- Cast: what its button shows. The next in turn, or help or harm, or the one used last, by the flyout's clicker
    -- (Core/Order.lua, O.Clicker), a button of the addon's; else the bar button's own ability, as the game's bar
    -- button casts it. The click goes on under a name of the addon's, "ffcast", for which the bar button is told
    -- here to run the game's own /click on that clicker, by the clicker's name: for a click of that name whatever
    -- modifier keys are held (the "*": with one held the game looks for an attribute under that key's name or under
    -- "*", not under the plain name).
    -- Told HERE, by this code, and never by the addon's own: a bar button of the game's runs its own code at every
    -- attribute set on it (ActionButton.lua, OnAttributeChanged: UpdateFlyout, UpdateAction), and run for the addon's
    -- own code that code and what it writes are the addon's to the game, tainted. Set so from F.SetsLay, the game's
    -- Edit Mode read it, and each party frame it then made raised an error at every drawn frame: his report
    -- (2026-12-10), "just went into edit mode and... big issue", 1046 of "UnitFrame.lua:784: attempt to compare local
    -- 'currValue' (a secret number value, while execution tainted by 'FallensFlyouts')".
    -- And not by the game's "click" action: the button it clicks would have to be named here, where a frame is a
    -- handle, which has no Click of its own (SecureTemplates.lua, SECURE_ACTIONS.click; RestrictedFrames.lua).
    if does == "cast" then
        local by = owner:GetFrameRef("clicker" .. mine)
        local name = owner:GetAttribute("clickname" .. mine)
        if not (by and name) then return end
        -- (one whose keybind casts what its button shows has a caster too, told the same at each press: "keyshown")
        if not owner:GetAttribute("caster" .. mine) or owner:GetAttribute("keyshown" .. mine) then
            -- the one used last: the clicker is told what that icon casts, as the icon is (Lay)
            local last = owner:GetAttribute("showslast" .. mine) and owner:GetAttribute("last" .. mine)
            local icon = last and owner:GetFrameRef(last)
            if not icon then return end
            by:SetAttribute("ffhh", nil)
            by:SetAttribute("unit", nil)
            by:SetAttribute("checkselfcast", true)
            by:SetAttribute("checkfocuscast", true)
            by:SetAttribute("checkmouseovercast", true)
            by:SetAttribute("type", icon:GetAttribute("type"))
            by:SetAttribute("spell", icon:GetAttribute("spell"))
            by:SetAttribute("item", icon:GetAttribute("item"))
            by:SetAttribute("macro", icon:GetAttribute("macro"))
            by:SetAttribute("toy", icon:GetAttribute("toy"))
            by:SetAttribute("macrotext", icon:GetAttribute("macrotext"))
            by:SetAttribute("outfit-index", icon:GetAttribute("outfit-index"))
            by:SetAttribute("action", icon:GetAttribute("action"))
        end
        local text = "/click " .. name
        if self:GetAttribute("*macrotext-ffcast") ~= text then
            self:SetAttribute("*type-ffcast", "macro")
            self:SetAttribute("*macrotext-ffcast", text)
        end
        return "ffcast", "ffcast"
    end
    if does ~= "open" then return false end
    if down then return false end
    -- open by the mouse moved onto the button (F.HOVER): the click keeps it open, as one opened by that click, and it
    -- no longer shuts for the mouse leaving it
    if hovered == mine and owner:GetAttribute("open") == mine then
        hovered = nil
        return false
    end
    armed, held, picked, own = nil, nil, nil, nil
    local was = owner:GetAttribute("open")
]] .. SHUT .. [[
    if was ~= mine then
]] .. SHOW .. [[
    end
]] .. BIND .. [[
    return false
]]
-- A flyout's bar button dragged to another slot in a fight. His words (2026-11-22): "we need to fix not
-- being able to move flyouts in a fight. it's extremely annoying." In a fight the game lets no addon
-- code touch a bar button or a frame hung on one, so until now the flyout stayed behind until the
-- fight was over. Secure code may, when the game runs it: this runs on a drop on any bar button (READ
-- in the client's Blizzard_RestrictedAddOnEnvironment: OnReceiveDrag can be wrapped, a body before
-- that answers "message" lets the game place what is carried and then runs the body after; in it
-- GetActionInfo says what a slot holds). In a fight only: out of one the addon's own code follows.
-- The button dropped on: if it now holds the ability of a flyout whose own button no longer does,
-- the flyout, its grip and its keys go to this button, hung as they hung on the old one. A flyout
-- this button had, its ability carried off, has no button and no key (`adrift`) until its ability is
-- set down: by a click, which is what a swap leaves to do (CLICK_AFTER), or by the fight's end.
local DROP_BEFORE = [[
    setdown, setwhat = nil, nil
    return "message", "drop"
]]
-- the flyout `mine` hung on this button (`self`, `name`), with this button's keys
local HOME = [[
            on = mine
            if was then owner:SetAttribute("host-" .. was, nil) end
            owner:SetAttribute("host-" .. name, mine)
            owner:SetAttribute("hostof" .. mine, name)
            local grip, menu = owner:GetFrameRef("grip" .. mine), owner:GetFrameRef("menu" .. mine)
            grip:SetParent(self)
            grip:SetFrameLevel(self:GetFrameLevel() + owner:GetAttribute("gover"))
            grip:ClearAllPoints()
            grip:SetPoint(owner:GetAttribute("gp" .. mine), self, owner:GetAttribute("grp" .. mine),
                owner:GetAttribute("gx" .. mine), owner:GetAttribute("gy" .. mine))
            grip:Show()
            menu:ClearAllPoints()
            menu:SetPoint(owner:GetAttribute("mp" .. mine), self, owner:GetAttribute("mrp" .. mine),
                owner:GetAttribute("mx" .. mine), owner:GetAttribute("my" .. mine))
            -- its keys are this button's. Under a modifier of one of them the picks are listed too, as
            -- the addon's own code lists them.
            local keys = owner:GetAttribute("bkeys-" .. name) or 0
            local picks = owner:GetAttribute("pkeys" .. mine) or 0
            for i = 1, keys do
                local mod = strmatch(owner:GetAttribute("bkey-" .. name .. "_" .. i), "^(.*%-).")
                for p = 1, mod and picks or 0 do
                    local base = owner:GetAttribute("pkey" .. mine .. "_" .. p)
                    if not strmatch(base, "%-") then
                        local under, have = mod .. base, nil
                        for q = 1, owner:GetAttribute("pkeys" .. mine) do
                            if owner:GetAttribute("pkey" .. mine .. "_" .. q) == under then have = true end
                        end
                        if not have then
                            local last = owner:GetAttribute("pkeys" .. mine) + 1
                            owner:SetAttribute("pkey" .. mine .. "_" .. last, under)
                            owner:SetAttribute("pentry" .. mine .. "_" .. last,
                                owner:GetAttribute("pentry" .. mine .. "_" .. p))
                            owner:SetAttribute("pspot" .. mine .. "_" .. last,
                                owner:GetAttribute("pspot" .. mine .. "_" .. p))
                            owner:SetAttribute("pkeys" .. mine, last)
                        end
                    end
                end
            end
            -- a key that is one of the flyout's picks while open says so in its click's name
            for i = 1, keys do
                local key, how = owner:GetAttribute("bkey-" .. name .. "_" .. i), "LeftButton"
                for p = 1, owner:GetAttribute("pkeys" .. mine) or 0 do
                    if owner:GetAttribute("pkey" .. mine .. "_" .. p) == key then how = "own" .. i end
                end
                owner:SetAttribute("okey" .. mine .. "_" .. i, key)
                owner:SetAttribute("obtn" .. mine .. "_" .. i, how)
            end
            owner:SetAttribute("okeys" .. mine, keys)
]]
local DROP_AFTER = [[
    if not PlayerInCombat() then return end
    lifted = nil
    local name = self:GetName()
    local slot = owner:GetAttribute("slot-" .. name)
    local kind, id
    if slot then kind, id = GetActionInfo(slot) end
    local mine = kind and id and owner:GetAttribute("main-" .. kind .. ":" .. tostring(id))
    local had = owner:GetAttribute("host-" .. name)
    if mine == had then return end
    local off, on
    if had then
        off = had
        owner:SetAttribute("host-" .. name, nil)
        owner:SetAttribute("hostof" .. had, nil)
        owner:SetAttribute("okeys" .. had, 0)
        owner:GetFrameRef("grip" .. had):Hide()
        owner:SetAttribute("adrift", true)
    end
    if mine then
        local was = owner:GetAttribute("hostof" .. mine)
        -- a second one of the ability set down while the first is still on its button: the flyout stays
        local still
        if was then
            local at = owner:GetAttribute("slot-" .. was)
            local k, i
            if at then k, i = GetActionInfo(at) end
            still = k == kind and i == id
        end
        if not still then
]] .. HOME .. [[
        end
    end
    if not (off or on) then return end
    armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. BIND .. [[
    owner:CallMethod("Rehomed", on or 0, name, off or 0)
]]
-- After a click on a button with no flyout, in a fight, while a flyout has no button (HOST_WRAP sent
-- what the button held as `message`). If the click changed what the button holds to the ability of a
-- flyout that has no button, it was that ability set down from the cursor: the flyout hangs here. A
-- click that only cast changes nothing, and a flyout that is on its button is never taken off it.
local CLICK_AFTER = [[
    -- a click handed on to cast what the button shows (HOST_WRAP): nothing was set down, nothing to look at
    if message == "ffcast" then return end
    if not PlayerInCombat() then return end
    local name = self:GetName()
    if owner:GetAttribute("host-" .. name) then return end
    local slot = owner:GetAttribute("slot-" .. name)
    local kind, id
    if slot then kind, id = GetActionInfo(slot) end
    if tostring(kind) .. ":" .. tostring(id) == message then return end
    local mine = kind and id and owner:GetAttribute("main-" .. kind .. ":" .. tostring(id))
    if not mine or owner:GetAttribute("hostof" .. mine) then return end
    local on, was
]] .. HOME .. [[
    armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. BIND .. [[
    owner:CallMethod("Rehomed", on, name, 0)
]]
-- A flyout's bar button lifted off its slot in a fight. Out of one the addon's own code sees the lift, and the
-- flyout is on no button while its ability is carried: no arrow, no icon of its own and no key on the slot left
-- empty (F.Follow). In a fight that code may not touch a button, so the flyout stood on the empty slot as if
-- nothing had been lifted, its own icon drawn there still and a click on the slot opening it, until its ability
-- was set down or the fight was over. His words (2026-12-03): "you need to do everything you can to make all
-- in-combat behavior match the out of combat behavior identically. still have many oddities."
-- This runs after the game's own drag off any bar button, as DROP_AFTER runs after its drop: a flyout whose
-- button no longer holds its ability comes off the button at once and waits (`adrift`) for the ability to be set
-- down, by a drop (DROP_AFTER) or by a click (CLICK_AFTER). With the bars locked and no key for it held the game
-- lifts nothing, the button holds its ability still, and nothing is done.
F.HOST_LIFT = [[
    if not PlayerInCombat() then return end
    local name = self:GetName()
    local had = owner:GetAttribute("host-" .. name)
    if not had then return end
    local slot = owner:GetAttribute("slot-" .. name)
    local kind, id
    if slot then kind, id = GetActionInfo(slot) end
    if kind and id and owner:GetAttribute("main-" .. kind .. ":" .. tostring(id)) == had then return end
    owner:SetAttribute("host-" .. name, nil)
    owner:SetAttribute("hostof" .. had, nil)
    owner:SetAttribute("okeys" .. had, 0)
    owner:GetFrameRef("grip" .. had):Hide()
    owner:SetAttribute("adrift", true)
    armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. BIND .. [[
    owner:CallMethod("Rehomed", 0, name, had)
]]
-- A press of the mouse anywhere off an open flyout shuts it, with the setting on. A player's ask (issue 2):
-- "option to close an open flyout by clicking anywhere else on screen, including other action bar buttons", and
-- asked for by many. As the game's own menus shut (Blizzard_Menu, MenuManagerMixin:HandleGlobalMouseEvent): the
-- left or the right button, pressed with the mouse not over the menu. This is the root's own snippet for it:
-- run by addon code out of a fight, at the game's word of a press, and in a fight by the button that the two
-- mouse buttons click for a press on the world (F.AwayWrap tells of both). The flyout's own icons, its arrow
-- and its bar button are left alone: a press there is theirs. A press on a bar button shuts the flyout from
-- that button's own click (HOST_WRAP): a flyout's own button and another flyout's button did so already, and a
-- button with no flyout does with the setting on.
-- What was tried first, a frame over everything that was to hear a press and hand it on, and his words on it
-- (2026-12-05): holding the right button "the shut eats the camera motion. have to right click and move again";
-- a click on another flyout's button "first shuts, but second doesnt open. requires an extra click"; on its own
-- button it "does NOT shut when clicked again"; a click on an enemy "closes the flyout but doesn't target the
-- mob until i click again". With nothing shutting on a press on the world in a fight: "we literally had this
-- in-combat flyout close working not even 2 hours ago". And with a button of the addon's under every frame in
-- a fight, taking the press: "in combat, while flyout open, can't hover mobs. it doesn't recognize them".
F.AWAY = [[
    local owner = self
    local shown = owner:GetAttribute("open")
    if not shown or owner:GetAttribute("binding") or not owner:GetAttribute("away" .. shown) then
        -- no flyout to shut, or none that a press elsewhere shuts: the two mouse buttons are not kept for one
        local away = owner:GetFrameRef("away")
        if away then away:ClearBindings() end
        return
    end
    if owner:GetFrameRef("menu" .. shown):IsUnderMouse(true) then return end
    -- the grip that turns it, under the mouse or held (UI/Turn.lua tells of it)
    if owner:GetAttribute("turngrip") then return end
    local grip = owner:GetFrameRef("grip" .. shown)
    if grip:IsUnderMouse(true) then return end
    local host = owner:GetAttribute("hostof" .. shown) and grip:GetParent()
    if host and host:IsUnderMouse(true) then return end
    armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. BIND
-- The mouse moved onto one of the frames set round it (F.AROUND): it is free, with no button of it held on the world.
-- The frames are put away, and with a flyout still open in a fight the two mouse buttons are the addon's from
-- here on. The root's own snippet, run from each frame's code for the mouse coming onto it.
F.SENSED = [[
    local owner = self
    for i = 1, owner:GetAttribute("sensors") or 0 do owner:GetFrameRef("sense" .. i):Hide() end
    local spot = owner:GetFrameRef("spot")
    if spot then spot:Hide() end
    local open = owner:GetAttribute("open")
    if open and owner:GetAttribute("away" .. open) and not owner:GetAttribute("binding") and PlayerInCombat() then
        local away = owner:GetFrameRef("away")
        away:SetBindingClick(true, "BUTTON1", away:GetName(), "LeftButton")
        away:SetBindingClick(true, "BUTTON2", away:GetName(), "RightButton")
        owner:CallMethod("Sensed")
    end
]]
-- An open flyout left alone closes by itself, after the time the root holds ("autoclose", F.CloseAfter).
-- Players' asks (2026-11-24): "a timeout function that automatically closes the flyout if no spell is selected
-- after a couple of seconds. Maybe a setting to customize how long it should stay open before closing itself?";
-- (2026-12-07): "I would love to have a feature that lets you have the flyout menu close automatically a couple
-- seconds after it opens (lets say you can set the amount of seconds it takes for it to close automatically if
-- the spell inside the flyout has not been pressed.)", by then "another super common ask frmo like 5 sep ppl".
-- First built on the game's auto-hide for a frame (2026-11-24) and taken out the same day: that counts only once
-- the mouse has been on the frame and left it, so a flyout opened by its key with the mouse still never closed.
-- Secure code has no clock. What it has is the game's pass over its state drivers, a fifth of a second apart
-- (SecureStateDriver.lua): a frame of the addon's watched for a unit is given an attribute at every pass, changed
-- or not, and its code for that runs this, the root's own snippet. So the time is counted in passes, in halves:
-- the root holds twice the number of passes that make up the time. The game also makes a pass at once when a
-- modifier key is pressed or let go, and that one counts for half (it comes anywhere inside a fifth of a second).
-- Passes the game makes at once for other things (a change of target, of form, of the group) count as whole
-- ones: each such can bring the close up to a fifth of a second early.
-- The time waits while the mouse is on the flyout, its arrow, its bar button or the grip that turns it (or a turn is
-- under way), and while the key that opened it
-- is held down. With no flyout open, or none timed, the passes are no longer asked for.
-- One opened by the mouse moved onto its button (F.HOVER) has the shorter time of that setting ("hoverclose").
F.BEAT = [[
    local owner = self
    local open = owner:GetAttribute("open")
    local limit = open and owner:GetAttribute("autoclose" .. open)
    local soon = open and hovered == open and owner:GetAttribute("hoverclose")
    if soon and (not limit or soon < limit) then limit = soon end
    if not open or not limit or owner:GetAttribute("binding") then
        beats = nil
        if UnregisterUnitWatch then UnregisterUnitWatch(owner:GetFrameRef("beat")) end
        return
    end
    local grip = owner:GetFrameRef("grip" .. open)
    local host = owner:GetAttribute("hostof" .. open) and grip:GetParent()
    -- (and while the mouse is on the grip that turns it, or it is being turned: UI/Turn.lua)
    if held == open or owner:GetFrameRef("menu" .. open):IsUnderMouse(true) or grip:IsUnderMouse(true)
        or (host and host:IsUnderMouse(true)) or owner:GetAttribute("turngrip") then
        beats = 0
        return
    end
    local mods = (IsShiftKeyDown() and 1 or 0) + (IsControlKeyDown() and 2 or 0) + (IsAltKeyDown() and 4 or 0)
    beats = (beats or 0) + ((beatMods == nil or mods == beatMods) and 2 or 1)
    beatMods = mods
    if beats >= limit then
        beats = nil
        if UnregisterUnitWatch then UnregisterUnitWatch(owner:GetFrameRef("beat")) end
        owner:CallMethod("Timed")
        armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. BIND .. [[
    end
]]
-- the shut and the keys bound afresh, for the secure code of other files (Core/Order.lua)
F.SHUT, F.BIND = SHUT, BIND
-- With "Open a flyout on mouseover" on, the mouse moved onto a flyout's bar button or its arrow opens the flyout, as
-- a click there does, and shuts any other that is open. A player's ask (issue 2): "a nice to have would be to have
-- the option to open the flyout on mouseover as well."
-- Opened so (`hovered`), it shuts once the mouse has been off it, its arrow and its button for the setting's short
-- time (F.BEAT, "hoverclose"): passing over a bar leaves no flyout open over the buttons beyond it. A click on its
-- button or its arrow keeps it open, as one opened by that click (HOST_WRAP, OPENER_WRAP).
-- The game runs this for a movement of the mouse onto the frame, never for a frame shown or moved under a mouse at
-- rest (SecureHandlers.lua, Wrapped_OnEnter). Not in the game's Quick Keybind Mode, where the addon's own code
-- opens the flyout under the mouse (HostEntered), and not with something carried (known out of a fight only), whose
-- drop on the button is the bar's.
F.HOVER = [[
    if not owner:GetAttribute("hover") or owner:GetAttribute("binding") or owner:GetAttribute("carrying") then
        return
    end
    local mine = self:GetAttribute("ffindex") or owner:GetAttribute("host-" .. self:GetName())
    -- the flyout's own word on it, else the one for every flyout (F.SetsLay)
    if not mine or owner:GetAttribute("open") == mine or not owner:GetAttribute("hover" .. mine) then return end
    armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. [[
    hovered = mine
]] .. SHOW .. BIND
-- Action Bar 1 turned to another page: a druid's form, a stance, stealth, the bar's page arrows. His
-- words (2026-11-23): "ours is not working on druid forms... i make the flyout then click it and it takes
-- me out of form (casting the first ability immediately) instead of opening the flyout, and then i go back
-- into form and it's not even a flyout at all anymore"; "the flyouts on the same bar out of form have a
-- delay on showing the flyout symbol, and in fact even acting as a flyout"; "cant be having delays like
-- that". Seen on his druid (/ffdev forms): every shift left a button of the bar wrong for 0.4 to 0.9 s,
-- until the addon's once-a-second pass came round; in a fight nothing followed at all. The game turns
-- the bar by setting its "actionpage" (its ActionBarController, in a fight too). A wrap of the bar's own
-- OnAttributeChanged never ran: the game runs a wrapped body only for a frame that is protected itself
-- (SecureHandler_Other_Execute asks GetFrameHandle(frame, true), which only an explicitly protected
-- frame answers), and the bar is protected only through its buttons. So a state driver of the addon's own
-- (F.PageWrap), on the conditions the game turns the bar by, runs this as the root's own snippet. The page
-- is worked out by the game's own rule (ActionBarController_UpdateAll), from what secure code may ask in a
-- fight too, not read off the bar, which secure code may read only while the bar counts as protected. On
-- each button of the bar, the flyout of what it stands for now
-- (`page-<slot>`, written by Apply for every page, those out of view as much as the one in view) is hung
-- as a drop in a fight hangs one (HOME). The one there before is taken off, and kept for its page.
F.PAGE = [[
    local owner = self
    if not owner:GetAttribute("paging") then return end
    local page
    if HasVehicleActionBar() then
        page = GetVehicleBarIndex()
    elseif HasOverrideActionBar() then
        page = GetOverrideBarIndex()
    elseif HasTempShapeshiftActionBar() then
        page = GetTempShapeshiftBarIndex()
    elseif HasBonusActionBar() and GetActionBarPage() == 1 then
        page = GetBonusBarIndex()
    else
        page = GetActionBarPage()
    end
    page = tonumber(page)
    if not page then return end
    local changed, shut
    for i = 1, owner:GetAttribute("mainbuttons") or 0 do
        local button = owner:GetFrameRef("mainbutton" .. i)
        local name = button and not button:GetAttribute("action") and button:GetName()
        local slot = (page - 1) * 12 + i
        local left = name and owner:GetAttribute("slot-" .. name)
        if name and slot ~= left then
            owner:SetAttribute("slot-" .. name, slot)
            local kind, id = GetActionInfo(slot)
            local now
            if kind and id then now = kind .. ":" .. tostring(id) end
            local mine = owner:GetAttribute("page-" .. slot)
            local away = mine and owner:GetAttribute("hostof" .. mine)
            -- hung on another button since (a drop in a fight): it stays there
            if away and away ~= name then mine = nil end
            local had = owner:GetAttribute("host-" .. name)
            local lead = had and owner:GetAttribute("lead" .. had)
            -- off: one kept to a slot of the bar's pages (pslot), the page shows another; any other, the
            -- button no longer holds its ability
            if had and had ~= mine and (owner:GetAttribute("pslot" .. had) or (lead and lead ~= now)) then
                owner:SetAttribute("host-" .. name, nil)
                owner:SetAttribute("hostof" .. had, nil)
                owner:SetAttribute("okeys" .. had, 0)
                owner:GetFrameRef("grip" .. had):Hide()
                -- (none is noted for one hung at a turn at which the game gave no number for its slot: of a
                -- mount, a battle pet or an equipment set there it tells secure code the kind alone)
                if lead and owner:GetAttribute("main-" .. lead) == had then
                    owner:SetAttribute("main-" .. lead, nil)
                end
                -- kept for the page it was on, to come back with it
                if left and not owner:GetAttribute("page-" .. left) then owner:SetAttribute("page-" .. left, had) end
                if owner:GetAttribute("open") == had then shut = true end
                changed = true
            end
            if mine and owner:GetAttribute("host-" .. name) ~= mine then
                local self, was, on = button, nil, nil
]] .. HOME .. [[
                if now then
                    owner:SetAttribute("main-" .. now, mine)
                    owner:SetAttribute("lead" .. mine, now)
                end
                changed = true
            end
        end
    end
    if not changed then return end
    if shut then
        armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. [[
    end
]] .. BIND .. [[
    owner:CallMethod("Paged")
]]

-- An icon moved to another spot of its flyout in a fight (asked which move he meant by the words above,
-- he named this one too). Out of a fight the addon's own code moves it, sliding the others out of its
-- way; in a fight that code may not touch an icon. This may: an icon's drag is wrapped, and a drop on
-- one. In a fight the drag puts the icon's ability on the cursor (the game then runs a drop on what it
-- is let go over) and takes the icon off its flyout at once, as a drag out does out of a fight. His
-- words (2026-11-23): "if i drag an ability out of a flyout mid combat, it does let me do so now
-- thankfully, but it doesn't actually disappear from the flyout itself. even worse, it NEVER does unless
-- i repeat it out of combat. ... i want it in real time anyway". The icons after it move up a spot, the
-- keys of the spot left empty are let go, and the strip is one icon shorter; the icon, hidden, waits on
-- that empty spot. Let go over an icon of the same flyout, it goes back in on that icon's spot (LAND);
-- let go anywhere else, the game does with what is on the cursor what it does with any ability. A
-- flyout left with no icon, or with only its button's own ability, is no flyout any more, as out of a
-- fight: its button is its own again. Not for a flyout that fills itself, nor one whose icons stand
-- around its button; and with the bars locked, only with the game's key for picking an ability up.
-- The keys a spot gets are known beforehand for every spot (from Rebind), and the list of a flyout's
-- pick keys holds those of its spots in use only (KEYS_OF).
-- Moves the icon `mover` of flyout `f` from spot `from` to spot `to`; those between move one spot over.
local SLIDE = [[
    do
        local menu = owner:GetFrameRef("menu" .. f)
        local step, at = from < to and 1 or -1, from
        while at ~= to do
            -- the icon on the next spot takes this one, and the moved icon the next
            local past = at + step
            local a, b = f .. "_" .. at, f .. "_" .. past
            local other = owner:GetFrameRef(owner:GetAttribute("at" .. b))
            other:ClearAllPoints()
            other:SetPoint(owner:GetAttribute("sp" .. a), menu, owner:GetAttribute("srp" .. a),
                owner:GetAttribute("sx" .. a), owner:GetAttribute("sy" .. a))
            other:SetAttribute("ffspot", at)
            owner:SetAttribute("at" .. a, other:GetName())
            mover:ClearAllPoints()
            mover:SetPoint(owner:GetAttribute("sp" .. b), menu, owner:GetAttribute("srp" .. b),
                owner:GetAttribute("sx" .. b), owner:GetAttribute("sy" .. b))
            mover:SetAttribute("ffspot", past)
            owner:SetAttribute("at" .. b, mover:GetName())
            at = past
        end
    end
]]
-- the strip of flyout `f`, `by` icons longer (or shorter)
local GROW = [[
    do
        local long, grows = owner:GetAttribute("mlong" .. f), owner:GetAttribute("mstep" .. f)
        if long and grows then
            long = long + grows * by
            local strip = owner:GetFrameRef("menu" .. f)
            if owner:GetAttribute("mup" .. f) then strip:SetHeight(long) else strip:SetWidth(long) end
            owner:SetAttribute("mlong" .. f, long)
        end
    end
]]
-- The pick keys of flyout `f`, written afresh from what stands on its spots now, as Rebind writes them:
-- for each spot in use, the key and the pad button of the icon on it, its own where it has one (ffkey,
-- ffpad: they go wherever the icon goes) and else the spot's (xkey, xpad); then each of those under each
-- modifier of the flyout's own keys. An opener key that is one of them is marked so (obtn "own<i>").
local KEYS_OF = [[
    do
        local listed, count, seen = 0, owner:GetAttribute("count" .. f) or 0, ";"
        for spot = 1, count do
            local name = owner:GetAttribute("at" .. f .. "_" .. spot)
            local icon = name and owner:GetFrameRef(name)
            local key = icon and icon:GetAttribute("ffkey") or owner:GetAttribute("xkey" .. f .. "_" .. spot)
            local pad = icon and icon:GetAttribute("ffpad") or owner:GetAttribute("xpad" .. f .. "_" .. spot)
            for j = 1, 2 do
                local one = key
                if j == 2 then one = pad end
                if one and not strfind(seen, ";" .. one .. ";", 1, true) then
                    seen = seen .. one .. ";"
                    listed = listed + 1
                    owner:SetAttribute("pkey" .. f .. "_" .. listed, one)
                    owner:SetAttribute("pentry" .. f .. "_" .. listed, name)
                    owner:SetAttribute("pspot" .. f .. "_" .. listed, spot)
                end
            end
        end
        local plain = listed
        for m = 1, owner:GetAttribute("mods" .. f) or 0 do
            local mod = owner:GetAttribute("mod" .. f .. "_" .. m)
            for k = 1, plain do
                local base = owner:GetAttribute("pkey" .. f .. "_" .. k)
                local under = mod .. base
                if not strfind(base, "-", 1, true) and not strfind(seen, ";" .. under .. ";", 1, true) then
                    seen = seen .. under .. ";"
                    listed = listed + 1
                    owner:SetAttribute("pkey" .. f .. "_" .. listed, under)
                    owner:SetAttribute("pentry" .. f .. "_" .. listed, owner:GetAttribute("pentry" .. f .. "_" .. k))
                    owner:SetAttribute("pspot" .. f .. "_" .. listed, owner:GetAttribute("pspot" .. f .. "_" .. k))
                end
            end
        end
        for k = listed + 1, owner:GetAttribute("pkeys" .. f) or 0 do
            owner:SetAttribute("pkey" .. f .. "_" .. k, nil)
            owner:SetAttribute("pentry" .. f .. "_" .. k, nil)
            owner:SetAttribute("pspot" .. f .. "_" .. k, nil)
        end
        owner:SetAttribute("pkeys" .. f, listed)
        for i = 1, owner:GetAttribute("okeys" .. f) or 0 do
            local key = owner:GetAttribute("okey" .. f .. "_" .. i)
            if key and strfind(seen, ";" .. key .. ";", 1, true) then
                owner:SetAttribute("obtn" .. f .. "_" .. i, "own" .. i)
            else
                owner:SetAttribute("obtn" .. f .. "_" .. i, "LeftButton")
            end
        end
    end
]]
local LIFT = [[
    if not PlayerInCombat() then return end
    lifted, liftedAt = nil, nil
    local f = self:GetAttribute("fffly")
    if not f or owner:GetAttribute("still" .. f) then return false end
    if owner:GetAttribute("barslocked") and not IsModifiedClick("PICKUPACTION") then return false end
    local kind = self:GetAttribute("type")
    local what = kind and self:GetAttribute(kind)
    if not what then return false end
    local mover, from, count = self, self:GetAttribute("ffspot"), owner:GetAttribute("count" .. f) or 0
    if from and from <= count then
        local to = count
]] .. SLIDE .. [[
        self:Hide()
        count = count - 1
        owner:SetAttribute("count" .. f, count)
        owner:SetAttribute("room" .. f, (owner:GetAttribute("room" .. f) or 0) + 1)
        local mark = self:GetAttribute("ffmark")
        local has = owner:GetAttribute("holds" .. f) or ";"
        local a, b
        if mark then a, b = strfind(has, ";" .. mark .. ";", 1, true) end
        if a then owner:SetAttribute("holds" .. f, strsub(has, 1, a) .. strsub(has, b + 1)) end
]] .. KEYS_OF .. [[
        local by = -1
]] .. GROW .. [[
        -- none left, or only the button's own ability: the button is its own again
        local first = count >= 1 and owner:GetFrameRef(owner:GetAttribute("at" .. f .. "_1"))
        local lead = first and first:GetAttribute("ffmark")
        local gone = count == 0 or (count == 1 and lead ~= nil and owner:GetAttribute("main-" .. lead) == f)
        if gone then
            local host = owner:GetAttribute("hostof" .. f)
            if host then owner:SetAttribute("host-" .. host, nil) end
            owner:SetAttribute("hostof" .. f, nil)
            owner:SetAttribute("okeys" .. f, 0)
            if lead then owner:SetAttribute("main-" .. lead, nil) end
            owner:GetFrameRef("grip" .. f):Hide()
            if owner:GetAttribute("open") == f then
]] .. SHUT .. [[
            end
        end
]] .. BIND .. [[
        owner:CallMethod("Lifted", f, from, gone or nil)
        -- the place it left, for a trade of places with the icon it is let go on (LAND)
        liftedAt = from
    end
    lifted = self:GetName()
    -- a toy onto the cursor as an item by its number, which the game picks up from the Toy Box
    if kind == "toy" then return "item", what end
    return kind, what
]]
-- An ability added to a flyout in a fight. His words (2026-11-23): "flyout swaps in combat work. but i
-- cant add to a flyout in combat still." Addon code may not touch an icon in a fight; this may. Every
-- flyout has its twelve icons made and each spot's place told beforehand (Lay), and the keys an added
-- icon would get (Rebind). What is carried is dropped on the flyout's arrow, where the plus stands in a
-- fight: the next free icon is given the ability, shown on its spot, the strip made one icon longer, and
-- its keys bound. The addon is then told (Added), to save it and draw it. Refused, with a word in red:
-- one the flyout holds already, a full flyout, and a flyout that fills itself or whose icons stand around
-- its button.
-- What a drop in a fight carries, for ADD and SWAP below (`f`: the flyout): `id` (a spell's or an
-- item's, or a macro's place in the list), `casts` (what an icon is given to cast it), `mark` (its name
-- in holds<f>), whom the game's Mouseover Cast sends it to, and `has` (what the flyout holds). One the
-- flyout holds already is refused here.
local CARRIED = [[
    lifted = nil
    if not f then return end
    local id, casts, base, how = value, value, nil, kind
    if kind == "spell" then
        local _, spell, under = ...
        id, casts, base = spell, spell, under
    elseif kind == "item" then
        casts = "item:" .. tostring(value)
        -- a toy of the player's own, used as the Toy Box uses it (told beforehand: those in the flyouts
        -- and on the bars)
        if owner:GetAttribute("toy" .. tostring(value)) then how, casts = "toy", value end
    elseif kind == "mount" or kind == "battlepet" or kind == "equipmentset" or kind == "outfit" then
        -- its name and what casts it are the addon's own code to look up, out of a fight
        owner:CallMethod("Refused", "mount")
        return
    elseif kind ~= "macro" then
        return
    end
    -- a number, or it is nothing a flyout takes
    if not id or tonumber(id) ~= id then return end
    local mark = kind .. ":" .. id
    -- dropped on the icon that holds it: nothing to do but let go of it
    if self:GetAttribute("ffmark") == mark then return "clear" end
    local help, harm
    if kind == "spell" then
        help, harm = IsSpellHelpful(id), IsSpellHarmful(id)
        if not help and not harm then help, harm = true, true end
    elseif kind == "item" then
        help, harm = IsHelpfulItem(id), IsHarmfulItem(id)
    end
    local has = owner:GetAttribute("holds" .. f) or ";"
    if strfind(has, ";" .. mark .. ";", 1, true) or (base and strfind(has, ";spell:" .. base .. ";", 1, true)) then
        owner:CallMethod("Refused", "twice")
        return
    end
]]
-- `to`: the place it takes, as out of a fight. Let go on the plus it goes in by the button, the others moving
-- out a place (there the flyout opens with its free place by the button, UI/Move.lua); let go on the rim of an
-- icon, on that side of the icon (LAND).
local ADD = CARRIED .. [[
    if owner:GetAttribute("still" .. f) then
        owner:CallMethod("Refused", owner:GetAttribute("auto" .. f) and "auto" or "fight")
        return
    end
    local room, n = owner:GetAttribute("room" .. f) or 0, (owner:GetAttribute("count" .. f) or 0) + 1
    local name = owner:GetAttribute("at" .. f .. "_" .. n)
    local icon = name and owner:GetFrameRef(name)
    if room < 1 or not icon then
        owner:CallMethod("Refused", "full")
        return
    end
    -- an icon taken off and added again keeps its own key; one given another ability has none
    if icon:GetAttribute("ffmark") ~= mark then
        icon:SetAttribute("ffkey", nil)
        icon:SetAttribute("ffpad", nil)
    end
    icon:SetAttribute("type", how)
    icon:SetAttribute("spell", nil)
    icon:SetAttribute("item", nil)
    icon:SetAttribute("macro", nil)
    icon:SetAttribute("toy", nil)
    icon:SetAttribute("macrotext", nil)
    icon:SetAttribute("outfit-index", nil)
    icon:SetAttribute("action", nil)
    icon:SetAttribute(how, casts)
    icon:SetAttribute("ffmark", mark)
    icon:SetAttribute("fhelp", help or nil)
    icon:SetAttribute("fharm", harm or nil)
    owner:SetAttribute("count" .. f, n)
    owner:SetAttribute("room" .. f, room - 1)
    owner:SetAttribute("holds" .. f, has .. mark .. ";")
    -- onto the place asked for (`to`): the icons from there on move out a place
    if to and to >= 1 and to < n then
        local mover, from = icon, n
]] .. SLIDE .. [[
    else
        to = n
    end
]] .. KEYS_OF .. [[
    icon:Show()
]] .. BIND .. [[
    owner:CallMethod("Added", f, n, kind, id, to, part)
    -- the strip, one icon longer
    local by = 1
]] .. GROW .. [[
    return "clear"
]]
-- An ability dropped on an icon takes that icon's place, as one dropped on a bar slot takes the slot:
-- his words (2026-11-23): "flyouts not allowing me to drop and replace spells like how we can on normal
-- action bar slots." The icon (`self`) casts what was dropped from then on, on its spot and with its
-- keys, and what it held goes onto the cursor in its stead. The addon is told (Swapped), to save and
-- draw it. Not in a flyout that fills itself.
local SWAP = CARRIED .. [[
    if owner:GetAttribute("auto" .. f) then
        owner:CallMethod("Refused", "auto")
        return
    end
    local was, gone = self:GetAttribute("type"), self:GetAttribute("ffmark")
    local back = was and self:GetAttribute(was)
    if not back then return end
    if gone then
        local from, to = strfind(has, ";" .. gone .. ";", 1, true)
        if from then has = strsub(has, 1, from) .. strsub(has, to + 1) end
    end
    self:SetAttribute("type", how)
    self:SetAttribute("spell", nil)
    self:SetAttribute("item", nil)
    self:SetAttribute("macro", nil)
    self:SetAttribute("toy", nil)
    self:SetAttribute("macrotext", nil)
    self:SetAttribute("outfit-index", nil)
    self:SetAttribute("action", nil)
    self:SetAttribute(how, casts)
    self:SetAttribute("ffmark", mark)
    self:SetAttribute("fhelp", help or nil)
    self:SetAttribute("fharm", harm or nil)
    owner:SetAttribute("holds" .. f, has .. mark .. ";")
    -- set down by a press that became a drag (LIFT): what the icon held is on the cursor at the release
    if pressed then setwhat = gone end
    owner:CallMethod("Swapped", self:GetName(), kind, id, part)
    -- a toy comes onto the cursor as an item by its number, which the game picks up from the Toy Box
    if was == "toy" then return "clear", "item", back end
    return "clear", was, back
]]
-- A drop on an icon in a fight, by where on the icon it is let go, as out of a fight (UI/Move.lua: AimMove for an
-- icon of the flyout's own, Aim for anything else). On the middle half of the icon, which out of a fight is the
-- icon lit: the icon lifted off this flyout trades places with it, and anything else on the cursor (from the
-- spellbook, the bags, a bar or another flyout) takes its place, the old one coming onto the cursor. On the rim
-- at either end, which out of a fight is between two icons: it goes in on that side of the icon, the others
-- moving out a place. A flyout with no room takes what comes from elsewhere in an icon's place wherever on the
-- icon it is let go, as out of a fight. An icon lifted earlier and let go elsewhere is told from what is carried
-- now by its ability.
-- It went in on the icon's own spot wherever it was let go, and anything from elsewhere always took the icon's
-- place: his words (2026-12-03), "you need to do everything you can to make all in-combat behavior match the out
-- of combat behavior identically."
-- `part`: how far along its place the cursor is, 0 at the end nearer the button and 1 at the far end, read off
-- the icon itself (a place is the icon and half the space to its neighbor at each end); none where the game
-- gives no reading, and then it does what it did before: in on the icon's spot, or in the icon's place.
-- In the space between two icons the mouse is on neither icon, and what was let go there in a fight fell through
-- the flyout: lost, where out of a fight it goes in between the two. An icon's reach now takes in half that
-- space at each end (Lay), so the nearer icon is run; the icon itself gives no reading there, and the side is
-- read off the strip instead, as so many places along it.
F.WHERE = ([[
    local part
    do
        local way = owner:GetAttribute("mway" .. f)
        local x, y = self:GetMousePosition()
        local onIcon = x and y
        if not onIcon then
            local strip = owner:GetFrameRef("menu" .. f)
            if strip then x, y = strip:GetMousePosition() end
        end
        if x and y and way then
            local along = y
            if way == "DOWN" then
                along = 1 - y
            elseif way == "RIGHT" then
                along = x
            elseif way == "LEFT" then
                along = 1 - x
            end
            if onIcon then
                part = (along * %s + %s) / %s
            else
                local long = owner:GetAttribute("mlong" .. f)
                if long then
                    local places = (along * long - %s) / %s
                    part = 1
                    if places < (self:GetAttribute("ffspot") or 1) - 0.5 then part = 0 end
                end
            end
        end
    end
    local middle = part ~= nil and abs(part - 0.5) < %s
]]):format(tostring(Art.ICON), tostring(Art.NEXT / 2), tostring(Art.ICON + Art.NEXT),
    tostring(Art.FIRST - Art.NEXT / 2), tostring(Art.ICON + Art.NEXT), tostring(F.INNER))
local LAND = [[
    if not (kind and PlayerInCombat()) then return end
    -- The release of a press that set down on this icon what was carried (LIFT, below): what that left on the
    -- cursor is not set down a second time.
    if setdown and not pressed then
        local here, what = setdown == self:GetName(), setwhat
        setdown, setwhat = nil, nil
        if here and what then
            local now = value
            if kind == "spell" then
                local _, spell = ...
                now = spell
            end
            if what == kind .. ":" .. tostring(now) then return false end
        end
    end
    local f = self:GetAttribute("fffly")
    local mover = lifted and owner:GetFrameRef(lifted)
    local left = liftedAt
    lifted, liftedAt = nil, nil
    local moving = mover and f and not mover:IsShown() and mover:GetAttribute("fffly") == f
        and (mover:GetAttribute("type") == kind or (kind == "item" and mover:GetAttribute("type") == "toy"))
    if moving then
        local what = mover:GetAttribute(kind)
        if kind == "spell" then
            local _, spell, under = ...
            moving = what == spell or what == under
        elseif kind == "item" then
            moving = mover:GetAttribute("ffmark") == "item:" .. tostring(value)
        else
            -- a macro's icon runs it by its name while no other macro has that name: no telling then
            moving = tonumber(what) ~= what or what == value
        end
    end
    if not f then return end
]] .. F.WHERE .. [[
    local spot = self:GetAttribute("ffspot")
    if not moving then
        -- on the rim, in a flyout with room whose icons stand in a line: in beside this icon
        local room = owner:GetAttribute("room" .. f) or 0
        if part and not middle and room >= 1 and not owner:GetAttribute("still" .. f) then
            local to = spot
            if part >= 0.5 then to = spot + 1 end
]] .. ADD .. [[
        end
]] .. SWAP .. [[
    end
    local from, to = mover:GetAttribute("ffspot"), spot
    -- on the rim at the far end: in after this icon
    if part and not middle and part >= 0.5 then to = spot + 1 end
]] .. SLIDE .. [[
    local n = (owner:GetAttribute("count" .. f) or 0) + 1
    -- On the middle: the two trade places. The lifted icon is on this icon's spot now and this icon one further
    -- out; this icon goes to the place the lifted one left.
    local back, home
    if middle and left and left >= 1 and left <= n and left ~= spot + 1 then
        back, home = spot + 1, left
        local mover, from, to = self, back, home
]] .. SLIDE .. [[
    end
    mover:Show()
    owner:SetAttribute("count" .. f, n)
    owner:SetAttribute("room" .. f, (owner:GetAttribute("room" .. f) or 1) - 1)
    local mark = mover:GetAttribute("ffmark")
    if mark then owner:SetAttribute("holds" .. f, (owner:GetAttribute("holds" .. f) or ";") .. mark .. ";") end
]] .. KEYS_OF .. [[
    local by = 1
]] .. GROW .. BIND .. [[
    owner:CallMethod("Landed", f, to, back, home, part)
    return "clear"
]]
-- A press on an icon with something carried, the mouse moved before it is let go. The game calls that a drag
-- begun on the icon, and LIFT took the icon off its flyout: what was carried was thrown away for it, and a flyout
-- of two was no flyout any more. Out of a fight such a press sets down what is carried, on the icon (UI/Move.lua,
-- M.Start; F.Dropped). The game tells this code what the cursor holds at a drag's start as it does at a drop
-- (Wrapped_Drag), so with the cursor full it does here what a drop on the icon does (LAND). The release that
-- follows is a drop on the same icon of what that left on the cursor, and is let be (`setdown`, `setwhat`).
LIFT = [[
    if kind and PlayerInCombat() then
        local pressed = true
        do
            local now = value
            if kind == "spell" then
                local _, spell = ...
                now = spell
            end
            setdown, setwhat = self:GetName(), kind .. ":" .. tostring(now)
        end
        owner:CallMethod("Pressed", self:GetName(), kind)
]] .. LAND .. [[
    end
]] .. LIFT
-- A pick key acts on its press and shuts on its release, unless the
-- flyout's key is still held. The mouse acts on its release, as on the
-- game's own flyouts: its press may be the start of a move, and a press
-- that cast (a wrapped button takes a mouse press for a key's) would cast
-- what is being dragged away. The two are told apart by the click's name:
-- pick keys click as "Key". The right button casts nothing: it takes the
-- icon off.
-- The game's Mouseover Cast, which its own bar buttons obey: with it on, and its key held where one is
-- set, a helpful ability goes to the friend under the mouse and a harmful one to the foe there; one
-- that is neither goes to whoever is there. The game's own code for this asks a bar button for its
-- slot, which an icon of ours has none of, so the icon is told its unit here, at each click.
local MOUSECAST = [[
    local unit
    if owner:GetAttribute("mousecast") and UnitExists("mouseover")
        and (owner:GetAttribute("mousefree") or IsModifiedClick("MOUSEOVERCAST")) then
        local help, harm = self:GetAttribute("fhelp"), self:GetAttribute("fharm")
        if (help and harm) or (help and PlayerCanAssist("mouseover")) or (harm and PlayerCanAttack("mouseover")) then
            unit = "mouseover"
        end
    end
    self:SetAttribute("unit", unit)
]]

-- A right-click casts as a left-click does, on the release, as on a bar button: the click goes on with its
-- button, so a macro's [button:2] runs. An icon comes off by a drag off the flyout, as off a bar.
-- A player's word (2026-11-24): "There are macros that will do one thing if you left click and another thing
-- if you right click. With your addon, right clicking removes the macro of the menu", with a macro of
-- "/use [button:1] 16; [button:2] 17". His answer: "I'll switch the default to just not have right click
-- remove since can just shift drag to remove like usual anyway."
local ENTRY_WRAP = [[
    if down then setdown, setwhat = nil, nil end
    -- out of a fight a mouse click with something carried sets it down on this icon, as on a bar slot,
    -- and casts nothing. In a fight this code is told nothing of the cursor at a click (HOST_WRAP): what is
    -- carried goes in by a drag let go on the icon.
    if button == "LeftButton" and owner:GetAttribute("carrying") and not PlayerInCombat() then return false end
    -- hovered in the game's Quick Keybind Mode, a mouse button other than the left and the right is the key
    -- being set for this icon (UI/Keys.lua) and casts nothing, as the game's own bar buttons cast nothing then
    if owner:GetAttribute("binding") and button ~= "LeftButton" and button ~= "RightButton" and button ~= "Key"
        and not PlayerInCombat() then
        return false
    end
]] .. MOUSECAST .. [[
    if button == "LeftButton" or button == "RightButton" then
        if down then
            self:SetAttribute("useOnKeyDown", false)
            armed = self:GetName()
            return false
        end
    elseif down then
        self:SetAttribute("useOnKeyDown", true)
        armed = self:GetName()
        return
    end
    if armed ~= self:GetName() then return false end
    armed = nil
    -- the icon picked last from its flyout, cast again by the flyout's key pressed twice where that is set
    local mine = self:GetAttribute("fffly")
    if mine then owner:SetAttribute("last" .. mine, self:GetName()) end
    -- With "Keep a flyout open after casting from it" on (the flyout's own word, else the one for every flyout:
    -- F.Keep), the cast goes and the flyout stays open with its keys; its key held and let go after it leaves it open
    -- too (no `picked`), and the time a flyout left open closes by itself counts from this cast (F.BEAT). Its keys are
    -- bound afresh as at a shut, so that its key pressed again, where that casts the one picked last, casts this one.
    if mine and owner:GetAttribute("keep" .. mine) then
        beats = 0
]] .. BIND .. [[
        return
    end
    if held then
        picked = true
        return
    end
]] .. SHUT .. BIND

local root, list, open
local units, used = {}, 0
local pending, moved, ready, paused, rekey
local quiet, idle, patient = 0, 0, 0
-- keys changed inside the quiet spell after our own binding: looked at when it ends
local late
local watchers = {}
-- each says when the bars are put away for a moment: no flyout looks for a button then
local stills = {}
-- bar buttons whose click we wrapped, and the ones with a flyout now
local wrapped, hosted, mains = {}, {}, {}
-- what the game last said of the pad being the input in use; nil: nothing yet
local padMode
-- a game command bound to a key and a pad button both, and whether one was sought
local witness, sought
-- our rows' keys in the game's key menu, as last bound
local menuKeys
local Labels
-- what is true of a flyout on this character's bars only
local run = setmetatable({}, { __mode = "k" })

local function Run(flyout)
    local state = run[flyout]
    if not state then
        state = {}
        run[flyout] = state
    end
    return state
end

-- this character's last way and scale per button, kept across logins
local function Laid()
    local record = P.Mine()
    if type(record.laid) ~= "table" then record.laid = {} end
    return record.laid
end

-- A listener's error is its own. It is reported, and it stops neither the lay it was told of nor the
-- listeners after it. (2026-11-22: a listener that broke at every lay cut each lay short and kept the
-- addon from finishing its start, so flyouts stayed on buttons their abilities had left.)
local function Tell(what, ...)
    for _, fn in ipairs(watchers) do xpcall(fn, geterrorhandler(), what, ...) end
end

-- fn(what, ...) as flyouts are built, laid out, opened and shut
function F.Watch(fn) watchers[#watchers + 1] = fn end

-- two entries are one thing; macros of one name are told apart by their text
local function Same(a, b)
    if a == nil or b == nil or a.kind ~= b.kind or a.id ~= b.id then return false end
    return a.kind ~= "macro" or Macros.Same(a, b)
end
-- an entry of its own for a flyout to keep
local function Copy(entry) return { kind = entry.kind, id = entry.id, text = entry.text } end

-- Whether taking entry i off leaves only the button's own ability, or nothing: the flyout is no flyout any more
-- then, and is removed. Judged by the icons it shows, as the secure code judges it in a fight. It was judged by
-- the whole, so an item the flyout leaves out (one the player has none of) kept it, on its button with the
-- button's own alone. His words (2026-11-30): "when i drag all things other than the original item off, it still
-- shows as flyout. it shouldnt.", "it just... shouldnt be a flyout anymore. just like it used to be."
function F.Ends(flyout, i)
    local shown = flyout.entries
    local entry = shown[i]
    if not entry or #shown > 2 then return false end
    if #shown == 1 then return true end
    local other = shown[1]
    if other == entry then other = shown[2] end
    return Same(other, flyout.main)
end

function F.Icon(entry)
    if entry.kind == "spell" then return (C_Spell.GetSpellTexture(entry.id)) end
    if entry.kind == "item" then return C_Item.GetItemIconByID(entry.id) end
    if Bars.Kinds[entry.kind] then return Bars.Kinds[entry.kind].Icon(entry.id) end
    local _, icon = GetMacroInfo(Macros.Ref(entry))
    return icon
end

-- the arrow points out when shut and back when open
local function Arrow(unit, art)
    unit.art = art or unit.art or "arrow"
    local turn = Art.TURN[unit.side or unit.way or "UP"].arrow
    if unit.menu:IsShown() then turn = (turn + 180) % 360 end
    unit.turn = turn
    -- as much larger as its button is now than when it was laid
    local grown = unit.grown or 1
    Art.Set(unit.arrow, Art.NAMES[unit.art], turn, ARROW_W * grown, ARROW_H * grown)
    -- the game draws it 2 closer while open. In a fight too: the arrow is a drawing, and no frame.
    local side, host = Art.SIDES[unit.side or unit.way or "UP"], unit.host
    if host then
        local out = (unit.menu:IsShown() and ARROW_OPEN or ARROW_OUT) * grown
        unit.arrow:ClearAllPoints()
        unit.arrow:SetPoint(side.to, host, side.to, side.x * out, side.y * out)
    end
end

-- A flyout's button changed size under its marks: the game grows a group of gamepad mode as it is
-- picked, and lets it shrink again. The dots or the arrow are sized again at once, not at the next
-- laying out. They are plain textures, so this is done in a fight too.
local function Remark(unit)
    local host, scale = unit.host, unit.opener:GetScale()
    if not host or not unit.flyout then return end
    local now = Bars.Size(host)
    unit.grown = (scale and scale > 0) and now / scale or 1
    -- written down when it has changed by a tenth or more since last written
    if math.abs(unit.grown - (unit.grownSaid or 1)) >= 0.1 then
        unit.grownSaid = unit.grown
        ns.Log(("marks: %s is now %.2f of the size it was laid at; its marks follow at once"):format(
            tostring(host:GetName()), unit.grown))
    end
    Art.LayDots(unit.dots, host, unit.radial, unit.grown)
    if not unit.dots.shown then Arrow(unit) end
end

-- An entry's own tooltip in `tip`, as a bar button holding it shows it; for its icon in a flyout, and for the
-- bar button that shows it as the last one used (F.ShowLast)
function F.FillTip(tip, entry)
    if entry.kind == "spell" then
        -- with its rank, as the spellbook and the bars show it
        tip:SetSpellByID(entry.id, false, true)
    elseif entry.kind == "item" and Bars.OwnToy(entry.id) and tip.SetToyByItemID then
        -- as the Toy Box and a bar button show a toy: what it does, not the item that teaches it
        tip:SetToyByItemID(entry.id)
    elseif entry.kind == "item" then
        tip:SetItemByID(entry.id)
    elseif Bars.Kinds[entry.kind] then
        Bars.Kinds[entry.kind].Tip(tip, entry.id)
    else
        -- as a bar button shows a macro: the spell or the item it stands for just now, else its name
        local ref = Macros.Ref(entry)
        local spell = GetMacroSpell and GetMacroSpell(ref)
        local link
        if not spell and GetMacroItem then link = select(2, GetMacroItem(ref)) end
        if spell and not (issecretvalue and issecretvalue(spell)) then
            tip:SetSpellByID(spell, false, true)
        elseif type(link) == "string" and not (issecretvalue and issecretvalue(link)) then
            tip:SetHyperlink(link)
        else
            tip:SetText(Macros.Name(entry) or tostring(entry.id))
        end
    end
end

local function EntryTip(self)
    local entry = self.entry
    if not entry then return end
    -- something carried onto an icon of the open flyout: the preview of adding it begins (UI/Move.lua)
    local move = ns.Move
    if move and GetCursorInfo() and move.EnterOpen(self) then return end
    -- none while an icon is moved, carried off its flyout or added: they covered the icons being aimed at
    -- (his recording, 2026-11-24)
    if move and (move.Moving() or move.Carried() or move.Preview()) then return end
    -- while keys are being set, a hover says how instead
    if ns.Keys and ns.Keys.Enter(self) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    F.FillTip(GameTooltip, entry)
    -- says so beforehand when the flyout would go with it; a hint, so not where hints are turned off. In a fight
    -- too: an icon is moved and taken off in one as out of one.
    if P.Hints() then
        local flyout = self.flyout
        local last = flyout and F.Ends(flyout, self.entryIndex)
        local how = TEXT.how
        local key = F.BarsLocked() and GetModifiedClick("PICKUPACTION")
        if key and key ~= "NONE" then how = TEXT.howHeld:format(key:sub(1, 1) .. key:sub(2):lower()) end
        GameTooltip:AddLine((last and TEXT.removeLast or TEXT.remove):format(how), 0.6, 0.6, 0.6, true)
    end
    GameTooltip:Show()
end

local function HideTip()
    GameTooltip:Hide()
    if ns.Keys then ns.Keys.Leave() end
end

-- the game's own setting, asked as its flyout asks it: locked bars want the pick up key held
function F.BarsLocked()
    if Settings and Settings.GetValue then
        local ok, locked = pcall(Settings.GetValue, "lockActionBars")
        if ok then return locked == true end
    end
    return C_CVar.GetCVar("lockActionBars") == "1"
end

-- How an icon casts what it holds, as the game's own buttons do: its type, the attribute that names what it
-- casts, and that. A toy of the player's own is used as the Toy Box uses it (the item calls take it for one
-- in the bags: the game's item tooltip, "Use: Adds this toy to your Toy Box."); a mount and a battle pet by
-- the slash command the game has for each; an outfit by the game's own action for one.
function F.Casting(entry)
    if entry.kind == "item" and Bars.OwnToy(entry.id) then return "toy", "toy", entry.id end
    if entry.kind == "item" then return "item", "item", "item:" .. entry.id end
    if entry.kind == "macro" then return "macro", "macro", Macros.Run(entry) end
    local own = Bars.Kinds[entry.kind]
    if own and own.Casting then return own.Casting(entry.id) end
    if own then return "macro", "macrotext", own.Macro(entry.id) end
    if entry.kind == "spell" then
        -- A mount's spell is cast as the mount journal's mounts are, by its name. Cast by its number, a press did
        -- nothing and the game said nothing, where /cast and the mount on a bar button were each answered by the game.
        -- On Forever (2026-12-10, Cerulean Prideclaw 1309208 in his priest's flyout, before riding was learned),
        -- his words: "no error message at all" from the flyout; "#1. yes. #2 yes." for /cast and a bar button.
        local mount = Bars.MountOfSpell(entry.id)
        if mount then return "macro", "macrotext", Bars.Kinds.mount.Macro(mount) end
        return "spell", "spell", F.CastsSpell(entry.id)
    end
    return entry.kind, entry.kind, entry.id
end
-- The number a spell is cast by. A spell that is another's form now, the game's word for its base being that other
-- spell, in the spellbook, which turns into this one now (a spec's own form of a class ability), is cast by that
-- base: the game casts it as what it is now, as a bar button's slot does. A rank of a spell is no other's form and
-- is cast by its own number. His report (2026-12-09, Retail, an Unholy death knight): "my festering strike isnt
-- working when pressed in this flyout", "which is weird bc the other abilities are in the same flyout". Read on his
-- client (/ffdev spells, the presses written): Festering Strike 85948, known and usable, its base 316239; each press of
-- its icon, cast by 85948 (SecureTemplates.lua: CastSpellByID), sent no cast and the game said nothing, where Scourge
-- Strike and Death Strike, each its own base, were cast at once.
function F.CastsSpell(id)
    local book = C_SpellBook
    if type(id) ~= "number" or not book then return id end
    local inBook = book.IsSpellInSpellBook
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    -- whether the spellbook holds a spell as its own, the forms of others left out: true, false, or nil unknown
    local function Own(spell)
        if not inBook then return nil end
        local ok, own = pcall(inBook, spell, bank, false)
        if ok and type(own) == "boolean" then return own end
        return nil
    end
    local find, over = book.FindBaseSpellByID, C_Spell.GetOverrideSpell
    local ok, base = false, nil
    if find then ok, base = pcall(find, id) end
    if ok and type(base) == "number" and not (issecretvalue and issecretvalue(base)) and base ~= id
        and (not inBook or inBook(base)) then
        -- the base turns into this one now; or this one has no place of its own in the spellbook, its forms left out
        -- (as when something else stands in for the base for the moment, as this is laid out)
        local now
        if over then ok, now = pcall(over, base) end
        if ok and now == id then return base end
        if Own(id) == false then return base end
    end
    -- Else a spell the player does not know and the spellbook does not hold as its own, whose name the game reads as a
    -- spell the spellbook does hold as its own: cast by that one. A form's own spell laid out in another form, read on
    -- his client (2026-12-09, a druid in caster form): bear Swipe 213771 not known, not the spellbook's own, no base
    -- named for it then, and the game's number for its name, "Swipe", 213764, the spellbook's own; laid out in Bear
    -- Form its base was named and it was cast so, and its key cast bear Swipe. A rank of a spell the player knows is
    -- cast by its own number.
    local known, read = book.IsSpellKnown, C_Spell.GetSpellIDForSpellIdentifier
    if not (known and read and C_Spell.GetSpellName) or Own(id) ~= false then return id end
    local knows
    ok, knows = pcall(known, id)
    if not ok or knows ~= false then return id end
    local name = C_Spell.GetSpellName(id)
    if (issecretvalue and issecretvalue(name)) or type(name) ~= "string" or name == "" then return id end
    local other
    ok, other = pcall(read, name)
    if not ok or type(other) ~= "number" then return id end
    if other ~= id and Own(other) == true then return other end
    -- The name read as yet another form, in the form the player is in as this is laid out (cat Swipe 106785, read on
    -- his client: laid out in Cat Form, bear Swipe kept 213771, and his press in Bear Form in a fight cast nothing):
    -- cast by that form's base, which the game casts as the form the player is in when it is pressed.
    local again
    if find then ok, again = pcall(find, other) end
    if ok and type(again) == "number" and not (issecretvalue and issecretvalue(again)) and Own(again) == true then
        return again
    end
    return id
end

-- an entry's name for a chat line
local function Name(entry)
    local name = entry.id
    if entry.kind == "spell" then
        name = C_Spell.GetSpellName and C_Spell.GetSpellName(entry.id)
    elseif entry.kind == "item" then
        name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(entry.id)
    elseif entry.kind == "macro" then
        name = Macros.Name(entry)
    elseif Bars.Kinds[entry.kind] then
        name = Bars.Kinds[entry.kind].Name(entry.id)
    end
    if issecretvalue and issecretvalue(name) then return TEXT.it end
    if type(name) == "string" and name ~= "" then return name end
    return TEXT.it
end

-- an icon taken off; a refusal is said in red, and nothing is said of what was plainly done
local function TakeOff(unit, i)
    local flyout = unit.flyout
    local entry = flyout and flyout.entries[i]
    if not entry then return nil end
    local ok, more = F.Remove(flyout, i)
    if not ok then
        ns.Warn(more)
        return nil
    end
    return entry
end

-- A toy as the Toy Box picks it up, a mount and a battle pet as their journals do: the bags hold no toy,
-- and neither a mount nor a pet is in a spellbook.
local function Pickup(entry)
    if Bars.Kinds[entry.kind] then
        Bars.Kinds[entry.kind].Pickup(entry.id)
    elseif entry.kind == "spell" then
        (C_Spell.PickupSpell or PickupSpell)(entry.id)
    elseif entry.kind == "item" and Bars.OwnToy(entry.id) and C_ToyBox and C_ToyBox.PickupToyBoxItem then
        C_ToyBox.PickupToyBoxItem(entry.id)
    elseif entry.kind == "item" then
        (C_Item.PickupItem or PickupItem)(entry.id)
    else
        PickupMacro(Macros.Ref(entry))
    end
end

F.Name, F.TakeOff, F.Pickup, F.Same = Name, TakeOff, Pickup, Same

-- dragged out as off a bar: off the flyout and onto the cursor
function F.CarryOff(unit, i)
    local entry = TakeOff(unit, i)
    if entry then Pickup(entry) end
    return entry
end

-- a drag on an icon moves it: UI/Move.lua, loaded after this file
local function DragStart(self) ns.Move.Start(self) end
local function DragStop() ns.Move.Released() end

-- what the secure code calls when it has moved a flyout in a fight (written further down); F.Added,
-- F.Refused, F.Swapped, F.Lifted and F.Landed, further down too, for what it does to a flyout's icons
local Rehomed

local function Build()
    if root then return end
    root = CreateFrame("Frame", ROOT, UIParent, "SecureHandlerBaseTemplate")
    root:Hide()
    root.Rehomed = function(_, ...) xpcall(Rehomed, geterrorhandler(), ...) end
    root.Lifted = function(_, ...) xpcall(F.Lifted, geterrorhandler(), ...) end
    root.Landed = function(_, ...) xpcall(F.Landed, geterrorhandler(), ...) end
    root.Added = function(_, ...) xpcall(F.Added, geterrorhandler(), ...) end
    root.Refused = function(_, ...) xpcall(F.Refused, geterrorhandler(), ...) end
    root.Swapped = function(_, ...) xpcall(F.Swapped, geterrorhandler(), ...) end
    root.Paged = function(_, ...) xpcall(F.Paged, geterrorhandler(), ...) end
    root.Pressed = function(_, name, kind) Tell("pressed", name, kind) end
    for i, key in ipairs(CLOSE_KEYS) do root:SetAttribute("ckey" .. i, key) end
    root:SetAttribute("ckeys", #CLOSE_KEYS)
    root:SetAttribute("units", 0)
    F.root = root
end

-- A flyout's name on its bar button: the game's lettering for a macro's name there, how far over the
-- button's foot it stands where the button has no such text of its own, and the most letters, as for
-- a macro.
local NAME_FONT, NAME_UP, NAME_LETTERS = "GameFontHighlightSmallOutline", 2, 16
-- the bar button's own numbers: the sweep's inset and shade, the dimming
local COOL_SHADE = 0.64
-- the most an icon's corner says in digits, and what stands for more
local COUNT_MOST, COUNT_OVER = 999, "*"
local READY, NO_POWER, UNUSABLE = { 1, 1, 1 }, { 0.5, 0.5, 1 }, { 0.4, 0.4, 0.4 }
-- the red of a flyout that cannot be used as it stands (F.HelpHarmBroken, Core/Order.lua): over its bar button's
-- picture and each of its icons
-- (kept on F: the file's own chunk has no local variables to spare)
F.BROKEN = { 1, 0.2, 0.2 }
function F.Broken(flyout) return F.HelpHarmDead ~= nil and F.HelpHarmDead(flyout) == true end
-- how often an open flyout asks its icons' range, as the bars asked theirs; the dot the game shows
-- for the range of a bar button with no key
local RANGE_EVERY, RANGE_DOT = 0.2, RANGE_INDICATOR or "\226\151\143"
-- set when the client hid a value in a fight: then it is handed on unread
F.hid = { cooldown = false, usable = false, range = false }

local function Hidden(v) return issecretvalue ~= nil and issecretvalue(v) end

-- What an entry casts, for its cooldown, its dimming, its number and its range: a macro's spell, else the item it
-- uses, as the game's bar shows a macro (a trinket's "/use 13" among them). A player's ask (2026-12-10): "Would it be
-- possible to show the cooldown on trinkets?" A macro using one showed none.
local function Casts(entry)
    if entry.kind ~= "macro" then return entry.kind, entry.id end
    local ref = Macros.Ref(entry)
    local spell = GetMacroSpell and GetMacroSpell(ref)
    if Hidden(spell) then return nil end
    if spell then return "spell", spell end
    local link = GetMacroItem and select(2, GetMacroItem(ref))
    if Hidden(link) or type(link) ~= "string" then return nil end
    local item = C_Item.GetItemInfoInstant(link)
    if Hidden(item) or type(item) ~= "number" then return nil end
    return "item", item
end

-- plain numbers to the sweep. A hidden one is never passed: the client
-- refuses it from addon code, and the error would stop the flyout opening.
-- With no cooldown the sweep is cleared, as the game's own bar buttons clear theirs (ActionButton.lua gives a
-- sweep a time only while its cooldown is on). It was given a cooldown of nought for an item at rest, at every
-- drawing.
local function Numbers(cool, start, duration)
    if Hidden(start) or Hidden(duration) then
        F.hid.cooldown = true
        return cool:Clear()
    end
    if not (start and duration) or start <= 0 or duration <= 0 then return cool:Clear() end
    cool:SetCooldown(start, duration)
end

-- the sweep, as the bar draws it; it carries the global cooldown too
local function Sweep(cool, kind, id)
    -- a kind of its own whose sweep is a spell's (an outfit: the game's own spell for putting one on)
    local own = Bars.Kinds[kind]
    if own and own.Sweep then
        kind, id = "spell", own.Sweep(id)
        if not id then return cool:Clear() end
    end
    if kind == "spell" then
        -- in a fight the numbers are hidden: the client's duration object carries them
        if C_Spell.GetSpellCooldownDuration and cool.SetCooldownFromDurationObject then
            local duration = C_Spell.GetSpellCooldownDuration(id)
            if not duration then return cool:Clear() end
            return cool:SetCooldownFromDurationObject(duration, true)
        end
        local info = C_Spell.GetSpellCooldown(id)
        if not info then return cool:Clear() end
        Numbers(cool, info.startTime, info.duration)
    elseif kind == "item" then
        local ask = C_Item.GetItemCooldown or (C_Container and C_Container.GetItemCooldown)
        if not ask then return cool:Clear() end
        Numbers(cool, ask(id))
    else
        cool:Clear()
    end
end

-- A spell this character has not got at all (a talent not taken): not known, no spell of the spellbook's own, and
-- its name read by the game as no spell (a spell that is another's form has a number for its name, and is not one of
-- these: F.CastsSpell). The game's bar draws a button holding one gray, its slot being of no use (ActionButton.lua,
-- UpdateUsable: C_ActionBar.IsUsableAction), where the game's word on the spell alone is that it can be used. Read on
-- his client (2026-12-10), Inner Focus on a priest without the talent: "known false, in the spellbook false ... the
-- game's number for its name nil", and drawn in full color in its flyout. His snip and words: "not recognizing when
-- thing aren't talented. why is it not the usual gray when that's the case?" Kept by the spell's number until the
-- game says the character's spells changed. (On F: the file's own chunk has no local variables to spare.)
F.unlearned = {}
function F.Unlearned(id)
    local kept = F.unlearned[id]
    if kept ~= nil then return kept end
    local book, out = C_SpellBook, false
    if type(id) == "number" and book and book.IsSpellKnown and book.IsSpellInSpellBook and C_Spell.GetSpellName
        and C_Spell.GetSpellIDForSpellIdentifier then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
        local ok, knows = pcall(book.IsSpellKnown, id)
        if ok and not Hidden(knows) and knows == false then
            local held, own = pcall(book.IsSpellInSpellBook, id, bank, false)
            local name = C_Spell.GetSpellName(id)
            if held and not Hidden(own) and own == false and not Hidden(name) and type(name) == "string"
                and name ~= "" then
                local read, other = pcall(C_Spell.GetSpellIDForSpellIdentifier, name)
                out = read and not Hidden(other) and other == nil
            end
        end
    end
    F.unlearned[id] = out
    return out
end

-- dimmed as a bar button: blue short of power, gray unusable; says whether it is neither
local function Dim(icon, kind, id)
    local usable, short = true, false
    if kind == "spell" and F.Unlearned(id) then
        usable = false
    elseif kind == "spell" then
        usable, short = C_Spell.IsSpellUsable(id)
    elseif kind == "item" and Bars.OwnToy(id) then
        -- the item calls take a toy for one in the bags, and say it is unusable
        usable = Bars.ToyUsable(id)
    elseif kind == "item" then
        -- An item the client has not loaded yet it says is unusable, of no stack size, whatever the bags hold: read on
        -- his client (2026-12-10), two elixirs with 20 of each, "its data cached false, usable false, stack nil", drawn
        -- gray with no count, and still so once their data came. His words: "the icons can be gray and the quantity not
        -- shown". Such a one is drawn as ready, its data is asked for now, and it is drawn again when the data comes.
        local cached = C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(id)
        if cached == false and not Hidden(cached) then
            F.awaited[id] = true
            if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        else
            local ask = C_Item.IsUsableItem or IsUsableItem
            if ask then usable, short = ask(id) end
        end
    elseif Bars.Kinds[kind] then
        usable = Bars.Kinds[kind].Usable(id)
    end
    local color = READY
    if Hidden(usable) or Hidden(short) then
        F.hid.usable = true
    elseif not usable then
        color = short and NO_POWER or UNUSABLE
    end
    icon:SetVertexColor(color[1], color[2], color[3])
    return color == READY
end

-- An open flyout's icons show their range (the helpers keep to a block of their own: the file's own
-- chunk has no local variables to spare).
local Ranges
do
    -- Whether an ability is out of range of the target (or of `who`), as a bar button knows it: true or
    -- false, and nil where it asks no range or there is no such unit. An item's range is asked outside a
    -- fight only: in one the client keeps that call from addons.
    local function Far(kind, id, who)
        who = who or "target"
        if not UnitExists(who) then return nil end
        local near
        if kind == "spell" and C_Spell.IsSpellInRange then
            near = C_Spell.IsSpellInRange(id, who)
        elseif kind == "item" and C_Item.IsItemInRange and not InCombatLockdown() then
            near = C_Item.IsItemInRange(id, who)
        end
        if Hidden(near) then
            F.hid.range = true
            return nil
        end
        if near == nil then return nil end
        return near == false or near == 0
    end

    -- What this client's bars do to the icon of a usable ability out of range. The game leaves the icon as
    -- it is and reddens the key; where the bars are made to tint the icon as well, a flyout's icons take
    -- the same tint. It is read off a bar button that is out of range right now: nil until one was seen,
    -- false once the bars were seen to leave theirs alone.
    local farTint, farPlain = nil, 0
    local PLAIN_TIMES, SAME = 3, 0.01
    local function Like(r, g, b, color)
        return math.abs(r - color[1]) < SAME and math.abs(g - color[2]) < SAME and math.abs(b - color[3]) < SAME
    end
    -- `ours`: a texture of the addon's own, for its plain calls. Says whether the button had a word on it.
    local function Sample(button, ours)
        local slot, icon = Bars.Slot(button), button.icon
        if not slot or type(icon) ~= "table" or not UIParent.IsVisible(button) then return false end
        local inRange = C_ActionBar and C_ActionBar.IsActionInRange or IsActionInRange
        local usableAt = C_ActionBar and C_ActionBar.IsUsableAction or IsUsableAction
        if not inRange or not usableAt then return false end
        local near = inRange(slot)
        if Hidden(near) or not (near == false or near == 0) then return false end
        local usable = usableAt(slot)
        if Hidden(usable) or not usable then return false end
        local r, g, b = ours.GetVertexColor(icon)
        local gray = ours.IsDesaturated(icon)
        if Hidden(r) or Hidden(g) or Hidden(b) or Hidden(gray) or type(r) ~= "number" then return false end
        -- the game's own dimming, caught between two of its looks: no word on the range
        if Like(r, g, b, NO_POWER) or Like(r, g, b, UNUSABLE) then return false end
        if Like(r, g, b, READY) and not gray then
            farPlain = farPlain + 1
            if farTint == nil or farPlain >= PLAIN_TIMES then farTint = false end
        else
            farTint, farPlain = { r, g, b, gray == true }, 0
        end
        return true
    end
    function F.FarTint() return farTint end

    -- One icon's range on its key, as a bar button shows it: the key red out of range, and with no key
    -- the game's dot for an ability that asks a range.
    local function Ranged(frame, kind, id)
        local far = Far(kind, id)
        local key = frame.key
        local text = key:GetText()
        if text == nil or text == "" or text == RANGE_DOT then key:SetText(far ~= nil and RANGE_DOT or "") end
        local color = far and RED_FONT_COLOR or ACTIONBAR_HOTKEY_FONT_COLOR
        if color then key:SetVertexColor(color:GetRGB()) end
        frame.far = far == true
        return frame.far
    end
    -- and on its icon, where this client's bars tint theirs: never over the game's own dimming
    local function Tinted(frame)
        local tint = frame.far and frame.clear and farTint or nil
        if tint then
            frame.icon:SetVertexColor(tint[1], tint[2], tint[3])
            frame.icon:SetDesaturated(tint[4])
            frame.tinted = true
        elseif frame.tinted then
            frame.tinted = nil
            frame.icon:SetDesaturated(false)
            if frame.clear then frame.icon:SetVertexColor(READY[1], READY[2], READY[3]) end
        end
    end
    -- every icon of one flyout: its range, now
    function Ranges(unit)
        if not unit.flyout then return end
        local any, ours = false, nil
        for _, frame in ipairs(unit.entries) do
            local entry = frame.entry
            if entry then
                ours = ours or frame.icon
                if Ranged(frame, Casts(entry)) then any = true end
            end
        end
        -- the flyout's own button first: it is the one next to these icons
        if any and not (unit.host and Sample(unit.host, ours)) and farTint == nil then
            for _, button in ipairs(Bars.Known() or {}) do
                if Sample(button, ours) then break end
            end
        end
        for _, frame in ipairs(unit.entries) do
            if frame.entry then Tinted(frame) end
        end
    end

    -- A flyout's bar button showing one of its icons (F.LastEntry): its key tells that one's range, to the
    -- unit a press would land on (F.FaceUnit), as the game's bar tells a button's own (ActionButton.lua,
    -- ActionButton_UpdateRangeIndicator), in place of the range of what its slot holds; and its icon takes
    -- the bars' tint out of range where they tint theirs. Asked a few times a second while it shows one, and
    -- again each time the bar colors the key for its slot. His snip and words (2026-12-10): "i have
    -- mouseover on myself which correctly swap to the heal (renew in this case) icon. however, it seems to
    -- be checking range against my target still rather than myself since the number is red".
    local keyOf, hooked, painting = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }), false
    local watch, waited = CreateFrame("Frame"), 0
    watch:Hide()
    local function Paint(unit, hot)
        local far = unit.faceFar
        painting = true
        if hot:GetText() == RANGE_DOT then
            if far == nil then hot:Hide() else hot:Show() end
        end
        -- In reach it keeps the color its bar gave it last (a bar addon's own, where it has one), else the game's.
        local own = unit.hotOwn
        if far and RED_FONT_COLOR then
            hot:SetVertexColor(RED_FONT_COLOR:GetRGB())
        elseif own then
            hot:SetVertexColor(own[1], own[2], own[3])
        elseif ACTIONBAR_HOTKEY_FONT_COLOR then
            hot:SetVertexColor(ACTIONBAR_HOTKEY_FONT_COLOR:GetRGB())
        end
        painting = false
        local face = unit.face
        local tint = far and unit.faceClear and farTint or nil
        if tint then
            face:SetVertexColor(tint[1], tint[2], tint[3])
            face:SetDesaturated(tint[4])
            unit.faceTinted = true
        elseif unit.faceTinted then
            unit.faceTinted = nil
            face:SetDesaturated(false)
            if unit.faceClear then face:SetVertexColor(READY[1], READY[2], READY[3]) end
        end
    end
    -- given back to the bar button it was on: the range of what its slot holds, as the bar tells it
    local function GiveRange(unit)
        local host, hot = unit.faceHost, unit.faceHot
        unit.faceRanged, unit.faceHost, unit.faceHot = nil, nil, nil
        if not hot then return end
        keyOf[hot] = nil
        local slot = Bars.Slot(host)
        local inRange = C_ActionBar and C_ActionBar.IsActionInRange or IsActionInRange
        local near = slot and inRange and inRange(slot)
        if Hidden(near) then near = nil end
        if near == nil then unit.faceFar = nil else unit.faceFar = near == false or near == 0 end
        unit.faceClear = nil
        Paint(unit, hot)
        unit.faceFar, unit.hotOwn = nil, nil
    end
    -- A color the bar gives its key that is no red of being out of reach: the key's own, kept for when the icon shown
    -- is in reach. A bar addon may color its keys its own way; the game's gray is not put over that.
    local function Owned(unit, r, g, b)
        if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return end
        if Hidden(r) or Hidden(g) or Hidden(b) then return end
        if r >= 0.75 and g <= 0.3 and b <= 0.3 then return end
        -- (the same as kept already: nothing made anew; the bar colors its keys many times a second)
        local own = unit.hotOwn
        if own and own[1] == r and own[2] == g and own[3] == b then return end
        unit.hotOwn = { r, g, b }
    end
    -- Whether the color the bar has just given a key is the one it is to have by the range last found: its own in
    -- reach, the red of being out of reach beyond it. Then there is nothing to paint. (A key that is the dot of a
    -- button with no key is shown and hidden by its range, and is always painted.)
    local function Right(unit, hot, r, g, b)
        if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return false end
        if Hidden(r) or Hidden(g) or Hidden(b) then return false end
        if unit.faceTinted or unit.faceFar == nil then return false end
        if unit.faceFar then
            if not RED_FONT_COLOR then return false end
            local rr, rg, rb = RED_FONT_COLOR:GetRGB()
            if r ~= rr or g ~= rg or b ~= rb then return false end
        else
            local own = unit.hotOwn
            if not (own and own[1] == r and own[2] == g and own[3] == b) then return false end
        end
        return hot:GetText() ~= RANGE_DOT
    end
    -- (`known`: the icon its button shows, from one that has just asked for it; else it is asked for here)
    function F.FaceRange(unit, known)
        local host = unit.host
        local hot = host and host.HotKey
        if type(hot) ~= "table" or type(hot.SetVertexColor) ~= "function" then hot = nil end
        -- one that cannot be used as it stands: its key red, as a bar button's that cannot reach its target
        local broken = hot ~= nil and unit.face:IsShown() and F.Broken(unit.flyout)
        local entry = not broken and hot and unit.hushedOn == host and unit.face:IsShown()
            and (known or F.LastEntry(unit))
        if unit.faceRanged and (not (entry or broken) or unit.faceHot ~= hot) then GiveRange(unit) end
        if not (entry or broken) then return end
        -- (what is asked of the game, kept for the asking again a few times a second: Pass)
        if broken then
            unit.faceFar, unit.faceClear = true, nil
            unit.faceAsk = nil
        else
            local kind, id = Casts(entry)
            local who = F.FaceUnit and F.FaceUnit(unit) or "target"
            unit.faceFar = Far(kind, id, who)
            unit.faceAsk = unit.faceAsk or {}
            unit.faceAsk[1], unit.faceAsk[2], unit.faceAsk[3] = kind, id, who
        end
        unit.faceRanged, unit.faceHost, unit.faceHot = true, host, hot
        keyOf[hot] = unit
        -- (the color it has now, where the client lets it be read; else known from the bar's next coloring of it)
        if not unit.hotOwn and type(hot.GetVertexColor) == "function" then
            local ok, r, g, b = pcall(hot.GetVertexColor, hot)
            if ok then Owned(unit, r, g, b) end
        end
        if not hooked[hot] then
            hooked[hot] = true
            hooksecurefunc(hot, "SetVertexColor", function(self, r, g, b)
                local owner = keyOf[self]
                if painting or not (owner and owner.faceRanged and owner.faceHot == self) then return end
                Owned(owner, r, g, b)
                if Right(owner, self, r, g, b) then return end
                Paint(owner, self)
            end)
        end
        Paint(unit, hot)
        watch:Show()
    end
    -- Its key and its icon painted again by the range it was last found at, the game asked nothing: for after its
    -- icon's dimming alone is drawn anew (F.LastDims), which colors the icon over the tint of being out of reach.
    function F.FacePaint(unit)
        if unit.faceRanged and unit.faceHot then Paint(unit, unit.faceHot) end
    end
    -- Every bar button showing one: its range now; says whether there was any. Asked of the game again, of the
    -- ability and the unit found when its button was last looked at (F.FaceRange: at every change of what it shows,
    -- of the target, of the unit under the mouse), and painted only where the answer is another. Each pass looked at
    -- every such button afresh, what it shows and whom a press lands on worked out anew and its key painted whatever
    -- the answer: read on his client (2026-12-11, /ffdev perf, ten such buttons), 4233 times a minute and the most of
    -- what the addon did at rest. His words: "this is an incredibly simple addon. the memory/storage/cpu should be
    -- extremely small."
    local function Pass()
        local any = false
        for f = 1, used do
            local unit = units[f]
            if unit and unit.faceRanged then
                any = true
                local ask = unit.faceAsk
                if ask and unit.faceHot then
                    local far = Far(ask[1], ask[2], ask[3])
                    if far ~= unit.faceFar then
                        unit.faceFar = far
                        Paint(unit, unit.faceHot)
                    end
                end
            end
        end
        return any
    end
    watch:SetScript("OnUpdate", function(self, elapsed)
        waited = waited + elapsed
        if waited < RANGE_EVERY then return end
        waited = 0
        local ok, any = xpcall(Pass, geterrorhandler())
        if ok and not any then self:Hide() end
    end)
end

-- whether an item's number is shown: one that is used up or comes in stacks, as on a bar button
local function Counted(id)
    local eaten = C_Item.IsConsumableItem and C_Item.IsConsumableItem(id)
    if not Hidden(eaten) and eaten == true then return true end
    local most = C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(id)
    return type(most) == "number" and not Hidden(most) and most > 1
end

-- How many there are, in the icon's corner as a bar button has it: of an item, those in the bags; of a
-- spell, its charges or uses in the client's own words (hidden in a fight, so handed on unread).
local function Count(text, kind, id)
    local shown = ""
    if kind == "item" and C_Item.GetItemCount then
        local many = C_Item.GetItemCount(id, false, true)
        if Hidden(many) then
            shown = many
        elseif type(many) == "number" and Counted(id) then
            shown = many > COUNT_MOST and COUNT_OVER or tostring(many)
        end
    elseif kind == "spell" and C_Spell.GetSpellDisplayCount then
        local ok, words = pcall(C_Spell.GetSpellDisplayCount, id, COUNT_MOST, COUNT_OVER)
        if ok and words ~= nil then shown = words end
    end
    -- a value the client will not show for us must not stop the flyout opening
    if not pcall(text.SetText, text, shown) then text:SetText("") end
end

-- every icon of one flyout: its sweep, its dimming, its number and its range, now
local function State(unit)
    if not unit.flyout then return end
    local numbers = C_CVar.GetCVar("countdownForCooldowns") == "1"
    for _, frame in ipairs(unit.entries) do
        local entry = frame.entry
        if entry then
            local kind, id = Casts(entry)
            frame.cooldown:SetHideCountdownNumbers(not numbers)
            Sweep(frame.cooldown, kind, id)
            frame.clear = Dim(frame.icon, kind, id)
            -- one that cannot be used as it stands: each icon red, over whatever the game's dimming gave it
            if F.Broken(unit.flyout) then
                frame.icon:SetVertexColor(F.BROKEN[1], F.BROKEN[2], F.BROKEN[3])
                frame.clear = false
            end
            Count(frame.count, kind, id)
        end
    end
    Ranges(unit)
end

-- Whether an ability is one for friends, one for foes, or neither (a spell that is neither counts as
-- both, as the game counts it for Mouseover Cast). A macro says for itself whom it is for.
local function Leaning(entry)
    if not entry or entry.kind == "macro" then return nil, nil end
    local help, harm
    if entry.kind == "spell" then
        if not (C_Spell.IsSpellHelpful and C_Spell.IsSpellHarmful) then return nil, nil end
        help, harm = C_Spell.IsSpellHelpful(entry.id), C_Spell.IsSpellHarmful(entry.id)
        if Hidden(help) or Hidden(harm) then return nil, nil end
        if not help and not harm then return true, true end
    elseif entry.kind == "item" then
        if not (C_Item.IsHelpfulItem and C_Item.IsHarmfulItem) then return nil, nil end
        help, harm = C_Item.IsHelpfulItem(entry.id), C_Item.IsHarmfulItem(entry.id)
        if Hidden(help) or Hidden(harm) then return nil, nil end
    else
        return nil, nil
    end
    if help ~= true then help = nil end
    if harm ~= true then harm = nil end
    return help, harm
end

-- The game's Mouseover Cast setting and whether it wants a key held, kept where a click can read them.
local function CastSettings()
    if not root or InCombatLockdown() then return end
    local on = C_CVar.GetCVar("enableMouseoverCast") == "1"
    local free = on and GetModifiedClick("MOUSEOVERCAST") == "NONE"
    if on then root:SetAttribute("mousecast", true) else root:SetAttribute("mousecast", nil) end
    if free then root:SetAttribute("mousefree", true) else root:SetAttribute("mousefree", nil) end
    -- with the bars locked an icon is lifted only with the game's key for it, in a fight as out of one
    root:SetAttribute("barslocked", F.BarsLocked() or nil)
end
F.CastSettings = CastSettings

local function EntryButton(unit, i)
    local name = ENTRY .. unit.index .. "_" .. i
    local entry = CreateFrame("Button", name, unit.menu, "SecureActionButtonTemplate")
    entry:SetSize(Art.ICON, Art.ICON)
    entry:RegisterForClicks("AnyDown", "AnyUp")
    entry:SetAttribute("useOnKeyDown", true)
    -- the game's self cast and focus cast keys, as on its own bar buttons
    entry:SetAttribute("checkselfcast", true)
    entry:SetAttribute("checkfocuscast", true)
    root:WrapScript(entry, "OnClick", ENTRY_WRAP)
    -- by the place it stands in now: in a fight the secure code may have moved it
    entry:SetScript("PostClick", function(self, button, down)
        Tell("pick", unit, self.entryIndex, button, down)
        F.NoteLast(unit)
        if button == "LeftButton" and not down and GetCursorInfo() then xpcall(F.Dropped, geterrorhandler(), self) end
    end)
    -- never a field called unit: the client takes that for a unit name
    entry.flyoutUnit, entry.entryIndex = unit, i
    entry:RegisterForDrag("LeftButton")
    entry:HookScript("OnDragStart", DragStart)
    entry:HookScript("OnDragStop", DragStop)
    -- in a fight the secure code moves an icon: it knows each by its name, and is run at an icon's drag
    -- and at a drop on one
    entry.made = i
    root:SetFrameRef(name, entry)
    root:WrapScript(entry, "OnDragStart", LIFT)
    -- what is dropped on an icon out of a fight is the addon's to deal with; in a fight the secure code's
    entry:SetScript("OnReceiveDrag", function(self) xpcall(F.Dropped, geterrorhandler(), self) end)
    root:WrapScript(entry, "OnReceiveDrag", LAND)
    entry:HookScript("OnEnter", EntryTip)
    entry:HookScript("OnLeave", HideTip)
    -- a mouse button pressed on it while its key is being set is the key (UI/Keys.lua)
    entry:HookScript("OnMouseDown", function(self, button)
        if ns.Keys then ns.Keys.Mouse(self, button) end
    end)
    -- the game's dark slot, seen at the icon's cut corners
    entry.back = entry:CreateTexture(nil, "BACKGROUND", nil, -1)
    entry.back:SetAtlas(Art.NAMES.back)
    entry.back:SetAllPoints()
    entry.icon = entry:CreateTexture(nil, "BACKGROUND")
    entry.icon:SetAllPoints()
    Art.Dress(entry, entry.icon)
    entry:SetNormalAtlas(Art.NAMES.frame)
    entry:SetPushedAtlas(Art.NAMES.frameDown)
    entry:SetHighlightAtlas(Art.NAMES.frameOver)
    -- sized as the game's small flyout button sizes them
    for _, art in ipairs({ entry:GetNormalTexture(), entry:GetPushedTexture() }) do
        art:ClearAllPoints()
        art:SetPoint("TOPLEFT")
        art:SetSize(Art.FRAME, Art.FRAME)
    end
    local over = entry:GetHighlightTexture()
    over:ClearAllPoints()
    over:SetPoint("TOPLEFT")
    over:SetSize(Art.OVER_W, Art.OVER_H)
    -- one label, where the game puts a small button's key: the key, or the pad's symbol
    entry.key = entry:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
    entry.key:SetPoint("TOPRIGHT", Art.KEY_X, Art.KEY_Y)
    entry.key:SetJustifyH("RIGHT")
    -- the font's own gray is darker than the one the game's bars show a key in
    if ACTIONBAR_HOTKEY_FONT_COLOR then entry.key:SetVertexColor(ACTIONBAR_HOTKEY_FONT_COLOR:GetRGB()) end
    -- how many there are, in the game's own font for it and the corner its small buttons use
    entry.count = entry:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    entry.count:SetPoint("BOTTOMRIGHT")
    entry.count:SetJustifyH("RIGHT")
    -- the game's small button sweep, at the icon's own level
    local cool = CreateFrame("Cooldown", nil, entry, "CooldownFrameTemplate")
    cool:SetPoint("TOPLEFT", entry.icon, "TOPLEFT", Art.SWEEP[1], Art.SWEEP[2])
    cool:SetPoint("BOTTOMRIGHT", entry.icon, "BOTTOMRIGHT", Art.SWEEP[3], Art.SWEEP[4])
    cool:SetDrawBling(false)
    cool:SetDrawEdge(false)
    cool:SetSwipeColor(0, 0, 0, COOL_SHADE)
    if cool.SetUsingParentLevel then cool:SetUsingParentLevel(true) end
    entry.cooldown = cool
    root:SetAttribute("entry" .. unit.index .. "_" .. i, name)
    return entry
end

-- one flyout's frames: strip, arrow, icons
local function Unit(f)
    local unit = units[f]
    if unit then return unit end
    unit = { index = f, keys = {}, entries = {} }
    units[f] = unit

    local menu = CreateFrame("Frame", MENU .. f, UIParent, "SecureHandlerBaseTemplate")
    menu:Hide()
    menu:SetSize(Art.STRIP, Art.POP)
    unit.menu, unit.strip = menu, Art.Strip(menu)
    -- for icons standing around the button: a round plate behind them, and on it the button's own
    -- icon, which the plate would else hide
    unit.plate = Art.Disc(menu)
    unit.hub = Art.Token(menu)
    unit.hub:SetPoint("CENTER", menu, "CENTER")
    unit.hub:Hide()
    root:SetFrameRef("menu" .. f, menu)
    -- an open flyout asks its icons' range a few times a second; a frame in it runs only while it shows
    local tick, waited = CreateFrame("Frame", nil, menu), 0
    local function Pass() Ranges(unit) end
    tick:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited < RANGE_EVERY then return end
        waited = 0
        xpcall(Pass, geterrorhandler())
    end)

    local opener = CreateFrame("Button", OPENER .. f, UIParent, "SecureActionButtonTemplate")
    opener:Hide()
    opener:RegisterForClicks("AnyDown", "AnyUp")
    -- never "unit": the client reads that one as a unit name
    opener:SetAttribute("ffindex", f)
    root:WrapScript(opener, "OnClick", OPENER_WRAP)
    -- the mouse moved onto the arrow opens the flyout, with "Open a flyout on mouseover" on
    root:WrapScript(opener, "OnEnter", F.HOVER)
    -- in a fight what is dropped on the arrow is added to the flyout
    root:WrapScript(opener, "OnReceiveDrag", [[
        if not (kind and PlayerInCombat()) then return end
        local f = self:GetAttribute("ffindex")
        local to, part = 1, nil
    ]] .. ADD)
    root:SetAttribute("opener" .. f, OPENER .. f)
    opener:SetScript("PostClick", function(_, button, down) Tell("opener", unit, button, down) end)
    unit.opener = opener
    root:SetFrameRef("grip" .. f, opener)
    -- The mouse wheel on its bar button (F.Wheel): a frame of the addon's laid over that button while the setting is
    -- on for it (F.WheelLay), taking the wheel alone, clicks and the mouse's movement going through it to the button.
    -- The game's own frame for code run at the wheel; nothing of the bar button is changed for it.
    local wheel = CreateFrame("Frame", F.WHEEL_NAME .. f, UIParent, "SecureHandlerMouseWheelTemplate")
    wheel:Hide()
    wheel:EnableMouse(false)
    wheel:EnableMouseWheel(true)
    wheel:SetAttribute("ffindex", f)
    wheel:SetFrameRef("root", root)
    wheel:SetAttribute("_onmousewheel", F.WHEEL_TURN)
    -- the one the secure code turned to is the one its button shows, in a fight too (drawings only)
    wheel:HookScript("OnMouseWheel", function() F.NoteLast(unit) end)
    unit.wheel = wheel
    -- the game's flyout arrow, and its glow around the button
    unit.arrow = opener:CreateTexture(nil, "OVERLAY")
    -- in the arrow's place for a flyout that opens around its button
    unit.dots = Art.Dots(opener)
    -- a chosen icon, drawn over the bar button's own
    unit.face = opener:CreateTexture(nil, "BACKGROUND")
    unit.face:Hide()
    -- with "Show the last used ability on its button": that one's sweep and number over the button's own (F.LastLook)
    unit.lastCool = CreateFrame("Cooldown", nil, opener, "CooldownFrameTemplate")
    -- As a bar button's own sweep of the game's (ActionButtonTemplate.xml): no star when a cooldown ends and no
    -- line going round. Both were left on, and the star blinked over such a button.
    unit.lastCool:SetDrawBling(false)
    unit.lastCool:SetDrawEdge(false)
    unit.lastCool:Hide()
    unit.lastCount = opener:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    unit.lastCount:SetJustifyH("RIGHT")
    unit.lastCount:Hide()
    -- a name given to the flyout, written on the bar button where the game writes a macro's
    unit.label = opener:CreateFontString(nil, "OVERLAY", NAME_FONT)
    unit.label:Hide()
    unit.glow = opener:CreateTexture(nil, "ARTWORK")
    unit.glow:SetAtlas(Art.NAMES.glow)
    unit.glow:Hide()
    -- the game's own mouseover ring on the bar button, lit to point it out
    unit.ring = opener:CreateTexture(nil, "OVERLAY")
    unit.ring:SetAtlas(Art.NAMES.frameOver)
    unit.ring:Hide()
    -- The arrow's look, from what is so right now: pressed only while a mouse button that went down on
    -- it is still down. The mouse-up is not always handed to this frame (the flyout opens over it on the
    -- press), and an arrow left waiting for it stayed dimmed.
    local pressed, watching = false, false
    local function Held() return IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton") end
    local function Look()
        if pressed and not Held() then pressed = false end
        if pressed then return "arrowDown" end
        return opener:IsMouseOver() and "arrowOver" or "arrow"
    end
    local function Watch(tries)
        watching = false
        if not pressed then return end
        if Held() and tries < 300 then
            watching = true
            return C_Timer.After(0.1, function() Watch(tries + 1) end)
        end
        pressed = false
        Arrow(unit, Look())
    end
    unit.look = Look
    opener:HookScript("OnEnter", function()
        Arrow(unit, Look())
        unit.glow:Show()
    end)
    opener:HookScript("OnLeave", function()
        Arrow(unit, Look())
        unit.glow:SetShown(menu:IsShown())
    end)
    opener:HookScript("OnMouseDown", function()
        pressed = true
        Arrow(unit, "arrowDown")
        if not watching then
            watching = true
            C_Timer.After(0.1, function() Watch(1) end)
        end
    end)
    opener:HookScript("OnMouseUp", function()
        pressed = false
        Arrow(unit, Look())
    end)

    -- These run inside the secure Show and Hide. An error here would stop
    -- the keys being bound, so the drawing runs guarded and is still reported.
    menu:HookScript("OnShow", function()
        open = unit
        quiet = math.max(quiet, GetTime() + 0.5)
        xpcall(function()
            Arrow(unit, Look())
            unit.glow:Show()
            -- keys or pad symbols, as the game's bars show right now
            Labels(unit)
            State(unit)
            Tell("open", unit)
        end, geterrorhandler())
    end)
    menu:HookScript("OnHide", function()
        if open == unit then open = nil end
        quiet = math.max(quiet, GetTime() + 0.5)
        xpcall(function()
            Arrow(unit, Look())
            unit.glow:SetShown(opener:IsMouseOver())
            Tell("shut", unit)
            -- out of a fight the two mouse buttons are never taken for a press on the world
            F.AwayRest()
        end, geterrorhandler())
        -- a laying out that waited for this (F.ApplyLater): once the shutting is done with
        if F.late then C_Timer.After(0, function() F.ApplyLater() end) end
    end)

    for i = 1, MAX do unit.entries[i] = EntryButton(unit, i) end
    Tell("built", unit)
    return unit
end

-- whether the keys given hold both a pad button and another key
local function Mixed(...)
    local pad, other = false, false
    for n = 1, select("#", ...) do
        local key = select(n, ...)
        if type(key) == "string" and key ~= "" then
            if IsBindingForGamePad(key) then pad = true else other = true end
        end
    end
    return pad and other
end

-- A command with a key and a pad button both. Of the two the game lists
-- first the one for the input in use: that is the one its own bars show.
local function Witness()
    if witness and Mixed(GetBindingKey(witness)) then return witness end
    witness = nil
    if sought then return nil end
    sought = true
    for n = 1, GetNumBindings() do
        local command = GetBinding(n)
        if command and Mixed(GetBindingKey(command)) then
            witness = command
            break
        end
    end
    return witness
end

-- Whether the pad is the input in use, judged as the game's own bars judge
-- it. A controller that is plugged in but idle is not in use.
local function PadInUse()
    if not (C_GamePad and IsBindingForGamePad and GetBindingKey and GetNumBindings and GetBinding) then return false end
    if C_GamePad.IsEnabled and not C_GamePad.IsEnabled() then return false end
    local command = Witness()
    if command then return IsBindingForGamePad((GetBindingKey(command))) == true end
    -- no command tells: what the game last said, and keys until it says
    return padMode == true
end

-- a pad button as the game draws it for that controller, small; never words
local function Glyph(key, style, size)
    local text = style and _G["KEY_ABBR_" .. key .. style] or GetBindingText(key, 1)
    if type(text) ~= "string" or not (text:find("|A", 1, true) or text:find("|T", 1, true)) then return "" end
    size = size or GLYPH
    return (text:gsub("(|A:[^:|]+):%d+:%d+", "%1:" .. size .. ":" .. size))
end

-- a pad button's symbol for the controller in hand, at a size; "" when the game has none
function F.PadGlyph(key, size)
    local id = C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID()
    local state = id and C_GamePad.GetDeviceMappedState and C_GamePad.GetDeviceMappedState(id)
    return Glyph(key, state and PAD_STYLES[state.labelStyle], size)
end

-- a key as the bars write it: a number as it is, the rest shortened by the game
local function KeyText(key)
    if not key then return "" end
    if #key == 1 then return key end
    local text = GetBindingText(key, 1)
    if type(text) == "string" and text ~= "" then return text end
    return key
end

-- The pad buttons by place, counted from the bar button. The D-pad takes
-- the four places nearest the button, each direction where its icon lies, so
-- the four stay together. Places past those take the face buttons.
local function PadsFor(way, count)
    local set = Art.SIDES[way].x == 0 and PAD_UPRIGHT or PAD_LEVEL
    local fromStart = way == "DOWN" or way == "RIGHT"
    local group = math.min(count, DPAD)
    local out = {}
    for i = 1, count do
        -- where the icon lies among the four, from the top or the left
        local at = fromStart and i or group + 1 - i
        if i > group then
            out[i] = set.past[i - group]
        elseif at == 1 then
            out[i] = set.first
        elseif at == group then
            out[i] = set.last
        else
            out[i] = set.between[at - 1]
        end
    end
    return out
end
F.PadsFor = PadsFor

-- the one wanted if it is free, else the first free of the rest
local function Free(wanted, rest, taken)
    if wanted and not taken[wanted] then
        taken[wanted] = true
        return wanted
    end
    for _, key in ipairs(rest) do
        if not taken[key] then
            taken[key] = true
            return key
        end
    end
end

-- Each icon's key and pad button: its own where one was set, else by its
-- place. No key twice in one flyout; other flyouts and the bars do not count.
-- Our key layers addon, if it is there: ordinary keys that act as
-- modifiers while held. It says which keys those are and when one is down.
local layers

-- the keys it holds layers with: never an opener's, never a pick's
local function HoldKeys()
    local out = {}
    if not (layers and type(layers.HoldKeys) == "function") then return out end
    local ok, keys = pcall(layers.HoldKeys)
    for _, key in ipairs(ok and type(keys) == "table" and keys or {}) do
        if type(key) == "string" then out[key] = true end
    end
    return out
end

-- one of them is down: its layer has the bars' keys, and nothing is read off them
local function LayerHeld()
    if not (layers and type(layers.Held) == "function") then return false end
    local ok, held = pcall(layers.Held)
    return ok and held == true
end

-- The pad button for each place of a unit's flyout. Around its button: the first four on one cross of the
-- pad, each on its own side, any more on the other cross. As a strip: by where each lies along it. The
-- D-pad comes first, or the face buttons where the flyout or the profile says so.
-- Where each icon of a flyout stands around its button: a spot of the dial, 1 to 4 on the first ring
-- (up, right, down, left), 5 to 8 on the second and 9 to 12 on a third. An icon stands where it was
-- put (entry.spot, set in the pad's flyout editor); the others take the free spots in their order. Of
-- two put on one spot the first keeps it. `entries`: the icons, or how many there are.
local RINGS = 3
local SPOTS = RINGS * DPAD
local function Spots(entries)
    local out, taken = {}, {}
    if type(entries) == "number" then
        for i = 1, entries do out[i] = i end
        return out
    end
    for i, entry in ipairs(entries) do
        local spot = entry.spot
        if type(spot) == "number" and spot >= 1 and spot <= SPOTS and spot % 1 == 0 and not taken[spot] then
            out[i], taken[spot] = spot, true
        end
    end
    local free = 1
    for i in ipairs(entries) do
        if not out[i] then
            while taken[free] do free = free + 1 end
            out[i], taken[free] = free, true
        end
    end
    return out
end
-- the outermost spot in use
local function TopSpot(entries)
    local top = 0
    for _, spot in ipairs(Spots(entries)) do top = math.max(top, spot) end
    return top
end
F.Spots, F.TopSpot, F.SPOTS = Spots, TopSpot, SPOTS
-- around a button: a spot of the first ring is picked by one cross of the pad, each button on its own
-- side, a spot of the second ring by the other cross. A third ring has no cross left: none for it here.
local function RingPads(entries, faces)
    local first, second = DPAD_RING, FACE_RING
    if faces then first, second = FACE_RING, DPAD_RING end
    local out = {}
    for i, spot in ipairs(Spots(entries)) do
        if spot <= DPAD then
            out[i] = first[spot]
        elseif spot <= 2 * DPAD then
            out[i] = second[spot - DPAD]
        end
    end
    return out
end
F.RingPads, F.RING_GAP = RingPads, RING_GAP
-- where spot i of the dial is: how far across and up from the button's middle, the first ring `reach` out
function F.RingSpot(i, reach)
    local way = RING[(i - 1) % DPAD + 1]
    local out = reach + math.floor((i - 1) / DPAD) * (Art.ICON + RING_GAP)
    return way[1] * out, way[2] * out
end
-- the first ring's distance from the button's middle, in the flyout's own measure; and the plate's
-- reach where `top` is the outermost spot in use
function F.RingReach(flyout) return Art.BUTTON / 2 / F.Size(flyout) + RING_GAP + Art.ICON / 2 end
function F.Rings(top) return math.max(1, math.min(RINGS, math.ceil(top / DPAD))) end
function F.PlateReach(top, reach)
    local rings = F.Rings(top)
    return reach + (rings - 1) * (Art.ICON + RING_GAP) + Art.ICON / 2 + PLATE_PAD
end

local function PadsOf(unit, count)
    local faces = F.Faces(unit.flyout)
    local out = {}
    if unit.radial then
        -- by place: an icon of the third ring has none, and those after it keep theirs
        local pads = RingPads(unit.flyout.entries, faces)
        for i = 1, count do out[i] = pads[i] end
        return out
    end
    for i, pad in ipairs(PadsFor(unit.way or "UP", count)) do out[i] = faces and OTHER_CROSS[pad] or pad end
    return out
end
F.PadsOf = PadsOf

local function Picks(unit)
    local entries = unit.flyout.entries
    local pads = PadsOf(unit, #entries)
    local pool = F.Faces(unit.flyout) and PADS_ALL or PADS
    -- An open flyout's keys are the flyout's, a key that holds a layer of the key layers addon among
    -- them. His words (2026-11-22): "we should always respect our in-flyout keys. if someone opened the
    -- flyout, they want THOSE keys to take precedence. they can close the flyout if they want other
    -- behavior." Shut, every key is whoever's it was.
    local picks, taken = {}, {}
    for i, entry in ipairs(entries) do
        local key = type(entry.key) == "string" and entry.key or nil
        local pad = type(entry.pad) == "string" and entry.pad or nil
        if key and taken[key] then key = nil end
        if pad and taken[pad] then pad = nil end
        if key then taken[key] = true end
        if pad then taken[pad] = true end
        picks[i] = { key = key, pad = pad }
    end
    -- then the keys set in the game's key menu for the spots of every flyout
    for i, pick in ipairs(picks) do
        local key, pad = Binds.Pick(i)
        if not pick.key and key and not taken[key] then pick.key, taken[key] = key, true end
        if not pick.pad and pad and not taken[pad] then pick.pad, taken[pad] = pad, true end
    end
    for i, pick in ipairs(picks) do
        pick.key = pick.key or Free(KEYS[i], KEYS, taken)
        -- Around a button a pad button names a side: an icon of the third ring, which no cross of the
        -- pad is left for, is given none in its stead.
        if not pick.pad and (pads[i] or not unit.radial) then pick.pad = Free(pads[i], pool, taken) end
    end
    return picks
end
-- The keys an icon added in a fight would get, by the place it would take: the secure code that adds it
-- cannot work them out. As Picks gives them: the key set for that spot of every flyout, else the next
-- free one. None for a flyout nothing is added to in a fight.
local function Defaults(unit)
    local flyout, out, taken = unit.flyout, {}, {}
    if flyout.auto or unit.radial then return out end
    for _, entry in ipairs(flyout.all or flyout.entries) do
        if type(entry.key) == "string" then taken[entry.key] = true end
        if type(entry.pad) == "string" then taken[entry.pad] = true end
    end
    local count = #flyout.entries
    local pads = PadsOf(unit, count)
    local pool = F.Faces(flyout) and PADS_ALL or PADS
    for i = 1, MAX do
        local key, pad = Binds.Pick(i)
        local d = {}
        if key and not taken[key] then d.key, taken[key] = key, true end
        if pad and not taken[pad] then d.pad, taken[pad] = pad, true end
        out[i] = d
    end
    for i = 1, MAX do
        local d = out[i]
        d.key = d.key or Free(KEYS[i], KEYS, taken)
        local want = pads[i]
        if i > count then want = PadsOf(unit, i)[i] end
        d.pad = d.pad or Free(want, pool, taken)
    end
    return out
end
-- An icon's key and pad button as the secure code has written them in a fight, for its label: its own
-- where it has one, else its spot's.
local function Repick(unit)
    local defaults = unit.defaults
    if not defaults then return end
    local picks = {}
    for i, frame in ipairs(unit.entries) do
        local d = defaults[i] or {}
        picks[i] = { key = frame:GetAttribute("ffkey") or d.key, pad = frame:GetAttribute("ffpad") or d.pad }
    end
    unit.picks = picks
end

-- one label per icon: the pad's symbol while the pad is the input in use, else the key
-- the label style of the pad in use, and a pad button's symbol in it
local function PadStyle()
    local id = C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID()
    local state = id and C_GamePad.GetDeviceMappedState and C_GamePad.GetDeviceMappedState(id)
    return state and PAD_STYLES[state.labelStyle]
end
function F.PadText(pad, size) return Glyph(pad, PadStyle(), size) end

function Labels(unit)
    if not unit.picks then return end
    local pad = PadInUse()
    local style = pad and PadStyle()
    -- with "Show keys on flyout icons" off, none: in Quick Keybind Mode all the same (F.ShowKeys)
    local shown = F.ShowKeys(unit.flyout) or (ns.Keys ~= nil and ns.Keys.On())
    -- with "Automatically keybind flyouts" off for it, no key: a controller's symbol alone (F.Bind)
    local keyed = F.Bind(unit.flyout) or (ns.Keys ~= nil and ns.Keys.On())
    local scale = F.WordScale(unit.flyout, unit.entries[1], unit.host)
    for i, frame in ipairs(unit.entries) do
        local pick = shown and unit.picks[i]
        local text, symbol = "", false
        if pick then
            text = pad and pick.pad and Glyph(pick.pad, style) or ""
            symbol = text ~= ""
            if not symbol and keyed then text = KeyText(pick.key) end
        end
        -- A key's words stand in the box the game's own bar buttons give theirs: as wide as the button less 8,
        -- one line 10 high, set to the right (ActionButton.lua, UpdateHotkeys; the HotKey of the button's
        -- template). A name too long for it is cut there, as on a bar. It had no box, and ran over the icons
        -- beside it. His snip and words (2026-12-03, "Mouse Button 4" across three icons): "can you just follow
        -- the game defaults?" A pad's symbol is a picture and keeps its own size.
        -- On icons larger than the game's own the words stay the bar's size (F.Words), and so does that box: the
        -- 8 and the 10 are the bar's, in the words' own measure.
        if symbol then
            frame.key:SetSize(0, 0)
        else
            frame.key:SetSize(math.max(1, frame:GetWidth() - Art.KEY_IN * scale), Art.KEY_H * scale)
        end
        frame.key:SetText(text)
    end
end

-- the flyout's chosen icon on its bar button: over the button's own icon,
-- under its key text and its cooldown; none chosen shows the button's own.
-- With "Show the last used ability on its button" (F.ShowLast), the icon picked from it last, once there is one.
local function Face(unit)
    local host, face = unit.host, unit.face
    local last = host and F.LastEntry(unit)
    local icon = host and ((last and F.Icon(last)) or (unit.flyout and unit.flyout.icon))
    -- one that cannot be used as it stands: the button's own picture, to be drawn red over it (F.LastLook)
    if host and not icon and F.Broken(unit.flyout) then
        local lead = unit.flyout.main or unit.flyout.entries[1]
        icon = lead and F.Icon(lead) or nil
    end
    if unit.mask then
        face:RemoveMaskTexture(unit.mask)
        unit.mask = nil
    end
    if not icon then
        face:Hide()
        F.LastLook(unit)
        return
    end
    local own = host.icon or host.Icon
    if type(own) ~= "table" or type(own.GetDrawLayer) ~= "function" then own = nil end
    local layer, level = "BACKGROUND", 0
    if own then layer, level = own:GetDrawLayer() end
    face:SetParent(host)
    face:SetDrawLayer(layer, math.min(7, (level or 0) + 1))
    face:ClearAllPoints()
    face:SetAllPoints(own or host)
    face:SetTexture(icon)
    -- cut to the button's shape where the button has one
    local mask = host.IconMask
    if type(mask) == "table" and type(mask.GetObjectType) == "function" then
        face:AddMaskTexture(mask)
        unit.mask = mask
    end
    face:Show()
    F.LastLook(unit)
end
F.Face = Face

-- The flyout's name on its bar button: where the game writes a macro's name, and in its lettering. A
-- name the game has written there itself (the button's own macro) gives way while the flyout has one.
-- His words (2026-11-22): "we need ability to put a name to the icon too, just like we can with macros."
local function Named(unit)
    local host, label = unit.host, unit.label
    local name = host and unit.flyout and unit.flyout.name
    -- the game's own text is seen again on a button this left, or whose flyout has no name any more
    -- (as it was seen before: another addon may have dimmed or hidden it)
    if unit.under then
        unit.under:SetAlpha(unit.underAlpha or 1)
        unit.under, unit.underAlpha = nil, nil
    end
    if type(name) ~= "string" or name == "" then
        label:Hide()
        return
    end
    local theirs = host.Name
    if type(theirs) ~= "table" or type(theirs.GetObjectType) ~= "function" then theirs = nil end
    label:SetParent(host)
    label:ClearAllPoints()
    if theirs then
        label:SetFontObject(theirs:GetFontObject() or NAME_FONT)
        label:SetAllPoints(theirs)
        unit.under, unit.underAlpha = theirs, theirs:GetAlpha()
        theirs:SetAlpha(0)
    else
        -- a bar button with no such text of its own: at its foot, as wide as the button
        label:SetFontObject(NAME_FONT)
        label:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 0, NAME_UP)
        label:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, NAME_UP)
    end
    label:SetText(name)
    label:Show()
end

-- A name for the flyout, as a macro has one: written on its bar button. An empty one takes it away.
function F.SetName(flyout, text)
    -- in a fight too: the name is written on the button, and no frame is touched for it
    if not flyout then return false end
    local name = ""
    if type(text) == "string" then
        -- as the game does with a macro's name
        name = text:gsub('"', "")
        name = name:match("^%s*(.-)%s*$")
    end
    if name == "" then name = nil end
    flyout.name = name
    local unit = Run(flyout).unit
    if unit then Named(unit) end
    return true
end
F.NAME_LETTERS = NAME_LETTERS

-- Words of the player's own for the tooltip of a flyout's bar button, in place of the tooltip of what the
-- button holds; none, and the button's own tooltip shows as ever.
-- A player's ask, passed on by him (2026-11-30): "when hovering over the initial button on the flyout, it's
-- showing the tooltip for whatever was there before turned into a flyout. You already allow changing the icon
-- & button text, can you have it so you can also set the shown tooltip text". His own, of the window: "maybe
-- have tabs on the side, and have an \"Advanced settings\" cogwheel tab", "for things like tooltip info".
-- What the button's tooltip is: "ability" (the tooltip of what the button holds, as ever), "name" (the flyout's
-- name alone, as a macro with only an icon shows its name; with no name, no tooltip at all), or "text" (words of
-- the player's own, under the name).
-- His words (2026-11-30): "but the advanced tootlip has no way to show nothing like a regular macro with just
-- icon selected does?"
F.TIP_LETTERS = 200
function F.TipMode(flyout)
    if not flyout then return "ability" end
    if flyout.tipMode == "name" then return "name" end
    if type(flyout.tip) == "string" and flyout.tip ~= "" then return "text" end
    return "ability"
end
-- the words of the player's own, where those are the tooltip
function F.Tip(flyout)
    if F.TipMode(flyout) == "text" then return flyout.tip end
end
function F.SetTip(flyout, mode, text)
    if not flyout then return false end
    flyout.tipMode, flyout.tip = nil, nil
    if mode == "name" then
        flyout.tipMode = "name"
    elseif mode == "text" then
        local words = ""
        -- no codes of the game's own (colors, links, pictures) are taken from what is typed
        if type(text) == "string" then words = text:gsub("|", ""):match("^%s*(.-)%s*$") end
        flyout.tip = words ~= "" and words or nil
    end
    return true
end

-- the "?" icon, as for a macro, means the ability's own icon
local QUESTION = 134400

function F.SetIcon(flyout, icon)
    if icon == QUESTION then icon = nil end
    flyout.icon = icon
    -- a picture chosen after one of its icons was (F.Lead, in a fight): the picture is what was asked for last
    Run(flyout).lead = nil
    local unit = Run(flyout).unit
    if unit then Face(unit) end
end

-- a right-click on a flyout's bar button opens the icon window
-- while keys are being set, a hover on the bar button opens its flyout
-- Another of a flyout's own icons goes onto its bar button, in the place of the one there. The button
-- then is that one: its icon, tooltip, cooldown and count, shown by the game itself. What was there
-- stays in the flyout, and the first one so replaced is remembered as the button's own, for a reset.
function F.Lead(flyout, entry)
    if not (list and flyout and entry) or flyout.auto or Run(flyout).lost then return false end
    -- In a fight the game lets nothing be put on a bar button. The button shows that icon's picture at once, as it
    -- does out of a fight, and holds the ability itself once the fight is over (F.Settle).
    if InCombatLockdown() then
        local state = Run(flyout)
        if flyout.main and Same(flyout.main, entry) then
            flyout.icon, state.lead = nil, nil
        else
            flyout.icon, state.lead = F.Icon(entry), Copy(entry)
            pending = true
        end
        if state.unit then Face(state.unit) end
        return true
    end
    local host = Bars.Named(flyout.host)
    local slot = host and Bars.Slot(host)
    if not slot then return false end
    flyout.icon = nil
    local was = flyout.main
    if was and Same(was, entry) then
        F.Apply()
        return true
    end
    ClearCursor()
    Pickup(entry)
    if not GetCursorInfo() then return false, TEXT.noPick end
    flyout.main = Copy(entry)
    PlaceAction(slot)
    ClearCursor()
    if was and not flyout.first then flyout.first = Copy(was) end
    if flyout.first and Same(flyout.first, entry) then flyout.first = nil end
    ns.Log(("lead: %s now holds %s:%s of its flyout"):format(tostring(flyout.host), tostring(entry.kind),
        tostring(entry.id)))
    F.Apply()
    return true
end
-- The one a flyout's bar button is led by, as the player sees it: the one picked for it in a fight, which the
-- button shows and holds once the fight is over, else the one the button holds.
function F.Leading(flyout)
    if not flyout then return nil end
    return Run(flyout).lead or flyout.main
end

-- A flyout's bar button lifted onto the cursor. The game puts on the cursor the ability the button really held,
-- and draws that one's picture there; the button showed the flyout's own picture: the icon picked from it last
-- (F.ShowsLast), or a picture chosen for it that is one of its icons'. The cursor is given that icon instead, so
-- what is carried looks as the button did, and it is the button's own from here on: set down, the button holds
-- it, under the same picture. What the button held stays in the flyout where it is one of its icons.
-- His recordings and words (2026-12-03): "why.... is the icon... changing while dragging.... the icon it's
-- changing to is afrom a spell that isnt even in the list!", and, of the same seen again: "does this look fixed
-- to you?" Out of a fight only: nothing is put on the cursor in one.
function F.Carry(flyout)
    if InCombatLockdown() or not flyout or flyout.auto or not flyout.main then return false end
    local shown
    local last = flyout.last
    if type(last) == "table" and F.ShowsLast(flyout) then
        for _, entry in ipairs(flyout.entries or {}) do
            if not shown and Same(entry, last) then shown = entry end
        end
    end
    if not shown and flyout.icon then
        for _, entry in ipairs(flyout.entries or {}) do
            if not shown and F.Icon(entry) == flyout.icon then shown = entry end
        end
    end
    local was = flyout.main
    if not shown or Same(shown, was) then return false end
    -- Onto the cursor in the place of what the game put there. Nothing is taken off the cursor first: a client
    -- that will not have it leaves the cursor as it was, and nothing is lost. Should the cursor be left empty
    -- all the same, what the button held is put back on it; and failing that too the flyout is said to be gone
    -- from the hand (second answer), so it waits for its ability and is not removed.
    Pickup(shown)
    local now = ns.Drop and ns.Drop.Carried()
    if not (now and Same(now, shown)) then
        if not GetCursorInfo() then Pickup(was) end
        local empty = not GetCursorInfo()
        ns.Log(("carry: the cursor did not take %s for %s; it %s"):format(Name(shown), Name(was),
            empty and "is empty: the flyout waits" or "holds what it held"))
        return false, empty
    end
    flyout.main = Copy(shown)
    if not flyout.first then flyout.first = Copy(was) end
    if Same(flyout.first, shown) then flyout.first = nil end
    ns.Log(("carry: the button of %s was lifted showing %s: the cursor holds that one, the flyout's own now")
        :format(Name(was), Name(shown)))
    return true
end

-- The button's own again: no icon of the player's choosing, and the ability it had before another of
-- the flyout's was put on it, when that one is still in the flyout.
function F.Reset(flyout)
    if not (list and flyout) then return false end
    -- in a fight: the picture at once, and the button's first ability back on it when the fight is over (F.Lead)
    if InCombatLockdown() then
        local state = Run(flyout)
        flyout.icon, state.lead = nil, nil
        local first = flyout.first
        for _, entry in ipairs(first and F.Full(flyout) or {}) do
            if Same(entry, first) then return F.Lead(flyout, entry) end
        end
        if state.unit then Face(state.unit) end
        return true
    end
    flyout.icon = nil
    local first = flyout.first
    for _, entry in ipairs(first and F.Full(flyout) or {}) do
        if Same(entry, first) then
            local ok, why = F.Lead(flyout, entry)
            flyout.first = nil
            return ok, why
        end
    end
    flyout.first = nil
    F.Apply()
    return true
end

local function HostSized(self)
    local _, unit = F.At(self:GetName())
    if unit then Remark(unit) end
end
local function HostEntered(self)
    if not (ns.Keys and ns.Keys.On()) then return end
    ns.Keys.Host()
    local _, unit = F.At(self:GetName())
    if unit and open ~= unit then F.Show(unit.index) end
end

local function HostClicked(self, button, down)
    if down then return end
    local flyout = F.At(self:GetName())
    -- the click its settings give to its window (as shipped the right: F.ClickDoes, as HOST_WRAP reads them)
    if not flyout or F.ClickDoes(flyout, button) ~= "win" then return end
    -- not with something carried: that click is for setting it down (in a fight the root is not told of it)
    if not root:GetAttribute("carrying") and not GetCursorInfo() then ns.Icon.Open(flyout) end
end

-- A bar button's click opens the flyout hung on it: wrapped once, and told which flyout at each click.
-- Out of a fight only: the game wraps nothing in one.
local function HostWrap(host, name)
    if wrapped[name] ~= nil or InCombatLockdown() then return end
    wrapped[name] = pcall(root.WrapScript, root, host, "OnClick", HOST_WRAP, CLICK_AFTER)
    if wrapped[name] then
        host:HookScript("PostClick", HostClicked)
        host:HookScript("OnEnter", HostEntered)
        host:HookScript("OnSizeChanged", HostSized)
        F.HoverHost(host, name)
    end
end

-- where the icon in place i starts, along the flyout from the bar button
function F.Slot(i) return Art.FIRST + (i - 1) * (Art.ICON + Art.NEXT) end
-- how far past its button's edge the arrow takes a drop
function F.GripReach() return GRIP_OUT + GRIP_H / 2 + F.GRIP_REACH end

-- an icon frame that far along its flyout; out of a fight only
function F.Put(unit, frame, out)
    local side = Art.SIDES[unit.way]
    frame:ClearAllPoints()
    frame:SetPoint(side.point, unit.menu, side.point, side.x * out, side.y * out)
end
-- icon i in its place: along the strip, or on its spot around the button
function F.Seat(unit, frame, i)
    if not unit.radial then return F.Put(unit, frame, F.Slot(i)) end
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", unit.menu, "CENTER", F.RingSpot(unit.spots and unit.spots[i] or i, unit.reach))
end

-- a unit placed, sized and turned for its bar
-- the ways a flyout can lie along each side of its button
local ACROSS = {
    UP = { "LEFT", "RIGHT" }, DOWN = { "LEFT", "RIGHT" },
    LEFT = { "UP", "DOWN" }, RIGHT = { "UP", "DOWN" },
}
F.ACROSS = ACROSS

-- A flyout's shape: the side of its button it opens on, the way its icons
-- run, and, lying along that side, whether it is centered on the button
-- (else its first icon is by the button and the rest run on). The player's
-- own choice; with none, straight out the bar's way.
function F.Shape(flyout, auto)
    local side = flyout.side
    if not Art.SIDES[side] then return auto, auto, false end
    for _, across in ipairs(ACROSS[side]) do
        if across == flyout.run then return side, across, flyout.mid == true end
    end
    return side, side, false
end

-- The flyout is in its bar's layer, just over every bar button of that layer, so a window that is
-- over the bars is over the flyout too. (It used to be in the layer of the game's own flyout, over
-- most windows, and showed through them.) The game lifts the bars for a spell on the cursor: the
-- flyout goes with them.
-- Over the buttons means over what they hold as well: the game keeps a button's key and count
-- texts on a frame of their own, 500 levels up, and a flyout only just over the buttons had the key
-- of the button under it showing through its icon (his snip, 2026-11-22: "keybinds from abilities
-- under a flyout show through the flyout").
-- The highest of a layer's bar buttons and of what they hold is read once for all the flyouts gone through in one
-- pass (F.tops, kept by Layers and by a laying out for as long as their pass lasts), among the buttons known
-- already. It was read anew for each flyout, twice at every ability picked up and at every one set down, and at
-- every laying out: with fourteen flyouts, every bar button and its children asked fourteen times over. His
-- words (2026-12-07), with a report of nineteen stutters of 64 to 124 ms in ten seconds and megabytes of Lua data
-- made in each: "massive stutters when moving things around on bars". Read on his client (/ffdev drag): frames
-- of 30 to 90 ms of the addon's after each such move, outside every step that was clocked.
local OVER_BARS = 20
local function Layer(unit)
    local host, menu = unit.host, unit.menu
    if not (host and menu) or InCombatLockdown() then return end
    local strata = host:GetFrameStrata()
    local tops = F.tops or {}
    local top = tops[strata]
    if not top then
        top = 0
        for _, button in ipairs(Bars.Known() or Bars.All()) do
            if button:GetFrameStrata() == strata then
                top = math.max(top, button:GetFrameLevel())
                -- frames that are not ours are asked through a plain frame's own calls
                for _, held in ipairs({ UIParent.GetChildren(button) }) do
                    if UIParent.GetFrameStrata(held) == strata then
                        top = math.max(top, UIParent.GetFrameLevel(held))
                    end
                end
            end
        end
        tops[strata] = top
    end
    menu:SetFrameStrata(strata)
    menu:SetFrameLevel(math.max(top, host:GetFrameLevel()) + OVER_BARS)
end
local function Layers()
    F.tops = {}
    for f = 1, used do Layer(units[f]) end
    F.tops = nil
end

-- Where a flyout and its grip hang on their button: kept for the secure code that hangs them on
-- another button in a fight (it cannot ask a frame for this in a fight).
local function Hung(unit)
    local f = unit.index
    root:SetAttribute("gover", GRIP_OVER)
    local point, _, to, x, y = unit.opener:GetPoint(1)
    root:SetAttribute("gp" .. f, point)
    root:SetAttribute("grp" .. f, to or point)
    root:SetAttribute("gx" .. f, x or 0)
    root:SetAttribute("gy" .. f, y or 0)
    point, _, to, x, y = unit.menu:GetPoint(1)
    root:SetAttribute("mp" .. f, point)
    root:SetAttribute("mrp" .. f, to or point)
    root:SetAttribute("mx" .. f, x or 0)
    root:SetAttribute("my" .. f, y or 0)
end

-- Where each icon stands in its flyout, and which icon stands there: kept for the secure code that
-- moves icons in a fight.
local function Spotted(unit, frame, i)
    local at = unit.index .. "_" .. i
    local point, _, to, x, y = frame:GetPoint(1)
    root:SetAttribute("sp" .. at, point)
    root:SetAttribute("srp" .. at, to or point)
    root:SetAttribute("sx" .. at, x or 0)
    root:SetAttribute("sy" .. at, y or 0)
    root:SetAttribute("at" .. at, frame:GetName())
    frame:SetAttribute("fffly", unit.index)
    frame:SetAttribute("ffspot", i)
end

local function Lay(unit)
    local flyout, host = unit.flyout, unit.host
    local way, runs = Bars.Way(host)
    local scale = Bars.Scale(host)
    -- At login the bars are not placed yet, and a login in a fight cannot
    -- be laid again: the way and scale last used on this button stand in.
    local last = not ready and Laid()[flyout.host]
    if last and Art.SIDES[last.way] then way, runs, scale = last.way, "as last laid", last.scale or scale end
    local sideName, runName, centered = F.Shape(flyout, way)
    local side, along, count = Art.SIDES[sideName], Art.SIDES[runName], #flyout.entries
    -- the strip stands or lies by the way its icons run; the grip and arrow go by the button's side
    local upright, edge = along.x == 0, side.x == 0
    local long = Art.FIRST + count * Art.ICON + (count - 1) * Art.NEXT + Art.PAD
    local opener, menu = unit.opener, unit.menu
    unit.way, unit.side, unit.barWay, unit.runs, unit.mid = runName, sideName, way, runs, centered
    -- On a bar of gamepad mode, with no shape of the player's own: around the button, as the pad's
    -- buttons lie around its middle.
    unit.radial = flyout.side == nil and Bars.Pad(host) and F.Around()
    -- the button's child: shows and hides with its bar
    opener:SetParent(host)
    opener:SetScale(Bars.Size(host))
    unit.grown = 1
    opener:SetFrameStrata(host:GetFrameStrata())
    opener:SetFrameLevel(host:GetFrameLevel() + GRIP_OVER)
    opener:ClearAllPoints()
    opener:SetSize(edge and GRIP_W or GRIP_H, edge and GRIP_H or GRIP_W)
    opener:SetPoint("CENTER", host, side.to, side.x * GRIP_OUT, side.y * GRIP_OUT)
    -- In a fight only the arrow may take a drop that adds to the flyout, and the plus stands past its tip,
    -- where it stands out of one: the arrow takes a drop that far out. His snips (2026-11-23): "'+' still
    -- getting compressed lower in combat". A click there opens the flyout, as one on the arrow does.
    local reach = F.GRIP_REACH
    opener:SetHitRectInsets(side.x < 0 and -reach or 0, side.x > 0 and -reach or 0, side.y > 0 and -reach or 0,
        side.y < 0 and -reach or 0)
    unit.arrow:ClearAllPoints()
    unit.arrow:SetPoint(side.to, host, side.to, side.x * ARROW_OUT, side.y * ARROW_OUT)
    unit.glow:ClearAllPoints()
    unit.glow:SetPoint("TOPLEFT", host, "TOPLEFT", -Art.GLOW, Art.GLOW)
    unit.glow:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", Art.GLOW, -Art.GLOW)
    unit.ring:ClearAllPoints()
    unit.ring:SetPoint("TOPLEFT", host, "TOPLEFT")
    unit.ring:SetSize(Art.RING_W, Art.RING_H)
    Arrow(unit, "arrow")
    -- Around its button a flyout has no way it opens: four dots mark its button, where an arrow would
    -- seem to name a button of the D-pad.
    Art.LayDots(unit.dots, host, unit.radial)
    unit.arrow:SetShown(not unit.dots.shown)
    opener:Show()
    -- the bar's scale times the size picked for it (1 is the game's own): its own, else the one for every flyout
    menu:SetScale(scale * F.Size(flyout))
    Layer(unit)
    menu:ClearAllPoints()
    if unit.radial then
        -- the first ring a step off the button, in the menu's own measure; the frame holds two rings,
        -- and a third when icons stand on it
        unit.reach = F.RingReach(flyout)
        unit.spots = Spots(flyout.entries)
        local rings = math.max(2, F.Rings(TopSpot(flyout.entries)))
        local span = 2 * (unit.reach + (rings - 1) * (Art.ICON + RING_GAP) + Art.ICON / 2)
        menu:SetPoint("CENTER", host, "CENTER")
        menu:SetSize(span, span)
        Art.HideStrip(unit.strip)
        -- the plate, where wanted, and the button's icon at its middle, as large as the button
        Art.LayDisc(unit.plate, menu, F.Plate() and F.Back(flyout)
            and F.PlateReach(TopSpot(flyout.entries), unit.reach) or nil)
        unit.hub:SetShown(unit.plate.radius ~= nil)
        unit.hub:SetScale(Art.BUTTON / F.Size(flyout) / Art.ICON)
        unit.hub.icon:SetTexture(flyout.icon or (flyout.main and F.Icon(flyout.main)) or nil)
    elseif sideName == runName or centered then
        -- straight out, or lying along the side with its middle at the button's middle
        menu:SetPoint(side.point, host, side.to, -side.x * Art.OVERLAP, -side.y * Art.OVERLAP)
    else
        -- lying along the button's side: its first icon by the button, the rest running on
        local mine, its = along.point .. side.point, along.point .. side.to
        if edge then mine, its = side.point .. along.point, side.to .. along.point end
        menu:SetPoint(mine, host, its, -side.x * Art.OVERLAP, -side.y * Art.OVERLAP)
    end
    if not unit.radial then
        Art.LayDisc(unit.plate, menu, nil)
        unit.hub:Hide()
        menu:SetSize(upright and Art.STRIP or long, upright and long or Art.STRIP)
        -- lying along the side, neither end opens onto the button: both are closed
        Art.LayStrip(unit.strip, menu, runName, sideName ~= runName)
        if not F.Back(flyout) then Art.HideStrip(unit.strip) end
    end
    Art.Fade(unit.strip, unit.plate, F.BackAlpha(flyout))

    for i, frame in ipairs(unit.entries) do
        local entry = flyout.entries[i]
        frame.entry, frame.flyout = entry, flyout
        F.Words(frame)
        F.Seat(unit, frame, i)
        Spotted(unit, frame, i)
        local how, attribute, casts
        if entry then how, attribute, casts = F.Casting(entry) end
        frame:SetAttribute("type", how)
        frame:SetAttribute("spell", nil)
        frame:SetAttribute("item", nil)
        frame:SetAttribute("macro", nil)
        frame:SetAttribute("toy", nil)
        frame:SetAttribute("macrotext", nil)
        frame:SetAttribute("outfit-index", nil)
        frame:SetAttribute("action", nil)
        if entry then
            frame:SetAttribute(attribute, casts)
            frame.icon:SetTexture(F.Icon(entry))
        end
        local help, harm = Leaning(entry)
        frame:SetAttribute("fhelp", help)
        frame:SetAttribute("fharm", harm)
        -- its name in what the flyout holds, for the secure code (a macro by its place in the list)
        local marked = entry and entry.id
        if entry and entry.kind == "macro" then marked = Macros.Find(entry) end
        frame:SetAttribute("ffmark", marked and (entry.kind .. ":" .. tostring(marked)) or nil)
        frame:SetShown(entry ~= nil)
        -- Its reach takes in half the space to its neighbor at each end, so that what is let go between two icons
        -- lands on one of them (the secure code tells the side, F.WHERE). The game's own flyout takes the mouse
        -- over its whole strip (SpellFlyout.xml), where ours lets it through between its icons. Around a button,
        -- the icon alone.
        local half = unit.radial and 0 or Art.NEXT / 2
        local across, up = upright and 0 or -half, upright and -half or 0
        frame:SetHitRectInsets(across, across, up, up)
    end
    Face(unit)
    Named(unit)
    State(unit)
    root:SetAttribute("count" .. unit.index, count)
    -- for an icon added in a fight: what the flyout holds (a macro by its place in the list, as the
    -- cursor names it), how many more it takes, and how its strip grows by one
    local whole, holds = flyout.all or flyout.entries, { "" }
    for _, entry in ipairs(whole) do
        local id = entry.id
        if entry.kind == "macro" then id = Macros.Find(entry) end
        if id then holds[#holds + 1] = entry.kind .. ":" .. tostring(id) end
    end
    holds[#holds + 1] = ""
    root:SetAttribute("holds" .. unit.index, table.concat(holds, ";"))
    for _, entry in ipairs(whole) do
        if entry.kind == "item" and Bars.OwnToy(entry.id) then root:SetAttribute("toy" .. entry.id, true) end
    end
    root:SetAttribute("room" .. unit.index, MAX - #whole)
    root:SetAttribute("mup" .. unit.index, upright or nil)
    -- the way its icons run, for where on an icon something is let go in a fight (F.WHERE)
    root:SetAttribute("mway" .. unit.index, runName)
    root:SetAttribute("mlong" .. unit.index, long)
    root:SetAttribute("mstep" .. unit.index, Art.ICON + Art.NEXT)
    root:SetAttribute("auto" .. unit.index, flyout.auto and true or nil)
    unit.placed = Bars.Placed(host)
    unit.spotWay, unit.spotX, unit.spotY, unit.spotWide, unit.spotScale = Bars.Spot(host)
    if ready then Laid()[flyout.host] = { way = way, scale = scale } end
    Hung(unit)
    -- one that fills itself, or stands around its button, has no icon moved in a fight
    local still
    if unit.radial or flyout.auto then still = true end
    root:SetAttribute("still" .. unit.index, still)
    -- a flyout whose key casts its icons in turn: its key's button, and what that casts (Core/Order.lua)
    if F.OrderLay then F.OrderLay(unit) end
    F.SetsLay(unit)
end

-- Before 1.1.4 each flyout on the bars had a heading in the game's key menu with a row for each of six
-- spots (flyout.number said which heading). Those rows are no longer listed. A key someone set on one
-- becomes that icon's own key, once: it goes on working, and it can be seen and changed where an
-- icon's own key is set, by a hover in Quick Keybind Mode. The old row keeps its key in the game's
-- bindings: nothing of the game's is rewritten.
local function Carry()
    for _, flyout in ipairs(list or {}) do
        local n = flyout.number
        if n ~= nil then
            if type(n) == "number" then
                for i = 1, Binds.PLACES do
                    local entry = flyout.entries[i]
                    local key, pad = Binds.Spot(n, i)
                    if entry and key and entry.key == nil then entry.key = key end
                    if entry and pad and entry.pad == nil then entry.pad = pad end
                end
            end
            flyout.number = nil
        end
    end
end

-- the keys that open a flyout: its bar button's own
local function OpenKeys(unit)
    local keys, hold = {}, HoldKeys()
    -- asleep on a page of the bar out of view (F.PAGE): none
    if not unit.host then return keys end
    for _, key in ipairs(Bars.Keys(unit.host)) do
        if not hold[key] then keys[#keys + 1] = key end
    end
    return keys
end

-- What the secure code has to know of every bar button, should a flyout's ability be dropped on it
-- in a fight: its slot, and its keys. Written only where it changed, and the keys read only when the
-- key map did. Each button's drop is wrapped once, and its click, which opens whatever flyout the
-- secure code hangs on it. None of it during the login: the buttons are looked
-- for once the bars have settled, and after that a button new to the bars is taken up when the list of
-- them is next read for something else.
local reached, dropWrapped, reachedKeys = {}, {}, nil
local reachList, reachSeen
local function Reach()
    if not ready then return end
    local read = Bars.Known()
    if reachList == nil then
        -- This first reading, made once the bars have settled, is kept as the reading of the bar buttons for
        -- all else (Bars.Known): the marks at a pickup go by it, and read nothing anew (UI/Drop.lua).
        reachList = Bars.All(true)
    elseif read and read ~= reachSeen then
        reachList = read
    end
    reachSeen = read
    local parts = {}
    for action, keys in pairs(Bars.KeyMap()) do parts[#parts + 1] = action .. "=" .. table.concat(keys, ",") end
    for key in pairs(HoldKeys()) do parts[#parts + 1] = "hold=" .. key end
    table.sort(parts)
    local now = table.concat(parts, ";")
    local same = now == reachedKeys
    reachedKeys = now
    for _, button in ipairs(reachList) do
        local name = button:GetName()
        if name then
            local known = reached[name]
            if not known then
                known = {}
                reached[name] = known
            end
            local slot = Bars.Slot(button)
            if known.slot ~= slot then
                known.slot = slot
                root:SetAttribute("slot-" .. name, slot)
            end
            if not same or known.keys == nil then
                local keys = OpenKeys({ host = button })
                local text = table.concat(keys, " ")
                if known.keys ~= text then
                    known.keys = text
                    for i, key in ipairs(keys) do root:SetAttribute("bkey-" .. name .. "_" .. i, key) end
                    root:SetAttribute("bkeys-" .. name, #keys)
                end
            end
            if dropWrapped[name] == nil and not InCombatLockdown() then
                dropWrapped[name] = pcall(root.WrapScript, root, button, "OnReceiveDrag", DROP_BEFORE, DROP_AFTER)
                -- and its drag: a flyout lifted off it in a fight comes off the button at once (F.HOST_LIFT)
                known.lift = pcall(root.WrapScript, root, button, "OnDragStart", [[return "message", "lift"]],
                    F.HOST_LIFT)
            end
            HostWrap(button, name)
        end
    end
end
F.DropWrapped = function(name) return dropWrapped[name] == true end
F.LiftWrapped = function(name) return reached[name] ~= nil and reached[name].lift == true end

-- Each button's keys click its opener, read fresh. Each flyout's picks are
-- listed for the snippet, also under the modifiers of a key that can be held.
local function Rebind()
    ClearOverrideBindings(root)
    Bars.KeyMap(true)
    -- the keys of the game's own bar buttons, read with none of the addon's own bound
    F.OtherKeys()
    for f = 1, used do
        local unit = units[f]
        local mods, plain, listed = {}, {}, 0
        local function List(key, i)
            listed = listed + 1
            root:SetAttribute("pkey" .. f .. "_" .. listed, key)
            root:SetAttribute("pentry" .. f .. "_" .. listed, ENTRY .. f .. "_" .. i)
            root:SetAttribute("pspot" .. f .. "_" .. listed, i)
        end
        unit.picks = Picks(unit)
        -- With "Automatically keybind flyouts" off for it, its icons are given no key: the mouse picks them, and in
        -- gamepad mode the controller's buttons (F.Bind)
        local bound = F.Bind(unit.flyout)
        for i, pick in ipairs(unit.picks) do
            for _, key in ipairs(bound and { pick.key, pick.pad } or { pick.pad }) do
                List(key, i)
                plain[key] = true
            end
        end
        unit.keys = OpenKeys(unit)
        -- An opener key with a modifier: while the modifier is held, a plain pick key arrives
        -- under it, so the picks are bound under it too. That goes for the opener's own key:
        -- pressed again with the flyout open it picks its spot, as a plain key does (a shoulder
        -- and D-pad down opens, the same again picks the spot D-pad down stands for).
        for _, key in ipairs(unit.keys) do
            local mod = key:match("^(.*%-).")
            if mod then mods[mod] = true end
        end
        for mod in pairs(mods) do
            for i, pick in ipairs(unit.picks) do
                for _, base in ipairs(bound and { pick.key, pick.pad } or { pick.pad }) do
                    local under = mod .. base
                    if not base:find("-", 1, true) and not plain[under] then
                        List(under, i)
                        plain[under] = true
                    end
                end
            end
        end
        -- For the secure code, which writes the pick keys afresh when an icon is taken off, put back or
        -- added in a fight: each spot's key and pad button (those it has when its icon has none of its
        -- own), each icon's own, and the modifiers of the flyout's own keys.
        unit.defaults = Defaults(unit)
        for i = 1, MAX do
            local d = unit.defaults[i] or {}
            root:SetAttribute("xkey" .. f .. "_" .. i, bound and d.key or nil)
            root:SetAttribute("xpad" .. f .. "_" .. i, d.pad)
        end
        for i, frame in ipairs(unit.entries) do
            local entry, pick = frame.entry, unit.picks[i]
            local key, pad
            if bound and entry and pick and entry.key ~= nil and entry.key == pick.key then key = pick.key end
            if entry and pick and entry.pad ~= nil and entry.pad == pick.pad then pad = pick.pad end
            frame:SetAttribute("ffkey", key)
            frame:SetAttribute("ffpad", pad)
        end
        local modList = {}
        for mod in pairs(mods) do modList[#modList + 1] = mod end
        table.sort(modList)
        for j, mod in ipairs(modList) do root:SetAttribute("mod" .. f .. "_" .. j, mod) end
        root:SetAttribute("mods" .. f, #modList)
        for i, key in ipairs(unit.keys) do
            -- a key that is a pick while open says so in its click's name: held, it is kept from its
            -- icon until it is let go, so that its release comes to the opener
            local how = plain[key] and ("own" .. i) or "LeftButton"
            root:SetAttribute("okey" .. f .. "_" .. i, key)
            root:SetAttribute("obtn" .. f .. "_" .. i, how)
            -- a flyout whose key casts its icons in turn: the button that casts them (Core/Order.lua), as BIND has it
            local caster = root:GetAttribute("caster" .. f)
            SetOverrideBindingClick(root, true, key, caster or (OPENER .. f), caster and "LeftButton" or how)
        end
        root:SetAttribute("pkeys" .. f, listed)
        root:SetAttribute("okeys" .. f, #unit.keys)
        Labels(unit)
    end
    Reach()
    menuKeys = Binds.State()
    quiet = math.max(quiet, GetTime() + 0.5)
end

local function Signature()
    local parts = {}
    for f = 1, used do parts[f] = table.concat(units[f].keys, " ") end
    parts[#parts + 1] = menuKeys or ""
    return table.concat(parts, "|")
end

-- keys changed elsewhere: a new one shows at once,
-- one taken off hides under ours, so bind afresh
local function Rekey()
    rekey = nil
    Bars.KeyMap(true)
    local grown = false
    for f = 1, used do
        if #OpenKeys(units[f]) ~= #units[f].keys then grown = true end
    end
    -- a key set or taken off in the game's key menu counts at once
    if Binds.State() ~= menuKeys then grown = true end
    -- and so does a bar button's key that is another's now, with the setting on that takes those keys
    if F.AnyOn(F.Other) and F.OtherStale() then grown = true end
    if not grown and GetTime() < patient then return end
    local was = Signature()
    Carry()
    Rebind()
    if Signature() == was then
        idle = idle + 1
        patient = GetTime() + math.min(300, 5 * 2 ^ idle)
    else
        idle, patient = 0, 0
        Tell("rekey")
    end
end

-- the spell a macro stands for just now, by the game's own word; nil when it names none
function F.Stands(entry)
    local spell = GetMacroSpell and GetMacroSpell(Macros.Ref(entry))
    if Hidden(spell) or type(spell) ~= "number" then return nil end
    return spell
end

-- A spell's name, its rank and its number, for telling the ranks of one spell: of a spell, and of a
-- macro that stands for one. Nil for anything else.
local function RankOf(entry)
    local spell
    if entry.kind == "spell" then
        spell = entry.id
    elseif entry.kind == "macro" then
        spell = F.Stands(entry)
    end
    if not spell then return nil end
    local name = C_Spell.GetSpellName and C_Spell.GetSpellName(spell)
    if Hidden(name) or type(name) ~= "string" or name == "" then return nil end
    local sub = C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(spell)
    if Hidden(sub) or type(sub) ~= "string" then return name, nil, spell end
    return name, tonumber(sub:match("%d+")), spell
end

-- The ranks of one spell stand in rank order, in the places they hold
-- between them, whichever of them the button has. The rest stay put.
local function Order(entries)
    local groups = {}
    for place, entry in ipairs(entries) do
        local name, rank, spell = RankOf(entry)
        if name then
            local group = groups[name]
            if not group then
                group = { places = {}, members = {}, ranked = true }
                groups[name] = group
            end
            group.places[#group.places + 1] = place
            group.members[#group.members + 1] = { entry = entry, rank = rank, spell = spell, at = place }
            if not rank then group.ranked = false end
        end
    end
    local changed = false
    for _, group in pairs(groups) do
        if #group.members > 1 then
            -- by the rank the game names for each; where it names none, by the spells' own numbers
            for _, member in ipairs(group.members) do
                member.key = member.spell
                if group.ranked then member.key = member.rank end
            end
            table.sort(group.members, function(a, b)
                if a.key ~= b.key then return a.key < b.key end
                return a.at < b.at
            end)
            local shifted = false
            for k, place in ipairs(group.places) do
                local entry = group.members[k].entry
                if entries[place] ~= entry then entries[place], shifted = entry, true end
            end
            if shifted then
                changed = true
                ns.Log(("ranks: %d of one spell put in order by %s"):format(#group.members,
                    group.ranked and "the ranks the game names" or "the spells' own numbers"))
            end
        end
    end
    return changed
end

-- The whole of a flyout. One set to show only what the player has keeps
-- the whole in `all` while it is in use, and shows the rest as its entries.
local function Full(flyout) return flyout.all or flyout.entries end
F.Full = Full

-- An item the player has none of; a spell, a macro, a mount or a pet is never lacking, nor a toy of the
-- player's own: it is kept in the Toy Box, and the bags hold none of it. Until 1.1.6 a toy was left out
-- the moment it was added, and dropped again it was refused as one the flyout held already.
local function Lacks(entry)
    if entry.kind ~= "item" or not C_Item.GetItemCount then return false end
    if Bars.OwnToy(entry.id) then return false end
    local count = C_Item.GetItemCount(entry.id)
    if Hidden(count) or type(count) ~= "number" then return false end
    return count == 0
end

-- what a flyout shows of its whole when it leaves out what the player lacks
function F.Held(flyout)
    local out = {}
    for _, entry in ipairs(Full(flyout)) do
        if not Lacks(entry) then out[#out + 1] = entry end
    end
    return out
end

-- the shown ones were put in a new order: the whole takes it, the hidden ones staying where they are
local function Mirror(flyout)
    local all = flyout.all
    if not all then return end
    local shown, k = {}, 0
    for _, entry in ipairs(flyout.entries) do shown[entry] = true end
    for place, entry in ipairs(all) do
        if shown[entry] then
            k = k + 1
            all[place] = flyout.entries[k]
        end
    end
end

-- saved data holds the whole of every flyout, as its entries
local function Whole(flyouts)
    for _, flyout in ipairs(flyouts or {}) do
        if type(flyout) == "table" and type(flyout.all) == "table" then flyout.entries, flyout.all = flyout.all, nil end
    end
end

-- lays every flyout on its button; waits out a fight
function F.Apply()
    if InCombatLockdown() then
        pending = true
        return false
    end
    pending, F.late = nil, nil
    -- the macro list is read afresh for every laying out
    Macros.Changed()
    Build()
    -- what was picked last from each flyout, before its icons are laid anew
    F.KeepLast()
    CastSettings()
    for _, unit in ipairs(units) do
        if unit.shuffled then
            -- moved by the secure code in a fight: in the order they were made in again, laid below
            local frames = unit.entries
            unit.entries, unit.shuffled = {}, nil
            for _, frame in ipairs(frames) do
                unit.entries[frame.made] = frame
                frame.entryIndex = frame.made
            end
        end
    end
    for _, unit in ipairs(units) do unit.menu:Hide() end
    root:SetAttribute("open", nil)
    -- no key counts as held or pressed across a layout
    root:Execute("armed, held, picked = nil, nil, nil")
    local taken, leads, pages, sleeping = {}, {}, {}, {}
    used = 0
    -- the bars' layers are read once for every flyout laid here (Layer)
    F.tops = {}
    for _, flyout in ipairs(list or {}) do
        -- one that fills itself: what is in the bags now
        if flyout.auto and ns.Auto then
            flyout.entries = (ns.Auto.Entries(flyout.auto))
        else
            -- ranks kept in order, and items of none left out: its own word on each, else the one for every flyout
            local full = Full(flyout)
            if F.Ranked(flyout) then Order(full) end
            flyout.have = nil
            if F.Hiding(flyout) then
                -- only what the player has now; the whole is kept beside it
                flyout.all = full
                flyout.entries = F.Held(flyout)
            elseif flyout.all then
                flyout.entries, flyout.all = full, nil
            end
        end
        local state = Run(flyout)
        local name = flyout.host
        local host = not state.lost and Bars.Named(name)
        state.unit = nil
        -- On a button of Action Bar 1 that the bar turns by its page, its ability on one of the button's
        -- pages: laid on its button whichever page is in view, asleep while its own is not (no arrow, no
        -- key, a click there for the bar), for the secure code to wake the moment the bar turns to its
        -- page (F.PAGE).
        local slots, sleeps = F.PageSlots(flyout), false
        if slots and #slots > 0 then
            host = Bars.Named(name)
            sleeps = host ~= nil and Bars.Slot(host) ~= slots[1]
            state.lost = nil
        end
        if host and #flyout.entries > 0 and (sleeps or not taken[name]) then
            used = used + 1
            local unit = Unit(used)
            unit.flyout, unit.host, unit.asleep = flyout, host, nil
            state.unit = unit
            Lay(unit)
            -- its click opens the flyout (wrapped already, with every bar button's, once the bars settled)
            HostWrap(host, name)
            local last = F.LastIcon(unit)
            root:SetAttribute("last" .. used, last and last:GetName() or nil)
            for _, slot in ipairs(slots or {}) do pages[slot] = used end
            root:SetAttribute("pslot" .. used, slots and slots[1] or nil)
            if sleeps then
                unit.asleep, unit.host = true, nil
                unit.opener:Hide()
                Face(unit)
                Named(unit)
                sleeping[name] = true
                root:SetAttribute("hostof" .. used, nil)
                root:SetAttribute("lead" .. used, nil)
            else
                taken[name] = true
                root:SetAttribute("host-" .. name, used)
                root:SetAttribute("hostof" .. used, name)
                -- what the game says the button holds: by this the secure code knows the flyout's
                -- ability on another button, should it be dragged there in a fight
                local slot = Bars.Slot(host)
                local kind, id
                if slot then kind, id = GetActionInfo(slot) end
                local lead
                if type(kind) == "string" and (type(id) == "number" or type(id) == "string") then
                    lead = kind .. ":" .. tostring(id)
                    leads[lead] = true
                    root:SetAttribute("main-" .. lead, used)
                end
                root:SetAttribute("lead" .. used, lead)
            end
        end
    end
    F.tops = nil
    -- what this laying out read of the macros its flyouts hold: the game's next word that macros changed is
    -- held against it (MacrosChanged)
    F.macrosHeld = F.MacrosHeld()
    for name in pairs(hosted) do
        if not taken[name] then root:SetAttribute("host-" .. name, nil) end
    end
    hosted = taken
    -- each slot of Action Bar 1's pages that leads a flyout there, for F.PAGE
    for slot in pairs(F.pages or {}) do
        if not pages[slot] then root:SetAttribute("page-" .. slot, nil) end
    end
    for slot, f in pairs(pages) do root:SetAttribute("page-" .. slot, f) end
    F.pages = pages
    for i = 1, Bars.MAIN_COUNT do
        local button = _G[Bars.MAIN_BUTTON .. i]
        local name = button and Bars.MainIndex(Bars.MAIN_BUTTON .. i) and Bars.MAIN_BUTTON .. i
        if name then root:SetAttribute("slot-" .. name, Bars.Slot(button)) end
    end
    root:SetAttribute("paging", Bars.MainBar() ~= nil or nil)
    F.PageWrap()
    F.AwayWrap()
    F.OtherWrap()
    F.HoverWrap()
    F.CloseWrap(true)
    for lead in pairs(mains) do
        if not leads[lead] then root:SetAttribute("main-" .. lead, nil) end
    end
    mains = leads
    -- remembered layouts of buttons that no longer have a flyout go
    if ready then
        local laid = Laid()
        for name in pairs(laid) do
            if not taken[name] and not sleeping[name] then laid[name] = nil end
        end
    end
    for f = used + 1, #units do
        local unit = units[f]
        unit.opener:SetParent(UIParent)
        unit.opener:Hide()
        unit.flyout, unit.host, unit.placed, unit.keys = nil, nil, nil, {}
        Face(unit)
        unit.face:SetParent(unit.opener)
        Named(unit)
        unit.label:SetParent(unit.opener)
        root:SetAttribute("okeys" .. f, 0)
        root:SetAttribute("pkeys" .. f, 0)
        root:SetAttribute("count" .. f, 0)
        root:SetAttribute("hostof" .. f, nil)
        root:SetAttribute("lead" .. f, nil)
        root:SetAttribute("pslot" .. f, nil)
        root:SetAttribute("last" .. f, nil)
        if unit.wheel then unit.wheel:Hide() end
        unit.asleep = nil
    end
    root:SetAttribute("units", used)
    root:SetAttribute("adrift", nil)
    Carry()
    Rebind()
    Tell("laid")
    return true
end

-- A laying out shuts whatever flyout is open. One that nothing the player did asked for (the bars settled
-- after a login, the bags changed, the game sent word on an item) waits for the open flyout to be shut (`F.late`,
-- seen to where a flyout's icons are hidden).
-- His words (2026-12-07): "auto-closes the flyout like 2s after if opened immediately after reloading.... acts
-- normal after that but that's not ok."
function F.ApplyLater()
    if open and not InCombatLockdown() then
        F.late = true
        return false
    end
    return F.Apply()
end

-- fn() true while the bars are put away for a moment; flyouts stay put till it is over
function F.StillWhile(fn) stills[#stills + 1] = fn end

-- Whether a flyout's button is elsewhere than the flyout was laid out for: the flyout opens another way there, or the
-- button is of another width or scale, or its middle is two points or more from where it was. All of a flyout is
-- hung on its button and goes along with it, so a button read a point off its place is in the same place: its
-- place was told by whole points, and one that stood between two of them read now the one and now the other. Read
-- on his client (2026-12-11): one row of buttons at 102, 103 and 102 in four seconds, the bar not moved, and
-- everything was laid out anew each time, 13 to 14 ms in one frame each.
F.NEAR = 2
function F.Elsewhere(unit, host)
    if unit.spotWay == nil then return Bars.Placed(host) ~= unit.placed end
    local way, x, y, wide, scale = Bars.Spot(host)
    return way ~= unit.spotWay or math.abs(x - unit.spotX) >= F.NEAR or math.abs(y - unit.spotY) >= F.NEAR
        or math.abs(wide - unit.spotWide) >= 1 or math.abs(scale - unit.spotScale) >= 0.005
end

-- keeps each flyout on the button that holds its action
function F.Follow()
    if not list or InCombatLockdown() then return end
    for _, still in ipairs(stills) do
        if still() then return end
    end
    -- `moved` says why the buttons are looked at again: "slot" for a bar slot that changed, true for anything else
    local search, change, buttons = moved ~= nil, false, nil
    local anew, walked = moved == true, false
    moved = nil
    for _, flyout in ipairs(list) do
        local state, main = Run(flyout), flyout.main
        local held = Bars.Named(flyout.host)
        local on = main == nil or (held ~= nil and Bars.Holds(held, main))
        -- asleep on a page of its button out of view: on its button, not off it
        local asleep = main ~= nil and F.Sleeps(flyout)
        if asleep then on = true end
        if main and not asleep and not (on and held:IsVisible()) then
            -- off its button or its bar hidden: looked for once
            local why = on and "hidden" or "off"
            -- Lifted off its button by hand and on the cursor still: it goes along with the cursor, to the button
            -- it is set down on, and not to another button that holds the same ability already (`apart`, noted
            -- when it was lifted). It went to such a button the moment it was lifted, and what the cursor set
            -- down was a plain button.
            -- His recording and words (2026-12-03): "flyouts randomly clearing when they're moved to diff icon
            -- slots" (Fear Ward on two buttons, one of them a flyout's: each lift sent the flyout to the other).
            local apart = not on and state.apart or nil
            local carried = apart and ns.Drop and ns.Drop.Carried()
            if carried and Same(main, carried) then
                state.sought = "hand"
                if not state.lost then
                    Tell("follow", flyout, flyout.host, nil)
                    state.lost, change = true, true
                end
            elseif not apart and not flyout.auto and why == "off" and held ~= nil then
                -- Its button holds something else, and no hand lifted it off: it waits there for its ability, and
                -- goes to no other button that holds the same. His words (2026-12-10): "just because i have
                -- bash,entangling roots,cyclone in a flyout, doesnt mean i want a newly dragged bash on my bars to
                -- auto become that."
                state.sought = why
                if not state.lost then
                    Tell("follow", flyout, flyout.host, nil)
                    state.lost, change = true, true
                end
            elseif search or state.sought ~= why then
                -- Which frames are bar buttons does not change with what a slot holds, and finding them anew is
                -- a walk of every frame there is. So they are found anew the first time a flyout is looked for
                -- (it has just gone off its button, or its bar out of view) and when the bars themselves are said
                -- to have changed; for a slot that changed while it is still off or out of view, the buttons
                -- known already are looked through.
                -- A player's report (2026-12-05): "Having fps drop when hovering mouse over enemies (disabled all
                -- addons and only have fps drop when this was activated), I am using Dominos at same time." Seen on
                -- his client (2026-12-06, /ffdev hover walk), with a flyout off its button and a macro on a bar
                -- whose picture goes by the unit under the mouse: the game changed that slot each time the mouse
                -- came onto an enemy and left it, 224 times in 35 s, and every frame was walked 109 times for it,
                -- 23 ms each, up to three times in one frame.
                local first = state.sought ~= why
                state.sought = why
                -- One lifted off its button by hand (`apart`) and set down again changed no bar: it is looked
                -- for among the buttons known, with no walk.
                if ((first and not apart) or anew) and not walked then buttons, walked = Bars.All(true), true end
                buttons = buttons or Bars.Known() or Bars.All(true)
                -- Lifted by hand, one that fills itself (it sits wherever its macro is put), or one on no button yet:
                -- the button that holds its ability. Its bar hidden, or its saved button gone for good (a bar addon
                -- taken off): the button in view that stands for the same slot (a bar addon's for a button of the
                -- game's it hides), else a hidden bar of the game's; never another slot that holds the same ability.
                local found
                if apart or flyout.auto or (held == nil and not flyout.at and not flyout.slot) then
                    found = Bars.Find(main, buttons, held == nil, apart)
                else
                    found = Bars.FindSlot(held and Bars.Slot(held) or flyout.at or flyout.slot, buttons, held == nil)
                    if found and not Bars.Holds(Bars.Named(found), main) then found = nil end
                end
                if found then
                    Tell("follow", flyout, flyout.host, found)
                    flyout.host, state.lost, state.sought, change = found, nil, nil, true
                    flyout.slot = F.SlotOn(Bars.Named(found))
                    state.apart = nil
                elseif not on and not state.lost then
                    Tell("follow", flyout, flyout.host, nil)
                    state.lost, change = true, true
                end
            end
            -- a hidden bar's button still holds it: it stays there
            if on and state.lost then state.lost, change = nil, true end
        else
            state.sought, state.apart = nil, nil
            local at = held and Bars.Slot(held)
            if at and flyout.at ~= at then flyout.at = at end
            if state.lost then
                state.lost, change = nil, true
            elseif state.unit and held and F.Elsewhere(state.unit, held) then
                change = true
            elseif state.unit and (state.unit.asleep == true) ~= asleep then
                -- awake on a page out of view, or asleep on the one in view: the secure code missed a
                -- turn of the bar
                change = true
            end
        end
    end
    if change then return F.Apply() end
end

-- flyouts from saved data show only where their action is
-- The secure code moved a flyout to another button in a fight, or took one off its button: what addon
-- code may still do then. Where the flyout sits is saved, and the marks on the button follow, which
-- are drawings and no frames. All of it is laid afresh when the fight is over.
Rehomed = function(f, name, off)
    if not InCombatLockdown() then return F.Settle() end
    pending = true
    local gone = units[off]
    if gone and gone.flyout then
        -- off its button: its marks went with its grip; what was drawn on the button itself goes too
        gone.host, gone.keys = nil, {}
        Face(gone)
        Named(gone)
        -- lifted off it by hand (F.HOST_LIFT): on no button while it is carried, as out of a fight
        if f == 0 then
            ns.Log(("in a fight the button of %s was lifted off %s: its flyout is on no button while it is carried")
                :format(Name(gone.flyout.main), tostring(name)))
            Tell("unhung", gone)
        end
    end
    local unit, host = units[f], Bars.Named(name)
    if not (unit and unit.flyout and host) then return end
    local flyout = unit.flyout
    local laid, old = Laid(), flyout.host
    laid[name], laid[old] = laid[old] or laid[name], nil
    flyout.host, unit.host = name, host
    flyout.slot = F.SlotOn(host)
    hosted[name] = true
    unit.keys = OpenKeys(unit)
    local side = Art.SIDES[unit.side]
    if side then
        unit.arrow:ClearAllPoints()
        unit.arrow:SetPoint(side.to, host, side.to, side.x * ARROW_OUT, side.y * ARROW_OUT)
    end
    unit.glow:ClearAllPoints()
    unit.glow:SetPoint("TOPLEFT", host, "TOPLEFT", -Art.GLOW, Art.GLOW)
    unit.glow:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", Art.GLOW, -Art.GLOW)
    unit.ring:ClearAllPoints()
    unit.ring:SetPoint("TOPLEFT", host, "TOPLEFT")
    Art.LayDots(unit.dots, host, unit.radial)
    Face(unit)
    Named(unit)
    State(unit)
    ns.Log(("in a fight %s was dropped on %s: its flyout went along"):format(Name(flyout.main), name))
    Tell("moved", unit)
end

-- The slot of a flyout on a button of Action Bar 1 that the bar turns by its page, while it holds the
-- flyout's ability, as a list of one (none when it no longer does); nil for a flyout on any other button.
-- Each page is a bar of its own: a flyout is kept to the one slot it was made on. His words (2026-11-23):
-- "bear form vs no form is supposed to be completely separate bar. yet if i make flyout on no stance bar,
-- and have the same ability in that slot in bear form, it auto makes the bear form version of it a flyout
-- too". A flyout saved with no slot (made before this) takes the first of its button's pages that holds
-- its ability: the bar out of form before a form's.
function F.PageSlots(flyout)
    local i = flyout and flyout.main and Bars.MainIndex(flyout.host)
    if not i then return nil end
    local slot = flyout.slot
    if type(slot) ~= "number" or (slot - 1) % Bars.MAIN_COUNT + 1 ~= i then
        slot = Bars.PageSlots(i, flyout.main)[1]
        if not slot then return {} end
        flyout.slot = slot
    end
    if not Bars.HoldsAt(slot, flyout.main) then return {} end
    return { slot }
end

-- the slot a button of Action Bar 1 stands for now, kept with a flyout hung on it; nil for any other button
function F.SlotOn(button)
    local name = button and button:GetName()
    if not (name and Bars.MainIndex(name)) then return nil end
    return Bars.Slot(button)
end

-- asleep: on its button of Action Bar 1, its slot on a page of the button out of view (the page in view
-- may hold the same ability: that is another bar's)
function F.Sleeps(flyout)
    local slots = F.PageSlots(flyout)
    if not (slots and #slots > 0) then return false end
    local held = Bars.Named(flyout.host)
    return held ~= nil and Bars.Slot(held) ~= slots[1]
end

-- The bar's turns are followed by F.PAGE, run by a state driver of the addon's own on the conditions the
-- game turns the bar by (Bars.PAGE_STATES): set up once, out of a fight, with the bar and its buttons
-- known to the root. The driver's frame is hidden: a state driver runs on a hidden frame as on one shown.
do
    local PAGER, pager = "FallensFlyoutsPager", nil
    function F.PageWrap()
        if pager or InCombatLockdown() or not root then return end
        local bar = _G[Bars.MAIN_BAR]
        if type(bar) ~= "table" then return end
        local count = 0
        for i = 1, Bars.MAIN_COUNT do
            local button = _G[Bars.MAIN_BUTTON .. i]
            if type(button) == "table" then
                root:SetFrameRef("mainbutton" .. i, button)
                count = i
            end
        end
        root:SetAttribute("mainbuttons", count)
        root:SetAttribute("ffpage", F.PAGE)
        pager = CreateFrame("Frame", PAGER, UIParent, "SecureHandlerStateTemplate")
        pager:Hide()
        pager:SetFrameRef("root", root)
        pager:SetAttribute("_onstate-ffpage", [[self:GetFrameRef("root"):RunAttribute("ffpage")]])
        local ok = pcall(RegisterStateDriver, pager, "ffpage", Bars.PAGE_STATES)
        ns.Log(("pages: Action Bar 1's turns are followed by a state driver: %s, over %d buttons"):format(
            tostring(ok), count))
    end
end

-- A click on the world shuts an open flyout, with the setting on: how, out of a fight and in one.
-- OUT OF A FIGHT nothing of the addon's is in the way of the mouse. The game tells addon code of every press
-- of the mouse, wherever it lands (GLOBAL_MOUSE_DOWN: its own menus shut by it, Blizzard_Menu), and out of a
-- fight that code may shut a flyout: the root's own snippet is run (F.AWAY). The press goes where it was made,
-- on the world, a bar button or another window, and nothing of it is lost (his word on it, 2026-12-05: "ok").
-- IN A FIGHT addon code may shut nothing; only secure code may, and it has to be given the press. A frame laid
-- over the world to take it was built twice and is gone. One the game counts as secure keeps every press it
-- hears (his client, 2026-12-05, /ffdev squares: under it the camera turned in none of 73 presses), and under
-- it in a fight the game reads nothing of the world under the mouse. His words: "in combat, while flyout open,
-- can't hover mobs. it doesn't recognize them". The log of the first build says the same: seven presses on the
-- world in a fight, and no unit under the mouse in any, with the game naming the world as under the mouse.
-- So nothing lies over the world. A press of the left or the right mouse button on the world is a key to the
-- game (BUTTON1, BUTTON2: its camera and its click on a unit are bound to them as to any key). While a flyout
-- is open in a fight the two are bound to a button of the addon's own instead (SHOW; SHUT gives them back),
-- as the flyout's icon keys are. A press on a frame never comes this way: the frame takes it, a bar button its
-- own (HOST_WRAP). The button shuts the flyout and does the press's own work as far as the game lets it:
--   the left button: the unit under the mouse is targeted (the button's own action, as the game's unit frames
--     target by a click)
--   the right button held: the camera turns, by the game's own call for it, until the button is let go
-- What that one press does not do: a camera turned by the left button held, and a right click's attack or
-- talk. The next press is the game's own again: the two are given back the moment the flyout shuts.
-- A BUTTON HELD DOWN ALREADY when its key is bound: the game looks the key up again as it is let go, and the
-- release comes to the addon's button with no press of its own before it. The game is never told the button is
-- up, and goes on as if it were held: the camera follows the mouse, with no cursor. His words (2026-12-06):
-- "after hitting a flyout button my cursor went away and any movement of mouse moved the camera"; and of holding
-- a mouse button on the world in a fight, opening a flyout by its key and letting go: "that recreated it
-- EXACTLY. for both left and right clic". Steering with the right button held while keys are pressed is how a
-- fight is played. The right button was then left bound whenever a flyout opened, its release to be put right by
-- the addon's own code (the game's call that ends the turning, made as the release reached the addon's button),
-- and only the left one kept back. His words on that: "you fixed nothing. literally the exact same behavior".
-- So nothing is put right after the fact: neither button is bound while it may be held on the world. Secure code
-- cannot ask whether a mouse button is down. It can be told that the mouse has moved onto a frame, and with a
-- button held on the world it never is: the game runs such code only for a real movement of a free mouse onto a
-- frame from off it. Seen on his client (2026-12-06, /ffdev sense, a frame of the game's kind for it, taking no
-- click): shown with the right button held it was told nothing while the button was held and was told the moment
-- it was let go; pressed on, held and let go, either button, it was told nothing, the press went to the game and
-- the camera was let go of after; and shown under the mouse it was told nothing, however the mouse then moved on
-- it (the game's code runs for a movement onto a frame, not on one). So:
--   a flyout opened by a click on its bar button or its arrow, or by its key with the mouse resting there: the
--     mouse is free, and the two are bound at once
--   one opened by its key with the mouse anywhere else: four frames are set round the mouse, a gap of a few
--     pixels left at the mouse itself (F.AROUND). They take no click. The mouse's first movement onto one says it is
--     free: they are put away and the two are bound (F.SENSED). With a button held they are told nothing until
--     it is let go and the mouse moves. His words on a build that bound neither there: "THE COST IS THAT THE
--     FEATURE IS FUCKING BROKEN".
--   a fight begun with a flyout open: bound at once if both are up then (addon code may ask, in that moment),
--     else the frames are set round the mouse
-- A click made with the mouse not moved at all since the flyout opened: nothing has said the mouse is free, so
-- no mouse button is bound for it. A small button of the addon's is set where the mouse rests instead, in the gap
-- the four frames leave (F.SPOT), and takes that press itself: the shut, the left one's target, the right one's
-- turning, as the bound buttons do. His words (2026-12-07) on such a click shutting nothing: "sometimes it works,
-- sometimes it doesn't", and on leaving it so: "you are way too quick to give up. figure it out." Read on his
-- client (2026-12-07, /ffdev spot): set under the mouse with the right button held on the world, then the left,
-- the release stayed the game's each time (the camera let go of, the button told of nothing); set under a free
-- mouse at rest, a left click and a right click were the button's; and with the mouse at rest on a unit, the
-- button under it, that unit was the one under the mouse in none of 61 readings, with the button's unit set to
-- it or not, and was again once the button was put away. So the button is set only with no unit under the
-- mouse: a frame there hides that unit from the game, and an icon cast on the unit under the mouse would lose it.
-- With a unit under the mouse as the flyout opens, the two mouse buttons are bound at once instead: the game
-- counts no unit as under the mouse while a mouse button is held on the world, so one there says the mouse is
-- free. Read on his client (2026-12-07): with the left button held still on a unit, then the right, that unit was
-- the one under the mouse in none of 135 readings, and again half a second after each release (/ffdev rest);
-- and in the press itself, right after the client's own call that begins the hold, no unit was under the mouse
-- in ten presses of ten, five with each button, each made with a unit under the mouse the moment before.
-- A release that reaches the addon's button with no press of its own before it gives that button's key back at
-- once, and a right one has the turning ended as far as addon code may.
-- The button is made once, out of a fight, the first time the setting is on. It stands off the screen: nothing
-- of it is seen, and the mouse is never on it.
-- luacheck: read globals MouselookStart MouselookStop SetOverrideBindingClick ClearOverrideBindings GetBindingAction
-- luacheck: read globals IsMouselooking
do
    local AWAY, away, sensors = "FallensFlyoutsAway", nil, nil
    local turning = false
    -- The right button's own work in a fight: the camera turns while it is held. Asked of the game by its own
    -- call for it, which addon code may make in a fight, and ended when the button is let go.
    local watch = CreateFrame("Frame")
    watch:Hide()
    local function Still()
        if not turning then return end
        turning = false
        watch:Hide()
        if MouselookStop then MouselookStop() end
    end
    watch:SetScript("OnUpdate", function()
        if not IsMouseButtonDown("RightButton") then Still() end
    end)
    local function Turn()
        if turning or not MouselookStart then return end
        turning = true
        MouselookStart()
        watch:Show()
    end
    local function Make()
        local frame = CreateFrame("Button", AWAY, UIParent, "SecureActionButtonTemplate")
        frame:SetSize(1, 1)
        frame:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -8, 8)
        frame:RegisterForClicks("AnyDown", "AnyUp")
        -- the left button's own work: the unit under the mouse is targeted, on the press
        frame:SetAttribute("useOnKeyDown", true)
        frame:SetAttribute("type1", "target")
        frame:SetAttribute("unit", "mouseover")
        -- the shut, on the press: the root's own snippet. The right button has no action of the button's own.
        -- A release shuts nothing. It has come with no press of its own: that button's key is given back at
        -- once, so that the next press and release are the game's own and end the hold.
        root:WrapScript(frame, "OnClick", [[
            if not down then
                if button == "LeftButton" then self:ClearBinding("BUTTON1") end
                if button == "RightButton" then self:ClearBinding("BUTTON2") end
                return false
            end
            owner:RunAttribute("ffaway")
            if button ~= "LeftButton" then return false end
        ]])
        local function After(_, button, down)
            if button ~= "RightButton" then return end
            if down then return Turn() end
            -- Let go: the turning this button began is over; and one the game began, whose release came here
            -- in the game's place, is ended for it.
            Still()
            if IsMouselooking and MouselookStop and IsMouselooking() then MouselookStop() end
        end
        frame:SetScript("PostClick", After)
        root:SetAttribute("ffaway", F.AWAY)
        root:SetFrameRef("away", frame)
        away = frame
        -- The four frames set round the mouse: of the game's kind for code run as the mouse moves onto a frame,
        -- under every other frame, taking the mouse's movement and no click. On a client that cannot have a frame
        -- take the one without the other there are none, and a flyout opened by its key with the mouse elsewhere
        -- is not shut by a click on the world in a fight.
        local made = {}
        for i = 1, 4 do
            local side = CreateFrame("Frame", AWAY .. "Sense" .. i, UIParent, "SecureHandlerEnterLeaveTemplate")
            side:Hide()
            side:SetFrameStrata("BACKGROUND")
            side:SetFrameLevel(0)
            side:EnableMouse(true)
            if type(side.SetMouseClickEnabled) ~= "function" then
                made = nil
                break
            end
            side:SetMouseClickEnabled(false)
            side:SetFrameRef("root", root)
            side:SetAttribute("_onenter", [[self:GetFrameRef("root"):RunAttribute("ffsense")]])
            made[i] = side
        end
        if made then
            for i, side in ipairs(made) do root:SetFrameRef("sense" .. i, side) end
            root:SetAttribute("ffsense", F.SENSED)
            root.Sensed = function() Tell("sensed") end
            root:SetAttribute("sensors", 4)
            sensors = made
            -- The button set where the mouse rests (F.SPOT), the size of the gap the four leave: a press on it is
            -- the shut, as a press on the world is once the two mouse buttons are the addon's, and the left one
            -- targets as there. It takes clicks, so it is never laid over a frame: under every one of them.
            local spot = CreateFrame("Button", AWAY .. "Spot", UIParent, "SecureActionButtonTemplate")
            spot:Hide()
            spot:SetFrameStrata("BACKGROUND")
            spot:SetFrameLevel(0)
            spot:SetSize(4, 4)
            spot:RegisterForClicks("AnyDown", "AnyUp")
            spot:SetAttribute("useOnKeyDown", true)
            spot:SetAttribute("type1", "target")
            spot:SetAttribute("unit", "mouseover")
            root:WrapScript(spot, "OnClick", [[
                if not down then return false end
                owner:RunAttribute("ffaway")
                if button ~= "LeftButton" then return false end
            ]])
            -- the right button's own work, as for the button the two are bound to
            spot:SetScript("PostClick", function(self, button, down)
                Tell("spot", button, down)
                After(self, button, down)
            end)
            root:SetFrameRef("spot", spot)
            made.spot = spot
        end
    end
    local presses = CreateFrame("Frame")
    presses:SetScript("OnEvent", function(_, event, button)
        if event == "GLOBAL_MOUSE_UP" then
            if button == "RightButton" then Still() end
            return
        end
        if (button ~= "LeftButton" and button ~= "RightButton") or not root or not F.Open() then return end
        if not InCombatLockdown() then root:Execute(F.AWAY) end
    end)
    -- out of a fight the two mouse buttons are never the addon's
    local function HandBack()
        if InCombatLockdown() then return end
        if away then ClearOverrideBindings(away) end
        for _, side in ipairs(sensors or {}) do side:Hide() end
        if sensors and sensors.spot then sensors.spot:Hide() end
    end
    -- at each layout, out of a fight: the secure code is told of the setting, presses are listened for only
    -- with it on, and the two mouse buttons are the game's
    -- (on for any flyout on the bars: each flyout's own word is read where it is open, F.SetsLay)
    function F.AwayWrap()
        if InCombatLockdown() or not root then return end
        local on = F.AnyOn(F.Away)
        root:SetAttribute("away", on or nil)
        for _, event in ipairs({ "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP" }) do
            if on then presses:RegisterEvent(event) else presses:UnregisterEvent(event) end
        end
        if on and not away then Make() end
        HandBack()
    end
    -- A fight begun with a flyout open: the two mouse buttons are taken for it, in the moment before the game
    -- calls it a fight. A fight over: they are the game's, a flyout open or not.
    function F.AwayFight(begun)
        if not away or InCombatLockdown() then return end
        HandBack()
        local shown = F.Open()
        if begun and shown and F.Away(shown.flyout) and not root:GetAttribute("binding") then
            if not IsMouseButtonDown("LeftButton") and not IsMouseButtonDown("RightButton") then
                -- both are up: here addon code may ask
                SetOverrideBindingClick(away, true, "BUTTON1", AWAY, "LeftButton")
                SetOverrideBindingClick(away, true, "BUTTON2", AWAY, "RightButton")
            elseif sensors then
                root:Execute("local owner = self\n" .. F.AROUND)
                -- and the button where the mouse rests (as for a flyout opened in a fight): a button is held, so
                -- the game counts no unit as under the mouse
                root:Execute("local owner = self\n" .. F.SPOT)
            end
        end
    end
    -- a flyout shut by addon code out of a fight, and the game's Quick Keybind Mode entered
    F.AwayRest = HandBack
    -- Whether a mouse button is the addon's now, by its key ("BUTTON1" the left, "BUTTON2" the right); with no
    -- key, whether either is.
    function F.AwayHeld(key)
        local function Ours(k) return tostring(GetBindingAction(k, true)):find(AWAY, 1, true) ~= nil end
        if key then return Ours(key) end
        return Ours("BUTTON1") or Ours("BUTTON2")
    end
end

-- The key of another bar button shuts an open flyout, with the setting on, and does what it does.
-- A player's ask (2026-12-08): "example: layout on R, has two spells bound to R and T. 1. Pressed R 2. Layout
-- opens 3. Player decided against using any abilities in the layout 4. Pressed E (different ability, keybind
-- unrelated to the current open layout) 5. Layout closes by itself".
-- A key of the game's own bar buttons runs a command of the game's (ACTIONBUTTON3 and the like): no button is
-- clicked, no script of anyone's runs, and secure code is told nothing of it (ActionButton.lua, ActionButtonDown
-- and TryUseActionButton: the game's handler is called straight). So for that one press the key has to be the
-- addon's, as an open flyout's own keys are. While a flyout is open each such key clicks one button of the
-- addon's (BIND). That button shuts the flyout and does the key's own work: it uses what the key's bar button
-- holds, by the game's own action for a bar slot, the kind its bar buttons have ("action"):
--   on the press or on the release, as the game's setting for it says (the button has none of its own), and on
--     the unit the game's self cast, focus cast and Mouseover Cast pick, as on the bar button;
--   its release ends an ability that is held and let go, as the bar button's does ("typerelease");
--   the bar button looks pressed while the key is down: by addon code, after each click.
-- What that one press does not do is repeat while the key is held, with the game's Press and Hold Casting on:
-- the game repeats only a press that came by its own command (SecureTemplates.lua, isKeyPress).
-- The slot is the bar button's own at that click: the root's "slot-<name>", which follows the turns of Action
-- Bar 1 (F.PAGE). A button that holds a flyout of the game's own is left to the game: opened by this button it
-- would stand where this button does, off the screen.
-- A KEY HELD DOWN ALREADY as a flyout opens: the game looks a key up again as it is let go, so its release comes
-- to the addon's button with no press of its own before it. That release shuts nothing, and does a release's
-- own work as above: an ability held is let go of, and the bar button's pressed look is taken off.
-- The key pressed stays the addon's until it is let go, the flyout shut by then (`otherkey`, in BIND): its release
-- comes here whichever way the client sends a release, and the game is handed no release without its press.
-- Keys that do anything else (moving, the camera, a target, a window) are never the addon's: such a key, down
-- as it was taken, would never be let go of as far as the game is told.
-- Bars whose keys click their own buttons need none of this: the click itself is told (HOST_WRAP).
-- The button is made once, out of a fight, the first time the setting is on. It stands off the screen: nothing
-- of it is seen, and the mouse is never on it.
do
    local OTHER, other = "FallensFlyoutsOther", nil
    -- what the secure code was last told of the keys, each written again only where it changed
    local told, refs = {}, {}
    -- The button's own code, before each of its clicks: named "k<i>" for the i-th key of the list (F.OtherKeys).
    -- It answers with the name the game's own key press has for a bar button, the left mouse button's, so that
    -- a macro there reads the same; false, and nothing is used, for a key of no button.
    F.OTHER = [[
        local at = strmatch(button, "^k(%d+)$")
        local name = at and owner:GetAttribute("abtn" .. at)
        if not name then return false end
        if down then
            if owner:GetAttribute("open") and not owner:GetAttribute("binding") then
                armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. [[
            end
            -- (a turn of the mouse wheel has no release to wait for)
            otherkey = not strfind(owner:GetAttribute("akey" .. at), "MOUSEWHEEL", 1, true) and at or nil
]] .. BIND .. [[
        elseif otherkey == at then
            otherkey = nil
]] .. BIND .. [[
        end
        local slot = owner:GetAttribute("slot-" .. name)
        if not slot or GetActionInfo(slot) == "flyout" then return false end
        self:SetAttribute("action", slot)
        -- an ability that is held and let go is used on the press whatever the game's setting, as on its button
        local bar = owner:GetFrameRef("bar-" .. name)
        self:SetAttribute("pressAndHoldAction", bar and bar:GetAttribute("pressAndHoldAction") or nil)
        return "LeftButton"
    ]]
    -- After each click, by addon code: the key's bar button looks pressed while the key is down, as it does at
    -- the game's own press; and whoever listens is told (the dev folder's log).
    local function After(_, button, down)
        local at = type(button) == "string" and button:match("^k(%d+)$")
        local name = at and root:GetAttribute("abtn" .. at)
        local bar = name and _G[name]
        if type(bar) == "table" and type(bar.SetButtonState) == "function" then
            bar:SetButtonState(down and "PUSHED" or "NORMAL")
        end
        Tell("other", name, down, at and root:GetAttribute("akey" .. at))
    end
    local function Make()
        local frame = CreateFrame("Button", OTHER, UIParent, "SecureActionButtonTemplate")
        frame:SetSize(1, 1)
        frame:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -8, 8)
        frame:RegisterForClicks("AnyDown", "AnyUp")
        -- the kind of action and of release that the game's bar buttons have, and their ways to pick a unit
        frame:SetAttribute("type", "action")
        frame:SetAttribute("typerelease", "actionrelease")
        frame:SetAttribute("checkselfcast", true)
        frame:SetAttribute("checkfocuscast", true)
        frame:SetAttribute("checkmouseovercast", true)
        root:WrapScript(frame, "OnClick", F.OTHER)
        frame:SetScript("PostClick", After)
        root:SetFrameRef("other", frame)
        other = frame
    end
    -- at each layout, out of a fight: the secure code is told of the setting
    -- (on for any flyout on the bars: each flyout's own word is read where it is open, F.SetsLay)
    function F.OtherWrap()
        if InCombatLockdown() or not root then return end
        local on = F.AnyOn(F.Other)
        if on and not other then Make() end
        -- turned off: no key is kept for a release
        if not on and root:GetAttribute("other") then root:Execute("otherkey = nil") end
        root:SetAttribute("other", on or nil)
    end
    -- At each reading of the keys, out of a fight, with none of the addon's own bound: the keys of the game's
    -- own bar buttons as they are now, listed for the secure code with each one's button. Not the keys our key
    -- layers addon holds layers with. Listed with the setting off as with it on, each written only where it
    -- changed: so turning the setting on reads nothing and binds nothing afresh (F.SetOther).
    function F.OtherKeys()
        if InCombatLockdown() or not root then return end
        local n = 0
        do
            local hold = HoldKeys()
            for _, one in ipairs(Bars.ClientKeys()) do
                if not hold[one.key] then
                    n = n + 1
                    local now = one.key .. " " .. one.name
                    if told[n] ~= now then
                        told[n] = now
                        root:SetAttribute("akey" .. n, one.key)
                        root:SetAttribute("abtn" .. n, one.name)
                    end
                    if not refs[one.name] then
                        refs[one.name] = true
                        root:SetFrameRef("bar-" .. one.name, _G[one.name])
                    end
                end
            end
        end
        if told.count ~= n then
            told.count = n
            root:SetAttribute("akeys", n)
        end
    end
    -- Whether a key is the addon's button's now (as F.AwayHeld says of the mouse buttons).
    function F.OtherHeld(key) return tostring(GetBindingAction(key, true)):find(OTHER, 1, true) ~= nil end
    -- Whether the keys of the game's own bar buttons are no longer as the secure code was told: asked of a
    -- reading made with the addon's own keys bound, when the game says keys changed with the setting on (Rekey)
    -- and when the setting is turned on (F.SetOther). A key that clicks a flyout's opener, one of its icons or
    -- the addon's button just now is the addon's for the moment, and says nothing. A key listed for a button it
    -- no longer presses would use that button's ability at its next press with a flyout open: the keys are bound
    -- afresh for it at once, whatever else stayed as it was.
    function F.OtherStale()
        local seen, hold = {}, HoldKeys()
        for _, one in ipairs(Bars.ClientKeys()) do
            if not hold[one.key] then seen[one.key] = one.name end
        end
        for i = 1, told.count or 0 do
            local key, name = told[i]:match("^(%S+) (%S+)$")
            if seen[key] == name then
                seen[key] = nil
            else
                local does = tostring(GetBindingAction(key, true))
                if not (does:find(OTHER, 1, true) or does:find(OPENER, 1, true) or does:find(ENTRY, 1, true)) then
                    return true
                end
            end
        end
        return next(seen) ~= nil
    end
    -- In a pet battle the bars' keys are the battle's (ActionButton.lua, CheckPetActionButtonEvent): none is the
    -- addon's there, and a flyout open as one begins is shut.
    local battles = CreateFrame("Frame")
    battles:SetScript("OnEvent", function(_, event)
        if not root or InCombatLockdown() then return end
        local begun = event == "PET_BATTLE_OPENING_START"
        root:SetAttribute("petbattle", begun or nil)
        if begun and F.AnyOn(F.Other) and F.Open() then F.Shut() end
    end)
    for _, event in ipairs({ "PET_BATTLE_OPENING_START", "PET_BATTLE_CLOSE" }) do
        pcall(battles.RegisterEvent, battles, event)
    end
end

-- The frame the game's passes are counted on for a flyout left open (F.BEAT): of the game's kind for code run
-- when an attribute of the frame is set, with a unit that is always there, so that the game's watch of it gives
-- it an attribute at every pass. Its code flips that attribute back, so each pass's setting is a change, and
-- runs the root's snippet. Made once, out of a fight, the first time a time is set. It is watched only while a
-- flyout is open with a time set (the opening code asks for it, F.BEAT ends it); nothing of it is seen.
-- luacheck: read globals UnregisterUnitWatch
do
    local beat
    -- at each layout, out of a fight: the secure code is told the time, in half passes of a fifth of a second
    -- `laid`: from a layout, after which no flyout is open
    -- (made for a time set for any flyout on the bars: each flyout's own time is told to the code as it is laid out,
    -- F.SetsLay, and read where it is open)
    function F.CloseWrap(laid)
        if InCombatLockdown() or not root then return end
        local hover = F.AnyOn(F.Hover)
        -- a flyout opened by the mouse (F.HOVER) is counted on it too
        if (F.AnyOn(F.CloseAfter) or hover) and not beat then
            beat = CreateFrame("Frame", "FallensFlyoutsBeat", UIParent, "SecureHandlerAttributeTemplate")
            beat:SetSize(1, 1)
            beat:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -8, 8)
            beat:SetAttribute("unit", "player")
            beat:SetFrameRef("root", root)
            beat:SetAttribute("_onattributechanged", [[
                if name ~= "statehidden" or value then return end
                self:SetAttribute("statehidden", true)
                self:GetFrameRef("root"):RunAttribute("ffbeat")
            ]])
            root:SetAttribute("ffbeat", F.BEAT)
            root:SetFrameRef("beat", beat)
            root.Timed = function() Tell("timed") end
        end
        root:SetAttribute("hoverclose", hover and beat and F.HOVER_LEFT * 10 or nil)
        -- No flyout is open after a layout: no pass is asked for. With the time alone changed, a flyout that is
        -- open goes on being counted, to the new time; with none set, its next pass ends the asking (F.BEAT).
        if laid and beat then UnregisterUnitWatch(beat) end
    end
end

-- The mouse moved onto a flyout's bar button opens it, with the setting on (F.HOVER). Every bar button's click is
-- wrapped ahead of any fight (HostWrap); its mouse coming onto it is wrapped too, but only once the setting has been
-- on: with it off the bar buttons stay as the game has them. Its arrow's is wrapped as the arrow is made (Unit).
-- How long a flyout opened so stays open once the mouse is off it, its arrow and its button: half a second, counted
-- in the game's passes of a fifth of a second (F.BEAT), so between 0.4 and 0.6 seconds.
F.HOVER_LEFT = 0.5
do
    local entered = {}
    -- one bar button, out of a fight, with the setting on
    function F.HoverHost(host, name)
        if entered[name] or InCombatLockdown() or not root or not F.AnyOn(F.Hover) then return end
        entered[name] = pcall(root.WrapScript, root, host, "OnEnter", F.HOVER)
    end
    -- at each layout and at the setting's tick, out of a fight: the secure code is told of the setting, and with it
    -- on every bar button wrapped for its click has its mouse coming onto it wrapped as well
    -- (on for any flyout on the bars: each flyout's own word is read where its button is entered, F.SetsLay)
    function F.HoverWrap()
        if InCombatLockdown() or not root then return end
        local on = F.AnyOn(F.Hover)
        root:SetAttribute("hover", on or nil)
        if not on then return end
        for name, done in pairs(wrapped) do
            local host = done and _G[name]
            if host then F.HoverHost(host, name) end
        end
    end
end

-- The secure code turned Action Bar 1's flyouts with the bar's page (F.PAGE): which are asleep and which
-- awake is read off it. What is drawn on the bar's buttons follows, in a fight too (drawings, no
-- frames): the woken flyout's own icon and name on its button, and its keys' text; the one gone to sleep
-- takes its own away, first, so that the button's own name is given back before it is covered again.
function F.Paged()
    for f = 1, used do
        local unit = units[f]
        if unit.flyout and unit.host and not root:GetAttribute("hostof" .. f) then
            unit.asleep, unit.host, unit.keys = true, nil, {}
            Face(unit)
            Named(unit)
        end
    end
    for f = 1, used do
        local unit = units[f]
        local name = root:GetAttribute("hostof" .. f)
        local host = name and Bars.Named(name)
        if unit.flyout and not unit.host and host then
            unit.asleep, unit.host = nil, host
            unit.keys = OpenKeys(unit)
            Face(unit)
            Named(unit)
            State(unit)
            Labels(unit)
        end
    end
    if InCombatLockdown() then pending = true end
    Tell("paged")
end

-- The secure code took an icon off its flyout in a fight (`from`: its place; `gone`: the flyout is no
-- flyout any more): what is saved follows, and the addon's own list of the flyout's icons, whose frames
-- stand in the order of their spots (the hidden one after those in use), so that each is still read
-- with what it casts. When the fight is over all of it is laid afresh; a flyout that is gone is removed.
function F.Lifted(f, from, gone)
    local unit = units[f]
    local flyout = unit and unit.flyout
    if not (flyout and flyout.entries[from]) then return end
    local count = #flyout.entries
    local entry = table.remove(flyout.entries, from)
    for place = #(flyout.all or {}), 1, -1 do
        if flyout.all[place] == entry then table.remove(flyout.all, place) end
    end
    local frame = table.remove(unit.entries, from)
    table.insert(unit.entries, count, frame)
    for i, one in ipairs(unit.entries) do one.entryIndex = i end
    unit.lifted = { frame = frame, entry = entry }
    unit.shuffled = true
    Repick(unit)
    pending = true
    if gone then
        Run(flyout).forget = true
        unit.host = nil
        Face(unit)
        Named(unit)
    end
    if not InCombatLockdown() then return F.Settle() end
    Labels(unit)
    State(unit)
    ns.Log(("in a fight %s was taken off the flyout on %s, from place %d%s"):format(Name(entry), tostring(flyout.host),
        from, gone and "; the flyout is gone with it" or ""))
    Tell("lifted", unit, from)
end

-- The secure code put the icon it took off back in, on spot `to` of the same flyout; and, where the two traded
-- places, moved the icon it was let go on from spot `back` to spot `home`, the place the lifted one had left.
function F.Landed(f, to, back, home, part)
    local unit = units[f]
    local flyout, held = unit and unit.flyout, unit and unit.lifted
    if not (flyout and held) then return end
    unit.lifted = nil
    table.insert(flyout.entries, to, held.entry)
    if flyout.all then
        -- in the whole, right after the one shown before it
        local before, place = flyout.entries[to - 1], 1
        for i, other in ipairs(flyout.all) do
            if other == before then place = i + 1 end
        end
        table.insert(flyout.all, place, held.entry)
    end
    for i, frame in ipairs(unit.entries) do
        if frame == held.frame then
            table.remove(unit.entries, i)
            break
        end
    end
    table.insert(unit.entries, to, held.frame)
    local traded = type(back) == "number" and type(home) == "number" and back ~= home and flyout.entries[back]
    if traded then
        table.insert(flyout.entries, home, table.remove(flyout.entries, back))
        if flyout.all then
            for i = #flyout.all, 1, -1 do
                if flyout.all[i] == traded then table.remove(flyout.all, i) end
            end
            local before, place = flyout.entries[home - 1], 1
            for i, other in ipairs(flyout.all) do
                if other == before then place = i + 1 end
            end
            table.insert(flyout.all, place, traded)
        end
        table.insert(unit.entries, home, table.remove(unit.entries, back))
    end
    for i, one in ipairs(unit.entries) do one.entryIndex = i end
    Repick(unit)
    pending = true
    if not InCombatLockdown() then return F.Settle() end
    Labels(unit)
    State(unit)
    ns.Log(("in a fight %s went back into the flyout on %s, at place %d%s (%s)"):format(Name(held.entry),
        tostring(flyout.host), to, traded and (", trading places with %s"):format(Name(traded)) or "", F.Along(part)))
    Tell("moved", unit)
end

-- `later`: nothing the player did asks for it, so its laying out waits for an open flyout (F.ApplyLater)
function F.Settle(later)
    if InCombatLockdown() then
        pending = true
        return
    end
    for f = 1, used do units[f].lifted = nil end
    for i = #(list or {}), 1, -1 do
        -- (Forget is written further down)
        if Run(list[i]).forget then F.Forget(list[i]) end
    end
    for _, flyout in ipairs(list or {}) do
        local held, state = Bars.Named(flyout.host), Run(flyout)
        local on = flyout.main == nil or (held ~= nil and Bars.Holds(held, flyout.main)) or F.Sleeps(flyout)
        state.lost, state.sought = not on or nil, nil
        -- off its button, or on a hidden one: the bars are searched
        if flyout.main and not (on and held:IsVisible()) then moved = true end
    end
    -- one of its icons chosen for its button in the fight (F.Lead): the button holds it now. Where it cannot (the
    -- flyout is off the bars, or holds it no more) the picture chosen stays as a picture.
    for _, flyout in ipairs(list or {}) do
        local state = Run(flyout)
        local lead = state.lead
        state.lead = nil
        for _, entry in ipairs(lead and Full(flyout) or {}) do
            if Same(entry, lead) then
                F.Lead(flyout, entry)
                break
            end
        end
    end
    if later == true then F.ApplyLater() else F.Apply() end
    F.Follow()
end

-- the profile in use; a damaged flyout is dropped, not patched
function F.Load()
    Whole(list)
    local data = P.Data()
    list = data and data.flyouts
    Whole(list)
    if type(list) ~= "table" then
        list = nil
        return
    end
    for i = #list, 1, -1 do
        local flyout = list[i]
        if type(flyout) ~= "table" or type(flyout.entries) ~= "table" then
            table.remove(list, i)
        else
            flyout.lost = nil
        end
    end
end

-- an old save with no lead: its first entry leads
local function Adopt()
    if InCombatLockdown() then return end
    for _, flyout in ipairs(list or {}) do
        local held, first = Bars.Named(flyout.host), flyout.entries[1]
        if not flyout.main and held and first and Bars.Holds(held, first) then
            flyout.main = Copy(first)
        end
    end
end

function F.List() return list end
function F.Units() return units, used end
-- the flyouts an ability can be added to in a fight, each as its frames: made by hand, in a row, with
-- room, and on a button
function F.Roomy()
    local out = {}
    for f = 1, used do
        local unit = units[f]
        local flyout = unit.flyout
        if flyout and unit.host and not flyout.auto and not unit.radial and #Full(flyout) < MAX then
            out[#out + 1] = unit
        end
    end
    return out
end
function F.Open() return open end
function F.Lost(flyout) return Run(flyout).lost == true end
function F.UnitOf(flyout)
    local unit = Run(flyout).unit
    -- asleep on a page of Action Bar 1 out of view: no button to be shown, turned or edited on
    if unit and unit.asleep then return nil end
    return unit
end
function F.Pause(on) paused = on end
-- whether the pad is the input in use right now, and the command that tells
function F.PadInUse() return PadInUse(), witness end
function F.Wrapped(name) return wrapped[name] == true end

-- EACH FLYOUT'S OWN SETTINGS. A flyout may have its own word on most settings, set in its icon window's Advanced
-- side and kept with it (`sets`); where it has none it goes by the setting for every flyout, the profile's, as
-- before. His words (2026-12-09): "right clicking a flyout and going into advanced options, it should have maybe every
-- option available, but for SPECIFICALLY that flyout, so ppl can tune flyouts easily one by one", and "we DO need to
-- make it ABUNDANTLY clear however that these are specific-to-this-flyout, and tell them where to go to change the
-- default settings for every flyout that hasn't had its individual settings changed".
-- Each setting's key in `sets`, and what it holds: hover, twice, away, other, keys, hide and ranks true or false;
-- close the seconds it stays open when left (0 for never); size against the game's own; back the background's
-- opacity (0 for none). Those that change what is laid out are in SETS_LAID.
-- keep and bind true or false too (F.Keep, F.Bind).
F.SETS = { "hover", "twice", "away", "other", "close", "size", "back", "keys", "hide", "ranks", "clickLeft",
    "clickRight", "clickMiddle", "clickCtrl", "clickAlt", "clickShift", "wheel", "keyShown", "keep", "bind" }
-- (keyShown: its keys are bound afresh, to the button that casts or to its arrow; bind: its icons' keys)
F.SETS_LAID = { size = true, back = true, hide = true, ranks = true, keyShown = true, bind = true }
-- what a choice of "Default" is given as, in F.SetSets
F.DEFAULT = "default"
-- this flyout's own word on a setting, or nil
function F.Own(flyout, key)
    local sets = type(flyout) == "table" and flyout.sets
    if type(sets) == "table" then return sets[key] end
    return nil
end
-- `get`, one of the getters below, says on for the setting for every flyout or for one on the bars: what is made
-- ready for a setting (the frames, the listening) is made for that
function F.AnyOn(get)
    if get() then return true end
    for f = 1, used do
        if units[f].flyout and get(units[f].flyout) then return true end
    end
    return false
end
-- The secure code is told each flyout's own word, or the setting for every flyout, on the settings it reads where a
-- flyout is open: by the flyout's place among those laid out, at each layout of it (Lay) and at a change of either.
function F.SetsLay(unit)
    if not root or InCombatLockdown() or not unit then return end
    local f, flyout = unit.index, unit.flyout
    local wait = F.CloseAfter(flyout)
    root:SetAttribute("twice" .. f, F.Twice(flyout) or nil)
    root:SetAttribute("away" .. f, F.Away(flyout) or nil)
    root:SetAttribute("other" .. f, F.Other(flyout) or nil)
    root:SetAttribute("hover" .. f, F.Hover(flyout) or nil)
    root:SetAttribute("keep" .. f, F.Keep(flyout) or nil)
    root:SetAttribute("clkleft" .. f, F.Click(flyout, "clickLeft"))
    root:SetAttribute("clkright" .. f, F.Click(flyout, "clickRight"))
    root:SetAttribute("clkmiddle" .. f, F.Click(flyout, "clickMiddle"))
    -- a click with a key held: told only where it is not what the click does alone
    for key, told in pairs({ clickCtrl = "clkctrl", clickAlt = "clkalt", clickShift = "clkshift" }) do
        local does = F.Click(flyout, key)
        root:SetAttribute(told .. f, does ~= "same" and does or nil)
    end
    root:SetAttribute("showslast" .. f, F.ShowsLast(flyout) or nil)
    root:SetAttribute("autoclose" .. f, wait and wait * 10 or nil)
    -- The click set for casting: the flyout's clicker, by its name, for the secure code to hand that click to
    -- (HOST_WRAP). Nothing is set on the bar button here: an attribute set on a bar button of the game's by the addon's
    -- own code taints it (HOST_WRAP tells of it).
    local clicker = ns.Order and ns.Order.Clicker and ns.Order.Clicker(unit)
    root:SetAttribute("clickname" .. f, clicker and clicker:GetName() or nil)
    F.WheelLay(unit)
end
-- After a change of those that lays nothing out: told to the secure code, and that is all (F.ToldAlone tells why). The
-- keys of the game's own bar buttons are bound afresh only where another ability's key shuts a flyout now and those
-- keys changed since the secure code was told them (F.SetOther).
function F.TellSets()
    if InCombatLockdown() or not root then return end
    for f = 1, used do F.SetsLay(units[f]) end
    F.AwayWrap()
    F.OtherWrap()
    F.HoverWrap()
    F.CloseWrap()
    for f = 1, used do Labels(units[f]) end
    if F.AnyOn(F.Other) and F.OtherStale() then
        F.Shut()
        Rebind()
    else
        F.ToldAlone()
    end
end
-- This flyout's own words, from its icon window at Okay: `changes` gives each setting's key its value, or F.DEFAULT
-- for none of its own. Out of a fight. A change of size, background, ranks or items of none is laid out; the rest is
-- told to the secure code alone.
function F.SetSets(flyout, changes)
    if InCombatLockdown() then return false, TEXT.fight end
    if not (list and flyout and type(changes) == "table") then return false end
    local sets, laid, changed = type(flyout.sets) == "table" and flyout.sets or {}, false, false
    for _, key in ipairs(F.SETS) do
        local value = changes[key]
        if value == F.DEFAULT then value = nil end
        if changes[key] ~= nil and sets[key] ~= value then
            sets[key] = value
            changed = true
            if F.SETS_LAID[key] then laid = true end
        end
    end
    flyout.sets = next(sets) ~= nil and sets or nil
    if not changed then return true end
    if laid then
        -- laid out again, and left open if it was, to be seen as it changes (its window sets each at once)
        local unit = Run(flyout).unit
        local shown = unit ~= nil and open == unit
        F.Apply()
        unit = Run(flyout).unit
        if shown and unit then F.Show(unit.index) end
    else
        F.TellSets()
    end
    return true
end

-- flyout size against the game's own (1): the flyout's own, else the profile's
F.SIZE_MIN, F.SIZE_MAX = SIZE_MIN, SIZE_MAX
function F.Size(flyout)
    local data = P.Data()
    local size = tonumber(F.Own(flyout, "size")) or (data and tonumber(data.size)) or 1
    return math.max(SIZE_MIN, math.min(SIZE_MAX, size))
end

-- The words on a flyout's icons (its key, its count and its cooldown's numbers) as large as those on the bar buttons
-- beside it at most: a flyout larger than the game's own grows its icons, and their words stay the size they are at
-- 100%. A flyout smaller than the game's own has them smaller with its icons, as now. Players' asks: (issue 3) "when
-- increasing the icons's size to match action bar size, the text count on the icons (bottom right of a button)
-- increases as well, which does not make it look coherent to wow's UI"; (issue 4) "to be able to adjust the font
-- size of the i.e. CD Timer", both with flyouts at 150%. The whole flyout is drawn larger by its scale (Lay): its
-- words are drawn smaller again by as much, by the game's own text scale.
-- How large the key, the count and the cooldown's numbers are drawn on a flyout's icons, against their fonts: as the
-- flyout's bar button draws its own, scaled to the icon. On icons smaller than the button they are smaller, and stay
-- inside them: his snip (2026-12-10, Forever, "1:46" past both sides of a flyout's icon) and words, "normal
-- fontsize?", then "yes fix the thing that fixes both". On icons larger than it they are no larger than the button's:
-- issue 4, "change CD Timer font size", of a flyout at 150%. With no button to go by (one asleep on a page out of
-- view), no larger than at the game's own flyout size.
function F.WordScale(flyout, frame, host)
    local iw, hw = frame and frame:GetWidth(), host and host:GetWidth()
    local ie, he = frame and frame:GetEffectiveScale(), host and host:GetEffectiveScale()
    if iw and hw and ie and he and iw > 0 and hw > 0 and ie > 0 and he > 0 then return math.min(he / ie, iw / hw) end
    return math.min(1, 1 / F.Size(flyout))
end
-- The bar button's own lettering for a line of words of an icon, where the button has that line: a bar addon or the
-- client may draw its key larger than the game's template does. Read on his client (2026-12-10, Forever, /ffdev
-- shiptest): at 0.67 of the bar the key was drawn 5.8 against the bar's 10.8, in the template's smaller font.
function F.Lettering(words, theirs)
    if not (words and words.SetFont and theirs and theirs.GetFont) then return end
    local ok, file, size, flags = pcall(theirs.GetFont, theirs)
    if ok and type(file) == "string" and type(size) == "number" and size > 0 then
        words:SetFont(file, size, flags or "")
    end
end
function F.Words(frame)
    local unit = frame.flyout and Run(frame.flyout).unit
    local host = unit and unit.host
    local scale = F.WordScale(frame.flyout, frame, host)
    if host then
        F.Lettering(frame.key, host.HotKey)
        F.Lettering(frame.count, host.Count)
    end
    for _, words in ipairs({ frame.key, frame.count }) do
        if words.SetTextScale then words:SetTextScale(scale) end
    end
    local cool = frame.cooldown
    local numbers = cool and cool.GetCountdownFontString and cool:GetCountdownFontString()
    if numbers and numbers.SetTextScale then numbers:SetTextScale(scale) end
end

function F.SetSize(size)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    size = math.max(SIZE_MIN, math.min(SIZE_MAX, tonumber(size) or 1))
    if size == 1 then
        data.size = nil
    else
        data.size = size
    end
    F.Apply()
    return true
end

-- An icon's own key (or pad button) inside its flyout; nil gives it back
-- its place's. Only its own flyout must not use the key twice.
function F.SetKey(flyout, i, key, pad)
    if InCombatLockdown() then return false, TEXT.fight end
    local entry = flyout and flyout.entries[i]
    if not entry then return false end
    local field = pad and "pad" or "key"
    for _, other in ipairs(Full(flyout)) do
        if other ~= entry and other[field] == key then other[field] = nil end
    end
    entry[field] = key
    local unit = Run(flyout).unit
    local shown = unit ~= nil and open == unit
    if root then Rebind() end
    -- the open one's picks are bound by the snippet: run it again
    if shown then F.Show(unit.index) end
    return true
end

-- While an icon is hovered in the game's Quick Keybind Mode, a mouse button other than the left and the right
-- pressed on it is the key being set and casts nothing (ENTRY_WRAP). Not said in a fight: nothing is set then.
function F.Binding(on)
    local want = on and true or nil
    if root and not InCombatLockdown() and root:GetAttribute("binding") ~= want then
        root:SetAttribute("binding", want)
        -- a flyout is opened in the mode to have keys set: the two mouse buttons are not taken for one
        if want then F.AwayRest() end
    end
end

-- Every icon's own key and pad button as they are now (F.Keys), and put back as they were then (F.SetKeys): for
-- the game's Cancel in its Quick Keybind Mode (UI/Keys.lua). In a fight they are bound when it is over.
function F.Keys(flyout)
    local out = {}
    for _, entry in ipairs(Full(flyout)) do out[#out + 1] = { entry = entry, key = entry.key, pad = entry.pad } end
    return out
end
function F.SetKeys(flyout, kept)
    for _, was in ipairs(kept) do was.entry.key, was.entry.pad = was.key, was.pad end
    if InCombatLockdown() then
        pending = true
        return true
    end
    local unit = Run(flyout).unit
    local shown = unit ~= nil and open == unit
    if root then Rebind() end
    if shown then F.Show(unit.index) end
    return true
end

-- the key and pad button each icon of a flyout on the bars is picked with
-- Gives a flyout a shape of the player's own: a side of its button, and a
-- way to lie along it or none for straight out. No side: the bar's way
-- again. `live`: laid again at once and left open, while it is being turned.
-- `mid`: lying along the side, centered on the button.
function F.SetShape(flyout, side, lie, live, mid)
    if InCombatLockdown() then return false, TEXT.fight end
    if not (list and flyout) or (side ~= nil and not Art.SIDES[side]) then return false end
    flyout.side, flyout.run, flyout.mid = side, nil, nil
    for _, across in ipairs(side and ACROSS[side] or {}) do
        if across == lie then flyout.run = lie end
    end
    if flyout.run and mid then flyout.mid = true end
    local unit = Run(flyout).unit
    if live and unit then
        Lay(unit)
        return true
    end
    local shown = unit ~= nil and open == unit
    F.Apply()
    unit = Run(flyout).unit
    if shown and unit then F.Show(unit.index) end
    return true
end

-- Whether flyouts leave out the items the player has none of, and take them back when there are some again:
-- the profile's, off unless turned on. Off, such an item stays in its place, grayed, as on a bar. One that
-- fills itself hides them anyway.
-- It was on unless turned off, and so an item of none was left out the moment it went in, the one on the bar
-- button itself as well. His words (2026-11-30), of a bandage he had none of on a button and a drink dragged
-- onto it: "i still want it in the flyout unless i'm using an auto flyout that updates what shows in flyout
-- automatically." (Until 1.1.10 a profile kept `showLacking` for the box unticked: read no more.)
function F.Hiding(flyout)
    local own = F.Own(flyout, "hide")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.hideLacking == true
end
function F.SetHiding(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.hideLacking = on and true or nil
    data.showLacking = nil
    F.Apply()
    return true
end

-- Whether a flyout on a bar of gamepad mode opens around its button, each icon on the side its pad
-- button is: the profile's, on unless turned off. One with a shape of its own keeps that shape.
function F.Around()
    local data = P.Data()
    return not (data and data.padStrip)
end
function F.SetAround(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.padStrip = not on or nil
    F.Apply()
    return true
end

-- Whether a flyout that stands around its button has a round plate behind it, to tell at a glance
-- that it is open: the profile's, on unless turned off.
function F.Plate()
    local data = P.Data()
    return not (data and data.padBare)
end

-- Whether a flyout's background is drawn (the game's strip behind its icons, and the round plate behind
-- icons around a button), and how opaque it is: the profile's, shown and whole unless set otherwise.
-- His words (2026-11-24): "bro what is this \"smaller, larger\" lmao. just throwing away ui principles? why
-- not just follow the api's scroll anyway?" with a snip of the game's own stepper slider, and "i feel like
-- we should have a button for \"match base icon size\" (which does what you would think) and maybe a box
-- nearby to toggle whether the flyout background is shown at all, and an opacity for the flyout
-- background."
-- A flyout's own word on it is one number, the opacity, 0 for none.
function F.Back(flyout)
    local own = tonumber(F.Own(flyout, "back"))
    if own then return own > 0 end
    local data = P.Data()
    return not (data and data.noBack)
end
function F.SetBack(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.noBack = not on or nil
    F.Apply()
    return true
end
function F.BackAlpha(flyout)
    local data = P.Data()
    local own = tonumber(F.Own(flyout, "back"))
    local alpha = own and own > 0 and own or (data and tonumber(data.backAlpha)) or 1
    return math.max(0, math.min(1, alpha))
end
-- Drawn on the flyouts as they stand, and nothing laid out: only a flyout's background art goes by its opacity. Each
-- step of the settings page's slider laid every flyout out afresh and bound every key anew, a drag of it many times
-- over. His words (2026-12-11): "massive lag spikes when changing background opacity slider, flyout size slider.
-- why?"
function F.SetBackAlpha(alpha)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    alpha = math.max(0, math.min(1, tonumber(alpha) or 1))
    data.backAlpha = alpha < 1 and alpha or nil
    for f = 1, used do
        local unit = units[f]
        if unit.flyout and unit.strip and unit.plate then
            Art.Fade(unit.strip, unit.plate, F.BackAlpha(unit.flyout))
        end
    end
    return true
end
-- the size at which a flyout's icons are as large as its bar button's own icon
function F.BarSize() return Art.BUTTON / Art.ICON end
function F.SetPlate(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.padBare = not on or nil
    local was = open
    F.Apply()
    -- left open, to see it change
    if was and was.flyout then
        local unit = Run(was.flyout).unit
        if unit then F.Show(unit.index) end
    end
    return true
end

-- Which cross of the pad presses a button: "dpad", "face", or nil (another pad button, a key, or none).
-- A button of the game's gamepad bars stands on one side of its bar, the D-pad's (Left, its square slots)
-- or the face buttons' (Right, its round ones), as the game's own edit view draws them; a button of the
-- other bars goes by the pad button bound to it, with or without a modifier.
F.SIDE_CROSS = { Left = "dpad", Right = "face" }
F.KEY_CROSS = { PADDUP = "dpad", PADDDOWN = "dpad", PADDLEFT = "dpad", PADDRIGHT = "dpad",
    PAD1 = "face", PAD2 = "face", PAD3 = "face", PAD4 = "face" }
function F.ButtonCross(button)
    if type(button) ~= "table" then return nil end
    if Bars.Pad(button) then
        local parent = button:GetParent()
        local up = parent
        for _ = 1, 4 do
            if type(up) ~= "table" then return nil end
            for side, cross in pairs(F.SIDE_CROSS) do
                local group = up[side]
                if type(group) == "table" then
                    if group == parent then return cross end
                    for _, held in pairs(group) do
                        if held == button then return cross end
                    end
                end
            end
            up = type(up.GetParent) == "function" and up:GetParent() or nil
        end
        return nil
    end
    for _, key in ipairs(Bars.Keys(button)) do
        local cross = F.KEY_CROSS[key:match("([^%-]+)$") or key]
        if cross then return cross end
    end
    return nil
end

-- How a flyout made from now on picks (one made since 1.1.7 carries `cross`). His words (2026-11-24):
-- "shouldnt we have the flyout start d pad for face button bases and face buttons for d pad bases? can
-- have option in settings to always start with d or always with face or always d with d and face with
-- face though too", then "we shouldnt override existing players stuff for that. just have the default
-- change going forward". So the profile's padCross: "opposite" (the usual one), "dpad", "face" or "same".
-- One who had Pick with the face buttons on before (padFace) is given "face" till they choose.
F.CROSSES = { opposite = true, dpad = true, face = true, same = true }
function F.Cross()
    local data = P.Data()
    local cross = data and data.padCross
    if cross and F.CROSSES[cross] then return cross end
    if data and data.padFace == true then return "face" end
    return "opposite"
end
function F.SetCross(cross)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not (data and F.CROSSES[cross]) then return false end
    -- the usual one is kept as nothing, unless an older choice would speak in its stead
    data.padCross = (cross ~= "opposite" or data.padFace == true) and cross or nil
    F.Apply()
    return true
end

-- Whether a controller picks a flyout's icons with its face buttons before its D-pad: the flyout's own
-- word where it has one; for one made since 1.1.7, the profile's padCross by the cross of its button; for
-- one made before, as it always has: the profile's Pick with the face buttons, the D-pad unless that was
-- turned on. Without a flyout: that older choice.
function F.Faces(flyout)
    if flyout and flyout.face ~= nil then return flyout.face == true end
    if flyout and flyout.cross then
        local rule = F.Cross()
        if rule == "dpad" or rule == "face" then return rule == "face" end
        local on = F.ButtonCross(Bars.Named(flyout.host))
        if rule == "same" then return on == "face" end
        return on == "dpad"
    end
    local data = P.Data()
    return data ~= nil and data.padFace == true
end
-- what a flyout would pick with had it no word of its own on it: what "Default" stands for in its icon window
function F.FaceRule(flyout)
    local own = flyout.face
    flyout.face = nil
    local faces = F.Faces(flyout)
    flyout.face = own
    return faces
end
-- one flyout's own word on it; nil gives it the profile's again
function F.SetFace(flyout, on)
    if InCombatLockdown() then return false, TEXT.fight end
    if not (list and flyout) then return false end
    flyout.face = on
    local unit = Run(flyout).unit
    local shown = unit ~= nil and open == unit
    F.Apply()
    unit = Run(flyout).unit
    if shown and unit then F.Show(unit.index) end
    return true
end

-- Whether a flyout's key pressed again while it is open casts the icon picked last from it: the
-- profile's, off unless turned on. A player's ask (2026-11-23): "double tapping a flyout keybind hits the
-- last used spell from it". The secure code has no clock: a second press while open, as such addons do.
function F.Twice(flyout)
    local own = F.Own(flyout, "twice")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.twice == true
end
-- A setting that is the secure code's alone to know is told to it, and that is all: nothing is laid out for it.
-- With a flyout open its keys are bound afresh, as that code binds them (BIND). A layout at each tick of a box
-- made a hitch of each. His words (2026-12-08), with a report of five stutters of 109 to 682 ms in five seconds
-- and megabytes of data made in each: "why stutter so much when change setting".
function F.ToldAlone()
    if open and root and not InCombatLockdown() then root:Execute("local owner = self\n" .. BIND) end
end
function F.SetTwice(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.twice = on and true or nil
    F.TellSets()
    return true
end

-- Whether a press of the mouse anywhere off an open flyout shuts it (F.AWAY): the profile's, off unless turned
-- on, as the game's own flyouts stay open until their button or Escape.
function F.Away(flyout)
    local own = F.Own(flyout, "away")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.away == true
end
-- How long an open flyout left alone stays open before it closes by itself (F.BEAT), in whole seconds: the
-- profile's, never unless a time is set, as the game's own flyouts stay open until their button or Escape. One
-- to five seconds. His words (2026-12-07) on a slider that went to thirty: "30s is crazy. why not have it be
-- from like 1s-5s?" A time saved above five is held to five.
F.WAIT_HIGH = 5
function F.CloseAfter(flyout)
    local data = P.Data()
    local wait = tonumber(F.Own(flyout, "close"))
    if wait == nil then wait = data and tonumber(data.closeAfter) end
    if not wait or wait < 1 then return nil end
    return math.min(F.WAIT_HIGH, math.floor(wait + 0.5))
end
-- The time its slider stands at, the setting on or off: the time set last, kept with the profile so that the box
-- for it unticked and ticked again closes a flyout after the same time; two seconds until one has been set (the
-- players who asked for it: "a couple of seconds").
F.WAIT_USUAL = 2
function F.CloseTime()
    local data = P.Data()
    local kept = data and tonumber(data.closeTime)
    if kept and kept >= 1 then kept = math.min(F.WAIT_HIGH, math.floor(kept + 0.5)) else kept = nil end
    return F.CloseAfter() or kept or F.WAIT_USUAL
end
-- `seconds`: nil or 0 for never
function F.SetCloseAfter(seconds)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    local wait = tonumber(seconds) and math.floor(tonumber(seconds) + 0.5) or 0
    data.closeAfter = wait >= 1 and math.min(F.WAIT_HIGH, wait) or nil
    if data.closeAfter then data.closeTime = data.closeAfter end
    -- The secure code is told the time, and that is all: nothing is laid out for it. A layout at every step of
    -- the slider made a hitch of each. His words (2026-12-07), with a report of thirteen stutters of 100 to 578
    -- ms in six seconds: "why does this have to cause hitches when changing?"
    F.TellSets()
    return true
end
function F.SetAway(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.away = on and true or nil
    -- told to the secure code alone (F.ToldAlone tells why)
    F.TellSets()
    return true
end
-- Whether the key of another bar button shuts an open flyout (F.OTHER): the profile's, off unless turned on, as
-- the game's own flyouts stay open until their button or Escape.
function F.Other(flyout)
    local own = F.Own(flyout, "other")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.other == true
end
function F.SetOther(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.other = on and true or nil
    -- Told to the secure code alone (F.ToldAlone tells why): the bar buttons' keys are listed for it already. Only
    -- if those have changed since, with the setting off and nobody looking, are the keys bound afresh for it, no
    -- flyout open (F.TellSets).
    F.TellSets()
    return true
end
-- What a click on a flyout's bar button does, by the mouse button: the left, the right and the middle each open the
-- flyout ("open"), cast what its button shows ("cast"), open its window ("win") or do nothing ("none"). As shipped
-- the left and the middle open the flyout and the right its window (P.CLICK_DOES). The flyout's own word, else the
-- profile's.
-- His words (2026-12-10): "i think, unfortunately, a lot of ppl using this addon will be clickers ... i feel like maybe
-- we should allow all of those to be changed", and of where, "of course GENERAL settings". A player's comment the same
-- hour: "Left-Click => Use the 'active' Spell, Right-Click => Open Flyout, Middle-Click => Config".
-- They were kept the other way about in 1.6.0, a click for each of the three things (with a key held, too), and read
-- from there at login (Core/Profiles.lua, P.ClicksNew). His words (2026-12-11): "maybe like... \"Keybind action:\",
-- \"Left-click action:\", \"Right-click action\"? just trying to make it more intuitive and less jumbled."
-- A CLICK WITH CTRL, ALT OR SHIFT HELD (F.HELD: "clickCtrl", "clickAlt", "clickShift") does one of those four on
-- whichever of the three mouse buttons, or what the click does alone ("same", as shipped). With more than one held,
-- the first of them in that order that has a word of its own. His words (2026-12-11), of leaving held keys out:
-- "yeah we should put them back. but how to do so without making it convoluted/confusing/bloated", and his pick of
-- one row for the three keys.
F.CLICK_KEYS = P.CLICK_DOES
F.CLICK_BUTTONS = { LeftButton = "clickLeft", RightButton = "clickRight", MiddleButton = "clickMiddle" }
F.CLICK_DOES = { open = true, cast = true, win = true, none = true }
F.HELD = { "clickCtrl", "clickAlt", "clickShift" }
F.HELD_DOWN = { clickCtrl = IsControlKeyDown, clickAlt = IsAltKeyDown, clickShift = IsShiftKeyDown }
function F.Click(flyout, key)
    local held = F.HELD_DOWN[key] ~= nil
    local function Fits(value) return F.CLICK_DOES[value] or (held and value == "same") end
    local own = F.Own(flyout, key)
    if Fits(own) then return own end
    local data = P.Data()
    local set = data and data[key]
    if Fits(set) then return set end
    return held and "same" or F.CLICK_KEYS[key]
end
function F.SetClick(key, value)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    local held = F.HELD_DOWN[key] ~= nil
    local shipped = held and "same" or F.CLICK_KEYS[key]
    if not (data and shipped and (F.CLICK_DOES[value] or (held and value == "same"))) then return false end
    data[key] = value ~= shipped and value or nil
    F.TellSets()
    return true
end
-- What a click of this mouse button, with the keys held now, does on the flyout's bar button: "open", "cast", "win" or
-- nil (as HOST_WRAP reads them). A click of any other button opens the flyout.
function F.ClickDoes(flyout, button)
    local key = F.CLICK_BUTTONS[button]
    if not key then return "open" end
    local does = F.Click(flyout, key)
    for _, held in ipairs(F.HELD) do
        local over = F.HELD_DOWN[held]() and F.Click(flyout, held) or "same"
        if over ~= "same" then
            does = over
            break
        end
    end
    if does == "none" then return nil end
    return does
end
-- THE MOUSE WHEEL ON A FLYOUT'S BAR BUTTON. With the setting on, the wheel turned with the mouse on the bar button of
-- a flyout that shows the last one used (F.ShowsLast) changes the one shown to the next icon of the flyout, or the
-- one before, without opening it; the click set for casting (F.Click) then casts that one. The profile's, off unless
-- turned on (with it on, the wheel does not reach the camera while the mouse is on such a button), and each flyout's
-- own. Not for a flyout whose key casts its icons in turn, or help or harm: its button shows what that casts. (One
-- whose keybind casts what its button shows has it: the wheel picks, the keybind casts.) A player's ask on CurseForge
-- (2026-12-10): "Let me mouse wheel to cycle between flyout options without flying out."
function F.Wheel(flyout)
    local own = F.Own(flyout, "wheel")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.wheel == true
end
function F.SetWheel(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.wheel = on and true or nil
    F.TellSets()
    return true
end
-- Whether the wheel does anything on this flyout's button. Not in the game's Quick Keybind Mode: there the wheel
-- turned over a bar button is that button's new key, and the game's to hear.
function F.WheelOn(flyout)
    if ns.Keys ~= nil and ns.Keys.On() then return false end
    return flyout ~= nil and F.Wheel(flyout) and F.ShowsLast(flyout) and not (F.KeyCasts and F.KeyCasts(flyout))
end
-- A FLYOUT'S KEYBIND CASTS WHAT ITS BAR BUTTON SHOWS, in place of opening the flyout: the last one used where the
-- button shows that, otherwise the button's own ability. The profile's, off as shipped (a flyout's key opens it, as
-- the game's own flyouts), and each flyout's own. A click still opens it, by the clicks set for that. Its keys click
-- the flyout's caster (Core/Order.lua: F.KeyShownOn, SHOWN_PICK), as those of one casting its icons in turn do. A
-- player's ask on CurseForge (2026-12-11): "a setting for a flyout's key to cast the icon shown on its button,
-- instead of opening the flyout".
function F.KeyShown(flyout)
    local own = F.Own(flyout, "keyShown")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.keyShown == true
end
function F.SetKeyShown(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    on = on and true or nil
    if data.keyShown == on then return true end
    data.keyShown = on
    -- every flyout's keys are bound afresh, to its caster or to its arrow
    F.Apply()
    return true
end
F.WHEEL_NAME = "FallensFlyoutsWheel"
-- At the wheel, in a fight too: the icon picked last is taken to be the next of the flyout's icons in view (the wheel
-- turned down) or the one before (up), going round at the ends. The addon's own code then shows it (F.NoteLast).
F.WHEEL_TURN = [[
    local root = self:GetFrameRef("root")
    local f = self:GetAttribute("ffindex")
    if not (root and f) or not root:GetAttribute("showslast" .. f) then return end
    if root:GetAttribute("caster" .. f) and not root:GetAttribute("keyshown" .. f) then return end
    local count = root:GetAttribute("count" .. f) or 0
    if count < 1 then return end
    local last, at = root:GetAttribute("last" .. f), 0
    for spot = 1, count do
        if root:GetAttribute("at" .. f .. "_" .. spot) == last then at = spot end
    end
    local step = delta < 0 and 1 or -1
    if at == 0 and step < 0 then at = 1 end
    for _ = 1, count do
        at = (at - 1 + step) % count + 1
        local name = root:GetAttribute("at" .. f .. "_" .. at)
        local icon = name and root:GetFrameRef(name)
        if icon and icon:IsShown() then
            root:SetAttribute("last" .. f, name)
            return
        end
    end
]]
-- its frame over its bar button while the wheel does something there, out of a fight (F.SetsLay)
function F.WheelLay(unit)
    local wheel = unit and unit.wheel
    if not wheel or InCombatLockdown() then return end
    local host = unit.host
    if type(host) == "table" and F.WheelOn(unit.flyout) then
        wheel:SetParent(host)
        wheel:ClearAllPoints()
        wheel:SetAllPoints(host)
        wheel:Show()
    else
        wheel:Hide()
    end
end

-- every flyout's, as the game's Quick Keybind Mode comes and goes (UI/Keys.lua)
function F.WheelsLay()
    for f = 1, used do F.WheelLay(units[f]) end
end

-- Whether the mouse moved onto a flyout's bar button or its arrow opens the flyout (F.HOVER): the profile's, off
-- unless turned on, as the game's own flyouts open only on a click.
function F.Hover(flyout)
    local own = F.Own(flyout, "hover")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.hover == true
end
function F.SetHover(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.hover = on and true or nil
    -- told to the secure code alone (F.ToldAlone tells why), with the time a flyout opened so stays open
    F.TellSets()
    return true
end

-- Whether an icon of an open flyout shows its key, or its pad button's symbol: the profile's, on unless turned
-- off, as the game's bar buttons show theirs. A player's ask (issue 3): "a way to not display the keybinds in the
-- flyouts to gain legibility". In the game's Quick Keybind Mode they show all the same: there a key is being set.
function F.ShowKeys(flyout)
    local own = F.Own(flyout, "keys")
    if own ~= nil then return own == true end
    local data = P.Data()
    return not (data and data.noKeys == true)
end
function F.SetShowKeys(on)
    local data = P.Data()
    if not data then return false end
    data.noKeys = (not on) or nil
    -- the words on the icons, and nothing else
    for f = 1, used do Labels(units[f]) end
    return true
end

-- Whether a flyout's icons are given keys while it is open (each icon's own, else its spot's under Default flyout
-- binds): the profile's, on unless turned off. Off, the mouse picks them, and in gamepad mode the controller's
-- buttons; the keys keep their usual use. The flyout's own key opens and shuts it either way.
-- A player's comment on CurseForge (2026-12-11): "Could you make it so keybinds are a toggle for flyouts? I
-- really only want this for abilities that dont need keybinds." His words (2026-12-12): "maybe they mean the binds
-- that are auto-created. like we could have a toggle to not automatically bind at all i guess", and "i don't like
-- negative-wording toggles though. so it should be more like \"Automatically keybind flyouts\", enabled by default,
-- but you can turn it off."
function F.Bind(flyout)
    local own = F.Own(flyout, "bind")
    if own ~= nil then return own == true end
    local data = P.Data()
    return not (data and data.noBind == true)
end
function F.SetBind(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.noBind = (not on) or nil
    -- the keys bound afresh, with none open, and the words on the icons
    if root then
        F.Shut()
        Rebind()
    end
    for f = 1, used do Labels(units[f]) end
    return true
end

-- Whether a flyout stays open after a cast from it, until its key, a click on its button, Escape or a closing setting
-- shuts it: the profile's, off unless turned on, as the game's own flyouts shut at a pick. Told to the secure code
-- alone (ENTRY_WRAP).
-- A player's comment on CurseForge (2026-12-11): "I've selected \"Click elsewhere to shut a flyout\"... I've
-- put 6 buffs into one flyout but the flyout closes each time I apply a buff... I was hoping to be able to open a
-- flyout.. apply all buffs then close it by clicking elsewhere". His words (2026-12-12): "and yes keep a flyout open
-- after casting from it".
function F.Keep(flyout)
    local own = F.Own(flyout, "keep")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.keep == true
end
function F.SetKeep(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.keep = on and true or nil
    F.TellSets()
    return true
end

-- The icon of each flyout picked last, as the secure code knows it (in a fight too), kept with the
-- flyout, so that it lasts through a layout and a login.
function F.KeepLast()
    if not root then return end
    for f = 1, used do
        local unit = units[f]
        local name = root:GetAttribute("last" .. f)
        local frame = name and _G[name]
        if unit.flyout and frame and frame.entry then unit.flyout.last = Copy(frame.entry) end
    end
end
-- the icon of a laid out flyout that holds what was picked last from it
function F.LastIcon(unit)
    local last = unit.flyout and unit.flyout.last
    if type(last) ~= "table" then return nil end
    for i, frame in ipairs(unit.entries) do
        local entry = unit.flyout.entries[i]
        if entry and Same(entry, last) then return frame end
    end
end

-- A player's ask, passed on by him (2026-11-25): "someone requested the flyout icon to change to be whatever
-- the last-casted spell from the flyout is."
-- With this on, a flyout's bar button shows the icon picked from it last, as a bar button holding that one shows
-- it: its icon, cooldown, dimming, number and tooltip. The profile's, off as shipped. What was picked last is
-- kept with the flyout (F.KeepLast, F.NoteLast), so it shows from the first moment it is turned on.
function F.ShowLast()
    local data = P.Data()
    return data ~= nil and data.showLast == true
end
function F.SetShowLast(on)
    local data = P.Data()
    if not data then return false end
    data.showLast = on and true or nil
    -- in a fight too: only what is drawn on the buttons changes with it
    if InCombatLockdown() then
        for f = 1, used do
            if units[f].flyout then Face(units[f]) end
        end
        pending = true
        return true
    end
    F.Apply()
    return true
end
-- One flyout may have its own word on it, whatever the setting says: on or off for this flyout alone, kept with
-- the flyout (`showLast` true or false); none, and it goes by the setting.
-- His words (2026-11-30): "the advanced settings should also let one pick whether to show last used ability
-- from the flyout ... like we do in our settings menu (ofc they should be syncd). and allow picking whether true
-- for this specific flyout or all flyouts. aka allow an exception to be made for a specific flyout from its
-- advanced settings."
function F.ShowsLast(flyout)
    if flyout and flyout.showLast ~= nil then return flyout.showLast == true end
    return F.ShowLast()
end
-- `on`: true or false for this flyout alone, nil to go by the setting again
function F.SetShowsLast(flyout, on)
    if not flyout then return false end
    if on == nil then flyout.showLast = nil else flyout.showLast = on and true or false end
    local unit = Run(flyout).unit
    -- the click set for casting goes by it (HOST_WRAP): told now where it can be, else at the next layout
    if unit and root and not InCombatLockdown() then
        root:SetAttribute("showslast" .. unit.index, F.ShowsLast(flyout) or nil)
        F.WheelLay(unit)
    end
    if unit then Face(unit) end
    return true
end
-- the entry a flyout's bar button shows as the last one used, while that is on and the flyout still holds it
function F.LastEntry(unit)
    local flyout = unit and unit.flyout
    -- a flyout whose key casts its icons in turn shows the one it casts next (Core/Order.lua)
    if F.KeyCasts and F.KeyCasts(flyout) then return F.OrderNext(unit) end
    local last = flyout and flyout.last
    if not (type(last) == "table" and F.ShowsLast(flyout)) then return nil end
    for _, entry in ipairs(flyout.entries or {}) do
        if Same(entry, last) then return entry end
    end
end
-- A pick from a flyout, in a fight too: the one the secure code says was picked last is kept with the flyout,
-- and its bar button shows it at once where that is on.
function F.NoteLast(unit)
    if not (root and unit and unit.flyout) then return end
    local name = root:GetAttribute("last" .. unit.index)
    local frame = name and _G[name]
    local entry = frame and frame.entry
    if not entry then return end
    local was = unit.flyout.last
    if type(was) == "table" and Same(was, entry) then return end
    unit.flyout.last = Copy(entry)
    if F.ShowsLast(unit.flyout) then Face(unit) end
end
-- The bar button showing the last one used looks as a button holding it: that one's sweep, dimming and number,
-- drawn over the button's own; those of the button (what its slot holds) are put out of sight meanwhile, and
-- given back as they were. Drawings only: in a fight too.
do
    local OWN = { "cooldown", "chargeCooldown", "Count" }
    -- whether sweeps go without numbers, read once for a pass over every button (F.LastLooks)
    local passBare
    local function GiveBack(unit)
        local on, was = unit.hushedOn, unit.hushed
        for part, alpha in pairs(on and was or {}) do
            local region = on[part]
            if type(region) == "table" and region.SetAlpha then region:SetAlpha(alpha) end
        end
        unit.hushedOn, unit.hushed = nil, nil
    end
    -- The bar button is lit while the one it shows is being cast, as the game lights a bar button for what its slot
    -- holds (ActionButton.lua, UpdateState: the button is checked while its action is the one going on). The game
    -- lights it for its slot's own ability, which is another than the one shown: the game's word is put right after
    -- each time it says it, and given back when the button shows its own again. His snip and words (2026-12-10), of a
    -- help or harm flyout on Z showing Wrath beside a plain Wrath on 2: "when i cast it, it doesn't glow. instead,
    -- the duplicate at 2 for wrath glows properly. why not the z one?" (Kept on F: no local variables to spare.)
    F.litOf, F.litHooked = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
    -- whether an ability is the one being cast now, by the game's word; one it keeps back is taken as no
    local function Going(kind, id)
        local on
        if kind == "spell" and C_Spell.IsCurrentSpell then
            on = C_Spell.IsCurrentSpell(id)
        elseif kind == "item" and C_Item.IsCurrentItem then
            on = C_Item.IsCurrentItem(id)
        end
        return not Hidden(on) and on == true
    end
    local function Light(host, on)
        F.lighting = true
        host:SetChecked(on)
        F.lighting = nil
    end
    function F.FaceLit(unit, known)
        local host = unit.host
        if type(host) ~= "table" or type(host.SetChecked) ~= "function" then host = nil end
        local entry = host and unit.hushedOn == host and unit.face:IsShown() and (known or F.LastEntry(unit)) or nil
        local was = unit.litHost
        if was and (not entry or was ~= host) then
            -- given back: lit for what its slot holds, as the game has it
            unit.litHost, unit.lit = nil, nil
            F.litOf[was] = nil
            local slot = Bars.Slot(was)
            local going = C_ActionBar and C_ActionBar.IsCurrentAction
            local own = slot and going and going(slot)
            Light(was, not Hidden(own) and own == true)
        end
        if not entry then return end
        local kind, id = Casts(entry)
        local lit = Going(kind, id)
        -- as it is lit already, by this (the game's own lighting of it is put right as it comes, below): nothing done
        if unit.litHost == host and unit.lit == lit and F.litOf[host] == unit and F.litHooked[host] then return end
        unit.litHost, unit.lit = host, lit
        F.litOf[host] = unit
        if not F.litHooked[host] then
            F.litHooked[host] = true
            hooksecurefunc(host, "SetChecked", function(self)
                local owner = F.litOf[self]
                if F.lighting or not (owner and owner.litHost == self) then return end
                Light(self, owner.lit == true)
            end)
        end
        Light(host, unit.lit)
    end
    function F.LastLook(unit)
        local host, entry = unit.host, F.LastEntry(unit)
        local cool, count = unit.lastCool, unit.lastCount
        if not (host and entry and unit.face:IsShown()) then
            unit.lookKind, unit.lookId, unit.lookLast = nil, nil, nil
            GiveBack(unit)
            cool:Clear()
            cool:Hide()
            count:Hide()
            if F.Broken(unit.flyout) then
                unit.face:SetVertexColor(F.BROKEN[1], F.BROKEN[2], F.BROKEN[3])
            else
                unit.face:SetVertexColor(1, 1, 1)
            end
            F.FaceRange(unit)
            F.FaceLit(unit)
            return
        end
        if unit.hushedOn ~= host then
            GiveBack(unit)
            unit.hushedOn, unit.hushed = host, {}
            for _, part in ipairs(OWN) do
                local region = host[part]
                if type(region) == "table" and region.GetAlpha and region.SetAlpha then
                    unit.hushed[part] = region:GetAlpha()
                    region:SetAlpha(0)
                end
            end
        end
        -- The sweep where the button's own is, at its level; the number where the button writes its own. Set where
        -- they are once for a button, and again only when the button is another: they were set anew at every
        -- word of the game's about a cooldown (read on his client, /ffdev perf: nine buttons, fifteen times a
        -- second, most of what the addon did in a fight).
        local own, mark = host.cooldown, host.Count
        if type(mark) ~= "table" or not mark.GetPoint then mark = nil end
        if unit.lookOn ~= host or unit.lookMark ~= mark then
            unit.lookOn, unit.lookMark = host, mark
            cool:ClearAllPoints()
            cool:SetAllPoints(unit.face)
            count:ClearAllPoints()
            if mark then
                count:SetAllPoints(mark)
            else
                count:SetPoint("BOTTOMRIGHT", unit.face, "BOTTOMRIGHT", -2, 2)
            end
        end
        if type(own) == "table" and own.GetFrameLevel then
            local level = own:GetFrameLevel()
            if cool:GetFrameLevel() ~= level then cool:SetFrameLevel(level) end
        end
        local kind, id = Casts(entry)
        local bare = passBare
        if bare == nil then bare = C_CVar.GetCVar("countdownForCooldowns") ~= "1" end
        if unit.lookBare ~= bare then
            unit.lookBare = bare
            cool:SetHideCountdownNumbers(bare)
        end
        Sweep(cool, kind, id)
        cool:Show()
        unit.faceClear = Dim(unit.face, kind, id)
        Count(count, kind, id)
        count:Show()
        -- What it shows, as the game is asked about it (Casts), kept for the looks of one thing alone below: the icon a
        -- button shows changes only by way of this look (Face runs it), so those need not work it out again.
        -- (and the flyout's record of the one picked last as it stood then: another since, and the whole look is due)
        unit.lookKind, unit.lookId, unit.lookLast = kind, id, unit.flyout and unit.flyout.last
        F.FaceRange(unit, entry)
        F.FaceLit(unit, entry)
    end
    -- whether a button's whole look stands, so that one thing of it alone can be drawn anew by what it kept
    local function Kept(unit)
        local host = unit.host
        return host ~= nil and unit.lookKind ~= nil and unit.hushedOn == host and unit.lookOn == host
            and unit.face:IsShown() and unit.flyout ~= nil and unit.lookLast == unit.flyout.last
    end
    -- THE LOOK BY WHAT CHANGED. The game's word that a cast began or ended changes only which buttons are lit, and its
    -- word that what can be cast changed, only their dimming. Each ran the whole look of every button showing the last
    -- one used: its sweep, dimming, count, range and light. Read on his client (2026-12-11, /ffdev perf, ten such
    -- buttons): 423 such passes in a minute, 381 of them for what can be cast and 118 for a cast against 26 for a
    -- cooldown, 0.67 ms each, and so most of what the addon did at rest. His snip of the game's own list of what each
    -- addon takes, the addon first in it, and his words: "this is an incredibly simple addon. the memory/storage/cpu
    -- should be extremely small. this is not okay."
    -- Their dimming alone: what can be cast changed. (The icon is colored anew, so the tint of being out of reach is
    -- painted again after, by the range last found.) One not yet set up for its button has the whole look.
    function F.LastDims()
        for f = 1, used do
            local unit = units[f]
            if unit.hushedOn then
                if Kept(unit) then
                    unit.faceClear = Dim(unit.face, unit.lookKind, unit.lookId)
                    -- (only where the bars tint an icon out of reach is there anything to paint over the dimming)
                    if unit.faceTinted or (unit.faceFar and F.FarTint()) then F.FacePaint(unit) end
                else
                    F.LastLook(unit)
                end
            end
        end
    end
    -- Their sweeps and counts alone: a cooldown began or ended, or a charge was spent or came back. (The game draws
    -- its own bar buttons' cooldowns at these words and nothing else of them: ActionButton.lua.) Three such words
    -- come with every cast, each in a frame of its own, and each ran the whole look of every such button: read on his
    -- client (2026-12-11), a key cast from over and over, 128 whole looks for 42 casts. His words: "it still goes up to
    -- like 1% when i spam one".
    function F.LastCools()
        for f = 1, used do
            local unit = units[f]
            if unit.hushedOn then
                if Kept(unit) then
                    Sweep(unit.lastCool, unit.lookKind, unit.lookId)
                    Count(unit.lastCount, unit.lookKind, unit.lookId)
                else
                    F.LastLook(unit)
                end
            end
        end
    end
    -- which of them are lit alone: a cast began or is over
    function F.LastLits()
        for f = 1, used do
            local unit = units[f]
            if unit.hushedOn then
                local host = unit.host
                -- lit by this already, for what it shows still: the game is asked whether that is being cast, and the
                -- button lit anew only where the answer is another
                if Kept(unit) and unit.litHost == host and F.litOf[host] == unit and F.litHooked[host] then
                    local lit = Going(unit.lookKind, unit.lookId)
                    if lit ~= unit.lit then
                        unit.lit = lit
                        Light(host, lit)
                    end
                else
                    F.FaceLit(unit)
                end
            end
        end
    end
    -- every button showing the last one used, after a cooldown, a cast or the bags changed
    function F.LastLooks()
        passBare = nil
        for f = 1, used do
            if units[f].hushedOn then
                -- the game's setting for numbers on a sweep is read once for them all
                if passBare == nil then passBare = C_CVar.GetCVar("countdownForCooldowns") ~= "1" end
                F.LastLook(units[f])
            end
        end
        passBare = nil
    end
    -- The game's words that a cooldown, what can be cast or the bags changed come several to a frame and many to
    -- a second (read on his client in a fight: fifteen a second, eleven of them that what can be cast changed).
    -- What they change is drawn once for them all, later in that same frame: the open flyout's icons and the
    -- buttons showing the last one used. A frame of the addon's that is in view for that moment alone does it,
    -- so nothing is run in a frame with no such word.
    -- And of the words of one frame, what they can have changed between them is drawn: all of it; or the dimming,
    -- the sweeps and counts, the light, or any of those together (F.LOOKS says which a word is; one it does not name,
    -- or no word at all, is all of it).
    local soon = CreateFrame("Frame")
    soon:Hide()
    F.looks = {}
    F.LOOKS = { ACTIONBAR_UPDATE_STATE = "lit", CURRENT_SPELL_CAST_CHANGED = "lit", SPELL_UPDATE_USABLE = "usable",
        SPELL_UPDATE_COOLDOWN = "cool", ACTIONBAR_UPDATE_COOLDOWN = "cool", BAG_UPDATE_COOLDOWN = "cool",
        SPELL_UPDATE_CHARGES = "cool" }
    soon:SetScript("OnUpdate", function(self)
        self:Hide()
        local needs = F.looks
        local all, usable, lit, cool = needs.all, needs.usable, needs.lit, needs.cool
        needs.all, needs.usable, needs.lit, needs.cool = nil, nil, nil, nil
        if all then
            if open then State(open) end
            F.LastLooks()
            return
        end
        -- (the open flyout's icons: the whole of their look, once, at a word of what can be cast or of a cooldown)
        if open and (usable or cool) then State(open) end
        if usable then F.LastDims() end
        if cool then F.LastCools() end
        if lit then F.LastLits() end
    end)
    function F.Looks(event)
        F.looks[event and F.LOOKS[event] or "all"] = true
        soon:Show()
    end
end

-- whether the ranks of one spell are kept in rank order: the profile's, on unless turned off
function F.Ranked(flyout)
    local own = F.Own(flyout, "ranks")
    if own ~= nil then return own == true end
    local data = P.Data()
    return not (data and data.unranked)
end
function F.SetRanked(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.unranked = not on or nil
    F.Apply()
    return true
end

function F.Picks(flyout)
    local unit = Run(flyout).unit
    return unit and unit.picks
end
-- the key and the pad button icon i of a flyout on the bars is picked with, and whether either is the
-- icon's own (set for it in this flyout) and not its spot's
function F.Picked(flyout, i)
    local unit, entry = Run(flyout).unit, flyout.entries[i]
    local pick = unit and unit.picks and unit.picks[i]
    if not (pick and entry) then return nil end
    return pick.key, pick.pad, entry.key ~= nil or entry.pad ~= nil
end
function F.Moved() moved = true end

-- the flyout shown on a button
function F.At(name)
    for f = 1, used do
        local unit = units[f]
        -- one knocked off its button in a fight has none until its ability is set down
        if unit.host and unit.host:GetName() == name then return unit.flyout, unit end
    end
end

-- the flyout an action leads, wherever it is
function F.Of(main)
    local asleep
    for _, flyout in ipairs(list or {}) do
        if Same(flyout.main, main) then
            -- one asleep on a page of Action Bar 1 out of view gives way to one in view
            if not F.Sleeps(flyout) then return flyout end
            asleep = asleep or flyout
        end
    end
    return asleep
end

local function Has(flyout, entry)
    for _, other in ipairs(Full(flyout)) do
        if Same(other, entry) then return true end
    end
    return false
end

-- adds to the button's flyout, making one if needed
-- One more icon for a flyout. Where its icons have been put on spots of the dial, the new one is held
-- to the first free spot from the start: taking another off later must not shift it.
local function Append(flyout, entry)
    local full, new = Full(flyout), Copy(entry)
    local taken, held = {}, false
    for _, other in ipairs(full) do
        if other.spot then taken[other.spot], held = true, true end
    end
    if held then
        local free = 1
        while taken[free] do free = free + 1 end
        new.spot = free
    end
    full[#full + 1] = new
end

-- A flyout that shows nothing (every item left in it one the player has none of) leaves its button looking
-- like any other. Something added on that button is then a flyout made, as the player sees it: the button's
-- own ability goes in first, as in a new one, where the old flyout no longer holds it (its icon was taken off
-- once). It was added to what was left of the old one alone, and the flyout opened without the button's own.
-- His words (2026-11-26): "why is dragging mana ptotion on bandage not keeping bandage in the flyout", "it just
-- stays as flyout icon but expanding icon nada".
-- One that shows icons is left as it is: its own icon taken off by hand stays off.
function F.Bare(flyout)
    if not flyout.main or #flyout.entries > 0 then return false end
    return not Has(flyout, flyout.main)
end
-- the button's own ability into its flyout again, first
function F.LeadIn(flyout)
    Append(flyout, flyout.main)
    local full = Full(flyout)
    table.insert(full, 1, table.remove(full))
end

function F.Stack(button, entry)
    if InCombatLockdown() then return nil, TEXT.fight end
    if not list then return nil end
    local name = button:GetName()
    local flyout = F.At(name)
    local main
    if not flyout then
        main = Bars.Action(button)
        if not main then return nil, TEXT.noLead end
        flyout = F.Of(main)
        -- one asleep on another page of the bar is that page's: this page gets one of its own
        if flyout and F.Sleeps(flyout) then flyout = nil end
        -- one led by the same ability that waits on another slot stays that slot's: a new one is made here
        if flyout and (flyout.at or flyout.slot) ~= Bars.Slot(button) then flyout = nil end
    end
    if flyout then
        if flyout.auto then return nil, TEXT.auto end
        local bare = F.Bare(flyout)
        if bare and Same(flyout.main, entry) then return nil, TEXT.twice end
        if #Full(flyout) + (bare and 1 or 0) >= MAX then return nil, TEXT.full end
        if Has(flyout, entry) then return nil, TEXT.twice end
        flyout.host, flyout.slot = name, F.SlotOn(button)
        Run(flyout).lost = nil
        if bare then F.LeadIn(flyout) end
    else
        if Same(main, entry) then return nil, TEXT.twice end
        -- made now: it picks by New flyouts pick with (F.Faces)
        flyout = { host = name, main = main, entries = { Copy(main) }, slot = F.SlotOn(button), cross = true }
        list[#list + 1] = flyout
    end
    Append(flyout, entry)
    F.Apply()
    return flyout
end

-- Adds to the flyout an action leads, making one if needed. `button` is where
-- the lead sits when that is known; without one the flyout finds its button.
function F.StackLed(main, entry, button)
    if InCombatLockdown() then return nil, TEXT.fight end
    if not (list and main and entry) then return nil end
    if Same(main, entry) then return nil, TEXT.twice end
    local name = button and button:GetName()
    local flyout = name and F.At(name)
    if not (flyout and Same(flyout.main, main)) then flyout = F.Of(main) end
    -- one asleep on another page of the bar is that page's: a button in view gets one of its own
    if flyout and name and F.Sleeps(flyout) then flyout = nil end
    if flyout and flyout.auto then return nil, TEXT.auto end
    if flyout then
        if not Has(flyout, entry) then
            local bare = F.Bare(flyout)
            if #Full(flyout) + (bare and 1 or 0) >= MAX then return nil, TEXT.full end
            if bare then F.LeadIn(flyout) end
            Append(flyout, entry)
        end
    else
        flyout = { host = name or "", main = Copy(main), entries = { Copy(main), Copy(entry) }, cross = true }
        list[#list + 1] = flyout
    end
    if name then
        flyout.host, flyout.slot = name, F.SlotOn(button)
        Run(flyout).lost = nil
    end
    -- its button is looked for at the next pass
    moved = true
    F.Apply()
    return flyout
end

-- The secure code added an icon to a flyout in a fight: it is saved, and drawn, which addon code may
-- still do then (an icon's picture, its key's text). `n`: its place; `id`: a spell or an item, or a
-- macro's place in the list. All of it is laid afresh when the fight is over.
function F.Added(f, n, kind, id, to, part)
    local unit = units[f]
    local flyout, frame = unit and unit.flyout, unit and unit.entries[n]
    if not (flyout and frame) then return end
    local entry = { kind = kind, id = id }
    if kind == "macro" then entry = Macros.Entry(id) or { kind = kind, id = (GetMacroInfo(id)) } end
    local held = unit.lifted
    unit.lifted = nil
    local new
    if held and held.frame == frame and Same(held.entry, entry) then
        new = held.entry
        local whole = Full(flyout)
        whole[#whole + 1] = new
    else
        Append(flyout, entry)
        local whole = Full(flyout)
        new = whole[#whole]
    end
    if flyout.all then flyout.entries[#flyout.entries + 1] = new end
    frame.entry, frame.flyout, frame.entryIndex = new, flyout, n
    frame.icon:SetTexture(F.Icon(new))
    -- on the place the secure code gave it (`to`): the ones from there on are a place further out
    if type(to) == "number" and to >= 1 and to < n and flyout.entries[n] == new then
        table.insert(flyout.entries, to, table.remove(flyout.entries, n))
        if flyout.all then
            -- in the whole, right after the one shown before it
            for i = #flyout.all, 1, -1 do
                if flyout.all[i] == new then table.remove(flyout.all, i) end
            end
            local before, place = flyout.entries[to - 1], 1
            for i, other in ipairs(flyout.all) do
                if other == before then place = i + 1 end
            end
            table.insert(flyout.all, place, new)
        end
        table.insert(unit.entries, to, table.remove(unit.entries, n))
        for i, one in ipairs(unit.entries) do one.entryIndex = i end
        unit.shuffled = true
        n = to
    end
    Repick(unit)
    pending = true
    if not InCombatLockdown() then return F.Settle() end
    Labels(unit)
    State(unit)
    ns.Log(("in a fight %s was added to the flyout on %s, at place %d (%s)"):format(Name(new), tostring(flyout.host), n,
        F.Along(part)))
    Tell("added", unit, n)
end
-- and refused to: said in red, as out of a fight
function F.Refused(why) ns.Warn(TEXT[why] or TEXT.fight) end
-- for the log: where on an icon something was let go in a fight, as the secure code read it (F.WHERE)
function F.Along(part)
    -- a reading the game keeps from addon code is not looked at
    if Hidden(part) then return "let go where the game keeps the reading to itself" end
    if type(part) ~= "number" then return "let go on the plus, or with no reading of where on the icon" end
    return ("let go %.2f of the way along the icon's place"):format(part)
end

-- An ability takes the place of the icon at `i`, as on a bar slot: on its spot, with the keys the icon
-- had there. Returns the one that gave way, and the new one. `done`: the secure code has made the icon
-- cast it already, in a fight, and this only saves it.
function F.Replace(flyout, i, entry, done)
    if not done and InCombatLockdown() then return nil, TEXT.fight end
    local old = list and flyout and flyout.entries[i]
    if not old then return nil end
    if not done then
        if flyout.auto then return nil, TEXT.auto end
        if Has(flyout, entry) then return nil, TEXT.twice end
    end
    local new = Copy(entry)
    new.spot, new.key, new.pad = old.spot, old.key, old.pad
    flyout.entries[i] = new
    for place, other in ipairs(flyout.all or {}) do
        if other == old then flyout.all[place] = new end
    end
    if done then return old, new end
    local shown = open ~= nil and open.flyout == flyout
    F.Apply()
    -- still open, as it was
    local unit = shown and Run(flyout).unit
    if unit then F.Show(unit.index) end
    return old, new
end

-- Something carried was let go on an icon, out of a fight: it takes the icon's place, and what the icon
-- held is on the cursor in its stead.
function F.Dropped(frame)
    if InCombatLockdown() or not GetCursorInfo() then return end
    local unit, i = frame.flyoutUnit, frame.entryIndex
    local flyout = unit and unit.flyout
    local old = flyout and flyout.entries[i]
    if not old then return end
    -- An icon carried off this flyout is off it, as anything carried from elsewhere (UI/Move.lua, M.Detach):
    -- its old place goes first, and then it takes this icon's place as anything carried in does. Let go on
    -- its own old place, unseen, it is off.
    local had = ns.Move and ns.Move.Detach(flyout)
    if had then
        if had == i then return end
        if had > 0 and had < i then i = i - 1 end
        if not F.UnitOf(flyout) then return end
        old = flyout.entries[i]
        if not old then return end
    end
    local entry = ns.Drop and ns.Drop.Carried()
    if not entry then return end
    if Same(old, entry) then return ClearCursor() end
    local was, why = F.Replace(flyout, i, entry)
    if not was then
        if why then ns.Warn(why) end
        return
    end
    ClearCursor()
    Pickup(was)
    ns.Log(("%s took the place of %s in the flyout on %s"):format(Name(entry), Name(was), tostring(flyout.host)))
    Tell("swapped", Run(flyout).unit, i)
end

-- The secure code did the same in a fight: saved, and drawn. `name`: the icon's frame.
function F.Swapped(name, kind, id, part)
    local frame = _G[name]
    local unit, i = frame and frame.flyoutUnit, frame and frame.entryIndex
    local flyout = unit and unit.flyout
    if not (flyout and flyout.entries[i]) then return end
    local entry = { kind = kind, id = id }
    if kind == "macro" then entry = Macros.Entry(id) or { kind = kind, id = (GetMacroInfo(id)) } end
    local old, new = F.Replace(flyout, i, entry, true)
    if not new then return end
    frame.entry = new
    frame.icon:SetTexture(F.Icon(new))
    pending = true
    if not InCombatLockdown() then return F.Settle() end
    State(unit)
    ns.Log(("in a fight %s took the place of %s in the flyout on %s (%s)"):format(Name(new), Name(old),
        tostring(flyout.host), F.Along(part)))
    Tell("swapped", unit, i)
end

local function Forget(flyout)
    for i = #list, 1, -1 do
        if list[i] == flyout then table.remove(list, i) end
    end
    run[flyout] = nil
    -- gone from Your Flyouts, and so from every character's bars
    P.Remove(flyout)
end
-- Deleted, from its window: gone from Your Flyouts and every character's bars; its button keeps its ability
function F.Delete(flyout)
    if InCombatLockdown() then return false, TEXT.fight end
    if not flyout then return false end
    Forget(flyout)
    F.Apply()
    return true
end
-- off this character's bars; still in Your Flyouts, to be put on a bar again from there
function F.Unplace(flyout)
    -- one made on the bars since the last look is in the library first: off the bars, it is kept there
    P.Adopt(flyout)
    for i = #list, 1, -1 do
        if list[i] == flyout then table.remove(list, i) end
    end
    run[flyout] = nil
end
-- for a flyout whose kind is done away with (one of the player's own that fills itself)
F.Forget = Forget

-- A button done away with by hand takes its flyout with it. His words (2026-11-22): "if someone
-- explicitly destroys a flyout by dragging off/erasing, it shouldnt auto pop back onto that spell next
-- time its dragged from spellbook". So: a flyout's ability carried off its button on the cursor is in
-- the hand. Set down on a button, the flyout goes with it, as ever; let go of anywhere else, with no
-- button left that holds it, the flyout is removed. An ability that leaves the bars in any other way
-- (a talent change, another character of the profile) keeps its flyout waiting for it, as before.
local inHand = {}
local LET_GO = 0.2
-- with its ability on no button at all, in view or not, the flyout is removed; true when it was
function F.Discard(flyout)
    if InCombatLockdown() or not (list and flyout and flyout.main) then return false end
    -- one on this character's bars, not one taken off them since
    local mine = false
    for _, own in ipairs(list) do mine = mine or own == flyout end
    if not mine then
        inHand[flyout] = nil
        return false
    end
    -- Set down on a button that did not hold the ability when it was lifted (`apart`): it goes to that one. Not to
    -- one that held it already: the same ability elsewhere is another button, and a flyout let go of goes to none
    -- of those (2026-12-10, "a newly dragged bash" is no flyout). While the bars themselves are put away (the
    -- game's bind dialog shows copies of them) none is in view, and any button that holds it keeps it, as before.
    -- Read off the button's bar, not the button: the game hides a button of its own that holds nothing.
    -- His recording and words (2026-11-30): "clearly i removed a flyout from my action bars bc i no longer wanted
    -- it. yet i drag a spell to that spot and it converts to the old flyout."
    local apart = Run(flyout).apart or {}
    local host = Bars.Named(flyout.host)
    local bar = host and host:GetParent()
    local away = host ~= nil and not (bar and bar:IsVisible())
    -- Among the buttons known: an ability set down by hand changes no bar, so nothing is read anew for it, here
    -- or in the look for its button that follows (a walk of every frame at each was 25 ms twice over at every
    -- flyout set down: read on his client, /ffdev drag).
    for _, button in ipairs(Bars.Known() or Bars.All()) do
        local name = button:GetName()
        if Bars.Holds(button, flyout.main) and not apart[name] and (away or button:IsVisible()) then
            ns.Log(("the button of %s was let go of on %s: its flyout goes there"):format(Name(flyout.main),
                tostring(name)))
            moved = "slot"
            F.Follow()
            return false
        end
    end
    -- on a page of Action Bar 1 out of view it is on a button still
    if F.Sleeps(flyout) then
        inHand[flyout] = nil
        return false
    end
    inHand[flyout] = nil
    -- Off this character's bars. Kept in Your Flyouts while another character has it on its bars; else deleted, as
    -- a flyout let go of was before the list, so that one tried out on a character and taken off again leaves
    -- nothing behind. His words (2026-12-10): "i just worry about stockpiles of them piling up while ppl are messing
    -- around trying them out on all their chars." A kind that fills itself is one flyout for every character: the
    -- same holds for it.
    if P.ElsewhereOnBars(flyout) then
        ns.Log(("the button of %s was done away with: its flyout is off these bars, kept for another character's")
            :format(Name(flyout.main)))
        F.Unplace(flyout)
    else
        ns.Log(("the button of %s was done away with: its flyout is on no character's bars, and is deleted")
            :format(Name(flyout.main)))
        Forget(flyout)
    end
    F.Apply()
    return true
end

-- Picked up from Your Flyouts to be put on a bar: its ability on the cursor, the flyout carried with it as one
-- lifted off its button by hand. Set down on a bar button it is there (F.Follow, F.Discard); let go of anywhere
-- else, it stays off the bars. One on the bars already is lifted off its button so.
function F.PutOnBar(flyout)
    if InCombatLockdown() then return false, TEXT.fight end
    if not (list and flyout and flyout.main) then return false end
    local placed = false
    for _, own in ipairs(list) do placed = placed or own == flyout end
    local apart = Bars.Holders(flyout.main, Bars.Known() or Bars.All(true))
    Pickup(flyout.main)
    local now = ns.Drop and ns.Drop.Carried()
    if not (now and Same(now, flyout.main)) then return false, TEXT.place:format(Name(flyout.main)) end
    if not placed then list[#list + 1] = flyout end
    local state = Run(flyout)
    flyout.host, flyout.slot, flyout.at = nil, nil, nil
    state.apart, state.sought, state.lost = apart, "hand", true
    inHand[flyout] = true
    F.Apply()
    return true
end

-- A slot changed: a flyout's ability now on the cursor and no longer on its button was lifted off it.
-- Not while the pad's bind dialog is up: that one lifts and holds abilities itself, with choices of
-- its own still to come (add to the flyout, swap out), and says for itself when a button is unbound.
local function Lifted()
    for _, still in ipairs(stills) do
        if still() then return end
    end
    local carried = ns.Drop and ns.Drop.Carried()
    -- Said in the log: a button of a flyout that no longer holds the flyout's ability, with what the cursor holds
    -- then. His recording (2026-11-30): a flyout removed from the bars was back the moment its ability was
    -- dragged from the spellbook onto that spot ("clearly i removed a flyout from my action bars bc i no longer
    -- wanted it"); whether its button was taken as lifted by hand is read here.
    do
        local kind, a, _, c, d = GetCursorInfo()
        for _, flyout in ipairs(list) do
            local held = flyout.main and not Run(flyout).lost and Bars.Named(flyout.host)
            if held and not Bars.Holds(held, flyout.main) then
                local now = Bars.Action(held)
                ns.Log(("lift: %s no longer holds %s %s (it holds %s %s now); the cursor holds %s (%s, %s, %s), read "
                    .. "as %s %s"):format(tostring(flyout.host), tostring(flyout.main.kind), tostring(flyout.main.id),
                    tostring(now and now.kind), tostring(now and now.id), tostring(kind), tostring(a), tostring(c),
                    tostring(d), tostring(carried and carried.kind), tostring(carried and carried.id)))
            end
        end
    end
    if not carried then return end
    for _, flyout in ipairs(list) do
        -- off its button just now: one that was waiting already (its ability carried in from the
        -- spellbook) was lifted off nothing
        if flyout.main and Same(flyout.main, carried) and not Run(flyout).lost and not F.Sleeps(flyout) then
            local held = Bars.Named(flyout.host)
            -- Also when another ability let go on the button took its place, and the game put the old one on the
            -- cursor, as on any bar button: the flyout goes along with its own ability, to be set down elsewhere,
            -- and the new one is a plain button. His words (2026-12-03): "dragging spell onto the base flyout spell
            -- does not properly pick up the flyout to place it somewhere else. the dropped spell just disappears
            -- entirely." (The flyout stayed on its button, led by the new one, and its face covered it.)
            if not (held and Bars.Holds(held, flyout.main)) then
                local gone = false
                if not inHand[flyout] then
                    -- the cursor carries what the button showed, the flyout's own from here on (F.Carry)
                    gone = select(2, F.Carry(flyout)) == true
                    -- The buttons that hold the same ability already are not where it goes (F.Follow). Looked for
                    -- among the buttons known: an ability lifted by hand changes no bar, and a walk of every
                    -- frame here was 25 ms at each lift (read on his client, /ffdev drag: twelve of them).
                    Run(flyout).apart = Bars.Holders(flyout.main, Bars.Known())
                end
                -- left with nothing on the cursor by no hand of the player's: it waits, as one whose ability
                -- left the bars by no hand
                if not gone then inHand[flyout] = true end
            end
        end
    end
end
-- the cursor let go of something: each ability that was in the hand and is not any more is looked for
local function LetGo()
    if not list or not next(inHand) or InCombatLockdown() then return end
    for _, still in ipairs(stills) do
        if still() then return end
    end
    local carried = ns.Drop and ns.Drop.Carried()
    local kept = {}
    for flyout in pairs(inHand) do
        if carried and flyout.main and Same(flyout.main, carried) then kept[flyout] = true end
    end
    for flyout in pairs(inHand) do
        if not kept[flyout] then
            inHand[flyout] = nil
            F.Discard(flyout)
        end
    end
end

-- takes an entry out; one left with only its lead goes
function F.Remove(flyout, i)
    if InCombatLockdown() then return false, TEXT.fight end
    if not (list and flyout and flyout.entries[i]) then return false end
    if flyout.auto then return false, TEXT.auto end
    local shown = open ~= nil and open.flyout == flyout
    local gone = F.Ends(flyout, i)
    local entry = table.remove(flyout.entries, i)
    for place = #(flyout.all or {}), 1, -1 do
        if flyout.all[place] == entry then table.remove(flyout.all, place) end
    end
    if gone then Forget(flyout) end
    F.Apply()
    -- still open, for the next one to take out
    local unit = shown and not gone and Run(flyout).unit
    if unit then F.Show(unit.index) end
    -- true, and whether the flyout went with it
    return true, gone
end

-- an entry to another place in its flyout; the rest close up around it
-- An icon put on a spot of the dial, taken or empty. From then on every icon of the flyout is held to
-- the spot it stands on, so nothing else shifts; an icon standing on that spot takes the one left.
function F.Place(flyout, i, spot)
    if InCombatLockdown() then return false, TEXT.fight end
    local entries = flyout and flyout.entries
    if not (list and entries and entries[i]) then return false end
    if type(spot) ~= "number" or spot < 1 or spot > SPOTS or spot % 1 ~= 0 then return false end
    if flyout.auto then return false, TEXT.auto end
    local spots = Spots(entries)
    local from = spots[i]
    local taken = {}
    for k, entry in ipairs(entries) do
        entry.spot = spots[k]
        if k ~= i and spots[k] == spot then entry.spot = from end
        if k == i then entry.spot = spot end
        taken[entry.spot] = true
    end
    -- an icon out of sight just now (an item not held) gets a spot of its own too, clear of these
    local free = 1
    for _, entry in ipairs(Full(flyout)) do
        if not taken[entry.spot or 0] then
            while taken[free] do free = free + 1 end
            entry.spot = free
        end
        taken[entry.spot] = true
    end
    local shown = open ~= nil and open.flyout == flyout
    F.Apply()
    local unit = shown and Run(flyout).unit
    if unit then F.Show(unit.index) end
    return true
end

-- two icons of a flyout trade places, each with its own key
function F.Swap(flyout, a, b)
    if InCombatLockdown() then return false, TEXT.fight end
    local entries = flyout and flyout.entries
    if not (list and entries and entries[a] and entries[b]) then return false end
    if flyout.auto then return false, TEXT.auto end
    if a == b then return true end
    local shown = open ~= nil and open.flyout == flyout
    entries[a], entries[b] = entries[b], entries[a]
    Mirror(flyout)
    F.Apply()
    local unit = shown and Run(flyout).unit
    if unit then F.Show(unit.index) end
    return true
end

function F.Move(flyout, from, to)
    if InCombatLockdown() then return false, TEXT.fight end
    local entries = flyout and flyout.entries
    if not (list and entries and entries[from] and entries[to]) then return false end
    if flyout.auto then return false, TEXT.auto end
    if from == to then return true end
    local shown = open ~= nil and open.flyout == flyout
    table.insert(entries, to, table.remove(entries, from))
    Mirror(flyout)
    F.Apply()
    -- still open: it was being arranged
    local unit = shown and Run(flyout).unit
    if unit then F.Show(unit.index) end
    return true
end

-- by code, out of a fight only: code clicks are refused
function F.Show(index)
    if InCombatLockdown() or not root or index > used then return false end
    root:Execute(("local owner, mine = self, %d\n"):format(index) .. SHUT .. SHOW .. BIND)
    return true
end

function F.Shut()
    if InCombatLockdown() or not root then return false end
    root:Execute("local owner = self\n" .. SHUT .. BIND)
    return true
end

local function Sync()
    if not ready or paused then return end
    -- a layer of keys is held: what the keys and bars say now is its doing, and passes
    if LayerHeld() then return end
    if late and GetTime() >= quiet then late, rekey = nil, true end
    F.Follow()
    if rekey and not open and not InCombatLockdown() then Rekey() end
end

-- something on the cursor: a click on a host goes to the bar, to place it
function F.Carrying(on)
    if root and not InCombatLockdown() then root:SetAttribute("carrying", on or nil) end
end

-- flyouts stay on their buttons while a layer is held, whoever asks
F.StillWhile(LayerHeld)

-- FOR OUR KEY LAYERS ADDON. A key bound to what this returns acts as the
-- button's own key: the opener of the flyout the button hosts, and the
-- click to send it ("tap" for a key that is one of that flyout's picks:
-- such a key cannot be held). Nothing for a button with no flyout.
function FallensFlyouts_KeyTarget(buttonName, key)
    local _, unit = F.At(buttonName)
    if not unit then return nil end
    local how = "LeftButton"
    for _, pick in ipairs(unit.picks or {}) do
        if pick.key == key or pick.pad == key then how = "tap" end
    end
    return OPENER .. unit.index, how
end

-- fn() after every lay: flyouts made, moved or gone, or the bars changed. Never in a fight.
function FallensFlyouts_Watch(fn)
    F.Watch(function(what)
        if what == "laid" then fn() end
    end)
end

-- its hold keys changed: ours are bound afresh, at once or when the fight is over
function FallensFlyouts_LayersChanged()
    if not root then return end
    if InCombatLockdown() then
        rekey = true
        return
    end
    -- its root, where its snippets say which layer is on and which keys that layer has: an
    -- opener key of ours that is such a key just now is left to it (the BIND snippet reads it)
    local theirs = layers and type(layers.Root) == "function" and layers.Root() or nil
    if type(theirs) == "table" and theirs.GetAttribute then
        root:SetFrameRef("layers", theirs)
    else
        root:SetAttribute("frameref-layers", nil)
    end
    Rebind()
end

-- { Held = function, HoldKeys = function, Root = function }, or nil when it is gone
function FallensFlyouts_Layers(provider)
    layers = provider
    FallensFlyouts_LayersChanged()
end

-- A macro's text was changed in the macro window: an entry that knew it by its old text learns the new
-- one. Told from the macro list before and after: of one name, one text gone and one come.
local macrosBefore
local function MacroTexts()
    local out = {}
    for _, m in ipairs(Macros.List()) do
        if m.text then
            local texts = out[m.name] or {}
            out[m.name] = texts
            texts[m.text] = (texts[m.text] or 0) + 1
        end
    end
    return out
end
local function Retext(name, gone, come)
    local function Mend(entry)
        if entry and entry.kind == "macro" and entry.id == name and entry.text == gone then entry.text = come end
    end
    for _, flyout in ipairs(list or {}) do
        Mend(flyout.main)
        for _, entry in ipairs(flyout.entries or {}) do Mend(entry) end
        for _, entry in ipairs(flyout.all or {}) do Mend(entry) end
    end
end
-- What a layout reads of the macros its flyouts hold, as one text: for each macro on a flyout's button or among
-- its icons, its name, its place in the list, how many macros have that name, its icon and its text. Empty with
-- no macro held.
function F.MacrosHeld()
    local parts, rows = {}, nil
    local function Add(entry)
        if not (entry and entry.kind == "macro") then return end
        local place, count = Macros.Find(entry)
        if not rows then
            rows = {}
            for _, m in ipairs(Macros.List()) do rows[m.place] = m end
        end
        local row = place and rows[place]
        parts[#parts + 1] = table.concat({ tostring(entry.id), tostring(place), tostring(count),
            tostring(row and row.icon), tostring(row and row.text) }, "\1")
    end
    for _, flyout in ipairs(list or {}) do
        Add(flyout.main)
        for _, entry in ipairs(Full(flyout)) do Add(entry) end
    end
    return table.concat(parts, "\2")
end
local function MacrosChanged()
    Macros.Changed()
    local now = MacroTexts()
    for name, texts in pairs(macrosBefore or {}) do
        local new = now[name] or {}
        local gone, come
        local lost, gained = 0, 0
        for text, count in pairs(texts) do
            local fewer = count - (new[text] or 0)
            if fewer > 0 then gone, lost = text, lost + fewer end
        end
        for text, count in pairs(new) do
            local more = count - (texts[text] or 0)
            if more > 0 then come, gained = text, gained + more end
        end
        if lost == 1 and gained == 1 then Retext(name, gone, come) end
    end
    macrosBefore = now
    -- Places in the list shift with a change: flyouts that hold a macro are laid out again. Only where something
    -- a layout reads of a macro they hold is another than at the game's last word: the game says "macros
    -- changed" for any macro at all, and another addon that rewrites a macro of its own as a fight ends had
    -- everything laid out afresh each time, 20 ms a time (read on his client, /ffdev perf: three such words in
    -- the second after a fight, two of them in one frame, and four layouts for them).
    local held = F.MacrosHeld()
    local same = held == F.macrosHeld
    F.macrosHeld = held
    if not ready or same then return end
    if held ~= "" then return F.Apply() end
end

-- An outfit was renamed, given another picture or another place in the player's list: flyouts that hold one are
-- laid out again, since an icon puts an outfit on by its place in the list.
function F.OutfitsChanged()
    if not ready then return end
    for _, flyout in ipairs(list or {}) do
        local holds = flyout.main ~= nil and flyout.main.kind == "outfit"
        for _, entry in ipairs(Full(flyout)) do holds = holds or entry.kind == "outfit" end
        if holds then return F.Apply() end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
events:RegisterEvent("UPDATE_MACROS")
-- not every client has outfits
pcall(events.RegisterEvent, events, "TRANSMOG_OUTFITS_CHANGED")
-- the game lifts the bars to another layer for a spell on the cursor, and lets them down after
pcall(events.RegisterEvent, events, "ACTIONBAR_SHOWGRID")
pcall(events.RegisterEvent, events, "ACTIONBAR_HIDEGRID")
pcall(events.RegisterEvent, events, "CURSOR_CHANGED")
pcall(events.RegisterEvent, events, "CVAR_UPDATE")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("UPDATE_BINDINGS")
-- not every client has the pad's events
for _, event in ipairs({ "GAME_PAD_ACTIVE_CHANGED", "GAME_PAD_CONNECTED", "GAME_PAD_DISCONNECTED" }) do
    pcall(events.RegisterEvent, events, event)
end
-- what changes an open flyout's sweeps, dimming, numbers and range
-- items asked for that the client had not loaded, by id: the word that one has come draws them again (Dim)
F.awaited = {}
for _, event in ipairs({ "ITEM_DATA_LOAD_RESULT", "GET_ITEM_INFO_RECEIVED" }) do
    pcall(events.RegisterEvent, events, event)
end
local STATE_EVENTS = { SPELL_UPDATE_COOLDOWN = true, SPELL_UPDATE_USABLE = true, BAG_UPDATE_COOLDOWN = true,
    ACTIONBAR_UPDATE_COOLDOWN = true, SPELL_UPDATE_CHARGES = true, BAG_UPDATE_DELAYED = true, SPELL_UPDATE_USES = true,
    PLAYER_TARGET_CHANGED = true,
    -- a cast begun or over: the game lights its bar buttons at these (ActionButton.lua), and so a flyout's (F.FaceLit)
    ACTIONBAR_UPDATE_STATE = true, CURRENT_SPELL_CAST_CHANGED = true }
for event in pairs(STATE_EVENTS) do pcall(events.RegisterEvent, events, event) end
-- the character's spells changed (one learned, a talent taken or given up): which it has not got is asked anew
for _, event in ipairs({ "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, on)
    -- a word that an item's data has come: of an item this asked for alone (other addons ask of thousands)
    if event == "ITEM_DATA_LOAD_RESULT" and not F.awaited[on] then return end
    if event == "GET_ITEM_INFO_RECEIVED" and not F.awaited[on] then return end
    if event == "ACTIONBAR_SLOT_CHANGED" then
        if ready and list and #list > 0 then Lifted() end
        if ready and list and #list > 0 and not moved then
            -- what a slot holds changed, not the bars: F.Follow looks through the buttons it knows
            moved = "slot"
            C_Timer.After(0.1, Sync)
        end
    elseif event == "CVAR_UPDATE" then
        if on == "enableMouseoverCast" then CastSettings() end
    elseif event == "CURSOR_CHANGED" then
        if next(inHand) then C_Timer.After(LET_GO, LetGo) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then F.Settle() end
        CastSettings()
        F.AwayFight(false)
        -- what was let go of in the fight is settled now
        if next(inHand) then C_Timer.After(LET_GO, LetGo) end
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- the last moment it can be set: nothing is placed in a fight
        if root then root:SetAttribute("carrying", nil) end
        CastSettings()
        -- and the last moment a flyout can be laid for where its bar is now
        F.Follow()
        -- a flyout open as the fight begins has the two mouse buttons taken for a press on the world
        F.AwayFight(true)
    elseif event == "PLAYER_ENTERING_WORLD" then
        macrosBefore = macrosBefore or MacroTexts()
        F.Follow()
    elseif event == "UPDATE_MACROS" then
        MacrosChanged()
    elseif event == "TRANSMOG_OUTFITS_CHANGED" then
        F.OutfitsChanged()
    elseif event == "ACTIONBAR_SHOWGRID" or event == "ACTIONBAR_HIDEGRID" then
        -- whether the bars are moved before or after this is told is not ours to know: looked at twice
        C_Timer.After(0, Layers)
        C_Timer.After(0.2, Layers)
        -- the cursor holds no ability any more: one lifted off a flyout's button was set down or let go of
        if event == "ACTIONBAR_HIDEGRID" and next(inHand) then C_Timer.After(LET_GO, LetGo) end
    elseif event == "PLAYER_LOGOUT" then
        -- what is saved is the whole of each flyout, with what was picked last from it
        F.KeepLast()
        Whole(list)
    elseif event == "UPDATE_BINDINGS" then
        -- the key Mouseover Cast wants held is saved with the bindings
        CastSettings()
        if ready and used > 0 then
            if GetTime() >= quiet then rekey = true else late = true end
        end
        -- the game's bars relabel on this too
        sought = nil
        if open then Labels(open) end
    elseif event == "ITEM_DATA_LOAD_RESULT" or event == "GET_ITEM_INFO_RECEIVED" then
        -- an item drawn before its data came: drawn again now
        F.awaited[on] = nil
        F.Looks()
    elseif event == "SPELLS_CHANGED" or event == "PLAYER_TALENT_UPDATE" then
        if next(F.unlearned) then F.unlearned = {} end
        F.Looks()
    elseif STATE_EVENTS[event] then
        -- only the open one can be seen; and the bar buttons showing the last one used: once for every such
        -- word of this frame, and only what the words of the frame can have changed (F.Looks)
        F.Looks(event)
    else
        -- the pad became the input in use, or stopped being it
        if event == "GAME_PAD_ACTIVE_CHANGED" then padMode = on == true end
        for f = 1, used do Labels(units[f]) end
        ns.Log(("pad: %s %s; the input in use: %s, told by %s"):format(event, tostring(on), tostring(PadInUse()),
            tostring(witness or "the game's last word")))
    end
end)

ns.OnStart(function()
    F.Load()
    P.OnChange(function()
        F.Load()
        if ready then F.Settle() end
    end)
    -- What comes later is asked for first: whatever the first lay runs into, the bars are still
    -- followed and the addon still becomes ready.
    -- bars are still being placed: laid again if one moved
    for step = 1, 11 do C_Timer.After(step * 0.25, F.Follow) end
    -- and once other addons have placed their bars and keys
    C_Timer.After(3, function()
        ready = true
        C_Timer.NewTicker(1, Sync)
        Adopt()
        -- a flyout opened in these three seconds stays open
        F.Settle(true)
    end)
    -- at once: a login in a fight is not locked yet
    F.Settle()
end)
