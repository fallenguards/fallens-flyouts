-- The fake client the tests run the addon in: frames, bindings, secure snippets, the cursor, three kinds of
-- action bars (the game's, bars that send keys through a helper child, bars of their own buttons), reloads
-- between sessions. Loaded by run.lua in one chunk with a test file, so its locals are the test's too.
-- MODEL: "captured" (a key's release goes to the frame its press went to) or "relookup".

-- survives a reload; a test that switches addons fills these
local enabled, installed = {}, {}
-- the bars of the session being booted: "game", "helper" or "own"
local barWorld = function() return "game" end
local wantReload, fails = false, 0
-- who is logged in: one saved table serves every character of the account
local char = { guid = "Player-1-0000000A", class = "MAGE", name = "Tester A" }
FallensFlyoutsDB = nil
-- the addon's own table, as the last session made it
local NS

-- one session
local W

-- No frame in view that takes the mouse may cover the whole screen; checked at every press and tick.
-- Such a frame hides mouseover units in a fight or eats clicks. COVER_OK: the dev folder's hand-run tests.
local COVER_OK = { FallensFlyoutsDevPassClick = true, FallensFlyoutsDevClicks = true, FallensFlyoutsDevMotion1 = true,
    FallensFlyoutsDevMotion2 = true, FallensFlyoutsDevMotion3 = true, FallensFlyoutsDevMotion4 = true }
local screenSized, coverSaid, coverFound = {}, {}, {}
local function covering()
    for f in pairs(screenSized) do
        if f.mouse and f.allOf == UIParent and not COVER_OK[f.name or ""] and not coverSaid[f] and f:IsVisible() then
            coverSaid[f] = true
            coverFound[#coverFound + 1] = tostring(f.name)
        end
    end
end
local function check(ok, what)
    if ok then
        print("  ok   " .. what)
    else
        fails = fails + 1
        print("  FAIL " .. what)
    end
    covering()
    for _, name in ipairs(coverFound) do
        fails = fails + 1
        print("  FAIL a frame that takes the mouse was laid over the whole screen: " .. name .. " (told at: " .. what .. ")")
    end
    coverFound = {}
end

-- an event reaches only the frames that asked for it
local function fire(event, ...)
    for _, f in ipairs(W.all) do
        if f.scripts.OnEvent and f.events and f.events[event] then f.scripts.OnEvent(f, event, ...) end
    end
end

local Frame = {}
Frame.__index = Frame
local function noop() end
for _, m in ipairs({ "ClearAllPoints", "RegisterForClicks", "EnableMouse", "SetWordWrap", "LockHighlight",
    "UnlockHighlight", "SetNormalFontObject",
    "SetHighlightTexture", "SetAllPoints",
    "SetJustifyH", "HighlightText", "SetHorizTile", "SetVertTile",
    "SetDrawBling", "SetDrawEdge", "SetSwipeColor", "SetHideCountdownNumbers", "SetUsingParentLevel",
    "SetLooping",
    "SetFromAlpha", "SetToAlpha", "SetDuration", "Play", "Stop",
    "SetToplevel", "SetMovable", "SetClampedToScreen", "RegisterForDrag", "SetMaxLetters", "SetFocus",
    "Enable", "Disable", "SetValueStep", "SetObeyStepOnDrag", "SetAutoFocus", "SetFontObject", "EnableGamePadButton",
    "SetPropagateKeyboardInput" }) do
    Frame[m] = noop
end
-- a sweep's star at a cooldown's end and its line going round: kept as last set
function Frame:SetDrawBling(on) self.bling = on end
function Frame:SetDrawEdge(on) self.edge = on end
-- a line of words drawn larger or smaller than its font, as the client's SetTextScale does (1 as made)
function Frame:SetTextScale(v) self.textScale = v end
function Frame:GetTextScale() return self.textScale or 1 end
-- a sweep's numbers: a line of words of its own, made with the sweep (the client's GetCountdownFontString)
function Frame:GetCountdownFontString()
    self.countdown = self.countdown or setmetatable({ scripts = {}, attrs = {}, shown = true }, Frame)
    return self.countdown
end
-- a button's look, pressed or not: kept as last set (the game's own key press sets it on its bar button)
function Frame:SetButtonState(state) self.state = state end
function Frame:GetButtonState() return self.state or "NORMAL" end
local function region() return setmetatable({ scripts = {}, attrs = {}, shown = true }, Frame) end
-- a button listens for presses, releases or both: a plain button's click runs on the press only when it
-- listens for presses, and on the release too when it listens for both
function Frame:RegisterForClicks(...)
    self.clicksOnPress, self.clicksOnRelease = false, false
    for _, what in ipairs({ ... }) do
        if type(what) == "string" and what:find("Down", 1, true) then self.clicksOnPress = true end
        if type(what) == "string" and what:find("Up", 1, true) then self.clicksOnRelease = true end
    end
end
function Frame:RegisterEvent(event)
    self.events = self.events or {}
    self.events[event] = true
end
Frame.RegisterUnitEvent = Frame.RegisterEvent
function Frame:UnregisterEvent(event) if self.events then self.events[event] = nil end end
function Frame:IsEventRegistered(event) return (self.events and self.events[event]) == true end
function Frame:SetSize(w, h) self.w, self.h = w, h end
-- a button lit as under the mouse, and let go of
function Frame:LockHighlight() self.lit = true end
function Frame:UnlockHighlight() self.lit = false end
function Frame:SetWidth(w) self.w = w end
-- how a line of words is set in its box
function Frame:SetJustifyH(how) self.justify = how end
function Frame:SetHeight(h) self.h = h end
function Frame:GetSize() return self.w or 10, self.h or 10 end
function Frame:SetAtlas(atlas) self.atlas = atlas end
function Frame:GetAtlas() return self.atlas end
unpack = table.unpack
function Frame:SetTexCoord(...) self.cut = { ... } end
function Frame:GetTexCoord()
    if self.cut then return table.unpack(self.cut) end
    return 0, 0, 0, 1, 1, 0, 1, 1
end
function Frame:GetScaledRect() return nil end
-- seen or not, and a rectangle a test gives it: left, right, top, bottom
function Frame:SetAlpha(v) self.alpha = v end
-- the last anchor given: point, frame, its point, x, y
-- A frame's anchors: every one set since they were last cleared (points), and the last of them (point).
function Frame:SetPoint(...)
    -- a value the game keeps from addon code is refused, in the client's own words for it
    for i = 1, select("#", ...) do
        assert(not (issecretvalue and issecretvalue((select(i, ...)))),
            'SetPoint(): Usage: ("point" [, region or nil] [, "relativePoint"] [, offsetX, offsetY]')
    end
    self.point = { ... }
    self.points = self.points or {}
    self.points[#self.points + 1] = self.point
end
function Frame:ClearAllPoints() self.points, self.allOf = {}, nil end
-- laid over another frame exactly, as the game's SetAllPoints does: the frame it covers is kept
function Frame:SetAllPoints(other)
    self.points, self.point = {}, nil
    self.allOf = other or self.parent
    if self.allOf == UIParent then screenSized[self] = true end
end
-- The last anchor given; or, asked for by number as the client lists them, that one (a frame laid over another
-- has its two corners).
function Frame:GetPoint(i)
    if i and self.allOf then
        local corner = ({ "TOPLEFT", "BOTTOMRIGHT" })[i]
        if corner then return corner, self.allOf, corner, 0, 0 end
        return
    end
    if i and self.points and #self.points > 1 then
        if self.points[i] then return table.unpack(self.points[i]) end
        return
    end
    if self.point then return table.unpack(self.point) end
end
function Frame:GetNumPoints()
    if self.allOf then return 2 end
    return #(self.points or {})
end
-- what a frame draws: its textures, lines of words and masks, in the order made
function Frame:GetRegions() return table.unpack(self.regions or {}) end
function Frame:GetBlendMode() return self.blend or "BLEND" end
function Frame:GetJustifyH() return self.justify or "CENTER" end
function Frame:GetAlpha() return self.alpha or 1 end
-- as the client: a frame's alpha times its parents'
function Frame:GetEffectiveAlpha() return (self.alpha or 1) * (self.parent and self.parent:GetEffectiveAlpha() or 1) end
function Frame:GetLeft() return self.rect and self.rect[1] end
-- left, bottom, width and height, from a test's rect (left, right, top, bottom)
function Frame:GetRect()
    local r = self.rect
    if not r then return nil end
    return r[1], r[4], r[2] - r[1], r[3] - r[4]
end
function Frame:GetRight() return self.rect and self.rect[2] end
function Frame:GetTop() return self.rect and self.rect[3] end
-- a text's lettering, and the most letters a box takes
function Frame:GetObjectType() return self.otype or "Region" end
-- a button lit or put out
function Frame:Enable() self.off = false end
function Frame:Disable() self.off = true end
function Frame:SetFontObject(v) self.font = v end
function Frame:GetFontObject() return self.font end
function Frame:SetMaxLetters(n) self.maxLetters = n end
function Frame:SetMaxBytes(n) self.maxBytes = n end
function Frame:SetMultiLine(v) self.multiLine = v end
function Frame:SetSpacing(v) self.spacing = v end
function Frame:HighlightText() self.highlighted = true end
function Frame:SetCursorPosition(n) self.cursor = n end
-- a window that can be dragged: whether it may be, whether it is being, and that it was
function Frame:SetMovable(v) self.movable = v == true end
function Frame:IsMovable() return self.movable == true end
function Frame:SetClampedToScreen(v) self.clamped = v == true end
function Frame:StartMoving() if self.movable then self.moving = true end end
function Frame:StopMovingOrSizing()
    if self.moving then self.moved = true end
    self.moving = nil
end
-- words on as many lines as their width makes of them: seven wide a letter, twelve high a line
function Frame:GetStringHeight()
    local wide = self.w or 0
    local long = #(self.text or "") * 7
    return 12 * math.max(1, wide > 0 and math.ceil(long / wide) or 1)
end
-- a scroll frame: what scrolls in it, how far it can go (its child's height over its own), where it is
function Frame:SetScrollChild(child) self.scrollChild = child end
function Frame:GetScrollChild() return self.scrollChild end
function Frame:UpdateScrollChildRect() end
function Frame:EnableMouseWheel(on) self.wheelOn = on == true end
-- whether the mouse reaches it: a frame it does not reach lets clicks and drops through to what is under it
function Frame:EnableMouse(v) self.mouse = v end
function Frame:IsMouseEnabled() return self.mouse == true end
-- told to take the mouse's movement and no click of it (the client's SetMouseClickEnabled)
function Frame:SetMouseClickEnabled(v) self.clicksOff = not v end
-- told to take clicks and none of the mouse's movement (the client's SetMouseMotionEnabled)
function Frame:SetMouseMotionEnabled(v) self.motionOff = not v end
-- A frame that takes a press and hands it on to what is under it, and the mouse's movement likewise (the
-- client's SetPropagateMouseClicks and SetPropagateMouseMotion). In a fight the client refuses both to addon
-- code on a protected frame (W.guard, further down).
function Frame:SetPropagateMouseClicks(v) self.handsClicks = v == true end
function Frame:SetPropagateMouseMotion(v) self.handsMotion = v == true end
function Frame:SetPassThroughButtons(...) self.passes = { ... } end
-- Whether the mouse is on a frame, as the client tells secure code (RestrictedFrames.lua, IsUnderMouse): on the
-- frame itself, or with `recursive` on a child of it that is protected and in view. W.under is the frame the
-- mouse is on (mousePress(), further down, sets it); none is the world.
function Frame:IsUnderMouse(recursive)
    local at = W.under
    if at == self then return true end
    while recursive and at do
        if not ((at.protected or at.action ~= nil) and at:IsVisible()) then return false end
        at = at.parent
        if at == self then return true end
    end
    return false
end
function Frame:GetVerticalScrollRange()
    local child = self.scrollChild
    return math.max(0, (child and child.h or 0) - (self.h or 0))
end
function Frame:GetVerticalScroll() return self.scrolled or 0 end
function Frame:SetVerticalScroll(v) self.scrolled = v end
-- the game's scroll bar
function Frame:SetHideIfUnscrollable(v) self.hideIfUnscrollable = v end
function Frame:GetBottom() return self.rect and self.rect[4] end
-- the layer a frame is drawn on: its own when given one, else that of its parent
function Frame:SetFrameStrata(strata) self.strata = strata end
-- The game lifts its own action bars to the top layer while a spell is on the
-- cursor (ActionBarMixin:UpdateFrameStrata); their buttons go up with them.
function Frame:GetFrameStrata()
    if self.raises and W.cursor and W.cursor[1] == "spell" then return "TOOLTIP" end
    return self.strata or (self.parent and self.parent:GetFrameStrata()) or "MEDIUM"
end
function Frame:SetFrameLevel(level) self.level = level end
-- the frames a frame holds
function Frame:GetChildren()
    local out = {}
    for _, f in ipairs(W.all) do
        if f.parent == self then out[#out + 1] = f end
    end
    return table.unpack(out)
end
function Frame:GetFrameLevel() return self.level or 1 end
function Frame:SetScale(v) self.scale = v end
function Frame:GetScale() return self.scale or 1 end
function Frame:SetTexture(v) self.texture = v end
function Frame:GetTexture() return self.texture end
-- the picture a cooldown's sweep is cut to
function Frame:SetSwipeTexture(file) self.swipe = file end
-- (a box told its text tells its script of it, as the game does)
function Frame:SetText(v)
    self.text = v
    local told = self.scripts and self.scripts.OnTextChanged
    if told and not self.telling then
        self.telling = true
        told(self, false)
        self.telling = nil
    end
end
function Frame:SetVertexColor(r, g, b, a) self.color = { r, g, b, a } end
function Frame:SetBlendMode(mode) self.blend = mode end
function Frame:SetColorTexture(r, g, b, a) self.colorTexture = { r, g, b, a } end
-- turned about its middle, as the client's texture is: the last turn given, in radians
function Frame:SetRotation(r) self.rotation = r end
function Frame:SetTextColor(r, g, b, a) self.textColor = { r, g, b, a } end
function Frame:GetTextColor()
    local c = self.textColor or { 1, 1, 1, 1 }
    return c[1], c[2], c[3], c[4] or 1
end
-- a texture's color as it was last set, full color until then; and whether it is drawn in gray
function Frame:GetVertexColor()
    local c = self.color
    if not c then return 1, 1, 1, 1 end
    return c[1], c[2], c[3], c[4] or 1
end
function Frame:SetDesaturated(v) self.gray = v == true end
function Frame:IsDesaturated() return self.gray == true end
-- a slider tells its script each value it is given
function Frame:SetMinMaxValues(low, high) self.low, self.high = low, high end
function Frame:GetMinMaxValues() return self.low, self.high end
function Frame:SetValue(v)
    self.value = v
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v, false) end
end
function Frame:GetValue() return self.value end
-- a typing box: one holds the focus at a time, and a hidden one cannot
function Frame:SetFocus() W.focus = self end
function Frame:HasFocus() return W.focus == self end
function Frame:ClearFocus()
    if W.focus ~= self then return end
    W.focus = nil
    if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
end
-- A cooldown sweep: what it was last told, nil when cleared.
-- A secret number from addon code is refused with an error, as the client does.
function Frame:SetCooldown(start, duration, rate)
    local hidden = issecretvalue and (issecretvalue(start) or issecretvalue(duration) or issecretvalue(rate))
    assert(not hidden, "Secret values are only allowed during untainted execution for this argument.")
    self.sweep = { start, duration, rate }
end
-- the client's own way for an addon: an object that carries the numbers unseen
function Frame:SetCooldownFromDurationObject(object, clearIfZero)
    if clearIfZero and not object.active then
        self.sweep = nil
    else
        self.sweep = { object.start, object.duration, object = true }
    end
end
-- the game's handler of Lua errors: one set by seterrorhandler, else the harness's own, which keeps them
function geterrorhandler()
    return W.errorHandler or function(msg) W.caught[#W.caught + 1] = tostring(msg) end
end
function seterrorhandler(fn) W.errorHandler = fn end
function Frame:Clear() self.sweep = nil end
function Frame:GetText() return self.text end
function Frame:GetStringWidth() return #(self.text or "") * 7 end
function Frame:GetTextWidth() return #(self.text or "") * 7 end
function Frame:SetEnabled(v) self.off = not v end
function Frame:IsEnabled() return not self.off end
-- a drop down: its rows are asked for anew each time, the picked one is its text
function Frame:SetupMenu(fill) self.fill = fill; self:GenerateMenu() end
function Frame:GenerateMenu()
    local drop = self
    drop.rows, drop.Text = {}, drop.Text or region()
    drop.dividers, drop.templates = 0, {}
    local boxes, nested, ticked = false, false, {}
    drop.fill(drop, { CreateRadio = function(_, label, isOn, pick, data)
        -- a row can be put out of use (the client's SetEnabled on a row of a menu): `off` then
        local row = { label = label, pick = function() pick(data) end, data = data, radio = true,
            on = function() return isOn(data) == true end }
        function row:SetEnabled(on) self.off = not on end
        -- (the game's own tooltip for a row of a menu: MenuUtil's SetTitleAndTextTooltip)
        function row:SetTitleAndTextTooltip(title, text) self.tipTitle, self.tipText = title, text end
        drop.rows[#drop.rows + 1] = row
        if isOn(data) then drop.Text:SetText(label) end
        return row
    end,
    -- a line between two groups of rows
    CreateDivider = function() drop.dividers = (drop.dividers or 0) + 1 end,
    -- the menu no taller than this, the rest scrolling (BaseMenuDescriptionMixin:SetScrollMode)
    SetScrollMode = function(_, extent) drop.scrollExtent = extent end,
    -- A row that does something when clicked and ticks nothing; or one that opens a menu of its own (the client's
    -- element description takes rows as the menu does): its rows in row.rows, and each one picked there is one of
    -- the drop down's picks (MenuUtil.GetSelections goes through every menu under it).
    CreateButton = function(_, label, run)
        local row = { label = label, button = true, pick = function() return run and run() end, rows = {} }
        function row:CreateRadio(text, isOn, pick, data)
            local under = { label = text, pick = function() pick(data) end, data = data, radio = true,
                on = function() return isOn(data) == true end }
            function under:SetEnabled(on) self.off = not on end
            self.rows[#self.rows + 1] = under
            nested = true
            if isOn(data) then ticked[#ticked + 1] = text end
            return under
        end
        drop.rows[#drop.rows + 1] = row
        return row
    end,
    -- A frame of a template of the game's in the menu (MenuTemplates.CreateTemplate): what sets it up when it is shown,
    -- and what puts it back as it was when the menu lets it go. drop.templates; a test shows one with showTemplate.
    -- a plain frame of the menu's own (MenuTemplates.CreateFrame), set up by its initializers
    CreateFrame = function()
        local made = { template = "Frame", inits = {}, resets = {} }
        function made:AddInitializer(fn) self.inits[#self.inits + 1] = fn end
        function made:AddResetter(fn) self.resets[#self.resets + 1] = fn end
        drop.templates[#drop.templates + 1] = made
        return made
    end,
    CreateTemplate = function(_, template)
        local made = { template = template, inits = {}, resets = {} }
        function made:AddInitializer(fn) self.inits[#self.inits + 1] = fn end
        function made:AddResetter(fn) self.resets[#self.resets + 1] = fn end
        drop.templates[#drop.templates + 1] = made
        return made
    end,
    -- a box to tick: any number may be ticked, and the drop down reads what is, or its own words
    CreateCheckbox = function(_, label, isOn, pick, data)
        boxes = true
        drop.rows[#drop.rows + 1] = { label = label, box = true, on = function() return isOn(data) == true end,
            pick = function() pick(data) end }
        if isOn(data) then ticked[#ticked + 1] = label end
    end })
    if boxes or nested then
        drop.Text:SetText(#ticked > 0 and table.concat(ticked, ", ") or drop.defaultText or "")
    end
    -- What the drop down reads, as the client's DropdownSelectionTextMixin:UpdateToMenuSelections makes it
    -- (MenuTemplates.lua): SetSelectionText's function given every row picked makes the whole of it; else
    -- SetSelectionTranslator's is asked for each row picked, and what each gives is joined with ", ".
    if drop.selectionFunc then
        drop.Text:SetText(drop.selectionFunc(ticked) or drop.defaultText or "")
    elseif drop.translate and #ticked > 0 then
        local texts = {}
        for i, label in ipairs(ticked) do texts[i] = drop.translate(label) end
        drop.Text:SetText(table.concat(texts, ", "))
    end
end
-- a template's frame of a menu, as the menu shows it: made of the template, and set up by its initializers
function showTemplate(made)
    local frame = CreateFrame(made.template == "SearchBoxTemplate" and "EditBox" or "Frame", nil, UIParent,
        made.template ~= "Frame" and made.template or nil)
    for _, fn in ipairs(made.inits) do fn(frame, made, nil) end
    return frame
end
MenuResponse = { CloseAll = 1, Close = 2, Open = 3, Refresh = 4 }
MenuInputContext = { None = 1, MouseButton = 2, MouseWheel = 3 }
-- The menu's own description, as the client's DropdownButtonMixin:GetMenuDescription gives it once the menu is made
-- (none before): each of its rows a description of the client's kind, with the rows of a menu under it.
function Frame:GetMenuDescription()
    if not self.fill then return nil end
    local function Describe(rows)
        local out = {}
        for i, row in ipairs(rows or {}) do
            out[i] = {
                row = row,
                text = row.label,
                IsRadio = function() return row.radio == true end,
                IsCheckbox = function() return row.box == true end,
                IsEnabled = function() return not row.off end,
                IsSelected = function() return row.on ~= nil and row.on() == true end,
                CanSelect = function() return not row.off end,
                EnumerateElementDescriptions = function() return ipairs(Describe(row.rows)) end,
            }
        end
        return out
    end
    local rows = Describe(self.rows)
    return { EnumerateElementDescriptions = function() return ipairs(rows) end }
end
-- A row picked by code, as a turn of the mouse wheel over the drop down picks one (DropdownButtonMixin:Pick: the
-- client asserts an input context); the drop down then reads the new pick. W.pickedBy: the last context given.
function Frame:Pick(description, context)
    assert(context ~= nil, "MenuElementDescriptionProxyMixin:Pick() called without an input context.")
    if not (description and description.row and not description.row.off) then return false end
    W.pickedBy = context
    description.row.pick()
    self:GenerateMenu()
    return true
end
function SearchBoxTemplate_OnTextChanged() end
-- a drop down's menu opened and shut from code, as the client's DropdownButtonMixin does: opened, it is made anew
function Frame:OpenMenu()
    self.menuOpen, self.opened = true, (self.opened or 0) + 1
    self:GenerateMenu()
end
function Frame:CloseMenu() self.menuOpen = false end
function Frame:SetDefaultText(text) self.defaultText = text end
function Frame:SetSelectionTranslator(fn) self.translate = fn end
function Frame:SetSelectionText(fn) self.selectionFunc = fn end
function Frame:GetScript(k) return self.scripts[k] end
function Frame:IsMouseOver() return self.over == true end
function Frame:Raise() self.raised = true end
-- an edit box's room kept clear about its text
function Frame:SetTextInsets(left, right, top, bottom) self.insets = { left, right, top, bottom } end
-- whether it takes the keyboard (a frame that does keeps every key from the game)
function Frame:EnableKeyboard(v) self.keyboard = v == true end
function Frame:IsKeyboardEnabled() return self.keyboard == true end
for _, m in ipairs({ "CreateAnimationGroup", "CreateAnimation" }) do
    Frame[m] = region
end
-- a mask belongs to the frame that made it; a texture wears masks in the order put on, a mask put on twice twice
function Frame:CreateMaskTexture()
    local mask = region()
    mask.parent = self
    self.regions = self.regions or {}
    self.regions[#self.regions + 1] = mask
    return mask
end
function Frame:AddMaskTexture(mask)
    self.masks = self.masks or {}
    self.masks[#self.masks + 1] = mask
end
function Frame:RemoveMaskTexture(mask)
    for i, worn in ipairs(self.masks or {}) do
        if worn == mask then return table.remove(self.masks, i) end
    end
end
function Frame:GetNumMaskTextures() return #(self.masks or {}) end
-- a texture's layer and sublevel, as set (the client's default layer is ARTWORK)
function Frame:SetDrawLayer(layer, level) self.layer, self.sublevel = layer, level end
function Frame:GetDrawLayer() return self.layer or "ARTWORK", self.sublevel or 0 end
function Frame:GetMaskTexture(i) return (self.masks or {})[i] end
-- a button's own art: one texture per state, wearing the atlas set on it
for _, kind in ipairs({ "Normal", "Pushed", "Highlight" }) do
    local key = "art" .. kind
    local function Art(self)
        if not self[key] then
            self[key] = region()
            self.regions = self.regions or {}
            self.regions[#self.regions + 1] = self[key]
        end
        return self[key]
    end
    Frame["Get" .. kind .. "Texture"] = Art
    Frame["Set" .. kind .. "Atlas"] = function(self, atlas) Art(self).atlas = atlas end
    -- a file or, as the client takes it too, an atlas by its name
    Frame["Set" .. kind .. "Texture"] = function(self, asset, mode) Art(self).texture, Art(self).mode = asset, mode end
end
-- as the client: the scripts run only when the frame's own state changes
function Frame:Hide()
    if not self.shown then return end
    local seen = self:IsVisible()
    self.shown = false
    if self.scripts.OnHide then self.scripts.OnHide(self) end
    if seen then self:SeenWrap("OnHide") end
end
function Frame:Show()
    if self.shown then return end
    self.shown = true
    if self.scripts.OnShow then self.scripts.OnShow(self) end
    if self:IsVisible() then self:SeenWrap("OnShow") end
end
-- a wrap of OnShow or OnHide, run as the frame comes into view or goes out of it (SecureHandlers.lua, Wrapped_ShowHide)
function Frame:SeenWrap(script)
    local wrap = self.wraps and self.wraps[script]
    if not wrap then return end
    local fn = assert(load("local self, owner = ...; " .. wrap.before, tostring(self.name), "t", W.env))
    local outer = W.secure
    W.secure = true
    local ok, err = pcall(fn, self, wrap.header)
    W.secure = outer
    if not ok then error(err, 0) end
end
-- a bar button out of view or back in it with its bar: each frame it holds is told
function Frame:BarSeen(on)
    self.shown = on
    for _, f in ipairs(W.all) do
        if f.parent == self and f.shown then f:SeenWrap(on and "OnShow" or "OnHide") end
    end
end
function Frame:SetShown(v) if v then self:Show() else self:Hide() end end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function Frame:SetChecked(on) self.checked = on and true or false end
function Frame:GetChecked() return self.checked == true end
function Frame:GetName() return self.name end
-- a button's number on its bar; on the bars of gamepad mode it is the button's slot
function Frame:GetID() return self.id or 0 end
function Frame:GetParent() return self.parent end
function Frame:SetParent(parent) self.parent = parent end
function Frame:IsForbidden() return false end
-- `barred`: a frame the game keeps from addons though IsForbidden says no; asked its type, it errors.
function Frame:IsObjectType(t)
    if self.barred then
        error("bad argument #1 to '?' (Attempt to access forbidden object from code tainted by an AddOn - Usage: "
            .. "local isType = self:IsObjectType(objectType))", 2)
    end
    return self.otype == t
end
-- as the client: whether it is protected, and whether of itself (made from a secure template) rather than only
-- through a protected child
function Frame:IsProtected() return self.protected or false, self.protected or false end
function Frame:GetWidth() return self.w or 100 end
function Frame:GetHeight() return self.h or 40 end
function Frame:GetCenter() return self.cx or 500, self.cy or 30 end
function Frame:GetEffectiveScale() return (self.scale or 1) * (self.parent and self.parent:GetEffectiveScale() or 1) end
-- The client reads a secure button's "unit" as a unit name and errors on anything else (SecureTemplates.lua).
function Frame:SetAttribute(k, v)
    assert(k ~= "unit" or v == nil or type(v) == "string", "a unit attribute must be a unit name")
    -- W.sameSilent: the client runs a frame's attribute code only when the value changes.
    -- Addon code setting a game bar button attribute taints its OnAttributeChanged; W.gameSets is the game.
    if type(self.template) == "string" and self.template:find("ActionBarButtonTemplate", 1, true) and not W.secure
        and not W.gameSets then
        error("TEST: addon code set the attribute " .. tostring(k) .. " on the game's bar button "
            .. tostring(self.name) .. ": its OnAttributeChanged runs tainted", 2)
    end
    local silent = W.sameSilent and self.attrs[k] == v
    self.attrs[k] = v
    -- a frame given as a value by secure code is a handle to that frame, not the frame (RestrictedFrames.lua)
    self.handles = self.handles or {}
    self.handles[k] = (W.secure and type(v) == "table") or nil
    if silent then return end
    -- a frame of the game's kind for code run when an attribute is set (SecureHandler_AttributeOnAttributeChanged):
    -- its snippet, told "self,name,value", for any name but one starting "_"
    local onset = self.protected and type(self.template) == "string"
        and self.template:find("SecureHandlerAttributeTemplate", 1, true) and self.attrs._onattributechanged
    if onset and type(k) == "string" and not k:find("^_") then
        local own = setmetatable({}, { __index = function(_, name)
            error("snippet read of a missing global: " .. tostring(name))
        end })
        local fn = assert(load("local self, name, value = ...; " .. onset, self.name, "t", own))
        local outer = W.secure
        W.secure = true
        local ok, err = pcall(fn, self, k, v)
        W.secure = outer
        if not ok then error(err, 0) end
    end
    -- a wrap of the frame's OnAttributeChanged: its body runs for any name but one starting "_"
    -- (the client's Wrapped_Attribute)
    local wrapped = self.wraps and self.wraps.OnAttributeChanged
    if wrapped and type(k) == "string" and not k:find("^_") then RunAttributeWrap(self, wrapped, k, v) end
    -- a state handler frame (SecureHandler_StateOnAttributeChanged): its snippet for that state
    local stateid = type(k) == "string" and k:match("^state%-(.+)")
    local onstate = stateid and self.protected and self.attrs["_onstate-" .. stateid]
    -- (its body is told "self,stateid,newstate")
    if onstate then RunStateSnippet(self, onstate, stateid, v) end
end
function Frame:GetAttribute(k) return self.attrs[k] end
-- the game's icon window's parts are told which window they belong to
function Frame:SetIconSelector(owner) self.selector = owner end
-- the mouse area's insets: left, right, top, bottom (a negative one reaches past the frame)
function Frame:SetHitRectInsets(l, r, t, b) self.hit = { l, r, t, b } end
-- as the client: a frame kept for the snippets under an attribute of its own
function Frame:SetFrameRef(label, frame) self.attrs["frameref-" .. label] = frame end
-- Where the mouse is on a frame, as the client tells secure code (RestrictedFrames.lua, GetMousePosition): how far
-- across and how far up it, each 0 to 1 from the frame's bottom left; none while the mouse is not on it.
-- A test's to set (frame.mouseAt = { across, up }); with none set there is no reading.
-- As the client: a secure handle's call alone (RestrictedFrames.lua); a frame has none for addon code.
function Frame:GetMousePosition()
    if not W.secure then error("attempt to call a nil value (method 'GetMousePosition')", 2) end
    if self.mouseAt then return self.mouseAt[1], self.mouseAt[2] end
    return nil
end
function Frame:GetFrameRef(label) return self.attrs["frameref-" .. label] end
function Frame:SetScript(k, fn) self.scripts[k] = fn end
function Frame:HookScript(k, fn)
    local old = self.scripts[k]
    self.scripts[k] = function(...) if old then old(...) end fn(...) end
end
function Frame:CreateTexture()
    local texture = region()
    self.regions = self.regions or {}
    self.regions[#self.regions + 1] = texture
    return texture
end
-- a line of words keeps the font it was made with, as the game's does
function Frame:CreateFontString(_, _, font)
    local words = region()
    words.font, words.parent = font, self
    self.regions = self.regions or {}
    self.regions[#self.regions + 1] = words
    return words
end
-- A line of words' lettering: its file, size and outline, as set, else its font's (the game's numbers' sizes)
-- (on Frame: the harness and a test are one chunk, at the most local names one chunk can hold)
Frame.FONT_SIZES = { NumberFontNormalSmallGray = 12, NumberFontNormal = 14 }
function Frame:SetFont(file, size, flags) self.lettering = { file, size, flags } end
function Frame:GetFont()
    if self.lettering then return self.lettering[1], self.lettering[2], self.lettering[3] end
    return "Fonts\\ARIALN.TTF", Frame.FONT_SIZES[self.font] or 12, ""
end
-- a click's wrap is run by click(); any other script's is kept under the script's name, with the body
-- the client runs after its own handler
-- A snippet as the client makes it into code (RestrictedExecution.lua, BuildRestrictedClosure): refused with the
-- word "function" or a brace anywhere in it, a comment too; and its body is that of a function of the names the
-- client's caller gives it (`signature`), so that "..." is there only where those names end in it. W.snippets keeps
-- each one seen, with its names, for a check against the client's own Lua (tools/tests/snippets51.lua).
function snippetOK(body, signature, what)
    if type(body) ~= "string" then return end
    W.snippets = W.snippets or {}
    -- each one once, written out where asked for (FF_SNIPPETS names the file): the names, the body's length, the body
    local key = signature .. "\0" .. body
    local out = not W.snippets[key] and os.getenv("FF_SNIPPETS")
    if out then
        local file = assert(io.open(out, "ab"))
        file:write(signature, "\n", what:gsub("\n", " "), "\n", #body, "\n", body, "\n")
        file:close()
    end
    W.snippets[key] = what
    assert(not body:find("function", 1, true), what .. ': the word "function" is in a snippet: the client refuses it')
    assert(not body:find("[{}]"), what .. ": a brace is in a snippet: the client refuses it")
    local made, err = load("return function (" .. signature .. ") " .. body .. "\nend", what, "t", {})
    assert(made, what .. ": the client cannot make this snippet into code: " .. tostring(err))
end
-- the names each wrapped script's snippet is given, before the frame's own script and after it (SecureHandlers.lua)
-- (in a block: the harness and a test are one chunk, which holds 200 locals at most)
do
local WRAP_NAMES = {
    OnClick = { "self,button,down", "self,message,button,down" },
    OnDoubleClick = { "self,button,down", "self,message,button,down" },
    PreClick = { "self,button,down", "self,message,button,down" },
    PostClick = { "self,button,down", "self,message,button,down" },
    OnEnter = { "self", "self,message" },
    OnLeave = { "self", "self,message" },
    OnShow = { "self", "self,message" },
    OnHide = { "self", "self,message" },
    OnMouseWheel = { "self,offset", "self,message,offset" },
    OnDragStart = { "self,button,kind,value,...", "self,message,button" },
    OnReceiveDrag = { "self,button,kind,value,...", "self,message,button" },
    OnAttributeChanged = { "self,name,value", "self,message,name,value" },
}
function Frame:WrapScript(frame, script, body, after)
    local names = assert(WRAP_NAMES[script], "the client wraps no " .. tostring(script))
    snippetOK(body, names[1], tostring(frame.name) .. " " .. script)
    snippetOK(after, names[2], tostring(frame.name) .. " " .. script .. " (after)")
    if script == "OnClick" then
        frame.wrap, frame.header, frame.wrapAfter = body, self, after
        return
    end
    frame.wraps = frame.wraps or {}
    frame.wraps[script] = { before = body, after = after, header = self }
end
end
-- secure code calls a function of the addon's: that one runs as addon code does
function Frame:CallMethod(name, ...)
    local was = W.secure
    W.secure = false
    local ok, err = pcall(self[name], self, ...)
    W.secure = was
    if not ok then error(err, 0) end
end

-- override bindings: priority ones win, then the latest set
local function setOverride(owner, priority, key, action)
    W.overrides[owner] = W.overrides[owner] or {}
    W.seq = W.seq + 1
    W.overrides[owner][key] = { action = action, priority = priority and true or false, seq = W.seq }
end
function Frame:ClearBindings() W.overrides[self] = {} end
function Frame:ClearBinding(key)
    if W.overrides[self] then W.overrides[self][key] = nil end
end
function Frame:SetBindingClick(priority, key, name, button)
    assert(type(key) == "string" and type(name) == "string", "SetBindingClick wants a key and a name")
    setOverride(self, priority, key, "CLICK " .. name .. ":" .. (button or "LeftButton"))
end

-- The game's icon window, as much of it as the addon leans on. Its list: the "?" first, then
-- icons by number and by file name, as the client's own provider can hand either.
local QUESTION_PATH = "INTERFACE\\ICONS\\INV_MISC_QUESTIONMARK"
IconSelectorPopupFrameIconFilterTypes = { All = 1, Spell = 2, Item = 3 }
IconDataProviderExtraType = { None = 1, Spellbook = 2, Equipment = 3 }
IconDataProviderIconType = { Spell = 1, Item = 2 }
-- The client's icons, put after what the table holds. W.iconReads counts the readings.
do
    local function IconsInto(list, ...)
        W.iconReads = (W.iconReads or 0) + 1
        for _, icon in ipairs({ ... }) do list[#list + 1] = icon end
    end
    function GetLooseMacroIcons(list) IconsInto(list, 600001) end
    function GetLooseMacroItemIcons(list) IconsInto(list) end
    function GetMacroIcons(list) IconsInto(list, "Spell_Fire_Fireball", "Spell_Frost_Bolt") end
    function GetMacroItemIcons(list) IconsInto(list, 600002) end
end
-- As the game's (IconDataProvider.lua): one list of every icon for all its windows, in a variable of that file.
-- W.gameIcons counts each touch of it. Edit Mode reads it for the party frames' sample auras, so a list of the
-- addon's making there is the addon's taint on them. One of extras alone (the third argument) leaves it be.
IconDataProviderMixin = {}
function IconDataProviderMixin:Init(_, extrasOnly)
    self.extraIcons = {}
    if not extrasOnly then W.gameIcons = (W.gameIcons or 0) + 1 end
end
function IconDataProviderMixin:GetNumIcons() return 1 + ((W.gameIcons or 0) > 0 and 4 or 0) end
function IconDataProviderMixin:GetIconByIndex(i) return i == 1 and QUESTION_PATH or nil end
function IconDataProviderMixin:Release() W.gameIcons = (W.gameIcons or 0) + 1 end
-- the spellbook's icons, by the client's own reading (W.bookIcons, none unless a test gives some)
function IconDataProviderMixin:FillOutExtraIconsMapWithSpells(map)
    for _, icon in ipairs(W.bookIcons or {}) do map[icon] = true end
end
function IconDataProviderMixin:FillOutExtraIconsMapWithTalents() end
function CreateAndInitFromMixin(mixin, ...)
    local made = setmetatable({}, { __index = mixin })
    made:Init(...)
    return made
end
function GenerateClosure(fn, first) return function(...) return fn(first, ...) end end
-- The template's own OnShow and OnHide count the game's icon windows shown (W.iconWindowsShown), as the
-- game's do in a variable every bar button's drag reads: a window of ours that counts makes that count the
-- addon's, and the game then refuses a drag's pickup in a fight.
IconSelectorPopupFrameTemplateMixin = {
    OnShow = function() W.iconWindowsShown = (W.iconWindowsShown or 0) + 1 end,
    OnHide = function() W.iconWindowsShown = (W.iconWindowsShown or 0) - 1 end,
    -- as the client's: at every change of the cursor the list, the words over it and its kinds are shown again,
    -- or a drop area in their place while something that has an icon is carried
    UpdateStateFromCursorType = function(self)
        local kind = GetCursorInfo()
        local carried = kind == "item" or kind == "spell" or kind == "macro" or kind == "mount"
        local border = self.BorderBox
        border.IconDragArea:SetShown(carried)
        border.IconSelectionText:SetShown(not carried)
        border.IconTypeDropdown:SetShown(not carried)
        self.IconSelector:SetShown(not carried)
    end,
    OnEvent = function(self, event)
        if event == "CURSOR_CHANGED" then self:UpdateStateFromCursorType() end
        if event == "GLOBAL_MOUSE_UP" then self:SetIconFromMouse() end
    end,
    -- as the client's: what is carried and let go on the window gives its icon, and is taken off the cursor
    SetIconFromMouse = function(self)
        local kind, id, _, spell = GetCursorInfo()
        if not (kind == "item" or kind == "spell" or kind == "macro" or kind == "mount") then return end
        local icon = id
        if kind == "spell" then icon = C_Spell.GetSpellTexture(spell) end
        ClearCursor()
        if icon then self.BorderBox.SelectedIconArea.SelectedIconButton:SetIconTexture(icon) end
    end,
    OkayButton_OnClick = function(self) self:Hide() end,
    CancelButton_OnClick = function(self) self:Hide() end,
    SetIconFilter = function() end,
    GetIconByIndex = function(self, i) return self.iconDataProvider:GetIconByIndex(i) end,
    GetIndexOfIcon = function(self, icon) return self.iconDataProvider:GetIndexOfIcon(icon) end,
    GetNumIcons = function(self) return self.iconDataProvider:GetNumIcons() end,
    SetSelectedIconText = function() end,
    ReevaluateSelectedIcon = function() end,
}
-- where the game's list stands on the screen in a test: its first icon's left and top, the room from one icon to the
-- next, and an icon's size
LIST_AT = { left = 100, top = 555, step = 62, size = 50 }
local function iconWindow(f)
    for k, v in pairs(IconSelectorPopupFrameTemplateMixin) do f[k] = v end
    -- its black behind everything, at the template's 80% (SharedUIPanelTemplates.xml, BG)
    f.BG = f:CreateTexture()
    f.BG.colorTexture = { 0, 0, 0, 0.8 }
    -- as the client: a texture set by path reads back as its number
    -- as the game's template: the words and the box for a name, the words over the list, the list of kinds
    -- (a frame of the window's own, as in the game: what is made on it is in view while the window is)
    f.BorderBox = region()
    f.BorderBox.parent = f
    -- The icon picked, a button whose click shows it in the list (SelectedIconButtonMixin:OnClick); the name box, a
    -- typing box; the kinds of icons, a drop down of the three (UpdateDropdown), as the game's.
    local chosen = CreateFrame("Button", nil, f.BorderBox)
    chosen.SetIconTexture = function(self, v) self.v = v == QUESTION_PATH and 134400 or v end
    chosen.GetIconTexture = function(self) return self.v end
    chosen.SetIconSelector = function(self, owner) self.selector = owner end
    chosen:SetScript("OnClick", function(self)
        if self.selector and self.selector.IconSelector.index then self.selector.IconSelector:ScrollToSelectedIndex() end
    end)
    local kinds = CreateFrame("DropdownButton", nil, f.BorderBox)
    f.iconFilter = IconSelectorPopupFrameIconFilterTypes.All
    kinds:SetupMenu(function(_, root)
        for _, kind in ipairs({ "All", "Spell", "Item" }) do
            local value = IconSelectorPopupFrameIconFilterTypes[kind]
            root:CreateRadio(kind, function() return f.iconFilter == value end, function() f.iconFilter = value end)
        end
    end)
    for k, v in pairs({ EditBoxHeaderText = region(), OkayButton = region(), CancelButton = region(),
        IconSelectorEditBox = CreateFrame("EditBox", nil, f.BorderBox), SelectedIconArea = { SelectedIconButton = chosen },
        IconSelectionText = region(), IconTypeDropdown = kinds, IconDragArea = region() }) do
        f.BorderBox[k] = v
    end
    -- where the game's window has the two (SharedUIPanelTemplates.xml)
    f.BorderBox.IconSelectionText:SetPoint("TOPLEFT", f.BorderBox, "TOPLEFT", 24, -79)
    kinds:SetPoint("TOPRIGHT", f.BorderBox, "TOPRIGHT", -44, -68)
    f.IconSelector = {
        SetSelectedCallback = function(self, fn) self.picked = fn end,
        SetSelectedIndex = function(self, i) self.index = i end,
        GetSelectedIndex = function(self) return self.index end,
        SetSelectionsDataProvider = function(self, get, num) self.get, self.num = get, num end,
        ScrollToSelectedIndex = function(self) if self.index then self:ScrollToElementDataIndex(self.index) end end,
        -- its room on the screen (left, right, top, bottom: ten icons across, eight rows in view, LIST_AT)
        GetLeft = function() return LIST_AT.left - 5 end,
        GetRight = function() return LIST_AT.left + 10 * LIST_AT.step end,
        GetTop = function() return LIST_AT.top + 5 end,
        GetBottom = function() return LIST_AT.top - 8 * LIST_AT.step end,
        GetEffectiveScale = function() return 1 end,
        UpdateSelections = function(self) self.updates = (self.updates or 0) + 1 end,
        -- the list can be moved and sized, as any frame
        ClearAllPoints = function(self) self.point = nil end,
        SetPoint = function(self, ...) self.point = { ... } end,
        SetHeight = function(self, h) self.height = h end,
        -- (as large as the game's own window has it in Forever: a client of the classic kind gives it no size)
        SetSize = function(self, w, h) self.width, self.height = w, h end,
        GetWidth = function(self) return self.width or 494 end,
        GetHeight = function(self) return self.height or 361 end,
        GetFrameLevel = function() return 2 end,
        SetShown = function(self, on) self.hidden = not on end,
        IsShown = function(self) return not self.hidden end,
        IsVisible = function(self) return not self.hidden and f:IsVisible() end,
        GetNumSelections = function(self) return self.num and self.num() or 0 end,
        -- as the game's list (ScrollBoxSelectorMixin): ten icons to a row, eight rows in view, scrolled the least way
        -- that shows an icon asked for (ScrollBoxConstants.AlignNearest), and a button for each icon in view, which a
        -- click selects (SelectorButtonMixin.OnClick: the list's index and its callback, with the icon)
        GetStride = function() return 10 end,
        first = 1,
        ScrollToElementDataIndex = function(self, i, align)
            local start = i - (i - 1) % 10
            if start < self.first then
                self.first = start
            elseif start >= self.first + 80 then
                self.first = start - 70
            end
            self.scrolledTo, self.align = i, align
        end,
        EnumerateButtons = function(self)
            self.pool = self.pool or {}
            local out = {}
            for i = self.first, math.min(self:GetNumSelections(), self.first + 79) do
                local button = self.pool[#out + 1]
                if not button then
                    button = CreateFrame("Button", nil, f)
                    button:SetScript("OnClick", function(b)
                        self:SetSelectedIndex(b.index)
                        if self.picked then self.picked(b.index, self.get and self.get(b.index)) end
                    end)
                    function button:GetSelectionIndex() return self.index end
                    self.pool[#out + 1] = button
                end
                button.index = i
                -- where it stands: its column by its number, its row by the rows scrolled past
                local column, line = (i - 1) % 10, math.floor((i - self.first) / 10)
                local left, top = LIST_AT.left + column * LIST_AT.step, LIST_AT.top - line * LIST_AT.step
                button.rect = { left, left + LIST_AT.size, top, top - LIST_AT.size }
                out[#out + 1] = button
            end
            local k = 0
            return function()
                k = k + 1
                return out[k]
            end
        end,
    }
end
-- the game's gamepad mode (Forever's interface style for a controller), on while W.padUI is
InputUtil = { IsGamepadUIEnabled = function() return W.padUI == true end }
ScrollBoxConstants = { AlignCenter = 0.5, AlignNearest = -1 }

-- The game's slider with a stepper at each end (MinimalSliderWithSteppersTemplate, MinimalSlider.lua): Init
-- sets its ends and step and its value, then listens; each value it is moved to is written in its labels
-- by their formatters and told to those registered for it; a stepper moves it one step, not past an end.
MinimalSliderWithSteppersMixin = {
    Event = { OnValueChanged = "OnValueChanged", OnInteractStart = "OnInteractStart", OnInteractEnd = "OnInteractEnd" },
    Label = { Left = 1, Right = 2, Top = 3, Min = 4, Max = 5 },
}
function CreateMinimalSliderFormatter(_, value)
    if type(value) == "function" then return value end
    return function(v) return value == nil and v or value end
end
local function minimalSlider(f)
    -- its size as the template has it (MinimalSlider.xml)
    f:SetSize(250, 40)
    f.Slider = CreateFrame("Slider", nil, f)
    f.Back, f.Forward = CreateFrame("Button", nil, f), CreateFrame("Button", nil, f)
    f.LeftText, f.RightText = f:CreateFontString(), f:CreateFontString()
    f.Labels = { [1] = f.LeftText, [2] = f.RightText }
    f.callbacks = {}
    function f:RegisterCallback(event, fn, owner) self.callbacks[event] = { fn, owner } end
    function f:Init(value, low, high, steps, formatters)
        self.Slider:SetMinMaxValues(low, high)
        self.step, self.formatters = (high - low) / steps, formatters
        self.Slider.scripts.OnValueChanged = nil
        self.Slider:SetValue(value)
        for id, format in pairs(formatters or {}) do self.Labels[id]:SetText(format(value)) end
        self.Slider.scripts.OnValueChanged = function(_, v)
            for id, format in pairs(self.formatters or {}) do self.Labels[id]:SetText(format(v)) end
            local told = self.callbacks.OnValueChanged
            if told then told[1](told[2], v) end
        end
    end
    function f:SetValue(v) self.Slider:SetValue(v) end
    function f:GetValue() return self.Slider:GetValue() end
    function f:SetEnabled(on)
        self.sliderEnabled = on
        self.Slider:SetEnabled(on)
        self.Back:SetEnabled(on)
        self.Forward:SetEnabled(on)
    end
    function f:IsSliderEnabled() return self.sliderEnabled ~= false end
    f.Back.scripts.OnClick = function()
        f.Slider:SetValue(math.max(f.Slider.low, f.Slider:GetValue() - f.step))
    end
    f.Forward.scripts.OnClick = function()
        f.Slider:SetValue(math.min(f.Slider.high, f.Slider:GetValue() + f.step))
    end
end

-- The game's macro conditions: the first part of the line whose conditions hold is answered, without them, and the
-- unit it names (@unit), nil where it names none. Known here: [cursor] (something is carried) and [combat]; of a
-- unit (the target where none is named): help, harm, dead and exists; and mod:X, X a modified click of the game's
-- (SELFCAST, FOCUSCAST, MOUSEOVERCAST) or alt, shift or ctrl. Each with "no" before it. A client that does not know
-- [cursor] (W.noCursorWord) says so in chat and takes the condition as not met, with "no" before it too.
function SecureCmdOptionParse(text)
    W.asked = (W.asked or 0) + 1
    local KEYS = { alt = IsAltKeyDown, shift = IsShiftKeyDown, ctrl = IsControlKeyDown }
    for part in (text .. ";"):gmatch("([^;]*);") do
        local holds, rest, named = true, part, nil
        local conds, after = part:match("^%s*%[([^%]]*)%]%s*(.-)%s*$")
        if conds then
            rest = after
            for cond in conds:gmatch("[^,%s]+") do
                local at = cond:match("^@(.+)$")
                if at then named = at end
                local unit = named or "target"
                local no, word = cond:match("^(no)(.+)$")
                word = word or cond
                local met
                if at then
                    met = true
                elseif word:match("^mod:") then
                    met = false
                    for one in word:sub(5):gmatch("[^/]+") do
                        if KEYS[one] then
                            met = met or KEYS[one]()
                        else
                            met = met or IsModifiedClick(one)
                        end
                    end
                elseif word == "help" then
                    met = UnitExists(unit) and UnitCanAssist("player", unit)
                elseif word == "harm" then
                    met = UnitExists(unit) and UnitCanAttack("player", unit)
                elseif word == "dead" then
                    met = UnitIsDead(unit)
                elseif word == "exists" then
                    met = UnitExists(unit)
                elseif word == "cursor" then
                    if W.noCursorWord then
                        W.chat[#W.chat + 1] = "Unknown macro option: " .. cond
                        holds = false
                    end
                    -- In a fight the game answers that nothing is carried, whatever is.
                    met = W.cursor ~= nil and W.combat ~= true
                elseif word == "combat" then
                    met = W.combat == true
                else
                    error("the harness knows no macro condition " .. cond)
                end
                if no then met = not met end
                if not met then holds = false end
            end
        end
        if holds then return (rest:gsub("^%s+", ""):gsub("%s+$", "")), named end
    end
    return nil
end

function CreateFrame(otype, name, parent, template)
    local protected = template ~= nil and template:find("Secure") ~= nil
    local f = setmetatable({ name = name, scripts = {}, attrs = {}, shown = true, otype = otype, parent = parent,
        protected = protected, template = template }, Frame)
    if template == "IconSelectorPopupFrameTemplate" then iconWindow(f) end
    if template == "MinimalSliderWithSteppersTemplate" then minimalSlider(f) end
    -- the game's search box: a prompt of its own inside it
    if template == "SearchBoxTemplate" then f.Instructions = region() end
    -- the game's box to tick: its words beside it
    if template == "UICheckButtonTemplate" then f.Text = f:CreateFontString() end
    -- the game's flat panel: its title is a text of its own in the bar at its top
    if template == "DefaultPanelFlatTemplate" then f.TitleContainer = { TitleText = region() } end
    -- the game's popup: its background art, and it takes the keyboard for its own keys (enableKeyboard="true")
    if template == "StaticPopupBaseTemplate" then
        f.keyboard = true
        f.BG = { Top = f:CreateTexture(), Bottom = f:CreateTexture() }
    end
    -- the game's icon button of its selector lists: an icon and a mark for the one picked
    if template == "SelectorButtonTemplate" then
        f.Icon, f.SelectedTexture = f:CreateTexture(), f:CreateTexture()
        f.SelectedTexture:Hide()
        f.SetIconTexture = function(self, v) self.Icon:SetTexture(v) end
        f.GetIconTexture = function(self) return self.Icon.texture end
    end
    if name then W.frames[name] = f; _G[name] = f end
    W.all[#W.all + 1] = f
    return f
end
function EnumerateFrames(prev)
    if not prev then return W.all[1] end
    for i, f in ipairs(W.all) do
        if f == prev then return W.all[i + 1] end
    end
end

DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) W.chat[#W.chat + 1] = msg end }
UIErrorsFrame = { AddMessage = function(_, msg) W.errors[#W.errors + 1] = msg end }
function GetTime() return W.clock end
function InCombatLockdown() return W.combat end
-- A unit's buffs by name (W.buffs[unit][name] = true), as the client reads one; whether the target is a friend
-- (W.friend); the game's red words when a stronger buff stands; and the place each of the game's /castsequence has
-- come to (W.sequence[its text], the first when none), as its QueryCastSequence tells it.
C_UnitAuras = {
    GetAuraDataBySpellName = function(unit, name, filter)
        local on = W.buffs and W.buffs[unit]
        -- (a number there: when it ends, by GetTime; true: it has no end)
        if filter == "HELPFUL" and on and on[name] then
            return { name = name, expirationTime = type(on[name]) == "number" and on[name] or 0 }
        end
        return nil
    end,
    -- the player's own buff by its spell: W.on, the spells that are on; W.hideBuffs: kept from addons, as in a fight
    GetPlayerAuraBySpellID = function(id)
        assert(not W.hideBuffs, "a buff the game keeps from addons was asked for")
        return W.on and W.on[id] and { spellId = id, sourceUnit = W.caster or "player" } or nil
    end,
}
-- a spell put on or ended by a press: at once, or with W.slow a moment after the click, as a server answers
function AnswerToggle(spell, on)
    local function Now()
        W.on = W.on or {}
        W.on[spell] = on
    end
    if W.slow then W.queue[#W.queue + 1] = Now else Now() end
end
C_Secrets = { ShouldSpellAuraBeSecret = function() return W.hideBuffs == true end }
WOW_PROJECT_ID = 18
function UnitIsUnit(a, b) return a == b end
function UnitCanAssist(_, unit)
    return unit == "player" or (unit == "target" and W.target ~= nil and W.friend == true)
        or (unit == "focus" and W.focusUnit ~= nil and W.focusFriend == true)
        or (unit == "mouseover" and W.mouseover ~= nil and W.mouseoverFriend == true)
end
-- An enemy: the target with W.enemy, the focus with W.focusEnemy, the unit under the mouse with W.mouseoverEnemy;
-- a dead one by W.dead[unit].
function UnitCanAttack(_, unit)
    return (unit == "target" and W.target ~= nil and W.enemy == true)
        or (unit == "focus" and W.focusUnit ~= nil and W.focusEnemy == true)
        or (unit == "mouseover" and W.mouseover ~= nil and W.mouseoverEnemy == true)
end
function UnitIsDead(unit) return W.dead ~= nil and W.dead[unit] == true end
SPELL_FAILED_AURA_BOUNCED = "A more powerful spell is already active"
function QueryCastSequence(sequence) return (W.sequence and W.sequence[sequence]) or 1 end
-- the game's own tie between a scroll frame and its bar (ScrollUtil.lua)
ScrollUtil = { InitScrollFrameWithScrollBar = function(scroll, bar) scroll.bar, bar.scrolls = bar, scroll end }
C_Timer = {
    After = function(_, fn) W.queue[#W.queue + 1] = fn end,
    NewTicker = function(_, fn) W.ticker = fn end,
}
local function flush()
    covering()
    local q = W.queue
    W.queue = {}
    -- (W.step: the time one pass takes, where a test is of what comes within a second)
    W.clock = W.clock + (W.step or 10)
    for _, fn in ipairs(q) do fn() end
    -- a run that asks for it has the once-a-second ticker pass with the time
    if PUMP_TICKER and W.ticker then W.ticker() end
    -- drawn frames between timers: a third of a second of them
    for _ = 1, 6 do
        for _, f in ipairs(W.all) do
            if f.scripts.OnUpdate and f:IsVisible() then f.scripts.OnUpdate(f, 0.05) end
        end
    end
end
-- The game's tooltip. SetAction fills it with what a bar slot holds and shows it (tip.action). An addon
-- listening in on that call does so from its load on: here each login loads the addon again, so the
-- listeners of earlier logins listen still, each to its own copy of the addon.
local function setAction(self, slot)
    self.action, self.shown = slot, true
    return HasAction(slot)
end
GameTooltip = {
    -- its owner, where by it, and how far from there
    SetOwner = function(self, owner, anchor, x, y) self.owner, self.anchor, self.offX, self.offY = owner, anchor, x, y end,
    GetOwner = function(self) return self.owner end,
    IsOwned = function(self, owner) return self.owner == owner end,
    IsShown = function(self) return self.shown == true end,
    Hide = function(self) self.owner, self.shown, self.action = nil, false, nil end,
    Show = function(self) self.shown = true end,
    SetAction = setAction,
    -- its lines, each with the color it was given (W.tipLines)
    SetText = function(_, text, r, g, b)
        -- as the game's: a title that is no text is an error (Usage: self:SetText(text [, color, alpha, wrap]))
        if type(text) ~= "string" and type(text) ~= "number" then
            error("bad argument #2 to '?' (Usage: self:SetText(text [, color, alpha, wrap]))", 2)
        end
        W.tipLines = { { text, r, g, b } }
    end,
    AddLine = function(_, text, r, g, b)
        W.tipLines = W.tipLines or {}
        W.tipLines[#W.tipLines + 1] = { text, r, g, b }
    end,
    -- what the tooltip was asked to show, by which of the game's calls
    SetItemByID = function(_, id) W.tip = { item = id } end,
    SetToyByItemID = function(_, id) W.tip = { toy = id } end,
    SetMountBySpellID = function(_, id) W.tip = { mount = id } end,
    SetCompanionPet = function(_, guid) W.tip = { pet = guid } end,
    -- The client's call takes the set's number (C_TooltipInfo.GetEquipmentSet(setID)) and errors on a name.
    SetEquipmentSet = function(_, id)
        if type(id) ~= "number" then
            error("bad argument #1 to '?' (outside of expected range -2147483648 to 2147483647 - Usage: local data = "
                .. "C_TooltipInfo.GetEquipmentSet(setID))", 2)
        end
        W.tip = { gear = id }
    end,
    SetOutfit = function(_, id) W.tip = { outfit = id } end,
    -- the spell asked for, and whether its rank was asked for with it
    SetSpellByID = function(_, id, _, subtext) W.tip = { id = id, rank = subtext == true } end,
}
-- The game's button frame art, by its own size: a ring of 46 by 45, alone
-- on a bar, or in a 51 square with its shadow for a button off the bars.
local ART_SIZE = {
    ["UI-HUD-ActionBar-IconFrame"] = { 46, 45 }, ["UI-HUD-ActionBar-IconFrame-Down"] = { 46, 45 },
    ["UI-HUD-ActionBar-IconFrame-AddRow"] = { 51, 51 }, ["UI-HUD-ActionBar-IconFrame-AddRow-Down"] = { 51, 51 },
    ["UI-HUD-ActionBar-IconFrame-Mouseover"] = { 46, 45 }, ["UI-HUD-ActionBar-IconFrame-Background"] = { 46, 45 },
    ["common-mask-circle"] = { 256, 256 },
}
RING_W, RING_H = 46, 45
-- the gray the game's bar buttons show a key in; the key font's own is 0.6
ACTIONBAR_HOTKEY_FONT_COLOR = { GetRGB = function() return 0.8, 0.8, 0.8 end }
-- the red the game writes a bar key in out of range, and its dot for the range of a button with no key
RED_FONT_COLOR = { GetRGB = function() return 1, 0.1, 0.1 end }
-- An item's tooltip: its name, the game's line for a conjured one (W.items[id].conjured) and the lines it has
-- besides (W.items[id].says). As data on the later clients (C_TooltipInfo); the earlier ones have a tooltip frame
-- alone (W.noTipData: Frame:SetHyperlink).
ITEM_CONJURED = "Conjured Item"
WorldFrame = {}
function Frame:SetOwner(owner, anchor) self.tipOwner, self.tipAnchor = owner, anchor end
-- (on Frame: this chunk has no local names to spare)
function Frame.TipText(id)
    local item = W.items and W.items[id]
    if item and item.unknown then return {} end
    local lines = { item and item.name or ("Item " .. tostring(id)) }
    if item and item.conjured then lines[#lines + 1] = ITEM_CONJURED end
    for _, line in ipairs(item and item.says or {}) do lines[#lines + 1] = line end
    return lines
end
C_TooltipInfo = setmetatable({}, { __index = function(_, key)
    if key ~= "GetItemByID" or W.noTipData then return nil end
    return function(id)
        W.tipReads = (W.tipReads or 0) + 1
        local out = { lines = {} }
        for i, text in ipairs(Frame.TipText(id)) do out.lines[i] = { leftText = text } end
        return out
    end
end })
-- A tooltip made with no template: it has a name, its first line is given to it, and the client makes the lines
-- after that itself, each a global under the tooltip's name. Hidden, it has no owner.
function Frame:AddFontStrings(left)
    assert(self.otype == "GameTooltip" and type(self.name) == "string", "TEST: a tooltip with no name takes no lines")
    self.tipLines = { left }
    _G[self.name .. "TextLeft1"] = left
end
function Frame:NumLines() return self.tipCount or 0 end
function Frame:SetHyperlink(link)
    assert(self.otype == "GameTooltip" and self.tipOwner ~= nil, "TEST: a tooltip filled with no owner set")
    assert(self.template == nil, "TEST: a tooltip made from the game's template runs the game's scripts")
    assert(self.tipLines, "TEST: a tooltip with no first line of its own shows nothing")
    W.tipReads = (W.tipReads or 0) + 1
    local lines = Frame.TipText(tonumber(link:match("^item:(%d+)$")))
    for i, text in ipairs(lines) do
        if not self.tipLines[i] then
            self.tipLines[i] = self:CreateFontString()
            _G[self.name .. "TextLeft" .. i] = self.tipLines[i]
        end
        self.tipLines[i]:SetText(text)
    end
    self.tipCount = #lines
    self.shown = true
end
RANGE_INDICATOR = "\226\151\143"
-- whether this client has a template: every one asked of, but those a test takes away (W.noTemplate)
C_XMLUtil = { GetTemplateInfo = function(name)
    if W and W.noTemplate and W.noTemplate[name] then return nil end
    return { type = "Frame", width = 0, height = 0 }
end }
C_Texture = { GetAtlasInfo = function(atlas)
    if W.noArt == atlas then return nil end
    local size = ART_SIZE[atlas]
    return size and { width = size[1], height = size[2] } or {}
end }
-- The rest of a frame once its events are told: the game runs the script for a drawn frame of every frame in
-- view, one put in view by a handler earlier in that frame among them. No time passes.
function drawn()
    for _, f in ipairs(W.all) do
        if f.scripts.OnUpdate and f:IsVisible() then f.scripts.OnUpdate(f, 0) end
    end
end

local function flushAll()
    for _ = 1, 400 do
        if #W.queue == 0 then return end
        flush()
    end
    error("timers never ran dry")
end
-- The macro list as the game keeps it: by place, in name order, names shared freely. W.macros: name to
-- icon and text, for macros with a name of their own; W.shared: more macros, each { name, icon, text },
-- which may share a name. With neither set, any macro asked for by name exists.
local function macroList()
    local out = {}
    for name, m in pairs(W.macros or {}) do out[#out + 1] = { name = name, icon = m[1], body = m[2], own = m, order = 0 } end
    for i, m in ipairs(W.shared or {}) do out[#out + 1] = { name = m[1], icon = m[2], body = m[3], own = m, order = i } end
    table.sort(out, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.order < b.order
    end)
    return out
end
local function macroAt(x)
    local list = macroList()
    if type(x) == "number" then return list[x], x end
    for i, m in ipairs(list) do
        if m.name == x then return m, i end
    end
end
local function macroPlace(own)
    for i, m in ipairs(macroList()) do
        if m.own == own then return i end
    end
end
function GetCursorInfo()
    local c = W.cursor
    if not c then return end
    -- a carried macro is known by its place in the list
    if c[1] == "macro" and c.own then return "macro", macroPlace(c.own) end
    return c[1], c[2], c[3], c[4], c[5]
end
function ClearCursor()
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
end
-- A controller: W.pad is the one plugged in, nil for none. Plugged in is not
-- in use: W.padInUse is the game's own word on which input is in use.
C_GamePad = {
    GetActiveDeviceID = function() return W.pad end,
    GetDeviceMappedState = function() return { labelStyle = "Letters" } end,
    IsEnabled = function() return W.padOff ~= true end,
}
function IsBindingForGamePad(key) return type(key) == "string" and key:find("PAD", 1, true) ~= nil end
-- a command's keys, those of the input in use first: what the game's bars show
function GetBindingKey(command)
    local first, rest = {}, {}
    for key, action in pairs(W.base) do
        if action == command then
            local list = IsBindingForGamePad(key) == (W.padInUse == true) and first or rest
            list[#list + 1] = key
        end
    end
    table.sort(first)
    table.sort(rest)
    for _, key in ipairs(rest) do first[#first + 1] = key end
    return table.unpack(first)
end
-- every command the game knows: ours come from Bindings.xml, bound or not
local DEFINED = {}
do
    local file = io.open("Bindings.xml")
    if file then
        -- a row marked hidden is a command like any other, and no row of the key menu
        for row in file:read("a"):gmatch("<Binding [^>]+>") do
            if not row:find('hidden="true"', 1, true) then DEFINED[#DEFINED + 1] = row:match('name="([%w_]+)"') end
        end
        file:close()
    end
end
local function commands()
    local seen, out = {}, {}
    for _, action in ipairs(DEFINED) do
        seen[action] = true
        out[#out + 1] = action
    end
    for _, action in pairs(W.base) do
        if not seen[action] then
            seen[action] = true
            out[#out + 1] = action
        end
    end
    table.sort(out)
    return out
end
function GetNumBindings() return #commands() end
-- a command and its heading, as the key menu lists it; ours are the rows of Bindings.xml
function GetBinding(n)
    local command = commands()[n]
    return command, command and command:find("^FALLENSFLYOUTS_") and "BINDING_HEADER_FALLENSFLYOUTS" or nil
end
-- a key given to a command by code, as the key menu gives it
function SetBinding(key, command)
    W.base[key] = command
    fire("UPDATE_BINDINGS")
    return true
end
-- the game's keys kept: which set (W.savedSet), and how often
function GetCurrentBindingSet() return 2 end
function SaveBindings(set)
    W.savedSet = set
    W.saves = (W.saves or 0) + 1
end
-- a pad button comes back as its symbol, any other key shortened
function GetBindingText(key)
    if key:find("PAD", 1, true) then return "|A:Gamepad_Gen_" .. key .. ":14:14|a" end
    return (key:gsub("SHIFT%-", "s-"):gsub("CTRL%-", "c-"):gsub("ALT%-", "a-"))
end
KEY_ABBR_PADDUP_LTR = "|A:Gamepad_Ltr_Up:14:14|a"
-- a key with no symbol of its own: the game hands back words
KEY_ABBR_PAD3_LTR = "X button"
-- a character's own bars: swap trades slots 1 and 2, shift gives it other spells
local function own(slot)
    if char.swap and slot <= 2 then return 3 - slot end
    return slot
end
-- a slot holds its bar's own spell unless something was placed on it by hand (W.placed)
function HasAction(slot)
    local placed = W.placed and W.placed[slot]
    if placed ~= nil then return placed ~= false end
    return (slot >= 1 and slot <= 3) or (slot >= 13 and slot <= 15)
end
function GetActionInfo(slot)
    local placed = W.placed and W.placed[slot]
    -- a toy, as "item", or a mount, as "summonmount", with its number
    if type(placed) == "table" and placed[1] ~= "macro" then return placed[1], placed[2] end
    -- a macro: its place in the list, and no word on what it stands for (seen on Forever: "macro", 6, "")
    if type(placed) == "table" then
        local place = placed.own and macroPlace(placed.own)
        if not place and (W.macros or W.shared) then place = select(2, macroAt(placed[2])) end
        return placed[1], place or 1, ""
    end
    if placed then return "spell", placed, "spell" end
    if placed == false or not HasAction(slot) then return nil end
    return "spell", 100 + own(slot) + (char.shift or 0), "spell"
end
-- Toys and mounts. W.toys by number; W.mounts as { id, spell, name, icon } in journal order.
-- Cursor: toy "item", mount "mount"; slot: "item" and "summonmount". The bags hold no toy (W.bags).
do
    local function mountBy(field, value)
        for i, m in ipairs(W.mounts or {}) do
            if m[field] == value then return m, i end
        end
    end
    function PlayerHasToy(id) return W.toys ~= nil and W.toys[id] == true end
    C_ToyBox = {
        GetToyInfo = function(id)
            if W.toys and W.toys[id] then return id, "toy " .. id, id end
        end,
        IsToyUsable = function(id) return W.toys ~= nil and W.toys[id] == true and not (W.toyUnusable and W.toyUnusable[id]) end,
        PickupToyBoxItem = function(id)
            if W.toys and W.toys[id] then W.cursor = { "item", id, "link" } end
        end,
    }
    C_MountJournal = {
        GetMountInfoByID = function(id)
            local m = mountBy("id", id)
            if m then return m.name, m.spell, m.icon, false, m.usable ~= false, 0, false, false, nil, false, true, m.id end
        end,
        GetMountFromSpell = function(spell)
            local m = mountBy("spell", spell)
            return m and m.id or nil
        end,
        GetNumDisplayedMounts = function() return #(W.mounts or {}) end,
        GetDisplayedMountInfo = function(i)
            local m = (W.mounts or {})[i]
            if m then return m.name, m.spell, m.icon, false, true, 0, false, false, nil, false, true, m.id, false end
        end,
        Pickup = function(i)
            local m = (W.mounts or {})[i]
            if m then W.cursor = { "mount", m.id, i } end
        end,
    }
    -- W.pets: { guid, name, icon }; cursor "battlepet" and the GUID, slot "summonpet" and the GUID.
    local function petBy(guid)
        for _, p in ipairs(W.pets or {}) do
            if p.guid == guid then return p end
        end
    end
    C_PetJournal = {
        GetPetInfoByPetID = function(guid)
            local p = petBy(guid)
            if p then return 1, p.custom, 25, 0, 0, 1, false, p.name, p.icon end
        end,
        PetIsSummonable = function(guid) return petBy(guid) ~= nil end,
        GetNumPets = function() return #(W.pets or {}), #(W.pets or {}) end,
        GetPetInfoByIndex = function(i)
            local p = (W.pets or {})[i]
            if p then return p.guid end
        end,
        PickupPet = function(guid)
            if petBy(guid) then W.cursor = { "battlepet", guid } end
        end,
        GetSummonedPetGUID = function() return W.summoned end,
    }
    -- W.gearSets: { id, name, icon }; cursor and slot "equipmentset" and its name.
    local function gearBy(field, value)
        for _, g in ipairs(W.gearSets or {}) do
            if g[field] == value then return g end
        end
    end
    C_EquipmentSet = {
        GetEquipmentSetIDs = function()
            local out = {}
            for _, g in ipairs(W.gearSets or {}) do out[#out + 1] = g.id end
            return out
        end,
        GetEquipmentSetID = function(name)
            local g = gearBy("name", name)
            return g and g.id or nil
        end,
        GetEquipmentSetInfo = function(id)
            local g = gearBy("id", id)
            if g then return g.name, g.icon, g.id, g.equipped == true, 10, 10, 0, 0, 0 end
        end,
        PickupEquipmentSet = function(id)
            local g = gearBy("id", id)
            if g then W.cursor = { "equipmentset", g.name } end
        end,
    }
    -- W.outfits: the character's transmog outfits, each { id, name, icon, index, off }: `index` its place in the
    -- player's list, which the game's "outfit" action goes by, and `off` switched off by the game. As the
    -- client's own code has them: the Transmogrify window puts one on the cursor as "outfit" and its number, a
    -- bar slot keeps it the same way, and number 0 is the game's Show Equipped Gear, a spell by name and picture
    -- (W.bareGear: what a bar slot says it holds in its place, { "outfit", 0 } unless a test says otherwise).
    local function outfitBy(id)
        for _, o in ipairs(W.outfits or {}) do
            if o.id == id then return o end
        end
    end
    -- the two spells are numbers of the test's own
    Constants = { TransmogOutfitDataConsts = { CLEAR_TRANSMOG_OUTFIT_MANUAL_SPELL_ID = 9801,
        EQUIP_TRANSMOG_OUTFIT_MANUAL_SPELL_ID = 9802 } }
    C_TransmogOutfitInfo = {
        GetOutfitInfo = function(id)
            local o = outfitBy(id)
            if not o then return nil end
            return { outfitID = o.id, name = o.name, icon = o.icon, situationCategories = {}, isEventOutfit = false,
                isDisabled = o.off == true, playerFacingOutfitIndex = o.index }
        end,
        GetOutfitsInfo = function()
            local out = {}
            for _, o in ipairs(W.outfits or {}) do out[#out + 1] = C_TransmogOutfitInfo.GetOutfitInfo(o.id) end
            return out
        end,
        GetActiveOutfitID = function() return W.outfitWorn or 0 end,
        InTransmogEvent = function() return W.transmogEvent == true end,
        PickupOutfit = function(id)
            if id == 0 or outfitBy(id) then W.cursor = { "outfit", id } end
        end,
    }
    -- what a slot held, on the cursor as picking it up puts it there
    local function lifted(kind, had, name, was)
        if kind == "macro" then return { "macro", name, own = type(was) == "table" and was.own or nil } end
        if kind == "item" then return { "item", had, "link" } end
        if kind == "summonmount" then return { "mount", had, select(2, mountBy("id", had)) } end
        if kind == "summonpet" then return { "battlepet", had } end
        if kind == "equipmentset" then return { "equipmentset", had } end
        if kind == "outfit" then return { "outfit", had } end
        if type(was) == "table" and was.bare then return { "outfit", 0 } end
        return had and { "spell", 7, "spell", had, had } or nil
    end
    -- what is carried goes onto the slot; what the slot held comes onto the cursor
    function PlaceAction(slot)
        local carried = W.cursor
        local what = carried and carried[1]
        if not (what == "spell" or what == "macro" or what == "item" or what == "mount" or what == "battlepet"
            or what == "equipmentset" or what == "outfit") then
            return
        end
        local kind, had = GetActionInfo(slot)
        local name = GetActionText(slot)
        W.placed = W.placed or {}
        local was = W.placed[slot]
        if what == "macro" then
            W.placed[slot] = { "macro", carried[2], own = carried.own }
        elseif what == "item" then
            W.placed[slot] = { "item", carried[2] }
        elseif what == "mount" then
            W.placed[slot] = { "summonmount", carried[2] }
        elseif what == "battlepet" then
            W.placed[slot] = { "summonpet", carried[2] }
        elseif what == "equipmentset" then
            W.placed[slot] = { "equipmentset", carried[2] }
        elseif what == "outfit" and carried[2] == 0 then
            -- Show Equipped Gear: what the slot says of it, and the game's own word that it is that
            local says = W.bareGear or { "outfit", 0 }
            W.placed[slot] = { says[1], says[2], bare = true }
        elseif what == "outfit" then
            W.placed[slot] = { "outfit", carried[2] }
        else
            W.placed[slot] = carried[4]
        end
        W.cursor = lifted(kind, had, name, was)
        fire("ACTIONBAR_SLOT_CHANGED", slot)
        -- the cursor left empty, the bars' empty slots hide again
        if not W.cursor then fire("ACTIONBAR_HIDEGRID") end
    end
    -- what a slot holds comes onto the cursor and the slot is left empty
    function PickupAction(slot)
        local kind, had = GetActionInfo(slot)
        if not kind then return end
        local name = GetActionText(slot)
        local was = W.placed and W.placed[slot]
        W.placed = W.placed or {}
        W.placed[slot] = false
        W.cursor = lifted(kind, had, name, was)
        fire("ACTIONBAR_SLOT_CHANGED", slot)
    end
end
-- a call runs after another's, as the client lets an addon listen in
-- As the client: what is hooked on runs after the function, and an error of its own is reported and goes no
-- further (the function's caller is not stopped by it).
function hooksecurefunc(holder, name, after)
    local first = holder[name]
    holder[name] = function(...)
        local out = { first(...) }
        local ok, err = pcall(after, ...)
        if not ok then geterrorhandler()(err) end
        return table.unpack(out)
    end
end
-- the client's own word on where code is run from, as text
function debugstack() return "(the fake client keeps no stack)" end
-- a slot's icon: a macro's own, a spell's
function GetActionTexture(slot)
    local placed = W.placed and W.placed[slot]
    if type(placed) == "table" and placed[1] ~= "macro" then return placed[2] end
    if type(placed) == "table" then
        local place = placed.own and macroPlace(placed.own)
        local m = macroAt(place or placed[2])
        return m and m.icon or 1234
    end
    local kind, id = GetActionInfo(slot)
    if kind == "spell" then return id end
end
-- a macro on a slot is known to the bars by its name
function GetActionText(slot)
    local placed = W.placed and W.placed[slot]
    return type(placed) == "table" and placed[1] == "macro" and placed[2] or nil
end
-- W.macroSpell: the spell the game names for a macro just now, by the macro's text; with none set, no macro
-- stands for a spell
function GetMacroSpell(x)
    if not W.macroSpell then return nil end
    local m = macroAt(x)
    return m and W.macroSpell[m.body] or nil
end
-- W.macroItem: the item the game names for a macro that uses one, by the macro's text: its name and its link
function GetMacroItem(x)
    local m = W.macroItem and macroAt(x)
    local id = m and W.macroItem[m.body]
    if not id then return nil end
    return "Item " .. id, "|cffffffff|Hitem:" .. id .. "::::::::::::|h[Item " .. id .. "]|h|r"
end
-- a macro by its place in the list or by its name (the first of that name)
function GetMacroInfo(x)
    if W.macros or W.shared then
        local m = macroAt(x)
        if m then return m.name, m.icon, m.body end
        return nil
    end
    return "Macro" .. tostring(x), 1234
end
-- a macro's place in the list by its name, 0 for none (the client's own answer)
function GetMacroIndexByName(name)
    local m, at = macroAt(name)
    return m and at or 0
end
function GetNumMacros()
    if W.macros or W.shared then return #macroList(), 0 end
    return 0, 0
end
function CreateMacro(name, icon, body)
    assert(not W.combat, "CreateMacro in a fight")
    if W.macroFull then error("the macro list is full") end
    W.macros = W.macros or {}
    local own = { icon, body }
    if W.macros[name] or macroAt(name) then
        -- a second macro of a name: the game makes it all the same
        W.shared = W.shared or {}
        own = { name, icon, body }
        W.shared[#W.shared + 1] = own
    else
        W.macros[name] = own
    end
    W.macroCount = (W.macroCount or 0) + 1
    fire("UPDATE_MACROS")
    return macroPlace(own)
end
-- A macro given a name or an icon: the bar slots that hold it show its new name, as the game's do.
function EditMacro(x, name, icon)
    assert(not W.combat, "EditMacro in a fight")
    local m = macroAt(x)
    if not m then return nil end
    if W.macros and W.macros[m.name] == m.own then
        if name and name ~= m.name then
            W.macros[m.name] = nil
            W.macros[name] = m.own
        end
        if icon then m.own[1] = icon end
    else
        if name then m.own[1] = name end
        if icon then m.own[2] = icon end
    end
    for _, held in pairs(W.placed or {}) do
        if type(held) == "table" and held[1] == "macro" and (held.own == m.own or held[2] == m.name) and name then held[2] = name end
    end
    fire("UPDATE_MACROS")
    return macroPlace(m.own)
end
function DeleteMacro(x)
    local m = macroAt(x)
    if not m then return end
    if W.macros and W.macros[m.name] == m.own then
        W.macros[m.name] = nil
    else
        for i, own in ipairs(W.shared or {}) do
            if own == m.own then
                table.remove(W.shared, i)
                break
            end
        end
    end
    -- as the game: a deleted macro is off every bar button that held it
    for slot, held in pairs(W.placed or {}) do
        local same = type(held) == "table" and held[1] == "macro"
            and (held.own == m.own or (held.own == nil and held[2] == m.name))
        if same then
            W.placed[slot] = false
            fire("ACTIONBAR_SLOT_CHANGED", slot)
        end
    end
    fire("UPDATE_MACROS")
end
function UnitLevel() return W.level or 10 end
function GetLocale() return "enUS" end
function GetPhysicalScreenSize() return 2560, 1440 end
date = os.date
function strsplit(sep, text)
    local out = {}
    for piece in (text .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = piece end
    return table.unpack(out)
end
-- W.bags: the items in the bags, one stack each; W.items: what the game knows of an item
C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and #(W.bags or {}) or 0 end,
    GetContainerItemID = function(bag, slot) return bag == 0 and (W.bags or {})[slot] or nil end,
    -- W.questItems[id]: a quest item to the game
    GetContainerItemQuestInfo = function(bag, slot)
        local id = bag == 0 and (W.bags or {})[slot]
        return { isQuestItem = id ~= nil and W.questItems ~= nil and W.questItems[id] == true, isActive = false }
    end,
}
-- W.questLog: the quests in the log, each the item its row has a button for, or false
C_QuestLog = { GetNumQuestLogEntries = function() return #(W.questLog or {}) end }
function GetQuestLogSpecialItemInfo(i)
    local id = W.questLog and W.questLog[i]
    if id then return "|cffffffff|Hitem:" .. id .. "::::|h[Item]|h|r", 1, 0, false end
end
C_Spell = {
    -- W.spellOverrides: what a spell turns into now; else itself
    GetOverrideSpell = function(id) return W.spellOverrides and W.spellOverrides[id] or id end,
    PickupSpell = function(id) W.cursor = { "spell", 7, "spell", id, id } end,
    -- W.helpful, W.harmful: the spells that are for friends, for foes; one in neither is for anyone
    IsSpellHelpful = function(id) return W.helpful ~= nil and W.helpful[id] == true end,
    -- W.uses: a spell's charges or uses; the client answers in words, a star past the most asked for
    GetSpellDisplayCount = function(id, most, over)
        local n = W.uses and W.uses[id]
        if not n then return "" end
        return n > (most or 9999) and (over or "*") or tostring(n)
    end,
    IsSpellHarmful = function(id) return W.harmful ~= nil and W.harmful[id] == true end,
    GetSpellTexture = function(id) return id end,
    -- W.ranks: spells that are ranks of one spell, id to its name and rank
    -- W.spellNames: a name of a spell's own, by its id
    GetSpellName = function(id)
        if W.spellNames and W.spellNames[id] then return W.spellNames[id] end
        local ranked = W.ranks and W.ranks[id]
        return ranked and ranked[1] or ("Spell " .. id)
    end,
    GetSpellSubtext = function(id)
        local ranked = W.ranks and W.ranks[id]
        return ranked and ranked[2] and ("Rank " .. ranked[2]) or ""
    end,
    -- W.passive: spells that are never cast (a gathering skill of the classic clients)
    IsSpellPassive = function(id) return W.passive ~= nil and W.passive[id] == true end,
    -- the spell a name stands for, as a macro reads it: "Name(Rank n)" that rank, a name alone its highest rank
    GetSpellIDForSpellIdentifier = function(text)
        -- (a spell with a name of its own, by that name; with a bracket in it, by the name and an empty rank)
        -- (of several spells of one name, the one the character has, as the client answers)
        local named
        for id, name in pairs(W.spellNames or {}) do
            local bracketed = name:find("(", 1, true) ~= nil
            if (text == name and not bracketed) or text == name .. "()" then
                if W.knownSpells and W.knownSpells[id] then return id end
                named = named or id
            end
        end
        if named then return named end
        local plain = tonumber(tostring(text):match("^Spell (%d+)$"))
        if plain and W.unlearned and W.unlearned[plain] then return nil end
        if plain then return plain end
        local best, top
        for spell, ranked in pairs(W.ranks or {}) do
            if text == ranked[1] .. "(Rank " .. tostring(ranked[2]) .. ")" then return spell end
            if text == ranked[1] and (not top or (ranked[2] or 0) > top) then best, top = spell, ranked[2] or 0 end
        end
        return best
    end,
    -- a spell's own cooldown, else the global one, else none
    GetSpellCooldown = function(id)
        return W.cooling[id] or W.gcd or { startTime = 0, duration = 0, isActive = false, modRate = 1 }
    end,
    IsCurrentSpell = function(id) return W.going ~= nil and W.going[id] == true end,
    IsSpellUsable = function(id)
        assert(not W.breakDrawing, "TEST: drawing breaks")
        return not (W.short[id] or W.unusable[id]), W.short[id] or false
    end,
    -- W.target: there is one; W.far: the spells that do not reach it; W.rangeless: those that ask no
    -- range; W.hideRange: a value the client hands out in place of the answer
    -- Of another unit: the player is always in reach; W.farOf[unit]: the spells that do not reach that one.
    IsSpellInRange = function(id, unit)
        assert(unit == "target" or unit == "player" or unit == "focus" or unit == "mouseover",
            "TEST: range asked of " .. tostring(unit))
        if not UnitExists(unit) or (W.rangeless and W.rangeless[id]) then return nil end
        if W.hideRange ~= nil then return W.hideRange end
        if unit == "player" then return true end
        local far = unit == "target" and W.far or (W.farOf and W.farOf[unit])
        return not (far and far[id])
    end,
}
-- plain numbers inside, never read by the addon
function C_Spell.GetSpellCooldownDuration(id)
    local info = W.cooling[id] or W.gcd
    if not info then return { start = 0, duration = 0, active = false } end
    return { start = info.startTime, duration = info.duration, active = true }
end
-- An item not loaded (`unknown`) loads only once asked (GetItemInfo, RequestLoadItemDataByID), then fires.
-- `held`: asked, not loaded yet. W.wordless: loads with no event. W.itemsAsked counts asks by item.
local function askItem(id)
    local item = W.items and W.items[id]
    if not (item and item.unknown) then return end
    W.itemsAsked = W.itemsAsked or {}
    W.itemsAsked[id] = (W.itemsAsked[id] or 0) + 1
    if item.held or item.loading then return end
    item.loading = true
    W.queue[#W.queue + 1] = function()
        item.loading = nil
        if not item.unknown or item.held then return end
        item.unknown = nil
        if not W.wordless then
            fire("GET_ITEM_INFO_RECEIVED", id, true)
            fire("ITEM_DATA_LOAD_RESULT", id, true)
        end
    end
end
C_Item = {
    IsHelpfulItem = function(id) return W.helpful ~= nil and W.helpful[id] == true end,
    -- W.worn: the items the character has on, by number
    IsEquippedItem = function(id) return W.worn ~= nil and W.worn[id] == true end,
    IsEquippableItem = function(id) return W.wearable ~= nil and W.wearable[id] == true end,
    IsHarmfulItem = function(id) return W.harmful ~= nil and W.harmful[id] == true end,
    GetItemIconByID = function(id) return id end,
    GetItemNameByID = function(id) return "Item " .. id end,
    GetItemCooldown = function() return 0, 0, 1 end,
    -- W.counts: how many of an item; W.stacks: stack size (1: none); with bags set, an item not in them is none.
    -- An unloaded item reads uncached, not consumable, unusable and stackless until ITEM_DATA_LOAD_RESULT.
    IsItemDataCachedByID = function(id) return not (W.items and W.items[id] and W.items[id].unknown) end,
    -- (the clients' call names no item used up, a potion in the bags included: seen on five of them)
    IsConsumableItem = function() return false end,
    -- an item's range to the target; in a fight the client keeps this call from addons
    IsItemInRange = function(id, unit)
        assert(not W.combat, "TEST: an item's range asked in a fight")
        assert(unit == "target", "TEST: range asked of " .. tostring(unit))
        if not W.target then return nil end
        return not (W.farItems and W.farItems[id])
    end,
    GetItemMaxStackSizeByID = function(id)
        if W.items and W.items[id] and W.items[id].unknown then return nil end
        return W.stacks and W.stacks[id] or 1
    end,
    -- (W.uses: an item's charges, counted when its uses are asked for)
    GetItemCount = function(id, _, uses)
        if uses and W.uses and W.uses[id] ~= nil then return W.uses[id] end
        if W.counts and W.counts[id] ~= nil then return W.counts[id] end
        if not W.bags then return 1 end
        for _, held in ipairs(W.bags) do
            if held == id then return 1 end
        end
        return 0
    end,
    -- class 0 is a consumable; its kind is the item's `sub` (5 food and drink, 1 potion, 2 elixir)
    GetItemInfoInstant = function(id)
        -- an item's link as well as its number
        if type(id) == "string" then id = tonumber(id:match("item:(%d+)")) end
        local item = W.items and W.items[id]
        if not item then return id, "Miscellaneous", "Junk", "", id, 15, 0 end
        return id, "Consumable", "Kind", "", id, item.class or 0, item.sub
    end,
    -- name, link, quality, level, the level it needs; nothing while the game has no word on it
    GetItemInfo = function(id)
        local item = W.items and W.items[id]
        if item and item.unknown then askItem(id) end
        if not item or item.unknown then return nil end
        return "Item " .. id, "link", 1, item.level or 1, item.needs or 1
    end,
    RequestLoadItemDataByID = function(id) askItem(id) end,
    -- what using it casts: eating is spell 433, drinking 430
    GetItemSpell = function(id)
        local item = W.items and W.items[id]
        if not item or item.unknown then return nil end
        -- one that cannot be used casts nothing
        if item.nouse then return nil end
        -- W.items[id].spell: a spell of its own (a drink of another picture than spell 430's, say)
        if item.spell then return "Use", item.spell end
        if item.sub ~= 5 then return "Use", 9000 end
        if item.drink then return "Drink", 430 end
        return "Food", 433
    end,
    -- A toy is not in the bags: the item calls take it for unusable.
    IsUsableItem = function(id)
        if W.toys and W.toys[id] then return false, false end
        -- gear with no use of its own, as the client says of it (W.wearable: items that can be put on)
        if W.wearable and W.wearable[id] then return false, false end
        if W.items and W.items[id] and W.items[id].unknown then return false, false end
        -- one the bags hold none of cannot be used (seen: an item with none in the bags reads unusable)
        if C_Item.GetItemCount(id) == 0 then return false, false end
        return true, false
    end,
    -- the game's names for its kinds of consumable; one it keeps only for old items says so
    GetItemSubClassInfo = function(class, sub)
        local names = { [0] = "Explosives and Devices", [1] = "Potions", [2] = "Elixirs", [3] = "Flasks", [4] = "Scrolls",
            [5] = "Food & Drink", [6] = "Item Enhancements (OBSOLETE)", [7] = "Bandages", [8] = "Other" }
        if class ~= 0 or not names[sub] then return nil end
        return names[sub], false
    end,
}
-- the game's controller cursor and its Options window, as far as the page leans on them
SettingsPanel = { Container = { SettingsList = {} } }
SmartNavigation = { UpdateParent = function(_, frame) W.cursorRead = frame end }
function SmartNavigation_MarkFrameIgnored(frame) frame.smartNavigationIgnored = true end
function SmartNavigation_ClearIgnoreStatus(frame) frame.smartNavigationIgnored = nil end
-- picking up: the bars' lock, the pick up key, and what lands on the cursor
-- The game's options: an addon's page in its list, and the pages under it, in the order they are listed
-- (W.subcategories); a page opened by its category's id (W.opened).
Settings = {
    GetValue = function(name) return name == "lockActionBars" and W.locked == true end,
    RegisterCanvasLayoutCategory = function(frame, name)
        local category = { frame = frame, name = name, GetID = function() return name end }
        -- opened under it in the game's list, or not (SettingsCategoryMixin)
        function category:SetExpanded(on) self.expanded = on end
        function category:IsExpanded() return self.expanded == true end
        -- the pages registered under it, in order, as the game's SettingsCategoryMixin:GetSubcategories gives them
        function category:GetSubcategories()
            local out = {}
            for _, sub in ipairs(W.subcategories or {}) do
                if sub.parent == self then out[#out + 1] = sub end
            end
            return out
        end
        return category
    end,
    RegisterAddOnCategory = function(category) W.category = category end,
    RegisterCanvasLayoutSubcategory = function(parent, frame, name)
        W.subcategories = W.subcategories or {}
        local sub = { parent = parent, frame = frame, name = name, GetID = function() return "sub:" .. name end,
            GetName = function() return name end }
        W.subcategories[#W.subcategories + 1] = sub
        return sub
    end,
    OpenToCategory = function(id) W.opened = id end,
}
-- The unit under the mouse, where a test puts one.
-- With a mouse button held on the world no unit counts as under the mouse.
function UnitExists(unit)
    if unit == "mouseover" and W.heldMouse then return false end
    return unit == "player" or (unit == "mouseover" and W.mouseover ~= nil) or (unit == "target" and W.target ~= nil)
        or (unit == "focus" and W.focusUnit ~= nil)
end
-- A bar slot's range to the target and whether it can be used, as the game tells its own bar buttons.
function IsActionInRange(slot)
    local kind, id = GetActionInfo(slot)
    if not W.target or kind ~= "spell" or (W.rangeless and W.rangeless[id]) then return nil end
    if W.hideRange ~= nil then return W.hideRange end
    return not (W.far and W.far[id])
end
-- W.going: the spells being cast now (the game lights a bar button whose slot holds one)
C_ActionBar = { IsCurrentAction = function(slot)
    local kind, id = GetActionInfo(slot)
    return kind == "spell" and W.going ~= nil and W.going[id] == true
end, IsConsumableAction = function(slot)
    -- the bar's word on a slot: a consumable (W.items) is used up, unless it is one that lasts (W.items[id].lasts)
    local kind, id = GetActionInfo(slot)
    local item = kind == "item" and W.items and W.items[id] or nil
    return item ~= nil and not item.unknown and not item.lasts
end, IsUsableAction = function(slot)
    local kind, id = GetActionInfo(slot)
    if kind ~= "spell" then return true, false end
    return not (W.short[id] or W.unusable[id]), W.short[id] or false
end, IsEquippedGearOutfitAction = function(slot)
    local placed = W.placed and W.placed[slot]
    return type(placed) == "table" and placed.bare == true
end,
-- Whether a slot's contents are worn, for the green border: an item, a macro's item; a gear set never.
IsEquippedAction = function(slot)
    local kind, id = GetActionInfo(slot)
    local placed = W.placed and W.placed[slot]
    if kind == "item" then return C_Item.IsEquippedItem(id) end
    if kind == "macro" and type(placed) == "table" then
        local _, link = GetMacroItem(placed[2])
        local item = link and tonumber(link:match("item:(%d+)"))
        return item ~= nil and C_Item.IsEquippedItem(item)
    end
    return false
end }
-- what the character has on in an equipment slot (W.wornSlots: by slot number)
function GetInventoryItemID(unit, slot)
    if unit ~= "player" then return nil end
    return W.wornSlots and W.wornSlots[slot] or nil
end
-- the keys the game's modified clicks want: Mouseover Cast wants none unless a test sets one
function IsModifiedClick(what)
    if what == "PICKUPACTION" then return W.shift == true end
    return W.modHeld ~= nil and W.modHeld[what] == true
end
function GetModifiedClick(what)
    if W.modKeys and W.modKeys[what] then return W.modKeys[what] end
    if what == "MOUSEOVERCAST" then return "NONE" end
    return "SHIFT"
end
function C_Spell.PickupSpell(id)
    W.cursor = { "spell", 0, "spell", id, id }
    fire("ACTIONBAR_SHOWGRID")
end
function C_Item.PickupItem(id)
    W.cursor = { "item", id }
    fire("ACTIONBAR_SHOWGRID")
end
function PickupMacro(x)
    local m = (W.macros or W.shared) and macroAt(x) or nil
    W.cursor = { "macro", m and m.name or x, own = m and m.own or nil }
    fire("ACTIONBAR_SHOWGRID")
end
C_CVar = { GetCVar = function(name)
    if W.cvars and W.cvars[name] ~= nil then return W.cvars[name] end
    return "1"
end }
Enum = { SpellBookSpellBank = { Player = 0 }, SpellBookItemType = { Spell = 1 } }
function IsKeyDown(key) return W.keyDown[key] or false end
-- W.heldMouse: the mouse buttons held down on the world, by name (holdMouse and letGoMouse, further down). With
-- none held so, a test's own word that a button is down (W.mouseDown) stands for any of them.
function IsMouseButtonDown(button)
    if W.heldMouse then return button ~= nil and W.heldMouse[button] == true end
    return W.mouseDown == true
end
-- the game's own calls for turning the camera with the mouse, which addon code may make (W.steer)
function MouselookStart() W.steer = true end
function MouselookStop() W.steer = false end
-- The game's own calls that begin a hold on the world, run by its bindings for the two mouse buttons: the right
-- one's turning of the camera, the left one's hold of it. W.pressClears: a client on which the unit under the
-- mouse is gone in that same moment.
function TurnOrActionStart()
    W.steer = true
    if W.pressClears then W.mouseover = nil end
end
function CameraOrSelectOrMoveStart()
    W.drag = true
    if W.pressClears then W.mouseover = nil end
end
function IsMouselooking() return W.steer == true end
function GetMouseFoci() return W.foci or {} end
-- a frame kept for a handler frame's snippets, set by the game's own function for it
function SecureHandlerSetFrameRef(frame, label, ref) frame.attrs["frameref-" .. label] = ref end
-- The game's watch of a frame's unit (SecureStateDriver.lua): a frame registered for it is shown for a unit that
-- is there and given the attribute "statehidden" with no value, at once and again at every pass the game makes
-- over its state drivers, a fifth of a second apart, changed or not. W.watched: the frames watched now.
-- driverPass(n): n passes. (Globals: the harness and a test are one chunk, which holds 200 locals at most.)
function RegisterUnitWatch(frame)
    W.watched = W.watched or {}
    W.watched[frame] = true
    frame:Show()
    frame:SetAttribute("statehidden", nil)
end
function UnregisterUnitWatch(frame)
    if W.watched then W.watched[frame] = nil end
end
-- What the secure code was told of a setting it reads by the open flyout (twice, away, other, hover, autoclose: each
-- flyout's own word on it, else the one for every flyout): its value where every flyout laid out was told the same,
-- "mixed" where they differ, nil with none laid out.
function toldAll(name)
    local root = W.frames.FallensFlyoutsRoot
    local value, mixed = nil, false
    for f = 1, root and root.attrs.units or 0 do
        local one = root.attrs[name .. f]
        if f > 1 and one ~= value then mixed = true end
        value = one
    end
    if mixed then return "mixed" end
    return value
end
-- Whether each part of a stacked list keeps each control kind together, none of another between them.
-- A note or box goes with the row before, a slider with its box (`with`). False and why, else true.
function grouped(stack)
    local broken, part, seen, last = {}, 1, {}, nil
    for _, item in ipairs(stack) do
        local kind = item.kind
        if kind == "head" then
            part, seen, last = part + 1, {}, nil
        elseif kind ~= "note" and kind ~= "box" and not item.with then
            if kind ~= last and seen[kind] then
                broken[#broken + 1] = ("part %d: a %s again, after a %s"):format(part, tostring(kind), tostring(last))
            end
            seen[kind], last = true, kind
        end
    end
    return #broken == 0, table.concat(broken, "; ")
end
function driverPass(n)
    for _ = 1, n or 1 do
        local list = {}
        for frame in pairs(W.watched or {}) do list[#list + 1] = frame end
        -- the game's own code, which may show a frame and set its attributes in a fight
        local outer = W.secure
        W.secure = true
        for _, frame in ipairs(list) do
            if W.watched[frame] then
                frame:Show()
                frame:SetAttribute("statehidden", nil)
            end
        end
        W.secure = outer
    end
end
function GetCursorPosition() return W.mouseX or 0, W.mouseY or 0 end
C_SpellBook = {
    -- W.spellBases: a spell's base where it is another's form (a spec's own form of a class ability); else its own
    FindBaseSpellByID = function(id) return W.spellBases and W.spellBases[id] or id end,
    -- W.unknownSpells: spells the player does not know (a form's own, out of that form)
    -- W.unlearned: spells the character has not got at all, by number or name (a talent not taken)
    IsSpellKnown = function(id)
        return not (W.unknownSpells and W.unknownSpells[id]) and not (W.unlearned and W.unlearned[id])
    end,
    -- W.formsOnly: spells in the spellbook only as another's form, not counted with forms left out
    IsSpellInSpellBook = function(id, _, forms)
        if W.unlearned and W.unlearned[id] then return false end
        return not (forms == false and W.formsOnly and W.formsOnly[id])
    end,
    GetNumSpellBookSkillLines = function() return 2 end,
    GetSpellBookSkillLineInfo = function(line) return { itemIndexOffset = (line - 1) * 4, numSpellBookItems = 4 } end,
    GetSpellBookItemInfo = function(slot)
        return { itemType = 1, spellID = 600 + slot, isPassive = slot % 4 == 0, name = "Spell " .. (600 + slot),
            iconID = 600 + slot }
    end,
    PickupSpellBookItem = function(slot)
        W.cursor = { "spell", slot, "spell", 600 + slot, 600 + slot }
        fire("ACTIONBAR_SHOWGRID")
    end,
}
-- the addons installed, by place in the list (this one first), as the game's addon list counts them
local function addonList()
    local out = { "FallensFlyouts" }
    local rest = {}
    for name in pairs(installed) do rest[#rest + 1] = name end
    table.sort(rest)
    for _, name in ipairs(rest) do out[#out + 1] = name end
    return out
end
-- this addon's version, as its toc says
local function tocVersion()
    for line in io.lines("FallensFlyouts.toc") do
        local v = line:match("^## Version:%s*(%S+)")
        if v then return v end
    end
end
C_AddOns = {
    GetNumAddOns = function() return #addonList() end,
    GetAddOnInfo = function(i) return addonList()[i] end,
    GetAddOnMetadata = function(which, field)
        local name = type(which) == "number" and addonList()[which] or which
        if field ~= "Version" then return nil end
        if name == "FallensFlyouts" then return tocVersion() end
        return name and "1.0" or nil
    end,
    IsAddOnLoaded = function(name)
        if type(name) == "number" then name = addonList()[name] end
        if name == "FallensFlyouts" then return true end
        return W.loaded[name] or false
    end,
    DoesAddOnExist = function(name) return installed[name] or false end,
    -- The client knows a character here by GUID alone; given a name it reads every addon as on.
    GetAddOnEnableState = function(name, character)
        if character ~= char.guid then return installed[name] and 2 or 0 end
        return enabled[name] and 2 or 0
    end,
    EnableAddOn = function(name, character) if character == char.guid then enabled[name] = true end end,
    DisableAddOn = function(name, character) if character == char.guid then enabled[name] = false end end,
}
function GetBuildInfo() return "12.0.0", "70009", "Nov 1 2026", 16001 end
function UnitClass() return char.class, char.class end
-- The game's markers: its words for the eight target markers, and for the eight world markers a picture and a name
-- in a color. A client with no world markers has no PlaceRaidMarker (a test takes it away).
do
local MARK_NAMES = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
local GROUND_NAMES = { "Blue", "Green", "Purple", "Red", "Yellow", "Orange", "Silver", "White" }
local GROUND_ICONS = { 6, 4, 3, 7, 1, 2, 5, 8 }
for i = 1, 8 do
    _G["RAID_TARGET_" .. i] = MARK_NAMES[i]
    _G["WORLD_MARKER" .. i] = ("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_%d:14:14|t |cff0070dd%s|r World Marker")
        :format(GROUND_ICONS[i], GROUND_NAMES[i])
end
end
REMOVE_WORLD_MARKERS = "Clear All"
-- The pet's action bar. W.petBar: by slot, { name, picture, whether both are the game's words for a command, its
-- spell }; none: no pet. W.petLocked: slots that cannot be used now.
PET_ACTION_ATTACK, PET_ATTACK_TEXTURE = "Attack", "Interface\\Icons\\Ability_GhoulFrenzy"
PET_ACTION_FOLLOW, PET_FOLLOW_TEXTURE = "Follow", "Interface\\Icons\\Ability_Tracking"
function GetPetActionInfo(slot)
    local one = W.petBar and W.petBar[slot]
    if not one then return nil end
    return one[1], one[2], one[3] == true, false, false, false, one[4]
end
function GetPetActionSlotUsable(slot) return not (W.petLocked and W.petLocked[slot]) end
function PetHasActionBar() return W.petBar ~= nil and next(W.petBar) ~= nil end
function PlaceRaidMarker() end
RAID_CLASS_COLORS = setmetatable({ MAGE = { r = 0.25, g = 0.78, b = 0.92 }, PRIEST = { r = 1, g = 1, b = 1 },
    DRUID = { r = 1, g = 0.49, b = 0.04 }, HUNTER = { r = 0.67, g = 0.83, b = 0.45 } },
    { __index = function() return { r = 0.78, g = 0.61, b = 0.43 } end })
-- The game's color window: what it was last opened with (`info`), how often (`shows`), and the color and opacity a
-- test sets on it before it runs a callback. Opened, it sends the color before its opacity is set, as the client's
-- does; W.overPicker: the mouse is on it.
ColorPickerFrame = { Content = {}, shows = 0, a = 1 }
function ColorPickerFrame:SetupColorPickerAndShow(info)
    self.info, self.shown, self.shows = info, true, self.shows + 1
    self.r, self.g, self.b = info.r, info.g, info.b
    if info.swatchFunc then info.swatchFunc() end
    self.a = info.opacity
end
function ColorPickerFrame:GetColorRGB() return self.r, self.g, self.b end
function ColorPickerFrame:GetColorAlpha() return self.a end
function ColorPickerFrame:IsMouseOver() return W.overPicker == true end
-- W.side: the player's side; W.gameFlyouts: the game's own flyouts of spells, id to { name, spells };
-- W.knownSpells: the spells this character knows
function UnitFactionGroup() return W.side or "Alliance", W.side or "Alliance" end
function GetFlyoutInfo(id)
    local flyout = W.gameFlyouts and W.gameFlyouts[id]
    if not flyout then return nil end
    return flyout.name, "", #flyout.spells, false
end
function GetFlyoutSlotInfo(id, slot)
    local flyout = W.gameFlyouts and W.gameFlyouts[id]
    local spell = flyout and flyout.spells[slot]
    if not spell then return nil end
    return spell, spell, W.knownSpells ~= nil and W.knownSpells[spell] == true, "Spell " .. spell, 0
end
function IsPlayerSpell(id) return W.knownSpells ~= nil and W.knownSpells[id] == true end
function UnitName() return "Tester", "Surname" end
function GetUnitName() return char.name end
function UnitGUID() return char.guid end
function GetRealmName() return "Realm" end
function GetActionBarToggles() return true, false, false, false end
function GetBindingAction(key, withOverrides)
    if withOverrides then
        local best
        for _, set in pairs(W.overrides) do
            local o = set[key]
            if o and (not best or (o.priority and not best.priority) or (o.priority == best.priority and o.seq > best.seq)) then
                best = o
            end
        end
        if best then return best.action end
    end
    return W.base[key] or ""
end
function SetOverrideBindingClick(owner, priority, key, name, button) owner:SetBindingClick(priority, key, name, button) end
function ClearOverrideBindings(owner) W.overrides[owner] = {} end
StaticPopupDialogs = {}
function StaticPopup_Show(which, text, _, data)
    W.popup = { which = which, text = text, data = data }
    local dialog = StaticPopupDialogs[which]
    if dialog and dialog.OnShow then dialog.OnShow(region(), nil) end
end
function StaticPopup_Hide(which)
    local dialog = StaticPopupDialogs[which]
    if W.popup and W.popup.which == which then W.popup = nil end
    if dialog and dialog.OnHide then dialog.OnHide(region()) end
end
DONE = "Done"
-- the game's Quick Keybind Mode, and the modifiers held
function KeybindFrames_InQuickKeybindMode() return W.quick == true end
-- its window takes every key in that mode; a key that only goes with another is no binding
function IsKeyPressIgnoredForBinding(key) return key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" end
function IsShiftKeyDown() return W.shiftKey == true end
function IsControlKeyDown() return W.ctrlKey == true end
function IsAltKeyDown() return W.altKey == true end
function ReloadUI() wantReload = true end

local function actionButton(name, slot, parent)
    local b = CreateFrame("CheckButton", name, parent, "ActionBarButtonTemplate, SecureActionButtonTemplate")
    b.attrs.type, b.attrs.action, b.action = "action", slot, slot
    -- the size the game's template gives a bar button
    b.w, b.h = 45, 45
    -- where the game writes a macro's name on a bar button, in its own lettering
    b.Name = b:CreateFontString()
    b.Name.font = "GameFontHighlightSmallOutline"
    -- its icon: the game dims it short of power or unusable, and leaves it alone out of range
    b.icon = b:CreateTexture()
    -- the mask the game's template puts on its icon (ActionButtonTemplate.xml IconMask)
    b.IconMask = b:CreateMaskTexture()
    b.icon:AddMaskTexture(b.IconMask)
    -- its sweep and its number, as the game's bar button has them
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.Count = b:CreateFontString()
    -- the green border of an equipped item, hidden till the game shows it (ActionButtonTemplate.xml)
    b.Border = b:CreateTexture()
    b.Border:Hide()
    -- a hover shows the tooltip of what it holds, as the game's bar button does (ActionButton.lua:
    -- SetTooltip, which a refresh of the tooltip runs again); the mouse off it puts the tooltip away
    function b:SetTooltip()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetAction(self.action)
    end
    b.scripts.OnEnter = function(self) self:SetTooltip() end
    b.scripts.OnLeave = function() GameTooltip:Hide() end
    return b
end

-- the files the addon's toc lists, in its order
local function tocFiles()
    local files = {}
    for line in io.lines("FallensFlyouts.toc") do
        line = line:gsub("\r", ""):match("^%s*(.-)%s*$")
        if line ~= "" and line:sub(1, 1) ~= "#" then files[#files + 1] = (line:gsub("\\", "/")) end
    end
    return files
end

-- a new session: the bars, then the addon (and a driver, when a test names one) and a login
local unplaced = false
local function boot(alone)
    -- the session before ends as the game ends one, at a logout or a reload: each addon hears PLAYER_LOGOUT before
    -- the game keeps the saved data
    if W and W.frames and fire then fire("PLAYER_LOGOUT") end
    GameTooltip:Hide()
    -- the game's event registry, of this session: an addon's link clicked in chat is handed on through it
    EventRegistry = { callbacks = {} }
    function EventRegistry:RegisterCallback(event, fn, owner)
        self.callbacks[event] = self.callbacks[event] or {}
        table.insert(self.callbacks[event], { fn, owner })
    end
    function EventRegistry:TriggerEvent(event, ...)
        for _, one in ipairs(self.callbacks[event] or {}) do one[1](one[2], ...) end
    end
    -- the last session's frames are gone
    for name in pairs(W and W.frames or {}) do _G[name] = nil end
    W = { frames = {}, all = {}, overrides = {}, queue = {}, casts = {}, chat = {}, errors = {}, keyDown = {}, held = {},
        base = { ["1"] = "ACTIONBUTTON1", ["2"] = "ACTIONBUTTON2", ["3"] = "ACTIONBUTTON3", ESCAPE = "TOGGLEGAMEMENU",
            E = "ACTIONBUTTON1", Q = "ACTIONBUTTON2" },
        seq = 0, clock = 0, combat = false, loaded = {}, cooling = {}, short = {}, unusable = {}, caught = {} }
    W.base["CTRL-6"] = "ACTIONBUTTON1"
    -- as the game's defaults: one command with a key and a pad button both
    W.base.SPACE, W.base.PAD1 = "JUMP", "JUMP"
    for name, on in pairs(enabled) do W.loaded[name] = on and installed[name] or false end
    wantReload = false
    SlashCmdList = {}
    UIParent = CreateFrame("Frame", "UIParent")
    -- The game world: what GetMouseFoci names when no frame is under the mouse.
    WorldFrame = CreateFrame("Frame", "WorldFrame")
    -- the game's Quick Keybind window: it has its own handlers for every key
    local quickFrame = CreateFrame("Button", "QuickKeybindFrame", UIParent)
    quickFrame.scripts.OnKeyDown, quickFrame.scripts.OnGamePadButtonDown = noop, noop
    -- Its two ways out, as the client's QuickKeybind.lua has them: the Cancel button calls the window's
    -- CancelBinding (the saved bindings loaded again, the window put away), the Okay button saves and puts it away.
    -- Out of the mode the window is put away, and shown when the mode is entered.
    quickFrame.shown = false
    quickFrame.CancelButton = CreateFrame("Button", nil, quickFrame)
    quickFrame.OkayButton = CreateFrame("Button", nil, quickFrame)
    function quickFrame:CancelBinding()
        W.quick = false
        self:Hide()
    end
    quickFrame.CancelButton.scripts.OnClick = function() quickFrame:CancelBinding() end
    quickFrame.OkayButton.scripts.OnClick = function()
        W.quick = false
        quickFrame:Hide()
    end
    UIParent.w, UIParent.h = 1920, 1080
    local kind = barWorld()
    local other = kind ~= "game"
    local main = CreateFrame("Frame", "MainActionBar", UIParent)
    main.raises = true
    main.w, main.h = 500, 40
    main.shown = not other
    -- not placed yet, as at a login before the UI addon has moved its bars
    if unplaced then main.w, main.h = 40, 500 end
    for i = 1, 12 do actionButton("ActionButton" .. i, i, main) end
    -- As the game's own: the bar's buttons take their slot off the bar's page ("useparent-actionpage")
    -- and have no "action" of their own. Another addon's bars keep the one it gives them.
    if kind == "game" then
        main.attrs.actionpage = 1
        for i = 1, 12 do
            local b = W.frames["ActionButton" .. i]
            b.attrs.action, b.attrs["useparent-actionpage"] = nil, true
        end
    end
    if kind == "helper" then
        local bar = CreateFrame("Frame", "SideBarFrame2", UIParent)
        bar.w, bar.h = 500, 40
        for i = 13, 15 do
            local name = "SideBarButton" .. i
            local b = actionButton(name, i, bar)
            b.attrs.commandName = "CLICK " .. name .. ":HOTKEY"
            local hot = CreateFrame("Button", name .. "Hotkey", b, "SecureActionButtonTemplate")
            hot.attrs.type = "action"
            W.base["F" .. (i - 12)] = "CLICK " .. name .. ":HOTKEY"
            setOverride(hot, false, "F" .. (i - 12), "CLICK " .. name .. "Hotkey:HOTKEY")
        end
    end
    if kind == "own" then
        local bar = CreateFrame("Frame", "OwnBar1", UIParent)
        bar.w, bar.h = 40, 500
        for i = 1, 3 do
            local b = actionButton("OwnBarButton" .. i, i, bar)
            b.cx, b.cy = 1880, 300 + i * 40
            setOverride(bar, false, tostring(i), "CLICK OwnBarButton" .. i .. ":Keybind")
        end
    end
    -- The game's second bar, where a test asks for it (`secondBar`): its buttons keep slots of their own, 13 on, that
    -- no page of a bar tells; F7 to F9 are their keys.
    if secondBar then
        local bar = CreateFrame("Frame", "MultiBarBottomLeft", UIParent)
        bar.w, bar.h = 500, 40
        for i = 1, 3 do
            local b = actionButton("MultiBarBottomLeftButton" .. i, 12 + i, bar)
            -- (its slot by its bar, with no "action" of its own)
            b.attrs.action, b.cx, b.cy = nil, 600 + i * 45, 170
            W.base["F" .. (6 + i)] = "MULTIACTIONBAR1BUTTON" .. i
        end
    end
    -- A bar addon's LibActionButton bar (Bartender4 Bar 1, ConsolePort clusters), paged by its own secure code
    -- (labPage). Keys: each button's number clicks it; Shift with PAD4 clicks button 8.
    if kind == "lab" then
        local bar = CreateFrame("Frame", "LabBar1", UIParent)
        bar.w, bar.h = 540, 45
        for i = 1, 12 do
            local b = actionButton("LabButton" .. i, i, bar)
            -- no button of the game's: the bar addon's own template
            b.template = "ActionButtonTemplate, SecureActionButtonTemplate"
            b.cx, b.cy = 600 + i * 45, 120
            setOverride(bar, false, tostring(i), "CLICK LabButton" .. i .. ":Keybind")
        end
        setOverride(bar, false, "SHIFT-PAD4", "CLICK LabButton8:Keybind")
    end
    -- one snippet world per session, as the client keeps per header
    -- what the game lets a secure snippet ask: the unit under the mouse (W.mouseover: "friend", "foe" or
    -- "other"), whether the player can help or attack it, and whether a modified click's key is held
    local asks = {
        -- the game's own answer, the same one addon code gets (none under the mouse while a button is held)
        UnitExists = function(unit) return UnitExists(unit) end,
        PlayerCanAssist = function(unit) return unit == "mouseover" and W.mouseover == "friend" end,
        PlayerCanAttack = function(unit) return unit == "mouseover" and W.mouseover == "foe" end,
        IsModifiedClick = function(what) return IsModifiedClick(what) end,
        strmatch = string.match,
        abs = math.abs,
        floor = math.floor,
        -- a whole number from 1 to n; W.rolls: the ones a test has it give next, in turn
        random = function(n)
            if W.rolls and #W.rolls > 0 then return (table.remove(W.rolls, 1) - 1) % n + 1 end
            return math.random(n)
        end,
        -- the game's own, in degrees (its global trigonometry works in degrees, its math table's in radians)
        atan2 = function(y, x) return math.deg((math.atan2 or math.atan)(y, x)) end,
        strfind = string.find,
        strlower = string.lower,
        strsub = string.sub,
        tostring = tostring,
        tonumber = tonumber,
        select = select,
        -- whom an ability is for, as the game tells a snippet
        IsSpellHelpful = function(id) return C_Spell.IsSpellHelpful(id) end,
        IsSpellHarmful = function(id) return C_Spell.IsSpellHarmful(id) end,
        IsHelpfulItem = function(id) return C_Item.IsHelpfulItem(id) end,
        IsHarmfulItem = function(id) return C_Item.IsHarmfulItem(id) end,
        -- What a slot holds, as the game tells a snippet: all of it for a spell, an item, a macro, a companion,
        -- a flyout of the game's or an outfit; for any other kind (a mount, a battle pet, an equipment set) the
        -- kind alone, with no number (the client's RestrictedEnvironment.lua, scrubActionInfo).
        GetActionInfo = function(slot)
            local kind, id, sub = GetActionInfo(slot)
            if kind == "spell" or kind == "item" or kind == "macro" or kind == "companion" or kind == "flyout"
                or kind == "outfit" then
                return kind, id, sub
            end
            return kind
        end,
        -- Action Bar 1's page as the game works it out: a form's bar (W.bonus) over the bar's own page
        -- (W.barPage, TurnPage); no vehicle, override bar or passing shapeshift here
        HasVehicleActionBar = function() return false end,
        HasOverrideActionBar = function() return false end,
        HasTempShapeshiftActionBar = function() return false end,
        HasBonusActionBar = function() return (W.bonus or 0) > 0 end,
        GetBonusBarIndex = function() return 6 + (W.bonus or 0) end,
        GetActionBarPage = function() return W.barPage or 1 end,
        PlayerInCombat = function() return W.combat == true end,
        -- the game's macro conditions, as a snippet may ask them
        SecureCmdOptionParse = function(text) return SecureCmdOptionParse(text) end,
        -- the game's watch of a frame's unit, asked for and ended by a snippet; the modifier keys held now
        RegisterUnitWatch = function(frame) RegisterUnitWatch(frame) end,
        UnregisterUnitWatch = function(frame) UnregisterUnitWatch(frame) end,
        IsShiftKeyDown = function() return W.keyDown.SHIFT == true end,
        IsControlKeyDown = function() return W.keyDown.CTRL == true end,
        IsAltKeyDown = function() return W.keyDown.ALT == true end,
    }
    W.env = setmetatable({}, { __index = function(t, k)
        if k == "put" or k == "armed" or k == "held" or k == "picked" or k == "own" or k == "lifted" or k == "liftedAt"
            or k == "beats" or k == "beatMods" or k == "otherkey" or k == "hovered" or k == "choose" or k == "nextup"
            or k == "tapping" or k == "tapn" or k == "tapMods" or k == "tapLong" then
            return rawget(t, k)
        end
        -- a flyout shown in a fight for what may be carried over it, and the gap its icons part round
        if k == "peek" or k == "pgap" or k == "pbetween" or k == "paway" or k == "psheet"
            or k == "plong" or k == "pbase" or k == "pspan" or k == "ptail" or k == "pleft" or k == "carry"
            or k == "carryFly" or k == "ckind" or k == "cvalue" or k == "caway" or k == "plit" or k == "plast" or k == "ghost" or k == "gbeats" then
            return rawget(t, k)
        end
        -- `pressed` is a local of the snippet run at a drag's start, and never set in any other
        if k == "setdown" or k == "setwhat" or k == "pressed" then return rawget(t, k) end
        if asks[k] then return asks[k] end
        error("snippet read of a missing global: " .. tostring(k))
    end })
    NS = {}
    -- As the client: an addon's saved data is not there while its files run. It is given once they have run, over
    -- whatever a file made under that name meanwhile, and then the addon is told (ADDON_LOADED). A file that reads
    -- its saved data as it runs reads nothing.
    local saved = FallensFlyoutsDB
    FallensFlyoutsDB = nil
    for _, file in ipairs(tocFiles()) do
        assert(loadfile(file))("FallensFlyouts", NS)
    end
    if saved ~= nil then FallensFlyoutsDB = saved end
    fire("ADDON_LOADED", "FallensFlyouts")
    -- alone: the dev folder is off, as for anyone who downloads the addon
    if DRIVER and not alone then
        local kept = FallensFlyoutsDevDB
        FallensFlyoutsDevDB = nil
        assert(loadfile(DRIVER))()
        if kept ~= nil then FallensFlyoutsDevDB = kept end
        fire("ADDON_LOADED", "FallensFlyoutsDev")
    end
    -- a test's to set: what another addon registers ahead of the login
    if type(BEFORE_LOGIN) == "function" then BEFORE_LOGIN() end
    fire("PLAYER_LOGIN")
end

-- W.guard (a test's to set): in a fight the client refuses addon code whatever changes a protected frame,
-- a bar button or one made from a secure template. Secure code (W.secure: a wrap's body being run) may.
for _, m in ipairs({ "SetAttribute", "SetPoint", "ClearAllPoints", "SetParent", "Show", "Hide", "SetScale", "SetWidth",
    "SetHeight", "SetPropagateMouseClicks", "SetPropagateMouseMotion", "SetAllPoints", "EnableMouse", "SetFrameLevel",
    "SetSize" }) do
    local plain = Frame[m]
    Frame[m] = function(self, ...)
        if W and W.guard and W.combat and not W.secure then
            local protected = self.action ~= nil
                or (type(self.template) == "string" and self.template:find("Secure", 1, true) ~= nil)
            if protected then error(("blocked in a fight: %s on %s"):format(m, tostring(self.name)), 2) end
        end
        return plain(self, ...)
    end
end
-- What secure code may put on the cursor, as the client's own (PickupAny): an ability by its kind, or
-- the cursor emptied.
-- "clear" empties it first, and what is named after it is then picked up. An item is known by its number
-- or its item string, and is on the cursor by its number.
local function pickupAny(kind, value, more)
    if kind == "clear" then
        W.cursor = nil
        fire("ACTIONBAR_HIDEGRID")
        kind, value = value, more
    end
    if kind == "macro" then
        PickupMacro(value)
    elseif kind == "spell" then
        C_Spell.PickupSpell(value)
    elseif kind == "item" then
        W.cursor = { "item", tonumber(value) or tonumber(tostring(value):match("^item:(%d+)")), "link" }
    elseif kind == "toy" or kind == "mount" or kind == "battlepet" or kind == "equipmentset" or kind == "macrotext" then
        -- the client's PickupAny knows no such kind: nothing comes onto the cursor
        return
    elseif kind then
        W.cursor = { kind, value }
    end
end
-- a wrap's body, run as secure code
local function secureRun(frame, body, signature, ...)
    local fn = assert(load("local " .. signature .. " = ...; " .. body, frame.name, "t", W.env))
    -- secure code run from secure code (RunAttribute): the outer run is still secure after
    local outer = W.secure
    W.secure = true
    local ok, a, b = pcall(fn, ...)
    W.secure = outer
    if not ok then error(a, 0) end
    return a, b
end
-- The mouse wheel turned on a frame made from the game's template for code run at the wheel
-- (SecureHandlerMouseWheelTemplate: its "_onmousewheel" snippet, told "self,delta", then the frame's own script, as
-- the game runs what was hooked onto it). Only a frame in view that takes the wheel is turned; says whether it was.
function wheelTurn(frame, delta)
    if not (frame and frame:IsVisible() and frame.wheelOn) then return false end
    if frame.attrs._onmousewheel then
        local own = setmetatable({}, { __index = function(_, k) error("snippet read of a missing global: " .. tostring(k)) end })
        local fn = assert(load("local self, delta = ...; " .. frame.attrs._onmousewheel, frame.name, "t", own))
        local outer = W.secure
        W.secure = true
        local ok, err = pcall(fn, frame, delta)
        W.secure = outer
        if not ok then error(err, 0) end
    end
    if frame.scripts.OnMouseWheel then frame.scripts.OnMouseWheel(frame, delta) end
    return true
end
-- OnAttributeChanged wrap: runs only for a frame protected itself (GetFrameHandle(frame, true)),
-- then as Wrapped_Attribute: body before, the frame's handler unless false, body after on a message.
function RunAttributeWrap(frame, wrapped, name, value)
    if not frame.protected then return end
    local allow, message = secureRun(frame, wrapped.before, "self, name, value, owner", frame, name, value,
        wrapped.header)
    if allow == false then return end
    if frame.scripts.OnAttributeChanged then frame.scripts.OnAttributeChanged(frame, name, value) end
    if wrapped.after and message ~= nil then
        secureRun(frame, wrapped.after, "self, message, name, value, owner", frame, message, name, value,
            wrapped.header)
    end
end
-- a state handler's snippet for one of its states (the client's SecureHandler_StateOnAttributeChanged)
function RunStateSnippet(frame, body, stateid, value)
    secureRun(frame, body, "self, stateid, newstate", frame, stateid, value)
end
-- The mouse moved onto a frame from off it (none: onto the world). As the client does (SecureHandlers.lua,
-- Wrapped_OnEnter): the frame it was on is told it has gone; then a wrap of the new frame's OnEnter is run as secure
-- code, for such a movement only and on a frame protected of itself, then the frame's own script. A frame shown or
-- moved under a mouse at rest is told nothing (`motion` false): this is never run for that.
function mouseEnter(frame)
    local was = W.under
    if was == frame then return end
    if was and was.scripts.OnLeave then was.scripts.OnLeave(was, true) end
    W.under = frame
    if not (frame and frame:IsVisible()) then return end
    local wrap = frame.wraps and frame.wraps.OnEnter
    if wrap and frame.protected then
        if secureRun(frame, wrap.before, "self, owner", frame, wrap.header) == false then return end
    end
    if frame.scripts.OnEnter then frame.scripts.OnEnter(frame, true) end
end
-- A wrapped mouse script reads back as a restricted closure addon code may not call.
-- Secure code runs it as Wrapped_OnEnter does: the wrap's snippet, then the frame's own script.
function Frame:GetScript(k)
    local wrap = (k == "OnEnter" or k == "OnLeave") and self.wraps and self.wraps[k]
    if not wrap then return self.scripts[k] end
    return function(frame, motion, ...)
        if not W.secure then error("Cannot call restricted closure from insecure code", 2) end
        if motion and (not W.combat or frame.protected) then
            if secureRun(frame, wrap.before, "self, owner", frame, wrap.header) == false then return end
        end
        if frame.scripts[k] then return frame.scripts[k](frame, motion, ...) end
    end
end
-- A snippet run by secure code for another frame, in this frame's own world (the client's RunFor): told "self,...",
-- and what it answers is handed back.
function Frame:RunFor(other, body, ...)
    assert(W.secure, "RunFor is secure code's alone")
    assert(type(body) == "string", "RunFor of no snippet")
    snippetOK(body, "self,...", "RunFor")
    local fn = assert(load("local owner = ...\nreturn (function(self, ...)\n" .. body .. "\nend)(select(2, ...))",
        self.name, "t", W.env))
    return fn(self, other, ...)
end
-- a frame's own snippet, run by secure code (the client's RunAttribute)
function Frame:RunAttribute(attribute)
    local body = self.attrs[attribute]
    assert(type(body) == "string", "RunAttribute of no snippet")
    snippetOK(body, "self,...", "RunAttribute " .. tostring(attribute))
    return secureRun(self, body, "self", self)
end
-- The game's state drivers (SecureStateDriver.lua): a frame's "state-<id>" set to the value of the first of
-- its conditions that holds, as they are looked at again after the events that change them; a frame made
-- from the state handler template runs its "_onstate-<id>" then. Of the conditions only those a bar's page
-- goes by are known here: [bonusbar:N] (W.bonus) and [bar:N] (W.barPage); any other never holds.
function RegisterStateDriver(frame, id, conditions)
    W.drivers = W.drivers or {}
    W.drivers[#W.drivers + 1] = { frame = frame, id = id, conditions = conditions }
    ResolveDrivers()
end
function ResolveDrivers()
    local function holds(cond)
        local n = cond:match("^bonusbar:(%d)$")
        if n then return (W.bonus or 0) == tonumber(n) end
        n = cond:match("^bar:(%d)$")
        if n then return (W.barPage or 1) == tonumber(n) end
        -- something is carried: the game's own word for it (SecureCmdOptionParse above)
        if cond == "cursor" then return W.cursor ~= nil and W.combat ~= true end
        return cond == ""
    end
    for _, driver in ipairs(W.drivers or {}) do
        local value
        for clause in driver.conditions:gmatch("[^;]+") do
            -- the spaces around a clause and its value are not part of them
            clause = clause:match("^%s*(.-)%s*$")
            local cond, v = clause:match("^%[(.-)%]%s*(.*)$")
            if not cond then cond, v = "", clause end
            if value == nil and holds(cond) then value = v end
        end
        -- set by the game's own manager: secure, in a fight too
        if driver.frame.attrs["state-" .. driver.id] ~= value then
            local was = W.secure
            W.secure = true
            driver.frame:SetAttribute("state-" .. driver.id, value)
            W.secure = was
        end
    end
end
-- A bar addon's bar turned to page `page` (buttons LabButton1 to 12, the "lab" bar world), as LibActionButton's secure
-- UpdateState does it for each button, in a fight too: its "type", then its "action"; and only after the secure code,
-- its own field (UpdateAction, which the bar runs by a method call after). No event is sent: the game tells addon code
-- nothing of it. As Bartender4 sets its pages, every page is of type "action", an empty slot too. `emptyType`: as
-- ConsolePort's state with nothing bound, a slot that holds nothing is of type "empty", and the button keeps the action
-- of the page before. `actionFirst`: the action set before the type, as a bar of another make may. `only`: that
-- button alone.
function labPage(page, actionFirst, only, emptyType)
    local was = W.secure
    W.secure = true
    for i = 1, 12 do
        local b = W.frames["LabButton" .. i]
        if b and (only == nil or only == i) then
            local slot = (page - 1) * 12 + i
            local kind = (emptyType and not HasAction(slot)) and "empty" or "action"
            if actionFirst and kind == "action" then b:SetAttribute("action", slot) end
            b:SetAttribute("type", kind)
            if not actionFirst and kind == "action" then b:SetAttribute("action", slot) end
        end
    end
    W.secure = was
    for i = 1, 12 do
        local b = W.frames["LabButton" .. i]
        if b and (only == nil or only == i) then
            local slot = (page - 1) * 12 + i
            b.action = (emptyType and not HasAction(slot)) and 0 or slot
        end
    end
end
-- The game turning Action Bar 1 to another page (a druid's form, a stance): its ActionBarController sets
-- the bar's "actionpage", in a fight too, and then each of the bar's buttons takes its slot off it anew
-- (CalculateAction: (page - 1) * 12 + the button's number). Then the events the client sends with it.
-- A form's page is a bonus bar's (7 to 11), the bar's own pages are 1 to 6. The state drivers are looked
-- at again after the events, as the game's manager does at its next pass.
function TurnPage(page)
    W.bonus = (page >= 7 and page <= 11) and (page - 6) or 0
    W.barPage = page <= 6 and page or 1
    local bar = W.frames.MainActionBar
    local was = W.secure
    W.secure = true
    bar:SetAttribute("actionpage", page)
    W.secure = was
    for i = 1, 12 do
        local b = W.frames["ActionButton" .. i]
        if b and b.attrs.action == nil then b.action = (page - 1) * 12 + i end
    end
    fire("UPDATE_SHAPESHIFT_FORM")
    fire("UPDATE_BONUS_ACTIONBAR")
    ResolveDrivers()
end
-- A drag begun on a frame, as the client runs it: the wrap's body first, which may refuse it or put
-- something on the cursor; else the frame's own handler.
-- (The client's Wrapped_Drag: a body before that answers "message" lets the frame's own handler run and then
-- runs the body after, with that message. A bar button's own handler lifts what it holds onto the cursor, with
-- the bars locked only while the game's key for it is held: ActionButton.lua, OnDragStart.)
-- (The body is told all that GetCursorInfo gives at a drag's start too, "self,button,kind,value,...": the cursor
-- can be full already, of what an earlier swap left on it, and a press with the mouse moved is a drag begun.)
local function secureLift(frame, body, header, ...)
    local fn = assert(load("local owner = ...\nreturn (function(self, button, kind, value, ...)\n" .. body
        .. "\nend)(select(2, ...))", frame.name, "t", W.env))
    W.secure = true
    local ok, a, b, c = pcall(fn, header, frame, "LeftButton", ...)
    W.secure = false
    if not ok then error(a, 0) end
    return a, b, c
end
-- The game's drag lives only while the frame it began on is in view. Once that frame is out of view, what is let
-- go is given to nothing: it stays on the cursor, and no frame is told (W.dead counts those).
function DragBegun(frame)
    W.dragFrom = W.cursor and { frame = frame, cursor = W.cursor } or nil
end
function DragDead()
    local from = W.dragFrom
    W.dragFrom = nil
    if from and from.cursor == W.cursor and not from.frame:IsVisible() then
        W.dead = (W.dead or 0) + 1
        return true
    end
    return false
end
function DragOff(frame)
    local wrapped, message = frame.wraps and frame.wraps.OnDragStart, nil
    if wrapped and wrapped.before then
        local kind, value, more = secureLift(frame, wrapped.before, wrapped.header, GetCursorInfo())
        if kind == false then return end
        if kind == "message" then
            message = value
        elseif kind then
            pickupAny(kind, value, more)
            return DragBegun(frame)
        end
    end
    if frame.action then
        if not W.locked or IsModifiedClick("PICKUPACTION") then PickupAction(frame.action) end
    elseif frame.scripts.OnDragStart then
        frame.scripts.OnDragStart(frame, "LeftButton")
    end
    if wrapped and wrapped.after and message ~= nil then
        secureRun(frame, wrapped.after, "self, message, button, owner", frame, message, "LeftButton", wrapped.header)
    end
    DragBegun(frame)
end
-- A drag let go over a frame, as the client runs it: the wrap's body before (which is told what the
-- cursor holds, and may answer "message", a pickup, or false), the frame's own handler (a bar button
-- places what is carried), then the wrap's body after.
-- (The client's Wrapped_Drag: the body is told all that GetCursorInfo gives, "self,button,kind,value,...",
-- and a drop comes with no mouse button.)
local function secureDrop(frame, body, header, ...)
    local fn = assert(load("local owner = ...\nreturn (function(self, button, kind, value, ...)\n" .. body
        .. "\nend)(select(2, ...))", frame.name, "t", W.env))
    W.secure = true
    local ok, a, b, c = pcall(fn, header, frame, nil, ...)
    W.secure = false
    if not ok then error(a, 0) end
    return a, b, c
end
function DropOn(frame)
    if DragDead() then return end
    local wrapped, message = frame.wraps and frame.wraps.OnReceiveDrag, nil
    if wrapped and wrapped.before then
        local kind, value, more = secureDrop(frame, wrapped.before, wrapped.header, GetCursorInfo())
        if kind == false then return end
        if kind == "message" then
            message = value
        elseif kind then
            return pickupAny(kind, value, more)
        end
    end
    if frame.action then
        PlaceAction(frame.action)
    elseif frame.scripts.OnReceiveDrag then
        frame.scripts.OnReceiveDrag(frame)
    end
    if wrapped and wrapped.after and message ~= nil then
        secureRun(frame, wrapped.after, "self, message, button, owner", frame, message, "LeftButton", wrapped.header)
    end
end
local function click(frame, down, button)
    button = button or "LeftButton"
    local named = button
    -- What the game's bar button does with a click that reaches it: with an ability on the cursor it
    -- takes that, at the release (ActionButton.lua: a mouse press acts on its release); else it casts.
    -- An attribute of the button for this click, as the game looks it up (SecureButton_GetModifiedAttribute): under
    -- the modifier keys held and the click's name, then under "*" and the click's name, then the plain name. A click
    -- of a name of an addon's own has that name after a dash. With a modifier key held the plain name with the click's
    -- name is not looked at.
    local function attribute(name)
        local held = (W.altKey and "alt-" or "") .. (W.ctrlKey and "ctrl-" or "") .. (W.shiftKey and "shift-" or "")
        local suffix = ""
        if button ~= "LeftButton" and button ~= "RightButton" and button ~= "MiddleButton"
            and not button:match("^Button%d+$") then
            suffix = "-" .. button
        end
        for _, key in ipairs({ held .. name .. suffix, "*" .. name .. suffix, name }) do
            if frame.attrs[key] ~= nil then return frame.attrs[key], key end
        end
    end
    local function clickAction()
        -- a macro whose text is the game's /click of a button by its name (SlashCommands.lua): that button, clicked
        -- with the left button, as a release
        if attribute("type") == "macro" then
            local text = attribute("macrotext")
            local named, by = nil, nil
            if type(text) == "string" then named, by = text:match("^/click (%S+)%s*(%S*)$") end
            local delegate = named and W.frames[named]
            if delegate then return true, delegate, "macrotext", by ~= "" and by or nil end
            return nil
        end
        if attribute("type") ~= "click" then return nil end
        local delegate, where = attribute("clickbutton")
        if not delegate then return nil end
        return true, delegate, where
    end
    local function bar()
        if W.cursor and (W.cursor[1] == "spell" or W.cursor[1] == "macro") then
            if not down then PlaceAction(frame.action) end
        elseif W.quick then
            -- In its Quick Keybind Mode the game's bar button casts nothing, and a mouse button other than the left
            -- and the right is given to the mode's window as the key for that button (ActionButton.lua OnClick,
            -- QuickKeybind.lua QuickKeybindButtonOnClick: a call of the window's method, no script of it runs).
            if button ~= "LeftButton" and button ~= "RightButton" then
                W.quickKeys = W.quickKeys or {}
                W.quickKeys[#W.quickKeys + 1] = frame.name .. ":" .. button
            end
        elseif clickAction() then
            -- The game's own "click" action (SecureTemplates.lua, SECURE_ACTIONS.click): the button it names is
            -- clicked with the same mouse button, as a release. A button named by secure code is a handle to it, and a
            -- handle has no Click of its own (RestrictedFrames.lua): the game's call of it is an error, as in the
            -- client, and nothing is cast.
            local _, delegate, where, by = clickAction()
            if where ~= "macrotext" and frame.handles and frame.handles[where] then
                error("SecureTemplates.lua: attempt to call method 'HasAccessConstraints' (a nil value)", 0)
            end
            if down then
                -- (a /click run as a macro: what the button it names runs is run from within that macro)
                local outer = W.inMacro
                W.inMacro = where == "macrotext" or outer
                click(delegate, false, where == "macrotext" and (by or "LeftButton") or button)
                W.inMacro = outer
            end
        elseif attribute("type") == "macro" and (attribute("macro") or attribute("macrotext")) then
            -- a macro run by the button's own click (SecureTemplates.lua, SECURE_ACTIONS.macro): by name, else its text
            if down then W.casts[#W.casts + 1] = "macro:" .. tostring(attribute("macro") or attribute("macrotext")) end
        elseif down then
            -- A spell a second press ends (W.toggles), held by the slot: a press while it is on (W.on) ends it and sends
            -- no cast, as the game's bar button does; else it is on.
            local kind, spell = GetActionInfo(frame.action)
            if kind == "spell" and W.toggles and W.toggles[spell] then
                W.on = W.on or {}
                local on = not W.on[spell] or nil
                AnswerToggle(spell, on)
                if not on then return end
            end
            W.casts[#W.casts + 1] = "bar:" .. frame.name
        end
    end
    -- (a secure button of an addon's with no wrap of its own takes its action as one with a wrap does, below)
    if not frame.wrap and (frame.action or not frame.attrs.type) then
        -- a plain button of an addon's runs its own click: on the press when it listens for presses
        if frame.scripts.OnClick and not frame.attrs.type then
            local both = frame.clicksOnPress == true and frame.clicksOnRelease == true
            if down == (frame.clicksOnPress == true) or (both and down == false) then
                -- (a box to tick turns over as it is clicked, before its click runs, as the client's does)
                if frame.otype == "CheckButton" then frame.checked = not frame.checked end
                frame.scripts.OnClick(frame, button, down)
            end
            return
        end
        if frame.action then return bar() end
        if down then W.casts[#W.casts + 1] = "bar:" .. frame.name end
        return
    end
    -- As the client's Button:Click: the button's PreClick before anything of the click (a secure button's wrapped
    -- OnClick, and the action it takes), then the click, then PostClick. It was not run: the dev addon's look at each
    -- press as it begins was never heard offline.
    if frame.scripts.PreClick then frame.scripts.PreClick(frame, button, down) end
    local verdict, message
    if frame.wrap then
        local fn = assert(load("local self, button, down, owner = ...; " .. frame.wrap, frame.name, "t", W.env))
        W.secure = true
        local ran
        ran, verdict, message = pcall(fn, frame, button, down, frame.header)
        W.secure = false
        if not ran then error(verdict, 0) end
    end
    -- A bar button: the wrap's body before, the game's own handler unless that body answered false, and
    -- the wrap's body after when the one before gave it a message (the client's Wrapped_Click).
    if frame.action then
        if verdict ~= false then
            -- the body before may answer with another name for the click: the game's handler goes on with that one
            if type(verdict) == "string" then button = verdict end
            bar()
            if frame.wrapAfter and message ~= nil then
                secureRun(frame, frame.wrapAfter, "self, message, button, down, owner", frame, message, button, down,
                    frame.header)
            end
        end
        -- the click's own script is over; what follows a click follows it either way
        if frame.scripts.PostClick then frame.scripts.PostClick(frame, button, down) end
        return
    end
    -- The body before may answer with another name for the click: the button's own handler goes on with that
    -- one (the client's Wrapped_Click).
    if type(verdict) == "string" then button = verdict end
    -- An action for a click of that name alone ("*type-<name>"), the game's /click of a button by its name: that
    -- button clicked with the left button, as a release, when this one acts (its press or its release)
    if type(verdict) == "string" and not frame.attrs.type then
        local kind = attribute("type")
        local text = kind == "macro" and attribute("macrotext")
        -- (the /click may name the mouse button the other is clicked with: a name of the addon's own too)
        local to, by = nil, nil
        if type(text) == "string" then to, by = text:match("^/click (%S+)%s*(%S*)$") end
        local delegate = W.frames[to or ""]
        local onPress = frame.attrs.useOnKeyDown
        if onPress == nil then onPress = not W.keyUp end
        if delegate and down == onPress then
            local outer = W.inMacro
            W.inMacro = true
            click(delegate, false, by ~= "" and by or "LeftButton")
            W.inMacro = outer
        elseif kind == "macro" and down == onPress and not W.inMacro and (attribute("macro") or text) then
            W.casts[#W.casts + 1] = "macro:" .. tostring(attribute("macro") or text)
        end
        if frame.scripts.PostClick then frame.scripts.PostClick(frame, named, down) end
        return
    end
    -- As the client's secure button: it acts on the press, or on the release when told not to. With no word of
    -- its own it goes by the game's setting for it (W.keyUp: "cast on key down" off), and an ability that is
    -- held and let go is used on the press whatever that says (SecureTemplates.lua, SecureActionButton_OnClick).
    local onPress = frame.attrs.useOnKeyDown
    if onPress == nil then onPress = not W.keyUp end
    if frame.attrs.pressAndHoldAction then onPress = true end
    -- An action given for one mouse button alone ("type1" the left, "type2" the right) is that button's. One that
    -- targets a unit takes the unit under the mouse as the target when there is one (the client's
    -- SECURE_ACTIONS.target), and casts nothing.
    local byButton = (button == "LeftButton" and frame.attrs.type1) or (button == "RightButton" and frame.attrs.type2)
    if byButton == "target" then
        if verdict ~= false and down == onPress and frame.attrs.unit == "mouseover" and W.mouseover then
            W.target = W.mouseover
            W.targeted = (W.targeted or 0) + 1
            fire("PLAYER_TARGET_CHANGED")
        end
        if frame.scripts.PostClick then frame.scripts.PostClick(frame, button, down) end
        return
    end
    -- A click by a name of its own with an action set for that name alone ("*type-<name>"): each part of the action
    -- is looked up by that name first, as the game does, and its "*spell*" is not that click's.
    local acts = frame.attrs
    do
        local _, at = attribute("type")
        if at ~= nil and at ~= "type" then
            acts = setmetatable({}, { __index = function(_, name)
                if name == "*spell*" then return nil end
                return (attribute(name))
            end })
        end
    end
    local cast = verdict ~= false and acts.type and down == onPress
    -- A macro run from within a macro (the /click of this button run as one) runs nothing, as on the client: a flyout's
    -- right-click handing a macro on to its clicker casts nothing there, by name or by text.
    if cast and W.inMacro and acts.type == "macro" then
        cast = false
        W.macroWithin = (W.macroWithin or 0) + 1
    end
    local pet
    if cast then
        -- as the game's secure button picks its unit: the one it was told, else the focus when that key is held
        local unit = frame.attrs.unit
        if not unit and frame.attrs.checkfocuscast and IsModifiedClick("FOCUSCAST") then unit = "focus" end
        -- A spell is cast by the name its "*spell*" gives, where it has one (the game's secure button reads that one
        -- first): the spell that name stands for. W.toggles: spells a second press ends; W.on: those that are on.
        -- By its name one that is on is ended and no cast is sent; by its number it is cast again.
        local what = acts[acts.type]
        -- (a button of the action kind given no slot: the game takes slot 1, SecureActionButtonMixin:CalculateAction)
        if acts.type == "action" and what == nil then what = 1 end
        local named = acts.type == "spell" and acts["*spell*"]
        if named then what = C_Spell.GetSpellIDForSpellIdentifier(named) or named end
        local toggled = acts.type == "spell" and W.toggles and W.toggles[what]
        if toggled and named and W.on and W.on[what] then
            AnswerToggle(what, nil)
        else
            if toggled then
                W.on = W.on or {}
                AnswerToggle(what, true)
            end
            W.casts[#W.casts + 1] = acts.type .. ":" .. tostring(what) .. (unit and ("@" .. unit) or "")
        end
        -- A battle pet summoned by its macro's words, as the client's /summonpet does: no cast is sent for it, and the
        -- same pet again puts it away (W.summoned, what C_PetJournal.GetSummonedPetGUID gives).
        pet = acts.type == "macro" and type(acts.macrotext) == "string"
            and acts.macrotext:match("^/summonpet (%S+)")
        if pet then W.summoned = W.summoned ~= pet and pet or nil end
        -- the mouse button the cast went on with: a macro's [button:2] reads it
        W.castButtons = W.castButtons or {}
        W.castButtons[#W.casts] = button
    end
    -- A release that uses nothing lets go of an ability that is held, where the button has the game's kind of
    -- release for a bar slot: with the game's Press and Hold Casting on (W.holdCast), or for an ability that is
    -- held and let go. W.releases lists those, the game's own among them (gameKey).
    if verdict ~= false and not down and not cast and frame.attrs.typerelease == "actionrelease"
        and (W.holdCast or frame.attrs.pressAndHoldAction) then
        W.releases = W.releases or {}
        W.releases[#W.releases + 1] = "action:" .. tostring(frame.attrs.action)
    end
    -- what follows a click is told the name the click came by
    if frame.scripts.PostClick then frame.scripts.PostClick(frame, named, down) end
    -- Gear is put on, and the game sends no cast for that (W.wearable: items that can be put on; W.stuck: gear that
    -- does not go on).
    local gear = cast and acts.type == "item" and type(acts.item) == "string"
        and tonumber(acts.item:match("item:(%d+)"))
    if gear and not C_Item.IsEquippableItem(gear) then gear = nil end
    if gear and not (W.stuck and W.stuck[gear]) then
        W.worn = W.worn or {}
        W.worn[gear] = true
    end
    -- the game's word that a cast was sent; none for a pet's summoning, which is no cast
    if cast and not pet and not gear then fire("UNIT_SPELLCAST_SENT", "player", "", "", 1) end
end
-- One mouse press and release on a frame (none: the world), with listener frames modeled as the client
-- (SecureHandlerMouseUpDownTemplate); W.heard, W.world, W.cut and W.kept count the outcomes.
local LAYERS = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7,
    TOOLTIP = 8 }
local function mousePress(frame, button)
    covering()
    button = button or "LeftButton"
    if frame and not frame:IsVisible() then frame = nil end
    W.under = frame
    local function above(listener)
        if not frame then return true end
        local a, b = LAYERS[listener:GetFrameStrata()] or 3, LAYERS[frame:GetFrameStrata()] or 3
        if a ~= b then return a > b end
        return listener:GetFrameLevel() > frame:GetFrameLevel()
    end
    local hearing = {}
    for _, f in ipairs(W.all) do
        if type(f.template) == "string" and f.template:find("SecureHandlerMouseUpDownTemplate", 1, true)
            and f.attrs._onmousedown and f.mouse and f:IsVisible() and above(f) then
            hearing[#hearing + 1] = f
        end
    end
    -- What GetMouseFoci names: a listener over the world first.
    W.foci = {}
    for i, f in ipairs(hearing) do W.foci[i] = f end
    W.foci[#W.foci + 1] = frame or WorldFrame
    -- The game fires GLOBAL_MOUSE_DOWN for every press, before any frame hears it.
    fire("GLOBAL_MOUSE_DOWN", button)
    if frame and not frame:IsVisible() then frame = nil end
    local taken, cut, kept = false, false, false
    for _, f in ipairs(hearing) do
        W.heard = (W.heard or 0) + 1
        local own = setmetatable({}, { __index = function(_, k)
            error("snippet read of a missing global: " .. tostring(k))
        end })
        local fn = assert(load("local self, button = ...; " .. f.attrs._onmousedown, f.name, "t", own))
        local outer = W.secure
        W.secure = true
        local ok, err = pcall(fn, f, button)
        W.secure = outer
        if not ok then error(err, 0) end
        if not f.handsClicks then taken = true end
        if not f:IsVisible() then cut = true end
        -- one the game counts as secure keeps the press, whatever it was told (/ffdev squares: 0 of 73 handed on)
        if f.protected then kept = true end
        -- A secure button's own action on the press: the unit under the mouse targeted (SECURE_ACTIONS.target).
        -- Run here even when the button hides itself in its own code for the press.
        local kind = (button == "LeftButton" and f.attrs.type1) or (button == "RightButton" and f.attrs.type2)
        if not frame and kind == "target" and f.attrs.unit == "mouseover" and W.mouseover then
            W.target = W.mouseover
            W.targeted = (W.targeted or 0) + 1
            fire("PLAYER_TARGET_CHANGED")
        end
    end
    W.world = W.world or {}
    if taken and not kept then
        W.under = nil
        fire("GLOBAL_MOUSE_UP", button)
        return false
    end
    if not (frame and frame:IsVisible()) then
        -- A press on the world is a key to the game: the left button BUTTON1, the right BUTTON2 (its camera and
        -- its click on a unit are bound to them). One bound to a click of a button is that button's, press and
        -- release, and the world gets nothing of it (W.bound counts those). The release goes to the button the
        -- press went to, or to what the key is bound to by then: the two ways a client may send it (MODEL).
        local key = (button == "LeftButton" and "BUTTON1") or (button == "RightButton" and "BUTTON2") or nil
        local name, how = (key and GetBindingAction(key, true) or ""):match("^CLICK (.-):(.*)$")
        local to = name and W.frames[name]
        if kept then
            W.kept = (W.kept or 0) + 1
        elseif cut then
            W.cut = (W.cut or 0) + 1
        elseif to then
            W.bound = (W.bound or 0) + 1
            click(to, true, how)
            if not W.mouseDown then
                if MODEL ~= "captured" then
                    name, how = GetBindingAction(key, true):match("^CLICK (.-):(.*)$")
                    to = name and W.frames[name]
                end
                if to then click(to, false, how) end
            end
        else
            W.world[#W.world + 1] = button
        end
    elseif #hearing > 0 then
        click(frame, true, button)
    else
        -- the press, and its release unless a test holds the button down (W.mouseDown)
        click(frame, true, button)
        if not W.mouseDown then click(frame, false, button) end
    end
    W.under = nil
    -- the release, unless a test holds the button down (W.mouseDown)
    if not W.mouseDown then fire("GLOBAL_MOUSE_UP", button) end
    return true
end
-- Held mouse buttons: the release goes to the key's binding at let-go (W.stolen); MODEL "captured" loses none.
-- mouseOnto runs a frame's secure "_onenter", never while a button is held. Globals: 200-local chunk cap.
function mouseOnto(frame)
    if W.heldMouse or not (frame and frame:IsVisible() and frame.mouse and frame.attrs._onenter) then return false end
    local own = setmetatable({}, { __index = function(_, k) error("snippet read of a missing global: " .. tostring(k)) end })
    local fn = assert(load("local self = ...; " .. frame.attrs._onenter, frame.name, "t", own))
    local outer = W.secure
    W.secure = true
    local ok, err = pcall(fn, frame)
    W.secure = outer
    if not ok then error(err, 0) end
    return true
end
-- The mouse moved, a real movement of a free mouse: it comes onto the first frame in view that is told of that
-- (frames set round the mouse, with a gap at the mouse itself, are come onto by any movement). True when one was
-- told. With a button held on the world nothing is told.
function moveMouse()
    for _, f in ipairs(W.all) do
        if type(f.template) == "string" and f.template:find("SecureHandlerEnterLeaveTemplate", 1, true)
            and f.attrs._onenter and f.mouse and f:IsVisible() then
            return mouseOnto(f)
        end
    end
    return false
end
MOUSE_KEYS = { LeftButton = "BUTTON1", RightButton = "BUTTON2" }
function holdMouse(button)
    covering()
    W.under = nil
    W.foci = { WorldFrame }
    fire("GLOBAL_MOUSE_DOWN", button)
    -- the client's own call for the hold, run in the press; the button counts as held from there on
    if button == "RightButton" then TurnOrActionStart() else CameraOrSelectOrMoveStart() end
    W.heldMouse = W.heldMouse or {}
    W.heldMouse[button] = true
end
function letGoMouse(button)
    if W.heldMouse then
        W.heldMouse[button] = nil
        if next(W.heldMouse) == nil then W.heldMouse = nil end
    end
    fire("GLOBAL_MOUSE_UP", button)
    local name, how = GetBindingAction(MOUSE_KEYS[button], true):match("^CLICK (.-):(.*)$")
    local to = name and W.frames[name]
    if to and MODEL ~= "captured" then
        W.stolen = (W.stolen or 0) + 1
        click(to, false, how)
    elseif button == "RightButton" then
        W.steer = false
    else
        W.drag = false
    end
end
-- The client refuses a wrapped click made by addon code.
function Frame:Click(_, down)
    if self.wrap then error("Invalid 'header' frame handle") end
    click(self, down)
end
function Frame:Execute(body)
    assert(not W.combat, "Execute in a fight")
    snippetOK(body, "self,...", "Execute")
    assert(load("local self = ...; " .. body, "execute", "t", W.env))(self)
end

-- the frame a key clicks, its binding, and the click's own name
local function target(key)
    local action = GetBindingAction(key, true)
    local name, how = action:match("^CLICK (.-):(.*)$")
    return name and W.frames[name], action, how
end
-- A key pressed or let go that runs a command of the game's own. For a bar button's (ActionButton.lua,
-- ActionButtonDown and ActionButtonUp): the button looks pressed while the key is down; what it holds is used on
-- the press, or on the release with the game's "cast on key down" off (W.keyUp); and the release lets go of an
-- ability that is held, with the game's Press and Hold Casting on (W.holdCast: W.releases lists those).
local function gameKey(action, down)
    local index = action:match("^ACTIONBUTTON(%d+)$")
    local bar = index and W.frames["ActionButton" .. index]
    if bar then bar:SetButtonState(down and "PUSHED" or "NORMAL") end
    if down == not W.keyUp then
        W.casts[#W.casts + 1] = "bar:" .. action
    elseif not down and W.holdCast then
        W.releases = W.releases or {}
        W.releases[#W.releases + 1] = "bar:" .. action
    end
end
local function press(key)
    local frame, action, how = target(key)
    W.held[key] = { frame, how, action }
    W.keyDown[key] = true
    -- a key's click sends the button the word of a mouse press as well, with no mouse button down
    if frame and frame.scripts.OnMouseDown then frame.scripts.OnMouseDown(frame, how) end
    if frame then click(frame, true, how) elseif action ~= "" then gameKey(action, true) end
end
local function release(key)
    local frame, how, action
    if MODEL == "captured" then
        frame, how, action = W.held[key][1], W.held[key][2], W.held[key][3]
    else
        frame, action, how = target(key)
    end
    W.held[key] = nil
    W.keyDown[key] = nil
    if frame then click(frame, false, how) elseif action and action ~= "" then gameKey(action, false) end
end
local function tap(key) press(key); release(key) end
local function rightClick(frame) click(frame, true, "RightButton"); click(frame, false, "RightButton") end
local function tabOf(host)
    for _, f in ipairs(W.all) do
        if f.host == host then return f end
    end
end
local function acceptPopup()
    local p = W.popup
    assert(p, "no popup to accept")
    W.popup = nil
    -- as the game calls it (StaticPopup.lua): the dialog, and the data it was shown with
    StaticPopupDialogs[p.which].OnAccept(region(), p.data)
    return p.text
end
local function lastChat(pattern)
    for i = #W.chat, 1, -1 do
        if W.chat[i]:find(pattern) then return W.chat[i] end
    end
end
local function allPass(lines, label)
    local n, bad = 0, 0
    for _, line in ipairs(lines) do
        if not label or line:find("[" .. label .. "]", 1, true) then
            n = n + 1
            if not line:find("PASS ", 1, true) then
                bad = bad + 1
                print("    " .. line)
            end
        end
    end
    return n, bad
end
-- the flyout a key opens, by its number
local function opener(key)
    local f = GetBindingAction(key, true):match("^CLICK FallensFlyoutsOpener(%d+):")
    return f and tonumber(f)
end
local function opens(key) return opener(key) ~= nil end
local function root() return W.frames.FallensFlyoutsRoot end
local function menuOf(f) return W.frames["FallensFlyoutsMenu" .. f] end
local function entry(f, i) return W.frames["FallensFlyoutsEntry" .. tostring(f) .. "_" .. i] end
local function count(f) return root().attrs["count" .. tostring(f)] end
local function stack(host, id)
    W.cursor = { "spell", 7, "spell", id, id }
    fire("ACTIONBAR_SHOWGRID")
    -- the mouse comes onto the button on its way to the plus, and that frame is drawn
    local foci = W.foci
    W.foci = { W.frames[host] or _G[host] }
    drawn()
    W.foci = foci
    local tab = tabOf(host)
    tab.scripts.OnReceiveDrag(tab)
    flushAll()
end
-- the dev addon's TEST sets there are, the one in use counted (Probe.lua keeps them in its own saved data)
local function testProfiles()
    local n = 0
    local dev = FallensFlyoutsDevDB or {}
    for _ in pairs(dev.testSets or {}) do n = n + 1 end
    for _ in pairs(dev.testOn or {}) do n = n + 1 end
    return n
end
local function login(guid, class, bars)
    char.guid, char.class, char.name = guid, class or "MAGE", "Tester " .. guid:sub(-1)
    char.swap, char.shift = bars == "swap", bars == "shift" and 50 or nil
    boot()
    flushAll()
end
-- a pick from the Profiles page's own drop down
local function pick(label)
    NS.ProfileUI.BuildProfiles()
    NS.ProfileUI.Refresh()
    for _, row in ipairs(NS.ProfileUI.profiles.dropdown.rows) do
        if row.label == label then
            row.pick()
            flushAll()
            return true
        end
    end
    return false
end
local function reads() return NS.ProfileUI.profiles.dropdown.Text:GetText() end
-- the spell a key's flyout holds second
local function second(key)
    local f = opener(key)
    return f and entry(f, 2).attrs.spell
end
local function way(key)
    local units = NS.Flyouts.Units()
    return units[opener(key)].way
end
