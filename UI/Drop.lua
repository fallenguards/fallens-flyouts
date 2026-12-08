local _, ns = ...
-- luacheck: read globals UIParent CreateFrame InCombatLockdown GetCursorInfo ClearCursor GetMacroInfo GameTooltip
-- luacheck: read globals C_Timer GetMouseFoci

-- The plus on bar buttons while carrying: a drop there stacks.
local D = {}
ns.Drop = D
local F, Bars, Art = ns.Flyouts, ns.Bars, ns.Art

-- the plus, and how its slot grows under the cursor
local BADGE, BADGE_HIT, BADGE_OUT, BADGE_REACH = 18, 22, 4, 7
-- on a button that has a flyout the plus stands clear of its arrow, past the tip
local BADGE_PAST = 12
local GROW_FROM, GROW_TO, GROW_SPEED = 0.55, 1.1, 16
local TEXT = {
    add = "Add to flyout",
    how = "Drop here to stack it on this button.",
    full = "Flyout is full",
    kind = "Only spells, items, toys, mounts and macros go in a flyout.",
}
D.GROW_FROM, D.BADGE_OUT, D.BADGE_PAST, D.TEXT = GROW_FROM, BADGE_OUT, BADGE_PAST, TEXT
-- While a spell is dragged the game lifts its bars to the top layer: the plus stands there too, at a level
-- over every bar button and the frames on it. An item or a macro leaves the bars where they are, under the
-- windows over them, and the plus stands just over its own button (OVER levels up): a window over the bar
-- covers it as it covers the button. It stood on the top layer always, over the bags. His snip (2026-11-24):
-- "our plusses are showing through menus." The lift is read off the button itself, a few times a second while
-- the plus is up (LOOK), since when the game lifts its bars against our own events is not ours to know.
local LAYER, LEVEL, OVER, LOOK = "TOOLTIP", 9000, 30, 0.1
D.LAYER, D.LEVEL, D.OVER = LAYER, LEVEL, OVER

local tabs = {}
local pop, lastKind

-- what the cursor carries, as a flyout entry
function D.Carried()
    local kind, a, _, c = GetCursorInfo()
    local id
    if kind == "spell" then
        id = c
    elseif kind == "item" then
        id = a
    elseif kind == "macro" then
        -- by its place in the macro list, so its text is known with its name
        local entry = ns.Macros.Entry(a)
        if entry then return entry end
        id = (GetMacroInfo(a))
    elseif Bars.Kinds[kind] then
        -- a mount by its number, a battle pet by its GUID; the journal's random favorite is no one mount
        if Bars.Kinds[kind].Known(a) then id = a end
    end
    if id then return { kind = kind, id = id } end
end

local function TakeDrop(tab)
    if not GetCursorInfo() then return end
    -- its flyout open for it: into the gap if one has opened, in the place of the icon lit, or first, by the button
    local shown = ns.Move and ns.Move.Preview()
    if shown and shown.tab == tab then return ns.Move.PreviewDrop() end
    local entry = D.Carried()
    if not entry then return ns.Warn(TEXT.kind) end
    -- an icon carried off this button's own flyout is off it, as anything carried: its old place goes, and it
    -- goes in again as anything dropped on the plus does (UI/Move.lua, M.Detach)
    local own = F.At(tab.button:GetName())
    if own and ns.Move then ns.Move.Detach(own) end
    local flyout, why = F.Stack(tab.button, entry)
    if not flyout then return ns.Warn(why) end
    ClearCursor()
end

-- the tab's mouse area: the plus alone, or the whole grown slot
local function Reach(tab, grown)
    local side = tab.side
    local upright = side.x == 0
    tab:ClearAllPoints()
    if not grown then
        local out = F.At(tab.host) and BADGE_PAST or BADGE_OUT
        tab:SetSize(BADGE_HIT, BADGE_HIT)
        tab:SetPoint("CENTER", tab.button, side.to, side.x * out, side.y * out)
        return
    end
    local size = F.Size()
    local long, wide = BADGE_REACH + Art.POP * GROW_TO * size, Art.STRIP * GROW_TO * size
    tab:SetSize(upright and wide or long, upright and long or wide)
    tab:SetPoint(side.point, tab.button, side.to, -side.x * BADGE_REACH, -side.y * BADGE_REACH)
end

local function Grow(to)
    pop.to = to
    if pop:GetScript("OnUpdate") then return end
    pop:SetScript("OnUpdate", function(self, elapsed)
        local at = self.at + (self.to - self.at) * math.min(1, elapsed * GROW_SPEED)
        if math.abs(self.to - at) < 0.01 then
            at = self.to
            self:SetScript("OnUpdate", nil)
        end
        self.at = at
        self:SetScale(at * F.Size())
    end)
end

-- one flyout slot, shared by every tab
local function Pop()
    if pop then return pop end
    pop = CreateFrame("Frame", nil, UIParent)
    pop:Hide()
    pop.strip = Art.Strip(pop)
    pop.glow = pop:CreateTexture(nil, "BACKGROUND")
    pop.glow:SetAtlas(Art.NAMES.glow)
    pop.slot = pop:CreateTexture(nil, "BORDER")
    pop.slot:SetAtlas(Art.NAMES.back)
    pop.slot:SetSize(Art.ICON, Art.ICON)
    pop.icon = pop:CreateTexture(nil, "ARTWORK")
    pop.icon:SetAllPoints(pop.slot)
    Art.Dress(pop, pop.icon)
    pop.frame = pop:CreateTexture(nil, "OVERLAY")
    pop.frame:SetAtlas(Art.NAMES.frame)
    pop.frame:SetSize(Art.FRAME, Art.FRAME)
    pop.frame:SetPoint("TOPLEFT", pop.slot)
    pop.ring = pop:CreateTexture(nil, "OVERLAY", nil, 1)
    pop.ring:SetAtlas(Art.NAMES.frameOver)
    pop.ring:SetSize(Art.OVER_W, Art.OVER_H)
    pop.ring:SetPoint("TOPLEFT", pop.slot)
    pop.plus = pop:CreateTexture(nil, "OVERLAY", nil, 2)
    pop.plus:SetPoint("CENTER", pop.slot, "TOPRIGHT", -2, -2)
    Art.Plus(pop.plus, BADGE)
    pop.pulse = pop.ring:CreateAnimationGroup()
    pop.pulse:SetLooping("BOUNCE")
    local fade = pop.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.4)
    fade:SetDuration(0.45)
    D.pop = pop
    return pop
end

-- the slot on this tab's button, the way its flyout grows
local function LayPop(tab)
    local button, side = tab.button, tab.side
    local upright = side.x == 0
    pop:SetParent(tab)
    pop:ClearAllPoints()
    pop:SetPoint(side.point, button, side.to, -side.x * Art.OVERLAP, -side.y * Art.OVERLAP)
    pop:SetSize(upright and Art.STRIP or Art.POP, upright and Art.POP or Art.STRIP)
    Art.LayStrip(pop.strip, pop, tab.way)
    pop.slot:ClearAllPoints()
    pop.slot:SetPoint(side.point, pop, side.point, side.x * Art.FIRST, side.y * Art.FIRST)
    pop.glow:ClearAllPoints()
    pop.glow:SetPoint("TOPLEFT", button, "TOPLEFT", -Art.GLOW, Art.GLOW)
    pop.glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", Art.GLOW, -Art.GLOW)
end

-- cursor on a tab: the slot grows, shows what goes in; on a button with a flyout, the flyout opens for it, as it
-- is: a gap opens only where the cursor then rests between two icons (UI/Move.lua)
local function TabEnter(tab)
    local preview = ns.Move and ns.Move.Preview()
    if preview and preview.tab == tab then return end
    if ns.Move and ns.Move.PreviewStart(tab) then
        tab.badge:Hide()
        return
    end
    local entry = D.Carried()
    local flyout = F.At(tab.host)
    local full = flyout ~= nil and #F.Full(flyout) >= F.MAX
    local icon
    if entry and not full then icon = F.Icon(entry) end
    Pop()
    LayPop(tab)
    pop.tab = tab
    pop.icon:SetTexture(icon)
    pop.ring:SetVertexColor(1, full and 0.2 or 1, full and 0.2 or 1)
    pop.plus:SetShown(not full)
    tab.badge:Hide()
    pop.at = GROW_FROM
    pop:SetScale(GROW_FROM * F.Size())
    pop:Show()
    pop.pulse:Play()
    Grow(GROW_TO)
    Reach(tab, true)
    GameTooltip:SetOwner(tab, "ANCHOR_RIGHT")
    GameTooltip:SetText(full and TEXT.full or TEXT.add)
    if not full then GameTooltip:AddLine(TEXT.how, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function TabLeave(tab)
    -- its flyout open for it: the gap follows the cursor on, and the flyout ends it (UI/Move.lua)
    local preview = ns.Move and ns.Move.Preview()
    if preview and preview.tab == tab and tab:IsShown() then return end
    if pop and pop.tab == tab then
        pop.tab = nil
        pop.pulse:Stop()
        pop:SetScript("OnUpdate", nil)
        pop:Hide()
    end
    tab.badge:Show()
    if tab.side then Reach(tab, false) end
    if GameTooltip:IsOwned(tab) then GameTooltip:Hide() end
end

-- the plus in its button's layer: the top one while the game has lifted the bars there, else just over it
local function Layer(tab)
    local button = tab.button
    local ok, strata = pcall(button.GetFrameStrata, button)
    if ok and strata == LAYER then
        tab:SetFrameStrata(LAYER)
        tab:SetFrameLevel(LEVEL)
    elseif ok and type(strata) == "string" then
        tab:SetFrameStrata(strata)
        tab:SetFrameLevel(math.min(LEVEL, (button:GetFrameLevel() or 1) + OVER))
    end
end
D.Layer = Layer

local function Tab(button, name)
    local tab = tabs[name]
    if tab then
        tab:EnableMouse(true)
        return tab
    end
    tab = CreateFrame("Frame", nil, UIParent)
    tab:Hide()
    tab:SetFrameStrata(LAYER)
    tab:SetFrameLevel(LEVEL)
    tab:EnableMouse(true)
    tab.since = 0
    tab:SetScript("OnUpdate", function(self, elapsed)
        self.since = self.since + elapsed
        if self.since < LOOK then return end
        self.since = 0
        Layer(self)
    end)
    tab.host, tab.button = name, button
    tab.badge = tab:CreateTexture(nil, "ARTWORK")
    tab.badge:SetPoint("CENTER")
    Art.Plus(tab.badge, BADGE)
    tab:SetScript("OnEnter", TabEnter)
    tab:SetScript("OnLeave", TabLeave)
    tab:SetScript("OnReceiveDrag", TakeDrop)
    tab:SetScript("OnMouseUp", TakeDrop)
    tabs[name] = tab
    return tab
end

-- A tab on its button's outer edge, the way its flyout grows: for a button with a flyout the side that
-- flyout opens from, which may be one the player turned it to; for any other, where a flyout opens by
-- itself. (It went by the bar alone: a flyout turned to open upward kept its plus under its button. His
-- words with a snip, 2026-11-23: "it didnt update either after changing the orientation up".)
local function Place(tab, button)
    local _, unit = F.At(button:GetName())
    tab.way = unit and Art.SIDES[unit.side] and unit.side or Bars.Way(button)
    tab.side = Art.SIDES[tab.way]
    tab:SetScale(Bars.Scale(button))
    Reach(tab, false)
    Layer(tab)
end

function D.Hide()
    if D.Scout then D.Scout(false) end
    if ns.Move and ns.Move.Preview() then ns.Move.PreviewEnd() end
    for _, tab in pairs(tabs) do
        TabLeave(tab)
        tab:Hide()
    end
end

-- In a fight addon code may add nothing to a flyout: the flyout's own secure code does, at a drop on
-- its arrow. The plus is then a mark and no more: it stands where it stands out of a fight, past the tip
-- of the arrow of each flyout that takes one more, and lets the drop through to the arrow, which takes a
-- drop that far out (F.GripReach). It stood on the arrow itself, pulled down onto the button's edge (his
-- snips, 2026-11-23: "'+' still getting compressed lower in combat").
local function ShowInFight()
    local shown = 0
    for _, unit in ipairs(F.Roomy()) do
        local button = unit.host
        local tab = Tab(button, button:GetName())
        tab:EnableMouse(false)
        -- a bar's measure may be kept from addons in a fight: the plus then keeps the size it had
        local ok, scale = pcall(Bars.Scale, button)
        if ok and Bars.Plain(scale) then tab:SetScale(scale) end
        tab:ClearAllPoints()
        tab:SetSize(BADGE_HIT, BADGE_HIT)
        local side = Art.SIDES[unit.side]
        if side then
            tab:SetPoint("CENTER", button, side.to, side.x * BADGE_PAST, side.y * BADGE_PAST)
        else
            tab:SetPoint("CENTER", unit.opener, "CENTER")
        end
        tab.badge:Show()
        Layer(tab)
        tab:Show()
        shown = shown + 1
    end
    return shown
end

-- The bar buttons the marks go on are those last read. They were read anew at each pickup, by a walk of every
-- frame there is, once the reading was five seconds old: 24 ms each time anything was picked up, a bag item
-- too (read on his client, 2026-12-07; his words: "i want ppl to feel like they have 0 performance hit from
-- us"). A button made since the reading, as a bar addon makes them while one plays, is found another way: with
-- something carried, the frame under the mouse is looked at as it changes, and when it is a bar button the
-- reading does not hold, the buttons are read anew that once and the marks set again.
local scout = CreateFrame("Frame")
scout:Hide()
scout:SetScript("OnUpdate", function(self)
    local under = GetMouseFoci and GetMouseFoci()
    under = type(under) == "table" and under[1] or nil
    if under == self.under then return end
    self.under = under
    if under and Bars.Unread(under) then
        Bars.All(true)
        D.Show()
        self.under = under
    end
end)
-- on with marks up out of a fight, off with them
function D.Scout(on)
    if on then return scout:Show() end
    scout:Hide()
    scout.under = nil
end

-- every button that has a flyout or whose action can lead one
function D.Show()
    D.Hide()
    if InCombatLockdown() then return ShowInFight() end
    local shown = 0
    for _, button in ipairs(Bars.Known() or Bars.All()) do
        local name = button:GetName()
        if Bars.Used(button) and (F.At(name) or Bars.Action(button)) then
            local tab = Tab(button, name)
            Place(tab, button)
            tab:Show()
            shown = shown + 1
        end
    end
    D.Scout(true)
    return shown
end

function D.Tab(name) return tabs[name] end

local function Refresh()
    local kind = GetCursorInfo()
    F.Carrying(kind ~= nil)
    if kind == lastKind then return end
    lastKind = kind
    if kind == "spell" or kind == "item" or kind == "macro" or Bars.Kinds[kind] then
        D.Show()
    else
        D.Hide()
    end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID", "CURSOR_CHANGED", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        -- the plus is another in a fight: shown afresh for what is carried. A fight's first event
        -- comes a moment before the game calls it one: that one is looked at a moment later.
        lastKind = nil
        D.Hide()
        if event == "PLAYER_REGEN_DISABLED" then return C_Timer.After(0, Refresh) end
    end
    Refresh()
end)

-- A flyout moved in a fight with something still carried: lifted off its button, set down on another, or put
-- back by a swap that left another ability on the cursor. The marks were those of the moment the cursor filled,
-- and what is carried after a swap is of the same kind as before it, so nothing drew them again: a flyout set
-- down in a fight had no plus until the cursor was emptied and filled once more (seen on his hunter, 2026-12-04).
F.Watch(function(what)
    if (what ~= "moved" and what ~= "unhung") or not InCombatLockdown() then return end
    lastKind = nil
    Refresh()
end)
