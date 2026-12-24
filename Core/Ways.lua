local _, ns = ...
-- luacheck: read globals InCombatLockdown

-- The direction flyouts open in by default: one for every action bar, and one for a single bar over it (the profile's
-- `way` and `ways`). With none a flyout opens away from its bar, toward the middle of the screen (Bars.Way). A flyout
-- turned by its grip or in its window keeps its own (F.Shape).
local W = {}
ns.Ways = W
local Bars, Art = ns.Bars, ns.Art

W.AUTO, W.SAME = "AUTO", "SAME"
W.LIST = { "AUTO", "UP", "DOWN", "LEFT", "RIGHT" }
-- a bar holds this many buttons: for a bar addon that numbers its buttons on from bar to bar
local PER_BAR = 12

-- A bar's key, by its button's name: the game's bars by their buttons' own name, another addon's by the bar its name
-- says, else by the dozen its number falls in. Nil for a button with no number.
function W.Bar(name)
    local stem, index = tostring(name or ""):match("^(.-)(%d+)$")
    if not stem or stem == "" then return nil end
    if Bars.Stock(name) or stem:find("[Bb]ar%d+") then return stem end
    return ("%s:%d"):format(stem, math.floor((tonumber(index) - 1) / PER_BAR) + 1)
end
-- its number, as players count the bars
function W.Number(bar)
    return Bars.Number(bar) or tonumber(bar:match(":(%d+)$") or bar:match("[Bb]ar(%d+)")) or 0
end

local function Valid(way) return way == W.AUTO or Art.SIDES[way] ~= nil end
-- the direction set for every bar (no bar given), or a bar's own, nil with none
function W.Of(bar)
    local data = ns.Profiles.Data()
    local way = data and data.way
    if bar then way = data and type(data.ways) == "table" and data.ways[bar] or nil end
    if way ~= nil and Valid(way) then return way end
    return not bar and W.AUTO or nil
end
-- the side set for a button's bar; nil: away from the bar (asked of every flyout each second)
function W.For(button)
    local data = ns.Profiles.Data()
    if not data or (data.way == nil and data.ways == nil) then return nil end
    local own = data.ways ~= nil and not Bars.Pad(button) and W.Bar(button:GetName())
    local way = own and W.Of(own) or W.Of()
    return way ~= W.AUTO and way or nil
end
function W.Set(bar, way)
    if InCombatLockdown() then return false, ns.Flyouts.TEXT.fight end
    local data = ns.Profiles.Data()
    if not data or not (Valid(way) or (bar and way == W.SAME)) then return false end
    if bar then
        local ways = type(data.ways) == "table" and data.ways or {}
        ways[bar] = way ~= W.SAME and way or nil
        data.ways = next(ways) ~= nil and ways or nil
    else
        data.way = way ~= W.AUTO and way or nil
    end
    ns.Flyouts.Apply()
    return true
end

-- The bars to choose from, by number: those in view, and any with a direction of its own.
function W.Bars()
    local out, seen = {}, {}
    local function Add(bar)
        if not bar or seen[bar] then return end
        seen[bar] = true
        out[#out + 1] = { key = bar, n = W.Number(bar) }
    end
    for _, button in ipairs(Bars.Known() or Bars.All()) do
        if button:IsVisible() and not Bars.Pad(button) and not Bars.Clear(button) then Add(W.Bar(button:GetName())) end
    end
    local data = ns.Profiles.Data()
    for bar in pairs(data and type(data.ways) == "table" and data.ways or {}) do Add(bar) end
    table.sort(out, function(a, b)
        if a.n ~= b.n then return a.n < b.n end
        return a.key < b.key
    end)
    return out
end
