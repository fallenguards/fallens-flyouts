local _, ns = ...
-- luacheck: read globals UIParent CreateFrame GetTime InCombatLockdown C_Timer C_Spell C_Item GetMacroInfo
-- luacheck: read globals SetOverrideBindingClick ClearOverrideBindings GameTooltip C_GamePad GetBindingText
-- luacheck: read globals issecretvalue C_CVar C_Container GetMacroSpell GetMacroItem IsUsableItem geterrorhandler
-- luacheck: read globals C_SpellBook Enum hooksecurefunc IsEquippedAction IsEquippedItem IsEquippableItem
-- luacheck: read globals Settings IsModifiedClick GetModifiedClick PickupSpell PickupItem PickupMacro IsMouseButtonDown
-- luacheck: read globals PlaceAction ClearCursor GetCursorInfo GetActionInfo GetBuildInfo GetCursorPosition
-- luacheck: read globals GetMouseFoci UnitCanAssist UnitCanAttack ITEM_CONJURED C_TooltipInfo WorldFrame
-- luacheck: read globals IsBindingForGamePad GetBindingKey GetNumBindings GetBinding ACTIONBAR_HOTKEY_FONT_COLOR
-- luacheck: read globals RED_FONT_COLOR RANGE_INDICATOR UnitExists C_ActionBar IsActionInRange IsUsableAction
-- luacheck: read globals RegisterUnitWatch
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
-- (the right face button, where it is no icon's: an icon's pick goes over it)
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
    dragIn = "In combat, drag it into the flyout. A click cannot put it there.",
    choose = "%s to put this on the flyout button without casting it.",
    chooseBy = { inKey = "Press its key", inLeft = "Left-click", inRight = "Right-click", inMiddle = "Middle-click" },
    full = "That flyout is full.",
    twice = "That is in the flyout already.",
    nestDeep = "A flyout inside a flyout cannot hold another.",
    locked = "Flyouts are locked. Type /ff unlock to drag onto them again.",
    lockedOwn = "This flyout is locked. Unlock it in its window, under \"Settings (this flyout)\".",
    ranked = "\"Keep a spell's ranks in order\" is on, so its ranks stay in order.",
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
    rightShuts = "Right-click to cast it and close the flyout.",
    leftShuts = "Left-click to cast it and close the flyout.",
    it = "It",
}
F.MAX, F.KEYS, F.PADS, F.CLOSE_KEYS, F.TEXT = MAX, KEYS, PADS, CLOSE_KEYS, TEXT
-- how much further out than its own size the arrow takes a drop (the plus stands there in a fight)
F.GRIP_REACH = 8
-- The middle of an icon's place, this far either side of its middle as a part of the place: something held
-- there is on the icon (it takes its place, or trades places with it), and beyond it, on the rim, is beside it.
-- One number for the addon's own code out of a fight (UI/Move.lua) and for the secure code in one (F.WHERE).
F.INNER = 0.25
-- An icon lit for a replace stays lit while the cursor stays within this of its middle (UI/Move.lua, KEEP).
F.HOLD = 0.4
-- The same in a fight, where the secure code sees the mouse only at the game's passes (F.PEEK_BEAT) and where it is
-- let go (F.WHERE). Icon `li`, drawn at place `ls`, the mouse `lp` of the way along that place: lit (`isLit`) on its
-- middle half; and on the wider part of it where it was the one lit at the last pass (`plit`), or where the mouse
-- has come across its middle half since that pass (`plast`: how far along the strip the mouse was then, in places).
F.LIT = ([[
    isLit = false
    if li and lp then
        local off = abs(lp - 0.5)
        if off < %s then
            isLit = true
        elseif off < %s then
            if plit == li then
                isLit = true
            elseif plast then
                if lp >= 0.5 then isLit = plast < ls - %s else isLit = plast > ls - 1 + %s end
            end
        end
    end
]]):format(tostring(F.INNER), tostring(F.HOLD), tostring(0.5 - F.INNER), tostring(0.5 - F.INNER))
-- A flyout that was no more once the icon dragged off it was gone (LIFT) is left in view, unseen, with its last icon
-- taking no mouse: the game's drag lives only while the frame it began on is in view, and that frame is the
-- flyout's child (`ghost`). Put away here: at whatever this code is run for next (the drag is over by then), after
-- fifteen of the game's passes, three seconds (F.BEAT), and when the fight is over (F.PeekRest).
F.UNGHOST = [[
    if ghost then
        local strip = owner:GetFrameRef("menu" .. ghost)
        if strip then
            if owner:GetAttribute("open") ~= ghost and not owner:GetAttribute("up" .. ghost) then strip:Hide() end
            strip:SetAlpha(1)
        end
        local name = owner:GetAttribute("at" .. ghost .. "_1")
        local first = name and owner:GetFrameRef(name)
        if first then first:EnableMouse(true) end
        ghost, gbeats = nil, nil
    end
]]
-- what the secure code knows of the mouse over a flyout's strip is let go of, and the addon's code told so
F.UNLIT = [[
    if plit or plast then
        local was = peek or owner:GetAttribute("open")
        plit, plast = nil, nil
        if was then owner:CallMethod("Passed", was, 0, -1) end
    end
]]

-- With a spell carried the game lifts its own bars to the top layer and shows every slot of them, in a fight too
-- (ActionBar.lua, UpdateFrameStrata). Out of a fight the addon's code then puts a flyout over them (Layer); in a
-- fight it may not, so this does: flyout `t` (`strip`), shown for what is carried or open, goes to the top layer
-- while its button stands there, and back into its own once the button is back in its own. The root's "rose<t>"
-- says which stand lifted. Run as one is shown or opened in a fight, and at each of the game's passes while it is.
F.RISE = [[
    do
        local grip = owner:GetFrameRef("grip" .. t)
        local host = grip and owner:GetAttribute("hostof" .. t) and grip:GetParent()
        local high = host and host:GetFrameStrata() == "TOOLTIP" and owner:GetAttribute("mstrata" .. t) ~= "TOOLTIP"
        local rose = owner:GetAttribute("rose" .. t)
        if high and not rose then
            strip:SetFrameStrata("TOOLTIP")
            strip:SetFrameLevel(8000)
            owner:SetAttribute("rose" .. t, true)
        elseif rose and not high then
            local strata, level = owner:GetAttribute("mstrata" .. t), owner:GetAttribute("mlevel" .. t)
            if strata then strip:SetFrameStrata(strata) end
            if level then strip:SetFrameLevel(level) end
            owner:SetAttribute("rose" .. t, nil)
        end
        if psheet == t then
            local sheet = owner:GetFrameRef("sheet")
            if sheet then sheet:SetFrameLevel(strip:GetFrameLevel() + 40) end
        end
    end
]]
-- flyout `t`, put away or shut, back in its own layer
F.UNRISE = [[
    if t and owner:GetAttribute("rose" .. t) then
        local up = owner:GetFrameRef("menu" .. t)
        local strata, level = owner:GetAttribute("mstrata" .. t), owner:GetAttribute("mlevel" .. t)
        if up and strata then up:SetFrameStrata(strata) end
        if up and level then up:SetFrameLevel(level) end
        owner:SetAttribute("rose" .. t, nil)
    end
]]
-- A flyout something carried is over, in a fight (F.PEEK, F.PEEK_BEAT), as it was before that: one shown for it
-- alone (`peek`) is put away, its icons taking the mouse again; the gap its icons' drawings part round (`pgap`) is
-- closed, on that one or on the open one. Run ahead of whatever shuts, opens or changes a flyout.
-- (On F: this file has no room for a local.)
F.UNPEEK = F.UNLIT .. [[
    if peek or pgap then
        local t = peek or owner:GetAttribute("open")
        if t and pgap then owner:CallMethod("Gapped", t, 0, true) end
        do
            local sheet = owner:GetFrameRef("sheet")
            if sheet then sheet:Hide() end
            psheet, plong, ptail = nil, nil, nil
        end
        if peek then
            local strip = owner:GetFrameRef("menu" .. peek)
            for i = 1, owner:GetAttribute("count" .. peek) or 0 do
                local name = owner:GetAttribute("at" .. peek .. "_" .. i)
                local icon = name and owner:GetFrameRef(name)
                if icon then icon:EnableMouse(true) end
            end
            if strip then strip:Hide() end
            do
                local t = peek
]] .. F.UNRISE .. [[
            end
            owner:CallMethod("Peeked", 0)
        end
        peek, pgap, pbetween, paway, pleft = nil, nil, nil, nil, nil
    end
]]
-- The frame that takes what is let go on flyout `t` in a fight (`sheet`, F.Sheet) laid on its strip (`strip`). Over the
-- whole strip of one shown for what is carried (`whole`), whose icons take no mouse; and a place past the strip's end
-- while its icons are parted round a gap (`pgap`), where the last of them is then drawn. Of the open one, whose icons
-- take what is let go on them, that place past its end alone, and nothing with no gap: what is let go past a
-- flyout's end with no gap open is the bar's there, as out of a fight. `pbase`, `pspan`: where along the strip the
-- frame begins, and how long it is.
F.SHEET_LAY = [[
    do
        local way, long = owner:GetAttribute("mway" .. t), owner:GetAttribute("mlong" .. t) or 0
        local step, tail = owner:GetAttribute("mstep" .. t) or 0, pgap ~= nil
        if not (whole or tail) then
            sheet:Hide()
            psheet, plong, ptail = nil, nil, nil
        else
            pbase, pspan = long, step
            if whole then
                pbase, pspan = 0, long
                if tail then pspan = long + step end
            end
            sheet:SetParent(strip)
            sheet:ClearAllPoints()
            if way == "UP" then
                sheet:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", 0, pbase)
                sheet:SetPoint("BOTTOMRIGHT", strip, "BOTTOMRIGHT", 0, pbase)
                sheet:SetHeight(pspan)
            elseif way == "DOWN" then
                sheet:SetPoint("TOPLEFT", strip, "TOPLEFT", 0, -pbase)
                sheet:SetPoint("TOPRIGHT", strip, "TOPRIGHT", 0, -pbase)
                sheet:SetHeight(pspan)
            elseif way == "RIGHT" then
                sheet:SetPoint("TOPLEFT", strip, "TOPLEFT", pbase, 0)
                sheet:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", pbase, 0)
                sheet:SetWidth(pspan)
            else
                sheet:SetPoint("TOPRIGHT", strip, "TOPRIGHT", -pbase, 0)
                sheet:SetPoint("BOTTOMRIGHT", strip, "BOTTOMRIGHT", -pbase, 0)
                sheet:SetWidth(pspan)
            end
            sheet:SetFrameLevel(strip:GetFrameLevel() + 40)
            sheet:SetAttribute("fffly", t)
            sheet:Show()
            psheet, plong, ptail = t, long, tail
        end
    end
]]
-- How far along the strip of flyout `t` (`strip`) the mouse is, from its end by the button, as `far`: on the strip, or
-- past its end on the frame laid there (F.SHEET_LAY); none off both.
F.ALONG = [[
    local far
    do
        local way, long = owner:GetAttribute("mway" .. t), owner:GetAttribute("mlong" .. t)
        local x, y = strip:GetMousePosition()
        local base, span = 0, long
        if not (x and y) and psheet == t then
            x, y = owner:GetFrameRef("sheet"):GetMousePosition()
            base, span = pbase, pspan
        end
        if x and y and way and base and span then
            local along = y
            if way == "DOWN" then
                along = 1 - y
            elseif way == "RIGHT" then
                along = x
            elseif way == "LEFT" then
                along = 1 - x
            end
            far = base + along * span
        end
    end
]]
-- In a fight a click's code is told nothing of the cursor. What this code itself put there, though, it knows: the
-- ability of the icon that gave way at a swap (SWAP) or of the icon dragged off its flyout (LIFT): `carry`, of flyout
-- `carryFly`. Known until a drag, a click on a bar button or that flyout's shutting (F.UNCARRY), or the mouse has
-- been off that flyout for ten of the game's passes, two seconds (F.PEEK_BEAT). Should the cursor come to hold
-- something else behind its back meanwhile, the addon's code keeps clicks off that flyout (F.ClickGuard).
-- A click on an icon or on the plus of that flyout then sets it down as what is let go
-- there is set down (`clickBody` names the root's snippet for that, run with what is known in the cursor's place),
-- and the addon's own code, which may in a fight, empties the cursor and gives it what gave way in turn (F.ClickSet).
-- Out of a fight a click sets down what is carried, whatever it is (ENTRY_WRAP, F.Dropped).
F.UNCARRY = [[
    if carry then
        carry, carryFly, caway = nil, nil, nil
        owner:CallMethod("Carried", 0)
    end
]]
F.CLICK_DROP = [[
        do
            local held, of = carry, carryFly
            local k, v = strmatch(held, "^(%a+):(.+)$")
            v = tonumber(v) or v
            carry, carryFly = nil, nil
            local a, was
            if k == "spell" then
                ckind, cvalue = "spell", nil
                a, was = owner:RunFor(self, owner:GetAttribute(clickBody), nil, v, nil)
            elseif k == "item" or k == "macro" then
                ckind, cvalue = k, v
                a, was = owner:RunFor(self, owner:GetAttribute(clickBody))
            end
            ckind, cvalue = nil, nil
            if a == "clear" then
                owner:CallMethod("ClickSet", was ~= nil)
            else
                -- not taken (refused, said in red): it is on the cursor still
                carry, carryFly = held, of
            end
            if not carry then owner:CallMethod("Carried", 0) end
        end
]]
-- the head of a snippet run for such a click: what a drop's code is told, from what is known
F.CLICK_PRE = [[
    local button, kind, value = nil, ckind, cvalue
]]
-- the open one hides; every key goes back to its opener
local SHUT = [[
    do
]] .. F.UNCARRY .. F.UNPEEK .. [[
        if psheet then
            local sheet = owner:GetFrameRef("sheet")
            if sheet then sheet:Hide() end
            psheet = nil
        end
        local open = owner:GetAttribute("open")
        -- (a flyout nested in an icon of the open one opens next, `nextup`: the open one stays in view under it)
        local nests = nextup and owner:GetAttribute("nestof" .. nextup)
        local stays = open and nests == open and nextup ~= open
        if open then
            -- (one kept open, F.Pin, is this one only in the game's Quick Keybind Mode: it stays)
            if stays then
                owner:SetAttribute("under", open)
            elseif ghost == open then
                -- (left in view, unseen, for the game's drag begun on one of its icons: LIFT, F.UNGHOST)
                owner:GetFrameRef("menu" .. open):SetAlpha(0)
            elseif not owner:GetAttribute("up" .. open) then
                owner:GetFrameRef("menu" .. open):Hide()
            end
            owner:SetAttribute("open", nil)
            do
                local t = open
]] .. F.UNRISE .. [[
            end
        end
        -- the flyout a nested one was opened from goes with it, unless another nested in it opens next
        local under = owner:GetAttribute("under")
        if under and not stays and not (nests == under and nextup ~= open) then
            owner:SetAttribute("under", nil)
            if not owner:GetAttribute("up" .. under) then owner:GetFrameRef("menu" .. under):Hide() end
        end
        nextup = nil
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
-- Flyout `mine`, kept open beside others (F.Pin), closed. It has no keys and is never the `open` one.
F.CLOSE = [[
    owner:SetAttribute("up" .. mine, nil)
    owner:GetFrameRef("menu" .. mine):Hide()
]]
-- Four frames set round the mouse where it is now, with a gap of a few pixels at the mouse itself: left of it,
-- right of it, over it and under it, out past every edge of the screen. The mouse moved onto any of them says it
-- is free (F.AwayWrap tells of them, and F.SENSED is what is run then). On F: this file has no room for a local.
-- The flyout's clicker (`by`, Core/Order.lua O.Clicker) told what an icon of it (`icon`) casts, as the icon is (Lay),
-- to cast it at the clicker's click. On F: this file has no room for a local.
F.ARM = [[
            by:SetAttribute("ffhh", nil)
            by:SetAttribute("unit", nil)
            by:SetAttribute("checkselfcast", true)
            by:SetAttribute("checkfocuscast", true)
            by:SetAttribute("checkmouseovercast", true)
            by:SetAttribute("type", icon:GetAttribute("type"))
            by:SetAttribute("spell", icon:GetAttribute("spell"))
            by:SetAttribute("*spell*", icon:GetAttribute("*spell*"))
            by:SetAttribute("item", icon:GetAttribute("item"))
            by:SetAttribute("macro", icon:GetAttribute("macro"))
            by:SetAttribute("toy", icon:GetAttribute("toy"))
            by:SetAttribute("macrotext", icon:GetAttribute("macrotext"))
            by:SetAttribute("outfit-index", icon:GetAttribute("outfit-index"))
            by:SetAttribute("action", icon:GetAttribute("action"))
            by:SetAttribute("marker", icon:GetAttribute("marker"))
            if icon:GetAttribute("type") == "raidtarget" and not UnitExists("target") then
                by:SetAttribute("unit", "player")
            end
]]
-- One of the icons of flyout `mine` at random (`icon`): another than the one so picked last, where it has more.
F.ANY = [[
            local n, icon = owner:GetAttribute("count" .. mine) or 0, nil
            if n > 0 then
                local was = owner:GetAttribute("anyat" .. mine)
                if not (was and was <= n and n > 1) then was = nil end
                local at = random(was and n - 1 or n)
                if was and at >= was then at = at + 1 end
                owner:SetAttribute("anyat" .. mine, at)
                local named = owner:GetAttribute("at" .. mine .. "_" .. at)
                icon = named and owner:GetFrameRef(named)
            end
]]
-- The flyout's caster or clicker (`by`) told what `icon` casts for a click by the name "ffany" alone, with any key
-- held: what a turn or help or harm set on it stands.
F.ARM_ANY = [[
            by:SetAttribute("*type-ffany", icon:GetAttribute("type"))
            by:SetAttribute("*spell-ffany", icon:GetAttribute("spell"))
            by:SetAttribute("*item-ffany", icon:GetAttribute("item"))
            by:SetAttribute("*macro-ffany", icon:GetAttribute("macro"))
            by:SetAttribute("*toy-ffany", icon:GetAttribute("toy"))
            by:SetAttribute("*macrotext-ffany", icon:GetAttribute("macrotext"))
            by:SetAttribute("*outfit-index-ffany", icon:GetAttribute("outfit-index"))
            by:SetAttribute("*action-ffany", icon:GetAttribute("action"))
            by:SetAttribute("*marker-ffany", icon:GetAttribute("marker"))
            by:SetAttribute("*unit-ffany", icon:GetAttribute("type") == "raidtarget" and not UnitExists("target")
                and "player" or nil)
]]
-- What a click (`self`) handed on as `how` ("ffcast", "ffaim") runs for the clicker (`by`, by its `name`): a macro it
-- runs itself, by name or by text, as the clicker would; anything else by the game's /click of the clicker. A macro
-- run from within that /click runs nothing. On F: this file has no room for a local.
function F.HAND(how)
    return ([[
            if by:GetAttribute("type") == "macro" then
                self:SetAttribute("*type-HOW", "macro")
                self:SetAttribute("*macro-HOW", by:GetAttribute("macro"))
                self:SetAttribute("*macrotext-HOW", by:GetAttribute("macrotext"))
            else
                self:SetAttribute("*type-HOW", "macro")
                self:SetAttribute("*macro-HOW", nil)
                self:SetAttribute("*macrotext-HOW", "/click " .. name)
            end
]]):gsub("HOW", how)
end
-- Ring gesture: a ring (radial flyout off the gamepad bars, F.Style) opened by its key and held. The mouse moved
-- from where it was at the press points at the icon that way (first at the top, then clockwise: F.CircleSpot); letting
-- go casts it and shuts the ring. Moved less than the dead zone, or after a number pick, it acts as before: open after
-- a tap, shut after a pick. Secure, in a fight too: a screen-wide secure frame at the ring's middle (`aimer`) reads the
-- mouse with GetMousePosition (RestrictedFrames.lua); a turn is 4 * atan2(1, 0). The press point is kept on the root
-- (`aimx`, `aimy`, as parts of the aimer); at the mouse, the ring's middle is there.
F.AIM_SPAN, F.AIM_DEAD = 10000, 0.4
-- as the key goes down and the ring opens (in SHOW: `mine`)
F.AIM_START = [[
    -- (from the ring's own middle: at the mouse that is where the key went down; at its button or at the screen's
    -- middle, the ring itself, the mouse pointing its way from anywhere on the screen)
    if owner:GetAttribute("aim" .. mine) then
        owner:SetAttribute("aimx", 0.5)
        owner:SetAttribute("aimy", 0.5)
    end
]]
-- as the key is let go (in the opener's wrap: `mine`, `picked`): `aimed`, the icon pointed at
F.AIM = [[
            do
                local aimer = not picked and owner:GetAttribute("open") == mine
                    and owner:GetAttribute("aimheld") == mine
                    and owner:GetFrameRef("aimer" .. mine)
                local x0, y0 = owner:GetAttribute("aimx"), owner:GetAttribute("aimy")
                local n = owner:GetAttribute("aimcount" .. mine) or 0
                if aimer and x0 and y0 and n > 0 then
                    local x, y = aimer:GetMousePosition()
                    if x and y then
                        local dx, dy = (x - x0) * aimer:GetWidth(), (y - y0) * aimer:GetHeight()
                        local dead = owner:GetAttribute("aimdead" .. mine) or 0
                        -- (a key set to cast on a tap: not while the mouse rests where the key went down)
                        local rx, ry = owner:GetAttribute("aimrx"), owner:GetAttribute("aimry")
                        local gx, gy = rx and (x - rx) * aimer:GetWidth(), ry and (y - ry) * aimer:GetHeight()
                        local moved = not (gx and gy) or gx * gx + gy * gy > dead * dead
                        if moved and dx * dx + dy * dy > dead * dead then
                            local turn = atan2(1, 0) * 4
                            local way = atan2(dx, dy)
                            if way < 0 then way = way + turn end
                            -- Within the mouse's quarter of the screen around the ring's middle, the icon nearest its
                            -- way: one below the middle only with the mouse below it, and so on for each side (an icon
                            -- level with it or in line with it on either side). None there: the nearest of all.
                            local sx = (dx > 0 and 1) or (dx < 0 and -1) or 0
                            local sy = (dy > 0 and 1) or (dy < 0 and -1) or 0
                            local at, near
                            for i = 1, n do
                                local ix = owner:GetAttribute("aimsx" .. mine .. "_" .. i) or 0
                                local iy = owner:GetAttribute("aimsy" .. mine .. "_" .. i) or 0
                                if (ix == 0 or ix == sx) and (iy == 0 or iy == sy) then
                                    local d = way - (i - 1) * turn / n
                                    if d < 0 then d = -d end
                                    if d > turn / 2 then d = turn - d end
                                    if not near or d < near then at, near = i, d end
                                end
                            end
                            at = at or (floor(way * n / turn + 0.5) % n + 1)
                            local icon = owner:GetFrameRef(owner:GetAttribute("at" .. mine .. "_" .. at))
                            if icon and icon:IsShown() then aimed = icon end
                        end
                    end
                end
            end
            if aimed then
                local by = owner:GetFrameRef("clicker" .. mine)
                local name = owner:GetAttribute("clickname" .. mine)
                if owner:GetAttribute("inkey" .. mine) and owner:GetAttribute("showslast" .. mine)
                    and not owner:GetAttribute("inturn" .. mine) then
                    -- a pick by its key goes on the button uncast (F.Inner): so does the one pointed at
                    owner:SetAttribute("last" .. mine, aimed:GetName())
                    aimed, picked = nil, true
                elseif by and name then
                    local icon = aimed
]] .. F.ARM .. F.HAND("ffaim") .. [[
                    -- the one used last, as a pick of it is (ENTRY_WRAP); and the ring shut, unless it is kept open
                    -- after a cast (F.Keep)
                    owner:SetAttribute("last" .. mine, aimed:GetName())
                    if not owner:GetAttribute("keep" .. mine) then picked = true end
                else
                    aimed = nil
                end
            end
            owner:SetAttribute("aimheld", nil)
]]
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
    -- One kept open beside others (F.Pin) takes no keys and nothing else closes it: it is on screen (`up`), and not
    -- the `open` one. In the game's Quick Keybind Mode it opens as any other.
    if owner:GetAttribute("pin" .. mine) and not owner:GetAttribute("binding") then
        owner:SetAttribute("up" .. mine, true)
        owner:GetFrameRef("menu" .. mine):Show()
    else
    owner:SetAttribute("open", mine)
    -- nested in an icon of another flyout (F.Nest): that one is in view under it, opened with it where it was not
    do
        local over = owner:GetAttribute("nestof" .. mine)
        if over and owner:GetAttribute("under") ~= over and not owner:GetAttribute("up" .. over) then
            owner:SetAttribute("under", over)
            owner:GetFrameRef("menu" .. over):Show()
        end
    end
    -- a radial flyout at the mouse stands with its middle where the mouse is as it opens (F.Style), kept on the screen
    if owner:GetAttribute("atmouse" .. mine) then
        local ring = owner:GetFrameRef("menu" .. mine)
        ring:ClearAllPoints()
        ring:SetPoint("CENTER", "$cursor", 0, 0)
    end
    owner:GetFrameRef("menu" .. mine):Show()
    if PlayerInCombat() and owner:GetAttribute("peeks") then
        local t, strip = mine, owner:GetFrameRef("menu" .. mine)
]] .. F.RISE .. [[
    end
]] .. F.AIM_START .. [[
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
    local beat = (owner:GetAttribute("autoclose" .. mine)
        or (hovered == mine and owner:GetAttribute("hoverclose")))
        and not owner:GetAttribute("binding") and owner:GetFrameRef("beat")
    if beat and RegisterUnitWatch then
        beats, beatMods = -1, nil
        beat:SetAttribute("statehidden", true)
        RegisterUnitWatch(beat)
    end
    -- in a fight the passes also keep the gap its icons part round for something carried over it (F.PEEK_BEAT)
    if not beat and PlayerInCombat() and owner:GetAttribute("peeks") and RegisterUnitWatch then
        local pass = owner:GetFrameRef("beat")
        if pass then
            pass:SetAttribute("statehidden", true)
            RegisterUnitWatch(pass)
        end
    end
    end
]]
-- Binds openers (click name says if holdable), then the open flyout's shut keys, then its picks.
-- Attribute names are shared with the key layers addon (a test holds them); its held keys stay its own.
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
    -- a flyout's keys with Ctrl, Alt or Shift held, where that is set to do something of its own (F.KeyMod): before
    -- every flyout's own keys, which win over them
    for f = 1, owner:GetAttribute("units") or 0 do
        for i = 1, (owner:GetAttribute("okeys" .. f) or 0) > 0 and owner:GetAttribute("mokeys" .. f) or 0 do
            local at = f .. "_" .. i
            local key = owner:GetAttribute("mokey" .. at)
            local caster = owner:GetAttribute("mocast" .. at) and owner:GetAttribute("mcaster" .. f)
            if not (layer and layers:GetAttribute("lkey" .. layer .. "_" .. key)) then
                owner:SetBindingClick(true, key, caster or owner:GetAttribute("opener" .. f),
                    caster and (owner:GetAttribute("mocbtn" .. at) or "LeftButton")
                        or owner:GetAttribute("mobtn" .. at))
            end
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
                local how = caster and (owner:GetAttribute("cbtn" .. f) or "LeftButton")
                    or owner:GetAttribute("obtn" .. at)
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
        -- With `twice` on, the flyout's key pressed again casts its last pick.
        -- Not for a flyout whose key casts its icons in turn (`caster`).
        local last = owner:GetAttribute("twice" .. open) and held ~= open and not owner:GetAttribute("caster" .. open)
            and owner:GetAttribute("last" .. open)
        local icon = last and owner:GetFrameRef(last)
        if icon and icon:IsShown() and not icon:GetAttribute("ffoff") then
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
-- A flyout's keybind set to cast on a tap (F.KeyAction "tap"), in the opener's wrap as its key is let go (`mine`,
-- `picked`, `aimed`): held by a key so named (`tapping`) and let go with nothing picked, the ability its button shows
-- is cast, as a key set to cast it does (Core/Order.lua SHOWN_PICK), and the flyout shuts. `tapped`: it was cast so.
-- How long the key is down is counted in the game's passes (F.BEAT: `tapn`, `tapLong`): the flyout is shown unseen
-- at the press (F.Hushed) and seen after two passes, and a key let go from then on casts nothing.
-- On F: this file has no room for a local.
F.TAP = [[
            if tapping == mine and not aimed and not picked and owner:GetAttribute("open") == mine then
                local by = owner:GetFrameRef("clicker" .. mine)
                local name = owner:GetAttribute("clickname" .. mine)
                if by and name and tapLong ~= mine then
                    local last = owner:GetAttribute("showslast" .. mine) and owner:GetAttribute("last" .. mine)
                    local icon = last and owner:GetFrameRef(last)
                    if icon then
]] .. F.ARM .. [[
                    else
                        -- (none used last, or its button shows its own: the button's own ability. Its slot not
                        -- known, nothing is cast: the game takes a button given no slot for slot 1.)
                        local bar = owner:GetAttribute("hostof" .. mine)
                        local slot = bar and owner:GetAttribute("slot-" .. bar)
                        by:SetAttribute("ffhh", nil)
                        by:SetAttribute("unit", nil)
                        by:SetAttribute("type", slot and "action" or nil)
                        by:SetAttribute("action", slot)
                        by:SetAttribute("spell", nil)
                        by:SetAttribute("*spell*", nil)
                        by:SetAttribute("item", nil)
                        by:SetAttribute("macro", nil)
                        by:SetAttribute("toy", nil)
                        by:SetAttribute("macrotext", nil)
                        by:SetAttribute("outfit-index", nil)
                        by:SetAttribute("marker", nil)
                    end
]] .. F.HAND("fftap") .. [[
                    tapped = true
                end
                picked = true
            end
            tapping, tapn, tapMods, tapLong = nil, nil, nil, nil
]]
-- A press opens or shuts; held, the flyout stays open until release. A "tap" click can't be held.
-- A held pick key clicks as "own<i>" so its release comes back here; after release it is the pick's.
local OPENER_WRAP = [[
]] .. F.UNGHOST .. [[
    local mine = self:GetAttribute("ffindex")
    -- its keybind set to open its window (the addon's own code, at its PostClick) or to do nothing
    if button == "win" or button == "none" then return false end
    -- what this code put on the cursor, set down by a click on the flyout's plus (F.CLICK_DROP)
    if carry and carryFly == mine and button == "LeftButton" and PlayerInCombat() and self:IsUnderMouse(true) then
        if down then return false end
        local clickBody = "ffclickplus"
]] .. F.CLICK_DROP .. [[
        return false
    end
    if not down then
        local aimed, tapped
        if held == mine then
            held = nil
            local kept = own
            own = nil
]] .. F.AIM .. F.TAP .. [[
            -- a ring set to close as its key is let go (F.RingShut): shut, whether it cast or not
            if owner:GetAttribute("ringshut" .. mine) and owner:GetAttribute("open") == mine then picked = true end
            if picked then
                picked = nil
]] .. SHUT .. BIND .. [[
            elseif kept or owner:GetAttribute("twice" .. mine) then
]] .. BIND .. [[
            end
        end
        -- the icon pointed at is cast by the flyout's clicker, at this release (F.AIM)
        if aimed then return "ffaim" end
        -- and the ability shown, by a key set to cast on a tap (F.TAP)
        if tapped then return "fftap" end
        return false
    end
    -- A nested flyout's own arrow is clicked by its shut keys alone: it shuts, and the flyout it was opened from is the
    -- open one again.
    if owner:GetAttribute("nestof" .. mine) then
        if owner:GetAttribute("open") == mine then
            local over = owner:GetAttribute("nestof" .. mine)
            local back = owner:GetAttribute("under") == over and over or nil
            owner:SetAttribute("under", nil)
            owner:SetAttribute("open", back)
            owner:GetFrameRef("menu" .. mine):Hide()
            armed, picked = nil, nil
]] .. BIND .. [[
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
    -- kept open beside others (F.Pin): its key or a click on its arrow closes it, and leaves the open one be
    if was ~= mine and owner:GetAttribute("up" .. mine) then
]] .. F.CLOSE .. [[
        return false
    end
    nextup = mine
]] .. SHUT .. [[
    if was ~= mine then
        -- (a key set to cast on a tap: its flyout is shown unseen, and seen once the key has been down a while, F.BEAT)
        local hush = strmatch(button, "^f[kom]%d+$") and owner:GetFrameRef("beat") and RegisterUnitWatch and true
        if hush then owner:CallMethod("Hushed", mine) end
]] .. SHOW .. [[
        if hush and owner:GetAttribute("open") ~= mine then owner:CallMethod("Unhushed", mine) end
        -- (one kept open has nothing to hold its key for)
        local holds = owner:GetAttribute("open") == mine
        if button ~= "tap" and holds then held = mine else held = nil end
        -- (for the light on the icon pointed at while it is held, F.AimLook)
        owner:SetAttribute("aimheld", held == mine and owner:GetAttribute("aim" .. mine) and mine or nil)
        -- (a key set to cast on a tap clicks by a name of its own: "fk" a key, "fo" one that is a pick too, "fm" one
        -- with Ctrl, Alt or Shift; F.TAP)
        local at = strmatch(button, "^own(%d+)$") or strmatch(button, "^fo(%d+)$")
        local with = strmatch(button, "^mod(%d+)$") or strmatch(button, "^fm(%d+)$")
        own = holds and ((at and owner:GetAttribute("okey" .. mine .. "_" .. at))
            or (with and owner:GetAttribute("mokey" .. mine .. "_" .. with))) or nil
        tapping = held == mine and strmatch(button, "^f[kom]%d+$") and mine or nil
        -- (the game's passes are asked for from here, F.BEAT; asking runs one at once, which is not counted)
        tapn, tapMods, tapLong = nil, nil, nil
        if tapping and hush then
            tapn = -2
            local beat = owner:GetFrameRef("beat")
            beat:SetAttribute("statehidden", true)
            RegisterUnitWatch(beat)
        end
        -- (where the mouse rests as such a key goes down on a ring: it points at an icon once it has moved, F.AIM)
        local rest = tapping and owner:GetAttribute("aimheld") == mine and owner:GetFrameRef("aimer" .. mine)
        local rx, ry
        if rest then rx, ry = rest:GetMousePosition() end
        owner:SetAttribute("aimrx", rx)
        owner:SetAttribute("aimry", ry)
    else
        held, own, tapping = nil, nil, nil
    end
]] .. BIND .. [[
    return false
]]
-- Bar button click opens its flyout on release; no flyout, or a full cursor, goes to the bar.
-- Wrapped before any fight (none can be wrapped in one); in a fight [cursor] always reads empty.
local HOST_WRAP = [[
]] .. F.UNCARRY .. F.UNGHOST .. [[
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
    local does, which = "open", nil
    if button == "LeftButton" then
        which = "clkleft"
    elseif button == "RightButton" then
        which = "clkright"
    elseif button == "MiddleButton" then
        which = "clkmiddle"
    end
    if which then
        does = owner:GetAttribute(which .. mine) or does
        -- With Ctrl, Alt or Shift held, what this button with that key is set to do: the first of them held that has a
        -- word of its own (none: what it does alone).
        local over = (IsControlKeyDown() and owner:GetAttribute(which .. "ctrl" .. mine))
            or (IsAltKeyDown() and owner:GetAttribute(which .. "alt" .. mine))
            or (IsShiftKeyDown() and owner:GetAttribute(which .. "shift" .. mine))
        if over then does = over end
    end
    -- "random": one of its icons, told to its clicker for a click by the name "ffany" and cast as a cast is. One is
    -- picked a click: at its press, or at its release where no press came (`anyheld`). Help or harm stands over it.
    if does == "random" then
        local by = owner:GetFrameRef("clicker" .. mine)
        local name = owner:GetAttribute("clickname" .. mine)
        if not (by and name) then return end
        if by:GetAttribute("ffhh") then
            does = "cast"
        else
            if down or owner:GetAttribute("anyheld") ~= mine then
]] .. F.ANY .. [[
                if not icon then return end
]] .. F.ARM_ANY .. [[
                if icon:GetAttribute("type") == "macro" then
                    self:SetAttribute("*type-ffcast", "macro")
                    self:SetAttribute("*macro-ffcast", icon:GetAttribute("macro"))
                    self:SetAttribute("*macrotext-ffcast", icon:GetAttribute("macrotext"))
                else
                    self:SetAttribute("*type-ffcast", "macro")
                    self:SetAttribute("*macro-ffcast", nil)
                    self:SetAttribute("*macrotext-ffcast", "/click " .. name .. " ffany")
                end
            end
            owner:SetAttribute("anyheld", down and mine or nil)
            return "ffcast", "ffcast"
        end
    end
    -- Cast, through "ffcast" for any modifier ("*"): a macro run by this click, else the /click of the flyout's
    -- clicker (O.Clicker, F.HAND).
    -- Set here, never by addon code: ActionButton's OnAttributeChanged would then run tainted.
    if does == "cast" then
        local by = owner:GetFrameRef("clicker" .. mine)
        local name = owner:GetAttribute("clickname" .. mine)
        if not (by and name) then return end
        -- (one that casts its icons in turn, or by help or harm, has its clicker set already: "inturn")
        if not owner:GetAttribute("inturn" .. mine) then
            -- the one used last: the clicker is told what that icon casts, as the icon is (Lay)
            local last = owner:GetAttribute("showslast" .. mine) and owner:GetAttribute("last" .. mine)
            local icon = last and owner:GetFrameRef(last)
            if not icon then return end
]] .. F.ARM .. [[
        end
]] .. F.HAND("ffcast") .. [[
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
    -- one kept open beside others (F.Pin) is closed by a click on its button
    if was ~= mine and owner:GetAttribute("up" .. mine) then
]] .. F.CLOSE .. [[
        return false
    end
]] .. SHUT .. [[
    if was ~= mine then
]] .. SHOW .. [[
    end
]] .. BIND .. [[
    return false
]]
-- In a fight a flyout follows its ability dropped on another button; the button left is `adrift`.
-- OnReceiveDrag wrap: "message" lets the game place what is carried, then runs the after body.
local DROP_BEFORE = [[
    setdown, setwhat = nil, nil
]] .. F.UNCARRY .. F.UNGHOST .. [[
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
            -- one kept open (F.Pin) is on screen again with its button
            if owner:GetAttribute("up" .. mine) and grip:IsVisible() then menu:Show() end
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
                how = owner:GetAttribute("kbtn" .. mine) or how
                if owner:GetAttribute("keytap" .. mine) then how = (how == "LeftButton" and "fk" or "fo") .. i end
                owner:SetAttribute("okey" .. mine .. "_" .. i, key)
                owner:SetAttribute("obtn" .. mine .. "_" .. i, how)
            end
            owner:SetAttribute("okeys" .. mine, keys)
            -- and each with Ctrl, Alt or Shift, as F.WithMod puts them together
            local count = 0
            for m = 1, owner:GetAttribute("kmods" .. mine) or 0 do
                local mod = owner:GetAttribute("kmod" .. mine .. "_" .. m)
                for i = 1, keys do
                    local key = owner:GetAttribute("bkey-" .. name .. "_" .. i)
                    local had = strmatch(key, "^(.*%-).") or ""
                    local plain = strmatch(key, "^.*%-(.+)$") or key
                    if not strmatch(had, mod) and not strmatch(had, "META") then
                        count = count + 1
                        local at = mine .. "_" .. count
                        owner:SetAttribute("mokey" .. at, ((mod == "ALT" or strmatch(had, "ALT")) and "ALT-" or "")
                            .. ((mod == "CTRL" or strmatch(had, "CTRL")) and "CTRL-" or "")
                            .. ((mod == "SHIFT" or strmatch(had, "SHIFT")) and "SHIFT-" or "") .. plain)
                        owner:SetAttribute("mocast" .. at, owner:GetAttribute("kmodcast" .. mine .. "_" .. m))
                        owner:SetAttribute("mocbtn" .. at, owner:GetAttribute("kmodcbtn" .. mine .. "_" .. m))
                        owner:SetAttribute("mobtn" .. at, owner:GetAttribute("kmodbtn" .. mine .. "_" .. m)
                            or ((owner:GetAttribute("kmodtap" .. mine .. "_" .. m) and "fm" or "mod") .. count))
                    end
                end
            end
            owner:SetAttribute("mokeys" .. mine, count)
]]
-- The flyout `mine`, hung by a drop or a click in a fight (DROP_AFTER, CLICK_AFTER) on button `name` showing `slot`,
-- which holds `kind`/`id`: on a bar addon's button that turns its own pages (F.SPAGE) it is kept to that slot, as one
-- laid there is; and its old page's place no longer hangs it back on the button it left.
-- (On F: this file has no room for a local.)
F.SPMOVE = [[
            -- (its old place only while it is still its own: two traded in a fight, the other holds it now)
            local kept = owner:GetAttribute("spkey" .. mine)
            if kept and owner:GetAttribute(kept) == mine then owner:SetAttribute(kept, nil) end
            if slot and owner:GetAttribute("spwrap-" .. name) then
                kept = "spage-" .. name .. "_" .. slot
                owner:SetAttribute(kept, mine)
                owner:SetAttribute("spkey" .. mine, kept)
                owner:SetAttribute("pslot" .. mine, slot)
                owner:SetAttribute("pkind" .. mine, kind)
                if kind and id then
                    owner:SetAttribute("plead" .. mine, kind .. ":" .. tostring(id))
                else
                    owner:SetAttribute("plead" .. mine, nil)
                end
                owner:SetAttribute("spaging-" .. name, true)
            else
                owner:SetAttribute("spkey" .. mine, nil)
            end
]]
-- The flyout led by what a button holds now (`kind`, `id`), as `mine`: the button's own (`had`) while that still
-- leads it; else one that has no button, where several on different buttons are led by one ability; else the first.
-- (On F: this file has no room for a local.)
F.LED = [[
    local mine
    do
        local mark = kind and id and (kind .. ":" .. tostring(id))
        local loose, first
        for f = 1, mark and owner:GetAttribute("units") or 0 do
            if owner:GetAttribute("led" .. f) == mark then
                if f == had then mine = f end
                if not owner:GetAttribute("hostof" .. f) then loose = loose or f end
                first = first or f
            end
        end
        mine = mine or loose or first
    end
]]
local DROP_AFTER = [[
    if not PlayerInCombat() then return end
    lifted = nil
    local name = self:GetName()
    local slot = owner:GetAttribute("slot-" .. name)
    local kind, id
    if slot then kind, id = GetActionInfo(slot) end
    local had = owner:GetAttribute("host-" .. name)
]] .. F.LED .. [[
    if mine == had then return end
    local off, on
    if had then
        off = had
        owner:SetAttribute("host-" .. name, nil)
        owner:SetAttribute("hostof" .. had, nil)
        owner:SetAttribute("okeys" .. had, 0)
        owner:GetFrameRef("grip" .. had):Hide()
        if owner:GetAttribute("up" .. had) then owner:GetFrameRef("menu" .. had):Hide() end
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
]] .. HOME .. F.SPMOVE .. [[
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
    local had
]] .. F.LED .. [[
    if not mine or owner:GetAttribute("hostof" .. mine) then return end
    local on, was
]] .. HOME .. F.SPMOVE .. [[
    armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. BIND .. [[
    owner:CallMethod("Rehomed", on, name, 0)
]]
-- After the game's drag off a bar button in a fight, a flyout whose ability left goes `adrift`.
-- Locked bars with no drag key held lift nothing; the button keeps its ability.
F.HOST_LIFT = [[
    if not PlayerInCombat() then return end
]] .. F.UNCARRY .. F.UNGHOST .. [[
    local name = self:GetName()
    local had = owner:GetAttribute("host-" .. name)
    if not had then return end
    local slot = owner:GetAttribute("slot-" .. name)
    local kind, id
    if slot then kind, id = GetActionInfo(slot) end
    if kind and id and owner:GetAttribute("led" .. had) == kind .. ":" .. tostring(id) then return end
    owner:SetAttribute("host-" .. name, nil)
    owner:SetAttribute("hostof" .. had, nil)
    owner:SetAttribute("okeys" .. had, 0)
    owner:GetFrameRef("grip" .. had):Hide()
    if owner:GetAttribute("up" .. had) then owner:GetFrameRef("menu" .. had):Hide() end
    owner:SetAttribute("adrift", true)
    armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. BIND .. [[
    owner:CallMethod("Rehomed", 0, name, had)
]]
-- With the setting on, a mouse press off the open flyout shuts it, as Blizzard_Menu does.
-- Its icons, arrow and bar button keep their presses; a bar button shuts it through HOST_WRAP.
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
-- In a fight, something carried over a flyout: out of one the addon's own code opens the flyout at its plus, parts
-- its icons where the cursor rests between two, and lights the one whose middle it is on (UI/Move.lua). In a fight
-- that code may not show or move a guarded frame, and this code is told nothing of the cursor but at a drop. So:
-- the mouse come onto the plus (the arrow's reach) shows the flyout with no key bound and its icons taking no mouse,
-- under a frame that takes what is let go on it (F.PEEK, F.SHEET); the addon's code makes it seen only while
-- something is carried (F.Peeked: how see-through a frame is, it may always set). At each of the game's passes, a
-- fifth of a second apart, the place of the mouse along the strip is read: resting between two icons from one pass to
-- the next, the gap is there (`pgap`). The icons' drawings part round it and the strip's drawing is a place longer,
-- by the addon's code and only while something is carried (F.Gapped, UI/Move.lua): the guarded frames stay as they
-- are, so with nothing carried nothing of this is seen. What is let go is placed by the same reading (F.WHERE). The
-- open flyout is read the same way. Away from the strip and the plus for two passes, one shown so is put away.
F.PEEK_BEAT = ([[
    local tracking
    if carry then
        local strip, grip = owner:GetFrameRef("menu" .. carryFly), owner:GetFrameRef("grip" .. carryFly)
        if (strip and strip:IsUnderMouse(true)) or (grip and grip:IsUnderMouse(true)) then
            caway = 0
        else
            caway = (caway or 0) + 1
        end
        if owner:GetAttribute("open") ~= carryFly or not PlayerInCombat() or caway >= 10 then
]] .. F.UNCARRY .. [[
        end
    end
    do
        local t = peek
        if not t and PlayerInCombat() and owner:GetAttribute("peeks") then t = owner:GetAttribute("open") end
        if t and (owner:GetAttribute("still" .. t) or not owner:GetAttribute("hostof" .. t)
            or not PlayerInCombat()) then
]] .. F.UNPEEK .. [[
            t = nil
        end
        if t then
            tracking = true
            local strip = owner:GetFrameRef("menu" .. t)
]] .. F.RISE .. [[
            local was, lit0, last0 = pgap, plit, plast
]] .. F.ALONG .. [[
            if not far then
                pbetween, plit, plast = nil, nil, nil
                -- (on the flyout's arrow, off the strip: at the button's end of it, F.LIT)
                if owner:GetFrameRef("grip" .. t):IsUnderMouse(true) then plast = 0 end
                if peek then
                    if plast then
                        paway = 0
                    else
                        paway = (paway or 0) + 1
                        if paway >= 2 then
]] .. F.UNPEEK .. [[
                            tracking = nil
                        end
                    end
                end
            elseif peek and not pleft and owner:GetFrameRef("grip" .. t):IsUnderMouse(true) then
                -- on the plus it came by, till it first leaves it: nothing parts (let go there, it goes in by
                -- the button)
                paway, pbetween, plit = 0, nil, nil
                plast = (far - %s) / %s
                if plast < 0 then plast = 0 end
            else
                paway, pleft = 0, true
                local r = (far - %s) / %s
                local n = owner:GetAttribute("count" .. t) or 0
                local slots = n
                if pgap then slots = n + 1 end
                local s, part
                if r >= slots then
                    s, part = slots, 1
                else
                    if r < 0 then r = 0 end
                    s = floor(r) + 1
                    part = r - (s - 1)
                end
                -- the icon drawn at that place; none on the gap
                local icon = s
                if pgap then
                    if s == pgap then icon = nil elseif s > pgap then icon = s - 1 end
                end
                local shows
                if not icon then
                    pbetween = nil
                else
                    local li, lp, ls, isLit = icon, part, s
]] .. F.LIT .. [[
                    local locked = owner:GetAttribute("locked" .. t)
                    if locked or (owner:GetAttribute("room" .. t) or 0) < 1 or isLit then
                        -- The icon to be replaced (any part of it, of a flyout that takes no more): nothing parts
                        -- for the mouse on it, and a gap further along closes.
                        pbetween = nil
                        if pgap and pgap > icon then pgap = nil end
                        if not locked then shows = icon end
                    else
                        local at = icon
                        if part >= 0.5 then at = icon + 1 end
                        if at == pgap then
                            pbetween = nil
                        elseif pbetween == at then
                            pgap, pbetween = at, nil
                        else
                            pbetween = at
                        end
                    end
                end
                plit, plast = shows, r
            end
            if plit ~= lit0 or plast ~= last0 then owner:CallMethod("Passed", t, plit or 0, plast or -1) end
            if tracking then
                if pgap ~= was then owner:CallMethod("Gapped", t, pgap or 0) end
                -- the frame for what is let go follows the gap and the strip's length (F.SHEET_LAY)
                local whole, sheet = peek ~= nil, owner:GetFrameRef("sheet")
                local laid = psheet == t and ptail == (pgap ~= nil) and plong == owner:GetAttribute("mlong" .. t)
                if sheet and not laid and (whole or pgap or psheet == t) then
]] .. F.SHEET_LAY .. [[
                end
            end
        end
    end
]]):format(tostring(Art.FIRST - Art.NEXT / 2), tostring(Art.ICON + Art.NEXT), tostring(Art.FIRST - Art.NEXT / 2),
    tostring(Art.ICON + Art.NEXT))
-- Autoclose: an idle open flyout shuts after the root's "autoclose" time ("hoverclose" if opened by hover).
-- Secure code has no clock: it counts state driver passes (0.2 s apart, SecureStateDriver.lua) in halves.
F.BEAT = [[
    local owner = self
]] .. F.PEEK_BEAT .. [[
    if ghost then
        gbeats = (gbeats or 0) + 1
        if gbeats >= 15 then
]] .. F.UNGHOST .. [[
        end
    end
    -- A key set to cast on a tap, down still (F.TAP): after two of the game's passes its flyout is seen (F.Unhushed)
    -- and the key let go from then on casts nothing. A pass that Ctrl, Alt or Shift brought on counts half.
    if tapping and tapn and not tapLong then
        local now = (IsShiftKeyDown() and 1 or 0) + (IsControlKeyDown() and 2 or 0) + (IsAltKeyDown() and 4 or 0)
        tapn = tapn + ((tapMods == nil or now == tapMods) and 2 or 1)
        tapMods = now
        if tapn >= 4 then
            tapLong = tapping
            owner:CallMethod("Unhushed", tapping)
        end
    end
    local open = owner:GetAttribute("open")
    local limit = open and owner:GetAttribute("autoclose" .. open)
    local soon = open and hovered == open and owner:GetAttribute("hoverclose")
    -- (a ring at the middle of the screen: longer, for the mouse to reach it from its button)
    if soon then soon = soon * (owner:GetAttribute("far" .. open) or 1) end
    if soon and (not limit or soon < limit) then limit = soon end
    if not open or not limit or owner:GetAttribute("binding") then
        beats = nil
        if UnregisterUnitWatch and not tracking and not ghost and not (tapping and tapn and not tapLong) then
            UnregisterUnitWatch(owner:GetFrameRef("beat"))
        end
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
-- The mouse come onto a flyout's arrow in a fight, whose reach takes in its plus: the flyout is shown for what may be
-- carried (F.PEEK_BEAT tells the whole of it). Not one that is open or kept open, that stands around its button or
-- fills itself, nor a locked one, but for one of its own icons lifted off it.
F.PEEK = [[
    do
        local f = self:GetAttribute("ffindex")
        if f and peek ~= f and PlayerInCombat() and owner:GetAttribute("peeks")
            and owner:GetAttribute("hostof" .. f) and not owner:GetAttribute("still" .. f)
            and not owner:GetAttribute("binding") and owner:GetAttribute("open") ~= f
            and not owner:GetAttribute("up" .. f) then
            local from = lifted and owner:GetFrameRef(lifted)
            local sheet = owner:GetFrameRef("sheet")
            if sheet and (not owner:GetAttribute("locked" .. f) or (from and from:GetAttribute("fffly") == f)) then
]] .. F.UNPEEK .. [[
                peek, paway = f, 0
                local strip = owner:GetFrameRef("menu" .. f)
                -- over the game's bars where they are lifted for a spell carried (F.RISE)
                do
                    local t = f
]] .. F.RISE .. [[
                end
                for i = 1, owner:GetAttribute("count" .. f) or 0 do
                    local name = owner:GetAttribute("at" .. f .. "_" .. i)
                    local icon = name and owner:GetFrameRef(name)
                    if icon then icon:EnableMouse(false) end
                end
                local t, whole = f, true
]] .. F.SHEET_LAY .. [[
                owner:CallMethod("Peeked", f)
                -- (the mouse is on the plus, at the button's end of the strip: F.LIT)
                plast = 0
                owner:CallMethod("Passed", f, 0, 0)
                strip:Show()
                local pass = owner:GetFrameRef("beat")
                if pass and RegisterUnitWatch then
                    pass:SetAttribute("statehidden", true)
                    RegisterUnitWatch(pass)
                end
            end
        end
    end
]]
-- What was let go goes into flyout `f`, which was shut: it is opened for it, to be seen there, as out of a fight.
-- Not for one the flyout will not take.
F.PEEK_OPEN = [[
            do
                local mark
                if kind == "spell" then
                    local _, spell = ...
                    mark = "spell:" .. tostring(spell)
                elseif kind == "item" or kind == "macro" then
                    mark = kind .. ":" .. tostring(value)
                end
                local has = owner:GetAttribute("holds" .. f) or ";"
                if mark and not owner:GetAttribute("locked" .. f) and not strfind(has, ";" .. mark .. ";", 1, true) then
                    local mine = f
                    armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. SHOW .. BIND .. [[
                end
            end
]]
-- Let go on an icon or on the strip of flyout `f` (LAND, after F.WHERE has read where): the gap is closed, and one
-- shown for it alone is opened.
F.PEEK_LAND = [[
    do
        -- let go on the frame over the strip with no reading of where (a measure the game keeps to itself): by the
        -- button, as on the plus
        if not self:GetAttribute("ffspot") then
            local name = owner:GetAttribute("at" .. f .. "_1")
            local first = name and owner:GetFrameRef(name)
            if first then self, part, middle = first, 0, false end
        end
        local shut = peek == f
        if shut or pgap then
]] .. F.UNPEEK .. [[
        end
        if shut then
]] .. F.PEEK_OPEN .. [[
        end
    end
]]
-- Let go on the plus of flyout `f` (its arrow, or the frame over it): into the gap where its icons have parted, else
-- by the button (`to`); and the flyout is opened for it, as out of a fight.
F.PEEK_PLUS = [[
    do
        if pgap and (peek == f or owner:GetAttribute("open") == f) then to = pgap end
        local shut = owner:GetAttribute("peeks") and owner:GetAttribute("open") ~= f
            and not owner:GetAttribute("up" .. f) and not owner:GetAttribute("still" .. f)
            and (owner:GetAttribute("room" .. f) or 0) >= 1
        if peek or pgap then
]] .. F.UNPEEK .. [[
        end
        if shut then
]] .. F.PEEK_OPEN .. [[
        end
    end
]]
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
    -- one kept open beside others (F.Pin) and open already
    if owner:GetAttribute("up" .. mine) then return end
    -- only with its key held as the mouse comes onto it, where one is chosen (F.Hover): a player's ask (issue 9),
    -- "flyouts open whenever the mouse crosses their button, which happens a lot by accident"
    local need = owner:GetAttribute("hover" .. mine)
    if (need == "SHIFT" and not IsShiftKeyDown()) or (need == "CTRL" and not IsControlKeyDown())
        or (need == "ALT" and not IsAltKeyDown()) then
        return
    end
    armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. [[
    -- (one kept open beside others does not shut for the mouse leaving it)
    if not owner:GetAttribute("pin" .. mine) then hovered = mine end
]] .. SHOW .. BIND
-- The arrow is its bar button's child: out of sight with its bar, a flyout kept open (F.Pin) goes with it, and comes
-- back with it. These run at the arrow's own hiding and showing, in a fight too.
F.BAR_HID = [[
    local f = self:GetAttribute("ffindex")
    if not owner:GetAttribute("up" .. f) then return end
    owner:GetFrameRef("menu" .. f):Hide()
]]
F.BAR_SHOWN = [[
    local f = self:GetAttribute("ffindex")
    if not owner:GetAttribute("up" .. f) or not owner:GetAttribute("hostof" .. f) then return end
    owner:GetFrameRef("menu" .. f):Show()
]]
-- Action Bar 1 page turns (forms, stances, stealth, page arrows): rehang flyouts from `page-<slot>`.
-- Run by a state driver (F.PageWrap): the bar is not protected itself, so a wrap on it never runs.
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
        if owner:GetAttribute("up" .. had) then owner:GetFrameRef("menu" .. had):Hide() end
                -- (none is noted for one hung at a turn at which the game gave no number for its slot: of a
                -- mount, a battle pet or an equipment set there it tells secure code the kind alone)
                owner:SetAttribute("led" .. had, nil)
                -- kept for the page it was on, to come back with it
                if left and not owner:GetAttribute("page-" .. left) then owner:SetAttribute("page-" .. left, had) end
                if owner:GetAttribute("open") == had then shut = true end
                changed = true
            end
            if mine and owner:GetAttribute("host-" .. name) ~= mine then
                local self, was, on = button, nil, nil
]] .. HOME .. [[
                if now then
                    owner:SetAttribute("led" .. mine, now)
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
-- Bartender4 and ConsolePort page turns: rehang flyouts after the button's own "type"/"action" set.
-- Those bars page in their own secure code and tell addon code nothing; Wrapped_Attribute runs in a fight.
-- A gamepad mode button is turned by its ID, and has "pressAndHoldAction" set by the game right after.
F.SPAGE_PRE = [[
    local mine = self:GetName()
    if not owner:GetAttribute("spwrap-" .. mine) then return end
    if owner:GetAttribute("spad-" .. mine) then
        if strlower(name) == "pressandholdaction" and self:GetID() ~= owner:GetAttribute("slot-" .. mine) then
            return nil, true
        end
    elseif name == "type" or name == "action" then
        return nil, true
    end
]]
F.SPAGE = [[
    local name = self:GetName()
    local slot
    if owner:GetAttribute("spad-" .. name) then
        slot = self:GetID()
        if slot == 0 then slot = nil end
    elseif self:GetAttribute("type") == "action" then
        slot = tonumber(self:GetAttribute("action"))
    end
    owner:SetAttribute("slot-" .. name, slot)
    local kind, id
    if slot then kind, id = GetActionInfo(slot) end
    local now
    if kind and id then now = kind .. ":" .. tostring(id) end
    local key = slot and ("spage-" .. name .. "_" .. slot)
    local mine = key and owner:GetAttribute(key)
    -- a place no longer the flyout's own (moved in a fight since, or a number laid out for another): nothing hung
    if mine and owner:GetAttribute("spkey" .. mine) ~= key then mine = nil end
    -- hung on another button since (a drop in a fight): it stays there
    local away = mine and owner:GetAttribute("hostof" .. mine)
    if away and away ~= name then mine = nil end
    -- its slot holds its ability still, as far as secure code is told: the kind always, the number not of a mount, a
    -- pet or a gear set
    local expect = mine and owner:GetAttribute("plead" .. mine)
    local expectKind = mine and owner:GetAttribute("pkind" .. mine)
    if mine and (not kind or (expectKind and kind ~= expectKind) or (expect and now and now ~= expect)) then
        mine = nil
    end
    local had = owner:GetAttribute("host-" .. name)
    local lead = had and owner:GetAttribute("lead" .. had)
    local changed, shut
    if had and had ~= mine and (owner:GetAttribute("pslot" .. had) or not kind or (lead and now and lead ~= now)) then
        owner:SetAttribute("host-" .. name, nil)
        owner:SetAttribute("hostof" .. had, nil)
        owner:SetAttribute("okeys" .. had, 0)
        owner:GetFrameRef("grip" .. had):Hide()
        if owner:GetAttribute("up" .. had) then owner:GetFrameRef("menu" .. had):Hide() end
        owner:SetAttribute("led" .. had, nil)
        if owner:GetAttribute("open") == had then shut = true end
        changed = true
    end
    if mine and owner:GetAttribute("host-" .. name) ~= mine then
        local was, on = nil, nil
]] .. HOME .. [[
        if now then
            owner:SetAttribute("led" .. mine, now)
            owner:SetAttribute("lead" .. mine, now)
        end
        changed = true
    end
    if not changed then return end
    if shut then
        armed, held, picked, own = nil, nil, nil, nil
]] .. SHUT .. [[
    end
]] .. BIND .. [[
    owner:CallMethod("Paged")
]]

-- Moves icon `mover` of flyout `f` from spot `from` to `to`; those between shift one spot.
-- Secure code, for moves in a fight: addon code may not touch an icon then.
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
-- The spots' keys go by number, counted from the far end where the flyout is numbered so (turned, F.FarFirst).
local KEYS_OF = [[
    do
        local listed, count, seen = 0, owner:GetAttribute("count" .. f) or 0, ";"
        for spot = 1, count do
            local name = owner:GetAttribute("at" .. f .. "_" .. spot)
            local icon = name and owner:GetFrameRef(name)
            local number = owner:GetAttribute("turned" .. f) and count + 1 - spot or spot
            local key = icon and icon:GetAttribute("ffkey") or owner:GetAttribute("xkey" .. f .. "_" .. number)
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
        -- each spot's pad button under each modifier a button of the pad holds (Rebind, F.PadMods)
        for m = 1, owner:GetAttribute("pmods" .. f) or 0 do
            local mod = owner:GetAttribute("pmod" .. f .. "_" .. m)
            for spot = 1, count do
                local name = owner:GetAttribute("at" .. f .. "_" .. spot)
                local icon = name and owner:GetFrameRef(name)
                local pad = icon and icon:GetAttribute("ffpad") or owner:GetAttribute("xpad" .. f .. "_" .. spot)
                local under = pad and mod .. pad
                if under and not strfind(pad, "-", 1, true) and not strfind(seen, ";" .. under .. ";", 1, true) then
                    seen = seen .. under .. ";"
                    listed = listed + 1
                    owner:SetAttribute("pkey" .. f .. "_" .. listed, under)
                    owner:SetAttribute("pentry" .. f .. "_" .. listed, name)
                    owner:SetAttribute("pspot" .. f .. "_" .. listed, spot)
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
            local tap = owner:GetAttribute("keytap" .. f)
            if key and strfind(seen, ";" .. key .. ";", 1, true) then
                owner:SetAttribute("obtn" .. f .. "_" .. i, (tap and "fo" or "own") .. i)
            else
                owner:SetAttribute("obtn" .. f .. "_" .. i, tap and ("fk" .. i) or "LeftButton")
            end
        end
    end
]]
local LIFT = [[
    if not PlayerInCombat() then return end
]] .. F.UNCARRY .. F.UNGHOST .. [[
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
        -- Left in view, unseen: the game's own drag, begun on this icon, lives only while its frame is in view, and
        -- what is let go once it has died is given to nothing. Marked off (`ffoff`) it casts nothing and is none of
        -- the flyout's icons till it is set down in it again, or the flyout is laid afresh.
        self:SetAlpha(0)
        self:SetAttribute("ffoff", true)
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
        local gone = count == 0 or (count == 1 and lead ~= nil and owner:GetAttribute("led" .. f) == lead)
        if gone then
            -- (its frames stay in view, unseen, for this drag: F.UNGHOST)
            ghost, gbeats = f, 0
            local host = owner:GetAttribute("hostof" .. f)
            if host then owner:SetAttribute("host-" .. host, nil) end
            owner:SetAttribute("hostof" .. f, nil)
            owner:SetAttribute("okeys" .. f, 0)
            owner:SetAttribute("led" .. f, nil)
            -- nor does a bar addon's page hang it back on its button at the next turn (F.SPAGE)
            local paged = owner:GetAttribute("spkey" .. f)
            if paged and owner:GetAttribute(paged) == f then owner:SetAttribute(paged, nil) end
            owner:GetFrameRef("grip" .. f):Hide()
            if owner:GetAttribute("up" .. f) then
                owner:SetAttribute("up" .. f, nil)
                owner:GetFrameRef("menu" .. f):SetAlpha(0)
            end
            if owner:GetAttribute("open") == f then
]] .. SHUT .. [[
            end
            if first then first:EnableMouse(false) end
            local pass = owner:GetFrameRef("beat")
            if pass and RegisterUnitWatch then
                pass:SetAttribute("statehidden", true)
                RegisterUnitWatch(pass)
            end
        end
]] .. BIND .. [[
        owner:CallMethod("Lifted", f, from, gone or nil)
        -- the place it left, for a trade of places with the icon it is let go on (LAND)
        liftedAt = from
        -- on the cursor by this code's own doing: known, for a click that sets it down in this flyout again
        -- (F.CLICK_DROP)
        if not gone and mark and (strfind(mark, "spell:", 1, true) == 1 or strfind(mark, "item:", 1, true) == 1
            or strfind(mark, "macro:", 1, true) == 1) then
            carry, carryFly, caway = mark, f, 0
            owner:CallMethod("Carried", f, mark)
        end
    end
    lifted = self:GetName()
    -- a toy onto the cursor as an item by its number, which the game picks up from the Toy Box
    if kind == "toy" then return "item", what end
    return kind, what
]]
-- In-combat drop data for ADD and SWAP: `id`, `casts`, `mark`, the Mouseover Cast unit, `has`.
-- Icons and their keys exist beforehand (Lay, Rebind): addon code can't make them in a fight.
local CARRIED = [[
    -- (the icon lifted off a flyout, if one was: coming back to it, it is taken in while locked, ADD)
    local fromLift = lifted or landLifted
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
F.ADD_TAIL = [[
    if owner:GetAttribute("still" .. f) then
        owner:CallMethod("Refused", owner:GetAttribute("auto" .. f) and "auto" or "fight")
        return
    end
    local room, n = owner:GetAttribute("room" .. f) or 0, (owner:GetAttribute("count" .. f) or 0) + 1
    local name = owner:GetAttribute("at" .. f .. "_" .. n)
    local icon = name and owner:GetFrameRef(name)
    -- /ff lock: nothing is taken in but one of its own icons, lifted off it, coming back (LIFT left it on the spot
    -- past the last)
    local locked = owner:GetAttribute("locked" .. f)
    if locked and not (icon and name == fromLift and icon:GetAttribute("ffmark") == mark) then
        lifted, liftedAt = fromLift, landAt or liftedAt
        owner:CallMethod("Refused", locked)
        return
    end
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
    icon:SetAttribute("*spell*", nil)
    icon:SetAttribute("item", nil)
    icon:SetAttribute("macro", nil)
    icon:SetAttribute("toy", nil)
    icon:SetAttribute("macrotext", nil)
    icon:SetAttribute("outfit-index", nil)
    icon:SetAttribute("action", nil)
    icon:SetAttribute("marker", nil)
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
    icon:SetAlpha(1)
    icon:SetAttribute("ffoff", nil)
    icon:Show()
]] .. BIND .. [[
    owner:CallMethod("Added", f, n, kind, id, to, part)
    -- the strip, one icon longer
    local by = 1
]] .. GROW .. [[
    return "clear"
]]
local ADD = CARRIED .. F.ADD_TAIL
-- In a fight what is let go on a flyout's arrow, whose reach takes in its plus, is added to the flyout.
F.PLUS_DROP = [[
    if not (kind and PlayerInCombat()) then return end
]] .. F.UNCARRY .. F.UNGHOST .. [[
    local f = self:GetAttribute("ffindex")
    local to, part = 1, nil
    -- (no icon was let go on here: LAND keeps these)
    local landLifted, landAt = nil, nil
]] .. F.PEEK_PLUS .. ADD
F.CLICK_PLUS = F.CLICK_PRE .. F.PLUS_DROP
-- A flyout made in a fight: what is let go on the plus of a bar button that has none, where a frame of the addon's
-- takes the drop (F.Catcher). A spare flyout's frames, laid out before the fight for the way that button's flyouts
-- open (F.Spares), are hung on the button; its first icon is given the button's own ability, and the one let go is
-- added as on a flyout's arrow. The addon is told (Created, then Added) to save and draw. A button that holds
-- nothing that leads one, or has no spare left: nothing is taken, as with no such frame there. On a button that has
-- a flyout the frame stands over the flyout's arrow: what is let go there is added to the flyout, as on the arrow.
F.CREATE = [[
    if not (kind and PlayerInCombat()) then return false end
]] .. F.UNCARRY .. F.UNGHOST .. [[
    local catcher = self
    if not catcher:GetAttribute("ffarmed") then return false end
    self = catcher:GetParent()
    local name = self and self:GetName()
    if not name then return false end
    local had = owner:GetAttribute("host-" .. name)
    if had then
        local f = had
        local to, part, landLifted, landAt = 1, nil, nil, nil
]] .. F.PEEK_PLUS .. ADD .. [[
    end
    local slot = owner:GetAttribute("slot-" .. name)
    local lkind, lid
    if slot then lkind, lid = GetActionInfo(slot) end
    if not (lkind == "spell" or lkind == "item" or lkind == "macro") or not lid or tonumber(lid) ~= lid then
        return owner:CallMethod("Uncaught", name, "holds nothing that leads a flyout") or false
    end
    local lmark = lkind .. ":" .. lid
    local way = catcher:GetAttribute("ffway")
    local f
    for i = 1, way and owner:GetAttribute("spares-" .. way) or 0 do
        local spare = owner:GetAttribute("spare-" .. way .. "_" .. i)
        if spare and not f and not owner:GetAttribute("born" .. spare) then f = spare end
    end
    local first = f and owner:GetAttribute("at" .. f .. "_1")
    local licon = first and owner:GetFrameRef(first)
    if not licon then return owner:CallMethod("Uncaught", name, "no spare left") or false end
    if owner:GetAttribute("locked" .. f) then return owner:CallMethod("Uncaught", name, "locked") or false end
    local to, part, landLifted, landAt = nil, nil, nil, nil
]] .. CARRIED .. [[
    -- the button's own ability let go on its own plus
    if mark == lmark or (base and "spell:" .. base == lmark) then
        owner:CallMethod("Refused", "twice")
        return
    end
    owner:SetAttribute("born" .. f, true)
    local mine, was, on = f, nil, nil
]] .. HOME .. [[
    do
        local kind, id = lkind, lid
]] .. F.SPMOVE .. [[
    end
    -- on a button of Action Bar 1 it is that page's, as one laid there (F.PAGE)
    if owner:GetAttribute("paging") then
        for i = 1, owner:GetAttribute("mainbuttons") or 0 do
            local button = owner:GetFrameRef("mainbutton" .. i)
            if button and button:GetName() == name and not button:GetAttribute("action") then
                owner:SetAttribute("page-" .. slot, f)
                owner:SetAttribute("pslot" .. f, slot)
            end
        end
    end
    -- in this button's measure (told as the fight began)
    local gscale, mscale = catcher:GetAttribute("ffgscale"), catcher:GetAttribute("ffmscale")
    if gscale then grip:SetScale(gscale) end
    if mscale then menu:SetScale(mscale) end
    -- its first icon: the button's own ability
    do
        local lhow, lcasts, lhelp, lharm = lkind, lid, nil, nil
        if lkind == "spell" then
            lhelp, lharm = IsSpellHelpful(lid), IsSpellHarmful(lid)
            if not lhelp and not lharm then lhelp, lharm = true, true end
        elseif lkind == "item" then
            lcasts = "item:" .. lid
            if owner:GetAttribute("toy" .. lid) then lhow, lcasts = "toy", lid end
            lhelp, lharm = IsHelpfulItem(lid), IsHarmfulItem(lid)
        end
        licon:SetAttribute("ffkey", nil)
        licon:SetAttribute("ffpad", nil)
        licon:SetAttribute("type", lhow)
        licon:SetAttribute("spell", nil)
        licon:SetAttribute("*spell*", nil)
        licon:SetAttribute("item", nil)
        licon:SetAttribute("macro", nil)
        licon:SetAttribute("toy", nil)
        licon:SetAttribute("macrotext", nil)
        licon:SetAttribute("outfit-index", nil)
        licon:SetAttribute("action", nil)
        licon:SetAttribute("marker", nil)
        licon:SetAttribute(lhow, lcasts)
        licon:SetAttribute("ffmark", lmark)
        licon:SetAttribute("fhelp", lhelp or nil)
        licon:SetAttribute("fharm", lharm or nil)
        licon:SetAlpha(1)
        licon:SetAttribute("ffoff", nil)
        licon:Show()
    end
    owner:SetAttribute("count" .. f, 1)
    owner:SetAttribute("room" .. f, (owner:GetAttribute("room" .. f) or 1) - 1)
    has = ";" .. lmark .. ";"
    owner:SetAttribute("holds" .. f, has)
    owner:SetAttribute("led" .. f, lmark)
    owner:SetAttribute("lead" .. f, lmark)
    -- the modifiers of the button's keys: its icons' keys are listed under each too (KEYS_OF)
    do
        local seen, mods = ";", 0
        for i = 1, owner:GetAttribute("bkeys-" .. name) or 0 do
            local mod = strmatch(owner:GetAttribute("bkey-" .. name .. "_" .. i), "^(.*%-).")
            if mod and not strfind(seen, ";" .. mod .. ";", 1, true) then
                seen, mods = seen .. mod .. ";", mods + 1
                owner:SetAttribute("mod" .. f .. "_" .. mods, mod)
            end
        end
        owner:SetAttribute("mods" .. f, mods)
    end
    do
        local by = 1
]] .. GROW .. [[
    end
    owner:CallMethod("Created", f, name, lkind, lid)
]] .. F.ADD_TAIL
-- A drop on an icon replaces it, as on a bar slot; the old ability goes onto the cursor.
-- Not in an auto flyout. The addon is told (Swapped) to save and redraw.
local SWAP = CARRIED .. [[
    local locked = owner:GetAttribute("locked" .. f)
    if locked then
        lifted, liftedAt = fromLift, landAt or liftedAt
        owner:CallMethod("Refused", locked)
        return
    end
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
    self:SetAttribute("*spell*", nil)
    self:SetAttribute("item", nil)
    self:SetAttribute("macro", nil)
    self:SetAttribute("toy", nil)
    self:SetAttribute("macrotext", nil)
    self:SetAttribute("outfit-index", nil)
    self:SetAttribute("action", nil)
    self:SetAttribute("marker", nil)
    self:SetAttribute(how, casts)
    self:SetAttribute("ffmark", mark)
    self:SetAttribute("fhelp", help or nil)
    self:SetAttribute("fharm", harm or nil)
    owner:SetAttribute("holds" .. f, has .. mark .. ";")
    -- set down by a press that became a drag (LIFT): what the icon held is on the cursor at the release
    if pressed then setwhat = gone end
    owner:CallMethod("Swapped", self:GetName(), kind, id, part)
    -- what gave way is on the cursor now, by this code's own doing: known, for a click that sets it down in this
    -- flyout (F.CLICK_DROP)
    if gone and (strfind(gone, "spell:", 1, true) == 1 or strfind(gone, "item:", 1, true) == 1
        or strfind(gone, "macro:", 1, true) == 1) then
        carry, carryFly, caway = gone, f, 0
        owner:CallMethod("Carried", f, gone)
    end
    -- a toy comes onto the cursor as an item by its number, which the game picks up from the Toy Box
    if was == "toy" then return "clear", "item", back end
    return "clear", was, back
]]
-- In-combat drop by position: the middle half swaps or replaces, either rim inserts on that side.
-- `part`: 0 at the button end to 1 at the far end; in a gap it is read off the strip instead.
F.WHERE = ([[
    local part, kept
    do
        local way = owner:GetAttribute("mway" .. f)
        local strip, t = owner:GetFrameRef("menu" .. f), f
        local far
        if strip and way and not owner:GetAttribute("still" .. f) then
            do
]] .. F.ALONG:gsub("local far\n", "") .. [[
            end
        end
        if far then
            -- By the place along the strip as the flyout is drawn: with its icons parted round a gap (F.PEEK_BEAT), the
            -- icon drawn there, and on the gap, in before the icon past it. The icon so found is the one let go on.
            local r = (far - %s) / %s
            local gap = pgap
            if gap and peek ~= f and owner:GetAttribute("open") ~= f then gap = nil end
            local n = owner:GetAttribute("count" .. f) or 0
            local slots, s = n, nil
            if gap then slots = n + 1 end
            if r >= slots then
                s, part = slots, 1
            else
                if r < 0 then r = 0 end
                s = floor(r) + 1
                part = r - (s - 1)
            end
            local at = s
            if gap and s == gap then
                if gap <= n then at, part = gap, 0 else at, part = n, 1 end
            else
                if gap and s > gap then at = s - 1 end
                -- the icon lit: it is the one replaced on the wider part of it too (F.LIT)
                if peek == f or owner:GetAttribute("open") == f then
                    local li, lp, ls, isLit = at, part, s
]] .. F.LIT .. [[
                    kept = isLit
                end
            end
            local name = at >= 1 and owner:GetAttribute("at" .. f .. "_" .. at)
            local onto = name and owner:GetFrameRef(name)
            if onto then self = onto else part = nil end
        elseif way then
            -- an icon that stands around its button: by where on the icon itself
            local x, y = self:GetMousePosition()
            if x and y then
                local along = y
                if way == "DOWN" then
                    along = 1 - y
                elseif way == "RIGHT" then
                    along = x
                elseif way == "LEFT" then
                    along = 1 - x
                end
                part = (along * %s + %s) / %s
            end
        end
    end
    local middle = part ~= nil and (kept == true or abs(part - 0.5) < %s)
]] .. F.UNLIT):format(tostring(Art.FIRST - Art.NEXT / 2), tostring(Art.ICON + Art.NEXT), tostring(Art.ICON),
    tostring(Art.NEXT / 2), tostring(Art.ICON + Art.NEXT), tostring(F.INNER))
local LAND = [[
    if not (kind and PlayerInCombat()) then return end
]] .. F.UNCARRY .. F.UNGHOST .. [[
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
    -- (kept for a refusal while locked, which gives it back: ADD, SWAP)
    local landLifted, landAt = lifted, liftedAt
    lifted, liftedAt = nil, nil
    local moving = mover and f and mover:GetAttribute("ffoff") and mover:GetAttribute("fffly") == f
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
    -- (an icon of a flyout on no button: the frame a drag began on, left in view unseen)
    if not owner:GetAttribute("hostof" .. f) then return false end
]] .. F.WHERE .. F.PEEK_LAND .. [[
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
    -- let go on its own frame, which stands unseen past the last icon: in last
    if self:GetName() == mover:GetName() then to, middle = from, false end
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
    mover:SetAlpha(1)
    mover:SetAttribute("ffoff", nil)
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
-- What is let go on the flyout shown for it in a fight lands on the frame laid over its strip (F.PEEK): placed as
-- what is let go on an icon of an open flyout is, by where along the strip.
F.SHEET = [[
    if not (peek or psheet) then return false end
]] .. LAND
F.CLICK_LAND = F.CLICK_PRE .. LAND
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
    -- a target marker with no target goes on the player, as the game's own menu sets one
    if self:GetAttribute("type") == "raidtarget" and not UnitExists("target") then unit = "player" end
    self:SetAttribute("unit", unit)
]]

-- Right-click casts like left, on release, with its button, so [button:2] macros work.
-- An icon comes off by a drag off the flyout, as off a bar.
local ENTRY_WRAP = [[
]] .. F.UNGHOST .. [[
    if down then setdown, setwhat = nil, nil end
    -- (lifted off its flyout and left in view, unseen, for the game's drag: LIFT)
    if self:GetAttribute("ffoff") then return false end
    -- out of a fight a mouse click with something carried sets it down on this icon, as on a bar slot,
    -- and casts nothing. In a fight this code is told nothing of the cursor at a click (HOST_WRAP): what is
    -- carried goes in by a drag let go on the icon.
    if button == "LeftButton" and owner:GetAttribute("carrying") and not PlayerInCombat() then return false end
    -- In a fight, what this code itself put on the cursor is set down by a click on an icon of the flyout it came
    -- out of, where it is let go (F.CLICK_DROP).
    if carry and button == "LeftButton" and PlayerInCombat() and self:GetAttribute("fffly") == carryFly then
        if down then return false end
        local clickBody = "ffclickland"
]] .. F.CLICK_DROP .. [[
        return false
    end
    -- hovered in the game's Quick Keybind Mode, a mouse button other than the left and the right is the key
    -- being set for this icon (UI/Keys.lua) and casts nothing, as the game's own bar buttons cast nothing then
    if owner:GetAttribute("binding") and button ~= "LeftButton" and button ~= "RightButton" and button ~= "Key"
        and not PlayerInCombat() then
        return false
    end
]] .. MOUSECAST .. [[
    local mine = self:GetAttribute("fffly")
    -- A pick set to put the icon on its flyout's button (F.Inner), by this mouse button or by a key: this icon is the
    -- one shown from here on and nothing is cast. Only where the button shows the one used last and no turn or help
    -- or harm sets it; else it casts as ever.
    local way = (button == "LeftButton" and "inleft") or (button == "RightButton" and "inright")
        or (button == "MiddleButton" and "inmiddle") or (button == "Key" and "inkey") or nil
    local shows = mine and way and owner:GetAttribute(way .. mine) and true or false
    if mine and way and way ~= "inkey" then
        -- a mouse button with Ctrl, Alt or Shift held, where that has a word of its own: the first held, in that order
        local over = (IsControlKeyDown() and owner:GetAttribute(way .. "ctrl" .. mine))
            or (IsAltKeyDown() and owner:GetAttribute(way .. "alt" .. mine))
            or (IsShiftKeyDown() and owner:GetAttribute(way .. "shift" .. mine))
        if over then shows = over == "show" end
    end
    local chosen = shows and owner:GetAttribute("showslast" .. mine) and not owner:GetAttribute("inturn" .. mine)
    -- an icon that holds a flyout of its own (F.Nest): that one, which a click or its key opens in place of a cast
    local nest = mine and not chosen and owner:GetAttribute("host-" .. self:GetName())
    if button == "LeftButton" or button == "RightButton" then
        if down then
            self:SetAttribute("useOnKeyDown", false)
            armed = self:GetName()
            return false
        end
    elseif down then
        armed = self:GetName()
        if chosen or nest then return false end
        self:SetAttribute("useOnKeyDown", true)
        return
    end
    if armed ~= self:GetName() then return false end
    armed = nil
    if nest then
        if owner:GetAttribute("open") == nest then
            -- open already: shut alone, the flyout it was opened from the open one again
            local back = owner:GetAttribute("under") == mine and mine or nil
            owner:SetAttribute("under", nil)
            owner:SetAttribute("open", back)
            owner:GetFrameRef("menu" .. nest):Hide()
        else
            local within = mine
            mine, nextup = nest, nest
]] .. SHUT .. SHOW .. [[
            mine = within
        end
]] .. BIND .. [[
        return false
    end
    -- the icon picked last from its flyout, cast again by the flyout's key pressed twice where that is set
    if mine then owner:SetAttribute("last" .. mine, self:GetName()) end
    -- A pick has already cast. Releasing the opener must not also cast the icon under the mouse.
    if held == mine then owner:SetAttribute("aimheld", nil) end
    -- (the icon this pick put on the button, or none: read by F.PickAs alone)
    put = chosen and self:GetName() or nil
    if chosen then
        -- put on the button: one kept open beside others stays as it is, the open one shuts
        if owner:GetAttribute("open") ~= mine then return false end
    else
        -- Keep open after casting (F.Keep): the flyout stays open with its keys; its timer restarts (F.BEAT).
        -- "RightCloses"/"LeftCloses": that mouse button casts and shuts; keys keep it open either way.
        local keep = mine and owner:GetAttribute("keep" .. mine)
        if keep and not ((keep == "RightCloses" and button == "RightButton")
            or (keep == "LeftCloses" and button == "LeftButton")) then
            beats = 0
]] .. BIND .. [[
            return
        end
        if held then
            picked = true
            return
        end
    end
]] .. SHUT .. BIND .. [[
    if chosen then return false end
]]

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
local wrapped, hosted = {}, {}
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

-- Listener errors go to the error handler; the lay and the listeners after it go on.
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

-- True when taking entry i off leaves only the button's own ability, or nothing.
-- Judged by the icons shown, as the secure code judges it in a fight.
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
    -- (one of a ready-made flyout that wears another spell's picture: Core/Auto.lua, Named)
    if entry.picture then return entry.picture end
    if entry.kind == "spell" then return (C_Spell.GetSpellTexture(entry.id)) end
    if entry.kind == "item" then return C_Item.GetItemIconByID(entry.id) end
    if Bars.Kinds[entry.kind] then return Bars.Kinds[entry.kind].Icon(entry.id) end
    local _, icon = GetMacroInfo(Macros.Ref(entry))
    return icon
end

-- A spell's picture as the game's bar shows it: another one while it is on (an aspect, a form, stealth).
function F.SpellPicture(id) return ns.Active.Picture(id) or (C_Spell.GetSpellTexture(id)) end
-- The spell of an entry that wears another picture while it is on, nil for any other: its own, or the one a macro
-- stands for (a macro with a picture of the player's choosing keeps it; with the "?" it takes its spell's).
function F.Toggled(entry)
    if entry.kind == "spell" then return ns.Active.Wears(entry.id) and entry.id or nil end
    local spell = entry.kind == "macro" and F.Stands(entry)
    local on = spell and ns.Active.Wears(spell)
    if not on then return nil end
    local icon = F.Icon(entry)
    return (icon == C_Spell.GetSpellTexture(spell) or icon == on or icon == 134400) and spell or nil
end
-- What a flyout's icons draw for an entry, redrawn as the player's buffs change (F.Pictures): as the game's bar shows
-- it now. Saved pictures and the settings' keep the spell's own (F.Icon).
function F.Shown(entry)
    local spell = F.Toggled(entry)
    return spell and F.SpellPicture(spell) or F.Icon(entry)
end
-- What its bar button draws for the one used last: the picture of what was done. A spell put on, its own; ended by its
-- press (last.ended), the one its icon wore then. A buff that changes by itself changes nothing of it.
function F.Used(unit, entry)
    local last = unit.flyout and unit.flyout.last
    local ended = type(last) == "table" and last.ended and not (F.KeyCasts and F.KeyCasts(unit.flyout))
    return ended and entry.kind == "spell" and ns.Active.Wears(entry.id) or F.Icon(entry)
end

-- the arrow points out when shut and back when open
local function Arrow(unit, art)
    unit.art = art or unit.art or "arrow"
    local turn = Art.TURN[unit.side or unit.way or "UP"].arrow
    if F.Seen(unit) then turn = (turn + 180) % 360 end
    unit.turn = turn
    -- as much larger as its button is now than when it was laid
    local grown = unit.grown or 1
    Art.Set(unit.arrow, Art.NAMES[unit.art], turn, ARROW_W * grown, ARROW_H * grown)
    -- the game draws it 2 closer while open. In a fight too: the arrow is a drawing, and no frame.
    local side, host = Art.SIDES[unit.side or unit.way or "UP"], unit.host
    if host then
        local out = (F.Seen(unit) and ARROW_OPEN or ARROW_OUT) * grown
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
    F.Marks(unit, host, unit.grown)
    if not unit.dots.shown then Arrow(unit) end
end

-- An entry's own tooltip in `tip`, as a bar button holding it shows it; for its icon in a flyout, and for the
-- bar button that shows it as the last one used (F.ShowLast)
function F.FillTip(tip, entry, flyout)
    if entry.kind == "spell" then
        -- with its rank, as the spellbook and the bars show it
        tip:SetSpellByID(entry.id, false, true)
    elseif entry.kind == "item" and Bars.OwnToy(entry.id) and tip.SetToyByItemID then
        -- as the Toy Box and a bar button show a toy: what it does, not the item that teaches it
        tip:SetToyByItemID(entry.id)
    elseif entry.kind == "item" and F.Makes(entry, flyout) then
        -- what a press does now: the spell that makes it
        tip:SetSpellByID((F.Makes(entry, flyout)), false, true)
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
    if not entry or self:GetAttribute("ffoff") then return end
    -- (its flyout shown unseen, F.Hushed: no tooltip of an icon nobody sees)
    if self.flyoutUnit and self.flyoutUnit.hush then return end
    -- something carried onto an icon of the open flyout: the preview of adding it begins (UI/Move.lua)
    local move = ns.Move
    if move and GetCursorInfo() and move.EnterOpen(self) then return end
    -- (in a fight the same, where the secure code does what that preview does: F.PEEK_BEAT)
    if InCombatLockdown() and GetCursorInfo() then return end
    -- No tooltip while an icon is moved, carried or added: it covers the icons aimed at.
    if move and (move.Moving() or move.Carried() or move.Preview()) then return end
    -- while keys are being set, a hover says how instead
    if ns.Keys and ns.Keys.Enter(self) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    F.FillTip(GameTooltip, entry, self.flyout)
    -- its flyout open for the ability its button shows to be chosen: a click on it is that, and casts nothing
    for _, key in ipairs(F.InnerAll()) do
        if F.InnerShows(self.flyoutUnit and self.flyoutUnit.flyout, key) then
            local mod, by = F.MOD_OF[key], TEXT.chooseBy[F.MOD_BASE[key] or key]
            if mod then by = mod .. "-" .. by:lower() end
            GameTooltip:AddLine(TEXT.choose:format(by), 0.1, 1, 0.1, true)
        end
    end
    -- says so beforehand when the flyout would go with it; a hint, so not where hints are turned off. In a fight
    -- too: an icon is moved and taken off in one as out of one.
    if F.HintsOn(self.flyout) then
        local flyout = self.flyout
        local last = flyout and F.Ends(flyout, self.entryIndex)
        local how = TEXT.how
        local key = F.BarsLocked() and GetModifiedClick("PICKUPACTION")
        if key and key ~= "NONE" then how = TEXT.howHeld:format(key:sub(1, 1) .. key:sub(2):lower()) end
        GameTooltip:AddLine((last and TEXT.removeLast or TEXT.remove):format(how), 0.6, 0.6, 0.6, true)
        -- kept open after a cast, but for one click that shuts it (ENTRY_WRAP): that click is named
        local keep = flyout and not F.Pin(flyout) and F.Keep(flyout)
        local shuts = keep == "RightCloses" and TEXT.rightShuts or keep == "LeftCloses" and TEXT.leftShuts
        if shuts then GameTooltip:AddLine(shuts, 0.6, 0.6, 0.6, true) end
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
-- A conjured item the player has none of, where the character knows the spell that makes it: its icon makes it.
-- Gives the spell and the words a macro casts it by.
function F.MakesItem(id, flyout)
    if not F.Conjures(flyout) or Bars.OwnToy(id) then return nil end
    local spell, words = Bars.Maker(id)
    if not spell then return nil end
    local count = C_Item.GetItemCount(id)
    if (issecretvalue and issecretvalue(count)) or type(count) ~= "number" or count > 0 then return nil end
    return spell, words
end
function F.Makes(entry, flyout)
    if not entry or entry.kind ~= "item" then return nil end
    return F.MakesItem(entry.id, flyout)
end
-- a laid flyout's icons no longer make or use as they were laid: the bags changed under one of them
function F.Remade(flyout)
    local unit = F.UnitOf(flyout)
    for _, frame in ipairs(unit and unit.entries or {}) do
        if frame.entry and (F.Makes(frame.entry, flyout) ~= nil) ~= (frame.makes == true) then return true end
    end
    return false
end
function F.Casting(entry, flyout)
    if entry.kind == "item" and Bars.OwnToy(entry.id) then return "toy", "toy", entry.id end
    if entry.kind == "item" then
        -- (as a macro's text: to the secure code the icon is still no spell, and stays put in a fight)
        local _, words = F.Makes(entry, flyout)
        if words then return "macro", "macrotext", "/cast " .. words end
        return "item", "item", "item:" .. entry.id
    end
    if entry.kind == "macro" then return "macro", "macro", Macros.Run(entry) end
    local own = Bars.Kinds[entry.kind]
    if own and own.Casting then return own.Casting(entry.id) end
    if own then return "macro", "macrotext", own.Macro(entry.id) end
    if entry.kind == "spell" then
        -- Mount spells cast by name, as the mount journal's do; cast by ID a press does nothing.
        local mount = Bars.MountOfSpell(entry.id)
        if mount then return "macro", "macrotext", Bars.Kinds.mount.Macro(mount) end
        return "spell", "spell", F.CastsSpell(entry.id)
    end
    return entry.kind, entry.kind, entry.id
end
-- The name a spell's icon is cast by, over its number ("*spell*", which the game's secure button reads before
-- "spell"), where the game takes it for this very spell: "Name(Rank n)" for a spell with a rank, so that a rank
-- learned later does not take its place, else its name; nil for the number alone. By its name a second press ends a
-- spell that is on (an aspect, a form, stealth), as the bar's slot and /cast do; by its number the game casts it
-- again (SecureTemplates: CastSpellByName, CastSpellByID). By number as before: an auto attack or a repeating shot (a
-- second press would stop it), and a name holding "(" (read by the game as a rank). "spell" stays the number: what
-- the code here knows the icon by.
function F.SpellWord(id)
    local read, named = C_Spell.GetSpellIDForSpellIdentifier, C_Spell.GetSpellName
    if type(id) ~= "number" or not (read and named) then return nil end
    local attack, repeats = C_Spell.IsAutoAttackSpell, C_Spell.IsAutoRepeatSpell
    if (attack and attack(id)) or (repeats and repeats(id)) then return nil end
    -- one of the spellbook: a zone's or a vehicle's ability, cast by number as before
    local book = C_SpellBook and C_SpellBook.IsSpellInSpellBook
    if book and not book(id) then return nil end
    local name = named(id)
    if (issecretvalue and issecretvalue(name)) or type(name) ~= "string" or name == "" or name:find("(", 1, true) then
        return nil
    end
    local rank = C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(id)
    if (issecretvalue and issecretvalue(rank)) then return nil end
    -- a rank's words have a number in every language ("Rank 2"); others ("Racial") are no rank
    if type(rank) == "string" and rank:find("%d") then
        local ranked = name .. "(" .. rank .. ")"
        if read(ranked) == id then return ranked end
        return nil
    end
    if read(name) == id then return name end
    return nil
end
-- Spell ID to cast: a spec's override form is cast by its base, as a bar slot does; ranks by their own.
-- CastSpellByID on the override itself sends no cast (Festering Strike 85948, base 316239).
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
    -- An unknown spell outside the spellbook whose name resolves to a spellbook spell is cast by that one.
    -- So bear Swipe (213771) laid out in caster form casts as Swipe (213764).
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
    -- A name resolving to another form's spell (cat Swipe 106785) is cast by that form's base.
    -- The game then casts it as whatever form the player is in at the press.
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
    root.Created = function(_, ...) xpcall(F.Created, geterrorhandler(), ...) end
    root.Uncaught = function(_, ...) xpcall(F.Uncaught, geterrorhandler(), ...) end
    root.Refused = function(_, ...) xpcall(F.Refused, geterrorhandler(), ...) end
    root.Peeked = function(_, ...) xpcall(F.Peeked, geterrorhandler(), ...) end
    root.Hushed = function(_, ...) xpcall(F.Hushed, geterrorhandler(), ...) end
    root.Unhushed = function(_, ...) xpcall(F.Unhushed, geterrorhandler(), ...) end
    root.Gapped = function(_, ...) xpcall(F.Gapped, geterrorhandler(), ...) end
    root.Passed = function(_, ...) xpcall(F.Passed, geterrorhandler(), ...) end
    root.Carried = function(_, ...) xpcall(F.Carried, geterrorhandler(), ...) end
    root.ClickSet = function(_, ...) xpcall(F.ClickSet, geterrorhandler(), ...) end
    root:SetAttribute("ffclickland", F.CLICK_LAND)
    root:SetAttribute("ffclickplus", F.CLICK_PLUS)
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

-- What an entry casts, for cooldown, dimming, count and range: a macro's spell, else its item.
-- Read as the game's bar reads a macro, so a trinket's "/use 13" shows its cooldown.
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

-- Whether what an entry casts is worn, as the game asks it of a bar slot for the green border of an equipped item
-- (ActionButton.lua, Update: C_ActionBar.IsEquippedAction): an item, a macro by the item it uses (Casts), a kind of
-- its own by its own word where it has one (a gear set has none: Core/Bars.lua).
function F.Worn(kind, id)
    if kind == nil or id == nil then return false end
    local own = Bars.Kinds[kind]
    if own then return own.Worn ~= nil and own.Worn(id) == true end
    if kind ~= "item" then return false end
    local ask = C_Item.IsEquippedItem or IsEquippedItem
    local on = ask and ask(id)
    return not Hidden(on) and on == true
end
function F.EntryWorn(entry) return entry ~= nil and F.Worn(Casts(entry)) end
-- Whether an item can be equipped, so it draws in full color as on the game's bar.
-- Item calls rate gear with no use effect unusable; the bar's IsUsableAction counts equipping.
function F.Wearable(id)
    local ask = C_Item.IsEquippableItem or IsEquippableItem
    local can = ask and ask(id)
    return not Hidden(can) and can == true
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

-- Untalented spells: not known, not in the spellbook, name resolves to no spell; drawn gray.
-- Cached by spell ID until the spells change; kept on F (the file's chunk has no locals to spare).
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

-- dimmed as a bar button: blue short of power, gray unusable; says whether it is neither, and whether it is short
local function Dim(icon, kind, id, flyout)
    local usable, short = true, false
    if kind == "spell" and F.Unlearned(id) then
        usable = false
    elseif kind == "spell" then
        usable, short = C_Spell.IsSpellUsable(id)
    elseif kind == "item" and Bars.OwnToy(id) then
        -- the item calls take a toy for one in the bags, and say it is unusable
        usable = Bars.ToyUsable(id)
    elseif kind == "item" and F.MakesItem(id, flyout) then
        -- none left and the spell that makes it known: as that spell can be cast
        usable, short = C_Spell.IsSpellUsable((F.MakesItem(id, flyout)))
    elseif kind == "item" then
        -- An item not loaded yet reads unusable with no stack: draw it ready, request its data, redraw.
        local cached = C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(id)
        if cached == false and not Hidden(cached) then
            F.awaited[id] = true
            if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        else
            local ask = C_Item.IsUsableItem or IsUsableItem
            if ask then usable, short = ask(id) end
            -- gear: usable, as the game's bar draws it (F.Wearable)
            if usable == false and not Hidden(usable) and F.Wearable(id) then usable, short = true, false end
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
    return color == READY, color == NO_POWER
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
    -- And to the icon of one short of power: nil until a bar button short of power was seen, false once the bars
    -- were seen to wear the game's own blue.
    local shortTint, shortPlain, scanned = nil, 0, nil
    local PLAIN_TIMES, SAME, LEARN_EVERY = 3, 0.01, 1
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
        -- the dimming of one short of power or unusable, caught between two looks: no word on the range
        if Like(r, g, b, NO_POWER) or Like(r, g, b, UNUSABLE) then return false end
        if shortTint and Like(r, g, b, shortTint) then return false end
        if Like(r, g, b, READY) and not gray then
            farPlain = farPlain + 1
            if farTint == nil or farPlain >= PLAIN_TIMES then farTint = false end
        else
            farTint, farPlain = { r, g, b, gray == true }, 0
        end
        return true
    end
    function F.FarTint() return farTint end
    -- A bar button short of power, in reach: what its icon wears. Says whether it had a word on it.
    local function Lacks(button, ours)
        local slot, icon = Bars.Slot(button), button.icon
        if not slot or type(icon) ~= "table" or not UIParent.IsVisible(button) then return false end
        local inRange = C_ActionBar and C_ActionBar.IsActionInRange or IsActionInRange
        local usableAt = C_ActionBar and C_ActionBar.IsUsableAction or IsUsableAction
        if not usableAt then return false end
        local usable, short = usableAt(slot)
        if Hidden(usable) or Hidden(short) or usable or not short then return false end
        -- out of reach it may wear the tint of that instead
        local near = inRange and inRange(slot)
        if Hidden(near) or near == false or near == 0 then return false end
        local r, g, b = ours.GetVertexColor(icon)
        local gray = ours.IsDesaturated(icon)
        if Hidden(r) or Hidden(g) or Hidden(b) or Hidden(gray) or type(r) ~= "number" then return false end
        -- a look it has not left yet: no word
        if (Like(r, g, b, READY) and not gray) or Like(r, g, b, UNUSABLE) then return false end
        if farTint and Like(r, g, b, farTint) then return false end
        if Like(r, g, b, NO_POWER) and not gray then
            shortPlain = shortPlain + 1
            if shortTint == nil or shortPlain >= PLAIN_TIMES then shortTint = false end
        else
            shortPlain = 0
            -- (the same as kept already: nothing made anew)
            if not (shortTint and Like(r, g, b, shortTint) and shortTint[4] == (gray == true)) then
                shortTint = { r, g, b, gray == true }
            end
        end
        return true
    end
    -- The bars asked what they wear short of power: the button beside the icons first, else the first that has a
    -- word, looked for once a moment.
    local function Learn(host, ours)
        if host and Lacks(host, ours) then return end
        local now = GetTime()
        if scanned and now - scanned < LEARN_EVERY then return end
        scanned = now
        for _, button in ipairs(Bars.Known() or {}) do
            if Lacks(button, ours) then break end
        end
    end
    function F.ShortTint() return shortTint end

    -- One icon's range on its key, as a bar button shows it: the key red out of range, and with no key
    -- the game's dot for an ability that asks a range.
    local function Ranged(frame, who, kind, id)
        local far = Far(kind, id, who)
        local key = frame.key
        local text = key:GetText()
        if text == nil or text == "" or text == RANGE_DOT then key:SetText(far ~= nil and RANGE_DOT or "") end
        local color = far and RED_FONT_COLOR or ACTIONBAR_HOTKEY_FONT_COLOR
        if color then key:SetVertexColor(color:GetRGB()) end
        frame.far = far == true
        return frame.far
    end
    -- And on its icon, where this client's bars tint theirs: out of reach never over the game's own dimming, short
    -- of power in place of the game's blue.
    local function Tinted(frame)
        local tint = (frame.far and frame.clear and farTint) or (frame.short and shortTint) or nil
        if tint then
            frame.icon:SetVertexColor(tint[1], tint[2], tint[3])
            frame.icon:SetDesaturated(tint[4])
            frame.tinted = true
        elseif frame.tinted then
            frame.tinted = nil
            frame.icon:SetDesaturated(false)
            if frame.clear then
                frame.icon:SetVertexColor(READY[1], READY[2], READY[3])
            elseif frame.short then
                frame.icon:SetVertexColor(NO_POWER[1], NO_POWER[2], NO_POWER[3])
            end
        end
    end
    -- every icon of one flyout: its range, now
    function Ranges(unit)
        if not unit.flyout then return end
        local any, lacking, ours = false, false, nil
        local over, key = F.CastWay()
        for _, frame in ipairs(unit.entries) do
            local entry = frame.entry
            if entry then
                ours = ours or frame.icon
                if Ranged(frame, F.LandsOn(entry, over, key), Casts(entry)) then any = true end
                if frame.short then lacking = true end
            end
        end
        if lacking then Learn(unit.host, ours) end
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

    -- A bar button showing a flyout icon (F.LastEntry): its key shows that icon's range to F.FaceUnit.
    -- Out of range it takes the bars' tint; polled a few times a second and at each bar key repaint.
    local keyOf, hooked, painting = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }), false
    local watch, waited = CreateFrame("Frame"), 0
    watch:Hide()
    -- its picture tinted as an open flyout's icon is (Tinted); what it wears is kept, to tell when that is another
    local function FaceTinted(unit)
        local face = unit.face
        local tint = (unit.faceFar and unit.faceClear and farTint) or (unit.faceShort and shortTint) or nil
        if tint then
            face:SetVertexColor(tint[1], tint[2], tint[3])
            face:SetDesaturated(tint[4])
            unit.faceTinted = tint
        elseif unit.faceTinted then
            unit.faceTinted = nil
            face:SetDesaturated(false)
            if unit.faceClear then
                face:SetVertexColor(READY[1], READY[2], READY[3])
            elseif unit.faceShort then
                face:SetVertexColor(NO_POWER[1], NO_POWER[2], NO_POWER[3])
            end
        end
    end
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
        FaceTinted(unit)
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
            local who = F.FaceUnit(unit, entry)
            unit.faceFar = Far(kind, id, who)
            unit.faceAsk = unit.faceAsk or {}
            unit.faceAsk[1], unit.faceAsk[2], unit.faceAsk[3], unit.faceAsk[4] = kind, id, who, entry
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
        if unit.faceRanged and unit.faceHot then Paint(unit, unit.faceHot) else FaceTinted(unit) end
    end
    -- Range of every such button; returns whether any. Repaints only on a changed answer.
    -- Ability and unit come from the last F.FaceRange, not worked out on every pass: the unit anew only while something
    -- other than the target may have it (F.CastWay), and once after.
    local turned = false
    local function Pass()
        local any = false
        local over, key = F.CastWay()
        local anew = turned or over or key ~= nil
        turned = over or key ~= nil
        for f = 1, used do
            local unit = units[f]
            if unit and unit.faceRanged then
                any = true
                local ask = unit.faceAsk
                if ask and unit.faceHot then
                    if anew then ask[3] = F.FaceUnit(unit, ask[4]) end
                    local far = Far(ask[1], ask[2], ask[3])
                    if far ~= unit.faceFar then
                        unit.faceFar = far
                        Paint(unit, unit.faceHot)
                    end
                end
                -- short of power: what the bars wear then, as soon as it is known
                if unit.faceShort then
                    Learn(unit.host, unit.face)
                    if (unit.faceTinted or nil) ~= (shortTint or nil) then FaceTinted(unit) end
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

-- The lines the game writes on an item's tooltip, each side's text in turn: read from the tooltip's data where the
-- client gives it, else off a tooltip of the addon's own that is never shown. nil while the item's data has not come.
-- Second: none of them was kept back (a text the game hides in a fight is left out).
F.ITEM_TIP = "FallensFlyoutsItemTip"
function F.ItemLines(id)
    local cached = C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(id)
    if Hidden(cached) or cached == false then return nil end
    local out, whole = {}, true
    local function Take(text)
        if Hidden(text) then
            whole = false
        elseif type(text) == "string" and text ~= "" then
            out[#out + 1] = text
        end
    end
    local get = C_TooltipInfo and C_TooltipInfo.GetItemByID
    if get then
        local data = get(id)
        local lines = type(data) == "table" and data.lines
        if type(lines) ~= "table" or #lines == 0 then return nil end
        for _, line in ipairs(lines) do
            Take(line.leftText)
            Take(line.rightText)
        end
        return out, whole
    end
    local tip = F.itemTip
    if not tip then
        -- Named, with its first line given and no template: the client adds the lines after it under the tooltip's
        -- name, and none of the game's tooltip scripts run for it.
        tip = CreateFrame("GameTooltip", F.ITEM_TIP)
        tip:AddFontStrings(tip:CreateFontString("$parentTextLeft1", nil, "GameTooltipText"),
            tip:CreateFontString("$parentTextRight1", nil, "GameTooltipText"))
        F.itemTip = tip
    end
    tip:SetOwner(WorldFrame, "ANCHOR_NONE")
    tip:SetHyperlink("item:" .. id)
    local count = tip:NumLines() or 0
    for i = 1, count do
        local left, right = _G[F.ITEM_TIP .. "TextLeft" .. i], _G[F.ITEM_TIP .. "TextRight" .. i]
        if left then Take(left:GetText()) end
        if right then Take(right:GetText()) end
    end
    tip:Hide()
    if count == 0 then return nil end
    return out, whole
end
-- Whether an item is a conjured one (a mana gem, a healthstone), by the line the game writes on its tooltip. nil while
-- the item's data has not come.
function F.Conjured(id)
    local word = ITEM_CONJURED
    if type(word) ~= "string" or word == "" then return false end
    local lines = F.ItemLines(id)
    if not lines then return nil end
    for _, text in ipairs(lines) do
        if text == word then return true end
    end
    return false
end
-- Whether an item that never stacks is used up by its use. The game says so of a bar slot alone (Bars.usedUp), and
-- its call for an item names none: of one no slot has held, more uses than there are of it (charges), or a conjured
-- one.
F.conjured = {}
function F.UsedUp(id)
    local bar = Bars.usedUp[id]
    if bar ~= nil then return bar end
    local eaten = C_Item.IsConsumableItem and C_Item.IsConsumableItem(id)
    if not Hidden(eaten) and eaten == true then return true end
    local have, uses = C_Item.GetItemCount(id), C_Item.GetItemCount(id, false, true)
    if type(have) == "number" and type(uses) == "number" and not Hidden(have) and not Hidden(uses) and uses > have then
        return true
    end
    local known = F.conjured[id]
    if known == nil then
        known = F.Conjured(id)
        F.conjured[id] = known
    end
    return known == true
end
-- whether an item's number is shown: one that comes in stacks or is used up, as on a bar button
local function Counted(id)
    local most = C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(id)
    if type(most) == "number" and not Hidden(most) and most > 1 then return true end
    return F.UsedUp(id)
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
            frame.clear, frame.short = Dim(frame.icon, kind, id, unit.flyout)
            -- one that cannot be used as it stands: each icon red, over whatever the game's dimming gave it
            if F.Broken(unit.flyout) then
                frame.icon:SetVertexColor(F.BROKEN[1], F.BROKEN[2], F.BROKEN[3])
                frame.clear, frame.short = false, false
            end
            Count(frame.count, kind, id)
            frame.worn:SetShown(not F.wornOff and F.Worn(kind, id))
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

-- Whom a cast lands on now, for its range, as the game picks it on a press (SecureButton_GetModifiedUnit, and
-- MOUSECAST): with Mouseover Cast on, the unit under the mouse the ability is for; with the Self Cast key held, the
-- player for a helpful one; with the Focus Cast key held, the focus; else the target. A macro says that for itself.
do
    local function Yes(ask, ...)
        local word = ask(...)
        return not Hidden(word) and word == true
    end
    -- what there is of that now, once for all the icons asked after: a unit under the mouse, and "player" or "focus"
    function F.CastWay()
        local over = root ~= nil and root:GetAttribute("mousecast") == true
            and (root:GetAttribute("mousefree") == true or IsModifiedClick("MOUSEOVERCAST"))
            and Yes(UnitExists, "mouseover")
        if IsModifiedClick("SELFCAST") then return over, "player" end
        if IsModifiedClick("FOCUSCAST") and Yes(UnitExists, "focus") then return over, "focus" end
        return over, nil
    end
    function F.LandsOn(entry, over, key)
        if not (over or key) then return "target" end
        local help, harm = Leaning(entry)
        if over and ((help and harm) or (help and Yes(UnitCanAssist, "player", "mouseover"))
            or (harm and Yes(UnitCanAttack, "player", "mouseover"))) then
            return "mouseover"
        end
        if key == "player" then return help and "player" or "target" end
        if key and (help or harm) then return key end
        return "target"
    end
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
-- /ff lock and /ff unlock: while locked nothing dragged onto a flyout changes it (no plus marks, no drop on an icon or
-- its arrow); its own icons still move and come off as the game's bar lock lets them. The profile's, or a flyout's own.
function F.Locked(flyout)
    local own = F.Own(flyout, "lock")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.locked == true
end
-- the words (TEXT) for a drop refused by a locked flyout
function F.LockedBy(flyout) return F.Own(flyout, "lock") == true and "lockedOwn" or "locked" end
function F.SetLocked(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    if on then data.locked = true else data.locked = nil end
    F.TellSets()
    local kind = GetCursorInfo()
    if ns.Drop and kind and (kind == "spell" or kind == "item" or kind == "macro" or Bars.Kinds[kind]) then
        ns.Drop.Show()
    elseif ns.Drop and ns.Drop.Hide then
        ns.Drop.Hide()
    end
    return true
end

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
    entry:SetScript("PreClick", function(self, _, down) F.Press(unit, self.entry, down) end)
    -- by the place it stands in now: in a fight the secure code may have moved it
    entry:SetScript("PostClick", function(self, button, down)
        Tell("pick", unit, self.entryIndex, button, down)
        F.NoteLast(unit)
        F.ChoiceLook()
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
    entry:SetAttribute("fffly", unit.index)
    root:SetFrameRef(name, entry)
    root:WrapScript(entry, "OnDragStart", LIFT)
    -- what is dropped on an icon out of a fight is the addon's to deal with; in a fight the secure code's
    entry:SetScript("OnReceiveDrag", function(self) xpcall(F.Dropped, geterrorhandler(), self) end)
    root:WrapScript(entry, "OnReceiveDrag", LAND)
    entry:HookScript("OnEnter", EntryTip)
    entry:HookScript("OnLeave", HideTip)
    -- a ring of the gamepad look lights the icon the mouse is on, as the game's own wheel lights the one pointed at
    entry:HookScript("OnEnter", function(self) Art.LitSpot(unit.plate, self, unit.look == "gamepad") end)
    entry:HookScript("OnLeave", function() Art.LitSpot(unit.plate, nil, false) end)
    -- a mouse button pressed on it while its key is being set is the key (UI/Keys.lua)
    entry:HookScript("OnMouseDown", function(self, button)
        if ns.Keys then ns.Keys.Mouse(self, button) end
    end)
    -- All it draws hangs on this piece of it, never on the button itself: in a fight the addon's own code may not
    -- move the guarded button, and moves this (F.Nudge).
    entry.spot = entry:CreateTexture(nil, "BACKGROUND", nil, -8)
    entry.spot:SetAllPoints()
    local spot = entry.spot
    -- the game's dark slot, seen at the icon's cut corners
    entry.back = entry:CreateTexture(nil, "BACKGROUND", nil, -1)
    entry.back:SetAtlas(Art.NAMES.back)
    entry.back:SetAllPoints(spot)
    entry.icon = entry:CreateTexture(nil, "BACKGROUND")
    entry.icon:SetAllPoints(spot)
    Art.Dress(entry, entry.icon)
    entry:SetNormalAtlas(Art.NAMES.frame)
    entry:SetPushedAtlas(Art.NAMES.frameDown)
    entry:SetHighlightAtlas(Art.NAMES.frameOver)
    -- sized as the game's small flyout button sizes them
    for _, art in ipairs({ entry:GetNormalTexture(), entry:GetPushedTexture() }) do
        art:ClearAllPoints()
        art:SetPoint("TOPLEFT", spot, "TOPLEFT")
        art:SetSize(Art.FRAME, Art.FRAME)
    end
    local over = entry:GetHighlightTexture()
    over:ClearAllPoints()
    over:SetPoint("TOPLEFT", spot, "TOPLEFT")
    over:SetSize(Art.OVER_W, Art.OVER_H)
    -- one label, where the game puts a small button's key: the key, or the pad's symbol
    entry.key = entry:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
    entry.key:SetPoint("TOPRIGHT", spot, "TOPRIGHT", Art.KEY_X, Art.KEY_Y)
    entry.key:SetJustifyH("RIGHT")
    -- the font's own gray is darker than the one the game's bars show a key in
    if ACTIONBAR_HOTKEY_FONT_COLOR then entry.key:SetVertexColor(ACTIONBAR_HOTKEY_FONT_COLOR:GetRGB()) end
    -- how many there are, in the game's own font for it and the corner its small buttons use
    entry.count = entry:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    entry.count:SetPoint("BOTTOMRIGHT", spot, "BOTTOMRIGHT")
    entry.count:SetJustifyH("RIGHT")
    -- the game's small button sweep, at the icon's own level
    local cool = CreateFrame("Cooldown", nil, entry, "CooldownFrameTemplate")
    Art.SweepSpot(cool, entry.icon)
    cool:SetDrawBling(false)
    cool:SetDrawEdge(false)
    cool:SetSwipeColor(0, 0, 0, COOL_SHADE)
    if cool.SetUsingParentLevel then cool:SetUsingParentLevel(true) end
    entry.cooldown = cool
    -- the game's green border of an equipped item, as a bar button holding it has it
    entry.worn = Art.Worn(entry)
    root:SetAttribute("entry" .. unit.index .. "_" .. i, name)
    F.Skin(entry)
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
    -- Ring gesture (F.AIM): the frame the way the mouse went is read on, at the ring's middle and in its scale (Lay),
    -- drawing nothing and taking no mouse; and the light on the icon pointed at while the key is held, the bar button's
    -- lit edge laid on twice (as the gamepad flyout editor marks its icon selected). The aimer is no child of the ring:
    -- the game's own word on whether the mouse is on a frame or its children asks the first protected child in view
    -- (RestrictedFrames.lua, RF_CheckUnderMouse), and one as wide as the screen would have the mouse always on the
    -- ring, for "Click elsewhere to shut a flyout" and the rest (the dev addon's stub run caught it).
    local aimer = CreateFrame("Frame", nil, UIParent, "SecureFrameTemplate")
    aimer:SetSize(F.AIM_SPAN, F.AIM_SPAN)
    aimer:SetPoint("CENTER", menu, "CENTER")
    aimer:EnableMouse(false)
    unit.aimer = aimer
    root:SetFrameRef("aimer" .. f, aimer)
    local lit = CreateFrame("Frame", nil, menu)
    lit:SetSize(Art.OVER_W, Art.OVER_H)
    lit:Hide()
    for level = 1, 2 do
        local edge = lit:CreateTexture(nil, "OVERLAY", nil, level)
        edge:SetAtlas(Art.NAMES.frameOver)
        edge:SetAllPoints(lit)
        edge:SetBlendMode("ADD")
    end
    unit.aimLit = lit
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
    -- what it is given to do, it does at the release: the icon a ring's held key points at (F.AIM)
    opener:SetAttribute("useOnKeyDown", false)
    -- never "unit": the client reads that one as a unit name
    opener:SetAttribute("ffindex", f)
    root:WrapScript(opener, "OnClick", OPENER_WRAP)
    -- the mouse moved onto the arrow opens the flyout, with "Open a flyout on mouseover" on
    root:WrapScript(opener, "OnEnter", F.PEEK .. F.HOVER)
    root:WrapScript(opener, "OnHide", F.BAR_HID)
    root:WrapScript(opener, "OnShow", F.BAR_SHOWN)
    -- in a fight what is dropped on the arrow is added to the flyout
    root:WrapScript(opener, "OnReceiveDrag", F.PLUS_DROP)
    root:SetAttribute("opener" .. f, OPENER .. f)
    opener:SetScript("PostClick", function(_, button, down)
        Tell("opener", unit, button, down)
        if down and root:GetAttribute("aimheld") == f then F.AimLook(unit) end
        -- an icon cast at the release (F.AIM) is the one used last, as a pick of it is
        if not down then F.NoteLast(unit) end
        F.ChoiceLook()
        -- its keybind set to open its window: at the key's release, as a click set to it (HostClicked)
        if button == "win" and not down and unit.flyout and not GetCursorInfo() then ns.Icon.Open(unit.flyout) end
    end)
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
        unit.glow:SetShown(F.Seen(unit))
    end)
    opener:HookScript("OnMouseDown", function()
        -- (a key's click sends this too: no mouse button is down then, or one is held somewhere else)
        local reach = F.GRIP_REACH
        if not (Held() and opener:IsMouseOver(reach, -reach, -reach, reach)) then return end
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
    -- what is drawn as it comes into sight and as it goes out of it: at its showing and hiding, and for one shown
    -- in a fight for what may be carried, as something is picked up or let go of (F.PeekCarry)
    unit.Draw = function(on)
        Arrow(unit, Look())
        if on then
            unit.glow:Show()
            -- keys or pad symbols, as the game's bars show right now
            Labels(unit)
            State(unit)
            F.IconPictures(unit)
            Tell("open", unit)
        else
            unit.glow:SetShown(opener:IsMouseOver())
            Tell("shut", unit)
        end
        -- (a click kept from it while something is carried in a fight)
        if F.ClickGuard then F.ClickGuard() end
    end
    menu:HookScript("OnShow", function()
        -- shown in a fight for what may be carried, with nothing carried: unseen, and nothing drawn (F.Peeked)
        if unit.veiled and not unit.hush then return end
        -- (one kept open beside others is not the open one)
        if root:GetAttribute("open") == f then open = unit end
        quiet = math.max(quiet, GetTime() + 0.5)
        -- (by a key set to cast on a tap: open, and drawn once the key has been down a while, F.Hushed)
        if unit.hush then return end
        xpcall(unit.Draw, geterrorhandler(), true)
        xpcall(F.ChoiceLook, geterrorhandler())
    end)
    menu:HookScript("OnHide", function()
        local hushed = unit.hush
        if unit.veiled then
            unit.veiled, unit.hush = nil, nil
            menu:SetAlpha(1)
            if not hushed then return end
        end
        if open == unit then open = nil end
        -- (a nested one shut alone: the flyout it was opened from is the open one again)
        local now = root:GetAttribute("open")
        if not open and now and units[now] and units[now] ~= unit and units[now].menu:IsShown() then
            open = units[now]
        end
        quiet = math.max(quiet, GetTime() + 0.5)
        xpcall(function()
            -- (one never seen, F.Hushed: nothing of it was drawn)
            if not hushed then unit.Draw(false) end
            -- out of a fight the two mouse buttons are never taken for a press on the world
            F.AwayRest()
            F.ChoiceLook()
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
-- A ring of `count` icons (a radial flyout, F.Style): how far from its middle they stand, as near as they go with the
-- ring's gap between each two and never nearer than the first ring around a button; and where icon i stands, the
-- first at the top and the rest on clockwise, in the flyout's order.
function F.CircleReach(flyout, count)
    -- clear of what stands at its middle: the bar button where the ring is around it with nothing over it, else its
    -- center icon as large as that is set (F.Hub), or nothing
    local inner = Art.BUTTON / 2 / F.Size(flyout)
    if not F.HubIsButton(flyout) then
        local hub = F.Hub(flyout)
        inner = (hub == "button" and inner) or (hub == "icons" and Art.ICON / 2) or 0
    end
    -- `axis`: how far an icon straight out from the middle stands to keep the ring's gap from it (F.CircleSpot);
    -- both that and the ring's reach as far out again as its radius is set (F.RingSpread: 1, the tightest fit)
    local spread = F.RingSpread(flyout)
    local axis = inner + RING_GAP + Art.ICON / 2
    if count < 2 then return axis * spread, axis * spread end
    local gap = Art.ICON + RING_GAP
    local reach = math.max(axis, gap / (2 * math.sin(math.pi / count)))
    -- Square buttons need room along at least one axis, even on a diagonal.
    local nearest = gap
    local x, y = F.CircleSpot(count, count, reach, axis)
    for i = 1, count do
        local u, v = F.CircleSpot(i, count, reach, axis)
        nearest = math.min(nearest, math.max(math.abs(x - u), math.abs(y - v)))
        x, y = u, v
    end
    spread = spread * gap / nearest
    return reach * spread, axis * spread
end
-- Where icon i of `count` stands, the first at the top and the rest on clockwise: `reach` out, and further for one at a
-- slant where `axis` is given, so that each square icon keeps the same gap from the middle's (a square at a slant
-- comes nearer it by its side: it stands as far out as the side nearest the middle needs).
function F.CircleSpot(i, count, reach, axis)
    local angle = 2 * math.pi * (i - 1) / math.max(1, count)
    local x, y = math.sin(angle), math.cos(angle)
    if axis then reach = math.max(reach, axis / math.max(math.abs(x), math.abs(y))) end
    return reach * x, reach * y
end
-- How far a ring's plate reaches: past the farthest corner of any icon's frame on it (an icon at a slant reaches out
-- by its corner, not its half width), and the plate's margin beyond that.
F.ICON_EDGE = 3
function F.CirclePlate(count, reach, axis)
    local half, most = Art.ICON / 2 + F.ICON_EDGE, reach
    for i = 1, math.max(1, count) do
        local x, y = F.CircleSpot(i, count, reach, axis)
        most = math.max(most, math.sqrt((math.abs(x) + half) ^ 2 + (math.abs(y) + half) ^ 2))
    end
    return most + PLATE_PAD
end
-- The ring gesture (F.AIM): the icon of a ring the mouse points at now, read as the secure code reads it as the key is
-- let go (the way from where the mouse was as the key went down, past the dead zone); none short of that
function F.Aimed(unit)
    local aimer, f = unit and unit.aimer, unit and unit.index
    if not (root and aimer and f) then return nil end
    local x0, y0 = root:GetAttribute("aimx"), root:GetAttribute("aimy")
    local n = root:GetAttribute("aimcount" .. f) or 0
    if not (x0 and y0 and n > 0) then return nil end
    local left, bottom, wide, high = aimer:GetRect()
    local scale = aimer:GetEffectiveScale()
    if not (left and bottom and wide and high and wide > 0 and high > 0 and scale and scale > 0) then return nil end
    local cx, cy = GetCursorPosition()
    local dx, dy = cx / scale - left - x0 * wide, cy / scale - bottom - y0 * high
    local dead = root:GetAttribute("aimdead" .. f) or 0
    if dx * dx + dy * dy <= dead * dead then return nil end
    -- (a key set to cast on a tap: not while the mouse rests where the key went down)
    local rx, ry = root:GetAttribute("aimrx"), root:GetAttribute("aimry")
    if rx and ry then
        local gx, gy = cx / scale - left - rx * wide, cy / scale - bottom - ry * high
        if gx * gx + gy * gy <= dead * dead then return nil end
    end
    local atan2 = math.atan2 or math.atan
    local way = atan2(dx, dy)
    local turn = 2 * math.pi
    if way < 0 then way = way + turn end
    -- as the secure code picks it (F.AIM): the nearest within the mouse's quarter, else the nearest of all
    local sx = (dx > 0 and 1) or (dx < 0 and -1) or 0
    local sy = (dy > 0 and 1) or (dy < 0 and -1) or 0
    local at, near
    for i = 1, n do
        local ix = root:GetAttribute("aimsx" .. f .. "_" .. i) or 0
        local iy = root:GetAttribute("aimsy" .. f .. "_" .. i) or 0
        if (ix == 0 or ix == sx) and (iy == 0 or iy == sy) then
            local d = math.abs(way - (i - 1) * turn / n)
            if d > turn / 2 then d = turn - d end
            if not near or d < near then at, near = i, d end
        end
    end
    at = at or (math.floor(way * n / turn + 0.5) % n + 1)
    local icon = unit.entries[at]
    if icon and icon:IsShown() then return icon end
end
-- The light on that icon while the ring's key is held, drawn only (its frames are no secure ones): the bar button's
-- lit edge on it, and in the gamepad look the wheel lit behind it, as the mouse on an icon lights it. Gone with the
-- key's release or the ring's shutting.
function F.AimLook(unit)
    local look = F.aimLook
    if not look then
        look = CreateFrame("Frame")
        look:SetScript("OnUpdate", function(self) xpcall(F.AimStep, geterrorhandler(), self) end)
        F.aimLook = look
    end
    if look.unit and look.unit ~= unit and look.unit.aimLit then look.unit.aimLit:Hide() end
    look.unit = unit
    look:Show()
    F.AimStep(look)
end
function F.AimStep(look)
    local unit = look.unit
    local f = unit and unit.index
    local on = root ~= nil and f ~= nil and root:GetAttribute("aimheld") == f and root:GetAttribute("open") == f
    local icon = on and F.Aimed(unit) or nil
    local lit = unit and unit.aimLit
    if lit and icon then
        lit:ClearAllPoints()
        lit:SetPoint("TOPLEFT", icon, "TOPLEFT")
        lit:SetFrameLevel(icon:GetFrameLevel() + 2)
        lit:Show()
    elseif lit then
        lit:Hide()
    end
    if unit and (on or look.lit) then Art.LitSpot(unit.plate, icon, icon ~= nil and unit.look == "gamepad") end
    look.lit = icon ~= nil
    if not on then
        look.unit = nil
        look:Hide()
    end
end
function F.Rings(top) return math.max(1, math.min(RINGS, math.ceil(top / DPAD))) end
function F.PlateReach(top, reach)
    local rings = F.Rings(top)
    return reach + (rings - 1) * (Art.ICON + RING_GAP) + Art.ICON / 2 + PLATE_PAD
end

local function PadsOf(unit, count)
    local faces = F.Faces(unit.flyout)
    local out = {}
    if unit.radial and not unit.circle then
        -- by place: an icon of the third ring has none, and those after it keep theirs
        local pads = RingPads(unit.flyout.entries, faces)
        for i = 1, count do out[i] = pads[i] end
        return out
    end
    for i, pad in ipairs(PadsFor(unit.way or "UP", count)) do out[i] = faces and OTHER_CROSS[pad] or pad end
    return out
end
F.PadsOf = PadsOf

-- whether a flyout's icons are numbered from its far end: one that runs to the left, numbered left to right
function F.FarFirst(unit)
    return unit.way == "LEFT" and not unit.radial and not unit.circle and F.FromLeft(unit.flyout)
end
local function Picks(unit)
    local entries = unit.flyout.entries
    local pads = PadsOf(unit, #entries)
    local pool = F.Faces(unit.flyout) and PADS_ALL or PADS
    -- An open flyout's keys win, a key layers addon key among them; shut, each key is its owner's again.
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
    local turned, count = F.FarFirst(unit), #entries
    for i, pick in ipairs(picks) do
        local key = Binds.Pick(turned and count + 1 - i or i)
        local _, pad = Binds.Pick(i)
        if not pick.key and key and not taken[key] then pick.key, taken[key] = key, true end
        if not pick.pad and pad and not taken[pad] then pick.pad, taken[pad] = pad, true end
    end
    for i, pick in ipairs(picks) do
        pick.key = pick.key or Free(KEYS[turned and count + 1 - i or i], KEYS, taken)
        -- Around a button a pad button names a side: an icon of the third ring, which no cross of the
        -- pad is left for, is given none in its stead.
        if not pick.pad and (pads[i] or not unit.radial or unit.circle) then pick.pad = Free(pads[i], pool, taken) end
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
    local turned, count = F.FarFirst(unit), #unit.flyout.entries
    for i, frame in ipairs(unit.entries) do
        local d, n = defaults[i] or {}, defaults[turned and count + 1 - i or i] or {}
        picks[i] = { key = frame:GetAttribute("ffkey") or n.key, pad = frame:GetAttribute("ffpad") or d.pad }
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
    -- one kept open beside others takes none (F.Pin)
    if F.Pinned(unit) then shown = false end
    -- with "Automatically keybind flyouts" off for it, no key: a controller's symbol alone (F.Bind)
    local keyed = F.Bind(unit.flyout)
    local scale = F.WordScale(unit.flyout, unit.entries[1], unit.host)
    for i, frame in ipairs(unit.entries) do
        local pick = shown and unit.picks[i]
        local text, symbol = "", false
        if pick then
            text = pad and pick.pad and Glyph(pick.pad, style) or ""
            symbol = text ~= ""
            if not symbol and keyed then text = KeyText(pick.key) end
        end
        -- Key text box as on the game's bar: button width less 8, one line 10 high, right-aligned.
        -- Per UpdateHotkeys (ActionButton.lua); a pad symbol keeps its own size; sizes stay the bar's (F.Words).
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
    local icon = host and ((last and F.Used(unit, last)) or (unit.flyout and unit.flyout.icon))
    -- one that cannot be used as it stands: the button's own picture, to be drawn red over it (F.LastLook)
    if host and not icon and F.Broken(unit.flyout) then
        local lead = unit.flyout.main or unit.flyout.entries[1]
        icon = lead and F.Icon(lead) or nil
    end
    local masks = unit.masks
    if masks then
        for i = #masks, 1, -1 do
            face:RemoveMaskTexture(masks[i])
            masks[i] = nil
        end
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
    -- zoomed as the button's own icon is (a skin trims its edges)
    if own then face:SetTexCoord(own:GetTexCoord()) else face:SetTexCoord(0, 1, 0, 1) end
    -- cut to the button's shape: every mask its own icon wears (the game's, or the one a skin rounds it with)
    if not masks then
        masks = {}
        unit.masks = masks
    end
    local count = own and type(own.GetNumMaskTextures) == "function" and own:GetNumMaskTextures()
    unit.maskCount = count
    for i = count and 1 or 0, count or 0 do
        local mask = i == 0 and host.IconMask or own:GetMaskTexture(i)
        local worn = type(mask) ~= "table" or type(mask.GetObjectType) ~= "function" or mask:GetParent() ~= host
        for j = 1, #masks do worn = worn or masks[j] == mask end
        if not worn then
            face:AddMaskTexture(mask)
            masks[#masks + 1] = mask
        end
    end
    face:Show()
    F.LastLook(unit)
end
F.Face = Face
-- How a skin cuts a bar button's icon: its mask's file, then the mask's and the icon's width where the shape is as
-- wide as a flyout's icon, and the icon's crop. nil for the game's own mask, or none.
F.SHAPE_PADDED = 0.8
function F.Cut(host)
    local own = host and (host.icon or host.Icon)
    if type(own) ~= "table" or type(own.GetNumMaskTextures) ~= "function" then return nil end
    for i = 1, own:GetNumMaskTextures() do
        local mask = own:GetMaskTexture(i)
        if type(mask) == "table" and mask ~= host.IconMask and mask:GetParent() == host and not mask:GetAtlas() then
            local file, cut, wide = mask:GetTexture(), mask:GetWidth(), own:GetWidth()
            if file and cut and wide and cut > 1 and wide > 1 then
                local low, _, _, _, high = own:GetTexCoord()
                -- a picture drawn smaller than its frame: the mask has the same empty edge about its shape
                local k = Art.ICON / (high - low > 1 and cut * F.SHAPE_PADDED or cut)
                return file, cut * k, wide * k, low, high
            end
        end
    end
    return nil
end
-- a flyout's icons cut as the bar button it opens from (a ring of the classic look keeps the classic frame)
function F.ShapeIcons(unit)
    local file, cut, wide, low, high
    if unit.look ~= "classic" then file, cut, wide, low, high = F.Cut(unit.host) end
    for _, frame in ipairs(unit.entries) do
        if not frame.skinned then Art.Shape(frame, file, cut, wide, low, high) end
    end
end
-- A skin rounds its buttons whenever it likes: a chosen icon whose button has other masks now is drawn again.
function F.Reshape()
    for i = 1, used do
        local unit = units[i]
        if unit.host and not InCombatLockdown() then F.ShapeIcons(unit) end
        local own = unit.host and unit.face:IsShown() and (unit.host.icon or unit.host.Icon)
        if type(own) == "table" and type(own.GetNumMaskTextures) == "function" then
            local count = own:GetNumMaskTextures()
            local changed = count ~= unit.maskCount
            for j = 1, #(unit.masks or {}) do
                local worn = false
                for k = 1, count do worn = worn or own:GetMaskTexture(k) == unit.masks[j] end
                changed = changed or not worn
            end
            if changed then Face(unit) end
        end
    end
end
-- Another addon may draw every flyout's icons in place of the addon's own frame for them: it is handed each icon
-- with its pieces, those made later too (F.SkinIcons). Handed nil, the icons are the addon's own again.
do
    local skin
    -- What is hung on an icon itself hangs on its spot instead: the spot is what moves in a fight (F.Nudge).
    F.Rehang = Art.Rehang
    local function Take(frame)
        if frame.skinned then return end
        Art.Shape(frame, nil)
        Art.EntryLook(frame, false)
        frame.own = frame.own or Art.Keep(frame)
        frame.icon:RemoveMaskTexture(frame.gameMask)
        frame.skinned = true
        xpcall(skin, geterrorhandler(), frame, Art.Pieces(frame))
        F.Rehang(frame)
    end
    local function Give(frame, unit)
        if not frame.skinned then return end
        frame.skinned = nil
        frame.classicLook = nil
        Art.EntryLook(frame, unit.look == "classic")
        Art.Give(frame, frame.own)
    end
    -- an icon just made
    function F.Skin(frame)
        if skin then Take(frame) end
    end
    function F.SkinIcons(take)
        if take ~= nil and type(take) ~= "function" then return end
        for f = 1, #units do
            for _, frame in ipairs(units[f].entries) do Give(frame, units[f]) end
        end
        skin = take
        for f = 1, #units do
            local unit = units[f]
            for _, frame in ipairs(unit.entries) do F.Skin(frame) end
            if not skin and unit.host and not InCombatLockdown() then F.ShapeIcons(unit) end
        end
    end
    FallensFlyoutsAPI = FallensFlyoutsAPI or {}
    -- For an addon that draws the icons: take(icon, pieces) for each one, and nil to give them back.
    function FallensFlyoutsAPI.SkinIcons(take) F.SkinIcons(take) end
    -- That addon drew an icon again of its own accord.
    function FallensFlyoutsAPI.Skinned(icon)
        if type(icon) == "table" and icon.skinned then F.Rehang(icon) end
    end
end
-- (for the dev driver: whether an icon of a kind and id is drawn as usable, on a texture of its own)
F.Dim = Dim

-- The flyout's name on its bar button, placed and lettered as the game writes a macro's name.
-- A name the game wrote there (the button's own macro) gives way while the flyout has one.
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

-- Bar button tooltip: "ability" (as ever), "name" (name only; none if unnamed) or "text".
-- "text" shows the player's own text under the name.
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
    -- One kept to a page of its button (Action Bar 1's, or a bar addon's that turns its own pages) has the ability put
    -- on that page's slot, whichever page is in view: put on the slot in view, it took the place of an ability of
    -- another page, the flyout's own left as it was.
    -- And nothing is put over a slot that holds another ability than the flyout's own:
    -- the picture chosen stays a picture (F.Settle).
    local slot
    local own = F.PageSlots(flyout)
    if own then
        slot = own[1]
    else
        local host = Bars.Named(flyout.host)
        -- (not by a button of the game's own bars that a bar addon took off its bar: the slot it says is another's)
        if host and F.Detached(flyout, host) then return false end
        slot = host and Bars.Slot(host)
    end
    if not slot then return false end
    if flyout.main and not Bars.HoldsAt(slot, flyout.main) then return false end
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

-- Lifting a flyout's bar button: the cursor gets the button's shown icon, not the held ability's.
-- Out of a fight only; set down, the button holds that icon under the same picture.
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

-- A buff, a form or a macro's spell changed: the pictures of the open flyout as the game's bar shows them now
-- (F.Shown): only the pictures, and only where one changed.
function F.Redraw(texture, entry)
    if not entry or (entry.kind ~= "spell" and entry.kind ~= "macro") then return end
    local picture = F.Shown(entry)
    if picture and texture:GetTexture() ~= picture then texture:SetTexture(picture) end
end
function F.IconPictures(unit)
    for _, frame in ipairs(unit.entries or {}) do F.Redraw(frame.icon, frame.entry) end
    local flyout = unit.flyout
    if unit.hub:IsShown() and flyout and not flyout.icon then F.Redraw(unit.hub.icon, flyout.main) end
end
function F.Pictures()
    F.Each(F.IconPictures)
    for f = 1, used do F.PressEnded(units[f]) end
end

-- A press that casts a spell that can be on, of its icon or handed on by the bar button, key or ring: whether it was on
-- as the press began, read before the click acts. What it did is told by what follows: a cast put it on (F.Sent);
-- its buff gone with no cast, it was ended.
function F.Press(unit, entry, down)
    local id = entry and entry.kind == "spell" and ns.Active.Wears(entry.id) and entry.id
    local press = unit.press
    if down or not (press and press.down and press.id == id) then
        press = id and { id = id, wore = ns.Active.On(id) } or nil
        unit.press = press
    end
    if press then press.down, press.at = down, GetTime() end
end
-- the same for the one used last, cast by the flyout's own buttons that its key, a click or a ring's release click
-- (Core/Order.lua); opening the flyout clicks neither
function F.PressLast(unit, down)
    if not root or (F.KeyCasts and F.KeyCasts(unit.flyout)) then return end
    local frame = _G[root:GetAttribute("last" .. unit.index) or ""]
    F.Press(unit, frame and frame.entry, down)
end
-- the one used last was put on, or ended, where it is that spell
function F.Did(unit, id, ended)
    local last = unit.flyout and unit.flyout.last
    if type(last) ~= "table" or last.kind ~= "spell" or last.id ~= id or last.ended == ended then return end
    last.ended = ended
    if F.ShowsLast(unit.flyout) then Face(unit) end
end
function F.PressEnded(unit)
    local press = unit.press
    if not (press and press.wore) or press.cast or GetTime() - press.at > 1.5 or ns.Active.On(press.id) then return end
    unit.press = nil
    F.Did(unit, press.id, true)
end
-- a cast of the player's was sent: it puts its spell on, and a buff it takes the place of was ended by no press
function F.Sent(id)
    for f = 1, used do
        local unit = units[f]
        if unit.press and ns.Active.Alike(id, unit.press.id) then unit.press.cast = true end
        F.Did(unit, id, nil)
    end
end

-- The spells changed: each spell icon's name is asked again (F.SpellWord): a rank's words that came late, a spell that
-- left the spellbook. Out of a fight (a secure button's attributes), else once it is over.
function F.Respell()
    if InCombatLockdown() then
        F.respell = true
        return
    end
    F.respell = nil
    for f = 1, used do
        for _, frame in ipairs(units[f].entries or {}) do
            if frame.entry and frame.entry.kind == "spell" and frame:GetAttribute("type") == "spell" then
                local word = F.SpellWord(frame:GetAttribute("spell"))
                if frame:GetAttribute("*spell*") ~= word then frame:SetAttribute("*spell*", word) end
            end
        end
    end
end

-- A flyout on screen and seen: not one shown in a fight for what may be carried over its plus while nothing is
-- (F.Peeked).
function F.Seen(unit) return unit.menu:IsShown() and not unit.veiled end
-- A flyout about to be shown by a key set to cast on a tap (F.TAP): open, but unseen and with nothing drawn, until the
-- secure code has counted the key down long enough (F.Unhushed). A tap shows nothing. How see-through a frame is,
-- addon code may set in a fight.
function F.Hushed(f)
    local unit = units[f]
    if not unit or unit.menu:IsShown() or F.peeked == f then return end
    unit.veiled, unit.hush = true, true
    unit.menu:SetAlpha(0)
end
-- into sight, drawn as one just opened
function F.Unhushed(f)
    local unit = units[f]
    if not (unit and unit.hush) then return end
    unit.veiled, unit.hush = nil, nil
    unit.menu:SetAlpha(1)
    if not unit.menu:IsShown() then return end
    xpcall(unit.Draw, geterrorhandler(), true)
    xpcall(F.ChoiceLook, geterrorhandler())
end
-- each flyout on screen: the open one, and those kept open beside it (F.Pin)
function F.Each(fn)
    for f = 1, used do
        if F.Seen(units[f]) then fn(units[f]) end
    end
end
function F.Showing()
    local out = {}
    F.Each(function(unit) out[#out + 1] = unit end)
    return out
end
-- Which of them are open, held by flyout across a layout, and by character across a login.
function F.Ups()
    for f = 1, root and used or 0 do
        local flyout = units[f].flyout
        if flyout then Run(flyout).up = root:GetAttribute("up" .. f) end
    end
end
function F.UpsKeep()
    F.Ups()
    local up, me = {}, P.Mine()
    for _, flyout in ipairs(list or {}) do
        if Run(flyout).up and type(flyout.uid) == "string" then up[flyout.uid] = true end
    end
    if me then me.up = next(up) ~= nil and up or nil end
end
function F.UpsBack()
    local me = P.Mine()
    local up = me and me.up
    for _, flyout in ipairs(type(up) == "table" and list or {}) do
        if up[flyout.uid or 0] then Run(flyout).up = true end
    end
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
    F.ChoiceLook()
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
-- An icon's drawing that far along its flyout from the icon itself (0: on it). The guarded button stays where it
-- is: in a fight the addon's own code may move only what it draws.
function F.Nudge(unit, frame, by)
    if (frame.nudged or 0) == by then return end
    frame.nudged = by
    if frame.skinned and by ~= 0 then F.Rehang(frame) end
    local side = Art.SIDES[unit.way]
    local x, y = side.x * by, side.y * by
    frame.spot:ClearAllPoints()
    frame.spot:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
    frame.spot:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", x, y)
end
-- icon i in its place: along the strip, or on its spot around the button
function F.Seat(unit, frame, i)
    if not unit.radial then return F.Put(unit, frame, F.Slot(i)) end
    frame:ClearAllPoints()
    if unit.circle then
        frame:SetPoint("CENTER", unit.menu, "CENTER", F.CircleSpot(i, #unit.flyout.entries, unit.reach, unit.axis))
        return
    end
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

-- The flyout sits in its bar's strata, over the buttons and their key texts (500 levels up).
-- The top level is read once per pass (F.tops), not per flyout.
local OVER_BARS = 20
-- The bar's strata: its button's, or higher where what holds the button stands higher.
-- The gamepad bar keeps its top-row buttons in LOW and itself, with its trigger buttons, in MEDIUM.
F.STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7,
    TOOLTIP = 8 }
function F.BarStrata(host)
    local strata = host:GetFrameStrata()
    -- frames that are not ours are asked through a plain frame's own calls
    pcall(function()
        local up = UIParent.GetParent(host)
        while up and up ~= UIParent do
            local its = UIParent.GetFrameStrata(up)
            if (F.STRATA[its] or 0) > (F.STRATA[strata] or 0) then strata = its end
            up = UIParent.GetParent(up)
        end
    end)
    return strata
end
local function Layer(unit)
    local host, menu = unit.host, unit.menu
    if not (host and menu) or InCombatLockdown() then return end
    local strata = F.BarStrata(host)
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
    local level = math.max(top, host:GetFrameLevel()) + OVER_BARS
    menu:SetFrameStrata(strata)
    menu:SetFrameLevel(level)
    -- (kept for the secure code, which lifts a flyout shown in a fight over bars the game has lifted: F.PEEK)
    root:SetAttribute("mstrata" .. unit.index, strata)
    root:SetAttribute("mlevel" .. unit.index, level)
    root:SetAttribute("rose" .. unit.index, nil)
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
    -- The twelve places on a strip are fixed relative to the menu for each direction. A combat move
    -- changes which button occupies a place, so always restore that mapping, even on the same strip.
    if unit.radial or unit.stripWay ~= unit.way then
        local point, _, to, x, y = frame:GetPoint(1)
        root:SetAttribute("sp" .. at, point)
        root:SetAttribute("srp" .. at, to or point)
        root:SetAttribute("sx" .. at, x or 0)
        root:SetAttribute("sy" .. at, y or 0)
    end
    root:SetAttribute("at" .. at, frame:GetName())
    frame:SetAttribute("ffspot", i)
end

local function Lay(unit)
    local flyout, host = unit.flyout, unit.host
    -- Read the bar and its neighbors once. Keep the actual location even when loading a saved direction.
    local way, hostX, hostY, width, scale, runs = F.SpotOf(unit)
    unit.spotWay, unit.spotX, unit.spotY, unit.spotWide, unit.spotScale = way, hostX, hostY, width, scale
    unit.placed = Bars.PlaceText(way, hostX, hostY, width, scale)
    -- At login the bars are not placed yet, and a login in a fight cannot
    -- be laid again: the way and scale last used on this button stand in.
    local last = not ready and Laid()[flyout.host]
    if last and Art.SIDES[last.way] then
        way, runs, scale = ns.Ways.For(host) or last.way, "as last laid", last.scale or scale
    end
    local sideName, runName, centered = F.Shape(flyout, way)
    -- (nested in an icon: straight out from the side of it that is its own)
    if unit.parent then sideName, runName, centered = way, way, false end
    local side, along, count = Art.SIDES[sideName], Art.SIDES[runName], #flyout.entries
    -- the strip stands or lies by the way its icons run; the grip and arrow go by the button's side
    local upright, edge = along.x == 0, side.x == 0
    local long = Art.FIRST + count * Art.ICON + (count - 1) * Art.NEXT + Art.PAD
    local opener, menu = unit.opener, unit.menu
    unit.way, unit.side, unit.barWay, unit.runs, unit.mid = runName, sideName, way, runs, centered
    -- On a bar of gamepad mode, with no shape of the player's own: around the button, as the pad's
    -- buttons lie around its middle.
    unit.radial = flyout.side == nil and Bars.Pad(host) and F.Around()
    -- Off the bars of gamepad mode a flyout of the radial style is a ring (F.Style): one around its button in all else
    -- (no turn, nothing moved in a fight), where its icons stand and what it is pinned to aside. The bars of gamepad
    -- mode go by "Open around the button in gamepad mode" alone.
    unit.circle, unit.pad = nil, Bars.Pad(host) and true or nil
    if not unit.pad and not unit.parent and F.Style(flyout) ~= "standard" then
        unit.radial, unit.circle = true, F.Style(flyout)
    end
    -- the button's child: shows and hides with its bar
    opener:SetParent(host)
    opener:SetScale(Bars.Size(host))
    unit.grown = 1
    opener:SetFrameStrata(host:GetFrameStrata())
    opener:SetFrameLevel(host:GetFrameLevel() + GRIP_OVER)
    opener:ClearAllPoints()
    opener:SetSize(edge and GRIP_W or GRIP_H, edge and GRIP_H or GRIP_W)
    opener:SetPoint("CENTER", host, side.to, side.x * GRIP_OUT, side.y * GRIP_OUT)
    -- In a fight only the arrow takes an add drop: its hit rect reaches out to the plus.
    -- A click there opens the flyout, as on the arrow.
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
    F.Marks(unit, host)
    opener:Show()
    -- (a nested one's arrow only marks its icon: the icon's own click opens it)
    opener:EnableMouse(not unit.parent)
    -- the bar's scale times the size picked for it (1 is the game's own): its own, else the one for every flyout
    -- (a nested one is the size of the flyout it is in)
    menu:SetScale(unit.parent and scale or scale * F.Size(flyout))
    -- (the gesture's frame in the ring's measure: its reach and dead zone are the ring's, F.AIM)
    if unit.aimer then unit.aimer:SetScale(menu:GetScale()) end
    Layer(unit)
    if unit.parent then
        menu:SetFrameStrata(unit.parent.menu:GetFrameStrata())
        menu:SetFrameLevel(unit.parent.menu:GetFrameLevel() + F.NEST_OVER)
    end
    menu:ClearAllPoints()
    -- (only a radial flyout at the mouse can be opened partly off the screen)
    menu:SetClampedToScreen(unit.circle == "mouse")
    unit.look = nil
    if unit.radial then
        -- its look (F.Ring); none with the flyout's background off
        unit.look = F.Back(flyout) and F.Ring(flyout) or "none"
        local plate
        if unit.circle then
            -- a ring of its icons, as wide as they need, around its button or at the middle of the screen (at the
            -- mouse it is moved there as it opens, F.SHOW)
            unit.reach, unit.axis = F.CircleReach(flyout, #flyout.entries)
            unit.spots = nil
            plate = F.CirclePlate(#flyout.entries, unit.reach, unit.axis)
            -- (as wide as its plate: kept on the screen whole where it opens at the mouse)
            local span = 2 * plate
            menu:SetPoint("CENTER", unit.circle == "center" and UIParent or host, "CENTER")
            menu:SetSize(span, span)
        else
            -- the first ring a step off the button, in the menu's own measure; the frame holds two rings,
            -- and a third when icons stand on it
            unit.reach = F.RingReach(flyout)
            unit.spots = Spots(flyout.entries)
            local rings = math.max(2, F.Rings(TopSpot(flyout.entries)))
            local span = 2 * (unit.reach + (rings - 1) * (Art.ICON + RING_GAP) + Art.ICON / 2)
            menu:SetPoint("CENTER", host, "CENTER")
            menu:SetSize(span, span)
            plate = F.PlateReach(TopSpot(flyout.entries), unit.reach)
        end
        Art.HideStrip(unit.strip)
        -- the plate in its look, where it has one, and the button's icon at its middle, as large as the button: over
        -- a plate that would else hide the button, and at the middle of a ring away from its button
        -- (a ring in a circle: in the gamepad look, a wheel of as many sections as it has icons, its spokes from the
        -- button's icon at its middle)
        unit.plate.bare = not F.RingRim(flyout) or nil
        Art.LayDisc(unit.plate, menu, unit.look ~= "none" and plate or nil, unit.look, unit.reach,
            unit.circle and #flyout.entries or nil, unit.circle and F.HubReach(flyout) or nil)
        -- the center icon of a ring of its style as set (F.Hub); a gamepad bar's dial keeps the button's size
        local hub = unit.circle and F.Hub(flyout) or "button"
        local away = unit.circle ~= nil and unit.circle ~= "button"
        unit.hub:SetShown(hub ~= "hidden" and (unit.plate.radius ~= nil or away))
        unit.hub:SetScale(hub == "icons" and 1 or Art.BUTTON / F.Size(flyout) / Art.ICON)
        unit.hub.icon:SetTexture(flyout.icon or (flyout.main and F.Shown(flyout.main)) or nil)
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

    F.Words(unit)
    for i, frame in ipairs(unit.entries) do
        local entry = flyout.entries[i]
        frame.entry, frame.flyout = entry, flyout
        -- (one lifted off in a fight was left in view, unseen: LIFT)
        if frame:GetAttribute("ffoff") then
            frame:SetAlpha(1)
            frame:SetAttribute("ffoff", nil)
        end
        F.Seat(unit, frame, i)
        -- (the classic ring look gives its icons the classic bar's own frame)
        if not frame.skinned then Art.EntryLook(frame, unit.look == "classic") end
        Spotted(unit, frame, i)
        -- Spare buttons have their places and lettering ready for a drop in combat. Clear a previous cast
        -- even after a combat move left the slot empty, but leave an already empty button alone.
        if entry or frame:GetAttribute("type") or frame:GetAttribute("ffmark") then
            local how, attribute, casts
            if entry then how, attribute, casts = F.Casting(entry, flyout) end
            frame:SetAttribute("type", how)
            frame:SetAttribute("spell", nil)
            frame:SetAttribute("*spell*", nil)
            frame:SetAttribute("item", nil)
            frame:SetAttribute("macro", nil)
            frame:SetAttribute("toy", nil)
            frame:SetAttribute("macrotext", nil)
            frame:SetAttribute("outfit-index", nil)
            frame:SetAttribute("action", nil)
            frame:SetAttribute("marker", nil)
            if entry then
                frame:SetAttribute(attribute, casts)
                if attribute == "spell" then frame:SetAttribute("*spell*", F.SpellWord(casts)) end
                frame.icon:SetTexture(F.Shown(entry))
            end
            -- (an item whose press makes it, for F.Remade)
            frame.makes = entry ~= nil and entry.kind == "item" and how == "macro" or nil
            local help, harm = Leaning(entry)
            frame:SetAttribute("fhelp", help)
            frame:SetAttribute("fharm", harm)
            -- its name in what the flyout holds, for the secure code (a macro by its place in the list)
            local marked = entry and entry.id
            if entry and entry.kind == "macro" then marked = Macros.Find(entry) end
            frame:SetAttribute("ffmark", marked and (entry.kind .. ":" .. tostring(marked)) or nil)
        end
        frame:SetShown(entry ~= nil)
        -- Its reach takes in half the space to its neighbor at each end, so that what is let go between two icons
        -- lands on one of them (the secure code tells the side, F.WHERE). The game's own flyout takes the mouse
        -- over its whole strip (SpellFlyout.xml), where ours lets it through between its icons. Around a button,
        -- the icon alone.
        local half = unit.radial and 0 or Art.NEXT / 2
        local across, up = upright and 0 or -half, upright and -half or 0
        frame:SetHitRectInsets(across, across, up, up)
    end
    F.ShapeIcons(unit)
    unit.stripWay = not unit.radial and unit.way or nil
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
    if ready and flyout.host then Laid()[flyout.host] = { way = way, scale = scale } end
    Hung(unit)
    -- one that fills itself, or stands around its button, has no icon moved in a fight
    local still
    -- (nor one nested in an icon)
    if unit.radial or flyout.auto or unit.parent then still = true end
    root:SetAttribute("still" .. unit.index, still)
    -- a radial flyout at the mouse is moved there as it opens; one at the middle of the screen gives the mouse this
    -- many times as long to come to it from its button (F.BEAT)
    root:SetAttribute("atmouse" .. unit.index, unit.circle == "mouse" or nil)
    root:SetAttribute("far" .. unit.index, unit.circle == "center" and F.HOVER_FAR or nil)
    -- Ring gesture (F.AIM): a ring's count of places, how far the mouse goes before it points, and its icons by place
    local aim = unit.circle ~= nil
    root:SetAttribute("aim" .. unit.index, aim or nil)
    root:SetAttribute("aimcount" .. unit.index, aim and #flyout.entries or nil)
    root:SetAttribute("aimdead" .. unit.index, aim and unit.reach * F.AIM_DEAD or nil)
    -- each icon's side of the ring's middle, across and up (-1, 0 level or in line, 1), for the quarter it is picked in
    for i = 1, aim and #flyout.entries or 0 do
        local x, y = F.CircleSpot(i, #flyout.entries, unit.reach, unit.axis)
        local function Side(v) return (v > 0.5 and 1) or (v < -0.5 and -1) or 0 end
        root:SetAttribute("aimsx" .. unit.index .. "_" .. i, Side(x))
        root:SetAttribute("aimsy" .. unit.index .. "_" .. i, Side(y))
    end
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
    -- (nor one nested in an icon: the icon's click or key opens it)
    if not unit.host or unit.parent then return keys end
    for _, key in ipairs(Bars.Keys(unit.host)) do
        if not hold[key] then keys[#keys + 1] = key end
    end
    return keys
end

-- A key with Ctrl, Alt or Shift held too, as the game names it; nil where it has that one already
function F.WithMod(key, mod)
    local had, plain = key:match("^(.*%-)(.+)$")
    if not had then had, plain = "", key end
    mod = mod:upper()
    if had:find(mod, 1, true) or had:find("META", 1, true) then return nil end
    local out = ""
    for _, one in ipairs({ "ALT", "CTRL", "SHIFT" }) do
        if one == mod or had:find(one, 1, true) then out = out .. one .. "-" end
    end
    return out .. plain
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
            F.Catcher(button, name)
            -- a bar addon's button that turns its own pages: its turns followed (F.SPAGE), its slot known from page
            -- to page for a flyout dropped on it in a fight
            F.SelfPageWrap(name)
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
    -- (the spares too: one made into a flyout in a fight has its icons' keys ready, F.CREATE)
    for f = 1, used + F.spared do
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
        local bound, pinned = F.Bind(unit.flyout), F.Pinned(unit)
        -- (one kept open beside others: neither)
        local function Of(pick) return pinned and {} or bound and { pick.key, pick.pad } or { pick.pad } end
        for i, pick in ipairs(unit.picks) do
            for _, key in ipairs(Of(pick)) do
                List(key, i)
                plain[key] = true
            end
        end
        unit.keys = OpenKeys(unit)
        -- Asleep on a page of its button out of view, it has no key of its own now. The secure code that wakes it
        -- gives it its button's keys (HOME reads them; F.SPAGE wakes one on a bar addon's button whose page in view
        -- may hold nothing, and so is no bar button to Reach), and its picks are listed under their modifiers here
        -- as for one awake.
        local wake = unit.asleep and unit.home and OpenKeys({ host = unit.home }) or nil
        if wake then
            local home = unit.home:GetName()
            for i, key in ipairs(wake) do root:SetAttribute("bkey-" .. home .. "_" .. i, key) end
            root:SetAttribute("bkeys-" .. home, #wake)
        end
        -- how many, so that keys given to its button later are seen (Rekey)
        unit.wakeKeys = wake and #wake or nil
        -- An opener key with a modifier: while the modifier is held, a plain pick key arrives
        -- under it, so the picks are bound under it too. That goes for the opener's own key:
        -- pressed again with the flyout open it picks its spot, as a plain key does (a shoulder
        -- and D-pad down opens, the same again picks the spot D-pad down stands for).
        for _, key in ipairs(wake or unit.keys) do
            local mod = key:match("^(.*%-).")
            if mod then mods[mod] = true end
        end
        -- its keys with Ctrl, Alt or Shift held, each set to do something of its own (F.KeyMod)
        local modded, kinds = {}, 0
        for _, mod in ipairs(F.MODS) do
            local does = F.KeyMod(unit.flyout, mod)
            if does ~= "same" then
                kinds = kinds + 1
                root:SetAttribute("kmod" .. f .. "_" .. kinds, mod:upper())
                -- (in turn: what its button shows is the next of them, so the same cast)
                local cast = does == "cast" or does == "turn" or does == "random"
                -- (one of its icons at random: its caster clicked by that name, ANY_PICK)
                local any = does == "random" and "ffany" or nil
                -- its window, or nothing: its arrow clicked by that name (OPENER_WRAP)
                local named = (does == "win" or does == "none") and does or nil
                root:SetAttribute("kmodcast" .. f .. "_" .. kinds, cast or nil)
                root:SetAttribute("kmodtap" .. f .. "_" .. kinds, does == "tap" or nil)
                root:SetAttribute("kmodcbtn" .. f .. "_" .. kinds, any)
                root:SetAttribute("kmodbtn" .. f .. "_" .. kinds, named)
                for _, key in ipairs(wake or unit.keys) do
                    local with = F.WithMod(key, mod)
                    if with then
                        modded[#modded + 1] = { key = with, cast = cast, named = named, any = any, tap = does == "tap" }
                        if does == "open" or does == "tap" then mods[with:match("^(.*%-).")] = true end
                    end
                end
            end
        end
        root:SetAttribute("kmods" .. f, kinds)
        for mod in pairs(mods) do
            for i, pick in ipairs(unit.picks) do
                for _, base in ipairs(Of(pick)) do
                    local under = mod .. base
                    if not base:find("-", 1, true) and not plain[under] then
                        List(under, i)
                        plain[under] = true
                    end
                end
            end
        end
        -- Pad modifiers (GamePadEmulateShift, Ctrl, Alt: ConsolePort's L2 or R2) held while open:
        -- an icon's pad button arrives with the modifier and is still bound to that icon.
        local padMods = F.PadMods()
        for _, mod in ipairs(padMods) do
            for i, pick in ipairs(unit.picks) do
                local under = not pinned and pick.pad and mod .. pick.pad
                if under and not pick.pad:find("-", 1, true) and not plain[under] then
                    List(under, i)
                    plain[under] = true
                end
            end
        end
        for j, mod in ipairs(padMods) do root:SetAttribute("pmod" .. f .. "_" .. j, mod) end
        root:SetAttribute("pmods" .. f, #padMods)
        -- For the secure code, which writes the pick keys afresh when an icon is taken off, put back or
        -- added in a fight: each spot's key and pad button (those it has when its icon has none of its
        -- own), each icon's own, and the modifiers of the flyout's own keys.
        unit.defaults = Defaults(unit)
        root:SetAttribute("turned" .. f, F.FarFirst(unit) or nil)
        for i = 1, MAX do
            local d = unit.defaults[i] or {}
            root:SetAttribute("xkey" .. f .. "_" .. i, bound and d.key or nil)
            root:SetAttribute("xpad" .. f .. "_" .. i, not pinned and d.pad or nil)
        end
        for i, frame in ipairs(unit.entries) do
            local entry, pick = frame.entry, unit.picks[i]
            local key, pad
            if bound and entry and pick and entry.key ~= nil and entry.key == pick.key then key = pick.key end
            if entry and pick and not pinned and entry.pad ~= nil and entry.pad == pick.pad then pad = pick.pad end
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
            local how = root:GetAttribute("kbtn" .. f) or (plain[key] and ("own" .. i) or "LeftButton")
            -- (set to cast on a tap: by names of their own, its key's press told from a click on its arrow)
            if root:GetAttribute("keytap" .. f) then how = (plain[key] and "fo" or "fk") .. i end
            root:SetAttribute("okey" .. f .. "_" .. i, key)
            root:SetAttribute("obtn" .. f .. "_" .. i, how)
            -- a flyout whose key casts its icons in turn: the button that casts them (Core/Order.lua), as BIND has it
            local caster = root:GetAttribute("caster" .. f)
            SetOverrideBindingClick(root, true, key, caster or (OPENER .. f),
                caster and (root:GetAttribute("cbtn" .. f) or "LeftButton") or how)
        end
        for i, one in ipairs(modded) do
            root:SetAttribute("mokey" .. f .. "_" .. i, one.key)
            root:SetAttribute("mocast" .. f .. "_" .. i, one.cast or nil)
            root:SetAttribute("mocbtn" .. f .. "_" .. i, one.any)
            root:SetAttribute("mobtn" .. f .. "_" .. i, one.named or ((one.tap and "fm" or "mod") .. i))
        end
        root:SetAttribute("mokeys" .. f, #modded)
        root:SetAttribute("pkeys" .. f, listed)
        root:SetAttribute("okeys" .. f, #unit.keys)
        Labels(unit)
    end
    -- those keys, but none that is some flyout's own (BIND has the same order)
    local owned = {}
    for f = 1, used do
        for _, key in ipairs(units[f].keys) do owned[key] = true end
    end
    for f = 1, used do
        for i = 1, #units[f].keys > 0 and root:GetAttribute("mokeys" .. f) or 0 do
            local at = f .. "_" .. i
            local key = root:GetAttribute("mokey" .. at)
            local caster = root:GetAttribute("mocast" .. at) and root:GetAttribute("mcaster" .. f)
            if not owned[key] then
                SetOverrideBindingClick(root, true, key, caster or (OPENER .. f),
                    caster and (root:GetAttribute("mocbtn" .. at) or "LeftButton") or root:GetAttribute("mobtn" .. at))
            end
        end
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
        local unit = units[f]
        if #OpenKeys(unit) ~= #unit.keys then grown = true end
        -- Asleep: a change in its button's key count since it was laid (given at wake) means re-lay.
        if unit.asleep and unit.home and #OpenKeys({ host = unit.home }) ~= (unit.wakeKeys or 0) then grown = true end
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
local function Lacks(entry, flyout)
    if entry.kind ~= "item" or not C_Item.GetItemCount then return false end
    if Bars.OwnToy(entry.id) then return false end
    -- (one whose icon makes it is never lacking)
    if F.Conjures(flyout) and Bars.Maker(entry.id) then return false end
    local count = C_Item.GetItemCount(entry.id)
    if Hidden(count) or type(count) ~= "number" then return false end
    return count == 0
end

F.Lacks = Lacks
-- what a flyout shows of its whole when it leaves out what the player lacks
function F.Held(flyout)
    local out = {}
    -- (an icon that holds a flyout of its own stays, whatever is left of its first one)
    local nests = F.Nests()
    -- (items of none and spells not learned, each where its setting is on)
    local items, spells = F.Hiding(flyout), F.HidingSpells(flyout)
    for _, entry in ipairs(Full(flyout)) do
        local away = (items and Lacks(entry, flyout)) or (spells and entry.kind == "spell" and F.Unlearned(entry.id))
        if (nests and entry.nest) or not away then out[#out + 1] = entry end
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
-- A flyout made in a fight (F.CREATE). Nothing can be laid out in one, so it is all there beforehand:
-- F.Spares: spare flyouts, laid out at each laying out as a new flyout would be on a bar button, for each way the
--   bars' flyouts open, asleep on no button, past the flyouts in use (F.spared of them). The secure code hangs one on
--   the button a flyout is made on.
-- F.Catcher: on each bar button, a frame of the game's guarded kind where the plus stands on one with no flyout
--   (UI/Drop.lua), in use through a fight alone (F.CatchArm, F.CatchRest). It takes what is let go on it and
--   nothing else: a click goes through it to what is under it, and the mouse's movement is not its own.
-- F.Created: the addon's side, as F.Added is of an add.
-- F.makes: on (F.SetMakes).
F.spared, F.spareLeft, F.catchers, F.makes = 0, {}, {}, true
do
    local DEPTH, LEVEL = 2, 9000
    local WAYS = { "UP", "DOWN", "LEFT", "RIGHT" }
    F.SPARE_DEPTH = DEPTH
    -- whether this client can have a frame take a drop and hand clicks on
    local function Can()
        return type(UIParent.SetPropagateMouseClicks) == "function"
            and type(UIParent.SetMouseMotionEnabled) == "function"
    end

    function F.Spares(from)
        for _, way in ipairs(WAYS) do root:SetAttribute("spares-" .. way, nil) end
        F.spared, F.spareLeft = 0, {}
        if not (F.makes and ready) or F.Style() ~= "standard" or not Can() then return 0 end
        -- the ways flyouts open on the bars in view, read off one button of each bar, and a button to lay the
        -- spares out on
        local ways, ref, bars = {}, nil, {}
        for _, button in ipairs(Bars.Known() or {}) do
            local name = button:GetName()
            local bar = name and name:gsub("%d+$", "")
            if bar and not bars[bar] and button:IsVisible() and not Bars.Pad(button) then
                bars[bar] = true
                ref = ref or button
                local way = Bars.Way(button)
                if Art.SIDES[way] then ways[way] = true end
            end
        end
        if not ref then return 0 end
        local n = 0
        for _, way in ipairs(WAYS) do
            if ways[way] then
                for i = 1, DEPTH do
                    n = n + 1
                    local f = from + n
                    local unit = Unit(f)
                    -- as a flyout just made: no word of its own on anything, opening that way
                    unit.flyout = { host = "", entries = {}, side = way }
                    unit.host, unit.asleep, unit.home, unit.spare = ref, nil, nil, way
                    Lay(unit)
                    Laid()[""] = nil
                    -- asleep, on no button
                    unit.opener:SetParent(UIParent)
                    unit.opener:Hide()
                    unit.asleep, unit.host, unit.keys = true, nil, {}
                    Face(unit)
                    unit.face:SetParent(unit.opener)
                    Named(unit)
                    unit.label:SetParent(unit.opener)
                    if unit.wheel then unit.wheel:Hide() end
                    for _, key in ipairs({ "hostof", "lead", "led", "pslot", "plead", "pkind", "last", "pin",
                        "born" }) do
                        root:SetAttribute(key .. f, nil)
                    end
                    root:SetAttribute("spare-" .. way .. "_" .. i, f)
                end
                root:SetAttribute("spares-" .. way, DEPTH)
                F.spareLeft[way] = DEPTH
            end
        end
        F.spared = n
        return n
    end

    function F.Catcher(button, name)
        local all = F.catchers
        if not F.makes then return nil end
        if all[name] ~= nil or InCombatLockdown() or not root then return all[name] end
        all[name] = false
        if not Can() or Bars.Pad(button) then return false end
        local made, frame = pcall(CreateFrame, "Frame", nil, button, "SecureFrameTemplate")
        if not made or not frame then return false end
        frame:Hide()
        local hit = ns.Drop and ns.Drop.BADGE_HIT or 22
        frame:SetSize(hit, hit)
        frame:EnableMouse(true)
        frame:SetMouseMotionEnabled(false)
        frame:SetPropagateMouseClicks(true)
        if not pcall(root.WrapScript, root, frame, "OnReceiveDrag", F.CREATE) then return false end
        frame.button = button
        all[name] = frame
        return frame
    end

    -- As a fight begins, the last moment it can be done: each stands where the plus of its button would, in the
    -- button's measure, told the way a flyout made there opens.
    function F.CatchArm()
        if InCombatLockdown() then return end
        local known = Bars.Known() or {}
        local out = ns.Drop and ns.Drop.BADGE_OUT or 4
        local size = F.Size()
        for _, button in ipairs(known) do
            local name = button:GetName()
            local frame = name and F.catchers[name]
            if frame then
                local way = F.makes and F.spared > 0 and button:IsVisible() and not Bars.Twin(button, known)
                    and Bars.Way(button)
                local side = way and F.spareLeft[way] and Art.SIDES[way]
                if side then
                    local grown, scale = Bars.Size(button), Bars.Scale(button)
                    frame:SetScale(grown)
                    frame:ClearAllPoints()
                    frame:SetPoint("CENTER", button, side.to, side.x * out, side.y * out)
                    frame:SetFrameLevel(LEVEL)
                    frame:SetAttribute("ffway", way)
                    frame:SetAttribute("ffgscale", grown)
                    frame:SetAttribute("ffmscale", scale * size)
                    -- not where the button's ability leads a flyout that fills itself (F.Stack refuses there)
                    local action = Bars.Action(button)
                    local kept = action and F.OnSlot(action, Bars.Slot(button))
                    local armed = true
                    if kept and kept.auto then armed = nil end
                    frame:SetAttribute("ffarmed", armed)
                    frame:Show()
                    frame.armed, frame.way, frame.scale = true, way, scale
                else
                    frame:Hide()
                    frame.armed = nil
                end
            end
        end
    end
    function F.CatchRest()
        if InCombatLockdown() then return end
        for _, frame in pairs(F.catchers) do
            if frame then
                frame:Hide()
                frame.armed = nil
            end
        end
    end

    -- In a fight: the bar buttons with no flyout that one can be made on now, each with where its plus stands
    -- (read as the fight began: a bar's measure may be kept from addon code in one).
    function F.Makeable()
        local out = {}
        if F.Locked() then return out end
        for name, frame in pairs(F.catchers) do
            if frame and frame.armed and (F.spareLeft[frame.way] or 0) > 0 and not F.At(name) then
                local button = frame.button
                local read, action = pcall(Bars.Action, button)
                local leads = read and action
                    and (action.kind == "spell" or action.kind == "item" or action.kind == "macro")
                if leads and button:IsVisible() and frame:GetAttribute("ffarmed") then
                    out[#out + 1] = { button = button, name = name, way = frame.way, scale = frame.scale }
                end
            end
        end
        return out
    end

    -- The secure code made a flyout on a bar button in a fight, on a spare's frames (F.CREATE): it is saved, and
    -- drawn, which addon code may still do then. Its first icon is the button's own ability; what was let go
    -- follows at once (F.Added). All of it is laid afresh when the fight is over.
    function F.Created(f, name, kind, id)
        local unit, host = units[f], Bars.Named(name)
        if not (unit and unit.spare and host and list) then return end
        local main = { kind = kind, id = id }
        if kind == "macro" then main = Macros.Entry(id) or { kind = kind, id = (GetMacroInfo(id)) } end
        -- as F.Stack: one kept for this ability on this slot that shows nothing is made anew, its own ability first
        local flyout = F.OnSlot(main, Bars.Slot(host))
        if flyout and (flyout.auto or F.Sleeps(flyout) or Run(flyout).unit) then flyout = nil end
        if flyout then
            if F.Bare(flyout) then
                F.LeadIn(flyout)
                if flyout.all then flyout.entries = { flyout.all[1] } end
            end
        else
            flyout = { host = name, main = main, entries = { Copy(main) }, cross = true, dpadFirst = true }
            list[#list + 1] = flyout
        end
        flyout.host, flyout.slot = name, F.SlotOn(host)
        local state = Run(flyout)
        state.lost, state.unit = nil, unit
        -- the spares before it are frames in no use for the rest of the fight
        for i = used + 1, f - 1 do
            if units[i].spare then units[i].flyout, units[i].picks = nil, nil end
        end
        if f > used then used = f end
        local way = unit.spare
        F.spareLeft[way] = math.max(0, (F.spareLeft[way] or 1) - 1)
        unit.flyout, unit.host, unit.home, unit.asleep, unit.spare = flyout, host, host, nil, nil
        hosted[name] = true
        unit.keys = OpenKeys(unit)
        for i, frame in ipairs(unit.entries) do
            frame.flyout, frame.entry, frame.entryIndex = flyout, flyout.entries[i], i
        end
        local first = unit.entries[1]
        if first and first.entry then first.icon:SetTexture(F.Shown(first.entry)) end
        -- its marks on the button: drawings, which follow in a fight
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
        F.Marks(unit, host)
        Face(unit)
        Named(unit)
        Repick(unit)
        pending = true
        Labels(unit)
        State(unit)
        ns.Log(("in a fight a flyout was made on %s, of %s"):format(name, Name(main)))
        Tell("made", unit)
    end
    -- on or off, laid out for it at once
    function F.SetMakes(on)
        if InCombatLockdown() then return false, TEXT.fight end
        F.makes = on == true
        if not F.makes then F.CatchRest() end
        F.Apply()
        return true
    end

    -- The frame laid over a flyout shown in a fight for what may be carried (F.PEEK): it takes what is let go on the
    -- strip, and lets a click and the mouse's movement through. Made once, out of a fight.
    function F.Sheet()
        if F.sheet ~= nil or InCombatLockdown() or not root then return F.sheet or nil end
        F.sheet = false
        if not Can() then return nil end
        local made, frame = pcall(CreateFrame, "Frame", "FallensFlyoutsSheet", UIParent, "SecureFrameTemplate")
        if not made or not frame then return nil end
        frame:Hide()
        frame:EnableMouse(true)
        frame:SetMouseMotionEnabled(false)
        frame:SetPropagateMouseClicks(true)
        if not pcall(root.WrapScript, root, frame, "OnReceiveDrag", F.SHEET) then return nil end
        root:SetFrameRef("sheet", frame)
        F.sheet = frame
        return frame
    end
    -- something a flyout takes is on the cursor
    local function Carries()
        local kind = GetCursorInfo()
        return kind == "spell" or kind == "item" or kind == "macro" or (kind ~= nil and Bars.Kinds[kind] ~= nil)
    end
    F.gaps = {}
    -- A CLICK KEPT FROM A FLYOUT IN A FIGHT. At a click the secure code is told nothing of the cursor: with
    -- something carried it casts the icon clicked, and the game then drops what was carried. So while something is
    -- carried with no mouse button held (it would be set down by a click, not let go by a drag), a frame of the
    -- addon's lies over each flyout that is seen and takes the click, with a word on how it goes in. Not over the
    -- one flyout whose swap, or whose icon dragged off, left that very thing on the cursor: the secure code knows of
    -- that and sets it down itself (F.CLICK_DROP). Over that one it lies while the cursor no longer holds what the
    -- secure code thinks it does, so that no click is taken for a setting down of what is not there. Over a flyout
    -- shown for what is carried (F.PEEK) it lies under the frame that takes what is let go, a mouse button held or not.
    local function CursorKind()
        local kind = GetCursorInfo()
        if kind == "spell" or kind == "item" or kind == "macro" then return kind end
        return kind ~= nil and "other" or nil
    end
    local function Guard(unit, on, says)
        local guard = unit.guard
        if not on then
            if guard and guard:IsShown() then guard:Hide() end
            return
        end
        if not guard then
            guard = CreateFrame("Frame", nil, UIParent)
            guard:Hide()
            guard:EnableMouse(true)
            guard:SetScript("OnMouseUp", function(self)
                if self.says then ns.Warn(TEXT.dragIn) end
                Tell("kept", unit, self.says)
            end)
            unit.guard = guard
        end
        guard.says = says
        -- (where the strip stands now: the secure code lifts it over the game's bars and puts it back, F.RISE)
        local strata, level = unit.menu:GetFrameStrata(), unit.menu:GetFrameLevel() + 30
        if guard.strata ~= strata or guard.level ~= level or not guard:IsShown() then
            guard.strata, guard.level = strata, level
            guard:SetFrameStrata(strata)
            guard:SetFrameLevel(level)
            guard:ClearAllPoints()
            guard:SetAllPoints(unit.menu)
            guard:Show()
        end
    end
    -- Run at each change of the cursor, at each word of the secure code on what it knows or shows, and at each
    -- frame while something is carried in a fight (UI/Move.lua: a mouse button pressed or let go tells nothing).
    function F.ClickGuard()
        local fight = InCombatLockdown()
        local kind = fight and CursorKind() or nil
        local down = IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")
        for f = 1, #units do
            local unit = units[f]
            local on = false
            if fight and unit.flyout and not unit.radial and F.Seen(unit) then
                if F.carried == f then
                    -- (not while a drag is on: its letting go tells the secure code what is carried)
                    on = kind ~= F.carriedKind and not (kind ~= nil and down)
                elseif kind then
                    on = F.peeked == f or not down
                end
            end
            Guard(unit, on, kind ~= nil)
        end
    end
    -- The secure code knows what is on the cursor (`mark`), of flyout `f` (0: no longer).
    function F.Carried(f, mark)
        F.carried = f ~= 0 and f or nil
        F.carriedKind = F.carried and type(mark) == "string" and mark:match("^(%a+):") or nil
        F.ClickGuard()
        Tell("carried", F.carried and units[F.carried] or nil, mark)
    end
    -- A click set down what the secure code knew to be carried (F.CLICK_DROP): the cursor is emptied, and given the
    -- icon that gave way (`swapped`), as the game does both at a drop. Addon code may, in a fight.
    function F.ClickSet(swapped)
        ClearCursor()
        if swapped and F.gone then Pickup(F.gone) end
        F.gone = nil
        Tell("clickset", swapped == true)
    end
    -- The secure code showed flyout `f` for what may be carried over its plus, before the strip is shown (0: it put
    -- that one away, after the strip is hidden). Seen only while something is carried: how see-through a frame is,
    -- addon code may set in a fight.
    function F.Peeked(f)
        local was = F.peeked and units[F.peeked]
        if f == 0 then
            F.peeked = nil
            F.ClickGuard()
            if was then Tell("peek", was, false) end
            return
        end
        local unit = units[f]
        if not unit then return end
        F.peeked = f
        unit.veiled = not Carries() or nil
        unit.menu:SetAlpha(unit.veiled and 0 or 1)
        Tell("peek", unit, true)
    end
    -- Something was picked up or let go of while one is shown so: into sight, or out of it.
    function F.PeekCarry()
        local unit = F.peeked and units[F.peeked]
        if not unit or not unit.menu:IsShown() then return end
        local carried = Carries()
        if carried and unit.veiled then
            unit.veiled = nil
            unit.menu:SetAlpha(1)
            xpcall(unit.Draw, geterrorhandler(), true)
        elseif not carried and not unit.veiled then
            unit.veiled = true
            unit.menu:SetAlpha(0)
            xpcall(unit.Draw, geterrorhandler(), false)
        end
    end
    -- The gap the icons of flyout `f` part round, as the secure code keeps it (0: none). The addon draws it
    -- (UI/Move.lua).
    -- `atOnce`: closed for the flyout being put away or changed, which is about to stand as it will
    function F.Gapped(f, gap, atOnce)
        if gap == 0 then gap = nil end
        F.gaps[f] = gap
        if units[f] then Tell("gap", units[f], gap, atOnce) end
    end
    function F.Gap(unit) return F.gaps[unit.index] end
    -- What the secure code kept of the mouse over the strip of flyout `f` at its last pass: the icon it had lit
    -- (0: none) and how far along the strip the mouse was, in places (-1: off it). The addon lights by the same
    -- rule from the same two (F.Lights), so the icon lit is the one a letting go there replaces (F.LIT).
    F.lits, F.lasts = {}, {}
    function F.Passed(f, lit, last)
        F.lits[f] = lit ~= 0 and lit or nil
        F.lasts[f] = last >= 0 and last or nil
        if units[f] then Tell("pass", units[f], F.lits[f], F.lasts[f]) end
    end
    -- icon `icon` of `unit`, drawn at place `s`, the mouse `part` of the way along that place: lit, to be replaced
    function F.Lights(unit, icon, part, s)
        local off = math.abs(part - 0.5)
        if off < F.INNER then return true end
        if off >= F.HOLD then return false end
        local f = unit.index
        if F.lits[f] == icon then return true end
        local last = F.lasts[f]
        if not last then return false end
        if part >= 0.5 then return last < s - (0.5 - F.INNER) end
        return last > s - 1 + (0.5 - F.INNER)
    end
    -- The fight over: whatever of this the secure code still holds is put away, and nothing is left unseen.
    function F.PeekRest()
        if InCombatLockdown() or not root then return end
        root:Execute("local owner = self\n" .. F.UNGHOST)
        if F.sheet then
            root:Execute("local owner = self\n" .. F.UNPEEK .. "\nself:GetFrameRef('sheet'):Hide() psheet = nil\n"
                .. "carry, carryFly, caway, plit, plast = nil, nil, nil, nil, nil")
        end
        for f = 1, #units do
            local unit = units[f]
            if unit.veiled then
                unit.veiled = nil
                unit.menu:SetAlpha(1)
            end
            if F.gaps[f] then F.Gapped(f, 0) end
            F.lits[f], F.lasts[f] = nil, nil
        end
        if F.peeked then F.Peeked(0) end
        if F.carried then F.Carried(0) end
        F.ClickGuard()
        -- (one left over the bars by the secure code, F.RISE)
        Layers()
    end
    -- A flyout open as a fight begins: the game's passes are asked for, for the gap (F.PEEK_BEAT).
    function F.PeekArm()
        if InCombatLockdown() or not (root and F.beat and root:GetAttribute("peeks") and root:GetAttribute("open")) then
            return
        end
        F.beat:SetAttribute("statehidden", true)
        RegisterUnitWatch(F.beat)
    end
    -- the strip's drawing that much longer at its far end (0: as long as the strip): the guarded frame stays as it is
    function F.Stretch(unit, by)
        if (unit.stretched or 0) == by then return end
        unit.stretched = by
        Art.Stretch(unit.strip, unit.menu, unit.way, by)
    end
    -- for the dev log: a drop that reached the frame and made nothing, and why
    function F.Uncaught(name, why)
        ns.Log(("in a fight a drop on the plus of %s made no flyout: %s"):format(tostring(name), tostring(why)))
        Tell("uncaught", name, why)
    end
end

function F.Apply()
    if InCombatLockdown() then
        pending = true
        return false
    end
    pending, F.late = nil, nil
    F.RingTell()
    -- the macro list is read afresh for every laying out
    Macros.Changed()
    Build()
    F.NestTidy()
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
    F.Ups()
    for f, unit in ipairs(units) do
        root:SetAttribute("up" .. f, nil)
        unit.menu:Hide()
    end
    root:SetAttribute("open", nil)
    -- no key counts as held or pressed across a layout
    root:Execute("armed, held, picked = nil, nil, nil")
    local taken, pages, sleeping = {}, {}, {}
    -- the flyout of each page of a bar addon's button by button and slot, and the buttons that have one (F.SPAGE)
    local spages, spaging = {}, {}
    -- Each number's page place from the last layout, or one the secure code gave it in a fight since (F.SPMOVE), goes
    -- before the numbers are given out again.
    for f = 1, #units do
        local key = root:GetAttribute("spkey" .. f)
        if key and root:GetAttribute(key) == f then root:SetAttribute(key, nil) end
        root:SetAttribute("spkey" .. f, nil)
    end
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
            if F.Hides(flyout) then
                -- only what the player has now; the whole is kept beside it
                flyout.all = full
                flyout.entries = F.Held(flyout)
            elseif flyout.all then
                flyout.entries, flyout.all = full, nil
            end
        end
        local state = Run(flyout)
        local name = flyout.host
        local offHere = F.OffHere(flyout)
        if offHere then state.lost = true end
        local host = not state.lost and Bars.Named(name) or nil
        state.unit, state.passed = nil, nil
        -- On a button of Action Bar 1 that the bar turns by its page, its ability on one of the button's
        -- pages: laid on its button whichever page is in view, asleep while its own is not (no arrow, no
        -- key, a click there for the bar), for the secure code to wake the moment the bar turns to its
        -- page (F.PAGE). On a bar addon's button that turns its own pages the same, woken by F.SPAGE: the button
        -- is wrapped for that here, the first time a flyout is laid on it.
        local selfPaged = F.SelfPageWrap(name) and F.SelfPages(name)
        local slots, sleeps = not offHere and F.PageSlots(flyout) or nil, false
        if slots and #slots > 0 then
            host = Bars.Named(name) or (selfPaged and Bars.SelfPaged(name)) or nil
            sleeps = host ~= nil and Bars.Shown(host) ~= slots[1]
            state.lost = nil
        elseif slots and selfPaged then
            -- kept to a slot of a bar addon's button that no longer holds its ability: it waits for it there, and is
            -- not laid on another page that holds the same
            host = nil
            -- for the dev log, once as it starts to wait: what its slot and its button hold
            if state.pageWait ~= flyout.slot then
                state.pageWait = flyout.slot
                local button = Bars.SelfPaged(name)
                local shown = button and Bars.Shown(button)
                local a, b = Bars.ActionAt(flyout.slot), Bars.ActionAt(shown)
                ns.Log(("%s waits for its own slot %s on %s, which holds %s; the button shows slot %s (%s)"):format(
                    Name(flyout.main), tostring(flyout.slot), tostring(name),
                    a and (a.kind .. ":" .. tostring(a.id)) or "nothing readable", tostring(shown),
                    b and (b.kind .. ":" .. tostring(b.id)) or "nothing readable"))
            end
        end
        if slots and #slots > 0 then state.pageWait = nil end
        if host and #flyout.entries > 0 and (sleeps or not taken[name]) then
            used = used + 1
            local unit = Unit(used)
            unit.flyout, unit.host, unit.asleep, unit.spare, unit.parent = flyout, host, nil, nil, nil
            -- the button it is laid on, awake or asleep (Rebind reads the keys of one asleep off it)
            unit.home = host
            state.unit = unit
            Lay(unit)
            -- its click opens the flyout (wrapped already, with every bar button's, once the bars settled)
            HostWrap(host, name)
            local last = F.LastIcon(unit)
            root:SetAttribute("last" .. used, last and last:GetName() or nil)
            for _, slot in ipairs(slots or {}) do
                if selfPaged then spages[name .. "_" .. slot] = used else pages[slot] = used end
            end
            root:SetAttribute("pslot" .. used, slots and slots[1] or nil)
            -- for F.SPAGE: where its page's flyout is kept, and the ability its page's slot holds, as secure code is
            -- told it
            local pageSlot = selfPaged and slots and slots[1]
            root:SetAttribute("spkey" .. used, pageSlot and ("spage-" .. name .. "_" .. pageSlot) or nil)
            root:SetAttribute("plead" .. used, pageSlot and F.SecureLead(pageSlot) or nil)
            local pageKind = pageSlot and GetActionInfo(pageSlot)
            if issecretvalue and issecretvalue(pageKind) then pageKind = nil end
            root:SetAttribute("pkind" .. used, type(pageKind) == "string" and pageKind or nil)
            if selfPaged then spaging[name] = true end
            if sleeps then
                unit.asleep, unit.host = true, nil
                unit.opener:Hide()
                Face(unit)
                Named(unit)
                sleeping[name] = true
                root:SetAttribute("hostof" .. used, nil)
                root:SetAttribute("lead" .. used, nil)
                root:SetAttribute("led" .. used, nil)
            else
                taken[name] = true
                root:SetAttribute("host-" .. name, used)
                root:SetAttribute("hostof" .. used, name)
                -- what the game says the button holds: by this the secure code knows the flyout's
                -- ability on another button, should it be dragged there in a fight
                local slot = Bars.Slot(host)
                -- (told here where the secure code has none: Reach tells every button's once the bars have settled,
                -- and a login in a fight is locked before that)
                if slot and root:GetAttribute("slot-" .. name) == nil then root:SetAttribute("slot-" .. name, slot) end
                local kind, id
                if slot then kind, id = GetActionInfo(slot) end
                local lead
                if type(kind) == "string" and (type(id) == "number" or type(id) == "string") then
                    lead = kind .. ":" .. tostring(id)
                end
                root:SetAttribute("lead" .. used, lead)
                root:SetAttribute("led" .. used, lead)
            end
        elseif host and taken[name] then
            -- another flyout has its button: no lay changes that
            state.passed = true
        end
    end
    -- those nested in an icon of one laid above, each on its icon
    F.NestLay(taken)
    F.Spares(used)
    -- (a flyout shown in a fight for what is carried over its plus: with the making of them)
    root:SetAttribute("peeks", F.makes and F.Sheet() and true or nil)
    F.tops = nil
    -- what this laying out read of the macros its flyouts hold: the game's next word that macros changed is
    -- held against it (MacrosChanged)
    F.macrosHeld = F.MacrosHeld()
    for name in pairs(hosted) do
        if not taken[name] then root:SetAttribute("host-" .. name, nil) end
    end
    -- And the buttons flyouts were asleep on: one woken by the secure code since is laid afresh above, or gone.
    for name in pairs(F.slept or {}) do
        if not taken[name] then root:SetAttribute("host-" .. name, nil) end
    end
    F.slept = sleeping
    hosted = taken
    -- each slot of Action Bar 1's pages that leads a flyout there, for F.PAGE
    for slot in pairs(F.pages or {}) do
        if not pages[slot] then root:SetAttribute("page-" .. slot, nil) end
    end
    for slot, f in pairs(pages) do root:SetAttribute("page-" .. slot, f) end
    F.pages = pages
    -- each page of a bar addon's button that leads a flyout there, and the buttons that have one, for F.SPAGE; with
    -- the slot each such button shows now, which the secure code keeps from here on
    for key in pairs(F.spages or {}) do
        if not spages[key] then root:SetAttribute("spage-" .. key, nil) end
    end
    for key, f in pairs(spages) do root:SetAttribute("spage-" .. key, f) end
    F.spages = spages
    for name in pairs(F.spaging or {}) do
        if not spaging[name] then root:SetAttribute("spaging-" .. name, nil) end
    end
    for name in pairs(spaging) do
        root:SetAttribute("spaging-" .. name, true)
        local button = Bars.SelfPaged(name)
        root:SetAttribute("slot-" .. name, button and Bars.Shown(button) or nil)
    end
    F.spaging = spaging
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
    -- remembered layouts of buttons that no longer have a flyout go
    if ready then
        local laid = Laid()
        for name in pairs(laid) do
            if not taken[name] and not sleeping[name] then laid[name] = nil end
        end
    end
    for f = used + F.spared + 1, #units do
        local unit = units[f]
        unit.spare = nil
        unit.opener:SetParent(UIParent)
        unit.opener:Hide()
        unit.flyout, unit.host, unit.placed, unit.keys, unit.home = nil, nil, nil, {}, nil
        Face(unit)
        unit.face:SetParent(unit.opener)
        Named(unit)
        unit.label:SetParent(unit.opener)
        root:SetAttribute("okeys" .. f, 0)
        root:SetAttribute("pkeys" .. f, 0)
        root:SetAttribute("count" .. f, 0)
        root:SetAttribute("hostof" .. f, nil)
        root:SetAttribute("lead" .. f, nil)
        root:SetAttribute("led" .. f, nil)
        root:SetAttribute("pslot" .. f, nil)
        root:SetAttribute("plead" .. f, nil)
        root:SetAttribute("pkind" .. f, nil)
        root:SetAttribute("last" .. f, nil)
        root:SetAttribute("pin" .. f, nil)
        if unit.wheel then unit.wheel:Hide() end
        unit.asleep = nil
    end
    root:SetAttribute("units", used + F.spared)
    root:SetAttribute("adrift", nil)
    -- those kept open are on screen again, each with its bar
    for f = 1, used do
        local unit = units[f]
        local state = Run(unit.flyout)
        if not F.Pinned(unit) then state.up = nil end
        root:SetAttribute("up" .. f, state.up)
        if state.up and not unit.asleep and unit.opener:IsVisible() then unit.menu:Show() end
    end
    Carry()
    Rebind()
    -- what is on this character's bars now stays saved there unless the player takes it off (NEVER WIPED)
    P.Seen()
    Tell("laid")
    return true
end

-- A layout shuts the open flyout; one the player did not cause waits for the shut (`F.late`).
function F.ApplyLater()
    if open and not InCombatLockdown() then
        F.late = true
        return false
    end
    return F.Apply()
end

-- fn() true while the bars are put away for a moment; flyouts stay put till it is over
function F.StillWhile(fn) stills[#stills + 1] = fn end

-- Whether a flyout's button moved since its layout: direction, width, scale, or 2+ points off.
-- Positions come in whole points, so a button can read a point off without moving.
F.NEAR = 2
function F.Elsewhere(unit, host)
    -- (one nested in an icon is laid with the flyout it is in)
    if unit.parent then return false end
    if unit.spotWay == nil then return Bars.Placed(host) ~= unit.placed end
    local way, x, y, wide, scale = Bars.Spot(host)
    return way ~= unit.spotWay or math.abs(x - unit.spotX) >= F.NEAR or math.abs(y - unit.spotY) >= F.NEAR
        or math.abs(wide - unit.spotWide) >= 1 or math.abs(scale - unit.spotScale) >= 0.005
end

-- keeps each flyout on the button that holds its action
-- One that went to a button of the game's own because its bar addon's button was not there yet (`left`: from that
-- button, on this one) goes back once that button is there and holds its ability on the same slot, unless another
-- flyout is that button's. Moved by hand since, it stays where it was put. True when it went back.
function F.GoBack(flyout)
    local left = flyout.left
    if type(left) ~= "table" or left.on ~= flyout.host then
        flyout.left = nil
        return false
    end
    if F.OffHere(flyout) or Run(flyout).apart then return false end
    local button, slot = Bars.Named(left.from), flyout.slot or flyout.at
    if not (button and button:IsVisible()) or Bars.Slot(button) ~= slot or not Bars.Holds(button, flyout.main)
        or F.SlotTaken(flyout, left.from, slot) then
        return false
    end
    ns.Log(("%s goes back from %s to %s, which was not there before"):format(Name(flyout.main),
        tostring(flyout.host), left.from))
    Tell("follow", flyout, flyout.host, left.from)
    flyout.host, flyout.left = left.from, nil
    flyout.slot = F.SlotOn(button)
    local state = Run(flyout)
    state.lost, state.sought, state.was = nil, nil, nil
    return true
end
-- One on a clear button of the game's (Bars.Clear) goes to the bar addon's button in view for that slot, unless
-- another flyout is that button's. `look` hands the buttons, read afresh when told true. True when it went.
function F.FromClear(flyout, search, look)
    local state, held = Run(flyout), Bars.Stock(flyout.host) and Bars.Named(flyout.host)
    if not (held and flyout.main) or not Bars.Clear(held) or F.OffHere(flyout) or F.Sleeps(flyout) then
        state.clear = nil
        return false
    end
    if state.apart or (state.clear and not search) then return false end
    local first = not state.clear
    state.clear = true
    if not Bars.Holds(held, flyout.main) then return false end
    local slot, twin = Bars.Slot(held), Bars.Twin(held, look(first))
    if not twin or F.SlotTaken(flyout, twin, slot) then return false end
    ns.Log(("%s goes from %s, which is see-through, to %s, in view for its slot %s"):format(Name(flyout.main),
        flyout.host, twin, tostring(slot)))
    Tell("follow", flyout, flyout.host, twin)
    flyout.host, flyout.left = twin, nil
    flyout.slot = F.SlotOn(Bars.Named(twin))
    state.lost, state.sought, state.was, state.clear = nil, nil, nil, nil
    return true
end
-- After a login: with a flyout on a button of the game's that is out of view, the bar buttons are read afresh at these
-- times, for a bar addon's that came late.
F.LATE = { 5, 10, 20, 40 }
function F.LookLate()
    for _, flyout in ipairs(list or {}) do
        local held = Bars.Stock(flyout.host) and Bars.Named(flyout.host)
        if held and not F.Sleeps(flyout) and (not held:IsVisible() or Bars.Clear(held)) then
            moved = true
            return
        end
    end
end
function F.Follow()
    if not list or InCombatLockdown() then return end
    for _, still in ipairs(stills) do
        if still() then return end
    end
    -- `moved` says why the buttons are looked at again: "slot" for a bar slot that changed, true for anything else
    local search, change, buttons = moved ~= nil, F.PlainNow(), nil
    local anew, walked = moved == true, false
    moved = nil
    local function look(first)
        if (first or anew) and not walked then buttons, walked = Bars.All(true), true end
        buttons = buttons or Bars.Known() or Bars.All(true)
        return buttons
    end
    for _, flyout in ipairs(list) do
        local state, main = Run(flyout), flyout.main
        if flyout.left and F.GoBack(flyout) then change = true end
        if F.FromClear(flyout, search, look) then change = true end
        local held = Bars.Named(flyout.host)
        -- on a button of the game's own bars that a bar addon took off its bar: what it says it holds is no word on
        -- the flyout (F.Detached)
        local detached = held ~= nil and F.Detached(flyout, held)
        local on = main == nil or (held ~= nil and not detached and Bars.Holds(held, main))
        -- asleep on a page of its button out of view: on its button, not off it
        local asleep = main ~= nil and F.Sleeps(flyout)
        if asleep then on = true end
        if F.OffHere(flyout) then
            state.sought, state.apart = nil, nil
            if not state.lost then state.lost, change = true, true end
        elseif main and not asleep and not (on and held:IsVisible()) then
            -- off its button or its bar hidden: looked for once
            local why = on and "hidden" or "off"
            -- Lifted by hand and still on the cursor: it goes where set down, never to a button in `apart`.
            local apart = not on and state.apart or nil
            local carried = apart and ns.Drop and ns.Drop.Carried()
            if carried and Same(main, carried) then
                state.sought = "hand"
                if not state.lost then
                    Tell("follow", flyout, flyout.host, nil)
                    state.lost, change = true, true
                end
            elseif detached then
                -- On a button of the game's own bars that a bar addon took off its bar (F.Detached): by its own
                -- slot, it goes to the button in view that stands for that slot, while that slot holds its ability
                -- and no other flyout is that button's for it; else it waits there, kept as it is. Looked for when
                -- it starts to, and when the bars are said to have changed (a bar addon's button made later).
                if search or state.sought ~= "detached" then
                    state.sought = "detached"
                    local saved = flyout.at or flyout.slot
                    buttons = buttons or Bars.Known() or Bars.All(true)
                    local twin = Bars.HoldsAt(saved, main) and Bars.FindSlot(saved, buttons, false) or nil
                    if twin and F.SlotTaken(flyout, twin, saved) then twin = nil end
                    if twin then
                        ns.Log(("%s goes from %s, taken off its bar by a bar addon (it says slot %s), to %s, which "
                            .. "stands for its slot %s"):format(Name(main), tostring(flyout.host),
                            tostring(Bars.Slot(held)), twin, tostring(saved)))
                        Tell("follow", flyout, flyout.host, twin)
                        flyout.host, state.lost, state.sought, change = twin, nil, nil, true
                        flyout.slot = F.SlotOn(Bars.Named(twin))
                        state.apart, state.was = nil, nil
                    elseif not state.lost then
                        local a = Bars.ActionAt(saved)
                        ns.Log(("%s waits on %s, taken off its bar by a bar addon (it says slot %s): its own slot %s "
                            .. "holds %s, and no button in view stands for it"):format(Name(main),
                            tostring(flyout.host), tostring(Bars.Slot(held)), tostring(saved),
                            a and (a.kind .. ":" .. tostring(a.id)) or "nothing readable"))
                        Tell("follow", flyout, flyout.host, nil)
                        state.lost, change = true, true
                    end
                end
            elseif not apart and not flyout.auto and why == "off" and held ~= nil
                and (search or state.sought ~= why) and F.StandBack(flyout) then
                -- the bars were changed as a whole (another talent loadout): it is on a slot of its own there
                state.lost, state.sought, change = nil, nil, true
                state.apart, state.was = nil, nil
            elseif not apart and not flyout.auto and why == "off" and held ~= nil then
                -- Button holds something else, not lifted by hand: wait for its ability; no other button takes it.
                state.sought = why
                if not state.lost then
                    -- for the dev log: what its button and its own slot hold as it starts to wait
                    local shows, own = Bars.Slot(held), flyout.at or flyout.slot
                    local a, b = Bars.ActionAt(shows), Bars.ActionAt(own)
                    ns.Log(("%s waits on %s: the button shows slot %s (%s); its own slot %s holds %s"):format(
                        Name(main), tostring(flyout.host), tostring(shows),
                        a and (a.kind .. ":" .. tostring(a.id)) or "nothing readable", tostring(own),
                        b and (b.kind .. ":" .. tostring(b.id)) or "nothing readable"))
                    Tell("follow", flyout, flyout.host, nil)
                    state.lost, change = true, true
                end
            elseif search or state.sought ~= why then
                -- Finding bar buttons walks every frame: only on the first look or when the bars change.
                -- Otherwise the buttons known already are searched.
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
                    if held == nil and not apart and (flyout.host or "") ~= "" and not Bars.Stock(flyout.host)
                        and Bars.Stock(found) then
                        flyout.left = { from = flyout.host, on = found }
                    end
                    flyout.host, state.lost, state.sought, change = found, nil, nil, true
                    flyout.slot = F.SlotOn(Bars.Named(found))
                    state.apart, state.was = nil, nil
                elseif not on and not state.lost then
                    Tell("follow", flyout, flyout.host, nil)
                    state.lost, change = true, true
                end
            end
            -- a hidden bar's button still holds it: it stays there
            if on and state.lost then state.lost, change = nil, true end
            local at = on and held and Bars.Shown(held)
            if type(at) == "number" then F.SpecSlot(flyout, at) end
        else
            state.sought, state.apart = nil, nil
            -- the slot its button stands for, while it is on it; not the slot of another page while it sleeps, nor
            -- while it waits for its own page's slot to hold its ability again
            local pages = main and F.PageSlots(flyout)
            local at = held and not asleep and Bars.Shown(held)
            if at and pages and pages[1] ~= at then at = nil end
            if at and flyout.at ~= at then flyout.at = at end
            if at and main and not flyout.auto then F.Stood(flyout, at) end
            if at and main then F.SpecSlot(flyout, at) end
            if state.lost then
                state.lost, change = nil, true
            elseif state.unit and held and F.Elsewhere(state.unit, held) then
                change = true
            elseif state.unit and (state.unit.asleep == true) ~= asleep then
                -- awake on a page out of view, or asleep on the one in view: the secure code missed a
                -- turn of the bar
                change = true
            elseif not state.unit and not state.passed and pages and #pages > 0 and #flyout.entries > 0
                and F.SelfPages(flyout.host) then
                -- kept to a page of a bar addon's button, waiting there (F.Apply): its slot holds its ability again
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
    F.Marks(unit, host)
    Face(unit)
    Named(unit)
    State(unit)
    ns.Log(("in a fight %s was dropped on %s: its flyout went along"):format(Name(flyout.main), name))
    Tell("moved", unit)
end

-- The paged Action Bar 1 slot a flyout is kept to, as a one-item list (empty once gone); nil off it.
-- Each page is its own bar; bar addons' own pages (F.SPAGE) are kept the same way.
function F.PageSlots(flyout)
    if not (flyout and flyout.main) then return nil end
    local i = Bars.MainIndex(flyout.host)
    if not i then
        if not F.SelfPages(flyout.host) then return nil end
        local own = flyout.slot
        if type(own) ~= "number" then
            -- saved before a slot was kept for such a button: the slot it was last laid on, else the one its button
            -- shows now, where that holds its ability; with neither it goes as before until one does
            local seen = Bars.SelfPaged(flyout.host)
            local shown = seen and Bars.Shown(seen)
            if type(flyout.at) == "number" and Bars.HoldsAt(flyout.at, flyout.main) then
                own = flyout.at
            elseif type(shown) == "number" and Bars.HoldsAt(shown, flyout.main) then
                own = shown
            else
                return nil
            end
            flyout.slot = own
        end
        if not Bars.HoldsAt(own, flyout.main) then return {} end
        return { own }
    end
    local slot = flyout.slot
    if type(slot) ~= "number" or (slot - 1) % Bars.MAIN_COUNT + 1 ~= i then
        slot = Bars.PageSlots(i, flyout.main)[1]
        if not slot then return {} end
        flyout.slot = slot
    end
    if not Bars.HoldsAt(slot, flyout.main) then return {} end
    return { slot }
end

-- the slot a button of Action Bar 1, or a bar addon's button that turns its own pages, stands for now, kept with a
-- flyout hung on it; nil for any other button
function F.SlotOn(button)
    local name = button and button:GetName()
    if not name then return nil end
    if Bars.MainIndex(name) then return Bars.Slot(button) end
    if Bars.SelfPaged(name) then return Bars.Shown(button) end
    return nil
end

-- asleep: on its button, its slot on a page of the button out of view (the page in view may hold the same ability:
-- that is another bar's). A bar addon's button whose page in view holds nothing is no bar button just then, and is
-- the flyout's still.
function F.Sleeps(flyout)
    if F.OffHere(flyout) then return false end
    local slots = F.PageSlots(flyout)
    if not (slots and #slots > 0) then return false end
    local held = Bars.Named(flyout.host)
    if not held and not Bars.MainIndex(flyout.host) then held = Bars.SelfPaged(flyout.host) end
    return held ~= nil and Bars.Shown(held) ~= slots[1]
end

-- A bar addon's button that turns its own pages has its changes of "type" and "action" followed by F.SPAGE: wrapped
-- once, out of a fight, the first time a flyout is laid on it. A button no flyout is on any more is let alone by the
-- snippet itself (`spaging-<name>`), and never unwrapped: the game's unwrap takes off the newest wrap of the
-- button's code, whosever it is (SecureHandlers.lua, RemoveWrapper). (On F: this file
-- has no room for a local.)
F.pagedWrap = {}
function F.SelfPageWrap(name)
    local done = F.pagedWrap[name]
    if done ~= nil then return done end
    if InCombatLockdown() or not root or type(name) ~= "string" or Bars.MainIndex(name) then return false end
    local button = Bars.SelfPaged(name)
    if not button then return false end
    done = pcall(root.WrapScript, root, button, "OnAttributeChanged", F.SPAGE_PRE, F.SPAGE)
    F.pagedWrap[name] = done
    if done then
        root:SetAttribute("spwrap-" .. name, true)
        root:SetAttribute("spad-" .. name, Bars.Pad(button) or nil)
        root:SetAttribute("slot-" .. name, Bars.Shown(button))
    end
    return done
end
-- A game bar button (Action Bars 2 to 8) that a bar addon took off its bar: hidden, no slot of its own.
-- Bartender4 sets its `bar` nil, so CalculateAction reckons from page 1; what it holds says nothing.
function F.Detached(flyout, held)
    if not (flyout and flyout.main and held) then return false end
    local name = held:GetName()
    if not Bars.Stock(name) or name:find("^ActionButton%d+$") or held:IsVisible() then return false end
    if held:GetAttribute("action") ~= nil then return false end
    local saved = flyout.at or flyout.slot
    return type(saved) == "number" and Bars.Slot(held) ~= saved
end
-- The talent spec in use (on retail with its loadout): each has bars of its own. nil while the game says none.
function F.Spec()
    local now = GetTime()
    if F.specRead == now then return F.specNow end
    local info, class = _G.C_SpecializationInfo, _G.C_ClassTalents
    local _, _, _, toc = GetBuildInfo()
    local spec
    if (tonumber(toc) or 0) < 100000 then
        local ok, group = pcall(info and info.GetActiveSpecGroup or _G.GetActiveTalentGroup or tostring)
        spec = ok and type(group) == "number" and "g" .. group or nil
    else
        local ok, index = pcall(info and info.GetSpecialization or tostring)
        if ok and type(index) == "number" then
            spec = "s" .. index
            pcall(function()
                local config = class.GetLastSelectedSavedConfigID((info.GetSpecializationInfo(index)))
                local loadout = config and _G.C_Traits.GetConfigInfo(config)
                -- loadouts that share their bars are one
                if loadout and not loadout.usesSharedActionBars then spec = spec .. ":" .. config end
            end)
        end
    end
    -- the bars and the spec do not change in the same moment
    if spec ~= F.specNow then F.specAt = now end
    F.specRead, F.specNow = now, spec
    return spec
end
-- Let go of by hand in the spec in use, while another spec's bars have it: off these bars only.
function F.OffHere(flyout)
    local spec = type(flyout.offs) == "table" and F.Spec()
    return spec and flyout.offs[spec] == true or false
end
-- the slot it stands on in the spec in use, kept for each spec
function F.SpecSlot(flyout, slot)
    local spec = F.Spec()
    if not (spec and ready) or GetTime() - (F.specAt or 0) < 2 then return end
    if type(flyout.specs) ~= "table" then
        flyout.specs = {}
        -- made where another was let go of in this spec: that one's specs keep that one
        for _, one in ipairs(list) do
            if one ~= flyout and one.host == flyout.host and Same(one.main, flyout.main) and F.OffHere(one) then
                flyout.offs = type(flyout.offs) == "table" and flyout.offs or {}
                for key in pairs(one.specs or {}) do flyout.offs[key] = true end
            end
        end
    end
    flyout.specs[spec] = slot
end
-- Off the bars of the spec in use by hand: true when another spec's bars have it, and it is kept for them.
function F.LeaveSpec(flyout)
    local spec = F.Spec()
    if not spec or type(flyout.specs) ~= "table" then return false end
    local other = false
    for key in pairs(flyout.specs) do other = other or key ~= spec end
    if not other then return false end
    flyout.specs[spec] = nil
    -- one that fills itself is wherever its macro is put, in this spec too
    if flyout.auto then return true end
    flyout.offs = type(flyout.offs) == "table" and flyout.offs or {}
    flyout.offs[spec] = true
    return true
end
-- put on a bar by hand in the spec in use
function F.EnterSpec(flyout)
    local spec = type(flyout.offs) == "table" and F.Spec()
    if not spec then return end
    flyout.offs[spec] = nil
    if next(flyout.offs) == nil then flyout.offs = nil end
end
-- The slots this character has had a flyout on, the newest first. The game changes the bars as a whole with a talent
-- loadout: its ability is gone from its button by no hand and stands on a slot it was put on in that loadout before.
F.STOOD = 10
function F.Stood(flyout, slot)
    local stood = type(flyout.stood) == "table" and flyout.stood or {}
    flyout.stood = stood
    if stood[1] == slot then return end
    for i = #stood, 1, -1 do
        if stood[i] == slot then table.remove(stood, i) end
    end
    table.insert(stood, 1, slot)
    stood[F.STOOD + 1] = nil
end
-- The flyout goes to the newest of those slots that holds its ability now: true when it went. Never to a slot that
-- is another flyout's.
function F.StandBack(flyout)
    local last = flyout.at or flyout.slot
    if type(last) == "number" then F.Stood(flyout, last) end
    -- this spec's own slot goes before the newest
    local own = type(flyout.specs) == "table" and flyout.specs[F.Spec() or ""]
    local slots = { type(own) == "number" and own or nil }
    for _, slot in ipairs(type(flyout.stood) == "table" and flyout.stood or {}) do slots[#slots + 1] = slot end
    for _, slot in ipairs(slots) do
        if Bars.HoldsAt(slot, flyout.main) then
            local name = Bars.FindSlot(slot, Bars.Known() or Bars.All(true), false)
            local page
            if not name then
                -- on a page of Action Bar 1 out of view (a form's): kept to it there
                local i = (slot - 1) % Bars.MAIN_COUNT + 1
                for _, at in ipairs(Bars.PageSlots(i, flyout.main)) do
                    if at == slot then name, page = "ActionButton" .. i, slot end
                end
            end
            local free = name ~= nil and Bars.Named(name) ~= nil
            for _, one in ipairs(list or {}) do
                if one ~= flyout and not F.OffHere(one) and one.host == name and (one.slot or one.at) == slot
                    and Bars.HoldsAt(slot, one.main) then
                    free = false
                end
            end
            if free then
                ns.Log(("%s is gone from %s by no hand and stands on slot %d, one it was on before: it goes to %s")
                    :format(Name(flyout.main), tostring(flyout.host), slot, name))
                Tell("follow", flyout, flyout.host, name)
                flyout.host, flyout.at = name, slot
                F.Stood(flyout, slot)
                flyout.slot = page or F.SlotOn(Bars.Named(name))
                return true
            end
        end
    end
    return false
end
-- whether another flyout is the button's for that slot already: laid on it, or kept to that slot of it
function F.SlotTaken(flyout, name, slot)
    for _, one in ipairs(list or {}) do
        if one ~= flyout and one.host == name and not F.OffHere(one)
            and ((one.slot or one.at) == slot or F.At(name) == one) then
            return true
        end
    end
    return false
end
-- The modifiers the game makes of buttons of the pad (its GamePadEmulateShift, Ctrl and Alt: each names a pad button,
-- or "none"), as key prefixes; for Rebind.
F.PAD_MODS = { { "GamePadEmulateShift", "SHIFT-" }, { "GamePadEmulateCtrl", "CTRL-" }, { "GamePadEmulateAlt", "ALT-" } }
function F.PadMods()
    local out = {}
    local get = C_CVar and C_CVar.GetCVar
    for _, pair in ipairs(F.PAD_MODS) do
        local pad = get and get(pair[1])
        if type(pad) == "string" and pad:find("^PAD") then out[#out + 1] = pair[2] end
    end
    return out
end
-- whether a flyout's button is such a button, its turns followed
function F.SelfPages(name)
    return F.pagedWrap[name] == true and not Bars.MainIndex(name) and Bars.SelfPaged(name) ~= nil
end
-- What secure code is told a slot holds, as "kind:id"; nothing where it is not told the number (the client's
-- RestrictedEnvironment.lua, scrubActionInfo: the number only of a spell, a companion, an item, a macro, a flyout and
-- an outfit, and of a spell of the game's suggested rotation another number than addon code is told).
F.TOLD = { spell = true, companion = true, item = true, macro = true, flyout = true, outfit = true }
function F.SecureLead(slot)
    local kind, id, sub = GetActionInfo(slot)
    if issecretvalue and (issecretvalue(kind) or issecretvalue(id) or issecretvalue(sub)) then return nil end
    if type(kind) ~= "string" or not F.TOLD[kind] or sub == "assistedcombat" then return nil end
    if type(id) ~= "number" and type(id) ~= "string" then return nil end
    return kind .. ":" .. tostring(id)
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

-- Click-away: GLOBAL_MOUSE_DOWN out of a fight; in one, BUTTON1/2 are bound only once the mouse is free.
-- luacheck: read globals MouselookStart MouselookStop GetBindingAction IsMouselooking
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
        local taken = shown and root:GetAttribute("away" .. shown.index)
        if begun and taken and not root:GetAttribute("binding") then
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

-- With the setting on, another bar button's key shuts the open flyout and still does its own work.
-- Game bar keys run commands secure code never sees, so while open they click the addon's button.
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
-- whether a flyout's keybind, alone or with Ctrl, Alt or Shift held, is set to cast on a tap (F.TAP counts the passes)
function F.Taps(flyout)
    if F.KeyAction(flyout) == "tap" then return true end
    for _, mod in ipairs(F.MODS) do
        if F.KeyMod(flyout, mod) == "tap" then return true end
    end
    return false
end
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
        -- (and for the gap a flyout's icons part round in a fight, F.PEEK_BEAT)
        if (F.AnyOn(F.CloseAfter) or hover or F.makes or F.AnyOn(F.Taps)) and not beat then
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
            F.beat = beat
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
F.HOVER_LEFT, F.HOVER_FAR = 0.5, 4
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
    -- what it was, for the bin should it go when the fight is over (F.Settle)
    if gone then Run(flyout).before = P.Keep(flyout) end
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
    -- back in: it is a flyout still, whatever its lift had it coming to (F.Lifted)
    Run(flyout).forget, Run(flyout).before = nil, nil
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
    F.PlainNow()
    for f = 1, used do units[f].lifted = nil end
    for i = #(list or {}), 1, -1 do
        -- Its icons taken out in the fight until none but its button's own was left: it goes, if that is so still.
        -- One put back in the fight is a flyout still.
        -- (Forget is written further down.)
        local one = list[i]
        if Run(one).forget then
            local before = Run(one).before
            Run(one).forget, Run(one).before = nil, nil
            local left = one.entries or {}
            if #left == 0 or (#left == 1 and Same(left[1], one.main)) then F.Done(one, "icons", before) end
        end
    end
    for _, flyout in ipairs(list or {}) do
        local held, state = Bars.Named(flyout.host), Run(flyout)
        local asleep = F.Sleeps(flyout)
        -- (not on a button of the game's own bars that a bar addon took off its bar: F.Detached)
        local on = flyout.main == nil or asleep
            or (held ~= nil and not F.Detached(flyout, held) and Bars.Holds(held, flyout.main))
        state.lost, state.sought = not on or nil, nil
        -- off its button, or on a hidden one: the bars are searched (not for one asleep, whose button may be a bar
        -- addon's whose page in view holds nothing, and so no bar button just then)
        if flyout.main and not asleep and not (on and held and held:IsVisible()) then moved = true end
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
        if flyout and unit.host and not flyout.auto and not unit.radial and #Full(flyout) < MAX
            and not F.Locked(flyout) then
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

-- Per-flyout settings (`sets`), from the icon window's Advanced side; none set means the profile's.
-- On or off: hover, twice, away, other, keys, hide, hideSpells, conjure, ranks, keep, pin, bind, fromLeft.
-- Others: close seconds (0 never), size, back, countSize.
F.SETS = { "hover", "twice", "away", "other", "close", "size", "back", "keys", "hide", "hideSpells", "ranks",
    "clickLeft", "clickRight", "clickMiddle", "clickLeftCtrl", "clickLeftAlt", "clickLeftShift", "clickRightCtrl",
    "clickRightAlt", "clickRightShift", "clickMiddleCtrl", "clickMiddleAlt", "clickMiddleShift", "keyCtrl", "keyAlt",
    "keyShift", "wheel", "keyShown", "keep", "bind", "style", "ring", "ringShut", "ringMark", "indicator", "hub",
    "hints", "spread", "fromLeft", "pin", "lock", "inKey", "inLeft", "inRight", "inMiddle", "inLeftCtrl",
    "inLeftAlt", "inLeftShift", "inRightCtrl", "inRightAlt", "inRightShift", "inMiddleCtrl", "inMiddleAlt",
    "inMiddleShift", "ringRim", "countSize", "conjure" }
-- (keyShown and keyCtrl, keyAlt, keyShift: its keys are bound afresh, to the button that casts or to its arrow; bind:
-- its icons' keys)
F.SETS_LAID = { size = true, back = true, hide = true, hideSpells = true, ranks = true, keyShown = true, bind = true,
    style = true, countSize = true, conjure = true,
    keyCtrl = true, keyAlt = true, keyShift = true,
    ring = true, ringRim = true, ringMark = true, indicator = true, hub = true, spread = true, fromLeft = true,
    pin = true }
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
    -- one kept open beside others: only its key and a click on its button close it
    local pinned = F.Pinned(unit)
    local wait = not pinned and F.CloseAfter(flyout)
    root:SetAttribute("pin" .. f, pinned or nil)
    root:SetAttribute("twice" .. f, not pinned and F.Twice(flyout) or nil)
    root:SetAttribute("away" .. f, not pinned and F.Away(flyout) or nil)
    root:SetAttribute("other" .. f, not pinned and F.Other(flyout) or nil)
    root:SetAttribute("hover" .. f, F.Hover(flyout) or nil)
    root:SetAttribute("keep" .. f, pinned or F.Keep(flyout) or nil)
    for key, told in pairs({ clickLeft = "clkleft", clickRight = "clkright", clickMiddle = "clkmiddle" }) do
        -- (in turn is told as a cast: what its button shows is the next of them, HOST_WRAP)
        local alone = F.Click(flyout, key)
        root:SetAttribute(told .. f, alone == "turn" and "cast" or alone)
        -- with a key held: told only where it is not what the click does alone
        for _, mod in ipairs(F.MODS) do
            local does = F.Click(flyout, key .. mod)
            if does == "turn" then does = "cast" end
            root:SetAttribute(told .. mod:lower() .. f, does ~= "same" and does or nil)
        end
    end
    root:SetAttribute("showslast" .. f, F.ShowsLast(flyout) or nil)
    -- a pick inside that goes on its button uncast, by its key or by a mouse button (F.Inner)
    for key, told in pairs(F.INNER_TOLD) do
        root:SetAttribute(told .. f, F.Inner(flyout, key) == "show" or nil)
        -- with a key held: told only where it is not what the click does alone
        for _, mod in ipairs(F.MODS) do
            local does = F.INNER_HELD[key] and F.Inner(flyout, key .. mod) or "same"
            root:SetAttribute(told .. mod:lower() .. f, does ~= "same" and does or nil)
        end
    end
    -- locked: nothing carried onto it is taken in, in a fight as out of one
    root:SetAttribute("locked" .. f, F.Locked(flyout) and F.LockedBy(flyout) or nil)
    root:SetAttribute("autoclose" .. f, wait and wait * 10 or nil)
    -- a ring around the mouse's way closes as its key is let go (F.RingShut)
    root:SetAttribute("ringshut" .. f, (unit.circle ~= nil and F.RingShut(flyout)) or nil)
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
    for f = 1, used + F.spared do
        if units[f].flyout then F.SetsLay(units[f]) end
    end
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
    local turned = F.InOrder ~= nil and F.InOrder(flyout)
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
    -- into or out of casting its icons in turn (a click set so): its caster and its keys are set afresh
    if F.InOrder ~= nil and F.InOrder(flyout) ~= turned then laid = true end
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

-- Icon text scale, as the bar button draws its own scaled to the icon; never larger than the button's.
-- With no button to go by (asleep off view), no larger than at the game's own flyout size.
function F.WordScale(flyout, frame, host)
    local iw, hw = frame and frame:GetWidth(), host and host:GetWidth()
    local ie, he = frame and frame:GetEffectiveScale(), host and host:GetEffectiveScale()
    if iw and hw and ie and he and iw > 0 and hw > 0 and ie > 0 and he > 0 then return math.min(he / ie, iw / hw) end
    return math.min(1, 1 / F.Size(flyout))
end
-- The number of an item on its icon, against the size it has as shipped (1): the flyout's own, else the profile's.
function F.CountSize(flyout)
    local data = P.Data()
    local size = tonumber(F.Own(flyout, "countSize")) or (data and tonumber(data.countSize)) or 1
    return math.max(SIZE_MIN, math.min(SIZE_MAX, size))
end
function F.SetCountSize(size)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    size = math.max(SIZE_MIN, math.min(SIZE_MAX, tonumber(size) or 1))
    data.countSize = size ~= 1 and size or nil
    -- (words alone: nothing is laid out)
    for f = 1, used do
        if units[f].flyout and units[f].host then F.Words(units[f]) end
    end
    return true
end
-- Copies the bar button's font for a text line it has: bar addons or the client may draw it larger.
function F.Lettering(unit, key, theirs)
    if not (theirs and theirs.GetFont) then return end
    local ok, file, size, flags = pcall(theirs.GetFont, theirs)
    if not ok or type(file) ~= "string" or type(size) ~= "number" or size <= 0 then return end
    for _, frame in ipairs(unit.entries) do
        local words = frame[key]
        if words and words.SetFont then words:SetFont(file, size, flags or "") end
    end
end
-- All twelve buttons are the same size on the same menu, including those ready for a drop during combat.
function F.Words(unit)
    local host = unit.host
    F.Lettering(unit, "key", host.HotKey)
    F.Lettering(unit, "count", host.Count)
    local scale = F.WordScale(unit.flyout, unit.entries[1], host)
    local counts = scale * F.CountSize(unit.flyout)
    for _, frame in ipairs(unit.entries) do
        if frame.key.SetTextScale then frame.key:SetTextScale(scale) end
        if frame.count.SetTextScale then frame.count:SetTextScale(counts) end
        local cool = frame.cooldown
        local numbers = cool and cool.GetCountdownFontString and cool:GetCountdownFontString()
        if numbers and numbers.SetTextScale then numbers:SetTextScale(scale) end
    end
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

-- Hide items the player has none of (profile setting, off by default); off, they stay grayed.
-- Auto flyouts hide them anyway.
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

-- Hide spells the character has not learned (profile setting, off by default); off, they stay grayed.
function F.HidingSpells(flyout)
    local own = F.Own(flyout, "hideSpells")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.hideUnlearned == true
end
function F.SetHidingSpells(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.hideUnlearned = on and true or nil
    F.Apply()
    return true
end
-- A conjured item of none is made by its icon (the flyout's own, else the profile's; off by default): F.MakesItem.
function F.Conjures(flyout)
    local own = F.Own(flyout, "conjure")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.conjure == true
end
function F.SetConjures(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.conjure = on and true or nil
    F.Apply()
    return true
end
-- a flyout set to leave something out: items of none, or spells not learned
function F.Leaves(flyout) return F.Hiding(flyout) or F.HidingSpells(flyout) end
-- The spells learned changed: flyouts that leave out the ones not learned are laid again where they would show others.
function F.Relearned()
    for _, flyout in ipairs(list or {}) do
        -- (a spell that makes a conjured item, learned or lost)
        if not flyout.auto and F.Remade(flyout) then return F.ApplyLater() end
        if not flyout.auto and F.HidingSpells(flyout) and F.Hides(flyout) then
            local held = F.Held(flyout)
            local same = #held == #flyout.entries
            for i = 1, #held do same = same and held[i] == flyout.entries[i] end
            if not same then return F.ApplyLater() end
        end
    end
end

-- While a flyout is edited its hidden items show too, grayed: with its own window open ("window"), in the pad's Edit
-- Flyout ("edit"), and every flyout's while something to drop in one is carried ("carry").
F.bared = {}
function F.Hides(flyout)
    local by = F.bared
    if by.carry or (flyout ~= nil and (by.window == flyout or by.edit == flyout)) then return false end
    return F.Leaves(flyout)
end
-- `what`: the flyout being edited so (for "carry", true), or nil once over. Laid anew only where an item is hidden: at
-- once as it begins, an open flyout staying open; as it ends, once none is open.
function F.SetBare(how, what)
    if F.bared[how] == what then return end
    F.bared[how] = what
    local off = false
    for _, flyout in ipairs(list or {}) do
        if not flyout.auto and F.Leaves(flyout) then
            local want = F.Hides(flyout) and #F.Held(flyout) or #Full(flyout)
            off = off or want ~= #flyout.entries
        end
    end
    if not off then return end
    if not what or InCombatLockdown() then return F.ApplyLater() end
    local shown = open and open.flyout
    F.Apply()
    local unit = shown and F.UnitOf(shown)
    if unit then F.Show(unit.index) end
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

-- Radial style: off the gamepad bars a flyout opens as a strip ("standard") or as a ring of its icons around
-- its button ("button"), at the mouse ("mouse") or at screen center ("center"). The gamepad bars go by "Open around
-- the button in gamepad mode" alone.
F.STYLES = { "standard", "button", "mouse", "center" }
function F.Style(flyout)
    local own = F.Own(flyout, "style")
    if own ~= nil then return own end
    local data = P.Data()
    return data and data.style or "standard"
end
function F.SetStyle(style)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.style = style ~= "standard" and style or nil
    F.Apply()
    return true
end
-- Ring look (a radial flyout, or one around its button in gamepad mode): "forever" round plate, "flyout" the
-- colors of a flyout that opens in a row, "dark" a black plate, "class" a rim in the class color, "gamepad" the
-- game's gamepad wheel, "classic" bar frames on a gold-rimmed plate, "custom" the player's colors (F.RingColor),
-- "none" icons alone. "Round background behind it" turned off (padBare) reads as "none".
F.RINGS = { "forever", "flyout", "dark", "class", "gamepad", "classic", "custom", "none" }
function F.Ring(flyout)
    local own = F.Own(flyout, "ring")
    if own ~= nil then return own end
    local data = P.Data()
    if data and data.ring then return data.ring end
    return data and data.padBare and "none" or "forever"
end
-- Whether a ring opened by its key closes as the key is let go (on unless turned off), or stays open after a tap.
-- Its own word, else the profile's (`ringOpen`: kept open). A ring opened by a click stays open either way.
function F.RingShut(flyout)
    local own = F.Own(flyout, "ringShut")
    if own ~= nil then return own == true end
    local data = P.Data()
    return not (data and data.ringOpen == true)
end
function F.SetRingShut(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    if on then data.ringOpen = nil else data.ringOpen = true end
    F.TellSets()
    return true
end
-- Whether a ring's background has its border (its rim, and the dark band inside one that is seen through): its own
-- word, else the profile's; shown as shipped. The gamepad look's wheel is drawn whole either way.
function F.RingRim(flyout)
    local own = F.Own(flyout, "ringRim")
    if own ~= nil then return own == true end
    local data = P.Data()
    return not (data and data.ringBare == true)
end
function F.SetRingRim(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    if on then data.ringBare = nil else data.ringBare = true end
    F.Apply()
    return true
end
-- Whether a flyout's tooltips have their gray hint lines: its own word, else "Show hints in tooltips"
function F.HintsOn(flyout)
    local own = F.Own(flyout, "hints")
    if own ~= nil then return own == true end
    return P.Hints()
end
-- How far out a ring's icons stand, as a part of the tightest fit (1, as shipped) up to three times it: its own word,
-- else the profile's
F.SPREAD_LOW, F.SPREAD_HIGH = 1, 3
function F.RingSpread(flyout)
    local own = F.Own(flyout, "spread")
    if type(own) == "number" then return math.max(F.SPREAD_LOW, math.min(F.SPREAD_HIGH, own)) end
    local data = P.Data()
    local set = data and data.spread
    if type(set) == "number" then return math.max(F.SPREAD_LOW, math.min(F.SPREAD_HIGH, set)) end
    return 1
end
-- (`later`: kept now and laid out by the caller, as a slider being moved does once it stops)
function F.SetRingSpread(value, later)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not (data and type(value) == "number") then return false end
    value = math.max(F.SPREAD_LOW, math.min(F.SPREAD_HIGH, value))
    if value == 1 then data.spread = nil else data.spread = value end
    if not later then F.Apply() end
    return true
end
-- A ring's center icon: "icons" (the size of its icons, as shipped), "button" (the bar button's size) or "hidden";
-- its own word, else the profile's
F.HUBS = { "icons", "button", "hidden" }
function F.Hub(flyout)
    local own = F.Own(flyout, "hub")
    if own ~= nil then return own end
    local data = P.Data()
    return data and data.hub or "icons"
end
function F.SetHub(value)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    if value == "icons" then data.hub = nil else data.hub = value end
    F.Apply()
    return true
end
-- Whether a ring's middle is its bar button itself: around its button with nothing over it (no plate, no wheel)
function F.HubIsButton(flyout)
    return F.Style(flyout) == "button" and F.Ring(flyout) == "none"
end
-- how far from its middle the center icon reaches (where a gamepad-look wheel's spokes start)
function F.HubReach(flyout)
    if F.HubIsButton(flyout) then return Art.BUTTON / 2 / F.Size(flyout) end
    local hub = F.Hub(flyout)
    if hub == "button" then return Art.BUTTON / 2 / F.Size(flyout) end
    return Art.ICON / 2
end
-- Where a ring flyout's button wears its dots (Art.MARK_ORDER): its own word, else the profile's
function F.RingMark(flyout)
    local own = F.Own(flyout, "ringMark")
    if Art.MARK_WAYS[own] then return own end
    local data = P.Data()
    if data and Art.MARK_WAYS[data.ringMark] then return data.ringMark end
    return "TOPRIGHT"
end
function F.SetRingMark(spot)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    if spot == "TOPRIGHT" then data.ringMark = nil else data.ringMark = spot end
    F.Apply()
    return true
end
-- A flyout's indicator on its button (the arrow of one opening in a row, a ring's dots): "shown", "hover" (with the
-- mouse on its button), "anyhover" (with the mouse on any bar button) or "hidden"; its own word, else the profile's
F.INDICATORS = { "shown", "hover", "anyhover", "hidden" }
F.INDICATOR_OK = { shown = true, hover = true, anyhover = true, hidden = true }
function F.Indicator(flyout)
    local own = F.Own(flyout, "indicator")
    if F.INDICATOR_OK[own] then return own end
    local data = P.Data()
    if data and F.INDICATOR_OK[data.indicator] then return data.indicator end
    return "shown"
end
function F.SetIndicator(value)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not (data and F.INDICATOR_OK[value]) then return false end
    if value == "shown" then data.indicator = nil else data.indicator = value end
    F.Apply()
    return true
end
-- The marks on a flyout's button, drawings alone (in a fight too): a ring's dots where its setting puts them, else
-- the arrow (which stands in for dots a client has no art for). Shown at once or hidden by the setting; one shown on
-- mouseover is as faded as the mouse has it now (unit.markAlpha, F.hoverWatch).
function F.Marks(unit, host, grown)
    local mode = F.Indicator(unit.flyout)
    unit.markHover = (mode == "hover" or mode == "anyhover") and mode or nil
    if not unit.markHover then unit.markAlpha = mode == "shown" and 1 or 0 end
    local alpha = unit.markAlpha or 0
    Art.LayDots(unit.dots, host, unit.radial and alpha > 0, grown, F.RingMark(unit.flyout))
    Art.FadeDots(unit.dots, alpha)
    unit.arrow:SetShown(not unit.radial and alpha > 0)
    unit.arrow:SetAlpha(alpha)
    if unit.markHover then F.hoverWatch:Show() end
end
-- Indicators shown on mouseover, as the game's own hover controls: the mouse has to rest before one fades in, and one
-- stays a moment after the mouse has left before it fades out, so crossing the gaps of a bar changes nothing. Seconds.
F.MARK_REST, F.MARK_STAY, F.MARK_IN, F.MARK_OUT = 0.15, 0.35, 0.15, 0.3
-- how faded one is after `elapsed`: `was` before it, `held` since the mouse came (`wanted`) or left
function F.MarkFade(was, wanted, held, elapsed)
    -- (one still in sight comes back without a rest)
    if wanted and (was > 0 or held >= F.MARK_REST) then return math.min(1, was + elapsed / F.MARK_IN) end
    if not wanted and held >= F.MARK_STAY then return math.max(0, was - elapsed / F.MARK_OUT) end
    return was
end
do
    -- where the mouse is, looked at this often; the fades run at each frame
    local LOOK = 0.05
    local looked, over, onAny = LOOK, nil, false
    local watch = CreateFrame("Frame")
    watch:Hide()
    F.hoverWatch = watch
    -- the flyout whose button, arrow or open flyout the mouse is on, and whether it is on any bar button
    local function Look()
        over = nil
        for f = 1, used do
            local unit = units[f]
            if unit.flyout and unit.host and unit.host:IsVisible() and (unit.host:IsMouseOver()
                or unit.opener:IsMouseOver() or (F.Seen(unit) and unit.menu:IsMouseOver())) then
                over = unit
                break
            end
        end
        local under = not over and GetMouseFoci and GetMouseFoci() or nil
        under = type(under) == "table" and under[1] or nil
        onAny = over ~= nil or (under ~= nil and Bars.IsButton(under))
    end
    local function Fade(unit, elapsed)
        local wanted = (unit.markHover == "hover" and over == unit) or (unit.markHover == "anyhover" and onAny)
        if wanted ~= unit.markWanted then unit.markWanted, unit.markHeld = wanted, 0 end
        unit.markHeld = unit.markHeld + elapsed
        local was = unit.markAlpha or 0
        local alpha = F.MarkFade(was, wanted, unit.markHeld, elapsed)
        if alpha == was then return end
        unit.markAlpha = alpha
        if (alpha > 0) ~= (was > 0) then return F.Marks(unit, unit.host, unit.grown) end
        Art.FadeDots(unit.dots, alpha)
        unit.arrow:SetAlpha(alpha)
    end
    watch:SetScript("OnUpdate", function(self, elapsed)
        looked = looked + elapsed
        if looked >= LOOK then
            looked = 0
            Look()
        end
        local any = false
        for f = 1, used do
            local unit = units[f]
            if unit.flyout and unit.host and unit.markHover then
                any = true
                Fade(unit, elapsed)
            end
        end
        if not any then self:Hide() end
    end)
end
-- Whether a ring has a plate behind it: any look but "none" (the gamepad flyout editor turns that on and off,
-- UI/PadBind.lua)
function F.Plate() return F.Back() and F.Ring() ~= "none" end

-- Background art and its opacity: the profile's, shown and whole by default.
-- A flyout's own setting is one number, the opacity, 0 for none.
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
-- Background opacity drawn on the flyouts as they stand, with no layout.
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
-- The custom look's colors, fill and rim (`part`), each r, g, b and opacity: the profile's `ringColors`, begun
-- as the look that "custom" was picked over.
function F.RingColor(part)
    local data = P.Data()
    local kept = data and data.ringColors and data.ringColors[part]
    local color = kept or Art.PLATES.forever[part]
    return color[1], color[2], color[3], color[4]
end
-- the custom colors told to the art, with the rim's width of the look they began as
function F.RingTell()
    for _, part in ipairs({ "fill", "rim" }) do Art.SetCustom(part, F.RingColor(part)) end
    local data = P.Data()
    Art.PLATES.custom.w = data and data.ringColors and data.ringColors.w or Art.RIM_W
end
-- every plate in the custom look drawn again as it stands
function F.RingPaint()
    F.RingTell()
    for f = 1, used do
        local unit = units[f]
        if unit.flyout and unit.plate and unit.look == "custom" then Art.Relook(unit.plate) end
    end
end
function F.SetRingColor(part, r, g, b, alpha)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data or not Art.PLATES.custom[part] then return false end
    local function Within(value, fallback) return math.max(0, math.min(1, tonumber(value) or fallback)) end
    local colors = data.ringColors or { w = Art.RIM_W }
    for _, each in ipairs({ "fill", "rim" }) do colors[each] = colors[each] or { F.RingColor(each) } end
    colors[part] = { Within(r, 0), Within(g, 0), Within(b, 0), Within(alpha, 1) }
    data.ringColors = colors
    F.RingPaint()
    return true
end
function F.SetRing(ring)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    -- (taken away, the look it had is kept for F.SetPlate to give back)
    local had = F.Ring()
    if ring ~= "none" then data.ringWas = nil elseif had ~= "none" then data.ringWas = had end
    if ring == "custom" and not data.ringColors then
        local from = Art.Plate(had)
        data.ringColors = { fill = { from.fill[1], from.fill[2], from.fill[3], from.fill[4] },
            rim = { from.rim[1], from.rim[2], from.rim[3], from.rim[4] }, w = from.w }
    end
    data.ring = ring ~= "forever" and ring or nil
    data.padBare = nil
    local was = open
    F.Apply()
    -- left open, to see it change
    if was and was.flyout then
        local unit = Run(was.flyout).unit
        if unit then F.Show(unit.index) end
    end
    return true
end
-- the plate on, as it last looked, or off: from the gamepad flyout editor
function F.SetPlate(on)
    if not on then return F.SetRing("none") end
    if not F.Back() then
        local ok, why = F.SetBack(true)
        if not ok then return ok, why end
    end
    if F.Ring() ~= "none" then return true end
    local data = P.Data()
    return F.SetRing(data and data.ringWas or "forever")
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

-- Pick buttons for new flyouts: padCross "opposite", "dpad", "face" or "same"; the D-pad if unset.
-- A saved padFace reads as "face"; `cross` without `dpadFirst` keeps its own. `flyout` nil: a new one.
F.CROSSES = { opposite = true, dpad = true, face = true, same = true }
function F.Cross(flyout)
    local data = P.Data()
    local cross = data and data.padCross
    if cross and F.CROSSES[cross] then return cross end
    if data and data.padFace == true then return "face" end
    if flyout and not flyout.dpadFirst then return "opposite" end
    return "dpad"
end
function F.SetCross(cross)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not (data and F.CROSSES[cross]) then return false end
    -- kept as chosen, the usual one too: once chosen it is every such flyout's, those made before it was the usual too
    data.padCross = cross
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
        local rule = F.Cross(flyout)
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

-- Double press: the flyout's key pressed again while open casts its last pick (profile, off).
-- Secure code has no clock, so it is a second press while open, not a timed double tap.
function F.Twice(flyout)
    local own = F.Own(flyout, "twice")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.twice == true
end
-- Tells the secure code a setting only it uses, rebinding the open flyout's keys; nothing is laid out.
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
-- Autoclose time in whole seconds, 1 to 5, or never (the default, as the game's own flyouts).
-- A saved time above five is held to five.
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
    -- Only the secure code needs the time: nothing is laid out.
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
-- A pick of an icon in an open flyout, by its key or by a mouse button (inKey, inLeft, inRight, inMiddle): "cast"
-- it, as shipped, or "show": it goes on the flyout's button uncast, where that button shows the one used last and
-- no turn or help or harm sets it (ENTRY_WRAP). Its own word, else the profile's.
F.INNER_KEYS = { "inKey", "inLeft", "inRight", "inMiddle" }
F.INNER_DOES = { cast = true, show = true }
F.INNER_TOLD = { inKey = "inkey", inLeft = "inleft", inRight = "inright", inMiddle = "inmiddle" }
-- A pick by a mouse button with Ctrl, Alt or Shift held has its own (inLeftShift, ...): one of those, or "same" for
-- what the click does alone, as shipped. A key with one of them held is another key to the game, so has none.
F.INNER_HELD = { inLeft = true, inRight = true, inMiddle = true }
function F.Inner(flyout, key)
    local held = F.MOD_OF ~= nil and F.MOD_OF[key] ~= nil
    local function Fits(value) return F.INNER_DOES[value] or (held and value == "same") end
    local own = F.Own(flyout, key)
    if Fits(own) then return own end
    local data = P.Data()
    local set = data and data[key]
    if Fits(set) then return set end
    return held and "same" or "cast"
end
function F.SetInner(key, value)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    local held, base = F.MOD_OF[key] ~= nil, F.MOD_BASE[key] or key
    if not (data and F.INNER_TOLD[base] and (not held or F.INNER_HELD[base])) then return false end
    if not (F.INNER_DOES[value] or (held and value == "same")) then return false end
    local shipped = held and "same" or "cast"
    data[key] = value ~= shipped and value or nil
    F.TellSets()
    return true
end
-- every setting of a pick inside: the four, then each mouse button's with each key held
function F.InnerAll()
    local out = {}
    for _, key in ipairs(F.INNER_KEYS) do out[#out + 1] = key end
    for _, mod in ipairs(F.MODS) do
        for _, key in ipairs(F.INNER_KEYS) do
            if F.INNER_HELD[key] then out[#out + 1] = key .. mod end
        end
    end
    return out
end
-- whether any pick of this flyout is set to go on its button
function F.InnerPuts(flyout)
    for _, one in ipairs(F.InnerAll()) do
        if F.Inner(flyout, one) == "show" then return true end
    end
    return false
end
-- whether a pick by that key or button goes on this flyout's button now (`key` nil: by any of them): not on one whose
-- button shows what a turn or help or harm casts next
function F.InnerShows(flyout, key)
    if type(flyout) ~= "table" or (F.KeyCasts and F.KeyCasts(flyout)) then return false end
    if key then return F.Inner(flyout, key) == "show" end
    return F.InnerPuts(flyout)
end
-- Bar button clicks per mouse button: "open", "cast", "win" or "none" (defaults in P.CLICK_DOES).
-- Each with Ctrl, Alt or Shift held (F.MODS) has its own (clickLeftShift, ...), or "same"; with several held, the
-- first in that order.
F.CLICK_KEYS = P.CLICK_DOES
F.CLICK_BUTTONS = { LeftButton = "clickLeft", RightButton = "clickRight", MiddleButton = "clickMiddle" }
F.CLICK_DOES = { open = true, cast = true, turn = true, random = true, win = true, none = true }
F.MODS = { "Ctrl", "Alt", "Shift" }
F.MOD_DOWN = { Ctrl = IsControlKeyDown, Alt = IsAltKeyDown, Shift = IsShiftKeyDown }
-- each setting for a key held: which key, and the setting without it
F.MOD_OF, F.MOD_BASE = {}, {}
for _, mod in ipairs(F.MODS) do
    for key in pairs(F.CLICK_KEYS) do F.MOD_OF[key .. mod], F.MOD_BASE[key .. mod] = mod, key end
    F.MOD_OF["key" .. mod], F.MOD_BASE["key" .. mod] = mod, "keyShown"
    for key in pairs(F.INNER_HELD) do F.MOD_OF[key .. mod], F.MOD_BASE[key .. mod] = mod, key end
end
-- a row's setting with a key held (nil: none)
function F.ModKey(key, mod)
    if not mod then return key end
    return (key == "keyShown" and "key" or key) .. mod
end
function F.Click(flyout, key)
    local held = F.MOD_OF[key] ~= nil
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
    local held = F.MOD_OF[key] ~= nil
    local shipped = held and "same" or F.CLICK_KEYS[key]
    if not (data and shipped and (F.CLICK_DOES[value] or (held and value == "same"))) then return false end
    local was = data[key]
    data[key] = value ~= shipped and value or nil
    -- into or out of casting in turn: each flyout's caster and keys are set afresh
    if was == "turn" or value == "turn" then F.Apply() else F.TellSets() end
    return true
end
-- What a click of this mouse button, with the keys held now, does on the flyout's bar button: "open", "cast", "win" or
-- nil (as HOST_WRAP reads them). A click of any other button opens the flyout.
function F.ClickDoes(flyout, button)
    local key = F.CLICK_BUTTONS[button]
    if not key then return "open" end
    local does = F.Click(flyout, key)
    for _, mod in ipairs(F.MODS) do
        local over = F.MOD_DOWN[mod]() and F.Click(flyout, key .. mod) or "same"
        if over ~= "same" then
            does = over
            break
        end
    end
    if does == "none" then return nil end
    return does
end
-- What a flyout's keybind does with Ctrl, Alt or Shift held: "open" the flyout, "cast" what its button shows (the next
-- in turn of one that casts so), or "same", as shipped: nothing of the addon's, the combination is whatever it is
-- bound to. Its own word, else the profile's.
F.KEY_MOD_DOES = { open = true, cast = true, tap = true, turn = true, random = true, win = true, none = true,
    same = true }
function F.KeyMod(flyout, mod)
    local own = F.Own(flyout, "key" .. mod)
    if F.KEY_MOD_DOES[own] then return own end
    local data = P.Data()
    local set = data and data["key" .. mod]
    return F.KEY_MOD_DOES[set] and set or "same"
end
function F.SetKeyMod(mod, value)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not (data and F.MOD_DOWN[mod] and F.KEY_MOD_DOES[value]) then return false end
    data["key" .. mod] = value ~= "same" and value or nil
    F.Apply()
    return true
end
-- whether a key held with its keybind casts
function F.KeyModCasts(flyout)
    for _, mod in ipairs(F.MODS) do
        local does = F.KeyMod(flyout, mod)
        if does == "cast" or does == "turn" or does == "random" then return true end
    end
    return false
end
-- a click on its button, or its keybind or a click with a key held, is set to cast its icons in turn
function F.Turned(flyout)
    for _, mod in ipairs(F.MODS) do
        if F.KeyMod(flyout, mod) == "turn" then return true end
    end
    for key in pairs(F.CLICK_KEYS) do
        if F.Click(flyout, key) == "turn" then return true end
        for _, mod in ipairs(F.MODS) do
            if F.Click(flyout, key .. mod) == "turn" then return true end
        end
    end
    return false
end
-- Whether anything opens a flyout (nil: one by the settings for every flyout): its keybind, alone or with a key held,
-- a click on its button, the mouse on it, or the mark on its button, unless that is hidden. `pad`: its keybind alone.
function F.CanOpen(flyout, pad)
    -- (set to cast on a tap, its key held opens it)
    local keyed = F.KeyAction(flyout)
    if (keyed == "open" or keyed == "tap") and not (flyout and F.HelpHarm(flyout)) then return true end
    for _, mod in ipairs(F.MODS) do
        local with = F.KeyMod(flyout, mod)
        if with == "open" or with == "tap" then return true end
    end
    if pad then return false end
    for key in pairs(F.CLICK_KEYS) do
        if F.Click(flyout, key) == "open" then return true end
        for _, mod in ipairs(F.MODS) do
            if F.Click(flyout, key .. mod) == "open" then return true end
        end
    end
    if F.Hover(flyout) then return true end
    return F.Indicator(flyout) ~= "hidden"
end
-- Mouse wheel on a show-last flyout's button cycles the shown icon without opening it.
-- Profile setting, off; while on, the wheel skips the camera there. Not for in-turn or help/harm flyouts.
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
-- Keybind casts what the bar button shows instead of opening the flyout (profile, off).
-- Its keys click the flyout's caster (Core/Order.lua: F.KeyShownOn, SHOWN_PICK); clicks still open.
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
    if root:GetAttribute("inturn" .. f) then return end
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
    if type(host) == "table" and not unit.parent and F.WheelOn(unit.flyout) then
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
-- unless turned on, as the game's own flyouts open only on a click. On is true, or the key that must be held as the
-- mouse comes onto it: "SHIFT", "CTRL" or "ALT" (issue 9).
F.HOVER_KEYS = { SHIFT = true, CTRL = true, ALT = true }
local function HoverWord(value)
    if value == true or F.HOVER_KEYS[value] then return value end
    return false
end
function F.Hover(flyout)
    local own = F.Own(flyout, "hover")
    if own ~= nil then return HoverWord(own) end
    local data = P.Data()
    return data ~= nil and HoverWord(data.hover)
end
-- `on`: true, false, or a key of F.HOVER_KEYS
function F.SetHover(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.hover = HoverWord(on) or nil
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

-- Automatically keybind flyouts: icons get keys while open (profile, on).
-- Off, the mouse or controller picks; the flyout's own key opens and shuts it either way.
function F.Bind(flyout) return F.BindSet(flyout) and not (flyout and F.PinOn(flyout)) end
-- the setting itself, whatever keeps the keys from being in use now (F.Pin)
function F.BindSet(flyout)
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
    F.KeysAfresh()
    return true
end
-- Number icons left to right: a flyout that runs to the left has 1 at its left end (profile, off).
function F.FromLeft(flyout)
    local own = F.Own(flyout, "fromLeft")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.fromLeft == true
end
function F.SetFromLeft(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.fromLeft = on and true or nil
    F.KeysAfresh()
    return true
end
-- the keys bound afresh, with none open, and the words on the icons
function F.KeysAfresh()
    if root then
        F.Shut()
        Rebind()
    end
    for f = 1, used do Labels(units[f]) end
end

-- Keep a flyout open after casting: true, or "RightCloses"/"LeftCloses" (profile, off).
-- Told to the secure code alone (ENTRY_WRAP); keys keep it open either way.
F.KEEP_EXCEPT = { RightCloses = true, LeftCloses = true }
local function KeepWord(value)
    if value == true or F.KEEP_EXCEPT[value] then return value end
    return false
end
function F.Keep(flyout)
    local own = F.Own(flyout, "keep")
    if own ~= nil then return KeepWord(own) end
    local data = P.Data()
    return data ~= nil and KeepWord(data.keep)
end
-- `on`: true, false, or a key of F.KEEP_EXCEPT
function F.SetKeep(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.keep = KeepWord(on) or nil
    F.TellSets()
    return true
end

-- Keep a flyout open when another opens (profile, off): several are open at once, picked from with the mouse. Its icons
-- take no keys meanwhile (F.Bind), and those set stay saved.
-- Not for a ring, nor for one around its button on the bars of gamepad mode (F.Pinned).
function F.Pin(flyout)
    local own = F.Own(flyout, "pin")
    if own ~= nil then return own == true end
    local data = P.Data()
    return data ~= nil and data.pin == true
end
function F.Pinned(unit)
    return unit.flyout ~= nil and not unit.radial and not unit.parent and F.Pin(unit.flyout)
end
function F.PinOn(flyout)
    local unit = F.UnitOf(flyout)
    if unit then return F.Pinned(unit) end
    return F.Style(flyout) == "standard" and F.Pin(flyout)
end
function F.SetPin(on)
    if InCombatLockdown() then return false, TEXT.fight end
    local data = P.Data()
    if not data then return false end
    data.pin = on and true or nil
    local shown = open and open.flyout
    F.Apply()
    local unit = shown and F.UnitOf(shown)
    if unit then F.Show(unit.index) end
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
        local entry = unit.flyout and frame and frame.entry
        -- (the same one still keeps how it was used)
        if entry and not (type(unit.flyout.last) == "table" and Same(unit.flyout.last, entry)) then
            unit.flyout.last = Copy(entry)
        end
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

-- Show last used: the bar button shows the last pick's icon, cooldown, count and tooltip (off).
-- The last pick is kept with the flyout (F.KeepLast, F.NoteLast), so it shows at once when turned on.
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
-- A flyout's own `showLast` true or false overrides the setting; nil follows it.
function F.ShowsLast(flyout)
    -- a pick of it set to go on its button (F.Inner): its button shows the one picked last, whatever else is set
    if flyout and F.InnerPuts(flyout) then return true end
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
-- A flyout open whose icons a pick puts on its button (F.Inner): the one its button shows now is lit in it.
function F.Choosing(unit)
    return root ~= nil and unit ~= nil and unit.flyout ~= nil and unit.menu:IsShown() and F.InnerShows(unit.flyout)
end
-- While it is, the icon its button shows now is lit in it. Drawings only.
function F.ChoiceLook()
    if not root then return end
    for f = 1, used do
        local unit = units[f]
        local lit = F.Choosing(unit) and _G[root:GetAttribute("last" .. f) or ""] or nil
        if lit and (not lit:IsShown() or lit:GetAttribute("ffoff")) then lit = nil end
        if unit.chosen and unit.chosen ~= lit then unit.chosen:UnlockHighlight() end
        if lit then lit:LockHighlight() end
        unit.chosen = lit
    end
end
-- The bar button showing the last one used looks as a button holding it: that one's sweep, dimming and number,
-- drawn over the button's own; those of the button (what its slot holds) are put out of sight meanwhile, and
-- given back as they were. Drawings only: in a fight too.
do
    local OWN = { "cooldown", "chargeCooldown", "Count" }
    -- whether sweeps go without numbers, read once for a pass over every button (F.LastLooks)
    local passBare
    -- One record per button: its own drawings before any flyout hid them, and the frames hiding them now.
    -- Frames handed between flyouts at a layout give back the real drawings. On F: no locals to spare.
    F.hushOf = setmetatable({}, { __mode = "k" })
    local function GiveBack(unit)
        local on = unit.hushedOn
        local kept = on and F.hushOf[on]
        -- (frames another has taken the button over from give back nothing: those still keep them out of sight)
        if kept and kept.by == unit then
            for part, alpha in pairs(kept.alphas) do
                local region = on[part]
                if type(region) == "table" and region.SetAlpha then region:SetAlpha(alpha) end
            end
            F.hushOf[on] = nil
        end
        unit.hushedOn, unit.hushed = nil, nil
    end
    -- The bar button is lit while the icon it shows is being cast, as UpdateState lights a slot's action.
    -- The game's light, for the slot's own ability, is overridden and given back. On F: no locals to spare.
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
    -- Green equipped border while the shown icon is worn, as C_ActionBar.IsEquippedAction gives a slot.
    -- The game's word, for the slot's own item, is overridden and given back. On F: no locals to spare.
    F.wornOf, F.wornHooked = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
    -- the border as the game draws it: shown in the game's green (a bar addon's own green, where it gave one, is kept)
    function F.Wear(host, on)
        local border = host.Border
        if type(border) ~= "table" or type(border.Show) ~= "function" or type(border.Hide) ~= "function" then
            return
        end
        F.wearing = true
        if on then
            local r, g, b
            if type(border.GetVertexColor) == "function" then r, g, b = border:GetVertexColor() end
            local green = type(g) == "number" and g > 0.9 and r < 0.1 and b < 0.1
            if not green and type(border.SetVertexColor) == "function" then
                border:SetVertexColor(unpack(Art.WORN_COLOR))
            end
            border:Show()
        else
            border:Hide()
        end
        F.wearing = nil
    end
    -- the game's word on what a bar button's slot holds
    function F.SlotWorn(host)
        local slot = Bars.Slot(host)
        local ask = C_ActionBar and C_ActionBar.IsEquippedAction or IsEquippedAction
        local on = slot and ask and ask(slot)
        return not Hidden(on) and on == true
    end
    function F.FaceWorn(unit, known)
        local host = unit.host
        local border = type(host) == "table" and host.Border or nil
        if type(border) ~= "table" or type(border.Show) ~= "function" or type(border.Hide) ~= "function" then
            border = nil
        end
        local entry = border and not F.wornOff and unit.hushedOn == host and unit.face:IsShown()
            and (known or F.LastEntry(unit)) or nil
        local was = unit.wornHost
        if was and (not entry or was ~= host) then
            -- given back: the border for what its slot holds, as the game has it
            unit.wornHost, unit.worn = nil, nil
            F.wornOf[was] = nil
            F.Wear(was, F.SlotWorn(was))
        end
        if not entry then return end
        local worn = F.EntryWorn(entry)
        -- as it is drawn already, by this (the game's own drawing of it is put right as it comes, below): nothing done
        if unit.wornHost == host and unit.worn == worn and F.wornOf[host] == unit and F.wornHooked[border] then
            return
        end
        unit.wornHost, unit.worn = host, worn
        F.wornOf[host] = unit
        if not F.wornHooked[border] then
            F.wornHooked[border] = true
            local function Again()
                local owner = F.wornOf[host]
                if F.wearing or not (owner and owner.wornHost == host) then return end
                F.Wear(host, owner.worn == true)
            end
            hooksecurefunc(border, "Show", Again)
            hooksecurefunc(border, "Hide", Again)
            if type(border.SetShown) == "function" then hooksecurefunc(border, "SetShown", Again) end
        end
        F.Wear(host, worn)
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
            F.FaceWorn(unit)
            return
        end
        if unit.hushedOn ~= host then
            GiveBack(unit)
            local kept = F.hushOf[host]
            if not kept then
                kept = { alphas = {} }
                for _, part in ipairs(OWN) do
                    local region = host[part]
                    if type(region) == "table" and region.GetAlpha and region.SetAlpha then
                        kept.alphas[part] = region:GetAlpha()
                    end
                end
                F.hushOf[host] = kept
            end
            kept.by = unit
            unit.hushedOn, unit.hushed = host, kept.alphas
            for part in pairs(kept.alphas) do host[part]:SetAlpha(0) end
        end
        -- Sweep and count placed where the button's own are, once per button.
        local own, mark = host.cooldown, host.Count
        if type(mark) ~= "table" or not mark.GetPoint then mark = nil end
        if unit.lookOn ~= host or unit.lookMark ~= mark then
            unit.lookOn, unit.lookMark = host, mark
            cool:ClearAllPoints()
            cool:SetAllPoints(unit.face)
            count:ClearAllPoints()
            -- Hung from the point the button's own number hangs from, sized by its own text. Laid over that number's
            -- box it drew nothing: the box has no size while the slot holds no stack (a spell under an item shown).
            -- A point the game keeps from addon code (in a fight, on some bars) cannot be handed on, nor one of another
            -- addon's that this text may not hang from: the picture's own corner then. A point kept from it is asked
            -- for again at the next showing.
            local point, to, toPoint, x, y
            if mark then point, to, toPoint, x, y = mark:GetPoint(1) end
            local kept = Hidden(point) or Hidden(to) or Hidden(toPoint) or Hidden(x) or Hidden(y)
            local whole = not kept and type(point) == "string" and type(toPoint) == "string" and type(x) == "number"
                and type(y) == "number"
            if not (whole and pcall(count.SetPoint, count, point, to, toPoint, x, y)) then
                count:ClearAllPoints()
                count:SetPoint("BOTTOMRIGHT", unit.face, "BOTTOMRIGHT", -2, 2)
                if kept then unit.lookOn = nil end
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
        unit.faceClear, unit.faceShort = Dim(unit.face, kind, id, unit.flyout)
        Count(count, kind, id)
        count:Show()
        -- What it shows, as the game is asked about it (Casts), kept for the looks of one thing alone below: the icon a
        -- button shows changes only by way of this look (Face runs it), so those need not work it out again.
        -- (and the flyout's record of the one picked last as it stood then: another since, and the whole look is due)
        unit.lookKind, unit.lookId, unit.lookLast = kind, id, unit.flyout and unit.flyout.last
        F.FaceRange(unit, entry)
        -- (a button with no key text has no range to show: its picture's tint alone)
        if not unit.faceRanged then F.FacePaint(unit) end
        F.FaceLit(unit, entry)
        F.FaceWorn(unit, entry)
    end
    -- whether a button's whole look stands, so that one thing of it alone can be drawn anew by what it kept
    local function Kept(unit)
        local host = unit.host
        return host ~= nil and unit.lookKind ~= nil and unit.hushedOn == host and unit.lookOn == host
            and unit.face:IsShown() and unit.flyout ~= nil and unit.lookLast == unit.flyout.last
    end
    -- Looks redrawn by what changed. F.LastDims: dimming alone (the range tint is repainted after).
    -- A button not yet set up for its host gets the whole look.
    function F.LastDims()
        for f = 1, used do
            local unit = units[f]
            if unit.hushedOn then
                if Kept(unit) then
                    unit.faceClear, unit.faceShort = Dim(unit.face, unit.lookKind, unit.lookId, unit.flyout)
                    -- (only where the bars tint an icon out of reach or short of power is there anything to paint
                    -- over the dimming)
                    if unit.faceTinted or (unit.faceFar and F.FarTint()) or (unit.faceShort and F.ShortTint()) then
                        F.FacePaint(unit)
                    end
                else
                    F.LastLook(unit)
                end
            end
        end
    end
    -- Sweeps and counts alone: a cooldown or charge changed (ActionButton.lua redraws on these too).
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
    -- which of them, and of the open flyout's icons, have the green border of an equipped item alone: what is worn
    -- changed
    function F.Worns()
        F.Each(function(unit)
            for _, frame in ipairs(unit.entries) do
                if frame.entry then frame.worn:SetShown(not F.wornOff and F.EntryWorn(frame.entry)) end
            end
        end)
        for f = 1, used do
            local unit = units[f]
            if unit.hushedOn or unit.wornHost then F.FaceWorn(unit) end
        end
    end
    -- For the dev driver's before and after alone: the borders as they were before the bar button's followed the one
    -- it shows (the game's for each button's slot, and none on a flyout's icons).
    function F.WornOff(on)
        F.wornOff = on == true or nil
        F.Worns()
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
    -- Cooldown, usable and bag events batch into one redraw later in the frame, by a frame shown for it.
    -- Only what the frame's events can change is redrawn (F.LOOKS); an unnamed event redraws all.
    local soon = CreateFrame("Frame")
    soon:Hide()
    F.looks = {}
    F.LOOKS = { ACTIONBAR_UPDATE_STATE = "lit", CURRENT_SPELL_CAST_CHANGED = "lit", SPELL_UPDATE_USABLE = "usable",
        SPELL_UPDATE_COOLDOWN = "cool", ACTIONBAR_UPDATE_COOLDOWN = "cool", BAG_UPDATE_COOLDOWN = "cool",
        SPELL_UPDATE_CHARGES = "cool", PLAYER_EQUIPMENT_CHANGED = "worn", UNIT_AURA = "picture",
        UPDATE_SHAPESHIFT_FORM = "picture", ACTIONBAR_SLOT_CHANGED = "picture" }
    -- the bar's own picture can come a moment after the word of the buff: looked at once more
    local again
    local function Again()
        again = nil
        F.Pictures()
    end
    soon:SetScript("OnUpdate", function(self)
        self:Hide()
        local needs = F.looks
        local all, usable, lit, cool, worn = needs.all, needs.usable, needs.lit, needs.cool, needs.worn
        local picture = needs.picture
        needs.all, needs.usable, needs.lit, needs.cool, needs.worn, needs.picture = nil, nil, nil, nil, nil, nil
        if picture and not again then
            again = true
            C_Timer.After(0.2, Again)
        end
        if all then
            F.Each(State)
            F.LastLooks()
            -- (a spell's picture can change with any of those words: pictures only)
            F.Pictures()
            return
        end
        -- (the open flyout's icons: the whole of their look, once, at a word of what can be cast or of a cooldown)
        if usable or cool then F.Each(State) end
        if usable then F.LastDims() end
        if cool then F.LastCools() end
        if lit then F.LastLits() end
        if worn then F.Worns() end
        -- (a macro on the open flyout comes to another spell with a cast or a cooldown too)
        if picture then F.Pictures() elseif lit or usable or cool then F.Each(F.IconPictures) end
    end)
    function F.Looks(event)
        F.looks[event and F.LOOKS[event] or "all"] = true
        soon:Show()
    end
end

-- The icons of one kind given their pictures again: what one shows can change with no laying out (a pet's bar).
function F.Repicture(kind)
    for f = 1, used do
        local unit = units[f]
        for _, frame in ipairs(unit.flyout and unit.entries or {}) do
            if frame.entry and frame.entry.kind == kind then frame.icon:SetTexture(F.Shown(frame.entry)) end
        end
    end
    F.Looks()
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

-- Whether this client's spells have ranks (gone since Cataclysm); rank settings show only where they do.
function F.HasRanks()
    local _, _, _, toc = GetBuildInfo()
    return (tonumber(toc) or 0) < 40000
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
        if Same(flyout.main, main) and not F.OffHere(flyout) then
            -- one asleep on a page of Action Bar 1 out of view gives way to one in view
            if not F.Sleeps(flyout) then return flyout end
            asleep = asleep or flyout
        end
    end
    return asleep
end

-- The flyout an action leads on the named button, laid out there or waiting for its ability.
-- Never one from another button: the same ability elsewhere is that button's own.
function F.OnButton(main, name)
    if not (main and name) then return nil end
    local flyout = F.At(name)
    if flyout and Same(flyout.main, main) then return flyout end
    for _, one in ipairs(list or {}) do
        if one.host == name and Same(one.main, main) and not F.OffHere(one) then return one end
    end
    return nil
end

-- The flyout an action leads on a slot: its button's (bar slot or pad button id), or laid on it.
-- One kept to a page answers for that page's slot alone.
function F.OnSlot(main, slot)
    if not (main and slot) then return nil end
    for _, one in ipairs(list or {}) do
        if Same(one.main, main) and not F.OffHere(one) then
            local pages = F.PageSlots(one)
            if pages then
                -- (its own slot also while it holds the ability no more: lifted onto the cursor, say)
                if (pages[1] or one.slot) == slot then return one end
            else
                local host = Bars.Named(one.host)
                -- (one on a button of the game's own bars that a bar addon took off its bar answers for its own
                -- slot alone: the slot that button says is another's)
                if host and F.Detached(one, host) then host = nil end
                if host and (Bars.Slot(host) == slot or (Bars.Pad(host) and host:GetID() == slot)) then return one end
                if (one.at or one.slot) == slot then return one end
            end
        end
    end
    return nil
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

-- A flyout showing nothing looks like a plain button: an add there makes it anew, own ability first.
-- A flyout that shows icons is left as it is: its own icon taken off by hand stays off.
-- (Told by what it shows when not edited: F.SetBare.)
function F.Bare(flyout)
    local shows = not flyout.auto and F.Leaves(flyout) and F.Held(flyout) or flyout.entries
    if not flyout.main or #shows > 0 then return false end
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
        -- the one led by the same ability on this slot; one on another slot stays that slot's: a new one is made here
        flyout = F.OnSlot(main, Bars.Slot(button))
        -- one asleep on another page of the bar is that page's: this page gets one of its own
        if flyout and F.Sleeps(flyout) then flyout = nil end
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
        flyout = { host = name, main = main, entries = { Copy(main) }, slot = F.SlotOn(button), cross = true,
            dpadFirst = true }
        list[#list + 1] = flyout
    end
    Append(flyout, entry)
    F.Apply()
    return flyout
end

-- Flyouts inside flyouts (off as shipped: F.Nests). An icon of a flyout on the bars may hold a flyout of its own:
-- `entry.nest = { nested = true, side = <the side of the icon it opens from>, entries = { ... } }`, the icon's own
-- ability the first of them. Each is laid on its icon after the bars' own (F.NestLay), opens at a right angle to the
-- flyout it is in, and that one stays open under it (SHUT, SHOW). One deep: a nested flyout holds none.
F.NEST_OVER = 40
do
    function F.Nests()
        local data = P.Data()
        return data ~= nil and data.nests == true
    end
    function F.SetNests(on)
        if InCombatLockdown() then return false, TEXT.fight end
        local data = P.Data()
        if not data then return false end
        data.nests = on and true or nil
        F.Apply()
        return true
    end
    -- the two sides of an icon across the way its flyout runs; none for one around its button, or nested itself
    function F.NestSides(unit)
        local along = Art.SIDES[unit.way]
        if not along or unit.radial or unit.parent then return nil end
        if along.x == 0 then return "LEFT", "RIGHT" end
        return "UP", "DOWN"
    end
    -- the side a nested flyout opens from: its own, or what that side is now that its flyout was turned a quarter
    function F.NestSide(unit, nest)
        local a, b = F.NestSides(unit)
        if not a then return nil end
        if nest.side == a or nest.side == b then return nest.side end
        if nest.side == "LEFT" or nest.side == "UP" then return a end
        return b
    end
    -- A flyout's button as its layout reads it (Bars.Spot); for one nested in an icon, that icon: the way it opens,
    -- and the scale of the flyout it is in.
    function F.SpotOf(unit)
        if not unit.parent then return Bars.Spot(unit.host) end
        local host = unit.host
        local x, y = host:GetCenter()
        return F.NestSide(unit.parent, unit.flyout) or "RIGHT", x or 0, y or 0, host:GetWidth(),
            unit.parent.menu:GetScale(), "nested"
    end
    -- Each nest in step with its icon: the icon's own ability is its first, and one left with a single icon is that
    -- icon alone again.
    function F.NestTidy()
        for _, flyout in ipairs(list or {}) do
            for _, entry in ipairs(Full(flyout)) do
                local nest = entry.nest
                if type(nest) == "table" then
                    local first = type(nest.entries) == "table" and nest.entries[1]
                    if first then
                        entry.kind, entry.id, entry.text = first.kind, first.id, first.text
                        nest.main = Copy(first)
                    end
                    nest.host, nest.slot, nest.nested = nil, nil, true
                    if not first or #nest.entries < 2 then entry.nest = nil end
                elseif nest ~= nil then
                    entry.nest = nil
                end
            end
        end
    end
    -- At each layout, after the bars' own flyouts: every nest of one laid there, on its icon. `taken`: the buttons
    -- that have a flyout, to which each such icon is added.
    function F.NestLay(taken)
        local bars = used
        for f = 1, F.Nests() and bars or 0 do
            local unit = units[f]
            local flyout = unit.flyout
            if flyout and unit.host and not unit.asleep and not flyout.auto and F.NestSides(unit) then
                for i, entry in ipairs(flyout.entries) do
                    local nest, frame = entry.nest, unit.entries[i]
                    if type(nest) == "table" and frame and #nest.entries > 1 then
                        used = used + 1
                        local child = Unit(used)
                        child.flyout, child.host, child.home, child.asleep, child.spare = nest, frame, frame, nil, nil
                        child.parent = unit
                        local state = Run(nest)
                        state.unit, state.lost = child, nil
                        Lay(child)
                        local name = frame:GetName()
                        taken[name] = true
                        root:SetAttribute("nestof" .. used, f)
                        root:SetAttribute("host-" .. name, used)
                        root:SetAttribute("hostof" .. used, name)
                        root:SetAttribute("last" .. used, nil)
                        root:SetAttribute("pslot" .. used, nil)
                        root:SetAttribute("lead" .. used, nil)
                        root:SetAttribute("led" .. used, nil)
                    end
                end
            end
        end
        -- no other is nested: those of the bars, and what is left over
        for f = 1, #units do
            if f <= bars or f > used then
                units[f].parent = nil
                root:SetAttribute("nestof" .. f, nil)
            end
        end
    end
    -- The flyout an icon held, kept out of sight when the icon is taken off or replaced by hand (Backups): as a
    -- flyout of the bars, led by its first.
    function F.NestBin(entry)
        local nest = type(entry) == "table" and entry.nest
        if type(nest) ~= "table" or type(nest.entries) ~= "table" or #nest.entries < 2 then return end
        local kept = { main = Copy(nest.entries[1]), entries = {} }
        for i, one in ipairs(nest.entries) do kept.entries[i] = Copy(one) end
        P.Bin(kept, "icons")
    end
    -- An ability into the flyout of an icon (`own`, an entry of `flyout`), which opens from that side of it. The
    -- icon becomes one where it is none yet, its own ability first.
    function F.Nest(flyout, own, side, entry)
        if InCombatLockdown() then return nil, TEXT.fight end
        if not (list and F.Nests() and type(flyout) == "table" and type(own) == "table" and entry) then return nil end
        if flyout.nested then return nil, TEXT.nestDeep end
        if flyout.auto then return nil, TEXT.auto end
        local nest = own.nest
        if nest then
            if Has(nest, entry) then return nil, TEXT.twice end
            if #nest.entries >= MAX then return nil, TEXT.full end
        else
            if Same(own, entry) then return nil, TEXT.twice end
            nest = { nested = true, side = side, entries = { Copy(own) } }
            own.nest = nest
        end
        nest.entries[#nest.entries + 1] = Copy(entry)
        F.Apply()
        return nest
    end
end

-- Adds to the flyout an action leads, making one if needed. `button` is where
-- the lead sits when that is known; without one the flyout finds its button.
function F.StackLed(main, entry, button)
    if InCombatLockdown() then return nil, TEXT.fight end
    if not (list and main and entry) then return nil end
    if Same(main, entry) then return nil, TEXT.twice end
    local name = button and button:GetName()
    -- on a button named, that button's own flyout or a new one there (F.OnButton); with none named, the one the
    -- action leads wherever it is
    local flyout
    if name then flyout = F.OnButton(main, name) else flyout = F.Of(main) end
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
        flyout = { host = name or "", main = Copy(main), entries = { Copy(main), Copy(entry) },
            cross = true, dpadFirst = true }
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
    frame.icon:SetTexture(F.Shown(new))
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
function F.Refused(why)
    ns.Warn(TEXT[why] or TEXT.fight)
    Tell("refused", why)
end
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
    F.NestBin(old)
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
function F.Dropped(frame, own)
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
    -- locked: only one of its own icons, carried off it, is taken back (`own`: told so by UI/Move.lua, which took it
    -- off first)
    if not had and own ~= true and F.Locked(flyout) then return ns.Warn(TEXT[F.LockedBy(flyout)]) end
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
    -- (the one that gave way: on the cursor by the game's doing at a drop, by F.ClickSet at a click)
    F.gone = old
    frame.entry = new
    frame.icon:SetTexture(F.Shown(new))
    pending = true
    if not InCombatLockdown() then return F.Settle() end
    State(unit)
    ns.Log(("in a fight %s took the place of %s in the flyout on %s (%s)"):format(Name(new), Name(old),
        tostring(flyout.host), F.Along(part)))
    Tell("swapped", unit, i)
end

-- Gone from Your Flyouts, and so from every character's bars, by the player's own hand only: `why` is one of
-- P.HANDS, and anything else is refused, the flyout kept (P.Remove: NEVER WIPED, Core/Profiles.lua). True when it
-- went.
-- `before`: what it was before the change that did away with it, kept out of sight instead (P.Bin)
local function Forget(flyout, why, before)
    if not P.Remove(flyout, why, before) then return false end
    for i = #list, 1, -1 do
        if list[i] == flyout then table.remove(list, i) end
    end
    run[flyout] = nil
    return true
end
-- Deleted, from its window: gone from Your Flyouts and every character's bars; its button keeps its ability
function F.Delete(flyout)
    if InCombatLockdown() then return false, TEXT.fight end
    if not flyout then return false end
    local gone = Forget(flyout, "x")
    F.Apply()
    return gone
end
-- off this character's bars by the player's own hand (one of P.HANDS); still in Your Flyouts, to be put on a bar
-- again from there. Refused for any other word: it stays on the bars (false).
function F.Unplace(flyout, why)
    -- one made on the bars since the last look is in the library first: off the bars, it is kept there
    P.Adopt(flyout)
    if not P.TakenOff(flyout, why) then return false end
    for i = #list, 1, -1 do
        if list[i] == flyout then table.remove(list, i) end
    end
    run[flyout] = nil
    return true
end
-- for a flyout whose kind is done away with (one of the player's own that fills itself)
F.Forget = Forget
-- Its icons taken out by hand until none but its button's own is left (`why`: "icons"; `before`: what it was): it is
-- no flyout any more here, and is deleted, unless another character has it on its bars, where it stays: then it is
-- off these bars only, kept in Your Flyouts, as one let go of is (F.Discard).
function F.Done(flyout, why, before)
    if P.ElsewhereOnBars(flyout) then return F.Unplace(flyout, why) end
    return Forget(flyout, why, before)
end

-- A flyout's ability carried off its button is in the hand: set down on a button, the flyout follows.
-- Let go elsewhere, with no button holding it, the flyout is removed; other ways off the bars keep it.
local inHand = {}
local LET_GO = 0.2
-- Picked up in Edit Action Bar under the pad: handled as lifted by hand (F.Follow, F.Discard).
-- The button it came off (`slot`) is left out of `apart`: put back there, it is on its button again.
function F.Apart(flyout, slot)
    if not (flyout and flyout.main) then return end
    local apart = Bars.Holders(flyout.main, Bars.Known() or Bars.All(true))
    for name in pairs(apart) do
        local button = Bars.Named(name)
        local picked = button and (Bars.Slot(button) == slot or (Bars.Pad(button) and button:GetID() == slot))
        if name == flyout.host or picked then apart[name] = nil end
    end
    Run(flyout).apart = apart
end
-- with its ability on no button at all, in view or not, the flyout is removed; true when it was
-- `why`: the player's hand that did away with it (one of P.HANDS: "letgo", "unbind"); with any other the flyout stays.
-- `keep`: what took it off chose no deleting (the game's Edit Action Bar left with its ability held): off these bars,
-- kept in Your Flyouts.
function F.Discard(flyout, why, keep)
    if InCombatLockdown() or not (list and flyout and flyout.main) then return false end
    -- one on this character's bars, not one taken off them since
    local mine = false
    for _, own in ipairs(list) do mine = mine or own == flyout end
    if not mine then
        inHand[flyout] = nil
        return false
    end
    -- Set down on a button that lacked the ability when lifted (`apart`): the flyout goes there.
    -- Read off the button's bar: the game hides its own empty buttons. While bars are hidden, holders keep it.
    local apart = Run(flyout).apart or {}
    local host = Bars.Named(flyout.host)
    local bar = host and host:GetParent()
    local away = host ~= nil and not (bar and bar:IsVisible())
    -- Searched among known buttons: a drop by hand changes no bar, so no walk of every frame.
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
    -- Picked from Your Flyouts and let go of with no button to take it: never deleted, nor taken off bars it was on.
    -- One that was on these bars is back where it was; one that was not is off them again, in Your Flyouts as before.
    local was = Run(flyout).was
    if was then
        Run(flyout).was = nil
        if was.placed then
            flyout.host, flyout.slot, flyout.at = was.host, was.slot, was.at
            if was.off then F.LeaveSpec(flyout) end
            Run(flyout).lost, Run(flyout).sought = nil, nil
        else
            P.TakenOff(flyout, "letgo")
            for i = #list, 1, -1 do
                if list[i] == flyout then table.remove(list, i) end
            end
            run[flyout] = nil
        end
        F.Apply()
        return false
    end
    -- Another talent spec of this character has it on its bars: off this spec's alone.
    if P.HANDS[why] and F.LeaveSpec(flyout) then
        ns.Log(("the button of %s was done away with in spec %s: its flyout is kept for the other")
            :format(Name(flyout.main), tostring(F.Spec())))
        F.Apply()
        return true
    end
    -- Off this character's bars: kept in Your Flyouts while another character has it, else deleted.
    -- Auto kinds, one flyout for every character, follow the same rule.
    if keep or P.ElsewhereOnBars(flyout) then
        ns.Log(("the button of %s was done away with: its flyout is off these bars, kept in Your Flyouts (%s)")
            :format(Name(flyout.main), keep and "no deleting chosen" or "another character's bars have it"))
        if not F.Unplace(flyout, why) then return false end
    else
        ns.Log(("the button of %s was done away with: its flyout is on no character's bars, and is deleted")
            :format(Name(flyout.main)))
        if not Forget(flyout, why) then return false end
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
    -- Where it was, for a let go with no button to take it (F.Discard). Picked again while in the hand still, where it
    -- was before the first pick stays.
    if not (state.was and flyout.host == nil) then
        state.was = { placed = placed, host = flyout.host, slot = flyout.slot, at = flyout.at,
            off = F.OffHere(flyout) }
    end
    F.EnterSpec(flyout)
    flyout.host, flyout.slot, flyout.at = nil, nil, nil
    state.apart, state.sought, state.lost = apart, "hand", true
    inHand[flyout] = true
    F.Apply()
    return true
end

-- A slot changed: a flyout's ability now on the cursor and no longer on its button was lifted off it.
-- Not while the pad's bind dialog is up: that one lifts and holds abilities itself, with choices of
-- its own still to come (add to the flyout, swap out), and says for itself when a button is unbound.
-- `slot`: the action slot that changed (ACTIONBAR_SLOT_CHANGED)
local function Lifted(slot)
    for _, still in ipairs(stills) do
        if still() then return end
    end
    local carried = ns.Drop and ns.Drop.Carried()
    -- Logs a flyout's button that lost the flyout's ability, with what the cursor holds then.
    do
        local kind, a, _, c, d = GetCursorInfo()
        for _, flyout in ipairs(kind and list or {}) do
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
            -- (a button of the game's own bars that a bar addon took off its bar lifts nothing: F.Detached)
            if held and F.Detached(flyout, held) then held = nil end
            -- Also when an ability dropped on the button put the old one on the cursor: the flyout goes with it.
            -- Only off its own button: the same ability carried in from the spellbook lifts nothing.
            if not (held and Bars.Holds(held, flyout.main)) and F.OwnSlot(held, slot) then
                local gone = false
                if not inHand[flyout] then
                    -- the cursor carries what the button showed, the flyout's own from here on (F.Carry)
                    gone = select(2, F.Carry(flyout)) == true
                    -- Buttons holding the ability already are passed over (F.Follow); only known ones are searched.
                    Run(flyout).apart = Bars.Holders(flyout.main, Bars.Known())
                end
                -- left with nothing on the cursor by no hand of the player's: it waits, as one whose ability
                -- left the bars by no hand
                if not gone then inHand[flyout] = true end
            end
        end
    end
end
-- Whether `slot` (the one that changed) is `button`'s own: a slot of its bar, or a pad button's id. A button not known
-- is none; with no slot named, any known button is.
function F.OwnSlot(button, slot)
    if not button then return false end
    if type(slot) ~= "number" or slot <= 0 then return true end
    return Bars.Slot(button) == slot or (Bars.Pad(button) and button:GetID() == slot) or false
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
            F.Discard(flyout, "letgo")
        end
    end
end

-- What the cursor carries: `held`, once seen on it still a moment after it was picked up; `ended`, when it was let go
-- of. Bars put back by code (a talent loadout's, a bar saver's) pick up and set down at once; a hand never does.
F.HAND_PUT, F.HAND_HELD = 0.2, 0.05
function F.HandSeen()
    local now, what, hand = GetTime(), ns.Drop and ns.Drop.Carried(), F.handHas
    -- as a drop begins the client names the spell carried 0: no other spell, the same drag still
    if what and what.id == 0 then return end
    if what then
        -- told empty and full again within one moment: the same drag still
        if hand and hand.ended and now - hand.ended < F.HAND_HELD and Same(hand.what, what) then hand.ended = nil end
        if not hand or hand.ended or not Same(hand.what, what) then
            hand = { what = what }
            F.handHas = hand
            C_Timer.After(F.HAND_HELD, function()
                local still = F.handHas == hand and not hand.ended and ns.Drop.Carried()
                if still and Same(still, hand.what) then hand.held = true end
            end)
        end
    elseif hand and not hand.ended then
        hand.ended = now
        -- let go of: the slots are read at once and a moment on, however late the client tells of them
        if hand.held then
            for _, after in ipairs({ 0, F.HAND_HELD }) do
                C_Timer.After(after, function()
                    if F.handHas == hand and hand.ended then F.PutPlain(nil, nil, hand.what) end
                end)
            end
        end
    end
end
function F.ByHand(what)
    local hand, now = F.handHas, GetTime()
    return hand ~= nil and hand.held == true and hand.ended ~= nil and Same(hand.what, what)
        and now - hand.ended <= F.HAND_PUT
end
-- A flyout off its button, waiting: its ability dragged onto a slot of its own by hand is a plain button there, and
-- the flyout is off these bars, kept in Your Flyouts. Put there by no hand, the flyout is back (F.Follow).
-- `slot`: the one it was put on, nil for any of its own; `sure`: a hand's for certain (the pad's dialog); `what`: what
-- a hand has just let go of. Settled in F.PlainNow, after a fight if in one.
function F.PutPlain(slot, sure, what)
    if not (ready and list) then return end
    local hand, now = F.handHas, GetTime()
    for _, flyout in ipairs(list) do
        local state, main = Run(flyout), flyout.main
        local waits = state.lost
        -- its slot told of while the cursor is not empty yet: remembered, should it be laid there before the let go
        if slot and waits and main and hand and hand.held and not hand.ended and Same(hand.what, main) then
            state.near = now
        elseif what and state.near and hand and hand.ended and hand.ended - state.near <= F.HAND_HELD then
            waits = true
        end
        if main and not flyout.auto and waits and not state.plain
            and (sure or (what and Same(what, main)) or F.ByHand(main)) then
            local on
            local slots = { flyout.at or flyout.slot or false }
            for _, at in ipairs(type(flyout.stood) == "table" and flyout.stood or {}) do slots[#slots + 1] = at end
            for _, at in ipairs(slots) do
                if at and (slot == nil or slot == at) and Bars.HoldsAt(at, main) then on = on or at end
            end
            local free = state.sought ~= "hand" and not state.was and not inHand[flyout] and not F.OffHere(flyout)
            ns.Log(("put by hand: %s waits; on its slot %s; free %s (sought %s, was %s, in hand %s, off %s)"):format(
                Name(main), tostring(on), tostring(free), tostring(state.sought), tostring(state.was ~= nil),
                tostring(inHand[flyout]), tostring(F.OffHere(flyout))))
            if on and free then
                state.plain = true
                if not moved then
                    moved = "slot"
                    C_Timer.After(0.1, F.Sync)
                end
            end
        end
    end
end
function F.PlainNow()
    if InCombatLockdown() then return false end
    local went = false
    for i = #(list or {}), 1, -1 do
        local flyout = list[i]
        local state = Run(flyout)
        if state.plain then
            state.plain = nil
            ns.Log(("%s was put on its slot by hand: a plain button there, its flyout is off these bars, kept in Your "
                .. "Flyouts"):format(Name(flyout.main)))
            went = F.LeaveSpec(flyout) or F.Unplace(flyout, "plain") or went
        end
    end
    return went
end

-- takes an entry out; one left with only its lead goes
function F.Remove(flyout, i)
    if InCombatLockdown() then return false, TEXT.fight end
    if not (list and flyout and flyout.entries[i]) then return false end
    if flyout.auto then return false, TEXT.auto end
    local shown = open ~= nil and open.flyout == flyout
    -- (one nested in an icon ends as that icon alone again: F.NestTidy)
    local gone = not flyout.nested and F.Ends(flyout, i)
    -- what it was, the icon taken out among it, is what is kept out of sight when it goes
    local before = gone and P.Keep(flyout) or nil
    local entry = table.remove(flyout.entries, i)
    for place = #(flyout.all or {}), 1, -1 do
        if flyout.all[place] == entry then table.remove(flyout.all, place) end
    end
    -- (an icon taken off with a flyout of its own: that is kept out of sight, as a flyout taken off is)
    if not gone then F.NestBin(entry) end
    if gone then F.Done(flyout, "icons", before) end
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

-- an icon put in a place its spell's ranks, kept in order, did not leave it: said, not just done
function F.RankedBack(flyout, entry, at)
    if flyout.entries[at] ~= entry and F.Ranked(flyout) then ns.Warn(TEXT.ranked) end
end
-- two icons of a flyout trade places, each with its own key
function F.Swap(flyout, a, b)
    if InCombatLockdown() then return false, TEXT.fight end
    local entries = flyout and flyout.entries
    if not (list and entries and entries[a] and entries[b]) then return false end
    if flyout.auto then return false, TEXT.auto end
    if a == b then return true end
    local shown = open ~= nil and open.flyout == flyout
    local put = entries[a]
    entries[a], entries[b] = entries[b], put
    Mirror(flyout)
    F.Apply()
    F.RankedBack(flyout, put, b)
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
    local put = table.remove(entries, from)
    table.insert(entries, to, put)
    Mirror(flyout)
    F.Apply()
    F.RankedBack(flyout, put, to)
    -- still open: it was being arranged
    local unit = shown and Run(flyout).unit
    if unit then F.Show(unit.index) end
    return true
end

-- by code, out of a fight only: code clicks are refused
-- For the dev addon's tests, out of a fight: the code a click or a key on icon `i` of an open flyout runs at its
-- release, run as for `button` ("LeftButton", "RightButton", "MiddleButton", "Key"). No click is made and nothing is
-- cast. Gives "kept" where that code put the icon on the flyout's button, "cast" where it left the click to the game.
function F.PickAs(unit, i, button)
    local icon = unit and unit.entries and unit.entries[i]
    if InCombatLockdown() or not root or not icon then return nil end
    local name = icon:GetName()
    root:Execute(("local owner = self\nlocal self = owner:GetFrameRef(%q)\nlocal button, down = %q, false\n"
        .. "armed, put = %q, nil\n"):format(name, button, name) .. ENTRY_WRAP)
    root:Execute("self:SetAttribute(\"fftried\", put or false)")
    return root:GetAttribute("fftried") == name and "kept" or "cast"
end

function F.Show(index)
    if InCombatLockdown() or not root or index > used then return false end
    root:Execute(("local owner, mine = self, %d\nnextup = mine\n"):format(index) .. SHUT .. SHOW .. BIND)
    return true
end

-- `unit`: that one, kept open beside others (F.Pin) or not; none: the open one
function F.Shut(unit)
    if InCombatLockdown() or not root then return false end
    if unit and open ~= unit then
        root:Execute(("local owner, mine = self, %d\n"):format(unit.index) .. F.CLOSE)
        return true
    end
    root:Execute("local owner = self\n" .. SHUT .. BIND)
    return true
end

local function Sync()
    if not ready or paused then return end
    -- a layer of keys is held: what the keys and bars say now is its doing, and passes
    if LayerHeld() then return end
    if late and GetTime() >= quiet then late, rekey = nil, true end
    F.Follow()
    F.Reshape()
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
    -- its keybind set to its window or to nothing: its arrow by that name
    local named = root and root:GetAttribute("kbtn" .. unit.index)
    if named then return OPENER .. unit.index, named end
    -- (its keybind set to cast on a tap: by a key's own name, F.TAP)
    local how = root and root:GetAttribute("keytap" .. unit.index) and "fk0" or "LeftButton"
    for _, pick in ipairs(unit.picks or {}) do
        if pick.key == key or pick.pad == key then how = "tap" end
    end
    return OPENER .. unit.index, how
end

F.Sync = Sync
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
    -- Macro list changes shift places: relay flyouts holding a macro only where what they read changed.
    -- UPDATE_MACROS fires for any macro, and some addons rewrite their own at every fight's end.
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
    ACTIONBAR_UPDATE_STATE = true, CURRENT_SPELL_CAST_CHANGED = true,
    -- what is worn changed: the green border of an equipped item (F.FaceWorn)
    PLAYER_EQUIPMENT_CHANGED = true }
for event in pairs(STATE_EVENTS) do pcall(events.RegisterEvent, events, event) end
-- the player's buffs and forms: a spell's picture on the bar can change with them (an aspect that is on)
pcall(events.RegisterUnitEvent, events, "UNIT_AURA", "player")
pcall(events.RegisterEvent, events, "UPDATE_SHAPESHIFT_FORM")
-- the character's spells changed (one learned, a talent taken or given up): which it has not got is asked anew
for _, event in ipairs({ "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED",
    "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_COMBAT_CONFIG_CHANGED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, on)
    -- a word that an item's data has come: of an item this asked for alone (other addons ask of thousands)
    if event == "ITEM_DATA_LOAD_RESULT" and not F.awaited[on] then return end
    if event == "GET_ITEM_INFO_RECEIVED" and not F.awaited[on] then return end
    if event == "ACTIONBAR_SLOT_CHANGED" then
        F.Looks(event)
        F.HandSeen()
        if type(on) == "number" and on > 0 then F.PutPlain(on) end
        if ready and list and #list > 0 then Lifted(on) end
        if ready and list and #list > 0 and not moved then
            -- what a slot holds changed, not the bars: F.Follow looks through the buttons it knows
            moved = "slot"
            C_Timer.After(0.1, Sync)
        end
    elseif event == "CVAR_UPDATE" then
        if on == "enableMouseoverCast" then CastSettings() end
    elseif event == "CURSOR_CHANGED" then
        F.HandSeen()
        if next(inHand) then C_Timer.After(LET_GO, LetGo) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        F.CatchRest()
        F.PeekRest()
        if pending then F.Settle() end
        CastSettings()
        if F.respell then F.Respell() end
        -- the buffs can be read again
        F.Looks("UNIT_AURA")
        F.AwayFight(false)
        -- what was let go of in the fight is settled now
        if next(inHand) then C_Timer.After(LET_GO, LetGo) end
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- the last moment it can be set: nothing is placed in a fight
        if root then root:SetAttribute("carrying", nil) end
        CastSettings()
        -- and the last moment a flyout can be laid for where its bar is now
        F.Follow()
        -- and the frames that take what is let go on a plain button's plus
        F.CatchArm()
        F.PeekArm()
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
        F.HandSeen()
        -- whether the bars are moved before or after this is told is not ours to know: looked at twice
        C_Timer.After(0, Layers)
        C_Timer.After(0.2, Layers)
        -- the cursor holds no ability any more: one lifted off a flyout's button was set down or let go of
        if event == "ACTIONBAR_HIDEGRID" and next(inHand) then C_Timer.After(LET_GO, LetGo) end
    elseif event == "PLAYER_LOGOUT" then
        -- what is saved is the whole of each flyout, with what was picked last from it
        F.KeepLast()
        F.UpsKeep()
        Whole(list)
    elseif event == "UPDATE_BINDINGS" then
        -- the key Mouseover Cast wants held is saved with the bindings
        CastSettings()
        if ready and used > 0 then
            if GetTime() >= quiet then rekey = true else late = true end
        end
        -- the game's bars relabel on this too
        sought = nil
        F.Each(Labels)
    elseif event == "ITEM_DATA_LOAD_RESULT" or event == "GET_ITEM_INFO_RECEIVED" then
        -- an item drawn before its data came: drawn again now
        F.awaited[on] = nil
        F.Looks()
    elseif event == "ACTIVE_TALENT_GROUP_CHANGED" or event == "PLAYER_SPECIALIZATION_CHANGED"
        or event == "ACTIVE_COMBAT_CONFIG_CHANGED" then
        -- the bars of another spec: each flyout is looked at again
        F.specAt = GetTime()
        if ready and list and not moved then
            moved = "slot"
            C_Timer.After(0.1, Sync)
        end
    elseif event == "SPELLS_CHANGED" or event == "PLAYER_TALENT_UPDATE" then
        if next(F.unlearned) then F.unlearned = {} end
        Bars.MakersChanged()
        F.Respell()
        F.Looks()
        F.Relearned()
    elseif STATE_EVENTS[event] or event == "UNIT_AURA" or event == "UPDATE_SHAPESHIFT_FORM" then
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
    F.UpsBack()
    P.OnChange(function()
        F.Load()
        if ready then F.Settle() end
    end)
    -- What comes later is asked for first: whatever the first lay runs into, the bars are still
    -- followed and the addon still becomes ready.
    -- bars are still being placed: laid again if one moved
    for step = 1, 11 do C_Timer.After(step * 0.25, F.Follow) end
    for _, at in ipairs(F.LATE) do C_Timer.After(at, F.LookLate) end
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
