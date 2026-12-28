local _, ns = ...
-- luacheck: read globals C_Spell IsPlayerSpell issecretvalue

-- Conjured items and the spells that make them, by item: from the game's own tables for each client. An item is
-- here when the game flags it conjured and a spell has an effect that creates it. Such a spell may be one that the
-- player's own casts for them (a warlock's healthstones): the player's is found by its name.
local B = ns.Bars
local MADE_BY = {
    [1113] = { 597 }, [1114] = { 990 }, [1254] = { 6366 }, [1487] = { 6129 }, [2136] = { 5506 }, [2288] = { 5505 },
    [3772] = { 6127, 443635 }, [5232] = { 693, 20022 }, [5349] = { 587, 7960, 8736 }, [5350] = { 5504 },
    [5509] = { 23815 }, [5510] = { 23818 }, [5511] = { 23520 }, [5512] = { 23517, 344026 }, [5513] = { 3552 },
    [5514] = { 759 }, [5522] = { 2362 }, [8007] = { 10053 }, [8008] = { 10054 }, [8075] = { 10144 },
    [8076] = { 10145 }, [8077] = { 10138 }, [8078] = { 10139 }, [8079] = { 10140 }, [9421] = { 20018, 23819 },
    [13602] = { 17727 }, [13603] = { 17728 }, [13699] = { 17951 }, [13700] = { 17952 }, [13701] = { 17953 },
    [16892] = { 20752 }, [16893] = { 20755 }, [16895] = { 20756 }, [16896] = { 20757 }, [19004] = { 23518 },
    [19005] = { 23519 }, [19006] = { 23521 }, [19007] = { 23522 }, [19008] = { 23813 }, [19009] = { 23814 },
    [19010] = { 23816 }, [19011] = { 23817 }, [19012] = { 23820 }, [19013] = { 23821 }, [22018] = { 27090 },
    [22019] = { 33717 }, [22044] = { 27101 }, [22103] = { 34130 }, [22104] = { 34149 }, [22105] = { 34150 },
    [22116] = { 27238 }, [22128] = { 27250 }, [22646] = { 28172 }, [22895] = { 28612 }, [30703] = { 37420 },
    [34062] = { 43988 }, [36799] = { 759 }, [43518] = { 74625, 43988 }, [43523] = { 92822, 42956 },
    [65499] = { 92727, 92826 }, [65500] = { 92739 }, [65515] = { 92799 }, [65516] = { 92802 }, [65517] = { 92805 },
    [80610] = { 116130, 116136 }, [80618] = { 116136 }, [81901] = { 119316 }, [113509] = { 167141, 167143, 176351 },
    [224464] = { 452982 },
}
local function Hidden(v) return issecretvalue ~= nil and issecretvalue(v) end

-- kept by item until the spells change: { spell, words } or false
local kept = {}
function B.MakersChanged() kept = {} end

-- the spell of this character's that a name stands for, or nil
local function Mine(words)
    local found = C_Spell.GetSpellIDForSpellIdentifier and C_Spell.GetSpellIDForSpellIdentifier(words)
    if Hidden(found) or type(found) ~= "number" then return nil end
    local mine = IsPlayerSpell and IsPlayerSpell(found)
    if Hidden(mine) or mine ~= true then return nil end
    return found
end
-- The spell of this character's that makes an item, and the words a macro casts it by; nil where it knows none.
-- By its name and rank, so that the rank that makes this item is cast; a name with a bracket of its own is read by
-- the game as a name and a rank, and takes an empty rank after it.
function B.Maker(item)
    local known = kept[item]
    if known ~= nil then
        if known then return known[1], known[2] end
        return nil
    end
    kept[item] = false
    for _, spell in ipairs(MADE_BY[item] or {}) do
        local name = C_Spell.GetSpellName(spell)
        if not Hidden(name) and type(name) == "string" and name ~= "" then
            local rank = C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(spell)
            local words = name:find("(", 1, true) and (name .. "()") or name
            if not Hidden(rank) and type(rank) == "string" and rank:find("%d") then
                words = name .. "(" .. rank .. ")"
            end
            local found = Mine(words) or Mine(name)
            if found then
                kept[item] = { found, words }
                return found, words
            end
        end
    end
    return nil
end
