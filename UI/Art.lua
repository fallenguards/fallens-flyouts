local _, ns = ...
-- luacheck: read globals C_Texture SpellFlyout unpack CreateFrame issecretvalue UnitClass RAID_CLASS_COLORS

-- The game's own flyout art: names, sizes and turns.
local A = {}
ns.Art = A

-- The game's own flyout, number for number: 30 icons on a 45 button,
-- 9 before the first, 4 between, 8 past the last, a strip 47 wide.
A.BUTTON, A.ICON, A.OVERLAP = 45, 30, 4
A.FIRST, A.NEXT, A.PAD, A.STRIP = 9, 4, 8, 47
-- its small button: mask, frame art, highlight, glow, key text, sweep.
-- The frame art is a ring with its shadow beside it: 35 draws a 31.6 ring.
A.MASK, A.FRAME, A.OVER_W, A.OVER_H, A.GLOW = 45, 35, 31.6, 30.9, 4
A.KEY_X, A.KEY_Y = -3, -4
-- the box a key's words stand in on the game's own bar buttons: the button's width less this, and this high
A.KEY_IN, A.KEY_H = 8, 10
-- a bar button's own mouseover ring
A.RING_W, A.RING_H = 46, 45
A.SWEEP = { 1.7, -1.7, -1, 1 }
A.SHADE = 0.64
-- one slot's length: the drop target shows it
A.POP = A.FIRST + A.ICON + A.PAD
local TINT = 0.7

A.NAMES = {
    arrow = "UI-HUD-ActionBar-Flyout",
    arrowDown = "UI-HUD-ActionBar-Flyout-Down",
    arrowOver = "UI-HUD-ActionBar-Flyout-Mouseover",
    glow = "UI-HUD-ActionBar-IconFrame-FlyoutBorderShadow",
    first = "UI-HUD-ActionBar-IconFrame-FlyoutBottom",
    last = "UI-HUD-ActionBar-IconFrame-FlyoutButton",
    upright = "!UI-HUD-ActionBar-IconFrame-FlyoutMid",
    level = "_UI-HUD-ActionBar-IconFrame-FlyoutMidLeft",
    -- a button off the bars wears the row frame, as the game's flyout does
    frame = "UI-HUD-ActionBar-IconFrame-AddRow",
    frameDown = "UI-HUD-ActionBar-IconFrame-AddRow-Down",
    frameOver = "UI-HUD-ActionBar-IconFrame-Mouseover",
    mask = "UI-HUD-ActionBar-IconFrame-Mask",
    -- the game's plain disc: tinted, it is a round plate
    disc = "common-mask-circle",
    back = "UI-HUD-ActionBar-IconFrame-Background",
}
local NAMES = A.NAMES

-- quarter turns of strip and arrow, per direction
A.TURN = {
    UP = { ends = 0, mid = 0, arrow = 0 },
    DOWN = { ends = 180, mid = 180, arrow = 180 },
    LEFT = { ends = 270, mid = 180, arrow = 270 },
    RIGHT = { ends = 90, mid = 0, arrow = 90 },
}
-- corners after each turn: UL, LL, UR, LR
A.CUT = {
    [0] = { 0, 0, 0, 1, 1, 0, 1, 1 },
    [90] = { 0, 1, 1, 1, 0, 0, 1, 0 },
    [180] = { 1, 1, 1, 0, 0, 1, 0, 0 },
    [270] = { 1, 0, 0, 0, 1, 1, 0, 1 },
}
-- where a flyout grows from its button
A.SIDES = {
    UP = { point = "BOTTOM", to = "TOP", x = 0, y = 1 },
    DOWN = { point = "TOP", to = "BOTTOM", x = 0, y = -1 },
    LEFT = { point = "RIGHT", to = "LEFT", x = -1, y = 0 },
    RIGHT = { point = "LEFT", to = "RIGHT", x = 1, y = 0 },
}
local PLUS_ART = { "Garr_Building-AddFollowerPlus", "communities-icon-addgroupplus" }
local PLUS_FILE = "Interface\\Buttons\\UI-PlusButton-Up"
local plusArt

function A.Known(atlas)
    return C_Texture ~= nil and C_Texture.GetAtlasInfo ~= nil and C_Texture.GetAtlasInfo(atlas) ~= nil
end

-- The game's disc on a texture; a client with no such art has the round file its portraits are cut by, as white.
A.DISC_FILE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
function A.Round(texture)
    if A.Known(NAMES.disc) then texture:SetAtlas(NAMES.disc) else texture:SetTexture(A.DISC_FILE) end
end

-- The game's green border of an equipped item on a bar button (ActionButtonTemplate.xml, "Border"; ActionButton.lua,
-- Update, shows it in this green while its slot holds one that is worn). On a small button it is sized as the game
-- sizes a small button's (SmallActionButtonMixin); a client without that art has the file of its own template, 62 on
-- a 36 button, centered and added on.
A.WORN, A.WORN_FILE, A.WORN_COLOR = "UI-HUD-ActionBar-IconFrame-Border", "Interface\\Buttons\\UI-ActionButton-Border",
    { 0, 1, 0, 0.5 }
-- What an icon's drawing hangs on: a piece of its own where it has one, which the addon's code may move in a fight
-- when it may not move the guarded button (F.Nudge); else the frame itself.
function A.Base(owner) return owner.spot or owner end
-- that border's own art, at its place
function A.WornArt(worn, base)
    worn:ClearAllPoints()
    if A.Known(A.WORN) then
        worn:SetAtlas(A.WORN)
        worn:SetPoint("TOPLEFT", base, "TOPLEFT")
        worn:SetSize(A.OVER_W, A.OVER_H)
    else
        worn:SetTexture(A.WORN_FILE)
        worn:SetBlendMode("ADD")
        worn:SetPoint("CENTER", base, "CENTER")
        worn:SetSize(A.ICON * 62 / 36, A.ICON * 62 / 36)
    end
    worn:SetVertexColor(unpack(A.WORN_COLOR))
end
function A.Worn(frame)
    local worn = frame:CreateTexture(nil, "OVERLAY")
    A.WornArt(worn, A.Base(frame))
    worn:Hide()
    return worn
end

-- art in quarter turns; no size means its own
function A.Set(texture, atlas, degrees, w, h)
    texture:SetAtlas(atlas, w == nil)
    if w == nil then
        local info = C_Texture.GetAtlasInfo(atlas)
        if info and info.width and info.height then w, h = info.width, info.height else w, h = texture:GetSize() end
    end
    -- set outright: a texture keeps its last cut, turns would add up
    texture:SetTexCoord(unpack(A.CUT[degrees]))
    if degrees == 90 or degrees == 270 then w, h = h, w end
    texture:SetSize(w, h)
end

-- the strip, read off the game's flyout when present
function A.Strip(frame)
    local live = SpellFlyout and SpellFlyout.Background
    local function Piece(key, atlas)
        local source = live and live[key]
        local piece = frame:CreateTexture(nil, "BACKGROUND")
        -- its own art's name (never a field called atlas: the test client keeps the shown one there)
        piece.art = source and source.GetAtlas and source:GetAtlas() or atlas
        piece:SetVertexColor(TINT, TINT, TINT)
        return piece
    end
    local strip = {
        first = Piece("Start", NAMES.first),
        last = Piece("End", NAMES.last),
        upright = Piece("VerticalMiddle", NAMES.upright),
        level = Piece("HorizontalMiddle", NAMES.level),
    }
    strip.upright:SetVertTile(true)
    strip.level:SetHorizTile(true)
    return strip
end

local OPPOSITE = { UP = "DOWN", DOWN = "UP", LEFT = "RIGHT", RIGHT = "LEFT" }

-- `capped`: the strip does not open onto its button (it lies along the button's side), so its near
-- end is closed like its far end: the end art, turned about.
function A.LayStrip(strip, frame, way, capped)
    local side, turn = A.SIDES[way], A.TURN[way]
    local upright = side.x == 0
    local mid = upright and strip.upright or strip.level
    strip.upright:SetShown(upright)
    strip.level:SetShown(not upright)
    strip.first:ClearAllPoints()
    strip.last:ClearAllPoints()
    mid:ClearAllPoints()
    if capped then
        A.Set(strip.first, strip.last.art, A.TURN[OPPOSITE[way]].ends)
    else
        A.Set(strip.first, strip.first.art, turn.ends)
    end
    strip.capped = capped == true
    A.Set(strip.last, strip.last.art, turn.ends)
    strip.first:Show()
    strip.last:Show()
    A.Set(mid, mid.art, turn.mid)
    strip.first:SetPoint(side.point, frame, side.point)
    strip.last:SetPoint(side.to, frame, side.to)
    mid:SetPoint(side.point, strip.first, side.to)
    mid:SetPoint(side.to, strip.last, side.point)
    for _, piece in ipairs({ strip.first, strip.last, mid }) do
        if upright then piece:SetWidth(A.STRIP) else piece:SetHeight(A.STRIP) end
    end
end

-- A laid strip's far end drawn that much further out (0: at the frame's own end): the drawing alone is longer.
function A.Stretch(strip, frame, way, by)
    local side = A.SIDES[way]
    strip.last:ClearAllPoints()
    strip.last:SetPoint(side.to, frame, side.to, side.x * by, side.y * by)
end

-- A round plate with a rim, behind icons that stand around a button: two of the game's discs, the
-- rim's a little the larger. Each look's rim and fill are a color and how opaque; `w` is the rim's width, `shade`
-- how dark the band inside the rim is. "forever" has the colors of the game's own gamepad bar plate, "flyout" those
-- of the game's flyout strip (its border's gray as the strip is tinted, black behind it), "class" the player's
-- class color on its rim, "custom" the player's own (A.SetCustom).
A.RIM_W = 2
A.PLATES = {
    forever = { rim = { 0.62, 0.6, 0.55, 1 }, fill = { 0.09, 0.07, 0.06, 1 }, w = A.RIM_W },
    classic = { rim = { 1, 0.82, 0, 1 }, fill = { 0.03, 0.03, 0.03, 1 }, w = A.RIM_W },
    flyout = { rim = { 0.34, 0.34, 0.33, 1 }, fill = { 0, 0, 0, 0.45 }, w = 1.5, shade = 0.35 },
    dark = { rim = { 0.34, 0.34, 0.33, 1 }, fill = { 0.03, 0.03, 0.03, 1 }, w = 1.5 },
    class = { rim = { 1, 1, 1, 1 }, fill = { 0.03, 0.03, 0.03, 1 }, w = A.RIM_W },
    custom = { rim = { 0.62, 0.6, 0.55, 1 }, fill = { 0.09, 0.07, 0.06, 1 }, w = A.RIM_W },
}
local PLATE = A.PLATES.forever.fill
function A.Plate(look)
    local plate = A.PLATES[look] or A.PLATES.forever
    if look == "class" and not plate.read then
        local _, class = UnitClass("player")
        local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if color then plate.rim[1], plate.rim[2], plate.rim[3], plate.read = color.r, color.g, color.b, true end
    end
    return plate
end
-- the custom look's fill or rim (`part`)
function A.SetCustom(part, r, g, b, alpha)
    local color = A.PLATES.custom[part]
    color[1], color[2], color[3], color[4] = r, g, b, alpha
end
-- a white line with soft edges, half its height: turned, it has no steps
A.LINE_FILE = "Interface\\AddOns\\FallensFlyouts\\media\\line"
-- The dark band inside such a rim: one soft ring (media/ringshade.tga: clear in the middle, opaque at its edge, which
-- stands SHADE_EDGE of the way out to the picture's side). Pieces of a band would darken where they overlap.
A.SHADE_FILE = "Interface\\AddOns\\FallensFlyouts\\media\\ringshade"
local SHADE_EDGE = 62 / 64
-- THE LOOKS OF A RING (F.Ring): each a plate behind the icons, in the colors of a part of the game's own UI.
-- "forever": the plate above. "classic": a darker plate with the gold rim of the classic UI's frames (its icons wear
-- the classic bar's own frame, A.EntryLook). "gamepad": the game's own gamepad wheel, the art of its radial menu at the
-- size that puts its places where the icons stand (the game's wheel has its icons 150 from its middle at the art's own
-- size, as Regular UI Gamepad lays it), and its lit place behind the icon the mouse is on (A.LitSpot); where the client
-- has no such art, a dark disc and a gold spot.
A.WHEEL, A.WHEEL_LIT, A.WHEEL_REACH = "gamepad-radial-menu-wheelbg", "gamepad-radial-menu-selected", 150
local WHEEL_DARK, LIT_GOLD, LIT_ALPHA, LIT_SIZE = 0.75, { 1, 0.82, 0 }, 0.35, 1.8
-- A gamepad-look ring has one section per icon, each icon in the middle of its own. The game's wheel art has eight
-- drawn in and there is no other, so this wheel is drawn as the game's is made: dark plate seen through, gray rim
-- and spokes with a dark core line, one spoke between each two icons, the rim in short pieces. The pointed-at
-- section is lit gold. The gamepad bars' own dials keep the game's wheel of eight (the pad's eight ways).
local WHEEL_LINE, WHEEL_CORE = { 0.43, 0.41, 0.38 }, { 0.12, 0.11, 0.1 }
local WHEEL_BAND, WHEEL_MID, WHEEL_PIECES = 3, 1, 72
function A.Disc(owner)
    local disc = {
        owner = owner,
        lines = {},
        rim = owner:CreateTexture(nil, "BACKGROUND", nil, -8),
        fill = owner:CreateTexture(nil, "BACKGROUND", nil, -7),
        wheel = owner:CreateTexture(nil, "BACKGROUND", nil, -6),
        lit = owner:CreateTexture(nil, "BACKGROUND", nil, -5),
        shade = owner:CreateTexture(nil, "BACKGROUND", nil, -6),
    }
    A.Round(disc.rim)
    A.Round(disc.fill)
    disc.rim:Hide()
    disc.fill:Hide()
    disc.wheel:Hide()
    disc.lit:Hide()
    disc.shade:Hide()
    return disc
end
-- one line of a drawn wheel: its band and the dark line down its middle
local function Line(disc, n)
    local line = disc.lines[n]
    if not line then
        line = { band = disc.owner:CreateTexture(nil, "BACKGROUND", nil, -6),
            core = disc.owner:CreateTexture(nil, "BACKGROUND", nil, -5) }
        disc.lines[n] = line
    end
    return line
end
-- Line n `along` long, its middle `out` from the middle of `frame` at `angle` (clockwise from the top), along the
-- radius (`radial`, a spoke) or across it (a piece of the rim)
local function LayLine(disc, n, frame, angle, out, along, radial)
    local line = Line(disc, n)
    local x, y = out * math.sin(angle), out * math.cos(angle)
    for piece, wide in pairs({ [line.band] = WHEEL_BAND, [line.core] = WHEEL_MID }) do
        piece:ClearAllPoints()
        piece:SetPoint("CENTER", frame, "CENTER", x, y)
        if radial then piece:SetSize(wide, along) else piece:SetSize(along, wide) end
        piece:SetRotation(-angle)
        piece:SetVertexColor(1, 1, 1)
        piece.base = nil
        piece:SetAlpha(disc.fade or 1)
        piece:Show()
    end
    line.band:SetColorTexture(WHEEL_LINE[1], WHEEL_LINE[2], WHEEL_LINE[3], 1)
    line.core:SetColorTexture(WHEEL_CORE[1], WHEEL_CORE[2], WHEEL_CORE[3], 1)
    line.angle, line.spoke = angle, radial
end
-- the wheel of `count` sections, `radius` out, its spokes from `hub` (the button's icon at its middle) to the rim
local function LayWheel(disc, frame, radius, count, hub)
    local n, turn = 0, 2 * math.pi
    for k = 1, WHEEL_PIECES do
        n = n + 1
        local angle = turn * (k - 0.5) / WHEEL_PIECES
        local out = radius - WHEEL_BAND / 2
        LayLine(disc, n, frame, angle, out, 2 * out * math.sin(math.pi / WHEEL_PIECES) + 1, false)
    end
    if count > 1 then
        local from, to = (hub or 0) + 2, radius - WHEEL_BAND
        for i = 1, count do
            n = n + 1
            local angle = turn * (i - 1) / count + math.pi / count
            LayLine(disc, n, frame, angle, (from + to) / 2, math.max(0, to - from), true)
        end
    end
    for k = n + 1, #disc.lines do
        disc.lines[k].band:Hide()
        disc.lines[k].core:Hide()
    end
    disc.segments = count
end
-- one soft piece `along` long and `wide` across, its middle `out` from the middle of `frame` at `angle`
local function Soft(disc, piece, frame, angle, out, along, wide, color, alpha)
    piece:SetTexture(A.LINE_FILE)
    piece:SetVertexColor(color[1], color[2], color[3])
    piece:ClearAllPoints()
    piece:SetPoint("CENTER", frame, "CENTER", out * math.sin(angle), out * math.cos(angle))
    piece:SetSize(along, wide * 2)
    piece:SetRotation(-angle)
    piece.base = alpha
    piece:SetAlpha(alpha * (disc.fade or 1))
    piece:Show()
end
-- A plate's rim as a line round it, for a fill that is seen through (a disc under it would show): short pieces
-- (each line's core), and inside them the look's dark band (one soft ring under the rim)
local function LayRim(disc, frame, radius, plate)
    local turn, wide = 2 * math.pi, plate.w
    local along = 2 * radius * math.sin(math.pi / WHEEL_PIECES) + 1
    for k = 1, WHEEL_PIECES do
        local line = Line(disc, k)
        local angle = turn * (k - 0.5) / WHEEL_PIECES
        Soft(disc, line.core, frame, angle, radius - wide / 2, along, wide, plate.rim, plate.rim[4])
        line.band:Hide()
        line.angle, line.spoke = nil, nil
    end
    local shade = disc.shade
    if plate.shade then
        -- (its edge at the rim's inner side)
        local size = 2 * (radius - wide) / SHADE_EDGE
        shade:SetTexture(A.SHADE_FILE)
        shade:SetVertexColor(0, 0, 0)
        shade:ClearAllPoints()
        shade:SetPoint("CENTER", frame, "CENTER")
        shade:SetSize(size, size)
        shade.base = plate.shade
        shade:SetAlpha(plate.shade * (disc.fade or 1))
        shade:Show()
    else
        shade:Hide()
    end
    for k = WHEEL_PIECES + 1, #disc.lines do
        disc.lines[k].band:Hide()
        disc.lines[k].core:Hide()
    end
end
-- The plate that far out from the frame's middle, in its look (F.Ring; "forever" if none is said); no radius: none.
-- `reach`: how far from the middle the icons stand, which the gamepad wheel is sized by. `count`: for a ring of that
-- many icons in a circle, a gamepad wheel of as many sections; `hub`: how far out the icon at its middle reaches.
function A.LayDisc(disc, frame, radius, look, reach, count, hub)
    look = look or "forever"
    local asked = disc.asked or {}
    asked.frame, asked.radius, asked.look, asked.reach, asked.count, asked.hub = frame, radius, look, reach, count, hub
    disc.asked = asked
    disc.look = radius ~= nil and look or nil
    local drawn = look == "gamepad" and radius ~= nil and count ~= nil and count > 0
    local wheel = look == "gamepad" and radius ~= nil and not drawn and A.Known(A.WHEEL)
    local round = radius ~= nil and not wheel
    local plate = A.Plate(look)
    -- (a fill seen through: its rim a line of its own)
    local lined = round and look ~= "gamepad" and plate.fill[4] < 1
    disc.segments = nil
    if drawn then
        LayWheel(disc, frame, radius, count, hub)
    elseif lined and not disc.bare then
        LayRim(disc, frame, radius, plate)
    else
        for _, line in ipairs(disc.lines) do
            line.band:Hide()
            line.core:Hide()
        end
    end
    -- (`bare`: a plate with no border, its fill alone)
    if not lined or disc.bare then disc.shade:Hide() end
    disc.lined = lined or nil
    disc.rim:SetShown(round and look ~= "gamepad" and not lined and not disc.bare)
    -- (a drawn wheel's plate: inside its rim)
    if drawn then radius = radius - WHEEL_BAND + A.RIM_W end
    disc.fill:SetShown(round)
    disc.wheel:SetShown(wheel and true or false)
    disc.lit:Hide()
    disc.radius = (round or wheel) and radius or nil
    disc.scale = nil
    if wheel then
        local info = C_Texture.GetAtlasInfo(A.WHEEL)
        local scale = (reach or radius) / A.WHEEL_REACH
        local w, h = info and info.width, info and info.height
        disc.wheel:SetAtlas(A.WHEEL)
        disc.wheel:ClearAllPoints()
        disc.wheel:SetPoint("CENTER", frame, "CENTER")
        if w and h and w > 0 and h > 0 then
            disc.wheel:SetSize(w * scale, h * scale)
        else
            disc.wheel:SetSize(2 * radius, 2 * radius)
        end
        disc.scale = scale
        return
    end
    if not round then return end
    local rim, fill, inset = plate.rim, plate.fill, plate.w
    -- (the gamepad look with no wheel art: the dark disc alone, as the game's own wheel has no rim)
    if look == "gamepad" then fill, inset = PLATE, A.RIM_W end
    -- (under a rim that is a line, the fill reaches the line's middle)
    if lined then inset = plate.w / 2 end
    disc.rim:SetVertexColor(rim[1], rim[2], rim[3])
    disc.fill:SetVertexColor(fill[1], fill[2], fill[3])
    disc.rimBase = rim[4]
    disc.fillBase = look == "gamepad" and WHEEL_DARK or fill[4]
    disc.rim:SetAlpha(disc.rimBase * (disc.fade or 1))
    disc.fill:SetAlpha(disc.fillBase * (disc.fade or 1))
    for piece, r in pairs({ [disc.rim] = radius, [disc.fill] = radius - inset }) do
        piece:ClearAllPoints()
        piece:SetPoint("CENTER", frame, "CENTER")
        piece:SetSize(2 * r, 2 * r)
    end
end
-- a laid plate drawn again as it was asked for, its look's colors having changed
function A.Relook(disc)
    local asked = disc.asked
    if not asked then return end
    A.LayDisc(disc, asked.frame, asked.radius, asked.look, asked.reach, asked.count, asked.hub)
end
-- The gamepad look's lit place behind `icon` (the icon the mouse is on), or put away: the game's own art at the wheel's
-- scale, else a gold spot
function A.LitSpot(disc, icon, on)
    if not (disc and disc.lit) then return end
    if disc.segments then return A.LitSection(disc, on and icon or nil) end
    if not (on and icon and disc.look == "gamepad") then return disc.lit:Hide() end
    local lit = disc.lit
    lit:ClearAllPoints()
    lit:SetPoint("CENTER", icon, "CENTER")
    local info = A.Known(A.WHEEL_LIT) and C_Texture.GetAtlasInfo(A.WHEEL_LIT)
    if info and disc.scale then
        lit:SetAtlas(A.WHEEL_LIT)
        lit:SetVertexColor(1, 1, 1)
        lit:SetAlpha(1)
        if info.width and info.height and info.width > 0 then
            lit:SetSize(info.width * disc.scale, info.height * disc.scale)
        else
            lit:SetSize(A.ICON * LIT_SIZE, A.ICON * LIT_SIZE)
        end
    else
        A.Round(lit)
        lit:SetVertexColor(LIT_GOLD[1], LIT_GOLD[2], LIT_GOLD[3])
        lit:SetAlpha(LIT_ALPHA)
        lit:SetSize(A.ICON * LIT_SIZE, A.ICON * LIT_SIZE)
    end
    lit:Show()
end
-- A drawn wheel's section of `icon` lit gold, its two spokes and its piece of the rim; none: every line gray again. The
-- section is the one whose middle is nearest the way the icon stands from the wheel's middle.
function A.LitSection(disc, icon)
    local count, at = disc.segments, nil
    if icon and count then
        local _, _, _, x, y = icon:GetPoint()
        if type(x) == "number" and type(y) == "number" and (x ~= 0 or y ~= 0) then
            local way = (math.atan2 or math.atan)(x, y)
            if way < 0 then way = way + 2 * math.pi end
            at = 2 * math.pi * (math.floor(way * count / (2 * math.pi) + 0.5) % count) / count
        end
    end
    local half = count and math.pi / count or 0
    for _, line in ipairs(disc.lines) do
        local lit = false
        if at and line.angle and line.band:IsShown() then
            local off = math.abs((line.angle - at + math.pi) % (2 * math.pi) - math.pi)
            lit = off <= half + 1e-6
        end
        local color = lit and LIT_GOLD or WHEEL_LINE
        line.band:SetColorTexture(color[1], color[2], color[3], 1)
    end
    disc.litAt = at
end
-- An icon of a flyout in the classic bar's own frame (the classic look of a ring), or in the game's small flyout
-- button's as all others: its frame, pressed and lit art, the classic ones the size the classic bar gives its 36 button
local CLASSIC = { normal = "Interface\\Buttons\\UI-Quickslot2", pushed = "Interface\\Buttons\\UI-Quickslot-Depress",
    lit = "Interface\\Buttons\\ButtonHilight-Square" }
local CLASSIC_FRAME = 66 / 36
function A.EntryLook(entry, classic)
    classic = classic == true
    if entry.classicLook == classic then return end
    entry.classicLook = classic
    local base = A.Base(entry)
    if classic then
        entry:SetNormalTexture(CLASSIC.normal)
        entry:SetPushedTexture(CLASSIC.pushed)
        entry:SetHighlightTexture(CLASSIC.lit, "ADD")
        local size = A.ICON * CLASSIC_FRAME
        for _, art in ipairs({ entry:GetNormalTexture(), entry:GetPushedTexture() }) do
            art:ClearAllPoints()
            art:SetPoint("CENTER", base, "CENTER")
            art:SetSize(size, size)
        end
        local lit = entry:GetHighlightTexture()
        lit:ClearAllPoints()
        lit:SetAllPoints(base)
        return
    end
    entry:SetNormalAtlas(NAMES.frame)
    entry:SetPushedAtlas(NAMES.frameDown)
    entry:SetHighlightAtlas(NAMES.frameOver)
    for _, art in ipairs({ entry:GetNormalTexture(), entry:GetPushedTexture() }) do
        art:ClearAllPoints()
        art:SetPoint("TOPLEFT", base, "TOPLEFT")
        art:SetSize(A.FRAME, A.FRAME)
    end
    local over = entry:GetHighlightTexture()
    over:ClearAllPoints()
    over:SetPoint("TOPLEFT", base, "TOPLEFT")
    over:SetSize(A.OVER_W, A.OVER_H)
end
-- A mark for a button whose flyout opens around it: four small gold dots in a cross, as the pad's
-- buttons lie. It points no way, where the bar arrow would seem to name a D-pad button.
local DOT, DOT_RIM, DOT_OUT, DOT_IN = 6, 1, 6, 10
local GOLD, DARK = { 1, 0.82, 0.25 }, { 0.08, 0.05, 0.02 }
local DOT_WAYS = { { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }
function A.Dots(owner)
    local dots = { pieces = {} }
    for i = 1, #DOT_WAYS do
        local rim, dot = owner:CreateTexture(nil, "OVERLAY", nil, 5), owner:CreateTexture(nil, "OVERLAY", nil, 6)
        A.Round(rim)
        A.Round(dot)
        rim:SetVertexColor(DARK[1], DARK[2], DARK[3])
        dot:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
        rim:SetSize(DOT + 2 * DOT_RIM, DOT + 2 * DOT_RIM)
        dot:SetSize(DOT, DOT)
        rim:Hide()
        dot:Hide()
        dots.pieces[i] = { rim = rim, dot = dot }
    end
    return dots
end
-- Where on its button the mark may stand: each spot by the game's anchor name, with which way it lies from the
-- middle (set in from each edge it is at). Top right as shipped.
A.MARK_ORDER = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }
A.MARK_WAYS = { TOPLEFT = { -1, 1 }, TOP = { 0, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { -1, 0 }, CENTER = { 0, 0 },
    RIGHT = { 1, 0 }, BOTTOMLEFT = { -1, -1 }, BOTTOM = { 0, -1 }, BOTTOMRIGHT = { 1, -1 } }
-- At `spot` of that button (top right as shipped), or put away. `grown`: how much larger the button is now than
-- when its marks were last laid (the game grows a group of gamepad mode while it is picked).
function A.LayDots(dots, host, on, grown, spot)
    grown = grown or 1
    if not A.MARK_WAYS[spot] then spot = "TOPRIGHT" end
    local way = A.MARK_WAYS[spot]
    dots.shown = on == true
    dots.spot = dots.shown and spot or nil
    for i, piece in ipairs(dots.pieces) do
        piece.rim:SetShown(dots.shown)
        piece.dot:SetShown(dots.shown)
        if dots.shown then
            local x = -way[1] * DOT_IN + DOT_WAYS[i][1] * DOT_OUT
            local y = -way[2] * DOT_IN + DOT_WAYS[i][2] * DOT_OUT
            piece.rim:SetSize((DOT + 2 * DOT_RIM) * grown, (DOT + 2 * DOT_RIM) * grown)
            piece.dot:SetSize(DOT * grown, DOT * grown)
            for _, texture in ipairs({ piece.rim, piece.dot }) do
                texture:ClearAllPoints()
                texture:SetPoint("CENTER", host, spot, x * grown, y * grown)
            end
        end
    end
end
-- the mark faded as a whole, 0 to 1
function A.FadeDots(dots, alpha)
    for _, piece in ipairs(dots.pieces) do
        piece.rim:SetAlpha(alpha)
        piece.dot:SetAlpha(alpha)
    end
end

-- one of a flyout's icons as a picture alone: the icon in the game's small button frame
function A.Token(owner)
    local token = CreateFrame("Frame", nil, owner)
    token:SetSize(A.ICON, A.ICON)
    token.icon = token:CreateTexture(nil, "ARTWORK")
    token.icon:SetAllPoints()
    A.Dress(token, token.icon)
    token.frame = token:CreateTexture(nil, "OVERLAY")
    token.frame:SetAtlas(NAMES.frame)
    token.frame:SetSize(A.FRAME, A.FRAME)
    token.frame:SetPoint("TOPLEFT")
    return token
end

-- no strip at all: a flyout whose icons stand around their button
function A.HideStrip(strip)
    for _, piece in ipairs({ strip.first, strip.last, strip.upright, strip.level }) do piece:Hide() end
end

-- the background behind a flyout's icons, the strip and the plate, this opaque
function A.Fade(strip, disc, alpha)
    disc.fade = alpha
    for _, piece in ipairs({ strip.first, strip.last, strip.upright, strip.level, disc.wheel }) do
        piece:SetAlpha(alpha)
    end
    disc.rim:SetAlpha(alpha * (disc.rimBase or 1))
    disc.fill:SetAlpha(alpha * (disc.fillBase or 1))
    for _, line in ipairs(disc.lines or {}) do
        line.band:SetAlpha(alpha * (line.band.base or 1))
        line.core:SetAlpha(alpha * (line.core.base or 1))
    end
    disc.shade:SetAlpha(alpha * (disc.shade.base or 1))
end

-- an icon cut to the game's bar button shape
function A.Dress(owner, icon)
    local mask = owner:CreateMaskTexture()
    mask:SetAtlas(NAMES.mask)
    mask:SetSize(A.MASK, A.MASK)
    mask:SetPoint("CENTER", icon)
    icon:AddMaskTexture(mask)
    owner.gameMask = mask
end

-- An icon cut as a skin cuts its bar button (F.Cut): the skin's mask in place of the game's frame, on a dark
-- edge. No file: the game's frame again. Sizes are the icon's own; low and high its picture's crop.
local SHAPE_EDGE, SHAPE_LIT, SHAPE_DOWN = 3, 0.25, 0.4
local MASK_WRAP = "CLAMPTOBLACKADDITIVE"
local function ShapeArt(entry)
    if entry.gameArt then return entry.gameArt end
    return { entry:GetNormalTexture() }, entry:GetHighlightTexture(), entry:GetPushedTexture()
end
function A.Shape(entry, file, cut, wide, low, high)
    local was = entry.shape
    if was == file and (not file or (entry.shapeCut == cut and entry.shapeWide == wide and entry.shapeLow == low
        and entry.shapeHigh == high)) then return end
    entry.shape, entry.shapeCut, entry.shapeWide, entry.shapeLow, entry.shapeHigh = file, cut, wide, low, high
    local icon, back, cool = entry.icon, entry.back, entry.cooldown
    local game, lit, down = ShapeArt(entry)
    local base = A.Base(entry)
    if not entry.shapeOuter then
        if not file then return end
        entry.shapeOuter, entry.shapeInner = entry:CreateMaskTexture(), entry:CreateMaskTexture()
        entry.shapeOuter:SetPoint("CENTER", base)
        entry.shapeInner:SetPoint("CENTER", base)
    end
    local outer, inner = entry.shapeOuter, entry.shapeInner
    if not file then
        icon:RemoveMaskTexture(inner)
        icon:AddMaskTexture(entry.gameMask)
        icon:ClearAllPoints()
        icon:SetAllPoints(base)
        icon:SetTexCoord(0, 1, 0, 1)
        for _, art in ipairs(game) do art:SetAlpha(1) end
        if back then
            back:RemoveMaskTexture(outer)
            back:SetAtlas(NAMES.back)
            back:ClearAllPoints()
            back:SetAllPoints(base)
        end
        if down then
            lit:RemoveMaskTexture(outer)
            down:RemoveMaskTexture(outer)
            -- its frame, pressed and lit art set afresh
            local classic = entry.classicLook
            entry.classicLook = nil
            A.EntryLook(entry, classic)
        end
        if cool then
            cool:SetSwipeTexture("")
            A.SweepSpot(cool, icon)
        end
        return
    end
    outer:SetTexture(file, MASK_WRAP, MASK_WRAP)
    inner:SetTexture(file, MASK_WRAP, MASK_WRAP)
    outer:SetSize(cut, cut)
    inner:SetSize(cut - SHAPE_EDGE, cut - SHAPE_EDGE)
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", base)
    icon:SetSize(wide, wide)
    icon:SetTexCoord(low, high, low, high)
    if back then
        back:ClearAllPoints()
        back:SetPoint("CENTER", base)
        back:SetSize(cut, cut)
    end
    if cool then
        cool:ClearAllPoints()
        cool:SetAllPoints(inner)
        cool:SetSwipeTexture(file)
        cool:SetSwipeColor(0, 0, 0, A.SHADE)
    end
    if was then return end
    icon:RemoveMaskTexture(entry.gameMask)
    icon:AddMaskTexture(inner)
    for _, art in ipairs(game) do art:SetAlpha(0) end
    if back then
        back:SetColorTexture(0, 0, 0, 1)
        back:AddMaskTexture(outer)
    end
    if down then
        lit:SetColorTexture(1, 1, 1, SHAPE_LIT)
        down:SetColorTexture(0, 0, 0, SHAPE_DOWN)
        for _, art in ipairs({ lit, down }) do
            art:ClearAllPoints()
            art:SetPoint("CENTER", base)
            art:SetSize(cut, cut)
            art:AddMaskTexture(outer)
        end
    end
end
-- An icon's pieces by what each is, for another addon that draws them (F.SkinIcons).
function A.Pieces(entry)
    return { icon = entry.icon, back = entry.back, normal = entry:GetNormalTexture(),
        pushed = entry:GetPushedTexture(), highlight = entry:GetHighlightTexture(), key = entry.key,
        count = entry.count, cooldown = entry.cooldown, border = entry.worn }
end
-- How the addon draws those pieces itself, kept while another addon draws them (A.Keep) and drawn so again
-- (A.Give). The picture's own color is left alone: it tells whether the ability can be used.
do
    local ART, WORDS = { "icon", "back", "normal", "pushed", "highlight", "border" }, { "key", "count" }
    function A.Keep(entry)
        local pieces, kept = A.Pieces(entry), {}
        for _, name in ipairs(ART) do
            local art = pieces[name]
            local layer, level = art:GetDrawLayer()
            kept[name] = { layer = layer, level = level, blend = art:GetBlendMode(), alpha = art:GetAlpha(),
                color = name ~= "icon" and { art:GetVertexColor() } or nil }
        end
        for _, name in ipairs(WORDS) do
            local words, at = pieces[name], {}
            for i = 1, words:GetNumPoints() do at[i] = { words:GetPoint(i) } end
            kept[name] = { at = at, layer = words:GetDrawLayer(), side = words:GetJustifyH() }
        end
        return kept
    end
    function A.Give(entry, kept)
        local pieces, base = A.Pieces(entry), A.Base(entry)
        local icon, back, cool = pieces.icon, pieces.back, pieces.cooldown
        icon:ClearAllPoints()
        icon:SetAllPoints(base)
        icon:SetTexCoord(0, 1, 0, 1)
        back:SetAtlas(NAMES.back)
        back:ClearAllPoints()
        back:SetAllPoints(base)
        A.WornArt(pieces.border, base)
        for _, name in ipairs(ART) do
            local art, was = pieces[name], kept[name]
            for i = art:GetNumMaskTextures(), 1, -1 do art:RemoveMaskTexture(art:GetMaskTexture(i)) end
            art:SetDrawLayer(was.layer, was.level)
            art:SetBlendMode(was.blend)
            art:SetAlpha(was.alpha)
            if was.color then art:SetVertexColor(unpack(was.color)) end
        end
        icon:AddMaskTexture(entry.gameMask)
        for _, name in ipairs(WORDS) do
            local words, was = pieces[name], kept[name]
            words:ClearAllPoints()
            for _, to in ipairs(was.at) do words:SetPoint(to[1], to[2], to[3], to[4], to[5]) end
            -- no size of its own: as wide as what it says
            words:SetSize(0, 0)
            words:SetDrawLayer(was.layer)
            words:SetJustifyH(was.side)
        end
        cool:SetSwipeTexture("")
        cool:SetSwipeColor(0, 0, 0, A.SHADE)
        cool:SetDrawEdge(false)
        cool:SetDrawBling(false)
        if cool.SetUsingParentLevel then cool:SetUsingParentLevel(true) end
        A.SweepSpot(cool, icon)
    end
end
-- Every piece and frame of an icon that is hung on the icon itself is hung on its spot instead (A.Base), masks too.
function A.Rehang(entry)
    local spot, seen = entry.spot, {}
    local function Move(piece)
        if piece == spot or seen[piece] or type(piece.GetNumPoints) ~= "function" then return end
        seen[piece] = true
        local at, rehung = {}, false
        for i = 1, piece:GetNumPoints() do
            local point, to, its, x, y = piece:GetPoint(i)
            if issecretvalue and (issecretvalue(x) or issecretvalue(y)) then return end
            if to == entry then to, rehung = spot, true end
            at[i] = { point, to, its, x, y }
        end
        if rehung then
            piece:ClearAllPoints()
            for _, to in ipairs(at) do piece:SetPoint(to[1], to[2], to[3] or to[1], to[4] or 0, to[5] or 0) end
        end
        if type(piece.GetNumMaskTextures) == "function" then
            for i = 1, piece:GetNumMaskTextures() do Move(piece:GetMaskTexture(i)) end
        end
    end
    for _, piece in ipairs({ entry:GetRegions() }) do Move(piece) end
    for _, piece in ipairs({ entry:GetChildren() }) do Move(piece) end
end
-- the game's small button sweep over its icon
function A.SweepSpot(cool, icon)
    cool:ClearAllPoints()
    cool:SetPoint("TOPLEFT", icon, "TOPLEFT", A.SWEEP[1], A.SWEEP[2])
    cool:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", A.SWEEP[3], A.SWEEP[4])
end

-- the game's own plus art, the first it has
function A.Plus(texture, size)
    if plusArt == nil then
        plusArt = false
        for _, atlas in ipairs(PLUS_ART) do
            if not plusArt and A.Known(atlas) then plusArt = atlas end
        end
    end
    if plusArt then texture:SetAtlas(plusArt) else texture:SetTexture(PLUS_FILE) end
    texture:SetSize(size, size)
end
