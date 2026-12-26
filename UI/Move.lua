local _, ns = ...
-- luacheck: read globals UIParent CreateFrame InCombatLockdown GetCursorPosition IsMouseButtonDown IsModifiedClick
-- luacheck: read globals GameTooltip GetCursorInfo ClearCursor

-- An icon moved inside its flyout, as icons move on a phone's home screen: held, it lifts and grows; the
-- others part for it after a rest between two of them; over the middle of another, that one is lit, and the
-- two trade places on the let-go; it lands where it goes.
local M = {}
ns.Move = M
local F, Art = ns.Flyouts, ns.Art

-- Held icon scale (it shrinks a little, as the game's dragged icons do) and motion speeds.
local GROW, GROW_TIME, SLIDE, LAND_TIME = 0.8, 0.12, 16, 0.12
-- how far off the strip the cursor may stray before the icon is out of it
local REACH = Art.ICON * 0.75
-- a slide this close to its place is there
local NEAR = 0.25
-- Drop aim tuned like Android's Launcher3: icons part after a REST between two; the middle replaces.
-- An icon lights after LIGHT on its middle half (INNER, also F.INNER) and stays lit within KEEP.
local INNER, KEEP, LIGHT, REST = F.INNER, F.HOLD, 0.2, 0.15

local moving, landing
-- something carried, its flyout open for it, with a gap where it rests between two icons (further down)
local preview
local lift, driver
local Driver, Ghost
-- An icon dragged out of its flyout: on the cursor at once, off the flyout when the mouse lets go.
-- Till then its frame stays as it is, unseen. The game's drag lives only while the frame it began on is
-- shown, and with it gone a let-go over a bar button placed nothing: the spot had to be clicked.
local carried

-- the held icon's own picture: the game's small button, with its highlight
local function Lift()
    if lift then return lift end
    lift = CreateFrame("Frame", nil, UIParent)
    lift:Hide()
    lift:SetFrameStrata("TOOLTIP")
    lift:SetSize(Art.ICON, Art.ICON)
    lift.icon = lift:CreateTexture(nil, "ARTWORK")
    lift.icon:SetAllPoints()
    Art.Dress(lift, lift.icon)
    lift.frame = lift:CreateTexture(nil, "OVERLAY")
    lift.frame:SetAtlas(Art.NAMES.frame)
    lift.frame:SetSize(Art.FRAME, Art.FRAME)
    lift.frame:SetPoint("TOPLEFT")
    lift.ring = lift:CreateTexture(nil, "OVERLAY", nil, 1)
    lift.ring:SetAtlas(Art.NAMES.frameOver)
    lift.ring:SetSize(Art.OVER_W, Art.OVER_H)
    lift.ring:SetPoint("TOPLEFT")
    -- (cut as a skin cuts the bar button: without them)
    lift.gameArt = { lift.frame, lift.ring }
    return lift
end

-- the held icon centred on a screen point, at the flyout's size times grow
local function Hold(state, x, y, grow)
    local held = Lift()
    held:SetScale(state.scale * grow)
    local s = held:GetEffectiveScale()
    held:ClearAllPoints()
    held:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
end

-- a frame's centre as a screen point
local function Centre(frame)
    local x, y = frame:GetCenter()
    if not (x and y) then return nil end
    local s = frame:GetEffectiveScale()
    return x * s, y * s
end

-- the place in the strip a point is at, as a number of places from its start (0.5 the first icon's middle),
-- nil off the strip; `reach`: how far past its edge still counts (REACH unless given)
local function Along(unit, x, y, reach)
    reach = reach or REACH
    local menu = unit.menu
    local left, right, top, bottom = menu:GetLeft(), menu:GetRight(), menu:GetTop(), menu:GetBottom()
    if not (left and right and top and bottom) then return nil end
    local s = menu:GetEffectiveScale()
    x, y = x / s, y / s
    if x < left - reach or x > right + reach or y < bottom - reach or y > top + reach then return nil end
    local along = y - bottom
    if unit.way == "DOWN" then
        along = top - y
    elseif unit.way == "RIGHT" then
        along = x - left
    elseif unit.way == "LEFT" then
        along = right - x
    end
    return (along - Art.FIRST + Art.NEXT / 2) / (Art.ICON + Art.NEXT)
end

-- For the log: a screen point against the strip, in the strip's own measure.
local function Against(unit, x, y)
    if not (x and y) then return "no cursor position" end
    local menu = unit.menu
    local s = menu:GetEffectiveScale()
    local left, right, top, bottom = menu:GetLeft(), menu:GetRight(), menu:GetTop(), menu:GetBottom()
    return ("cursor %.0f,%.0f against the strip %s..%s across, %s..%s up (scale %.2f, runs %s, %d icons)"):format(
        x / s, y / s, tostring(left and math.floor(left + 0.5)), tostring(right and math.floor(right + 0.5)),
        tostring(bottom and math.floor(bottom + 0.5)), tostring(top and math.floor(top + 0.5)), s,
        tostring(unit.way), #unit.flyout.entries)
end

-- the place under a screen point; nil when the point is off the flyout
local function Where(unit, x, y, reach)
    local r = Along(unit, x, y, reach)
    if not r then return nil end
    return math.max(1, math.min(#unit.flyout.entries, math.floor(r) + 1))
end
M.Where = Where

-- the place icon j takes while icon `from` is held over place `at`
local function Place(j, from, at)
    local rank = j < from and j or j - 1
    return rank < at and rank or rank + 1
end

-- the icon in place s while icon `from` is held over place `at`; none on the gap
local function InPlace(s, from, at)
    if s == at then return nil end
    local rank = s < at and s or s - 1
    return rank < from and rank or rank + 1
end

-- Moving an icon inside its flyout follows Aim's rules: LIGHT on another's middle lights it for a swap.
-- Before that (`near`) it goes in on the nearer side; `between` parts after REST; the gap takes it.
local function AimMove(m, x, y, elapsed)
    local r = Along(m.unit, x, y)
    if not r then return end
    local n = #m.flyout.entries
    local s, f
    if r >= n then
        s, f = n, 1
    else
        r = math.max(0, r)
        s = math.floor(r) + 1
        f = r - (s - 1)
    end
    local icon = InPlace(s, m.from, m.at)
    if not icon then
        m.target, m.between, m.near, m.hover, m.rest, m.dwell = nil, nil, nil, nil, 0, 0
        return
    end
    -- lit, it stays lit while the cursor stays near its middle
    if m.target == icon and math.abs(f - 0.5) < KEEP then return end
    m.target = nil
    -- the place it would take: before this icon, or after it, by the nearer side
    local to
    if f < 0.5 then to = m.at < s and s - 1 or s else to = m.at < s and s or s + 1 end
    if math.abs(f - 0.5) < INNER then
        m.between, m.rest = nil, 0
        if m.hover ~= icon then m.hover, m.dwell = icon, 0 end
        m.dwell = m.dwell + (elapsed or 0)
        if m.dwell >= LIGHT then
            m.target, m.near, m.hover = icon, nil, nil
            return
        end
        m.near = to ~= m.at and to or nil
        return
    end
    m.hover, m.dwell, m.near = nil, 0, nil
    if to == m.at then
        m.between, m.rest = nil, 0
        return
    end
    if m.between ~= to then m.between, m.rest = to, 0 end
    m.rest = m.rest + (elapsed or 0)
    if m.rest >= REST then m.at, m.between, m.rest = to, nil, 0 end
end

-- each change of what a let-go would do, in the log
local function SayAim(m, x, y)
    local now = ("%s/%s/%s/%s"):format(tostring(m.target), tostring(m.between), tostring(m.near), tostring(m.at))
    if now == m.said then return end
    m.said = now
    local r = Along(m.unit, x, y)
    ns.Log(("move aim: at %s places along: %s"):format(r and ("%.2f"):format(r) or "off",
        m.target and ("icon %d lit, a let-go trades places with it"):format(m.target)
        or m.near and ("on icon %d's middle, not lit yet: a let-go goes in at %d"):format(m.hover or 0, m.near)
        or m.between and ("between, a let-go goes in at %d (the gap at %d, %.2f s of %.2f rested)"):format(m.between,
            m.at, m.rest or 0, REST)
        or ("on the gap at %d"):format(m.at)))
end

-- every icon a step nearer its place; true while any is still on its way
local function Slide(unit, elapsed, from, at)
    local busy = false
    local step = math.min(1, elapsed * SLIDE)
    for j, frame in ipairs(unit.entries) do
        if j ~= from and unit.flyout.entries[j] then
            local want = F.Slot(from and Place(j, from, at) or j)
            local now = frame.slide or F.Slot(j)
            if now ~= want then
                now = now + (want - now) * step
                if math.abs(want - now) < NEAR then now = want end
                frame.slide = now
                F.Put(unit, frame, now)
                busy = busy or now ~= want
            end
        end
    end
    return busy
end

-- every icon seen again and back in its own place
local function Still(unit)
    local locked = InCombatLockdown()
    for j, frame in ipairs(unit.entries) do
        -- (one lifted off in a fight stays unseen: Core/Flyouts.lua, LIFT)
        if not frame:GetAttribute("ffoff") then frame:SetAlpha(1) end
        frame.slide = nil
        frame:UnlockHighlight()
        if not locked and unit.flyout and unit.flyout.entries[j] then F.Put(unit, frame, F.Slot(j)) end
    end
    -- a fight began mid-move: the layout is set right when it ends
    if locked then F.Apply() end
end

local function Finish()
    local was = landing
    landing = nil
    if lift then lift:Hide() end
    if was then Still(was.unit) end
end

-- An icon dragged off its flyout: the others close up and the strip is a place shorter until let go.
-- Its own frame stays shown, unseen: the game's drag lives only while that frame is shown.
local function Shorten(c)
    local menu = c.unit.menu
    c.w, c.h = menu:GetSize()
    local less = Art.ICON + Art.NEXT
    if c.unit.way == "UP" or c.unit.way == "DOWN" then menu:SetHeight(c.h - less) else menu:SetWidth(c.w - less) end
end
local function Lengthen(c)
    if c and c.w then c.unit.menu:SetSize(c.w, c.h) end
end

function M.Cancel()
    local was = moving
    moving = nil
    if was then
        if lift then lift:Hide() end
        Ghost():Hide()
        Still(was.unit)
    end
    if carried then
        was, carried = carried, nil
        Lengthen(was)
        Still(was.unit)
    end
    if landing then Finish() end
end

function M.Moving() return moving end
function M.Landing() return landing end
function M.Carried() return carried end

-- The mouse let go of an icon dragged out: the game has placed it by now, or not, and it comes off its
-- flyout.
local function EndCarry()
    local was = carried
    carried = nil
    if not was then return end
    local unit, at = F.UnitOf(was.flyout), nil
    for i, entry in ipairs(was.flyout.entries) do
        if entry == was.entry then at = i end
    end
    ns.Log(("move: %s the mouse let go of the icon dragged out; the cursor holds %s"):format(tostring(was.flyout.host),
        tostring((GetCursorInfo()) or "nothing")))
    -- every frame seen again first: the one kept unseen shows the next icon once this one is off
    Lengthen(was)
    Still(was.unit)
    if unit and at and not InCombatLockdown() then F.TakeOff(unit, at) end
end

-- Carried off its flyout, an icon is off it: let go on its own flyout, its old place goes first.
-- Returns its old place (0 if absent) when the cursor holds one of this flyout's, else nil.
function M.Detach(flyout)
    local was = carried
    if not (was and was.flyout == flyout) then return nil end
    carried = nil
    local at
    for i, entry in ipairs(flyout.entries) do
        if entry == was.entry then at = i end
    end
    Lengthen(was)
    Still(was.unit)
    if at and not InCombatLockdown() then F.Remove(flyout, at) end
    ns.Log(("move: %s the icon carried off it is let go on it: its old place %s goes first")
        :format(tostring(flyout.host), tostring(at)))
    return at or 0
end

-- let go: the icon lands in the gap, or in the place of the icon lit, that one going into the gap; the rest
-- stay where they slid to
function M.Drop()
    local was = moving
    if not was then return false end
    -- between two icons that have not parted yet, or on an icon not lit yet: in there all the same
    if was.between then
        was.at, was.between = was.between, nil
    elseif was.near then
        was.at, was.near = was.near, nil
    end
    Ghost():Hide()
    local unit, flyout, from, at, lit = was.unit, was.flyout, was.from, was.at, was.target
    -- where each icon is drawn just now, by the place it ends in
    local drawn = {}
    for j, frame in ipairs(unit.entries) do
        if j ~= from and flyout.entries[j] then
            drawn[j == lit and at or Place(j, from, at)] = frame.slide or F.Slot(j)
        end
    end
    local land = lit and Place(lit, from, at) or at
    moving = nil
    for _, frame in ipairs(unit.entries) do
        if not frame:GetAttribute("ffoff") then frame:SetAlpha(1) end
        frame.slide = nil
        frame:UnlockHighlight()
    end
    local ok, why = F.Move(flyout, from, at)
    if ok and lit then ok, why = F.Swap(flyout, at, land) end
    unit = ok and F.UnitOf(flyout)
    if not unit then
        if lift then lift:Hide() end
        Still(was.unit)
        if why then ns.Warn(why) end
        return false
    end
    ns.Log(("move: %s from place %d to %d%s; let go with the %s"):format(tostring(flyout.host), from, land,
        lit and (", trading places with the icon lit, which went to %d"):format(at) or "", Against(unit, was.x, was.y)))
    landing = { unit = unit, at = land, x = was.x, y = was.y, grown = was.grown, scale = was.scale, t = 0 }
    for place, out in pairs(drawn) do
        if unit.entries[place] then unit.entries[place].slide = out end
    end
    unit.entries[land]:SetAlpha(0)
    return true
end

-- the gap goes to that place; nil takes the icon out, onto the cursor
function M.Aim(place)
    local was = moving
    if not was then return end
    if place then
        was.at, was.target, was.between = place, nil, nil
        return
    end
    M.Cancel()
    ns.Log(("move: %s place %d dragged out"):format(tostring(was.flyout.host), was.from))
    local entry = was.flyout.entries[was.from]
    -- a move run by code, and a flyout that gives nothing up: off at once, or refused, as ever
    if was.driven or was.flyout.auto or not entry then
        F.CarryOff(was.unit, was.from)
        return
    end
    F.Pickup(entry)
    carried = { unit = was.unit, flyout = was.flyout, entry = entry, from = was.from }
    -- /ff lock: its own plus, now that it is carried (the cursor's word may have come first)
    if F.Locked(was.flyout) and ns.Drop and ns.Drop.Show then ns.Drop.Show() end
    was.unit.entries[was.from]:SetAlpha(0)
    Shorten(carried)
    Driver():Show()
end

-- the held icon is at that screen point now; off the flyout it is out of it, onto the cursor
function M.At(x, y, elapsed)
    if not moving then return end
    moving.x, moving.y = x, y
    -- An icon moved is out once the cursor leaves the strip, so a drop on a neighbor bar button is that button's.
    local place = Where(moving.unit, x, y, 0)
    if not place then
        ns.Log(("move: %s place %d off the strip: %s"):format(tostring(moving.flyout.host), moving.from,
            Against(moving.unit, x, y)))
    end
    if not place or moving.driven then return M.Aim(place) end
    AimMove(moving, x, y, elapsed)
    SayAim(moving, x, y)
end

-- one frame of growing, sliding and landing
function M.Step(elapsed)
    if (moving or landing or carried) and InCombatLockdown() then return M.Cancel() end
    -- off its flyout: the others close up over its place
    if carried and not moving and not (preview and preview.unit == carried.unit) then
        Slide(carried.unit, elapsed, carried.from, #carried.flyout.entries)
    end
    if moving then
        moving.grown = math.min(1, moving.grown + elapsed / GROW_TIME)
        Slide(moving.unit, elapsed, moving.from, moving.at)
        for j, frame in ipairs(moving.unit.entries) do
            if j == moving.target then frame:LockHighlight() else frame:UnlockHighlight() end
        end
        -- A trade of two icons shows a faint copy of the lit one in the free place it will take.
        -- The game's bars do no such trade; this is the only ghost shown.
        local unit, lit = moving.unit, moving.target
        local shade = Ghost()
        if lit and unit.flyout.entries[lit] then
            shade:SetParent(unit.menu)
            shade:SetFrameLevel(unit.menu:GetFrameLevel() + 2)
            shade:SetAlpha(0.6)
            shade.icon:SetTexture(F.Icon(unit.flyout.entries[lit]))
            F.Put(unit, shade, F.Slot(moving.at))
            shade:Show()
        else
            shade:Hide()
        end
        Hold(moving, moving.x, moving.y, 1 + (GROW - 1) * moving.grown)
    elseif landing then
        local l = landing
        l.t = l.t + elapsed
        local done = math.min(1, l.t / LAND_TIME)
        local busy = Slide(l.unit, elapsed)
        local x, y = Centre(l.unit.entries[l.at])
        if x then x, y = l.x + (x - l.x) * done, l.y + (y - l.y) * done else x, y = l.x, l.y end
        Hold(l, x, y, 1 + (GROW - 1) * l.grown * (1 - done))
        if done >= 1 and not busy then Finish() end
    elseif driver and not carried and not preview then
        driver:Hide()
    end
end

function Driver()
    if driver then return driver end
    driver = CreateFrame("Frame", nil, UIParent)
    driver:Hide()
    driver:SetScript("OnUpdate", function(_, elapsed) M.Tick(elapsed) end)
    return driver
end

-- Carried onto a strip flyout's plus: it opens one icon longer, a faint gap nearest the button.
-- Off the plus the gap follows the cursor; an icon's middle lights it for a replace. Out of a fight only.
local catcher, ghost
-- how long the cursor may be off the plus and the flyout before the flyout shuts again
local AWAY = 0.25

function Ghost()
    if ghost then return ghost end
    ghost = CreateFrame("Frame", nil, UIParent)
    ghost:Hide()
    ghost:SetSize(Art.ICON, Art.ICON)
    ghost.back = ghost:CreateTexture(nil, "BACKGROUND")
    ghost.back:SetAtlas(Art.NAMES.back)
    ghost.back:SetAllPoints()
    ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
    ghost.icon:SetAllPoints()
    Art.Dress(ghost, ghost.icon)
    ghost.frame = ghost:CreateTexture(nil, "OVERLAY")
    ghost.frame:SetAtlas(Art.NAMES.frame)
    ghost.frame:SetSize(Art.FRAME, Art.FRAME)
    ghost.frame:SetPoint("TOPLEFT")
    return ghost
end

-- where icon j is laid while the gap is at `gap` (no gap: in its own place)
local function Parted(j, gap)
    if not gap or j < gap then return j end
    return j + 1
end

-- A drop goes by where it lands: an icon's middle half replaces it at once, the gap takes it,
-- and between two icons it goes in there (a rest opens the gap). The same rule as F.INNER in a fight.
local function Aim(p, x, y, elapsed)
    -- on the plus it came by, till it first leaves it: nearest the button
    if not p.left then
        local dx, dy = x - p.px, y - p.py
        if dx * dx + dy * dy <= p.pr * p.pr then return end
        p.left = true
    end
    local r = Along(p.unit, x, y)
    if not r then
        p.target, p.between = nil, nil
        return
    end
    -- the places drawn: the icons, and the gap where there is one
    local slots = p.n + (p.gap and 1 or 0)
    local s, f
    if r >= slots then
        s, f = slots, 1
    else
        r = math.max(0, r)
        s = math.floor(r) + 1
        f = r - (s - 1)
    end
    -- the icon drawn at that place; none on the gap
    local icon = s
    if p.gap then
        if s == p.gap then icon = nil elseif s > p.gap then icon = s - 1 end
    end
    if not icon then
        p.target, p.between, p.rest = nil, nil, 0
        return
    end
    -- lit, it stays lit while the cursor stays near its middle
    if p.target == icon and math.abs(f - 0.5) < KEEP then return end
    p.target = nil
    -- A full flyout takes nothing in: the icon under the cursor is lit, to be replaced, wherever on it the cursor
    -- is. One with room: an icon is lit on its middle half.
    if p.full or math.abs(f - 0.5) < INNER then
        p.target, p.between, p.rest = icon, nil, 0
        -- A drop here takes this icon's place: none is looked for at the gap, and a gap further along than
        -- this icon closes. One nearer the button stays: closing it would move this icon out from under the
        -- cursor.
        if p.gap and p.gap > icon then p.gap = nil end
        return
    end
    -- before this icon, or after it, by the nearer side
    local at = f < 0.5 and icon or icon + 1
    if at == p.gap then
        p.between, p.rest = nil, 0
        return
    end
    if p.between ~= at then p.between, p.rest = at, 0 end
    p.rest = p.rest + (elapsed or 0)
    if p.rest >= REST then p.gap, p.between, p.rest = at, nil, 0 end
end

-- one frame of the icons parting round the gap, the gap's icon in it, and the icon to be replaced lit
local function Lay(p, elapsed)
    local unit = p.unit
    local step = math.min(1, (elapsed or 1) * SLIDE)
    local sliding = false
    for j, frame in ipairs(unit.entries) do
        -- an icon carried off this flyout is left out: off it, its place closed up (`skip`)
        if unit.flyout.entries[j] and j ~= p.skip then
            local r = (p.skip and j > p.skip) and j - 1 or j
            local want = F.Slot(Parted(r, not p.full and p.gap or nil))
            local now = frame.slide or F.Slot(j)
            if now ~= want then
                now = now + (want - now) * step
                if math.abs(want - now) < NEAR then now = want end
                frame.slide = now
                F.Put(unit, frame, now)
                if now ~= want then sliding = true end
            end
            if r == p.target then frame:LockHighlight() else frame:UnlockHighlight() end
        end
    end
    -- The strip is one icon longer while there is a gap: at once as one opens, and as long as it was again once
    -- the icons have closed up over one, so that none is drawn past the strip's end on its way back.
    local long = p.gap ~= nil
    if p.w and p.long ~= long and (long or not sliding) then
        p.long = long
        local more = long and Art.ICON + Art.NEXT or 0
        local menu = unit.menu
        if unit.way == "UP" or unit.way == "DOWN" then menu:SetHeight(p.h + more) else menu:SetWidth(p.w + more) end
    end
    -- No ghost for something added: the game shows none.
    Ghost():Hide()
end

-- the flyout as it was: every icon in its place, the strip its length, the gap and its icon gone
local function Unpart(p)
    local unit = p.unit
    for j, frame in ipairs(unit.entries) do
        frame.slide = nil
        frame:UnlockHighlight()
        if unit.flyout.entries[j] then F.Put(unit, frame, F.Slot(j)) end
    end
    if p.w then unit.menu:SetSize(p.w, p.h) end
    if ghost then ghost:Hide() end
    if catcher then catcher:Hide() end
    p.tab.badge:Show()
end

-- `keep`: the flyout stays open, for what the drop does next
function M.PreviewEnd(keep)
    local p = preview
    if not p then return end
    preview = nil
    if not InCombatLockdown() then
        Unpart(p)
        -- a flyout that was open before the preview stays open, as it was
        if not keep and not p.wasOpen then F.Shut(p.unit) end
    else
        if ghost then ghost:Hide() end
        if catcher then catcher:Hide() end
        F.Apply()
    end
    ns.Log(("preview: %s ended"):format(tostring(p.flyout.host)))
end
function M.Preview() return preview end
-- the faint icon: where something added would go, or where an icon lit for a trade would go
function M.Shade() return Ghost() end

-- A drop on the plus or on the open flyout: into the gap, or in the place of the icon lit.
function M.PreviewDrop()
    local p = preview
    if not p then return false end
    if InCombatLockdown() or not GetCursorInfo() then
        M.PreviewEnd()
        return true
    end
    local entry = ns.Drop.Carried()
    local flyout = p.flyout
    if p.target then
        local target = p.target
        M.PreviewEnd(true)
        -- an icon carried off this flyout: its old place goes first, as for anything carried in (M.Detach)
        if p.skip then M.Detach(flyout) end
        local unit = F.UnitOf(flyout)
        local frame = unit and unit.entries[target]
        ns.Log(("preview: %s: let go on icon %d, to take its place"):format(tostring(flyout.host), target))
        if frame then
            F.Dropped(frame, p.skip ~= nil)
        elseif entry then
            local made, why = F.Stack(p.button, entry)
            if made then ClearCursor() elseif why then ns.Warn(why) end
        end
        return true
    end
    if p.full or not entry then
        M.PreviewEnd()
        ns.Warn(p.full and F.TEXT.full or ns.Drop.TEXT.kind)
        return true
    end
    -- between two icons that have not parted yet: in there all the same; on the plus itself, with no place
    -- aimed at: first, nearest the button, where the plus is
    local gap, button = p.between or p.gap or 1, p.button
    M.PreviewEnd(true)
    if p.skip then M.Detach(flyout) end
    local why
    flyout, why = F.Stack(button, entry)
    if not flyout then
        F.Shut(not p.wasOpen and p.unit or nil)
        ns.Warn(why)
        return true
    end
    ClearCursor()
    -- it went in last: to the gap
    local at
    for i, other in ipairs(flyout.entries) do
        if F.Same(other, entry) then at = i end
    end
    if at and gap < at then F.Move(flyout, at, gap) end
    ns.Log(("preview: %s took it at place %d"):format(tostring(flyout.host), math.min(gap, at or gap)))
    -- left open, to see it there
    local unit = F.UnitOf(flyout)
    if unit then F.Show(unit.index) end
    return true
end

local function Catcher()
    if catcher then return catcher end
    catcher = CreateFrame("Frame", nil, UIParent)
    catcher:Hide()
    catcher:SetFrameStrata("TOOLTIP")
    catcher:SetFrameLevel(8000)
    catcher:EnableMouse(true)
    catcher:SetScript("OnReceiveDrag", function() M.PreviewDrop() end)
    catcher:SetScript("OnMouseUp", function() M.PreviewDrop() end)
    return catcher
end

-- one frame: the gap follows the cursor; the cursor away a while, or nothing carried, it ends
local function PreviewTick(elapsed)
    local p = preview
    if InCombatLockdown() or not GetCursorInfo() then return M.PreviewEnd() end
    local x, y = GetCursorPosition()
    -- near the strip (as near as aiming reaches) it lives on; a drop counts on the strip alone (the catcher)
    -- (or on the plus beside one of its icons: ns.Drop.OnNest)
    if catcher:IsMouseOver() or p.tab:IsMouseOver() or (x and Along(p.unit, x, y))
        or (ns.Drop and ns.Drop.OnNest and ns.Drop.OnNest()) then
        p.away = 0
    else
        p.away = p.away + elapsed
        if p.away > AWAY then return M.PreviewEnd() end
    end
    Aim(p, x, y, elapsed)
    Lay(p, elapsed)
end

-- the cursor came onto a plus, or onto an icon of the open flyout (M.EnterOpen): true where its flyout is shown so
function M.PreviewStart(tab)
    if preview or moving or landing or InCombatLockdown() then return false end
    local flyout, unit = F.At(tab.host)
    if not (flyout and unit and unit.host and not unit.radial and not flyout.auto) then return false end
    local entry = ns.Drop.Carried()
    if not entry then return false end
    -- an icon carried off this very flyout is not counted: it is off it, its place closed up already
    local skip
    if carried and carried.flyout == flyout then
        for i, other in ipairs(flyout.entries) do
            if other == carried.entry then skip = i end
        end
    end
    -- /ff lock: nothing from elsewhere is taken in; one of its own icons, carried off it, still is
    if not skip and F.Locked(flyout) then return false end
    local n = #flyout.entries - (skip and 1 or 0)
    local full = #F.Full(flyout) - (skip and 1 or 0) >= F.MAX
    -- open already (an icon carried off it, or opened by hand), it stays open when the preview ends: its
    -- icon carried off it lives only while that frame is shown
    local wasOpen = unit.menu:IsShown()
    F.Show(unit.index)
    local px, py = Centre(tab)
    if not px then px, py = GetCursorPosition() end
    local w, h = tab:GetSize()
    -- No gap at the start and no icon moved: a gap opens only where the cursor rests (Aim).
    local p = { unit = unit, flyout = flyout, button = tab.button, tab = tab, n = n, full = full,
        px = px, py = py, pr = math.max(w, h) / 2 * tab:GetEffectiveScale(), away = 0, skip = skip,
        wasOpen = wasOpen or nil }
    preview = p
    -- the strip's own length, to be one icon longer for as long as there is a gap (Lay)
    if not full then p.w, p.h = unit.menu:GetSize() end
    -- nothing faint shows for something added (Lay)
    p.ghost = Ghost()
    local catch = Catcher()
    p.catcher = catch
    -- The catcher covers the strip only: what is carried draws below and right of the cursor tip,
    -- so a margin past it would take drops meant for the neighboring bar buttons.
    catch:ClearAllPoints()
    catch:SetAllPoints(unit.menu)
    catch:Show()
    Lay(p)
    Driver():Show()
    ns.Log(("preview: %s open for %s, with no gap"):format(tostring(flyout.host), tostring(entry.kind)))
    return true
end

-- Carried onto an icon of an open flyout: the same preview as onto its plus.
function M.EnterOpen(frame)
    local unit = frame and frame.flyoutUnit
    if not (unit and unit.flyout and GetCursorInfo()) or preview or moving or landing then return false end
    local tab = ns.Drop and ns.Drop.Tab(unit.flyout.host)
    -- No icon moves at the start (M.PreviewStart), and the flyout stays open as it was.
    if not (tab and M.PreviewStart(tab)) then return false end
    preview.left, preview.wasOpen = true, true
    ns.Log(("preview: %s begun on an icon of the open flyout"):format(tostring(unit.flyout.host)))
    return true
end

-- In a fight: something carried over a flyout. The secure code shows the flyout at its plus and keeps the gap
-- (Core/Flyouts.lua, F.PEEK_BEAT); here what the preview above draws out of a fight is drawn. The icons' drawings
-- part round the gap, sliding as there, and the icon whose middle the cursor is on is lit, to be replaced. The
-- guarded buttons stay where they are: what is let go is placed by the secure code, by the same reading.
local fightDriver
-- The place along the strip a screen point is at, as Along above gives it: on the strip, or within a place past its
-- far end, where the secure code has a frame for what is let go (F.SHEET_LAY). None beside the strip.
local function FightAlong(unit, x, y)
    local menu, past = unit.menu, Art.ICON + Art.NEXT
    local left, right, top, bottom = menu:GetLeft(), menu:GetRight(), menu:GetTop(), menu:GetBottom()
    if not (left and right and top and bottom) then return nil end
    local s = menu:GetEffectiveScale()
    x, y = x / s, y / s
    local way = unit.way
    local l, r, t, b = left, right, top, bottom
    if way == "UP" then
        t = t + past
    elseif way == "DOWN" then
        b = b - past
    elseif way == "RIGHT" then
        r = r + past
    else
        l = l - past
    end
    if x < l or x > r or y < b or y > t then return nil end
    local along = y - bottom
    if way == "DOWN" then
        along = top - y
    elseif way == "RIGHT" then
        along = x - left
    elseif way == "LEFT" then
        along = right - x
    end
    return (along - Art.FIRST + Art.NEXT / 2) / (Art.ICON + Art.NEXT)
end
-- every icon's drawing back on its button, and lit by the mouse alone; the strip's drawing as long as the strip
local function FightStill(unit)
    F.Stretch(unit, 0)
    for _, frame in ipairs(unit.entries) do
        frame.nudge = nil
        F.Nudge(unit, frame, 0)
        if frame.fightLit ~= nil then
            frame.fightLit = nil
            frame:UnlockHighlight()
            local over = frame:GetHighlightTexture()
            if over then over:SetAlpha(1) end
        end
    end
    unit.fightDrawn = nil
end
-- how far along the strip of `unit` the cursor is, in places, by the screen (nil off it, or where the game keeps
-- the measure from addon code)
function M.FightAt(unit)
    local x, y = GetCursorPosition()
    local read, r = pcall(FightAlong, unit, x, y)
    return read and type(r) == "number" and r or nil
end
local function FightLay(unit, x, y, elapsed)
    local flyout = unit.flyout
    local gap, n = F.Gap(unit), #flyout.entries
    -- the icon whose middle the cursor is on (any part of it, of a flyout that takes no more): by the place along
    -- the strip as it is drawn, as the secure code reads it at a drop (F.WHERE). A measure the game keeps from
    -- addon code in a fight lights none.
    local target
    local read, r = pcall(FightAlong, unit, x, y)
    if read and type(r) == "number" and not F.Locked(flyout) then
        local slots = n + (gap and 1 or 0)
        local s, part
        if r >= slots then
            s, part = slots, 1
        else
            r = math.max(0, r)
            s = math.floor(r) + 1
            part = r - (s - 1)
        end
        local icon = s
        if gap then
            if s == gap then icon = nil elseif s > gap then icon = s - 1 end
        end
        if icon and (#F.Full(flyout) >= F.MAX or F.Lights(unit, icon, part, s)) then target = icon end
    end
    local step, whole, sliding = math.min(1, (elapsed or 1) * SLIDE), Art.ICON + Art.NEXT, false
    for j, frame in ipairs(unit.entries) do
        if flyout.entries[j] then
            local want = (gap and j >= gap) and whole or 0
            local now = frame.nudge or 0
            if now ~= want then
                now = now + (want - now) * step
                if math.abs(want - now) < NEAR then now = want end
                frame.nudge = now
                F.Nudge(unit, frame, now)
                if now ~= want then sliding = true end
            end
            local lit = j == target
            if frame.fightLit ~= lit then
                frame.fightLit = lit
                if lit then frame:LockHighlight() else frame:UnlockHighlight() end
                -- (not lit by the mouse being on the button itself, which may be drawn a place further out)
                local over = frame:GetHighlightTexture()
                if over then over:SetAlpha(lit and 1 or 0) end
            end
        end
    end
    -- The strip is drawn a place longer while there is a gap: at once as one opens, and as long as it was again once
    -- the icons have closed up over one, as out of a fight (Lay).
    if gap then F.Stretch(unit, whole) elseif not sliding then F.Stretch(unit, 0) end
    unit.fightDrawn = true
end
local function FightTick(_, elapsed)
    if not InCombatLockdown() or not GetCursorInfo() then return M.Fight(false) end
    -- (a click with it is kept from the flyouts in sight, a drag's letting go is not: Core/Flyouts.lua)
    F.ClickGuard()
    local x, y = GetCursorPosition()
    local drawn = {}
    for _, unit in ipairs(F.Showing()) do
        if unit.flyout and not unit.radial and not unit.flyout.auto then
            drawn[unit] = true
            FightLay(unit, x, y, elapsed)
        end
    end
    for _, unit in ipairs(F.Units()) do
        if unit.fightDrawn and not drawn[unit] then FightStill(unit) end
    end
end
M.FightTick = FightTick
-- on while something a flyout takes is carried in a fight (UI/Drop.lua tells of the cursor); off, all is as it was
function M.Fight(on)
    if on then
        if not fightDriver then
            fightDriver = CreateFrame("Frame", nil, UIParent)
            fightDriver:Hide()
            fightDriver:SetScript("OnUpdate", FightTick)
        end
        fightDriver:Show()
        return
    end
    if fightDriver then fightDriver:Hide() end
    for _, unit in ipairs(F.Units()) do
        if unit.fightDrawn then FightStill(unit) end
    end
    F.ClickGuard()
end
-- The gap closed for the flyout being changed or put away: the drawings are back on their buttons at once, with
-- no slide (the buttons themselves are about to stand where what was let go puts them).
F.Watch(function(what, unit, gap, atOnce)
    if what ~= "gap" or gap or not atOnce or not unit then return end
    F.Stretch(unit, 0)
    for _, frame in ipairs(unit.entries) do
        frame.nudge = nil
        F.Nudge(unit, frame, 0)
    end
end)

-- one frame: a move begun by the mouse follows it, and ends when it lets go
function M.Tick(elapsed)
    if preview then PreviewTick(elapsed) end
    if moving and not moving.driven then
        if IsMouseButtonDown("LeftButton") then
            local x, y = GetCursorPosition()
            M.At(x, y, elapsed)
        else
            M.Drop()
        end
    end
    if carried then
        -- the frame after the let-go: the game's own drop has been dealt with by then
        if carried.let then
            EndCarry()
        elseif not IsMouseButtonDown("LeftButton") then
            carried.let = true
        end
    end
    M.Step(elapsed)
end

-- A drag began on a flyout icon. Bars locked want the pick up key held, as
-- the game's bars do. `driven` is a move run by code: no mouse is read.
function M.Start(frame, driven)
    local unit, i = frame.flyoutUnit, frame.entryIndex
    local flyout = unit and unit.flyout
    if moving or not (flyout and flyout.entries[i]) then return false end
    -- A press with something carried is that being set down on the icon, though the mouse moved before the
    -- release: the icon is not lifted for it. Out of a fight the release sets it down (F.Dropped), in one the
    -- secure code has by now (Core/Flyouts.lua, LIFT).
    if not driven and GetCursorInfo() then return false end
    -- icons around their button have no line to slide along: they are arranged in the settings
    if unit.radial then return false end
    if not driven and F.BarsLocked() and not IsModifiedClick("PICKUPACTION") then return false end
    if InCombatLockdown() then
        ns.Warn(F.TEXT.fight)
        return false
    end
    if landing then Finish() end
    GameTooltip:Hide()
    if ns.Keys then ns.Keys.Leave() end
    local x, y = Centre(frame)
    if not x then x, y = GetCursorPosition() end
    moving = { unit = unit, flyout = flyout, from = i, at = i, driven = driven, x = x, y = y, grown = 0, rest = 0,
        dwell = 0, scale = unit.menu:GetEffectiveScale() / UIParent:GetEffectiveScale() }
    frame:SetAlpha(0)
    local held = Lift()
    held.icon:SetTexture(F.Icon(flyout.entries[i]))
    Art.Shape(held, F.Cut(unit.host))
    held:SetAlpha(1)
    Hold(moving, x, y, 1)
    held:Show()
    Driver():Show()
    local cx, cy = GetCursorPosition()
    ns.Log(("move: %s place %d lifted; icon at %s; %s"):format(tostring(flyout.host), i,
        x and ("%.0f,%.0f"):format(x / unit.menu:GetEffectiveScale(), y / unit.menu:GetEffectiveScale()) or "?",
        Against(unit, cx, cy)))
    return true
end

-- the mouse let go of a drag
function M.Released()
    if moving and not moving.driven then M.Drop() end
    if carried then carried.let = true end
end

-- a flyout shut under a move ends it where it stands
F.Watch(function(what, unit)
    if what ~= "shut" then return end
    if preview and preview.unit == unit then M.PreviewEnd(true) end
    if moving and moving.unit == unit then M.Cancel() end
    if landing and landing.unit == unit then Finish() end
end)

-- nothing in a flyout changes in a fight: this is the last moment to set it back
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function()
    M.Cancel()
    M.PreviewEnd()
end)
