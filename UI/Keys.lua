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
    off = "\"Automatic keybinds\" is off for this flyout, so its icons take no keys.",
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
    if frame.flyout and not F.Bind(frame.flyout) then GameTooltip:AddLine(TEXT.off, 1, 0.125, 0.125, true) end
    GameTooltip:Show()
end

-- The mouse wheel is a key (MOUSEWHEELUP/DOWN): a frame gets a wheel script only while setting a key.
-- A wheel script swallows page scrolling and zoom, so QuickKeybind.lua sets one only in its mode.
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

-- Quick Keybind Mode's Cancel reloads saved bindings; icon keys are the addon's, so they are kept here.
-- A flyout's keys before the mode's first change: restored at Cancel, dropped at Okay.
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
    -- a key its icons would not take is refused, and B is never an icon's (F.PAD_BACK)
    if not pad and not F.Bind(flyout) then return ns.Warn(TEXT.off) end
    if pad and key == F.PAD_BACK then return end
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

-- Settings page key capture: an edit box holds the keyboard while it waits for a key.
-- Released at the key, Escape, a click elsewhere, page hide, or a fight.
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
    -- B leaves it as it is, as Escape does
    if pad and key == F.PAD_BACK then return K.Stop() end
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
-- a key or pad button for the wait, heard by a frame of the addon's that has the pad's presses ahead of the box (the
-- icon window's pad over the game's gamepad dialog: ns.IconPad)
function K.Heard(key, pad) Take(key, pad) end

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

-- A mouse button on the waiting key or a hovered icon becomes its key (QuickKeybindButtonOnClick).
-- Returns true when taken.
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

-- Mouse on a bar button in the game's mode: a mouse button there is that button's key (HOST_WRAP passes it).
-- Until the mode ends, a fight, or the mouse leaves a flyout icon.
function K.Host()
    if not K.On() then return false end
    F.Binding(true)
    HookQuick()
    return true
end
