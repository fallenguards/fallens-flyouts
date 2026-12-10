local _, ns = ...
-- luacheck: read globals InCombatLockdown KeybindFrames_InQuickKeybindMode GameTooltip
-- luacheck: read globals CreateKeyChordStringUsingMetaKeyState IsKeyPressIgnoredForBinding QuickKeybindFrame
-- luacheck: read globals IsAltKeyDown IsControlKeyDown IsShiftKeyDown CreateFrame GetTime geterrorhandler
-- luacheck: read globals hooksecurefunc

-- An icon's own key inside its flyout: on the addon's settings page, a click on the icon's key and then
-- the key (K.Listen); or in the game's Quick Keybind Mode, a hover over the icon and the key. Nothing
-- here touches the game's key bindings: a flyout's keys count only while it is open.
local K = {}
ns.Keys = K
local F = ns.Flyouts

local TEXT = {
    press = "Press a key to pick this with.",
    reset = "Backspace gives it its own key back.",
}
-- keys that only go with another key
local ALONE = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, LMETA = true,
    RMETA = true, UNKNOWN = true }
-- these give an icon its place's key and pad button back
local RESET = { BACKSPACE = true, DELETE = true }

local hooked = false
local hovered

local function Quick()
    return KeybindFrames_InQuickKeybindMode ~= nil and KeybindFrames_InQuickKeybindMode() == true
end

-- whether a hover and a press set a key right now
function K.On()
    if InCombatLockdown() then return false end
    return Quick()
end

-- the key with the modifiers held, in the game's own order
local function Chord(key)
    if CreateKeyChordStringUsingMetaKeyState then return CreateKeyChordStringUsingMetaKeyState(key) end
    return (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
        .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
end

local function Tip(frame)
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    GameTooltip:SetText(TEXT.press)
    GameTooltip:AddLine(TEXT.reset, 1, 1, 1, true)
    GameTooltip:Show()
end

-- The mouse wheel is a key too, as in the game's own key menus (MOUSEWHEELUP and MOUSEWHEELDOWN). A frame hears
-- the wheel only while it has a script for it, and keeps it then from what lies under it (the page's scrolling,
-- the camera's zoom): so a frame is given one only while a key is being set on it, as the game gives its own bar
-- buttons one only in its Quick Keybind Mode (QuickKeybind.lua, UpdateMouseWheelHandler).
-- His words (2026-12-03): "obviously if someone wants to bind mouse scroll to something, they should be able to."
local function Hear(frame, on)
    if type(frame) ~= "table" or type(frame.SetScript) ~= "function" then return end
    if on then
        frame:SetScript("OnMouseWheel", function(self, turn) K.Turned(self, turn) end)
    else
        frame:SetScript("OnMouseWheel", nil)
    end
end
-- the icon hovered in the game's mode that hears the wheel now; never left so into a fight
local wheeled
local function Deaf()
    if wheeled and not InCombatLockdown() then
        Hear(wheeled, false)
        wheeled = nil
    end
end

function K.Leave()
    hovered = nil
    F.Binding(false)
    Deaf()
end

-- The game's Cancel in its Quick Keybind Mode puts its own bindings back as they were saved (the window's
-- CancelBinding loads them again), and its Okay keeps them. An icon's own key is the addon's, and counts from
-- the moment it is pressed: what a flyout's keys were before the first change made in the mode is kept here,
-- put back at Cancel and let go of at Okay.
-- His words (2026-12-03): "when editing flyout binds via quick keybind mode, it doesn't respect hitting
-- \"cancel\" on the quick mode. like it doesn't actually cancel whatever rebinding done in it."
local before = {}
function K.Kept()
    for flyout in pairs(before) do before[flyout] = nil end
end
function K.Cancel()
    local count = 0
    for flyout, kept in pairs(before) do
        F.SetKeys(flyout, kept)
        count = count + 1
    end
    K.Kept()
    ns.Log(("keys: the game's mode was cancelled: the keys of %d flyouts are as they were before it"):format(count))
end

-- a key or pad button pressed over the hovered icon
function K.Pressed(key, pad)
    local frame = hovered
    ns.Log(("keys: %s %s over %s"):format(pad and "pad button" or "key", tostring(key),
        frame and tostring(frame:GetName()) or "nothing"))
    if not (frame and frame.flyout and K.On()) then return K.Leave() end
    if ALONE[key] or (IsKeyPressIgnoredForBinding and IsKeyPressIgnoredForBinding(key)) then return end
    local flyout, i = frame.flyout, frame.entryIndex
    before[flyout] = before[flyout] or F.Keys(flyout)
    if RESET[key] then
        F.SetKey(flyout, i, nil, false)
        F.SetKey(flyout, i, nil, true)
    elseif pad then
        F.SetKey(flyout, i, key, true)
    else
        F.SetKey(flyout, i, Chord(key), false)
    end
end

-- FROM THE SETTINGS PAGE. His words (2026-11-23): "we seem to have completely removed the ability for
-- people to rebind flyouts individually without using the quick keybind mode....???? why does our
-- settings menu not allow for this?" The page lists a flyout's icons, each with its key; a click on a
-- key waits here for the next key pressed, which becomes that icon's own. The key is read by a typing
-- box that holds the keyboard while it waits (no frame of the addon's takes the keyboard otherwise). It
-- lets go at the key, at Escape, at a mouse click anywhere but on the waiting key (a key pressed later,
-- to walk on, must not be taken for it), when the page is put away (it is a part of the page) and in a
-- fight.
local SPECK = 1
-- typed characters whose key has another name
local NAMED = { [" "] = "SPACE" }
local waiting, catcher
local keyAt = 0

-- what is being waited for: { flyout, i }, or nil
function K.Waiting() return waiting end
function K.Box() return catcher end

function K.Stop()
    local was = waiting
    waiting = nil
    if catcher then
        catcher:ClearFocus()
        catcher:Hide()
    end
    -- the key that waited leaves the wheel to the page again
    if was then Hear(was.button, false) end
    if was and was.done then was.done() end
end

local function Take(key, pad)
    local w = waiting
    if not w then return end
    if ALONE[key] or (IsKeyPressIgnoredForBinding and IsKeyPressIgnoredForBinding(key)) then return end
    local ok, why
    if w.spot then
        -- spot i of every flyout, as the game's key menu sets it
        local Binds = ns.Binds
        if RESET[key] then
            ok, why = Binds.SetPick(w.i, nil, pad)
        else
            ok, why = Binds.SetPick(w.i, pad and key or Chord(key), pad)
        end
        ns.Log(("keys: %s %s for spot %d of every flyout, from the settings: %s"):format(pad and "pad button" or "key",
            tostring(key), w.i, ok and "set" or tostring(why)))
        if not ok and why then ns.Warn(why) end
        return K.Stop()
    end
    if RESET[key] then
        F.SetKey(w.flyout, w.i, nil, true)
        ok, why = F.SetKey(w.flyout, w.i, nil, false)
    elseif pad then
        ok, why = F.SetKey(w.flyout, w.i, key, true)
    else
        ok, why = F.SetKey(w.flyout, w.i, Chord(key), false)
    end
    ns.Log(("keys: %s %s for icon %d of the flyout on %s, from the settings: %s"):format(pad and "pad button" or "key",
        tostring(key), w.i, tostring(w.flyout.host), ok and "set" or tostring(why)))
    if not ok and why then ns.Warn(why) end
    K.Stop()
end

local function Catcher(owner)
    -- It is a part of whatever asked for the wait: the settings page, or the icon window (its Advanced side). A
    -- box left on the page it was first made for could take no key while that page was away.
    if catcher then
        catcher:SetParent(owner)
        catcher:ClearAllPoints()
        catcher:SetPoint("TOPLEFT", owner, "TOPLEFT")
        return catcher
    end
    catcher = CreateFrame("EditBox", nil, owner)
    catcher:Hide()
    catcher:SetAutoFocus(false)
    catcher:SetFontObject("GameFontNormal")
    catcher:SetSize(SPECK, SPECK)
    catcher:SetAlpha(0)
    catcher:SetPoint("TOPLEFT", owner, "TOPLEFT")
    catcher:SetScript("OnKeyDown", function(self, key)
        keyAt = GetTime()
        self:SetText("")
        if key ~= "ESCAPE" then xpcall(Take, geterrorhandler(), key, false) end
    end)
    -- a client that gives the box only what was typed: the character names the key
    catcher:SetScript("OnChar", function(self, char)
        self:SetText("")
        if GetTime() ~= keyAt then xpcall(Take, geterrorhandler(), NAMED[char] or char:upper(), false) end
    end)
    catcher:SetScript("OnEscapePressed", function() K.Stop() end)
    catcher:SetScript("OnEditFocusLost", function() K.Stop() end)
    -- not every client has a pad
    if catcher.EnableGamePadButton then
        catcher:EnableGamePadButton(true)
        catcher:SetScript("OnGamePadButtonDown", function(_, button) xpcall(Take, geterrorhandler(), button, true) end)
    end
    return catcher
end

-- Waits for the key that icon i of a flyout is to be picked with. `owner`: the page; `done`: told when
-- the waiting is over, whichever way; `button`: the key clicked on, which a click does not end the wait by.
function K.Listen(flyout, i, owner, done, button)
    if InCombatLockdown() then return false, F.TEXT.fight end
    if waiting then K.Stop() end
    waiting = { flyout = flyout, i = i, done = done, button = button }
    Hear(button, true)
    local box = Catcher(owner)
    box:Show()
    box:SetFocus()
    return true
end

-- Waits for the key that spot i of every flyout is to be picked with, as K.Listen does for one icon.
function K.ListenSpot(i, owner, done, button)
    if InCombatLockdown() then return false, F.TEXT.fight end
    if waiting then K.Stop() end
    waiting = { spot = true, i = i, done = done, button = button }
    Hear(button, true)
    local box = Catcher(owner)
    box:Show()
    box:SetFocus()
    return true
end

-- nothing in a flyout changes in a fight; and a click elsewhere ends a wait (not every client says so)
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
pcall(events.RegisterEvent, events, "GLOBAL_MOUSE_DOWN")
events:SetScript("OnEvent", function(_, event)
    -- the last moment it can be said: in a fight a mouse button on an icon casts, as ever
    if event == "PLAYER_REGEN_DISABLED" then
        F.Binding(false)
        Deaf()
    end
    if not waiting then return end
    if event == "GLOBAL_MOUSE_DOWN" and waiting.button and waiting.button:IsMouseOver() then return end
    K.Stop()
end)

-- A mouse button's name as a key's, as the game's own key menus name it (BindingUtil.lua,
-- GetConvertedKeyOrButton). The left and the right button are never keys: they click.
local function MouseKey(button)
    if button == "MiddleButton" then return "BUTTON3" end
    local n = type(button) == "string" and tonumber(button:match("^Button(%d+)$"))
    if n and n >= 4 and n <= 31 then return "BUTTON" .. n end
    return nil
end

-- A mouse button pressed on `frame`: on the key that waits on the settings page, or on the icon hovered in the
-- game's Quick Keybind Mode, it becomes the key, as a mouse button pressed on a bar button does in that mode
-- (QuickKeybind.lua, QuickKeybindButtonOnClick). True when it was taken for one.
-- A player's words (2026-12-03): "it doesnt seem like you can map mouse4 and 5 to the flyouts."
function K.Mouse(frame, button)
    local key = MouseKey(button)
    if not (key and frame) then return false end
    if waiting and waiting.button == frame then
        xpcall(Take, geterrorhandler(), key, false)
        return true
    end
    if hovered == frame and K.On() then
        K.Pressed(key, false)
        return true
    end
    return false
end

-- The wheel turned over `frame`, which hears it only while a key is being set on it (Hear): that is the key.
function K.Turned(frame, turn)
    local key = (tonumber(turn) or 0) > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN"
    if waiting and waiting.button == frame then
        xpcall(Take, geterrorhandler(), key, false)
        return true
    end
    if hovered == frame and K.On() then
        K.Pressed(key, false)
        return true
    end
    return false
end

-- In the game's Quick Keybind Mode its own window takes every key, so the
-- key is read off that window; its own handling of the key runs first.
local function HookQuick()
    if hooked or not QuickKeybindFrame then return end
    hooked = true
    local function Seen(_, key)
        if hovered and Quick() then K.Pressed(key, type(key) == "string" and key:find("^PAD") ~= nil) end
    end
    QuickKeybindFrame:HookScript("OnKeyDown", Seen)
    QuickKeybindFrame:HookScript("OnGamePadButtonDown", Seen)
    -- its Cancel button and the game menu's key both go through the window's CancelBinding; Okay is the button's
    -- own click; the mode entered afresh starts with nothing to put back
    if type(QuickKeybindFrame.CancelBinding) == "function" then
        hooksecurefunc(QuickKeybindFrame, "CancelBinding", function() xpcall(K.Cancel, geterrorhandler()) end)
    end
    local okay = QuickKeybindFrame.OkayButton
    if type(okay) == "table" and type(okay.HookScript) == "function" then okay:HookScript("OnClick", K.Kept) end
    QuickKeybindFrame:HookScript("OnShow", K.Kept)
    -- in the mode the wheel over a bar button is the game's, for that button's key (F.WheelOn)
    QuickKeybindFrame:HookScript("OnShow", function() F.WheelsLay() end)
    -- out of the mode a mouse button on an icon casts again
    QuickKeybindFrame:HookScript("OnHide", function()
        F.Binding(false)
        Deaf()
        F.WheelsLay()
    end)
end

-- the mouse came onto a flyout icon; true when this mode took it
function K.Enter(frame)
    if not K.On() then return false end
    hovered = frame
    -- a mouse button pressed on it now is its key, and casts nothing
    F.Binding(true)
    -- and the wheel turned over it
    if wheeled ~= frame then
        Deaf()
        wheeled = frame
        Hear(frame, true)
    end
    HookQuick()
    ns.Log(("keys: waiting over %s, the game's mode, its window hooked: %s"):format(tostring(frame:GetName()),
        tostring(hooked)))
    Tip(frame)
    return true
end

-- The mouse came onto a bar button in the game's mode: a mouse button pressed on it now is that bar button's own
-- key, the game's to take, a flyout hung on it or none (HOST_WRAP lets it through). Until the mode's end, a fight
-- or the mouse leaving a flyout icon.
-- His words (2026-12-03): "i still cant bind mouse buttons to flyout base. even though i can flyout interior and
-- non-flyout spells."
function K.Host()
    if not K.On() then return false end
    F.Binding(true)
    HookQuick()
    return true
end
