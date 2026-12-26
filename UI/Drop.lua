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
    nest = "Drop here to give this icon a flyout of its own.",
    nestMore = "Drop here to add it to this icon's flyout.",
    full = "Flyout is full",
    kind = "Only spells, items, toys, mounts and macros go in a flyout.",
}
D.GROW_FROM, D.BADGE_OUT, D.BADGE_PAST, D.TEXT = GROW_FROM, BADGE_OUT, BADGE_PAST, TEXT
D.BADGE_HIT = BADGE_HIT
-- With a spell dragged the game lifts its bars to the top strata, and the plus goes over them.
-- For items and macros it stands OVER levels above its button; the lift is polled (LOOK), not evented.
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

-- Let go on the plus beside an icon of an open flyout (F.Nests): into that icon's own flyout, made where it has none,
-- which is then shown.
local function NestDrop(tab)
    local entry = D.Carried()
    if not entry then return ns.Warn(TEXT.kind) end
    local frame = tab.button
    local flyout, own = frame.flyout, frame.entry
    if not (flyout and own) then return end
    local carried = ns.Move and ns.Move.Carried()
    local mine = carried ~= nil and carried.flyout == flyout
    if F.Locked(flyout) and not mine then return ns.Warn(F.TEXT[F.LockedBy(flyout)]) end
    -- (an icon carried off this flyout onto its own plus: it has none to be in but itself)
    if mine and carried.entry == own then return ns.Warn(F.TEXT.twice) end
    if ns.Move then
        if ns.Move.Preview() then ns.Move.PreviewEnd() end
        ns.Move.Detach(flyout)
    end
    local nest, why = F.Nest(flyout, own, tab.nest, entry)
    if not nest then return ns.Warn(why) end
    ClearCursor()
    local unit = F.UnitOf(nest)
    if unit then F.Show(unit.index) end
end

local function TakeDrop(tab)
    if not GetCursorInfo() then return end
    if tab.nest then return NestDrop(tab) end
    -- its flyout open for it: into the gap if one has opened, in the place of the icon lit, or first, by the button
    local shown = ns.Move and ns.Move.Preview()
    if shown and shown.tab == tab then return ns.Move.PreviewDrop() end
    local entry = D.Carried()
    if not entry then return ns.Warn(TEXT.kind) end
    -- an icon carried off this button's own flyout is off it, as anything carried: its old place goes, and it
    -- goes in again as anything dropped on the plus does (UI/Move.lua, M.Detach)
    local own = F.At(tab.button:GetName())
    -- /ff lock: one of its own icons, carried off it, goes back; nothing else (a plus may be left up)
    local carried = ns.Move and ns.Move.Carried()
    if F.Locked(own) and not (own and carried and carried.flyout == own) then
        return ns.Warn(F.TEXT[F.LockedBy(own)])
    end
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
    -- (beside an icon of a flyout, the mark is in that flyout's own measure already)
    local size = tab.nest and 1 or F.Size()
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
        self:SetScale(at * (self.size or F.Size()))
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
    if not tab.nest and ns.Move and ns.Move.PreviewStart(tab) then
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
    pop.at, pop.size = GROW_FROM, tab.nest and 1 or nil
    pop:SetScale(GROW_FROM * (pop.size or F.Size()))
    pop:Show()
    pop.pulse:Play()
    Grow(GROW_TO)
    Reach(tab, true)
    GameTooltip:SetOwner(tab, "ANCHOR_RIGHT")
    GameTooltip:SetText(full and TEXT.full or TEXT.add)
    local how = TEXT.how
    if tab.nest then how = flyout and TEXT.nestMore or TEXT.nest end
    if not full then GameTooltip:AddLine(how, 1, 1, 1, true) end
    GameTooltip:Show()
end

-- In a fight the plus of a button with no flyout takes no mouse: what is let go there goes through it to the
-- frame under it (F.Catcher), which is as large as the plus. The slot grows while the mouse is on that.
local function FightLook(tab)
    local over = tab:IsMouseOver()
    if over == tab.lit then return end
    tab.lit = over
    if not over then
        if pop and pop.tab == tab then
            pop.tab = nil
            pop.pulse:Stop()
            pop:SetScript("OnUpdate", nil)
            pop:Hide()
        end
        tab.badge:Show()
        return
    end
    local entry = D.Carried()
    Pop()
    LayPop(tab)
    pop.tab = tab
    pop.icon:SetTexture(entry and F.Icon(entry) or nil)
    pop.ring:SetVertexColor(1, 1, 1)
    pop.plus:Show()
    tab.badge:Hide()
    pop.at, pop.size = GROW_FROM, nil
    pop:SetScale(GROW_FROM * F.Size())
    pop:Show()
    pop.pulse:Play()
    Grow(GROW_TO)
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
    -- (beside an icon of an open flyout: over the sheet that takes what is let go on the flyout, UI/Move.lua)
    if tab.nest then
        tab:SetFrameStrata(LAYER)
        tab:SetFrameLevel(LEVEL)
        return
    end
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
        if self.fresh then FightLook(self) end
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

-- A tab on the button's outer edge, on the side its flyout opens from (turned or default).
local function Place(tab, button)
    local _, unit = F.At(button:GetName())
    tab.way = unit and Art.SIDES[unit.side] and unit.side or Bars.Way(button)
    tab.side = Art.SIDES[tab.way]
    tab:SetScale(Bars.Scale(button))
    Reach(tab, false)
    Layer(tab)
end

-- Flyouts inside flyouts (F.Nests): while something is carried out of a fight, each icon of the open flyout has a plus
-- on the two sides of it across its flyout's line; one that holds a flyout already, on the side that opens from.
local nestTabs = {}
function D.NestShow()
    for key, tab in pairs(nestTabs) do
        TabLeave(tab)
        tab:Hide()
        nestTabs[key] = nil
    end
    if InCombatLockdown() or not F.Nests() or not D.Carried() then return 0 end
    local unit = F.Open()
    -- (a nested one open: the marks are those of the flyout it is in)
    if unit and unit.parent then unit = unit.parent end
    local flyout = unit and unit.flyout
    if not flyout or flyout.auto or not unit.menu:IsShown() then return 0 end
    local a, b = F.NestSides(unit)
    if not a then return 0 end
    local carried = ns.Move and ns.Move.Carried()
    if F.Locked(flyout) and not (carried and carried.flyout == flyout) then return 0 end
    local shown = 0
    for i, frame in ipairs(unit.entries) do
        local entry = flyout.entries[i]
        if entry and frame:IsShown() and not (carried and carried.entry == entry) then
            local ways = entry.nest and { F.NestSide(unit, entry.nest) } or { a, b }
            for _, way in ipairs(ways) do
                local key = frame:GetName() .. ":" .. way
                local tab = Tab(frame, key)
                tab.nest, tab.way, tab.side = way, way, Art.SIDES[way]
                tab.button, tab.host = frame, frame:GetName()
                tab:SetScale(frame:GetEffectiveScale() / UIParent:GetEffectiveScale())
                Reach(tab, false)
                Layer(tab)
                tab:Show()
                nestTabs[key] = tab
                shown = shown + 1
            end
        end
    end
    return shown
end
-- whether the mouse is on one of them: what is carried is still at its flyout (UI/Move.lua)
function D.OnNest()
    for _, tab in pairs(nestTabs) do
        if tab:IsShown() and tab:IsMouseOver() then return true end
    end
    return false
end

function D.Hide()
    if D.Scout then D.Scout(false) end
    if ns.Move and ns.Move.Preview() then ns.Move.PreviewEnd() end
    for _, tab in pairs(tabs) do
        TabLeave(tab)
        tab.fresh, tab.lit = nil, nil
        tab:Hide()
    end
end

-- In a fight only the flyout's secure code adds, at a drop on its arrow: the plus only marks.
-- It stands past the arrow tip and lets drops through to the arrow (F.GripReach).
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
        -- (its flyout shown for what is carried: out of the way, as out of a fight)
        tab.badge:SetShown(not (F.peeked == unit.index and F.Seen(unit)))
        Layer(tab)
        tab:Show()
        shown = shown + 1
    end
    -- A button with no flyout: the plus stands where it does out of a fight, and the secure code makes the flyout
    -- at a drop on the frame under it.
    for _, made in ipairs(F.Makeable()) do
        local side = Art.SIDES[made.way]
        local tab = Tab(made.button, made.name)
        tab:EnableMouse(false)
        tab.way, tab.side, tab.fresh, tab.lit = made.way, side, true, nil
        if made.scale then tab:SetScale(made.scale) end
        tab:ClearAllPoints()
        tab:SetSize(BADGE_HIT, BADGE_HIT)
        tab:SetPoint("CENTER", made.button, side.to, side.x * BADGE_OUT, side.y * BADGE_OUT)
        tab.badge:Show()
        Layer(tab)
        tab:Show()
        shown = shown + 1
    end
    return shown
end

-- Marks go on the bar buttons last read; new buttons are caught from the frame under the mouse.
-- A bar button there that the reading lacks triggers one re-read.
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
    -- locked: no plus, but the one of a flyout whose own icon is carried off it (UI/Move.lua), to put it back
    local carried = ns.Move and ns.Move.Carried()
    local back = carried and carried.flyout
    local shown = 0
    for _, button in ipairs(Bars.Known() or Bars.All()) do
        local name = button:GetName()
        local flyout = F.At(name)
        if Bars.Used(button) and (flyout or Bars.Action(button))
            and (not F.Locked(flyout) or (flyout ~= nil and flyout == back))
            and not Bars.Twin(button, Bars.Known()) then
            local tab = Tab(button, name)
            Place(tab, button)
            tab:Show()
            shown = shown + 1
        end
    end
    D.Scout(true)
    D.NestShow()
    return shown
end

function D.Tab(name) return tabs[name] end

local CARRY_OVER = 0.3
-- What a flyout hides shows while there is something to drop in it, and a moment longer: what was let go has its say
-- first. Not for an icon carried off its own flyout, a drag a layout would end.
local function Bared(carried)
    if carried then
        if not InCombatLockdown() and not (ns.Move and ns.Move.Carried()) then F.SetBare("carry", true) end
    elseif F.bared.carry then
        C_Timer.After(CARRY_OVER, function()
            if not GetCursorInfo() then F.SetBare("carry", nil) end
        end)
    end
end
local function Refresh()
    local kind = GetCursorInfo()
    F.Carrying(kind ~= nil)
    local fits = kind == "spell" or kind == "item" or kind == "macro" or Bars.Kinds[kind] ~= nil
    Bared(fits)
    -- in a fight: a flyout shown for what may be carried is seen with it, and its icons part and light (UI/Move.lua)
    local fought = InCombatLockdown()
    if fought and F.PeekCarry then F.PeekCarry() end
    if F.ClickGuard then F.ClickGuard() end
    if ns.Move and ns.Move.Fight then ns.Move.Fight(fits and fought) end
    -- (locked, every change: what may go in is one of a flyout's own icons only while it is carried)
    if kind == lastKind and not F.AnyOn(F.Locked) then return end
    lastKind = kind
    if fits then D.Show() else D.Hide() end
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

-- A flyout moved in a fight with the cursor still full: redraw the marks.
F.Watch(function(what, unit)
    if not InCombatLockdown() then return end
    -- its flyout shown for what is carried: its plus is out of the way, as out of a fight (TabEnter)
    if what == "open" or what == "shut" or what == "peek" then
        local host = type(unit) == "table" and unit.flyout and unit.flyout.host
        local tab = host and tabs[host]
        if tab and tab:IsShown() and not tab.fresh then
            tab.badge:SetShown(not (F.peeked == unit.index and F.Seen(unit)))
        end
        return
    end
    if what ~= "moved" and what ~= "unhung" and what ~= "made" then return end
    lastKind = nil
    Refresh()
end)
-- a flyout opened or shut with something carried: the marks beside its icons come and go with it
F.Watch(function(what)
    if InCombatLockdown() then return end
    if what == "open" or what == "shut" or what == "laid" then D.NestShow() end
end)
