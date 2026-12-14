-- Your Flyouts' saved data, no client: lua tools/tests/profiles_test.lua (from the addon's folder).
-- One account-wide list by contents, placed per character; legacy profiles convert once.
local fails = 0
local function check(ok, what)
    if ok then
        print("  ok   " .. what)
    else
        fails = fails + 1
        print("  FAIL " .. what)
    end
end

-- the game's way of reporting an error it does not let stop anything
function geterrorhandler() return function(msg) print("  reported: " .. tostring(msg)) end end
LOCALIZED_CLASS_NAMES_MALE = { WARLOCK = "Warlock", DRUID = "Druid", DEATHKNIGHT = "Death Knight" }
MAX_ACCOUNT_MACROS = 120
local saved = {}
-- a login: the module is loaded anew over the same saved table
local function login(id, name, class, token, realm)
    local ns = {}
    assert(loadfile("Core/Profiles.lua"))("FallensFlyouts", ns)
    ns.Profiles.Load(saved, { id = id, name = name, realm = realm == nil and "Realm" or realm or nil, class = class,
        classToken = token })
    return ns.Profiles, ns
end
local function made(P, kind, id)
    local flyout = { main = { kind = kind, id = id }, entries = { { kind = kind, id = id } } }
    P.Data().flyouts[#P.Data().flyouts + 1] = flyout
    return flyout
end
local function has(list, flyout)
    for _, one in ipairs(list) do
        if one == flyout then return true end
    end
    return false
end

print("a new character")
local lock = login("G1", "Fallen Guard", "Warlock", "WARLOCK")
check(type(saved.library) == "table" and #saved.library == 0 and lock.Profile() == "Fallen Guard - Realm"
    and type(saved.profiles["Fallen Guard - Realm"]) == "table" and #lock.Data().flyouts == 0,
    "an empty list of flyouts, and a profile of its own for the settings")
lock.Data().size = 1.2
check(saved.profiles["Fallen Guard - Realm"].size == 1.2 and lock.Data().size == 1.2 and saved.settings == nil,
    "a setting is the profile's")
local fear = made(lock, "spell", 5782)
check(#saved.library == 0 and #lock.Library() == 1 and type(fear.uid) == "string" and fear.class == "WARLOCK"
    and fear.owner == "G1", "a flyout made on the bars is taken into the list, with a name of its own and whose it is")
fear.host = "ActionButton1"
lock.Sync()
check(saved.chars.G1.placed[fear.uid].host == "ActionButton1", "where it is is kept for the character")

print("listed by what it holds")
local potion = made(lock, "item", 5512)
local set = made(lock, "equipmentset", 1)
local mixed = made(lock, "item", 5512)
table.insert(mixed.entries, { kind = "spell", id = 688 })
local fills = { auto = "food", main = { kind = "macro", id = "Food" }, entries = {} }
lock.Data().flyouts[#lock.Data().flyouts + 1] = fills
check(lock.Scope(fear) == "class" and lock.Scope(potion) == "general" and lock.Scope(set) == "char"
    and lock.Scope(mixed) == "class" and lock.Scope(fills) == "general",
    "a spell is the class's, items every character's, an equipment set the character's, the narrowest wins")
local macro = made(lock, "macro", "Mine")
check(lock.Scope(macro) == "char", "a macro this character cannot find in the account's general macros is its own")
local general, class, char = lock.Views()
check(has(general, potion) and has(class, fear) and has(char, set) and not has(general, fear),
    "each is in its part of the list")
lock.Sync()

print("another character")
local druid = login("G2", "Fallen Naturalist", "Druid", "DRUID")
general, class, char = druid.Views()
check(#druid.Data().flyouts == 0 and has(general, potion),
    "nothing on its bars, and General lists the first one's items")
local listed = {}
for _, flyout in ipairs(general) do listed[flyout.uid] = true end
check(listed[potion.uid] and #class == 0 and #char == 0, "no warlock spells, nor the warlock's own, for the druid")
local other
for _, flyout in ipairs(druid.Library()) do
    if flyout.uid == fear.uid then other = flyout end
end
check(other ~= nil and not druid.Placed(other), "the warlock's flyout is in the list, on no bar of the druid's")
check(druid.SetScope(other, "general") and has((druid.Views()), other), "listed under General by choice")
druid.SetScope(other, nil)
check(druid.Scope(other) == "class" and not has((druid.Views()), other), "and by what it holds again")
druid.Remove(other)
check(not has(druid.Library(), other), "deleted, it is gone from the list")
druid.Sync()

print("profiles from before, once")
saved = {
    chars = {
        A = { profile = "Fallen Guard - Realm", class = "Warlock", name = "Fallen Guard" },
        B = { profile = "Shared", class = "Death Knight", name = "Fallen Bull" },
        C = { profile = "Shared", class = "Death Knight", name = "Fallen Frost" },
    },
    profiles = {
        ["Fallen Guard - Realm"] = { size = 1.3, flyouts = { { host = "ActionButton1", slot = 1,
            main = { kind = "spell", id = 688 }, entries = { { kind = "spell", id = 688 } } }, "text" } },
        Shared = { size = 0.9, flyouts = { { host = "ActionButton3", main = { kind = "spell", id = 85948 },
            entries = { { kind = "spell", id = 85948 }, { kind = "spell", id = 55090 } } } } },
        Broken = "text",
    },
}
lock = login("A", "Fallen Guard", "Warlock", "WARLOCK")
local mine, shared
for _, flyout in ipairs(saved.library) do
    if flyout.main.id == 688 then mine = flyout else shared = flyout end
end
check(#saved.library == 2 and mine and shared and mine.uid ~= shared.uid, "each sound flyout of each profile is listed")
check(lock.Placed(mine) and mine.host == "ActionButton1" and mine.owner == "A" and mine.class == "WARLOCK",
    "on its character's bars where it stood, that character's")
check(saved.chars.B.placed[shared.uid] and saved.chars.C.placed[shared.uid] and shared.class == "DEATHKNIGHT",
    "one two characters shared is placed for both, of their class")
check(lock.Data().size == 1.3 and lock.Profile() == "Fallen Guard - Realm",
    "each character keeps the profile it was on, and its settings")
do
    local two = login("B", "Fallen Bull", "Death Knight", "DEATHKNIGHT")
    check(two.Profile() == "Shared" and two.Data().size == 0.9, "another on a profile it shared keeps that one's")
    lock = login("A", "Fallen Guard", "Warlock", "WARLOCK")
end
check(saved.profiles["Fallen Guard - Realm"].flyouts[1].uid == nil and saved.profiles.Shared.size == 0.9,
    "the profiles are left as they were, for an older release to read")
check(saved.profiles.Broken == nil, "a damaged profile is passed over")
lock = login("A", "Fallen Guard", "Warlock", "WARLOCK")
check(#saved.library == 2, "it is done once")

print("one flyout of each kind that fills itself")
-- Two profiles' Food flyouts, as after the list was made.
saved.library[#saved.library + 1] = { uid = "food-1", auto = "food", main = { kind = "macro", id = "Food" }, entries = {} }
saved.library[#saved.library + 1] = { uid = "food-2", auto = "food", main = { kind = "macro", id = "Food" }, entries = {} }
saved.chars.B.placed = saved.chars.B.placed or {}
saved.chars.B.placed["food-2"] = { host = "ActionButton7" }
lock = login("A", "Fallen Guard", "Warlock", "WARLOCK")
local foods = 0
for _, flyout in ipairs(saved.library) do
    if flyout.auto == "food" then foods = foods + 1 end
end
check(foods == 1 and saved.chars.B.placed["food-1"] and saved.chars.B.placed["food-1"].host == "ActionButton7"
    and saved.chars.B.placed["food-2"] == nil, "two Food flyouts become one, where either was placed")
-- one made a player's own (a name, a picture, a setting of its own) is not merged away: nothing they made is lost
saved.library[#saved.library + 1] = { uid = "drink-1", auto = "drink", main = { kind = "macro", id = "Drink" }, entries = {} }
saved.library[#saved.library + 1] = { uid = "drink-2", auto = "drink", main = { kind = "macro", id = "Drink" }, entries = {},
    name = "Mana", icon = 132794, sets = { size = 1.3 } }
saved.chars.B.placed["drink-2"] = { host = "ActionButton8" }
lock = login("A", "Fallen Guard", "Warlock", "WARLOCK")
local drinks, named = 0, nil
for _, flyout in ipairs(saved.library) do
    if flyout.auto == "drink" then
        drinks = drinks + 1
        if flyout.name == "Mana" then named = flyout end
    end
end
check(drinks == 2 and named and named.icon == 132794 and named.sets.size == 1.3
    and saved.chars.B.placed["drink-2"].host == "ActionButton8",
    "two Drink flyouts, one with a name, a picture and a setting of its own: both kept, each where it was")

print("damaged data")
saved.library[#saved.library + 1] = "text"
saved.library[#saved.library + 1] = { main = { kind = "spell", id = 1 } }
saved.chars.A = nil
lock = login("A", "Fallen Guard", "Warlock", "WARLOCK")
check(#saved.library == 5 and saved.settings == nil and type(saved.chars.A) == "table",
    "what is damaged is dropped or made again")

print("profiles from before: one renamed or gone while a character was away")
-- As the release before showed each at its next login: a renamed profile followed, one gone the character's own.
saved = {
    chars = {
        R1 = { profile = "Raid", name = "Fallen Bull", class = "Death Knight" },
        R2 = { profile = "Raid2", name = "Fallen Frost", class = "Death Knight" },
        R3 = { profile = "TEST gone", name = "Fallen Rune", class = "Death Knight" },
    },
    moved = { Raid = "Raid2" },
    profiles = {
        Raid2 = { flyouts = { { host = "ActionButton3", main = { kind = "spell", id = 85948 },
            entries = { { kind = "spell", id = 85948 }, { kind = "spell", id = 55090 } } } } },
        ["Fallen Rune - Realm"] = { flyouts = { { host = "ActionButton4", main = { kind = "spell", id = 49998 },
            entries = { { kind = "spell", id = 49998 } } } } },
    },
}
login("R1", "Fallen Bull", "Death Knight", "DEATHKNIGHT")
local raid, rune
for _, flyout in ipairs(saved.library) do
    if flyout.main.id == 85948 then raid = flyout elseif flyout.main.id == 49998 then rune = flyout end
end
check(raid ~= nil and saved.chars.R1.placed ~= nil and saved.chars.R1.placed[raid.uid] ~= nil
    and saved.chars.R2.placed[raid.uid] ~= nil and saved.chars.R1.placed[raid.uid].host == "ActionButton3",
    "a character whose profile was renamed while it was away has its flyouts on its bars, as the renamed one")
check(rune ~= nil and saved.chars.R3.placed ~= nil and saved.chars.R3.placed[rune.uid] ~= nil
    and saved.chars.R3.placed[rune.uid].host == "ActionButton4",
    "one whose profile is gone has its own profile's flyouts on its bars, as its login showed them before")
check(#saved.library == 2, "each profile's flyouts listed once")

print("a client that gives no realm")
saved = { profiles = { ["Fallen Naturalist - "] = { flyouts = { { main = { kind = "item", id = 1 },
    entries = { { kind = "item", id = 1 } } } } } }, chars = { G9 = { profile = "Fallen Naturalist - ",
    name = "Fallen Naturalist", class = "Druid" } } }
local plain = login("G9", "Fallen Naturalist", "Druid", "DRUID", false)
check(plain.Own() == "Fallen Naturalist" and #plain.Data().flyouts == 1 and saved.library[1].owner == "G9",
    "its own profile, saved with a dangling dash, is its own: its flyout is on its bars")
check(plain.Token("Death Knight") == "DEATHKNIGHT" and plain.Token("Shared") == nil,
    "a class's word from its name in the client's language; none for another word")

print("profiles: the settings for every flyout, one for each character, made at its first pick")
-- Profiles hold default behavior only.
do
    saved = {}
    local lockP = login("G1", "Fallen Guard", "Warlock", "WARLOCK")
    local fear = made(lockP, "spell", 5782)
    lockP.Data().size = 1.4
    lockP.Sync()
    local names = {}
    for _, entry in ipairs(lockP.ProfileNames()) do names[#names + 1] = entry.name .. (entry.made and "" or "?") end
    check(table.concat(names, ", ") == "Fallen Guard - Realm, Warlock?, Default?",
        "offered its own, its class's and everyone's: " .. table.concat(names, ", "))
    check(lockP.UseProfile("Warlock") and lockP.Profile() == "Warlock" and lockP.Data().size == 1.4
        and #lockP.Data().flyouts == 1 and lockP.Data().flyouts[1] == fear,
        "the class's, first picked, starts as the one in use; the flyouts on the bars stay as they are")
    lockP.Data().size = 0.8
    local other = login("G2", "Fallen Soul", "Warlock", "WARLOCK")
    check(other.Profile() == "Fallen Soul - Realm" and other.Data().size == nil and #other.Data().flyouts == 0,
        "another of the class starts on its own, every setting as shipped")
    check(other.UseProfile("Warlock") and other.Data().size == 0.8, "and picked, the class's is shared")
    local busy = true
    other.Busy = function() return busy end
    check(not other.UseProfile("Default") and other.Profile() == "Warlock", "no profile change in a fight")
    busy = false
    check(other.NewProfile("Raids", true) == "Raids" and other.Data().size == 0.8, "a new one, copied")
    check(other.RenameProfile("Raids", "Dungeons") == "Dungeons" and other.Profile() == "Dungeons",
        "renamed, and still in use")
    check(other.ResetProfile() and other.Data().size == nil, "Reset puts every setting back as shipped")
    check(other.CopyProfileFrom("Warlock") and other.Data().size == 0.8, "Copy From takes another's settings")
    check(other.DeleteProfile("Dungeons") and other.Profile() == "Fallen Soul - Realm" and saved.profiles.Dungeons == nil,
        "deleted, its character goes back to its own")
    check(not other.DeleteProfile("Fallen Soul - Realm"), "a character's own profile stays")
    check(other.ProfileUsers("Warlock")[1] == "Fallen Guard", "who uses a profile is told")
    check(saved.profiles.Warlock.flyouts and #saved.profiles.Warlock.flyouts == 0,
        "a profile keeps an empty list of flyouts, for an older release, which drops one with none")
end

print("the account's one set of settings, from before profiles were kept for them")
do
    saved = { library = {}, settings = { size = 1.5, hover = true, deleteAskOff = true },
        profiles = { ["Fallen Guard - Realm"] = { flyouts = {}, size = 1.1 } },
        chars = { G1 = { profile = "Fallen Guard - Realm", name = "Fallen Guard", class = "Warlock" } } }
    local P = login("G1", "Fallen Guard", "Warlock", "WARLOCK")
    check(P.Data().size == 1.1 and P.Data().hover == true and not P.DeleteAsks() and saved.settings == nil,
        "taken into the profile in use where it had no word of its own, once; asking before a delete, the account's")
end

print("a code of flyouts: to another computer or another player")
-- Export and import by part: class, character, General, or any mix.
local function share(P, ns)
    FallensFlyoutsDB = saved
    assert(loadfile("Core/Share.lua"))("FallensFlyouts", ns)
    return ns.Share
end
do
    local probe = {}
    assert(loadfile("Core/Share.lua"))("FallensFlyouts", { Profiles = {} })
    local ok = true
    for size = 0, 7 do
        local raw = {}
        for i = 1, size do raw[i] = string.char((i * 97 + size * 31) % 256) end
        raw = table.concat(raw)
        local ns2 = { Profiles = {} }
        assert(loadfile("Core/Share.lua"))("FallensFlyouts", ns2)
        ok = ok and ns2.Share.Decode(ns2.Share.Encode(raw)) == raw
        probe[size] = ns2.Share.Encode(raw)
    end
    local all = {}
    for i = 0, 255 do all[#all + 1] = string.char(i) end
    local ns3 = { Profiles = {} }
    assert(loadfile("Core/Share.lua"))("FallensFlyouts", ns3)
    all = table.concat(all)
    check(ok and ns3.Share.Decode(ns3.Share.Encode(all)) == all and not ns3.Share.Encode(all):find("[^%w%+/=]"),
        "a code is letters, digits, plus and slash alone, and reads back to the byte")
end
saved = {}
local guard, gns = login("PC1", "Fallen Guard", "Warlock", "WARLOCK")
local pcFear = made(guard, "spell", 5782)
local stone = made(guard, "item", 5512)
local gear = made(guard, "equipmentset", 4)
pcFear.host, stone.host, gear.host = "ActionButton1", "ActionButton2", "ActionButton3"
pcFear.name, pcFear.sets = "Fears", { size = 1.2 }
table.insert(pcFear.entries, { kind = "spell", id = 6789, key = "SHIFT-1" })
guard.Sync()
local pcDruid, dns = login("PC2", "Fallen Naturalist", "Druid", "DRUID")
local bark = made(pcDruid, "spell", 22812)
bark.host = "ActionButton5"
pcDruid.Sync()
local Share = share(pcDruid, dns)
local parts = {}
for _, part in ipairs(Share.Parts()) do parts[part.key] = part.count end
check(parts.general == 1 and parts["class:WARLOCK"] == 1 and parts["class:DRUID"] == 1 and parts["char:PC1"] == 1
    and parts["char:PC2"] == 0, "the parts a code can hold: General, each class, each character")
local function codeOf(picked)
    local code, n = Share.Export(picked)
    local read = code and Share.Read(code)
    local got = {}
    for _, flyout in ipairs(read and read.flyouts or {}) do got[#got + 1] = flyout.main.id end
    table.sort(got)
    return code, n, table.concat(got, " "), read
end
local _, n1, ids1 = codeOf({ general = true })
local _, n2, ids2 = codeOf({ ["class:WARLOCK"] = true })
local _, n3, ids3 = codeOf({ ["char:PC1"] = true })
local _, n4, ids4 = codeOf({ general = true, ["class:DRUID"] = true })
check(n1 == 1 and ids1 == "5512" and n2 == 1 and ids2 == "5782" and n3 == 1 and ids3 == "4" and n4 == 2
    and ids4 == "5512 22812", "General alone, a class alone, a character alone, or any of them together: " .. ids1
    .. " | " .. ids2 .. " | " .. ids3 .. " | " .. ids4)
check(Share.Export({}) == nil, "nothing picked, no code")
local all = { general = true, ["class:WARLOCK"] = true, ["class:DRUID"] = true, ["char:PC1"] = true,
    ["char:PC2"] = true }
local code, _, _, read = codeOf(all)
local fears
for _, flyout in ipairs(read.flyouts) do
    if flyout.main.id == 5782 then fears = flyout end
end
check(code:find("^FallensFlyouts:1:") and fears and fears.name == "Fears" and fears.sets.size == 1.2
    and fears.entries[2].key == "SHIFT-1" and fears.host == nil and read.chars.PC1.placed[pcFear.uid].host
    == "ActionButton1", "a flyout keeps its name, settings and keys, and the code has where each character keeps it")
check(Share.Read("FallensFlyouts:1:@@@") == nil and Share.Read("nothing") == nil and Share.Read(code:sub(1, -6))
    == nil, "a damaged code, or one of something else, is not read")
-- one that holds what no flyout holds: an icon of an unknown kind is left out, a flyout of none is refused
do
    local bad = "TS7:flyoutsTN1;TS7:entriesTN1;TS4:kindS6:scriptS2:idS10:os.exit()EEEEE"
    local good = "TS7:flyoutsTN1;TS7:entriesTN1;TS4:kindS5:spellS2:idN688;EEEEE"
    local read = Share.Read("FallensFlyouts:1:" .. Share.Encode(good))
    check(Share.Read("FallensFlyouts:1:" .. Share.Encode(bad)) == nil and read and read.flyouts[1].main.id == 688,
        "a flyout of no icon a flyout can hold is refused; the same written with a spell is read")
end

-- the laptop: the same account and characters, none of the flyouts; the code puts them back where they were
local pc = saved
saved = { chars = { PC1 = { name = "Fallen Guard", class = "Warlock", classToken = "WARLOCK" },
    PC2 = { name = "Fallen Naturalist", class = "Druid", classToken = "DRUID" } } }
local laptop, lns = login("PC2", "Fallen Naturalist", "Druid", "DRUID")
local Laptop = share(laptop, lns)
local payload = Laptop.Read(code)
local seen = Laptop.Inspect(payload)
check(seen.total == 4 and seen.general == 1 and seen.here == 2, "before it is taken, what it holds is told")
local added, updated, placed = Laptop.Take(payload)
check(added == 4 and updated == 0 and placed == 4 and #laptop.Data().flyouts == 1
    and laptop.Data().flyouts[1].host == "ActionButton5", "taken: every flyout, each character's on its bars where it was")
added, updated = Laptop.Take(Laptop.Read(code))
check(added == 0 and updated == 4 and #saved.library == 4, "taken again: brought up to date, none twice")
local guardHere = login("PC1", "Fallen Guard", "Warlock", "WARLOCK")
check(#guardHere.Data().flyouts == 3, "the other character too has its own on its bars")

-- another player: the character's own flyout is listed for the one who takes it
saved = {}
local friend, fns = login("F1", "Someone Else", "Warlock", "WARLOCK")
local Friend = share(friend, fns)
Friend.Take(Friend.Read(code))
local listedHere = 0
for _, flyout in ipairs(saved.library) do
    if friend.Scope(flyout) == "char" and flyout.owner == "F1" then listedHere = listedHere + 1 end
end
check(#saved.library == 4 and listedHere == 1 and #friend.Data().flyouts == 0,
    "on another account: every flyout listed, one of another character's own listed for this one, none on its bars")
saved = pc

print("a code holds a flyout whole")
do
    saved = {}
    local P, ns = login("R1", "Fallen Guard", "Warlock", "WARLOCK")
    local full = made(P, "spell", 688)
    full.entries[2] = { kind = "macro", id = "Mine", text = "/cast Fear", key = "CTRL-2", pad = "PAD3", spot = 4 }
    full.entries[3] = { kind = "item", id = 5512 }
    full.name, full.icon, full.scope, full.tip, full.tipMode = "Mixed", 136197, "general", "Words of mine", "text"
    full.face, full.side, full.run, full.mid, full.cross = true, "UP", "LEFT", true, true
    -- made since the D-pad was the usual cross to pick with
    full.dpadFirst = true
    full.sets = { size = 1.3, back = 0.5, keys = false, close = 3, hover = true }
    full.first = { kind = "spell", id = 688 }
    full.host, full.slot, full.at, full.last = "ActionButton4", 4, 4, { kind = "item", id = 5512 }
    local fills = { auto = "food", main = { kind = "macro", id = "Food" }, entries = {} }
    local mix = { auto = "mine1", main = { kind = "macro", id = "Mine 1" }, entries = {} }
    P.Data().flyouts[#P.Data().flyouts + 1] = fills
    P.Data().flyouts[#P.Data().flyouts + 1] = mix
    ns.Auto = { Kind = function(id) return { own = id == "mine1" } end }
    local Sh = share(P, ns)
    local code, n, left = Sh.Export({ general = true, ["class:WARLOCK"] = true, ["char:R1"] = true })
    local read = Sh.Read(code)
    local back
    for _, flyout in ipairs(read.flyouts) do
        if flyout.uid == full.uid then back = flyout end
    end
    local function Same(a, b)
        if type(a) ~= type(b) then return false end
        if type(a) ~= "table" then return a == b end
        for k, v in pairs(a) do
            if not Same(v, b[k]) then return false end
        end
        for k in pairs(b) do
            if a[k] == nil then return false end
        end
        return true
    end
    local whole = back ~= nil
    for _, key in ipairs({ "name", "icon", "scope", "tip", "tipMode", "face", "side", "run", "mid", "cross", "dpadFirst",
        "class", "owner", "uid" }) do
        whole = whole and back[key] == full[key]
    end
    whole = whole and Same(back.entries, full.entries) and Same(back.sets, full.sets) and Same(back.first, full.first)
        and Same(back.main, full.main)
    check(whole, "every part of a flyout comes back as it was: icons with their keys, name, picture, listing, settings")
    check(back and back.host == nil and back.slot == nil and back.at == nil and back.last == nil,
        "what is this computer's alone stays out: its button, its slot, the last one used")
    check(n == 2 and left == 1, "a kind that fills itself goes in; one of the player's own kinds is left out, and counted")

    -- the laptop: a button that holds another flyout already keeps it
    local placedCode = code
    saved = { chars = { R1 = { name = "Fallen Guard", class = "Warlock", classToken = "WARLOCK" },
        R9 = { name = "Someone", class = "Druid", placed = { kept = { host = "ActionButton1" } } } } }
    local L2, ns2 = login("R1", "Fallen Guard", "Warlock", "WARLOCK")
    local mineThere = made(L2, "spell", 172)
    mineThere.host = "ActionButton4"
    L2.Sync()
    local Sh2 = share(L2, ns2)
    local added, _, placedN = Sh2.Take(Sh2.Read(placedCode))
    check(added == 2 and placedN == 0 and #L2.Data().flyouts == 1 and L2.Data().flyouts[1] == mineThere
        and saved.chars.R1.placed[full.uid] == nil,
        "a button that holds a flyout already keeps it; the one the code had there is listed, on no button")
    check(saved.chars.R9.placed.kept.host == "ActionButton1" and saved.chars.R9.placed[full.uid] == nil,
        "a character the code does not hold is not touched")
end

print("two flyouts on one button come back on it")
-- A flyout made where an older one waits for its ability: both keep that button on import.
do
    saved = {}
    local P, ns = login("W1", "Fallen Arrows", "Hunter", "HUNTER")
    local waiting = made(P, "spell", 14282)
    local now = made(P, "spell", 14318)
    waiting.host, now.host = "ActionButton3", "ActionButton3"
    P.Sync()
    local Sh = share(P, ns)
    local code = Sh.Export({ general = true, ["class:HUNTER"] = true, ["char:W1"] = true })
    saved = { chars = { W1 = { name = "Fallen Arrows", class = "Hunter", classToken = "HUNTER" } } }
    local L, lns = login("W1", "Fallen Arrows", "Hunter", "HUNTER")
    local _, _, placedN = share(L, lns).Take(Sh.Read(code))
    local on = 0
    for _, flyout in ipairs(L.Data().flyouts) do
        if flyout.host == "ActionButton3" then on = on + 1 end
    end
    check(code ~= nil and placedN == 2 and on == 2,
        "taken into an empty set, both are on that button again, as where the code was made: " .. tostring(placedN))
end

print("a code past what one may hold is not read")
do
    local ns = { Profiles = {} }
    assert(loadfile("Core/Share.lua"))("FallensFlyouts", ns)
    local Sh = ns.Share
    local function Code(raw) return "FallensFlyouts:1:" .. Sh.Encode(raw) end
    local long = "TS7:flyoutsTN1;TS7:entriesTN1;TS4:kindS5:spellS2:idS2049:" .. string.rep("x", 2049) .. "EEEEE"
    local many = { "TS7:flyoutsT" }
    for i = 1, 401 do many[#many + 1] = ("N%d;TS7:entriesTN1;TS4:kindS5:spellS2:idN1;EEE"):format(i) end
    many[#many + 1] = "EE"
    local deep = "TS7:flyoutsTN1;TS7:entriesTN1;TS4:kindS5:spellS2:idN1;S1:xTS1:yTS1:zTS1:wN1;EEEEEEE"
    local nan = "TS7:flyoutsTN1;TS7:entriesTN1;TS4:kindS5:spellS2:idNnan;EEEEE"
    check(Sh.Read(Code(long)) == nil and Sh.Read(Code(table.concat(many))) == nil and Sh.Read(Code(deep)) == nil
        and Sh.Read(Code(nan)) == nil, "a text too long, a table of too many things, one too deep, or no number")
end

print(fails == 0 and "PROFILES: PASS" or ("PROFILES: FAIL (" .. fails .. ")"))
os.exit(fails == 0 and 0 or 1)
