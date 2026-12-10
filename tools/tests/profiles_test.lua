-- Your Flyouts' saved data, no client: lua tools/tests/profiles_test.lua (run from the addon's folder).
-- Every flyout in one list for the account, listed by what it holds, placed per character; profiles from before
-- become that once. (Profiles gave way to it on 2026-12-10.)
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
check(type(saved.library) == "table" and #saved.library == 0 and type(saved.settings) == "table"
    and #lock.Data().flyouts == 0, "an empty list of flyouts, and the account's settings")
lock.Data().size = 1.2
check(saved.settings.size == 1.2 and lock.Data().size == 1.2, "a setting is the account's")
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
check(saved.settings.size == 1.3, "the settings are those of the profile this character was on")
check(saved.profiles["Fallen Guard - Realm"].flyouts[1].uid == nil and saved.profiles.Shared.size == 0.9,
    "the profiles are left as they were, for an older release to read")
check(saved.profiles.Broken == nil, "a damaged profile is passed over")
lock = login("A", "Fallen Guard", "Warlock", "WARLOCK")
check(#saved.library == 2, "it is done once")

print("one flyout of each kind that fills itself")
-- two profiles' Food flyouts, as his account had after the list was made (2026-12-10)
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
saved.settings, saved.chars.A = 5, nil
lock = login("A", "Fallen Guard", "Warlock", "WARLOCK")
check(#saved.library == 5 and type(saved.settings) == "table" and type(saved.chars.A) == "table",
    "what is damaged is dropped or made again")

print("a client that gives no realm")
saved = { profiles = { ["Fallen Naturalist - "] = { flyouts = { { main = { kind = "item", id = 1 },
    entries = { { kind = "item", id = 1 } } } } } }, chars = { G9 = { profile = "Fallen Naturalist - ",
    name = "Fallen Naturalist", class = "Druid" } } }
local plain = login("G9", "Fallen Naturalist", "Druid", "DRUID", false)
check(plain.Own() == "Fallen Naturalist" and #plain.Data().flyouts == 1 and saved.library[1].owner == "G9",
    "its own profile, saved with a dangling dash, is its own: its flyout is on its bars")
check(plain.Token("Death Knight") == "DEATHKNIGHT" and plain.Token("Shared") == nil,
    "a class's word from its name in the client's language; none for another word")

print(fails == 0 and "PROFILES: PASS" or ("PROFILES: FAIL (" .. fails .. ")"))
os.exit(fails == 0 and 0 or 1)
