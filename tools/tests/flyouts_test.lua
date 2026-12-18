-- The addon alone, as anyone who installs it runs it. From the repo root:
--   lua tools/tests/run.lua tools/tests/flyouts_test.lua captured      (and: relookup)

-- a choice of a flyout's window's Keybind action row, by its words (global: this chunk has no room for a local)
function pickKeyAction(label)
    local drop = NS.Icon.advanced.sets.keyShown
    drop:GenerateMenu()
    for _, row in ipairs(drop.rows) do
        if row.label == label then
            row.pick()
            return true
        end
    end
    return false
end

print("model: " .. MODEL)
-- A case's flyouts taken off the bars for the next case, as the player would take them off: told to the saved data
-- (NEVER WIPED keeps saved on the bars any flyout the player did not take off).
-- (all: one at its place i, or all of them; a global, the file's locals being at the most there can be)
function offBars(all, i)
    for at = #all, 1, -1 do
        if i == nil or at == i then
            NS.Profiles.TakenOff(all[at], "x")
            table.remove(all, at)
        end
    end
end
boot()
flushAll()
check(root() == nil or root().attrs.units == 0, "a fresh character has no flyout")

print("by hand on the game's bar: stack three spells onto ActionButton1")
for _, id in ipairs({ 501, 502, 503 }) do
    W.cursor = { "spell", 7, "spell", id, id }
    fire("ACTIONBAR_SHOWGRID")
    local tab = tabOf("ActionButton1")
    check(tab and tab:IsShown(), "tab shown on ActionButton1 while carrying " .. id)
    -- A bar close above this one must not cover the plus. While a spell is carried the game
    -- lifts its bars to the top layer: only a higher level on that same layer is over them.
    local beside = W.frames.ActionButton2
    check(beside:GetFrameStrata() == "TOOLTIP", "the game's bar buttons are on the top layer while a spell is carried")
    check(tab:GetFrameStrata() == "TOOLTIP" and tab:GetFrameLevel() > beside:GetFrameLevel() + 600,
        "the plus is on that layer too, at a level over every bar button and the frames on it")
    -- the arrow of a flyout ends 4 past the button's edge: the plus stands past its tip
    local out = math.abs(tab.point[4]) + math.abs(tab.point[5])
    if id == 501 then
        check(out == NS.Drop.BADGE_OUT, "on a button with no flyout yet the plus sits at the button's edge")
    else
        check(out == NS.Drop.BADGE_PAST and out - 18 * 0.31 > 4 + 1,
            "on a button with a flyout the plus stands clear of the flyout's arrow")
    end
    tab.scripts.OnReceiveDrag(tab)
    check(W.cursor == nil, "cursor emptied after the drop")
end
local one = opener("1")
check(one ~= nil and opener("E") == one, "each of the button's keys opens the flyout")
local menu = menuOf(one)
check(count(one) == 4 and entry(one, 1).attrs.spell == 101, "the host's spell plus three")
check(W.frames["FallensFlyoutsOpener" .. one].parent == W.frames.ActionButton1, "the arrow belongs to its button")
tap("1")
check(menu:IsShown(), "open after tapping 1, through the release")
tap("2")
check(W.casts[#W.casts] == "spell:501" and not menu:IsShown(), "2 cast the first drop and shut it")
check(GetBindingAction("2", true) == "ACTIONBUTTON2" and GetBindingAction("ESCAPE", true) == "TOGGLEGAMEMENU",
    "2 and Escape are the game's again")
tap("1"); tap("1")
check(W.casts[#W.casts] == "spell:101" and not menu:IsShown(), "a double tap casts the host's own spell")

print("a mouse click on the bar button itself")
local function mouse(frame) click(frame, true); click(frame, false) end
local host, before = W.frames.ActionButton1, #W.casts
mouse(host)
check(menu:IsShown() and #W.casts == before, "it opens the flyout and casts nothing")
mouse(host)
check(not menu:IsShown() and #W.casts == before, "a second click shuts it")
mouse(host); tap("2")
check(W.casts[#W.casts] == "spell:501" and not menu:IsShown(), "opened by the mouse, 2 still picks")
W.combat = true
mouse(host)
check(menu:IsShown(), "in a fight too")
mouse(entry(one, 3))
check(W.casts[#W.casts] == "spell:502" and not menu:IsShown(), "a click on an icon casts it and shuts the flyout")
W.combat = false
mouse(W.frames.ActionButton3)
check(W.casts[#W.casts] == "bar:ActionButton3" and not menu:IsShown(), "a button without a flyout casts as ever")
W.cursor = { "spell", 7, "spell", 777, 777 }
fire("ACTIONBAR_SHOWGRID")
do
    local own = select(2, GetActionInfo(1))
    mouse(host)
    check(select(2, GetActionInfo(1)) == 777 and not menu:IsShown(),
        "with something on the cursor the click goes to the bar, which takes it")
    -- and back as it was: what the button held came onto the cursor
    PlaceAction(1)
    check(select(2, GetActionInfo(1)) == own, "the button holds its own again")
end
W.cursor = nil
fire("ACTIONBAR_HIDEGRID")
mouse(host)
check(menu:IsShown(), "and with the cursor empty it opens again")
mouse(host)

print("an icon of its own for the flyout")
local FIRE = "INTERFACE\\ICONS\\Spell_Fire_Fireball"
local function face()
    local units = NS.Flyouts.Units()
    return units[one].face
end
local function saved() return NS.Profiles.Data().flyouts[1].icon end
before = #W.casts
rightClick(host)
local window = W.frames.FallensFlyoutsIconPopup
check(window ~= nil and window:IsShown() and not menu:IsShown() and #W.casts == before,
    "a right-click on the bar button opens the game's icon window and casts nothing")
check(window.IconSelector.num() == 5, "it lists the game's icons")
check(NS.Icon.Search("FIRE") == 1 and window.IconSelector.get(1) == FIRE, "a search finds an icon by its file name")
check(NS.Icon.Search("spell 605") == 1 and window.IconSelector.get(1) == 605, "or by a spell's name")
check(NS.Icon.Search("605") == 1, "or by a spell's number")
check(NS.Icon.Search("no such thing") == 0, "nothing matching leaves none")
check(NS.Icon.Search("") == 5, "an empty search shows them all again")
window:OkayButton_OnClick()
check(saved() == nil and not face():IsShown() and not window:IsShown(), "Okay with nothing picked changes nothing")
rightClick(host)
window.IconSelector.picked(3, FIRE)
window:OkayButton_OnClick()
check(saved() == FIRE and face():IsShown() and face().texture == FIRE and face().parent == host,
    "a picked icon is saved and drawn on the bar button")
rightClick(host)
window.IconSelector.picked(2, 600001)
window:CancelButton_OnClick()
check(saved() == FIRE and face().texture == FIRE, "Cancel leaves the icon as it was")
rightClick(host)
window.IconSelector.picked(1, QUESTION_PATH)
window:OkayButton_OnClick()
check(saved() == nil and not face():IsShown(), "the ? icon gives the button its own icon back")
check(W.released == 4, "each showing hands the game's icon list back")
-- The same in a fight: the window is no guarded frame, and a picture is only a drawing.
do
    local said = #W.errors
    W.combat = true
    rightClick(host)
    check(window:IsShown() and #W.errors == said, "in a fight a right-click on the bar button opens the window too")
    window.IconSelector.picked(3, FIRE)
    window:OkayButton_OnClick()
    check(saved() == FIRE and face():IsShown() and face().texture == FIRE and face().parent == host,
        "an icon picked in a fight is saved and drawn on the bar button at once")
    rightClick(host)
    window.IconSelector.picked(1, QUESTION_PATH)
    window:OkayButton_OnClick()
    check(saved() == nil and not face():IsShown(), "and the ? icon takes it off again, in the fight")
    -- with something carried the click is for setting it down: no window
    W.cursor = { "spell", 7, "spell", 605, 605 }
    rightClick(host)
    check(not window:IsShown(), "a right-click with an ability carried opens no window")
    W.cursor = nil
    W.combat = false
end

print("one of the flyout's own icons on the bar button, and a way back")
do
    -- Icon row: every icon of the flyout; picking one shows its tooltip on the bar; a reset button.
    local record = NS.Flyouts.At("ActionButton1")
    local function ids()
        local out = {}
        for i, e in ipairs(record.entries) do out[i] = tostring(e.id) end
        return table.concat(out, " ")
    end
    local order = ids()
    rightClick(host)
    local own, reset = NS.Icon.own, NS.Icon.reset
    check(own ~= nil and own:IsShown() and own.buttons[1]:IsShown() and own.buttons[2].Icon.texture == record.entries[2].id
        and not own.buttons[#record.entries + 1]:IsShown(),
        "the window has a row of the flyout's own icons, one for each")
    check(window.IconSelector.point[5] == -(97 + 52) and window.IconSelector.height == 361 - 52,
        "the game's list starts under the row")
    check(own.buttons[1].SelectedTexture:IsShown() and not own.buttons[2].SelectedTexture:IsShown(),
        "the one the bar button holds is marked")
    check(reset ~= nil and reset.text == "Reset to default icon", "and there is a button to reset to the default icon")
    local second = record.entries[2]
    own.buttons[2].scripts.OnClick(own.buttons[2])
    check(own.buttons[2].SelectedTexture:IsShown() and not own.buttons[1].SelectedTexture:IsShown()
        and window.BorderBox.SelectedIconArea.SelectedIconButton:GetIconTexture() == second.id,
        "one clicked in the row is the one picked")
    window:OkayButton_OnClick()
    flushAll()
    local kind, id = GetActionInfo(1)
    check(kind == "spell" and id == second.id and W.cursor == nil,
        "Okay puts that one on the bar button itself: the game then shows its icon, tooltip and cooldown there")
    check(NS.Flyouts.At("ActionButton1") == record and record.main.id == second.id and ids() == order and saved() == nil,
        "the flyout stays on its button with every icon in its place, led by the one picked")
    rightClick(host)
    check(own.buttons[2].SelectedTexture:IsShown(), "opened again, the row marks the one on the button now")
    reset.scripts.OnClick(reset)
    flushAll()
    kind, id = GetActionInfo(1)
    check(not window:IsShown() and kind == "spell" and id == 101 and record.main.id == 101 and record.first == nil and ids() == order,
        "Reset to default icon puts back the ability the button had")
    -- an icon of the game's list is reset the same way
    rightClick(host)
    window.IconSelector.picked(3, FIRE)
    window:OkayButton_OnClick()
    rightClick(host)
    reset.scripts.OnClick(reset)
    check(saved() == nil and not face():IsShown(), "and takes an icon picked from the game's list off again")
    -- In a fight the game lets nothing be put on a bar button: the button shows the one picked at once, as out of
    -- a fight, and holds it when the fight is over.
    W.combat = true
    rightClick(host)
    own.buttons[2].scripts.OnClick(own.buttons[2])
    window:OkayButton_OnClick()
    flushAll()
    check(record.main.id == 101 and select(2, GetActionInfo(1)) == 101 and face():IsShown()
        and face().texture == NS.Flyouts.Icon(second),
        "in a fight one of its own icons picked for the button shows on it at once, while the button holds its ability still")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 4 do flushAll() end
    check(select(2, GetActionInfo(1)) == second.id and record.main.id == second.id and saved() == nil and ids() == order
        and W.cursor == nil, "the fight over, the bar button itself holds the one picked, as out of a fight")
    -- and the way back, in a fight: the picture at once, the ability when it is over
    W.combat = true
    rightClick(host)
    reset.scripts.OnClick(reset)
    flushAll()
    check(face():IsShown() and face().texture == NS.Flyouts.Icon(record.entries[1]) and record.main.id == second.id,
        "Reset to default icon in a fight shows the button's first ability on it at once")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 4 do flushAll() end
    check(select(2, GetActionInfo(1)) == 101 and record.main.id == 101 and record.first == nil and saved() == nil
        and not face():IsShown() and ids() == order, "the fight over, the button holds its first ability again")
end

print("the window's Advanced side: what the bar button's tooltip is")
do
    -- Bar button tooltip set on the icon window's Advanced side.
    local F = NS.Flyouts
    local Icon = NS.Icon
    local record = F.At("ActionButton1")
    local function hover()
        W.tip, W.tipLines = nil, nil
        GameTooltip:SetOwner(host, "ANCHOR_RIGHT")
        GameTooltip:SetAction(1)
        local lines, up = {}, GameTooltip:IsShown()
        for i, line in ipairs(W.tipLines or {}) do lines[i] = tostring(line[1]) end
        GameTooltip:Hide()
        return table.concat(lines, " / "), up
    end
    local plain = hover()
    rightClick(host)
    check(Icon.tabs ~= nil and #Icon.tabs == 2 and Icon.tabs[1]:IsShown() and Icon.tabs[2]:IsShown()
        and Icon.tabs[1].template == "RightSideTabTemplate" and Icon.tabs[1].tooltip == "Icon and name"
        and Icon.tabs[2].tooltip == "Settings (this flyout)" and Icon.tabs[2].art.texture:find("Gear", 1, true) ~= nil,
        "the window has two tabs down its side, the game's own of its spellbook: Icon and name, and Advanced "
            .. "settings with a cog")
    check(Icon.tabs[1]:GetChecked() and not Icon.tabs[2]:GetChecked() and not Icon.advanced:IsShown()
        and Icon.own:IsShown() and Icon.reset:IsShown() and window.IconSelector:IsShown(),
        "it opens on the icons, as it always did")
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    local border = window.BorderBox
    local function iconsAway()
        return not Icon.own:IsShown() and not Icon.reset:IsShown() and not Icon.search:IsShown()
            and not window.IconSelector:IsShown() and not border.IconSelectionText:IsShown()
            and not border.IconTypeDropdown:IsShown() and not border.IconDragArea:IsShown()
    end
    check(Icon.tabs[2]:GetChecked() and not Icon.tabs[1]:GetChecked() and Icon.advanced:IsShown() and iconsAway(),
        "a click on the cog shows the Advanced side in the icons' place")
    -- The game's window shows its icon parts again at every cursor change; Advanced must stay clear.
    window:OnEvent("CURSOR_CHANGED")
    check(Icon.advanced:IsShown() and iconsAway(), "the cursor changing leaves the Advanced side as it is, no icons over it")
    W.cursor = { "item", 6948, "link" }
    window:OnEvent("CURSOR_CHANGED")
    check(Icon.advanced:IsShown() and iconsAway(), "so does something carried on the cursor")
    W.cursor = nil
    window:OnEvent("CURSOR_CHANGED")
    local drop = Icon.advanced.drop
    -- Tooltip modes include Name only, as a macro with only an icon shows.
    check(Icon.advanced.head.text == "Tooltip" and #drop.rows == 3 and drop.rows[1].label == "The ability on the button"
        and drop.rows[2].label == "Name only" and drop.rows[3].label == "Text of your own"
        and drop.Text.text == "The ability on the button" and not Icon.advanced.box:IsShown(),
        "on it a drop down of what the tooltip is: the ability's (as it comes), the name only, or text of one's own; "
            .. "no box to write in until that is picked")
    drop.rows[3].pick()
    check(drop.Text.text == "Text of your own" and Icon.advanced.box:IsShown() and (Icon.tipBox:GetText() or "") == ""
        and Icon.tipBox.maxLetters == F.TIP_LETTERS and Icon.advanced.note.text:find("what you write here", 1, true) ~= nil,
        "text of one's own picked: the box shows, and the note says what it does")
    Icon.tipBox:SetText("  My pet |cffff0000spells|r  ")
    window:OkayButton_OnClick()
    check(F.TipMode(record) == "text" and F.Tip(record) == "My pet cffff0000spellsr" and not window:IsShown(),
        "Okay keeps the words with the flyout, without the game's own codes: " .. tostring(F.Tip(record)))
    check(hover():find("My pet cffff0000spellsr", 1, true) == 1, "the bar button's tooltip is those words now: " .. hover())
    F.SetName(record, "Pets")
    check(hover():find("Pets / My pet cffff0000spellsr", 1, true) == 1, "under the flyout's name where it has one: " .. hover())
    rightClick(host)
    check(Icon.tabs[1]:GetChecked() and not Icon.advanced:IsShown() and Icon.tipBox:GetText() == "My pet cffff0000spellsr"
        and drop.Text.text == "Text of your own", "opened again it is on the icons, and Advanced holds what was set")
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    Icon.tipBox:SetText("other words")
    drop.rows[2].pick()
    window:CancelButton_OnClick()
    check(F.TipMode(record) == "text" and F.Tip(record) == "My pet cffff0000spellsr", "Cancel leaves it as it was")
    -- the name only
    rightClick(host)
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    drop.rows[2].pick()
    check(drop.Text.text == "Name only" and not Icon.advanced.box:IsShown()
        and Icon.advanced.note.text:find("else the name of the ability it shows", 1, true) ~= nil,
        "the name only picked: no box, and the note says what it shows with no name of its own")
    window:OkayButton_OnClick()
    local named, namedUp = hover()
    check(F.TipMode(record) == "name" and F.Tip(record) == nil and namedUp and named:find("Pets", 1, true) == 1
        and not named:find("My pet", 1, true), "the bar button's tooltip is the flyout's name alone: " .. named)
    F.SetName(record, "")
    local bare, bareUp = hover()
    check(bareUp and bare ~= "" and not bare:find("Pets", 1, true),
        "and with no name of its own it shows the name of the ability its button shows: " .. tostring(bare))
    -- back to the ability's own
    rightClick(host)
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    drop.rows[1].pick()
    window:OkayButton_OnClick()
    local own, ownUp = hover()
    check(F.TipMode(record) == "ability" and record.tip == nil and record.tipMode == nil and own == plain and ownUp,
        "the ability's picked again, the button has its own tooltip as before: " .. own)
end

print("the last one used: the row's first choice for this flyout; its default for all is the settings page's")
do
    -- "Last used" leads the icon row, apart from the icons; the setting stays the default.
    local F = NS.Flyouts
    local Icon = NS.Icon
    local record = F.At("ActionButton1")
    local chosen = window.BorderBox.SelectedIconArea.SelectedIconButton
    local function open() rightClick(host) end
    local function cog() Icon.tabs[2].scripts.OnClick(Icon.tabs[2]) end
    local function okay()
        window:OkayButton_OnClick()
        flushAll()
    end
    local function hit(button) button.scripts.OnClick(button) end
    -- which of the row are marked
    local function marked()
        local out = {}
        if Icon.own.last.SelectedTexture:IsShown() then out[#out + 1] = "last" end
        for i, button in ipairs(Icon.own.buttons) do
            if button:IsShown() and button.SelectedTexture:IsShown() then out[#out + 1] = tostring(i) end
        end
        return table.concat(out, " ")
    end
    -- the picture the bar button shows: the one drawn over it, or its own ability's
    local function look()
        if face():IsShown() then return face().texture end
        return select(2, GetActionInfo(1))
    end
    -- what was cast last
    local function cast() return tonumber((W.casts[#W.casts] or ""):match("%d+")) end
    NS.ProfileUI.Build()
    local settingsBox = NS.ProfileUI.panel.arrange.last
    local function settings()
        NS.Arrange.Refresh()
        return settingsBox:GetChecked()
    end
    tap("1"); tap("3")
    check(not F.ShowLast() and record.showLast == nil and not face():IsShown() and cast() == 502,
        "the default off, and no choice of this flyout's own")

    -- the row
    open()
    local row = Icon.own
    check(row:IsShown() and row.last ~= nil and row.last:IsShown() and row.last.template == "SelectorButtonTemplate"
        and tostring(row.last.Icon.texture):find("PocketWatch", 1, true) ~= nil and row.last.point[4] == 0,
        "the row's first choice is the last one used, in the game's own icon button, with a picture of its own")
    local first, second = row.buttons[1], row.buttons[2]
    check(first.Icon.texture == 101 and first.point[4] - 36 == 32 and second.point[4] - first.point[4] - 36 == 12,
        "the flyout's own icons follow it, set apart: further from it than they are from each other")
    W.tipLines = nil
    row.last.scripts.OnEnter(row.last)
    check(W.tipLines ~= nil and W.tipLines[1][1] == "Last used ability"
        and tostring(W.tipLines[2] and W.tipLines[2][1]):find("used from this flyout last", 1, true) ~= nil,
        "its tooltip names it and says what it does")
    row.last.scripts.OnLeave(row.last)
    check(marked() == "1" and chosen:GetIconTexture() == 101,
        "with the last one used off, the one the bar button holds is the one marked: " .. marked())

    -- picked for this flyout
    hit(row.last)
    check(marked() == "last" and chosen:GetIconTexture() == 502 and not F.ShowsLast(record),
        "clicked, it alone is marked and the window shows the picture the button will have; unset until Okay")
    okay()
    check(not F.ShowLast() and not settings() and record.showLast == true and face():IsShown() and face().texture == 502,
        "Okay: this flyout's button shows its last one, and the default for all flyouts stays off")
    open()
    check(marked() == "last" and chosen:GetIconTexture() == 502,
        "opened again, the last one used is the one marked, and the window is on the picture the button shows")
    hit(row.buttons[2])
    check(marked() == "2", "one of its own clicked takes the mark")
    window:CancelButton_OnClick()
    check(record.showLast == true and look() == 502, "Cancel leaves it as it was")
    W.combat = true
    tap("1"); tap("2")
    check(face().texture == 501, "its button follows a pick in a fight")
    W.combat = false

    -- one of its own picked: that one stays on the button, whatever is used after
    open()
    hit(row.buttons[3])
    okay()
    check(record.showLast == false and select(2, GetActionInfo(1)) == 502 and record.main.id == 502 and look() == 502,
        "one of the flyout's own picked in the row: the button holds it, and the last one used is off for this flyout")
    tap("1"); tap("2")
    check(cast() ~= 502 and look() == 502 and not face():IsShown(),
        "another one used after that: the button stays on the one picked for it (used " .. tostring(cast()) .. ")")
    open()
    check(marked() == "3", "opened again, the one picked is marked and the last one used is not: " .. marked())
    hit(row.last)
    okay()
    check(record.showLast == true and face():IsShown() and face().texture == cast() and record.main.id == 502,
        "the last one used picked again: on for this flyout, and the button shows it")

    -- a picture of the game's list picked: that picture stays
    open()
    window.IconSelector.picked(3, FIRE)
    check(marked() == "", "a picture of the game's list clicked: none of the row is marked")
    okay()
    check(record.showLast == false and saved() == FIRE and look() == FIRE,
        "Okay: the button shows that picture, and the last one used is off for this flyout")
    -- the very picture the button showed already, as its last one used: picked, it stays as a picture
    open()
    hit(row.last)
    okay()
    local shown = look()
    open()
    check(shown == cast() and chosen:GetIconTexture() == shown, "the window opens on the picture of the last one used")
    window.IconSelector.picked(2, shown)
    okay()
    check(record.showLast == false and saved() == shown and look() == shown,
        "that same picture picked in the game's list: it is the button's picture from then on, the last one used off")
    -- an ability carried and let go on the window gives its picture, the game's own doing: a picture picked
    open()
    hit(row.last)
    W.cursor = { "spell", 7, "spell", 605, 605 }
    window:OnEvent("GLOBAL_MOUSE_UP")
    check(W.cursor == nil and chosen:GetIconTexture() == 605 and marked() == "",
        "an ability let go on the window gives its picture, and the last one used clicked before it is marked no more")
    okay()
    check(record.showLast == false and saved() == 605 and look() == 605, "Okay: that picture is the button's")

    -- Reset to default icon: the button's own again, and no word of this flyout's own on the last one used
    open()
    W.tipLines = nil
    Icon.reset.scripts.OnEnter(Icon.reset)
    check(W.tipLines ~= nil and #W.tipLines == 1, "the default off: Reset's tooltip says the button's own ability and icon")
    hit(Icon.reset)
    flushAll()
    check(record.showLast == nil and saved() == nil and record.main.id == 101 and look() == 101 and not face():IsShown(),
        "Reset to default icon: the button's own ability and icon, and the flyout goes by the default again")

    -- The default for every flyout is on the settings page alone; this window is per flyout.
    open()
    cog()
    check(Icon.advanced.lastAll == nil and Icon.advanced.lastHead == nil and Icon.LastAll == nil,
        "the Advanced side has no default for all flyouts: nothing of this window is every flyout's")
    window:CancelButton_OnClick()
    F.SetShowLast(true)
    flushAll()
    check(F.ShowLast() and settings() and record.showLast == nil and face():IsShown() and face().texture == cast(),
        "the default turned on, on the settings page: this flyout goes by it")
    -- its own picked while the default is on: off for this flyout alone
    open()
    check(marked() == "last", "opened with the default on: the last one used is the one marked")
    hit(row.buttons[1])
    okay()
    check(F.ShowLast() and settings() and record.showLast == false and look() == 101 and not face():IsShown(),
        "the button's own picked in the row: off for this flyout, its button its own again, the default stays on")
    -- the default changed on the settings page shows in the window; this flyout's own choice holds
    F.SetShowLast(false)
    flushAll()
    open()
    check(marked() == "1", "the setting turned off on the settings page: this flyout's own choice is the one marked")
    window:CancelButton_OnClick()
    F.SetShowLast(true)
    flushAll()
    check(not face():IsShown() and look() == 101, "turned on there again: this flyout stays on its own, as picked for it")
    -- Reset with the default on: back to the default, which is the last one used
    open()
    W.tipLines = nil
    Icon.reset.scripts.OnEnter(Icon.reset)
    check(W.tipLines ~= nil and #W.tipLines == 2 and W.tipLines[2][1]:find("last used ability again", 1, true) ~= nil
        and W.tipLines[2][1]:find("\"Show the last used ability on its button\" is on", 1, true) ~= nil,
        "with the default on, Reset's tooltip adds that the flyout shows the last one used again, by the setting's name")
    hit(Icon.reset)
    flushAll()
    check(record.showLast == nil and face():IsShown() and face().texture == cast(),
        "Reset to default icon with the default on: the flyout goes by it again, and shows the last one used")
    -- the row's choice is this flyout's, whatever the default is made after
    open()
    hit(row.last)
    okay()
    F.SetShowLast(false)
    flushAll()
    check(not F.ShowLast() and not settings() and record.showLast == true and face():IsShown(),
        "the last one used picked for this flyout holds when the default is turned off after")
    open()
    hit(Icon.reset)
    flushAll()
    check(not F.ShowLast() and record.showLast == nil and not face():IsShown() and look() == 101,
        "Reset: nothing kept for this flyout, and it goes by the default, off")
    open()
    okay()
    check(not F.ShowLast() and record.showLast == nil and saved() == nil and look() == 101,
        "Okay with nothing picked changes nothing")

    -- Each row choice gives the same result in a fight as out of one.
    local function fresh()
        F.SetShowLast(false)
        F.SetShowsLast(record, nil)
        F.Reset(record)
        flushAll()
        mouse(host)
        mouse(entry(one, 4))
        flushAll()
    end
    local function run(fight, gesture)
        fresh()
        if fight then
            fire("PLAYER_REGEN_DISABLED")
            W.combat = true
        end
        open()
        gesture()
        okay()
        local at = tostring(look())
        open()
        at = at .. " marked " .. marked()
        window:CancelButton_OnClick()
        if fight then
            W.combat = false
            fire("PLAYER_REGEN_ENABLED")
            for _ = 1, 4 do flushAll() end
        end
        return at, table.concat({ tostring(record.showLast), tostring(saved()), tostring(record.main.id),
            tostring(look()) }, " ")
    end
    local said = #W.errors
    for _, case in ipairs({
        { "the last one used", function() hit(row.last) end, "503 marked last", "true nil 101 503" },
        { "one of its own", function() hit(row.buttons[3]) end, "502 marked 3", "false nil 502 502" },
        { "the button's own, from the last one used", function()
            F.SetShowsLast(record, true)
            hit(row.buttons[1])
        end, "101 marked 1", "false nil 101 101" },
        { "a picture", function() window.IconSelector.picked(3, FIRE) end, FIRE .. " marked 1", "false " .. FIRE .. " 101 " .. FIRE },
    }) do
        local calmAt, calmEnd = run(false, case[2])
        local fightAt, fightEnd = run(true, case[2])
        check(calmAt == case[3] and calmEnd == case[4],
            case[1] .. " picked out of a fight: " .. calmAt .. " / " .. calmEnd)
        check(fightAt == calmAt and fightEnd == calmEnd,
            case[1] .. " picked in a fight: the same at once (" .. fightAt .. ") and the same when it is over (" .. fightEnd .. ")")
    end
    check(#W.errors == said, "and the game refused nothing in those fights")
    -- Reset in a fight as out of one, from a flyout with the last one used on for it
    for _, fight in ipairs({ false, true }) do
        fresh()
        F.SetShowsLast(record, true)
        if fight then
            fire("PLAYER_REGEN_DISABLED")
            W.combat = true
        end
        open()
        hit(Icon.reset)
        flushAll()
        check(record.showLast == nil and look() == 101 and not face():IsShown(),
            "Reset " .. (fight and "in a fight" or "out of a fight") .. ": the flyout goes by the default, and its button is its own")
        W.combat = false
        if fight then
            fire("PLAYER_REGEN_ENABLED")
            for _ = 1, 4 do flushAll() end
        end
    end
    fresh()

    -- a row too long for the window is drawn smaller as a whole, and still ends inside it
    local function long(n)
        local flyout = { main = { kind = "spell", id = 9001 }, entries = {} }
        for i = 1, n do flyout.entries[i] = { kind = "spell", id = 9000 + i } end
        Icon.Open(flyout)
        local strip, last = row.strip, row.buttons[n]
        local gap = row.buttons[2].point[4] - row.buttons[1].point[4] - 36
        local right = (strip.scale or 1) * (last.point[4] + 36)
        window:CancelButton_OnClick()
        return strip.scale or 1, gap, right, row.buttons[1].point[4] - 36 - gap
    end
    local scale, gap, right, apart = long(8)
    check(scale == 1 and gap == 12 and apart == 20 and right <= 476,
        "eight icons and the last one used stand at full size with the usual gap: " .. gap)
    scale, gap, right, apart = long(10)
    check(scale == 1 and gap < 12 and gap >= 4 and apart == 20 and right <= 476 + 0.001,
        "ten stand closer together, at full size still: a gap of " .. gap)
    scale, gap, right, apart = long(12)
    check(scale < 1 and scale > 0.8 and gap == 4 and apart == 20 and right <= 476 + 0.001 and right > 470,
        ("twelve are drawn smaller as a whole (%.2f) and end inside the window (%.1f of 476)"):format(scale, right))
    open()
    check(row.strip.scale == 1 and row.buttons[2].point[4] - row.buttons[1].point[4] - 36 == 12,
        "and a short row after it stands at full size again")
    window:CancelButton_OnClick()
end

print("the last one used on the flyout's bar button")
do
    -- Show last used.
    local F = NS.Flyouts
    local unit = F.Units()[one]
    check(not F.ShowLast(), "off as shipped")
    tap("1"); tap("3")
    check(W.casts[#W.casts] == "spell:502" and not face():IsShown(), "off, a pick leaves the bar button as it was")
    check(F.SetShowLast(true) == true, "turned on")
    flushAll()
    check(face():IsShown() and face().texture == 502 and face().parent == host,
        "on, the bar button shows the icon picked last, one picked before it was turned on too")
    W.combat = true
    tap("1"); tap("2")
    check(W.casts[#W.casts] == "spell:501" and face().texture == 501, "in a fight a pick changes it at once")
    W.combat = false
    W.cooling[501] = { startTime = W.clock, duration = 8, isEnabled = true, modRate = 1 }
    fire("SPELL_UPDATE_COOLDOWN")
    drawn()
    check(unit.lastCool:IsShown() and unit.lastCool.sweep ~= nil and host.cooldown:GetAlpha() == 0
        and host.Count:GetAlpha() == 0, "the cooldown of the one shown sweeps over it; the button's own sweep and "
        .. "number, which are of what its slot holds, are out of sight")
    W.cooling[501] = nil
    fire("SPELL_UPDATE_COOLDOWN")
    drawn()
    check(unit.lastCool.sweep == nil, "and the sweep ends with that cooldown")
    -- Cooldown events come many a second: placing the sweep or asking the cooldown per event is too much.
    do
        local asked, set = 0, 0
        local ask, clear = C_Spell.GetSpellCooldownDuration, unit.lastCool.ClearAllPoints
        C_Spell.GetSpellCooldownDuration = function(id, ...)
            if id == 501 then asked = asked + 1 end
            return ask(id, ...)
        end
        unit.lastCool.ClearAllPoints = function(...)
            set = set + 1
            return clear(...)
        end
        W.cooling[501] = { startTime = W.clock, duration = 8, isEnabled = true, modRate = 1 }
        fire("SPELL_UPDATE_USABLE")
        fire("SPELL_UPDATE_COOLDOWN")
        fire("ACTIONBAR_UPDATE_COOLDOWN")
        local before = asked
        drawn()
        check(before == 0 and asked == 1 and unit.lastCool.sweep ~= nil,
            ("three such words in one frame: the game is asked for the cooldown once, as the frame is drawn, and the "
            .. "sweep is on: asked %d times before it, %d in all"):format(before, asked))
        check(set == 0, "and the sweep, where it is already, is not set there anew: " .. set .. " times")
        asked = 0
        drawn()
        drawn()
        check(asked == 0, "a frame with no such word asks nothing: " .. asked)
        W.cooling[501] = nil
        fire("SPELL_UPDATE_COOLDOWN")
        drawn()
        check(asked == 1 and unit.lastCool.sweep == nil, "the next word is answered in its own frame: the sweep is over")
        C_Spell.GetSpellCooldownDuration, unit.lastCool.ClearAllPoints = ask, nil
        -- with a flyout open its icons are done once for the frame too
        local icons = 0
        C_Spell.GetSpellCooldownDuration = function(id, ...)
            if id == 502 then icons = icons + 1 end
            return ask(id, ...)
        end
        mouse(host)
        icons = 0
        fire("SPELL_UPDATE_USABLE")
        fire("SPELL_UPDATE_COOLDOWN")
        fire("ACTIONBAR_UPDATE_COOLDOWN")
        drawn()
        check(unit.menu:IsShown() and icons == 1,
            "an open flyout's icons are done once for three such words in one frame: " .. icons)
        mouse(host)
        C_Spell.GetSpellCooldownDuration = ask
    end
    -- Last-used sweep as on the bar: no bling or edge, cleared with no cooldown (ActionButton.lua).
    do
        check(unit.lastCool.bling == false,
            "the sweep over the last one used draws no star at a cooldown's end, as the button's own draws none")
        check(unit.lastCool.edge == false, "and no line going round")
        local flyout = unit.flyout
        local was, ask = flyout.last, C_Item.GetItemCooldown
        local item = { kind = "item", id = 701 }
        flyout.entries[#flyout.entries + 1] = item
        flyout.last = item
        fire("BAG_UPDATE_COOLDOWN")
        drawn()
        check(unit.lastCool:IsShown() and unit.lastCool.sweep == nil,
            "an item with no cooldown as the last one used: its sweep is cleared, not given a cooldown of nought")
        C_Item.GetItemCooldown = function() return W.clock, 30, 1 end
        fire("BAG_UPDATE_COOLDOWN")
        drawn()
        check(unit.lastCool.sweep ~= nil and unit.lastCool.sweep[2] == 30, "on cooldown, its sweep has that time")
        C_Item.GetItemCooldown = ask
        fire("BAG_UPDATE_COOLDOWN")
        drawn()
        check(unit.lastCool.sweep == nil, "and is cleared again when the cooldown is over")
        -- A macro using an item ("/use 13") shows that item's cooldown, as the game's bar does.
        do
            local hadMacros, hadItem = W.macros, W.macroItem
            W.macros, W.macroItem = { Trinket = { 135, "/use 13" } }, { ["/use 13"] = 7013 }
            fire("UPDATE_MACROS")
            local trinket = { kind = "macro", id = "Trinket", text = "/use 13" }
            flyout.entries[#flyout.entries + 1] = trinket
            flyout.last = trinket
            C_Item.GetItemCooldown = function(id)
                if id == 7013 then return W.clock, 90, 1 end
                return 0, 0, 1
            end
            fire("BAG_UPDATE_COOLDOWN")
            drawn()
            local swept = unit.lastCool.sweep
            C_Item.GetItemCooldown = ask
            flyout.entries[#flyout.entries] = nil
            flyout.last = flyout.entries[#flyout.entries]
            W.macros, W.macroItem = hadMacros, hadItem
            fire("UPDATE_MACROS")
            fire("BAG_UPDATE_COOLDOWN")
            drawn()
            check(swept ~= nil and swept[2] == 90,
                "a macro that uses an item (a trinket's /use 13) has that item's sweep, as the game's bar shows it")
        end
        flyout.entries[#flyout.entries] = nil
        flyout.last = was
        fire("SPELL_UPDATE_COOLDOWN")
        drawn()
    end
    W.tip = nil
    GameTooltip:SetOwner(host, "ANCHOR_RIGHT")
    GameTooltip:SetAction(1)
    check(W.tip ~= nil and W.tip.id == 501, "its tooltip is the tooltip of the one shown")
    GameTooltip:Hide()
    F.Apply()
    flushAll()
    check(face().texture == 501, "and the one shown lasts through a laying out")
    check(F.SetShowLast(false) == true, "turned off")
    flushAll()
    check(not face():IsShown() and not unit.lastCool:IsShown() and host.cooldown:GetAlpha() == 1
        and host.Count:GetAlpha() == 1, "off, the button is its own again, its sweep and number given back")
    W.tip = nil
    GameTooltip:SetOwner(host, "ANCHOR_RIGHT")
    GameTooltip:SetAction(1)
    check(W.tip == nil, "and so is its tooltip")
    GameTooltip:Hide()
end

print("an icon's frame hugs the icon, as on the game's own flyout")
do
    local Art = NS.Art
    for i = 1, 4 do
        local e = entry(one, i)
        for _, kind in ipairs({ "artNormal", "artPushed" }) do
            local art = e[kind]
            local own = C_Texture.GetAtlasInfo(art.atlas)
            -- the ring's drawn size: its share of the piece, at the size the piece is drawn
            local ringW, ringH = art.w * RING_W / own.width, art.h * RING_H / own.height
            check(ringW - Art.ICON < 2 and ringH - Art.ICON < 2 and ringW >= Art.ICON and ringH >= Art.ICON,
                ("icon %d %s: the ring is %.1f by %.1f on a %d icon, not hanging off it"):format(i, kind, ringW, ringH, Art.ICON))
        end
        check(e.artNormal.atlas == Art.NAMES.frame and e.artNormal.w == Art.FRAME, "icon " .. i .. " wears the row frame at 35")
        check(e.artHighlight.w == Art.OVER_W and e.artHighlight.h == Art.OVER_H, "icon " .. i .. " highlights at the ring's size")
        check(e.back ~= nil and e.back.atlas == Art.NAMES.back, "icon " .. i .. " has the game's dark slot under it")
        check(e.key.color ~= nil and e.key.color[1] == 0.8, "icon " .. i .. " writes its key in the gray of the game's bar keys")
    end
    check(NS.Drop.pop == nil or NS.Drop.pop.frame.atlas == Art.NAMES.frame, "the drop slot wears the same frame")
end

print("the pad buttons by place: the D-pad together, the face buttons past it")
do
    local function pads(way, n) return table.concat(NS.Flyouts.PadsFor(way, n), " ") end
    check(pads("UP", 2) == "PADDDOWN PADDUP", "two icons opening upward: down by the button, up above it")
    check(pads("UP", 3) == "PADDDOWN PADDRIGHT PADDUP" and pads("UP", 4) == "PADDDOWN PADDLEFT PADDRIGHT PADDUP",
        "three and four: left and right between down and up")
    check(pads("UP", 5) == "PADDDOWN PADDLEFT PADDRIGHT PADDUP PAD4",
        "five: the D-pad keeps the four places by the button, the fifth icon takes a face button")
    check(pads("UP", 6) == "PADDDOWN PADDLEFT PADDRIGHT PADDUP PAD4 PAD3", "six: the two past the D-pad take the face buttons")
    check(pads("DOWN", 5) == "PADDUP PADDRIGHT PADDLEFT PADDDOWN PAD4", "opening downward: up by the button, down the fourth")
    check(pads("RIGHT", 5) == "PADDLEFT PADDUP PADDDOWN PADDRIGHT PAD4" and pads("LEFT", 6) == "PADDRIGHT PADDDOWN PADDUP PADDLEFT PAD4 PAD3",
        "opening sideways: left and right at the ends of the four")
    local together = true
    for _, way in ipairs({ "UP", "DOWN", "LEFT", "RIGHT" }) do
        for n = 1, 6 do
            local list, seenFace = NS.Flyouts.PadsFor(way, n), false
            for _, button in ipairs(list) do
                local face = button == "PAD4" or button == "PAD3"
                -- a D-pad direction after a face button would have the face button between D-pad icons
                if seenFace and not face then together = false end
                seenFace = seenFace or face
            end
            together = together and #list == n
        end
    end
    check(together, "whatever the way and the count, no face button sits between two D-pad icons")
end

print("pad symbols on the icons: only while the pad is the input in use")
local function label(i) return entry(one, i).key.text end
local function symbol(i) return (label(i) or ""):find("|A", 1, true) ~= nil end
check(label(1) == "1" and label(2) == "2" and label(4) == "4", "no controller: each icon shows its key")
-- Key text box as on the bar (UpdateHotkeys): width less 8, 10 high, right-aligned, cut at the edge.
-- Scaled with the text, which is drawn as the bar button's own, scaled to the icon.
local function boxed(icon)
    local s = NS.Art.ICON / NS.Art.BUTTON
    return math.abs(icon.key.w - (icon:GetWidth() - 8 * s)) < 0.001 and math.abs(icon.key.h - 10 * s) < 0.001
end
do
    local icon = entry(one, 1)
    check(boxed(icon) and icon.key.justify == "RIGHT",
        "an icon's key stands in the game's own box for it, the bar's, scaled to the icon: the icon's width less 8, "
            .. "10 high, set to the right: " .. tostring(icon.key.w) .. " by " .. tostring(icon.key.h) .. ", "
            .. tostring(icon.key.justify))
end
-- plugged in and never touched: the game's bars keep showing keys
W.pad = 1
fire("GAME_PAD_CONNECTED")
check(label(1) == "1" and label(4) == "4", "a controller plugged in but idle: still the keys, as on the game's bars")
mouse(host)
check(menu:IsShown() and label(1) == "1", "and still the keys on an open flyout")
mouse(host)
W.padInUse = true
fire("GAME_PAD_ACTIVE_CHANGED", true)
check(label(4) == "|A:Gamepad_Ltr_Up:11:11|a" and label(1):find("Gamepad_Gen_PADDDOWN", 1, true) ~= nil,
    "the controller picked up: the top icon shows D-pad up and the one by the button D-pad down, as symbols")
check(label(3):find("PADDRIGHT", 1, true) ~= nil and label(2):find("PADDLEFT", 1, true) ~= nil,
    "the icons between take right and left")
check(entry(one, 4).key.w == 0 and entry(one, 4).key.h == 0, "a pad's symbol is a picture, and keeps its own size")
for i = 1, 6 do
    local text = label(i) or ""
    check(text == "" or #text == 1 or text:find("|A", 1, true) ~= nil, "label " .. i .. " is a symbol or a key, never words")
end
W.padInUse = false
fire("GAME_PAD_ACTIVE_CHANGED", false)
check(label(1) == "1", "back on keyboard and mouse: the keys again")
check(boxed(entry(one, 1)), "in their box again")
-- the game switched and no word of it came: nothing stays stuck past the next showing
W.padInUse = true
mouse(host)
check(menu:IsShown() and symbol(1), "the pad in use with no word from the game: an opening flyout shows symbols all the same")
W.padInUse = false
mouse(host); mouse(host)
check(menu:IsShown() and label(1) == "1", "and keys the same way once the keyboard is back")
mouse(host)
W.padInUse = true
W.padOff = true
fire("GAME_PAD_ACTIVE_CHANGED", true)
check(label(1) == "1", "the controller turned off in the game's settings: keys")
W.padOff = nil
-- no command with a key and a pad button both: the game's last word decides
W.base.PAD1 = nil
fire("UPDATE_BINDINGS")
fire("GAME_PAD_ACTIVE_CHANGED", true)
check(symbol(1), "no command to tell by: the game saying the pad is in use shows symbols")
fire("GAME_PAD_ACTIVE_CHANGED", false)
check(label(1) == "1", "and its saying otherwise shows keys")
W.base.PAD1 = "JUMP"
W.padInUse = false
fire("UPDATE_BINDINGS")
W.pad = nil
fire("GAME_PAD_DISCONNECTED")
check(label(1) == "1", "controller unplugged: the keys again")

print("the icons show cooldown and power as bar buttons do")
local function sweep(i) return entry(one, i).cooldown.sweep end
local function tint(i)
    local c = entry(one, i).icon.color
    return c and table.concat(c, ",")
end
mouse(host)
check(sweep(1) == nil and sweep(2) == nil and tint(2) == "1,1,1", "ready: no sweep, full color")
W.gcd = { startTime = 100, duration = 1.5, isActive = true, modRate = 1 }
fire("SPELL_UPDATE_COOLDOWN")
drawn()
check(sweep(1) and sweep(1)[1] == 100 and sweep(1)[2] == 1.5 and sweep(4) and sweep(4)[2] == 1.5,
    "the global cooldown sweeps every icon")
W.gcd = nil
W.cooling[502] = { startTime = 100, duration = 30, isActive = true, modRate = 1 }
fire("SPELL_UPDATE_COOLDOWN")
drawn()
check(sweep(1) == nil and sweep(3) and sweep(3)[2] == 30, "after it only the spell on cooldown keeps its sweep")
W.short[501], W.unusable[503] = true, true
fire("SPELL_UPDATE_USABLE")
drawn()
check(tint(2) == "0.5,0.5,1" and tint(4) == "0.4,0.4,0.4" and tint(1) == "1,1,1",
    "short of power dims blue, unusable gray, the rest stay full")
-- An untalented spell draws gray, as on the game's bar, and in full color once learned.
do
    W.unlearned = { [502] = true }
    fire("SPELLS_CHANGED")
    drawn()
    local without = tint(3)
    W.unlearned = nil
    fire("SPELLS_CHANGED")
    drawn()
    check(without == "0.4,0.4,0.4" and tint(3) == "1,1,1" and tint(1) == "1,1,1",
        "a spell the character has not got is gray, as on the game's bar, and full again once it has it: "
        .. tostring(without) .. " then " .. tostring(tint(3)))
end
mouse(host)
W.short[501] = nil
mouse(host)
check(tint(2) == "1,1,1" and sweep(3) and sweep(3)[2] == 30, "an opening flyout shows the state as it is then")
check(sweep(3).object == true, "the sweep is fed the client's duration object, which works in a fight too")
-- a client without that object: a number it hides is never handed to the sweep
local SECRET, object = {}, C_Spell.GetSpellCooldownDuration
issecretvalue = function(v) return v == SECRET end
C_Spell.GetSpellCooldownDuration = nil
W.cooling[501] = { startTime = SECRET, duration = SECRET, isActive = true, modRate = SECRET }
fire("SPELL_UPDATE_COOLDOWN")
drawn()
check(sweep(2) == nil and NS.Flyouts.hid.cooldown == true and #W.caught == 0,
    "a hidden cooldown number is never passed on: no sweep, and no error")
C_Spell.GetSpellCooldownDuration = object
issecretvalue = nil
mouse(host)
W.cooling, W.short, W.unusable = {}, {}, {}

print("the icons show range as bar buttons do")
do
    local RED, KEY, FULL = "1,0.1,0.1", "0.8,0.8,0.8", "1,1,1"
    local function keyColor(i)
        local c = entry(one, i).key.color
        return c and table.concat(c, ",")
    end
    local function gray(i) return entry(one, i).icon.gray == true end
    -- frames drawn with no event: a third of a second of them
    local function drawn()
        C_Timer.After(0, function() end)
        flushAll()
    end
    -- a client whose bars tint a usable button out of range, icon and all, as some are set up to
    local function barsTint(r, g, b, grayed)
        for slot = 1, 3 do
            local button = W.frames["ActionButton" .. slot]
            local far = IsActionInRange(slot) == false and C_ActionBar.IsUsableAction(slot)
            if far and r then
                button.icon:SetVertexColor(r, g, b)
                button.icon:SetDesaturated(grayed)
            else
                button.icon:SetVertexColor(1, 1, 1)
                button.icon:SetDesaturated(false)
            end
        end
    end
    local caught = #W.caught
    mouse(host)
    check(menu:IsShown() and keyColor(2) == KEY and tint(2) == FULL and label(2) == "2",
        "no target: every key in its gray, every icon in full color")
    -- a target the first drop does not reach
    W.target, W.far = true, { [501] = true }
    fire("PLAYER_TARGET_CHANGED")
    drawn()
    check(keyColor(2) == RED and keyColor(1) == KEY and keyColor(3) == KEY and label(2) == "2",
        "out of range of the target that icon's key goes red, as a bar button's does; the others stay")
    check(tint(2) == FULL and not gray(2) and NS.Flyouts.FarTint() == nil,
        "its icon is left as it is while no bar button has shown what the bars do out of range")
    -- the player walks: no event tells of it, the open flyout asks by itself
    W.far = { [502] = true }
    drawn()
    check(keyColor(2) == KEY and keyColor(3) == RED, "moved, with no event: the keys follow within a moment")
    -- the game's own bars: a button out of range keeps its icon, and so do the flyout's
    W.far = { [101] = true, [501] = true }
    barsTint()
    drawn()
    check(NS.Flyouts.FarTint() == false and keyColor(1) == RED and keyColor(2) == RED and tint(1) == FULL and tint(2) == FULL,
        "bars that leave an icon alone out of range: the flyout's icons are left alone too, the keys red")
    -- bars set up to tint the whole icon: the flyout's icons take that very tint
    barsTint(1, 0.3, 0.1, true)
    drawn()
    check(tint(1) == "1,0.3,0.1" and tint(2) == "1,0.3,0.1" and gray(1) and gray(2),
        "bars that tint the whole icon out of range: the flyout's icons out of range take the same tint: "
        .. tostring(tint(2)))
    check(tint(3) == FULL and not gray(3) and keyColor(3) == KEY, "an icon in range keeps its color")
    -- the game's own dimming stays on top: an icon that cannot be used shows that, not the range
    W.unusable[501] = true
    fire("SPELL_UPDATE_USABLE")
    drawn()
    check(tint(2) == "0.4,0.4,0.4" and not gray(2) and keyColor(2) == RED,
        "an icon that cannot be used keeps the game's gray, with its key red")
    W.unusable[501] = nil
    fire("SPELL_UPDATE_USABLE")
    drawn()
    check(tint(2) == "1,0.3,0.1" and gray(2), "usable again and still out of range: the tint again")
    -- a bar button between two looks, gray from the game's own dimming, teaches nothing
    W.frames.ActionButton1.icon:SetVertexColor(0.4, 0.4, 0.4)
    W.frames.ActionButton1.icon:SetDesaturated(false)
    drawn()
    check(tint(2) == "1,0.3,0.1", "a bar button caught in the game's own gray is not taken for the bars' range tint")
    barsTint(1, 0.3, 0.1, true)
    -- the flyout's own button in range, another icon not: the tint the bars showed is kept
    W.far = { [501] = true }
    barsTint(1, 0.3, 0.1, true)
    drawn()
    check(tint(1) == FULL and not gray(1) and keyColor(1) == KEY and tint(2) == "1,0.3,0.1",
        "back in range an icon is in full color with its key gray, the one still out of range tinted")
    -- an ability that asks no range
    W.rangeless = { [501] = true }
    drawn()
    check(tint(2) == FULL and not gray(2) and keyColor(2) == KEY, "an ability that asks no range shows none")
    W.rangeless = nil
    -- an icon with no key: the game's dot stands for its range, gray in range and red out of it
    local key = entry(one, 2).key
    key:SetText("")
    drawn()
    check(key.text == RANGE_INDICATOR and keyColor(2) == RED, "an icon with no key shows the game's range dot, red out of range")
    W.far = {}
    drawn()
    check(key.text == RANGE_INDICATOR and keyColor(2) == KEY, "in range the dot is gray")
    W.target = nil
    fire("PLAYER_TARGET_CHANGED")
    drawn()
    check(key.text == "", "and with no target there is no dot")
    key:SetText("2")
    -- the bars' tint taken away (the bars' look changed): seen plain a few times, the flyout drops it
    W.target, W.far = true, { [101] = true, [501] = true }
    barsTint()
    fire("PLAYER_TARGET_CHANGED")
    drawn()
    check(tint(2) == "1,0.3,0.1", "one plain look at a bar button does not drop the tint")
    drawn()
    drawn()
    check(tint(1) == FULL and tint(2) == FULL and not gray(2) and keyColor(2) == RED,
        "bars seen plain out of range again and again: the flyout's icons are plain again, the keys red")
    barsTint(1, 0.3, 0.1, true)
    drawn()
    check(tint(2) == "1,0.3,0.1", "and tinted again when the bars are")
    -- a value the client hides is never compared: no red, no error
    local SECRET = {}
    issecretvalue = function(v) return v == SECRET end
    W.hideRange = SECRET
    drawn()
    check(#W.caught == caught and NS.Flyouts.hid.range == true and keyColor(2) == KEY and tint(2) == FULL,
        "a range the client hides is never read: the icon shows none, and nothing breaks")
    W.hideRange, issecretvalue = nil, nil
    NS.Flyouts.hid.range = false
    -- in a fight the same
    W.combat = true
    drawn()
    check(keyColor(2) == RED and tint(2) == "1,0.3,0.1" and #W.caught == caught, "in a fight the range shows the same")
    W.combat = false
    -- Whom the cast lands on is who the range is asked of. The flyout's 501 is for a friend, 502 for a foe, 101 the
    -- button's own.
    local helpful, harmful = C_Spell.IsSpellHelpful, C_Spell.IsSpellHarmful
    C_Spell.IsSpellHelpful = function(id) return id == 501 end
    C_Spell.IsSpellHarmful = function(id) return id == 502 end
    W.far = { [101] = true, [501] = true, [502] = true }
    local function keys()
        drawn()
        return (keyColor(2) == RED and "far" or "near") .. " " .. (keyColor(3) == RED and "far" or "near")
    end
    local plain = keys()
    W.modHeld = { SELFCAST = true }
    local self = keys()
    W.modHeld = { FOCUSCAST = true }
    local noFocus = keys()
    W.focusUnit, W.farOf = "focus", { focus = { [502] = true } }
    local focus = keys()
    W.modHeld = nil
    local after = keys()
    check(plain == "far far" and self == "near far" and noFocus == "far far" and focus == "near far"
        and after == "far far", ("the Self Cast key held, a helpful icon's range is the player's; the Focus Cast key, "
        .. "the focus's; let go, the target's again (%s | %s | %s | %s | %s)"):format(plain, self, noFocus, focus, after))
    W.focusUnit, W.farOf = nil, nil
    -- Mouseover Cast: the friend or the foe under the mouse, before the Self Cast key, as the game has it
    local cvars = W.cvars
    W.cvars = { enableMouseoverCast = "1" }
    NS.Flyouts.CastSettings()
    W.mouseover, W.mouseoverFriend = "friend", true
    local friend = keys()
    W.farOf = { mouseover = { [501] = true } }
    local friendFar = keys()
    W.modHeld = { SELFCAST = true }
    local both = keys()
    W.modHeld, W.farOf = nil, nil
    W.modKeys = { MOUSEOVERCAST = "ALT" }
    NS.Flyouts.CastSettings()
    local keyed = keys()
    W.modHeld = { MOUSEOVERCAST = true }
    local held = keys()
    W.modHeld, W.modKeys = nil, nil
    W.mouseover, W.mouseoverFriend = nil, nil
    local gone = keys()
    W.cvars = cvars
    NS.Flyouts.CastSettings()
    check(friend == "near far" and friendFar == "far far" and both == "far far" and keyed == "far far"
        and held == "near far" and gone == "far far", ("Mouseover Cast on, the friend under the mouse is who a helpful "
        .. "icon's range is asked of, with its key held where it wants one (%s | %s | %s | %s | %s | %s)"):format(friend,
        friendFar, both, keyed, held, gone))
    C_Spell.IsSpellHelpful, C_Spell.IsSpellHarmful = helpful, harmful
    W.far = { [101] = true, [501] = true }
    drawn()
    -- shut and opened: right at once
    mouse(host)
    W.far = { [502] = true }
    barsTint(1, 0.3, 0.1, true)
    mouse(host)
    check(keyColor(2) == KEY and tint(2) == FULL and not gray(2) and keyColor(3) == RED and tint(3) == "1,0.3,0.1",
        "an opening flyout shows the range as it is then")
    mouse(host)
    check(not menu:IsShown() and #W.caught == caught, "none of it raised an error")
    W.target, W.far = nil, nil
    barsTint()
end
-- an error while drawing must not stop the flyout working
W.breakDrawing = true
mouse(host)
check(menu:IsShown() and #W.caught == 1 and GetBindingAction("2", true):find("FallensFlyoutsEntry"),
    "an error in drawing is reported, and the flyout still opens with its keys")
tap("2")
check(W.casts[#W.casts] == "spell:501" and not menu:IsShown(), "and a pick still casts and shuts it")
W.breakDrawing, W.caught = nil, {}

print("holding the flyout's key keeps it open")
before = #W.casts
press("E")
check(menu:IsShown(), "pressed, it opens")
tap("2"); tap("2"); tap("3")
check(#W.casts == before + 3 and menu:IsShown(), "held, every pick casts and it stays open")
release("E")
check(not menu:IsShown() and GetBindingAction("2", true) == "ACTIONBUTTON2", "let go, it shuts and the keys go back")
tap("E")
check(menu:IsShown(), "a tap opens it and it stays for a pick")
tap("2")
check(not menu:IsShown(), "and after a tap a pick shuts it, as before")
press("E"); release("E"); press("E"); release("E")
check(not menu:IsShown(), "a held press with no pick, let go, leaves it open; the next press shuts it")
press("CTRL-6")
check(menu:IsShown() and GetBindingAction("CTRL-2", true):find("FallensFlyoutsEntry"),
    "a key with a modifier: the number keys work under that modifier while it is held")
tap("CTRL-2"); tap("CTRL-2")
check(W.casts[#W.casts] == "spell:501" and menu:IsShown(), "so picks land while Ctrl is still down")
release("CTRL-6")
check(not menu:IsShown() and GetBindingAction("CTRL-2", true) == "", "let go, it shuts and Ctrl with a number is free again")
press("1"); release("1")
tap("2")
check(not menu:IsShown(), "opened by a tap of a key that is itself a pick, a pick shuts it, as after any tap")
-- The opener key, also the first icon's key, held down keeps the flyout open for repeated casts.
before = #W.casts
press("1")
check(menu:IsShown() and GetBindingAction("1", true) == "CLICK FallensFlyoutsOpener" .. one .. ":own1"
    and GetBindingAction("2", true):find("FallensFlyoutsEntry") ~= nil,
    "held, a key that is one of the flyout's own picks stays the opener's while it is down; the other picks are bound")
tap("2"); tap("3"); tap("2")
check(#W.casts == before + 3 and menu:IsShown(), "so every pick casts and the flyout stays open while that key is held")
release("1")
check(not menu:IsShown() and GetBindingAction("2", true) == "ACTIONBUTTON2", "let go, it shuts and the keys go back")
-- held and let go with nothing picked: it stays open, and the key is its own icon's from then on
press("1"); release("1")
check(menu:IsShown() and GetBindingAction("1", true) == "CLICK FallensFlyoutsEntry" .. one .. "_1:Key",
    "let go with nothing picked, it stays open and that key is its icon's key again")
before = #W.casts
tap("1")
check(#W.casts == before + 1 and W.casts[#W.casts] == "spell:101" and not menu:IsShown(),
    "pressed again it casts its own icon and shuts the flyout: " .. tostring(W.casts[#W.casts]))
-- in a fight too, where nothing can be bound from outside
W.combat = true
press("1"); tap("2"); tap("2")
check(menu:IsShown(), "in a fight a held key of that kind keeps it open through its picks too")
release("1")
check(not menu:IsShown(), "and letting go shuts it")
W.combat = false
W.combat = true
press("E"); tap("2"); tap("2")
check(menu:IsShown(), "in a fight held picks keep it open too")
release("E")
check(not menu:IsShown(), "and letting go shuts it")
W.combat = false

print("the settings page")
check(SlashCmdList.FALLENSFLYOUTS ~= nil and SLASH_FALLENSFLYOUTS1 == "/ff" and SLASH_FALLENSFLYOUTS2 == "/flyouts",
    "/ff and /flyouts open it")
local page, rows = NS.ProfileUI.panel, SettingsPanel.Container.SettingsList
page:Show()
flushAll()
check(W.cursorRead == page and rows.smartNavigationIgnored == true,
    "with a controller the game's cursor is told to read the page, and its own rows under it are set aside")
page:Hide()
check(rows.smartNavigationIgnored == nil, "leaving the page gives the game's rows back")

print("the settings page scrolls: nothing it holds is drawn outside the game's window")
do
    local scroll, content = page.scroll, page.content
    check(scroll ~= nil and scroll.otype == "ScrollFrame" and scroll.parent == page and scroll.scrollChild == content
        and content.parent == scroll, "the page holds a scroll frame, and what scrolls in it")
    -- (its top is moved down for the search box as the page comes up: the last word on each corner counts)
    local corners = {}
    for _, one in ipairs(scroll.points) do corners[one[1]] = one end
    local low, high = corners.BOTTOMRIGHT, corners.TOPLEFT
    check(low ~= nil and low[2] == page and low[3] == "BOTTOMRIGHT" and low[4] < 0 and low[5] == 0
        and high[2] == page and high[4] == 0 and high[5] == -30,
        "the scroll frame ends at the page's own bottom, with room at the right for the bar, and at its top for the "
        .. "search box")
    check(page.bar ~= nil and page.bar.template == "MinimalScrollBar" and scroll.bar == page.bar
        and page.bar.hideIfUnscrollable == true, "with the game's own scroll bar, there only when there is somewhere to scroll to")
    -- every button, check box, slider and list of the page is inside what scrolls: the game cuts those off
    -- at the scroll frame's edge
    local inside, outside = 0, {}
    for _, f in ipairs(W.all) do
        local up, through, found = f.parent, false, f == NS.Search.box or f == NS.Search.list or f == page.resetAll
        while up and up ~= page do
            if up == content then through = true end
            found = found or up == NS.Search.list
            up = up.parent
        end
        if up == page and f ~= scroll and f ~= page.bar and not found then
            if through or f.parent == content then
                inside = inside + 1
            elseif f ~= content then
                outside[#outside + 1] = tostring(f.otype) .. " " .. tostring(f.text or f.label or "")
            end
        end
    end
    check(inside >= 12 and #outside == 0, ("all %d of the page's controls are inside it; outside: %s"):format(inside,
        table.concat(outside, ", ")))
    -- it scrolls as far as its lowest line, the foot of the list of flyout keys
    local last = page.arrange.foot
    content.rect, last.rect = { 0, 500, 1000, 999 }, { 0, 20, 300, 280 }
    scroll.h = 500
    NS.ProfileUI.Fit()
    check(content.h == 1000 - 280 + 16 and scroll:GetVerticalScrollRange() == content.h - 500,
        ("what scrolls is as tall as the page's content, down to its lowest line: %s"):format(tostring(content.h)))
    content.rect, last.rect = nil, nil
end

print("keys inside a flyout are set the game's own ways: the page has no Set Keys")
do
    local found = {}
    for _, f in ipairs(W.all) do
        local text = tostring(f.text or "") .. " " .. tostring(f.label or "")
        if text:find("Set Keys", 1, true) or text:find("Keys inside a flyout", 1, true) then found[#found + 1] = text end
    end
    check(page.keys == nil and #found == 0, "no Set Keys button and no heading for it: " .. table.concat(found, ", "))
    check(NS.Keys.Start == nil and StaticPopupDialogs.FALLENSFLYOUTS_KEYS == nil, "and no key setting window of the addon's own")
end

print("flyout size, on the game's own stepper slider")
do
    -- Size slider: the game's stepper slider, a match-base-size button, a background box and its opacity.
    local base = menu.scale
    local slider = page.slider
    check(slider.template == "MinimalSliderWithSteppersTemplate" and page.smaller == nil and page.larger == nil,
        "the size is the game's slider with a stepper at each end, and no Smaller or Larger button")
    check(entry(one, 1).w == 30 and entry(one, 1).h == 30, "by default the icons are the game's own flyout size, 30 wide")
    check(slider:GetValue() == 100 and slider.RightText.text == "100%", "the size slider starts at 100%, said at its right")
    -- A size relays every flyout: the slider shows each step, and the layout waits until it rests.
    local laid = 0
    NS.Flyouts.Watch(function(what) if what == "laid" then laid = laid + 1 end end)
    local function rest() for _ = 1, 3 do flushAll() end end
    rest()
    local before = laid
    for _, step in ipairs({ 110, 120, 130, 140, 150 }) do slider:SetValue(step) end
    local dragged = laid == before and NS.Profiles.Data().size == nil and slider.RightText.text == "150%"
        and slider:GetValue() == 150
    rest()
    check(dragged and laid == before + 1,
        ("dragged over five steps, the slider says each and nothing is laid out; rested, the flyouts are laid out "
        .. "once (%d times)"):format(laid - before))
    check(math.abs(menu.scale - base * 1.5) < 0.001 and NS.Profiles.Data().size == 1.5 and slider.RightText.text == "150%",
        "at 150% a flyout is half again as big, and the profile keeps it")
    slider.Forward.scripts.OnClick(slider.Forward)
    rest()
    check(slider:GetValue() == 155 and NS.Profiles.Data().size == 1.55, "its right stepper steps it up")
    slider.Back.scripts.OnClick(slider.Back)
    rest()
    check(slider:GetValue() == 150 and NS.Profiles.Data().size == 1.5, "and its left stepper down")
    -- the page put away before the slider has rested: the size it came to is not lost
    slider:SetValue(160)
    page.scripts.OnHide(page)
    local kept = NS.Profiles.Data().size == 1.6 and math.abs(menu.scale - base * 1.6) < 0.001
    rest()
    slider:SetValue(150)
    rest()
    check(kept and NS.Profiles.Data().size == 1.5, "the page put away before the slider has rested: laid out at the "
        .. "size it had come to")
    W.combat = true
    slider:SetValue(100)
    rest()
    check(math.abs(menu.scale - base * 1.5) < 0.001 and slider:GetValue() == 150, "no size change in a fight")
    W.combat = false
    slider:SetValue(100)
    rest()
    check(math.abs(menu.scale - base) < 0.001 and NS.Profiles.Data().size == nil, "back at 100% it is the game's size again")
    -- the bar's own icon size: an icon of the flyout as large as the bar button's
    page.match.scripts.OnClick(page.match)
    check(math.abs(entry(one, 1).w * menu.scale - host:GetWidth() * host:GetEffectiveScale() / UIParent:GetEffectiveScale())
        < 0.01 and slider:GetValue() == 150,
        ("Match Base Icon Size: its icons as large as the bar button's (%s against %s)"):format(
            tostring(entry(one, 1).w * menu.scale), tostring(host:GetWidth())))
    slider:SetValue(100)
    rest()
    -- the background: shown or not, and how opaque
    local unit = select(2, NS.Flyouts.At(host:GetName()))
    local strip = unit.strip
    local function seen() return strip.first.shown and strip.last.shown end
    check(page.back:GetChecked() and seen() and page.opacity:GetValue() == 100 and strip.first:GetAlpha() == 1,
        "the background is shown and whole to begin with")
    check(pcall(page.back.scripts.OnEnter, page.back) and W.tipLines[1][1] == "Show the flyout background",
        "the background box's tooltip has its name for a title: " .. tostring(W.tipLines[1][1]))
    before = laid
    for _, step in ipairs({ 80, 60, 40 }) do page.opacity:SetValue(step) end
    check(math.abs(strip.first:GetAlpha() - 0.4) < 0.001 and math.abs(strip.last:GetAlpha() - 0.4) < 0.001
        and NS.Profiles.Data().backAlpha == 0.4 and page.opacity.RightText.text == "40%",
        "at 40% the background is that opaque, and the profile keeps it")
    rest()
    check(laid == before, ("its opacity is drawn on the flyouts as they stand: no flyout is laid out for a step of it "
        .. "(%d times)"):format(laid - before))
    page.back.checked = false
    page.back.scripts.OnClick(page.back)
    -- (a setting of a look not in use is not shown; what is under it moves up into its room)
    check(not seen() and NS.Profiles.Data().noBack == true and not page.opacity:IsShown() and not page.alphaLabel:IsShown()
        and page.foot.point[2] == page.back,
        "unticked, no background is drawn, and its opacity is not there: General stands under the box")
    W.combat = true
    page.back.checked = true
    page.back.scripts.OnClick(page.back)
    check(not seen() and not page.back:GetChecked(), "in a fight it does not change, and the box shows it")
    W.combat = false
    page.back.checked = true
    page.back.scripts.OnClick(page.back)
    check(page.opacity:IsShown() and page.alphaLabel:IsShown() and page.foot.point[2] == page.alphaLabel,
        "ticked again, its opacity is back under it, and General under that")
    page.opacity:SetValue(100)
    check(seen() and NS.Profiles.Data().noBack == nil and NS.Profiles.Data().backAlpha == nil and page.opacity:IsSliderEnabled(),
        "ticked again and back at 100%, nothing is kept in the profile: it is how flyouts are")
end

print("an icon's own key inside its flyout")
local mine = NS.Profiles.Data().flyouts[1]
mouse(host)
NS.Flyouts.SetKey(mine, 2, "Q")
check(menu:IsShown() and label(2) == "Q" and GetBindingAction("Q", true):find("Entry" .. one .. "_2", 1, true) ~= nil,
    "a key of its own picks an icon while the flyout is open")
check(GetBindingAction("2", true) == "ACTIONBUTTON2", "and the number it had is the bar's")
tap("Q")
check(W.casts[#W.casts] == "spell:501" and not menu:IsShown(), "pressing it casts and shuts")
check(GetBindingAction("Q", true) == "ACTIONBUTTON2" and W.base.Q == "ACTIONBUTTON2",
    "shut, the key does what it always did: the game's own bindings are never touched")
NS.Flyouts.SetKey(mine, 3, "Q")
check(mine.entries[2].key == nil and mine.entries[3].key == "Q", "given to another icon of the same flyout, it leaves the first")
NS.Flyouts.SetKey(mine, 3, "1")
mouse(host)
check(label(3) == "1" and label(1) ~= "1" and label(1) ~= label(2) and label(2) ~= label(4),
    "an icon given another one's number: the rest move over, no key twice in a flyout")
mouse(host)
NS.Flyouts.SetKey(mine, 3, nil)
check(mine.entries[3].key == nil, "and its own key can be given back")

print("setting keys by hovering: in the game's Quick Keybind Mode")
local top = entry(one, 4)
local quick = QuickKeybindFrame
mouse(host)
-- the icon window's search box had the focus last
W.focus = nil
top.scripts.OnEnter(top)
quick.scripts.OnKeyDown(quick, "R")
check(W.focus == nil and mine.entries[4].key == nil, "out of that mode a hover only shows the tooltip, and a key sets nothing")
W.quick = true
top.scripts.OnEnter(top)
check(W.focus == nil, "in that mode no typing box takes the keyboard: the game's own window has it")
quick.scripts.OnKeyDown(quick, "LSHIFT")
check(mine.entries[4].key == nil, "a modifier alone sets nothing")
W.shiftKey = true
quick.scripts.OnKeyDown(quick, "R")
W.shiftKey = nil
check(mine.entries[4].key == "SHIFT-R" and label(4) == "s-R", "a key the game's window is given becomes the hovered icon's, with its modifier")
check(W.base["SHIFT-R"] == nil and GetBindingAction("SHIFT-R", false) == "", "and the game's own bindings stay as they were")
top.scripts.OnEnter(top)
quick.scripts.OnGamePadButtonDown(quick, "PADRSHOULDER")
check(mine.entries[4].pad == "PADRSHOULDER", "a pad button pressed there becomes its pad button")
top.scripts.OnEnter(top)
quick.scripts.OnKeyDown(quick, "BACKSPACE")
check(mine.entries[4].key == nil and mine.entries[4].pad == nil, "Backspace over the icon gives it its own back")
top.scripts.OnLeave(top)
quick.scripts.OnKeyDown(quick, "T")
check(mine.entries[4].key == nil, "off the icon a key sets nothing")
W.quick = false

print("the game's Cancel in Quick Keybind Mode puts a flyout's own keys back, and its Okay keeps them")
do
    -- Quick Keybind Mode's Cancel restores the flyout keys.
    local function enter()
        W.quick = true
        quick:Show()
        top.scripts.OnEnter(top)
    end
    NS.Flyouts.SetKey(mine, 3, "T")
    local was = label(4)
    enter()
    quick.scripts.OnKeyDown(quick, "R")
    quick.scripts.OnGamePadButtonDown(quick, "PADRSHOULDER")
    check(mine.entries[4].key == "R" and mine.entries[4].pad == "PADRSHOULDER", "a key and a pad button set in the mode")
    quick.scripts.OnKeyDown(quick, "T")
    check(mine.entries[4].key == "T" and mine.entries[3].key == nil, "and a key another icon of the flyout had, taken from it")
    quick.CancelButton.scripts.OnClick(quick.CancelButton)
    check(not KeybindFrames_InQuickKeybindMode() and mine.entries[4].key == nil and mine.entries[4].pad == nil
        and mine.entries[3].key == "T",
        "Cancel: every icon of the flyout has the key and pad button it had before the mode")
    check(label(4) == was and label(3) == "T", "and the open flyout shows them so: " .. tostring(label(4)))
    -- Okay keeps what was set, and a Cancel in the mode entered again does not take it back
    enter()
    quick.scripts.OnKeyDown(quick, "R")
    quick.OkayButton.scripts.OnClick(quick.OkayButton)
    check(mine.entries[4].key == "R", "Okay: the key set in the mode stays")
    enter()
    quick.CancelButton.scripts.OnClick(quick.CancelButton)
    check(mine.entries[4].key == "R", "a later Cancel with nothing changed leaves what Okay kept")
    -- Backspace in the mode gives an icon its own back; Cancel undoes that too
    enter()
    quick.scripts.OnKeyDown(quick, "BACKSPACE")
    check(mine.entries[4].key == nil, "Backspace in the mode takes the icon's own key away")
    quick.CancelButton.scripts.OnClick(quick.CancelButton)
    check(mine.entries[4].key == "R", "and Cancel puts it back")
    top.scripts.OnLeave(top)
    NS.Flyouts.SetKey(mine, 4, nil)
    NS.Flyouts.SetKey(mine, 3, nil)
    W.quick = false
end

print("a mouse button pressed on an icon hovered in Quick Keybind Mode is its key, and casts nothing")
do
    -- Mouse 4 and 5 can be bound: the game's bar buttons take them as keys in that mode, casting nothing.
    local function pressOn(frame, button)
        if frame.scripts.OnMouseDown then frame.scripts.OnMouseDown(frame, button) end
        click(frame, true, button)
        click(frame, false, button)
    end
    if not menu:IsShown() then mouse(host) end
    W.quick = true
    quick:Show()
    top.scripts.OnEnter(top)
    local casts = #W.casts
    pressOn(top, "Button4")
    check(mine.entries[4].key == "BUTTON4" and #W.casts == casts and menu:IsShown(),
        "mouse button 4 pressed on the hovered icon is its key; nothing is cast and the flyout stays open: "
            .. tostring(mine.entries[4].key))
    W.shiftKey = true
    pressOn(top, "MiddleButton")
    W.shiftKey = nil
    check(mine.entries[4].key == "SHIFT-BUTTON3" and #W.casts == casts,
        "the middle button with a modifier held: that button with the modifier")
    quick.OkayButton.scripts.OnClick(quick.OkayButton)
    check(mine.entries[4].key == "SHIFT-BUTTON3", "Okay keeps it")
    tap("SHIFT-BUTTON3")
    check(#W.casts == casts + 1 and W.casts[#W.casts] == "spell:503" and not menu:IsShown(),
        "with the flyout open that button picks the icon: " .. tostring(W.casts[#W.casts]))
    -- out of the mode a mouse button on an icon casts it, as ever, and sets nothing
    mouse(host)
    top.scripts.OnEnter(top)
    pressOn(top, "Button5")
    check(#W.casts == casts + 2 and mine.entries[4].key == "SHIFT-BUTTON3",
        "out of the mode a mouse button on an icon casts it and sets no key")
    top.scripts.OnLeave(top)
    NS.Flyouts.SetKey(mine, 4, nil)
end

print("a mouse button pressed on a flyout's own bar button in Quick Keybind Mode is the bar button's key")
do
    -- Mouse buttons bind to a flyout's bar button in Quick Keybind Mode, as on any bar button:
    -- the game takes them from its click (QuickKeybindButtonOnClick), so the wrap lets the click through.
    local function pressOn(frame, button)
        click(frame, true, button)
        click(frame, false, button)
    end
    local function given() return W.quickKeys and #W.quickKeys or 0 end
    if menu:IsShown() then mouse(host) end
    W.quick = true
    quick:Show()
    host.scripts.OnEnter(host)
    check(menu:IsShown(), "hovered in the mode, the flyout's button opens its flyout, as before")
    local casts, was = #W.casts, given()
    pressOn(host, "Button4")
    check(given() == was + 2 and W.quickKeys[was + 1] == host.name .. ":Button4" and #W.casts == casts
        and menu:IsShown(), "mouse button 4 pressed on it goes to the game's own click, which takes it as the bar "
            .. "button's key: nothing is cast and the flyout stays as it was (" .. tostring(given() - was) .. ")")
    pressOn(host, "MiddleButton")
    check(given() == was + 4 and W.quickKeys[given()] == host.name .. ":MiddleButton", "the middle button too")
    mouse(host)
    check(given() == was + 4 and not menu:IsShown() and #W.casts == casts,
        "the left button there still opens and shuts the flyout, and is no key")
    -- over an icon and off it again, then back on the bar button
    mouse(host)
    top.scripts.OnEnter(top)
    top.scripts.OnLeave(top)
    host.scripts.OnEnter(host)
    pressOn(host, "Button5")
    check(given() == was + 6, "back from an icon onto the bar button: a mouse button is the bar button's key again")
    -- out of the mode a mouse button on the flyout's button opens its flyout, as a click does
    quick.OkayButton.scripts.OnClick(quick.OkayButton)
    if menu:IsShown() then mouse(host) end
    host.scripts.OnEnter(host)
    pressOn(host, "Button4")
    check(given() == was + 6 and menu:IsShown() and #W.casts == casts,
        "out of the mode mouse button 4 on the flyout's button opens the flyout and the game's click is not reached")
    mouse(host)
    -- a fight begun in the mode: nothing is set in one, the press opens the flyout
    W.quick = true
    quick:Show()
    host.scripts.OnEnter(host)
    if menu:IsShown() then mouse(host) end
    W.combat = true
    fire("PLAYER_REGEN_DISABLED")
    pressOn(host, "Button4")
    check(given() == was + 6, "in a fight the press is no key")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    quick.OkayButton.scripts.OnClick(quick.OkayButton)
    if menu:IsShown() then mouse(host) end
end

print("the mouse wheel turned over an icon hovered in Quick Keybind Mode is its key")
do
    -- The wheel binds on an icon hovered in the mode; the rest of the time it is the camera's.
    if not menu:IsShown() then mouse(host) end
    top.scripts.OnEnter(top)
    check(top.scripts.OnMouseWheel == nil, "out of the mode a hovered icon leaves the wheel alone")
    top.scripts.OnLeave(top)
    W.quick = true
    quick:Show()
    top.scripts.OnEnter(top)
    check(type(top.scripts.OnMouseWheel) == "function", "hovered in the mode, the icon hears the wheel")
    top.scripts.OnMouseWheel(top, -1)
    check(mine.entries[4].key == "MOUSEWHEELDOWN", "the wheel turned down over it is its key: " .. tostring(mine.entries[4].key))
    W.shiftKey = true
    top.scripts.OnMouseWheel(top, 1)
    W.shiftKey = nil
    check(mine.entries[4].key == "SHIFT-MOUSEWHEELUP", "turned up with a modifier held: that, with the modifier")
    top.scripts.OnLeave(top)
    check(top.scripts.OnMouseWheel == nil, "the mouse off the icon: it leaves the wheel alone again")
    top.scripts.OnEnter(top)
    fire("PLAYER_REGEN_DISABLED")
    check(top.scripts.OnMouseWheel == nil, "a fight starting: no icon hears the wheel into it")
    fire("PLAYER_REGEN_ENABLED")
    top.scripts.OnEnter(top)
    quick.CancelButton.scripts.OnClick(quick.CancelButton)
    check(mine.entries[4].key == nil and top.scripts.OnMouseWheel == nil,
        "Cancel: the key is as it was before the mode, and the icon leaves the wheel alone")
    top.scripts.OnLeave(top)
    for _ = 1, 3 do flushAll() end
end

if menu:IsShown() then mouse(host) end

W.cursor = { "spell", 7, "spell", 501, 501 }
fire("ACTIONBAR_SHOWGRID")
tabOf("ActionButton1").scripts.OnReceiveDrag(tabOf("ActionButton1"))
check(count(one) == 4 and W.cursor ~= nil and W.errors[#W.errors]:find("already"), "a spell is not stacked twice")
W.cursor = nil
fire("ACTIONBAR_HIDEGRID")
W.combat = true
tap("1"); tap("ESCAPE")
check(not menu:IsShown(), "in a fight: opens, Escape shuts")
tap("1"); tap("PADDDOWN")
check(W.casts[#W.casts] == "spell:101" and not menu:IsShown(), "in a fight: D-pad down picks the icon by the button")
tap("1"); tap("PADDUP")
check(W.casts[#W.casts] == "spell:503" and not menu:IsShown(), "and D-pad up the top one")
W.cursor = { "spell", 7, "spell", 504, 504 }
tabOf("ActionButton1").scripts.OnReceiveDrag(tabOf("ActionButton1"))
check(count(one) == 4 and W.cursor ~= nil, "a drop in a fight is refused")
tap("1")
local castsBefore = #W.casts
rightClick(entry(one, 4))
check(count(one) == 4 and #W.casts == castsBefore + 1 and not menu:IsShown(),
    "in a fight a right-click casts the icon, as on a bar, and takes nothing out")
if menu:IsShown() then tap("ESCAPE") end
W.cursor, W.combat = nil, false
flushAll()

print("a second flyout beside it")
stack("ActionButton2", 601)
local two = opener("2")
check(two ~= nil and two ~= one and opener("1") == one, "ActionButton2 gets a flyout of its own")
check(count(two) == 2 and entry(two, 1).attrs.spell == 102 and entry(two, 2).attrs.spell == 601,
    "its own spell and the one dropped")
tap("2"); tap("1")
check(W.casts[#W.casts] == "spell:102" and not menuOf(two):IsShown(), "its key opens it and 1 casts its first")
tap("E")
check(menu:IsShown(), "E opens the first")
tap("Q")
check(menuOf(two):IsShown() and not menu:IsShown(), "the other button's key shuts it and opens the second")
tap("2")
check(W.casts[#W.casts] == "spell:601" and not menuOf(two):IsShown(), "and the pick comes from the open one")
check(opener("1") == one and opener("2") == two and opener("Q") == two and GetBindingAction("3", true) == "ACTIONBUTTON3",
    "shut, every key is back")
local casts = #W.casts
tap("E")
-- Right-click casts with its button, so [button:2] macros work, and removes nothing.
rightClick(entry(one, 2))
check(count(one) == 4 and #W.casts == casts + 1 and W.castButtons[#W.casts] == "RightButton" and not menu:IsShown(),
    "a right-click casts the icon as on a bar, with the right button (a macro's [button:2] runs), and takes nothing out")
casts = #W.casts
tap("E")
-- dragged off the flyout and let go, as off a bar
local units = NS.Flyouts.Units()
NS.Flyouts.CarryOff(units[one], 4)
W.cursor = nil
check(count(one) == 3 and #W.casts == casts, "an icon dragged off the flyout and let go is out of it, and nothing is cast")
check(#NS.Profiles.Data().flyouts[1].entries == 3, "and it is out of the saved flyout")
check(lastChat("taken off") == nil, "and chat says nothing of it: it was plain to see")
if menu:IsShown() then tap("ESCAPE") end
NS.Flyouts.CarryOff(units[two], 2)
W.cursor = nil
check(not opens("2") and not opens("Q") and #NS.Profiles.Data().flyouts == 1,
    "with its one added entry out, the second flyout is gone")
check(opener("1") ~= nil and GetBindingAction("2", true) == "ACTIONBUTTON2", "and its key is the bar's again")
check(lastChat("taken off") == nil and lastChat("flyout is gone") == nil, "and chat says nothing of that either")
mouse(W.frames.ActionButton2)
check(W.casts[#W.casts] == "bar:ActionButton2", "and a click on that button casts its own ability again")

print("a drag moves an icon inside its flyout, as icons move on a phone's home screen")
local Move = NS.Move
local function drag(frame) frame.scripts.OnDragStart(frame) end
local function slot(i) return NS.Flyouts.Slot(i) end
-- how far along its flyout a frame was last put
local function along(frame) return math.abs(frame.point[4]) + math.abs(frame.point[5]) end
local function order()
    local out = {}
    for i = 1, count(one) do out[i] = entry(one, i).attrs.spell end
    return table.concat(out, " ")
end
-- frames pass with no mouse read: the place is aimed at by hand here
local function settle() for _ = 1, 40 do Move.Step(0.02) end end
local function show() if not menu:IsShown() then tap("E") end end
local plus = function() return tabOf("ActionButton1") end
W.locked = true
show()
check(order() == "101 501 502", "three icons to move about")
drag(entry(one, 3))
check(Move.Moving() == nil and count(one) == 3 and W.cursor == nil, "bars locked: a plain drag moves nothing")
W.shift = true
drag(entry(one, 3))
check(Move.Moving() ~= nil and entry(one, 3).alpha == 0 and count(one) == 3 and W.cursor == nil,
    "with Shift held the icon lifts out of its place; nothing is on the cursor and nothing is taken off")
Move.Aim(1)
Move.Step(0.02)
check(along(entry(one, 1)) > slot(1) and along(entry(one, 1)) < slot(2), "the others slide, a part of the way each frame")
settle()
check(along(entry(one, 1)) == slot(2) and along(entry(one, 2)) == slot(3),
    "held over the first place, the other two end one place up each: the gap is where it would land")
Move.Aim(2)
settle()
check(along(entry(one, 1)) == slot(1) and along(entry(one, 2)) == slot(3), "held over the middle, the gap is in the middle")
Move.Aim(1)
Move.Drop()
check(order() == "502 101 501" and menu:IsShown(), "let go over the first place it is first, the rest in their order, the flyout still open")
check(Move.Landing() ~= nil and entry(one, 1).alpha == 0, "the held icon is settling into the gap")
settle()
check(Move.Landing() == nil and entry(one, 1).alpha == 1 and along(entry(one, 1)) == slot(1)
    and along(entry(one, 2)) == slot(2) and along(entry(one, 3)) == slot(3), "then every icon is seen, each in its place")
tap("1")
check(W.casts[#W.casts] == "spell:502" and not menu:IsShown(), "the keys go by place: 1 casts the icon moved to the first place")

print("the mouse does the same: followed while held, landed when it lets go")
show()
local _, unitOne = NS.Flyouts.At("ActionButton1")
local long = slot(3) + NS.Art.ICON + NS.Art.PAD
local upright = unitOne.way == "UP" or unitOne.way == "DOWN"
-- left, right, top, bottom
menu.rect = upright and { 100, 100 + NS.Art.STRIP, 300 + long, 300 } or { 100, 100 + long, 300 + NS.Art.STRIP, 300 }
local function middle(place)
    local d, s = slot(place) + NS.Art.ICON / 2, menu:GetEffectiveScale()
    local x, y = (menu.rect[1] + menu.rect[2]) / 2, (menu.rect[3] + menu.rect[4]) / 2
    if unitOne.way == "UP" then y = menu.rect[4] + d end
    if unitOne.way == "DOWN" then y = menu.rect[3] - d end
    if unitOne.way == "RIGHT" then x = menu.rect[1] + d end
    if unitOne.way == "LEFT" then x = menu.rect[2] - d end
    return x * s, y * s
end
for place = 1, 3 do
    check(Move.Where(unitOne, middle(place)) == place, "the middle of place " .. place .. " is place " .. place)
end
check(Move.Where(unitOne, 5000, 5000) == nil, "a point far off the flyout is no place")
-- A point just past the strip, over a neighbor bar button, is off it for an icon moved.
do
    local rimScale = menu:GetEffectiveScale()
    local rimMidX, rimMidY = middle(1)
    local rimSideX = (menu.rect[2] + 10) * rimScale
    local rimBaseY = (menu.rect[4] - 10) * rimScale
    check(Move.Where(unitOne, rimSideX, rimMidY, 0) == nil and Move.Where(unitOne, rimMidX, rimBaseY, 0) == nil,
        "a point just past the strip's side or its base is off it, for an icon moved")
    W.mouseDown = true
    drag(entry(one, 1))
    W.mouseX, W.mouseY = rimSideX, rimMidY
    Move.Tick(0.02)
    check(Move.Moving() == nil and Move.Carried() ~= nil and W.cursor ~= nil,
        "an icon moved there is out of the flyout at once, on the cursor, for the bar button there to take")
    W.mouseDown = false
    Move.Tick(0.02)
    Move.Tick(0.02)
    flushAll()
    W.cursor = nil
    stack("ActionButton1", 502)
    NS.Flyouts.Move(NS.Flyouts.At("ActionButton1"), 3, 1)
    flushAll()
end
-- An icon moved by the mouse follows the rules of something added.
W.mouseDown = true
drag(entry(one, 1))
W.mouseX, W.mouseY = middle(3)
Move.Tick(0.1)
check(Move.Moving() ~= nil and Move.Moving().target == nil and Move.Moving().at == 1 and not entry(one, 3).lit,
    "on the middle of the last icon it is not lit at once: on the way past an icon, none is")
Move.Tick(0.12)
check(Move.Moving().target == 3 and Move.Moving().at == 1 and entry(one, 3).lit and not entry(one, 2).lit,
    "staying there a fifth of a second, that icon is lit")
settle()
local shade = Move.Shade()
check(along(entry(one, 3)) == slot(3) and along(entry(one, 2)) == slot(2) and shade.shown ~= false
    and shade.icon.texture == 501 and along(shade) == slot(1),
    "it stays where it is, lit, and a faint copy of it shows in the free place it would trade into")
-- no tooltip while an icon is moved: they covered the icons being aimed at
W.tip = nil
entry(one, 2).scripts.OnEnter(entry(one, 2))
check(W.tip == nil, "a hover on another icon while one is moved shows no tooltip")
local edgeX, edgeY = middle(2)
local midX, midY = middle(3)
W.mouseX, W.mouseY = edgeX + (midX - edgeX) * 0.65, edgeY + (midY - edgeY) * 0.65
Move.Tick(0.02)
check(Move.Moving().target == 3 and entry(one, 3).lit, "lit, it stays lit with the cursor near its edge, still on it")
W.mouseX, W.mouseY = midX, midY
W.mouseDown = false
Move.Tick(0.02)
settle()
check(order() == "501 101 502" and Move.Moving() == nil and Move.Landing() == nil and not entry(one, 3).lit
    and not entry(one, 1).lit, "let go, the two trade places: the lit one into the gap, the held one in its place")
check(Move.Shade().shown == false, "after the let-go the faint copy is gone")
check(entry(one, 1).alpha == 1 and entry(one, 3).alpha == 1 and along(entry(one, 1)) == slot(1)
    and along(entry(one, 3)) == slot(3), "and each is seen, in its place")
-- between two icons: they part after a rest, and a let-go goes in there
show()
W.mouseDown = true
drag(entry(one, 1))
local ax, ay = middle(2)
local bx, by = middle(3)
W.mouseX, W.mouseY = (ax + bx) / 2, (ay + by) / 2
Move.Tick(0.1)
check(Move.Moving().at == 1 and Move.Moving().between == 2 and Move.Moving().target == nil and not entry(one, 2).lit
    and not entry(one, 3).lit, "between the second icon and the third, nothing moves for a moment, nothing lit")
Move.Tick(0.1)
check(Move.Moving().at == 2 and Move.Moving().between == nil, "after a rest there, the gap is there")
settle()
check(along(entry(one, 2)) == slot(1) and along(entry(one, 3)) == slot(3), "the icons parted round it")
W.mouseDown = false
Move.Tick(0.02)
settle()
check(order() == "101 501 502", "let go, it goes in there")
-- let go between two before they part: in there all the same
show()
W.mouseDown = true
drag(entry(one, 3))
ax, ay = middle(1)
bx, by = middle(2)
W.mouseX, W.mouseY = (ax + bx) / 2, (ay + by) / 2
Move.Tick(0.05)
check(Move.Moving().at == 3 and Move.Moving().between == 2, "between the first icon and the second, not parted yet")
W.mouseDown = false
Move.Tick(0.02)
settle()
check(order() == "101 502 501", "let go at once, it goes in between all the same")
-- on an icon's middle, let go before it is lit: in on the nearer side of it
NS.Flyouts.Move(NS.Flyouts.At("ActionButton1"), 3, 2)
flushAll()
show()
W.mouseDown = true
drag(entry(one, 1))
ax, ay = middle(2)
bx, by = middle(3)
W.mouseX, W.mouseY = ax + (bx - ax) * 0.9, ay + (by - ay) * 0.9
Move.Tick(0.05)
check(Move.Moving().target == nil and Move.Moving().near == 2,
    "on the third icon's middle, nearer its first side, not lit yet: a let-go puts it before that icon")
W.mouseDown = false
Move.Tick(0.02)
settle()
check(order() == "501 101 502", "let go, it went in there, nothing traded")
NS.Flyouts.Move(NS.Flyouts.At("ActionButton1"), 2, 1)
flushAll()
check(order() == "101 501 502", "and back")
NS.Flyouts.Move(NS.Flyouts.At("ActionButton1"), 2, 3)
flushAll()
NS.Flyouts.Move(NS.Flyouts.At("ActionButton1"), 2, 3)
flushAll()
check(order() == "101 501 502", "put back as it was for the checks that follow")
local record = NS.Flyouts.At("ActionButton1")
NS.Flyouts.SetKey(record, 3, "T", false)
show()
drag(entry(one, 3))
Move.Aim(2)
Move.Drop()
settle()
check(order() == "101 502 501" and record.entries[2].key == "T" and record.entries[3].key == nil, "an icon's own key moves with it")
NS.Flyouts.SetKey(record, 2, nil, false)
show()
drag(entry(one, 2))
Move.Aim(3)
Move.Drop()
settle()
check(order() == "101 501 502", "and back")

print("carried onto a flyout, by its plus or onto an icon: a gap opens only where it rests between two icons")
do
    -- Adding shows the full preview: an icon's middle replaces it, anywhere else inserts.
    if menu:IsShown() then tap("ESCAPE") end
    local Art = NS.Art
    -- a point that many places along the flyout (0.5: the first icon's middle)
    local function point(r)
        local d, s = r * (Art.ICON + Art.NEXT) + Art.FIRST - Art.NEXT / 2, menu:GetEffectiveScale()
        local x, y = (menu.rect[1] + menu.rect[2]) / 2, (menu.rect[3] + menu.rect[4]) / 2
        if unitOne.way == "UP" then y = menu.rect[4] + d end
        if unitOne.way == "DOWN" then y = menu.rect[3] - d end
        if unitOne.way == "RIGHT" then x = menu.rect[1] + d end
        if unitOne.way == "LEFT" then x = menu.rect[2] - d end
        return x * s, y * s
    end
    local function carry(id)
        W.cursor = { "spell", 7, "spell", id, id }
        fire("CURSOR_CHANGED")
        flushAll()
    end
    local function onPlus()
        local tab = plus()
        local x, y = tab:GetCenter()
        local s = tab:GetEffectiveScale()
        W.mouseX, W.mouseY = x * s, y * s
        tab.over = true
        tab.scripts.OnEnter(tab)
        return Move.Preview(), tab
    end
    local function tick() for _ = 1, 40 do Move.Tick(0.02) end end
    -- No gap until the cursor rests where a drop would go.
    local upright = unitOne.way == "UP" or unitOne.way == "DOWN"
    local function length() return upright and menu:GetHeight() or menu:GetWidth() end
    carry(503)
    local p, tab = onPlus()
    tick()
    local own = length()
    check(p ~= nil and menu:IsShown() and p.gap == nil and p.ghost.shown == false and p.catcher:IsShown()
        and along(entry(one, 1)) == slot(1) and along(entry(one, 3)) == slot(3),
        "pointed at the plus, the flyout opens as it is: no gap, no icon moved, nothing faint in it")
    check(p.gap == nil and p.target == nil, "while the cursor stays on the plus no gap opens")
    check(p.catcher.allOf == p.unit.menu and #(p.catcher.points or {}) == 0,
        "a drop is caught on the strip alone, nothing past it: the bar buttons beside it keep theirs")
    -- Crossing the first icon's edge moves nothing; its middle takes the drop.
    tab.over, p.catcher.over = false, true
    W.mouseX, W.mouseY = point(1.05)
    Move.Tick(0.02)
    check(p.gap == nil and along(entry(one, 1)) == slot(1) and along(entry(one, 2)) == slot(2),
        "passing an icon's edge moves nothing")
    -- A quick drop on an icon's middle replaces it, with no rest needed.
    W.mouseX, W.mouseY = point(0.5)
    Move.Tick(0.02)
    check(p.target == 1 and entry(one, 1).lit and p.gap == nil and along(entry(one, 1)) == slot(1)
        and p.ghost.shown == false and length() == own,
        "on an icon's middle that icon is lit at once, to be replaced; it stays where it is, and no gap opens anywhere")
    -- resting between two icons: they part there after a moment
    W.mouseX, W.mouseY = point(1.02)
    Move.Tick(0.06)
    Move.Tick(0.06)
    check(p.gap == nil and p.between == 2 and length() == own,
        "between the first icon and the second, nothing moves for a moment")
    check(p.ghost.shown == false and not entry(one, 1).lit and not entry(one, 2).lit,
        "and nothing faint shows, and no icon is lit: a drop here goes in between")
    Move.Tick(0.04)
    check(p.gap == 2 and p.between == nil and length() > own,
        "after a rest of 0.15 s there a gap opens there, and the strip is one icon longer for it")
    check(p.ghost.shown == false, "and nothing faint shows in it: the game shows none")
    tick()
    check(p.gap == 2 and p.target == nil and along(entry(one, 1)) == slot(1) and along(entry(one, 2)) == slot(3)
        and along(entry(one, 3)) == slot(4), "the gap between the first icon and the second, the icons parted round it")
    W.mouseX, W.mouseY = point(2.5)
    tick()
    check(p.target == 2 and entry(one, 2).lit and not entry(one, 1).lit and p.ghost.shown == false and p.gap == 2
        and along(entry(one, 2)) == slot(3),
        "over the middle of the icon past the gap, that icon lights up where it is: the gap nearer the button stays, "
        .. "as closing it would move the icon out from under the cursor")
    W.mouseX, W.mouseY = point(1.5)
    tick()
    check(p.gap == 2 and p.target == nil and not entry(one, 2).lit, "back over the gap, it goes in there again")
    -- over an icon nearer the button than the gap: no drop is looked for at the gap, and it closes
    W.mouseX, W.mouseY = point(0.5)
    tick()
    check(p.target == 1 and entry(one, 1).lit and p.gap == nil and along(entry(one, 2)) == slot(2)
        and along(entry(one, 3)) == slot(3) and length() == own,
        "over the middle of an icon nearer the button, that icon lights up and the gap closes: the icons are back in "
        .. "their places, and the strip is as long as it was")
    W.mouseX, W.mouseY = point(1.02)
    tick()
    W.mouseX, W.mouseY = point(1.5)
    tick()
    check(p.gap == 2 and p.target == nil, "rested between the two again, the gap is there again, and the cursor on it")
    p.catcher.scripts.OnReceiveDrag(p.catcher)
    flushAll()
    check(order() == "101 503 501 502" and W.cursor == nil and Move.Preview() == nil and menu:IsShown(),
        "let go, it goes in where the gap was, and the flyout stays open to show it")
    tap("ESCAPE")
    -- over the middle of an icon: it takes that icon's place, and the one it took the place of is carried
    carry(504)
    p, tab = onPlus()
    tab.over, p.catcher.over = false, true
    W.mouseX, W.mouseY = point(2.5)
    tick()
    check(p.target == 3 and p.gap == nil, "over the third icon's middle, with no gap anywhere")
    p.catcher.scripts.OnReceiveDrag(p.catcher)
    flushAll()
    check(order() == "101 503 504 502" and W.cursor ~= nil and W.cursor[4] == 501,
        "let go, it takes that icon's place, and the icon it took the place of is on the cursor")
    if menu:IsShown() then tap("ESCAPE") end
    -- let go on the plus at once: first, nearest the button
    carry(505)
    p, tab = onPlus()
    tab.scripts.OnReceiveDrag(tab)
    flushAll()
    check(order() == "505 101 503 504 502" and W.cursor == nil, "let go on the plus itself, it goes in first, nearest the button")
    if menu:IsShown() then tap("ESCAPE") end
    -- Carried onto an icon of an open flyout: the same preview as onto its plus.
    show()
    own = length()
    carry(506)
    -- No icon jumps as the preview begins, and the flyout opened by hand stays open.
    W.mouseX, W.mouseY = point(1.5)
    entry(one, 2).scripts.OnEnter(entry(one, 2))
    p = Move.Preview()
    check(p ~= nil and p.left == true and p.catcher:IsShown() and p.gap == nil and length() == own,
        "carried onto an icon of the open flyout, the same preview begins, with no free place: the flyout is as long "
        .. "as it was")
    p.tab.over, p.catcher.over = false, true
    Move.Tick(0.02)
    check(along(entry(one, 1)) == slot(1) and along(entry(one, 2)) == slot(2) and along(entry(one, 5)) == slot(5),
        "no icon moves as it begins: the one under the cursor stays under it")
    check(p.target == 2 and entry(one, 2).lit, "and that icon is lit at once, to be replaced")
    Move.Tick(0.12)
    Move.Tick(0.12)
    check(p.target == 2 and entry(one, 2).lit and along(entry(one, 2)) == slot(2),
        "staying on it, that icon stays lit, where it was")
    W.mouseX, W.mouseY = point(1.02)
    Move.Tick(0.1)
    Move.Tick(0.1)
    check(p.gap == 2 and p.target == nil, "between the first icon and the second, they part there after a moment")
    p.catcher.scripts.OnReceiveDrag(p.catcher)
    flushAll()
    check(order() == "505 506 101 503 504 502" and W.cursor == nil and menu:IsShown(), "let go, it goes in there: "
        .. order())
    local _, openUnit = NS.Flyouts.At("ActionButton1")
    NS.Flyouts.TakeOff(openUnit, 2)
    flushAll()
    -- moved off it, the open flyout stays open
    show()
    carry(507)
    W.mouseX, W.mouseY = point(1.5)
    entry(one, 2).scripts.OnEnter(entry(one, 2))
    p = Move.Preview()
    p.tab.over, p.catcher.over = false, false
    W.mouseX, W.mouseY = 5000, 5000
    for _ = 1, 20 do Move.Tick(0.02) end
    check(Move.Preview() == nil and menu:IsShown() and along(entry(one, 2)) == slot(2),
        "taken off the flyout, the preview ends and the flyout he had opened stays open, as it was")
    W.cursor = nil
    if menu:IsShown() then tap("ESCAPE") end
    check(order() == "505 101 503 504 502", "and the flyout as it was for the checks that follow")
    -- A new spell let go at once on a spell of the open flyout replaces it; the flyout keeps its length.
    show()
    own = length()
    carry(508)
    W.mouseX, W.mouseY = point(2.5)
    entry(one, 3).scripts.OnEnter(entry(one, 3))
    p = Move.Preview()
    p.tab.over, p.catcher.over = false, true
    Move.Tick(0.02)
    tick()
    check(p.target == 3 and p.gap == nil and length() == own and along(entry(one, 5)) == slot(5),
        "held on a spell of the open flyout, however long, no gap shows anywhere: the flyout is as long as it was, "
        .. "every icon in its place")
    p.catcher.scripts.OnReceiveDrag(p.catcher)
    flushAll()
    check(order() == "505 101 508 504 502" and W.cursor ~= nil and W.cursor[4] == 503 and Move.Preview() == nil
        and menu:IsShown(),
        "a new spell let go on a spell of the open flyout, with no rest on it, takes that spell's place; the one "
        .. "it took the place of is on the cursor, and the flyout holds as many as before: " .. order())
    -- and let go on the quarter of a place at an icon's end, it goes in beside that icon
    W.mouseX, W.mouseY = point(2.9)
    entry(one, 3).scripts.OnEnter(entry(one, 3))
    p = Move.Preview()
    p.tab.over, p.catcher.over = false, true
    Move.Tick(0.02)
    local litAtEnd = p.target
    p.catcher.scripts.OnReceiveDrag(p.catcher)
    flushAll()
    check(litAtEnd == nil and order() == "505 101 508 503 504 502" and W.cursor == nil,
        "let go at an icon's end, between it and the next, it goes in there and nothing is replaced: " .. order())
    -- rested at the strip's far end, past the last icon's middle: a gap opens there, and it goes in last
    -- (the strip's place on the screen, as long as its six icons make it)
    local stood, span = menu.rect, Art.FIRST + 6 * (Art.ICON + Art.NEXT)
    menu.rect = upright and { 100, 100 + Art.STRIP, 300 + span, 300 } or { 100, 100 + span, 300 + Art.STRIP, 300 }
    carry(509)
    W.mouseX, W.mouseY = point(5.9)
    entry(one, 6).scripts.OnEnter(entry(one, 6))
    p = Move.Preview()
    p.tab.over, p.catcher.over = false, true
    Move.Tick(0.02)
    local atFirst = p.gap
    Move.Tick(0.1)
    Move.Tick(0.1)
    check(atFirst == nil and p.gap == 7 and p.target == nil,
        "rested at the far end, past the last icon's middle, a gap opens there: " .. tostring(p.gap))
    p.catcher.scripts.OnReceiveDrag(p.catcher)
    flushAll()
    check(order() == "505 101 508 503 504 502 509" and W.cursor == nil, "and let go, it goes in last: " .. order())
    menu.rect = stood
    NS.Flyouts.Remove(NS.Flyouts.At("ActionButton1"), 7)
    NS.Flyouts.Remove(NS.Flyouts.At("ActionButton1"), 3)
    flushAll()
    if menu:IsShown() then tap("ESCAPE") end
    check(order() == "505 101 503 504 502", "the flyout as it was again: " .. order())
    -- the cursor away from the plus and the flyout: it shuts as it was
    carry(506)
    p, tab = onPlus()
    tab.over = false
    p.catcher.over = false
    tick()
    check(Move.Preview() == nil and not menu:IsShown() and along(entry(one, 2)) == slot(2) and not p.catcher:IsShown(),
        "the cursor away from the plus and the flyout, it shuts, every icon in its own place")
    W.cursor = nil
    fire("CURSOR_CHANGED")
    flushAll()
    -- as it was, for what follows: 101 501 502
    local record = NS.Flyouts.At("ActionButton1")
    for i = #record.entries, 1, -1 do
        local id = record.entries[i].id
        if id ~= 101 and id ~= 502 then NS.Flyouts.Remove(record, i) end
    end
    NS.Flyouts.Stack(W.frames.ActionButton1, { kind = "spell", id = 501 })
    NS.Flyouts.Move(record, 3, 2)
    check(order() == "101 501 502", "the flyout as it was: " .. order())
end

print("dragged out of the flyout it comes off, as off a bar")
show()
drag(entry(one, 3))
W.mouseDown = true
W.mouseX, W.mouseY = 5000, 5000
Move.Tick(0.02)
check(W.cursor ~= nil and W.cursor[4] == 502 and Move.Moving() == nil, "off the flyout it is on the cursor at once")
check(count(one) == 3 and entry(one, 3).shown ~= false and menu:IsShown() and entry(one, 3).alpha == 0,
    "while the mouse is held its frame stays as it is, unseen: the game's drag lives only while that frame is shown")
W.mouseDown = false
Move.Tick(0.02)
Move.Tick(0.02)
check(count(one) == 2 and W.cursor ~= nil and W.cursor[4] == 502 and menu:IsShown() and Move.Moving() == nil,
    "the mouse let go, it is off the flyout and still on the cursor, the flyout still open")
check(entry(one, 1).alpha == 1 and entry(one, 2).alpha == 1 and along(entry(one, 2)) == slot(2), "the icons left close up, seen")
check(lastChat("taken off") == nil, "with no word of it in chat")
plus().scripts.OnReceiveDrag(plus())
check(count(one) == 3 and entry(one, 3).attrs.spell == 502 and W.cursor == nil,
    "dropped on the plus it is back in the flyout")
do
    -- The game's drag lives while its starting frame is shown; hidden, a let-go over a bar places nothing.
    local function letGoOver(origin, slot)
        W.mouseDown = false
        if origin.shown ~= false and menu:IsShown() then PlaceAction(slot) end
        origin.scripts.OnDragStop(origin)
        Move.Tick(0.02)
        Move.Tick(0.02)
        flushAll()
    end
    show()
    local origin = entry(one, 3)
    drag(origin)
    W.mouseDown = true
    W.mouseX, W.mouseY = 5000, 5000
    Move.Tick(0.02)
    letGoOver(origin, 5)
    check(W.placed[5] == 502 and W.cursor == nil and count(one) == 2,
        "let go over a bar spot, the spell lands there by the let-go alone, and is off the flyout")
    W.placed[5] = nil
    fire("ACTIONBAR_SLOT_CHANGED", 5)
    stack("ActionButton1", 502)
    -- Taken from the middle: no gap, and the hidden drag frame shows nothing.
    show()
    origin = entry(one, 2)
    drag(origin)
    W.mouseDown = true
    W.mouseX, W.mouseY = 5000, 5000
    Move.Tick(0.02)
    letGoOver(origin, 5)
    show()
    check(count(one) == 2 and entry(one, 2).attrs.spell == 502 and entry(one, 1).alpha == 1 and entry(one, 2).alpha == 1
        and along(entry(one, 2)) == slot(2),
        "one taken from the middle: the next closes up into its place and is seen, no gap")
    W.placed[5] = nil
    fire("ACTIONBAR_SLOT_CHANGED", 5)
    stack("ActionButton1", 501)
    NS.Flyouts.Move(NS.Flyouts.At("ActionButton1"), 3, 2)
    flushAll()
    check(order() == "101 501 502", "and the flyout is put back as it was for the checks that follow")
    -- Let go on its own button's plus: in again as anything dropped on a plus is, its old place gone.
    show()
    drag(entry(one, 2))
    W.mouseDown = true
    W.mouseX, W.mouseY = 5000, 5000
    Move.Tick(0.02)
    plus().scripts.OnReceiveDrag(plus())
    W.mouseDown = false
    Move.Tick(0.02)
    Move.Tick(0.02)
    flushAll()
    check(count(one) == 3 and order() == "101 502 501" and W.cursor == nil and Move.Carried() == nil,
        "dragged off and let go on its own button's plus, it goes in as anything dropped there does, its old "
        .. "place gone: " .. order())
    NS.Flyouts.Move(NS.Flyouts.At("ActionButton1"), 3, 2)
    flushAll()
    check(order() == "101 501 502", "and put back")
    -- let go on another of its icons: that icon's place, that one onto the cursor, as for anything carried in
    show()
    drag(entry(one, 3))
    W.mouseDown = true
    W.mouseX, W.mouseY = 5000, 5000
    Move.Tick(0.02)
    check(Move.Carried() ~= nil and W.cursor ~= nil and W.cursor[4] == 502, "dragged out, it is on the cursor")
    entry(one, 2).scripts.OnReceiveDrag(entry(one, 2))
    W.mouseDown = false
    Move.Tick(0.02)
    Move.Tick(0.02)
    flushAll()
    check(order() == "101 502" and W.cursor ~= nil and W.cursor[4] == 501 and Move.Carried() == nil,
        "let go on another of its icons, it takes that one's place and that one is on the cursor, as for any icon "
        .. "carried in; its own old place is gone: " .. order())
    W.cursor = nil
    stack("ActionButton1", 501)
    NS.Flyouts.Move(NS.Flyouts.At("ActionButton1"), 3, 2)
    flushAll()
    check(order() == "101 501 502", "and put back as it was")
    -- Dragged fully out, the rest close up into a shorter flyout.
    show()
    local _, unitSink = NS.Flyouts.At("ActionButton1")
    local lengthKey = upright and "h" or "w"
    local fullLength = unitSink.menu[lengthKey]
    drag(entry(one, 2))
    W.mouseDown = true
    W.mouseX, W.mouseY = 5000, 5000
    Move.Tick(0.02)
    settle()
    check(along(entry(one, 3)) == slot(2) and along(entry(one, 1)) == slot(1) and entry(one, 2).alpha == 0
        and entry(one, 2).shown ~= false and unitSink.menu[lengthKey] == fullLength - (NS.Art.ICON + NS.Art.NEXT),
        "dragged off, the icons after it close up over its place and the strip is a place shorter; its own frame "
        .. "stays, unseen")
    -- Brought back over the open flyout it is as anything carried in: the preview, its old place left out.
    local placeSize = NS.Art.ICON + NS.Art.NEXT
    W.mouseX, W.mouseY = middle(1)
    entry(one, 1).scripts.OnEnter(entry(one, 1))
    local back = Move.Preview()
    check(back ~= nil and back.skip == 2 and back.n == 2 and back.gap == nil and Move.Moving() == nil
        and unitSink.menu[lengthKey] == fullLength - placeSize,
        "brought back over the open flyout, the preview of anything carried in begins, its old place left out and "
        .. "no free place made: the strip stays a place shorter")
    back.tab.over, back.catcher.over = false, true
    Move.Tick(0.02)
    check(along(entry(one, 1)) == slot(1) and along(entry(one, 3)) == slot(2) and back.ghost.shown == false,
        "nothing moves as it begins, and nothing faint shows")
    local bx, by = middle(2)
    W.mouseX, W.mouseY = bx, by
    Move.Tick(0.12)
    Move.Tick(0.12)
    check(back.target == 2 and entry(one, 3).lit and not entry(one, 1).lit,
        "an icon stayed on lights up, to be replaced, as for anything carried in")
    local ax, ay = middle(1)
    W.mouseX, W.mouseY = (ax + bx) / 2, (ay + by) / 2
    Move.Tick(0.1)
    Move.Tick(0.1)
    check(back.target == nil and back.gap == 2 and along(entry(one, 3)) ~= slot(2)
        and unitSink.menu[lengthKey] == fullLength,
        "between the first icon and the other, they part there, and the strip has a place for it again")
    back.catcher.scripts.OnReceiveDrag(back.catcher)
    W.mouseDown = false
    Move.Tick(0.02)
    Move.Tick(0.02)
    flushAll()
    check(order() == "101 501 502" and count(one) == 3 and W.cursor == nil and Move.Carried() == nil
        and unitSink.menu[lengthKey] == fullLength and placeSize > 0,
        "let go, it goes in there, its old place gone: " .. order())
    -- let go off the flyout, it comes off and the strip is laid for those left
    show()
    drag(entry(one, 2))
    W.mouseDown = true
    W.mouseX, W.mouseY = 5000, 5000
    Move.Tick(0.02)
    W.mouseDown = false
    Move.Tick(0.02)
    Move.Tick(0.02)
    flushAll()
    check(count(one) == 2 and order() == "101 502" and unitSink.menu[lengthKey] == fullLength - (NS.Art.ICON + NS.Art.NEXT),
        "let go off it, it is off, and the strip is the length of those left")
    stack("ActionButton1", 501)
    NS.Flyouts.Move(NS.Flyouts.At("ActionButton1"), 3, 2)
    flushAll()
    check(order() == "101 501 502", "and put back as it was for the checks that follow")
    show()
end
W.shift, W.locked = false, false
show()
drag(entry(one, 3))
check(Move.Moving() ~= nil, "bars unlocked: a plain drag is enough")
tap("ESCAPE")
check(Move.Moving() == nil and entry(one, 3).alpha == 1, "the flyout shut under a move: the icon is back, nothing moved")
W.shift = true
show()
drag(entry(one, 2))
Move.Aim(3)
Move.Step(0.02)
fire("PLAYER_REGEN_DISABLED")
check(Move.Moving() == nil and entry(one, 2).alpha == 1 and along(entry(one, 3)) == slot(3) and order() == "101 501 502",
    "a fight beginning mid-move puts every icon back where it was")
W.combat = true
show()
drag(entry(one, 3))
check(Move.Moving() == nil and count(one) == 3 and W.cursor == nil and W.errors[#W.errors]:find("fight"),
    "in a fight a drag moves nothing")
tap("ESCAPE")
W.combat, W.shift = false, false

print("a flyout saved on a button that is gone, its ability on a hidden bar of the game's")
do
    -- as after a bar addon is taken off: the flyout was saved on one of its buttons
    local saved = NS.Flyouts.At("ActionButton1")
    saved.host = "GoneBarButton36"
    W.frames.ActionButton1.shown = false
    NS.Flyouts.Moved()
    fire("PLAYER_ENTERING_WORLD")
    check(saved.host == "ActionButton1", "it goes to the game's own button that holds its ability, hidden as that is")
    check(NS.Flyouts.Lost(saved) == false, "and waits there, to show with its bar")
    W.frames.ActionButton1.shown = true
    NS.Flyouts.Moved()
    fire("PLAYER_ENTERING_WORLD")
    check(saved.host == "ActionButton1" and opener("1") == one and NS.Flyouts.At("ActionButton1") == saved,
        "its bar shown again, it is on its button as before")
end

print("the game's key menu: a row for each of the twelve spots of every flyout, and none of any one flyout")
local Binds = NS.Binds
do
    -- Bindings.xml: one set of spot rows, and a closing line pointing to Quick Keybind Mode for icon keys.
    local file = assert(io.open("Bindings.xml"))
    local xml = file:read("a")
    file:close()
    local listed, hidden, picks, texts, gaps, fine = 0, 0, 0, {}, 0, true
    for row in xml:gmatch("<Binding [^>]+>") do
        local name = row:match('name="([%w_]+)"')
        if row:find('hidden="true"', 1, true) then
            hidden = hidden + 1
            fine = fine and name:find("^" .. Binds.SPOT .. "%d+S%d+$") ~= nil and not row:find("category=", 1, true)
        else
            listed = listed + 1
            fine = fine and row:match('category="([%w_]+)"') == Binds.CATEGORY
            if name:find("^" .. Binds.PICK .. "%d+$") then
                picks = picks + 1
                fine = fine and _G["BINDING_NAME_" .. name] == "Spot " .. name:match("%d+$") .. " of every flyout"
            elseif name:find("^PREFACE_") then
                texts[#texts + 1] = _G[name]
                -- one line of the key menu is 580 wide: about 88 letters of its font
                fine = fine and type(_G[name]) == "string" and #_G[name] <= 88
            else
                gaps = gaps + 1
                fine = fine and name:find("^HEADER_") ~= nil
            end
        end
    end
    check(picks == 12 and Binds.PICKS == 12 and #texts == 4 and gaps == 1 and listed == 17 and fine
        and _G[Binds.CATEGORY] == "Fallen's Flyouts",
        "Bindings.xml lists twelve rows, one for each spot of every flyout, each with its text, under the addon's own heading")
    check(hidden == Binds.SLOTS * Binds.PLACES and hidden == 48,
        "the rows of before, a heading's six for each of eight flyouts, are no row of the menu any more: hidden, kept for their keys")
    local ours, old = 0, 0
    for i = 1, GetNumBindings() do
        local command = GetBinding(i)
        if command:find("^" .. Binds.PICK .. "%d+$") then ours = ours + 1 end
        if command:find("^" .. Binds.SPOT .. "%d+S%d+$") then old = old + 1 end
    end
    check(ours == 12 and old == 0, ("what the game lists of ours: %d rows of every flyout, %d of any one flyout"):format(ours, old))
    check(texts[1] == "Keys for the icons inside your flyouts, the same for every flyout."
        and texts[2]:find("1 to 9, 0, - and =", 1, true) ~= nil,
        "over the rows it says what they are, and what the keys are with none set: " .. tostring(texts[2]))
    check(texts[3] == "All flyout keys, these and the keys of one flyout, are in the addon's settings: /ff."
        and texts[4] == "Or use Quick Keybind Mode above: open the flyout, hover an icon, press the key.",
        "under them it says where the keys of one flyout are set: the addon's settings first, as he worded it: "
        .. tostring(texts[3]) .. " " .. tostring(texts[4]))
    check(NS.KeyMenu == nil and NS.Flyouts.Point == nil and Binds.Head == nil and Binds.Number == nil,
        "nothing is left of the headings: no names for them, and no hover that lit a flyout's button from its rows")
end
local function rebound()
    W.clock = W.clock + 10
    fire("UPDATE_BINDINGS")
    W.ticker()
end
local keyed = NS.Flyouts.At("ActionButton1")
local second2 = "CLICK FallensFlyoutsEntry" .. one .. "_2:Key"
-- a key on a row of every flyout picks that spot while a flyout is open
W.base.T = Binds.PICK .. "2"
W.base.PADLSHOULDER = Binds.PICK .. "2"
rebound()
check(opener("T") == nil and opener("1") == one, "a key on a row opens nothing: the flyout opens by its bar button's key")
tap("E")
check(menu:IsShown() and GetBindingAction("T", true) == second2 and label(2) == "T",
    "with a flyout open, the key set for spot 2 of every flyout picks its second icon, and the icon shows it")
check(GetBindingAction("PADLSHOULDER", true) == second2, "a pad button set there picks it too")
check(GetBindingAction("2", true) == "ACTIONBUTTON2", "and 2 is the bar's own then")
tap("T")
check(W.casts[#W.casts] == "spell:501" and not menu:IsShown(), "pressed, it casts that icon and shuts the flyout")
check(GetBindingAction("T", true) == Binds.PICK .. "2", "shut, the key is its row's again: it does nothing")
NS.Flyouts.SetKey(keyed, 2, "Y", false)
tap("E")
check(GetBindingAction("Y", true) == second2 and GetBindingAction("T", true) ~= second2,
    "an icon's own key stands before the row's")
tap("E")
NS.Flyouts.SetKey(keyed, 2, nil, false)
W.base.T, W.base.PADLSHOULDER = nil, nil
rebound()
check(opener("1") == one and label(2) == "2", "taken off in the menu, every key is as before")
-- a key change right after the addon's own binding is not lost
NS.Flyouts.Apply()
W.base.F12 = "ACTIONBUTTON1"
fire("UPDATE_BINDINGS")
W.clock = W.clock + 10
W.ticker()
check(opener("F12") == one, "a key given to the bar button in the moment after the addon bound its own is taken up all the same")
W.base.F12 = nil
rebound()
-- A key set on one of the old rows, by someone on a version before 1.1.4: the flyout was saved with its
-- heading's number, and the game's bindings still hold the key on that row's command.
keyed.number = 1
W.base.F9 = Binds.Command(1, 2)
W.base.PADRSHOULDER = Binds.Command(1, 3)
NS.Flyouts.SetKey(keyed, 1, "U", false)
W.base.F10 = Binds.Command(1, 1)
rebound()
NS.Flyouts.Apply()
check(keyed.entries[2].key == "F9" and keyed.entries[3].pad == "PADRSHOULDER" and keyed.number == nil,
    "a key and a pad button set on rows of before are their icons' own now, and the heading's number is gone from the flyout")
check(keyed.entries[1].key == "U", "an icon that has a key of its own keeps it")
check(W.base.F9 == Binds.Command(1, 2) and GetBindingAction("F9", false) == Binds.Command(1, 2),
    "nothing of the game's bindings is rewritten: the old row still holds its key there")
tap("E")
check(menu:IsShown() and GetBindingAction("F9", true) == second2 and label(2) == "F9", "open, that key picks its icon as it did")
tap("F9")
check(W.casts[#W.casts] == "spell:501" and not menu:IsShown(), "and casts it")
-- a character of the same account on a later login: the row still holds its key, the icon has one of its own
keyed.number = 1
NS.Flyouts.SetKey(keyed, 2, "G", false)
NS.Flyouts.Apply()
check(keyed.entries[2].key == "G" and keyed.number == nil, "an icon's own key, set since, is not overwritten by the old row's")
NS.Flyouts.SetKey(keyed, 1, nil, false)
NS.Flyouts.SetKey(keyed, 2, nil, false)
NS.Flyouts.SetKey(keyed, 3, nil, true)
W.base.F9, W.base.F10, W.base.PADRSHOULDER = nil, nil, nil
rebound()
check(opener("1") == one and label(1) == "1" and label(2) == "2", "the keys given back, all is as before")

print("our key layers addon: its hold keys open nothing, an open flyout's keys are the flyout's, nothing is read off the bars while one is down")
do
    local held = false
    FallensFlyouts_Layers({ Held = function() return held end, HoldKeys = function() return { "1" } end })
    check(opener("1") == nil and opener("E") == one, "a key that holds a layer is no opener key, though it is the bar button's own")
    -- An open flyout's keys win over a layer held on key 1: its icons still start at 1.
    tap("E")
    check(menu:IsShown() and label(1) == "1" and label(2) == "2"
        and GetBindingAction("1", true) == "CLICK FallensFlyoutsEntry" .. one .. "_1:Key",
        "open, the flyout's keys are the flyout's: its first icon is on 1 though 1 holds a layer")
    local castsBefore = #W.casts
    tap("1")
    check(#W.casts == castsBefore + 1 and W.casts[#W.casts] == "spell:101" and not menu:IsShown(),
        "pressed, 1 casts the first icon and shuts the flyout: " .. tostring(W.casts[#W.casts]))
    check(GetBindingAction("1", true) == "ACTIONBUTTON1" and opener("1") == nil,
        "shut, the key is whoever's it was, and it still opens nothing of ours")
    tap("E")
    tap("E")
    local name, how = FallensFlyouts_KeyTarget("ActionButton1", "F7")
    check(name == "FallensFlyoutsOpener" .. one and how == "LeftButton" and FallensFlyouts_KeyTarget("ActionButton4", "F7") == nil,
        "asked what a key is to be bound to, to act as a button's key: the flyout's opener; nothing for a button with none")
    local _, tapped = FallensFlyouts_KeyTarget("ActionButton1", "3")
    check(tapped == "tap", "a key that is one of that flyout's picks is to tap the opener, not hold it")
    -- while a hold is down, the keys its layer sends to a button are not taken for the button's own
    held = true
    W.base.F7 = "ACTIONBUTTON1"
    rebound()
    check(opener("F7") == nil, "while a hold is down nothing is read off the bars: a layer's key is not taken for our own")
    W.placed = W.placed or {}
    W.placed[1] = 990
    fire("ACTIONBAR_SLOT_CHANGED", 1)
    flushAll()
    W.ticker()
    check(NS.Flyouts.At("ActionButton1") == keyed, "nor is a flyout moved off a button that shows another action for that time")
    W.placed[1] = nil
    fire("ACTIONBAR_SLOT_CHANGED", 1)
    flushAll()
    W.base.F7 = nil
    held = false
    rebound()
    check(NS.Flyouts.At("ActionButton1") == keyed and opener("F7") == nil and opener("E") == one, "the hold let go, all is read again and is as it was")
    local laid = 0
    FallensFlyouts_Watch(function() laid = laid + 1 end)
    NS.Flyouts.Apply()
    check(laid == 1, "it hears of every lay, to work its own plan out again")
    -- its root says which layer is on and which keys that layer has: an opener key of ours
    -- that is such a key just now is left to it, whenever our keys are bound in a fight or out
    local theirs = CreateFrame("Frame", "TestLayersRoot", UIParent, "SecureHandlerBaseTemplate")
    FallensFlyouts_Layers({ Held = function() return held end, HoldKeys = function() return {} end,
        Root = function() return theirs end })
    check(opener("E") == one and opener("1") == one, "with no layer on, every opener key is ours")
    theirs.attrs.layer = 1
    theirs.attrs.lkey1_E = true
    tap("1")
    tap("1")
    check(opener("E") == nil and opener("1") == one, "a layer on: the opener key that is one of its keys is left to it, at the next binding")
    theirs.attrs.layer = nil
    tap("1")
    tap("1")
    check(opener("E") == one, "the layer off, the key is ours again")
    -- A modifier key that is held DOWN as the flyout opens is its addon's until it is let go: its
    -- release has to end the layer there. (Its root says so: hdown_<KEY>.) Up, it is the flyout's.
    FallensFlyouts_Layers({ Held = function() return held end, HoldKeys = function() return { "1" } end,
        Root = function() return theirs end })
    rebound()
    local first, second = "CLICK FallensFlyoutsEntry" .. one .. "_1:Key", "CLICK FallensFlyoutsEntry" .. one .. "_2:Key"
    theirs.attrs.hdown_1 = true
    tap("E")
    check(menu:IsShown() and GetBindingAction("1", true) == "ACTIONBUTTON1" and GetBindingAction("2", true) == second
        and label(1) == "1", "opened with that key held down: it is left to its addon, the rest are the flyout's, the icons count from 1 all the same")
    tap("E")
    theirs.attrs.hdown_1 = nil
    tap("E")
    check(menu:IsShown() and GetBindingAction("1", true) == first, "opened with it up, as when its layer is tapped on: the key is the flyout's")
    tap("E")
    -- a layer on, none of whose keys is this flyout's opener key
    theirs.attrs.lkey1_E = nil
    theirs.attrs.layer = 1
    tap("E")
    check(menu:IsShown() and GetBindingAction("1", true) == first, "a layer on with its key up does not keep the key from the flyout")
    tap("E")
    theirs.attrs.layer = nil
    FallensFlyouts_Layers(nil)
    check(opener("1") == one, "with no such addon about, the key opens its flyout as before")
    tap("E")
    check(label(1) == "1" and label(2) == "2", "and the spots have their own keys again")
    -- The names that addon reads off our root in its own snippets. They are a promise: a change
    -- here breaks it in a fight, where nothing can be worked out afresh.
    local promised = W.frames.FallensFlyoutsRoot.attrs
    local at = one .. "_1"
    check(promised.open == one and promised.units ~= nil and promised["opener" .. one] == "FallensFlyoutsOpener" .. one
        and promised["okeys" .. one] ~= nil and promised["okey" .. at] ~= nil and promised["obtn" .. at] ~= nil
        and promised["pkeys" .. one] ~= nil and promised["pkey" .. at] ~= nil
        and promised["pentry" .. at] == "FallensFlyoutsEntry" .. at and promised.ckeys ~= nil and promised.ckey1 ~= nil,
        "the root holds what that addon reads, under the names promised to it: the open flyout, each opener with its keys and clicks, the picks, the close keys")
    tap("E")
end

print("the settings: General on the addon's page, a Controller page of its own for what only a controller needs")
do
    -- Controller-only parts of Arrange live on the Controller page, not General.
    local main = page.arrange
    check(main.ranks ~= nil and main.hide ~= nil and main.twice ~= nil and main.icons == nil and main.around == nil
        and main.plate == nil and main.faces == nil,
        "the addon's page has the three settings for every flyout, and nothing of a controller's")
    local over = select(2, main.ranks:GetPoint())
    check(over ~= nil and over.text == "General", "they stand under a heading of their own, General: "
        .. tostring(over and over.text))
    local pad = NS.ControllerUI.panel
    local listed, auto
    for i, sub in ipairs(W.subcategories or {}) do
        if sub.frame == pad then listed = i end
        if sub.frame == NS.LibraryUI.panel then auto = i end
    end
    local sub = listed and W.subcategories[listed]
    check(sub ~= nil and sub.name == "Controller" and sub.parent == W.category and auto ~= nil and listed > auto,
        "the Controller page is a page of its own under the addon's, named Controller, listed after Your Flyouts")
    -- The addon is a home page, with General first under it.
    local general
    for i, one in ipairs(W.subcategories or {}) do
        if one.frame == NS.ProfileUI.panel then general = i end
    end
    check(general == 1 and W.subcategories[1].name == "General" and W.subcategories[auto].name == "Your Flyouts"
        and W.category.frame == NS.ProfileUI.home and W.category.name == "Fallen's Flyouts",
        "under the addon's home page: General first, then Your Flyouts")
    -- Profiles after Controller, Feedback last.
    local names = {}
    for i, one in ipairs(W.subcategories or {}) do names[i] = one.name end
    local profilesAt
    for i, one in ipairs(W.subcategories or {}) do
        if one.frame == NS.ProfileUI.profiles then profilesAt = i end
    end
    -- Keybindings and Automatic Flyouts have their own pages; Backups comes after Profiles.
    check(table.concat(names, ", ") == "General, Your Flyouts, Automatic Flyouts, Keybindings, Controller, Profiles, "
        .. "Backups, Feedback" and profilesAt == 6, "the pages in order: " .. table.concat(names, ", "))
    -- Pages are listed shut, as any addon's. With a controller, D-pad left from the addon's row goes onto the small
    -- button that opens them, and after a press of it the cursor is on the new row's. The home line fills its %s.
    do
        local home = NS.ProfileUI.home
        local function Row()
            local row = CreateFrame("Button", nil, UIParent)
            row.Toggle = CreateFrame("Button", nil, row)
            return row
        end
        local now, at = Row(), nil
        local hadList, hadGet, hadSet = SettingsPanel.CategoryList, SmartNavigation.GetCurrentButton,
            SmartNavigation.SetTargetButtonForFrame
        SettingsPanel.CategoryList = { elementList = {}, GetSelectedCategoryButton = function() return now end }
        SmartNavigation.GetCurrentButton = function() return at end
        SmartNavigation.SetTargetButtonForFrame = function(_, panel, button) if panel == SettingsPanel then at = button end end
        SMART_NAV_INPUT_DIRECTION = { LEFT = { dirKey = "left" }, RIGHT = { dirKey = "right" } }
        SmartNavigation_AddJumpNavigationOverride = function(button, way, to) button["to" .. way.dirKey] = to end
        local function frame() home.scripts.OnUpdate(home, 0.01) end
        home:Show()
        frame()
        local mouse = now.toleft == nil
        at = now
        frame()
        local steps = now.toleft == now.Toggle and now.Toggle.toright == now
        -- on the button, A: the game makes the list anew, its rows other frames
        at = now.Toggle
        frame()
        now, SettingsPanel.CategoryList.elementList = Row(), {}
        frame()
        local back = at == now.Toggle and now.toleft == now.Toggle
        -- the list made anew with the cursor elsewhere: it is left where it is
        at = now
        frame()
        local was = at
        now, SettingsPanel.CategoryList.elementList = Row(), {}
        frame()
        local left = at == was and now.toleft == now.Toggle
        home:Hide()
        SettingsPanel.CategoryList, SmartNavigation.GetCurrentButton, SmartNavigation.SetTargetButtonForFrame = hadList,
            hadGet, hadSet
        SMART_NAV_INPUT_DIRECTION, SmartNavigation_AddJumpNavigationOverride = nil, nil
        check(not W.category:IsExpanded() and mouse and steps and back and left, ("the addon's pages are shut under its "
            .. "name in the game's list; with a controller, left from its row is the button that opens them, right the "
            .. "row again, and after a press the cursor is on it still (%s %s %s %s)"):format(tostring(mouse),
            tostring(steps), tostring(back), tostring(left)))
        home:Hide()
        home:Show()
        check(home.icon.text ~= nil and not home.icon.text:find("%%s") and home.icon.text:find("flyout's bar button"),
            "the home page names the click that opens a flyout's window: " .. tostring(home.icon.text))
        home:Hide()
    end
    -- each page's own: General no longer holds the keys; Keybindings holds them, under its heading at its top; Your
    -- Flyouts holds the grid and no kinds that fill themselves; Automatic Flyouts holds those, its heading first
    do
        NS.KeysUI.Build()
        local keys = NS.KeysUI.panel.arrange
        local head = keys and keys.keysHead
        local onKeys = head ~= nil and head.text == "Flyout keybindings" and head.points[1][2] ~= nil
            and keys.keysNote.points[1][2] == head and keys.bind.point[2] == keys.keysNote
            and keys.keysShow.point[2] == keys.bind
            and keys.banners ~= nil and keys.keysFoot ~= nil
        local general = NS.ProfileUI.panel.arrange
        local foot = general and general.foot
        local underSlider = foot ~= nil and foot.points[1][2] == general.closeOn
        NS.LibraryUI.BuildPage()
        NS.AutoUI.Build()
        local lib, auto = NS.LibraryUI.panel, NS.AutoUI.panel
        check(onKeys and underSlider and NS.KeysUI.panel.name == "Keybindings" and lib.name == "Your Flyouts"
            and lib.top.text == "Your Flyouts" and lib.foot ~= nil and auto.name == "Automatic Flyouts"
            and auto.top.text == "Automatic Flyouts" and auto.top.points[1][2] ~= lib.foot and auto.icons ~= nil,
            ("each page holds its own: the keys on Keybindings (%s), General ending under its slider (%s), Your "
            .. "Flyouts the grid, Automatic Flyouts the kinds under its own heading"):format(tostring(onKeys),
            tostring(underSlider)))
    end
    NS.ControllerUI.Build()
    local w = pad.arrange
    -- (the round background behind a flyout around its button is "Ring style" on the General page)
    check(w ~= nil and w.around ~= nil and w.faces ~= nil and w.plate == nil and w.ranks == nil and w.hide == nil,
        "it holds the two settings of gamepad mode, and none of the rest")
    local Arrange = NS.Arrange
    local function press(button) button.scripts.OnClick(button) end
    check(w ~= nil and #w.icons == 12 and w.off ~= nil, "and the arrange row: twelve icon places, Previous, Next and Take Off")
    -- The Controller page says it is only for controllers, and that a drop onto the plus makes flyouts.
    local live = w.live and w.live.text or ""
    check(live:find("Only for playing with a controller", 1, true) == 1 and live:find("none of this page is needed", 1, true) ~= nil
        and live:find("onto a bar button, where the + appears", 1, true) ~= nil,
        "its first words: only for a controller; with a mouse a flyout is made by a drag onto the +")
    -- the page up, as when it is being used: it follows what changes on the bars
    pad:Show()
    flushAll()
    check(w.which.text == "1 of 1: Spell 101" and w.icons[3].shown and not w.icons[4].shown and not w.off:IsEnabled(),
        "it shows the flyout on the bars, an icon for each of its three")
    press(w.icons[3])
    check(Arrange.Held() == 3 and w.icons[3].scale == 1.25 and w.icons[3].ring.shown and w.off:IsEnabled()
        and w.status.text:find("Spell 502", 1, true) ~= nil, "a press picks an icon up: it grows, and the page says what comes next")
    press(w.icons[1])
    check(order() == "502 101 501" and Arrange.Held() == nil and w.icons[1].scale == 1, "a press on another place moves it there")
    press(w.icons[1])
    press(w.icons[1])
    check(order() == "502 101 501" and Arrange.Held() == nil, "a second press on the picked icon puts it down where it was")
    press(w.icons[1])
    press(w.icons[3])
    check(order() == "101 501 502", "and it goes back the same way")
    W.combat = true
    press(w.icons[1])
    press(w.icons[2])
    check(order() == "101 501 502" and W.errors[#W.errors]:find("fight"), "in a fight nothing moves")
    W.combat = false
    press(w.icons[3])
    press(w.off)
    check(count(one) == 2 and lastChat("taken off") == nil and Arrange.Held() == nil,
        "Take Off takes the picked icon off its flyout")
    stack("ActionButton1", 502)
    stack("ActionButton2", 601)
    check(order() == "101 501 502" and w.which.text == "1 of 2: Spell 101" and w.next:IsEnabled(), "with two flyouts on the bars, Next is there")
    press(w.next)
    check(w.which.text:find("^2 of 2: ") ~= nil and w.icons[2].shown and not w.icons[3].shown, "Next shows the other flyout")
    press(w.next)
    check(w.which.text == "1 of 2: Spell 101", "and round to the first again")
    NS.Flyouts.Remove(NS.Flyouts.At("ActionButton2"), 2)
    check(w.which.text == "1 of 1: Spell 101", "a flyout taken away elsewhere is gone from the page too")
    press(w.icon)
    check(NS.Icon.Target() == NS.Flyouts.At("ActionButton1") and NS.Icon.Target() ~= nil,
        "Icon and Name opens the icon and name window for the flyout shown, as a right-click on its button does")
    W.frames.FallensFlyoutsIconPopup:Hide()
    pad:Hide()
end

print("an upright bar whose other buttons are empty and hidden")
do
    -- Each button of this bar sits in a holder of no bar's shape; a hidden neighbor must not turn the flyout.
    local hadPlaced = W.placed
    W.placed = W.placed or {}
    local edge = {}
    for i = 1, 3 do
        local holder = CreateFrame("Frame", nil, UIParent)
        edge[i] = actionButton("EdgeBarButton" .. i, 30 + i, holder)
        edge[i].cx, edge[i].cy = 1880, 300 + i * 40
    end
    W.placed[33] = 821
    fire("ACTIONBAR_SLOT_CHANGED", 33)
    flushAll()
    edge[1]:Hide()
    edge[2]:Hide()
    stack("EdgeBarButton3", 822)
    local _, edgeUnit = NS.Flyouts.At("EdgeBarButton3")
    check(edgeUnit ~= nil and edgeUnit.way == "LEFT" and edgeUnit.runs:find("up and down", 1, true) ~= nil,
        "with the buttons beside it hidden, the bar is still read as upright: the flyout opens to the side")
    edge[2]:Show()
    NS.Flyouts.Moved()
    NS.Flyouts.Follow()
    check(edgeUnit.way == "LEFT", "and it opens the same way when one of them is shown")
    local edgeFlyout = NS.Flyouts.At("EdgeBarButton3")
    if edgeFlyout then NS.Flyouts.Remove(edgeFlyout, 2) end
    W.placed[33] = nil
    if not hadPlaced then W.placed = nil end
    for i = 1, 3 do edge[i]:GetParent():Hide() end
    fire("ACTIONBAR_SLOT_CHANGED", 33)
    flushAll()
    check(NS.Flyouts.At("EdgeBarButton3") == nil and order() == "101 501 502", "the bars are as before")
end

print("a pickup reads no frames anew; a bar button made since is found as the mouse comes onto it")
do
    -- A pickup must not re-read the bar buttons by a walk of every frame.
    local B, D = NS.Bars, NS.Drop
    local hadPlaced, hadFoci = W.placed, W.foci
    W.placed = W.placed or {}
    W.cursor = nil
    fire("CURSOR_CHANGED")
    flushAll()
    B.All(true)
    -- a walk of the frames begins by asking for the first of them
    local walks, enumerate = 0, EnumerateFrames
    EnumerateFrames = function(prev)
        if prev == nil then walks = walks + 1 end
        return enumerate(prev)
    end
    -- well over five seconds on, an item out of the bags onto the cursor
    for _ = 1, 3 do flush() end
    walks = 0
    W.cursor = { "item", 4540 }
    fire("CURSOR_CHANGED")
    local marks = 0
    for _, button in ipairs(B.Known()) do
        local tab = D.Tab(button:GetName())
        if tab and tab:IsShown() then marks = marks + 1 end
    end
    check(walks == 0 and marks > 0,
        ("an item picked up long after the last reading: the marks are up (%d) and no frame is walked for it: %d walks")
        :format(marks, walks))
    W.cursor = nil
    fire("CURSOR_CHANGED")
    flushAll()
    -- a bar addon makes a button while one plays, and an ability is on it
    local holder = CreateFrame("Frame", nil, UIParent)
    local late = actionButton("LateBarButton1", 44, holder)
    W.placed[44] = 821
    fire("ACTIONBAR_SLOT_CHANGED", 44)
    flushAll()
    for _ = 1, 3 do flush() end
    walks = 0
    W.cursor = { "spell", 7, "spell", 822, 822 }
    fire("ACTIONBAR_SHOWGRID")
    local tab = D.Tab("LateBarButton1")
    check(walks == 0 and not (tab and tab:IsShown()),
        "a spell picked up after that: no frame is walked, and the button made since, not read yet, has no plus")
    -- the mouse onto a button long known: nothing is read
    W.foci = { W.frames.ActionButton1 }
    drawn()
    check(walks == 0, "the mouse onto a button long known reads nothing anew: " .. walks)
    -- onto the one made since
    W.foci = { late }
    drawn()
    tab = D.Tab("LateBarButton1")
    check(walks == 1 and tab ~= nil and tab:IsShown(),
        "the mouse onto the button made since: the bar buttons are read anew, once, and it has its plus: " .. walks)
    drawn()
    drawn()
    check(walks == 1, "and nothing more is read while the mouse rests on it: " .. walks)
    -- set down there: the plus takes it, as on any button
    tab.scripts.OnReceiveDrag(tab)
    flushAll()
    local made = NS.Flyouts.At("LateBarButton1")
    check(made ~= nil and #made.entries == 2, "and a drop on that plus makes its flyout")
    -- the cursor empty again: the frame under the mouse is looked at no more
    W.cursor = nil
    fire("CURSOR_CHANGED")
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    walks = 0
    W.foci = { W.frames.ActionButton2 }
    drawn()
    check(walks == 0, "with nothing carried no frame is walked")
    EnumerateFrames = enumerate
    if made then NS.Flyouts.Remove(made, 2) end
    W.placed[44] = nil
    if not hadPlaced then W.placed = nil end
    holder:Hide()
    W.foci = hadFoci
    fire("ACTIONBAR_SLOT_CHANGED", 44)
    flushAll()
    check(NS.Flyouts.At("LateBarButton1") == nil, "the bars are as before")
end

print("ranks of one spell in a flyout stand in rank order, whichever the button holds")
do
    local hadPlaced = W.placed
    W.placed = W.placed or {}
    W.ranks = { [9001] = { "Mend", 1 }, [9002] = { "Mend", 2 }, [9003] = { "Mend", 3 } }
    local function ids(flyout)
        local out = {}
        for i, entry in ipairs(flyout.entries) do out[i] = tostring(entry.id) end
        return table.concat(out, " ")
    end
    -- the button holds rank 2; rank 1 is dragged onto it
    W.placed[8] = 9002
    fire("ACTIONBAR_SLOT_CHANGED", 8)
    flushAll()
    stack("ActionButton8", 9001)
    local ranked = NS.Flyouts.At("ActionButton8")
    check(ranked ~= nil and ids(ranked) == "9001 9002" and ranked.main.id == 9002,
        "rank 1 put onto rank 2: rank 1 is the first icon, and the button keeps its own")
    stack("ActionButton8", 777)
    stack("ActionButton8", 9003)
    check(ids(ranked) == "9001 9002 777 9003", "another spell among them stays where it was put")
    NS.Flyouts.Move(ranked, 4, 1)
    check(ids(ranked) == "9001 9002 9003 777", "a rank moved by hand ahead of the lower ones: they stand in order in the places they hold")
    NS.Flyouts.Move(ranked, 4, 2)
    check(ids(ranked) == "9001 777 9002 9003", "the other spell moved in among them: it stays there, the ranks in order around it")
    -- the game names no rank for one of them: the spells' own numbers decide
    W.ranks[9002][2] = nil
    NS.Flyouts.Move(ranked, 4, 1)
    check(ids(ranked) == "9001 9002 777 9003", "with a rank the game does not name, they go by the spells' own numbers")
    W.ranks[9002][2] = 2
    local box = page.arrange.ranks
    check(box ~= nil and box:GetChecked() and NS.Flyouts.Ranked(), "the settings page has a check box for it, on to begin with")
    box.checked = false
    box.scripts.OnClick(box)
    NS.Flyouts.Move(ranked, 4, 1)
    check(not NS.Flyouts.Ranked() and ids(ranked) == "9003 9001 9002 777" and NS.Profiles.Data().unranked == true,
        "turned off there, the order is the player's own, and the profile remembers")
    box.checked = true
    box.scripts.OnClick(box)
    check(NS.Flyouts.Ranked() and ids(ranked) == "9001 9002 9003 777" and NS.Profiles.Data().unranked == nil,
        "turned on again, the ranks stand in order at once")
    W.combat = true
    box.checked = false
    box.scripts.OnClick(box)
    check(NS.Flyouts.Ranked() and box:GetChecked(), "in a fight the setting does not change, and the box shows it")
    W.combat = false
    while #ranked.entries > 1 and NS.Flyouts.At("ActionButton8") do NS.Flyouts.Remove(ranked, 1) end
    W.placed[8] = nil
    W.ranks = nil
    if not hadPlaced then W.placed = nil end
    fire("ACTIONBAR_SLOT_CHANGED", 8)
    flushAll()
    check(NS.Flyouts.At("ActionButton8") == nil and order() == "101 501 502", "the bars are as before")
end

print("flyouts that fill themselves from the bags: food, drink and the rest, each kind apart")
do
    local Auto = NS.Auto
    local hadPlaced = W.placed
    W.placed = W.placed or {}
    W.macros, W.level = {}, 10
    -- sub: the game's kind (5 food and drink, 1 potion, 2 elixir); level: how good; needs: the level to use it
    W.items = {
        [4540] = { sub = 5, level = 5 }, [4541] = { sub = 5, level = 15, needs = 5 },
        [4542] = { sub = 5, level = 25, needs = 15 }, [4543] = { sub = 5, level = 20, needs = 10 },
        [159] = { sub = 5, drink = true, level = 5 }, [1179] = { sub = 5, drink = true, level = 15, needs = 5 },
        [118] = { sub = 1, level = 5 }, [5997] = { sub = 2, level = 5 },
    }
    W.bags = { 4540, 159, 4541, 118, 4542, 777777 }
    local function ids(flyout)
        local out = {}
        for i, entry in ipairs(flyout and flyout.entries or {}) do out[i] = tostring(entry.id) end
        return table.concat(out, " ")
    end
    local function bags(list)
        W.bags = list
        fire("BAG_UPDATE_DELAYED")
        drawn()
        flushAll()
    end
    local picked, macroName = Auto.Pick("food")
    check(picked == true and macroName == "Food" and W.cursor ~= nil and W.cursor[1] == "macro" and W.cursor[2] == "Food",
        "picked, a macro named for the kind is on the cursor")
    check(W.macros.Food ~= nil and W.macros.Food[1] == 133952 and W.macros.Food[2] == "#fallensflyouts food",
        "it is made with the kind's own fixed icon, never an item's, and marked as the addon's")
    check(NS.Flyouts.At("ActionButton9") == nil, "nothing is on a bar until it is dropped on one")
    PlaceAction(9)
    flushAll()
    local food, foodUnit = NS.Flyouts.At("ActionButton9")
    check(food ~= nil and food.auto == "food" and ids(food) == "4541 4540",
        "dropped on a bar button, its flyout is the food in the bags this character can eat, the best first")
    check(food ~= nil and food.main.kind == "macro" and food.main.id == "Food", "the macro leads it and is no icon in it")
    local before = #W.casts
    mouse(W.frames.ActionButton9)
    check(foodUnit ~= nil and foodUnit.menu:IsShown() and #W.casts == before, "a press on the button opens it")
    do
        -- an item's range: asked outside a fight, never in one (the client keeps that call from addons there)
        local function keyColor(i)
            local c = entry(foodUnit.index, i).key.color
            return c and table.concat(c, ",")
        end
        local caught = #W.caught
        W.target, W.farItems = true, { [4541] = true }
        fire("PLAYER_TARGET_CHANGED")
        drawn()
        check(keyColor(1) == "1,0.1,0.1" and keyColor(2) == "0.8,0.8,0.8", "an item out of range of the target has its key red too")
        W.combat = true
        fire("PLAYER_TARGET_CHANGED")
        drawn()
        C_Timer.After(0, function() end)
        flushAll()
        check(#W.caught == caught and keyColor(1) == "0.8,0.8,0.8", "in a fight an item's range is not asked: no error, no red")
        W.combat = false
        W.target, W.farItems = nil, nil
        fire("PLAYER_TARGET_CHANGED")
        drawn()
        check(keyColor(1) == "0.8,0.8,0.8" and #W.caught == caught, "no target: its key is gray again")
    end
    do
        -- a flyout that fills itself takes nothing by hand, in a fight as out of one
        local held = #food.entries
        C_Spell.PickupSpell(501)
        DropOn(entry(foodUnit.index, 1))
        check(#food.entries == held and W.cursor ~= nil and W.errors[#W.errors] == "That flyout fills itself.",
            "a drop on an icon of a flyout that fills itself is refused in red")
        W.cursor = nil
        W.combat = true
        C_Spell.PickupSpell(501)
        DropOn(foodUnit.opener)
        check(#food.entries == held and W.cursor ~= nil and W.errors[#W.errors] == "That flyout fills itself.",
            "in a fight a drop on the arrow of a flyout that fills itself is refused in red")
        W.combat = false
        W.cursor = nil
        fire("ACTIONBAR_HIDEGRID")
    end
    mouse(entry(foodUnit.index, 1))
    check(W.casts[#W.casts] == "item:item:4541" and not foodUnit.menu:IsShown(), "a pick eats that food and shuts it")
    bags({ 4540, 159, 118, 4542 })
    check(ids(NS.Flyouts.At("ActionButton9")) == "4540", "the last of one eaten: it is gone from the flyout")
    bags({ 4540, 159, 118, 4542, 4541, 4543 })
    check(ids(NS.Flyouts.At("ActionButton9")) == "4543 4541 4540", "more food in the bags: it is in the flyout, in its place by how good it is")
    fire("PLAYER_LEVEL_UP", 15)
    flushAll()
    check(ids(NS.Flyouts.At("ActionButton9")) == "4542 4543 4541 4540", "a level gained: food that needed it joins")
    -- nothing on a bar changes in a fight
    W.combat = true
    bags({ 159, 118 })
    check(ids(NS.Flyouts.At("ActionButton9")) == "4542 4543 4541 4540", "in a fight the flyout stays as it was")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    flushAll()
    check(NS.Flyouts.At("ActionButton9") == nil and W.placed[9][2] == "Food", "the fight over and no food left: the button is its macro alone")
    bags({ 4540, 159, 118, 1179, 5997 })
    check(ids(NS.Flyouts.At("ActionButton9")) == "4540", "food again, the flyout is back by itself")
    -- drink is a kind apart, and so are the rest
    Auto.Pick("drink")
    PlaceAction(10)
    flushAll()
    check(ids(NS.Flyouts.At("ActionButton10")) == "1179 159" and W.macros.Drink[1] == 132793,
        "the drink flyout holds the drinks and no food, under its own icon")
    -- Conjured Crystal Water: spell 22734 named Drink, icon 132805, not the other waters' 132794.
    W.items[8079] = { sub = 5, level = 20, needs = 5, spell = 22734 }
    W.spellNames = { [430] = "Drink", [22734] = "Drink", [433] = "Food" }
    bags({ 4540, 159, 118, 1179, 5997, 8079 })
    check(ids(NS.Flyouts.At("ActionButton10")) == "8079 1179 159" and ids(NS.Flyouts.At("ActionButton9")) == "4540",
        "a drink casting a spell named Drink with an icon of its own is in the Drink flyout, not the Food one: "
        .. ids(NS.Flyouts.At("ActionButton10")) .. " | " .. ids(NS.Flyouts.At("ActionButton9")))
    W.items[8079], W.spellNames = nil, nil
    bags({ 4540, 159, 118, 1179, 5997 })
    check(ids({ entries = (Auto.Entries("potions")) }) == "118" and ids({ entries = (Auto.Entries("elixirs")) }) == "5997"
        and ids({ entries = (Auto.Entries("scrolls")) }) == "", "potions and elixirs are each their own kind; a kind with nothing is empty")
    -- more kinds of food than a flyout holds
    for id = 4550, 4563 do W.items[id] = { sub = 5, level = id - 4500 } end
    bags({ 4540, 4550, 4551, 4552, 4553, 4554, 4555, 4556, 4557, 4558, 4559, 4560, 4561, 4562, 4563 })
    check(ids(NS.Flyouts.At("ActionButton9")) == "4563 4562 4561 4560 4559 4558 4557 4556 4555 4554 4553 4552",
        "with more than twelve kinds of food, the twelve best are shown")
    bags({ 4540, 159, 118, 1179, 5997 })
    -- The game loads an item only once it is asked about, and sends word of it then. One it has yet to load is
    -- left out and asked about, and joins when the word comes.
    W.items[4544] = { sub = 5, level = 30, unknown = true, held = true }
    W.itemsAsked = nil
    bags({ 4540, 159, 4544 })
    check(ids(NS.Flyouts.At("ActionButton9")) == "4540", "an item the game has no word on yet is left out for now")
    check(W.itemsAsked ~= nil and (W.itemsAsked[4544] or 0) > 0 and W.itemsAsked[4544] < 100,
        "the game is asked about it, and not without end while no word comes: " .. tostring(W.itemsAsked and W.itemsAsked[4544]))
    W.items[4544].unknown, W.items[4544].held = nil, nil
    fire("GET_ITEM_INFO_RECEIVED", 4544)
    flushAll()
    check(ids(NS.Flyouts.At("ActionButton9")) == "4544 4540", "and joins when the word comes")
    -- Items the game has not loaded yet are asked about, so each lands in its flyout.
    W.items[4545] = { sub = 5, level = 35, unknown = true }
    W.items[1205] = { sub = 5, drink = true, level = 25, unknown = true }
    bags({ 4540, 159, 4544, 4545, 1205 })
    check(ids(NS.Flyouts.At("ActionButton9")) == "4545 4544 4540" and ids(NS.Flyouts.At("ActionButton10")) == "1205 159",
        "food and drink the game had yet to load are in their flyouts a moment on, with nothing done to the bags: "
            .. ids(NS.Flyouts.At("ActionButton9")) .. " | " .. ids(NS.Flyouts.At("ActionButton10")))
    -- the game loads one and sends no word of it
    W.items[4546] = { sub = 5, level = 40, unknown = true }
    W.wordless = true
    bags({ 4540, 159, 4544, 4545, 1205, 4546 })
    W.wordless = nil
    check(ids(NS.Flyouts.At("ActionButton9")) == "4546 4545 4544 4540",
        "one that is loaded with no word sent is in its flyout all the same: " .. ids(NS.Flyouts.At("ActionButton9")))
    -- Known item facts hold while the game says nothing, so no layout shuts an open flyout.
    W.items[4545].unknown, W.items[4545].held = true, true
    W.itemsAsked = nil
    bags({ 4540, 159, 4544, 4545, 1205, 4546 })
    check(ids(NS.Flyouts.At("ActionButton9")) == "4546 4545 4544 4540" and (W.itemsAsked and W.itemsAsked[4545] or 0) > 0,
        "an item the game answered for before and says nothing of now stays in its flyout, and is asked about: "
            .. ids(NS.Flyouts.At("ActionButton9")))
    W.items[4545].unknown, W.items[4545].held = nil, nil
    do
        -- a laying out that nothing the player did asked for waits for an open flyout to be shut
        local _, shown = NS.Flyouts.At("ActionButton9")
        mouse(W.frames.ActionButton9)
        W.items[4547] = { sub = 5, level = 45 }
        bags({ 4540, 159, 4544, 4545, 1205, 4546, 4547 })
        check(shown ~= nil and shown.menu:IsShown() and ids(NS.Flyouts.At("ActionButton9")) == "4546 4545 4544 4540",
            "more food in the bags while the Food flyout is open: it stays open, as it is: "
                .. ids(NS.Flyouts.At("ActionButton9")))
        NS.Flyouts.Shut()
        flushAll()
        local after, hidden = NS.Flyouts.At("ActionButton9")
        check(hidden ~= nil and not hidden.menu:IsShown() and ids(after) == "4547 4546 4545 4544 4540",
            "shut, it is laid out with the new food: " .. ids(after))
        W.items[4547] = nil
    end
    bags({ 4540, 159, 4544 })
    -- it is not changed by hand
    local errorsBefore = #W.errors
    stack("ActionButton9", 777)
    food = NS.Flyouts.At("ActionButton9")
    check(ids(food) == "4544 4540" and #W.errors == errorsBefore + 1 and W.errors[#W.errors]:find("fills itself", 1, true) ~= nil,
        "something dropped on its plus is refused, with the reason")
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    local removed, whyNot = NS.Flyouts.Remove(food, 1)
    check(removed == false and whyNot ~= nil and NS.Flyouts.Move(food, 2, 1) == false and ids(food) == "4544 4540",
        "its icons are not taken off or moved by hand")
    do
        -- An auto macro renamed in the game's macro window keeps working.
        local drink = NS.Flyouts.At("ActionButton10")
        local function rename(from, to)
            EditMacro(from, to)
            fire("ACTIONBAR_SLOT_CHANGED", 10)
            fire("UPDATE_MACROS")
            drawn()
            flushAll()
        end
        rename("Drink", "Drink2")
        local after, unit = NS.Flyouts.At("ActionButton10")
        mouse(W.frames.ActionButton10)
        local opens = unit ~= nil and unit.menu:IsShown()
        NS.Flyouts.Shut()
        flushAll()
        check(drink ~= nil and after == drink and after.main.id == "Drink2" and ids(after) == "159" and opens
            and Auto.Macro("drink") == "Drink2",
            "its macro renamed in the game's window: the flyout goes by the new name, on its button, and opens: "
            .. tostring(after and after.main.id) .. ", " .. tostring(opens))
        W.cursor = nil
        local picked, name = Auto.Pick("drink")
        check(picked == true and name == "Drink2" and W.macros.Drink == nil and W.cursor ~= nil and W.cursor[2] == "Drink2",
            "picked from the addon again: the renamed macro is picked up, and no second one is made")
        W.cursor = nil
        bags({ 4540, 159, 4544, 1179 })
        local kept = NS.Flyouts.At("ActionButton10")
        check(kept == drink and kept.main.id == "Drink2" and ids(kept) == "1179 159",
            "the bags changed: it stays with the renamed macro and fills itself as ever: " .. ids(kept))
        rename("Drink2", "Drink")
        local back = NS.Flyouts.At("ActionButton10")
        check(back == drink and back.main.id == "Drink" and W.macros.Drink2 == nil,
            "named back: the flyout goes by its first name again, on its button")
        bags({ 4540, 159, 4544 })
    end
    -- a name already taken by a macro of the player's own
    W.macros.Potions = { 1, "/cast Something" }
    local _, potionName = Auto.Pick("potions")
    check(potionName == "Potions 2" and W.macros.Potions[2] == "/cast Something" and Auto.Macro("potions") == "Potions 2",
        "a macro of the player's own with that name is left alone: ours takes the next name")
    W.cursor = nil
    W.macroFull = true
    local elixir, whyFull = Auto.Pick("elixirs")
    check(elixir == false and whyFull == Auto.TEXT.full, "with the macro list full it says so and makes nothing")
    W.macroFull = nil
    W.combat = true
    check(Auto.Pick("scrolls") == false and W.macros.Scrolls == nil, "in a fight nothing is made or picked up")
    W.combat = false
    -- the settings page, and the same from chat
    local autoPage = NS.AutoUI.panel
    NS.AutoUI.Build()
    check(#autoPage.icons == #Auto.Shown() and autoPage.icons[1].icon.texture == 133952,
        "the settings page has an icon for each kind, the kind's own")
    W.cursor = nil
    autoPage.icons[2].scripts.OnClick(autoPage.icons[2])
    check(W.cursor ~= nil and W.cursor[2] == "Drink", "a click on one picks its macro up")
    W.cursor = nil
    autoPage.icons[1].scripts.OnDragStart(autoPage.icons[1])
    check(W.cursor ~= nil and W.cursor[2] == "Food", "so does a drag")
    W.cursor = nil
    SlashCmdList.FALLENSFLYOUTS("drink")
    check(W.cursor ~= nil and W.cursor[2] == "Drink", "and /ff drink from chat")
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    -- the bars as they were
    local all = NS.Flyouts.List()
    for i = #all, 1, -1 do
        if all[i].auto then offBars(all, i) end
    end
    W.placed[9], W.placed[10] = nil, nil
    W.macros, W.items, W.bags, W.level, W.macroCount = nil, nil, nil, nil, nil
    if not hadPlaced then W.placed = nil end
    NS.Flyouts.Apply()
    for _, slot in ipairs({ 9, 10 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    flushAll()
    check(NS.Flyouts.At("ActionButton9") == nil and NS.Flyouts.At("ActionButton10") == nil and order() == "101 501 502",
        "the bars are as before")
end

print("flyouts leave out the items the player has none of, till there are some again")
do
    local hadPlaced = W.placed
    W.placed = W.placed or {}
    local function ids(flyout)
        local out = {}
        for i, entry in ipairs(flyout and flyout.entries or {}) do out[i] = tostring(entry.id) end
        return table.concat(out, " ")
    end
    local function bags(list)
        W.bags = list
        fire("BAG_UPDATE_DELAYED")
        drawn()
        flushAll()
    end
    local function stackItem(host, id)
        W.cursor = { "item", id }
        fire("ACTIONBAR_SHOWGRID")
        local tab = tabOf(host)
        tab.scripts.OnReceiveDrag(tab)
        flushAll()
    end
    W.bags = { 601, 602, 603 }
    W.placed[8] = 9101
    fire("ACTIONBAR_SLOT_CHANGED", 8)
    flushAll()
    for _, id in ipairs({ 601, 602, 603 }) do stackItem("ActionButton8", id) end
    local own = NS.Flyouts.At("ActionButton8")
    check(own ~= nil and ids(own) == "9101 601 602 603", "a flyout of a spell and three items, made by hand")
    -- With hiding off, an item of none stays in a hand-made flyout.
    check(not NS.Flyouts.Hiding() and NS.Profiles.Data().hideLacking == nil, "the setting is off as shipped")
    bags({ 601, 603 })
    check(ids(own) == "9101 601 602 603", "off, an item the player has none of stays in the flyout")
    check(NS.Flyouts.SetHiding(true) == true and ids(own) == "9101 601 603" and #NS.Flyouts.Full(own) == 4
        and NS.Profiles.Data().hideLacking == true,
        "turned on, the flyout leaves that one out and keeps it in mind, and the profile remembers")
    bags({ 601, 602, 603 })
    check(ids(own) == "9101 601 602 603", "the item in the bags again: it is back, in its old place")
    bags({ 603 })
    check(ids(own) == "9101 603", "two of them gone at once")
    -- changed by hand while some are left out
    NS.Flyouts.Move(own, 2, 1)
    bags({ 601, 602, 603 })
    check(ids(own) == "603 601 602 9101", "an icon moved while others were left out: those come back in the places they had")
    bags({ 602, 603 })
    stackItem("ActionButton8", 602)
    check(#NS.Flyouts.Full(own) == 4, "an item that is in it already is not added a second time, shown or not")
    NS.Flyouts.Remove(own, 1)
    bags({ 601, 602, 603 })
    check(ids(own) == "601 602 9101", "one taken off by hand is gone for good; the ones left out were not")
    -- room is counted on the whole
    for id = 604, 612 do
        W.bags[#W.bags + 1] = id
        stackItem("ActionButton8", id)
    end
    bags({ 601 })
    local errorsBefore = #W.errors
    W.bags[#W.bags + 1] = 613
    stackItem("ActionButton8", 613)
    -- (with something carried, what it hides shows too)
    local all = #own.entries == 12
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    check(all and #NS.Flyouts.Full(own) == 12 and ids(own) == "601 9101" and #W.errors == errorsBefore + 1,
        "full is full, though only two of the twelve show; with something carried all twelve do")
    -- its own window open: all of them show, in their places, an open flyout staying open; shut: hidden again
    NS.Flyouts.Show(NS.Flyouts.UnitOf(own).index)
    NS.Icon.Open(own)
    local edited, stays = #own.entries, NS.Flyouts.Open() ~= nil
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    NS.Flyouts.Shut()
    flushAll()
    check(edited == 12 and stays and ids(own) == "601 9101", ("while its window is open it shows every item, the open "
        .. "flyout staying open; the window shut, those of none are hidden again (%s %s %s)"):format(tostring(edited),
        tostring(stays), ids(own)))
    -- none of its items, and the spell taken off: nothing to show, yet still reached from the settings
    bags({})
    check(ids(own) == "9101" and NS.Flyouts.At("ActionButton8") == own, "with none of the items it shows what is left: the spell")
    NS.Arrange.Refresh()
    local box = page.arrange.hide
    check(box ~= nil and box:GetChecked(), "the settings page has a check box for it under General, ticked")
    check(box.tip:find("Flyouts you make by hand", 1, true) == 1
        and box.tip:find("Automatic flyouts always show only what is in your bags.", 1, true) ~= nil,
        "its tooltip says it is for flyouts made by hand, and that automatic ones always show only what is in the "
            .. "bags: " .. tostring(box.tip))
    -- what is saved is the whole
    fire("PLAYER_LOGOUT")
    check(own.all == nil and #own.entries == 12, "what is saved is the whole flyout")
    NS.Flyouts.Apply()
    check(ids(own) == "9101" and #NS.Flyouts.Full(own) == 12, "and it is laid as before from that")
    box.checked = false
    box.scripts.OnClick(box)
    check(not NS.Flyouts.Hiding() and #own.entries == 12 and own.all == nil and NS.Profiles.Data().hideLacking == nil,
        "unticked: everything shows, whether the player has it or not, and nothing is kept in the profile: it is how "
            .. "flyouts are")
    W.combat = true
    box.checked = true
    box.scripts.OnClick(box)
    check(not NS.Flyouts.Hiding() and not box:GetChecked(), "in a fight the setting does not change, and the box shows it")
    W.combat = false
    -- a profile from before 1.1.10 with the box unticked (showLacking): off still, and the old word is dropped
    NS.Profiles.Data().showLacking = true
    check(not NS.Flyouts.Hiding(), "a profile that had the box unticked before has it off still")
    NS.Flyouts.SetHiding(true)
    check(NS.Profiles.Data().hideLacking == true and NS.Profiles.Data().showLacking == nil,
        "ticked again, the profile remembers, by the new word alone")
    -- taken apart from the front: its spell is no longer its first icon
    for _ = 1, 14 do
        local left = NS.Flyouts.At("ActionButton8")
        if left then NS.Flyouts.Remove(left, 1) end
    end
    W.placed[8], W.bags = nil, nil
    if not hadPlaced then W.placed = nil end
    fire("ACTIONBAR_SLOT_CHANGED", 8)
    flushAll()
    check(NS.Flyouts.At("ActionButton8") == nil and order() == "101 501 502", "the bars are as before")
end

print("the key that opened a flyout, pressed again, picks its spot: under a held modifier too")
do
    -- A shoulder held with D-pad down opens a flyout; pressed again it picks the spot by the button.
    local padOne, unit = NS.Flyouts.At("ActionButton1")
    W.base["SHIFT-PADDDOWN"] = "ACTIONBUTTON1"
    rebound()
    NS.Bars.KeyMap(true)
    check(NS.Flyouts.Faces(padOne) == false, "made now and opened from the D-pad, a flyout picks with the D-pad")
    local first = "CLICK FallensFlyoutsEntry" .. unit.index .. "_1:Key"
    check(opener("SHIFT-PADDDOWN") == one, "a D-pad button under a held shoulder is the flyout's key")
    local castsBefore = #W.casts
    tap("SHIFT-PADDDOWN")
    check(unit.menu:IsShown() and GetBindingAction("SHIFT-PADDDOWN", true) == first and GetBindingAction("PADDDOWN", true) == first,
        "open, that same press is the pick of the spot the D-pad's down stands for, with the shoulder held or let go")
    tap("SHIFT-PADDDOWN")
    check(W.casts[#W.casts] == "spell:101" and #W.casts == castsBefore + 1 and not unit.menu:IsShown(),
        "pressed again it casts that spot and shuts the flyout: it is not just shut")
    tap("SHIFT-PADDDOWN")
    tap("SHIFT-PADDUP")
    check(W.casts[#W.casts] == "spell:502" and not unit.menu:IsShown(), "the other D-pad buttons under the shoulder pick their spots as before")
    W.base["SHIFT-PADDDOWN"] = nil
    rebound()
    check(opener("SHIFT-PADDDOWN") == nil and opener("1") == one, "the key taken away, all is as before")
end

print("the mouse on an icon: nothing on the press, the pick on the release")
do
    local _, unit = NS.Flyouts.At("ActionButton1")
    local icon = entry(unit.index, 2)
    tap("E")
    local castsBefore = #W.casts
    click(icon, true)
    check(unit.menu:IsShown() and #W.casts == castsBefore, "a mouse press on an icon casts nothing: it may be the start of a move")
    -- Shift held with an icon dragged out must not cast it.
    W.shift = true
    icon.scripts.OnDragStart(icon)
    check(NS.Move.Moving() and #W.casts == castsBefore, "dragged from there, it is lifted and still nothing was cast")
    NS.Move.Cancel()
    W.shift = nil
    click(icon, true)
    click(icon, false)
    check(W.casts[#W.casts] == "spell:501" and #W.casts == castsBefore + 1 and not unit.menu:IsShown(),
        "pressed and let go on the icon, it casts once, on the release, and the flyout shuts")
    tap("E")
    tap("2")
    check(W.casts[#W.casts] == "spell:501" and #W.casts == castsBefore + 2, "a pick key still casts on its press")
    -- the tooltip of a spell names its rank, as the spellbook's does
    icon.scripts.OnEnter(icon)
    check(W.tip ~= nil and W.tip.id == 501 and W.tip.rank == true, "an icon's tooltip asks for the spell with its rank")
    if unit.menu:IsShown() then tap("E") end
end

print("turning a flyout: pulled by its end to open another way, or to lie along its button")
do
    local Turn = NS.Turn
    local flyout, unit = NS.Flyouts.At("ActionButton1")
    -- the bar in the open, lying flat, so that every shape has room
    local was = {}
    local function bar(y)
        for i = 1, 12 do
            local button = W.frames["ActionButton" .. i]
            was[i] = was[i] or { button.cx, button.cy }
            button.cx, button.cy = 900 + (i - 1) * 50, y
        end
        NS.Flyouts.Moved()
        NS.Flyouts.Follow()
    end
    bar(500)
    local function shape(side, run)
        for _, s in ipairs(Turn.Shapes(unit)) do
            if s.side == side and s.run == run then return s end
        end
    end
    local function pull(side, run)
        local s = shape(side, run)
        Turn.At(s.x, s.y)
    end
    check(unit.side == "UP" and unit.way == "UP" and flyout.side == nil and #Turn.Shapes(unit) == 16,
        "left alone it opens straight out the bar's way; there are sixteen shapes it could take")
    local START, CAP = NS.Art.NAMES.first, NS.Art.NAMES.last
    local function cut(piece) return table.concat(piece.cut, " ") end
    local function turned(degrees) return table.concat(NS.Art.CUT[degrees], " ") end
    check(unit.strip.first.atlas == START and unit.strip.capped == false,
        "straight out, the strip's near end is the open one, onto the button")
    check(Turn.Start(unit) == false, "a shut flyout is not turned")
    tap("E")
    check(unit.menu:IsShown() and (Turn.Grip() == nil or not Turn.Grip():IsShown()),
        "opened by its key with the mouse elsewhere, it shows nothing new: no grip")
    unit.menu.over = true
    Turn.Poll()
    local grip = Turn.Grip()
    check(grip ~= nil and grip:IsShown() and grip.point[2] == unit.menu and grip.point[3] == "TOP",
        "with the mouse on the open flyout, out of a fight, a grip shows at its far end")
    -- The grip: the game's four-arrow atlas, or the move cursor's file where the client lacks it.
    local kind, art = Turn.GripArt()
    W.noArt = "common-icon-move"
    local fileKind, file = Turn.GripArt()
    W.noArt = nil
    check(kind == "atlas" and art == "common-icon-move" and (grip.arrow.atlas == art or grip.arrow.texture == art)
        and fileKind == "file" and file == "Interface\\Cursor\\UI-Cursor-Move",
        "the grip is the game's four arrows: its atlas, or where the client lacks it, its move cursor's own file")
    unit.menu.over = nil
    Turn.Poll()
    check(grip:IsShown(), "the mouse just off it, the grip stays a moment, to be reached")
    W.clock = W.clock + 1
    Turn.Poll()
    check(not grip:IsShown(), "the mouse gone, so is the grip")
    unit.menu.over = true
    Turn.Poll()
    W.cursor = { "spell", 7, "spell", 777, 777 }
    Turn.Poll()
    check(not grip:IsShown(), "with something on the cursor, carried to the flyout, there is no grip in the way")
    W.cursor = nil
    Turn.Poll()
    check(grip:IsShown(), "the cursor empty again, it is back")
    check(Turn.Start(unit) == true and Turn.Turning(), "the grip grabbed, a turn is under way")
    pull("RIGHT", "RIGHT")
    check(unit.side == "RIGHT" and unit.way == "RIGHT" and unit.menu.point[1] == "LEFT" and unit.menu.point[3] == "RIGHT"
        and unit.menu:IsShown(), "pulled out to the right of the button, it opens to the right at once, still open")
    check(grip.point[3] == "RIGHT" and unit.arrow.point[1] == "RIGHT", "the grip is at its new end, and the button's arrow points that way")
    pull("UP", "RIGHT")
    check(unit.side == "UP" and unit.way == "RIGHT" and unit.menu.point[1] == "BOTTOMLEFT" and unit.menu.point[3] == "TOPLEFT",
        "pulled up and across, it lies as a row over the button, running right from it")
    check(unit.arrow.point[1] == "TOP" and entry(unit.index, 2).point[1] == "LEFT",
        "the arrow says above; the icons run along the row")
    -- A strip along its button has an end cap at its near end too, the end art turned about.
    check(unit.strip.capped == true and unit.strip.first.atlas == CAP and unit.strip.last.atlas == CAP
        and cut(unit.strip.first) == turned(270) and cut(unit.strip.last) == turned(90),
        "lying along the button, the strip is closed at both ends: the far end's art at the near end, turned about")
    -- and it can lie centered on its button
    local function centered(side, run)
        for _, s in ipairs(Turn.Shapes(unit)) do
            if s.side == side and s.run == run and s.mid then return s end
        end
    end
    local mid, corner = centered("UP", "RIGHT"), shape("UP", "RIGHT")
    local host = W.frames.ActionButton1
    -- The centering mark sits at the middle of that side of the button.
    check(mid ~= nil and corner ~= nil and not corner.mid and centered("UP", "LEFT") == nil and mid.x == host.cx
        and mid.y > host.cy and mid.y - host.cy < corner.x - host.cx,
        "each side has one centered shape, and its mark is by the middle of that side of the button, nearer than any end")
    -- a real pull is followed only once the mouse has stayed a moment: shapes passed on the way are not laid
    Turn.At(mid.x, mid.y, true)
    check(unit.mid ~= true and unit.way == "RIGHT" and unit.menu.point[1] == "BOTTOMLEFT",
        "the mouse just arrived at a mark, nothing is laid out yet")
    W.clock = W.clock + 0.05
    Turn.At(corner.x, corner.y, true)
    W.clock = W.clock + 0.05
    Turn.At(mid.x, mid.y, true)
    check(unit.mid ~= true, "passing over another mark on the way starts the wait again")
    W.clock = W.clock + 0.1
    Turn.At(mid.x + 3, mid.y - 2, true)
    check(unit.side == "UP" and unit.way == "RIGHT" and unit.mid == true and unit.menu.point[1] == "BOTTOM"
        and unit.menu.point[3] == "TOP" and unit.strip.capped == true,
        "pulled to that end it snaps centered: a row over the button, its middle over the button's middle")
    Turn.Stop()
    check(flyout.side == "UP" and flyout.run == "RIGHT" and flyout.mid == true, "let go, centered is the flyout's own shape")
    NS.Flyouts.Apply()
    tap("E")
    check(unit.mid == true and unit.menu.point[1] == "BOTTOM", "and it is kept when laid again")
    Turn.Start(unit)
    pull("UP", "RIGHT")
    check(unit.mid == false and flyout.mid == nil and unit.menu.point[1] == "BOTTOMLEFT", "pulled back to the corner shape it is off center again")
    pull("UP", "LEFT")
    check(unit.way == "LEFT" and unit.menu.point[1] == "BOTTOMRIGHT" and unit.menu.point[3] == "TOPRIGHT", "or running left")
    pull("LEFT", "DOWN")
    check(unit.side == "LEFT" and unit.way == "DOWN" and unit.menu.point[1] == "TOPRIGHT" and unit.menu.point[3] == "TOPLEFT",
        "beside the button it lies as a column, here running down")
    check(Turn.Stop() == true and not Turn.Turning() and flyout.side == "LEFT" and flyout.run == "DOWN" and unit.menu:IsShown(),
        "let go, the shape is the flyout's own from then on, and it is open as it was")
    tap("E")
    NS.Flyouts.Moved()
    NS.Flyouts.Follow()
    NS.Flyouts.Apply()
    check(unit.side == "LEFT" and unit.way == "DOWN", "laid again later, it keeps the shape")
    tap("E")
    Turn.Start(unit)
    pull("UP", "UP")
    Turn.Stop()
    check(flyout.side == nil and flyout.run == nil and unit.side == "UP", "pulled back to where the bar would open it, it is the bar's again")
    -- a shape that would leave the screen is not taken
    tap("E")
    bar(30)
    tap("E")
    local below = shape("DOWN", "DOWN")
    Turn.Start(unit)
    Turn.At(below.x, below.y)
    check(below.fits == false and unit.side ~= "DOWN", "a shape that would run off the screen is not offered")
    Turn.Stop()
    NS.Flyouts.SetShape(flyout, nil)
    -- in a fight
    W.combat = true
    fire("PLAYER_REGEN_DISABLED")
    check(not grip:IsShown() and Turn.Start(unit) == false, "in a fight there is no grip and nothing turns")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    flushAll()
    if unit.menu:IsShown() then tap("E") end
    -- stepped through from the settings, for those with no mouse
    bar(500)
    NS.Arrange.Refresh()
    local seen = {}
    for _ = 1, 16 do
        NS.ControllerUI.panel.arrange.turn.scripts.OnClick(NS.ControllerUI.panel.arrange.turn)
        seen[unit.side .. ">" .. unit.way .. (unit.mid and " centered" or "")] = true
    end
    local kinds = 0
    for _ in pairs(seen) do kinds = kinds + 1 end
    check(kinds == 16 and seen["DOWN>RIGHT centered"] and seen["LEFT>DOWN centered"] and flyout.side == nil,
        "the Turn button under Arrange steps through all sixteen, the centered ones among them, and comes round to the bar's own")
    unit.menu.over = nil
    for i = 1, 12 do W.frames["ActionButton" .. i].cx, W.frames["ActionButton" .. i].cy = was[i][1], was[i][2] end
    NS.Flyouts.SetShape(flyout, nil)
    NS.Flyouts.Moved()
    NS.Flyouts.Follow()
    check(unit.side == "UP" and unit.way == "UP" and order() == "101 501 502" and opener("1") == one, "the bars are as before")
end

print("the window's Advanced side holds all that is this flyout's own: the way it opens, its icons' keys, a controller's cross")
do
    -- Direction, icon keys and the controller cross are all in the flyout's own window.
    local F, Icon, Turn, K = NS.Flyouts, NS.Icon, NS.Turn, NS.Keys
    local flyout, unit = F.At("ActionButton1")
    local function open() rightClick(host) end
    local function cog() Icon.tabs[2].scripts.OnClick(Icon.tabs[2]) end
    local function okay()
        window:OkayButton_OnClick()
        flushAll()
    end
    local function cancel()
        window:CancelButton_OnClick()
        flushAll()
    end
    -- the bar in the open, so that every shape has room; near the screen's foot, so that none below has
    local was = {}
    local function bar(y)
        for i = 1, 12 do
            local button = W.frames["ActionButton" .. i]
            was[i] = was[i] or { button.cx, button.cy }
            button.cx, button.cy = 900 + (i - 1) * 50, y
        end
        F.Moved()
        F.Follow()
    end
    bar(500)
    open()
    cog()
    local adv = Icon.advanced
    local opens, pad, keys = adv.opens, adv.pad, adv.keys
    -- whether a frame's tip says what the mouse does on the flyout itself
    local function dragTip(frame)
        W.tipLines = nil
        frame.scripts.OnEnter(frame)
        local said = false
        -- With the grip's picture after the text, at a letter's height.
        for _, line in ipairs(W.tipLines or {}) do
            if line[1] == "Or drag the icon that shows past the end of the open flyout. |A:common-icon-move:14:14|a" then
                said = true
            end
        end
        frame.scripts.OnLeave(frame)
        return said
    end
    -- Advanced side: condensed, a red per-flyout line, one scrolling column.
    local content = adv.content
    check(adv.only.text == 'For this flyout only. "Default" follows the setting for every flyout: change those on the '
        .. 'General page (/ff).'
        and adv.only:GetParent() == adv and adv.only.textColor ~= nil and adv.only.textColor[1] == 1
        and adv.only.textColor[2] < 0.2 and adv.only.point[1] == "TOPLEFT",
        "first on the side, in red and over the part that scrolls: it is this flyout's alone, and where the setting for "
        .. "every flyout is")
    check(adv.view.scroll ~= nil and adv.view.scroll:GetScrollChild() == content and adv.head:GetParent() == content
        and adv.closingHead:GetParent() == content and opens:GetParent() == content and keys[1]:GetParent() == content,
        "under it the parts, on what the game's own scroll frame scrolls")
    -- the General page's order: its style first, its looks under the size, then its icons, opening and closing
    local heads = { adv.styleHead, adv.clicksHead, adv.looksHead, adv.iconsHead, adv.closingHead, adv.head, adv.keysHead,
        adv.listHead }
    local named, alike = {}, true
    for i, head in ipairs(heads) do named[i], alike = head.text, alike and head.font == adv.head.font end
    named = table.concat(named, ", ")
    check(named == "Flyout style, Keybind and clicks, Size and background, Icons, Opening and closing, Tooltip, "
        .. "Icon keys, Your Flyouts" and #heads == 8 and alike and adv.opensLabel.text == "Direction:"
        and adv.padLabel.text == "Picks icons with:" and adv.opensLabel.font ~= adv.head.font,
        "the parts, each a heading in one look: " .. named)
    -- one column: every heading and every row's words at the left edge, every drop down at one place past the
    -- longest words, one part under another
    local column, widest = true, 0
    local rows = { { adv.opensLabel, opens } }
    -- (the rows there for this flyout: one of a mode not in use is not)
    for key, drop in pairs(adv.sets) do
        if drop:IsShown() then rows[#rows + 1] = { adv.labels[key], drop } end
    end
    for _, row in ipairs(rows) do widest = math.max(widest, row[1]:GetStringWidth()) end
    for _, row in ipairs(rows) do
        column = column and row[1].point[4] == 0 and row[2].point[4] == adv.dropX and adv.dropX > widest
            and math.abs(row[1].point[5] - (row[2].point[5] - 12)) < 0.01 and row[2].point[4] + row[2].w <= 446
    end
    local function down(region) return -region.point[5] end
    for i, head in ipairs(heads) do
        column = column and head.point[4] == 0 and (i == 1 or down(heads[i - 1]) < down(head))
    end
    check(column and down(opens) < down(adv.clicksHead) and down(adv.labels.back) < down(adv.labels.indicator)
        and down(adv.labels.indicator) < down(adv.iconsHead) and down(adv.labels.ranks) < down(adv.closingHead)
        and down(adv.labels.hover) < down(adv.labels.away) and down(adv.labels.other) < down(adv.head),
        "one column: every row's words at the left, every drop down in one place past the longest words, each part "
        .. "wholly under the one before it")
    -- a sample button by the indicator's row, marked as this flyout's is, clear of the rows' drop downs
    local sample = adv.sample
    -- (with words as wide as the game's, where the test client's are half as wide again)
    local dropX = adv.dropX
    adv.dropX = 150
    Icon.Lay()
    check(sample:IsShown() and sample.point[2] == adv.sets.indicator
        and sample.point[3] == "RIGHT" and sample.arrow:IsShown() == (F.Indicator(flyout) ~= "hidden")
        and adv.dropX + adv.sets.indicator.w + 12 + 30 * sample:GetScale() <= 446,
        "a sample button stands right of the indicator's drop down, inside the side")
    adv.dropX = dropX
    Icon.Lay()
    -- no room kept for what is not there: Icon keys right under the tooltip's rows; with words of one's own picked, the
    -- box for them under that row, and the rest moved down for it
    local opening = down(adv.keysHead)
    check(not adv.box:IsShown() and down(adv.sets.hints) == down(adv.drop) + 27
        and opening == down(adv.sets.hints) + 27 + 8,
        ("with no box for words, its hints' row right under the tooltip's, and Icon keys under that (%d, the rows at %d "
        .. "and %d)"):format(opening, down(adv.drop), down(adv.sets.hints)))
    adv.drop.rows[3].pick()
    local moved = down(adv.keysHead)
    check(adv.box:IsShown() and down(adv.box) > down(adv.drop) and moved == opening + adv.box.h + 16
        and down(adv.box) + adv.box.h <= moved,
        ("words of one's own picked: the box under the tooltip's row, and Icon keys moved down for it (%d to %d)")
        :format(opening, moved))
    adv.drop.rows[1].pick()
    check(not adv.box:IsShown() and down(adv.keysHead) == opening, "picked away again: the room is gone with it")
    -- No controller in use: no Controller row, and Direction's tip says what the mouse does.
    check(W.pad == nil and not F.PadInUse() and not adv.padLabel:IsShown() and not pad:IsShown(),
        "with no controller the Controller row is not there")
    check(adv.opensNote == nil and dragTip(opens) and dragTip(adv.opensLabel.over),
        "what the mouse does on the flyout itself is in the tip of Direction's words and of its drop down, no line")
    W.tipLines = nil
    adv.labels.away.over.scripts.OnEnter(adv.labels.away.over)
    local wordsTip = W.tipLines and W.tipLines[1] and W.tipLines[1][1]
    W.tipLines = nil
    adv.sets.away.scripts.OnEnter(adv.sets.away)
    check(wordsTip == "Click elsewhere to shut a flyout" and W.tipLines[1][1] == wordsTip,
        "each row's words show the same tip as its drop down: " .. tostring(wordsTip))
    -- Each Default's tip ends with where it is set, by the settings page's own name for it.
    local function last(frame)
        W.tipLines = nil
        frame.scripts.OnEnter(frame)
        local line = W.tipLines and W.tipLines[#W.tipLines]
        frame.scripts.OnLeave(frame)
        return line and line[1]
    end
    local wheres = { last(adv.sets.away), last(adv.sets.size), last(adv.sets.back), last(adv.sets.clickLeft),
        last(adv.sets.keys), last(opens) }
    check(wheres[1] == '"Default" follows "Click elsewhere to shut a flyout" on the General page (/ff).'
        and wheres[2] == '"Default" follows "Flyout size" on the General page (/ff).'
        and wheres[3] == '"Default" follows "Show the flyout background" and "Background opacity" on the General page (/ff).'
        and wheres[4] == '"Default" follows "Keybind and clicks on a flyout\'s button" on the General page (/ff).'
        and wheres[5] == '"Default" follows "Show keys on flyout icons" on the Keybindings page (/ff).'
        and wheres[6] == '"Default" is the way its action bar opens it.',
        "each drop down's tip ends with where its Default is set: " .. table.concat(wheres, " | "))
    for _, spec in ipairs(NS.Icon.SET_SPECS) do
        local line = last(adv.sets[spec.key])
        local page = spec.keysPage and "on the Keybindings page (/ff)." or "on the General page (/ff)."
        if not (line and line:find('"Default" follows "', 1, true) == 1 and line:find(page, 1, true)) then
            check(false, "the tip of " .. spec.key .. " says where its Default is set: " .. tostring(line))
        end
    end

    -- the way it opens
    check(#opens.rows == 16 and opens.dividers == 3 and opens.rows[1].label == "Default (Up)"
        and opens.rows[2].label == "Along the top, to the left" and opens.rows[4].label == "Along the top, centered"
        and opens.rows[5].label == "Right" and opens.rows[9].label == "Down" and opens.rows[13].label == "Left"
        and opens.rows[16].label == "Along the left side, centered" and opens.Text.text == "Default (Up)" and opens:IsEnabled(),
        "Direction lists the sixteen shapes a flyout can take, a side's four together; the bar's own way is its default "
        .. "and reads so: " .. tostring(opens.Text.text))
    local none = true
    for _, row in ipairs(opens.rows) do
        if row.off then none = false end
    end
    check(none, "with room for every shape, each can be picked")
    -- Each pick applies at once; Okay keeps it, Cancel puts back what was.
    opens.rows[8].pick()
    local turned = F.At("ActionButton1").side == "RIGHT" and select(2, F.At("ActionButton1")).side == "RIGHT"
    okay()
    flyout, unit = F.At("ActionButton1")
    check(turned and opens.Text.text == "Along the right side, centered" and flyout.side == "RIGHT"
        and flyout.run == "DOWN" and flyout.mid == true and unit.side == "RIGHT" and unit.way == "DOWN"
        and unit.mid == true and Turn.Key(flyout) == "RIGHTDOWNmid",
        "one picked is laid out at once, along the right side of its button, centered, as the grip would have laid it; "
        .. "Okay keeps it")
    open()
    cog()
    check(opens.Text.text == "Along the right side, centered", "opened again, Direction reads the shape it has")
    opens.rows[9].pick()
    cancel()
    flyout, unit = F.At("ActionButton1")
    check(flyout.side == "RIGHT" and unit.side == "RIGHT", "another picked and then Cancel: it opens as it did")
    open()
    cog()
    opens.rows[1].pick()
    okay()
    flyout, unit = F.At("ActionButton1")
    check(flyout.side == nil and unit.side == "UP" and unit.way == "UP",
        "the default picked: no shape of its own again, straight out the bar's way")
    -- a shape that would run off the screen is not to be picked, as the grip passes it over
    bar(10)
    flyout, unit = F.At("ActionButton1")
    open()
    cog()
    local off = {}
    for i, row in ipairs(opens.rows) do
        if row.off then off[#off + 1] = i end
    end
    check(opens.rows[9].off == true and opens.rows[1].off ~= true and #off > 0 and #off < 16,
        "at the screen's foot the shapes that would run off it are out of use: rows " .. table.concat(off, " "))
    cancel()
    bar(500)
    flyout, unit = F.At("ActionButton1")

    -- its icons' keys
    open()
    cog()
    local shown = 0
    for _, button in ipairs(keys) do
        if button:IsShown() then shown = shown + 1 end
    end
    -- Key icons at 36 with 45-wide art, 48 apart, nine to a row, inset from the edges.
    check(keys[1].w == 36 and keys[1].h == 36 and keys[1].point[4] == 5 and keys[2].point[4] - keys[1].point[4] == 48
        and keys[9].point[4] + 36 + 5 <= 446 and keys[9].point[5] == keys[1].point[5]
        and keys[10].point[4] == 5 and keys[10].point[5] == keys[1].point[5] - 48
        and adv.keysPart.h == 18 + 8 + 36 + 6,
        ("its icons at the game's size, clear of each other and of the edges, nine to a row: %s wide, %s apart, the "
        .. "part %s high"):format(tostring(keys[1].w), tostring(keys[2].point[4] - keys[1].point[4]),
        tostring(adv.keysPart.h)))
    check(adv.keysWait.text == "Click an icon, then press a key for it. Right-click resets it.",
        "beside the heading it says what the icons are for: " .. tostring(adv.keysWait.text))
    check(#keys == F.MAX and shown == #flyout.entries and keys[1].template == "SelectorButtonTemplate"
        and keys[2].point[2] == adv.keysHead and keys[1].key.text == "1"
        and keys[2].key.text == "2" and keys[3].key.text == "3" and keys[1].key.point[1] == "TOPRIGHT",
        "Icon keys shows each of the flyout's icons in the game's own icon button, its key in the corner as on a bar "
        .. "button: " .. shown .. " icons")
    W.tipLines = nil
    keys[2].scripts.OnEnter(keys[2])
    check(W.tipLines ~= nil and #W.tipLines == 3 and W.tipLines[1][1] == F.Name(flyout.entries[2])
        and W.tipLines[2][1] == NS.Arrange.TEXT.keyTip and W.tipLines[3][1] == NS.Arrange.TEXT.keySpot,
        "an icon's tip names it and says how its key is set, in the settings page's own words")
    keys[2].scripts.OnLeave(keys[2])
    W.focus = nil
    keys[2].scripts.OnClick(keys[2], "LeftButton")
    local box = W.focus
    check(box ~= nil and box == K.Box() and box.parent == adv and K.Waiting() ~= nil and K.Waiting().flyout == flyout
        and K.Waiting().i == 2 and keys[2].SelectedTexture:IsShown() and not keys[1].SelectedTexture:IsShown()
        and adv.keysWait.text == "Press a key for " .. F.Name(flyout.entries[2]) .. ". Escape leaves it as it is.",
        "a click on an icon waits for its key: the icon is lit, a typing box of the window's holds the keyboard, and "
        .. "the line by the heading says what is waited for")
    W.shiftKey = true
    box.scripts.OnKeyDown(box, "G")
    W.shiftKey = nil
    check(K.Waiting() == nil and flyout.entries[2].key == "SHIFT-G" and keys[2].key.text == "s-G"
        and not keys[2].SelectedTexture:IsShown() and adv.keysWait.text == NS.Icon.TEXT.keysHow,
        "the key pressed is that icon's own in this flyout, written on it at once: " .. tostring(keys[2].key.text))
    -- Cancel puts back the keys the window came up with, as the game's Cancel does in its Quick Keybind Mode
    cancel()
    check(flyout.entries[2].key == nil and W.base["SHIFT-G"] == nil,
        "Cancel: the icon's key is as it was when the window came up")
    open()
    cog()
    keys[2].scripts.OnClick(keys[2], "LeftButton")
    box = K.Box()
    box.scripts.OnKeyDown(box, "G")
    okay()
    tap("1")
    local bound = GetBindingAction("G", true)
    tap("1")
    check(flyout.entries[2].key == "G" and bound:find("FallensFlyoutsEntry", 1, true) ~= nil and bound:find("_2:", 1, true) ~= nil,
        "set again and then Okay: the key stays, and picks that icon while the flyout is open: " .. tostring(bound))
    -- a mouse button other than the left and the right, pressed on the waiting icon, is the key
    open()
    cog()
    keys[3].scripts.OnClick(keys[3], "LeftButton")
    keys[3].scripts.OnMouseDown(keys[3], "Button4")
    check(K.Waiting() == nil and flyout.entries[3].key == "BUTTON4", "a side button of the mouse pressed on the waiting icon is its key")
    -- the right button gives an icon its spot's key back
    keys[3].scripts.OnClick(keys[3], "RightButton")
    keys[2].scripts.OnClick(keys[2], "RightButton")
    check(flyout.entries[2].key == nil and flyout.entries[3].key == nil and keys[2].key.text == "2" and keys[3].key.text == "3",
        "the right button on an icon gives it its spot's key back")
    -- the other side up, or the window away, a key is waited for no more
    keys[1].scripts.OnClick(keys[1], "LeftButton")
    Icon.tabs[1].scripts.OnClick(Icon.tabs[1])
    local onIcons = K.Waiting()
    cog()
    keys[1].scripts.OnClick(keys[1], "LeftButton")
    okay()
    check(onIcons == nil and K.Waiting() == nil and flyout.entries[1].key == nil,
        "with the icons' side up, or the window put away, no key is waited for")

    -- The controller cross shows only while a controller is the input in use, not merely named.
    W.pad = 1
    fire("GAME_PAD_CONNECTED")
    open()
    cog()
    check(not F.PadInUse() and not adv.padLabel:IsShown() and not pad:IsShown()
        and dragTip(opens),
        "a controller the game names, and the mouse in use: no Controller part, and the mouse's line under Direction")
    -- the controller picked up with the window open, and put down again: the two follow
    W.padInUse = true
    fire("GAME_PAD_ACTIVE_CHANGED", true)
    flushAll()
    local up = pad:IsShown() and adv.padLabel:IsShown() and not dragTip(opens)
    W.padInUse = false
    fire("GAME_PAD_ACTIVE_CHANGED", false)
    flushAll()
    check(up and not pad:IsShown() and not adv.padLabel:IsShown() and dragTip(opens),
        "the controller picked up with the window open: the Controller part is there and the mouse's line is not; the "
        .. "mouse again: as before")
    cancel()
    W.padInUse = true
    fire("GAME_PAD_ACTIVE_CHANGED", true)
    open()
    cog()
    check(pad:IsShown() and adv.padLabel:IsShown() and not dragTip(opens),
        "opened with the controller in use: the Controller part, and no line of the mouse's")
    cancel()
    W.padOff = true
    open()
    cog()
    check(not F.PadInUse() and not pad:IsShown() and not adv.padLabel:IsShown(),
        "the game's own controller support turned off: no Controller part")
    cancel()
    W.padOff = nil
    open()
    cog()
    check(#pad.rows == 2 and pad.rows[1].label == "Default (D-pad)" and pad.rows[2].label == "Face buttons"
        and pad.Text.text == "Default (D-pad)" and flyout.face == nil,
        "Controller lists the flyout's default by what it gives it now, and the other cross; the default's own is not "
        .. "listed again: " .. tostring(pad.Text.text))
    pad.rows[2].pick()
    check(pad.Text.text == "Face buttons" and flyout.face == true, "one picked reads in the drop down, and is set at once")
    okay()
    flyout, unit = F.At("ActionButton1")
    check(flyout.face == true and F.Faces(flyout) == true, "Okay: this flyout picks with the face buttons, its own word on it")
    open()
    cog()
    check(pad.Text.text == "Face buttons" and pad.rows[1].label == "Default (D-pad)",
        "opened again it reads so, and the default still names what the settings' rule would give it")
    pad.rows[1].pick()
    cancel()
    check(flyout.face == true, "another picked and then Cancel: as it was")
    open()
    cog()
    pad.rows[1].pick()
    okay()
    flyout, unit = F.At("ActionButton1")
    check(flyout.face == nil and F.Faces(flyout) == false, "the default picked: no word of its own again")

    -- In a fight none of the three is changed, and the addon says so in the words it has for it; the same picks
    -- from the same start out of a fight set them. In a fight nothing is kept to be set after it.
    local function picks(inFight)
        F.SetShape(flyout, nil)
        F.SetFace(flyout, nil)
        flushAll()
        flyout, unit = F.At("ActionButton1")
        local errors = #W.errors
        if inFight then W.combat = true end
        open()
        cog()
        opens.rows[5].pick()
        pad.rows[2].pick()
        keys[1].scripts.OnClick(keys[1], "LeftButton")
        local waits = K.Waiting() ~= nil
        if waits then K.Stop() end
        okay()
        local said = {}
        for i = errors + 1, #W.errors do said[#said + 1] = W.errors[i] end
        if inFight then
            W.combat = false
            fire("PLAYER_REGEN_ENABLED")
            for _ = 1, 4 do flushAll() end
        end
        flyout, unit = F.At("ActionButton1")
        return ("side %s, face %s, a key waited for %s, said %d"):format(tostring(flyout.side), tostring(flyout.face),
            tostring(waits), #said), said
    end
    local calm = picks(false)
    local fought, said = picks(true)
    check(calm == "side RIGHT, face true, a key waited for true, said 0", "out of a fight the three are set: " .. calm)
    local words = true
    for _, line in ipairs(said) do
        if line ~= F.TEXT.fight then words = false end
    end
    check(fought == "side nil, face nil, a key waited for false, said 3" and words,
        "in a fight none is set, now or after it, and each is refused in the addon's own words for a fight: " .. fought)
    F.SetShape(flyout, nil)
    F.SetFace(flyout, nil)
    flushAll()
    W.padInUse = false
    fire("GAME_PAD_ACTIVE_CHANGED", false)
    W.pad = nil
    fire("GAME_PAD_DISCONNECTED")
    open()
    cog()
    check(not pad:IsShown() and dragTip(opens), "the controller put away: the Controller part is gone again")
    cancel()

    -- one name for the setting that is every flyout's, wherever it is shown
    check(NS.Arrange.TEXT.last == "Show the last used ability on its button" and NS.Welcome.TEXT.last == NS.Arrange.TEXT.last
        and Icon.TEXT.resetLast:find("\"" .. NS.Arrange.TEXT.last .. "\"", 1, true) ~= nil,
        "the default for all flyouts has one name, on the settings page, in the new-player window and in Reset's tip")
    for i = 1, 12 do W.frames["ActionButton" .. i].cx, W.frames["ActionButton" .. i].cy = was[i][1], was[i][2] end
    F.Moved()
    F.Follow()
    flyout, unit = F.At("ActionButton1")
    check(unit.side == "UP" and unit.way == "UP" and order() == "101 501 502" and flyout.entries[1].key == nil
        and flyout.entries[2].key == nil and flyout.entries[3].key == nil, "the bars and the flyout are as before")
end

-- The icon window's parts where the game lays them, on a screen whose y grows upward (left, right, top, bottom), the
-- game's list where the harness lays it (LIST_AT): the name box and the icon picked at the top, the search box and the
-- kinds of icons under them, the row of the flyout's own, the list, the reset button under it, and the two tabs down
-- the window's right side. The pad's pointer goes by where they stand.
function layIconWindow(popup)
    local Icon, border = NS.Icon, popup.BorderBox
    border.IconSelectorEditBox.rect = { 95, 355, 712, 688 }
    border.SelectedIconArea.SelectedIconButton.rect = { 700, 750, 740, 690 }
    Icon.search.rect = { 220, 495, 660, 635 }
    border.IconTypeDropdown.rect = { 515, 710, 662, 638 }
    Icon.own.last.rect = { 105, 155, 625, 575 }
    for i, button in ipairs(Icon.own.buttons) do
        local left = 195 + (i - 1) * 65
        button.rect = { left, left + 50, 625, 575 }
    end
    Icon.reset.rect = { 85, 280, 50, 25 }
    Icon.tabs[1].rect = { 780, 810, 705, 660 }
    Icon.tabs[2].rect = { 780, 810, 650, 605 }
end
-- The Settings side's parts laid down its column as its Lay stacks them, from the column's top (640) at the left
-- (100): a row's words and its drop down past them, a box to tick and its words, the box for the tooltip's words, the
-- delete button, the icons' keys in a row under their heading; and the column's view of 580 under its top, the parts
-- low in it out of view until it is scrolled.
function laySettings()
    local advanced = NS.Icon.advanced
    local y = 640
    for _, item in ipairs(advanced.stack) do
        if item.shown == nil or item.shown() then
            if item.drop then
                item.frame.rect = { 100, 290, y, y - 22 }
                item.drop.rect = { 300, 450, y, y - 22 }
            elseif item.kind == "check" then
                item.frame.rect = { 100, 126, y, y - 26 }
                item.frame.Text.rect = { 128, 300, y, y - 26 }
            elseif item.kind == "box" then
                NS.Icon.tipBox.rect = { 100, 440, y, y - item.h + 16 }
            elseif item.kind ~= "head" then
                item.frame.rect = { 100, 190, y, y - 22 }
            end
            if item == advanced.keysPart then
                for i, key in ipairs(advanced.keys) do
                    key.rect = { 100 + (i - 1) * 40, 136 + (i - 1) * 40, y - 30, y - 66 }
                end
            end
            y = y - item.h
        end
    end
    advanced.content.rect = { 100, 460, 640, y }
    advanced.view.scroll.h = 580
end

print("gamepad mode, binding or moving onto a taken button: swap the old one out, or add to its flyout")
do
    local Pad = NS.PadBind
    -- the game's hint bar maker: a bar of prompts, each a button's symbol and a text
    InputPromptLegends = { CreateInputLegend = function(parent, key)
        local bar = CreateFrame("Frame", nil, parent)
        -- as the game's, its prompts stand in the order they were made
        bar.made, bar.laid, bar.order = {}, 0, {}
        function bar:GetOrCreatePromptFrameUsingTemplateAndInputs(template, keys)
            local id = template .. table.concat(keys)
            if not self.made[id] then
                local prompt = CreateFrame("Frame", nil, self)
                prompt.key = keys[1]
                function prompt:SetPromptText(text) self.label = text end
                function prompt:EnablePrompt() self.on = true end
                self.made[id] = prompt
                self.order[#self.order + 1] = prompt
            end
            return self.made[id]
        end
        -- Laid out, as the game's lays the shown prompts in a row by their words' room: each prompt's state then, to
        -- tell a bar drawn with prompts shown, hidden or reworded since (they stand over one another in the game)
        local function State(prompt) return prompt:IsShown() and (prompt.label or "") or false end
        function bar:ApplyDefaultPromptPositioning()
            self.laid, self.lay = self.laid + 1, {}
            for id, prompt in pairs(self.made) do self.lay[id] = State(prompt) end
        end
        function bar:LastShown()
            local last
            for _, prompt in ipairs(self.order) do
                if prompt:IsShown() then last = prompt end
            end
            return last
        end
        function bar:LaidAsShown()
            for id, prompt in pairs(self.made) do
                if not self.lay or self.lay[id] ~= State(prompt) then return false end
            end
            return true
        end
        parent[key] = bar
        return bar
    end }
    -- The game's dialog, as its code runs it. It takes every pad button itself: with a trigger held
    -- the press places onto that group's button, a bare face button places nothing. An empty button
    -- takes the ability; a taken one takes it too, and the dialog then holds the old one.
    local dialog = CreateFrame("Frame", "TestPadBindDialog", UIParent)
    dialog.BindingInfoFrame = CreateFrame("Frame", nil, dialog)
    -- the box's own words: its title, its instruction, and the name and icon of the ability it holds
    local box = dialog.BindingInfoFrame
    box.TitleBox = CreateFrame("Frame", nil, box)
    box.TitleBox.TitleText = box.TitleBox:CreateFontString()
    box.BindInstructionText, box.ActionName, box.ActionIcon = box:CreateFontString(), box:CreateFontString(), box:CreateTexture()
    for _, region in ipairs({ box.TitleBox.TitleText, box.BindInstructionText, box.ActionName, box.ActionIcon }) do region.alpha = 1 end
    dialog.ActionTooltip = CreateFrame("Frame", nil, dialog)
    -- Edit Action Bar's first box, and the game's own hint bars: one under each box, up with its box
    dialog.EditActionBarsInfoFrame = CreateFrame("Frame", nil, dialog)
    dialog.EditActionBarsInfoFrame:Hide()
    dialog.bindingModeFooter = { inputLegend = CreateFrame("Frame", nil, box) }
    dialog.editModeFooter = { inputLegend = CreateFrame("Frame", nil, dialog.EditActionBarsInfoFrame) }
    local theirBar, theirFirstBar = dialog.bindingModeFooter.inputLegend, dialog.editModeFooter.inputLegend
    function dialog:ShowEditModeFrameAndBindings()
        self.EditActionBarsInfoFrame:Show()
        self.BindingInfoFrame:Hide()
    end
    function dialog:ShowBindingModeFrameAndBindings()
        self.EditActionBarsInfoFrame:Hide()
        self.BindingInfoFrame:Show()
    end
    dialog:Hide()
    -- As the game's: while it is up the bar itself is put away, and the dialog shows copies
    -- of the bar's buttons, each of the same slot as the button it stands for.
    local console = W.frames.MainActionBar
    -- (the dialog reads a copy's slot off its ID: "storage slots as their IDs", in its own words)
    for i = 1, 9 do actionButton("GamepadActionBarEditFrameTestActionButton" .. i, i, dialog).id = i end
    dialog.scripts.OnShow = function() console:Hide() end
    dialog.scripts.OnHide = function() console:Show() end
    function dialog:StartListeningForButtons()
        self.scripts.OnGamePadButtonDown = function(me)
            if me.heldSlot then me:PlaceOrClearHeldActionCapturedInputHandler(me.heldSlot, false, me.plain) end
        end
    end
    function dialog:EnterBindingMode()
        self.plain = true
        self.BindingInfoFrame:Show()
        self:Show()
        self:StartListeningForButtons()
    end
    function dialog:ExitBindingMode()
        self.BindingInfoFrame:Hide()
        self:Hide()
    end
    -- Edit Action Bar: an ability picked up off a button is held, to be put on another
    function dialog:EnterEditMode()
        self.plain = false
        self:TransitionToSelectActionToPickup()
        self:Show()
        self:StartListeningForButtons()
    end
    function dialog:TransitionToSelectActionToPickup()
        self.editHolding = nil
        self:ShowEditModeFrameAndBindings()
    end
    function dialog:UndoEdit()
        if self:PlaceOrClearHeldActionCapturedInputHandler(self.pickupSlot, false) then self:TransitionToSelectActionToPickup() end
    end
    -- as the game's: the ability comes off the button and is held, and the box says what is held
    function dialog:SelectActionToPickupCapturedInputHandler(slot)
        ClearCursor()
        local _, had = GetActionInfo(slot)
        if not had then return false end
        W.placed[slot] = false
        fire("ACTIONBAR_SLOT_CHANGED", slot)
        self.pickupFunc, self.pickupParams, self.pickupSlot = C_Spell.PickupSpell, { had }, slot
        self.editHolding = true
        return true
    end
    -- as the game's capture: the box of the held ability comes up only after the pick up has returned
    function dialog:CapturePickup(slot)
        if self:SelectActionToPickupCapturedInputHandler(slot) then self:ShowBindingModeFrameAndBindings() end
    end
    function dialog:ExitEditMode()
        self.editHolding = nil
        self:Hide()
    end
    function dialog:PlaceOrClearHeldActionCapturedInputHandler(slot, _, exitOnBind)
        local _, had = GetActionInfo(slot)
        ClearCursor()
        self.pickupFunc(table.unpack(self.pickupParams))
        PlaceAction(slot)
        ClearCursor()
        if not had then
            if exitOnBind then self:ExitBindingMode() else self:TransitionToSelectActionToPickup() end
            return true
        end
        self.pickupFunc, self.pickupParams = C_Spell.PickupSpell, { had }
        return true
    end
    -- A press is its own moment in time. It is given out as the game gives a pad press out: first to the
    -- topmost frame that takes the pad's buttons, and on to the next only when that one passes it on.
    -- `W.noCatch`: a client that gives a frame of ours nothing while its dialog is up.
    local function press(key, slot)
        W.clock = W.clock + 1
        local catcher = W.frames.FallensFlyoutsPadCatcher
        if catcher and catcher:IsVisible() and not W.noCatch and catcher.scripts.OnGamePadButtonDown(catcher, key) ~= true then
            return
        end
        dialog.heldSlot = slot
        dialog.scripts.OnGamePadButtonDown(dialog, key)
        dialog.heldSlot = nil
        -- the dialog's own Cancel while it holds an ability picked up in Edit Action Bar: put back, first step
        if key == "PAD2" and dialog.editHolding and dialog:IsShown() then dialog:UndoEdit() end
    end
    local function bind(id, slot)
        dialog.pickupFunc, dialog.pickupParams = C_Spell.PickupSpell, { id }
        dialog:EnterBindingMode()
        press("PAD4", slot)
    end
    -- the bar up, and laid out as it shows
    local function up()
        local bar = Pad.Bar()
        return bar ~= nil and bar:IsVisible() and bar:LaidAsShown()
    end
    check(Pad.Install(dialog) == true, "the addon listens in on the game's dialog")
    bind(701, 5)
    check(not up() and Pad.Offer() == nil and W.placed[5] == 701, "bound onto an empty button, the ability is placed and nothing is offered")
    bind(702, 2)
    local bar, prompts = Pad.Bar()
    check(W.placed[2] == 702, "bound onto a taken button, the new ability takes the old one's place, as ever")
    check(up() and Pad.Offer() ~= nil and bar.laid > 0, "and a hint bar of the game's own make comes up over the dialog's")
    check(prompts.add.key == "PAD1" and prompts.add.label == "Add to Flyout" and prompts.add.shown
        and prompts.back.key == "PAD2" and prompts.back.label == "Back" and prompts.back.shown
        and prompts.edit.key == "PAD4" and prompts.edit.shown and bar:LastShown() == prompts.back,
        "in a bind: A adds to a flyout, and the game's own Y, and B, last, is the game's Back, which leaves the swap")
    -- The pad preview shows the flyout as it will be, live, with X for the round background.
    local view = Pad.View()
    check(view ~= nil and view:IsShown() and view.count == 2 and view.tokens[1]:IsShown() and view.tokens[2]:IsShown()
        and not view.tokens[3]:IsShown() and view.tokens[1].icon.texture == Pad.Offer().old.id
        and view.tokens[2].icon.texture == Pad.Offer().new.id and Pad.Offer().new.id == 702,
        "a picture shows the flyout as it would be: what the button held and the new one, around the button")
    check(view.around == W.frames.GamepadActionBarEditFrameTestActionButton2,
        "in place: it stands around the dialog's own copy of the button being bound")
    check(view.tokens[1].pad == "PADDUP" and view.tokens[2].pad == "PADDRIGHT" and view.tokens[1].point[5] > 0 and view.tokens[2].point[4] > 0,
        "each in its place, with the pad button that would pick it")
    check(prompts.left.shown and prompts.left.key == "PAD3" and prompts.left.label == "Hide Background" and view.plate.rim.shown,
        "the left button, free in a bind, shows or hides the round background, which the picture shows too")
    press("PAD3")
    check(NS.Flyouts.Plate() == false and prompts.left.label == "Show Background" and not view.plate.rim.shown and Pad.Offer() ~= nil,
        "X: the background is off, in the picture at once, and the offer stands")
    press("PAD3")
    check(NS.Flyouts.Plate() == true and view.plate.rim.shown, "X again: on")
    press("PAD2")
    dialog:ExitBindingMode()
    check(not up() and Pad.Offer() == nil and W.placed[2] == 702 and NS.Flyouts.At("ActionButton2") == nil,
        "B: the game shuts its dialog, the swap stands and no flyout is made")
    bind(703, 2)
    press("PADLSHOULDER")
    check(Pad.Offer() ~= nil and W.placed[2] == 703 and NS.Flyouts.Plate() == true, "a button that is not the hint's changes nothing")
    press("PAD1")
    local made = NS.Flyouts.At("ActionButton2")
    check(W.placed[2] == 702 and W.cursor == nil, "A: the old ability is back on the button and the cursor is empty")
    check(made ~= nil and #made.entries == 2 and made.main.id == 702 and made.entries[2].id == 703,
        "and the new one is in a flyout made on that button")
    check(lastChat("is in the flyout of") == nil and up() and prompts.back.label == "Done",
        "chat says so, and the bar now says B is Done")
    check(prompts.add.shown and prompts.add.label == "Use Face Buttons" and NS.Flyouts.Faces(made) == false,
        "and A, its work done, now offers the pad's other cross for picking from this flyout")
    press("PAD1")
    check(NS.Flyouts.Faces(made) == true and made.face == true and prompts.add.label == "Use D-Pad" and up(),
        "A again: this flyout picks with the face buttons, and the bar offers the D-pad back")
    check(view:IsShown() and view.tokens[1].pad == "PAD4" and view.tokens[2].pad == "PAD2" and view.tokens[1].icon.texture == 702,
        "and the picture changes with it: the flyout as it now is, each icon under its face button")
    press("PAD1")
    check(NS.Flyouts.Faces(made) == false and prompts.add.label == "Use Face Buttons", "and again: the D-pad once more")
    dialog:ExitBindingMode()
    check(not up(), "the dialog shut, the bar goes with it")

    -- the same two abilities onto the same button, over and over
    local offered = 0
    for _ = 1, 6 do
        bind(703, 2)
        if Pad.Offer() ~= nil and up() then offered = offered + 1 end
        press("PAD1")
        dialog:ExitBindingMode()
        flushAll()
    end
    made = NS.Flyouts.At("ActionButton2")
    check(offered == 6, "the same ability bound onto the same button six times running: offered every time (" .. offered .. ")")
    check(made ~= nil and #made.entries == 2 and W.placed[2] == 702, "and each time the flyout is as it was: its lead on the button, the other in it")
    for _ = 1, 3 do
        bind(703, 2)
        dialog:ExitBindingMode()
        flushAll()
        bind(702, 2)
        if Pad.Offer() == nil then offered = offered + 100 end
        press("PAD1")
        dialog:ExitBindingMode()
        flushAll()
    end
    made = NS.Flyouts.Of({ kind = "spell", id = 703 }) or NS.Flyouts.Of({ kind = "spell", id = 702 })
    check(offered == 6 and made ~= nil and #made.entries == 2, "swapped out, then the old one bound back over it: offered again, the two still one flyout")
    while NS.Flyouts.Of({ kind = "spell", id = 703 }) do NS.Flyouts.Remove(NS.Flyouts.Of({ kind = "spell", id = 703 }), 2) end
    while NS.Flyouts.Of({ kind = "spell", id = 702 }) do NS.Flyouts.Remove(NS.Flyouts.Of({ kind = "spell", id = 702 }), 2) end

    bind(704, 1)
    -- time passes: the flyout's lead is off its button for now, so the flyout has left it
    flushAll()
    press("PAD1")
    flushAll()
    check(order() == "101 501 502 704" and NS.Flyouts.At("ActionButton1") ~= nil and W.placed[1] == 101,
        "onto a button that has a flyout: the new one joins it, and the lead is on its button again")
    dialog:ExitBindingMode()
    -- The same ability on another button makes a new flyout there; the one on ActionButton1 stays.
    W.placed[4] = 101
    fire("ACTIONBAR_SLOT_CHANGED", 4)
    flushAll()
    local mainBar = NS.Flyouts.At("ActionButton1")
    bind(707, 4)
    local offered4 = Pad.Offer()
    press("PAD1")
    flushAll()
    dialog:ExitBindingMode()
    flushAll()
    local own = NS.Flyouts.At("ActionButton4")
    check(offered4 ~= nil and own ~= nil and own ~= mainBar and #own.entries == 2 and own.entries[1].id == 101
        and own.entries[2].id == 707 and NS.Flyouts.At("ActionButton1") == mainBar and order() == "101 501 502 704",
        "the same ability on another button: a flyout of its own is made there, and the other flyout is left as it is")
    NS.Flyouts.Delete(own)
    W.placed[4] = nil
    fire("ACTIONBAR_SLOT_CHANGED", 4)
    flushAll()
    bind(705, 3)
    local before = Pad.Offer()
    -- A with a trigger held is a bind onto that group's A button, not our hint
    press("PAD1", 2)
    check(Pad.Offer() ~= nil and Pad.Offer() ~= before and Pad.Offer().slot == 2 and W.placed[3] == 705,
        "A pressed with a trigger held binds as the game means it, and is not taken for the hint")
    dialog:ExitBindingMode()

    -- moving abilities about: what was picked up off one button is put onto a taken one
    W.placed[2] = nil
    dialog.pickupFunc, dialog.pickupParams = C_Spell.PickupSpell, { 706 }
    dialog:EnterEditMode()
    dialog.BindingInfoFrame:Show()
    press("PAD4", 3)
    check(Pad.Offer() ~= nil and Pad.Offer().moving == true and up(), "while abilities are moved about it is offered too")
    check(prompts.add.shown and prompts.left.shown and prompts.left.label == "Swap Out" and not prompts.edit.shown
        and prompts.back.shown and prompts.back.label == "Cancel",
        "there the bar reads: A adds to a flyout, X swaps the old one out, B cancels, as the game's own buttons do")
    press("PAD1")
    made = NS.Flyouts.At("ActionButton3")
    check(made ~= nil and made.entries[2].id == 706 and up() and prompts.left.label == "Done" and not prompts.back.shown,
        "A there: stacked the same way, and the bar says X is Done")
    dialog:TransitionToSelectActionToPickup()
    check(not up(), "the held one let go, the bar is gone")
    dialog:ExitEditMode()

    -- Edit Action Bar on a flyout: nothing is edited while the game's dialog is up.
    -- The dialog places its held ability at every D-pad press, and no addon may take those presses.
    do
        local Edit = NS.PadEdit
        -- Two flyouts led by one ability: the picked button's is offered, and its copy wears its dots.
        W.placed[8] = 771
        fire("ACTIONBAR_SLOT_CHANGED", 8)
        flushAll()
        stack("ActionButton8", 779)
        local decoy = NS.Flyouts.At("ActionButton8")
        -- a flyout of its own for this, of three, on a button of its own
        W.placed[7] = 771
        fire("ACTIONBAR_SLOT_CHANGED", 7)
        flushAll()
        stack("ActionButton7", 772)
        stack("ActionButton7", 773)
        local target = NS.Flyouts.At("ActionButton7")
        local function ids()
            local out = {}
            for i, e in ipairs(target.entries) do out[i] = tostring(e.id) end
            return table.concat(out, " ")
        end
        local function bound(key) return GetBindingAction(key, true) == "CLICK FallensFlyoutsPadEdit" .. key .. ":LeftButton" end
        local function pickUp(slot)
            W.clock = W.clock + 1
            dialog:CapturePickup(slot)
        end
        dialog:EnterEditMode()
        -- The dialog's button copies carry the flyout marks.
        local marks = Pad.Marks()
        local onSeven, onFive
        for _, mark in ipairs(marks and marks.pool or {}) do
            if mark.on == W.frames.GamepadActionBarEditFrameTestActionButton7 then onSeven = mark end
            if mark.on == W.frames.GamepadActionBarEditFrameTestActionButton5 then onFive = mark end
        end
        check(marks ~= nil and marks:IsVisible() and onSeven ~= nil and onSeven:IsVisible() and onSeven.dots.shown == true
            and onSeven.dots.pieces[1].dot.shown and onSeven.dots.pieces[1].dot.point[2] == W.frames.GamepadActionBarEditFrameTestActionButton7,
            "in Edit Action Bar the dialog's copy of a button that has a flyout wears the flyout's dots, at its corner")
        check(onFive == nil, "a copy of a button with no flyout wears none")
        -- A copy shows the picture its bar button shows.
        do
            local Fly = NS.Flyouts
            local was = Fly.ShowLast()
            target.last = { kind = "spell", id = 772 }
            Fly.SetShowLast(true)
            flushAll()
            marks.scripts.OnUpdate(marks, 0.3)
            local copy = W.frames.GamepadActionBarEditFrameTestActionButton7
            local own, on = Fly.UnitOf(target), nil
            for _, mark in ipairs(marks.pool) do
                if mark.on == copy then on = mark end
            end
            check(own ~= nil and own.face:IsShown() and own.face.texture == 772 and on ~= nil and on.face ~= nil
                and on.face:IsShown() and on.face.parent == copy and on.face.texture == 772,
                "the bar button shows the flyout's last used, and so does its copy in the dialog, on the copy")
            marks:Hide()
            marks.scripts.OnHide(marks)
            check(not on.face:IsShown(), "the marks put away, the picture on the copy goes with them")
            marks:Show()
            Fly.SetShowLast(was)
            target.last = nil
            flushAll()
            marks.scripts.OnUpdate(marks, 0.3)
            check(not on.face:IsShown(), "the bar button showing its own icon again, the copy shows its own too")
        end
        pickUp(5)
        check(Pad.Picked() == nil and not up(), "a button with no flyout picked up: nothing is offered")
        dialog:TransitionToSelectActionToPickup()
        W.placed[5] = 701
        -- a taken spot and an empty one beside it, for what follows
        W.placed[4] = 704
        W.placed[6] = false
        fire("ACTIONBAR_SLOT_CHANGED", 5)
        flushAll()
        pickUp(7)
        check(Pad.Picked() ~= nil and up() and prompts.add.label == "Edit Flyout" and prompts.add.shown and prompts.back.label == "Cancel"
            and prompts.left.shown and not prompts.edit.shown and GetActionInfo(7) == nil,
            "a flyout's button picked up: its ability is off the button and held, and A offers Edit Flyout")
        check(decoy ~= nil and decoy ~= target and Pad.Picked().flyout == target,
            "and the flyout offered is the one on that button, not another the same ability leads")
        check(Pad.View():IsShown() and Pad.View().count == 3 and Pad.View().around == W.frames.GamepadActionBarEditFrameTestActionButton7,
            "the flyout is pictured in place: around the dialog's own copy of that button")
        check(box.BindInstructionText.alpha == 1 and (Pad.Panel() == nil or not Pad.Panel():IsShown()),
            "the box still speaks of the ability the game holds: that is what is so until A is pressed")
        -- A opens the editor at once inside Edit Action Bar, a frame of ours keeping the pad from the dialog.
        local copy7 = W.frames.GamepadActionBarEditFrameTestActionButton7
        local function dial() return table.concat(NS.Flyouts.Spots(target.entries), " ") end
        local function slots() return table.concat({ tostring(W.placed[4]), tostring(W.placed[5]), tostring(W.placed[6]),
            tostring(W.placed[7]) }, " ") end
        press("PAD1")
        local catcher = W.frames.FallensFlyoutsPadCatcher
        local inside = Edit.Editing()
        check(inside ~= nil and inside.inside == dialog and dialog:IsShown() and select(2, GetActionInfo(7)) == 771
            and NS.Flyouts.At("ActionButton7") == target and ids() == "771 772 773",
            "A: the flyout editor is up at once, inside Edit Action Bar, with no other button to press first; the ability is back on its button")
        check(catcher ~= nil and catcher:IsVisible() and catcher:GetFrameStrata() == "TOOLTIP",
            "a frame of ours over the dialog is up to take the pad's presses")
        local says = Pad.Panel()
        check(says ~= nil and says:IsShown() and says.title.text == "Edit Flyout" and says.lines[1].text == NS.Flyouts.Name(target.entries[1]) .. " is selected."
            and says.lines[2].text == "The D-pad moves it to that side of the button."
            and says.lines[3].text == "Press the same side again for the next ring out." and box.BindInstructionText.alpha == 0,
            "the game's box says what is selected and what the D-pad does: " .. tostring(says.lines[1].text))
        check(prompts.add.label == "Select Next Icon" and prompts.left.label == "Take Icon Off" and prompts.edit.label == "Use Face Buttons"
            and prompts.back.label == "Done" and prompts.plate ~= nil and prompts.plate.label == "Hide Background"
            and theirBar:GetAlpha() == 0 and bar.point[2] == theirBar,
            "one hint bar, ours, where the game's stands, names every button")
        check(Pad.View():IsShown() and Pad.View().around == copy7 and Pad.View().marked == 1,
            "the flyout is pictured around the dialog's copy of its button, the first icon selected")
        -- then the D-pad, to move the selected icon
        local held = slots()
        press("PAD1")
        check(Edit.Editing().mark == 2 and Pad.View().marked == 2 and says.lines[1].text == NS.Flyouts.Name(target.entries[2]) .. " is selected.",
            "A: the next icon is selected, and the box names it")
        press("PADDUP", 4)
        check(dial() == "2 1 3" and slots() == held and W.placed[4] == 704 and Pad.View().tokens[2].pad == "PADDUP",
            "D-pad up: the selected icon goes up. The dialog is never given the press: every bar spot holds what it held: " .. slots())
        press("PADDLEFT", 6)
        check(dial() == "2 4 3" and slots() == held and W.placed[6] == false, "D-pad left: to the empty left side; the empty bar spot stays empty")
        press("PADLTRIGGER", 5)
        press("PADRTRIGGER", 5)
        check(slots() == held and Edit.Editing() ~= nil, "a trigger is kept from the dialog as well, and does nothing")
        -- B: done, and the same press is the dialog's own Cancel: one press, back at Edit Action Bar's first step
        press("PAD2")
        check(Edit.Editing() == nil and not catcher:IsVisible() and Pad.Armed() == nil and not up(),
            "B: done, at one press: the editor and the frame that kept the pad are gone")
        check(dialog:IsShown() and dialog.EditActionBarsInfoFrame:IsShown() and not box:IsShown() and theirBar:GetAlpha() == 1
            and theirFirstBar:GetAlpha() == 1 and box.BindInstructionText.alpha == 1,
            "the dialog is back at its first step, still up and dimmed, with its own words and hint bar")
        check(slots() == held and select(2, GetActionInfo(7)) == 771 and NS.Flyouts.At("ActionButton7") == target and dial() == "2 4 3",
            "nothing is held, every bar spot holds what it held, and the flyout is as edited: " .. dial())
        dialog:ExitEditMode()
        flushAll()
        check(Edit.Editing() == nil and not bound("PADDUP"), "the dialog left after that: nothing else opens")
        -- RB in the dialog: the icon and name window at once, over the dialog's dim, the pad its own.
        W.padUI = true
        dialog:EnterEditMode()
        pickUp(7)
        press("PAD1")
        check(Edit.Editing() ~= nil and Edit.Editing().inside == dialog, "the editor up in the dialog again")
        press("PAD1")
        local markWas = Edit.Editing().mark
        check(markWas ~= 1, "the next icon selected, to be found selected again after the window")
        local iconWas, nameWas = target.icon, target.name
        press("PADRSHOULDER", 7)
        local popup = W.frames.FallensFlyoutsIconPopup
        check(NS.Icon.Target() == target and popup:IsShown() and popup:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and dialog:IsShown() and Edit.Editing() ~= nil and Edit.Editing().window ~= nil and catcher:IsVisible(),
            "RB in the dialog: the icon and name window is up at once, over the dialog, which stays up and dimmed under it")
        check(not Pad.View():IsVisible() and not up() and not says:IsVisible() and Pad.Armed() ~= nil
            and Pad.Armed().done == nil and slots() == held,
            "the editor's picture, hint bar and words make room for it; nothing is set down on the bars")
        local iconBar, iconPrompts = NS.IconPad.Bar()
        check(iconBar ~= nil and iconBar:IsVisible() and iconBar.point[2] == popup and iconBar.point[3] == "BOTTOMLEFT"
            and iconPrompts.select.label == "Select" and iconPrompts.select.key == "PAD1"
            and iconPrompts.reset.label == "Reset to default icon" and iconPrompts.reset.key == "PAD3" and iconPrompts.reset:IsShown()
            and iconPrompts.confirm.label == "Confirm" and iconPrompts.confirm.key == "PAD4"
            and iconPrompts.exit.label == "Exit" and iconPrompts.exit.key == "PAD2" and iconBar:LastShown() == iconPrompts.exit
            and iconBar.order[2] == iconPrompts.reset and iconBar:LaidAsShown(),
            "a hint bar of the game's make under the window: A Select, X Reset to default icon, Y Confirm, B Exit, B last")
        check(not popup.BorderBox.IconSelectorEditBox:HasFocus(),
            "the name box is not typed in as the window opens under the pad (the mouse's window puts the cursor there)")
        layIconWindow(popup)
        local own = NS.Icon.own
        local at, lit = NS.IconPad.At()
        local pointer = NS.IconPad.pointer
        local marked
        for _, button in ipairs({ own.last, own.buttons[1], own.buttons[2], own.buttons[3] }) do
            if button.SelectedTexture:IsShown() then marked = button end
        end
        check(marked ~= nil and at ~= nil and at.kind == "frame" and at.frame == marked and lit == marked and lit.lit == true
            and pointer:IsVisible()
            and pointer.point[2] == lit and pointer.point[1] == "RIGHT" and pointer.point[3] == "LEFT",
            "the game's pointer starts on what the bar button shows (marked in the row), lit, the pointer at its left")
        press("PADDDOWN")
        at, lit = NS.IconPad.At()
        local list = popup.IconSelector
        check(at.kind == "list" and lit ~= nil and lit:GetSelectionIndex() == at.i and lit.lit and not marked.lit
            and pointer.point[2] == lit, "D-pad down: into the game's list, under it")
        -- (to the row's first icon, for the steps that follow)
        for _ = 1, 10 do press("PADDLEFT") end
        at = NS.IconPad.At()
        check(at.i % 10 == 1, "D-pad left: along the row to its first icon, and no further")
        local first = at.i
        press("PADDRIGHT")
        at, lit = NS.IconPad.At()
        check(at.kind == "list" and at.i == first + 1 and lit:GetSelectionIndex() == first + 1, "D-pad right: the next icon")
        press("PAD1")
        local picked = list.get(first + 1)
        check(list:GetSelectedIndex() == first + 1 and popup.BorderBox.SelectedIconArea.SelectedIconButton:GetIconTexture() == picked
            and popup:IsShown() and slots() == held, "A: that icon is selected in the window, as a click selects it")
        press("PAD2")
        check(not popup:IsShown() and target.icon == iconWas and target.name == nameWas and Edit.Editing() ~= nil
            and Edit.Editing().window == nil and Edit.Editing().mark == markWas and catcher:IsVisible() and dialog:IsShown(),
            "B: Exit, nothing changed, and back in the editor, inside the dialog, the same icon selected")
        check(up() and Pad.View():IsVisible() and says:IsShown() and prompts.back.label == "Done" and slots() == held
            and not NS.IconPad.At(), "the editor's picture, hint bar and words are back; the window's pad is given up")
        -- again, and Y keeps what was picked
        press("PADRSHOULDER", 7)
        press("PADDDOWN")
        press("PADDRIGHT")
        at = NS.IconPad.At()
        local chosen = list.get(at.i)
        press("PAD1")
        press("PAD4")
        check(not popup:IsShown() and target.icon == chosen and Edit.Editing() ~= nil and Edit.Editing().mark == markWas
            and up() and slots() == held and Pad.View().tokens[0].icon.texture == chosen,
            "Y: Confirm, the icon picked is on the flyout's button, and back in the editor, which draws it there")
        -- a D-pad side held goes on stepping, and stops when let go; over a list as long as the game's
        press("PADRSHOULDER", 7)
        local num, get = list.num, list.get
        list.num, list.get = function() return 250 end, function(i) return 700000 + i end
        at = NS.IconPad.At()
        check(at ~= nil and at.kind == "list" and at.i == list:GetSelectedIndex(),
            "opened again: the pointer starts on the icon picked for the button, in the list")
        for _ = 1, 10 do press("PADDLEFT") end
        at = NS.IconPad.At()
        first = at.i
        local owner = W.frames.FallensFlyoutsIconPad
        press("PADDRIGHT")
        owner.scripts.OnUpdate(owner, 0.3)
        check(NS.IconPad.At().i == first + 1, "held, not yet long enough: one step")
        owner.scripts.OnUpdate(owner, 0.2)
        owner.scripts.OnUpdate(owner, 0.1)
        check(NS.IconPad.At().i == first + 3, "held on: it goes on by itself: " .. tostring(NS.IconPad.At().i))
        catcher.scripts.OnGamePadButtonUp(catcher, "PADDRIGHT")
        owner.scripts.OnUpdate(owner, 1)
        check(NS.IconPad.At().i == first + 3, "let go: it stops")
        -- down the list as far as it goes: the window's list scrolls with the pointer, and under its last row the reset
        -- button
        local n = list:GetNumSelections()
        for _ = 1, math.ceil(n / 10) + 1 do press("PADDDOWN") end
        at, lit = NS.IconPad.At()
        check(n == 250 and at.kind == "frame" and at.frame == NS.Icon.reset and lit == NS.Icon.reset and list.first == 171
            and list.align == -1,
            "past the list's last row: the reset button under it, the list scrolled down with the pointer the least way")
        press("PADDUP")
        at, lit = NS.IconPad.At()
        check(at.kind == "list" and at.i == 242 and lit ~= nil and lit:GetSelectionIndex() == 242,
            "up from it: the icon of the list's last row straight over it")
        for _ = 1, 30 do press("PADDUP") end
        at, lit = NS.IconPad.At()
        check(at.kind == "frame" and at.frame == popup.BorderBox.IconSelectorEditBox and list.first == 1 and lit == at.frame,
            "up the list as far as it goes, the list back at its top: the row over it, the search box, and the name box")
        list.num, list.get = num, get
        press("PADLTRIGGER")
        check(popup:IsShown() and slots() == held, "a button the window does not use does nothing, and is kept from the dialog too")
        press("PAD2")
        check(not popup:IsShown() and target.icon == chosen and Edit.Editing() ~= nil, "B: Exit again")
        -- Every part of the window is reachable under the pad.
        ;(function()
            local Icon, IP = NS.Icon, NS.IconPad
            local border = popup.BorderBox
            local name, picked, kinds = border.IconSelectorEditBox, border.SelectedIconArea.SelectedIconButton,
                border.IconTypeDropdown
            local function on()
                local where = IP.At()
                return where and (where.kind == "list" and "list" or where.frame)
            end
            local function go(...)
                for _, key in ipairs({ ... }) do press(key) end
                return on()
            end
            local function top() return go("PADDUP", "PADDUP", "PADDUP", "PADDUP", "PADDUP", "PADDUP") end
            -- every part of the window the mouse can use, on the side that is up, is one the pointer can go to
            local function reachable()
                local parts, missed = {}, {}
                for _, part in ipairs(IP.Parts()) do parts[part] = true end
                local function under(frame)
                    local up = frame.parent
                    while up do
                        if up == popup then return true end
                        up = up.parent
                    end
                end
                for _, frame in ipairs(W.all) do
                    local kind = frame.otype
                    if (kind == "Button" or kind == "CheckButton" or kind == "EditBox" or kind == "DropdownButton")
                        and frame:IsVisible() and under(frame) and frame.mouse ~= false
                        and not frame.GetSelectionIndex and not parts[frame] then
                        missed[#missed + 1] = kind .. ":" .. tostring(frame.text or frame.tooltip)
                    end
                end
                return #missed == 0, table.concat(missed, ", ")
            end
            press("PADRSHOULDER", 7)
            local bar, said = IP.Bar()
            local all, missed = reachable()
            check(popup:IsShown() and all, "every part of the window the mouse can use is one the pointer can go to: " .. missed)
            check(top() == name, "D-pad up from where it starts, as far as it goes: the row, the search box, the name box")
            check(go("PADDDOWN") == Icon.search, "down from the name box: the search box")
            check(go("PADDRIGHT") == kinds, "right from the search box: the kinds of icons")
            check(go("PADDUP") == picked, "up from the kinds: the icon picked, at the window's top right")
            check(go("PADDRIGHT") == Icon.tabs[1], "right from it: the window's first tab")
            check(go("PADDDOWN") == Icon.tabs[2], "down: the Settings tab")
            check(go("PADDLEFT") == kinds, "left from the tabs: the kinds of icons again")
            check(go("PADDLEFT") == Icon.search, "left: the search box")
            -- a typing box: A types in it, B or the D-pad leave it
            press("PAD1")
            check(Icon.search:HasFocus() and popup:IsShown() and said.exit.label == "Back" and bar:LaidAsShown(),
                "A on the search box: it is typed in, as a click puts the cursor there; B reads Back on the hint bar")
            press("PAD2")
            check(not Icon.search:HasFocus() and popup:IsShown() and said.exit.label == "Exit" and on() == Icon.search,
                "B: out of the box, the window still up, B Exit again")
            press("PAD1")
            local below = go("PADDDOWN")
            check(not Icon.search:HasFocus() and below ~= Icon.search and below ~= nil and said.exit.label == "Exit",
                "typed in, D-pad down leaves the box for the part under it")
            -- the name, typed and confirmed
            check(top() == name, "up to the name box")
            press("PAD1")
            check(name:HasFocus(), "A on the name box: it is typed in")
            name:SetText("Zap")
            press("PAD4")
            check(not popup:IsShown() and target.name == "Zap" and Edit.Editing() ~= nil and Edit.Editing().window == nil,
                "Y: Confirm, the name typed is the flyout's, and back in the editor")
            NS.Flyouts.SetName(target, nameWas)
            -- the kinds of icons: A takes its next choice, its list never opened
            press("PADRSHOULDER", 7)
            top()
            check(go("PADDDOWN", "PADDRIGHT") == kinds, "over to the kinds of icons")
            press("PAD1")
            check(popup.iconFilter == IconSelectorPopupFrameIconFilterTypes.Spell and W.pickedBy == MenuInputContext.MouseWheel
                and kinds.Text:GetText() == "Spell" and not kinds.menuOpen,
                "A on the kinds: its next choice, as the mouse wheel turns it, its list never opened")
            press("PAD1")
            press("PAD1")
            check(popup.iconFilter == IconSelectorPopupFrameIconFilterTypes.All, "A past its last choice: back to its first")
            -- the icon picked: A shows it in the list, the pointer with it
            check(go("PADDUP") == picked, "up to the icon picked")
            press("PAD1")
            local where = IP.At()
            check(where.kind == "list" and where.i == list:GetSelectedIndex(),
                "A on the icon picked: the pointer goes to it in the list, as a click shows it there")
            -- X: Reset to default icon, from anywhere in the window
            press("PAD3")
            check(not popup:IsShown() and target.icon == nil and Edit.Editing() ~= nil and Edit.Editing().window == nil
                and Pad.View().tokens[0].icon.texture ~= chosen and Pad.View().tokens[0].icon.texture ~= nil,
                "X: Reset to default icon at one press: the window shuts, the flyout is on its own icon again, and the "
                    .. "editor comes back drawing that")
            -- the Settings side: its tab, and every part of it
            press("PADRSHOULDER", 7)
            top()
            check(go("PADDDOWN", "PADDRIGHT", "PADDRIGHT", "PADDRIGHT", "PADDDOWN") == Icon.tabs[2],
                "over to the Settings tab: the kinds, the icon picked, the first tab, and down")
            press("PAD1")
            laySettings()
            check(Icon.advanced:IsVisible() and on() == Icon.tabs[2] and not said.reset:IsShown()
                and bar:LastShown() == said.exit and bar:LaidAsShown(),
                "A on it: the Settings side, the pointer still on its tab; X is off the hint bar, nothing being there to reset")
            all, missed = reachable()
            check(all, "every part of the Settings side is one the pointer can go to: " .. missed)
            local first = go("PADDLEFT")
            check(first ~= nil and first ~= Icon.tabs[2] and first ~= name and first ~= picked,
                "left from the tab: into the side's column")
            local scroll, seen = Icon.advanced.view.scroll, {}
            seen[first] = true
            for _ = 1, 80 do seen[go("PADDDOWN")] = true end
            local skipped = {}
            for _, part in ipairs(IP.Parts()) do
                local top = part == name or part == picked or part == Icon.tabs[1] or part == Icon.tabs[2]
                    or part == Icon.advanced.resetAll or part == Icon.advanced.finder.box
                if not (top or part.i or seen[part]) then skipped[#skipped + 1] = tostring(part.otype) end
            end
            check(#skipped == 0 and on() == Icon.advanced.keys[1] and scroll:GetVerticalScroll() > 0,
                "D-pad down the column: every part in turn, row by row, the column scrolling with the pointer, to the "
                    .. "icons' keys at its foot: " .. table.concat(skipped, ", "))
            -- an icon's key, picked with the pad
            local slot = on()
            press("PAD1")
            check(NS.Keys.Waiting() ~= nil and NS.Keys.Waiting().i == slot.i, "A on an icon's key: it waits for the key")
            press("PAD1")
            check(NS.Keys.Waiting() == nil and target.entries[slot.i].pad == "PAD1" and popup:IsShown(),
                "the next pad button pressed is that icon's own")
            NS.Flyouts.SetKey(target, slot.i, nil, true)
            -- a box to tick (renewing the one ending first, there while its key casts in turn), and a drop down
            pickKeyAction("Casts its icons in sequence")
            for _ = 1, 80 do
                if on() == Icon.advanced.soonest then break end
                press("PADDUP")
            end
            local soon = NS.Flyouts.Soonest(target)
            press("PAD1")
            check(on() == Icon.advanced.soonest and NS.Flyouts.Soonest(target) ~= soon, "A on a box to tick: it is ticked")
            press("PAD1")
            check(NS.Flyouts.Soonest(target) == soon, "A again: as it was")
            for _ = 1, 80 do
                if on() == Icon.advanced.sets.hover then break end
                press("PADDDOWN")
            end
            local hover = NS.Flyouts.Own(target, "hover")
            press("PAD1")
            check(on() == Icon.advanced.sets.hover and NS.Flyouts.Own(target, "hover") ~= hover,
                "A on a drop down of the side: its next choice is this flyout's")
            NS.Flyouts.SetSets(target, { hover = hover == nil and NS.Flyouts.DEFAULT or hover })
            NS.Flyouts.SetKeyAction(target, NS.Flyouts.DEFAULT)
            press("PAD2")
            check(not popup:IsShown() and Edit.Editing() ~= nil, "B: Exit, back in the editor")
            NS.Flyouts.SetIcon(target, chosen)
        end)()
        -- a fight: the pad is the game's at once, the window and the editor go
        press("PADRSHOULDER", 7)
        fire("PLAYER_REGEN_DISABLED")
        check(not popup:IsShown() and Edit.Editing() == nil and not catcher:IsVisible() and not NS.IconPad.At()
            and target.icon == chosen and slots() == held, "a fight: the window goes, and the editor with it")
        fire("PLAYER_REGEN_ENABLED")
        press("PAD2")
        dialog:ExitEditMode()
        flushAll()
        NS.Flyouts.SetIcon(target, iconWas)
        W.padUI = nil
        -- as it was, for what follows
        for _, e in ipairs(target.entries) do e.spot = nil end
        NS.Flyouts.Apply()

        -- A client that gives a frame of ours no pad press while its dialog is up. That shows at the first
        -- press: the dialog is given it. What it set down is undone, the box says how to go on, and from
        -- then on the editor opens after the dialog.
        W.noCatch = true
        dialog:EnterEditMode()
        pickUp(7)
        press("PAD1")
        check(Edit.Editing() ~= nil and Edit.Editing().inside == dialog and not Pad.CannotCatch(), "there too the editor comes up in the dialog at A")
        press("PADDUP", 4)
        check(slots() == held and W.placed[4] == 704 and dial() == "1 2 3", "D-pad up went to the dialog there: undone at once, every bar spot as it was")
        check(Pad.CannotCatch() and Edit.Editing() == nil and Pad.Armed() ~= nil and says:IsShown()
            and says.lines[1].text:find("to leave Edit Action Bar", 1, true) ~= nil and prompts.back.label == "Open Flyout Editor"
            and not prompts.add.shown,
            "and the box now says to leave Edit Action Bar for the editor: " .. tostring(says.lines[1].text))
        dialog:ExitEditMode()
        flushAll()
        check(Edit.Editing() ~= nil and Edit.Editing().inside == nil and bound("PADDUP"), "left, the editor opens after the dialog, the pad's buttons bound to it")
        tap("PAD2")
        check(Edit.Editing() == nil and not bound("PADDUP"), "and B ends that one")

        -- on such a client, from then on: A puts the ability back and the box says how to go on
        dialog:EnterEditMode()
        pickUp(7)
        press("PAD1")
        check(Pad.Armed() ~= nil and Pad.Picked() == nil and select(2, GetActionInfo(7)) == 771 and NS.Flyouts.At("ActionButton7") == target
            and ids() == "771 772 773",
            "A: the ability is back on its button at once and the flyout is whole")
        check(Edit.Editing() == nil and not bound("PADDUP") and not bound("PAD1"),
            "where the pad cannot be kept from the dialog, nothing is edited while it is up")
        check(prompts.back.shown and prompts.back.label == "Open Flyout Editor" and not prompts.add.shown and not prompts.left.shown
            and not prompts.edit.shown, "the bar names the one button to press: B opens the flyout editor")
        check(theirBar:GetAlpha() == 0 and Pad.Veiled() == theirBar and bar.point[2] == theirBar,
            "the game's own hint bar under ours is out of sight: one bar, not two")
        local words = Pad.Panel()
        check(words ~= nil and words:IsShown() and words:GetFrameStrata() == "TOOLTIP" and words.title.text == "Edit Flyout"
            and words.lines[1].text:find("to leave Edit Action Bar", 1, true) ~= nil and words.lines[2].text == "The flyout editor opens then."
            and words.lines[3].text == "The D-pad moves the icons there. Pressed here it changes nothing.",
            "the box says so in the top layer, and where the D-pad does its work: " .. tostring(words.lines[3].text))
        check(box.BindInstructionText.alpha == 0 and box.ActionName.alpha == 0 and box.TitleBox.TitleText.alpha == 0,
            "the game's words about binding the ability are out of sight meanwhile")
        -- Each D-pad press the dialog sets down is undone at once, on taken and empty spots alike.
        local function bars() return table.concat({ tostring(W.placed[4]), tostring(W.placed[5]), tostring(W.placed[6]),
            tostring(W.placed[7]) }, " ") end
        local before = bars()
        press("PADDUP", 4)
        check(bars() == before and W.placed[4] == 704, "D-pad up pressed there, on a taken spot: the spot holds what it held: " .. bars())
        check(Pad.Armed() ~= nil and words:IsShown() and prompts.back.label == "Open Flyout Editor" and Pad.Offer() == nil
            and not dialog.ActionTooltip.shown,
            "and the box still says how to go on; nothing else is offered over it")
        press("PADDRIGHT", 5)
        press("PADDUP", 4)
        check(bars() == before, "pressed again and again, on other taken spots: every one as it was: " .. bars())
        press("PADDDOWN", 7)
        check(bars() == before and NS.Flyouts.At("ActionButton7") == target and ids() == "771 772 773",
            "pressed for the flyout's own button: its ability stays and the flyout is whole")
        press("PADDLEFT", 6)
        check(bars() == before and W.placed[6] == false, "pressed for an empty spot: the spot is empty again: " .. bars())
        check(Pad.Armed() ~= nil and prompts.back.shown and prompts.back.label == "Open Flyout Editor" and not words:IsShown()
            and box.BindInstructionText.alpha == 1,
            "the dialog, holding nothing now, is back at its first step: our bar still names the button that opens the editor")
        check(theirFirstBar:IsVisible() and theirFirstBar:GetAlpha() == 0 and bar.point[2] == theirFirstBar and theirBar:GetAlpha() == 1,
            "there our bar stands on the hint bar of that first step, which is out of sight in its turn; the other is as it was")
        -- another ability picked up there: the edit asked for is off
        pickUp(5)
        check(Pad.Armed() == nil and not up(), "another ability picked up instead: no editor is waiting any more")
        check(theirBar:GetAlpha() == 1 and theirFirstBar:GetAlpha() == 1 and Pad.Veiled() == nil,
            "our bar gone, the game's own hint bars are in sight again")
        dialog:TransitionToSelectActionToPickup()
        W.placed[5] = 701
        W.placed[4] = nil
        fire("ACTIONBAR_SLOT_CHANGED", 5)
        dialog:ExitEditMode()
        flushAll()
        check(Edit.Editing() == nil and not bound("PADDUP"), "the dialog left after that, nothing opens")

        -- an ability picked up and set down on an empty button: the flyout stays, and nothing is said
        local function alive()
            for _, own in ipairs(NS.Flyouts.List()) do
                if own == target then return true end
            end
            return false
        end
        local lines = #W.chat
        dialog:EnterEditMode()
        pickUp(7)
        press("PADDLEFT", 6)
        dialog:ExitEditMode()
        for _ = 1, 3 do flushAll() end
        -- A flyout's button moved to another spot keeps its flyout, in Edit Action Bar as with the mouse.
        check(#W.chat == lines and W.placed[6] == 771 and alive() and NS.Flyouts.At("ActionButton6") == target
            and NS.Flyouts.At("ActionButton7") == nil,
            "the ability moved to an empty button in Edit Action Bar: its flyout goes along, and nothing is said")
        -- and back again the same way
        dialog:EnterEditMode()
        pickUp(6)
        press("PADDDOWN", 7)
        dialog:ExitEditMode()
        for _ = 1, 3 do flushAll() end
        check(W.placed[7] == 771 and not W.placed[6] and NS.Flyouts.At("ActionButton7") == target and ids() == "771 772 773",
            "moved back the same way, it is back on its own button, whole")

        -- a flyout that lies along its button as a strip has no editor of this kind: nothing is offered
        NS.Flyouts.SetAround(false)
        dialog:EnterEditMode()
        pickUp(7)
        check(Pad.Picked() == nil and not up(), "a flyout that does not stand around its button: Edit Flyout is not offered")
        -- the dialog's own Cancel: put back
        press("PAD2")
        dialog:ExitEditMode()
        NS.Flyouts.SetAround(true)
        for _ = 1, 3 do flushAll() end
        check(W.placed[7] == 771 and NS.Flyouts.At("ActionButton7") == target, "put back there, it is on its button still")

        -- the way meant: pick up, A, B
        dialog:EnterEditMode()
        pickUp(7)
        press("PAD1")
        dialog:ExitEditMode()
        flushAll()
        local e = Edit.Editing()
        check(e ~= nil and e.flyout == target and e.mark == 1 and not dialog:IsShown(), "the dialog left, the editor opens for that flyout")
        check(bound("PADDUP") and bound("PADDRIGHT") and bound("PADDDOWN") and bound("PADDLEFT") and bound("PAD1") and bound("PAD2")
            and bound("PAD3") and bound("PAD4") and bound("PADLSHOULDER") and bound("PADRSHOULDER"),
            "in it the pad's buttons are the editor's own")
        check(Pad.View():IsShown() and Pad.View().around == W.frames.ActionButton7 and Pad.View().marked == 1 and Pad.View().tokens[1].ring.shown,
            "the flyout is pictured in place around its own button, the first icon selected")
        check(prompts.add.label == "Select Next Icon" and prompts.left.label == "Take Icon Off" and prompts.edit.label == "Use Face Buttons"
            and prompts.back.label == "Done" and prompts.plate ~= nil and prompts.plate.label == "Hide Background"
            and prompts.plate.key == "PADLSHOULDER" and prompts.icon ~= nil and prompts.icon.label == "Icon and Name"
            and prompts.icon.key == "PADRSHOULDER" and Pad.Bar():LastShown() == prompts.back,
            "the bar names every button: A selects, X takes off, Y swaps the pad's crosses, LB the background, RB the "
                .. "icon and name, B is Done, last on the bar as the game's windows have it")
        -- an icon selected, then the D-pad for the side it should go to
        local function spots() return table.concat(NS.Flyouts.Spots(target.entries), " ") end
        local tokens = Pad.View().tokens
        tap("PAD1")
        check(Edit.Editing().mark == 2 and Pad.View().marked == 2, "A: the next icon round the dial is selected (the one to the right)")
        tap("PADDUP")
        check(spots() == "2 1 3" and ids() == "771 772 773" and Edit.Editing().mark == 2 and tokens[2].spot == 1 and tokens[2].pad == "PADDUP"
            and tokens[1].pad == "PADDRIGHT" and tokens[2].ring.shown and tokens[2].ring.more.shown and tokens[2].ring.blend == "ADD"
            and tokens[2].ring.more.blend == "ADD" and not tokens[1].ring.shown and not tokens[1].ring.more.shown and W.placed[4] == nil and select(2, GetActionInfo(7)) == 771,
            "D-pad up: the selected icon stands up now, and the one that was up took its side; nothing on the bars is touched: " .. spots())
        -- An icon moves anywhere on the dial, not only by swapping.
        tap("PADDLEFT")
        check(spots() == "2 4 3" and tokens[2].spot == 4 and tokens[2].pad == "PADDLEFT" and Edit.Editing().mark == 2,
            "D-pad left, where no icon is: it goes there, and the side it left stays empty: " .. spots())
        local r = NS.Art.BUTTON / 2 + NS.Flyouts.RING_GAP + NS.Art.ICON / 2
        check(tokens[2].point[4] == -r and tokens[2].point[5] == 0 and tokens[1].point[4] == r and tokens[3].point[5] == -r,
            "the picture shows it so: one left of the button, one right, one below, none above")
        check(NS.PadEdit.Hint():find("is selected. The D-pad moves it to that side of the button.", 1, true) ~= nil
            and NS.PadEdit.Hint():find("Press the same side again for the next ring out.", 1, true) ~= nil,
            "the line over the bar says what the D-pad does, with no word of what cannot be done: " .. NS.PadEdit.Hint())
        tap("PADDLEFT")
        check(spots() == "2 8 3" and tokens[2].pad == "PAD3" and tokens[2].point[4] < -r,
            "the same side again: to the outer ring of that side, where the face button of that side picks it: " .. spots())
        tap("PADDLEFT")
        check(spots() == "2 12 3" and tokens[2].pad == nil and tokens[2].key.text == "" and tokens[2].point[4] < -r - NS.Art.ICON,
            "again: the third ring of that side, further out still, which no pad button picks: " .. spots())
        tap("PADDLEFT")
        check(spots() == "2 4 3" and tokens[2].pad == "PADDLEFT", "and once more: back on the first ring")
        tap("PADDDOWN")
        check(spots() == "2 3 4" and Edit.Editing().mark == 2, "D-pad down, where an icon is: the two change places: " .. spots())
        -- the bottom button goes round the dial as it lies, not as the icons were added
        tap("PAD1")
        check(Edit.Editing().mark == 3, "A: on to the next spot round the dial, the icon on the left")
        tap("PAD1")
        check(Edit.Editing().mark == 1, "A again, past the last: the first one round, the icon on the right")
        tap("PAD4")
        check(NS.Flyouts.Faces(target) == true and prompts.edit.label == "Use D-Pad" and tokens[1].pad == "PAD2",
            "Y: this flyout picks with the face buttons, the picture with it")
        tap("PAD4")
        tap("PADLSHOULDER")
        check(NS.Flyouts.Plate() == false and prompts.plate.label == "Show Background" and not Pad.View().plate.rim.shown,
            "LB: the background is off, in the picture too")
        tap("PADLSHOULDER")
        tap("PAD1")
        tap("PAD3")
        check(ids() == "771 773" and spots() == "2 4" and Edit.Editing() ~= nil and Edit.Editing().mark == 2 and Pad.View().count == 2,
            "X: the selected icon, the middle one, comes off; the others stay where they stand and the editing goes on: " .. spots())
        tap("PAD2")
        check(Edit.Editing() == nil and not bound("PADDUP") and not bound("PAD2") and not up() and NS.Flyouts.At("ActionButton7") == target,
            "B: done. The pad's buttons are the game's again and the flyout stays as edited")
        -- RB: the icon and name window for the flyout being edited, as a right-click on its bar button opens it, the pad
        -- its own; B (Exit) or Y (Confirm) back to the editor, on the icon that was selected
        W.padUI = true
        Edit.Open(target)
        tap("PAD1")
        markWas = Edit.Editing() and Edit.Editing().mark
        check(markWas == 2, "the editor up again, the second icon selected")
        local function iconBound(key) return GetBindingAction(key, true) == "CLICK FallensFlyoutsIconPad" .. key .. ":LeftButton" end
        tap("PADRSHOULDER")
        popup = W.frames.FallensFlyoutsIconPopup
        check(Edit.Editing() == nil and NS.Icon.Target() == target and popup:GetFrameStrata() == "HIGH" and not bound("PADDUP")
            and iconBound("PADDUP") and iconBound("PADDDOWN") and iconBound("PADDLEFT") and iconBound("PADDRIGHT")
            and iconBound("PAD1") and iconBound("PAD3") and iconBound("PAD4") and iconBound("PAD2") and not iconBound("PADLTRIGGER"),
            "RB: the window is open for that flyout, and the pad's D-pad, A, X, Y and B are the window's; the rest stay the game's")
        local padBar, padPrompts = NS.IconPad.Bar()
        check(padBar:IsVisible() and padBar.point[2] == popup and padBar:LastShown() == padPrompts.exit, "its hint bar under it")
        tap("PADDDOWN")
        local padAt = NS.IconPad.At()
        check(padAt ~= nil and padAt.kind == "list", "D-pad down: into the list")
        tap("PADDRIGHT")
        check(NS.IconPad.held == nil, "the press let go: nothing goes on by itself")
        tap("PAD2")
        check(not popup:IsShown() and not iconBound("PADDUP") and Edit.Editing() ~= nil and Edit.Editing().mark == markWas
            and bound("PADDUP") and bound("PAD2") and up(),
            "B: Exit, the window's buttons given up, and the editor back with its own, the same icon selected")
        tap("PADRSHOULDER")
        tap("PADDDOWN")
        padAt = NS.IconPad.At()
        local padChosen = popup.IconSelector.get(padAt.i)
        tap("PAD1")
        tap("PAD4")
        check(not popup:IsShown() and target.icon == padChosen and Edit.Editing() ~= nil and Edit.Editing().mark == markWas
            and bound("PADDUP") and Pad.View().tokens[0].icon.texture == padChosen,
            "Y: Confirm, the icon picked is on the flyout, and back in the editor, which draws it there")
        NS.Flyouts.SetIcon(target, nil)
        -- with the game's gamepad mode off the window is the mouse's, Okay and Cancel and all: the pad is not taken
        W.padUI = nil
        tap("PADRSHOULDER")
        check(popup:IsShown() and NS.Icon.Target() == target and not iconBound("PADDUP") and not NS.IconPad.At(),
            "with the game's gamepad mode off the window takes none of the pad's buttons")
        popup:Hide()
        check(Edit.Editing() ~= nil, "shut, the editor is back")
        Edit.Close()
        -- its button out of view for a while (the pad put down, another page of the bar): it ends by itself
        Edit.Open(target)
        local editor = W.frames.FallensFlyoutsPadEditor
        check(editor:IsShown() and NS.PadEdit.Hint():find("is selected", 1, true) ~= nil, "opened again, the line over the bar says what is selected")
        editor.scripts.OnUpdate(editor, 0.3)
        check(Edit.Editing() ~= nil, "its button in view, it stays up")
        W.frames.ActionButton7:Hide()
        for _ = 1, 6 do editor.scripts.OnUpdate(editor, 0.3) end
        check(Edit.Editing() == nil and not bound("PADDUP") and not editor:IsShown(),
            "its button gone from view for over a second: it ends and the pad's buttons are the game's again")
        W.frames.ActionButton7:Show()
        -- the game's dialog coming up ends it as well
        Edit.Open(target)
        dialog:EnterEditMode()
        editor.scripts.OnUpdate(editor, 0.3)
        check(Edit.Editing() == nil and not bound("PADDUP"), "the game's dialog coming up ends it")
        dialog:ExitEditMode()
        flushAll()
        -- a fight ends it too
        Edit.Open(target)
        check(Edit.Editing() ~= nil and bound("PADDUP"), "opened again")
        fire("PLAYER_REGEN_DISABLED")
        check(Edit.Editing() == nil and not bound("PADDUP"), "a fight beginning ends the editing and gives the buttons back")
        -- Unbind removes the button and its flyout for good; the hint bar says so first.
        dialog:EnterEditMode()
        pickUp(7)
        check(prompts.left.shown and prompts.left.label == "Unbind and Remove Flyout",
            "a flyout's button picked up: the left button is named for what it does there: " .. tostring(prompts.left.label))
        lines = #W.chat
        dialog:TransitionToSelectActionToPickup()
        check(not alive() and NS.Flyouts.At("ActionButton7") == nil and #W.chat == lines,
            "the game's Unbind on a flyout's button: the flyout is removed, with no chat line about it")
        dialog:ExitEditMode()
        for _ = 1, 3 do flushAll() end
        W.cursor = { "spell", 7, "spell", 771, 771 }
        PlaceAction(7)
        for _ = 1, 4 do flushAll() end
        check(select(2, GetActionInfo(7)) == 771 and NS.Flyouts.At("ActionButton7") == nil and not alive(),
            "the same ability bound there again: a plain button, no flyout comes back with it")
        -- Unbind and Remove Flyout with the ability on another layer's button too: the flyout goes.
        local function kept(f)
            for _, own in ipairs(NS.Flyouts.List()) do
                if own == f then return true end
            end
            return false
        end
        stack("ActionButton7", 772)
        stack("ActionButton7", 773)
        local again = NS.Flyouts.At("ActionButton7")
        W.placed[9] = 771
        fire("ACTIONBAR_SLOT_CHANGED", 9)
        flushAll()
        check(again ~= nil and again ~= target and NS.Flyouts.At("ActionButton9") == nil,
            "a flyout on that button again, and its ability on a second button as well")
        dialog:EnterEditMode()
        pickUp(7)
        dialog:UndoEdit()
        dialog:ExitEditMode()
        for _ = 1, 3 do flushAll() end
        check(W.placed[7] == 771 and NS.Flyouts.At("ActionButton7") == again and NS.Flyouts.At("ActionButton9") == nil,
            "its button picked up and put back: on its own button still, and not on the other")
        dialog:EnterEditMode()
        pickUp(7)
        dialog:TransitionToSelectActionToPickup()
        dialog:ExitEditMode()
        for _ = 1, 3 do flushAll() end
        check(not kept(again) and NS.Flyouts.At("ActionButton7") == nil and NS.Flyouts.At("ActionButton9") == nil
            and W.placed[9] == 771,
            "the game's Unbind on it, with the same ability on another button: the flyout is removed, and the other "
            .. "button keeps the ability, plain")
        W.cursor = { "spell", 7, "spell", 771, 771 }
        PlaceAction(7)
        for _ = 1, 4 do flushAll() end
        check(select(2, GetActionInfo(7)) == 771 and NS.Flyouts.At("ActionButton7") == nil and not kept(again),
            "the ability bound there again: a plain button, the flyout does not come back")
        W.placed[9] = nil
        fire("ACTIONBAR_SLOT_CHANGED", 9)
        flushAll()
        -- Left while it still holds the flyout's ability (the game's ExitEditMode sets it down on no button, as its
        -- Unbind does): the flyout goes with it, and so for a flyout that lies along its button as well, which has no
        -- Edit Flyout.
        stack("ActionButton7", 772)
        local third = NS.Flyouts.At("ActionButton7")
        NS.Flyouts.SetAround(false)
        dialog:EnterEditMode()
        pickUp(7)
        dialog:ExitEditMode()
        NS.Flyouts.SetAround(true)
        for _ = 1, 3 do flushAll() end
        check(third ~= nil and not kept(third) and NS.Flyouts.At("ActionButton7") == nil and not W.placed[7],
            "the dialog left while it holds the ability of a flyout lying along its button: the flyout is removed")
        W.cursor = { "spell", 7, "spell", 771, 771 }
        PlaceAction(7)
        for _ = 1, 4 do flushAll() end
        check(NS.Flyouts.At("ActionButton7") == nil and not kept(third), "bound there again: plain")
        W.placed[7] = nil
        fire("ACTIONBAR_SLOT_CHANGED", 7)
        flushAll()
        W.noCatch = nil
    end

    W.combat = true
    bind(707, 3)
    check(Pad.Offer() == nil and not up(), "in a fight nothing is offered")
    W.combat = false
    dialog:ExitBindingMode()
    -- the bars as they were for what follows
    NS.Flyouts.Remove(NS.Flyouts.At("ActionButton1"), 4)
    for _, lead in ipairs({ 705, 707, 103, 102 }) do
        local left = NS.Flyouts.Of({ kind = "spell", id = lead })
        while left and #left.entries > 1 do
            NS.Flyouts.Remove(left, 2)
            left = NS.Flyouts.Of({ kind = "spell", id = lead })
        end
    end
    W.placed = nil
    for _, slot in ipairs({ 1, 2, 3, 5 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    flushAll()
    check(order() == "101 501 502" and NS.Flyouts.At("ActionButton2") == nil and NS.Flyouts.At("ActionButton3") == nil
        and opener("1") == one, "the bars are as before")

    -- Added at one of two buttons holding the old ability: the flyout is on that one.
    -- The other button, added at, gets a flyout of its own, and the first keeps its own.
    local function onCopies()
        for _, flyout in ipairs(NS.Flyouts.List()) do
            if flyout.host:find("^GamepadActionBarEditFrame") then return true end
        end
        return false
    end
    W.placed = { [6] = 801, [7] = 801 }
    for _, slot in ipairs({ 6, 7 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    flushAll()
    bind(802, 6)
    -- time passes while the dialog is up, as it does for a hand
    flushAll()
    press("PAD1")
    flushAll()
    check(not onCopies(), "while the dialog is up no flyout goes onto the dialog's copies of the bar")
    dialog:ExitBindingMode()
    flushAll()
    local onFirst = NS.Flyouts.At("ActionButton6")
    check(onFirst ~= nil and #onFirst.entries == 2, "an ability on two buttons, one added at the first: its flyout is on the first")
    bind(803, 7)
    flushAll()
    press("PAD1")
    flushAll()
    check(not onCopies(), "nor the second time")
    dialog:ExitBindingMode()
    flushAll()
    local onSecond, secondUnit = NS.Flyouts.At("ActionButton7")
    check(onSecond ~= nil and onSecond ~= onFirst and #onSecond.entries == 2 and onSecond.entries[2].id == 803
        and NS.Flyouts.At("ActionButton6") == onFirst and #onFirst.entries == 2,
        "another added at the second button: a flyout of its own there, and the first button keeps its own")
    local castCount = #W.casts
    mouse(W.frames.ActionButton7)
    check(secondUnit ~= nil and secondUnit.menu:IsShown() and #W.casts == castCount,
        "and a press on that button opens the flyout, casting nothing")
    if secondUnit and secondUnit.menu:IsShown() then mouse(W.frames.ActionButton7) end
    -- a bar of another make, in view all the while with the same ability on it, does not draw it away
    local sideBar = CreateFrame("Frame", "AaSideBar", UIParent)
    actionButton("AaSideButton1", 9, sideBar)
    W.placed[9] = 801
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    flushAll()
    bind(803, 7)
    flushAll()
    press("PAD1")
    flushAll()
    dialog:ExitBindingMode()
    flushAll()
    check(NS.Flyouts.At("ActionButton7") == onSecond and NS.Flyouts.At("ActionButton6") == onFirst
        and NS.Flyouts.At("AaSideButton1") == nil,
        "with the ability on another bar in view too, each flyout still stays where it was added")
    sideBar:Hide()
    local kept = NS.Flyouts.Of({ kind = "spell", id = 801 })
    while kept and #kept.entries > 1 do
        NS.Flyouts.Remove(kept, #kept.entries)
        kept = NS.Flyouts.Of({ kind = "spell", id = 801 })
    end
    W.placed = nil
    for _, slot in ipairs({ 6, 7, 9 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    flushAll()
    check(order() == "101 501 502" and NS.Flyouts.Of({ kind = "spell", id = 801 }) == nil and opener("1") == one,
        "the bars are as before once more")

    -- A spellbook that binds through GamepadActionBarBindingUtil hands the bind to FallensFlyoutsAPI.PadBind.
    -- The offer then stands at the button.
    do
        -- the game's placement utility, as its code runs: picked up, placed, the cursor let go
        GamepadActionBarBindingUtil = { AssignActionToGamepadStandardSlot = function(slot, pickup, ...)
            ClearCursor()
            pickup(...)
            local before = { GetCursorInfo() }
            if #before == 0 then return false end
            PlaceAction(slot)
            local after = { GetCursorInfo() }
            ClearCursor()
            return before[1] ~= after[1] or before[2] ~= after[2] or before[4] ~= after[4]
        end }
        local API, book = FallensFlyoutsAPI, C_SpellBook.PickupSpellBookItem
        local function bound(key) return GetBindingAction(key, true) == "CLICK FallensFlyoutsPadAsk" .. key .. ":LeftButton" end
        W.placed = { [2] = 702 }
        fire("ACTIONBAR_SLOT_CHANGED", 2)
        flushAll()
        local placed, asking = API.PadBind(5, book, 1)
        check(placed == false and asking == nil and W.placed[5] == nil and not up(),
            "handed a bind onto an empty button: nothing is placed or offered, the caller binds it as ever")
        -- A box asks first, as the game's own: A swap, X make a flyout, B back on the right.
        placed, asking = API.PadBind(2, book, 1)
        local bar, prompts = Pad.Bar()
        check(placed == true and asking ~= nil and asking:IsShown() and W.placed[2] == 601 and W.cursor == nil,
            "onto a taken button: placed here as the game's utility places it, the cursor empty, a frame up while it asks")
        local box, hint = Pad.AskBox()
        local view = Pad.View()
        check(box ~= nil and box:IsShown() and box.text.text:find("^Swap out .+, or make a flyout with both%?$") ~= nil
            and box.oldIcon.texture == 702 and box.newIcon.texture == 601 and not (view and view:IsShown())
            and asking.dim.colorTexture[4] == 0.75,
            "first a box asks, the old ability's icon and the new one's in it, the screen dimmed and no flyout drawn yet")
        check(up() and prompts.add.shown and prompts.add.label == "Swap Out" and prompts.left.shown
            and prompts.left.label == "Make Flyout" and not prompts.edit.shown and prompts.back.shown
            and prompts.back.label == "Cancel" and bar:LastShown() == prompts.back,
            "its hint bar: A swaps the old one out as the game does, X makes a flyout, and B, last, cancels")
        check(bound("PAD1") and bound("PAD2") and bound("PAD3") and bound("PAD4") and bound("ESCAPE")
            and bound("PADDUP") and bound("PADDLEFT"), "the pad's face buttons, its D-pad and Escape are its own")
        tap("PAD4")
        tap("PADDLEFT")
        check(box:IsShown() and up() and NS.Flyouts.At("ActionButton2") == nil and W.placed[2] == 601,
            "Y and the D-pad do nothing while it asks")
        tap("PAD3")
        view = Pad.View()
        box, hint = Pad.AskBox()
        check(not box:IsShown() and view:IsShown() and view.around == W.frames.ActionButton2 and view.count == 2
            and view.tokens[1].icon.texture == 702 and view.tokens[2].icon.texture == 601 and view.marked == 2
            and view.faces == false,
            "X: the box goes, and the flyout as it will be is drawn around the bar button, the new one marked, the D-pad picking")
        check(up() and prompts.add.label == "Save" and prompts.left.label == "Hide Background" and prompts.edit.shown
            and prompts.edit.label == "Use Face Buttons" and prompts.back.label == "Back" and bar:LastShown() == prompts.back
            and hint:IsShown() and hint.text:find("^The D%-pad moves ") ~= nil,
            "the bar, laid afresh: A Save, X the background, Y the pad's other cross, B Back last, the D-pad's hint over it")
        check(NS.Flyouts.At("ActionButton2") == nil and W.placed[2] == 601, "nothing is made yet")
        tap("PAD3")
        tap("PAD4")
        tap("PADDLEFT")
        check(up() and prompts.left.label == "Show Background" and view.plate.radius == nil
            and prompts.edit.label == "Use D-Pad" and view.faces == true and view.tokens[2].spot == 4
            and view.tokens[1].spot == 1,
            "X, Y and the D-pad's left: in the picture the background is off, the face buttons pick, the new one is left")
        check(NS.Flyouts.Plate() == true and NS.Flyouts.At("ActionButton2") == nil and W.placed[2] == 601,
            "and still nothing is changed")
        -- B: back to the box, the shaping let go
        tap("PAD2")
        check(box:IsShown() and not view:IsShown() and up() and prompts.add.label == "Swap Out"
            and NS.Flyouts.At("ActionButton2") == nil and W.placed[2] == 601,
            "B: back to the box, nothing made")
        tap("PAD3")
        check(view:IsShown() and view.faces == false and view.tokens[2].spot == 2 and prompts.left.label == "Hide Background",
            "X again: the flyout as it would be, as at first")
        tap("PAD3")
        tap("PAD4")
        tap("PADDLEFT")
        tap("PAD1")
        local made = NS.Flyouts.At("ActionButton2")
        check(W.placed[2] == 702 and W.cursor == nil and made ~= nil and made.main.id == 702 and #made.entries == 2
            and made.entries[2].id == 601, "A: saved, the old ability is back on its button, and the new one in a flyout made on it")
        check(NS.Flyouts.Spots(made.entries)[2] == 4 and NS.Flyouts.Faces(made) == true and NS.Flyouts.Plate() == false,
            "saved as shaped: the new one on the left, picked with the face buttons, the background off")
        check(not asking:IsShown() and not up() and not hint:IsShown() and not bound("PAD1") and not bound("PAD4")
            and not bound("PADDLEFT"), "the box and the bar are gone and the pad's buttons are the game's again")
        NS.Flyouts.SetPlate(true)
        flushAll()
        check(NS.Flyouts.At("ActionButton2") == made and #made.entries == 2, "the flyout stays on its button")
        -- A in the box: swapped out as the game does
        placed, asking = API.PadBind(2, book, 2)
        check(placed == true and asking:IsShown() and box:IsShown() and box.text.text:find("^Swap out") ~= nil,
            "another onto that button: the box asks")
        tap("PAD1")
        check(not asking:IsShown() and W.placed[2] == 602 and #made.entries == 2 and not bound("PAD1"),
            "A: Swap Out, the swap stands, nothing is added, and the pad's buttons are the game's")
        -- B in the box: the bind is called off, the button has the old one again
        W.placed[2] = 702
        fire("ACTIONBAR_SLOT_CHANGED", 2)
        flushAll()
        placed, asking = API.PadBind(2, book, 3)
        check(W.placed[2] == 603 and asking:IsShown(), "another bind: placed, and the box asks")
        tap("PAD2")
        check(not asking:IsShown() and W.placed[2] == 702 and W.cursor == nil and #made.entries == 2
            and NS.Flyouts.Spots(made.entries)[2] == 4 and not bound("PAD1"),
            "B: Cancel, the button has the old ability again and the flyout is as it was")
        -- Escape as B
        placed, asking = API.PadBind(2, book, 3)
        tap("ESCAPE")
        check(not asking:IsShown() and W.placed[2] == 702, "Escape cancels as B does")
        W.placed[2] = 702
        fire("ACTIONBAR_SLOT_CHANGED", 2)
        flushAll()
        -- the same ability again: placed, nothing to ask
        placed, asking = API.PadBind(2, function() W.cursor = { "spell", 7, "spell", 702, 702 } end)
        check(placed == true and asking == nil and W.placed[2] == 702 and not up(), "the ability the button holds already: nothing is asked")
        -- its button out of view for a while: the offer goes by itself
        placed, asking = API.PadBind(2, book, 3)
        W.frames.ActionButton2:Hide()
        for _ = 1, 6 do asking.scripts.OnUpdate(asking, 0.3) end
        check(not asking:IsShown() and not bound("PAD1") and not up(), "its button out of view for over a second: the offer goes")
        W.frames.ActionButton2:Show()
        W.placed[2] = 702
        fire("ACTIONBAR_SLOT_CHANGED", 2)
        flushAll()
        -- a fight beginning puts it away and gives the buttons back; in a fight nothing is handed over
        placed, asking = API.PadBind(2, book, 3)
        check(asking:IsShown() and bound("PAD1"), "offered again")
        fire("PLAYER_REGEN_DISABLED")
        check(not asking:IsShown() and not bound("PAD1") and not up(), "a fight beginning puts the offer away and the buttons back")
        W.combat = true
        placed, asking = API.PadBind(2, book, 1)
        check(placed == false and asking == nil, "in a fight nothing is handed over: the caller does as ever")
        W.combat = false
        fire("PLAYER_REGEN_ENABLED")
        -- as before
        local left = NS.Flyouts.Of({ kind = "spell", id = 702 })
        while left and #left.entries > 1 do
            NS.Flyouts.Remove(left, 2)
            left = NS.Flyouts.Of({ kind = "spell", id = 702 })
        end
        W.placed = nil
        GamepadActionBarBindingUtil = nil
        fire("ACTIONBAR_SLOT_CHANGED", 2)
        flushAll()
        check(order() == "101 501 502" and NS.Flyouts.Of({ kind = "spell", id = 702 }) == nil and opener("1") == one,
            "the bars are as before after the handed binds")
    end
end

print("the button gets another key")
one = opener("1")
W.base.G = "ACTIONBUTTON1"
W.clock = W.clock + 10
fire("UPDATE_BINDINGS")
W.ticker()
check(opener("G") == one, "a key bound to the button later opens the flyout too")
W.base.G = nil
W.clock = W.clock + 10
fire("UPDATE_BINDINGS")
W.ticker()
check(opener("G") == nil and opener("1") == one, "and a key taken off it no longer does")

-- A flyout deleted from its window frees its keys.
for _, flyout in ipairs({ table.unpack(NS.Flyouts.List()) }) do NS.Flyouts.Delete(flyout) end
flushAll()
check(not opens("1") and GetBindingAction("1", true) == "ACTIONBUTTON1" and #NS.Flyouts.List() == 0,
    "every flyout deleted gives every key back")

print("two characters on one account")
stack("ActionButton1", 501)
check(opens("1"), "the first character stacks a flyout on ActionButton1")
login("Player-1-0000000B")
check(not opens("1") and not opens("2") and not opens("3"), "another character logs in without it")
stack("ActionButton2", 601)
check(opens("2"), "and stacks its own on ActionButton2")
login("Player-1-0000000A")
check(opens("1") and not opens("2") and second("1") == 501, "the first still has its own, and only its own")
login("Player-1-0000000B")
check(opens("2") and not opens("1") and second("2") == 601, "and so does the second")

print("Your Flyouts: every flyout, listed by what it holds, on a character's bars only where it was put")
-- Your Flyouts by General, class and character; the same ability dragged anew is a plain button.
login("Player-1-0000000A")
do
    local P9, F9 = NS.Profiles, NS.Flyouts
    local function has(list, flyout)
        for _, one in ipairs(list) do
            if one == flyout then return true end
        end
        return false
    end
    local mine = F9.At("ActionButton1")
    local theirs
    for _, flyout in ipairs(P9.Library()) do
        if flyout.owner == "Player-1-0000000B" and flyout ~= mine then theirs = flyout end
    end
    local general, class = P9.Views()
    check(mine ~= nil and theirs ~= nil and P9.Scope(mine) == "class" and has(class, mine) and has(class, theirs)
        and not has(general, mine), "flyouts of spells are listed under the class, the other character's too")
    check(P9.Placed(mine) and not P9.Placed(theirs), "the other character's is on its bars alone")
    -- the page: the class's, in the game's icon grid; the one on these bars in full color, the other grayed
    NS.LibraryUI.BuildPage()
    NS.LibraryUI.panel:Show()
    NS.LibraryUI.Refresh()
    local page = NS.LibraryUI.page
    local mineSlot, theirSlot
    for _, slot in ipairs(page.slots) do
        if slot:IsShown() and slot.flyout == mine then mineSlot = slot end
        if slot:IsShown() and slot.flyout == theirs then theirSlot = slot end
    end
    check(page.pick == "class" and mineSlot ~= nil and theirSlot ~= nil and mineSlot:GetWidth() == 36
        and mineSlot.Icon:GetAlpha() == 1 and not mineSlot.Icon.gray and theirSlot.Icon.gray == true,
        "Your Flyouts opens on the class: both, in the icon grid, the other's grayed")
    check(NS.LibraryUI.panel.name == "Your Flyouts", "the page is Your Flyouts")
    theirSlot.scripts.OnEnter(theirSlot)
    local said = {}
    for _, line in ipairs(W.tipLines or {}) do said[#said + 1] = tostring(line[1]) end
    said = table.concat(said, " | ")
    check(said:find("Holds:", 1, true) ~= nil and said:find("Spell 601", 1, true) ~= nil
        and said:find("Not on this character's bars", 1, true) ~= nil, "the mouse on one lists what it holds: " .. said)
    -- a left click picks it up; set down on an empty bar button, it is on these bars there
    theirSlot.scripts.OnClick(theirSlot, "LeftButton")
    local to
    for i = 1, 12 do
        local button = W.frames["ActionButton" .. i]
        if not to and GetActionInfo(button.action) == nil then to = button end
    end
    check(W.cursor ~= nil and W.cursor[4] == theirs.main.id and to ~= nil, "a left click picks up its ability")
    DropOn(to)
    fire("CURSOR_CHANGED")
    for _ = 1, 3 do flushAll() end
    check(F9.At(to.name) == theirs and P9.Placed(theirs) and W.cursor == nil,
        "set down on a bar button, the flyout is there, on this character's bars")
    theirSlot.scripts.OnClick(theirSlot, "RightButton")
    check(NS.Icon.Target() == theirs, "a right click opens its window")
    NS.Icon.popup:Hide()
    -- Taken off by hand and let go of, while another character has it on its bars: off these bars, still listed; its
    -- ability dragged back is a plain button.
    local function letGo(slot)
        PickupAction(slot)
        ClearCursor()
        fire("CURSOR_CHANGED")
        for _ = 1, 6 do
            W.clock = W.clock + 0.3
            flushAll()
        end
    end
    letGo(to.action)
    check(F9.At(to.name) == nil and not P9.Placed(theirs) and has(P9.Library(), theirs),
        "lifted off its button and let go of, one another character has on its bars is off these, still listed")
    C_Spell.PickupSpell(theirs.main.id)
    DropOn(to)
    for _ = 1, 3 do flushAll() end
    check(F9.At(to.name) == nil, "its ability dragged onto a bar again is a plain button")
    -- picked up from Your Flyouts, it goes back
    NS.LibraryUI.Refresh()
    for _, slot in ipairs(page.slots) do
        if slot:IsShown() and slot.flyout == theirs then theirSlot = slot end
    end
    PickupAction(to.action)
    ClearCursor()
    theirSlot.scripts.OnClick(theirSlot, "LeftButton")
    DropOn(to)
    fire("CURSOR_CHANGED")
    for _ = 1, 3 do flushAll() end
    check(F9.At(to.name) == theirs and P9.Placed(theirs), "put back from Your Flyouts, it is a flyout again")
    letGo(1)
    check(not opens("1") and not has(P9.Library(), mine), "one on no other character's bars, let go of, is deleted")
    -- Deleted from the page: the x on hover, a window that asks, and a box not to ask again.
    local function spareOne()
        stack("ActionButton3", 602)
        local spare = F9.At("ActionButton3")
        NS.LibraryUI.Refresh()
        for _, slot in ipairs(page.slots) do
            if slot:IsShown() and slot.flyout == spare then return spare, slot end
        end
        return spare, nil
    end
    local spare, spareSlot = spareOne()
    check(spare ~= nil and spareSlot ~= nil and not spareSlot.remove:IsShown(), "a flyout's x is hidden till the mouse is on it")
    spareSlot.scripts.OnEnter(spareSlot)
    check(spareSlot.remove:IsShown(), "the mouse on it shows its x, on its top right corner: "
        .. tostring(spareSlot.remove.point and spareSlot.remove.point[3]))
    -- Its tooltip sits right of the x, not over it.
    local x = spareSlot.remove
    local past = (x.w or 0) / 2 + ((x.point and x.point[4]) or 0)
    check(GameTooltip.owner == spareSlot and GameTooltip.anchor == "ANCHOR_RIGHT" and (GameTooltip.offX or 0) >= past
        and past > 0, ("its tooltip opens right of the x on its corner, not over it (%s past the corner, the x %s)")
        :format(tostring(GameTooltip.offX), tostring(past)))
    spareSlot.scripts.OnLeave(spareSlot)
    check(not spareSlot.remove:IsShown(), "and off it, the x goes")
    spareSlot.scripts.OnEnter(spareSlot)
    spareSlot.remove.scripts.OnClick(spareSlot.remove)
    local asking = NS.LibraryUI.ask
    check(asking ~= nil and asking.template == "StaticPopupBaseTemplate" and not asking.keyboard,
        "it asks in the game's own popup, its background art and all, and leaves the keys to the game")
    check(asking ~= nil and asking:IsShown() and asking.text.text
        == "Delete this flyout? It goes from Your Flyouts and from every character's bars." and not asking.box:GetChecked(),
        "its x asks first, with a box not to be asked again, not ticked")
    asking.no.scripts.OnClick(asking.no)
    check(not asking:IsShown() and has(P9.Library(), spare) and F9.At("ActionButton3") == spare, "Cancel keeps it")
    spareSlot.remove.scripts.OnClick(spareSlot.remove)
    asking.box:SetChecked(true)
    asking.yes.scripts.OnClick(asking.yes)
    flushAll()
    check(not asking:IsShown() and not has(P9.Library(), spare) and F9.At("ActionButton3") == nil
        and not NS.LibraryUI.Asks() and page.ask == nil,
        "Delete deletes it, from the bars too; with the box ticked it asks no more, and no other box turns it on")
    spare, spareSlot = spareOne()
    spareSlot.remove.scripts.OnClick(spareSlot.remove)
    flushAll()
    check(not asking:IsShown() and not has(P9.Library(), spare), "the next x deletes at once")
    -- asking first on again, for the window's case below (a player has no control for it)
    NS.LibraryUI.SetAsks(true)
    -- Delete in its window asks in the same window, and the flyout's window shuts with it gone
    spare = spareOne()
    NS.Icon.Open(spare)
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    NS.Icon.advanced.delete.scripts.OnClick(NS.Icon.advanced.delete)
    check(asking:IsShown(), "Delete in its window asks in the same window")
    asking.yes.scripts.OnClick(asking.yes)
    flushAll()
    check(not has(P9.Library(), spare) and not NS.Icon.popup:IsShown(), "deleted, and its window shuts")

    -- Export and import: parts picked from a drop down of boxes; Export shows the code, Import reads it.
    local include = page.include
    include:GenerateMenu()
    local rows = include.rows
    check(page.shareHead.text == "Export and import" and rows[1].label == "Toggle All" and rows[1].button
        and rows[2].label == "General" and rows[2].box and include.Text:GetText() == "Everything",
        "an Include drop down: Toggle All, then a box for General and each of the rest, all picked, and it reads "
            .. "Everything once: " .. tostring(include.Text:GetText()))
    check(include.scrollExtent == 300, "its list no taller than 300, the rest scrolling as the game's long menus do")
    for _, row in ipairs(rows) do
        if row.label == "General" then row.pick() end
    end
    include:GenerateMenu()
    check(include.Text:GetText():find("^%d+ of %d+$") ~= nil, "one taken out, it reads how many are picked: "
        .. tostring(include.Text:GetText()))
    check(include.rows[1].pick() == MenuResponse.Refresh, "Toggle All keeps the list open, its boxes drawn anew")
    include:GenerateMenu()
    check(include.Text:GetText() == "Everything", "Toggle All picks them all, with some out")
    include.rows[1].pick()
    include:GenerateMenu()
    check(include.Text:GetText() == "Nothing picked", "and takes them all out, with all in")
    include.rows[1].pick()
    include:GenerateMenu()
    -- No search box: keys typed in one reach the game's keybinds.
    check(#include.templates == 0 and include.Text:GetText() == "Everything", "no search box in the list; all picked again")
    local kept = spareOne()
    NS.LibraryUI.Export()
    local window = NS.LibraryUI.share
    local code = window.box:GetText()
    check(window:IsShown() and code:find("^FallensFlyouts:1:") ~= nil and window.box.highlighted
        and window.title.text == "Export flyouts" and not window.take:IsShown(),
        "Export shows the code, picked out to copy")
    window:Hide()
    P9.Remove(kept, "x")
    flushAll()
    check(not has(P9.Library(), kept), "a flyout deleted after the code was made")
    NS.LibraryUI.Import()
    window.box:SetText("not a code")
    window.box.scripts.OnTextChanged(window.box, true)
    check(window.says.text == "That is not a code of flyouts this addon can read." and not window.take:IsEnabled(),
        "a paste that is no code says so, and Import is out of use")
    window.box:SetText(code)
    window.box.scripts.OnTextChanged(window.box, true)
    check(window.says.text:find("^It holds %d+ flyouts") ~= nil and window.take:IsEnabled(),
        "a code pasted is read at once: " .. tostring(window.says.text))
    -- in a fight nothing is taken: the flyouts sit on protected buttons
    W.combat = true
    local listed = #P9.Library()
    window.take.scripts.OnClick(window.take)
    check(#P9.Library() == listed and window:IsShown() and W.errors[#W.errors] == "Flyouts change only out of a fight.",
        "in a fight Import takes nothing, and says why in red")
    W.combat = false
    window.take.scripts.OnClick(window.take)
    flushAll()
    local back
    for _, flyout in ipairs(P9.Library()) do
        if flyout.uid == kept.uid then back = flyout end
    end
    check(not window:IsShown() and back ~= nil and F9.At("ActionButton3") ~= nil,
        "Import takes it: the flyout deleted is back, on its button again")
    -- An old code taken over a flyout changed since: what it held before is kept out of sight first (NEVER WIPED).
    -- Taken again unchanged, nothing more.
    back.name = "Changed since"
    local binned = #(FallensFlyoutsDB.bin or {})
    local function takeCode()
        NS.LibraryUI.Import()
        local into = NS.LibraryUI.share
        into.box:SetText(code)
        into.box.scripts.OnTextChanged(into.box, true)
        into.take.scripts.OnClick(into.take)
        flushAll()
    end
    takeCode()
    local bin = FallensFlyoutsDB.bin or {}
    check(back.name ~= "Changed since" and #bin == binned + 1 and bin[1].why == "import"
        and NS.Profiles.Binned(1).flyout.name == "Changed since", "an old code taken over a flyout changed since: the change is kept "
        .. "out of sight first")
    takeCode()
    check(#(FallensFlyoutsDB.bin or {}) == binned + 1, "the same code taken again, nothing changed: nothing more kept")
    for _, flyout in ipairs({ F9.At("ActionButton3") }) do F9.Delete(flyout) end
    flushAll()

    -- listed elsewhere by choice, for every character
    check(P9.SetScope(theirs, "general") and has((P9.Views()), theirs), "listed under General by choice")
    P9.SetScope(theirs, nil)
    NS.LibraryUI.panel:Hide()
end
-- a character whose bars hold the same abilities gets no flyout by that
login("Player-1-0000000D", "MAGE", "swap")
check(not opens("1") and not opens("2") and not opens("3") and #NS.Flyouts.List() == 0,
    "another character with the same abilities on its bars has no flyout on them")
login("Player-1-0000000F", "DRUID")
do
    local general, class = NS.Profiles.Views()
    local mage = 0
    for _, flyout in ipairs(class) do
        if flyout.class == "MAGE" then mage = mage + 1 end
    end
    check(mage == 0 and #NS.Flyouts.List() == 0, "a character of another class is not listed the mage's spells")
    check(general ~= nil, "it has General")
end

print("profiles: the settings for every flyout, on a page of their own")
-- Profiles hold default behavior only, on a page of their own above Feedback.
login("Player-1-0000000A")
do
    NS.ProfileUI.BuildProfiles()
    NS.ProfileUI.Build()
    NS.ProfileUI.Refresh()
    local panel = NS.ProfileUI.profiles
    check(panel.intro.text == "A profile is a set of the settings on the General and Controller pages. Each character "
        .. "uses one. Flyouts are not in profiles: they are on the Your Flyouts page.",
        "the page says what a profile holds, and what not")
    -- the Profiles page holds the profile's controls, inside what scrolls on it; the General page holds none of them
    local general = NS.ProfileUI.panel
    local own = panel.head.text == "Profiles" and panel.dropdown.parent == panel.content
        and panel.new.parent == panel.content and panel.rename ~= nil and panel.delete ~= nil and panel.users ~= nil
    check(own and general.dropdown == nil and general.new == nil and general.rename == nil and general.users == nil
        and general.intro == nil, "its controls are on the Profiles page, and none of them on the General page")
    check(reads() == "Tester A - Realm (this character)" and panel.dropdown.rows[2].label == "MAGE (this class)"
        and panel.dropdown.rows[3].label == "Default (every character)", "a character is on its own, offered the three")
    local flyouts = #NS.Flyouts.List()
    NS.Flyouts.SetSize(1.4)
    flushAll()
    check(pick("MAGE (this class)") and NS.Flyouts.Size() == 1.4 and #NS.Flyouts.List() == flyouts,
        "the class's, first picked, starts with the settings in use; the flyouts on the bars stay as they are")
    login("Player-1-0000000B")
    check(NS.Flyouts.Size() == 1 and NS.Profiles.Profile() == "Tester B - Realm",
        "another of the class starts on its own, as shipped")
    -- the General page up beside it: a profile picked on the one page shows on the other at once
    NS.ProfileUI.Build()
    NS.ProfileUI.Refresh()
    check(pick("MAGE (this class)") and NS.Flyouts.Size() == 1.4 and NS.ProfileUI.panel.slider.Slider:GetValue() == 140,
        "and picked, the class's settings are shared, and the General page shows them")
    pick("Tester B - Realm (this character)")
    login("Player-1-0000000A")
    pick("Tester A - Realm (this character)")
    NS.Profiles.DeleteProfile("MAGE")
    NS.Flyouts.SetSize(1)
    flushAll()
    check(NS.Profiles.Profile() == "Tester A - Realm" and NS.Flyouts.Size() == 1, "back on its own, as it was")
end

print("profiles from before become Your Flyouts, once")
do
    local kept = FallensFlyoutsDB
    FallensFlyoutsDB = {
        welcome = "done",
        chars = {
            ["Player-1-00000001"] = { profile = "Tester 1 - Realm", class = "DRUID", name = "Tester 1" },
            ["Player-1-00000002"] = { profile = "Shared", class = "DRUID", name = "Tester 2" },
            ["Player-1-00000003"] = { profile = "Shared", class = "DRUID", name = "Tester 3" },
        },
        profiles = {
            ["Tester 1 - Realm"] = { size = 1.3, flyouts = { { host = "ActionButton4", main = { kind = "spell", id = 501 },
                entries = { { kind = "spell", id = 501 }, { kind = "spell", id = 502 } } } } },
            Shared = { size = 0.8, flyouts = { { host = "ActionButton6", main = { kind = "item", id = 4540 },
                entries = { { kind = "item", id = 4540 }, { kind = "item", id = 159 } } } } },
        },
    }
    login("Player-1-00000001", "DRUID")
    local db = FallensFlyoutsDB
    local own, shared
    for _, flyout in ipairs(db.library or {}) do
        if flyout.main.kind == "spell" then own = flyout else shared = flyout end
    end
    check(type(db.library) == "table" and #db.library == 2 and own ~= nil and shared ~= nil and own.uid ~= shared.uid,
        "each profile's flyouts are in Your Flyouts, each with a name of its own")
    check(NS.Profiles.Placed(own) and not NS.Profiles.Placed(shared) and db.chars["Player-1-00000001"].placed[own.uid]
        .host == "ActionButton4", "on the character of its profile, where it stood")
    check(db.chars["Player-1-00000002"].placed[shared.uid] ~= nil and db.chars["Player-1-00000003"].placed[shared.uid]
        ~= nil, "one of a profile two characters shared is placed for both")
    check(NS.Profiles.Profile() == "Tester 1 - Realm" and NS.Flyouts.Size() == 1.3 and db.settings == nil,
        "each character keeps the profile it was on, and its settings")
    check(db.profiles["Tester 1 - Realm"].flyouts[1].uid == nil and db.profiles.Shared.flyouts[1].host == "ActionButton6",
        "the profiles stay as they were, for an older release to read")
    check(NS.Profiles.Scope(own) == "class" and own.class == "DRUID" and NS.Profiles.Scope(shared) == "general",
        "a flyout of spells is the class's, one of items every character's")
    login("Player-1-00000002", "DRUID")
    check(#FallensFlyoutsDB.library == 2 and NS.Profiles.Placed(shared), "it is done once; the next character has its own")
    check(NS.Profiles.Profile() == "Shared" and NS.Flyouts.Size() == 0.8, "and the settings of the profile it was on")
    FallensFlyoutsDB = kept
    login("Player-1-0000000A")
end

print("an item the game has not loaded yet is drawn as ready, and drawn again when its data comes")
do
    -- Items not loaded at login draw ready, then right once ITEM_DATA_LOAD_RESULT comes.
    login("Player-1-0000000Q")
    local F = NS.Flyouts
    local ELIXIR = 2458
    W.items = W.items or {}
    W.counts, W.stacks = W.counts or {}, W.stacks or {}
    W.items[ELIXIR], W.counts[ELIXIR], W.stacks[ELIXIR] = { unknown = true, held = true }, 20, 20
    stack("ActionButton1", 501)
    local flyout = F.At("ActionButton1")
    F.StackLed(flyout.main, { kind = "item", id = ELIXIR }, W.frames.ActionButton1)
    flushAll()
    tap("1")
    local unit = F.UnitOf(flyout)
    local at
    for i, one in ipairs(flyout.entries) do
        if one.kind == "item" then at = i end
    end
    local icon = entry(unit.index, at)
    local r, g, b = icon.icon:GetVertexColor()
    check(r == 1 and g == 1 and b == 1 and (icon.count.text or "") == "" and (W.itemsAsked or {})[ELIXIR] ~= nil,
        ("not loaded yet: drawn as ready, not gray (%s %s %s), no count until its data comes, and its data asked for")
            :format(tostring(r), tostring(g), tostring(b)))
    -- the client loads it, as it does a moment after it is asked, and says so
    W.items[ELIXIR].held = nil
    C_Item.RequestLoadItemDataByID(ELIXIR)
    for _ = 1, 3 do flushAll() end
    r, g, b = icon.icon:GetVertexColor()
    check(r == 1 and g == 1 and b == 1 and icon.count.text == "20",
        "its data come, the open flyout is drawn again: in color, its count 20: " .. tostring(icon.count.text))
    tap("1")
    W.items[ELIXIR], W.counts[ELIXIR], W.stacks[ELIXIR] = nil, nil, nil
end

print("a code's flyout fields of the wrong kind are left out")
do
    -- A code can come from anyone, damaged or made by hand: a field of the wrong kind is left out, not taken in to
    -- break the grid or the layout; one that fills itself, of a kind this release does not know, is left out whole.
    login("Player-1-0000000A")
    local F, P, Sh = NS.Flyouts, NS.Profiles, NS.Share
    if not F.At("ActionButton1") then stack("ActionButton1", 501) end
    local flyout = F.At("ActionButton1")
    P.Library()
    local keys = { "icon", "side", "run", "mid", "face", "cross", "order", "sets" }
    local kept = {}
    for _, key in ipairs(keys) do kept[key] = flyout[key] end
    flyout.icon, flyout.side, flyout.run, flyout.mid = { 1 }, "SIDEWAYS", "UP", "yes"
    flyout.face, flyout.cross, flyout.order, flyout.sets = 3, "no", {}, { size = {}, hover = true }
    local odd = { uid = "odd-kind", auto = "no such kind", main = { kind = "macro", id = "x" }, entries = {} }
    local list = P.Library()
    list[#list + 1] = odd
    local picked = { general = true, ["class:" .. tostring(flyout.class)] = true, ["char:" .. tostring(flyout.owner)] = true }
    local code = Sh.Export(picked)
    for _, key in ipairs(keys) do flyout[key] = kept[key] end
    for i = #list, 1, -1 do
        if list[i] == odd then offBars(list, i) end
    end
    local read = code and Sh.Read(code)
    local copy, oddCopy
    for _, one in ipairs(read and read.flyouts or {}) do
        if one.uid == flyout.uid then copy = one end
        if one.uid == "odd-kind" then oddCopy = one end
    end
    check(copy ~= nil and copy.icon == nil and copy.side == nil and copy.run == nil and copy.mid == nil
        and copy.face == nil and copy.cross == nil and copy.order == nil and type(copy.sets) == "table"
        and copy.sets.size == nil and copy.sets.hover == true and oddCopy == nil,
        "a code's fields of the wrong kind are left out, the rest kept; a kind that fills itself unknown here, left out")
end

print("the clicks as 1.6.0 kept them are read into each mouse button's own, at login and from a code")
do
    -- 1.6.0 kept a click for each of three things (opening the flyout, casting, its window), with a key held too. Each
    -- mouse button has what it does now. What a player set in 1.6.0 holds: a button does what a plain click of it did.
    login("Player-1-0000000A")
    local F, P, Sh = NS.Flyouts, NS.Profiles, NS.Share
    local function new(t, base)
        local changed = P.ClicksNew(t, base)
        return t, changed
    end
    local function old(t) return t.clickOpen ~= nil or t.clickCast ~= nil or t.clickWin ~= nil end
    -- a profile's: the left casts, the right opens it, the middle its window (a player's own set-up); nothing else of
    -- the table is touched
    local a = new({ clickCast = "LeftButton", clickOpen = "RightButton", clickWin = "MiddleButton", hover = true })
    check(a.clickLeft == "cast" and a.clickRight == "open" and a.clickMiddle == "win" and not old(a) and a.hover == true,
        ("each button does what its plain click did: left %s, right %s, middle %s"):format(tostring(a.clickLeft),
        tostring(a.clickRight), tostring(a.clickMiddle)))
    -- a click with a key held is no plain click: its button is as a plain click of it was, and a click with that key
    -- does what it was set to (on whichever mouse button, now)
    local b = new({ clickCast = "ALT-LeftButton" })
    local c = new({ clickWin = "CTRL-RightButton" })
    check(b.clickLeft == nil and b.clickRight == nil and b.clickMiddle == nil and not old(b) and b.clickAlt == "cast"
        and b.clickCtrl == nil and b.clickShift == nil
        and c.clickRight == "open" and c.clickLeft == nil and c.clickMiddle == nil and not old(c)
        and c.clickCtrl == "win" and c.clickAlt == nil,
        "a click that was set with a key held: Alt and left for casting, the buttons as shipped and Alt and a click "
        .. "casts; Ctrl and right for its window, the right opens the flyout and Ctrl and a click its window")
    -- two things under one key: casting first; a flyout's own with no key held, over its profile's with one, says so
    local b2 = new({ clickOpen = "SHIFT-LeftButton", clickCast = "SHIFT-RightButton" })
    local c2 = new({ clickCast = "LeftButton" }, { clickCast = "ALT-LeftButton" })
    check(b2.clickShift == "cast" and c2.clickAlt == "same" and c2.clickLeft == "cast" and not old(c2),
        ("two things under one key, casting goes first (%s); a flyout's own click with no key, where its profile's had "
        .. "one: that key is as the click alone for it (%s)"):format(tostring(b2.clickShift), tostring(c2.clickAlt)))
    -- opening with a click of its own: the others did nothing
    local d = new({ clickOpen = "LeftButton" })
    check(d.clickLeft == nil and d.clickRight == nil and d.clickMiddle == "none" and not old(d),
        "opening set to the left alone: the middle did nothing, and does nothing: " .. tostring(d.clickMiddle))
    -- a flyout's own, which went by its profile's where it had none: kept where it is not what the profile's came to
    local e = new({ clickCast = "none", clickOpen = "LeftButton" },
        { clickCast = "LeftButton", clickOpen = "RightButton", clickWin = "MiddleButton" })
    check(e.clickLeft == "open" and e.clickRight == "none" and e.clickMiddle == nil and not old(e),
        ("a flyout's own are read by its profile's: left %s, right %s, and the middle left to the profile (%s)")
        :format(tostring(e.clickLeft), tostring(e.clickRight), tostring(e.clickMiddle)))
    -- nothing of the old: nothing done; a word already there for a button is kept
    local f, did = new({ away = true })
    local g = new({ clickCast = "LeftButton", clickLeft = "win" })
    check(did == false and f.away == true and f.clickLeft == nil and g.clickLeft == "win" and not old(g),
        "a table with none of the old is left as it is; a button's word already there stands")

    -- at login: the profile's and a flyout's own, as 1.6.0 left them in the saved data
    if not F.At("ActionButton1") then stack("ActionButton1", 501) end
    for _ = 1, 4 do flushAll() end
    local data, flyout = P.Data(), F.At("ActionButton1")
    local hadSets = flyout.sets
    data.clickCast, data.clickOpen, data.clickWin = "LeftButton", "RightButton", "SHIFT-MiddleButton"
    flyout.sets = { clickCast = "none", clickOpen = "LeftButton", away = true }
    login("Player-1-0000000A")
    F, P, Sh = NS.Flyouts, NS.Profiles, NS.Share
    for _ = 1, 4 do flushAll() end
    data, flyout = P.Data(), F.At("ActionButton1")
    check(flyout ~= nil and F.Click(nil, "clickLeft") == "cast" and F.Click(nil, "clickRight") == "open"
        and F.Click(nil, "clickMiddle") == "none" and F.Click(nil, "clickLeftShift") == "win"
        and F.Click(nil, "clickRightShift") == "win" and F.Click(nil, "clickMiddleShift") == "win"
        and F.Click(nil, "clickLeftCtrl") == "same" and data.clickCast == nil and data.clickOpen == nil
        and data.clickWin == nil and data.clickShift == nil,
        "at login a profile's clicks are each mouse button's: the left casts, the right opens it, the middle (its "
        .. "window's with Shift held) does nothing alone, and Shift and a click opens its window")
    local sets = flyout and flyout.sets or {}
    check(F.Click(flyout, "clickLeft") == "open" and F.Click(flyout, "clickRight") == "none"
        and F.Click(flyout, "clickMiddle") == "none" and F.Click(flyout, "clickLeftShift") == "win"
        and sets.clickLeft == "open" and sets.clickRight == "none" and sets.clickMiddle == nil
        and sets.clickLeftShift == nil and not old(sets) and sets.away == true,
        "and a flyout's own: for it the left opens it and the right does nothing, the rest its profile's; its other "
        .. "settings as they were")
    -- as it does: a click of the left on that flyout's button opens it
    local host = W.frames.ActionButton1
    click(host, true, "LeftButton")
    click(host, false, "LeftButton")
    for _ = 1, 2 do flushAll() end
    local unit = select(2, F.At("ActionButton1"))
    local opened = unit ~= nil and unit.menu:IsShown()
    if opened then F.Shut() end
    check(opened, "a left click on that flyout's button opens it, as it did")

    -- a code made by 1.6.0: its flyout's clicks are read the same as it is taken in
    flyout.sets = { clickCast = "MiddleButton", hover = true }
    P.Library()
    local picked = { general = true, ["class:" .. tostring(flyout.class)] = true, ["char:" .. tostring(flyout.owner)] = true }
    local code = Sh.Export(picked)
    local read = code and Sh.Read(code)
    local copy
    for _, one in ipairs(read and read.flyouts or {}) do
        if one.uid == flyout.uid then copy = one end
    end
    check(copy ~= nil and type(copy.sets) == "table" and copy.sets.clickMiddle == "cast" and copy.sets.clickLeft == nil
        and not old(copy.sets) and copy.sets.hover == true,
        "a code made by 1.6.0: the middle, set there for casting, casts; its other settings as they were")

    -- as before this
    flyout.sets = hadSets
    F.SetClick("clickLeft", "open")
    F.SetClick("clickRight", "win")
    F.SetClick("clickMiddle", "open")
    for _, key in ipairs({ "clickLeftShift", "clickRightShift", "clickMiddleShift" }) do F.SetClick(key, "same") end
    for _ = 1, 4 do flushAll() end
end

print("what each click on a flyout's button does, as its settings say")
do
    -- Click actions per mouse button, set in General.
    login("Player-1-0000000A")
    local F = NS.Flyouts
    W.combat, W.guard = false, nil
    if not F.At("ActionButton1") then stack("ActionButton1", 501) end
    for _ = 1, 4 do flushAll() end
    local host = W.frames.ActionButton1
    local function unitOn() return select(2, F.At("ActionButton1")) end
    local function shown() return unitOn() ~= nil and unitOn().menu:IsShown() end
    local function press(button, held)
        W.ctrlKey, W.altKey, W.shiftKey = held == "CTRL", held == "ALT", held == "SHIFT"
        W.keyDown = W.keyDown or {}
        W.keyDown.CTRL, W.keyDown.ALT, W.keyDown.SHIFT = held == "CTRL", held == "ALT", held == "SHIFT"
        click(host, true, button)
        click(host, false, button)
        W.ctrlKey, W.altKey, W.shiftKey = nil, nil, nil
        W.keyDown.CTRL, W.keyDown.ALT, W.keyDown.SHIFT = nil, nil, nil
        for _ = 1, 2 do flushAll() end
    end
    local function shut()
        if shown() then F.Shut() end
        local popup = W.frames.FallensFlyoutsIconPopup
        if popup and popup:IsShown() then popup:CancelButton_OnClick() end
    end
    local function window() return W.frames.FallensFlyoutsIconPopup ~= nil and W.frames.FallensFlyoutsIconPopup:IsShown() end
    shut()
    -- as shipped: the left opens it, the right its window, the middle opens it too, and none casts
    local casts = #W.casts
    press("LeftButton")
    local leftOpens = shown()
    shut()
    press("RightButton")
    local rightWindow = window() and not shown()
    shut()
    press("MiddleButton")
    local middleOpens = shown()
    shut()
    check(leftOpens and rightWindow and middleOpens and #W.casts == casts and F.Click(nil, "clickLeft") == "open"
        and F.Click(nil, "clickRight") == "win" and F.Click(nil, "clickMiddle") == "open",
        ("as shipped: the left opens the flyout, the right its window, the middle opens it, none casts (%s %s %s)")
        :format(tostring(leftOpens), tostring(rightWindow), tostring(middleOpens)))
    -- the player's: the left casts, the right opens it, the middle its window
    check(F.SetClick("clickLeft", "cast") and F.SetClick("clickRight", "open") and F.SetClick("clickMiddle", "win")
        and F.SetClick("clickLeft", "LeftButton") == false and F.Click(nil, "clickLeft") == "cast",
        "each mouse button's set for every flyout; a word that is none of the four things a click does is refused")
    casts = #W.casts
    press("LeftButton")
    local cast = W.casts[casts + 1]
    local castShut = not shown() and #W.casts == casts + 1 and host.attrs.type == "action"
    press("RightButton")
    local rightOpens = shown() and not window()
    shut()
    press("MiddleButton")
    local middleWindow = window()
    shut()
    check(cast == "bar:ActionButton1" and castShut and rightOpens and middleWindow,
        ("set so: the left casts the button's own ability (%s), its action as it was after; the right opens it, the "
        .. "middle its window"):format(tostring(cast)))
    -- a key held changes nothing of what a click does; a mouse button set to do nothing does nothing
    F.SetClick("clickMiddle", "none")
    casts = #W.casts
    press("LeftButton", "CTRL")
    local ctrlCasts = #W.casts == casts + 1 and not shown()
    press("RightButton", "ALT")
    local altOpens = shown() and #W.casts == casts + 1
    shut()
    press("MiddleButton")
    local middleNothing = not shown() and not window() and #W.casts == casts + 1
    F.SetClick("clickMiddle", "win")
    check(ctrlCasts and altOpens and middleNothing, ("with a key held a click does what it does alone: Ctrl and left "
        .. "casts, Alt and right opens it; the middle, set to do nothing, does nothing (%s %s %s)"):format(
        tostring(ctrlCasts), tostring(altOpens), tostring(middleNothing)))
    -- A click with a modifier held, set to an action of its own: that mouse button's alone.
    local flyout = F.At("ActionButton1")
    check(F.Click(nil, "clickLeftShift") == "same" and F.Click(nil, "clickLeftCtrl") == "same"
        and F.Click(nil, "clickRightAlt") == "same" and F.SetClick("clickLeftShift", "win")
        and F.SetClick("clickLeftCtrl", "open") and F.SetClick("clickMiddleCtrl", "open")
        and F.SetClick("clickLeftShift", "RightButton") == false and F.SetClick("clickLeft", "same") == false
        and F.Click(nil, "clickLeftShift") == "win" and F.Click(nil, "clickRightShift") == "same",
        "as shipped a click with Ctrl, Alt or Shift held is as the click alone; each is set by its mouse button, for "
        .. "every flyout; a click alone cannot be \"same\", nor any a word that is none of its five")
    do
        casts = #W.casts
        press("LeftButton", "SHIFT")
        local shiftLeft = window() and not shown() and #W.casts == casts
        shut()
        -- (the right button's own with Shift: as the right alone, which opens it here)
        press("RightButton", "SHIFT")
        local shiftRight = shown() and not window()
        shut()
        press("LeftButton", "CTRL")
        local ctrlOpens = shown() and #W.casts == casts
        shut()
        press("LeftButton")
        local plainCasts = #W.casts == casts + 1 and not shown()
        press("LeftButton", "ALT")
        local altCasts = #W.casts == casts + 2 and not shown()
        -- Ctrl and Shift both held: Ctrl's goes first
        W.ctrlKey, W.shiftKey = true, true
        W.keyDown.CTRL, W.keyDown.SHIFT = true, true
        click(host, true, "LeftButton")
        click(host, false, "LeftButton")
        W.ctrlKey, W.shiftKey = nil, nil
        W.keyDown.CTRL, W.keyDown.SHIFT = nil, nil
        for _ = 1, 2 do flushAll() end
        local both = shown() and not window()
        shut()
        check(shiftLeft and shiftRight and ctrlOpens and plainCasts and altCasts and both,
            ("Shift and the left opens its window, and the right does as without; Ctrl and the left opens the flyout; "
            .. "the left alone casts, and with Alt (as the click alone) too; Ctrl and Shift held, Ctrl's goes first "
            .. "(%s %s %s %s %s %s)"):format(tostring(shiftLeft), tostring(shiftRight), tostring(ctrlOpens),
            tostring(plainCasts), tostring(altCasts), tostring(both)))
        -- this flyout's own word: as the click alone, whatever the setting for every flyout says; in a fight the same
        F.SetSets(flyout, { clickLeftShift = "same" })
        casts = #W.casts
        press("LeftButton", "SHIFT")
        local ownSame = #W.casts == casts + 1 and not window() and not shown()
        F.SetSets(flyout, { clickLeftShift = F.DEFAULT })
        W.combat = true
        press("LeftButton", "SHIFT")
        local fightWindow = window() and not shown()
        shut()
        press("MiddleButton", "CTRL")
        local fightOpens = shown() and not window()
        W.combat = false
        shut()
        check(ownSame and fightWindow and fightOpens and F.Own(flyout, "clickLeftShift") == nil,
            ("a flyout's own word: for it Shift and a click is as the click alone; in a fight the keys do the same "
            .. "(%s %s %s)"):format(tostring(ownSame), tostring(fightWindow), tostring(fightOpens)))
        for _, key in ipairs({ "clickLeftShift", "clickLeftCtrl", "clickMiddleCtrl" }) do F.SetClick(key, "same") end
    end
    -- the flyout's own word over the setting for every flyout
    F.SetSets(flyout, { clickLeft = "open" })
    casts = #W.casts
    press("LeftButton")
    local ownOpens = shown() and #W.casts == casts
    shut()
    F.SetSets(flyout, { clickLeft = F.DEFAULT })
    check(ownOpens, "a flyout's own word: for it the left opens it, whatever the setting for every flyout says")
    -- in a fight the same
    W.combat = true
    casts = #W.casts
    press("LeftButton")
    local fightCast = #W.casts == casts + 1 and not shown()
    press("RightButton")
    local fightOpens = shown()
    W.combat = false
    shut()
    check(fightCast and fightOpens, "in a fight the same: the left casts, the right opens it")
    -- the button showing the last one used: a cast click casts that one
    F.SetShowLast(true)
    for _ = 1, 4 do flushAll() end
    F.Show(unitOn().index)
    local second = unitOn().entries[2]
    mouse(second)
    for _ = 1, 2 do flushAll() end
    casts = #W.casts
    press("LeftButton")
    local lastCast = W.casts[casts + 1]
    F.SetShowLast(false)
    for _ = 1, 4 do flushAll() end
    check(lastCast ~= nil and lastCast:find("^spell:") ~= nil and lastCast ~= "bar:ActionButton1"
        and host.attrs.type == "action", ("its button showing the last one used, a cast click casts that one (%s), and "
        .. "the button's action is its own after"):format(tostring(lastCast)))
    -- a flyout casting its icons in turn: a cast click casts the next in turn, out of a fight and in one
    F.SetInOrder(F.At("ActionButton1"), true)
    for _ = 1, 4 do flushAll() end
    casts = #W.casts
    press("LeftButton")
    local turnCast = W.casts[casts + 1]
    -- The cast click reaches the clicker by the game's /click, by name, so held modifiers still find it.
    -- Only secure code sets it on the bar button: set by addon code, the game's handler runs tainted.
    local clicker = unitOn().clicker
    check(clicker ~= nil and host.attrs["*type-ffcast"] == "macro"
        and host.attrs["*macrotext-ffcast"] == "/click " .. clicker:GetName()
        and host.attrs["*clickbutton-ffcast"] == nil and host.attrs.clickbutton == nil and host.attrs.type == "action"
        and root().attrs["clickname" .. unitOn().index] == clicker:GetName(),
        "the secure code tells the bar button, at the click, to run the game's /click of the flyout's clicker")
    local refusedSet = not pcall(host.SetAttribute, host, "*type-ffcast", "macro")
    check(refusedSet, "addon code setting an attribute on a bar button of the game's is refused by the harness")
    press("LeftButton", "ALT")
    local turnHeld = W.casts[#W.casts]
    local heldCount = #W.casts
    check(heldCount == casts + 2 and turnHeld ~= nil and turnHeld:find("^spell:") ~= nil,
        "a cast click with a key held casts the same way: " .. tostring(turnHeld))
    casts = casts + 1
    -- as the game: the word that a fight begins comes a moment before it is one
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    press("LeftButton")
    local turnFight = W.casts[casts + 2]
    local sequence = unitOn().clicker and unitOn().clicker.attrs.macrotext
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 4 do flushAll() end
    F.SetInOrder(F.At("ActionButton1"), false)
    -- (the /castsequence run by the click itself: run from within the /click of the caster, it ran nothing)
    check(turnCast ~= nil and turnCast:find("^spell:") ~= nil and type(sequence) == "string"
        and sequence:find("^/castsequence") ~= nil and turnFight == "macro:" .. sequence,
        ("casting its icons in turn: a cast click casts the next in turn (%s), in a fight its /castsequence (%s)")
        :format(tostring(turnCast), tostring(sequence)))
    -- Mouse wheel on a show-last button: an addon frame takes the wheel; down next, up back, wrapping.
    -- Off, not showing last used, or key casting: the frame is away and the wheel is the game's.
    do
        local function wheel() return unitOn().wheel end
        local function last() local e = F.LastEntry(unitOn()) return e and e.id end
        local function ids()
            local out = {}
            for i, e in ipairs(F.At("ActionButton1").entries) do out[i] = e.id end
            return out
        end
        -- (a third icon for it, taken out again at the end)
        stack("ActionButton1", 502)
        for _ = 1, 4 do flushAll() end
        local list = ids()
        local asShipped = wheel() ~= nil and not wheel():IsVisible() and not F.Wheel() and wheelTurn(wheel(), -1) == false
        check(#list == 3 and asShipped, "as shipped the wheel on a flyout's button is the game's: no frame of the addon's "
            .. "takes it (" .. #list .. " icons)")
        -- on, but its button not showing the last one used: still the game's
        F.SetWheel(true)
        for _ = 1, 2 do flushAll() end
        local needsLast = not wheel():IsVisible()
        F.SetShowLast(true)
        for _ = 1, 4 do flushAll() end
        local over = wheel():IsVisible() and wheel().parent == host and wheel().allOf == host and wheel().wheelOn == true
            and wheel().mouse ~= true and wheel().template == "SecureHandlerMouseWheelTemplate"
        check(needsLast and over and host.wheelOn ~= true and host.wraps.OnMouseWheel == nil,
            "on, with its button showing the last one used: a frame of the addon's over the bar button takes the wheel "
            .. "alone; nothing of the bar button is changed")
        -- turned: down the next, up the one before, round at the ends, the flyout shut all the while
        F.Show(unitOn().index)
        mouse(unitOn().entries[1])
        for _ = 1, 2 do flushAll() end
        local from = last()
        local seen = { tostring(from) }
        local n, at = #list, 1
        local want = { tostring(list[1]) }
        for _, delta in ipairs({ -1, -1, -1, 1, 1, 1, 1 }) do
            wheelTurn(wheel(), delta)
            seen[#seen + 1] = tostring(last())
            at = (at - 1 + (delta < 0 and 1 or -1)) % n + 1
            want[#want + 1] = tostring(list[at])
        end
        check(from == list[1] and table.concat(seen, " ") == table.concat(want, " ") and not shown()
            and unitOn().face.texture == F.Icon(F.LastEntry(unitOn())),
            "the wheel turned down shows the next icon, up the one before, round at the ends, the flyout shut: "
            .. table.concat(seen, " "))
        -- an icon out of sight (an item there is none of) is passed over
        do
            local was = at
            local skipped = unitOn().entries[was % n + 1]
            skipped:Hide()
            wheelTurn(wheel(), -1)
            local over = last()
            skipped:Show()
            wheelTurn(wheel(), 1)
            wheelTurn(wheel(), 1)
            check(over == list[(was + 1) % n + 1] and last() == list[was],
                "an icon out of sight is passed over: " .. tostring(over) .. ", and back to " .. tostring(last()))
        end
        -- a cast click casts the one shown; in a fight the wheel turns and the click casts all the same
        wheelTurn(wheel(), -1)
        at = at % n + 1
        local first, wantFirst = last(), list[at]
        casts = #W.casts
        press("LeftButton")
        local castShown = W.casts[casts + 1]
        W.combat = true
        wheelTurn(wheel(), -1)
        at = at % n + 1
        local second, wantSecond = last(), list[at]
        press("LeftButton")
        local castFight = W.casts[casts + 2]
        W.combat = false
        check(first == wantFirst and castShown == "spell:" .. tostring(wantFirst) and second == wantSecond
            and castFight == "spell:" .. tostring(wantSecond) and wantFirst ~= wantSecond,
            ("a cast click casts the one the wheel turned to (%s), and in a fight the wheel turns and the click casts "
            .. "the next (%s)"):format(tostring(castShown), tostring(castFight)))
        -- this flyout's own word against the setting for every flyout; one whose key casts has no wheel
        F.SetSets(F.At("ActionButton1"), { wheel = false })
        for _ = 1, 2 do flushAll() end
        local ownOff = not wheel():IsVisible() and F.Wheel() and not F.Wheel(F.At("ActionButton1"))
        F.SetSets(F.At("ActionButton1"), { wheel = F.DEFAULT })
        for _ = 1, 2 do flushAll() end
        local back = wheel():IsVisible()
        F.SetInOrder(F.At("ActionButton1"), true)
        for _ = 1, 4 do flushAll() end
        local casting = not wheel():IsVisible()
        F.SetInOrder(F.At("ActionButton1"), false)
        for _ = 1, 4 do flushAll() end
        check(ownOff and back and casting and wheel():IsVisible(),
            "a flyout's own word turns it off for that flyout alone; a flyout whose key casts has no wheel")
        -- the settings: its box under the one it goes with, out of use while that one is off, saying why; its row
        -- in a flyout's window with the clicks
        NS.ProfileUI.Build()
        NS.Arrange.Refresh()
        local w = NS.ProfileUI.panel.arrange
        local boxOn = w.wheel ~= nil and w.wheel:GetChecked() and w.wheel:IsEnabled() and w.wheel.warn == nil
            and w.wheel.point[2] == w.last.point[2] and w.wheel.point[4] == w.last.point[4]
            and w.wheel.point[5] < w.last.point[5]
        NS.Icon.Open(F.At("ActionButton1"))
        NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
        local row = NS.Icon.advanced.sets.wheel
        local rowOn = row ~= nil and row:IsEnabled() and row.rows[1].label == "Default (Changes the ability shown)"
            and row.rows[2].label == "Does nothing" and NS.Icon.advanced.labels.wheel.text == "Mouse wheel action:"
        W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
        F.SetShowLast(false)
        for _ = 1, 4 do flushAll() end
        NS.Arrange.Refresh()
        local boxOff = not w.wheel:IsEnabled() and w.wheel.warn == 'Needs "Show the last used ability on its button".'
        NS.Icon.Open(F.At("ActionButton1"))
        NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
        local rowOff = not row:IsEnabled()
        W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
        local away = not wheel():IsVisible()
        F.SetWheel(false)
        for _ = 1, 2 do flushAll() end
        NS.Arrange.Refresh()
        for i, entry in ipairs(F.At("ActionButton1").entries) do
            if entry.id == 502 then F.Remove(F.At("ActionButton1"), i) end
        end
        for _ = 1, 4 do flushAll() end
        check(boxOn and rowOn and boxOff and rowOff and away and not F.Wheel() and not w.wheel:GetChecked(),
            ("its box stands under the box for the last one used and is out of use, saying why, while that one is off; "
            .. "its row in a flyout's window likewise (%s %s %s %s %s)"):format(tostring(boxOn), tostring(rowOn),
            tostring(boxOff), tostring(rowOff), tostring(away)))
    end
    -- the settings page: a row for each mouse button, its drop down the four things a click can do, none grayed (two
    -- buttons may do the same); a pick is every flyout's at once
    NS.ProfileUI.Build()
    local page = NS.ProfileUI.panel.arrange
    F.SetClick("clickLeft", "open")
    F.SetClick("clickRight", "win")
    F.SetClick("clickMiddle", "open")
    NS.Arrange.Refresh()
    local leftDrop = page.clicks.clickLeft
    local function row(drop, label)
        for _, one in ipairs(drop.rows) do
            if one.label == label then return one end
        end
    end
    local listed, grayed = {}, false
    for i, one in ipairs(leftDrop.rows) do
        listed[i] = one.label
        grayed = grayed or one.off == true
    end
    row(leftDrop, "Casts the ability shown").pick()
    NS.Arrange.Refresh()
    check(table.concat(listed, " | ") == "Opens the flyout | Casts the ability shown | Opens the editor | Does nothing"
        and not grayed and F.Click(nil, "clickLeft") == "cast" and leftDrop.Text.text == "Casts the ability shown"
        and page.clicks.clickRight.Text.text == "Opens the editor"
        and page.clicks.clickMiddle.Text.text == "Opens the flyout"
        and not row(page.clicks.clickRight, "Casts the ability shown").off,
        "the settings page: a mouse button's drop down lists the four things its click can do, none grayed; picked, "
        .. "the left casts for every flyout: " .. table.concat(listed, " | "))
    -- The modifier picker over the keybind and click rows.
    do
        -- "Modifier" over the rows: the key picked, the four rows are for it held with them, and say so
        local picker, labels = page.modifier, page.clickLabels
        local function rows(drop)
            local out = {}
            for i, one in ipairs(drop.rows) do out[i] = one.label end
            return table.concat(out, " | ")
        end
        local function words()
            return table.concat({ labels.keyShown.text, labels.clickLeft.text, labels.clickRight.text,
                labels.clickMiddle.text }, " ")
        end
        local listed, plain = rows(picker), words()
        row(picker, "Shift").pick()
        local with, leftRows, keyRows = words(), rows(page.clicks.clickLeft), rows(page.clicks.keyShown)
        row(page.clicks.clickLeft, "Opens the editor").pick()
        local reads, inUse = page.clicks.clickLeft.Text.text, rows(picker)
        row(picker, "Ctrl").pick()
        local other = page.clicks.clickLeft.Text.text
        row(page.clicks.clickRight, "Opens the flyout").pick()
        row(picker, "None").pick()
        check(picker.template == "WowStyle1DropdownTemplate" and labels.modifier.text == "Modifier:"
            and listed == "None | Shift | Ctrl | Alt" and words() == plain
            and plain == "Keybind action: Left-click action: Right-click action: Middle-click action:"
            and with == "Shift + Keybind action: Shift + Left-click action: Shift + Right-click action: Shift + "
                .. "Middle-click action:"
            and leftRows == "Same as without | Opens the flyout | Casts the ability shown | Opens the editor | Does "
                .. "nothing"
            and keyRows == "Not used | Opens the flyout | Casts the ability shown"
            and reads == "Opens the editor" and other == "Same as without"
            and inUse == "None | Shift (in use) | Ctrl | Alt"
            and F.Click(nil, "clickLeftShift") == "win" and F.Click(nil, "clickRightCtrl") == "open"
            and F.Click(nil, "clickRightShift") == "same" and F.Click(nil, "clickLeft") ~= "win",
            ("the settings page: \"Modifier:\" lists None, Shift, Ctrl and Alt; with one picked the rows are for it, a "
            .. "pick every flyout's at once for that button and key alone: %s; %s; %s"):format(listed, with, leftRows))
        -- In a flyout's window the same picker over the same rows, each from Default; Cancel restores.
        NS.Icon.Open(F.At("ActionButton1"))
        local adv = NS.Icon.advanced
        NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
        local alone = adv.sets.clickLeft:IsShown() and not adv.sets.clickLeftShift:IsShown() and adv.modifier:IsShown()
        row(adv.modifier, "Shift (in use)").pick()
        local shift = adv.sets.clickLeftShift
        local swapped = shift:IsShown() and not adv.sets.clickLeft:IsShown() and adv.sets.keyShift:IsShown()
            and adv.labels.clickLeftShift.text == "Shift + Left-click action:" and adv.sets.wheel:IsShown()
        local firstUnder, count = shift.rows[1] and shift.rows[1].label, #shift.rows
        local readsDefault = shift.Text.text
        row(shift, "Same as without").pick()
        local ownShift = F.Own(F.At("ActionButton1"), "clickLeftShift")
        local readsOwn = shift.Text.text
        W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
        NS.Icon.Open(F.At("ActionButton1"))
        NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
        local again = adv.mod == false and adv.sets.clickLeft:IsShown()
        W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
        check(alone and swapped and again and firstUnder == "Default (Opens the editor)" and count == 5
            and readsDefault == "Default (Opens the editor)" and ownShift == "same" and readsOwn == "Same as without"
            and F.Own(F.At("ActionButton1"), "clickLeftShift") == nil,
            ("its window: the same picker, the rows for the key picked, each from %s; a pick the flyout's at once (%s, "
            .. "then %s); Cancel puts it back (%s %s %s)"):format(tostring(firstUnder), tostring(readsDefault),
            tostring(readsOwn), tostring(alone), tostring(swapped), tostring(again)))
        F.SetClick("clickLeftShift", "same")
        F.SetClick("clickRightCtrl", "same")
        NS.Arrange.Refresh()
    end
    -- Reset buttons after each of the four rows restore the shipped value; grayed while it is set.
    do
        local resets = page.resets
        local function tipOf(button)
            W.tipLines = nil
            button.scripts.OnEnter(button)
            local lines = {}
            for i, line in ipairs(W.tipLines or {}) do lines[i] = line[1] end
            button.scripts.OnLeave(button)
            return table.concat(lines, " | ")
        end
        F.SetClick("clickLeft", "open")
        NS.Arrange.Refresh()
        local placed, grayed = true, true
        for _, key in ipairs({ "keyShown", "clickLeft", "clickRight", "clickMiddle" }) do
            local button, drop = resets[key], page.clicks[key]
            -- (after the drop down's step arrow, where it has one: ns.OptionsSteps)
            placed = placed and button ~= nil and button.point[1] == "LEFT" and button.point[2] == (drop.forward or drop)
                and button.point[3] == "RIGHT" and button.point[4] > 0 and button.shows ~= nil
            grayed = grayed and button ~= nil and not button:IsEnabled() and button.art.gray == true
        end
        local shippedTip = tipOf(resets.clickRight)
        check(placed and grayed
            and shippedTip == "Reset to default | Default: Opens the editor | Already the default.",
            ("after each of the four rows, its reset button; as shipped each is grayed, and says what the row ships "
            .. "with and that it has it: %s"):format(shippedTip))
        F.SetClick("clickRight", "open")
        F.SetKeyShown(true)
        F.SetClick("clickLeftShift", "win")
        F.SetKeyMod("Shift", "open")
        for _ = 1, 4 do flushAll() end
        NS.Arrange.Refresh()
        local live = resets.clickRight:IsEnabled() and resets.keyShown:IsEnabled()
            and not resets.clickLeft:IsEnabled() and resets.clickRight.art.gray == false
        local changedTip, keyTip = tipOf(resets.clickRight), tipOf(resets.keyShown)
        resets.clickRight.scripts.OnClick(resets.clickRight)
        resets.keyShown.scripts.OnClick(resets.keyShown)
        for _ = 1, 4 do flushAll() end
        -- with Shift picked they are for its rows
        row(page.modifier, "Shift (in use)").pick()
        local heldTip, heldKeyTip = tipOf(resets.clickLeft), tipOf(resets.keyShown)
        W.combat = true
        resets.clickLeft.scripts.OnClick(resets.clickLeft)
        local fightKept = F.Click(nil, "clickLeftShift") == "win"
        W.combat = false
        resets.clickLeft.scripts.OnClick(resets.clickLeft)
        resets.keyShown.scripts.OnClick(resets.keyShown)
        for _ = 1, 4 do flushAll() end
        local heldBack = F.Click(nil, "clickLeftShift") == "same" and F.KeyMod(nil, "Shift") == "same"
            and not resets.clickLeft:IsEnabled() and not resets.keyShown:IsEnabled()
        row(page.modifier, "None").pick()
        check(live and changedTip == "Reset to default | Default: Opens the editor"
            and heldTip == "Reset to default | Default: Same as without" and heldKeyTip == "Reset to default | Default: "
                .. "Not used"
            and keyTip == "Reset to default | Default: Opens the flyout"
            and F.Click(nil, "clickRight") == "win" and not F.KeyShown() and fightKept and heldBack
            and not resets.clickRight:IsEnabled() and not resets.keyShown:IsEnabled()
            and page.clicks.clickRight.Text.text == "Opens the editor"
            and page.clicks.keyShown.Text.text == "Opens the flyout",
            ("a row changed, its button is in use; clicked, the row has what it shipped with, with a key held too, and "
            .. "the button is grayed again; not in a fight (%s | %s)"):format(changedTip, heldTip))
        F.SetClick("clickLeft", "cast")
        NS.Arrange.Refresh()
    end
    -- its window: each from Default, naming the setting for every flyout
    local Icon = NS.Icon
    Icon.Open(F.At("ActionButton1"))
    local adv = Icon.advanced
    local leftRows = adv.sets.clickLeft.rows
    local defaultLeft = leftRows[1] and leftRows[1].label
    row(adv.sets.clickLeft, "Opens the editor").pick()
    local own = F.Own(F.At("ActionButton1"), "clickLeft")
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    check(defaultLeft == "Default (Casts the ability shown)" and #leftRows == 4 and own == "win"
        and F.Own(F.At("ActionButton1"), "clickLeft") == nil and adv.labels.clickLeft.text == "Left-click action:"
        and adv.labels.clickRight.text == "Right-click action:"
        and adv.labels.clickMiddle.text == "Middle-click action:",
        ("its window: a row for each mouse button, from %s; a pick the flyout's at once, and Cancel puts it back")
        :format(tostring(defaultLeft)))
    -- Wherever the window-opening click is named, it is the one set; none set, the Your Flyouts page.
    do
        local words = {}
        local tip = { GetOwner = function() return host end, SetText = function() end, Show = function() end,
            Hide = function() end, AddLine = function(_, text) words[#words + 1] = text end }
        local function hint()
            words = {}
            FallensFlyouts_TooltipHint(tip)
            return words[1]
        end
        -- the General page's line as it stands on the page, and the first-install window's two
        local function line()
            NS.Arrange.Refresh()
            return page.each.text
        end
        local function first()
            NS.Welcome.Show()
            local up = NS.Welcome.Frame()
            local icon, each = up.icon.text, up.each.text
            NS.Welcome.Hide()
            return icon, each
        end
        local function by(doing)
            return "These settings are for every flyout. You can change them for individual flyouts by " .. doing
                .. " their flyout button and going to the \"Settings (this flyout)\" tab."
        end
        local asShipped = F.SetClick("clickLeft", "open") and hint()
        local lineShipped = line()
        local iconShipped, eachShipped = first()
        F.SetClick("clickRight", "open")
        F.SetClick("clickMiddle", "win")
        local middle, lineMiddle = hint(), line()
        local iconMiddle, eachMiddle = first()
        F.SetClick("clickMiddle", "open")
        F.SetClick("clickLeftShift", "win")
        local shift, lineShift = hint(), line()
        F.SetClick("clickLeftShift", "same")
        local none, lineNone = hint(), line()
        local iconNone, eachNone = first()
        F.SetClick("clickRight", "win")
        F.SetClick("clickLeft", "cast")
        check(asShipped == "Right-click to change what this button shows."
            and middle == "Middle-click to change what this button shows."
            and shift == "Shift-left-click to change what this button shows." and none == nil,
            ("its tooltip's hint names the click that opens its window, and says nothing with none set to: "
            .. "%s | %s | %s | %s"):format(tostring(asShipped), tostring(middle), tostring(shift), tostring(none)))
        check(lineShipped == by("right-clicking") and lineMiddle == by("middle-clicking")
            and lineShift == by("Shift-left-clicking")
            and lineNone == "These settings are for every flyout. You can change them for individual flyouts by "
            .. "right-clicking them on the Your Flyouts page and going to the \"Settings (this flyout)\" tab."
            and line() == by("right-clicking"),
            "the General page's first line names that click, as it is set: " .. tostring(lineMiddle) .. " | "
            .. tostring(lineNone))
        check(iconShipped == "Right-click a flyout's bar button for its icon, name, and settings of its own."
            and eachShipped == "You can change these for individual flyouts by right-clicking their flyout button and "
            .. "going to the \"Settings (this flyout)\" tab."
            and iconMiddle == "Middle-click a flyout's bar button for its icon, name, and settings of its own."
            and eachMiddle == "You can change these for individual flyouts by middle-clicking their flyout button and "
            .. "going to the \"Settings (this flyout)\" tab."
            and iconNone == "Right-click a flyout on the Your Flyouts page of the settings for its icon, name, and "
            .. "settings of its own."
            and eachNone == "You can change these for individual flyouts by right-clicking them on the Your Flyouts "
            .. "page of the settings and going to the \"Settings (this flyout)\" tab.",
            "the first-install window's two lines name it too: " .. tostring(iconMiddle) .. " | " .. tostring(iconNone))
    end
    -- not changed in a fight; back as shipped
    W.combat = true
    local refused = F.SetClick("clickLeft", "open")
    W.combat = false
    check(refused == false and F.Click(nil, "clickLeft") == "cast", "not changed in a fight")
    F.SetClick("clickLeft", "open")
    F.SetClick("clickRight", "win")
    F.SetClick("clickMiddle", "open")
    for _ = 1, 4 do flushAll() end
end

print("a flyout of a helpful spell and a harmful one casts help or harm, with no macro written")
do
    -- Help or harm: grayed unless the flyout holds a helpful and a harmful spell; help on self with no target.
    login("Player-1-0000000A")
    local F = NS.Flyouts
    W.combat, W.guard, W.target, W.friend, W.enemy = false, nil, nil, nil, nil
    W.placed = W.placed or {}
    W.placed[10] = 9811
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    for _ = 1, 4 do flushAll() end
    stack("ActionButton10", 9812)
    for _ = 1, 4 do flushAll() end
    local flyout = F.At("ActionButton10")
    W.helpful, W.harmful = { [9811] = true }, { [9812] = true }
    -- the game's Mouseover Cast off, to begin with (the test client has every setting on)
    W.cvars = W.cvars or {}
    W.cvars.enableMouseoverCast = "0"
    local function unitOf() return select(2, F.At("ActionButton10")) end
    local function caster() return W.frames["FallensFlyoutsCaster" .. unitOf().index] end
    local function shows() local e = F.LastEntry(unitOf()) return e and e.id end
    local help, harm = F.HelpHarmSpells(flyout)
    check(flyout ~= nil and help and help.id == 9811 and harm and harm.id == 9812 and not F.HelpHarm(flyout),
        "two spells, one helpful and one harmful: they qualify, and nothing is on as shipped")
    -- on: its key clicks the caster, whose /cast has the game's Self Cast and Focus Cast keys first, then help and
    -- harm, then the helpful one on the player with no target
    check(F.SetHelpHarm(flyout, true) == true and F.HelpHarmOn(F.At("ActionButton10")), "turned on")
    for _ = 1, 2 do flushAll() end
    local want = "[mod:SELFCAST,@player]help;[mod:FOCUSCAST,@focus,help,nodead]help;"
        .. "[mod:FOCUSCAST,@focus,harm,nodead]harm;[help]help;[harm]harm;[@player]help"
    -- told its two spells and the choice between them, and none of the game's own picks of a unit (they are in it)
    local function told(button, choice)
        local a = button and button.attrs or {}
        -- (each by its own number, as its icon in the flyout casts it: the rank put in, where by its name the game
        -- casts the highest rank known)
        return a.type == "spell" and a.ffhh == (choice or want) and a.ffhelp == 9811 and a.ffharm == 9812
            and a.macrotext == nil and not a.checkselfcast and not a.checkfocuscast and not a.checkmouseovercast
    end
    check(caster() ~= nil and root().attrs["caster" .. unitOf().index] == caster():GetName() and told(caster()),
        "its key clicks its caster, told its two spells and the choice between them, no macro saved: "
        .. tostring(caster() and caster().attrs.ffhh))
    -- the button shows what a press casts now: no target the helpful one; an enemy the harmful; a friend the helpful;
    -- the game's Self Cast key held, the helpful one whatever is targeted
    local alone = shows()
    W.target, W.enemy = "enemy", true
    fire("PLAYER_TARGET_CHANGED")
    local onEnemy = shows()
    W.modHeld = { SELFCAST = true }
    fire("MODIFIER_STATE_CHANGED", "LALT", 1)
    local selfKey = shows()
    W.modHeld = nil
    fire("MODIFIER_STATE_CHANGED", "LALT", 0)
    W.enemy, W.friend = nil, true
    fire("PLAYER_TARGET_CHANGED")
    local onFriend = shows()
    check(alone == 9811 and onEnemy == 9812 and selfKey == 9811 and onFriend == 9811,
        ("its button shows what a press casts now: no target %s, an enemy %s, Self Cast key held %s, a friend %s")
        :format(tostring(alone), tostring(onEnemy), tostring(selfKey), tostring(onFriend)))
    -- in a fight: the target changes and the button follows; its /cast stands as it is
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    W.friend, W.enemy = nil, true
    fire("PLAYER_TARGET_CHANGED")
    local fightShows, fightText = shows(), caster().attrs.ffhh
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    W.target, W.enemy = nil, nil
    fire("PLAYER_TARGET_CHANGED")
    check(fightShows == 9812 and fightText == want, "in a fight its /cast stands, and its button follows the target")
    -- the game's Mouseover Cast on: the unit under the mouse next, with its key where one is set
    W.cvars.enableMouseoverCast = "1"
    fire("CVAR_UPDATE", "enableMouseoverCast")
    local plain = caster().attrs.ffhh
    W.modKeys = { MOUSEOVERCAST = "ALT" }
    fire("CVAR_UPDATE", "enableMouseoverCast")
    local keyed = caster().attrs.ffhh
    W.cvars.enableMouseoverCast, W.modKeys = "0", nil
    fire("CVAR_UPDATE", "enableMouseoverCast")
    check(plain:find("[mod:FOCUSCAST,@focus,harm,nodead]harm;[@mouseover,help,nodead]help;"
        .. "[@mouseover,harm,nodead]harm;[help]", 1, true) ~= nil
        and keyed:find("[@mouseover,mod:alt,help,nodead]help", 1, true) ~= nil
        and caster().attrs.ffhh == want, "with the game's Mouseover Cast on, the unit under the mouse after the "
        .. "Focus Cast key, with Mouseover Cast's key where one is set; off again, as before")
    -- Mouseover with no target: the harmful one on an enemy, the helpful one again the frame after leaving.
    do
        W.cvars.enableMouseoverCast = "1"
        fire("CVAR_UPDATE", "enableMouseoverCast")
        local function drawnIcon() return unitOf().face:IsShown() and unitOf().face.texture or nil end
        local faced, face = 0, F.Face
        F.Face = function(unit)
            faced = faced + 1
            return face(unit)
        end
        W.mouseover, W.mouseoverEnemy = "foe", true
        fire("UPDATE_MOUSEOVER_UNIT")
        drawn()
        local onFoe = drawnIcon()
        W.mouseover, W.mouseoverEnemy = nil, nil
        drawn()
        local offFoe = drawnIcon()
        faced = 0
        drawn()
        local after = faced
        -- a friend under the mouse with an enemy targeted: the helpful one; off it, the harmful one, in a fight too
        W.target, W.enemy = "enemy", true
        fire("PLAYER_TARGET_CHANGED")
        W.combat = true
        W.mouseover, W.mouseoverFriend = "friend", true
        fire("UPDATE_MOUSEOVER_UNIT")
        local onFriend = drawnIcon()
        W.mouseover, W.mouseoverFriend = nil, nil
        drawn()
        local offFriend = drawnIcon()
        W.combat = false
        W.target, W.enemy = nil, nil
        fire("PLAYER_TARGET_CHANGED")
        F.Face = face
        W.cvars.enableMouseoverCast = "0"
        fire("CVAR_UPDATE", "enableMouseoverCast")
        local h, x = F.Icon(help), F.Icon(harm)
        check(h ~= x and onFoe == x and offFoe == h and after == 0 and onFriend == h and offFriend == x,
            ("its button follows the unit under the mouse, and goes back once the mouse is off it: on an enemy %s, off "
            .. "%s, then %d more looks; on a friend in a fight %s, off %s (help %s, harm %s)"):format(tostring(onFoe),
            tostring(offFoe), after, tostring(onFriend), tostring(offFriend), tostring(h), tostring(x)))
    end
    -- the click set for casting casts the same
    F.SetClick("clickLeft", "cast")
    for _ = 1, 2 do flushAll() end
    local clicked = told(unitOf().clicker)
    F.SetClick("clickLeft", "open")
    check(clicked, "the click set for casting is told the same")
    -- Help/harm casts as the game would: no target, target, Self Cast, Focus Cast, in a fight too.
    -- Long spell names must not push the choice past the 255 letters of a macro line.
    do
        local hadKey, hadRanks = W.base["0"], W.ranks
        W.base["0"] = "ACTIONBUTTON10"
        rebound()
        for _ = 1, 2 do flushAll() end
        local function cast()
            local before = #W.casts
            tap("0")
            return #W.casts > before and W.casts[#W.casts] or "nothing"
        end
        local function aim(target, friend, enemy)
            W.target, W.friend, W.enemy = target, friend, enemy
            fire("PLAYER_TARGET_CHANGED")
        end
        local got = {}
        aim(nil, nil, nil)
        got[#got + 1] = cast()
        aim("enemy", nil, true)
        got[#got + 1] = cast()
        W.modHeld = { SELFCAST = true }
        got[#got + 1] = cast()
        W.modHeld, W.focusUnit, W.focusFriend = { FOCUSCAST = true }, "friend", true
        got[#got + 1] = cast()
        W.modHeld, W.focusUnit, W.focusFriend = nil, nil, nil
        aim("friend", true, nil)
        got[#got + 1] = cast()
        fire("PLAYER_REGEN_DISABLED")
        W.combat = true
        aim(nil, nil, nil)
        got[#got + 1] = cast()
        aim("enemy", nil, true)
        got[#got + 1] = cast()
        W.combat = false
        fire("PLAYER_REGEN_ENABLED")
        aim(nil, nil, nil)
        local wanted = { "spell:9811@player", "spell:9812", "spell:9811@player", "spell:9811@focus", "spell:9811",
            "spell:9811@player", "spell:9812" }
        check(table.concat(got, ", ") == table.concat(wanted, ", "), "its key casts as the game would: no target, an "
            .. "enemy, Self Cast key, Focus Cast key, a friend; in a fight no target, an enemy: " .. table.concat(got, ", "))
        W.ranks = { [9811] = { "Renew" }, [9812] = { "Shadow Word: Pain" } }
        F.Apply()
        for _ = 1, 2 do flushAll() end
        local renew = cast()
        aim("enemy", nil, true)
        local pain = cast()
        aim(nil, nil, nil)
        -- the longest its choice gets: Mouseover Cast on with a key of its own
        W.cvars.enableMouseoverCast, W.modKeys = "1", { MOUSEOVERCAST = "SHIFT" }
        fire("CVAR_UPDATE", "enableMouseoverCast")
        local longest = #(caster().attrs.ffhh or "")
        W.cvars.enableMouseoverCast, W.modKeys = "0", nil
        fire("CVAR_UPDATE", "enableMouseoverCast")
        W.ranks = hadRanks
        F.Apply()
        W.base["0"] = hadKey
        rebound()
        for _ = 1, 2 do flushAll() end
        check(renew == "spell:9811@player" and pain == "spell:9812" and longest > 0 and longest < 255,
            ("Renew and Shadow Word: Pain: no target %s, an enemy %s, each by its own number; its choice at its "
            .. "longest %d letters"):format(renew, pain, longest))
    end
    -- With the mouse on its own bar button no unit counts as under the mouse.
    -- Self Cast makes the player the mouseover there until the mouse moves.
    do
        local bar = W.frames.ActionButton10
        local hadKey = W.base["0"]
        W.base["0"] = "ACTIONBUTTON10"
        rebound()
        W.cvars.enableMouseoverCast = "1"
        fire("CVAR_UPDATE", "enableMouseoverCast")
        for _ = 1, 2 do flushAll() end
        local function press()
            local before = #W.casts
            tap("0")
            return #W.casts > before and W.casts[#W.casts] or "nothing"
        end
        W.target, W.friend, W.enemy = "enemy", nil, true
        fire("PLAYER_TARGET_CHANGED")
        -- the mouse on its button, and the game calling a friend the unit under the mouse, as it leaves the player
        W.mouseover, W.mouseoverFriend = "friend", true
        bar.over, W.under = true, bar
        fire("UPDATE_MOUSEOVER_UNIT")
        drawn()
        local onShows, onCasts = shows(), press()
        local bare = caster().attrs.ffhhbar
        -- the mouse off its button and that unit still under it: the helpful one on it, as before
        bar.over, W.under = nil, nil
        fire("UPDATE_MOUSEOVER_UNIT")
        drawn()
        local offShows, offCasts = shows(), press()
        W.mouseover, W.mouseoverFriend = nil, nil
        fire("UPDATE_MOUSEOVER_UNIT")
        drawn()
        W.target, W.enemy = nil, nil
        fire("PLAYER_TARGET_CHANGED")
        W.cvars.enableMouseoverCast = "0"
        fire("CVAR_UPDATE", "enableMouseoverCast")
        W.base["0"] = hadKey
        rebound()
        for _ = 1, 2 do flushAll() end
        check(onShows == 9812 and onCasts == "spell:9812" and type(bare) == "string" and not bare:find("mouseover", 1, true)
            and offShows == 9811 and offCasts == "spell:9811@mouseover",
            ("the mouse on its own bar button, a unit the game leaves under the mouse counts for nothing: it shows %s and "
            .. "casts %s (an enemy targeted); off its button that unit counts again: %s, %s"):format(tostring(onShows),
            tostring(onCasts), tostring(offShows), tostring(offCasts)))
    end
    -- Its bar button lights while the icon it shows is cast, not for its slot's own ability.
    do
        local bar = W.frames.ActionButton10
        local function aim(target, friend, enemy)
            W.target, W.friend, W.enemy = target, friend, enemy
            fire("PLAYER_TARGET_CHANGED")
        end
        local function told()
            fire("ACTIONBAR_UPDATE_STATE")
            for _ = 1, 2 do flushAll() end
            drawn()
        end
        local got = {}
        -- an enemy targeted: it shows the harmful one (its slot holds the helpful one)
        aim("enemy", nil, true)
        drawn()
        local shows = F.LastEntry(unitOf())
        -- the harmful one being cast: lit, and still lit when the game says not (for its slot's own)
        W.going = { [9812] = true }
        told()
        got[#got + 1] = tostring(bar:GetChecked())
        bar:SetChecked(false)
        got[#got + 1] = tostring(bar:GetChecked())
        -- the cast over: not lit
        W.going = nil
        told()
        got[#got + 1] = tostring(bar:GetChecked())
        -- its slot's own being cast while it shows the other: not lit, though the game says so
        W.going = { [9811] = true }
        told()
        bar:SetChecked(true)
        got[#got + 1] = tostring(bar:GetChecked())
        -- no target: it shows the helpful one, which is being cast: lit
        aim(nil, nil, nil)
        told()
        got[#got + 1] = tostring(bar:GetChecked())
        W.going = nil
        told()
        check(shows ~= nil and shows.id == 9812 and table.concat(got, " ") == "true true false false true"
            and bar:GetChecked() == false,
            "its bar button is lit while the one it shows is cast, whatever the game says for its slot: the harmful "
            .. "one cast, the game saying not, the cast over, its slot's own cast while it shows the other, then that "
            .. "one shown and cast: " .. table.concat(got, " "))
    end
    -- Its key shows the range of the shown icon to the unit a press lands on, not its slot's.
    do
        local bar = W.frames.ActionButton10
        bar.HotKey = bar:CreateFontString()
        bar.HotKey:SetText("0")
        -- (as the game's bar has colored it)
        bar.HotKey:SetVertexColor(ACTIONBAR_HOTKEY_FONT_COLOR:GetRGB())
        W.cvars.enableMouseoverCast = "1"
        fire("CVAR_UPDATE", "enableMouseoverCast")
        local function key()
            local c = bar.HotKey.color
            if not c then return "none" end
            local function is(r, g, b) return c[1] == r and c[2] == g and c[3] == b end
            if is(RED_FONT_COLOR:GetRGB()) then return "red" end
            if is(ACTIONBAR_HOTKEY_FONT_COLOR:GetRGB()) then return "plain" end
            if is(0.2, 0.9, 0.3) then return "own" end
            return "other"
        end
        local function aim(target, friend, enemy)
            W.target, W.friend, W.enemy = target, friend, enemy
            fire("PLAYER_TARGET_CHANGED")
        end
        local function hover(who, far)
            W.mouseover, W.mouseoverFriend = who, who ~= nil or nil
            W.farOf = far and { mouseover = { [9811] = true } } or nil
            fire("UPDATE_MOUSEOVER_UNIT")
        end
        local got = {}
        -- an enemy targeted, out of reach: the harmful one shown, its key red
        W.far = { [9811] = true, [9812] = true }
        aim("enemy", nil, true)
        got[#got + 1] = key()
        -- the mouse on a friend in reach: the helpful one on it, its key plain, and kept so when the game colors it
        -- red for its slot
        hover("friend", false)
        bar.HotKey:SetVertexColor(RED_FONT_COLOR:GetRGB())
        got[#got + 1] = key()
        -- that friend out of reach: red within a few drawn frames
        W.farOf = { mouseover = { [9811] = true } }
        C_Timer.After(0, function() end)
        flushAll()
        got[#got + 1] = key()
        -- the mouse off it and no target: the helpful one on the player, plain
        hover(nil)
        drawn()
        aim(nil, nil, nil)
        got[#got + 1] = key()
        -- A bar addon that colors its keys its own way: in reach the key keeps that color, the game's gray never put
        -- over it; out of reach red; in reach again that color again.
        bar.HotKey:SetVertexColor(0.2, 0.9, 0.3)
        got[#got + 1] = key()
        aim("enemy", nil, true)
        got[#got + 1] = key()
        aim(nil, nil, nil)
        got[#got + 1] = key()
        bar.HotKey:SetVertexColor(ACTIONBAR_HOTKEY_FONT_COLOR:GetRGB())
        -- its key casting no more: the key is the game's again
        F.SetHelpHarm(F.At("ActionButton10"), false)
        for _ = 1, 2 do flushAll() end
        bar.HotKey:SetVertexColor(RED_FONT_COLOR:GetRGB())
        got[#got + 1] = key()
        F.SetHelpHarm(F.At("ActionButton10"), true)
        for _ = 1, 2 do flushAll() end
        W.far, W.farOf = nil, nil
        W.cvars.enableMouseoverCast = "0"
        fire("CVAR_UPDATE", "enableMouseoverCast")
        bar.HotKey = nil
        for _ = 1, 2 do flushAll() end
        check(table.concat(got, " ") == "red plain red plain own red own red", "its key tells the range of the one it "
            .. "shows, to the unit it lands on: an enemy out of reach, a friend under the mouse in reach (the game "
            .. "coloring it red for its slot), that friend out of reach, no target; a bar's own color for its key kept "
            .. "in reach, red out of it, its own again; then not the flyout's: " .. table.concat(got, " "))
    end
    -- A third icon dropped in is allowed, but the key casts nothing and the flyout is drawn red with a why.
    local bar = W.frames.ActionButton10
    local hadKey = W.base["0"]
    bar.HotKey = bar:CreateFontString()
    bar.HotKey:SetText("0")
    W.base["0"] = "ACTIONBUTTON10"
    rebound()
    stack("ActionButton10", 9813)
    for _ = 1, 4 do flushAll() end
    flyout = F.At("ActionButton10")
    local function red(region)
        local c = region and region.color
        return c ~= nil and c[1] == 1 and c[2] == 0.2 and c[3] == 0.2
    end
    local function keyRed()
        local c = bar.HotKey.color
        return c ~= nil and c[1] == RED_FONT_COLOR:GetRGB() and c[2] == select(2, RED_FONT_COLOR:GetRGB())
    end
    local function tipSays()
        W.tipLines = nil
        bar.scripts.OnEnter(bar)
        local said = false
        for _, line in ipairs(W.tipLines or {}) do
            if line[1] == F.HELP_HARM_BROKEN and line[2] == 1 and line[3] < 0.2 then said = true end
        end
        bar.scripts.OnLeave(bar)
        return said
    end
    local casts, errors = #W.casts, #W.errors
    tap("0")
    local dead = #W.casts == casts and #W.errors == errors + 1 and W.errors[#W.errors] == F.HELP_HARM_BROKEN
    check(F.HelpHarm(flyout) and not F.HelpHarmOn(flyout) and F.HelpHarmBroken(flyout) and F.KeyCasts(flyout)
        and root().attrs["caster" .. unitOf().index] == caster():GetName() and caster().attrs.type == nil
        and caster().attrs.ffhh == nil and dead,
        "a third icon: it stays ticked and its key still goes to its caster, which casts nothing and says why in red: "
        .. tostring(W.errors[#W.errors]))
    -- the game coloring the key for its slot leaves it red
    bar.HotKey:SetVertexColor(ACTIONBAR_HOTKEY_FONT_COLOR:GetRGB())
    local held = keyRed()
    mouse(bar)
    local shownRed, icons = unitOf().menu:IsShown(), 0
    for _, frame in ipairs(unitOf().entries) do
        if frame.entry and red(frame.icon) then icons = icons + 1 end
    end
    mouse(bar)
    check(unitOf().face:IsShown() and red(unitOf().face) and held and shownRed and icons == 3 and tipSays(),
        ("its bar button's picture and key are red, a click still opens it with each of its %d icons red, and its "
        .. "tooltip says why in red"):format(icons))
    -- its window: with three the box is ticked and can be unticked; the in-turn box is out of use beside it
    NS.Icon.Open(flyout)
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    local box = NS.Icon.advanced.helpHarm
    local canUntick = box:IsEnabled() and box:GetChecked() and not NS.Icon.advanced.sets.keyShown:IsEnabled()
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    -- the third taken out again: as before, with nothing red
    for i, entry in ipairs(flyout.entries) do
        if entry.id == 9813 then F.Remove(flyout, i) end
    end
    for _ = 1, 4 do flushAll() end
    flyout = F.At("ActionButton10")
    casts = #W.casts
    tap("0")
    local again = W.casts[#W.casts] == "spell:9811@player" and #W.casts == casts + 1
    check(canUntick and F.HelpHarmOn(flyout) and told(caster()) and again and not red(unitOf().face) and not keyRed()
        and not tipSays(),
        "with three its box can be unticked; the third taken out, its key casts again and nothing is red: "
        .. tostring(W.casts[#W.casts]))
    bar.HotKey = nil
    W.base["0"] = hadKey
    rebound()
    for _ = 1, 2 do flushAll() end
    NS.Icon.Open(flyout)
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    local usable = box:IsEnabled() and box:GetChecked() and not NS.Icon.advanced.sets.keyShown:IsEnabled()
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    F.SetInOrder(flyout, true)
    local unticked = not F.HelpHarm(F.At("ActionButton10")) and F.InOrder(F.At("ActionButton10"))
    F.SetInOrder(F.At("ActionButton10"), false)
    check(usable and unticked and F.HelpHarmOn(F.At("ActionButton10")) == false,
        "its window: with two usable, and the in-turn box grayed; turning in turn on unticks it")
    -- not changed in a fight
    W.combat = true
    local refused = F.SetHelpHarm(F.At("ActionButton10"), true)
    W.combat = false
    check(refused == false and not F.HelpHarm(F.At("ActionButton10")), "not changed in a fight")
    W.helpful, W.harmful = nil, nil
    W.cvars.enableMouseoverCast = nil
end

print("the addon alone, with the dev folder off")
char.guid, char.class, char.name, char.swap, char.shift = "Player-1-0000000G", "MAGE", "Tester G", false, nil
boot()
flushAll()
check(SlashCmdList.FALLENSFLYOUTSDEV == nil and SlashCmdList.FALLENSFLYOUTS ~= nil, "only the addon is loaded")
stack("ActionButton1", 501)
stack("ActionButton1", 502)
stack("ActionButton2", 601)
local lead, beside = opener("1"), opener("2")
check(lead ~= nil and beside ~= nil and lead ~= beside and count(lead) == 3 and count(beside) == 2,
    "drops stack into flyouts, one per button")
tap("1"); tap("3")
check(W.casts[#W.casts] == "spell:502" and not menuOf(lead):IsShown(), "the button's key opens, a number casts and shuts")
W.combat = true
tap("2"); tap("PADDUP")
check(W.casts[#W.casts] == "spell:601" and not menuOf(beside):IsShown(), "in a fight, by pad, the same")
W.combat = false
boot()
flushAll()
lead, beside = opener("1"), opener("2")
check(lead ~= nil and beside ~= nil and count(lead) == 3 and second("2") == 601,
    "after a reload both are back from the saved profile")
local leadUnit = NS.Flyouts.Units()[lead]
NS.Flyouts.CarryOff(leadUnit, 3)
NS.Flyouts.CarryOff(leadUnit, 2)
W.cursor = nil
check(not opens("1") and not opens("E") and opens("2") and #NS.Profiles.Data().flyouts == 1,
    "icons dragged off one by one take a flyout apart")
print("a login in a fight, before the bars are placed")
check(way("2") == "UP", "on the placed bar the flyout grows up")
unplaced = true
boot()
W.combat = true
W.frames.MainActionBar.w, W.frames.MainActionBar.h = 500, 40
flushAll()
check(opens("2") and way("2") == "UP", "it is laid the way it was last time, though the bar was not placed yet")
W.combat = false
fire("PLAYER_REGEN_ENABLED")
flushAll()
check(way("2") == "UP", "and it is right after the fight too")
FallensFlyoutsDB.chars[char.guid].laid = nil
boot()
check(way("2") == "RIGHT", "with nothing remembered and the bar unplaced, it reads the bar as it stands")
W.frames.MainActionBar.w, W.frames.MainActionBar.h = 500, 40
fire("PLAYER_REGEN_DISABLED")
W.combat = true
flushAll()
check(way("2") == "UP", "and is laid again as the fight lock starts, for where the bar is by then")
W.combat = false
fire("PLAYER_REGEN_ENABLED")
flushAll()
unplaced = false

print("a flyout opened right after a reload is not shut as the bars settle")
do
    -- The layout three seconds after login (for other addons' bars) must not shut an open flyout.
    login("Player-1-0000000S")
    local F9 = NS.Flyouts
    local function ids(flyout)
        local out = {}
        for i, held in ipairs(flyout and flyout.entries or {}) do out[i] = tostring(held.id) end
        return table.concat(out, " ")
    end
    local items = { [4540] = { sub = 5, level = 5 }, [4541] = { sub = 5, level = 15 }, [4543] = { sub = 5, level = 20 } }
    W.placed = W.placed or {}
    W.macros, W.level, W.items, W.bags = {}, 10, items, { 4540, 4541 }
    NS.Auto.Pick("food")
    PlaceAction(9)
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    check(ids(F9.At("ActionButton9")) == "4541 4540", "Food on a bar button, with the food in the bags")
    local macros = W.macros
    -- the reload: the world as it was, and the flyout opened before the bars have settled
    boot()
    F9 = NS.Flyouts
    W.placed = W.placed or {}
    W.placed[9] = { "macro", "Food" }
    W.macros, W.level, W.items, W.bags = macros, 10, items, { 4540, 4541 }
    F9.Settle()
    local food, unit = F9.At("ActionButton9")
    check(food ~= nil and unit ~= nil and ids(food) == "4541 4540", "after the reload the flyout is on its button")
    mouse(W.frames.ActionButton9)
    check(unit ~= nil and unit.menu:IsShown(), "opened at once")
    -- more food by the time the bars settle: a laying out then would show it, and shut the flyout
    W.bags = { 4540, 4541, 4543 }
    flushAll()
    check(unit ~= nil and unit.menu:IsShown() and ids(F9.At("ActionButton9")) == "4541 4540",
        "the bars settled, the flyout is still open, as it was: " .. ids(F9.At("ActionButton9")))
    F9.Shut()
    flushAll()
    local after, shut = F9.At("ActionButton9")
    check(shut ~= nil and not shut.menu:IsShown() and ids(after) == "4543 4541 4540",
        "shut by hand, it is laid out then: " .. ids(after))
    -- as before this
    local all = F9.List()
    for i = #all, 1, -1 do
        if all[i].auto then offBars(all, i) end
    end
    W.placed[9] = false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    F9.Apply()
    flushAll()
end

print("flyouts of the player's own: several kinds ticked make one that holds them all")
do
    -- Custom auto kinds: several kinds picked into one flyout.
    login("Player-1-0000000S")
    local Auto, Page, F9 = NS.Auto, NS.AutoUI, NS.Flyouts
    W.placed = W.placed or {}
    W.macros, W.level = {}, 10
    -- sub 8 is the game's "Other"; nouse: filed there by the game, with nothing to use
    W.items = {
        [4540] = { sub = 5, level = 5 }, [4541] = { sub = 5, level = 15, needs = 5 },
        [4542] = { sub = 5, level = 25, needs = 15 },
        [159] = { sub = 5, drink = true, level = 5 }, [1179] = { sub = 5, drink = true, level = 15, needs = 5 },
        [118] = { sub = 1, level = 5 }, [5997] = { sub = 2, level = 5 },
        [9001] = { sub = 8, level = 7 }, [9002] = { sub = 8, level = 9, nouse = true },
    }
    local function ids(entries)
        local out = {}
        for i, held in ipairs(entries or {}) do out[i] = tostring(held.id) end
        return table.concat(out, " ")
    end
    local function bags(list)
        W.bags = list
        fire("BAG_UPDATE_DELAYED")
        drawn()
        flushAll()
    end
    bags({ 4540, 159, 4541, 118, 4542, 1179, 5997, 9001, 9002 })
    local names = {}
    for i, part in ipairs(Auto.Parts()) do names[i] = part.name end
    check(table.concat(names, "|")
        == "Food|Drink|Potions|Elixirs|Flasks|Scrolls|Bandages|Portals|Teleports|Explosives and Devices|Other",
        "the kinds to tick: the ready-made ones, then the game's other kinds of consumable under the game's names, none of "
            .. "them twice and none the game keeps only for old items: " .. table.concat(names, "|"))

    -- the page: a list of boxes to tick, Create, and a row of the player's own
    local page = Page.panel
    Page.Build()
    local function row(label)
        for _, r in ipairs(page.drop.rows) do
            if r.label == label then return r end
        end
    end
    check(#page.drop.rows == #Auto.Parts() and row("Food").box == true and page.drop.Text.text == "Kinds",
        "the page's list has every kind, each with a box to tick")
    check(not page.create:IsEnabled() and page.ticked.text == "Nothing is ticked yet." and #Auto.Mixes() == 0 and #page.own == 0,
        "with nothing ticked there is nothing to create")
    local errorsBefore = #W.errors
    check(Page.Create() == nil and #Auto.Mixes() == 0 and W.errors[#W.errors] == Auto.TEXT.none and #W.errors == errorsBefore + 1,
        "Create with nothing ticked makes nothing and says why in the red text")
    row("Drink").pick()
    row("Food").pick()
    check(page.ticked.text == "In this order: Drink, Food" and page.create:IsEnabled() and row("Drink").on() and not row("Potions").on(),
        "ticked, the page says which and in what order, and Create is lit")
    row("Drink").pick()
    row("Drink").pick()
    check(page.ticked.text == "In this order: Food, Drink", "a tick taken off and put back goes to the end")
    page.create.scripts.OnClick(page.create)
    local kind = Auto.Mixes()[1]
    check(kind ~= nil and kind.id == "mix1" and kind.name == "Food/Drink" and kind.icon == 133952 and kind.own == true,
        "Create: a kind of the player's own, named for its two kinds, under the first kind's icon")
    local saved = FallensFlyoutsDB.mixes.list[1]
    check(saved ~= nil and saved.id == "mix1" and table.concat(saved.parts, " ") == "food drink", "kept with the saved data of the whole account")
    check(#page.own == 1 and page.own[1]:IsShown() and page.own[1].label.text == "Food/Drink" and page.own[1].icon.texture == 133952
        and page.ticked.text == "Nothing is ticked yet." and not page.create:IsEnabled() and page.drop.Text.text == "Kinds",
        "it is in the row under the list, and the ticks are off again")
    check(ids((Auto.Entries("mix1"))) == "4541 4540 1179 159", "it holds the food this character can eat, the best first, then the drinks: "
        .. ids((Auto.Entries("mix1"))))
    Page.Tick("food")
    Page.Tick("drink")
    check(Page.Create() == kind and #Auto.Mixes() == 1, "the same kinds ticked again give the one there is, not a second")

    -- from the page onto a bar
    W.cursor = nil
    page.own[1].scripts.OnClick(page.own[1], "LeftButton")
    local macro = W.macros["Food/Drink"]
    check(W.cursor ~= nil and W.cursor[2] == "Food/Drink" and macro ~= nil and macro[1] == 133952 and macro[2] == "#fallensflyouts mix1",
        "a click on it picks its macro up: named as the kind, under its icon, marked as the addon's")
    PlaceAction(9)
    flushAll()
    local flyout, unit = F9.At("ActionButton9")
    check(flyout ~= nil and flyout.auto == "mix1" and ids(flyout.entries) == "4541 4540 1179 159", "dropped on a bar button, its flyout is there")
    local before = #W.casts
    mouse(W.frames.ActionButton9)
    check(unit ~= nil and unit.menu:IsShown() and #W.casts == before, "a press on the button opens it")
    mouse(entry(unit.index, 3))
    check(W.casts[#W.casts] == "item:item:1179" and not unit.menu:IsShown(), "a pick of its third icon drinks the best drink and shuts it")
    bags({ 4540, 159 })
    check(ids(F9.At("ActionButton9").entries) == "4540 159", "it keeps up with the bags as the ready-made ones do")
    -- more than a flyout holds: no kind is crowded out by one before it
    for id = 4550, 4563 do W.items[id] = { sub = 5, level = id - 4500 } end
    bags({ 4540, 4550, 4551, 4552, 4553, 4554, 4555, 4556, 4557, 4558, 4559, 4560, 4561, 4562, 4563, 159, 1179 })
    check(ids(F9.At("ActionButton9").entries) == "4563 4562 4561 4560 4559 4558 4557 4556 4555 4554 1179 159",
        "fifteen kinds of food and two drinks: both drinks are in, with the ten best foods: " .. ids(F9.At("ActionButton9").entries))
    bags({ 4540, 159, 118, 5997, 9001, 9002 })

    -- a kind of the game's own naming, alone: what can be used of it, under the icon of its best
    Page.Tick("sub8")
    local other = Page.Create()
    check(other ~= nil and other.id == "mix2" and other.name == "Other" and ids((Auto.Entries("mix2"))) == "9001",
        "a kind the game names: only what can be used of it goes in")
    check(other ~= nil and other.icon == 9001 and FallensFlyoutsDB.mixes.list[2].icon == 9001 and page.own[2].icon.texture == 9001,
        "with no icon of its own it takes the icon of the best the bags hold of it")
    do
        -- one of that kind the game has yet to load: left out for now, owed, and asked about; in once it is loaded
        W.items[9004] = { sub = 8, level = 8, unknown = true, held = true }
        W.bags = { 4540, 159, 118, 5997, 9001, 9002, 9004 }
        W.itemsAsked = nil
        local held, short = Auto.Entries("mix2")
        check(ids(held) == "9001" and short == true and W.itemsAsked ~= nil and (W.itemsAsked[9004] or 0) > 0,
            "one of that kind the game has yet to load is left out for now, owed, and asked about")
        W.items[9004].unknown, W.items[9004].held = nil, nil
        check(ids((Auto.Entries("mix2"))) == "9004 9001", "loaded, it is in: " .. ids((Auto.Entries("mix2"))))
        W.items[9004] = nil
        W.bags = { 4540, 159, 118, 5997, 9001, 9002 }
    end
    local three = Auto.Mix({ "potions", "elixirs", "food", "potions" })
    check(three ~= nil and three.name == "Potions +2" and ids((Auto.Entries(three.id))) == "118 5997 4540",
        "three kinds: named for the first and how many more, each kind in the order ticked, none twice")
    local long, longer, alone = Auto.Mix({ "bandages", "scrolls" }), Auto.Mix({ "sub0", "bandages" }), Auto.Mix({ "sub0" })
    check(long.name == "Bandages/Scrolls" and longer.name == "Explosives an +1" and alone.name == "Explosives and D",
        ("a name never passes the sixteen letters a macro's takes: %s | %s | %s"):format(long.name, longer.name, alone.name))
    Auto.Mix({ "potions" })
    local eighth, whyMost = Auto.Mix({ "flasks" })
    Page.Refresh()
    local shown = 0
    for _, button in ipairs(page.own) do shown = shown + (button:IsShown() and 1 or 0) end
    check(#Auto.Mixes() == Auto.MIX_MOST and eighth == nil and whyMost == Auto.TEXT.most and shown == Auto.MIX_MOST,
        "seven of them and no more: the next is refused, with the reason")
    -- Each name sits under its icon's middle, as wide as its letters.
    local function span(button)
        local x = button.point[4] + NS.Art.ICON / 2
        local half = (button.label:GetStringWidth() or 0) / 2
        return x - half, x + half, button.point[5]
    end
    local apart, xs = true, true
    for n = 2, #page.own do
        local _, rightBefore, yBefore = span(page.own[n - 1])
        local left, _, y = span(page.own[n])
        if y == yBefore and left < rightBefore + 4 then apart = false end
        if not (page.own[n].remove and page.own[n].remove.template == "UIPanelCloseButtonNoScripts"
            and page.own[n].remove.point[2] == page.own[n] and page.own[n].remove.point[3] == "TOPRIGHT") then xs = false end
    end
    check(apart, "on the row no name runs into the next, however long it is")
    check(xs, "each of them has the game's small close button on its top right corner")
    -- a page too narrow for them all: they go on in a row under it, and the words under the row move down
    page.content.w = 400
    Page.Refresh()
    local lines = {}
    for _, button in ipairs(page.own) do lines[button.point[5]] = true end
    local count = 0
    for _ in pairs(lines) do count = count + 1 end
    local lowest = 0
    for y in pairs(lines) do lowest = math.min(lowest, y) end
    check(count >= 2 and page.note.points[1][5] < lowest - NS.Art.ICON - 16, "a page too narrow for them: they go on in another row, "
        .. "and the words under them stand under the last: " .. count .. " rows")
    page.content.w = nil
    Page.Refresh()
    -- a macro of a kind whose number only begins the same is not this kind's (its text changed, the game tells of
    -- the change, as it does at every one: the macro list is read anew)
    macro[2] = "#fallensflyouts mix10"
    fire("UPDATE_MACROS")
    check(Auto.Macro("mix1") == nil, "the macro of mix10 is not taken for the macro of mix1")
    macro[2] = "#fallensflyouts mix1"
    fire("UPDATE_MACROS")
    check(Auto.Macro("mix1") == "Food/Drink", "its own is")
    -- nothing of it in a fight
    W.combat = true
    local made, whyFight = Auto.Mix({ "flasks", "scrolls" })
    check(made == nil and whyFight == Auto.TEXT.fight and Auto.Unmix("mix1") == false and Auto.Kind("mix1") ~= nil,
        "in a fight none is made and none deleted")
    W.combat = false

    -- deleted from the page: asked first; then its macro, its flyout and the kind are gone
    W.popup = nil
    page.icons[1].scripts.OnClick(page.icons[1], "RightButton")
    check(W.popup == nil and W.cursor == nil and Auto.Unmix("food") == false and Auto.Kind("food") ~= nil,
        "a ready-made kind is not deleted: the right button does nothing on it")
    -- An x clears a custom kind; right-click opens the icon window.
    page.own[1].scripts.OnClick(page.own[1], "RightButton")
    local window = NS.Icon.popup
    check(W.popup == nil and window ~= nil and window:IsShown() and window.BorderBox.IconSelectorEditBox.text == "Food/Drink"
        and window.BorderBox.SelectedIconArea.SelectedIconButton:GetIconTexture() == 133952 and not NS.Icon.own:IsShown(),
        "the right button on one of the player's own opens the icon window, with its name and its icon, and deletes nothing")
    window.BorderBox.IconSelectorEditBox:SetText("Snacks")
    window.BorderBox.SelectedIconArea.SelectedIconButton:SetIconTexture(4242)
    window:OkayButton_OnClick()
    flushAll()
    local mine = Auto.Kind("mix1")
    check(mine.name == "Snacks" and mine.icon == 4242 and FallensFlyoutsDB.mixes.list[1].name == "Snacks"
        and FallensFlyoutsDB.mixes.list[1].icon == 4242 and page.own[1].label.text == "Snacks" and page.own[1].icon.texture == 4242,
        "Okay: the name and the icon are the kind's, kept with it, and the row shows them")
    check(W.macros["Snacks"] ~= nil and W.macros["Food/Drink"] == nil and W.macros["Snacks"][1] == 4242 and Auto.Macro("mix1") == "Snacks",
        "its macro is renamed and given the icon, so the bars show them")
    check(F9.At("ActionButton9") ~= nil and F9.At("ActionButton9").auto == "mix1" and F9.At("ActionButton9").main.id == "Snacks"
        and GetActionText(9) == "Snacks", "its flyout on the bar follows the macro's new name")
    page.own[1].scripts.OnClick(page.own[1], "RightButton")
    window.BorderBox.IconSelectorEditBox:SetText("")
    window:OkayButton_OnClick()
    flushAll()
    check(Auto.Kind("mix1").name == "Food/Drink" and Auto.Macro("mix1") == "Food/Drink" and F9.At("ActionButton9") ~= nil,
        "an empty name gives back the name of its kinds, its macro's too")
    page.own[1].scripts.OnClick(page.own[1], "RightButton")
    NS.Icon.reset.scripts.OnClick(NS.Icon.reset)
    flushAll()
    check(Auto.Kind("mix1").icon == 133952 and FallensFlyoutsDB.mixes.list[1].icon == nil and W.macros["Food/Drink"][1] == 133952,
        "Reset gives back its own icon")
    -- Its flyout on the bar, right-clicked: the row has the last one used and the button's own, and no more (what
    -- is in a flyout that fills itself is not for its button). The one place for this flyout's own choice.
    do
        local auto9, row = F9.At("ActionButton9"), NS.Icon.own
        NS.Icon.Open(auto9)
        check(row:IsShown() and row.last:IsShown() and row.buttons[1]:IsShown() and row.buttons[1].entry == auto9.main
            and not row.buttons[2]:IsShown() and row.buttons[1].SelectedTexture:IsShown()
            and not row.last.SelectedTexture:IsShown(),
            "the window of a flyout that fills itself has the row too: the last one used and its button's own, the one marked")
        row.last.scripts.OnClick(row.last)
        window:OkayButton_OnClick()
        flushAll()
        check(auto9.showLast == true, "the last one used picked there: on for that flyout")
        NS.Icon.Open(auto9)
        check(row.last.SelectedTexture:IsShown() and not row.buttons[1].SelectedTexture:IsShown(),
            "opened again, the last one used is the one marked")
        row.buttons[1].scripts.OnClick(row.buttons[1])
        window:OkayButton_OnClick()
        flushAll()
        check(auto9.showLast == false and auto9.icon == nil and F9.At("ActionButton9") == auto9
            and auto9.main.id == "Food/Drink", "its own picked: off for that flyout, and the button holds what it held")
        NS.Icon.Open(auto9)
        NS.Icon.reset.scripts.OnClick(NS.Icon.reset)
        flushAll()
        check(auto9.showLast == nil and F9.At("ActionButton9") == auto9, "Reset: it goes by the default again")
    end
    page.own[1].remove.scripts.OnClick(page.own[1].remove)
    check(W.popup ~= nil and W.popup.which == "FALLENSFLYOUTS_CONFIRM" and W.popup.text:find("Food/Drink", 1, true) ~= nil
        and Auto.Kind("mix1") ~= nil, "its x asks first")
    StaticPopupDialogs.FALLENSFLYOUTS_CONFIRM.OnAccept(nil, W.popup.data)
    flushAll()
    local left = 0
    for _, own in ipairs(F9.List()) do left = left + (own.auto == "mix1" and 1 or 0) end
    check(Auto.Kind("mix1") == nil and W.macros["Food/Drink"] == nil and FallensFlyoutsDB.mixes.list[1].id == "mix2",
        "Yes: the kind is gone, its macro with it, and it is out of the saved data")
    check(F9.At("ActionButton9") == nil and left == 0 and GetActionInfo(9) == nil,
        "its flyout is gone from the bar, and the button is empty as the game leaves it")
    shown = 0
    for _, button in ipairs(page.own) do shown = shown + (button:IsShown() and 1 or 0) end
    check(shown == Auto.MIX_MOST - 1 and page.own[1].label.text == "Other" and page.own[1].kind.id == "mix2",
        "the row closes up")
    local again = Auto.Mix({ "food", "drink" })
    check(again ~= nil and again.id ~= "mix1" and again.name == "Food/Drink", "made again it is a new one, never the old one's number: "
        .. tostring(again and again.id))

    -- the page scrolls inside the game's window, down to its last line
    local scroll, content = page.scroll, page.content
    check(scroll ~= nil and content ~= nil and scroll.parent == page and scroll.scrollChild == content
        and page.drop.parent == content and page.create.parent == content and page.icons[1].parent == content
        and page.own[1].parent == content, "everything on the page is inside a scroll frame that fills it")
    content.rect, page.note.rect = { 0, 500, 1000, 999 }, { 0, 20, 300, 280 }
    scroll.h = 500
    Page.Fit()
    check(content.h == 1000 - 280 + 16 and scroll:GetVerticalScrollRange() == content.h - 500,
        "and it scrolls as far as its last line: " .. tostring(content.h))
    content.rect, page.note.rect = nil, nil

    -- the next login: they are read from the saved data
    local keptMacros = W.macros
    login("Player-1-0000000S")
    W.macros = keptMacros
    local Next = NS.Auto
    check(Next ~= Auto and #Next.Mixes() == Auto.MIX_MOST and Next.Kind("mix2") ~= nil and Next.Kind("mix2").name == "Other"
        and Next.Kind("mix2").icon == 9001 and Next.Kind("mix1") == nil,
        "at the next login the player's own are there again, as they were")
    NS.AutoUI.Build()
    check(#NS.AutoUI.panel.own == Auto.MIX_MOST and NS.AutoUI.panel.own[1].label.text == "Other", "and in the page's row")
    -- the saved data and the bars as they were
    FallensFlyoutsDB.mixes = nil
    local all = NS.Flyouts.List()
    for i = #all, 1, -1 do
        if all[i].auto then offBars(all, i) end
    end
    W.macros, W.items, W.bags, W.level, W.macroCount, W.popup = nil, nil, nil, nil, nil, nil
    NS.Flyouts.Apply()
    flushAll()
    check(#NS.Auto.Mixes() == 0, "none left behind for what follows")
end

print("a flyout's bar button dragged to another slot in a fight takes its flyout along")
do
    -- Flyouts move in a fight.
    login("Player-1-0000000T")
    local F10 = NS.Flyouts
    W.placed = W.placed or {}
    -- button 5 is empty and has keys of its own; button 1 gets a flyout
    W.placed[5] = false
    fire("ACTIONBAR_SLOT_CHANGED", 5)
    W.base["5"], W.base["SHIFT-F"] = "ACTIONBUTTON5", "ACTIONBUTTON5"
    stack("ActionButton1", 501)
    stack("ActionButton1", 502)
    rebound()
    flushAll()
    local flyout, unit = F10.At("ActionButton1")
    local f = unit.index
    local one, two, five, six = W.frames.ActionButton1, W.frames.ActionButton2, W.frames.ActionButton5, W.frames.ActionButton6
    local r = root()
    check(opener("1") == f and opener("E") == f and not opens("5") and F10.DropWrapped("ActionButton5")
        and F10.DropWrapped("ActionButton1") and r.attrs["slot-ActionButton5"] == 5 and r.attrs["bkeys-ActionButton5"] == 2,
        "before a fight the secure code is told every bar button's slot and keys, and is run at a drop on any of them")
    -- None can be wrapped in a fight, so every bar button's click is readied before one.
    check(five.wrap ~= nil and F10.Wrapped("ActionButton5") and six.wrap ~= nil and F10.Wrapped("ActionButton6"),
        "before a fight every bar button's click is made ready to open a flyout, whether it has one or not")
    local three = W.frames.ActionButton3
    local casts = #W.casts
    mouse(three)
    check(#W.casts == casts + 1 and W.casts[#W.casts] == "bar:ActionButton3" and r.attrs["host-ActionButton3"] == nil,
        "a button with no flyout still casts at a click, as ever")
    -- out of a fight the drop code leaves everything to the addon's own code, as it always was
    -- (onto button 6: button 5 has had no flyout when the fight below begins)
    PickupAction(1)
    for _ = 1, 4 do flushAll() end
    DropOn(six)
    for _ = 1, 4 do flushAll() end
    check(F10.At("ActionButton6") == flyout and not opens("1"), "out of a fight a drag is followed as it always was")
    PickupAction(6)
    for _ = 1, 4 do flushAll() end
    DropOn(one)
    for _ = 1, 4 do flushAll() end
    flyout, unit = F10.At("ActionButton1")
    f = unit and unit.index
    check(flyout ~= nil and opener("1") == f and not opens("5"), "and back")
    -- its keys with Ctrl held open it and with Alt held cast, wherever it goes
    F10.SetKeyMod("Ctrl", "open")
    F10.SetKeyMod("Alt", "cast")
    flyout, unit = F10.At("ActionButton1")
    f = unit and unit.index
    check(opener("CTRL-1") == f and GetBindingAction("ALT-1", true) == "CLICK FallensFlyoutsCaster" .. f .. ":LeftButton"
        and not opens("CTRL-5"), "its button's key with Ctrl held opens it too, and with Alt held casts")

    -- in a fight: nothing of the addon's own code may touch a bar button or a frame hung on one
    -- (the fight's first event comes while addon code still may: the lock falls after it)
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    PickupAction(1)
    flushAll()
    DropOn(five)
    flushAll()
    check(r.attrs["host-ActionButton5"] == f and r.attrs["host-ActionButton1"] == nil and r.attrs["hostof" .. f] == "ActionButton5",
        "in a fight, its button dragged onto another: the secure code has the flyout on that button at the drop")
    check(unit.menu.point ~= nil and unit.menu.point[2] == five and unit.opener.parent == five and unit.opener.point[2] == five
        and unit.opener.shown, "the flyout and its grip hang on the new button")
    check(opener("5") == f and opener("SHIFT-F") == f and not opens("1") and not opens("E")
        and GetBindingAction("1", true) == "ACTIONBUTTON1", "the new button's keys open it, and the old button's keys are the old button's again")
    check(opener("CTRL-5") == f and opener("CTRL-SHIFT-F") == f and not opens("CTRL-1")
        and GetBindingAction("ALT-SHIFT-F", true) == "CLICK FallensFlyoutsCaster" .. f .. ":LeftButton"
        and not GetBindingAction("ALT-1", true):find("FallensFlyoutsCaster", 1, true),
        "with Ctrl and Alt held likewise: the new button's, and no longer the old one's")
    check(flyout.host == "ActionButton5" and unit.host == five and unit.arrow.point ~= nil and unit.arrow.point[2] == five,
        "where it sits is saved, and its arrow is drawn on the new button")
    local quiet = #W.casts
    mouse(five)
    check(unit.menu:IsShown() and #W.casts == quiet, "a click on the new button opens the flyout there, in the fight, and casts nothing")
    mouse(five)
    check(not unit.menu:IsShown() and #W.casts == quiet, "a second click shuts it")
    mouse(one)
    check(not unit.menu:IsShown(), "a click on the old button opens nothing: it is a plain button again")
    tap("5")
    check(unit.menu:IsShown(), "the new button's key opens it, in the fight")
    local before = #W.casts
    tap("1")
    check(#W.casts == before + 1 and W.casts[#W.casts] == "spell:" .. tostring(entry(f, 1).attrs.spell) and not unit.menu:IsShown(),
        "and its first key picks its first icon, which casts and shuts it: " .. tostring(W.casts[#W.casts]))
    press("SHIFT-F")
    check(unit.menu:IsShown() and GetBindingAction("SHIFT-1", true) == "CLICK FallensFlyoutsEntry" .. f .. "_1:Key",
        "opened by a key with a modifier and held: the picks are under that modifier too, as on any button")
    release("SHIFT-F")
    if unit.menu:IsShown() then tap("5") end
    check(not unit.menu:IsShown(), "shut again")
    -- a second one of its ability dropped elsewhere, the first still on its button: the flyout stays
    local lead = select(2, GetActionInfo(5))
    C_Spell.PickupSpell(lead)
    DropOn(six)
    flushAll()
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    check(r.attrs["host-ActionButton5"] == f and r.attrs["host-ActionButton6"] == nil and opener("5") == f,
        "a second one of its ability set down elsewhere leaves the flyout on the button that still has the first")
    -- the fight over: laid there as on any button
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 4 do flushAll() end
    local after, afterUnit = F10.At("ActionButton5")
    check(after == flyout and afterUnit ~= nil and F10.Wrapped("ActionButton5") and opener("5") == afterUnit.index and not opens("1"),
        "the fight over: it is laid on the new button as on any, and that button's own click opens it")
    mouse(five)
    check(afterUnit ~= nil and afterUnit.menu:IsShown(), "a click on the button opens it")
    mouse(five)

    -- dropped on the button of another flyout, in a fight: that one waits for the fight's end
    W.placed[6] = nil
    fire("ACTIONBAR_SLOT_CHANGED", 6)
    stack("ActionButton2", 601)
    for _ = 1, 4 do flushAll() end
    local other, otherUnit = F10.At("ActionButton2")
    flyout, unit = F10.At("ActionButton5")
    f = unit.index
    local g = otherUnit.index
    check(other ~= nil and other ~= flyout and opener("2") == g and opener("5") == f, "two flyouts, each on its button")
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    PickupAction(5)
    flushAll()
    DropOn(two)
    flushAll()
    check(r.attrs["host-ActionButton2"] == f and r.attrs["hostof" .. f] == "ActionButton2" and opener("2") == f and opener("Q") == f
        and not opens("5"), "dropped on another flyout's button in a fight: the button is the dropped one's now, keys and all")
    check(r.attrs["hostof" .. g] == nil and r.attrs["okeys" .. g] == 0 and not otherUnit.opener.shown and r.attrs.adrift == true,
        "the flyout that button had waits, with no key and no grip, for its ability to be set down")
    -- While a flyout has no button, F.At is still asked at every cursor change and must answer.
    local okAt, found = pcall(F10.At, "ActionButton9")
    check(okAt and found == nil, "asked for a button's flyout while one flyout has no button: answered, not broken: " .. tostring(found))
    check(pcall(function()
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_HIDEGRID")
        fire("ACTIONBAR_SHOWGRID")
    end), "and the cursor's events pass with no error")
    -- what the swap left on the cursor is set down by a click, the only way the game leaves: a click on a
    -- button that is not taking it changes nothing, and the click that sets it down hangs its flyout there
    local held = W.cursor and W.cursor[4]
    W.cursor = nil
    mouse(W.frames.ActionButton3)
    check(r.attrs["host-ActionButton3"] == nil and r.attrs["hostof" .. g] == nil, "a click that only casts another button leaves it waiting")
    W.cursor = { "spell", 7, "spell", held, held }
    mouse(five)
    flushAll()
    check(W.cursor == nil and select(2, GetActionInfo(5)) == held, "the click set its ability down on the button")
    check(r.attrs["hostof" .. g] == "ActionButton5" and r.attrs["host-ActionButton5"] == g and opener("5") == g
        and otherUnit.opener.shown and otherUnit.opener.parent == five and other.host == "ActionButton5",
        "set down by a click in the fight, its flyout hangs on that button at once, keys and all")
    mouse(five)
    check(otherUnit.menu:IsShown(), "and a click there opens it, in the fight")
    mouse(five)
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    local onTwo, onFive = F10.At("ActionButton2"), F10.At("ActionButton5")
    check(onTwo == flyout and onFive == other and opens("2") and opens("5") and opener("2") ~= opener("5")
        and r.attrs.adrift == nil, "the fight over: each flyout is on the button its ability is on")
    W.guard = nil
    -- the bars as they were
    local all = F10.List()
    offBars(all)
    W.placed[1], W.placed[2], W.placed[5], W.placed[6] = nil, nil, nil, nil
    W.base["5"], W.base["SHIFT-F"] = nil, nil
    F10.Apply()
    for _, slot in ipairs({ 1, 2, 5, 6 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    rebound()
    flushAll()
    check(not opens("1") and not opens("2") and not opens("5"), "none left behind for what follows")
end

print("an icon dragged in a fight: off its flyout at once, back in where it is let go")
do
    -- In a fight: a bar button dragged to another slot, an icon moved inside, an icon dragged out.
    login("Player-1-0000000U")
    local F11, Art11 = NS.Flyouts, NS.Art
    for id = 501, 504 do stack("ActionButton1", id) end
    local flyout, unit = F11.At("ActionButton1")
    local f = unit.index
    local r = root()
    local function ids()
        local out = {}
        for i, held in ipairs(flyout.entries) do out[i] = tostring(held.id) end
        return table.concat(out, " ")
    end
    local function stands(frame) return table.concat({ tostring(frame.point[1]), tostring(frame.point[4]), tostring(frame.point[5]) }, ",") end
    local function long() return math.max(unit.menu.w, unit.menu.h) end
    -- the icon a key picks while the flyout is open, or "" for a key that picks none
    local function ours(key)
        local action = GetBindingAction(key, true)
        return action:match("^CLICK (FallensFlyoutsEntry[%d_]+):") or ""
    end
    check(ids() == "101 501 502 503 504" and r.attrs["at" .. f .. "_2"] == "FallensFlyoutsEntry" .. f .. "_2"
        and entry(f, 2).attrs.ffspot == 2 and entry(f, 2).wraps ~= nil and entry(f, 2).wraps.OnDragStart ~= nil
        and entry(f, 2).wraps.OnReceiveDrag ~= nil, "each icon's spot is told to the secure code, which is run at an icon's drag and at a drop on one")
    -- A second layout of the same strip leaves its twelve offsets alone. Turning it renews them, and a
    -- button left with a cast after a move must lose it even though its place is empty now.
    do
        local set, writes = r.SetAttribute, 0
        local at = f .. "_12"
        local spare = entry(f, 12)
        spare:SetAttribute("type", "spell")
        spare:SetAttribute("spell", 909)
        spare:SetAttribute("ffmark", "spell:909")
        r.SetAttribute = function(self, key, value)
            if key == "sx" .. at or key == "sy" .. at then writes = writes + 1 end
            return set(self, key, value)
        end
        F11.Apply()
        local same = writes == 0 and not spare.attrs.type and not spare.attrs.spell and not spare.attrs.ffmark
        local was = unit.way
        F11.SetShape(flyout, was == "RIGHT" and "UP" or "RIGHT")
        local turned = writes == 2 and r.attrs["sx" .. at] == spare.point[4] and r.attrs["sy" .. at] == spare.point[5]
        F11.SetShape(flyout, nil)
        r.SetAttribute = set
        check(same and turned and unit.way == was and r.attrs["sx" .. at] == spare.point[4]
            and r.attrs["sy" .. at] == spare.point[5], "a spare button loses its old cast and follows each turn")
    end
    -- an icon with a key of its own, which it keeps wherever it goes
    flyout.entries[3].key = "G"
    F11.Apply()
    flushAll()
    W.cvars = W.cvars or {}
    local second, third, fourth, fifth = entry(f, 2), entry(f, 3), entry(f, 4), entry(f, 5)
    local spots = {}
    for i = 1, 5 do spots[i] = stands(entry(f, i)) end
    local full = long()
    tap("1")
    check(unit.menu:IsShown() and ours("G") == third.name and ours("3") == "", "the flyout is open; the icon with its own key is picked by it alone")
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    local warned, caught = #W.errors, #W.caught
    -- dragged out: off the flyout at once
    DragOff(second)
    flushAll()
    check(W.cursor ~= nil and W.cursor[1] == "spell" and W.cursor[4] == 501 and #W.errors == warned,
        "in a fight an icon's drag puts its ability on the cursor, with no word of refusal")
    check(ids() == "101 502 503 504" and not second:IsShown() and r.attrs["count" .. f] == 4
        and r.attrs["holds" .. f] == ";spell:101;spell:502;spell:503;spell:504;",
        "and takes it off its flyout at once, in what is saved and in what the secure code knows: " .. ids())
    check(stands(third) == spots[2] and stands(fourth) == spots[3] and stands(fifth) == spots[4] and long() == full - Art11.ICON - Art11.NEXT,
        "on the screen the icons after it move up a spot, and the strip is one icon shorter")
    check(unit.menu:IsShown(), "the flyout stays open")
    -- as out of a fight: an icon with a key of its own is picked by that key alone, the others by their spot's
    check(ours("G") == third.name and ours("2") == "" and ours("3") == fourth.name and ours("4") == fifth.name and ours("5") == "",
        "the keys follow: the icon with its own key keeps it, the others take the keys of the spots they stand on now, "
        .. "and the emptied spot's key is free again: " .. table.concat({ ours("G"), ours("2"), ours("3"), ours("4"), ours("5") }, " "))
    check(third.key.text == "G" and fourth.key.text == "3" and fifth.key.text == "4", "and each icon shows its key: "
        .. table.concat({ tostring(third.key.text), tostring(fourth.key.text), tostring(fifth.key.text) }, " "))
    -- let go over an icon of the flyout: back in, on that icon's spot
    DropOn(fourth)
    flushAll()
    check(W.cursor == nil and ids() == "101 502 501 503 504" and second:IsShown() and r.attrs["count" .. f] == 5,
        "let go over an icon of its flyout, it goes back in on that icon's spot, and those after move down: " .. ids())
    check(stands(second) == spots[3] and stands(fourth) == spots[4] and stands(fifth) == spots[5] and long() == full,
        "on the screen too, and the strip is as long as before")
    check(unit.entries[3] == second and second.entryIndex == 3 and unit.entries[4] == fourth, "the addon reads each icon with what it casts")
    local before = #W.casts
    tap("3")
    check(#W.casts == before + 1 and W.casts[#W.casts] == "spell:501", "the third spot's key casts it there: " .. tostring(W.casts[#W.casts]))
    tap("1")
    tap("5")
    check(W.casts[#W.casts] == "spell:504", "and the fifth spot's key the last icon again: " .. tostring(W.casts[#W.casts]))
    -- dragged out and let go over a bar button: the game puts it there; the flyout is without it
    tap("1")
    DragOff(fifth)
    W.placed = W.placed or {}
    DropOn(W.frames.ActionButton7)
    flushAll()
    check(ids() == "101 502 501 503" and GetActionInfo(7) == "spell" and select(2, GetActionInfo(7)) == 504 and not fifth:IsShown(),
        "let go over a bar button, the game puts the ability there and the flyout is without it: " .. ids())
    -- dragged out and dropped on the flyout's arrow, where the plus stands: in again by the button, as anything
    -- let go on the plus out of a fight, with its own key
    DragOff(third)
    flushAll()
    check(ids() == "101 501 503" and ours("G") == "", "an icon with a key of its own taken off: its key goes with it")
    DropOn(unit.opener)
    flushAll()
    check(ids() == "502 101 501 503" and flyout.entries[1].key == "G" and third:IsShown() and W.cursor == nil,
        "dropped on the flyout's arrow it is in again, by the button as out of a fight, with its own key: " .. ids())
    check(stands(third) == spots[1] and unit.entries[1] == third and third.entryIndex == 1,
        "its icon stands on the first spot, and the addon reads it there")
    if not unit.menu:IsShown() then tap("1") end
    before = #W.casts
    tap("G")
    check(#W.casts == before + 1 and W.casts[#W.casts] == "spell:502", "and that key picks it: " .. tostring(W.casts[#W.casts]))
    -- dragged out and let go of on nothing
    tap("1")
    DragOff(fourth)
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    check(ids() == "502 101 501" and r.attrs["count" .. f] == 3, "let go of on nothing, it stays off: " .. ids())
    DropOn(entry(f, 1))
    check(ids() == "502 101 501", "a drop on an icon with nothing lifted and nothing carried changes nothing")
    -- with the bars locked, only with the game's key for picking an ability up
    r.attrs.barslocked = true
    W.modified = W.modified or {}
    DragOff(entry(f, 1))
    check(W.cursor == nil and ids() == "502 101 501", "bars locked and no pickup key held: the icon is not lifted")
    r.attrs.barslocked = nil
    check(#W.caught == caught, "none of it raised an error")
    -- the fight over: laid afresh, each icon by its name again
    if unit.menu:IsShown() then tap("1") end
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 4 do flushAll() end
    local after, afterUnit = F11.At("ActionButton1")
    local names, order = true, {}
    for i = 1, 3 do
        local frame = afterUnit.entries[i]
        names = names and frame == entry(afterUnit.index, i) and frame.entryIndex == i and stands(frame) == spots[i]
        order[i] = tostring(frame.attrs.spell)
    end
    check(after == flyout and names and table.concat(order, " ") == "502 101 501" and not entry(afterUnit.index, 4):IsShown(),
        "the fight over: laid afresh as saved, each icon in its made place again: " .. table.concat(order, " "))
    tap("1")
    before = #W.casts
    tap("G")
    check(W.casts[#W.casts] == "spell:502" and #W.casts == before + 1, "the keys are as ever, an icon's own too")
    if unit.menu:IsShown() then tap("1") end
    check(r.attrs["still" .. afterUnit.index] == nil, "a flyout made by hand is not held still")
    -- a flyout left with only its button's own ability is no flyout any more, as out of a fight
    stack("ActionButton2", 601)
    local small, smallUnit = F11.At("ActionButton2")
    local g = smallUnit and smallUnit.index
    check(small ~= nil and #small.entries == 2 and opens("Q"), "a flyout of two: its button's own ability and one more")
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    tap("Q")
    check(smallUnit.menu:IsShown(), "it is open")
    DragOff(entry(g, 2))
    flushAll()
    check(W.cursor ~= nil and W.cursor[4] == 601 and not smallUnit.menu:IsShown() and not smallUnit.opener:IsShown()
        and r.attrs["hostof" .. g] == nil and r.attrs["host-ActionButton2"] == nil and not opens("Q"),
        "its other icon dragged out in a fight: shut, its arrow gone, its button's keys the button's own again")
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    before = #W.casts
    mouse(W.frames.ActionButton2)
    check(W.casts[#W.casts] == "bar:ActionButton2" and #W.casts == before + 1, "a click on the button casts its ability")
    check(#W.caught == caught, "and nothing raised an error")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 4 do flushAll() end
    check(F11.At("ActionButton2") == nil and not opens("Q") and #F11.List() == 1, "the fight over, the flyout left with one is removed")
    W.guard = nil
    local all = F11.List()
    offBars(all)
    W.placed[7] = nil
    F11.Apply()
    fire("ACTIONBAR_SLOT_CHANGED", 7)
    flushAll()
    check(not opens("1"), "none left behind for what follows")
end

print("an ability added to a flyout in a fight")
do
    -- Adding to a flyout in a fight.
    login("Player-1-0000000W")
    local F12, Art12 = NS.Flyouts, NS.Art
    W.macros = { Mend = { 135, "/cast Mend" } }
    fire("UPDATE_MACROS")
    stack("ActionButton1", 501)
    stack("ActionButton1", 502)
    flushAll()
    local flyout, unit = F12.At("ActionButton1")
    local f, r = unit.index, root()
    local grip = unit.opener
    local function ids()
        local out = {}
        for i, held in ipairs(flyout.entries) do out[i] = tostring(held.id) end
        return table.concat(out, " ")
    end
    local function long() return math.max(unit.menu.w, unit.menu.h) end
    local function carry(id)
        C_Spell.PickupSpell(id)
        fire("CURSOR_CHANGED")
    end
    local function empty()
        W.cursor = nil
        fire("CURSOR_CHANGED")
    end
    check(ids() == "101 501 502" and r.attrs["room" .. f] == F12.MAX - 3
        and r.attrs["holds" .. f] == ";spell:101;spell:501;spell:502;" and grip.wraps ~= nil and grip.wraps.OnReceiveDrag ~= nil,
        "before a fight the secure code is told what the flyout holds and how many more it takes, and is run at a drop on its arrow")
    check(r.attrs["xkey" .. f .. "_4"] == "4" and r.attrs["xkey" .. f .. "_5"] == "5" and r.attrs["xpad" .. f .. "_4"] ~= nil,
        "and the key and pad button each place gets: " .. tostring(r.attrs["xkey" .. f .. "_4"]))
    -- out of a fight the plus takes the drop itself, and the arrow none
    carry(503)
    local tab = NS.Drop.Tab("ActionButton1")
    check(tab ~= nil and tab:IsShown() and tab.mouse == true, "out of a fight the plus takes the drop itself")
    DropOn(grip)
    check(ids() == "101 501 502" and W.cursor ~= nil, "a drop on the arrow out of a fight adds nothing")
    empty()
    local wide = long()
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    carry(503)
    tab = NS.Drop.Tab("ActionButton1")
    -- In a fight the plus stands where it does out of one; the arrow takes a drop that far out.
    local _, plusUnit = NS.Flyouts.At("ActionButton1")
    local plusSide = NS.Art.SIDES[plusUnit.side]
    check(tab:IsShown() and tab.mouse == false and tab.point[2] == W.frames.ActionButton1
        and tab.point[4] == plusSide.x * NS.Drop.BADGE_PAST and tab.point[5] == plusSide.y * NS.Drop.BADGE_PAST
        and grip.hit ~= nil and grip.hit[3] == -NS.Flyouts.GRIP_REACH and NS.Flyouts.GripReach() >= NS.Drop.BADGE_PAST + 4,
        "in a fight the plus stands where it does out of one, past the arrow's tip, inside where the arrow takes a "
        .. "drop, and lets the drop through to it")
    local other = NS.Drop.Tab("ActionButton2")
    check(other == nil or not other:IsShown(), "and on no button without a flyout")
    local warned, caught = #W.errors, #W.caught
    DropOn(grip)
    flushAll()
    local fourth = entry(f, 4)
    -- By the button, the others a place further out, as a drop on the plus puts it out of a fight.
    check(W.cursor == nil and ids() == "503 101 501 502",
        "dropped on the arrow in a fight: it is in the flyout, by the button as out of a fight, and off the cursor: " .. ids())
    check(fourth:IsShown() and fourth.attrs.type == "spell" and fourth.attrs.spell == 503 and fourth.attrs.ffspot == 1
        and fourth.icon.texture == F12.Icon({ kind = "spell", id = 503 }) and fourth.entry == flyout.entries[1]
        and unit.entries[1] == fourth and entry(f, 1).attrs.ffspot == 2 and entry(f, 3).attrs.ffspot == 4,
        "its icon stands on the first spot, with its picture, and casts it; the others stand a spot further out")
    check(long() == wide + Art12.ICON + Art12.NEXT, "the strip is one icon longer")
    check(fourth.key.text == "1" and entry(f, 3).key.text == "4" and r.attrs["count" .. f] == 4
        and r.attrs["room" .. f] == F12.MAX - 4, "each icon shows the key of the spot it stands on now")
    check(not tab:IsShown(), "the plus is gone with the cursor's load")
    check(#W.errors == warned and #W.caught == caught, "with no word of refusal and no error")
    tap("1")
    local before = #W.casts
    tap("1")
    check(#W.casts == before + 1 and W.casts[#W.casts] == "spell:503", "the first spot's key casts it: " .. tostring(W.casts[#W.casts]))
    tap("1")
    tap("4")
    check(W.casts[#W.casts] == "spell:502", "and the fourth spot's key the one moved out to it: " .. tostring(W.casts[#W.casts]))
    -- the same again is refused
    carry(503)
    DropOn(grip)
    check(ids() == "503 101 501 502" and W.cursor ~= nil and W.errors[#W.errors] == "That is in the flyout already.",
        "one the flyout holds already is refused in red and stays on the cursor")
    -- with the flyout open
    carry(504)
    tap("1")
    check(unit.menu:IsShown(), "the flyout is open")
    DropOn(grip)
    flushAll()
    check(W.cursor == nil and ids() == "504 503 101 501 502" and entry(f, 5):IsShown() and entry(f, 5).attrs.spell == 504
        and entry(f, 5).attrs.ffspot == 1, "dropped on the arrow of the open flyout: added by the button: " .. ids())
    check(unit.menu:IsShown(), "the flyout stays open")
    before = #W.casts
    tap("1")
    check(W.casts[#W.casts] == "spell:504" and #W.casts == before + 1, "and its key casts it at once")
    -- an item from the bags, a macro from the macro window
    W.cursor = { "item", 4540, "link" }
    fire("CURSOR_CHANGED")
    DropOn(grip)
    flushAll()
    check(W.cursor == nil and entry(f, 6).attrs.type == "item" and entry(f, 6).attrs.item == "item:4540"
        and flyout.entries[1].kind == "item" and flyout.entries[1].id == 4540, "an item is added the same way")
    PickupMacro("Mend")
    DropOn(grip)
    flushAll()
    check(W.cursor == nil and entry(f, 7).attrs.type == "macro" and flyout.entries[1] ~= nil and flyout.entries[1].kind == "macro"
        and flyout.entries[1].id == "Mend", "and a macro, known by its name once it is in")
    PickupMacro("Mend")
    DropOn(grip)
    check(#flyout.entries == 7 and W.errors[#W.errors] == "That is in the flyout already.", "a macro it holds already is refused")
    empty()
    -- An icon lifted and let go of on nothing is off the flyout, and the next drop is no move: a spell from
    -- elsewhere dropped on an icon takes that icon's place, as on a bar slot, and hands back what was there.
    tap("1")
    DragOff(entry(f, 2))
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    carry(505)
    DropOn(entry(f, 3))
    flushAll()
    check(ids() == "Mend 4540 504 503 101 505" and W.cursor ~= nil and W.cursor[4] == 502,
        "an icon lifted and let go of on nothing is off the flyout; then a spell dropped on an icon takes that icon's "
        .. "place, and what was there is on the cursor: " .. ids())
    DropOn(grip)
    flushAll()
    check(ids() == "502 Mend 4540 504 503 101 505" and W.cursor == nil,
        "what came off is added again by a drop on the arrow: " .. ids())
    -- an added icon moves like any other: dragged onto another icon of its flyout, it takes that one's spot
    DragOff(entry(f, 4))
    DropOn(entry(f, 2))
    flushAll()
    check(ids() == "503 502 Mend 4540 504 101 505" and W.cursor == nil, "an added icon is moved in the fight like any other: " .. ids())
    -- to the twelfth, and no further
    for id = 506, 510 do
        carry(id)
        DropOn(grip)
        flushAll()
    end
    check(#flyout.entries == F12.MAX and r.attrs["room" .. f] == 0 and entry(f, 12):IsShown(), "filled to twelve in the fight")
    carry(511)
    check(not NS.Drop.Tab("ActionButton1"):IsShown(), "a full flyout shows no plus")
    DropOn(grip)
    check(#flyout.entries == F12.MAX and W.cursor ~= nil and W.errors[#W.errors] == "That flyout is full.",
        "one more is refused: the flyout is full")
    empty()
    if not unit.menu:IsShown() then tap("1") end
    before = #W.casts
    tap("=")
    check(#W.casts == before + 1 and W.casts[#W.casts] == "spell:505", "the twelfth spot has its key too: " .. tostring(W.casts[#W.casts]))
    check(#W.caught == caught, "none of it raised an error")
    -- the fight over: laid afresh, all of it saved
    if unit.menu:IsShown() then tap("1") end
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 4 do flushAll() end
    local after, afterUnit = F12.At("ActionButton1")
    check(after == flyout and ids() == "510 509 508 507 506 503 502 Mend 4540 504 101 505",
        "the fight over: the flyout holds all that was added, in its order: " .. ids())
    local laid = true
    for i = 1, F12.MAX do
        local frame = afterUnit.entries[i]
        laid = laid and frame == entry(afterUnit.index, i) and frame:IsShown() and frame.entry == after.entries[i]
    end
    check(laid and r.attrs["room" .. afterUnit.index] == 0, "laid afresh, each icon in its made place")
    tap("1")
    before = #W.casts
    tap("2")
    check(W.casts[#W.casts] == "spell:509" and #W.casts == before + 1, "and the keys go by the spots as ever")
    carry(511)
    check(NS.Drop.Tab("ActionButton2") ~= nil and NS.Drop.Tab("ActionButton2"):IsShown() and NS.Drop.Tab("ActionButton2").mouse == true,
        "out of the fight the plus is on every button again and takes the drop itself")
    empty()
    W.guard = nil
    W.macros = nil
    fire("UPDATE_MACROS")
    local all = F12.List()
    offBars(all)
    F12.Apply()
    flushAll()
    check(not opens("1"), "none left behind for what follows")
end

print("the keys of each flyout, on the settings page: a banner for each, as in the game's key menu")
do
    -- Per-flyout keys on the settings page, as banners like the game's Keybindings window.
    login("Player-1-0000000K")
    stack("ActionButton1", 501)
    stack("ActionButton1", 502)
    stack("ActionButton2", 601)
    for _ = 1, 3 do flushAll() end
    NS.ProfileUI.Build()
    NS.KeysUI.Build()
    NS.ProfileUI.Refresh()
    local keysPage = NS.KeysUI.panel
    local w, K, F14, Arrange = keysPage.arrange, NS.Keys, NS.Flyouts, NS.Arrange
    local flyout, second = F14.At("ActionButton1"), F14.At("ActionButton2")
    local function banners()
        local n = 0
        for _, banner in ipairs(w.banners) do
            if banner:IsShown() then n = n + 1 end
        end
        return n
    end
    local function rows(banner)
        local n = 0
        for _, row in pairs(banner.rows) do
            if row:IsShown() then n = n + 1 end
        end
        return n
    end
    local one, two = w.banners[1], w.banners[2]
    -- what a banner or a row stands under: its first anchor (its second holds it to the page's right edge)
    local function under(frame) return frame.points[1][2] end
    check(banners() == 2 and one.flyout == flyout and two.flyout == second, "the page has a banner for each flyout on the bars")
    check(one.left.atlas == "Options_ListExpand_Left" and one.middle.atlas == "_Options_ListExpand_Middle"
        and one.right.atlas == "Options_ListExpand_Right" and one.h == 30,
        "a banner wears the art of the game's own key menu sections, at their height, shut to begin with")
    check(one.icon.texture == F14.Icon(flyout.main) and one.text.text == F14.Name(flyout.main)
        and two.icon.texture == F14.Icon(second.main), "each banner shows its flyout's picture and name")
    check(rows(one) == 0 and rows(two) == 0 and under(two) == one and w.keysFoot.point[2] == two,
        "shut, a banner shows no rows: the next stands right under it, and what follows the list under the last")
    -- a flyout given a picture and a name of its own shows those
    flyout.icon, flyout.name = 4242, "Heals"
    Arrange.Refresh()
    check(one.icon.texture == 4242 and one.text.text == "Heals", "a flyout with a picture and a name of its own shows those")
    flyout.icon, flyout.name = nil, nil
    -- a press on a banner opens it: a row for each icon, with its key on the game's own key button
    one.scripts.OnClick(one)
    local function row(i) return one.rows[i] end
    local function text(i) return row(i).key.text end
    local function press(i, button) row(i).key.scripts.OnClick(row(i).key, button or "LeftButton") end
    check(Arrange.KeysOpen(flyout) and one.right.atlas == "Options_ListExpand_Right_Expanded" and rows(one) == 3,
        "a press on a banner opens it, with the game's own opened look: a row for each of the flyout's icons")
    check(row(2).icon.texture == F14.Icon(flyout.entries[2]) and row(2).label.text == F14.Name(flyout.entries[2])
        and row(2).key.template == "KeyBindingFrameBindingButtonTemplate" and row(2).h == 25 and row(2).key.w == 160
        and text(1) == "1" and text(2) == "2" and text(3) == "3",
        "a row shows the icon's picture and name and its key, on the game's own key button at the game's sizes")
    check(under(row(1)) == one and under(row(2)) == row(1) and under(two) == row(3) and w.keysFoot.point[2] == two,
        "the rows stand under their banner, and the next banner under the last of them")
    W.focus = nil
    local caught = #W.caught
    press(2)
    local box = W.focus
    check(box ~= nil and K.Waiting() ~= nil and K.Waiting().flyout == flyout and K.Waiting().i == 2 and text(2) == "Press a key"
        and row(2).key.waiting == true, "a click on a key waits for the next key pressed: a typing box holds the keyboard, and the key says so")
    check(w.keysNote.text == NS.Arrange.TEXT.keysNote and under(one) == w.split and w.keysWait.h == 14
        and w.keysWait.text == "Press a key for " .. F14.Name(flyout.entries[2]) .. ". Escape leaves it as it is.",
        "the words over the list stay as they are while it waits; the line under them says what key is waited for, "
        .. "on a line as high as it always is, so nothing on the page moves: " .. tostring(w.keysWait.text))
    box.scripts.OnKeyDown(box, "LSHIFT")
    check(K.Waiting() ~= nil and flyout.entries[2].key == nil, "a modifier alone sets nothing, and the wait goes on")
    W.shiftKey = true
    box.scripts.OnKeyDown(box, "R")
    W.shiftKey = nil
    check(w.keysWait.text == "" and w.keysWait.h == 14 and under(one) == w.split,
        "the key set, that line is empty again and keeps its height")
    check(flyout.entries[2].key == "SHIFT-R" and K.Waiting() == nil and W.focus ~= box and text(2) == "s-R"
        and row(2).key.waiting == false,
        "the key pressed, with its modifier, is that icon's own in this flyout; the page shows it and the keyboard is let go: "
        .. tostring(text(2)))
    check(row(2).key.tip:find("own key in this flyout", 1, true) ~= nil and row(1).key.tip:find("the same in every flyout", 1, true) ~= nil,
        "a key's tip says whether it is the icon's own or its spot's")
    check(W.base["SHIFT-R"] == nil and GetBindingAction("SHIFT-R", false) == "", "the game's own bindings stay as they were")
    tap("1")
    local before = #W.casts
    tap("SHIFT-R")
    check(#W.casts == before + 1 and W.casts[#W.casts] == "spell:501", "with the flyout open that key picks the icon: "
        .. tostring(W.casts[#W.casts]))
    press(2, "RightButton")
    check(flyout.entries[2].key == nil and text(2) == "2", "a right-click on the key gives the icon its spot's key back")
    press(3)
    box = W.focus
    box.scripts.OnEscapePressed(box)
    check(K.Waiting() == nil and flyout.entries[3].key == nil and text(3) == "3", "Escape leaves the key as it was")
    press(3)
    press(3)
    check(K.Waiting() == nil and text(3) == "3", "a second click on the waiting key stops the wait")
    -- A mouse button other than left or right on the waiting key becomes the key.
    do
        local keyButton = row(3).key
        press(3)
        keyButton.scripts.OnMouseDown(keyButton, "LeftButton")
        check(K.Waiting() ~= nil and flyout.entries[3].key == nil, "the left button pressed on the waiting key sets nothing")
        keyButton.scripts.OnMouseDown(keyButton, "Button4")
        check(flyout.entries[3].key == "BUTTON4" and K.Waiting() == nil,
            "mouse button 4 pressed on the waiting key is the icon's key, and the wait is over: "
                .. tostring(flyout.entries[3].key))
        tap("1")
        local had = #W.casts
        tap("BUTTON4")
        check(#W.casts == had + 1 and W.casts[#W.casts] == "spell:502", "with the flyout open that button picks the icon: "
            .. tostring(W.casts[#W.casts]))
        press(3)
        W.shiftKey = true
        keyButton.scripts.OnMouseDown(keyButton, "MiddleButton")
        W.shiftKey = nil
        check(flyout.entries[3].key == "SHIFT-BUTTON3", "the middle button with a modifier held: that button with the modifier")
        keyButton.scripts.OnMouseDown(keyButton, "Button5")
        check(flyout.entries[3].key == "SHIFT-BUTTON3", "with no key waiting a mouse button pressed on it sets nothing")
        press(3, "RightButton")
        check(flyout.entries[3].key == nil and text(3) == "3", "and a right-click gives the icon its spot's key back")
    end
    -- The wheel over the waiting key is the key; the key hears the wheel only while it waits.
    do
        local keyButton = row(3).key
        check(keyButton.scripts.OnMouseWheel == nil, "a key that does not wait leaves the wheel to the page")
        press(3)
        check(type(keyButton.scripts.OnMouseWheel) == "function", "the waiting key hears the wheel")
        keyButton.scripts.OnMouseWheel(keyButton, 1)
        check(flyout.entries[3].key == "MOUSEWHEELUP" and K.Waiting() == nil and keyButton.scripts.OnMouseWheel == nil,
            "the wheel turned up over it is the icon's key; the wait is over and the wheel is the page's again: "
                .. tostring(flyout.entries[3].key))
        tap("1")
        local had = #W.casts
        tap("MOUSEWHEELUP")
        check(#W.casts == had + 1 and W.casts[#W.casts] == "spell:502", "with the flyout open the wheel picks the icon: "
            .. tostring(W.casts[#W.casts]))
        press(3)
        W.shiftKey = true
        keyButton.scripts.OnMouseWheel(keyButton, -1)
        W.shiftKey = nil
        check(flyout.entries[3].key == "SHIFT-MOUSEWHEELDOWN", "turned down with a modifier held: that, with the modifier")
        press(3)
        box = W.focus
        box.scripts.OnEscapePressed(box)
        check(K.Waiting() == nil and keyButton.scripts.OnMouseWheel == nil and flyout.entries[3].key == "SHIFT-MOUSEWHEELDOWN",
            "Escape ends the wait: the key is as it was, and the wheel is the page's again")
        press(3, "RightButton")
        check(flyout.entries[3].key == nil and text(3) == "3", "a right-click gives the icon its spot's key back")
    end
    press(3)
    press(1)
    check(K.Waiting() ~= nil and K.Waiting().i == 1 and text(3) == "3" and text(1) == "Press a key",
        "a click on another key waits for that one instead")
    box = W.focus
    box.scripts.OnKeyDown(box, "F")
    check(flyout.entries[1].key == "F" and text(1) == "F", "and the key pressed is its key")
    press(1)
    box = W.focus
    box.scripts.OnKeyDown(box, "BACKSPACE")
    check(flyout.entries[1].key == nil and text(1) == "1", "Backspace while waiting gives the icon its spot's key back")
    -- a click anywhere else ends a wait, so that no key pressed later is taken for it
    press(3)
    row(3).key.over = true
    fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    check(K.Waiting() ~= nil, "a press of the mouse on the waiting key itself does not end the wait")
    row(3).key.over = nil
    fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    box = W.focus
    check(K.Waiting() == nil and box == nil and flyout.entries[3].key == nil and text(3) == "3",
        "a click anywhere else ends it: the keyboard is let go and nothing is set")
    -- the page put away, and a fight, end a wait; in a fight nothing is set
    press(3)
    keysPage.content.scripts.OnHide(keysPage.content)
    check(K.Waiting() == nil, "the page put away ends the wait")
    press(3)
    fire("PLAYER_REGEN_DISABLED")
    check(K.Waiting() == nil, "so does a fight")
    W.combat = true
    press(3)
    check(K.Waiting() == nil and W.errors[#W.errors] == "Flyouts change only out of a fight.", "in a fight a click on a key is refused in red")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    flushAll()
    -- the other banner opens by itself, with its own rows; a press shuts one again
    two.scripts.OnClick(two)
    check(rows(two) == 2 and rows(one) == 3 and two.rows[2].key.text == "2" and w.keysFoot.point[2] == two.rows[2],
        "the other flyout's banner opens beside it, with its own icons and keys")
    two.rows[2].key.scripts.OnClick(two.rows[2].key, "LeftButton")
    box = W.focus
    box.scripts.OnKeyDown(box, "T")
    check(second.entries[2].key == "T" and flyout.entries[2].key == nil, "a key set there is that flyout's icon's, and no other's")
    one.scripts.OnClick(one)
    check(not Arrange.KeysOpen(flyout) and rows(one) == 0 and one.right.atlas == "Options_ListExpand_Right" and under(two) == one,
        "a press on an open banner shuts it, and what is under it moves up")
    check(#W.caught == caught, "none of it raised an error")
    local all = F14.List()
    offBars(all)
    F14.Apply()
    flushAll()
    Arrange.Refresh()
    check(not opens("1") and banners() == 0 and w.keysFoot.point[2] == w.every and not w.split:IsShown()
        and w.keysNote.text == "No flyout is on the bars.",
        "none left behind for what follows, and with no flyout the page says so; every flyout's spots stay")
end

print("the plus stands on the side its button's flyout opens from")
do
    login("Player-1-0000000Z")
    stack("ActionButton1", 501)
    flushAll()
    local flyout = NS.Flyouts.At("ActionButton1")
    local function carry()
        C_Spell.PickupSpell(502)
        fire("CURSOR_CHANGED")
    end
    local function empty()
        W.cursor = nil
        fire("CURSOR_CHANGED")
    end
    carry()
    local mine, other = NS.Drop.Tab("ActionButton1"), NS.Drop.Tab("ActionButton2")
    check(mine ~= nil and other ~= nil and mine.way == "UP" and other.way == "UP" and mine.point[3] == "TOP",
        "on a bar at the foot of the screen the plus is over each button, where a flyout opens by itself")
    empty()
    NS.Flyouts.SetShape(flyout, "DOWN")
    flushAll()
    carry()
    check(mine.way == "DOWN" and mine.point[3] == "BOTTOM" and other.way == "UP" and other.point[3] == "TOP",
        "a flyout turned to open downward has its plus under its button, and the other buttons keep theirs over them")
    empty()
    NS.Flyouts.SetShape(flyout, "UP")
    flushAll()
    carry()
    check(mine.way == "UP" and mine.point[3] == "TOP", "turned to open upward again, its plus is over its button again")
    empty()
    local all = NS.Flyouts.List()
    offBars(all)
    NS.Flyouts.Apply()
    flushAll()
    check(not opens("1"), "none left behind for what follows")
end

print("an ability dropped on an icon takes its place, as on a bar slot")
do
    -- Dropping onto an icon replaces it, as on a bar slot.
    login("Player-1-0000000X")
    local F13 = NS.Flyouts
    stack("ActionButton1", 501)
    stack("ActionButton1", 502)
    flushAll()
    local flyout, unit = F13.At("ActionButton1")
    local f, r = unit.index, root()
    local function ids()
        local out = {}
        for i, held in ipairs(flyout.entries) do out[i] = tostring(held.id) end
        return table.concat(out, " ")
    end
    local function carry(id)
        C_Spell.PickupSpell(id)
        fire("CURSOR_CHANGED")
    end
    local function empty()
        W.cursor = nil
        fire("CURSOR_CHANGED")
    end
    local function carries(id) return W.cursor ~= nil and W.cursor[1] == "spell" and W.cursor[4] == id end
    -- a key set for one icon belongs to its place, as a key belongs to a bar slot
    flyout.entries[2].key = "G"
    F13.Apply()
    flushAll()
    tap("1")
    check(unit.menu:IsShown() and ids() == "101 501 502", "a flyout of three, open")
    local warned, caught = #W.errors, #W.caught
    carry(503)
    DropOn(entry(f, 2))
    flushAll()
    check(ids() == "101 503 502" and carries(501),
        "dropped on an icon: it takes the icon's place, and what the icon held is on the cursor: " .. ids())
    check(entry(f, 2).attrs.spell == 503 and entry(f, 2).icon.texture == F13.Icon({ kind = "spell", id = 503 })
        and r.attrs["count" .. f] == 3, "the icon casts it and shows its picture, and the flyout holds as many as before")
    check(flyout.entries[2].key == "G", "the key set for that icon stays with its place")
    check(unit.menu:IsShown(), "the flyout stays open")
    check(#W.errors == warned and #W.caught == caught, "with no word of refusal and no error")
    DropOn(entry(f, 3))
    flushAll()
    check(ids() == "101 503 501" and carries(502), "what came off, dropped on another icon: the same again: " .. ids())
    empty()
    carry(501)
    DropOn(entry(f, 2))
    check(ids() == "101 503 501" and carries(501) and W.errors[#W.errors] == "That is in the flyout already.",
        "one the flyout holds on another icon is refused in red and stays on the cursor")
    DropOn(entry(f, 3))
    check(W.cursor == nil and ids() == "101 503 501", "dropped on the icon that holds it: let go of, and nothing changes")
    -- set down by a click, as a bar slot takes one
    carry(504)
    local before = #W.casts
    mouse(entry(f, 3))
    flushAll()
    check(#W.casts == before and ids() == "101 503 504" and carries(501),
        "set down by a click on an icon: nothing is cast, it takes the place, and the old one is on the cursor: " .. ids())
    empty()
    flushAll()
    if not unit.menu:IsShown() then tap("1") end
    before = #W.casts
    mouse(entry(f, 3))
    check(#W.casts == before + 1 and W.casts[#W.casts] == "spell:504", "with nothing carried a click on the icon casts as ever")
    -- in a fight the same, by the secure code
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    tap("1")
    carry(505)
    DropOn(entry(f, 2))
    flushAll()
    check(ids() == "101 505 504" and carries(503), "in a fight the same: in its place, the old one on the cursor: " .. ids())
    check(entry(f, 2).attrs.spell == 505 and entry(f, 2).attrs.ffmark == "spell:505"
        and entry(f, 2).icon.texture == F13.Icon({ kind = "spell", id = 505 })
        and r.attrs["holds" .. f] == ";spell:101;spell:504;spell:505;" and r.attrs["count" .. f] == 3,
        "the icon casts it and shows it, and the secure code knows what the flyout holds now: " .. tostring(r.attrs["holds" .. f]))
    check(flyout.entries[2].key == "G" and unit.menu:IsShown(), "its place keeps its key, and the flyout stays open")
    before = #W.casts
    tap("G")
    check(#W.casts == before + 1 and W.casts[#W.casts] == "spell:505", "that key casts the new one: " .. tostring(W.casts[#W.casts]))
    DropOn(unit.opener)
    flushAll()
    check(ids() == "503 101 505 504" and W.cursor == nil,
        "what came off, dropped on the flyout's arrow, is added again, by the button: " .. ids())
    carry(504)
    DropOn(entry(f, 2))
    check(ids() == "503 101 505 504" and carries(504) and W.errors[#W.errors] == "That is in the flyout already.",
        "in a fight too, one the flyout holds already is refused and stays on the cursor")
    empty()
    if not unit.menu:IsShown() then tap("1") end
    DragOff(entry(f, 4))
    DropOn(entry(f, 2))
    flushAll()
    check(ids() == "101 503 505 504" and W.cursor == nil, "an icon of the flyout dragged onto another is still moved, not swapped: " .. ids())
    check(#W.caught == caught, "none of it raised an error")
    if unit.menu:IsShown() then tap("1") end
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 4 do flushAll() end
    local after, afterUnit = F13.At("ActionButton1")
    local order = {}
    for i = 1, 4 do order[i] = tostring(afterUnit.entries[i].attrs.spell) end
    check(after == flyout and table.concat(order, " ") == "101 503 505 504" and r.attrs["holds" .. afterUnit.index] == ";spell:101;spell:503;spell:505;spell:504;",
        "the fight over: laid afresh as saved: " .. table.concat(order, " "))
    W.guard = nil
    local all = F13.List()
    offBars(all)
    F13.Apply()
    flushAll()
    check(not opens("1"), "none left behind for what follows")
end

print("bars that send their keys through a helper child")
barWorld = function() return "helper" end
login("Player-1-0000000H")
stack("SideBarButton15", 501)
check(opener("F3") ~= nil, "the key is found through the helper child and opens the flyout")
tap("F3"); tap("2")
check(W.casts[#W.casts] == "spell:501" and not opens("2"), "and a pick casts and shuts it")

print("bars of their own buttons, upright at the screen's right edge")
barWorld = function() return "own" end
login("Player-1-0000000I")
stack("OwnBarButton3", 501)
check(opener("3") ~= nil and way("3") == "LEFT", "the key is found, and the flyout grows left, away from the edge")
barWorld = function() return "game" end

print("a frame with a GetName of its own does not break the search for bar buttons")
do
    -- A spellbook entry's GetName can error with no spell; every frame is asked its name.
    local odd = CreateFrame("Frame", nil, UIParent)
    odd.GetName = function() error("a spellbook entry with no spell") end
    local also = CreateFrame("CheckButton", nil, UIParent)
    also.GetName = function() error("a check button with a GetName of its own") end
    local ok, found = pcall(NS.Bars.All, true)
    check(ok and type(found) == "table" and #found > 0, "every frame is asked by the frame calls themselves: " .. tostring(found))
end

print("in gamepad mode a flyout opens around its button, as the pad's buttons lie")
do
    login("Player-1-0000000M")
    local F2, Art2 = NS.Flyouts, NS.Art
    local padBar = W.frames.GamepadMainActionBarFrame or CreateFrame("Frame", "GamepadMainActionBarFrame", UIParent)
    local NAME = "GamepadMainActionBarFrameTestActionButton7"
    actionButton(NAME, 27, padBar).id = 27
    W.placed = W.placed or {}
    W.placed[27] = 811
    fire("ACTIONBAR_SLOT_CHANGED", 27)
    flushAll()
    for id = 812, 815 do stack(NAME, id) end
    local flyout, unit = F2.At(NAME)
    local function at(i)
        local p = entry(unit.index, i).point
        return p[1] == "CENTER" and p[2] == unit.menu and math.floor(p[4] + 0.5) .. "," .. math.floor(p[5] + 0.5) or "not centered"
    end
    local function pads()
        local out = {}
        for i, pick in ipairs(F2.Picks(flyout)) do out[i] = pick.pad end
        return table.concat(out, " ")
    end
    local r = Art2.BUTTON / 2 + 6 + Art2.ICON / 2
    local step = Art2.ICON + 6
    local function spot(x, y) return math.floor(x + 0.5) .. "," .. math.floor(y + 0.5) end
    -- On a gamepad bar four icons sit around the button: D-pad up above, down below, and so on.
    check(flyout ~= nil and #flyout.entries == 5 and unit.radial == true, "a flyout on a bar of gamepad mode opens around its button")
    check(at(1) == spot(0, r) and at(2) == spot(r, 0) and at(3) == spot(0, -r) and at(4) == spot(-r, 0),
        "the first four stand above, right of, below and left of the button: " .. table.concat({ at(1), at(2), at(3), at(4) }, " | "))
    check(at(5) == spot(0, r + step), "a fifth stands a step further out, above: " .. at(5))
    check(pads() == "PADDUP PADDRIGHT PADDDOWN PADDLEFT PAD4",
        "each is picked by the D-pad button of its side, the fifth by the face button of its side: " .. pads())
    check(unit.strip.first.shown == false and unit.strip.last.shown == false and unit.menu.point[1] == "CENTER",
        "there is no strip: the icons stand by themselves, around the button's middle")
    -- Gamepad flyouts show dots, not an arrow that reads as D-pad up.
    local corner = unit.dots.pieces[1].dot.point
    check(unit.dots.shown == true and not unit.arrow:IsShown() and #unit.dots.pieces == 4 and unit.dots.pieces[1].dot.shown
        and corner[2] == unit.host and corner[3] == "TOPRIGHT",
        "its button is marked by four dots at its corner, as the pad's buttons lie, and wears no arrow")
    check(unit.plate.rim.shown and unit.hub.shown and unit.hub.icon.texture == 811,
        "open, a round plate with a rim lies behind the icons, the button's own icon at its middle")
    -- Dots resize at once when a gamepad group grows, not at the next layout.
    local dot = unit.dots.pieces[2].dot
    local was, wasX = dot.w, dot.point[4]
    unit.host.w = (unit.host.w or 100) * 2
    unit.host.scripts.OnSizeChanged(unit.host)
    check(dot.w == was * 2 and dot.point[4] == wasX * 2 and unit.grown == 2,
        "its button grown to twice its size, the dots are twice as large and as far in at once, with no laying out between")
    unit.host.w = unit.host.w / 2
    unit.host.scripts.OnSizeChanged(unit.host)
    check(dot.w == was and unit.grown == 1, "and back with it")
    tap(unit.keys[1] or "1")
    unit.menu.over = true
    NS.Turn.Poll()
    check((NS.Turn.Grip() == nil or not NS.Turn.Grip():IsShown()) and NS.Turn.Start(unit) == false and NS.Move.Start(entry(unit.index, 2)) == false,
        "it has no end to pull and no line to slide along: no grip, and no icon is lifted")
    unit.menu.over = nil
    -- the face buttons first, for a flyout made now, by New flyouts pick with
    check(flyout.cross == true and flyout.dpadFirst == true,
        "a flyout made now is one that picks by New flyouts pick with, the D-pad with none chosen")
    -- none chosen again, as a profile begins
    local function usual()
        NS.Profiles.Data().padCross = nil
        F2.Apply()
    end
    check(F2.SetCross("face") == true and pads() == "PAD4 PAD2 PAD1 PAD3 PADDUP",
        "with the face buttons picked in the settings they come first, each on its side, and the D-pad takes the fifth: " .. pads())
    -- one flyout's own word, as the quick swap in the bind dialog gives it
    F2.SetFace(flyout, false)
    check(pads() == "PADDUP PADDRIGHT PADDDOWN PADDLEFT PAD4" and F2.Cross() == "face", "a flyout's own choice stands over the profile's")
    F2.SetFace(flyout, nil)
    usual()
    -- a strip again where the player wants one
    check(F2.SetAround(false) == true and unit.radial == false and unit.strip.first.shown ~= false
        and entry(unit.index, 2).point[1] ~= "CENTER",
        "with that turned off in the settings it opens as a strip, as on any bar")
    check(unit.arrow:IsShown() and unit.dots.shown == false and not unit.plate.rim.shown and not unit.hub.shown,
        "a strip has the bar's arrow again, and neither dots nor plate")
    F2.SetCross("face")
    check(pads() == table.concat({ "PAD1", "PAD3", "PAD2", "PAD4", "PADDUP" }, " "),
        "a strip picked with the face buttons takes the one on the same side as each D-pad button was: " .. pads())
    usual()
    F2.SetAround(true)
    F2.SetShape(flyout, "RIGHT")
    _, unit = F2.At(NAME)
    check(unit.radial == false and unit.side == "RIGHT", "and a flyout given a shape of its own keeps that shape in gamepad mode too")
    F2.SetShape(flyout, nil)
    -- on any other bar nothing changes
    stack("ActionButton1", 501)
    local _, plain = F2.At("ActionButton1")
    check(plain ~= nil and plain.radial == false, "a flyout on any other bar is a strip as ever")
    NS.ControllerUI.Build()
    NS.Arrange.Refresh()
    local padArrange = NS.ControllerUI.panel.arrange
    check(padArrange.around:GetChecked() == true and padArrange.faces.Text.text == "The D-pad",
        "the Controller page shows both choices")
    -- New flyouts take the cross setting; existing ones keep theirs.
    do
        local left, right = CreateFrame("Frame", nil, padBar), CreateFrame("Frame", nil, padBar)
        padBar.Left, padBar.Right = left, right
        local onD = actionButton("GamepadMainActionBarFrameTestActionButton9", 29, left)
        local onFace = actionButton("GamepadMainActionBarFrameTestActionButton10", 30, right)
        check(F2.ButtonCross(onD) == "dpad" and F2.ButtonCross(onFace) == "face",
            "a button of gamepad mode's bars is on its bar's D-pad side or its face buttons' side")
        W.base.PAD1, W.base["CTRL-PADDUP"] = "ACTIONBUTTON2", "ACTIONBUTTON3"
        NS.Bars.KeyMap(true)
        check(F2.ButtonCross(_G.ActionButton2) == "face" and F2.ButtonCross(_G.ActionButton3) == "dpad"
            and F2.ButtonCross(_G.ActionButton4) == nil,
            "a button of the other bars goes by the pad button bound to it, with a modifier or not; with none, neither")
        W.base.PAD1, W.base["CTRL-PADDUP"] = nil, nil
        NS.Bars.KeyMap(true)
        local made = { cross = true, dpadFirst = true, host = onD:GetName() }
        local madeFace = { cross = true, dpadFirst = true, host = onFace:GetName() }
        -- made from 1.1.7 until the D-pad was the usual one, the other cross from its button the usual one then
        local before = { cross = true, host = onD:GetName() }
        local beforeFace = { cross = true, host = onFace:GetName() }
        local older = { host = onD:GetName() }
        check(F2.Cross() == "dpad" and F2.Faces(made) == false and F2.Faces(madeFace) == false
            and F2.Faces({ cross = true, dpadFirst = true, host = "ActionButton4" }) == false,
            "made now with none chosen, a flyout picks with the D-pad, whatever its button")
        check(F2.Faces(before) == true and F2.Faces(beforeFace) == false,
            "one made while the other cross was the usual one keeps it: on the D-pad the face buttons, on a face button the D-pad")
        check(F2.Faces(older) == false, "one made before picks as it always has")
        F2.SetCross("same")
        check(F2.Faces(made) == false and F2.Faces(madeFace) == true, "the same cross as its button, when that is picked")
        F2.SetCross("dpad")
        check(F2.Faces(made) == false and F2.Faces(madeFace) == false, "the D-pad, always")
        check(F2.Faces(before) == false and NS.Profiles.Data().padCross == "dpad",
            "chosen, the D-pad is kept as chosen and is every such flyout's, one made while the other cross was usual too")
        F2.SetCross("face")
        check(F2.Faces(made) == true and F2.Faces(madeFace) == true and F2.Faces(older) == false,
            "the face buttons, always; and one made before still as it was")
        F2.SetCross("opposite")
        check(F2.Faces(made) == true and F2.Faces(madeFace) == false, "the other cross from its button, when that is picked")
        usual()
        -- one who had Pick with the face buttons on before keeps it
        local data = NS.Profiles.Data()
        data.padFace = true
        check(F2.Faces(older) == true and F2.Cross() == "face" and F2.Faces(madeFace) == true,
            "one who had Pick with the face buttons on keeps it: flyouts made before, and new ones till they choose")
        F2.SetCross("opposite")
        check(data.padCross == "opposite" and F2.Faces(older) == true and F2.Faces(madeFace) == false,
            "choosing the usual one then is kept as chosen, and the flyouts made before are untouched")
        data.padFace, data.padCross = nil, nil
        -- the drop down on the Controller page
        local drop = padArrange.faces
        drop:GenerateMenu()
        check(#drop.rows == 4 and drop.rows[1].label == "The D-pad" and drop.Text.text == "The D-pad"
            and drop.rows[3].label == "The other cross from its button" and drop.rows[4].label == "The same cross as its button",
            "New flyouts pick with: a drop down of four, the D-pad first and picked to begin with")
        drop.rows[2].pick()
        check(F2.Cross() == "face" and drop.Text.text == "The face buttons", "a choice picked is set, and shown")
        drop.rows[1].pick()
        check(F2.Cross() == "dpad" and data.padCross == "dpad" and drop.Text.text == "The D-pad",
            "the D-pad picked again is kept as chosen")
        data.padCross = nil
        check(pcall(drop.scripts.OnEnter, drop) and W.tipLines[1][1] == NS.Arrange.TEXT.facesTip,
            "its tooltip says what it does, and that flyouts made before keep how they pick")
        padBar.Left, padBar.Right = nil, nil
    end
    -- An icon stands on the spot it is put, taken or empty, and picks by that side's pad button.
    do
        NS.Flyouts.Shut()
        W.placed[28] = 821
        actionButton("GamepadMainActionBarFrameTestActionButton8", 28, padBar).id = 28
        fire("ACTIONBAR_SLOT_CHANGED", 28)
        flushAll()
        local NAME2 = "GamepadMainActionBarFrameTestActionButton8"
        stack(NAME2, 822)
        local two, twoUnit = F2.At(NAME2)
        local function where(i)
            local p = entry(twoUnit.index, i).point
            return p[1] == "CENTER" and p[2] == twoUnit.menu and math.floor(p[4] + 0.5) .. "," .. math.floor(p[5] + 0.5) or "not centered"
        end
        local function picks()
            local out = {}
            for i, pick in ipairs(F2.Picks(two)) do out[i] = pick.pad end
            return table.concat(out, " ")
        end
        check(two ~= nil and #two.entries == 2 and where(1) == spot(0, r) and where(2) == spot(r, 0) and picks() == "PADDUP PADDRIGHT",
            "a flyout of two stands up and right, as ever")
        -- the second one to the left, where nothing is
        check(F2.Place(two, 2, 4) == true and where(2) == spot(-r, 0) and where(1) == spot(0, r) and picks() == "PADDUP PADDLEFT",
            "put on the left, an empty side: it stands left of the button and D-pad left picks it: " .. where(2) .. " | " .. picks())
        check(F2.Show(twoUnit.index) == true and entry(twoUnit.index, 2):IsVisible() and where(2) == spot(-r, 0),
            "opened in play, it is there, in view")
        local casts = #W.casts
        tap("PADDLEFT")
        check(#W.casts == casts + 1 and W.casts[#W.casts] == "spell:822", "D-pad left casts it: " .. tostring(W.casts[#W.casts]))
        NS.Flyouts.Shut()
        -- below: both rings of one side, and the plate reaches the outer one only when one stands there
        local near = twoUnit.plate.radius
        check(F2.Place(two, 2, 7) == true and where(2) == spot(0, -(r + step)) and picks() == "PADDUP PAD1"
            and twoUnit.plate.radius == near + step,
            "put on the outer ring below: it stands a step further out, the bottom face button picks it, and the plate reaches it")
        check(F2.Place(two, 2, 3) == true and twoUnit.plate.radius == near, "back on the first ring, the plate is as small as before")
        -- a third ring, for a flyout of more than eight: a step further out again, with no pad button of its own
        check(F2.Place(two, 2, 11) == true and where(2) == spot(0, -(r + 2 * step)) and F2.Picks(two)[2].pad == nil
            and F2.Picks(two)[1].pad == "PADDUP" and twoUnit.plate.radius == near + 2 * step
            and twoUnit.menu.w >= 2 * (r + 2 * step + NS.Art.ICON / 2),
            "put on the third ring below: two steps out, the plate and the flyout's frame reach it, and no pad button is made up for it")
        check(F2.Place(two, 2, 3) == true and twoUnit.plate.radius == near, "and back on the first ring again")
        -- onto a taken spot: the two change places
        check(F2.Place(two, 2, 1) == true and where(2) == spot(0, r) and where(1) == spot(0, -r) and picks() == "PADDDOWN PADDUP",
            "put on a taken side, the two change places: " .. picks())
        -- a third one added takes the first free spot; one taken off leaves the others where they stand
        stack(NAME2, 823)
        two, twoUnit = F2.At(NAME2)
        check(#two.entries == 3 and where(3) == spot(r, 0) and picks() == "PADDDOWN PADDUP PADDRIGHT",
            "one more added takes the first free side: " .. picks())
        F2.Remove(two, 2)
        two, twoUnit = F2.At(NAME2)
        check(#two.entries == 2 and where(1) == spot(0, -r) and where(2) == spot(r, 0) and picks() == "PADDDOWN PADDRIGHT",
            "one taken off, the others stay where they stand: " .. picks())
        check(F2.Place(two, 1, 13) == false and F2.Place(two, 1, 0) == false and F2.Place(two, 5, 1) == false,
            "there are twelve spots and no more; a spot that is none, or an icon that is none, moves nothing")
        W.combat = true
        check(F2.Place(two, 1, 2) == false and where(1) == spot(0, -r), "in a fight nothing is moved")
        W.combat = false
        -- kept with the flyout: laid out anew from what is saved, each icon stands where it was put
        check(two.entries[1].spot == 3 and two.entries[2].spot == 2, "each icon's spot is kept with the flyout")
        F2.Remove(two, 2)
        W.placed[28] = nil
        fire("ACTIONBAR_SLOT_CHANGED", 28)
        flushAll()
    end
end

print("the flyout is in its bar's layer, and its arrow never stays pressed")
do
    login("Player-1-0000000L")
    stack("ActionButton1", 501)
    local _, unit = NS.Flyouts.At("ActionButton1")
    local host = W.frames.ActionButton1
    local top = 0
    for i = 1, 12 do top = math.max(top, W.frames["ActionButton" .. i]:GetFrameLevel()) end
    -- The flyout sits in its button's strata, over the bar, not in the game's flyout strata.
    check(unit.menu:GetFrameStrata() == host:GetFrameStrata() and unit.menu:GetFrameStrata() == "MEDIUM"
        and unit.menu:GetFrameLevel() > top,
        "the flyout is in its bar's own layer, just over the bar's buttons: a window over the bars is over it too")
    -- Key and count texts sit on a frame 500 levels up; the flyout must be over them.
    local texts = CreateFrame("Frame", nil, W.frames.ActionButton2)
    texts:SetFrameLevel(500)
    NS.Flyouts.Apply()
    check(unit.menu:GetFrameStrata() == host:GetFrameStrata() and unit.menu:GetFrameLevel() > 500,
        "and it is over what the bar's buttons hold, their key texts too: no key shows through an icon lying over a button: level "
        .. tostring(unit.menu:GetFrameLevel()))
    -- a frame a button holds in a higher layer of its own does not lift the flyout
    local glow = CreateFrame("Frame", nil, W.frames.ActionButton3)
    glow:SetFrameStrata("HIGH")
    glow:SetFrameLevel(4000)
    NS.Flyouts.Apply()
    check(unit.menu:GetFrameLevel() > 500 and unit.menu:GetFrameLevel() < 4000, "a frame a button keeps in another layer is not counted")
    texts.parent, glow.parent = nil, nil
    -- Gamepad bar: buttons in LOW, the bar and its triggers in MEDIUM; the flyout is in the bar's strata.
    local padBar = CreateFrame("Frame", "PadishBar", UIParent)
    padBar:SetFrameStrata("MEDIUM")
    local row = CreateFrame("Frame", "PadishRow", padBar)
    row:SetFrameStrata("LOW")
    local lowButton = actionButton("PadishButton1", 61, row)
    local trigger = actionButton("PadishTrigger1", 62, padBar)
    trigger:SetFrameLevel(40)
    W.placed = W.placed or {}
    W.placed[61], W.placed[62] = 611, 621
    fire("ACTIONBAR_SLOT_CHANGED", 61)
    fire("ACTIONBAR_SLOT_CHANGED", 62)
    flushAll()
    stack("PadishButton1", 612)
    local _, padUnit = NS.Flyouts.At("PadishButton1")
    check(lowButton:GetFrameStrata() == "LOW" and padUnit ~= nil and padUnit.menu:GetFrameStrata() == "MEDIUM"
        and padUnit.menu:GetFrameLevel() > trigger:GetFrameLevel(),
        ("a bar whose buttons stand a layer under it: the flyout is in the bar's layer, over its trigger buttons (%s %s)")
            :format(tostring(padUnit and padUnit.menu:GetFrameStrata()), tostring(padUnit and padUnit.menu:GetFrameLevel())))
    NS.Flyouts.Delete(NS.Flyouts.At("PadishButton1"))
    padBar:Hide()
    W.placed[61], W.placed[62] = nil, nil
    fire("ACTIONBAR_SLOT_CHANGED", 61)
    fire("ACTIONBAR_SLOT_CHANGED", 62)
    flushAll()
    tap("1")
    unit.menu.over = true
    NS.Turn.Poll()
    local grip = NS.Turn.Grip()
    check(grip ~= nil and grip:IsShown() and grip:GetFrameStrata() == "MEDIUM" and grip:GetFrameLevel() > unit.menu:GetFrameLevel(),
        "its grip is in that layer too, just over the flyout")
    unit.menu.over = nil
    -- the game lifts its bars for a spell on the cursor: the flyout goes up with them, and comes down after
    W.cursor = { "spell", 7, "spell", 777, 777 }
    fire("ACTIONBAR_SHOWGRID")
    flushAll()
    check(host:GetFrameStrata() == "TOOLTIP" and unit.menu:GetFrameStrata() == "TOOLTIP",
        "the bars lifted for a spell on the cursor, the flyout is lifted with them")
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    check(unit.menu:GetFrameStrata() == "MEDIUM", "and let down again with them")
    if unit.menu:IsShown() then tap("1") end
    -- The arrow's pressed look must not wait for a mouse-up the game may not send.
    local opener = unit.opener
    W.mouseDown = true
    opener.scripts.OnMouseDown(opener)
    check(unit.art == "arrowDown", "pressed with the mouse, the arrow looks pressed")
    W.mouseDown = false
    flushAll()
    check(unit.art == "arrow", "the mouse let go with no word of it to the arrow, it is its plain self again all the same")
    opener.over = true
    W.mouseDown = true
    opener.scripts.OnMouseDown(opener)
    W.mouseDown = false
    opener.over = nil
    opener.scripts.OnLeave(opener)
    check(unit.art == "arrow", "and the mouse gone off it after a let-go leaves it plain, not pressed")
    flushAll()
end

print("macros of one name are told apart by their text")
do
    login("Player-1-0000000J")
    -- Macros all named with a single space, two sharing one icon.
    W.macros, W.shared = {}, {}
    CreateMacro(" ", 134400, "/cast Lesser Heal(Rank 3)")
    CreateMacro(" ", 135913, "#showtooltip greater heal(rank 2)")
    CreateMacro(" ", 135913, "#showtooltip greater heal(rank 1)")
    CreateMacro("Solo", 136243, "/cast Something")
    local RANK2, RANK1 = "#showtooltip greater heal(rank 2)", "#showtooltip greater heal(rank 1)"
    -- a macro onto a bar slot, and onto the plus of a button, as a drag puts it
    local function put(place, slot)
        PickupMacro(place)
        PlaceAction(slot)
        ClearCursor()
        flushAll()
    end
    local function drop(place, host)
        PickupMacro(place)
        local tab = tabOf(host)
        tab.scripts.OnReceiveDrag(tab)
        ClearCursor()
        flushAll()
    end
    local function runs(unit, i) return entry(unit.index, i).attrs.macro end

    put(2, 8)
    local kind, place, sub = GetActionInfo(8)
    check(kind == "macro" and place == 2 and sub == "" and GetActionText(8) == " ",
        "the game names a macro on a slot by its place in the list, as seen on his client")
    drop(3, "ActionButton8")
    local flyout, unit = NS.Flyouts.At("ActionButton8")
    check(flyout ~= nil and #flyout.entries == 2 and flyout.entries[1].text == RANK2 and flyout.entries[2].text == RANK1,
        "a macro dropped on one of the same name goes into its flyout: each is known by its text")
    check(unit ~= nil and entry(unit.index, 1).attrs.type == "macro" and runs(unit, 1) == 2 and runs(unit, 2) == 3,
        "each icon runs its own macro, by its place in the list while others share its name")
    check(entry(unit.index, 1).icon.texture == 135913 and NS.Flyouts.Icon(flyout.entries[2]) == 135913,
        "and wears its own macro's icon")
    check(NS.Flyouts.Name(flyout.entries[1]) == "greater heal(rank 2)" and NS.Flyouts.Name(flyout.entries[2]) == "greater heal(rank 1)",
        "a macro with a blank name is named by what its text asks for")
    local said = #W.errors
    drop(3, "ActionButton8")
    flyout = NS.Flyouts.At("ActionButton8")
    check(#flyout.entries == 2 and #W.errors == said + 1 and W.errors[#W.errors] == "That is in the flyout already.",
        "the same macro a second time is refused as before")
    drop(1, "ActionButton8")
    flyout, unit = NS.Flyouts.At("ActionButton8")
    check(#flyout.entries == 3 and runs(unit, 3) == 1, "a third of that name with a text of its own goes in too")

    -- The flyout goes with its lead, not any macro of that name: only a hand carries it to another button.
    put(3, 9)
    PickupAction(8)
    fire("CURSOR_CHANGED")
    flushAll()
    DropOn(W.frames.ActionButton7)
    fire("CURSOR_CHANGED")
    for _ = 1, 3 do flushAll() end
    check(NS.Flyouts.At("ActionButton7") == flyout and NS.Flyouts.At("ActionButton9") == nil,
        "moved to another button, the flyout follows the macro that leads it, not the other one of its name")

    -- the macro's text is changed in the macro window
    W.shared[1][3] = RANK2 .. "\n/cast Greater Heal(Rank 2)"
    fire("UPDATE_MACROS")
    flushAll()
    flyout, unit = NS.Flyouts.At("ActionButton7")
    check(flyout ~= nil and flyout.main.text == W.shared[1][3] and flyout.entries[1].text == W.shared[1][3] and runs(unit, 1) == 2,
        "its text changed, the flyout still knows it and stays on its button")

    -- a macro above them is deleted and the places shift
    DeleteMacro(1)
    flushAll()
    flyout, unit = NS.Flyouts.At("ActionButton7")
    check(flyout ~= nil and #flyout.entries == 3 and runs(unit, 1) == 1 and runs(unit, 2) == 2,
        "a macro above them deleted, each icon still runs its own macro at its new place")
    check(NS.Macros.Find(flyout.entries[3]) == false, "and the icon of the deleted macro stands for none")

    -- a name of its own is kept as what the button runs: it stays right whatever shifts
    drop(3, "ActionButton7")
    flyout, unit = NS.Flyouts.At("ActionButton7")
    check(#flyout.entries == 4 and flyout.entries[4].id == "Solo" and runs(unit, 4) == "Solo",
        "a macro with a name of its own is run by its name")
    -- an older save knows a macro by its name alone
    local old = { kind = "macro", id = "Solo" }
    check(NS.Macros.Find(old) == 3 and NS.Macros.Same(old, flyout.entries[4]),
        "a macro saved by an older version, with no text, is still found by its name")

    W.macros, W.shared, W.macroCount = nil, nil, nil
    W.placed[7], W.placed[8], W.placed[9] = nil, nil, nil
end

print("macros that stand for ranks of one spell are kept in rank order, as the spells are")
do
    login("Player-1-0000000K")
    W.macros, W.shared = {}, {}
    W.ranks = W.ranks or {}
    W.ranks[2101], W.ranks[2102], W.ranks[2103] = { "Greater Heal", 1 }, { "Greater Heal", 2 }, { "Greater Heal", 3 }
    CreateMacro(" ", 135913, "/cast Greater Heal(Rank 3)")
    CreateMacro(" ", 135913, "/cast Greater Heal(Rank 1)")
    CreateMacro(" ", 135913, "/cast Greater Heal(Rank 2)")
    W.macroSpell = { ["/cast Greater Heal(Rank 3)"] = 2103, ["/cast Greater Heal(Rank 1)"] = 2101,
        ["/cast Greater Heal(Rank 2)"] = 2102 }
    local function drop(place, host)
        PickupMacro(place)
        local tab = tabOf(host)
        tab.scripts.OnReceiveDrag(tab)
        ClearCursor()
        flushAll()
    end
    PickupMacro(1)
    PlaceAction(8)
    ClearCursor()
    flushAll()
    drop(2, "ActionButton8")
    drop(3, "ActionButton8")
    local flyout, unit = NS.Flyouts.At("ActionButton8")
    local texts = {}
    for i, e in ipairs(flyout.entries) do texts[i] = e.text:match("Rank %d") end
    check(table.concat(texts, ", ") == "Rank 1, Rank 2, Rank 3",
        "the button holds the Rank 3 macro, and the flyout runs Rank 1, Rank 2, Rank 3: " .. table.concat(texts, ", "))
    check(entry(unit.index, 1).attrs.macro == 2 and entry(unit.index, 3).attrs.macro == 1 and flyout.main.text:find("Rank 3", 1, true),
        "each icon runs its own macro, and the button's own still leads the flyout")
    W.macros, W.shared, W.macroCount, W.macroSpell = nil, nil, nil, nil
    W.placed[8] = nil
end

print("a button done away with by hand takes its flyout with it; moved, the flyout goes along")
do
    -- A button done away with by hand takes its flyout; the same spell placed there anew is plain.
    login("Player-1-0000000N")
    local F3 = NS.Flyouts
    W.placed = W.placed or {}
    W.placed[9], W.placed[10], W.placed[11] = 901, false, false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    flushAll()
    stack("ActionButton9", 902)
    stack("ActionButton9", 903)
    local flyout = F3.At("ActionButton9")
    local function alive()
        for _, own in ipairs(F3.List()) do
            if own == flyout then return true end
        end
        return false
    end
    local function settle() for _ = 1, 4 do flushAll() end end
    local function fromBook(id, slot)
        W.cursor = { "spell", 7, "spell", id, id }
        PlaceAction(slot)
        settle()
    end
    check(flyout ~= nil and #flyout.entries == 3, "a flyout of three on a button")

    -- dragged to another spot: that is kept
    PickupAction(9)
    settle()
    check(alive() and F3.At("ActionButton9") == nil, "its ability lifted off the button and still held: the flyout is off the button, and still there")
    PlaceAction(11)
    settle()
    check(alive() and F3.At("ActionButton11") == flyout and #flyout.entries == 3, "set down on another button: the flyout is on that one, whole")
    -- Another ability dropped on its button takes the slot as plain; the flyout's own comes onto the cursor.
    W.cursor = { "spell", 7, "spell", 960, 960 }
    PlaceAction(11)
    settle()
    check(alive() and select(2, GetActionInfo(11)) == 960 and select(4, GetCursorInfo()) == 901
        and F3.At("ActionButton11") == nil and flyout.main.id == 901,
        "another ability dropped on its button: a plain button holds it, and the old one is on the cursor with its "
            .. "flyout")
    PlaceAction(9)
    settle()
    check(alive() and F3.At("ActionButton9") == flyout and F3.At("ActionButton11") == nil
        and flyout.main.id == 901 and #flyout.entries == 3 and select(2, GetActionInfo(11)) == 960,
        "its own set down on a free button: the flyout is on that one, whole, and the new one is still plain")

    -- dragged off the bar and let go of: the button is done away with, and the flyout with it
    local lines = #W.chat
    PickupAction(9)
    settle()
    check(alive() and F3.At("ActionButton9") == nil, "its button dragged off the bar: the flyout goes along, as ever")
    ClearCursor()
    settle()
    check(not alive() and F3.At("ActionButton9") == nil, "dragged off the bar and let go of: the flyout is removed")
    check(#W.chat == lines, "and nothing is said in chat: it was plain to see")
    fromBook(901, 9)
    check(select(2, GetActionInfo(9)) == 901 and F3.At("ActionButton9") == nil and #F3.List() == 0,
        "the same spell dragged from the spellbook onto that spot again: a plain button, no flyout comes back")
    W.placed[11] = false
    fire("ACTIONBAR_SLOT_CHANGED", 11)
    settle()

    -- Also on a bar out of view: done away with by hand, the flyout goes and does not come back.
    stack("ActionButton9", 902)
    flyout = F3.At("ActionButton9")
    local unseen = W.frames.ActionButton12
    W.placed[12] = 901
    fire("ACTIONBAR_SLOT_CHANGED", 12)
    unseen.shown = false
    settle()
    check(alive() and F3.At("ActionButton9") == flyout and not unseen:IsVisible() and select(2, GetActionInfo(12)) == 901,
        "a flyout on a button, and its ability on a button out of view as well")
    PickupAction(9)
    settle()
    ClearCursor()
    settle()
    check(not alive() and F3.At("ActionButton9") == nil,
        "its button dragged off the bar and let go of: the flyout is removed, whatever a bar out of view holds")
    fromBook(901, 9)
    check(select(2, GetActionInfo(9)) == 901 and F3.At("ActionButton9") == nil and #F3.List() == 0,
        "the ability dragged from the spellbook onto that spot again: a plain button, the old flyout is not back")
    unseen.shown = true
    W.placed[12] = false
    fire("ACTIONBAR_SLOT_CHANGED", 12)
    settle()

    -- Same ability on two buttons: the lifted flyout follows the cursor to where it is set down.
    stack("ActionButton9", 902)
    flyout = F3.At("ActionButton9")
    fromBook(901, 10)
    PickupAction(9)
    settle()
    check(alive() and F3.At("ActionButton9") == nil and F3.At("ActionButton10") == nil
        and select(4, GetCursorInfo()) == 901,
        "its ability on a plain button too: the flyout lifted off its own is with the cursor, not on the other button")
    PlaceAction(11)
    settle()
    check(alive() and F3.At("ActionButton11") == flyout and F3.At("ActionButton10") == nil and #flyout.entries == 2
        and select(2, GetActionInfo(10)) == 901,
        "set down on a free button: the flyout is on that one, whole, and the other button stays a plain one")
    W.placed[12] = 960
    fire("ACTIONBAR_SLOT_CHANGED", 12)
    settle()
    PickupAction(11)
    settle()
    PlaceAction(12)
    settle()
    check(alive() and F3.At("ActionButton12") == flyout and F3.At("ActionButton10") == nil
        and select(4, GetCursorInfo()) == 960,
        "set down on a button that holds another ability: the flyout is on that one, the other ability on the cursor")
    ClearCursor()
    settle()
    check(alive() and F3.At("ActionButton12") == flyout and F3.At("ActionButton10") == nil,
        "and the cursor emptied, the flyout stays where it was set down")
    F3.Forget(flyout, "x")
    for slot, id in pairs({ [9] = 901, [10] = false, [12] = false }) do
        W.placed[slot] = id
        fire("ACTIONBAR_SLOT_CHANGED", slot)
    end
    settle()
    check(#F3.List() == 0 and select(2, GetActionInfo(9)) == 901, "the bar is as it was for the next case")

    -- A lifted flyout button carries the icon the button showed, and holds it where set down.
    stack("ActionButton9", 902)
    stack("ActionButton9", 903)
    flyout = F3.At("ActionButton9")
    flyout.showLast = true
    flyout.last = { kind = "spell", id = 903 }
    F3.Apply()
    settle()
    check(F3.Icon(flyout.entries[1]) ~= F3.Icon(flyout.entries[3]), "its icons have pictures of their own")
    PickupAction(9)
    settle()
    check(alive() and select(4, GetCursorInfo()) == 903 and flyout.main.id == 903 and F3.At("ActionButton9") == nil,
        "a flyout showing the one used last, lifted: the cursor holds that one, as the button showed it: "
            .. tostring(select(4, GetCursorInfo())))
    PlaceAction(11)
    settle()
    check(alive() and F3.At("ActionButton11") == flyout and select(2, GetActionInfo(11)) == 903 and #flyout.entries == 3
        and GetCursorInfo() == nil,
        "set down: the button holds that one, with the flyout on it, whole, and the cursor is empty")
    -- another spell dropped on its button: the flyout comes onto the cursor looking as its button did
    flyout.last = { kind = "spell", id = 902 }
    W.cursor = { "spell", 7, "spell", 960, 960 }
    PlaceAction(11)
    settle()
    check(alive() and select(2, GetActionInfo(11)) == 960 and select(4, GetCursorInfo()) == 902 and flyout.main.id == 902
        and F3.At("ActionButton11") == nil,
        "another spell dropped on its button: that one is a plain button, and the cursor holds what the flyout showed")
    PlaceAction(9)
    settle()
    check(alive() and F3.At("ActionButton9") == flyout and select(2, GetActionInfo(9)) == 902 and #flyout.entries == 3,
        "set down on a free button: the flyout is there, whole")
    -- one that shows its button's own: the cursor keeps what the game put on it
    flyout.showLast = false
    flyout.last = { kind = "spell", id = 903 }
    PickupAction(9)
    settle()
    check(select(4, GetCursorInfo()) == 902 and flyout.main.id == 902,
        "a flyout showing its button's own, lifted: the cursor holds that, as the game put it there")
    PlaceAction(9)
    settle()
    -- a picture chosen for it that is one of its icons': the cursor holds that icon
    flyout.icon = F3.Icon(flyout.entries[1])
    PickupAction(9)
    settle()
    check(select(4, GetCursorInfo()) == 901 and flyout.main.id == 901,
        "a flyout with a chosen picture that is one of its icons', lifted: the cursor holds that icon")
    PlaceAction(9)
    settle()
    check(alive() and F3.At("ActionButton9") == flyout and select(2, GetActionInfo(9)) == 901, "and set down again")
    -- a client that will not put it on the cursor: the cursor holds what the game put there, and the flyout goes
    -- along with that as before
    flyout.icon = nil
    flyout.showLast = true
    flyout.last = { kind = "spell", id = 903 }
    do
        local pick = C_Spell.PickupSpell
        C_Spell.PickupSpell = function() end
        PickupAction(9)
        settle()
        C_Spell.PickupSpell = pick
        check(alive() and select(4, GetCursorInfo()) == 901 and flyout.main.id == 901 and F3.At("ActionButton9") == nil,
            "a cursor that will not take it holds what the game put there; the flyout is still with it, unchanged")
        PlaceAction(9)
        settle()
        check(alive() and F3.At("ActionButton9") == flyout and select(2, GetActionInfo(9)) == 901 and #flyout.entries == 3,
            "and set down, the flyout is on that button, whole")
    end
    -- in a fight nothing is put on the cursor: it holds what the game put there
    W.combat = true
    PickupAction(9)
    check(select(4, GetCursorInfo()) == 901 and flyout.main.id == 901, "in a fight the cursor is left as the game has it")
    PlaceAction(9)
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    settle()
    check(alive() and F3.At("ActionButton9") == flyout, "and the flyout is on its button after it")
    F3.Forget(flyout, "x")
    F3.Apply()
    for slot, id in pairs({ [9] = 901, [10] = false, [11] = false, [12] = false }) do
        W.placed[slot] = id
        fire("ACTIONBAR_SLOT_CHANGED", slot)
    end
    W.cursor = nil
    settle()
    check(#F3.List() == 0 and select(2, GetActionInfo(9)) == 901 and GetCursorInfo() == nil,
        "the bar is as it was for the next case")

    -- Same ability on two buttons, the flyout's done away with: it goes to no other button, kept in Your Flyouts.
    stack("ActionButton9", 902)
    flyout = F3.At("ActionButton9")
    fromBook(901, 10)
    PickupAction(9)
    settle()
    check(alive() and F3.At("ActionButton10") == nil, "lifted, the flyout is with the cursor")
    ClearCursor()
    settle()
    local kept = false
    for _, one in ipairs(NS.Profiles.Library()) do kept = kept or one == flyout end
    check(not alive() and F3.At("ActionButton10") == nil and not kept,
        "the same ability on two buttons, the flyout's done away with: on neither, and deleted (no other character's)")
    -- one made on the other, for the cases that follow
    stack("ActionButton10", 902)
    flyout = F3.At("ActionButton10")
    check(alive() and flyout ~= nil, "a flyout made on the other button")

    -- an ability that leaves the bars with no hand in it (a talent change, a bar the game refills): kept
    W.placed[10] = false
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    settle()
    check(alive() and F3.At("ActionButton10") == nil and F3.Lost(flyout), "an ability that leaves the bars by no hand keeps its flyout waiting")
    W.placed[10] = 901
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    settle()
    check(F3.At("ActionButton10") == flyout, "and has it again when it is back")
    -- a waiting flyout's ability taken from the spellbook and let go of again: it was lifted off no button
    W.placed[10] = false
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    settle()
    W.cursor = { "spell", 7, "spell", 901, 901 }
    fire("ACTIONBAR_SLOT_CHANGED", 11)
    settle()
    ClearCursor()
    settle()
    check(alive() and F3.Lost(flyout), "a waiting flyout's ability taken from the spellbook and let go of again: the flyout still waits")
    W.placed[10] = 901
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    settle()

    -- let go of as a fight begins: settled when the fight is over
    PickupAction(10)
    settle()
    W.combat = true
    fire("PLAYER_REGEN_DISABLED")
    ClearCursor()
    settle()
    check(alive(), "let go of in a fight: nothing is removed in the fight")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    settle()
    check(not alive(), "the fight over, the flyout is deleted")
    W.placed[9], W.placed[10], W.placed[11] = nil, nil, nil
end

print("the game's Mouseover Cast and focus cast are obeyed by a flyout's icons, as by the bar's own buttons")
do
    -- Flyout icons honor Mouseover Cast (no key) and focus cast on Shift, as bar buttons do.
    login("Player-1-0000000O")
    local F4 = NS.Flyouts
    W.helpful, W.harmful = { [951] = true }, { [952] = true }
    flushAll()
    stack("ActionButton1", 951)
    stack("ActionButton1", 952)
    local flyout, unit = F4.At("ActionButton1")
    check(flyout ~= nil and #flyout.entries == 3 and flyout.entries[1].id == 101,
        "a flyout of an ability for anyone, a heal and a harmful spell")
    -- an icon picked by its key, the flyout opened by its button's key first
    local function pick(i)
        tap("1")
        local before = #W.casts
        tap(tostring(i))
        return #W.casts > before and W.casts[#W.casts] or "nothing"
    end
    check(pick(2) == "spell:951", "nobody under the mouse: the heal is cast as ever: " .. tostring(W.casts[#W.casts]))
    W.mouseover = "friend"
    check(pick(2) == "spell:951@mouseover", "a friend under the mouse: the heal picked from the flyout goes to them: " .. tostring(W.casts[#W.casts]))
    check(pick(3) == "spell:952", "the harmful spell does not: it is cast as ever: " .. tostring(W.casts[#W.casts]))
    check(pick(1) == "spell:101@mouseover", "an ability that is for anyone goes to them too: " .. tostring(W.casts[#W.casts]))
    W.mouseover = "foe"
    check(pick(3) == "spell:952@mouseover" and pick(2) == "spell:951", "a foe under the mouse: the harmful spell goes to it, the heal does not")
    -- in a fight, where nothing can be set from outside: the icon is told at the click
    W.mouseover = "friend"
    W.combat = true
    fire("PLAYER_REGEN_DISABLED")
    check(pick(2) == "spell:951@mouseover", "in a fight too: " .. tostring(W.casts[#W.casts]))
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    flushAll()
    -- clicked with the mouse, the mouse is on the icon: nobody is under it
    W.mouseover = nil
    tap("1")
    local icon = entry(unit.index, 2)
    local casts = #W.casts
    click(icon, true)
    click(icon, false)
    check(#W.casts == casts + 1 and W.casts[#W.casts] == "spell:951", "an icon clicked with the mouse is cast as ever: " .. tostring(W.casts[#W.casts]))
    -- the setting off
    W.mouseover = "friend"
    W.cvars = { enableMouseoverCast = "0" }
    fire("CVAR_UPDATE", "enableMouseoverCast", "0")
    check(pick(2) == "spell:951", "Mouseover Cast turned off in the game's options: cast as ever, at once")
    W.cvars = nil
    fire("CVAR_UPDATE", "enableMouseoverCast", "1")
    -- a key set for it: only while that key is held
    W.modKeys = { MOUSEOVERCAST = "ALT" }
    fire("UPDATE_BINDINGS")
    flushAll()
    check(pick(2) == "spell:951", "a key set for Mouseover Cast and not held: cast as ever")
    W.modHeld = { MOUSEOVERCAST = true }
    check(pick(2) == "spell:951@mouseover", "that key held: to the friend under the mouse")
    W.modKeys, W.modHeld = nil, nil
    fire("UPDATE_BINDINGS")
    flushAll()
    -- the focus cast key, as on a bar button
    W.mouseover = nil
    W.modHeld = { FOCUSCAST = true }
    check(pick(2) == "spell:951@focus", "the focus cast key held: the heal goes to the focus: " .. tostring(W.casts[#W.casts]))
    W.modHeld = nil
    -- a macro says for itself whom it is for
    W.mouseover = "friend"
    check(entry(unit.index, 1):GetAttribute("fhelp") == true and entry(unit.index, 2):GetAttribute("fharm") == nil
        and entry(unit.index, 3):GetAttribute("fhelp") == nil and entry(unit.index, 3):GetAttribute("fharm") == true,
        "each icon knows what its ability is for")
    W.mouseover, W.helpful, W.harmful = nil, nil, nil
    NS.Flyouts.Shut()
end

print("a flyout holds twelve, picked with the bar's own twelve keys: 1 to 9, 0, - and =")
do
    -- Up to 12 icons, with keys through 0, - and =.
    login("Player-1-0000000T")
    local F6 = NS.Flyouts
    for id = 2001, 2011 do stack("ActionButton1", id) end
    local flyout, unit = F6.At("ActionButton1")
    check(F6.MAX == 12 and flyout ~= nil and #flyout.entries == 12, "eleven dropped onto a button's ability make a flyout of twelve")
    local errorsBefore = #W.errors
    stack("ActionButton1", 2012)
    check(#flyout.entries == 12 and #W.errors == errorsBefore + 1 and W.errors[#W.errors] == "That flyout is full.",
        "a thirteenth is refused: " .. tostring(W.errors[#W.errors]))
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    F6.Show(unit.index)
    local keys = {}
    for i = 1, 12 do keys[i] = entry(unit.index, i).key.text end
    check(table.concat(keys, " ") == "1 2 3 4 5 6 7 8 9 0 - =", "each icon shows its key, the bar's twelve in their order: " .. table.concat(keys, " "))
    check(entry(unit.index, 12):IsVisible() and entry(unit.index, 13) == nil, "all twelve are in view, and there is no thirteenth")
    F6.Shut()
    for i, key in ipairs({ "7", "8", "9", "0", "-", "=" }) do
        tap("1")
        local before = #W.casts
        tap(key)
        check(#W.casts == before + 1 and W.casts[#W.casts] == "spell:" .. (2000 + i + 5),
            "opened by its button's key, " .. key .. " casts icon " .. (i + 6) .. ": " .. tostring(W.casts[#W.casts]))
    end
    -- the game's key menu: a row for each of the twelve spots of every flyout
    local named = true
    for i = 1, 12 do named = named and _G["BINDING_NAME_" .. NS.Binds.PICK .. i] == "Spot " .. i .. " of every flyout" end
    check(NS.Binds.PICKS == 12 and named and _G.PREFACE_FALLENSFLYOUTS_HELP2:find("1 to 9, 0, - and =", 1, true) ~= nil,
        "the key menu has a row for each of the twelve spots, and says what their keys are with none set")
    -- a key set on the twelfth of those rows picks the twelfth icon
    W.base["F12"] = NS.Binds.PICK .. "12"
    rebound()
    tap("1")
    local before = #W.casts
    tap("F12")
    check(#W.casts == before + 1 and W.casts[#W.casts] == "spell:2011", "a key set on the twelfth row picks the twelfth icon: " .. tostring(W.casts[#W.casts]))
    W.base["F12"] = nil
    rebound()
    -- on a controller a strip's first six have pad buttons, as ever; the rest are picked by their keys
    local pads = F6.PadsFor("UP", 12)
    check(pads[1] ~= nil and pads[6] ~= nil and pads[7] == nil and pads[12] == nil, "a strip's first six keep their pad buttons; the rest have none of their own")
    F6.Shut()
    for _ = 1, 12 do
        local left = F6.At("ActionButton1")
        if left then F6.Remove(left, #left.entries) end
    end
end

print("a flyout can be given a name, written on its bar button as a macro's name is")
do
    -- A name for the flyout's button, as for a macro.
    login("Player-1-0000000R")
    local F8, Icon = NS.Flyouts, NS.Icon
    stack("ActionButton1", 501)
    stack("ActionButton1", 502)
    local flyout, unit = F8.At("ActionButton1")
    local host = W.frames.ActionButton1
    -- as the game has it for a macro on the button: its name written at the button's foot
    host.Name.text = ""
    Icon.Open(flyout)
    local window = Icon.popup
    local box, search = window.BorderBox.IconSelectorEditBox, Icon.search
    -- The window never counts itself among the game's icon windows: that count taints drags in a fight.
    check(W.iconWindowsShown == nil and window.BorderBox.SelectedIconArea.SelectedIconButton.selector == window,
        "the window does what the game's template does when shown, but never counts itself among the game's icon "
        .. "windows, a count every bar button reads at a drag")
    check(window:IsShown() and window.BorderBox.EditBoxHeaderText.text == "Name on the button (optional)" and box.maxLetters == 16
        and box.text == "", "the icon window's own name box is the flyout's name: sixteen letters, as for a macro, empty to begin with")
    check(search ~= nil and search ~= box and search.template == "SearchBoxTemplate" and search.maxLetters == 40
        and search.Instructions.text == "Search spells, items, macros"
        and search.point[1] == "RIGHT" and search.point[2] == window.BorderBox.IconTypeDropdown,
        "the search has a box of its own, the game's search box, between the words over the list and the list of kinds")
    search:SetText("FIRE")
    search.scripts.OnTextChanged(search)
    check(window.IconSelector.num() == 1, "typed into, the search narrows the icons as before")
    -- Okay is lit with no name: a flyout needs none
    window.BorderBox.OkayButton.off = true
    box.scripts.OnTextChanged(box)
    check(window.BorderBox.OkayButton:IsEnabled(), "an empty name leaves Okay lit: a flyout needs no name")
    box:SetText("Heals")
    window:OkayButton_OnClick()
    local label = unit.label
    check(flyout.name == "Heals" and NS.Profiles.Data().flyouts[1].name == "Heals", "Okay: the name is the flyout's, kept with it")
    check(label.shown and label.text == "Heals" and label.parent == host and label.font == "GameFontHighlightSmallOutline",
        "and it is written on the bar button, in the game's lettering for a macro's name")
    check(host.Name.alpha == 0, "what the game writes there itself gives way to it")
    check(flyout.icon == nil and not unit.face:IsShown(), "and nothing else of the flyout is changed by naming it")
    -- opened again: the name is in the box, to be typed over
    Icon.Open(flyout)
    check(box.text == "Heals" and search.text == "", "opened again, the box holds the name and the search is empty")
    box:SetText('  "Big" Heals  ')
    window:OkayButton_OnClick()
    check(flyout.name == "Big Heals" and label.text == "Big Heals", "a name is taken without quote marks or the room around it, as a macro's is: " .. tostring(flyout.name))
    -- it goes with the flyout to another button, and the old button reads as the game has it
    W.placed = W.placed or {}
    local hadFive = W.placed[5]
    W.placed[5] = false
    fire("ACTIONBAR_SLOT_CHANGED", 5)
    flushAll()
    PickupAction(1)
    for _ = 1, 4 do flushAll() end
    PlaceAction(5)
    for _ = 1, 4 do flushAll() end
    local moved, there = F8.At("ActionButton5")
    check(moved == flyout and there ~= nil and there.label.shown and there.label.text == "Big Heals"
        and there.label.parent == W.frames.ActionButton5 and W.frames.ActionButton5.Name.alpha == 0,
        "moved to another button, the flyout takes its name along")
    check(host.Name.alpha == 1, "and the button it left reads as the game has it again")
    PickupAction(5)
    for _ = 1, 4 do flushAll() end
    PlaceAction(1)
    for _ = 1, 4 do flushAll() end
    flyout, unit = F8.At("ActionButton1")
    check(flyout ~= nil and unit.label.text == "Big Heals" and W.frames.ActionButton5.Name.alpha == 1, "and back again")
    -- the name emptied: gone, and the game's own text is seen again
    Icon.Open(flyout)
    box:SetText("")
    window:OkayButton_OnClick()
    check(flyout.name == nil and not unit.label.shown and host.Name.alpha == 1,
        "the box emptied and Okay: the flyout has no name, and the button reads as the game has it")
    -- in a fight as out of one: a name is written on the button, and no frame is touched for it
    W.guard, W.combat = true, true
    local ok = F8.SetName(flyout, "In a fight")
    check(ok == true and flyout.name == "In a fight" and unit.label.shown and unit.label.text == "In a fight"
        and host.Name.alpha == 0, "in a fight a name is given and written on the button at once")
    F8.SetName(flyout, "")
    check(flyout.name == nil and not unit.label.shown and host.Name.alpha == 1, "and taken away again, in the fight")
    W.guard, W.combat = nil, false
    -- a flyout done away with leaves nothing written on its button
    F8.SetName(flyout, "Gone soon")
    check(unit.label.shown and host.Name.alpha == 0, "named again")
    for _ = 1, 3 do
        local left = F8.At("ActionButton1")
        if left then F8.Remove(left, #left.entries) end
    end
    check(F8.At("ActionButton1") == nil and not unit.label.shown and host.Name.alpha == 1,
        "the flyout taken apart: its name is off the button, and the game's own text is seen there again")
    W.placed[5] = hadFive
end

print("an icon says how many there are of its item, as a bar button does")
do
    -- Item counts show on flyout icons.
    login("Player-1-0000000Q")
    local hadPlaced = W.placed
    W.placed = W.placed or {}
    W.placed[8] = 9301
    fire("ACTIONBAR_SLOT_CHANGED", 8)
    flushAll()
    -- a potion that stacks, a stone that is neither used up nor stacked, arrows by the hundred, a spell with uses
    W.items = { [118] = { sub = 1, level = 5 } }
    W.bags = { 118, 6948, 2512 }
    W.counts, W.stacks, W.uses = { [118] = 17, [6948] = 1, [2512] = 1200 }, { [118] = 20, [2512] = 200 }, { [9302] = 3 }
    local function stackItem(host, id)
        W.cursor = { "item", id }
        fire("ACTIONBAR_SHOWGRID")
        local tab = tabOf(host)
        tab.scripts.OnReceiveDrag(tab)
        flushAll()
    end
    for _, id in ipairs({ 118, 6948, 2512 }) do stackItem("ActionButton8", id) end
    stack("ActionButton8", 9302)
    local flyout, unit = NS.Flyouts.At("ActionButton8")
    check(flyout ~= nil and #flyout.entries == 5, "a flyout of a spell, three items and a spell with uses")
    NS.Flyouts.Show(unit.index)
    local function says(i) return entry(unit.index, i).count and entry(unit.index, i).count.text end
    check(says(2) == "17", "the potion's icon says how many are in the bags: " .. tostring(says(2)))
    check(says(3) == "", "an item that is neither used up nor stacked says nothing: [" .. tostring(says(3)) .. "]")
    check(says(4) == "*", "more than three digits hold: a star, as on the game's buttons: " .. tostring(says(4)))
    check(says(1) == "" and says(5) == "3", "a plain spell says nothing, one with uses says how many: " .. tostring(says(5)))
    local point = entry(unit.index, 2).count:GetPoint()
    check(point == "BOTTOMRIGHT", "it stands in the icon's bottom right corner, where a bar button has it")
    -- one drunk: the number follows while the flyout is open
    W.counts[118] = 16
    fire("BAG_UPDATE_DELAYED")
    drawn()
    flushAll()
    check(says(2) == "16", "one used: the open flyout says so at once: " .. tostring(says(2)))
    -- the last one used, and items I have none of left in: a naught, as on a bar button
    NS.Flyouts.SetHiding(false)
    W.counts[118] = 0
    fire("BAG_UPDATE_DELAYED")
    drawn()
    flushAll()
    flyout, unit = NS.Flyouts.At("ActionButton8")
    NS.Flyouts.Show(unit.index)
    check(says(2) == "0", "none left, and shown grayed: it says 0: " .. tostring(says(2)))
    NS.Flyouts.SetHiding(true)
    -- a number the client hides is handed on unread, and a refusal does not stop the flyout
    local was = C_Spell.GetSpellDisplayCount
    C_Spell.GetSpellDisplayCount = function() error("refused") end
    W.counts[118] = 5
    fire("BAG_UPDATE_DELAYED")
    drawn()
    flushAll()
    flyout, unit = NS.Flyouts.At("ActionButton8")
    NS.Flyouts.Show(unit.index)
    check(unit.menu:IsShown() and says(2) == "5", "a count the client refuses for a spell leaves the flyout open and the rest right")
    C_Spell.GetSpellDisplayCount = was
    NS.Flyouts.Shut()
    W.items, W.bags, W.counts, W.stacks, W.uses = nil, nil, nil, nil, nil
    W.placed[8] = nil
    W.placed = hadPlaced
end

print("a first install: once, a window of the game's own kind says how a flyout is made and offers the preset flyouts")
do
    -- New-player popup: how to make flyouts and presets to drag, in the game's own style, draggable.
    local savedDB = FallensFlyoutsDB
    local hadPlaced = W.placed
    FallensFlyoutsDB = nil
    login("Player-1-0000000W")
    local Welcome = NS.Welcome
    W.placed = {}
    W.macros, W.level, W.items, W.bags = {}, 10, { [4540] = { sub = 5, level = 5 } }, { 4540 }
    local up = Welcome.Frame()
    check(up ~= nil and up:IsShown() and FallensFlyoutsDB.welcome == "owed" and W.popup == nil,
        "with no saved data at all, the window comes up after the login; it is no confirmation box of the game's")
    check(up.template == "DefaultPanelFlatTemplate" and up.title.text == "Fallen's Flyouts" and up.close ~= nil
        and up.close.template == "UIPanelCloseButtonDefaultAnchors" and up.okay.template == "UIPanelButtonTemplate",
        "it is made of the game's own flat panel, the one its Loot Rolls window is made of, with that panel's title, x and button")
    check(up.make.text == 'To make a flyout, drag a spell, item, macro, gear set, pet, mount, and more onto the "+" of another spot on your action bars.',
        "it says in a line how a flyout is made, and with what: " .. tostring(up.make.text))
    check(up.okay.point[1] == "BOTTOM" and up.okay.point[3] == "BOTTOM" and up.okay.point[4] == 0,
        "its Okay stands in the middle of its row")
    check(up.turn.text == "To turn a flyout, open it and drag the arrows at its far end." and up.turn.point[2] == up.make,
        "under that line, one on how a flyout is turned: " .. tostring(up.turn.text))
    -- The icon line names the window and its per-flyout settings.
    check(up.icon.text == "Right-click a flyout's bar button for its icon, name, and settings of its own."
        and up.icon.point[2] == up.turn and up.setup.point[2] == up.icon,
        "under it, a line on the right-click that gives a flyout its icon, name and settings: " .. tostring(up.icon.text))
    check(up.auto.text:find("Each one keeps itself filled with what you have of that kind", 1, true) == 1
        and up.auto.text:find("These fill themselves", 1, true) == nil,
        "what the preset flyouts are, in words that cannot be read as part of that line: " .. tostring(up.auto.text))
    -- Optional setup starts collapsed: presets and the cooldown setting, with a pointer to /ff.
    local closed = up.h
    check(up.setup.label.text == "Optional setup" and not up.view:IsShown()
        and up.setup.toggle:GetNormalTexture().texture == "common-button-dropdown-closed"
        and up.clicksHead.point[2] == up.each and up.closingHead.point[2] == up.clicksHead
        and up.clicks.keyShown:GetParent() == up.optional and up.last:GetParent() == up.optional
        and up.icons[1].parent == up.optional,
        "under them \"Optional setup\", shut at first, with the toggle the game's settings list has; what a flyout's "
            .. "keybind and clicks do, what shuts a flyout, the setting of the flyouts' buttons and the presets are in it")
    -- Setup order: keybind and clicks, opening and closing, flyout buttons, then presets, each headed.
    check(up.clicksHead.text == "Keybind and clicks on a flyout's button" and up.clicksHead.point[2] == up.each
        and up.closingHead.text == "Opening and closing a flyout" and up.closingHead.point[2] == up.clicksHead
        and up.buttonsHead.text == "Flyout buttons" and up.buttonsHead.point[2] == up.waitOn
        and up.last.point[2] == up.buttonsHead
        and up.presetsHead.text == "Preset flyouts" and up.presetsHead.point[2] == up.last
        and up.auto.point[2] == up.presetsHead,
        "in it a heading for each part, in this order: what a flyout's keybind and clicks do, what opens and shuts a "
        .. "flyout, the flyouts' bar buttons with the box under its own, then the presets")
    check(up.own.text == 'You can also make your own from any mix of kinds on the "Automatic Flyouts" page of the settings.' and up.own.point[2] == up.icons[1],
        "under the presets, that one's own can be made in the settings: " .. tostring(up.own.text))
    check(up.more.text == "You can change these and more at any time. Press Escape, then choose Options, AddOns, and "
        .. "Fallen's Flyouts, or type /ff." and up.more.point[2] == up.own,
        "at its end, that these and more can be changed any time, and how to get there: " .. tostring(up.more.text))
    check(up.h == 34 + up.make:GetStringHeight() + 12 + up.turn:GetStringHeight() + 12 + up.icon:GetStringHeight() + 12
        + 22 + 12 + 22 + 14, "shut, the window holds only its three lines and the heading: " .. tostring(up.h))
    up.setup.scripts.OnClick(up.setup)
    -- The setup's view is a fixed height that scrolls.
    -- (The modifier, keybind and click rows: five, 30 apart, half a gap above and below.)
    local holds = up.each:GetStringHeight() + 12 + up.clicksHead:GetStringHeight() + 6 + 5 * 30 + 6
        + up.closingHead:GetStringHeight() + 3 + up.hover:GetHeight()
        + up.away:GetHeight() + up.other:GetHeight() + up.keep:GetHeight()
        + up.waitOn:GetHeight() + 12 + up.buttonsHead:GetStringHeight() + 3
        + up.last:GetHeight() + 12 + up.presetsHead:GetStringHeight() + 6 + up.auto:GetStringHeight() + 12
        + NS.Art.ICON + 16 + 6 + up.own:GetStringHeight() + 12
        + up.more:GetStringHeight()
    check(up.view:IsShown() and up.optional:IsVisible()
        and up.setup.toggle:GetNormalTexture().texture == "common-button-dropdown-open"
        and up.h == closed + 12 + 250 and up.view.h == 250 and up.optional.h == holds and not up.wait:IsShown()
        and up.view.scroll ~= nil and up.view.scroll:GetScrollChild() == up.optional and up.view.bar ~= nil,
        ("a click on the heading opens it: the window grows by one height (%s), and what it holds (%s high) scrolls "
        .. "in it with the game's scroll bar"):format(tostring(up.h - closed), tostring(holds)))
    -- First in it: each flyout can have settings of its own.
    check(up.each.text == "You can change these for individual flyouts by right-clicking their flyout button and "
        .. "going to the \"Settings (this flyout)\" tab." and up.each.point[2] == up.optional
        and up.clicksHead.point[2] == up.each,
        "first in it, a line that each flyout can have these of its own, and where: " .. tostring(up.each.text))
    local names = {}
    for i, icon in ipairs(up.icons) do names[i] = icon.kind.name end
    -- the tests' character is a mage, offered a mage's two as well
    check(table.concat(names, " ") == "Food Drink Potions Elixirs Flasks Scrolls Bandages Portals Teleports"
        and up.icons[1].parent == up.optional, "in it the preset flyouts, in a row: " .. table.concat(names, " "))
    check(not up.last:GetChecked() and not NS.Flyouts.ShowLast(), "and its box, off as shipped")
    up.last.checked = true
    up.last.scripts.OnClick(up.last)
    check(NS.Flyouts.ShowLast() and up.last:GetChecked(), "ticked there, the setting is on, as on the settings page")
    up.last.checked = false
    up.last.scripts.OnClick(up.last)
    check(not NS.Flyouts.ShowLast(), "and off again")
    -- Opening and closing first in the optional setup: the settings page's boxes and slider.
    local F17 = NS.Flyouts
    -- Mouseover opening first under that heading.
    check(up.hover:GetParent() == up.optional and up.away:GetParent() == up.optional
        and up.wait:GetParent() == up.optional and up.hover.point[2] == up.closingHead
        and up.hover.words.text == "Open a flyout on mouseover" and up.away.point[2] == up.hover
        and up.other.point[2] == up.away and up.keep.point[2] == up.other and up.waitOn.point[2] == up.keep
        and up.keep.words.text == "Keep a flyout open after casting from it"
        and up.wait.point[2] == up.waitOn and up.wait.point[4] > 0,
        "under its heading opening on mouseover first, then the four boxes for what shuts one or keeps it open, one "
        .. "under the other, and under the last, in from it, its slider")
    check(up.away.words.text == "Click elsewhere to shut a flyout"
        and up.other.words.text == "Press another ability's key to shut a flyout"
        and up.waitOn.words.text == "Close a flyout left open"
        and up.wait.template == "MinimalSliderWithSteppersTemplate",
        "the boxes of the settings page, by the same names")
    -- Close a flyout left open: a box like the others, its slider under it.
    local low17, high17 = up.wait.Slider:GetMinMaxValues()
    check(up.waitOn.otype == "CheckButton" and up.waitOn.template == up.away.template
        and up.wait.label.shown == false and up.wait.label.text == "" and low17 == 1 and high17 == 5,
        "a flyout left open is a box as the other two, and its slider has no name of its own: one to five seconds")
    check(not up.away:GetChecked() and not up.other:GetChecked() and not up.waitOn:GetChecked() and not F17.Away()
        and not F17.Other() and F17.CloseAfter() == nil and not up.wait:IsShown()
        and up.wait:GetValue() == 2 and up.wait.RightText:GetText() == "2 sec" and up.buttonsHead.point[5] == -12,
        "all three off as shipped; the slider is not there, the next heading right under the box, and it stands at "
        .. "two seconds: " .. tostring(up.wait.RightText:GetText()))
    local laid17 = 0
    F17.Watch(function(what)
        if what == "laid" then laid17 = laid17 + 1 end
    end)
    local function tick(box, on)
        box.checked = on
        box.scripts.OnClick(box)
    end
    tick(up.away, true)
    tick(up.other, true)
    tick(up.waitOn, true)
    check(F17.CloseAfter() == 2 and up.waitOn:GetChecked() and up.wait:IsShown()
        and up.buttonsHead.point[5] == -(up.wait:GetHeight() + 12) and W.frames.FallensFlyoutsBeat ~= nil,
        "its box ticked, flyouts close after the two seconds the slider stands at, and the slider is there under it")
    up.wait:SetValue(4)
    check(F17.Away() and F17.Other() and F17.CloseAfter() == 4 and up.away:GetChecked() and up.other:GetChecked()
        and root().attrs.away == true and root().attrs.other == true
        and up.wait.RightText:GetText() == "4 sec" and laid17 == 0,
        ("set there, each is the setting at once, and nothing is laid out for it: a click elsewhere %s, another "
        .. "ability's key %s, left open %s sec, %d layouts"):format(tostring(F17.Away()), tostring(F17.Other()),
        tostring(F17.CloseAfter()), laid17))
    tick(up.waitOn, false)
    local off = F17.CloseAfter() == nil and not up.wait:IsShown() and up.wait:GetValue() == 4
        and toldAll("autoclose") == nil
    tick(up.waitOn, true)
    check(off and F17.CloseAfter() == 4 and up.wait:IsShown(),
        "its box unticked, no flyout closes by itself, and the slider keeps its time and is not there; ticked "
        .. "again, it is that time again")
    -- the settings page and this window show the same, whichever is changed
    NS.ProfileUI.Build()
    NS.Arrange.Refresh()
    local page = NS.ProfileUI.panel.arrange
    check(page.away:GetChecked() and page.other:GetChecked() and page.closeOn:GetChecked()
        and page.close:GetValue() == 4 and page.close:IsShown(), "the settings page shows what was set here")
    tick(up.other, false)
    tick(up.waitOn, false)
    check(not F17.Other() and F17.CloseAfter() == nil and not page.other:GetChecked() and not page.closeOn:GetChecked()
        and not page.close:IsShown() and page.away:GetChecked(),
        "two unticked here: the settings page follows at once")
    tick(page.away, false)
    tick(page.closeOn, true)
    page.close:SetValue(3)
    check(not F17.Away() and not up.away:GetChecked() and up.waitOn:GetChecked() and up.wait:GetValue() == 3
        and up.wait:IsShown() and F17.CloseAfter() == 3,
        "and changed on the settings page, this window follows at once")
    tick(page.closeOn, false)
    check(not F17.Away() and not F17.Other() and F17.CloseAfter() == nil and not up.waitOn:GetChecked()
        and not up.wait:IsShown(), "all three off again for what follows")
    -- it can be dragged, and stays where it is put
    check(up.movable == true and up.clamped == true and up.scripts.OnDragStart ~= nil and up.scripts.OnDragStop ~= nil,
        "the window may be moved, and is kept on the screen")
    up.scripts.OnDragStart(up)
    check(up.moving == true, "a drag on it moves it")
    up.scripts.OnDragStop(up)
    check(up.moving == nil and up.moved == true, "and the mouse let go, it stays there")
    local where = up.point
    Welcome.Show()
    check(up.point == where, "shown again while it is up, it is not put back where it first stood")
    check(up.view:IsShown(), "shown again while it is up, \"Optional setup\" stays as it was")
    -- dragged out of it onto a bar: the flyout is there, and the window is still up for the next one
    local food = up.icons[1]
    food.scripts.OnDragStart(food)
    check(W.cursor ~= nil and W.cursor[1] == "macro" and W.cursor[2] == "Food" and up:IsShown(), "one dragged from it is on the cursor, the window still up")
    PlaceAction(9)
    flushAll()
    local made = NS.Flyouts.At("ActionButton9")
    check(made ~= nil and made.auto == "food" and #made.entries == 1 and up:IsShown(),
        "dropped on a bar button, its flyout is there, filled from the bags")
    local drink = up.icons[2]
    drink.scripts.OnClick(drink)
    check(W.cursor ~= nil and W.cursor[2] == "Drink", "a click picks one up as well")
    W.cursor = nil
    -- not closed by the player: owed still, at the next login too
    Welcome.Hide()
    check(FallensFlyoutsDB.welcome == "owed" and not up:IsShown(), "taken down by anything but the player, it is still owed")
    login("Player-1-0000000W")
    up = NS.Welcome.Frame()
    check(up ~= nil and up:IsShown(), "and comes up again at the next login")
    -- Okay: for good, on every character
    up.okay.scripts.OnClick(up.okay)
    check(FallensFlyoutsDB.welcome == "done" and not up:IsShown(), "closed with Okay, it is done with")
    login("Player-1-0000000W")
    check(NS.Welcome.Frame() == nil, "the next login has no window")
    login("Player-1-0000000X")
    check(NS.Welcome.Frame() == nil, "nor has another character's")
    -- its x closes it for good as well
    FallensFlyoutsDB = nil
    login("Player-1-0000000W")
    up = NS.Welcome.Frame()
    up.close.scripts.OnClick(up.close)
    check(FallensFlyoutsDB.welcome == "done" and not up:IsShown(), "so does its x")
    -- Another addon's setup holds the welcome: set before login, a new install shows no popup or news.
    FallensFlyoutsDB = nil
    char.guid, char.class, char.name = "Player-1-0000000W", "MAGE", "Tester W"
    BEFORE_LOGIN = function() FallensFlyoutsAPI.HoldWelcome() end
    boot()
    BEFORE_LOGIN = nil
    flushAll()
    check(NS.Welcome.Frame() == nil and FallensFlyoutsDB.welcome == "done"
        and FallensFlyoutsDB.seenVersion == NS.Welcome.Version(),
        "held by another addon's setup: no window, done with, and this version counted as seen (no news line)")
    login("Player-1-0000000W")
    check(NS.Welcome.Frame() == nil, "nor at the next login")
    -- a login in a fight: it waits for the fight's end
    FallensFlyoutsDB = nil
    char.guid, char.class, char.name = "Player-1-0000000W", "MAGE", "Tester W"
    boot()
    W.combat = true
    flushAll()
    check(NS.Welcome.Frame() == nil and FallensFlyoutsDB.welcome == "owed", "at a login in a fight it waits")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    flushAll()
    up = NS.Welcome.Frame()
    check(up ~= nil and up:IsShown(), "and comes up when the fight is over")
    -- in the game's gamepad mode nothing is dragged: the line names the game's own way
    local padBar = W.frames.GamepadMainActionBarFrame or CreateFrame("Frame", "GamepadMainActionBarFrame", UIParent)
    padBar.shown = true
    NS.Welcome.Show()
    check(up.make.text == "To make a flyout, bind an ability onto a button that already holds one and choose Add to Flyout.",
        "in gamepad mode the line names Add to Flyout, not a drag: " .. tostring(up.make.text))
    check(up.turn.text == 'To turn a flyout, press "Turn" under "Arrange a flyout" on the Controller page of the settings.',
        "and how a flyout is turned there, with no drag: " .. tostring(up.turn.text))
    padBar.shown = false
    NS.Welcome.Show()
    check(up.make.text:find('onto the "+"', 1, true) ~= nil, "out of that mode it names the drag")
    check(up.turn.text == "To turn a flyout, open it and drag the arrows at its far end.", "and the grip that turns a flyout")
    up.okay.scripts.OnClick(up.okay)
    -- saved data from before this version, with a flyout in it: nobody new, never shown
    FallensFlyoutsDB = { profiles = { ["Tester W - Realm"] = { flyouts = { { host = "ActionButton1",
        main = { kind = "spell", id = 101 }, entries = { { kind = "spell", id = 101 }, { kind = "spell", id = 501 } } } } } } }
    login("Player-1-0000000W")
    check(NS.Welcome.Frame() == nil and FallensFlyoutsDB.welcome == "done", "saved data that holds a flyout is no new install: no window, ever")
    -- saved data with no flyout in it: shown once
    FallensFlyoutsDB = { profiles = { ["Tester W - Realm"] = { flyouts = {} } } }
    login("Player-1-0000000W")
    up = NS.Welcome.Frame()
    check(up ~= nil and up:IsShown(), "saved data with no flyout in it: shown, once")
    up.okay.scripts.OnClick(up.okay)
    W.macros, W.level, W.items, W.bags = nil, nil, nil, nil
    W.placed = hadPlaced
    FallensFlyoutsDB = savedDB
    login("Player-1-0000000A")
end

print("a listener that breaks at every lay stops nothing: flyouts are still made, followed and removed")
do
    -- A listener that throws at every lay must not keep the addon from becoming ready.
    local savedDB = FallensFlyoutsDB
    local hadPlaced = W.placed
    FallensFlyoutsDB = nil
    local told = 0
    BEFORE_LOGIN = function()
        NS.Flyouts.Watch(function()
            told = told + 1
            error("the listener broke")
        end)
        FallensFlyouts_Watch(function() error("so did another addon's") end)
        NS.Profiles.OnChange(function() error("and one that listens for the profile") end)
    end
    login("Player-1-0000000V")
    BEFORE_LOGIN = nil
    local F7 = NS.Flyouts
    local function settle() for _ = 1, 4 do flushAll() end end
    check(told > 0 and #W.caught > 0 and W.caught[1]:find("the listener broke", 1, true) ~= nil,
        ("the listeners were told at the login, broke, and were reported: %d errors"):format(#W.caught))
    local hello = NS.Welcome.Frame()
    check(hello ~= nil and hello:IsShown(), "every part of the addon came up all the same: the last one's window is there")
    hello.okay.scripts.OnClick(hello.okay)
    W.placed = {}
    W.placed[1], W.placed[9] = 101, 9401
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    settle()
    stack("ActionButton1", 9403)
    stack("ActionButton9", 9402)
    local flyout, unit = F7.At("ActionButton9")
    check(flyout ~= nil and #flyout.entries == 2 and unit ~= nil and opens("1"), "flyouts are made and laid on their buttons")
    local before = #W.casts
    tap("1")
    tap("2")
    check(#W.casts == before + 1 and W.casts[#W.casts] == "spell:9403", "one opens by its button's key and casts: " .. tostring(W.casts[#W.casts]))
    -- the button's ability dragged off the bar and let go of
    PickupAction(9)
    settle()
    ClearCursor()
    settle()
    check(F7.At("ActionButton9") == nil and #F7.List() == 1,
        "a button's ability dragged off the bar and let go of: its flyout is gone from the button, off the bars")
    PickupAction(1)
    settle()
    ClearCursor()
    settle()
    check(F7.At("ActionButton1") == nil and #F7.List() == 0 and not opens("1") and select(2, F7.Units()) == 0,
        "and so is the other: no flyout is left on an empty button")
    -- the flyouts laid out anew from the saved data (an import) are followed too, with its own listener broken
    W.placed[1] = 101
    fire("ACTIONBAR_SLOT_CHANGED", 1)
    settle()
    stack("ActionButton1", 9403)
    check(F7.At("ActionButton1") ~= nil, "a flyout made again")
    NS.Profiles.Sync()
    local placed = NS.Profiles.Mine().placed
    NS.Profiles.Mine().placed = {}
    NS.Profiles.Reload()
    settle()
    check(F7.At("ActionButton1") == nil, "laid out anew with it on no button: it is off the bars")
    NS.Profiles.Mine().placed = placed
    NS.Profiles.Reload()
    settle()
    check(F7.At("ActionButton1") ~= nil, "and with it placed again, it is on its button again")
    W.placed = hadPlaced
    FallensFlyoutsDB = savedDB
    login("Player-1-0000000A")
end

print("a druid's form turns Action Bar 1 to another page: its flyouts follow at once, in a fight too")
do
    -- Druid forms: each check is made the moment the game turns the bar, with no time let pass.
    login("Player-1-0000000P")
    local F11 = NS.Flyouts
    local r = root()
    local errors = #W.caught
    W.placed = W.placed or {}
    -- Bear Form's page: slots 97 to 108, button 1 holds Maul, button 2 Growl.
    W.placed[97], W.placed[98] = 6807, 6795
    local one, two = W.frames.ActionButton1, W.frames.ActionButton2
    -- out of form a flyout on button 2
    stack("ActionButton2", 501)
    rebound()
    flushAll()
    local caster, cu = F11.At("ActionButton2")
    check(caster ~= nil and caster.main.id == 102 and opener("Q") == cu.index and cu.opener:IsShown(),
        "out of form: a flyout on button 2, its keys open it and its arrow shows")

    -- into the form, out of a fight
    TurnPage(9)
    local casts = #W.casts
    mouse(two)
    check(r.attrs["host-ActionButton2"] == nil and #W.casts == casts + 1 and W.casts[#W.casts] == "bar:ActionButton2"
        and not cu.menu:IsShown(), "into the form: at once a click on button 2 casts Growl, what it holds there; its "
        .. "flyout does not open")
    check(not opens("Q") and not opens("2") and not cu.opener:IsShown() and F11.At("ActionButton2") == nil,
        "at once its keys are the bar's own again, and no arrow shows")
    flushAll()
    check(F11.Of(caster.main) == caster and F11.Sleeps(caster), "the flyout of the other page is kept, asleep")

    -- a flyout made in the form, on button 1 (Maul)
    stack("ActionButton1", 502)
    rebound()
    flushAll()
    local bear, bu = F11.At("ActionButton1")
    check(bear ~= nil and bear ~= caster and bear.main.id == 6807 and opener("1") == bu.index and bu.opener:IsShown()
        and F11.Sleeps(caster), "in the form a flyout made on button 1 is led by Maul, its own; the other is untouched")
    casts = #W.casts
    mouse(one)
    check(bu.menu:IsShown() and #W.casts == casts, "a click on button 1 opens it and casts nothing")
    mouse(one)

    -- out of the form: each the moment the bar is turned back
    TurnPage(1)
    casts = #W.casts
    mouse(one)
    check(r.attrs["host-ActionButton1"] == nil and not bu.opener:IsShown() and not opens("1") and #W.casts == casts + 1
        and not bu.menu:IsShown(), "out of the form: at once button 1 is a plain button again, its key and a click "
        .. "the bar's")
    check(r.attrs["host-ActionButton2"] == cu.index and opener("Q") == cu.index and opener("2") == cu.index
        and cu.opener:IsShown() and F11.At("ActionButton2") == caster, "and at once the flyout of button 2 is back: "
        .. "its arrow, and its keys open it")
    casts = #W.casts
    mouse(two)
    check(cu.menu:IsShown() and #W.casts == casts, "a click on button 2 opens it and casts nothing")
    mouse(two)

    -- back into the form: the flyout made there is still one
    TurnPage(9)
    check(F11.At("ActionButton1") == bear and opener("1") == bu.index and bu.opener:IsShown() and not opens("Q"),
        "back in the form, at once: the flyout made there is on button 1 again, a flyout still")
    TurnPage(1)
    flushAll()

    -- in a fight: the same, by the secure code alone
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    TurnPage(9)
    casts = #W.casts
    local keyOpens = opener("1") == bu.index
    mouse(one)
    check(r.attrs["host-ActionButton1"] == bu.index and bu.opener:IsShown() and keyOpens
        and bu.menu:IsShown() and #W.casts == casts, "in a fight, into the form: at once a click on button 1 opens "
        .. "the form's flyout, its key too")
    mouse(one)
    casts = #W.casts
    mouse(two)
    check(r.attrs["host-ActionButton2"] == nil and not cu.opener:IsShown() and not opens("Q") and #W.casts == casts + 1,
        "and button 2 casts what it holds in the form")
    TurnPage(1)
    casts = #W.casts
    mouse(two)
    check(r.attrs["host-ActionButton2"] == cu.index and opener("Q") == cu.index and cu.menu:IsShown()
        and #W.casts == casts, "in a fight, out of the form: at once button 2 opens its flyout again")
    mouse(two)
    check(r.attrs["host-ActionButton1"] == nil and not bu.opener:IsShown() and not opens("1"),
        "and button 1 is a plain button")
    TurnPage(9)
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    W.guard = nil
    check(F11.At("ActionButton1") == bear and F11.Sleeps(caster) and opener("1") == F11.UnitOf(bear).index
        and not opens("Q") and #F11.List() == 2, "the fight over, in the form: all as the secure code left it, "
        .. "both flyouts kept")

    -- the addon's own pass, as the seconds go by, changes nothing
    for _ = 1, 3 do rebound() end
    flushAll()
    check(F11.At("ActionButton1") == bear and F11.At("ActionButton2") == nil and F11.Sleeps(caster),
        "the once-a-second pass leaves them as they are")
    -- An icon of the flyout asleep made its button's ability: it goes on its own page's slot, never on the form's
    check(F11.Lead(caster, { kind = "spell", id = 501 }) and select(2, GetActionInfo(2)) == 501
        and select(2, GetActionInfo(98)) == 6795 and F11.Sleeps(caster),
        "in the form, an icon of the flyout out of form made its button's: on slot 2, Growl on the form's slot left")
    F11.Lead(caster, { kind = "spell", id = 102 })
    check(select(2, GetActionInfo(2)) == 102 and caster.main.id == 102, "and its own back the same way")

    -- The ability of the flyout asleep, carried from the spellbook and let go of: that flyout stays (its
    -- ability is on its page still). A flyout taken off by a drag that ends nowhere is for one whose
    -- ability left the bars.
    C_Spell.PickupSpell(102)
    fire("ACTIONBAR_SHOWGRID")
    fire("ACTIONBAR_SLOT_CHANGED", 99)
    ClearCursor()
    fire("ACTIONBAR_HIDEGRID")
    fire("CURSOR_CHANGED")
    for _ = 1, 4 do flushAll() end
    TurnPage(1)
    check(F11.At("ActionButton2") == caster and #F11.List() == 2, "its ability carried and let go of in the form, "
        .. "the flyout of the other page is still there when the bar turns back")
    check(#W.caught == errors, "no error on the way: " .. tostring(W.caught[#W.caught]))

    -- Each page is its own bar: button 3 holds the same spell out of form and in it.
    W.placed[99] = 103
    stack("ActionButton3", 503)
    rebound()
    flushAll()
    local three = W.frames.ActionButton3
    local own3 = F11.At("ActionButton3")
    check(own3 ~= nil and own3.main.id == 103 and own3.slot == 3, "out of form: a flyout on button 3, kept to its slot")
    TurnPage(9)
    casts = #W.casts
    mouse(three)
    check(r.attrs["host-ActionButton3"] == nil and #W.casts == casts + 1 and not opens("3")
        and not F11.UnitOf(own3), "in the form button 3 holds the same spell in the same place and is no flyout: "
        .. "the form's bar is a bar of its own")
    stack("ActionButton3", 504)
    rebound()
    flushAll()
    local bear3 = F11.At("ActionButton3")
    check(bear3 ~= nil and bear3 ~= own3 and bear3.main.id == 103 and bear3.slot == 99 and #bear3.entries == 2
        and bear3.entries[2].id == 504 and #own3.entries == 2 and own3.entries[2].id == 503,
        "a flyout made there is the form's own, led by the same spell, with its own icons; the other keeps its own")
    TurnPage(1)
    check(F11.At("ActionButton3") == own3 and opens("3"), "out of form button 3 has its own flyout again")
    TurnPage(9)
    check(F11.At("ActionButton3") == bear3 and opens("3"), "and in the form the form's")
    -- one saved with no slot, from before: the first page that holds its spell, the bar out of form
    own3.slot = nil
    F11.Apply()
    flushAll()
    check(F11.At("ActionButton3") == bear3 and own3.slot == 3 and F11.Sleeps(own3),
        "a flyout saved before flyouts were kept to a page goes to the bar out of form")
    TurnPage(1)
    flushAll()

    -- the bars as they were
    local all = F11.List()
    offBars(all)
    W.placed[97], W.placed[98], W.placed[99] = nil, nil, nil
    F11.Apply()
    rebound()
    flushAll()
    check(not opens("1") and not opens("Q") and r.attrs["page-1"] == nil and r.attrs["page-2"] == nil
        and r.attrs["page-97"] == nil, "none left behind for what follows")
end

print("a bar addon's button turned to another page by a held modifier: its flyout follows at once, in a fight too")
do
    -- Bartender4 paging (Bar 1 to page 15 with Shift, the pad's L2): checked the moment the bar turns.
    barWorld = function() return "lab" end
    login("Player-1-0000000L", "DRUID")
    local F14 = NS.Flyouts
    local r = root()
    local errors = #W.caught
    W.placed = W.placed or {}
    -- Button 8 holds Tiger's Fury on page 1 and Bear Form on page 15, the page Shift turns to.
    W.placed[8], W.placed[176] = 5217, 5487
    labPage(1)
    rebound()
    flushAll()
    -- Shift held: the bar turns button 8 to page 15, and a flyout is made there with Cat Form
    labPage(15)
    stack("LabButton8", 768)
    rebound()
    flushAll()
    local bear, bu = F14.At("LabButton8")
    check(bear ~= nil and bear.main.id == 5487 and bear.slot == 176 and opener("SHIFT-PAD4") == bu.index
        and r.attrs["spage-LabButton8_176"] == bu.index and r.attrs["spaging-LabButton8"] == true,
        "on page 15: a flyout led by Bear Form, kept to slot 176 of button 8, Shift-Y opens it")

    -- Shift let go: at once it is asleep, and button 8 is the bar's
    labPage(1)
    local casts = #W.casts
    check(r.attrs["host-LabButton8"] == nil and not opens("SHIFT-PAD4") and F14.At("LabButton8") == nil
        and F14.Sleeps(bear) and r.attrs["slot-LabButton8"] == 8, "Shift let go: at once it is asleep, its key the bar's")
    tap("8")
    check(#W.casts == casts + 1 and W.casts[#W.casts] == "bar:LabButton8" and not bu.menu:IsShown(),
        "and button 8's key casts Tiger's Fury")

    -- Shift held again: at once it is back, and Y opens it, casting nothing
    labPage(15)
    casts = #W.casts
    check(r.attrs["host-LabButton8"] == bu.index and opener("SHIFT-PAD4") == bu.index and F14.At("LabButton8") == bear
        and bu.opener:IsShown(), "Shift held again: at once the flyout is back on button 8, its arrow and its key")
    press("SHIFT-PAD4")
    check(bu.menu:IsShown() and #W.casts == casts, "Shift-Y the same moment opens it and casts nothing")
    release("SHIFT-PAD4")
    -- let go of Shift with it open: it shuts as it goes to sleep
    labPage(1)
    check(not bu.menu:IsShown() and r.attrs.open == nil and r.attrs["host-LabButton8"] == nil,
        "Shift let go with it open: it shuts and is asleep")

    -- a bar that sets the action before the type turns it the same
    labPage(15, true)
    check(r.attrs["host-LabButton8"] == bu.index and opener("SHIFT-PAD4") == bu.index,
        "a bar that sets a button's action before its type: the flyout follows at once too")
    labPage(1, true)
    check(r.attrs["host-LabButton8"] == nil and not opens("SHIFT-PAD4"), "and goes to sleep at once")

    -- A page whose slot for button 8 holds nothing. Bartender4's: the button stands for that slot, empty. The flyout is
    -- not hung there, and comes back with its own page.
    labPage(15)
    labPage(14)
    check(r.attrs["host-LabButton8"] == nil and not opens("SHIFT-PAD4") and r.attrs["slot-LabButton8"] == 164
        and F14.Sleeps(bear), "Bartender4's page with nothing on button 8's slot: the flyout is not there")
    labPage(15)
    check(r.attrs["host-LabButton8"] == bu.index and opener("SHIFT-PAD4") == bu.index,
        "and back on its own page it is there at once")
    -- ConsolePort's state with nothing bound: the bar says "empty" and leaves the action of the page before
    -- (LibActionButton's UpdateState)
    labPage(14, nil, nil, true)
    check(r.attrs["host-LabButton8"] == nil and not opens("SHIFT-PAD4") and r.attrs["slot-LabButton8"] == nil
        and F14.Sleeps(bear), "a state with nothing bound, the action of the page before left: the flyout is not there")
    labPage(15)
    check(r.attrs["host-LabButton8"] == bu.index and opener("SHIFT-PAD4") == bu.index,
        "and back on its own page it is there at once")
    labPage(1)

    -- in a fight: the same, by the secure code alone
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    labPage(15)
    casts = #W.casts
    local keyOpens = opener("SHIFT-PAD4") == bu.index
    press("SHIFT-PAD4")
    check(r.attrs["host-LabButton8"] == bu.index and keyOpens and bu.menu:IsShown() and #W.casts == casts,
        "in a fight, Shift held: at once Shift-Y opens the flyout and casts nothing")
    release("SHIFT-PAD4")
    labPage(1)
    casts = #W.casts
    tap("8")
    check(r.attrs["host-LabButton8"] == nil and not bu.menu:IsShown() and #W.casts == casts + 1
        and W.casts[#W.casts] == "bar:LabButton8", "in a fight, Shift let go: at once button 8 casts Tiger's Fury")
    labPage(15)
    check(r.attrs["host-LabButton8"] == bu.index and opener("SHIFT-PAD4") == bu.index,
        "in a fight, Shift held again: at once it is back")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    W.guard = nil
    bear, bu = F14.At("LabButton8")
    local bears = 0
    for _, one in ipairs(F14.List()) do
        if one.main and one.main.id == 5487 then bears = bears + 1 end
    end
    check(bear ~= nil and bear.main.id == 5487 and opener("SHIFT-PAD4") == bu.index and bears == 1,
        "the fight over, Shift held: all as the secure code left it, one Bear Form flyout")

    -- the addon's own pass, as the seconds go by, changes nothing, with Shift held and let go
    for _ = 1, 3 do rebound() end
    flushAll()
    check(F14.At("LabButton8") == bear and bear.slot == 176 and bear.at == 176, "the once-a-second pass leaves it, Shift held")
    labPage(1)
    for _ = 1, 3 do rebound() end
    flushAll()
    check(F14.At("LabButton8") == nil and F14.Sleeps(bear) and bear.slot == 176 and bear.at == 176
        and not opens("SHIFT-PAD4"), "and Shift let go: asleep still, its slot kept, not the page in view")

    -- For players who hold no modifier. A flyout saved before a slot was kept for a bar addon's button takes the slot
    -- it was last laid on, where that holds its ability still.
    bear.slot = nil
    F14.Apply()
    flushAll()
    check(bear.slot == 176 and F14.Sleeps(bear) and not opens("SHIFT-PAD4"),
        "one saved with no slot of its own takes the one it was last laid on, asleep with Shift let go")
    -- one saved with neither: the slot its
    -- button shows, where that holds its ability
    bear.slot, bear.at = nil, nil
    labPage(15)
    F14.Apply()
    flushAll()
    check(bear.slot == 176 and F14.At("LabButton8") == bear, "one saved with no slot and no last slot takes the one in view")
    labPage(1)
    check(F14.Sleeps(bear) and r.attrs["host-LabButton8"] == nil, "and goes to sleep at the next turn")
    labPage(15)
    check(r.attrs["host-LabButton8"] ~= nil and opens("SHIFT-PAD4"), "and wakes at the one after")
    labPage(1)
    -- Its own slot emptied, with Bear Form on page 1's slot of the button too: it waits for its own slot, and is not
    -- laid on page 1
    W.placed[8], W.placed[176] = 5487, false
    fire("ACTIONBAR_SLOT_CHANGED", 8)
    fire("ACTIONBAR_SLOT_CHANGED", 176)
    rebound()
    flushAll()
    check(F14.At("LabButton8") == nil and not F14.Sleeps(bear) and bear.slot == 176 and r.attrs["host-LabButton8"] == nil
        and r.attrs["spage-LabButton8_176"] == nil, "its own slot emptied: not laid on page 1, which holds Bear Form too")
    W.placed[176] = 5487
    fire("ACTIONBAR_SLOT_CHANGED", 176)
    rebound()
    flushAll()
    check(F14.Sleeps(bear) and r.attrs["spage-LabButton8_176"] ~= nil and F14.At("LabButton8") == nil,
        "Bear Form back on its slot: kept to it again, asleep")
    labPage(15)
    check(r.attrs["host-LabButton8"] ~= nil and opens("SHIFT-PAD4"), "and Shift wakes it")
    labPage(1)
    W.placed[8] = 5217
    fire("ACTIONBAR_SLOT_CHANGED", 8)
    rebound()
    flushAll()
    -- The same ability on button 8's own page too: each page of Action Bar 1 is its own bar.
    W.placed[8] = 5487
    labPage(1)
    fire("ACTIONBAR_SLOT_CHANGED", 8)
    rebound()
    flushAll()
    casts = #W.casts
    tap("8")
    check(F14.At("LabButton8") == nil and F14.Sleeps(bear) and #W.casts == casts + 1 and not bu.menu:IsShown(),
        "Bear Form on button 8's own page too: there it is a plain button, the flyout stays Shift's page's")
    W.placed[8] = 5217
    fire("ACTIONBAR_SLOT_CHANGED", 8)
    rebound()
    flushAll()
    -- every bar addon's button is wrapped once the bars have settled: one no flyout is on hangs nothing at its turns,
    -- and the secure code knows the slot it shows, for a flyout dropped on it in a fight
    labPage(15, nil, 5)
    check(r.attrs["slot-LabButton5"] == 173 and r.attrs["host-LabButton5"] == nil and r.attrs["spwrap-LabButton5"],
        "a button no flyout is on: the slot it shows known from page to page, nothing hung on it")
    labPage(1, nil, 5)
    check(r.attrs["slot-LabButton5"] == 5, "and back")

    -- Two flyouts on one button, led by one ability on two pages: each is its own page's, for the controller's Edit
    -- Action Bar too (F.OnSlot)
    W.placed[164] = 5217
    labPage(14)
    fire("ACTIONBAR_SLOT_CHANGED", 164)
    stack("LabButton8", 1822)
    labPage(1)
    stack("LabButton8", 1079)
    rebound()
    flushAll()
    local mine14, mine8
    for _, one in ipairs(F14.List()) do
        if one.main and one.main.id == 5217 and one.slot == 164 then mine14 = one end
        if one.main and one.main.id == 5217 and one.slot == 8 then mine8 = one end
    end
    labPage(14)
    check(mine14 ~= nil and mine8 ~= nil and F14.OnSlot({ kind = "spell", id = 5217 }, 164) == mine14
        and F14.OnSlot({ kind = "spell", id = 5217 }, 8) == mine8 and F14.At("LabButton8") == mine14,
        "Tiger's Fury on button 8's pages 1 and 14, a flyout on each: each slot is its own flyout's")
    labPage(1)
    check(F14.At("LabButton8") == mine8 and F14.OnSlot({ kind = "spell", id = 5217 }, 8) == mine8,
        "and on page 1 the page 1 one")
    local list14 = F14.List()
    for i = #list14, 1, -1 do
        if list14[i] == mine14 or list14[i] == mine8 then offBars(list14, i) end
    end
    W.placed[164] = nil
    F14.Apply()
    rebound()
    flushAll()

    -- In a fight, a mount set down on its page's slot while the page is out of view: the flyout is not woken over it.
    -- Of a mount secure code is told the kind and no number.
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    W.placed[176] = { "summonmount", 4242 }
    labPage(15)
    check(r.attrs["host-LabButton8"] == nil and not opens("SHIFT-PAD4"),
        "in a fight, a mount on slot 176 now: Shift held, the Bear Form flyout is not woken over it")
    labPage(1)
    W.placed[176] = 5487
    labPage(15)
    check(r.attrs["host-LabButton8"] ~= nil and opens("SHIFT-PAD4"), "and Bear Form back there: woken again")
    labPage(1)
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    W.guard = nil
    bear, bu = F14.Of({ kind = "spell", id = 5487 }), nil

    -- An icon made its button's ability (its window's pick, or one picked in a fight for after it) goes on the
    -- flyout's own page's slot, whichever page is in view; never over another page's ability.
    local function at(slot) return select(2, GetActionInfo(slot)) end
    check(F14.Lead(bear, { kind = "spell", id = 768 }) and at(176) == 768 and at(8) == 5217 and bear.main.id == 768
        and F14.Sleeps(bear), "asleep, Cat Form made its button's: it goes on slot 176, Tiger's Fury on slot 8 left")
    F14.Lead(bear, { kind = "spell", id = 5487 })
    check(at(176) == 5487 and bear.main.id == 5487, "and Bear Form back the same way")
    labPage(15)
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    F14.Lead(bear, { kind = "spell", id = 768 })
    labPage(1)
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    W.guard = nil
    check(at(176) == 768 and at(8) == 5217 and bear.main.id == 768,
        "picked in a fight, the fight over with Shift let go: on slot 176, Tiger's Fury on slot 8 left")
    F14.Lead(bear, { kind = "spell", id = 5487 })
    check(at(176) == 5487 and at(8) == 5217, "and back")

    -- Laid out anew while asleep, woken by the secure code, then gone (a profile with none of it): the button is the
    -- bar's again, opening nothing
    F14.Apply()
    flushAll()
    labPage(15)
    local woke = r.attrs["host-LabButton8"]
    check(woke ~= nil and r.attrs["hostof" .. woke] == "LabButton8", "laid out asleep, then woken by the bar's turn")
    offBars(F14.List())
    F14.Apply()
    rebound()
    flushAll()
    check(r.attrs["host-LabButton8"] == nil and r.attrs["spage-LabButton8_176"] == nil
        and r.attrs["spaging-LabButton8"] == nil and not opens("SHIFT-PAD4"),
        "then gone: nothing of it is left on button 8")
    casts = #W.casts
    tap("SHIFT-PAD4")
    check(#W.casts == casts + 1 and W.casts[#W.casts] == "bar:LabButton8", "and Shift-Y casts Bear Form")

    -- In a fight, a flyout's button dragged onto another bar addon's button: there it is kept to the slot it was set
    -- down on, going and coming with that button's page, and its old button's page no longer hangs it back on.
    W.placed[9] = 1126
    labPage(1)
    labPage(15)
    stack("LabButton8", 768)
    rebound()
    flushAll()
    local moved, mu = F14.At("LabButton8")
    local mf = mu and mu.index
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    PickupAction(176)
    flushAll()
    DropOn(W.frames.LabButton9)
    flushAll()
    check(moved ~= nil and r.attrs["host-LabButton9"] == mf and r.attrs["host-LabButton8"] == nil
        and r.attrs["spage-LabButton9_177"] == mf and r.attrs["spage-LabButton8_176"] == nil,
        "in a fight, Shift held, its button dragged onto button 9: on button 9, kept to that page's slot")
    labPage(1)
    check(r.attrs["host-LabButton9"] == nil and r.attrs["host-LabButton8"] == nil and not opens("9"),
        "Shift let go: on neither button")
    labPage(15)
    check(r.attrs["host-LabButton9"] == mf and r.attrs["host-LabButton8"] == nil and opener("9") == mf,
        "Shift held again: back on button 9 at once, its key opens it, and not on button 8")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    W.guard = nil
    check(F14.At("LabButton9") == moved and moved.host == "LabButton9" and moved.slot == 177,
        "the fight over: saved on button 9, kept to slot 177")
    labPage(1)
    offBars(F14.List())
    F14.Apply()
    rebound()
    flushAll()

    -- Two flyout buttons traded in a fight: each is kept to its new button's page, and the second move takes nothing
    -- from the first
    local b8, b9 = W.frames.LabButton8, W.frames.LabButton9
    local function both()
        local a8, a9
        for _, one in ipairs(F14.List()) do
            if one.main and one.main.id == 5217 then a8 = one end
            if one.main and one.main.id == 9009 then a9 = one end
        end
        return a8, a9
    end
    W.placed[8], W.placed[9] = 5217, 9009
    labPage(1)
    fire("ACTIONBAR_SLOT_CHANGED", 8)
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    stack("LabButton8", 1079)
    stack("LabButton9", 1080)
    rebound()
    flushAll()
    local fa, fb = both()
    local ua, ub = F14.UnitOf(fa), F14.UnitOf(fb)
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    DragOff(b8)
    flushAll()
    DropOn(b9)
    flushAll()
    DropOn(b8)
    flushAll()
    check(r.attrs["host-LabButton9"] == ua.index and r.attrs["host-LabButton8"] == ub.index,
        "in a fight, buttons 8 and 9 traded: each flyout on the other's button")
    labPage(15)
    labPage(1)
    check(r.attrs["host-LabButton9"] == ua.index and r.attrs["host-LabButton8"] == ub.index,
        "Shift held and let go: each back on its new button at once, neither lost")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    W.guard = nil
    offBars(F14.List())
    F14.Apply()
    rebound()
    flushAll()

    -- A flyout's button lifted and let go of in a fight after a move: the place the move gave it goes with the fight,
    -- and wakes no flyout laid under that number afterwards
    W.placed[8], W.placed[9], W.placed[176] = 5217, false, 5487
    labPage(1)
    fire("ACTIONBAR_SLOT_CHANGED", 8)
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    stack("LabButton8", 1079)
    labPage(15)
    stack("LabButton8", 768)
    labPage(1)
    rebound()
    flushAll()
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    DragOff(b8)
    flushAll()
    DropOn(b9)
    flushAll()
    ClearCursor()
    DragOff(b9)
    flushAll()
    ClearCursor()
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    W.guard = nil
    W.placed[9] = 5487
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    rebound()
    flushAll()
    labPage(15, nil, 9)
    labPage(1, nil, 9)
    check(F14.At("LabButton9") == nil and r.attrs["host-LabButton9"] == nil,
        "the fight over, Bear Form put on button 9 and its page turned: no flyout of another button is woken there")
    offBars(F14.List())
    F14.Apply()
    rebound()
    flushAll()
    check(#W.caught == errors, "and nothing raised an error: " .. tostring(W.caught[#W.caught]))
    W.placed[8], W.placed[176], W.placed[9], W.placed[177] = nil, nil, nil, nil
    barWorld = function() return "game" end
end

print("a flyout opened with a pad trigger held: its icons' pad buttons, the trigger still held, cast them")
do
    -- ConsolePort: a flyout opened with L2 and D-pad up; D-pad up with L2 still held picks its icon.
    barWorld = function() return "lab" end
    login("Player-1-0000000U", "MAGE")
    local F16 = NS.Flyouts
    local r = root()
    local errors = #W.caught
    W.cvars = W.cvars or {}
    -- the pad's left trigger is the game's Shift, as ConsolePort sets it
    W.cvars.GamePadEmulateShift = "PADLTRIGGER"
    W.placed = W.placed or {}
    W.placed[8], W.placed[176] = 5217, 5487
    -- a cluster with no key while the trigger is held (the lab bar's L2 with Y taken away)
    W.overrides[W.frames.LabBar1]["SHIFT-PAD4"] = nil
    labPage(1)
    rebound()
    flushAll()
    labPage(15)
    stack("LabButton8", 768)
    rebound()
    flushAll()
    -- The trigger let go: asleep. Then ConsolePort binds its cluster to L2 with D-pad up by its own override.
    labPage(1)
    setOverride(W.frames.LabBar1, false, "SHIFT-PADDUP", "CLICK LabButton8:Keybind")
    -- the trigger held again: woken
    labPage(15)
    local flyout, unit = F16.At("LabButton8")
    local f = unit and unit.index
    -- the icon each D-pad direction picks, by the flyout's own plain pad keys
    local function icon(pad)
        for i = 1, r.attrs["pkeys" .. f] or 0 do
            if r.attrs["pkey" .. f .. "_" .. i] == pad then return W.frames[r.attrs["pentry" .. f .. "_" .. i]] end
        end
    end
    local up, down = icon("PADDUP"), icon("PADDDOWN")
    check(flyout ~= nil and up ~= nil and down ~= nil, "its two icons are picked by D-pad up and down")
    -- opened by L2 with D-pad up, the cluster's own key
    local function opened() press("SHIFT-PADDUP"); release("SHIFT-PADDUP") end
    opened()
    check(unit.menu:IsShown() and GetBindingAction("SHIFT-PADDUP", true) == "CLICK " .. up.name .. ":Key"
        and GetBindingAction("SHIFT-PADDDOWN", true) == "CLICK " .. down.name .. ":Key",
        "opened with L2 held: L2 with D-pad up and down are its icons' keys while it is open")
    local casts = #W.casts
    tap("SHIFT-PADDUP")
    check(#W.casts == casts + 1 and W.casts[#W.casts] == "spell:" .. tostring(up.attrs.spell)
        and not unit.menu:IsShown(), "L2 still held, D-pad up casts its D-pad up icon and the flyout shuts")
    opened()
    casts = #W.casts
    tap("SHIFT-PADDDOWN")
    check(#W.casts == casts + 1 and W.casts[#W.casts] == "spell:" .. tostring(down.attrs.spell)
        and not unit.menu:IsShown(), "and D-pad down its D-pad down icon")
    -- Once the game says the keys changed, the button's new key is the flyout's own too, while it sleeps: woken, Shift
    -- with D-pad up opens it on the press, as its button's keys do
    labPage(1)
    -- the game's word that keys changed, and the addon's next pass a second on (not the minutes its own refresh of
    -- keys can wait, Rekey's patience)
    W.clock = W.clock + 1
    fire("UPDATE_BINDINGS")
    W.ticker()
    flushAll()
    local known = false
    for i = 1, r.attrs["bkeys-LabButton8"] or 0 do
        if r.attrs["bkey-LabButton8_" .. i] == "SHIFT-PADDUP" then known = true end
    end
    labPage(15)
    check(known and opener("SHIFT-PADDUP") == f,
        "the keys said to have changed while it sleeps: its button's new key is known, and woken it opens the flyout")
    -- in a fight, by the secure code alone
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    labPage(1)
    labPage(15)
    opened()
    casts = #W.casts
    tap("SHIFT-PADDUP")
    check(#W.casts == casts + 1 and W.casts[#W.casts] == "spell:" .. tostring(up.attrs.spell)
        and not unit.menu:IsShown(), "in a fight: the same, D-pad up with L2 held casts its D-pad up icon")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    W.guard = nil
    check(#W.caught == errors, "and nothing raised an error: " .. tostring(W.caught[#W.caught]))
    labPage(1)
    offBars(F16.List())
    F16.Apply()
    rebound()
    flushAll()
    W.placed[8], W.placed[176], W.cvars.GamePadEmulateShift = nil, nil, nil
    barWorld = function() return "game" end
end

print("a flyout on a button of the game's Action Bar 2 that a bar addon took off its bar goes by its own slot")
do
    -- A flyout made on Action Bar 2 before Bartender4 hid it: that button reckons its slot from page 1
    -- (button 6 says slot 6, not 66); the flyout goes by its own slot, 66.
    barWorld = function() return "lab" end
    login("Player-1-0000000S", "DRUID")
    local F15 = NS.Flyouts
    local r = root()
    local errors = #W.caught
    local function at(slot) return select(2, GetActionInfo(slot)) end
    W.placed = W.placed or {}
    -- Action Bar 2's button 6 of the game's, standing for slot 66 by its bar (no "action" of its own); Regrowth there
    local stock = actionButton("MultiBarBottomLeftButton6", 66, UIParent)
    stock.attrs.action, stock.cx, stock.cy = nil, 900, 300
    W.placed[66], W.placed[6] = 8936, 274837
    labPage(1)
    NS.Bars.All(true)
    rebound()
    flushAll()
    stack("MultiBarBottomLeftButton6", 774)
    rebound()
    flushAll()
    local regrowth = F15.At("MultiBarBottomLeftButton6")
    check(regrowth ~= nil and regrowth.main.id == 8936 and regrowth.at == 66,
        "before Bartender4: a flyout of Regrowth and Rejuvenation on Action Bar 2's button 6, slot 66")
    -- Bartender4 on: the game's button hidden, taken off its bar, saying slot 6, which holds Feral Frenzy; Bartender4's
    -- button 6 of its Bar 6 stands for slot 66
    local function bartender(twinPage)
        stock:Hide()
        stock.action = 6
        labPage(twinPage, nil, 6)
        F15.Moved()
        rebound()
        flushAll()
    end
    bartender(6)
    local unit = F15.UnitOf(regrowth)
    check(F15.At("LabButton6") == regrowth and regrowth.host == "LabButton6" and regrowth.slot == 66
        and regrowth.at == 66 and unit ~= nil and opener("6") == unit.index and #regrowth.entries == 2,
        "Bartender4 on: the flyout is on Bartender4's button for slot 66 at once, its key opens it, its two icons kept")

    -- Its own slot emptied: it waits on the game's hidden button, kept; and is back once Regrowth is there again
    local function onStock()
        regrowth.host, regrowth.slot, regrowth.at = "MultiBarBottomLeftButton6", nil, 66
        F15.Apply()
        F15.Settle()
        flushAll()
    end
    labPage(1, nil, 6)
    onStock()
    W.placed[66] = false
    labPage(6, nil, 6)
    fire("ACTIONBAR_SLOT_CHANGED", 66)
    rebound()
    flushAll()
    check(F15.At("LabButton6") == nil and regrowth.host == "MultiBarBottomLeftButton6" and regrowth.at == 66
        and F15.Lost(regrowth), "slot 66 empty: it waits on the game's hidden button, kept as it was")
    W.placed[66] = 8936
    fire("ACTIONBAR_SLOT_CHANGED", 66)
    rebound()
    flushAll()
    check(F15.At("LabButton6") == regrowth and regrowth.slot == 66, "Regrowth back on slot 66: on Bartender4's button")

    -- No button in view for slot 66 yet: it waits; once one is (the bars said to have changed), it goes there
    labPage(1, nil, 6)
    onStock()
    rebound()
    flushAll()
    check(F15.At("LabButton6") == nil and regrowth.host == "MultiBarBottomLeftButton6" and F15.Lost(regrowth),
        "no button in view for slot 66: it waits on the game's hidden button")
    bartender(6)
    check(F15.At("LabButton6") == regrowth and regrowth.slot == 66, "Bartender4's button for slot 66 in view: there")

    -- Regrowth on slot 6 too, the slot the hidden button says, and no button in view for slot 66: it waits, kept
    -- to slot 66, and slot 6 is left alone.
    W.placed[6] = 8936
    labPage(1, nil, 6)
    onStock()
    rebound()
    flushAll()
    check(F15.At("LabButton6") == nil and regrowth.host == "MultiBarBottomLeftButton6" and regrowth.at == 66
        and F15.Lost(regrowth), "Regrowth on slot 6 too: not on the button for slot 6, kept to slot 66")
    check(not F15.Lead(regrowth, { kind = "spell", id = 774 }) and at(6) == 8936 and at(66) == 8936
        and regrowth.main.id == 8936, "an icon made its button's: nothing put on slot 6 or 66")
    check(F15.OnSlot({ kind = "spell", id = 8936 }, 6) ~= regrowth and F15.OnSlot({ kind = "spell", id = 8936 }, 66)
        == regrowth, "it is the flyout of slot 66, not of slot 6")
    -- picked in a fight, the fight over with no button in view for slot 66: nothing put on slot 6
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    F15.Lead(regrowth, { kind = "spell", id = 774 })
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    W.guard = nil
    check(at(6) == 8936 and at(66) == 8936 and regrowth.main.id == 8936,
        "an icon picked in a fight for its button: once over, nothing put on slot 6")
    W.placed[6] = 274837
    bartender(6)
    check(F15.At("LabButton6") == regrowth and regrowth.slot == 66, "and with Bartender4's button for slot 66: there")

    -- A game bar hidden by the player (Edit Mode): its button still says its own slot; with no button in view for
    -- that slot the flyout stays on it, as it always did
    labPage(1, nil, 6)
    onStock()
    stock:Hide()
    stock.action = 66
    F15.Moved()
    rebound()
    flushAll()
    check(regrowth.host == "MultiBarBottomLeftButton6" and not F15.Lost(regrowth) and regrowth.at == 66,
        "a game bar hidden in Edit Mode, its slot its own: the flyout stays on it as before")
    check(#W.caught == errors, "and nothing raised an error: " .. tostring(W.caught[#W.caught]))
    offBars(F15.List())
    F15.Apply()
    rebound()
    flushAll()
    W.placed[66], W.placed[6] = nil, nil
    barWorld = function() return "game" end
end

print("a flyout on a mount's button of Action Bar 1 follows the bar's turns, one after another")
do
    -- A mount on a bar slot tells secure code its kind and no number: a paged flyout hung back
    -- with no ability noted must not break the next turn.
    login("Player-1-0000000P")
    local F12 = NS.Flyouts
    local r = root()
    local errors = #W.caught
    W.placed = W.placed or {}
    W.mounts = { { id = 3111, spell = 23229, name = "Cerulean Prideclaw", icon = 4000 } }
    -- button 2 holds a mount on the bar's own page, and Growl on the form's
    W.placed[2], W.placed[98] = { "summonmount", 3111 }, 6795
    fire("ACTIONBAR_SLOT_CHANGED", 2)
    flushAll()
    local two = W.frames.ActionButton2
    stack("ActionButton2", 501)
    rebound()
    flushAll()
    local ride, ru = F12.At("ActionButton2")
    check(ride ~= nil and ride.main.kind == "mount" and opener("Q") == ru.index,
        "a flyout on button 2, which holds a mount: " .. tostring(ride and ride.main.kind))
    -- A mount's spell in a flyout is cast by name, as the journal's mounts are.
    stack("ActionButton2", 23229)
    flushAll()
    ride, ru = F12.At("ActionButton2")
    local at
    for i, one in ipairs(ride and ride.entries or {}) do
        if one.kind == "spell" and one.id == 23229 then at = i end
    end
    local icon = at and entry(ru.index, at)
    check(icon ~= nil and icon.attrs.type == "macro" and icon.attrs.macrotext == "/cast Cerulean Prideclaw",
        "a mount's spell in it is cast by the mount's name, as the journal's mounts are: "
            .. tostring(icon and icon.attrs.type) .. " " .. tostring(icon and (icon.attrs.macrotext or icon.attrs.spell)))
    NS.Flyouts.Remove(ride, at)
    flushAll()

    -- into the form, out of a fight, and the flyouts laid out anew there (as any change to them, a reload or a
    -- switch of profile does): this one is laid asleep, with no ability noted for it
    TurnPage(9)
    F12.Apply()
    flushAll()
    check(F12.Sleeps(ride) and r.attrs["host-ActionButton2"] == nil and r.attrs["lead" .. ru.index] == nil,
        "in the form it is asleep, off its button")

    -- a fight: the secure code alone follows the bar from here
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    TurnPage(1)
    local casts = #W.casts
    mouse(two)
    check(r.attrs["host-ActionButton2"] == ru.index and opener("Q") == ru.index and ru.menu:IsShown()
        and #W.casts == casts, "out of the form: at once on its button again, a click opens it")
    mouse(two)

    -- the next turn takes it off whole
    local ok, err = pcall(TurnPage, 9)
    check(ok and #W.caught == errors, "the next turn of the bar raises no error: "
        .. tostring(err or W.caught[#W.caught]))
    casts = #W.casts
    mouse(two)
    check(r.attrs["host-ActionButton2"] == nil and r.attrs["hostof" .. ru.index] == nil and not opens("Q")
        and not ru.opener:IsShown() and not ru.menu:IsShown() and #W.casts == casts + 1
        and W.casts[#W.casts] == "bar:ActionButton2", "and takes the flyout off its button whole: no arrow, its "
        .. "key the bar's again, a click casts what the form holds there")
    check(r.attrs["page-2"] == ru.index, "kept for its own page")

    -- and back
    TurnPage(1)
    casts = #W.casts
    mouse(two)
    check(r.attrs["host-ActionButton2"] == ru.index and opener("Q") == ru.index and ru.menu:IsShown()
        and #W.casts == casts, "out of the form again: on its button, a click opens it and casts nothing")
    mouse(two)
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    W.guard = nil
    check(F12.At("ActionButton2") == ride and #F12.List() == 1 and #W.caught == errors,
        "the fight over: the flyout is on button 2, and no error on the way: " .. tostring(W.caught[#W.caught]))

    -- the bars as they were
    local all = F12.List()
    offBars(all)
    W.placed[2], W.placed[98], W.mounts = nil, nil, nil
    F12.Apply()
    rebound()
    flushAll()
    check(not opens("Q") and r.attrs["page-2"] == nil, "none left behind for what follows")
end

print("with the setting on, a flyout's key pressed again casts the icon picked last from it")
do
    -- Double press casts the last pick.
    login("Player-1-0000000D")
    local F14 = NS.Flyouts
    stack("ActionButton1", 501)
    stack("ActionButton1", 502)
    rebound()
    flushAll()
    local flyout, unit = F14.At("ActionButton1")
    check(F14.Twice() == false, "off unless turned on")
    tap("E")
    check(unit.menu:IsShown(), "the button's key opens its flyout")
    tap("3")
    local casts = #W.casts
    tap("E")
    tap("E")
    check(#W.casts == casts and not unit.menu:IsShown(), "off: pressed again, the key only shuts it")
    -- Ticked in the settings: asked first, its cost said in red, off until confirmed.
    NS.ProfileUI.Build()
    NS.Arrange.Refresh()
    local box = NS.ProfileUI.panel.arrange.twice
    local red = "|cffff2020Its key no longer shuts an open flyout: Escape (B on a controller) or a click on its bar button does.|r"
    box.checked = true
    box.scripts.OnClick(box)
    check(not F14.Twice() and not box:GetChecked() and W.popup ~= nil and W.popup.which == "FALLENSFLYOUTS_TWICE"
        and W.popup.text:find(red, 1, true) ~= nil and W.popup.text:find("1 then 1 casts the first icon.", 1, true) ~= nil,
        "ticked, it asks first, saying what it does (a key that is also an icon key stays that icon's) and the cost in "
            .. "red, and stays off meanwhile: " .. tostring(W.popup and W.popup.text))
    StaticPopupDialogs.FALLENSFLYOUTS_TWICE.OnCancel()
    W.popup = nil
    check(not F14.Twice() and not box:GetChecked(), "Cancel leaves it off")
    box.checked = true
    box.scripts.OnClick(box)
    acceptPopup()
    check(F14.Twice() and box:GetChecked(), "Turn On turns it on")
    box.checked = false
    box.scripts.OnClick(box)
    check(not F14.Twice() and not box:GetChecked() and W.popup == nil, "unticked, it is off at once, with no question")
    W.tipLines = nil
    box.scripts.OnEnter(box)
    local warn = W.tipLines and W.tipLines[#W.tipLines]
    check(warn ~= nil and warn[1]:find("no longer shuts an open flyout", 1, true) ~= nil and warn[2] == 1 and warn[3] < 0.2
        and warn[4] < 0.2 and W.tipLines[1][1]:find("1 then 1 casts the first icon.", 1, true) ~= nil,
        "its tooltip says the same: what it does, and in red what it costs")
    W.combat = true
    box.checked = true
    box.scripts.OnClick(box)
    check(not F14.Twice() and W.popup == nil and W.errors[#W.errors] == "Flyouts change only out of a fight.",
        "in a fight it is not turned on, and nothing asks")
    W.combat = false
    F14.SetTwice(true)
    flushAll()
    tap("E")
    casts = #W.casts
    tap("E")
    check(#W.casts == casts + 1 and W.casts[#W.casts] == "spell:502" and not unit.menu:IsShown(),
        "on: pressed again, the key casts the icon picked last (the third, 502) and shuts it: " .. tostring(W.casts[#W.casts]))
    -- what still shuts it, as its warning says: Escape, and a click on its bar button
    tap("E")
    casts = #W.casts
    tap("ESCAPE")
    check(not unit.menu:IsShown() and #W.casts == casts, "on: Escape shuts it, casting nothing")
    tap("E")
    mouse(unit.opener)
    check(not unit.menu:IsShown() and #W.casts == casts, "on: a click on its bar button shuts it, casting nothing")
    -- the key that is one of its picks as well stays that pick
    tap("1")
    tap("1")
    check(W.casts[#W.casts] == "spell:101" and not unit.menu:IsShown(), "a key that is one of its picks stays that pick")
    -- held down, the key keeps it open for picks, as ever
    press("E")
    tap("2")
    release("E")
    check(W.casts[#W.casts] == "spell:501" and not unit.menu:IsShown(), "held, the key keeps it open for a pick, and it "
        .. "shuts when the key is let go")
    -- kept through a laying out, and in a fight
    F14.Apply()
    flushAll()
    tap("E")
    tap("E")
    check(W.casts[#W.casts] == "spell:501" and flyout.last ~= nil and flyout.last.id == 501,
        "the one picked last is kept through a laying out: " .. tostring(W.casts[#W.casts]))
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    tap("E")
    tap("3")
    tap("E")
    casts = #W.casts
    tap("E")
    check(#W.casts == casts + 1 and W.casts[#W.casts] == "spell:502", "in a fight too: " .. tostring(W.casts[#W.casts]))
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 4 do flushAll() end
    W.guard = nil
    tap("E")
    tap("E")
    check(W.casts[#W.casts] == "spell:502", "after the fight it still casts what was picked in the fight")
    fire("PLAYER_LOGOUT")
    check(flyout.last ~= nil and flyout.last.id == 502, "and that is saved with the flyout at logout")
    F14.SetTwice(false)
    local all = F14.List()
    offBars(all)
    F14.Apply()
    rebound()
    flushAll()
end

print("toys, mounts and battle pets go in a flyout and work there as on a bar: each case reported")
do
    -- Toys, mounts and battle pets: each added and shown by its own calls, with real tooltips and actions.
    login("Player-1-0000000M")
    local F16 = NS.Flyouts
    W.placed = W.placed or {}
    W.bags = { 6948 }
    W.toys = { [280740] = true, [289439] = true }
    W.mounts = { { id = 3111, spell = 23229, name = "Cerulean Prideclaw", icon = 4000 } }
    local PET = "BattlePet-0-00000007348A"
    W.pets = { { guid = PET, name = "Whelpling", icon = 5000 } }
    W.placed[9], W.placed[10] = 9301, 9302
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    flushAll()
    -- what the open flyout shows, icon by icon
    local function shows(host)
        local _, unit = F16.At(host)
        local out = {}
        if unit then
            F16.Show(unit.index)
            for _, frame in ipairs(unit.entries) do
                if frame:IsVisible() and frame.entry then
                    out[#out + 1] = frame.entry.kind .. ":" .. tostring(frame.entry.id)
                end
            end
            F16.Shut()
        end
        return table.concat(out, " ")
    end
    -- what is carried, dropped on a button's plus as the player drops it; false where no plus stands for it
    local function drop(host)
        fire("CURSOR_CHANGED")
        flushAll()
        local tab = tabOf(host)
        if not (tab and tab:IsVisible()) then return false end
        tab.scripts.OnReceiveDrag(tab)
        flushAll()
        return true
    end
    local errors = #W.errors
    -- 1. the hearthstones: two toys into one flyout
    C_ToyBox.PickupToyBoxItem(280740)
    check(drop("ActionButton9") and W.cursor == nil, "a toy from the Toy Box: the plus stands for it and takes it")
    check(shows("ActionButton9") == "spell:9301 item:280740", "the toy shows in the open flyout, the bags holding none "
        .. "of it: " .. shows("ActionButton9"))
    C_ToyBox.PickupToyBoxItem(289439)
    drop("ActionButton9")
    check(shows("ActionButton9") == "spell:9301 item:280740 item:289439" and #W.errors == errors,
        "a second toy: both show, and no word in red: " .. shows("ActionButton9"))
    -- 2. the campfire toy and the professions flyout: a toy into a flyout that holds an item
    C_Item.PickupItem(6948)
    drop("ActionButton10")
    C_ToyBox.PickupToyBoxItem(280740)
    drop("ActionButton10")
    check(shows("ActionButton10") == "spell:9302 item:6948 item:280740" and #W.errors == errors and W.cursor == nil,
        "a toy into a flyout that holds an item: it leaves the cursor and shows: " .. shows("ActionButton10"))
    C_ToyBox.PickupToyBoxItem(280740)
    drop("ActionButton10")
    check(W.errors[#W.errors] == "That is in the flyout already."
        and shows("ActionButton10") == "spell:9302 item:6948 item:280740",
        "dropped again, a toy the flyout shows is refused as one it holds")
    W.cursor = nil
    errors = #W.errors
    -- 3. on the bar first: a toy set on an empty button, another picked off a bar onto its plus
    C_ToyBox.PickupToyBoxItem(280740)
    PlaceAction(11)
    C_ToyBox.PickupToyBoxItem(289439)
    PlaceAction(12)
    PickupAction(12)
    check(W.cursor and W.cursor[1] == "item" and W.cursor[2] == 289439, "a toy picked off a bar is carried as an item")
    drop("ActionButton11")
    check(shows("ActionButton11") == "item:280740 item:289439" and #W.errors == errors,
        "dropped on the plus of a toy's bar button: a flyout of the two, both shown: " .. shows("ActionButton11"))
    -- 4. mounts: from the mount journal, onto a plus
    C_MountJournal.Pickup(1)
    check(drop("ActionButton9") and W.cursor == nil, "a mount from the mount journal: the plus stands for it and takes it")
    check(shows("ActionButton9") == "spell:9301 item:280740 item:289439 mount:3111" and #W.errors == errors,
        "it shows in the flyout: " .. shows("ActionButton9"))
    -- a mount picked off a bar, onto a plus
    C_MountJournal.Pickup(1)
    PlaceAction(7)
    PickupAction(7)
    check(W.cursor and W.cursor[1] == "mount" and W.cursor[2] == 3111, "a mount picked off a bar is carried as a mount")
    drop("ActionButton10")
    check(shows("ActionButton10") == "spell:9302 item:6948 item:280740 mount:3111" and #W.errors == errors,
        "and goes in as from the journal: " .. shows("ActionButton10"))
    -- a mount on a bar button leads a flyout
    C_MountJournal.Pickup(1)
    PlaceAction(12)
    C_ToyBox.PickupToyBoxItem(289439)
    drop("ActionButton12")
    check(shows("ActionButton12") == "mount:3111 item:289439" and #W.errors == errors,
        "a mount on a bar button: a toy dropped on its plus makes a flyout led by the mount: " .. shows("ActionButton12"))
    -- dragged out of a flyout, each is carried as the Toy Box and the journal carry it, and goes back in
    local _, unit9 = F16.At("ActionButton9")
    F16.CarryOff(unit9, 4)
    check(W.cursor and W.cursor[1] == "mount" and W.cursor[2] == 3111, "a mount dragged out of a flyout is on the cursor")
    drop("ActionButton9")
    _, unit9 = F16.At("ActionButton9")
    F16.CarryOff(unit9, 2)
    check(W.cursor and W.cursor[1] == "item" and W.cursor[2] == 280740, "so is a toy, though the bags hold none of it")
    drop("ActionButton9")
    check(shows("ActionButton9") == "spell:9301 item:289439 mount:3111 item:280740" and #W.errors == errors,
        "each goes back in, at the end: " .. shows("ActionButton9"))
    -- the journal's random favorite summons no one mount: no flyout takes it
    W.cursor = { "mount", 268435455, 0 }
    drop("ActionButton9")
    check(W.errors[#W.errors] == "Only spells, items, toys, mounts and macros go in a flyout.",
        "the random favorite is refused, in red: " .. tostring(W.errors[#W.errors]))
    W.cursor = nil
    -- in combat the secure code cannot look up a mount's spell: refused in red, left on the cursor
    W.combat = true
    fire("PLAYER_REGEN_DISABLED")
    flushAll()
    C_MountJournal.Pickup(1)
    _, unit9 = F16.At("ActionButton9")
    DropOn(unit9.opener)
    check(W.errors[#W.errors] == "Mounts, pets, gear sets, and outfits go in a flyout out of combat."
        and W.cursor ~= nil, "in combat a mount dropped on the arrow is refused in red and stays on the cursor")
    W.cursor = nil
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    flushAll()
    -- a toy not the player's own is an item they have none of, left out where that is turned on
    W.toys[289439] = nil
    F16.SetHiding(true)
    F16.Apply()
    flushAll()
    check(shows("ActionButton9") == "spell:9301 mount:3111 item:280740",
        "a toy that is not the player's own is left out, as an item they have none of: " .. shows("ActionButton9"))
    -- each icon as the game's own button for it: its tooltip, its use, and gray only where it cannot be used
    W.toys[289439] = true
    F16.Apply()
    flushAll()
    local function icon(host, kind, id)
        local _, unit = F16.At(host)
        for _, frame in ipairs(unit and unit.entries or {}) do
            if frame.entry and frame.entry.kind == kind and frame.entry.id == id then return frame end
        end
    end
    local toy = icon("ActionButton9", "item", 280740)
    W.tip = nil
    toy.scripts.OnEnter(toy)
    check(W.tip and W.tip.toy == 280740, "a toy's tooltip is the toy's, as on a bar, not the item's that teaches it")
    check(toy:GetAttribute("type") == "toy" and toy:GetAttribute("toy") == 280740 and toy:GetAttribute("item") == nil,
        "a click uses it as the Toy Box does")
    check(toy.icon.color == nil or toy.icon.color[1] == 1, "in color: the item calls say a toy is unusable, the toy's do not")
    W.toyUnusable = { [280740] = true }
    F16.Apply()
    flushAll()
    toy = icon("ActionButton9", "item", 280740)
    check(toy.icon.color ~= nil and toy.icon.color[1] < 1, "gray where the Toy Box says it cannot be used")
    W.toyUnusable = nil
    F16.Apply()
    flushAll()
    local horse = icon("ActionButton9", "mount", 3111)
    W.tip = nil
    horse.scripts.OnEnter(horse)
    check(W.tip and W.tip.mount == 23229, "a mount's tooltip is the mount's")
    check(horse:GetAttribute("type") == "macro" and horse:GetAttribute("macrotext") == "/cast Cerulean Prideclaw",
        "a click summons it, as /cast does: " .. tostring(horse:GetAttribute("macrotext")))
    W.mounts[1].usable = false
    F16.Apply()
    flushAll()
    horse = icon("ActionButton9", "mount", 3111)
    check(horse.icon.color ~= nil and horse.icon.color[1] < 1, "gray where the journal says it cannot be summoned")
    W.mounts[1].usable = nil
    F16.Apply()
    flushAll()
    -- 5. battle pets: from the Pet Journal, off a bar, and leading a flyout
    errors = #W.errors
    C_PetJournal.PickupPet(PET)
    check(drop("ActionButton10") and W.cursor == nil, "a battle pet from the Pet Journal: the plus stands for it and takes it")
    check(shows("ActionButton10") == "spell:9302 item:6948 item:280740 mount:3111 battlepet:" .. PET,
        "it shows in the flyout: " .. shows("ActionButton10"))
    local pet = icon("ActionButton10", "battlepet", PET)
    W.tip = nil
    pet.scripts.OnEnter(pet)
    check(W.tip and W.tip.pet == PET and pet:GetAttribute("macrotext") == "/summonpet " .. PET,
        "its tooltip is the pet's, and a click summons it as /summonpet does")
    C_PetJournal.PickupPet(PET)
    PlaceAction(8)
    check(GetActionInfo(8) == "summonpet", "a pet set on a bar is kept there as the game keeps it")
    C_ToyBox.PickupToyBoxItem(280740)
    drop("ActionButton8")
    check(shows("ActionButton8") == "battlepet:" .. PET .. " item:280740" and #W.errors == errors,
        "a pet on a bar button leads a flyout: " .. shows("ActionButton8"))
    local _, unit8 = F16.At("ActionButton8")
    F16.CarryOff(unit8, 2)
    PickupAction(8)
    check(W.cursor and W.cursor[1] == "battlepet" and W.cursor[2] == PET, "a pet picked off a bar is carried as a pet")
    drop("ActionButton11")
    check(shows("ActionButton11") == "item:280740 item:289439 battlepet:" .. PET, "and goes in as from the journal: "
        .. shows("ActionButton11"))
    -- 6. Gear sets: cursor "equipmentset" and its name, kept the same on a bar slot.
    W.gearSets = { { id = 0, name = "Tank Set", icon = 134400 }, { id = 1, name = "Heal Set", icon = 132592, equipped = true } }
    errors = #W.errors
    C_EquipmentSet.PickupEquipmentSet(0)
    check(W.cursor and W.cursor[1] == "equipmentset" and W.cursor[2] == "Tank Set", "a gear set picked up is carried by its name")
    check(drop("ActionButton11") and W.cursor == nil, "a gear set: the plus stands for it and takes it")
    check(shows("ActionButton11") == "item:280740 item:289439 battlepet:" .. PET .. " equipmentset:Tank Set"
        and #W.errors == errors, "it shows in the flyout: " .. shows("ActionButton11"))
    local gear = icon("ActionButton11", "equipmentset", "Tank Set")
    -- The tooltip takes the set's number, as the equipment manager gives it, not its name.
    W.tip = nil
    local raised = #W.caught
    local hovered, why = pcall(gear.scripts.OnEnter, gear)
    check(hovered and #W.caught == raised and W.tip and W.tip.gear == 0 and gear.icon.texture == 134400,
        "hovered, its tooltip is the set's, asked for by the set's number, with no error; and its picture is the "
        .. "set's: " .. tostring(why or (W.tip and W.tip.gear)))
    -- a set done away with in the equipment manager while its icon is still there: its name alone, and no error
    local sets = W.gearSets
    W.gearSets, W.tip, W.tipLines = {}, nil, nil
    hovered, why = pcall(gear.scripts.OnEnter, gear)
    check(hovered and W.tip == nil and W.tipLines and W.tipLines[1][1] == "Tank Set",
        "a set that is gone has its name for a tooltip, and no error: " .. tostring(why or (W.tipLines
        and W.tipLines[1][1])))
    W.gearSets = sets
    check(gear:GetAttribute("type") == "macro" and gear:GetAttribute("macrotext") == "/equipset Tank Set",
        "a click puts it on, as /equipset does: " .. tostring(gear:GetAttribute("macrotext")))
    C_EquipmentSet.PickupEquipmentSet(1)
    PlaceAction(5)
    check(GetActionInfo(5) == "equipmentset", "a gear set set on a bar is kept there as the game keeps it")
    C_ToyBox.PickupToyBoxItem(289439)
    drop("ActionButton5")
    check(shows("ActionButton5") == "equipmentset:Heal Set item:289439" and #W.errors == errors,
        "a gear set on a bar button leads a flyout: " .. shows("ActionButton5"))
    local _, unit5 = F16.At("ActionButton5")
    F16.CarryOff(unit5, 2)
    PickupAction(5)
    check(W.cursor and W.cursor[1] == "equipmentset" and W.cursor[2] == "Heal Set", "a gear set picked off a bar is carried as one")
    drop("ActionButton10")
    check(shows("ActionButton10"):find("equipmentset:Heal Set", 1, true) ~= nil and W.cursor == nil,
        "and goes in as from the equipment manager: " .. shows("ActionButton10"))
    -- 7. Transmog outfits: cursor "outfit" and its number; put on by the "outfit" action and list place.
    W.outfits = { { id = 3, name = "Town", icon = 6001, index = 1 }, { id = 7, name = "Raid", icon = 6002, index = 2 } }
    errors = #W.errors
    C_TransmogOutfitInfo.PickupOutfit(7)
    check(W.cursor and W.cursor[1] == "outfit" and W.cursor[2] == 7, "an outfit picked up is carried by its number")
    check(drop("ActionButton11") and W.cursor == nil, "an outfit: the plus stands for it and takes it")
    check(shows("ActionButton11") == "item:280740 item:289439 battlepet:" .. PET .. " equipmentset:Tank Set outfit:7"
        and #W.errors == errors, "it shows in the flyout: " .. shows("ActionButton11"))
    local worn = icon("ActionButton11", "outfit", 7)
    W.tip = nil
    worn.scripts.OnEnter(worn)
    check(W.tip and W.tip.outfit == 7 and worn.icon.texture == 6002, "its tooltip is the outfit's, and its picture")
    check(worn:GetAttribute("type") == "outfit" and worn:GetAttribute("outfit-index") == 2
        and worn:GetAttribute("action") == nil and worn:GetAttribute("macrotext") == nil,
        "a click puts it on by the game's own action for an outfit, by its place in the list: "
        .. tostring(worn:GetAttribute("type")) .. " " .. tostring(worn:GetAttribute("outfit-index")))
    check(worn.icon.color == nil or worn.icon.color[1] == 1, "in color while the game has it switched on")
    -- the sweep of the game's own spell for putting an outfit on, as its rows in the Transmogrify window show it
    local _, unit11 = F16.At("ActionButton11")
    F16.Show(unit11.index)
    W.cooling[9802] = { startTime = 100, duration = 30, isActive = true, modRate = 1 }
    fire("SPELL_UPDATE_COOLDOWN")
    drawn()
    gear = icon("ActionButton11", "equipmentset", "Tank Set")
    check(worn.cooldown.sweep and worn.cooldown.sweep[2] == 30 and gear.cooldown.sweep == nil,
        "putting an outfit on sweeps the outfit's icon, and no other kind's")
    W.cooling[9802] = nil
    fire("SPELL_UPDATE_COOLDOWN")
    drawn()
    check(worn.cooldown.sweep == nil, "and the sweep ends with the spell's")
    F16.Shut()
    -- switched off by the game (all but its own during a transmog event of the game's): gray
    W.outfits[2].off = true
    F16.Apply()
    flushAll()
    worn = icon("ActionButton11", "outfit", 7)
    check(worn.icon.color ~= nil and worn.icon.color[1] < 1, "gray where the game has it switched off")
    W.outfits[2].off = nil
    -- given another place in the list and another picture: the icon follows at once
    W.outfits[2].index, W.outfits[2].icon = 5, 6009
    fire("TRANSMOG_OUTFITS_CHANGED")
    flushAll()
    worn = icon("ActionButton11", "outfit", 7)
    check(worn:GetAttribute("outfit-index") == 5 and worn.icon.texture == 6009
        and (worn.icon.color == nil or worn.icon.color[1] == 1),
        "an outfit moved in the list or given another picture: its icon follows, and puts on the same outfit")
    -- on a bar: kept as the game keeps it, leads a flyout, and is carried off the bar as from the window
    C_TransmogOutfitInfo.PickupOutfit(3)
    PlaceAction(6)
    check(GetActionInfo(6) == "outfit", "an outfit set on a bar is kept there as the game keeps it")
    C_ToyBox.PickupToyBoxItem(289439)
    drop("ActionButton6")
    check(shows("ActionButton6") == "outfit:3 item:289439" and #W.errors == errors,
        "an outfit on a bar button leads a flyout: " .. shows("ActionButton6"))
    local _, unit6 = F16.At("ActionButton6")
    F16.CarryOff(unit6, 2)
    PickupAction(6)
    check(W.cursor and W.cursor[1] == "outfit" and W.cursor[2] == 3, "an outfit picked off a bar is carried as one")
    drop("ActionButton10")
    check(shows("ActionButton10"):find("outfit:3", 1, true) ~= nil and W.cursor == nil,
        "and goes in as from the Transmogrify window: " .. shows("ActionButton10"))
    -- the game's Show Equipped Gear, which it carries as the outfit numbered 0: a spell by name, picture and
    -- tooltip, and the game's action told to clear
    C_TransmogOutfitInfo.PickupOutfit(0)
    check(drop("ActionButton11") and W.cursor == nil, "Show Equipped Gear: the plus stands for it and takes it")
    local bare = icon("ActionButton11", "outfit", 0)
    W.tip = nil
    if bare then bare.scripts.OnEnter(bare) end
    check(bare and W.tip and W.tip.id == 9801 and bare.icon.texture == 9801,
        "its tooltip and its picture are its spell's")
    check(bare and bare:GetAttribute("type") == "outfit" and bare:GetAttribute("action") == "clear"
        and bare:GetAttribute("outfit-index") == nil, "a click shows the gear worn, by the game's own action")
    -- on a bar, whatever the slot says it holds: the game's own word that it is Show Equipped Gear is asked
    for _, says in ipairs({ { "outfit", 0 }, { "spell", 9801 } }) do
        W.bareGear = says
        C_TransmogOutfitInfo.PickupOutfit(0)
        PlaceAction(4)
        C_ToyBox.PickupToyBoxItem(289439)
        drop("ActionButton4")
        check(shows("ActionButton4") == "outfit:0 item:289439" and #W.errors == errors,
            "Show Equipped Gear on a bar button (the slot saying " .. says[1] .. ") leads a flyout: "
            .. shows("ActionButton4"))
        local _, unit4 = F16.At("ActionButton4")
        F16.CarryOff(unit4, 2)
        W.cursor = nil
        PickupAction(4)
        check(W.cursor and W.cursor[1] == "outfit" and W.cursor[2] == 0, "and is carried off the bar as itself")
        W.cursor = nil
    end
    W.bareGear = nil
    -- taken off, an icon that held an outfit keeps nothing of it for what it holds next
    _, unit11 = F16.At("ActionButton11")
    for i = #unit11.flyout.entries, 1, -1 do
        if unit11.flyout.entries[i].kind == "outfit" then F16.CarryOff(unit11, i) end
    end
    W.cursor = nil
    flushAll()
    _, unit11 = F16.At("ActionButton11")
    local clean = true
    for _, frame in ipairs(unit11.entries) do
        if frame:GetAttribute("outfit-index") ~= nil or frame:GetAttribute("action") ~= nil then clean = false end
    end
    check(clean and shows("ActionButton11") == "item:280740 item:289439 battlepet:" .. PET .. " equipmentset:Tank Set",
        "the outfits taken off again, no icon of the flyout keeps an outfit's action: " .. shows("ActionButton11"))
    -- an outfit of another character's is nothing this one has: no plus takes it
    W.cursor = { "outfit", 99 }
    drop("ActionButton9")
    check(W.errors[#W.errors] == "Only spells, items, toys, mounts and macros go in a flyout.",
        "an outfit the game knows nothing of is refused, in red: " .. tostring(W.errors[#W.errors]))
    W.cursor = nil
    C_TransmogOutfitInfo.PickupOutfit(7)
    drop("ActionButton9")

    -- in combat: a toy lifted out comes onto the cursor as the item the game picks up from the Toy Box, and
    -- dropped on the arrow goes back in as a toy; a mount stays where it is
    W.combat = true
    fire("PLAYER_REGEN_DISABLED")
    flushAll()
    _, unit9 = F16.At("ActionButton9")
    toy = icon("ActionButton9", "item", 280740)
    DragOff(toy)
    check(W.cursor and W.cursor[1] == "item" and W.cursor[2] == 280740, "in combat a toy dragged out is on the cursor")
    DropOn(unit9.opener)
    local back
    for _, frame in ipairs(unit9.entries) do
        if frame:IsShown() and frame:GetAttribute("ffmark") == "item:280740" then back = frame end
    end
    check(back and back:GetAttribute("type") == "toy" and W.cursor == nil,
        "dropped on the arrow it goes back in, used as a toy")
    horse = icon("ActionButton9", "mount", 3111)
    DragOff(horse)
    check(W.cursor == nil and horse:IsShown(), "a mount stays in its flyout in combat")
    W.cursor = { "equipmentset", "Tank Set" }
    DropOn(unit9.opener)
    check(W.errors[#W.errors] == "Mounts, pets, gear sets, and outfits go in a flyout out of combat."
        and W.cursor ~= nil, "a gear set dropped on the arrow in a fight is refused in red, and stays on the cursor")
    W.cursor = nil
    worn = icon("ActionButton9", "outfit", 7)
    DragOff(worn)
    check(W.cursor == nil and worn:IsShown(), "an outfit stays in its flyout in combat")
    errors = #W.errors
    W.cursor = { "outfit", 3 }
    DropOn(unit9.opener)
    check(#W.errors == errors + 1 and W.cursor ~= nil
        and W.errors[#W.errors] == "Mounts, pets, gear sets, and outfits go in a flyout out of combat.",
        "an outfit dropped on the arrow in a fight is refused in red, and stays on the cursor")
    W.cursor = nil
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    flushAll()
end

print("a hint at the foot of a flyout's bar button tooltip, and one box for every hint, for the whole account")
do
    -- Gray tooltip hint on flyout buttons, hideable; RB in Edit Flyout for the controller.
    login("Player-1-0000000K")
    local F17 = NS.Flyouts
    stack("ActionButton1", 501)
    flushAll()
    local button = W.frames.ActionButton1
    local function tip(frame, slot)
        W.tipLines = nil
        GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
        GameTooltip:SetAction(slot)
        return W.tipLines or {}
    end
    local function has(lines, text)
        for _, line in ipairs(lines) do
            if line[1] == text then return line end
        end
    end
    local lines = tip(button, 1)
    local hint = has(lines, NS.Icon.HINT.mouse)
    check(hint ~= nil and hint[2] == 0.6 and hint[3] == 0.6 and hint[4] == 0.6 and has(lines, NS.Icon.HINT.off) ~= nil,
        "a flyout's bar button tooltip ends with the hint in gray, and how to turn hints off")
    check(hint ~= nil and hint[1] == "Right-click to change what this button shows.",
        "it says what a right-click changes, in as few words as he cut it to: " .. tostring(hint and hint[1]))
    check(has(tip(W.frames.ActionButton2, 2), NS.Icon.HINT.mouse) == nil, "a bar button with no flyout has no hint")
    W.combat = true
    check(has(tip(button, 1), NS.Icon.HINT.mouse) ~= nil, "in a fight the hint is there too: the window opens in one as out of one")
    W.combat = false
    -- an icon of the flyout has its own hint, drawn by the addon itself
    local function iconSays()
        local _, unit = F17.At("ActionButton1")
        F17.Show(unit.index)
        W.tipLines = nil
        local icon = unit.entries[2]
        icon.scripts.OnEnter(icon)
        local said = {}
        for _, line in ipairs(W.tipLines or {}) do said[#said + 1] = tostring(line[1]) end
        F17.Shut()
        return table.concat(said, " | ")
    end
    check(iconSays():find("to move it", 1, true) ~= nil, "an icon of the flyout ends with its own hint: " .. iconSays())
    -- in a fight too: an icon is moved and taken off in one as out of one
    do
        local _, unit = F17.At("ActionButton1")
        F17.Show(unit.index)
        W.combat = true
        W.tipLines = nil
        local icon = unit.entries[2]
        icon.scripts.OnEnter(icon)
        local said = {}
        for _, line in ipairs(W.tipLines or {}) do said[#said + 1] = tostring(line[1]) end
        W.combat = false
        F17.Shut()
        check(table.concat(said, " | "):find("to move it", 1, true) ~= nil, "in a fight an icon of the flyout ends with its hint too")
    end
    -- the box under General
    NS.ProfileUI.Build()
    NS.Arrange.Refresh()
    local box = NS.ProfileUI.panel.arrange.hints
    check(box ~= nil and box:GetChecked(), "Show hints in tooltips is under General, ticked")
    box.checked = false
    box.scripts.OnClick(box)
    check(not NS.Profiles.Hints() and has(tip(button, 1), NS.Icon.HINT.mouse) == nil,
        "unticked, the bar button's tooltip has no hint")
    check(not iconSays():find("to move it", 1, true), "nor does an icon of the flyout")
    -- for the whole account: another character finds them off too
    login("Player-1-0000000L")
    check(not NS.Profiles.Hints(), "another character finds them off too: they are the account's, not a profile's")
    NS.Profiles.SetHints(true)
end

print("an update: once for the account, a line in chat with the addon's icon and name, and what changed")
do
    -- Once per account after an update: a chat line with icon and name, and a What's New link.
    -- Each login loads the addon afresh: its parts are read from NS after each one.
    local version = NS.Welcome.Version()
    check(version:match("^%d+%.%d+%.%d+$") ~= nil, "the version in use is the toc's: " .. version)
    local function thanks()
        local n, last = 0, nil
        for _, line in ipairs(W.chat) do
            if line:find("Thanks for updating", 1, true) then n, last = n + 1, line end
        end
        return n, last
    end
    -- what CHANGELOG.md says, read here as the window's words are written (tools/changes.py)
    local function changelog()
        local entries, entry, part = {}, nil, nil
        for line in io.lines("CHANGELOG.md") do
            line = line:gsub("\r$", "")
            local v, d = line:match("^## %[([^%]]+)%] %- (%S+)")
            if v then
                entry = { version = v, date = d, parts = {} }
                entries[#entries + 1] = entry
                part = nil
            elseif line:match("^### ") and entry then
                part = { name = line:match("^### (.+)$"), items = {} }
                entry.parts[#entry.parts + 1] = part
            elseif line:match("^%- ") and part then
                part.items[#part.items + 1] = (line:match("^%- (.+)$"):gsub("`", ""))
            end
        end
        return entries
    end
    local same = true
    local log, kept = changelog(), NS.Welcome.CHANGES or {}
    if #log ~= #kept then same = false end
    for i, entry in ipairs(log) do
        local k = kept[i]
        if not (k and k.version == entry.version and k.date == entry.date and #k.parts == #entry.parts) then
            same = false
        else
            for j, part in ipairs(entry.parts) do
                local kp = k.parts[j]
                if not (kp and kp.name == part.name and #kp.items == #part.items) then
                    same = false
                else
                    for n, item in ipairs(part.items) do
                        if kp.items[n] ~= item then same = false end
                    end
                end
            end
        end
    end
    check(same and #kept > 0, ("what the window says of each version is CHANGELOG.md's, word for word (%d versions): "
        .. "else python3 tools/changes.py"):format(#kept))

    -- someone who has had the addon a while (its first window seen) logs in with this version, after 1.1.4
    FallensFlyoutsDB.welcome = NS.Welcome.DONE
    FallensFlyoutsDB.seenVersion = "1.1.4"
    login("Player-1-0000000U")
    local n, line = thanks()
    check(n == 1 and line:find("|TInterface\\AddOns\\FallensFlyouts\\media\\icon:16:16|t Thanks for updating "
        .. "Fallen's Flyouts to v" .. version .. ".", 1, true) == 1,
        "the line in chat: the addon's icon, then thanks for updating Fallen's Flyouts to this version: " .. tostring(line))
    check(line:find("|Haddon:FallensFlyouts:changes:1.1.4:|h|cff71d5ff[Here]|r|h's what changed.", 1, true) ~= nil,
        "and [Here]'s what changed, [Here] a link that knows the version seen last")
    check(FallensFlyoutsDB.seenVersion == version, "the version is seen now")
    login("Player-1-0000000V")
    check(thanks() == 0, "the next login, on any character, says nothing: once for the account")
    -- the link clicked: the window, with what changed after 1.1.4 up to this version
    EventRegistry:TriggerEvent("SetItemRef", "addon:FallensFlyouts:changes:1.1.4", "[Here]", "LeftButton")
    local Welcome = NS.Welcome
    local news = Welcome.News()
    local text = Welcome.NewsText()
    local wanted = Welcome.Since("1.1.4")
    local all = #wanted > 0
    for _, entry in ipairs(wanted) do
        if not text:find("v" .. entry.version, 1, true) or not text:find(entry.parts[1].items[1], 1, true) then all = false end
    end
    check(news ~= nil and news:IsShown() and all and not text:find("v1.1.4", 1, true),
        ("the link opens a window of what changed after 1.1.4 up to this version (%d versions)"):format(#wanted))
    for _, entry in ipairs(Welcome.CHANGES) do
        if Welcome.Newer(entry.version, version) then
            check(not text:find("v" .. entry.version .. "|", 1, true), "and nothing of a version still to come: " .. entry.version)
        end
    end
    -- An update from the previous release shows each new line once, in order.
    if #kept >= 2 and version == kept[1].version then
        local before = kept[2].version
        Welcome.ShowChanges(before)
        flushAll()
        local seen, at, complete = Welcome.NewsText(), 1, true
        for _, part in ipairs(kept[1].parts) do
            for _, bullet in ipairs(part.items) do
                local pos, last = seen:find(bullet, at, true)
                if not pos or seen:find(bullet, last + 1, true) then
                    complete = false
                else
                    at = last + 1
                end
            end
        end
        check(complete and #Welcome.Since(before) == 1 and not seen:find("v" .. before .. "|", 1, true),
            "updating from " .. before .. " shows just " .. version .. ", every change once and in order")
    end
    -- What's New sizes to its content up to its height, then scrolls; its ground is opaque.
    -- A version of a single line (1.1.2): a few lines whatever the version in use.
    Welcome.ShowChanges("1.1.1", "1.1.2")
    flushAll()
    local short, listed = news.h, news.page.content.h
    check(short ~= nil and short < Welcome.NEWS_H and listed == short - Welcome.NEWS_AROUND,
        ("a few lines, it is as high as they need (%s), the list just as high as its room: nothing to scroll"):format(
            tostring(short)))
    -- What's New is a list, not a paragraph.
    local item
    for k, mark in ipairs(news.marks) do
        if mark.shown ~= false and news.rows[k].shown ~= false and not item then item = k end
    end
    check(item ~= nil and news.marks[item].text == "-" and news.rows[item].point[4] > news.rows[1].point[4]
        and news.marks[item].point[5] == news.rows[item].point[5],
        "a list: each line has its marker, its words indented past it, wrapping under their own start")
    check(news.okay.point[1] == "BOTTOM" and news.okay.point[4] == 0, "Okay stands in the middle of its row")
    Welcome.ShowChanges("0.0.1")
    flushAll()
    check(news.h == Welcome.NEWS_H and news.page.content.h > news.h - Welcome.NEWS_AROUND,
        ("many lines, it stops at its height and they scroll (%s)"):format(tostring(news.h)))
    check(news.ground ~= nil, "its ground is opaque, under the game's panel art")
    -- A line can name a version the toc does not say yet (a dev preview).
    W.chat = {}
    local newest, before = Welcome.CHANGES[1].version, Welcome.CHANGES[2].version
    Welcome.Announce(before, newest)
    local said = W.chat[#W.chat] or ""
    check(said:find("updating Fallen's Flyouts to v" .. newest .. ".", 1, true) ~= nil
        and said:find("changes:" .. before .. ":" .. newest .. "|h", 1, true) ~= nil,
        "the dev preview's line names the newest version in the changelog: " .. said)
    EventRegistry:TriggerEvent("SetItemRef", "addon:FallensFlyouts:changes:" .. before .. ":" .. newest, "[Here]", "LeftButton")
    check(Welcome.NewsText():find(Welcome.CHANGES[1].parts[1].items[1], 1, true) ~= nil
        and not Welcome.NewsText():find("v" .. before, 1, true),
        "and its link opens what changed in that version, though the toc says " .. version)
    news.okay.scripts.OnClick(news.okay)
    check(not news:IsShown(), "Okay closes it")
    -- someone who had it before there was such a line: the version in use's changes
    FallensFlyoutsDB.seenVersion = nil
    login("Player-1-0000000U")
    n, line = thanks()
    check(n == 1 and line:find("|Haddon:FallensFlyouts:changes::|h", 1, true) ~= nil and FallensFlyoutsDB.seenVersion == version,
        "one who had the addon before this line was there is thanked too")
    check(#NS.Welcome.Since(nil) == 1 and NS.Welcome.Since(nil)[1].version == version, "and shown this version's changes")
    -- someone new: their welcome, and no thanks
    local saved = FallensFlyoutsDB
    FallensFlyoutsDB = nil
    login("Player-1-0000000N")
    check(thanks() == 0 and FallensFlyoutsDB.welcome == NS.Welcome.OWED and FallensFlyoutsDB.seenVersion == version,
        "someone new gets the welcome and no thanks, and this version is seen")
    FallensFlyoutsDB = saved
    login("Player-1-0000000U")
end

print("the Feedback page: a filled-in issue link, What's New, and the status report (/ff status)")
do
    -- Feedback page: status, bug report and idea, reachable by controller.
    local FB = NS.FeedbackUI
    stack("ActionButton1", 501)
    stack("ActionButton1", 502)
    flushAll()
    local at = {}
    for i, sub in ipairs(W.subcategories or {}) do at[sub.frame] = i end
    check(at[FB.panel] ~= nil and at[NS.ControllerUI.panel] ~= nil and at[NS.LibraryUI.panel] ~= nil
        and at[FB.panel] > at[NS.ControllerUI.panel] and at[NS.ControllerUI.panel] > at[NS.LibraryUI.panel]
        and FB.panel.name == "Feedback", "a page of its own named Feedback, listed after Your Flyouts and Controller")
    FB.panel:Show()
    FB.panel.scripts.OnShow(FB.panel)
    flushAll()
    local page = FB.panel
    check(page.bug.template == "UIPanelButtonTemplate" and page.idea.template == "UIPanelButtonTemplate"
        and page.news.template == "UIPanelButtonTemplate" and page.select.template == "UIPanelButtonTemplate",
        "every part of it is a button of the game's own, which a controller's cursor reaches")
    local status = page.status:GetText() or ""
    local version = NS.Welcome.Version()
    check(status:find("Fallen's Flyouts " .. version, 1, true) == 1 and status:find("Client: ", 1, true) ~= nil
        and status:find("Input: ", 1, true) ~= nil and status:find("Settings changed: ", 1, true) ~= nil
        and status:find("Other addons on (", 1, true) ~= nil,
        "the status report: the version, the client, the input, the settings changed, the other addons")
    check(status:find("    ActionButton1: led by spell 101; 3 icons (spell 3)", 1, true) ~= nil,
        "and a line for each flyout: its button, what leads it, what it holds: " .. status)
    local me = tostring(GetUnitName("player"))
    check(not status:find(me, 1, true) and not status:find(NS.Profiles.Own(), 1, true)
        and not status:find("Player-", 1, true), "with nothing of who the player is: no name, no realm, no id")
    fire("ADDON_ACTION_BLOCKED", "FallensFlyouts", "PickupAction()")
    fire("ADDON_ACTION_BLOCKED", "SomeoneElse", "CastSpellByName()")
    FB.Refresh()
    status = page.status:GetText()
    check(status:find("blocked PickupAction()", 1, true) ~= nil and not status:find("CastSpellByName", 1, true),
        "what the game kept this addon from doing this session, and nothing of another's")
    page.bug.scripts.OnClick(page.bug)
    local url = page.link:GetText() or ""
    check(page.link:IsShown() and page.copy:IsShown() and url:find(
        "https://github.com/fallenguards/fallens-flyouts/issues/new?template=bug_report.yml&details=", 1, true) == 1,
        "Report a Bug: a link to a new bug report, in a box ready to copy: " .. url:sub(1, 120))
    local details = url:match("&details=(.*)$"):gsub("+", " "):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
    -- The bug link carries the status in its details.
    check((details:gsub("\r\n", "\n")) == page.status:GetText()
        and details:find("    ActionButton1: led by spell 101", 1, true) ~= nil
        and not details:find("Left out", 1, true) and not details:find(me, 1, true) and #url <= 6000,
        "its Details from the addon box filled with the whole status, word for word, nothing of who: " .. #url)
    -- a very large setup: as much as a link GitHub opens holds, and what it left out said
    local many = {}
    for n = 1, 400 do
        local name = ("SomeAddonWithAVeryLongName%03d"):format(n)
        many[#many + 1] = name
        installed[name], W.loaded[name] = true, true
    end
    page.bug.scripts.OnClick(page.bug)
    url = page.link:GetText() or ""
    details = url:match("&details=(.*)$"):gsub("+", " "):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
    check(#url <= 6000 and details:find("    ActionButton1: led by spell 101", 1, true) ~= nil
        and details:find("Other addons on (400): ", 1, true) ~= nil and details:find("Left out of this link for its length: "
        .. "some of the other addons. /ff status in the game shows all of it.", 1, true) ~= nil,
        "with 400 addons on, the link stays short enough for GitHub to open, the flyouts' lines kept, and says "
        .. "what it left out: " .. #url)
    local least = NS.FeedbackUI.Text("flyouts")
    check(not least:find("    ActionButton1:", 1, true) and least:find("the line of each flyout and some of the other "
        .. "addons", 1, true) ~= nil, "and past that the flyouts' lines go too, and it says so")
    FB.Refresh()
    check(not page.status:GetText():find("Left out", 1, true) and page.status:GetText():find("SomeAddonWithAVeryLongName400", 1, true),
        "the Status on the page itself always has all of it")
    for _, name in ipairs(many) do installed[name], W.loaded[name] = nil, nil end
    FB.Refresh()
    page.idea.scripts.OnClick(page.idea)
    check(page.link:GetText():find("?template=feature_request.yml&details=", 1, true) ~= nil, "Suggest an Idea: the idea form")
    -- Every Feedback button's tooltip has a title.
    local titled = true
    for _, key in ipairs({ "bug", "idea", "news" }) do
        local button = page[key]
        local ok = pcall(button.scripts.OnEnter, button)
        titled = titled and ok and W.tipLines[1][1] == button:GetText()
    end
    check(titled, "each button's tooltip has its name for a title")
    page.news.scripts.OnClick(page.news)
    check(NS.Welcome.News() ~= nil and NS.Welcome.News():IsShown(), "What's New opens what changed in this version")
    NS.Welcome.News():Hide()
    page.select.scripts.OnClick(page.select)
    check(page.status:HasFocus() and page.status.highlighted == true, "Select All picks the whole report, to copy")
    -- /ff feedback opens the page
    W.opened = nil
    SlashCmdList.FALLENSFLYOUTS("feedback")
    check(W.opened ~= nil and W.opened == FB.category:GetID(), "/ff feedback opens the Feedback page")
    W.combat = true
    W.opened = nil
    SlashCmdList.FALLENSFLYOUTS("feedback")
    check(W.opened == nil and W.errors[#W.errors] == "The options open out of a fight.", "not in a fight, saying so")
    W.combat = false
    page:Hide()
    -- /ff status shows a window with the text selected for copying.
    W.opened = nil
    SlashCmdList.FALLENSFLYOUTS("status")
    local win = W.frames.FallensFlyoutsStatus
    check(win ~= nil and win:IsShown() and W.opened == nil and win.template == "DefaultPanelFlatTemplate"
        and win.box:GetText() == FB.Text(false) and win.box:HasFocus() and win.box.highlighted == true
        and win.how.text == "Press Ctrl+C to copy it, then paste it into your report. Nothing in it says who you are."
        and win.select.template == "UIPanelButtonTemplate" and win.okay.template == "UIPanelButtonTemplate"
        and (win.box:GetText()):find("Fallen's Flyouts " .. NS.Welcome.Version(), 1, true) == 1,
        "/ff status: the report in a window at once, every word of it picked, ready for Ctrl+C, no options page opened")
    win.box.scripts.OnTextChanged(win.box, true)
    local kept = win.box:GetText() == FB.Text(false)
    win.box.scripts.OnEscapePressed(win.box)
    local gone = not win:IsShown()
    W.combat = true
    SlashCmdList.FALLENSFLYOUTS("status")
    local inFight = win:IsShown() and win.box:HasFocus()
    W.combat = false
    win.okay.scripts.OnClick(win.okay)
    check(kept and gone and inFight and not win:IsShown(), "typing in it changes nothing; Escape in it puts it away; "
        .. "in a fight it shows all the same; Close puts it away")
end

print("the keys of every flyout's spots, in the addon's settings above each flyout's own")
do
    -- Default flyout binds on the settings page, above each flyout's own.
    login("Player-1-0000000E")
    local F15 = NS.Flyouts
    stack("ActionButton1", 501)
    stack("ActionButton1", 502)
    rebound()
    flushAll()
    NS.ProfileUI.Build()
    NS.KeysUI.Build()
    NS.Arrange.Refresh()
    local w = NS.ProfileUI.panel.arrange
    local every = w.every
    check(every ~= nil and every:IsShown() and every.text.text == "Default flyout binds" and every.points[1][2] == w.keysWait,
        "a Default flyout binds bar stands first, above each flyout's own")
    -- Default binds set apart: no picture, its name in place of one, a divider and heading under it.
    local split, first = w.split, w.banners[1]
    check(not every.icon:IsShown() and every.text.point[1] == "LEFT" and first.icon.point[1] == "LEFT"
        and every.text.point[2] == first.icon.point[2] and every.text.point[3] == first.icon.point[3]
        and #every.text.points == 1 and first.icon:IsShown() and first.icon.texture ~= nil,
        "it has no picture, its name where a flyout's picture stands; a flyout's bar has its picture")
    check(split ~= nil and split:IsShown() and split.points[1][2] == every and split.points[1][5] < -8
        and split.line.atlas == "Options_HorizontalDivider" and split.line.h == 2
        and split.text.text == "Your flyouts" and first.points[1][2] == split,
        "under it a line of the game's and the heading Your flyouts, and the flyouts' bars under those")
    every.scripts.OnClick(every)
    check(NS.Arrange.KeysOpen("every") and split.points[1][2] == every.rows[12] and first.points[1][2] == split,
        "a press opens it, the line and the flyouts' bars under its last row")
    local row = every.rows[1]
    check(row ~= nil and row:IsShown() and row.label.text == "Spot 1" and row.key.text == "1"
        and every.rows[12] and every.rows[12].label.text == "Spot 12" and every.rows[12].key.text == "=",
        "twelve rows, one for each spot, each with its key: the usual 1 to =, with none set")
    -- a new key for spot 1
    row.key.scripts.OnClick(row.key, "LeftButton")
    check(NS.Keys.Waiting() ~= nil and NS.Keys.Waiting().spot and row.key.text == "Press a key"
        and w.keysWait.text == "Press a key for spot 1 of every flyout. Escape leaves it as it is.",
        "a click waits for the next key pressed, and the line under the words says so")
    local box = W.focus
    W.base.T = nil
    box.scripts.OnKeyDown(box, "T")
    check(GetBindingAction("T") == "FALLENSFLYOUTS_PICK1" and W.saves ~= nil and NS.Keys.Waiting() == nil
        and every.rows[1].key.text == "T", "T pressed: spot 1 of every flyout is T now, kept as the game keeps its keys")
    -- the open flyout's keys are read again at the addon's next pass, as after the game's own key menu
    rebound()
    tap("1")
    tap("T")
    check(W.casts[#W.casts] == "spell:101", "an open flyout's first icon is picked with T: " .. tostring(W.casts[#W.casts]))
    -- a key that did something else: taken from it, said in red
    W.base.Y = "TOGGLEWORLDMAP"
    BINDING_NAME_TOGGLEWORLDMAP = "World Map"
    every.rows[2].key.scripts.OnClick(every.rows[2].key, "LeftButton")
    box = W.focus
    box.scripts.OnKeyDown(box, "Y")
    check(GetBindingAction("Y") == "FALLENSFLYOUTS_PICK2" and W.errors[#W.errors] == "Y did World Map: it picks spot 2 of every flyout now.",
        "a key that did something else is taken from it, as the game's key menu does, and said in red: "
            .. tostring(W.errors[#W.errors]))
    -- right-click: the usual key back
    every.rows[1].key.scripts.OnClick(every.rows[1].key, "RightButton")
    check((GetBindingAction("T") or "") == "" and GetBindingKey("FALLENSFLYOUTS_PICK1") == nil and every.rows[1].key.text == "1",
        "right-click: spot 1 has its usual key again, and T does nothing in the game's keys")
    every.rows[2].key.scripts.OnClick(every.rows[2].key, "RightButton")
    W.base.Y = "TOGGLEWORLDMAP"
    -- in a fight nothing changes
    W.combat = true
    every.rows[3].key.scripts.OnClick(every.rows[3].key, "LeftButton")
    check(NS.Keys.Waiting() == nil and W.errors[#W.errors] == F15.TEXT.fight, "in a fight it waits for no key")
    W.combat = false
    -- the game's key menu sends people here
    check(PREFACE_FALLENSFLYOUTS_ONE == "All flyout keys, these and the keys of one flyout, are in the addon's settings: /ff.",
        "the game's key menu says every flyout key is in the addon's settings, in words a player knows")
    every.scripts.OnClick(every)
end

print("the plus stands in its button's layer: over windows only while the game lifts the bars")
do
    -- A carried item leaves the bars under windows and a spell lifts them; the plus follows.
    local Drop = NS.Drop
    W.cursor = { "item", 6948, "link" }
    fire("CURSOR_CHANGED")
    flushAll()
    local tab = tabOf("ActionButton1")
    local button = W.frames.ActionButton1
    check(tab ~= nil and tab:IsShown() and tab:GetFrameStrata() == button:GetFrameStrata() and tab:GetFrameStrata() ~= "TOOLTIP"
        and tab:GetFrameLevel() == button:GetFrameLevel() + Drop.OVER,
        "an item carried: the plus stands just over its button, in its layer, under any window over the bar ("
            .. tostring(tab and tab:GetFrameStrata()) .. ")")
    W.cursor = { "spell", 7, "spell", 503, 503 }
    fire("CURSOR_CHANGED")
    flushAll()
    tab.scripts.OnUpdate(tab, 0.2)
    check(button:GetFrameStrata() == "TOOLTIP" and tab:GetFrameStrata() == "TOOLTIP" and tab:GetFrameLevel() == Drop.LEVEL,
        "a spell carried, the game lifts its bars to the top layer, and the plus goes with them, over every bar")
    W.cursor = nil
    fire("CURSOR_CHANGED")
    flushAll()
end

print("a mage's portals and teleports: preset flyouts of the ones known")
do
    -- Mage portals and teleports, read from the game's own flyouts, one per faction.
    local Auto = NS.Auto
    W.side = "Horde"
    W.gameFlyouts = {
        [248] = { name = "Portal", spells = { 11419, 11416, 10059 } },
        [249] = { name = "Portal", spells = { 11417, 11420, 11418 } },
        [250] = { name = "Teleport", spells = { 3565, 3562, 3561, 1297659 } },
        [251] = { name = "Teleport", spells = { 3567, 3566, 3563, 1297659 } },
    }
    W.knownSpells = { [3567] = true, [3563] = true, [1297659] = true, [11417] = true }
    -- the tests before filled the macro list: room for this one's, the list put back after
    local macros = W.macros
    W.macros = {}
    local function said(list)
        local out = {}
        for i, entry in ipairs(list or {}) do out[i] = entry.kind .. " " .. entry.id end
        return table.concat(out, ", ")
    end
    check(said(Auto.Entries("teleports")) == "spell 3567, spell 3563, spell 1297659",
        "Teleports holds the teleports this mage knows, in the game's order, Dalaran once: "
            .. said(Auto.Entries("teleports")))
    check(said(Auto.Entries("portals")) == "spell 11417", "and Portals the portals: " .. said(Auto.Entries("portals")))
    local shown = {}
    for _, kind in ipairs(Auto.Shown()) do shown[kind.id] = kind end
    check(shown.portals ~= nil and shown.teleports ~= nil and shown.teleports.icon == 3567 and shown.portals.icon == 11417,
        "a mage is offered both, each with the icon of the first it holds")
    W.cursor = nil
    check(Auto.Pick("portals") == true and W.cursor ~= nil and W.cursor[2] == "Portals",
        "Portals is picked up as its macro, to go on a bar")
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    local portals
    for _, flyout in ipairs(NS.Flyouts.List()) do
        if flyout.auto == "portals" then portals = flyout end
    end
    W.knownSpells[11418] = true
    fire("SPELLS_CHANGED")
    flushAll()
    check(portals ~= nil and said(portals.entries) == "spell 11417, spell 11418",
        "a portal learned joins its flyout: " .. said(portals and portals.entries))
    -- a mix of the player's own may hold them, and takes its icon from them
    local mixed = Auto.Mix({ "teleports", "portals" })
    check(mixed ~= nil and mixed.icon == 3567 and said(Auto.Entries(mixed.id)) == "spell 3567, spell 3563, spell 1297659, "
        .. "spell 11417, spell 11418", "a flyout of your own can hold both, in the order ticked: "
        .. said(mixed and Auto.Entries(mixed.id)))
    if mixed then Auto.Unmix(mixed.id) end
    -- anyone else is not offered them, nor can pick one up from chat
    local was = UnitClass
    UnitClass = function() return "Warrior", "WARRIOR" end
    local offered = {}
    for _, kind in ipairs(Auto.Shown()) do offered[kind.id] = true end
    W.cursor = nil
    check(not offered.portals and not offered.teleports and offered.food and Auto.Pick("teleports") == false
        and W.cursor == nil, "a warrior is offered neither, and /ff teleports picks nothing up")
    UnitClass = was
    if portals then NS.Flyouts.Forget(portals, "x") end
    pcall(DeleteMacro, "Portals")
    W.macros = macros
    W.gameFlyouts, W.knownSpells, W.side = nil, nil, nil
    flushAll()
end

print("a preset's macro on a bar with no flyout of its kind in the profile: its flyout is made for it")
do
    -- A kind's macro on a bar on another character gets its flyout made there.
    local F = NS.Flyouts
    local hadPlaced, hadBags, hadItems, hadLevel, macros = W.placed, W.bags, W.items, W.level, W.macros
    W.placed = W.placed or {}
    W.level = 10
    W.items = {
        [4540] = { sub = 5, level = 5 }, [159] = { sub = 5, drink = true, level = 5 }, [1251] = { sub = 7, level = 5 },
    }
    W.bags = { 4540, 159, 1251 }
    -- the account's macro list as another character's picks left it: this profile holds none of their flyouts
    W.macros = {
        Food = { 133952, "#fallensflyouts food" }, Drink = { 132793, "#fallensflyouts drink" },
        Bandages = { 133685, "#fallensflyouts bandages" }, Portals = { 1, "#fallensflyouts portals" },
        Scrolls = { 1, "/cast Something" },
    }
    fire("UPDATE_MACROS")
    flushAll()
    local function of(kind)
        local found, count = nil, 0
        for _, flyout in ipairs(F.List()) do
            if flyout.auto == kind then found, count = flyout, count + 1 end
        end
        return found, count
    end
    local function ids(flyout)
        local out = {}
        for i, entry in ipairs(flyout and flyout.entries or {}) do out[i] = tostring(entry.id) end
        return table.concat(out, " ")
    end
    local function drop(name, slot)
        PickupMacro(name)
        PlaceAction(slot)
        W.cursor = nil
        fire("ACTIONBAR_HIDEGRID")
        flushAll()
    end
    local function forget(kind)
        local flyout = of(kind)
        if flyout then F.Forget(flyout, "x") end
        flushAll()
    end
    check(of("food") == nil and of("drink") == nil and of("bandages") == nil,
        "in the macro list and on no bar, a kind has no flyout made for it")

    -- dragged out of the game's macro window onto a bar
    drop("Food", 9)
    local food, foodUnit = F.At("ActionButton9")
    check(food ~= nil and food.auto == "food" and ids(food) == "4540" and select(2, of("food")) == 1,
        "the Food macro set on a bar button from the macro list: the button has its flyout of the food in the bags: "
            .. ids(food))
    local before = #W.casts
    mouse(W.frames.ActionButton9)
    check(foodUnit ~= nil and foodUnit.menu:IsShown() and #W.casts == before, "and a press on the button opens it")
    F.Shut()
    flushAll()
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    fire("UPDATE_MACROS")
    fire("PLAYER_ENTERING_WORLD")
    flushAll()
    check(select(2, of("food")) == 1 and of("drink") == nil and of("bandages") == nil,
        "one flyout is made for it and no more, and none for the kinds whose macros are on no bar")

    -- on a bar already as the character comes into the world (a button that did nothing before an update)
    W.placed[10] = { "macro", "Drink" }
    fire("PLAYER_ENTERING_WORLD")
    flushAll()
    local drink = F.At("ActionButton10")
    check(drink ~= nil and drink.auto == "drink" and ids(drink) == "159",
        "a Drink macro found on a bar at the login has its flyout made: " .. ids(drink))

    -- Laid out anew with no flyout of the kind on these bars (an import): the Food macro on the bar has its flyout there,
    -- the one of the kind in Your Flyouts, and no second one is made.
    local P = NS.Profiles
    P.Sync()
    local placed = P.Mine().placed
    P.Mine().placed = {}
    P.Reload()
    flushAll()
    local foods = 0
    for _, flyout in ipairs(P.Library()) do
        if flyout.auto == "food" then foods = foods + 1 end
    end
    check(F.At("ActionButton9") == food and ids(food) == "4540" and foods == 1,
        "laid out anew with it on no button, the Food macro on the bar has the Food flyout of Your Flyouts, the one")
    P.Mine().placed = placed
    P.Reload()
    flushAll()
    check(F.At("ActionButton9") == food, "and as placed again, it is on the button")

    -- in a fight nothing is made: it waits for the fight's end
    W.combat = true
    W.placed[11] = { "macro", "Bandages" }
    fire("ACTIONBAR_SLOT_CHANGED", 11)
    flushAll()
    check(of("bandages") == nil, "set on a bar in a fight, the Bandages macro has no flyout made yet")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    flushAll()
    local bandages = F.At("ActionButton11")
    check(bandages ~= nil and bandages.auto == "bandages" and ids(bandages) == "1251",
        "the fight over, its flyout is made: " .. ids(bandages))

    -- A kind is one flyout for every character: taken off one character's bars by hand while another character has it
    -- on its bars, it stays for that one (it was deleted, for every character).
    P.Library()
    local other = FallensFlyoutsDB.chars["Player-1-0000000B"]
    other.placed = other.placed or {}
    other.placed[food.uid] = { host = "ActionButton7" }
    PickupAction(9)
    ClearCursor()
    fire("CURSOR_CHANGED")
    for _ = 1, 6 do
        W.clock = W.clock + 0.3
        flushAll()
    end
    local listed = false
    for _, flyout in ipairs(P.Library()) do listed = listed or flyout == food end
    check(F.At("ActionButton9") == nil and listed and other.placed[food.uid] ~= nil,
        "the Food flyout let go of here, with another character's bars holding it, is kept for that character")
    other.placed[food.uid] = nil
    W.placed[9] = { "macro", "Food" }
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    flushAll()
    check(F.At("ActionButton9") == food, "and its macro set on the bar again, it is here again")

    -- what is not a kind's macro, or a kind this character has none of, is left alone
    forget("bandages")
    W.placed[11] = { "macro", "Scrolls" }
    fire("ACTIONBAR_SLOT_CHANGED", 11)
    flushAll()
    check(of("scrolls") == nil, "a macro of the player's own that has a kind's name is no kind's macro")
    local was = UnitClass
    UnitClass = function() return "Warrior", "WARRIOR" end
    W.placed[11] = { "macro", "Portals" }
    fire("ACTIONBAR_SLOT_CHANGED", 11)
    fire("PLAYER_ENTERING_WORLD")
    flushAll()
    check(of("portals") == nil, "a warrior with the Portals macro on a bar has no flyout made: the kind is a mage's")
    UnitClass = was

    -- the bars as they were
    forget("food")
    forget("drink")
    forget("portals")
    W.placed[9], W.placed[10], W.placed[11] = false, false, false
    W.bags, W.items, W.level, W.macros = hadBags, hadItems, hadLevel, macros
    if not hadPlaced then W.placed = nil end
    fire("UPDATE_MACROS")
    for _, slot in ipairs({ 9, 10, 11 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    F.Apply()
    flushAll()
    check(F.At("ActionButton9") == nil and F.At("ActionButton10") == nil and F.At("ActionButton11") == nil,
        "the bars are as before")
end

print("the game's word that macros changed lays flyouts out afresh only when a macro they hold is another")
do
    -- Macro events after a fight that touch no flyout's macro cause no layout.
    local F = NS.Flyouts
    local hadPlaced, hadBags, hadItems, hadLevel, macros = W.placed, W.bags, W.items, W.level, W.macros
    W.placed = W.placed or {}
    W.level = 10
    W.items = { [4540] = { sub = 5, level = 5 } }
    W.bags = { 4540 }
    W.macros = { Food = { 133952, "#fallensflyouts food" }, Potion = { 1, "/use Minor Healing Potion" } }
    fire("UPDATE_MACROS")
    flushAll()
    PickupMacro("Food")
    PlaceAction(9)
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    local food = F.At("ActionButton9")
    check(food ~= nil and food.main ~= nil and food.main.kind == "macro", "a flyout whose button holds a macro")
    local lays, apply = 0, F.Apply
    F.Apply = function(...)
        lays = lays + 1
        return apply(...)
    end
    -- said with no macro changed
    fire("UPDATE_MACROS")
    flushAll()
    check(lays == 0, "said with no macro changed, nothing is laid out afresh: " .. lays .. " layouts")
    -- another addon rewrites a macro of its own, as it does when a fight ends: said twice in one frame
    W.macros.Potion[2] = "/use Lesser Healing Potion"
    fire("UPDATE_MACROS")
    fire("UPDATE_MACROS")
    flushAll()
    check(lays == 0 and F.At("ActionButton9") == food,
        "a macro no flyout holds rewritten, and said twice in one frame: nothing is laid out afresh: " .. lays)
    -- the macro the flyout holds given another icon
    W.macros.Food[1] = 134400
    fire("UPDATE_MACROS")
    fire("UPDATE_MACROS")
    flushAll()
    check(lays == 1, "the macro a flyout holds given another icon: laid out afresh, once for the two words: " .. lays)
    -- a macro made whose name comes before it: its place in the game's list is another
    lays = 0
    W.macros.Aardvark = { 1, "/dance" }
    fire("UPDATE_MACROS")
    flushAll()
    check(lays == 1 and F.At("ActionButton9") == food,
        "a macro made that moves the held one down the game's list: laid out afresh: " .. lays)
    -- and in a fight: left for the fight's end, once
    lays = 0
    W.combat = true
    W.macros.Food[1] = 133952
    fire("UPDATE_MACROS")
    fire("UPDATE_MACROS")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    flushAll()
    check(lays >= 1 and F.At("ActionButton9") == food, "changed in a fight: laid out afresh when the fight is over")
    lays = 0
    fire("UPDATE_MACROS")
    flushAll()
    check(lays == 0, "and the word after that, with nothing changed, lays nothing out: " .. lays)
    F.Apply = apply
    -- the bars as they were
    F.Forget(food, "x")
    W.placed[9] = false
    W.bags, W.items, W.level, W.macros = hadBags, hadItems, hadLevel, macros
    if not hadPlaced then W.placed = nil end
    fire("UPDATE_MACROS")
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    F.Apply()
    flushAll()
    check(F.At("ActionButton9") == nil, "the bars are as before")
end

print("a button's keys are worked out once from one reading of the keys, however often they are asked for")
do
    -- One layout must not walk every keyed action at each bar button key lookup.
    local F, B = NS.Flyouts, NS.Bars
    W.placed = W.placed or {}
    W.cursor = nil
    fire("CURSOR_CHANGED")
    local all = F.List()
    offBars(all)
    W.placed[9] = 9801
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    F.Apply()
    for _ = 1, 4 do flushAll() end
    stack("ActionButton9", 9802)
    stack("ActionButton9", 9803)
    stack("ActionButton9", 9804)
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    for _ = 1, 4 do flushAll() end
    local host = W.frames.ActionButton9
    local flyout = F.At("ActionButton9")
    check(flyout ~= nil and #flyout.entries >= 3, "a flyout of several icons on a bar button")
    -- working a button's keys out begins by asking the button for the name of its command
    local asked, attribute = 0, host.GetAttribute
    host.GetAttribute = function(self, name, ...)
        if name == "commandName" then asked = asked + 1 end
        return attribute(self, name, ...)
    end
    -- a laying out, which may read the keys anew once itself, works the button's keys out once at most
    F.Apply()
    check(asked <= 1, "a laying out of a flyout of four icons works its button's keys out once at most: " .. asked)
    local first = B.Keys(host)
    asked = 0
    check(B.Keys(host) == first and B.Keys(host) == first and asked == 0,
        "asked again while the reading of the keys stands, the list worked out is given: " .. asked)
    -- a key given to the button: the next reading of the keys has it
    SetBinding("F11", "ACTIONBUTTON9")
    asked = 0
    local again = B.Keys(host, true)
    local has = false
    for _, key in ipairs(again) do has = has or key == "F11" end
    check(again ~= first and has and asked == 1, "a new reading of the keys works them out anew, once: the key just "
        .. "given is among them (" .. table.concat(again, " ") .. ")")
    SetBinding("F11", nil)
    host.GetAttribute = nil
    -- the bars as they were
    offBars(all)
    W.placed[9] = false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    W.cursor = nil
    fire("CURSOR_CHANGED")
    fire("ACTIONBAR_HIDEGRID")
    F.Apply()
    for _ = 1, 4 do flushAll() end
end

print("General's boxes stand in two fixed columns")
do
    -- Fixed columns on the settings page.
    NS.ProfileUI.Build()
    NS.KeysUI.Build()
    local w = NS.ProfileUI.panel.arrange
    local function x(box) return box.point[4] end
    local function y(box) return box.point[5] end
    local longest = w.twice:GetWidth() + #"Press a flyout's key again for the last one used" * 7
    check(x(w.ranks) == 0 and x(w.twice) == 0 and x(w.hints) == 0 and x(w.hover) == 0,
        "the first column starts at the heading's edge")
    check(x(w.hide) == x(w.last) and x(w.hide) == x(w.other) and x(w.hide) > longest,
        "the second column starts at one place on every row, past the widest of the first: " .. tostring(x(w.hide)))
    check(y(w.ranks) == y(w.hide) and y(w.twice) == y(w.last) and y(w.hints) < y(w.twice) and y(w.twice) < y(w.ranks),
        "each row a pair: ranks and items, then the two of the last one used, then the hints")
    -- Opening and closing under one heading, mouseover first.
    check(w.closing ~= nil and w.closing.text == "Opening and closing a flyout" and w.closing.point[2] == w.hints
        and w.closing.point[4] == 0 and w.hover.point[2] == w.closing and w.ranks.point[2] ~= w.closing,
        "what opens and shuts a flyout has a heading of its own, under General's last box and at the same edge: "
        .. tostring(w.closing and w.closing.text))
    check(w.away.point[2] == w.closing and w.other.point[2] == w.closing and x(w.away) == 0
        and x(w.other) == x(w.hide) and y(w.away) == y(w.other) and y(w.away) < y(w.hover),
        "under it opening on mouseover first, then the two boxes for what shuts one, a click elsewhere and another "
        .. "ability's key, in the same two columns")
    -- The autoclose slider stands under its box.
    check(w.closeOn ~= nil and w.closeOn.point[2] == w.closing and x(w.closeOn) == 0 and y(w.closeOn) < y(w.away)
        and w.close.point[1] == "TOPLEFT" and w.close.point[2] == w.closeOn and w.close.point[3] == "BOTTOMLEFT"
        and w.close.point[4] > 0 and w.close.point[4] < x(w.hide) and w.close.label.shown == false,
        "and under those the box for a flyout left open, its slider under it and in from it, clear of the second "
        .. "column: all that shuts a flyout is in one place")
    -- Keybind and click actions at the page's top: drop downs in one column, labels before them.
    local clicksHead = w.clicks.keyShown.point[2]
    local drops = { w.modifier, w.clicks.keyShown, w.clicks.clickLeft, w.clicks.clickRight, w.clicks.clickMiddle }
    local lined = true
    for i, drop in ipairs(drops) do
        lined = lined and drop.point[2] == clicksHead and drop.point[4] == drops[1].point[4] and drop.template
            == "WowStyle1DropdownTemplate" and (i == 1 or drop.point[5] < drops[i - 1].point[5])
    end
    local general = NS.ProfileUI.panel
    -- First on the page, red and full width: these are every flyout's, and where per-flyout ones are set.
    check(w.each ~= nil and w.each.text == "These settings are for every flyout. You can change them for individual "
        .. "flyouts by right-clicking their flyout button and going to the \"Settings (this flyout)\" tab."
        and w.each.points[1][1] == "TOPLEFT" and w.each.points[1][2] == general.content
        and w.each.points[1][3] == "TOPLEFT" and w.each.points[2][1] == "RIGHT" and w.each.textColor ~= nil
        and w.each.textColor[1] == 1 and w.each.textColor[2] < 0.2,
        "first on the General page, in red: its settings are every flyout's, and a flyout's own are in its window's "
        .. "\"Settings (this flyout)\" tab")
    check(clicksHead.text == "Keybind and clicks on a flyout's button" and clicksHead == w.clicksHead
        and clicksHead.point[1] == "TOPLEFT" and clicksHead.point[2] == general.stylePart.foot
        and clicksHead.point[3] == "BOTTOMLEFT" and lined and w.clickLabels.keyShown.text == "Keybind action:"
        and w.clickLabels.clickLeft.text == "Left-click action:"
        and w.clickLabels.clickRight.text == "Right-click action:"
        and w.clickLabels.clickMiddle.text == "Middle-click action:"
        and w.clickLabels.modifier.text == "Modifier:"
        and w.clickLabels.clickLeft.point[4] == w.clickLabels.keyShown.point[4]
        and w.clickLabels.modifier.point[4] == w.clickLabels.keyShown.point[4],
        "under Flyout style, a flyout's keybind and the clicks on its button: five drop downs in one column, each "
        .. "with its words before it, all at one edge")
    -- Flyout style first, under the page's first line; the keybind and clicks under it; the sizes under those
    local mark = general.clicksPart.foot
    local sizes = general.stack[1].frame.point[2]
    local styled = general.stylePart
    check(mark.point[2] == clicksHead and -mark.point[5] >= 8 + 5 * 26 and sizes.text == "Size and background"
        and styled.head.point[2] == general.eachMark and styled.head:IsShown() and styled.rows.style.drop:IsShown()
        and not styled.rows.ring.drop:IsShown() and sizes.point[2] == mark and styled.foot.point[2] == styled.head
        and sizes.point[5] < 0, "Flyout style first, its style alone; the keybind and clicks under it; Size and "
        .. "background under those")
    -- "Flyout keybindings" heads its own page; General ends under the slider.
    local keysHead = w.keysNote.points[1][2]
    check(keysHead.text == "Flyout keybindings" and keysHead.point[2] == NS.KeysUI.panel.content
        and keysHead.point[3] == "TOPLEFT" and w.foot.points[1][2] == w.closeOn
        and (w.close:IsShown() and -w.foot.points[1][5] >= w.close:GetHeight()
            or not w.close:IsShown() and w.foot.points[1][5] == 0),
        "and Flyout keybindings at the top of the Keybindings page; General ends under the slider")
    -- Headings and rows told apart: a divider under each heading, row text white, headings gold.
    do
        local ruled, why = true, ""
        for name, head in pairs({ clicks = clicksHead, sizes = sizes, general = w.ranks.point[2], closing = w.closing,
            keys = keysHead }) do
            local rule = head.rule
            local fine = rule ~= nil and rule.points[1][1] == "TOPLEFT" and rule.points[1][2] == head
                and rule.points[1][3] == "BOTTOMLEFT" and rule.points[1][5] < 0 and rule.points[1][5] > -8
                and rule.points[2][1] == "RIGHT" and rule.points[2][2] == head:GetParent()
                and (rule.atlas == "Options_HorizontalDivider" or rule.texture ~= nil) and head.font == "GameFontNormalLarge"
            if not fine then ruled, why = false, why .. " " .. name end
        end
        check(ruled, "each heading of the General page has the game's dividing line under it, in the room over its "
            .. "first row, as far as the page goes:" .. why)
        local white = general.slider.label.font == "GameFontHighlight"
            and general.opacity.label.font == "GameFontHighlight" and general.window.label.font == "GameFontHighlight"
        for _, name in ipairs({ "ranks", "hide", "twice", "last", "hints", "wheel", "hover", "away", "other", "closeOn",
            "keysShow" }) do
            white = white and w[name].words ~= nil and w[name].words.font == "GameFontHighlightSmall"
        end
        check(white and w.clickLabels.keyShown.font == "GameFontHighlight",
            "the words of each row are white, a slider's name and a check box's as a drop down's: only headings are gold")
        -- a box out of use has its words grayed with it
        local F = NS.Flyouts
        local had = F.ShowLast()
        F.SetShowLast(false)
        NS.Arrange.Refresh()
        local off = not w.wheel:IsEnabled() and w.wheel.words.textColor ~= nil and w.wheel.words.textColor[1] == 0.5
        F.SetShowLast(true)
        NS.Arrange.Refresh()
        local on = w.wheel:IsEnabled() and w.wheel.words.textColor[1] == 1
        F.SetShowLast(had)
        for _ = 1, 4 do flushAll() end
        NS.Arrange.Refresh()
        check(off and on, "a check box out of use has its words grayed with it, and white again in use")
    end
    for _, name in ipairs({ "ranks", "hide", "twice", "last", "hints" }) do
        if w[name].point[2] == w.closing then check(false, "General's box " .. name .. " stands under General") end
    end
    -- the icons given keys or not, and shown or not: boxes of the keys' own group, under its words and over the list's
    -- line
    check(w.bind ~= nil and w.bind.point[2] == w.keysNote and x(w.bind) == 0 and w.keysShow ~= nil
        and w.keysShow.point[2] == w.bind and x(w.keysShow) == 0 and w.keysWait.points[1][2] == w.keysShow
        and w.bind.words.text == "Automatically keybind flyouts",
        "the boxes for the icons' keys stand in Flyout keybindings, under its words and over the list")
end

print("a flyout left open closes by itself after the time set: by its key as by a click, in a fight as out of one")
do
    -- Autoclose, counted in state driver passes a fifth of a second apart (driverPass).
    -- The game's frame auto-hide counts only once the mouse leaves, so a key-opened flyout would stay.
    local F = NS.Flyouts
    local hadPlaced, hadKey = W.placed, W.base["9"]
    W.placed = W.placed or {}
    W.base["9"] = "ACTIONBUTTON9"
    local nine = W.frames.ActionButton9
    local function start()
        W.combat = false
        W.cursor, W.under = nil, nil
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_HIDEGRID")
        local all = F.List()
        offBars(all)
        W.placed[9] = 9801
        fire("ACTIONBAR_SLOT_CHANGED", 9)
        F.Apply()
        rebound()
        for _ = 1, 4 do flushAll() end
        for _, id in ipairs({ 9802, 9803 }) do stack("ActionButton9", id) end
        W.cursor = nil
        fire("ACTIONBAR_HIDEGRID")
        rebound()
        for _ = 1, 4 do flushAll() end
    end
    local function fight(on)
        if on then
            W.guard = true
            fire("PLAYER_REGEN_DISABLED")
            W.combat = true
            flushAll()
        else
            W.combat = false
            fire("PLAYER_REGEN_ENABLED")
            for _ = 1, 6 do flushAll() end
            W.guard = nil
        end
    end
    local function openOn()
        for _, unit in ipairs(F.Units()) do
            if unit.menu:IsShown() then return unit.host and unit.host:GetName() or "no button" end
        end
        return "none"
    end
    local function watched()
        local n = 0
        for _ in pairs(W.watched or {}) do n = n + 1 end
        return n
    end

    start()
    check(F.CloseAfter() == nil and W.frames.FallensFlyoutsBeat == nil and toldAll("autoclose") == nil,
        "as shipped a flyout never closes by itself, and nothing is made for it")
    tap("9")
    driverPass(200)
    check(openOn() == "ActionButton9" and watched() == 0,
        "with no time set a flyout left open stays open, and no pass of the game's is asked for")
    tap("9")
    check(F.SetCloseAfter(3) == true and F.CloseAfter() == 3 and toldAll("autoclose") == 30,
        "set to three seconds: the root holds the time in half passes: " .. tostring(toldAll("autoclose")))
    local beat = W.frames.FallensFlyoutsBeat
    check(beat ~= nil and beat.template == "SecureHandlerAttributeTemplate" and beat.attrs.unit == "player"
        and beat.mouse ~= true and (beat.w or 0) <= 1 and watched() == 0,
        "the addon has a frame of the game's kind for code run when an attribute is set, with a unit that is always "
        .. "there; it takes no mouse, and is not watched while no flyout is open")

    -- opened by its key with the mouse elsewhere and still: three seconds are fifteen passes
    for _, fought in ipairs({ false, true }) do
        start()
        if fought then fight(true) end
        tap("9")
        local asked = watched()
        driverPass(14)
        local still = openOn()
        driverPass(1)
        check(asked == 1 and still == "ActionButton9" and openOn() == "none" and watched() == 0,
            ("%s: opened by its key and left alone, it is open at fourteen passes and shut at the fifteenth, and the "
            .. "passes are asked for no more (open then: %s, now: %s)"):format(fought and "in a fight" or "out of a fight",
            still, openOn()))
        if fought then fight(false) end
    end

    -- on a client that runs a frame's code for an attribute only when its value changes, all the same: from the
    -- first opening of a session, when the frame's attribute has never been set
    W.sameSilent = true
    start()
    beat.attrs.statehidden = nil
    tap("9")
    driverPass(14)
    local silentStill = openOn()
    driverPass(1)
    check(silentStill == "ActionButton9" and openOn() == "none",
        "on a client that tells of an attribute only when it changes, the passes are counted all the same")
    W.sameSilent = nil

    -- opened by a click, the mouse on its bar button: the time waits, and runs whole from when the mouse is off it
    start()
    mousePress(nine, "LeftButton")
    W.under = nine
    driverPass(40)
    local waits = openOn()
    W.under = nil
    driverPass(14)
    local before = openOn()
    driverPass(1)
    check(waits == "ActionButton9" and before == "ActionButton9" and openOn() == "none",
        "opened by a click with the mouse on its bar button it stays open; the mouse off it, it is shut three seconds on")
    -- the mouse on the flyout itself keeps it open too
    start()
    tap("9")
    local _, unit = F.At("ActionButton9")
    W.under = unit.menu
    driverPass(40)
    local onMenu = openOn()
    W.under = nil
    driverPass(15)
    check(onMenu == "ActionButton9" and openOn() == "none", "the mouse on the flyout keeps it open; off it, it closes")

    -- its key held down keeps it open: the time runs from when the key is let go
    start()
    press("9")
    driverPass(40)
    local heldOpen = openOn()
    release("9")
    local letGo = openOn()
    driverPass(14)
    local heldStill = openOn()
    driverPass(1)
    check(heldOpen == "ActionButton9" and (letGo ~= "ActionButton9" or (heldStill == "ActionButton9" and openOn() == "none")),
        ("its key held down keeps it open (%s); let go with the flyout still open (%s), it closes three seconds on (%s, "
        .. "%s)"):format(heldOpen, letGo, heldStill, openOn()))

    -- something picked from it shuts it at once, the passes end, and the next opening has its whole time
    start()
    tap("9")
    driverPass(10)
    tap("1")
    local picked = openOn()
    driverPass(1)
    local ended = watched()
    tap("9")
    driverPass(14)
    local again = openOn()
    driverPass(1)
    check(picked == "none" and ended == 0 and again == "ActionButton9" and openOn() == "none",
        "a pick shuts it, the passes are asked for no more, and opened again it has its whole time")

    -- a modifier key pressed or let go brings a pass of the game's at once: such a pass counts for half
    start()
    tap("9")
    for i = 1, 10 do
        W.keyDown.SHIFT = (i % 2 == 1) and true or nil
        driverPass(1)
    end
    driverPass(9)
    local halves = openOn()
    driverPass(1)
    check(halves == "ActionButton9" and openOn() == "none",
        "ten passes brought by a modifier key count for five: it is open at nineteen passes and shut at the twentieth")

    -- another time set: one second, five passes
    check(F.SetCloseAfter(1) == true and toldAll("autoclose") == 10, "set to one second")
    start()
    tap("9")
    driverPass(4)
    local oneStill = openOn()
    driverPass(1)
    check(oneStill == "ActionButton9" and openOn() == "none", "one second: open at four passes, shut at the fifth")
    -- not in a fight: no change of the setting
    W.combat = true
    local refused, why = F.SetCloseAfter(5)
    check(refused == false and why ~= nil and F.CloseAfter() == 1, "the time is not changed in a fight")
    W.combat = false

    -- Settings page: a box for autoclose like the others, with the game's slider for the time.
    NS.ProfileUI.Build()
    NS.KeysUI.Build()
    NS.Arrange.Refresh()
    local w = NS.ProfileUI.panel.arrange
    local shown = w.close ~= nil and w.close.RightText ~= nil and w.close.RightText:GetText()
    check(w.close ~= nil and w.close.template == "MinimalSliderWithSteppersTemplate" and w.closeOn ~= nil
        and w.closeOn:GetChecked() and w.close:IsShown() and shown == "1 sec"
        and -w.foot.points[1][5] == w.close:GetHeight(),
        "the settings page has a box for it, ticked while a time is set, and its slider showing that time: "
        .. tostring(shown))
    w.closeOn.checked = false
    w.closeOn.scripts.OnClick(w.closeOn)
    check(F.CloseAfter() == nil and toldAll("autoclose") == nil and not w.close:IsShown()
        and w.close.RightText:GetText() == "1 sec" and F.CloseTime() == 1 and w.foot.points[1][5] == 0,
        "its box unticked, no flyout closes by itself; the slider keeps its time and is not there, the page ending "
        .. "under the box: " .. tostring(w.close.RightText:GetText()))
    w.closeOn.checked = true
    w.closeOn.scripts.OnClick(w.closeOn)
    check(F.CloseAfter() == 1 and toldAll("autoclose") == 10 and w.close:IsShown(),
        "ticked again, it is the time it was, and the slider is there")
    w.close:SetValue(4)
    check(F.CloseAfter() == 4 and toldAll("autoclose") == 40 and w.close.RightText:GetText() == "4 sec",
        "moved to four it is four seconds")
    -- One to five seconds; a saved time above five is held to five.
    local low, high = w.close.Slider:GetMinMaxValues()
    NS.Profiles.Data().closeAfter = 30
    F.Apply()
    check(low == 1 and high == 5 and F.WAIT_HIGH == 5 and F.CloseAfter() == 5 and toldAll("autoclose") == 50
        and F.SetCloseAfter(12) == true and F.CloseAfter() == 5,
        ("the slider runs from one to five seconds (%s to %s), and a longer time, saved before or asked for, is "
        .. "five: %s"):format(tostring(low), tostring(high), tostring(F.CloseAfter())))
    -- A slider step lays nothing out; an open flyout stays open and counts to the new time.
    local lays, refreshes = 0, 0
    F.Watch(function(what)
        if what == "laid" then lays = lays + 1 end
    end)
    local keysRefresh = NS.Arrange.KeysRefresh
    NS.Arrange.KeysRefresh = function(...)
        refreshes = refreshes + 1
        return keysRefresh(...)
    end
    start()
    w.close:SetValue(2)
    tap("9")
    lays, refreshes = 0, 0
    for _ = 1, 7 do
        for seconds = 3, 5 do w.close:SetValue(seconds) end
        for seconds = 4, 1, -1 do w.close:SetValue(seconds) end
        w.close:SetValue(2)
    end
    w.close:SetValue(1)
    check(lays == 0 and refreshes == 0 and F.CloseAfter() == 1 and toldAll("autoclose") == 10
        and openOn() == "ActionButton9" and w.close.RightText:GetText() == "1 sec",
        ("the slider moved through fifty-seven steps lays nothing out and draws no page anew (%d layouts, %d of the "
        .. "page's keys), and the flyout open meanwhile stays open: %s"):format(lays, refreshes, openOn()))
    driverPass(5)
    check(openOn() == "none", "that open flyout closes by the time now set")
    -- refused in a fight, the slider goes back to the time that is set
    W.combat = true
    w.close:SetValue(4)
    check(F.CloseAfter() == 1 and w.close.RightText:GetText() == "1 sec" and lays == 0,
        "moved in a fight, the time stays and the slider goes back to it: " .. tostring(w.close.RightText:GetText()))
    W.combat = false
    NS.Arrange.KeysRefresh = keysRefresh
    w.closeOn.checked = false
    w.closeOn.scripts.OnClick(w.closeOn)

    -- as before this
    start()
    local all = F.List()
    offBars(all)
    W.placed[9] = false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    F.Apply()
    for _ = 1, 4 do flushAll() end
    W.base["9"] = hadKey
    if not hadPlaced then W.placed = nil end
end

print("opening on mouseover, the words on large icons, and the icons' keys hidden")
do
    -- Players' asks: (issue 2) "a nice to have would be to have the option to open the flyout on mouseover as
    -- well"; (issue 3) "a way to not display the keybinds in the flyouts to gain legibility", and "when increasing
    -- the icons's size to match action bar size, the text count on the icons (bottom right of a button) increases
    -- as well"; (issue 4) "to be able to adjust the font size of the i.e. CD Timer", at a flyout size of 150%.
    local F, Art = NS.Flyouts, NS.Art
    local hadPlaced, hadNine, hadTen = W.placed, W.base["9"], W.base["0"]
    W.placed = W.placed or {}
    W.base["9"], W.base["0"] = "ACTIONBUTTON9", "ACTIONBUTTON10"
    local nine, ten = W.frames.ActionButton9, W.frames.ActionButton10
    -- two flyouts, on 9 and on 10, none open, the mouse on nothing
    local function start()
        W.combat = false
        W.cursor, W.under = nil, nil
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_HIDEGRID")
        local all = F.List()
        offBars(all)
        W.placed[9], W.placed[10] = 9801, 9811
        fire("ACTIONBAR_SLOT_CHANGED", 9)
        fire("ACTIONBAR_SLOT_CHANGED", 10)
        F.Apply()
        rebound()
        for _ = 1, 4 do flushAll() end
        for _, id in ipairs({ 9802, 9803 }) do stack("ActionButton9", id) end
        for _, id in ipairs({ 9812, 9813 }) do stack("ActionButton10", id) end
        W.cursor = nil
        fire("ACTIONBAR_HIDEGRID")
        rebound()
        for _ = 1, 4 do flushAll() end
    end
    local function fight(on)
        if on then
            W.guard = true
            fire("PLAYER_REGEN_DISABLED")
            W.combat = true
            flushAll()
        else
            W.combat = false
            fire("PLAYER_REGEN_ENABLED")
            for _ = 1, 6 do flushAll() end
            W.guard = nil
        end
    end
    local function openOn()
        for _, unit in ipairs(F.Units()) do
            if unit.menu:IsShown() then return unit.host and unit.host:GetName() or "no button" end
        end
        return "none"
    end
    local function watched()
        local n = 0
        for _ in pairs(W.watched or {}) do n = n + 1 end
        return n
    end
    local function unitOn(name) return select(2, F.At(name)) end

    -- as shipped: off, and the bar buttons are as the game has them
    start()
    mouseEnter(nine)
    local shipped = openOn()
    mouseEnter(nil)
    check(not F.Hover() and root().attrs.hover == nil and shipped == "none"
        and not (nine.wraps and nine.wraps.OnEnter),
        "as shipped the mouse on a flyout's button opens nothing, and the game's bar buttons have nothing of the "
        .. "addon's on the mouse coming onto them: " .. shipped)

    -- turned on: told to the secure code, and nothing laid out for it
    local lays = 0
    F.Watch(function(what) if what == "laid" then lays = lays + 1 end end)
    check(F.SetHover(true) == true and F.Hover() and root().attrs.hover == true and root().attrs.hoverclose == 5
        and nine.wraps and nine.wraps.OnEnter and ten.wraps and ten.wraps.OnEnter and lays == 0,
        ("turned on, the secure code is told, with half a second for a flyout opened so (%s half passes), and the "
        .. "bar buttons are wrapped, with nothing laid out (%d)"):format(tostring(root().attrs.hoverclose), lays))

    -- Only with Shift held as the mouse comes onto a button, picked beside the box on the General page, there only
    -- while the box is ticked; and for one flyout alone in its window. A player's ask (issue 9): "an option to open on
    -- mouseover only while a modifier (Shift, say) is held as the mouse enters the button".
    NS.ProfileUI.Build()
    NS.Arrange.Boxes()
    local general = NS.ProfileUI.panel.arrange
    local with = general.hoverWith
    local function pick(drop, data)
        for _, row in ipairs(drop.rows) do
            if row.data == data then row.pick() end
        end
    end
    -- Under its box like the kept-open choice and the slider, the same width; boxes below shift with it.
    check(with:IsShown() and with.label.text == "Only while holding:" and #with.rows == 4
        and with.rows[1].label == "Alt Key" and with.rows[4].label == "None" and with.rows[4].on()
        and with.row.point[2] == general.hover and with.row.point[3] == "BOTTOMLEFT"
        and with.row.point[4] == general.keepExcept.row.point[4] and with:GetWidth() == general.keepExcept:GetWidth(),
        "under the box, while it is ticked: Only while holding, the game's Alt, Ctrl and Shift Key, and None, picked")
    local lowered = general.away.point[5]
    -- Drop downs step by side arrows; under the controller the arrows take the press, not the menu.
    do
        local key = general.clicks.keyShown
        local was = F.KeyShown()
        local backArt = key.back and key.back.art and key.back.art.atlas
        key.forward.scripts.OnClick(key.forward)
        local stepped = F.KeyShown() ~= was
        key.back.scripts.OnClick(key.back)
        check(backArt == "Minimal_SliderBar_Button_Left" and stepped and F.KeyShown() == was
            and general.modifier.back ~= nil,
            "a drop down's arrows step to the choice after and back, its menu never shown")
        local hadPad = F.PadInUse
        F.PadInUse = function() return true end
        NS.ProfileUI.panel:Hide()
        NS.ProfileUI.panel:Show()
        local off = not key:IsMouseEnabled() and not general.modifier:IsMouseEnabled() and key.forward:IsMouseEnabled()
        F.PadInUse = hadPad
        NS.ProfileUI.panel:Hide()
        NS.ProfileUI.panel:Show()
        check(off and key:IsMouseEnabled(), "under the controller the drop downs take no press, their arrows do; with "
            .. "the mouse they do as ever")
    end
    -- the slider under "Close a flyout left open" and its value at the longest end within the first column
    local slider = general.close
    check(slider.point[4] + slider:GetWidth() + general.closeValueW < general.cellSecond,
        ("the time slider and its value end before the second column (%s + %s + %s, the column at %s)"):format(
            tostring(slider.point[4]), tostring(slider:GetWidth()), tostring(general.closeValueW),
            tostring(general.cellSecond)))
    pick(with, "SHIFT")
    check(F.Hover() == "SHIFT" and root().attrs["hover" .. unitOn("ActionButton9").index] == "SHIFT"
        and with.rows[3].on() and general.hover:GetChecked(),
        "Shift Key picked: the setting and the secure code have it")
    for _, fought in ipairs({ false, true }) do
        start()
        if fought then fight(true) end
        mouseEnter(nine)
        local plain = openOn()
        mouseEnter(nil)
        driverPass(3)
        W.keyDown.SHIFT = true
        mouseEnter(nine)
        local shifted = openOn()
        W.keyDown.SHIFT = nil
        mouseEnter(nil)
        driverPass(3)
        if fought then fight(false) end
        check(plain == "none" and shifted == "ActionButton9", ("%s the mouse onto a flyout's button opens nothing "
            .. "(%s), and with Shift held it opens it (%s)"):format(fought and "in a fight" or "out of a fight", plain,
            shifted))
    end
    -- one flyout of its own: on any time, the rest only with Shift
    start()
    local own = F.At("ActionButton9")
    check(F.SetSets(own, { hover = true }) and root().attrs["hover" .. unitOn("ActionButton9").index] == true,
        "one flyout on any time in its window, the rest still only with Shift")
    mouseEnter(nine)
    local anyTime = openOn()
    mouseEnter(nil)
    driverPass(3)
    mouseEnter(ten)
    local others = openOn()
    mouseEnter(nil)
    driverPass(3)
    check(anyTime == "ActionButton9" and others == "none", ("its own opens with no key held (%s), another not (%s)")
        :format(anyTime, others))
    F.SetSets(own, { hover = F.DEFAULT })
    -- unticked, the key goes with it; ticked again, None
    general.hover.checked = false
    general.hover.scripts.OnClick(general.hover)
    local gone = not with:IsShown() and not F.Hover()
    local arrowsGone = not with.back:IsShown() and not with.forward:IsShown()
    local raised = general.away.point[5]
    general.hover.checked = true
    general.hover.scripts.OnClick(general.hover)
    check(arrowsGone and with.back:IsShown() and with.forward:IsShown(),
        "its step arrows go and come back with it, none left on the page while it is hidden")
    check(raised - lowered == with.row:GetHeight() and general.away.point[5] == lowered,
        ("the boxes under it stand lower by its line while it is shown, and close up while not (%s, %s)")
            :format(tostring(lowered), tostring(raised)))
    check(gone and with:IsShown() and F.Hover() == true and with.rows[4].on(),
        "unticked, the choice of key is not shown and it is off; ticked again it opens with no key held")
    for _, fought in ipairs({ false, true }) do
        local where = fought and "in a fight" or "out of a fight"
        start()
        if fought then fight(true) end
        -- onto 9: it opens; onto 10: 9 shuts and 10 opens; off both: 10 closes three passes on
        mouseEnter(nine)
        local first = openOn()
        mouseEnter(ten)
        local second = openOn()
        mouseEnter(nil)
        driverPass(2)
        local still = openOn()
        driverPass(1)
        check(first == "ActionButton9" and second == "ActionButton10" and still == "ActionButton10"
            and openOn() == "none" and watched() == 0,
            ("%s: the mouse onto a flyout's button opens it (%s), onto another flyout's button opens that one (%s), "
            .. "and off them the one open closes half a second on (%s at two passes, %s at the third)"):format(where,
            first, second, still, openOn()))
        -- onto the flyout itself, through its icons: it stays open; off it, it closes
        mouseEnter(nine)
        local unit = unitOn("ActionButton9")
        mouseEnter(unit.entries[1])
        driverPass(20)
        local onIcon = openOn()
        mouseEnter(unit.entries[2])
        driverPass(20)
        local onNext = openOn()
        mouseEnter(nil)
        driverPass(3)
        check(onIcon == "ActionButton9" and onNext == "ActionButton9" and openOn() == "none",
            ("%s: the mouse moved on from the button onto the flyout's icons keeps it open (%s, %s); off it, it closes "
            .. "(%s)"):format(where, onIcon, onNext, openOn()))
        -- the mouse coming back onto its arrow or its button while it is open: it stays open, shut and opened again
        -- by nothing
        mouseEnter(nine)
        local shows = 0
        unit.menu:HookScript("OnShow", function() shows = shows + 1 end)
        mouseEnter(unit.opener)
        mouseEnter(nine)
        check(openOn() == "ActionButton9" and shows == 0,
            ("%s: the mouse onto its arrow and back onto its button leaves it open as it is (%d openings)"):format(where,
            shows))
        -- a click on its button keeps it open, as opened by that click: the mouse off it, it stays
        click(nine, true)
        click(nine, false)
        local clicked = openOn()
        mouseEnter(nil)
        driverPass(20)
        local kept = openOn()
        click(nine, true)
        click(nine, false)
        check(clicked == "ActionButton9" and kept == "ActionButton9" and openOn() == "none",
            ("%s: a click on the button of a flyout opened by the mouse keeps it open, the mouse off it too (%s, %s); "
            .. "the next click shuts it (%s)"):format(where, clicked, kept, openOn()))
        -- opened by its key with the mouse elsewhere, it is not one opened by the mouse: it stays
        tap("9")
        driverPass(20)
        check(openOn() == "ActionButton9" and watched() == 0,
            where .. ": a flyout opened by its key is not closed by the mouse being off it, and no pass is asked for")
        tap("9")
        -- the mouse onto the arrow opens it as onto the button
        mouseEnter(unitOn("ActionButton10").opener)
        local byArrow = openOn()
        mouseEnter(nil)
        driverPass(3)
        check(byArrow == "ActionButton10" and openOn() == "none",
            ("%s: the mouse onto a flyout's arrow opens it, and off it the flyout closes (%s)"):format(where, byArrow))
        if fought then fight(false) end
    end

    -- with a time of its own set for a flyout left open, one opened by the mouse closes by the shorter of the two
    start()
    F.SetCloseAfter(3)
    mouseEnter(nine)
    mouseEnter(nil)
    driverPass(2)
    local shorter = openOn()
    driverPass(1)
    check(shorter == "ActionButton9" and openOn() == "none" and toldAll("autoclose") == 30,
        "with \"Close a flyout left open\" set to three seconds, one opened by the mouse still closes half a second on")
    tap("9")
    driverPass(14)
    local timed = openOn()
    driverPass(1)
    check(timed == "ActionButton9" and openOn() == "none",
        "and one opened by its key closes by the three seconds set")
    F.SetCloseAfter(0)

    -- not with something carried (out of a fight the addon knows): the drop on the button is the bar's
    start()
    F.Carrying(true)
    mouseEnter(nine)
    local carried = openOn()
    mouseEnter(nil)
    F.Carrying(false)
    check(carried == "none", "with something carried the mouse onto a flyout's button opens nothing: " .. carried)
    -- not in the game's Quick Keybind Mode: its own code opens the flyout under the mouse there
    F.Binding(true)
    mouseEnter(nine)
    local binding = root().attrs.open
    mouseEnter(nil)
    F.Binding(false)
    check(binding == nil, "in Quick Keybind Mode the secure code opens nothing on the mouse coming onto a button")

    -- turned off: the mouse opens nothing again
    check(F.SetHover(false) == true and root().attrs.hover == nil and root().attrs.hoverclose == nil,
        "turned off, the secure code is told so")
    start()
    mouseEnter(nine)
    local off = openOn()
    mouseEnter(nil)
    check(off == "none", "turned off, the mouse onto a flyout's button opens nothing: " .. off)
    W.combat = true
    local refused = F.SetHover(true)
    W.combat = false
    check(refused == false and not F.Hover(), "it is not turned on in a fight")

    -- Icon text drawn as the bar button's, scaled to the icon, up to the bar's size once icons reach it.
    local function words(size)
        F.SetSize(size)
        for _ = 1, 4 do flushAll() end
        tap("9")
        local frame = unitOn("ActionButton9").entries[1]
        local out = { frame.key:GetTextScale(), frame.count:GetTextScale(),
            frame.cooldown:GetCountdownFontString():GetTextScale(), frame.key.w, frame.key.h }
        tap("9")
        return out
    end
    local at100, at150, at50 = words(1), words(1.5), words(0.5)
    local near = function(a, b) return math.abs(a - b) < 0.001 end
    local third = Art.ICON / Art.BUTTON
    check(near(at100[1], third) and near(at100[2], third) and near(at100[3], third)
        and near(at100[4], Art.ICON - Art.KEY_IN * third) and near(at100[5], Art.KEY_H * third),
        ("at 100%% the key, the count and the cooldown's numbers are the bar button's scaled to the icon (%.3f), the "
        .. "key in the bar's box scaled so"):format(at100[1]))
    check(near(at150[1], 1 / 1.5) and near(at150[2], 1 / 1.5) and near(at150[3], 1 / 1.5)
        and near(at150[4], Art.ICON - Art.KEY_IN / 1.5) and near(at150[5], Art.KEY_H / 1.5),
        ("at 150%%, the icons as large as the bar's buttons, they are drawn at the bar's size (%.3f, %.3f, %.3f), the "
        .. "key's box the bar's too"):format(at150[1], at150[2], at150[3]))
    local at200 = words(2)
    check(near(at200[1], 0.5) and near(at200[2], 0.5) and near(at200[3], 0.5),
        ("at 200%%, past the bar's buttons, no larger than the bar's (%.3f): issue 4"):format(at200[1]))
    check(near(at50[1], third) and near(at50[2], third) and near(at50[3], third),
        "at 50% they are smaller with the icons, and inside them")
    -- A bar button larger than the icons: text scaled to the icon stays inside it.
    local host = W.frames.ActionButton9
    local wide = host.w
    host.w = Art.ICON * 1.6
    local big = words(1)
    host.w = wide
    check(near(big[1], 1 / 1.6) and near(big[2], 1 / 1.6) and near(big[3], 1 / 1.6),
        ("a bar button larger than the icons: the key, the count and the cooldown's numbers drawn as the button's, "
        .. "scaled to the icon (%.3f, %.3f, %.3f)"):format(big[1], big[2], big[3]))
    -- A bar key lettered larger than the template: icons use the bar's own lettering, scaled.
    do
    host.HotKey, host.Count = host:CreateFontString(nil, "ARTWORK", "NumberFontNormalSmallGray"), host.Count
    host.HotKey:SetFont("Fonts\\FRIZQT__.TTF", 18, "OUTLINE")
    host.Count:SetFont("Fonts\\FRIZQT__.TTF", 16, "OUTLINE")
    F.SetSize(1)
    for _ = 1, 4 do flushAll() end
    tap("9")
    local lettered = unitOn("ActionButton9").entries[1]
    local _, keySize, keyFlags = lettered.key:GetFont()
    local _, countSize = lettered.count:GetFont()
    tap("9")
    host.HotKey, host.Count.lettering = nil, nil
    check(keySize == 18 and keyFlags == "OUTLINE" and countSize == 16 and near(lettered.key:GetTextScale(), third),
        ("the bar's key and count in a lettering of their own: the icons' in the same (key %s, count %s), scaled to "
        .. "the icon (%.3f)"):format(tostring(keySize), tostring(countSize), lettered.key:GetTextScale()))
    end
    F.SetSize(1)
    for _ = 1, 4 do flushAll() end

    -- The icons' keys: shown as shipped; hidden, the keys still pick; in Quick Keybind Mode shown all the same.
    start()
    tap("9")
    local frame = unitOn("ActionButton9").entries[1]
    local shownKey = frame.key:GetText()
    lays = 0
    check(F.ShowKeys() and shownKey == "1" and F.SetShowKeys(false) == true and not F.ShowKeys()
        and frame.key:GetText() == "" and lays == 0,
        ("as shipped an icon shows its key (%s); turned off, the open flyout's icons show none at once, with nothing "
        .. "laid out (%d)"):format(tostring(shownKey), lays))
    local casts = #W.casts
    tap("1")
    check(openOn() == "none" and #W.casts == casts + 1, "with the keys not shown, an icon's key still picks it")
    tap("9")
    local hiddenAgain = frame.key:GetText()
    tap("9")
    local keysOn = NS.Keys.On
    NS.Keys.On = function() return true end
    tap("9")
    local quick = frame.key:GetText()
    tap("9")
    NS.Keys.On = keysOn
    check(hiddenAgain == "" and quick == "1",
        ("opened again it shows none (%q); in Quick Keybind Mode it shows its key all the same (%q)"):format(
        tostring(hiddenAgain), tostring(quick)))
    local status = NS.FeedbackUI.Text(false)
    check(status:find("show keys on flyout icons: off", 1, true) ~= nil,
        "the status report says the keys are not shown")
    -- the settings page's two boxes
    NS.ProfileUI.Build()
    NS.KeysUI.Build()
    NS.Arrange.Refresh()
    local w = NS.ProfileUI.panel.arrange
    local boxShown = w.keysShow:GetChecked()
    w.keysShow.checked = true
    w.keysShow.scripts.OnClick(w.keysShow)
    tap("9")
    local backOn = frame.key:GetText()
    tap("9")
    w.hover.checked = true
    lays = 0
    w.hover.scripts.OnClick(w.hover)
    check(boxShown == false and F.ShowKeys() and backOn == "1" and w.keysShow:GetChecked() and F.Hover()
        and w.hover:GetChecked() and lays == 0,
        "the settings page's boxes turn the keys back on and opening on mouseover on, with nothing laid out")
    w.hover.checked = false
    w.hover.scripts.OnClick(w.hover)

    -- as before this
    start()
    local all = F.List()
    offBars(all)
    W.placed[9], W.placed[10] = false, false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    F.Apply()
    for _ = 1, 4 do flushAll() end
    W.base["9"], W.base["0"] = hadNine, hadTen
    if not hadPlaced then W.placed = nil end
end

print("a button whose flyout shows nothing: an item added there makes a flyout of the button's own and it")
do
    -- Something added onto a bare flyout's button keeps the button's own ability in it.
    local F = NS.Flyouts
    local hadPlaced, hadBags = W.placed, W.bags
    W.placed = W.placed or {}
    local host = "ActionButton11"
    local function ids(flyout)
        local out = {}
        for i, entry in ipairs(flyout and flyout.entries or {}) do out[i] = tostring(entry.id) end
        return table.concat(out, " ")
    end
    local function bags(list)
        W.bags = list
        fire("BAG_UPDATE_DELAYED")
        drawn()
        flushAll()
    end
    local function stackItem(id)
        W.cursor = { "item", id }
        fire("ACTIONBAR_SHOWGRID")
        local tab = tabOf(host)
        tab.scripts.OnReceiveDrag(tab)
        W.cursor = nil
        fire("ACTIONBAR_HIDEGRID")
        flushAll()
    end
    -- With hiding off, an item of none stays in a hand-made flyout.
    F.SetHiding(false)
    W.bags = { 703 }
    W.placed[11] = { "item", 701 }
    fire("ACTIONBAR_SLOT_CHANGED", 11)
    flushAll()
    stackItem(703)
    local kept = F.At(host)
    check(kept ~= nil and ids(kept) == "701 703",
        "as shipped, an item the player has none of on a button and a drink dropped on it: the flyout holds both: "
            .. ids(kept))
    if kept then F.Forget(kept, "x") end
    flushAll()
    -- from here on with "Hide items I have none of" turned on
    F.SetHiding(true)
    -- a bandage on the button (701), and a flyout of it and another kind of bandage (702)
    W.bags = { 701, 702, 703 }
    W.placed[11] = { "item", 701 }
    fire("ACTIONBAR_SLOT_CHANGED", 11)
    flushAll()
    stackItem(702)
    local own = F.At(host)
    check(own ~= nil and ids(own) == "701 702", "a flyout of the item on a button and one more: " .. ids(own))
    -- the button's own icon taken off the flyout once, and none left of the other: nothing to show
    F.Remove(own, 1)
    bags({ 701, 703 })
    check(F.At(host) == nil and #F.Full(own) == 1,
        "the button's own icon taken off and none left of the other item, the flyout shows nothing: a plain button")
    stackItem(703)
    check(F.At(host) == own and ids(own) == "701 703" and #F.Full(own) == 3,
        "a potion dropped on its plus: the flyout holds the button's own, first, and the potion: " .. ids(own))
    -- Only the button's own ability shown (702 is left out): no flyout any more.
    local function listed(flyout)
        for _, one in ipairs(F.List()) do
            if one == flyout then return true end
        end
        return false
    end
    F.Remove(own, 2)
    check(F.At(host) == nil and not listed(own),
        "the potion dragged off again, only the button's own is left to show: it is no flyout any more, and is gone")
    bags({ 701, 702, 703, 704 })
    check(F.At(host) == nil, "the item it had left out does not bring it back")
    stackItem(703)
    local fresh = F.At(host)
    check(fresh ~= nil and fresh ~= own and ids(fresh) == "701 703" and #F.Full(fresh) == 2,
        "a potion dropped on the plus again makes a flyout anew, of the button's own and the potion: " .. ids(fresh))
    -- a flyout that shows icons is left as it is: its own icon taken off by hand stays off
    F.Remove(fresh, 1)
    stackItem(704)
    check(ids(fresh) == "703 704", "one that shows icons keeps its own icon off when another is added: " .. ids(fresh))
    -- the other way in (Add to Flyout in gamepad mode), from showing nothing again
    F.Remove(fresh, 2)
    bags({ 701, 704 })
    check(F.At(host) == nil and listed(fresh) and #F.Full(fresh) == 1, "its last icon out of stock, it shows nothing")
    local led = F.StackLed({ kind = "item", id = 701 }, { kind = "item", id = 704 }, W.frames[host])
    flushAll()
    check(led == fresh and ids(fresh) == "701 704", "added by the button's ability, the same: " .. ids(fresh))
    -- the button's own item dropped there is refused: it is the button's own
    F.Remove(fresh, 1)
    bags({ 701 })
    check(F.At(host) == nil and listed(fresh) and #F.Full(fresh) == 2, "and showing nothing once more")
    local errorsBefore = #W.errors
    stackItem(701)
    check(#F.Full(fresh) == 2 and #W.errors == errorsBefore + 1 and W.errors[#W.errors] == "That is in the flyout already.",
        "the button's own item dropped on it is refused as ever: " .. tostring(W.errors[#W.errors]))
    F.Forget(fresh, "x")
    F.SetHiding(false)
    W.placed[11] = nil
    fire("ACTIONBAR_SLOT_CHANGED", 11)
    W.placed, W.bags = hadPlaced, hadBags
    flushAll()
end

print("a frame the game keeps from addons without saying so is passed over when every frame is asked")
do
    -- A forbidden frame whose IsForbidden says false must not break the frame walk.
    local Bars = NS.Bars
    local before = #Bars.All(true)
    local barred = CreateFrame("CheckButton", "TESTBarredFrame", UIParent)
    barred.barred = true
    local ok, found = pcall(Bars.All, true)
    check(ok and #found == before and before > 0,
        "the walk goes on past it and finds the bars' buttons as before: " .. tostring(ok and #found or found))
    local named, isButton = pcall(Bars.Named, "TESTBarredFrame")
    check(named and isButton == nil, "asked for by name, it is no bar button, and no error")
    Bars.ForgetCopies()
    check(pcall(Bars.Copies) == true, "nor does the search for the bind dialog's copies stop at it")
    for i = #W.all, 1, -1 do
        if W.all[i] == barred then table.remove(W.all, i) end
    end
    W.frames.TESTBarredFrame, _G.TESTBarredFrame = nil, nil
    Bars.ForgetCopies()
end

print("an icon dragged out of a flyout and let go on the flyout's own bar button: the flyout comes onto the cursor")
do
    -- A spell from the flyout dropped on its own bar button swaps; a spell dropped there lifts the flyout.
    local F = NS.Flyouts
    local Move = NS.Move
    local hadPlaced = W.placed
    W.placed = W.placed or {}
    W.placed[11] = 9701
    fire("ACTIONBAR_SLOT_CHANGED", 11)
    flushAll()
    for _, id in ipairs({ 9702, 9703 }) do stack("ActionButton11", id) end
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    local flyout, unit = F.At("ActionButton11")
    local base = W.frames.ActionButton11
    local function ids()
        local out = {}
        for i, e in ipairs(flyout.entries) do out[i] = tostring(e.id) end
        return table.concat(out, " ")
    end
    check(flyout ~= nil and ids() == "9701 9702 9703" and flyout.main.id == 9701, "a flyout of three, led by its button's own")
    -- 9703 dragged out of the flyout, and let go on the bar button itself
    F.Show(unit.index)
    local icon
    for _, frame in ipairs(unit.entries) do
        if frame.entry and frame.entry.id == 9703 then icon = frame end
    end
    W.mouseDown = true
    icon.scripts.OnDragStart(icon)
    W.mouseX, W.mouseY = 5000, 5000
    Move.Tick(0.02)
    fire("CURSOR_CHANGED")
    flushAll()
    check(Move.Carried() ~= nil and select(4, GetCursorInfo()) == 9703, "one of its icons dragged out is on the cursor")
    DropOn(base)
    fire("ACTIONBAR_SLOT_CHANGED", 11)
    fire("CURSOR_CHANGED")
    W.mouseDown = false
    Move.Tick(0.02)
    Move.Tick(0.02)
    for _ = 1, 6 do flushAll() end
    check(select(2, GetActionInfo(11)) == 9703 and select(4, GetCursorInfo()) == 9701,
        "let go on the bar button: the button holds it and the button's old ability is on the cursor, as on any bar")
    -- the game's pass of each second
    W.ticker()
    for _ = 1, 6 do flushAll() end
    local listed = false
    for _, one in ipairs(F.List()) do listed = listed or one == flyout end
    check(listed and F.At("ActionButton11") == nil and flyout.main.id == 9701 and ids() == "9701 9702",
        "the button is a plain one now, and the flyout goes along with its own on the cursor; the icon dragged out "
            .. "is off its list: " .. ids())
    check(GetActionInfo(10) == nil, "a free button to set it down on")
    PlaceAction(10)
    fire("CURSOR_CHANGED")
    for _ = 1, 6 do flushAll() end
    W.ticker()
    for _ = 1, 6 do flushAll() end
    check(F.At("ActionButton10") == flyout and flyout.main.id == 9701 and ids() == "9701 9702"
        and F.At("ActionButton11") == nil and select(2, GetActionInfo(11)) == 9703,
        "its own set down on a free button: the flyout is on that one, and the other button holds the new one, plain")
    F.Forget(flyout, "x")
    for _, slot in ipairs({ 10, 11 }) do
        W.placed[slot] = false
        fire("ACTIONBAR_SLOT_CHANGED", slot)
    end
    W.placed = hadPlaced
    for _ = 1, 4 do flushAll() end
end

-- What a bar button shows of a flyout, as the player sees it: whether the secure code has one on it, whether an
-- arrow hangs on it, whether a flyout's own picture is drawn over it, whether its key opens one, and whether a
-- click on it opens one. The same words in a fight as out of one.
local function lookOf(name, key)
    local F = NS.Flyouts
    local button, r = W.frames[name], root()
    local units = F.Units()
    local grip, face, shownMenu = false, false, false
    for _, unit in ipairs(units) do
        if unit.opener.parent == button and unit.opener.shown then grip = true end
        if unit.face.parent == button and unit.face.shown then face = true end
        if unit.menu:IsShown() then shownMenu = true end
    end
    local clicked = false
    if not shownMenu and not GetCursorInfo() then
        local casts = #W.casts
        click(button, true); click(button, false)
        for _, unit in ipairs(units) do
            if unit.menu:IsShown() then clicked = true end
        end
        if clicked then
            click(button, true); click(button, false)
        end
        while #W.casts > casts do table.remove(W.casts) end
    end
    return ("on it %s, arrow %s, picture %s, key %s, click %s"):format(tostring(r.attrs["host-" .. name] ~= nil),
        tostring(grip), tostring(face), tostring(opens(key)), tostring(clicked))
end

print("a flyout's bar button lifted in a fight comes off its button at once, as out of one")
do
    -- In-combat moves end the same as out of a fight.
    local F = NS.Flyouts
    local hadPlaced = W.placed
    W.placed = W.placed or {}
    W.placed[9], W.placed[10] = 9801, false
    for _, slot in ipairs({ 9, 10 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    -- each of the two buttons has a key of its own
    local hadNine, hadZero = W.base["9"], W.base["0"]
    W.base["9"], W.base["0"] = "ACTIONBUTTON9", "ACTIONBUTTON10"
    rebound()
    flushAll()
    for _, id in ipairs({ 9802, 9803 }) do stack("ActionButton9", id) end
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    rebound()
    for _ = 1, 4 do flushAll() end
    local flyout = F.At("ActionButton9")
    -- a picture of its own, drawn over the button
    F.SetIcon(flyout, 135999)
    local nine, ten = W.frames.ActionButton9, W.frames.ActionButton10
    check(flyout ~= nil and F.LiftWrapped("ActionButton9") and F.LiftWrapped("ActionButton10"),
        "before a fight the secure code is run at a drag off any bar button")
    local there = "on it true, arrow true, picture true, key true, click true"
    local bare = "on it false, arrow false, picture false, key false, click false"
    check(lookOf("ActionButton9", "9") == there, "the flyout on its button: " .. lookOf("ActionButton9", "9"))

    -- out of a fight: lifted, it is on no button while it is carried; set down, it is on that button
    DragOff(nine)
    for _ = 1, 4 do flushAll() end
    local calmLifted = lookOf("ActionButton9", "9")
    DropOn(ten)
    for _ = 1, 4 do flushAll() end
    local calmDown = lookOf("ActionButton10", "0")
    check(calmLifted == bare and calmDown == there and F.At("ActionButton10") == flyout,
        "out of a fight a flyout lifted is on no button, and set down it is on that button: " .. calmLifted .. " / " .. calmDown)
    DragOff(ten)
    for _ = 1, 4 do flushAll() end
    DropOn(nine)
    for _ = 1, 4 do flushAll() end
    check(F.At("ActionButton9") == flyout and lookOf("ActionButton9", "9") == there, "back on its first button")

    -- in a fight: the same at every step
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    DragOff(nine)
    flushAll()
    local fightLifted = lookOf("ActionButton9", "9")
    check(select(4, GetCursorInfo()) == 9801, "in a fight the button's ability is lifted onto the cursor")
    check(fightLifted == calmLifted, "lifted in a fight, the flyout is on no button, as out of one: " .. fightLifted)
    check(GetBindingAction("9", true) == "ACTIONBUTTON9", "and the button's key is the button's own again")
    DropOn(ten)
    flushAll()
    local fightDown = lookOf("ActionButton10", "0")
    check(fightDown == calmDown and flyout.host == "ActionButton10",
        "set down on another button in the fight, the flyout is on that button, as out of one: " .. fightDown)
    check(lookOf("ActionButton9", "9") == bare, "and nothing of it is left on the button it came from")
    -- the arrow stands 2 closer to its button while the flyout is open, as the game's own: in a fight too
    do
        local _, unit = F.At("ActionButton10")
        local function out() return math.abs(unit.arrow.point[4]) + math.abs(unit.arrow.point[5]) end
        local shut = out()
        click(ten, true); click(ten, false)
        local opened = unit.menu:IsShown() and out()
        click(ten, true); click(ten, false)
        check(shut == 4 and opened == 2 and out() == 4 and not unit.menu:IsShown(),
            ("in a fight the arrow stands closer while its flyout is open, as out of one: shut %s, open %s, shut again %s")
                :format(tostring(shut), tostring(opened), tostring(out())))
    end

    -- with the bars locked and the game's key for it not held the game lifts nothing: the flyout stays
    W.locked = true
    DragOff(ten)
    flushAll()
    check(GetCursorInfo() == nil and lookOf("ActionButton10", "0") == there,
        "a drag that lifts nothing (the bars locked) leaves the flyout on its button")
    W.locked = nil

    -- lifted and let go of over nothing, in the fight: off the bars at once, and removed for good after it
    DragOff(ten)
    flushAll()
    W.cursor = nil
    fire("CURSOR_CHANGED")
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    check(lookOf("ActionButton10", "0") == bare and lookOf("ActionButton9", "9") == bare,
        "lifted and let go of over nothing in a fight: no button shows the flyout, as out of one")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    local kept = false
    for _, own in ipairs(F.List()) do kept = kept or own == flyout end
    check(not kept and lookOf("ActionButton10", "0") == bare, "the fight over, it is removed, as one let go of out of a fight")
    W.guard = nil
    for _, slot in ipairs({ 9, 10 }) do
        W.placed[slot] = false
        fire("ACTIONBAR_SLOT_CHANGED", slot)
    end
    W.placed = hadPlaced
    W.base["9"], W.base["0"] = hadNine, hadZero
    rebound()
    for _ = 1, 4 do flushAll() end
end

print("let go on an icon in a fight, an ability lands where it lands out of one: by where on the icon it is let go")
do
    -- Each case runs out of a fight (UI/Move.lua) and in one (secure code), and both ends must match.
    local F, Move, Art = NS.Flyouts, NS.Move, NS.Art
    local hadPlaced = W.placed
    W.placed = W.placed or {}
    W.placed[9] = 9901
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    flushAll()
    local nine = W.frames.ActionButton9
    local flyout, unit, f
    local function ids()
        local out = {}
        for i, e in ipairs(flyout.entries) do out[i] = tostring(e.id) end
        return table.concat(out, " ")
    end
    -- what stands on each spot, as the secure code has it
    local function stood()
        local out, r = {}, root()
        for spot = 1, r.attrs["count" .. f] or 0 do
            local frame = W.frames[r.attrs["at" .. f .. "_" .. spot]]
            out[spot] = tostring(frame and frame:IsShown() and (frame.attrs.spell or frame.attrs.item))
        end
        return table.concat(out, " ")
    end
    local function held()
        local kind, _, _, id = GetCursorInfo()
        return kind and tostring(id) or "nothing"
    end
    local function drop()
        W.cursor = nil
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_HIDEGRID")
    end
    -- the same start each time: the button's own and three more
    local function fresh()
        drop()
        if Move.Preview() then Move.PreviewEnd() end
        local all = F.List()
        offBars(all)
        F.Apply()
        flushAll()
        for _, id in ipairs({ 9902, 9903, 9904 }) do stack("ActionButton9", id) end
        drop()
        for _ = 1, 4 do flushAll() end
        flyout, unit = F.At("ActionButton9")
        f = unit.index
        local long = F.Slot(4) + Art.ICON + Art.PAD
        local upright = unit.way == "UP" or unit.way == "DOWN"
        unit.menu.rect = upright and { 100, 100 + Art.STRIP, 300 + long, 300 } or { 100, 100 + long, 300 + Art.STRIP, 300 }
    end
    -- a screen point that many places along the strip (0.5 the first icon's middle)
    local function point(r)
        local menu = unit.menu
        local d, s = Art.FIRST - Art.NEXT / 2 + r * (Art.ICON + Art.NEXT), menu:GetEffectiveScale()
        local x, y = (menu.rect[1] + menu.rect[2]) / 2, (menu.rect[3] + menu.rect[4]) / 2
        if unit.way == "UP" then y = menu.rect[4] + d end
        if unit.way == "DOWN" then y = menu.rect[3] - d end
        if unit.way == "RIGHT" then x = menu.rect[1] + d end
        if unit.way == "LEFT" then x = menu.rect[2] - d end
        return x * s, y * s
    end
    -- the mouse that part of the way along an icon's place, as the game tells the secure code: across and up the
    -- icon itself, each 0 to 1
    local function on(frame, part)
        local g = (part * (Art.ICON + Art.NEXT) - Art.NEXT / 2) / Art.ICON
        if unit.way == "UP" then
            frame.mouseAt = { 0.5, g }
        elseif unit.way == "DOWN" then
            frame.mouseAt = { 0.5, 1 - g }
        elseif unit.way == "RIGHT" then
            frame.mouseAt = { g, 0.5 }
        else
            frame.mouseAt = { 1 - g, 0.5 }
        end
    end
    local function fight(on)
        if on then
            W.guard = true
            fire("PLAYER_REGEN_DISABLED")
            W.combat = true
        else
            W.combat = false
            fire("PLAYER_REGEN_ENABLED")
            W.guard = nil
        end
        for _ = 1, 4 do flushAll() end
    end
    -- where on an icon: its middle (held there until it is lit, out of a fight), or the rim at either end
    local PARTS = { { "the middle", 0.5 }, { "the near rim", 0.1 }, { "the far rim", 0.9 } }
    -- One of the flyout's own icons, the one in place `a`, dragged and let go on the one in place `b`.
    local function calmMove(a, b, part)
        fresh()
        F.Show(unit.index)
        W.mouseDown = true
        local mover = unit.entries[a]
        mover.scripts.OnDragStart(mover)
        W.mouseX, W.mouseY = point(b - 1 + part)
        -- on its middle it is lit after a fifth of a second; on a rim it is let go at once
        local stay = part == 0.5 and 4 or 1
        for _ = 1, stay do Move.Tick(0.1) end
        W.mouseDown = false
        Move.Tick(0.02)
        for _ = 1, 40 do Move.Step(0.02) end
        flushAll()
        return ids()
    end
    local function fightMove(a, b, part)
        fresh()
        fight(true)
        click(nine, true); click(nine, false)
        local mover, target = unit.entries[a], unit.entries[b]
        DragOff(mover)
        flushAll()
        on(target, part)
        DropOn(target)
        target.mouseAt = nil
        flushAll()
        local during, standing = ids(), stood()
        fight(false)
        flyout, unit = F.At("ActionButton9")
        f = unit and unit.index
        return during, standing, flyout and ids() or "no flyout"
    end
    for _, case in ipairs({ { 1, 3 }, { 4, 2 }, { 2, 1 }, { 2, 3 }, { 3, 4 }, { 1, 4 } }) do
        for _, where in ipairs(PARTS) do
            local a, b = case[1], case[2]
            local calm = calmMove(a, b, where[2])
            local during, standing, after = fightMove(a, b, where[2])
            check(during == calm and standing == calm and after == calm,
                ("its own icon %d let go on %s of icon %d: out of a fight %s; in one %s (standing %s), after it %s")
                    :format(a, where[1], b, calm, during, standing, after))
        end
    end
    -- An ability from elsewhere let go on the icon in place `b` of the open flyout.
    local function calmAdd(b, part)
        fresh()
        F.Show(unit.index)
        W.cursor = { "spell", 7, "spell", 9950, 9950 }
        fire("CURSOR_CHANGED")
        flushAll()
        W.mouseX, W.mouseY = point(b - 1 + part)
        local icon = unit.entries[b]
        icon.scripts.OnEnter(icon)
        local p = Move.Preview()
        if not p then return "no preview", "" end
        p.tab.over, p.catcher.over = false, true
        local stay = part == 0.5 and 4 or 1
        for _ = 1, stay do Move.Tick(0.1) end
        p.catcher.scripts.OnReceiveDrag(p.catcher)
        flushAll()
        local order, carried = ids(), held()
        drop()
        return order, carried
    end
    local function fightAdd(b, part)
        fresh()
        fight(true)
        click(nine, true); click(nine, false)
        W.cursor = { "spell", 7, "spell", 9950, 9950 }
        fire("CURSOR_CHANGED")
        local target = unit.entries[b]
        on(target, part)
        DropOn(target)
        target.mouseAt = nil
        flushAll()
        local during, standing, carried = ids(), stood(), held()
        drop()
        fight(false)
        flyout, unit = F.At("ActionButton9")
        f = unit and unit.index
        return during, standing, carried, flyout and ids() or "no flyout"
    end
    for b = 1, 4 do
        for _, where in ipairs(PARTS) do
            local calm, calmHeld = calmAdd(b, where[2])
            local during, standing, carried, after = fightAdd(b, where[2])
            check(during == calm and standing == calm and after == calm and carried == calmHeld,
                ("an ability from elsewhere let go on %s of icon %d: out of a fight %s, the cursor holding %s; in one %s "
                    .. "(standing %s), the cursor holding %s, after it %s"):format(where[1], b, calm, calmHeld, during,
                    standing, carried, after))
        end
    end
    -- The same ability, on the cursor with no mouse button held (what a swap leaves there), set down by a press on
    -- the icon with the mouse moved before the release: the game takes that for a drag begun on the icon and
    -- tells the secure code what the cursor holds. In a fight the icon was lifted off its flyout for it and what
    -- was carried thrown away. It is set down as a drop there is, and the release that follows, a drop on the
    -- same icon of what that left on the cursor, sets nothing down a second time.
    local function fightPress(b, part)
        fresh()
        fight(true)
        click(nine, true); click(nine, false)
        W.cursor = { "spell", 7, "spell", 9950, 9950 }
        fire("CURSOR_CHANGED")
        local target = unit.entries[b]
        on(target, part)
        click(target, true)
        DragOff(target)
        flushAll()
        if GetCursorInfo() then DropOn(target) end
        target.mouseAt = nil
        flushAll()
        local during, standing, carried = ids(), stood(), held()
        drop()
        fight(false)
        flyout, unit = F.At("ActionButton9")
        f = unit and unit.index
        return during, standing, carried, flyout and ids() or "no flyout"
    end
    for b = 1, 4 do
        for _, where in ipairs(PARTS) do
            local calm, calmHeld = calmAdd(b, where[2])
            local casts = #W.casts
            local during, standing, carried, after = fightPress(b, where[2])
            check(during == calm and standing == calm and after == calm and carried == calmHeld and #W.casts == casts,
                ("an ability on the cursor set down by a press on %s of icon %d, the mouse moved before the release: "
                    .. "as let go there out of a fight (%s, the cursor holding %s); in one %s (standing %s), the cursor "
                    .. "holding %s, after it %s"):format(where[1], b, calm, calmHeld, during, standing, carried, after))
        end
    end
    -- one the flyout holds already: nothing changes, and it is refused once, not at the press and at the release
    do
        fresh()
        fight(true)
        click(nine, true); click(nine, false)
        W.cursor = { "spell", 7, "spell", 9903, 9903 }
        fire("CURSOR_CHANGED")
        local target, said = unit.entries[2], #W.errors
        on(target, 0.5)
        click(target, true)
        DragOff(target)
        if GetCursorInfo() then DropOn(target) end
        target.mouseAt = nil
        flushAll()
        check(ids() == "9901 9902 9903 9904" and stood() == "9901 9902 9903 9904" and held() == "9903"
            and #W.errors == said + 1 and W.errors[#W.errors] == "That is in the flyout already.",
            "one the flyout holds already, pressed on an icon in a fight: nothing moves, it stays on the cursor, and it "
            .. "is refused once: " .. ids() .. ", " .. tostring(#W.errors - said) .. " said")
        drop()
        fight(false)
        flyout, unit = F.At("ActionButton9")
        f = unit.index
    end
    -- out of a fight too a press with something carried lifts no icon: the release sets it down
    do
        fresh()
        F.Show(unit.index)
        W.cursor = { "spell", 7, "spell", 9950, 9950 }
        fire("CURSOR_CHANGED")
        flushAll()
        local icon = unit.entries[2]
        icon.scripts.OnDragStart(icon)
        check(Move.Moving() == nil and ids() == "9901 9902 9903 9904",
            "out of a fight a press on an icon with an ability carried lifts no icon, the mouse moved or not")
        drop()
        if Move.Preview() then Move.PreviewEnd() end
        icon.scripts.OnDragStart(icon)
        check(Move.Moving() ~= nil, "and with the cursor empty a drag on it lifts it, as ever")
        Move.Cancel()
        flushAll()
    end
    -- let go on the plus: by the button, in a fight (the plus stands on the arrow there) as out of one
    do
        fresh()
        W.cursor = { "spell", 7, "spell", 9950, 9950 }
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_SHOWGRID")
        flushAll()
        local tab = tabOf("ActionButton9")
        local x, y = tab:GetCenter()
        W.mouseX, W.mouseY = x * tab:GetEffectiveScale(), y * tab:GetEffectiveScale()
        tab.over = true
        tab.scripts.OnEnter(tab)
        tab.scripts.OnReceiveDrag(tab)
        tab.over = nil
        flushAll()
        local calm = ids()
        fresh()
        fight(true)
        W.cursor = { "spell", 7, "spell", 9950, 9950 }
        fire("CURSOR_CHANGED")
        DropOn(unit.opener)
        flushAll()
        local during, standing = ids(), stood()
        fight(false)
        flyout, unit = F.At("ActionButton9")
        f = unit.index
        check(calm == "9950 9901 9902 9903 9904" and during == calm and standing == calm and ids() == calm,
            ("let go on the plus: out of a fight %s; in one %s (standing %s), after it %s"):format(calm, during, standing, ids()))
    end
    -- Let go in the space between two icons. Out of a fight it goes in between them. In a fight the mouse is on
    -- neither icon there, and what was let go fell through the flyout: an icon's reach takes in half that space
    -- at each end, the nearer icon is run, and the side is read off the strip.
    do
        fresh()
        local hit, upright = unit.entries[2].hit, unit.way == "UP" or unit.way == "DOWN"
        local half = Art.NEXT / 2
        check(hit ~= nil and hit[1] == (upright and 0 or -half) and hit[2] == hit[1] and hit[3] == (upright and -half or 0)
            and hit[4] == hit[3], "an icon's reach takes in half the space to its neighbor at each end of it, along the flyout")
        -- the mouse on the strip that many places along it, as the game tells the secure code
        local function strip(r)
            local long = root().attrs["mlong" .. f]
            local g = (Art.FIRST - Art.NEXT / 2 + r * (Art.ICON + Art.NEXT)) / long
            if unit.way == "UP" then
                unit.menu.mouseAt = { 0.5, g }
            elseif unit.way == "DOWN" then
                unit.menu.mouseAt = { 0.5, 1 - g }
            elseif unit.way == "RIGHT" then
                unit.menu.mouseAt = { g, 0.5 }
            else
                unit.menu.mouseAt = { 1 - g, 0.5 }
            end
        end
        -- its own icon in place `a`, let go between the icons in places `x` and `x + 1` (as they stood at first)
        local function calmBetween(a, x)
            fresh()
            F.Show(unit.index)
            W.mouseDown = true
            local mover = unit.entries[a]
            mover.scripts.OnDragStart(mover)
            W.mouseX, W.mouseY = point(x)
            Move.Tick(0.1)
            W.mouseDown = false
            Move.Tick(0.02)
            for _ = 1, 40 do Move.Step(0.02) end
            flushAll()
            return ids()
        end
        local function fightBetween(a, x, onFirst)
            fresh()
            fight(true)
            click(nine, true); click(nine, false)
            local mover, first, second = unit.entries[a], unit.entries[x], unit.entries[x + 1]
            DragOff(mover)
            flushAll()
            -- the space between the two as they stand now, the mouse on neither icon
            strip(first.attrs.ffspot)
            DropOn(onFirst and first or second)
            unit.menu.mouseAt = nil
            flushAll()
            local during, standing = ids(), stood()
            fight(false)
            flyout, unit = F.At("ActionButton9")
            f = unit and unit.index
            return during, standing, flyout and ids() or "no flyout"
        end
        for _, case in ipairs({ { 1, 3 }, { 4, 1 }, { 1, 2 }, { 4, 2 } }) do
            local a, x = case[1], case[2]
            local calm = calmBetween(a, x)
            for _, onFirst in ipairs({ true, false }) do
                local during, standing, after = fightBetween(a, x, onFirst)
                check(during == calm and standing == calm and after == calm,
                    ("its own icon %d let go between icons %d and %d (within reach of the %s): out of a fight %s; in one %s "
                        .. "(standing %s), after it %s"):format(a, x, x + 1, onFirst and "first" or "second", calm, during,
                        standing, after))
            end
        end
        for x = 1, 3 do
            fresh()
            F.Show(unit.index)
            W.cursor = { "spell", 7, "spell", 9950, 9950 }
            fire("CURSOR_CHANGED")
            flushAll()
            W.mouseX, W.mouseY = point(x)
            local icon = unit.entries[x]
            icon.scripts.OnEnter(icon)
            local p = Move.Preview()
            p.tab.over, p.catcher.over = false, true
            Move.Tick(0.1)
            p.catcher.scripts.OnReceiveDrag(p.catcher)
            flushAll()
            local calm = ids()
            for _, onFirst in ipairs({ true, false }) do
                fresh()
                fight(true)
                click(nine, true); click(nine, false)
                W.cursor = { "spell", 7, "spell", 9950, 9950 }
                fire("CURSOR_CHANGED")
                strip(x)
                DropOn(unit.entries[onFirst and x or x + 1])
                unit.menu.mouseAt = nil
                flushAll()
                local during, standing, carried = ids(), stood(), held()
                drop()
                fight(false)
                flyout, unit = F.At("ActionButton9")
                f = unit and unit.index
                check(during == calm and standing == calm and carried == "nothing" and flyout ~= nil and ids() == calm,
                    ("an ability from elsewhere let go between icons %d and %d (within reach of the %s): out of a fight %s; "
                        .. "in one %s (standing %s), the cursor holding %s"):format(x, x + 1, onFirst and "first" or "second",
                        calm, during, standing, carried))
            end
        end
    end
    -- a full flyout takes what comes from elsewhere in an icon's place wherever on the icon it is let go
    do
        fresh()
        for id = 9905, 9912 do stack("ActionButton9", id) end
        drop()
        for _ = 1, 4 do flushAll() end
        flyout, unit = F.At("ActionButton9")
        f = unit.index
        check(#flyout.entries == F.MAX, "a flyout filled to twelve")
        fight(true)
        click(nine, true); click(nine, false)
        W.cursor = { "spell", 7, "spell", 9950, 9950 }
        fire("CURSOR_CHANGED")
        local target = unit.entries[2]
        on(target, 0.9)
        DropOn(target)
        target.mouseAt = nil
        flushAll()
        check(#flyout.entries == F.MAX and flyout.entries[2].id == 9950 and held() == "9902",
            "full, in a fight: let go on an icon's rim it takes that icon's place all the same, the old one on the cursor")
        drop()
        fight(false)
    end
    drop()
    local all = F.List()
    offBars(all)
    F.Apply()
    W.placed[9] = false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    W.placed = hadPlaced
    for _ = 1, 4 do flushAll() end
end

print("an ability carried onto a flyout's bar button: set down by a click out of a fight, by a drag in one")
do
    -- In a fight [cursor] reads empty, so a click with an ability carried still opens the flyout;
    -- a drag let go there places it as out of a fight. Among the last of the tests that play.
    local F = NS.Flyouts
    W.placed = W.placed or {}
    W.base["9"], W.base["0"] = "ACTIONBUTTON9", "ACTIONBUTTON10"
    local nine, ten = W.frames.ActionButton9, W.frames.ActionButton10
    -- the same start each time: a flyout of three on button 9 with a picture of its own, button 10 empty
    local function start()
        W.combat = false
        W.cursor = nil
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_HIDEGRID")
        local all = F.List()
        offBars(all)
        W.placed[9], W.placed[10] = 9801, false
        for _, slot in ipairs({ 9, 10 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
        F.Apply()
        rebound()
        for _ = 1, 4 do flushAll() end
        for _, id in ipairs({ 9802, 9803 }) do stack("ActionButton9", id) end
        W.cursor = nil
        fire("ACTIONBAR_HIDEGRID")
        rebound()
        for _ = 1, 4 do flushAll() end
        local flyout = F.At("ActionButton9")
        F.SetIcon(flyout, 135999)
        return flyout
    end
    local function carry(id)
        W.cursor = { "spell", 7, "spell", id, id }
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_SHOWGRID")
        flushAll()
    end
    local function fight(on)
        if on then
            W.guard = true
            fire("PLAYER_REGEN_DISABLED")
            W.combat = true
            flushAll()
        else
            W.combat = false
            fire("PLAYER_REGEN_ENABLED")
            for _ = 1, 6 do flushAll() end
            W.guard = nil
        end
    end
    local function anyOpen()
        for _, unit in ipairs(F.Units()) do
            if unit.menu:IsShown() then return true end
        end
        return false
    end
    local function mouse9(button)
        click(button, true); click(button, false)
        for _ = 1, 4 do flushAll() end
    end
    -- An ability carried, a click on the flyout's button, then a click on the empty button with what that left on
    -- the cursor: what the player sees after each.
    local function run()
        start()
        local casts = #W.casts
        carry(9850)
        mouse9(nine)
        local first = ("button 9 holds %s, the cursor %s, %d cast, a flyout open %s; button 9: %s"):format(
            tostring(select(2, GetActionInfo(9))), tostring(W.cursor and W.cursor[4]), #W.casts - casts,
            tostring(anyOpen()), lookOf("ActionButton9", "9"))
        mouse9(ten)
        local second = ("button 10 holds %s, the cursor %s, %d cast; button 10: %s"):format(
            tostring(select(2, GetActionInfo(10))), tostring(W.cursor and W.cursor[4]), #W.casts - casts,
            lookOf("ActionButton10", "0"))
        return first, second
    end
    local bare = "on it false, arrow false, picture false, key false, click false"
    local there = "on it true, arrow true, picture true, key true, click true"
    local calmFirst, calmSecond = run()
    check(calmFirst == "button 9 holds 9850, the cursor 9801, 0 cast, a flyout open false; button 9: " .. bare,
        "out of a fight an ability set down by a click on a flyout's button takes the button, and the flyout comes off "
            .. "it with its own ability on the cursor: " .. calmFirst)
    check(calmSecond == "button 10 holds 9801, the cursor nil, 0 cast; button 10: " .. there,
        "that ability set down by a click on an empty button, the flyout is on that button: " .. calmSecond)

    -- In a fight the click's code is told nothing of the cursor: the flyout opens, as with nothing carried. Nothing
    -- is cast and nothing is lost, and let go on the button by a drag the ability takes it (below).
    do
        start()
        fight(true)
        local casts = #W.casts
        carry(9850)
        mouse9(nine)
        check(anyOpen() and #W.casts == casts and select(2, GetActionInfo(9)) == 9801 and select(4, GetCursorInfo()) == 9850,
            "in a fight a click on a flyout's button with an ability carried opens the flyout: nothing is cast, and "
            .. "nothing is lost")
        if anyOpen() then mouse9(nine) end
        W.cursor = nil
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_HIDEGRID")
        fight(false)
    end

    -- A flyout moved in a fight with the cursor still full has its plus where it stands now.
    do
        local Drop = NS.Drop
        local function plus(name)
            local tab = Drop.Tab(name)
            return tab ~= nil and tab:IsShown() and tab.point ~= nil and tab.point[2] == W.frames[name]
        end
        local function marks() return ("9 %s, 10 %s"):format(tostring(plus("ActionButton9")), tostring(plus("ActionButton10"))) end
        start()
        fight(true)
        carry(9850)
        check(marks() == "9 true, 10 false", "in a fight, an ability carried: the plus stands on the flyout's button: " .. marks())
        -- let go on the flyout's own button: the ability takes it, the flyout is on no button, its ability carried
        DropOn(nine)
        flushAll()
        check(select(4, GetCursorInfo()) == 9801 and marks() == "9 false, 10 false",
            "its button taken by the ability let go on it, the flyout is on no button, and no plus stands for it: " .. marks())
        -- set down on the empty button: the cursor is empty, and no plus stands
        DropOn(ten)
        flushAll()
        check(GetCursorInfo() == nil and F.At("ActionButton10") ~= nil and marks() == "9 false, 10 false",
            "set down on another button the flyout is there, and with the cursor empty no plus stands: " .. marks())
        -- lifted again and put back on the first button, which holds the other ability: that one is on the cursor
        DragOff(ten)
        flushAll()
        check(select(4, GetCursorInfo()) == 9801 and marks() == "9 false, 10 false", "lifted again, it is on no button: " .. marks())
        DropOn(nine)
        flushAll()
        check(select(4, GetCursorInfo()) == 9850 and F.At("ActionButton9") ~= nil and marks() == "9 true, 10 false",
            "put back by a swap that leaves the other ability on the cursor, the flyout has its plus where it stands "
            .. "now: " .. marks())
        -- and that ability let go on the plus goes in, by the button
        local flyout, unit = F.At("ActionButton9")
        DropOn(unit.opener)
        flushAll()
        local ids = {}
        for i, e in ipairs(flyout.entries) do ids[i] = tostring(e.id) end
        check(GetCursorInfo() == nil and table.concat(ids, " ") == "9850 9801 9802 9803",
            "let go on that plus it is added to the flyout: " .. table.concat(ids, " "))
        W.cursor = nil
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_HIDEGRID")
        fight(false)
    end

    -- The addon asks the game's macro conditions nothing: none tells of the cursor in a fight, and one a client
    -- does not know is answered in chat at every asking.
    check((W.asked or 0) == 0, "the game's macro conditions are asked nothing: " .. tostring(W.asked or 0))
    local all = F.List()
    offBars(all)
    F.Apply()
    for _ = 1, 4 do flushAll() end
end

print("a flyout's button moved by hand walks no frames for it, and the bars' layer is read once for all flyouts")
do
    -- Moving flyout buttons walks no frames and reads layers once per pass.
    local F = NS.Flyouts
    W.placed = W.placed or {}
    W.cursor = nil
    fire("CURSOR_CHANGED")
    local all = F.List()
    offBars(all)
    W.placed[9], W.placed[10], W.placed[11], W.placed[12] = 9801, 9850, false, false
    for _, slot in ipairs({ 9, 10, 11, 12 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    F.Apply()
    for _ = 1, 4 do flushAll() end
    stack("ActionButton9", 9802)
    stack("ActionButton10", 9851)
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    for _ = 1, 4 do flushAll() end
    local first, second = F.At("ActionButton9"), F.At("ActionButton10")
    check(first ~= nil and second ~= nil and first ~= second, "two flyouts on the bars")
    -- a walk of the frames begins by asking for the first of them; the bars' layer is read by asking each bar
    -- button for what it holds
    local walks, asked = 0, 0
    local enumerate, children = EnumerateFrames, UIParent.GetChildren
    EnumerateFrames = function(prev)
        if prev == nil then walks = walks + 1 end
        return enumerate(prev)
    end
    UIParent.GetChildren = function(...)
        asked = asked + 1
        return children(...)
    end
    local inLayer, layer = 0, W.frames.ActionButton9:GetFrameStrata()
    for _, button in ipairs(NS.Bars.All(true)) do
        if button:GetFrameStrata() == layer then inLayer = inLayer + 1 end
    end
    -- the game shows the bars' grid for something carried: the flyouts' layer is read, at once and a moment on
    asked = 0
    fire("ACTIONBAR_SHOWGRID")
    flushAll()
    local atGrid = asked
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    check(inLayer > 0 and atGrid > 0 and atGrid <= inLayer * 2,
        ("with two flyouts, each of the layer's %d bar buttons is asked once for a reading of the layer, not once for "
        .. "each flyout: %d askings in the two readings as the grid shows"):format(inLayer, atGrid))
    asked = 0
    F.Apply()
    local atLay = asked
    for _ = 1, 4 do flushAll() end
    check(atLay > 0 and atLay <= inLayer, ("and once in a laying out of the two: %d askings"):format(atLay))
    -- lifted off its button by hand and set down on a free one
    walks = 0
    PickupAction(9)
    for _ = 1, 4 do flushAll() end
    local lifted, atLift = F.At("ActionButton9") == nil, walks
    walks = 0
    PlaceAction(11)
    for _ = 1, 4 do flushAll() end
    local atDrop = walks
    check(lifted and F.At("ActionButton11") == first and F.At("ActionButton10") == second,
        "lifted by hand and set down on a free button, the flyout is on that button, the other where it was")
    check(atLift == 0 and atDrop == 0,
        ("no frame is walked for it, at the lift or at the setting down: %d and %d walks"):format(atLift, atDrop))
    -- and set down on a button that holds another ability, which comes onto the cursor
    walks = 0
    PickupAction(11)
    for _ = 1, 4 do flushAll() end
    W.placed[12] = 9860
    fire("ACTIONBAR_SLOT_CHANGED", 12)
    for _ = 1, 4 do flushAll() end
    walks = 0
    PlaceAction(12)
    for _ = 1, 4 do flushAll() end
    check(F.At("ActionButton12") == first and walks == 0,
        ("set down on a button that holds another ability, it is on that button, with no frame walked: %d walks")
        :format(walks))
    ClearCursor()
    for _ = 1, 4 do flushAll() end
    EnumerateFrames, UIParent.GetChildren = enumerate, nil
    offBars(all)
    W.placed[9], W.placed[10], W.placed[11], W.placed[12] = false, false, false, false
    for _, slot in ipairs({ 9, 10, 11, 12 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    W.cursor = nil
    fire("CURSOR_CHANGED")
    fire("ACTIONBAR_HIDEGRID")
    F.Apply()
    for _ = 1, 4 do flushAll() end
end

print("a flyout off its button: a bar slot that changes walks no frames for it")
do
    -- A macro slot changing with the mouseover must not walk every frame.
    local F = NS.Flyouts
    W.placed = W.placed or {}
    W.cursor = nil
    fire("CURSOR_CHANGED")
    local all = F.List()
    offBars(all)
    W.placed[9], W.placed[10], W.placed[11] = 9801, 9850, false
    for _, slot in ipairs({ 9, 10, 11 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    F.Apply()
    for _ = 1, 4 do flushAll() end
    stack("ActionButton9", 9802)
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    for _ = 1, 4 do flushAll() end
    local flyout = F.At("ActionButton9")
    -- every walk of the frames begins by asking for the first of them
    local walks = 0
    local enumerate = EnumerateFrames
    EnumerateFrames = function(prev)
        if prev == nil then walks = walks + 1 end
        return enumerate(prev)
    end
    -- Its ability off its button: the flyout waits there; no other button takes it, nothing is walked.
    W.placed[9] = 9850
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    for _ = 1, 4 do flushAll() end
    local gone, first = F.At("ActionButton9") == nil and #F.List() == 1 and F.Lost(flyout), walks
    check(flyout ~= nil and gone and first == 0,
        ("a flyout whose ability leaves its button waits for it there, no frame walked: %d walk(s)"):format(first))
    -- another bar slot changes, again and again, as one does whose macro goes by the unit under the mouse
    walks = 0
    for _ = 1, 10 do
        fire("ACTIONBAR_SLOT_CHANGED", 10)
        flushAll()
    end
    check(walks == 0 and #F.List() == 1 and F.At("ActionButton9") == nil,
        ("ten changes of another bar slot while it is off its button: no frame is walked (%d walks)"):format(walks))
    -- the addon's own pass, once a second, walks none either
    for _ = 1, 5 do
        F.Follow()
        flushAll()
    end
    check(walks == 0, ("nor in the addon's own passes after: %d walks"):format(walks))
    -- the bars themselves said to have changed: it waits on its button still, and nothing is walked for it
    F.Moved()
    F.Follow()
    flushAll()
    check(walks == 0 and F.Lost(flyout), ("the bars said to have changed: it still waits, no walk (%d walks)"):format(walks))
    -- its ability set on another button with no hand: that button stays a plain one, the flyout waits on its own
    walks = 0
    W.placed[11] = 9801
    fire("ACTIONBAR_SLOT_CHANGED", 11)
    for _ = 1, 4 do flushAll() end
    check(F.At("ActionButton11") == nil and flyout.host == "ActionButton9" and F.Lost(flyout) and walks <= 1,
        ("its ability set on another button, that button is a plain one and the flyout waits on its own: host %s, "
        .. "%d walk"):format(tostring(flyout.host), walks))
    -- and its ability back on its own button: there again
    W.placed[9] = 9801
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    for _ = 1, 4 do flushAll() end
    check(F.At("ActionButton9") == flyout and not F.Lost(flyout), "its ability back on its own button, it is there again")
    EnumerateFrames = enumerate
    offBars(all)
    W.placed[9], W.placed[10], W.placed[11] = false, false, false
    for _, slot in ipairs({ 9, 10, 11 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    F.Apply()
    for _ = 1, 4 do flushAll() end
end

print("a click off an open flyout shuts it, with the setting on: out of a fight and in one, on a bar button or the world")
do
    -- Click-away: a left or right press off the flyout shuts it and still lands; run out of and in a fight.
    -- Nothing of the addon's lies over the world.
    local F = NS.Flyouts
    W.placed = W.placed or {}
    W.base["9"], W.base["0"], W.base["-"] = "ACTIONBUTTON9", "ACTIONBUTTON10", "ACTIONBUTTON11"
    local nine, ten, eleven = W.frames.ActionButton9, W.frames.ActionButton10, W.frames.ActionButton11
    -- the same start each time: a flyout of three on button 9, an ability alone on button 10, a flyout of two on
    -- button 11, none open, nothing carried
    local function start()
        W.combat = false
        W.cursor = nil
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_HIDEGRID")
        local all = F.List()
        offBars(all)
        W.placed[9], W.placed[10], W.placed[11] = 9801, 9850, 9860
        for _, slot in ipairs({ 9, 10, 11 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
        F.Apply()
        rebound()
        for _ = 1, 4 do flushAll() end
        for _, id in ipairs({ 9802, 9803 }) do stack("ActionButton9", id) end
        stack("ActionButton11", 9861)
        W.cursor = nil
        fire("ACTIONBAR_HIDEGRID")
        rebound()
        for _ = 1, 4 do flushAll() end
    end
    local function fight(on)
        if on then
            W.guard = true
            fire("PLAYER_REGEN_DISABLED")
            W.combat = true
            flushAll()
        else
            W.combat = false
            fire("PLAYER_REGEN_ENABLED")
            for _ = 1, 6 do flushAll() end
            W.guard = nil
        end
    end
    local function openOn()
        for _, unit in ipairs(F.Units()) do
            if unit.menu:IsShown() then return unit.host and unit.host:GetName() or "no button" end
        end
        return "none"
    end
    -- whether the left and the right mouse button are the addon's now: bound, as keys, to its own button
    local function taken() return F.AwayHeld("BUTTON1") and F.AwayHeld("BUTTON2") end
    -- the frames in view that take the mouse and are laid over the whole screen: under one the game reads nothing
    -- of the world under the mouse in a fight
    local function overWorld()
        local names = {}
        for _, f in ipairs(W.all) do
            if f.mouse and f.allOf == UIParent and f:IsVisible() then names[#names + 1] = tostring(f.name) end
        end
        return table.concat(names, " ")
    end
    -- the frames a press can be on, found after the start: the flyouts' own frames are laid out by then
    local on = {
        world = function() return nil end,
        ability = function() return ten end,
        own = function() return nine end,
        icon = function() return entry(select(2, F.At("ActionButton9")).index, 2) end,
        arrow = function() return select(2, F.At("ActionButton9")).opener end,
        other = function() return eleven end,
        otherArrow = function() return select(2, F.At("ActionButton11")).opener end,
    }
    -- The flyout on button 9 opened by a click on its button, then one press of the mouse: what is open after, what
    -- was cast, whether the world got the press whole or cut short, whether the press was the addon's own button's
    -- (a mouse button bound to it), and whether the flyout's icon keys are still bound.
    local function run(inFight, where, button, byKey)
        start()
        if inFight then fight(true) end
        local casts, world, cut, bound = #W.casts, #(W.world or {}), W.cut or 0, W.bound or 0
        mousePress(nine, "LeftButton")
        local opened = openOn()
        if byKey then
            -- a key that clicks the button, as some bars' keys do: the mouse is somewhere else
            click(on[where](), true, button); click(on[where](), false, button)
        else
            mousePress(on[where](), button)
        end
        local cast = {}
        for i = casts + 1, #W.casts do cast[#cast + 1] = W.casts[i] end
        local out = ("opened %s; after the press open %s, cast [%s], the world took %d, cut short %d, its own button took %d, icon keys %s")
            :format(opened, openOn(), table.concat(cast, " "), #(W.world or {}) - world, (W.cut or 0) - cut,
            (W.bound or 0) - bound, tostring(GetBindingAction("2", true):find("FallensFlyoutsEntry", 1, true) ~= nil))
        for _ = 1, 2 do flushAll() end
        if inFight then fight(false) end
        return out
    end
    local function both(where, button, byKey)
        local calm, fought = run(false, where, button, byKey), run(true, where, button, byKey)
        return calm, fought
    end
    local shut = "opened ActionButton9; after the press open none, cast [%s], the world took %d, cut short 0, its own button took %d, "
        .. "icon keys false"
    local kept = "opened ActionButton9; after the press open ActionButton9, cast [%s], the world took %d, cut short 0, "
        .. "its own button took %d, icon keys true"

    -- off, as shipped: nothing hears a press, and a flyout stays open through one
    check(not F.Away() and W.frames.FallensFlyoutsAway == nil, "off as shipped, and no frame over the screen is made")
    local calm, fought = both("world", "LeftButton")
    check(calm == kept:format("", 1, 0) and fought == calm,
        "with the setting off a click on the world leaves the flyout open, and the world gets it: " .. calm .. " | " .. fought)
    calm, fought = both("ability", "LeftButton")
    check(calm == kept:format("bar:ActionButton10", 0, 0) and fought == calm,
        "and a click on another bar button leaves it open too: " .. calm .. " | " .. fought)
    -- what a click on one of its icons does with the setting off: the same is asked with it on
    local pickCalm, pickFought = both("icon", "LeftButton")

    start()
    check(F.SetAway(true) and F.Away(), "the setting turned on")
    local frame = W.frames.FallensFlyoutsAway
    check(frame ~= nil and frame.otype == "Button" and frame.template == "SecureActionButtonTemplate"
        and frame.allOf == nil and frame.w == 1 and frame.h == 1 and not taken(),
        "on, the addon has one small button of the game's secure kind, laid over nothing, and the two mouse buttons are "
        .. "the game's while no flyout is open")
    check(frame.attrs.type1 == "target" and frame.attrs.unit == "mouseover" and frame.attrs.type2 == nil
        and frame.attrs.useOnKeyDown == true,
        "its own action for the left button targets the unit under the mouse, on the press; the right has none")

    -- Out of a fight the game's own press event shuts it, the world getting the press whole;
    -- in one the two mouse buttons click the addon's button, which shuts it and does the press's work.
    for _, button in ipairs({ "LeftButton", "RightButton" }) do
        calm, fought = both("world", button)
        check(calm == shut:format("", 1, 0),
            ("out of a fight a press of the %s on the world shuts the flyout, and the world gets it whole: %s"):format(
            button, calm))
        check(fought == shut:format("", 0, 1),
            ("in a fight that press is the addon's button's, and shuts the flyout: %s"):format(fought))
    end
    calm, fought = both("world", "MiddleButton")
    check(calm == kept:format("", 1, 0) and fought == calm,
        "another mouse button leaves it open, as the game's menus stay, and the world gets it: " .. calm .. " | " .. fought)

    -- Nothing of the addon's that takes the mouse lies over the world, so mouseover stays the game's.
    start()
    mousePress(nine, "LeftButton")
    local calmOver, calmTaken = overWorld(), taken()
    mousePress(nine, "LeftButton")
    fight(true)
    mousePress(nine, "LeftButton")
    local fightOver, fightOpen, fightTaken = overWorld(), openOn(), taken()
    check(calmOver == "" and fightOver == "" and fightOpen == "ActionButton9",
        ("with a flyout open no frame of the addon's that takes the mouse covers the world: out of a fight [%s], in "
        .. "one [%s], open %s"):format(calmOver, fightOver, fightOpen))
    check(not calmTaken and fightTaken,
        ("the two mouse buttons are the addon's only in a fight with a flyout open: out of one %s, in one %s"):format(
        tostring(calmTaken), tostring(fightTaken)))

    -- In a fight the left press that shuts the flyout also targets the unit under it.
    W.mouseover, W.target = "foe", nil
    local targeted = W.targeted or 0
    mousePress(nil, "LeftButton")
    check(openOn() == "none" and W.target == "foe" and (W.targeted or 0) - targeted == 1 and not taken(),
        ("in a fight a left click on an enemy shuts the open flyout and targets the enemy on that click, and the "
        .. "mouse buttons are the game's after: open %s, target %s, still the addon's %s"):format(openOn(),
        tostring(W.target), tostring(taken())))
    -- the next click is the world's own
    local world = #(W.world or {})
    mousePress(nil, "LeftButton")
    check(#W.world - world == 1, "and the next click on the world is the world's own, whole")
    W.mouseover, W.target = nil, nil
    -- Mouse buttons bound with no flyout open: one press gives them back.
    SetOverrideBindingClick(frame, true, "BUTTON1", "FallensFlyoutsAway", "LeftButton")
    SetOverrideBindingClick(frame, true, "BUTTON2", "FallensFlyoutsAway", "RightButton")
    local stuck = taken()
    mousePress(nil, "RightButton")
    local freed = not taken()
    world = #W.world
    mousePress(nil, "RightButton"); mousePress(nil, "LeftButton")
    check(stuck and freed and #W.world - world == 2,
        ("were the two mouse buttons ever the addon's with no flyout open, one press gives them back: the addon's %s, "
        .. "the game's after one press %s, the world took the next %d of 2"):format(tostring(stuck), tostring(freed),
        #W.world - world))
    fight(false)

    -- A right press held turns the camera by the game's own call until let go.
    start()
    fight(true)
    mousePress(nine, "LeftButton")
    W.steer, W.mouseDown = nil, true
    mousePress(nil, "RightButton")
    local turns = W.steer
    flush()
    local held = W.steer
    W.mouseDown = nil
    fire("GLOBAL_MOUSE_UP", "RightButton")
    check(openOn() == "none" and turns == true and held == true and W.steer == false,
        ("in a fight a right press held on the world shuts the flyout and turns the camera on that press, until the "
        .. "button is let go: open %s, turning %s, still turning while held %s, after the release %s"):format(openOn(),
        tostring(turns), tostring(held), tostring(W.steer)))
    -- let go with no word of it from the game, the turning ends all the same
    mousePress(nine, "LeftButton")
    W.steer, W.mouseDown = nil, true
    mousePress(nil, "RightButton")
    W.mouseDown = nil
    flush()
    check(W.steer == false, "and it ends when the button is found up, with no word of the release")
    -- with the mouse on the open flyout's own button the camera is not turned: that press is the button's
    mousePress(nine, "LeftButton")
    W.steer = nil
    mousePress(nine, "RightButton")
    check(W.steer == nil, "a right press on a bar button turns no camera")
    if openOn() ~= "none" then mousePress(nine, "LeftButton") end
    fight(false)

    calm, fought = both("ability", "LeftButton")
    check(calm == shut:format("bar:ActionButton10", 0, 0) and fought == calm,
        "a click on another bar button shuts it, and that button's ability is cast once: " .. calm .. " | " .. fought)
    calm, fought = both("ability", "LeftButton", true)
    check(calm == kept:format("bar:ActionButton10", 0, 0) and fought == calm,
        "a key that clicks another bar button, the mouse elsewhere, casts and leaves it open: " .. calm .. " | " .. fought)
    calm, fought = both("icon", "LeftButton")
    check(calm == pickCalm and fought == pickFought and calm:find("cast [spell:9802]", 1, true) ~= nil and fought == calm,
        "a click on one of its icons picks it, as with the setting off: " .. calm .. " | " .. fought)
    calm, fought = both("own", "LeftButton")
    check(calm == shut:format("", 0, 0) and fought == calm,
        "a click on its own bar button shuts it, and it does not open again: " .. calm .. " | " .. fought)
    calm, fought = both("arrow", "LeftButton")
    check(calm == shut:format("", 0, 0) and fought == calm,
        "a click on its own arrow shuts it, and it does not open again: " .. calm .. " | " .. fought)
    local swapped = "opened ActionButton9; after the press open ActionButton11, cast [], the world took 0, cut short 0, "
        .. "its own button took 0, icon keys true"
    calm, fought = both("other", "LeftButton")
    check(calm == swapped and fought == calm,
        "a click on another flyout's button shuts it and opens that one: " .. calm .. " | " .. fought)
    calm, fought = both("otherArrow", "LeftButton")
    check(calm == swapped and fought == calm,
        "and so does a click on another flyout's arrow: " .. calm .. " | " .. fought)

    -- The mouse buttons are the addon's only in a fight and only while a flyout is open.
    start()
    mousePress(nine, "LeftButton")
    local calmUp = taken()
    fight(true)
    local begun = taken()
    mousePress(nine, "LeftButton")
    local shutUp = taken()
    mousePress(nine, "LeftButton")
    local again = taken()
    -- another flyout opened in its place: still the addon's, for that one
    mousePress(eleven, "LeftButton")
    local swappedTo, swappedUp = openOn(), taken()
    fight(false)
    local over = taken()
    world = #(W.world or {})
    mousePress(nil, "LeftButton")
    check(not calmUp and begun and not shutUp and again and swappedTo == "ActionButton11" and swappedUp and not over
        and openOn() == "none" and #W.world - world == 1,
        ("the two mouse buttons are the game's out of a fight, the addon's for a flyout open as a fight begins, the "
        .. "game's when it shuts, the addon's when one opens or another takes its place, and the game's when the fight "
        .. "is over, a flyout open or not: calm %s, fight begun %s, shut %s, open again %s, another (%s) %s, fight over %s")
        :format(tostring(calmUp), tostring(begun), tostring(shutUp), tostring(again), swappedTo, tostring(swappedUp),
        tostring(over)))

    -- A mouse button held on the world as a flyout opens: bind only once the mouse is seen free
    -- (four frames round it hear its first movement, and none while a button is held).
    local function ring()
        local up, clicks = 0, 0
        for i = 1, 4 do
            local side = W.frames["FallensFlyoutsAwaySense" .. i]
            if side and side:IsVisible() then up = up + 1 end
            if side and side.clicksOff ~= true then clicks = clicks + 1 end
        end
        return up, clicks
    end
    local function ours() return tostring(F.AwayHeld("BUTTON1")) .. " " .. tostring(F.AwayHeld("BUTTON2")) end
    -- A flyout opened by its key, the mouse elsewhere and free: the frames are set round it, and its first movement
    -- gives the two mouse buttons to the addon; a click on the world then shuts the flyout, and does its own work
    start()
    local side1 = W.frames.FallensFlyoutsAwaySense1
    check(side1 ~= nil and side1.template == "SecureHandlerEnterLeaveTemplate" and side1:GetFrameStrata() == "BACKGROUND"
        and side1:GetFrameLevel() == 0 and side1.mouse == true and select(2, ring()) == 0 and ring() == 0,
        "the addon has four frames of the game's kind that is told when the mouse moves onto it; they take no click, "
        .. "lie under every other frame, and are out of view")
    tap("9")
    local calmRing = ring()
    tap("9")
    fight(true)
    tap("9")
    local up, before = ring(), ours()
    local placed = side1.points and side1.points[1] and side1.points[1][2] == "$cursor" and side1.allOf == nil
    check(calmRing == 0 and up == 4 and placed and before == "false false" and openOn() == "ActionButton9",
        ("a flyout opened by its key in a fight, the mouse elsewhere: out of a fight no frame is set; in one the four "
        .. "are set round the mouse, and neither mouse button is the addon's yet (%d up, the addon's: %s)"):format(up, before))
    local told = moveMouse()
    check(told and ring() == 0 and ours() == "true true",
        ("the mouse moved: the frames are put away and the two mouse buttons are the addon's (%d up, the addon's: %s)")
        :format(ring(), ours()))
    W.mouseover, W.target = "foe", nil
    mousePress(nil, "LeftButton")
    check(openOn() == "none" and W.target == "foe" and ours() == "false false",
        "a left click on an enemy then shuts the flyout and targets the enemy on that click: open " .. openOn())
    W.mouseover, W.target = nil, nil
    tap("9")
    moveMouse()
    W.steer, W.mouseDown = nil, true
    mousePress(nil, "RightButton")
    local turned = W.steer
    W.mouseDown = nil
    fire("GLOBAL_MOUSE_UP", "RightButton")
    check(openOn() == "none" and turned == true and W.steer == false,
        "and a right press held shuts it and turns the camera until it is let go")
    -- Mouse unmoved since opening: no binding; a small button at the mouse takes that press.
    do
        local spot = W.frames.FallensFlyoutsAwaySpot
        check(spot ~= nil and spot.template == "SecureActionButtonTemplate" and spot:GetFrameStrata() == "BACKGROUND"
            and spot:GetFrameLevel() == 0 and spot.mouse ~= false and not spot:IsVisible() and (spot.w or 0) <= 4,
            "the addon has a small button of the game's kind for a click, under every other frame and out of view")
        local function rests()
            return spot ~= nil and spot:IsVisible() and spot.points and spot.points[1] and spot.points[1][2] == "$cursor"
        end
        tap("9")
        local set, opened, bound, worldBefore = rests(), openOn(), ours(), #W.world
        mousePress(spot, "LeftButton")
        check(set and opened == "ActionButton9" and openOn() == "none" and spot ~= nil and not spot:IsVisible()
            and bound == "false false" and ours() == "false false" and #W.world == worldBefore and ring() == 0,
            "a flyout opened by its key in a fight, the mouse not moved since: the button is set where the mouse rests, "
            .. "and a left click there shuts the flyout, with no mouse button bound for it: open " .. openOn())
        tap("9")
        W.steer, W.mouseDown = nil, true
        local again = rests() and openOn()
        mousePress(spot, "RightButton")
        local turned = W.steer
        W.mouseDown = nil
        fire("GLOBAL_MOUSE_UP", "RightButton")
        check(again == "ActionButton9" and openOn() == "none" and turned == true and W.steer == false
            and spot ~= nil and not spot:IsVisible(),
            "a right press held there shuts it and turns the camera until it is let go, as a bound press does")
        -- the mouse moved off it: the frames round it are told, it is put away with them, and the two are bound
        tap("9")
        local before = rests()
        local told = moveMouse()
        check(before and told and spot ~= nil and not spot:IsVisible() and ring() == 0 and ours() == "true true",
            "the mouse moved first: the button is put away with the frames, and the two mouse buttons are the addon's")
        tap("9")
        -- A unit under the mouse at open: no button there (it would hide the unit); bind at once instead.
        -- A held mouse button means no unit counts as under the mouse, so a unit there says the mouse is free.
        W.mouseover, W.target = "foe", nil
        tap("9")
        local bare, atOnce = spot ~= nil and not spot:IsVisible() and ring() == 0, ours()
        worldBefore = #W.world
        mousePress(nil, "LeftButton")
        check(bare and atOnce == "true true" and openOn() == "none" and W.target == "foe" and #W.world == worldBefore
            and ours() == "false false",
            ("with a unit under the mouse as it opens the two mouse buttons are the addon's at once (%s), no frame set: "
            .. "a click on that unit, the mouse not moved, shuts the flyout and targets the unit: open %s"):format(atOnce,
            openOn()))
        W.mouseover, W.target = nil, nil
        -- a mouse button held on that unit as the flyout opens: the game counts no unit as under the mouse then,
        -- nothing is bound, and the release is the game's own
        local stolenBefore = W.stolen or 0
        W.mouseover = "foe"
        holdMouse("LeftButton")
        tap("9")
        local heldOurs, heldRing = ours(), ring()
        letGoMouse("LeftButton")
        check(heldOurs == "false false" and heldRing == 4 and (W.stolen or 0) == stolenBefore and W.drag ~= true
            and openOn() == "ActionButton9",
            "the left button held on a unit as the flyout opens: neither mouse button is the addon's (" .. heldOurs
            .. "), and its release is the game's own")
        W.mouseover, W.drag = nil, nil
        -- shut by its key: the frames are put away
        tap("9")
        check(openOn() == "none" and ring() == 0, "the flyout shut by its key: the frames round the mouse are put away")
    end

    -- The right button held, steering, as a flyout opens by its key: the frames are told nothing while it is held,
    -- however the mouse moves, and its release is the game's own. Let go and moved, the two are the addon's.
    W.steer, W.drag = nil, nil
    local stolen = W.stolen or 0
    holdMouse("RightButton")
    tap("9")
    local whileHeld = moveMouse()
    local heldOurs, heldRing, steering = ours(), ring(), W.steer
    letGoMouse("RightButton")
    local loose, afterOurs = W.steer, ours()
    local moved = moveMouse()
    check(steering == true and whileHeld == false and heldOurs == "false false" and heldRing == 4 and loose == false
        and afterOurs == "false false" and (W.stolen or 0) == stolen and moved and ours() == "true true"
        and openOn() == "ActionButton9",
        ("in a fight, the right button held on the world as a flyout opens by its key: nothing is the addon's while it "
        .. "is held (%s, told %s), the game ends the turning itself (turning after %s, releases that came to the "
        .. "addon's button %d), and once the mouse moves the two are the addon's (%s)"):format(heldOurs,
        tostring(whileHeld), tostring(loose), (W.stolen or 0) - stolen, ours()))
    mousePress(nil, "RightButton")
    check(openOn() == "none", "a click on the world then shuts it")
    -- the left button the same
    holdMouse("LeftButton")
    tap("9")
    whileHeld = moveMouse()
    heldOurs = ours()
    letGoMouse("LeftButton")
    local dragged = W.drag
    moved = moveMouse()
    check(whileHeld == false and heldOurs == "false false" and dragged == false and (W.stolen or 0) == stolen and moved
        and ours() == "true true",
        ("the left button held as a flyout opens by its key: the game ends its hold itself (held after %s), and once "
        .. "the mouse moves the two are the addon's (%s)"):format(tostring(dragged), ours()))
    mousePress(nil, "LeftButton")
    check(openOn() == "none", "and a click on the world shuts it")
    -- opened by its key with the mouse resting on its button: the mouse is free, and the two are taken at once
    W.under = nine
    tap("9")
    W.under = nil
    local resting, restRing = ours(), ring()
    mousePress(nil, "LeftButton")
    check(resting == "true true" and restRing == 0 and openOn() == "none",
        "opened by its key with the mouse resting on its button: the two are the addon's at once, no frame is set, and "
        .. "a left click on the world shuts it")
    -- a fight over with the frames set: they are put away
    tap("9")
    local fightRing = ring()
    fight(false)
    check(fightRing == 4 and ring() == 0 and ours() == "false false",
        "the fight over with the frames set round the mouse: they are put away, a flyout open or not")
    -- A fight beginning with a flyout open: with both mouse buttons up the two are the addon's at once; with one
    -- held the frames are set round the mouse, and nothing is the addon's until it is let go and the mouse moves
    start()
    tap("9")
    fight(true)
    check(ours() == "true true" and ring() == 0 and openOn() == "ActionButton9",
        "a fight begun with a flyout open and both mouse buttons up: the two are the addon's at once: " .. ours())
    mousePress(nil, "RightButton")
    fight(false)
    for _, button in ipairs({ "LeftButton", "RightButton" }) do
        start()
        holdMouse(button)
        tap("9")
        fight(true)
        local began, beganRing = ours(), ring()
        -- the button where the mouse rests is set with the frames: its release is still the game's
        local rest = W.frames.FallensFlyoutsAwaySpot
        local rested = rest ~= nil and rest:IsVisible()
        local quiet = moveMouse() == false
        letGoMouse(button)
        local let = W.steer ~= true and W.drag ~= true
        moveMouse()
        check(openOn() == "ActionButton9" and began == "false false" and beganRing == 4 and rested and quiet and let
            and ours() == "true true" and ring() == 0 and not rest:IsVisible(),
            ("a fight begun with a flyout open and the %s held: nothing is the addon's (%s), the frames are set and "
            .. "the button where the mouse rests; let go, the game ends the hold itself, and once the mouse moves the "
            .. "two are the addon's (%s)"):format(button, began, ours()))
        mousePress(nil, "LeftButton")
        fight(false)
    end
    -- Were a release ever to come to the addon's button all the same, that button's key is given back at once
    start()
    fight(true)
    tap("9")
    SetOverrideBindingClick(frame, true, "BUTTON1", "FallensFlyoutsAway", "LeftButton")
    SetOverrideBindingClick(frame, true, "BUTTON2", "FallensFlyoutsAway", "RightButton")
    click(frame, false, "LeftButton")
    local leftBack = not F.AwayHeld("BUTTON1") and F.AwayHeld("BUTTON2")
    click(frame, false, "RightButton")
    check(leftBack and not F.AwayHeld("BUTTON2") and openOn() == "ActionButton9",
        "a release that reached the addon's button shuts nothing and gives that mouse button's key back at once")
    tap("9")
    fight(false)
    -- with the setting off, and in the game's Quick Keybind Mode, no frame is set round the mouse
    start()
    F.SetAway(false)
    fight(true)
    tap("9")
    local offRing = ring()
    tap("9")
    fight(false)
    F.SetAway(true)
    check(offRing == 0, "with the setting off no frame is set round the mouse in a fight")

    -- opened by its key, it is shut by a click elsewhere as well
    start()
    tap("9")
    local byKey = openOn()
    mousePress(nil, "LeftButton")
    check(byKey == "ActionButton9" and openOn() == "none",
        "a flyout opened by its key is shut by a click on the world: opened " .. byKey .. ", open after " .. openOn())
    -- a press on another window is told of like any other: it shuts the flyout, and the window gets its click
    start()
    mousePress(nine, "LeftButton")
    local window = CreateFrame("Button", "TestAwayWindow", UIParent)
    local clicked = 0
    window:RegisterForClicks("AnyUp")
    window:SetScript("OnClick", function() clicked = clicked + 1 end)
    mousePress(window, "LeftButton")
    check(openOn() == "none" and clicked == 1,
        ("out of a fight a click on another window shuts the flyout, and the window gets its click: open %s, %d click")
        :format(openOn(), clicked))
    window:Hide()

    -- In the game's Quick Keybind Mode a flyout is opened by the mouse on its button, for its icons' keys: a press
    -- elsewhere leaves it, and the two mouse buttons are the game's.
    start()
    for _ = 1, 2 do flushAll() end
    F.Binding(true)
    F.Show(select(2, F.At("ActionButton9")).index)
    local quick = taken()
    mousePress(nil, "LeftButton")
    mousePress(ten, "LeftButton")
    check(not quick and openOn() == "ActionButton9",
        "in Quick Keybind Mode a click on the world or a bar button leaves the flyout open: "
        .. "mouse buttons the addon's " .. tostring(quick) .. ", open " .. openOn())
    F.Binding(false)

    -- the box on the addon's page: first under the heading for what shuts a flyout, and ticking it is the setting
    NS.ProfileUI.Build()
    NS.Arrange.Refresh()
    local w = NS.ProfileUI.panel.arrange
    check(w.away ~= nil and w.away.point[2] == w.closing and w.away.point[4] == 0 and w.away:GetChecked(),
        "its box stands first under the heading for what shuts a flyout, ticked while it is on")
    w.away.checked = false
    w.away.scripts.OnClick(w.away)
    check(not F.Away() and not w.away:GetChecked() and not taken() and root().attrs.away == nil,
        "unticked, the setting is off and the two mouse buttons are the game's")
    calm, fought = both("world", "LeftButton")
    check(calm == kept:format("", 1, 0) and fought == calm,
        "off again, a click on the world leaves the flyout open: " .. calm .. " | " .. fought)

    W.cursor = nil
    local all = F.List()
    offBars(all)
    W.placed[9], W.placed[10], W.placed[11] = false, false, false
    for _, slot in ipairs({ 9, 10, 11 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    F.Apply()
    for _ = 1, 4 do flushAll() end
end

print("the key of another bar button shuts an open flyout, with the setting on, and that button is used")
do
    -- Another bar key shuts the open flyout through an addon button that uses that bar button's slot.
    -- Each case runs out of a fight and in one, and both ends must match.
    local F = NS.Flyouts
    W.placed = W.placed or {}
    W.base["9"], W.base["0"], W.base["-"] = "ACTIONBUTTON9", "ACTIONBUTTON10", "ACTIONBUTTON11"
    local ten = W.frames.ActionButton10
    local T = {}
    -- the same start each time: a flyout of three on button 9, an ability alone on button 10, a flyout of two on
    -- button 11, none open, nothing carried
    function T.start()
        W.combat = false
        W.cursor = nil
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_HIDEGRID")
        local all = F.List()
        offBars(all)
        W.placed[9], W.placed[10], W.placed[11] = 9801, 9850, 9860
        for _, slot in ipairs({ 9, 10, 11 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
        F.Apply()
        rebound()
        for _ = 1, 4 do flushAll() end
        for _, id in ipairs({ 9802, 9803 }) do stack("ActionButton9", id) end
        stack("ActionButton11", 9861)
        W.cursor = nil
        fire("ACTIONBAR_HIDEGRID")
        rebound()
        for _ = 1, 4 do flushAll() end
    end
    function T.fight(on)
        if on then
            W.guard = true
            fire("PLAYER_REGEN_DISABLED")
            W.combat = true
            flushAll()
        else
            W.combat = false
            fire("PLAYER_REGEN_ENABLED")
            for _ = 1, 6 do flushAll() end
            W.guard = nil
        end
    end
    function T.openOn()
        for _, unit in ipairs(F.Units()) do
            if unit.menu:IsShown() then return unit.host and unit.host:GetName() or "no button" end
        end
        return "none"
    end
    function T.does(key) return GetBindingAction(key, true) end
    function T.since(n)
        local cast = {}
        for i = n + 1, #W.casts do cast[#cast + 1] = W.casts[i] end
        return table.concat(cast, " ")
    end
    -- The flyout on button 9 opened by its key, then one key pressed and let go: what is open, what was used and
    -- how button 10 looks, with the key down and with it up again; and whose the key is at each.
    function T.run(inFight, key)
        T.start()
        if inFight then T.fight(true) end
        tap("9")
        local casts, opened, was = #W.casts, T.openOn(), F.OtherHeld(key)
        press(key)
        local down = ("open %s, used [%s], button 10 %s, the key the addon's %s"):format(T.openOn(), T.since(casts),
            ten:GetButtonState(), tostring(F.OtherHeld(key)))
        release(key)
        local up = ("open %s, used [%s], button 10 %s, the key does %s, the key 2 an icon's %s"):format(T.openOn(),
            T.since(casts), ten:GetButtonState(), T.does(key),
            tostring(T.does("2"):find("FallensFlyoutsEntry", 1, true) ~= nil))
        local out = ("opened %s, the key the addon's %s; down: %s; up: %s"):format(opened, tostring(was), down, up)
        if T.openOn() ~= "none" then tap("9") end
        for _ = 1, 2 do flushAll() end
        if inFight then T.fight(false) end
        return out
    end
    local kept = "opened ActionButton9, the key the addon's false; down: open ActionButton9, used [bar:ACTIONBUTTON10], "
        .. "button 10 PUSHED, the key the addon's false; up: open ActionButton9, used [bar:ACTIONBUTTON10], button 10 "
        .. "NORMAL, the key does ACTIONBUTTON10, the key 2 an icon's true"
    local shut = "opened ActionButton9, the key the addon's true; down: open none, used [action:10], button 10 PUSHED, "
        .. "the key the addon's true; up: open none, used [action:10], button 10 NORMAL, the key does ACTIONBUTTON10, "
        .. "the key 2 an icon's false"

    -- off, as shipped: the key is the game's own, and the flyout stays open through it
    T.start()
    check(not F.Other() and W.frames.FallensFlyoutsOther == nil and root().attrs.other == nil,
        "off as shipped: no button is made for it, and the secure code is not told to take any key")
    local calm, fought = T.run(false, "0"), T.run(true, "0")
    check(calm == kept and fought == calm,
        "with the setting off the key of another bar button leaves the flyout open, and is the game's own: " .. calm
        .. " | " .. fought)

    T.start()
    check(F.SetOther(true) and F.Other() and root().attrs.other == true, "the setting turned on")
    local frame = W.frames.FallensFlyoutsOther
    check(frame ~= nil and frame.otype == "Button" and frame.template == "SecureActionButtonTemplate"
        and frame.allOf == nil and frame.w == 1 and frame.h == 1,
        "on, the addon has one small button of the game's secure kind, laid over nothing")
    check(frame.attrs.type == "action" and frame.attrs.typerelease == "actionrelease" and frame.attrs.useOnKeyDown == nil
        and frame.attrs.checkselfcast == true and frame.attrs.checkfocuscast == true
        and frame.attrs.checkmouseovercast == true,
        "its action is the game's own for a bar slot, with a bar button's release and a bar button's ways to pick a "
        .. "unit; whether it acts on the press or the release is left to the game's setting")
    check((root().attrs.akeys or 0) > 0 and T.does("0") == "ACTIONBUTTON10" and T.does("E") == "ACTIONBUTTON1",
        "the secure code is told the bar buttons' keys, and with no flyout open every one is the game's own: "
        .. tostring(root().attrs.akeys) .. " keys")

    -- the ask itself: the flyout shuts, and the key's button is used, once, as by its own key
    calm, fought = T.run(false, "0"), T.run(true, "0")
    check(calm == shut, "out of a fight the key of another bar button shuts the flyout and uses that button once; the "
        .. "button looks pressed while the key is down; let go, the key is the game's again: " .. calm)
    check(fought == calm, "in a fight the same: " .. fought)
    T.start()
    T.fight(true)
    tap("9")
    press("0")
    check(W.casts[#W.casts] == "action:10" and W.castButtons[#W.casts] == "LeftButton",
        "what the button holds is used under the name the game's own key press has, the left button's: "
        .. tostring(W.castButtons[#W.casts]))
    release("0")
    local casts = #W.casts
    tap("0")
    check(#W.casts == casts + 1 and W.casts[#W.casts] == "bar:ACTIONBUTTON10",
        "the next press of that key is the game's own: " .. T.since(casts))
    T.fight(false)

    -- whose each key is while a flyout is open
    T.start()
    tap("9")
    check(F.OtherHeld("0") and F.OtherHeld("E") and F.OtherHeld("CTRL-6"),
        "with a flyout open the keys of the other bar buttons are the addon's button's, one with a modifier too")
    check(not F.OtherHeld("1") and not F.OtherHeld("2") and not F.OtherHeld("3")
        and T.does("2"):find("FallensFlyoutsEntry", 1, true) ~= nil,
        "the open flyout's own icon keys stay its icons', though they are bar buttons' keys as well")
    check(not F.OtherHeld("9") and not F.OtherHeld("-") and not F.OtherHeld("ESCAPE") and opener("-") ~= nil,
        "its own key, another flyout's key and the key that shuts it stay what they are")
    check(T.does("SPACE") == "JUMP", "a key that does anything else is never the addon's: " .. T.does("SPACE"))
    tap("9")
    check(not F.OtherHeld("0") and not F.OtherHeld("E") and T.does("0") == "ACTIONBUTTON10",
        "shut by its own key, every key is given back")

    -- with the game's "cast on key down" off the button is used on the release, once
    T.start()
    T.fight(true)
    W.keyUp = true
    tap("9")
    casts = #W.casts
    press("0")
    local atPress, openAtPress = T.since(casts), T.openOn()
    release("0")
    check(openAtPress == "none" and atPress == "" and T.since(casts) == "action:10",
        ("with the game set to act on a key's release the flyout shuts on the press and the button is used on the "
        .. "release, once: at the press open %s, used [%s]; after the release used [%s]"):format(openAtPress, atPress,
        T.since(casts)))
    W.keyUp = nil
    T.fight(false)

    -- A key held down already as a flyout opens: its release shuts nothing, the ability held by it is let go of,
    -- by the addon's button where the release comes to it and by the game where it does not, and the bar button's
    -- pressed look is taken off.
    T.start()
    T.fight(true)
    W.holdCast = true
    press("0")
    local pressed = ten:GetButtonState()
    tap("9")
    casts = #W.casts
    local let = #(W.releases or {})
    release("0")
    local by = MODEL == "captured" and "bar:ACTIONBUTTON10" or "action:10"
    check(pressed == "PUSHED" and T.openOn() == "ActionButton9" and #W.casts == casts and #W.releases == let + 1
        and W.releases[#W.releases] == by and ten:GetButtonState() == "NORMAL",
        ("a key held as the flyout opened, let go: the flyout stays open, nothing is used, the ability it held is let "
        .. "go of once (%s) and its button no longer looks pressed: open %s, button 10 %s"):format(
        tostring(W.releases[#W.releases]), T.openOn(), ten:GetButtonState()))
    tap("9")
    W.holdCast = nil
    T.fight(false)

    -- bars whose keys click their own buttons: the click itself is told, and shuts the flyout; a click of the
    -- mouse on a bar button is no key, and shuts nothing by this setting
    T.start()
    T.fight(true)
    tap("9")
    casts = #W.casts
    click(ten, true, "Keybind"); click(ten, false, "Keybind")
    check(T.openOn() == "none" and T.since(casts) == "bar:ActionButton10",
        "a key that clicks its bar button, as some bars' keys do, shuts the flyout, and the button does what it does: "
        .. "open " .. T.openOn() .. ", used [" .. T.since(casts) .. "]")
    tap("9")
    mousePress(ten, "LeftButton")
    check(T.openOn() == "ActionButton9", "a click of the mouse on that button leaves the flyout open, with only this "
        .. "setting on: open " .. T.openOn())
    tap("9")
    T.fight(false)

    -- a button that holds a flyout of the game's own: its key is left to the game, which opens that one at its button
    T.start()
    W.placed[10] = { "flyout", 11 }
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    for _ = 1, 2 do flushAll() end
    tap("9")
    check(F.OtherHeld("E") and not F.OtherHeld("0") and T.does("0") == "ACTIONBUTTON10",
        "the key of a button that holds a flyout of the game's own stays the game's: " .. T.does("0"))
    tap("9")
    W.placed[10] = 9850
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    for _ = 1, 2 do flushAll() end

    -- a key given to something else in the game's key menu is no bar button's key from then on, at once
    T.start()
    W.base["0"] = "JUMP"
    rebound()
    tap("9")
    check(not F.OtherHeld("0") and T.does("0") == "JUMP" and F.OtherHeld("E"),
        "a key that no longer presses a bar button is not taken: it does " .. T.does("0"))
    tap("9")
    W.base["0"] = "ACTIONBUTTON10"
    rebound()
    tap("9")
    check(F.OtherHeld("0"), "set back on its bar button, it is taken again while a flyout is open")
    tap("9")

    -- in the game's Quick Keybind Mode a flyout is open to have keys set: no bar button's key is taken
    T.start()
    F.Binding(true)
    F.Show(select(2, F.At("ActionButton9")).index)
    check(T.openOn() == "ActionButton9" and not F.OtherHeld("0") and not F.OtherHeld("E"),
        "in Quick Keybind Mode no bar button's key is the addon's while a flyout is open")
    F.Shut()
    F.Binding(false)

    -- in a pet battle the bars' keys are the battle's
    T.start()
    tap("9")
    fire("PET_BATTLE_OPENING_START")
    local shutByBattle = T.openOn()
    tap("9")
    check(shutByBattle == "none" and T.openOn() == "ActionButton9" and not F.OtherHeld("0"),
        "a pet battle begun shuts the open flyout, and in one no bar button's key is taken: open after it began "
        .. shutByBattle)
    tap("9")
    fire("PET_BATTLE_CLOSE")
    tap("9")
    check(F.OtherHeld("0"), "the battle over, the keys are taken again while a flyout is open")
    tap("9")

    -- our key layers addon: a key it holds a layer with is never taken, nor one its layer has just now, nor one
    -- held down for a layer
    local theirs = CreateFrame("Frame", "TestOtherLayersRoot", UIParent, "SecureHandlerBaseTemplate")
    FallensFlyouts_Layers({ Held = function() return false end, HoldKeys = function() return { "E" } end,
        Root = function() return theirs end })
    theirs.attrs.layer, theirs.attrs.lkey1_0, theirs.attrs["hdown_CTRL-6"] = 1, true, true
    T.start()
    tap("9")
    check(not F.OtherHeld("E") and not F.OtherHeld("0") and not F.OtherHeld("CTRL-6") and F.OtherHeld("Q"),
        "a key our key layers addon holds a layer with, one its layer has and one held down for a layer are left to it")
    tap("9")
    theirs.attrs.layer, theirs.attrs.lkey1_0, theirs.attrs["hdown_CTRL-6"] = nil, nil, nil
    FallensFlyouts_Layers({ Held = function() return false end, HoldKeys = function() return {} end,
        Root = function() return theirs end })

    -- the box on the addon's page: beside the box for a click elsewhere, under the heading for what shuts a flyout
    T.start()
    NS.ProfileUI.Build()
    NS.KeysUI.Build()
    NS.Arrange.Refresh()
    local w = NS.ProfileUI.panel.arrange
    check(w.other ~= nil and w.other.point[2] == w.closing and w.other.point[4] == w.hide.point[4]
        and w.other.point[5] == w.away.point[5] and w.other:GetChecked(),
        "its box stands beside the box for a click elsewhere, under the same heading, ticked while it is on")
    w.other.checked = false
    w.other.scripts.OnClick(w.other)
    check(not F.Other() and not w.other:GetChecked() and root().attrs.other == nil,
        "unticked, the setting is off and the secure code is told so")
    calm, fought = T.run(false, "0"), T.run(true, "0")
    check(calm == kept and fought == calm, "off again, the key of another bar button leaves the flyout open: " .. calm)

    W.cursor = nil
    local all = F.List()
    offBars(all)
    W.placed[9], W.placed[10], W.placed[11] = false, false, false
    for _, slot in ipairs({ 9, 10, 11 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    F.Apply()
    for _ = 1, 4 do flushAll() end

    -- A box for a setting only the secure code needs lays nothing out and redraws nothing of the page.
    T.start()
    NS.ProfileUI.Build()
    NS.KeysUI.Build()
    NS.Arrange.Refresh()
    w = NS.ProfileUI.panel.arrange
    local laid, drawn, redraw = 0, 0, NS.Arrange.KeysRefresh
    F.Watch(function(what)
        if what == "laid" then laid = laid + 1 end
    end)
    NS.Arrange.KeysRefresh = function(...)
        drawn = drawn + 1
        return redraw(...)
    end
    local took = {}
    for _, name in ipairs({ "away", "other", "twice", "hints" }) do
        local now = not w[name]:GetChecked()
        for _ = 1, 2 do
            w[name].checked = now
            w[name].scripts.OnClick(w[name])
            -- the box for a flyout's key pressed again asks first, when ticked on
            if name == "twice" and now then acceptPopup() end
            took[#took + 1] = ("%s %s: box %s, setting %s, the secure code told %s"):format(name, tostring(now),
                tostring(w[name]:GetChecked()), tostring(({ away = F.Away(), other = F.Other(), twice = F.Twice(),
                hints = NS.Profiles.Hints() })[name]), tostring(toldAll(name)))
            now = not now
        end
    end
    NS.Arrange.KeysRefresh = redraw
    check(laid == 0 and drawn == 0,
        ("eight ticks of the boxes for a click elsewhere, another ability's key, a flyout's key pressed again and "
        .. "the hints lay nothing out and draw no page anew: %d layouts, the page's keys drawn %d times"):format(laid,
        drawn))
    check(table.concat(took, "; ") == "away true: box true, setting true, the secure code told true; "
        .. "away false: box false, setting false, the secure code told nil; "
        .. "other true: box true, setting true, the secure code told true; "
        .. "other false: box false, setting false, the secure code told nil; "
        .. "twice true: box true, setting true, the secure code told true; "
        .. "twice false: box false, setting false, the secure code told nil; "
        .. "hints false: box false, setting false, the secure code told nil; "
        .. "hints true: box true, setting true, the secure code told nil",
        "and each tick is the setting at once, the secure code told of the three that are its own: "
        .. table.concat(took, "; "))

    -- turned on with a flyout open, the keys are the addon's button's at once and the flyout stays open; off, they
    -- are given back at once
    T.start()
    tap("9")
    local before = F.OtherHeld("0")
    F.SetOther(true)
    local on, stays = F.OtherHeld("0"), T.openOn()
    F.SetOther(false)
    check(not before and on and stays == "ActionButton9" and not F.OtherHeld("0") and T.openOn() == "ActionButton9",
        ("turned on with a flyout open the keys are taken at once and the flyout stays open, and turned off they "
        .. "are given back at once: taken %s, open %s, taken after %s"):format(tostring(on), stays,
        tostring(F.OtherHeld("0"))))
    tap("9")

    -- a key given to something else while the setting was off, with nothing bound afresh for it since: turned on,
    -- the setting does not take it
    T.start()
    for _ = 1, 4 do rebound() end
    W.base["0"] = "JUMP"
    rebound()
    F.SetOther(true)
    tap("9")
    check(not F.OtherHeld("0") and T.does("0") == "JUMP" and F.OtherHeld("E"),
        "a key that left its bar button while the setting was off is not taken once it is on: it does " .. T.does("0"))
    tap("9")
    W.base["0"] = "ACTIONBUTTON10"
    rebound()

    -- The key that opened a flyout and is one of its own icon keys too, held down through a pick and let go: no
    -- bar button's key is left the addon's, and nothing raises an error. (The opener's own code has a `kept` of its
    -- own, and the code that binds the keys runs inside it.)
    -- A flyout of two on button 2, opened by the key 2, which is the key of its second spot as well.
    T.start()
    W.placed[2] = 9870
    fire("ACTIONBAR_SLOT_CHANGED", 2)
    F.Apply()
    rebound()
    for _ = 1, 4 do flushAll() end
    stack("ActionButton2", 9871)
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    rebound()
    for _ = 1, 4 do flushAll() end
    local errors = #W.caught
    T.fight(true)
    press("2")
    local held = T.openOn()
    tap("1")
    release("2")
    local left = {}
    for _, key in ipairs({ "1", "2", "3", "E", "Q", "0", "CTRL-6" }) do
        if F.OtherHeld(key) then left[#left + 1] = key end
    end
    check(held == "ActionButton2" and T.openOn() == "none" and #W.caught == errors and #left == 0,
        ("a flyout held open by a key that is one of its icon keys, an icon picked and the key let go: the flyout "
        .. "shuts, no bar button's key is left the addon's and nothing raises an error: opened %s, open %s, keys "
        .. "left the addon's [%s], %d errors"):format(held, T.openOn(), table.concat(left, " "), #W.caught - errors))
    T.fight(false)
    F.SetOther(false)
    W.cursor = nil
    all = F.List()
    offBars(all)
    W.placed[2], W.placed[9], W.placed[10], W.placed[11] = false, false, false, false
    for _, slot in ipairs({ 2, 9, 10, 11 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    F.Apply()
    for _ = 1, 4 do flushAll() end

    -- Action Bar 1 turned to another page in a fight, as by a druid's form: the key uses what its button holds on
    -- the page in view
    login("Player-1-0000000Y")
    F = NS.Flyouts
    W.placed = W.placed or {}
    W.placed[3], W.placed[97], W.placed[98], W.placed[99] = 9870, 6807, 6795, 6800
    stack("ActionButton2", 501)
    rebound()
    flushAll()
    TurnPage(9)
    stack("ActionButton1", 502)
    rebound()
    flushAll()
    TurnPage(1)
    flushAll()
    F.SetOther(true)
    for _ = 1, 2 do flushAll() end
    T.fight(true)
    tap("Q")
    local first = T.openOn()
    casts = #W.casts
    tap("3")
    local plain = T.since(casts)
    TurnPage(9)
    tap("1")
    local second = T.openOn()
    casts = #W.casts
    tap("3")
    check(first == "ActionButton2" and plain == "action:3" and second == "ActionButton1" and T.since(casts) == "action:99"
        and T.openOn() == "none",
        ("in a fight, with Action Bar 1 turned to another page, the key uses what its button holds on the page in "
        .. "view: before the turn [%s], after it [%s]; opened %s then %s, open after %s"):format(plain, T.since(casts),
        first, second, T.openOn()))
    TurnPage(1)
    T.fight(false)
end

print("a flyout whose key casts its icons in turn, passing over buffs the target has")
do
    -- Cast in turn, skipping buffs the target has; set in the flyout's own Advanced settings.
    local F, O = NS.Flyouts, NS.Order
    local hadPlaced, hadNine = W.placed, W.base["9"]
    W.placed = W.placed or {}
    W.base["9"] = "ACTIONBUTTON9"
    local nine = W.frames.ActionButton9
    local function start()
        W.combat, W.guard = false, nil
        W.cursor, W.under, W.target, W.friend, W.buffs, W.sequence = nil, nil, nil, nil, nil, nil
        -- the settings of the tests before this, as shipped
        F.SetOther(false)
        F.SetTwice(false)
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_HIDEGRID")
        local all = F.List()
        offBars(all)
        W.placed[9] = 9801
        fire("ACTIONBAR_SLOT_CHANGED", 9)
        F.Apply()
        rebound()
        for _ = 1, 4 do flushAll() end
        for _, id in ipairs({ 9802, 9803 }) do stack("ActionButton9", id) end
        W.cursor = nil
        fire("ACTIONBAR_HIDEGRID")
        rebound()
        for _ = 1, 4 do flushAll() end
        return F.At("ActionButton9")
    end
    local function unitOf() return select(2, F.At("ActionButton9")) end
    local function caster() return W.frames["FallensFlyoutsCaster" .. unitOf().index] end
    -- what its key casts now, and what its bar button shows
    local function next() return caster() and caster().attrs.spell end
    local function shows() return unitOf().face:IsShown() and unitOf().face.texture or nil end
    local function went(spell) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", spell) end
    local function buffs(unit, list)
        W.buffs = W.buffs or {}
        W.buffs[unit] = {}
        for _, id in ipairs(list) do W.buffs[unit]["Spell " .. id] = true end
        fire("UNIT_AURA", unit, { isFullUpdate = true })
    end

    -- as shipped its key opens it
    local flyout = start()
    check(not F.InOrder(flyout) and caster() == nil, "as shipped a flyout's key opens it, and nothing else is made")
    tap("9")
    check(unitOf().menu:IsShown(), "its key opens it")
    tap("9")

    -- turned on: its key is its caster's, which casts the first icon; its bar button shows that one
    check(F.SetInOrder(flyout, true) == true and F.InOrder(flyout), "turned on for this flyout")
    local name = caster() and caster():GetName()
    check(name ~= nil and root().attrs["caster" .. unitOf().index] == name
        and GetBindingAction("9", true) == "CLICK " .. name .. ":LeftButton" and next() == 9801 and shows() == 9801,
        ("its key clicks a button of the addon's that casts the first icon, and the bar button shows it (%s, %s, %s)")
        :format(tostring(GetBindingAction("9", true)), tostring(next()), tostring(shows())))
    local casts = #W.casts
    press("9")
    local held = nine:GetButtonState()
    release("9")
    check(#W.casts == casts + 1 and W.casts[#W.casts] == "spell:9801" and not unitOf().menu:IsShown(),
        "its key casts that one, and the flyout stays shut: " .. tostring(W.casts[#W.casts]))
    check(held == "PUSHED" and nine:GetButtonState() == "NORMAL",
        ("its bar button looks pressed while its key is down, as at the game's own press, and not after (%s, %s)")
        :format(tostring(held), tostring(nine:GetButtonState())))
    -- the game says it went off: the next one is set
    went(9801)
    check(next() == 9802 and shows() == 9802, "cast, the next icon is set, and shown on the bar button: "
        .. tostring(next()))
    went(9802)
    check(next() == 9803, "and the one after it")
    went(9803)
    check(next() == 9801, "after the last, the first again")
    -- a cast of something else moves nothing
    went(5555)
    check(next() == 9801, "a cast of another spell moves nothing on")

    -- One with a cast time: the game takes a press just before a cast is over and casts it right after. From the
    -- cast's beginning the key has the next icon, the bar button still showing the one being cast.
    local function began(spell, guid) fire("UNIT_SPELLCAST_START", "player", guid or "cast-" .. spell, spell) end
    local function ended(spell, how) fire("UNIT_SPELLCAST_" .. (how or "STOP"), "player", "cast-" .. spell, spell) end
    began(9801)
    local queued, seen = next(), shows()
    check(queued == 9802 and seen == 9801, ("being cast: a press now is the next one's, the button shows the one "
        .. "being cast (%s, %s)"):format(tostring(queued), tostring(seen)))
    fire("BAG_UPDATE_DELAYED")
    fire("UNIT_AURA", "player", { isFullUpdate = true })
    flushAll()
    check(next() == 9802 and shows() == 9801, "other news during the cast changes neither")
    went(9801)
    ended(9801)
    flushAll()
    check(next() == 9802 and shows() == 9802, "it went off: the next one's turn, on the key and on the button")
    -- spammed through: each begins as the one before it goes off
    local order = {}
    for _ = 1, 6 do
        local spell = next()
        order[#order + 1] = spell
        began(spell)
        went(spell)
        ended(spell)
        flushAll()
    end
    check(table.concat(order, " ") == "9802 9803 9801 9802 9803 9801", "pressed all the while, each is cast once in "
        .. "its turn: " .. table.concat(order, " "))
    -- stopped or interrupted: that one is the key's again
    for _, how in ipairs({ "STOP", "INTERRUPTED" }) do
        local spell = next()
        began(spell)
        ended(spell, how)
        -- (a press during it that the game refused is another cast's end)
        flushAll()
        check(next() == spell and shows() == spell, how .. ", not cast: the same one is set again: " .. tostring(next()))
    end
    began(9802)
    ended(5555)
    flushAll()
    check(next() == 9803 and shows() == 9802, "the end of another cast changes nothing for the one being cast: "
        .. tostring(next()) .. " " .. tostring(shows()))
    ended(9802)
    flushAll()
    -- a buff the unit has is passed over for the one after it too
    buffs("player", { 9803 })
    began(9802)
    check(next() == 9801, "the one after it is there already: the next not up is on the key: " .. tostring(next()))
    -- a fight begins during the cast: its /castsequence starts with the one after it
    fire("PLAYER_REGEN_DISABLED")
    local inFight = caster().attrs.macrotext
    check(inFight == "/castsequence reset=combat Spell 9801, Spell 9802, Spell 9803",
        "a fight beginning during a cast starts with the one after it: " .. tostring(inFight))
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    buffs("player", {})
    -- one icon alone that can be cast is the next one after itself
    F.SetInOrder(flyout, false)
    F.SetInOrder(flyout, true)
    check(next() == 9801, "turned off and on, the first again: " .. tostring(next()))

    -- with no friendly target the buffs are the player's: one the player has is passed over
    buffs("player", { 9801 })
    check(next() == 9802, "a buff the player has is passed over with no friendly target: " .. tostring(next()))
    buffs("player", { 9801, 9802, 9803 })
    check(next() == 9801, "with every one of them there, the one at its place is cast again: " .. tostring(next()))
    -- Aura data with secret parts (in or near a fight) is tested before any use.
    do
        local SECRET, asked = {}, {}
        issecretvalue = function(v)
            if v == SECRET then asked[#asked + 1] = v end
            return v == SECRET
        end
        local caught = #W.caught
        fire("UNIT_AURA", "player", { isFullUpdate = SECRET, removedAuraInstanceIDs = SECRET })
        issecretvalue = nil
        check(#asked >= 1 and #W.caught == caught and next() == 9801,
            "an aura word with its parts kept secret: asked about before any use, no error, and the turn as it was")
    end
    -- "When all are up, renew the one ending first": the one with the least time left.
    local function ending(list)
        W.buffs = { player = {} }
        for id, left in pairs(list) do W.buffs.player["Spell " .. id] = left == true or W.clock + left end
        fire("UNIT_AURA", "player", { isFullUpdate = true })
    end
    ending({ [9801] = 300, [9802] = 60, [9803] = 900 })
    check(next() == 9801 and not F.Soonest(flyout), "as shipped, with all up, the one at its place: " .. tostring(next()))
    check(F.SetSoonest(flyout, true) == true and next() == 9802,
        "ticked, with all up, the one with the least time left: " .. tostring(next()))
    ending({ [9801] = 300, [9802] = 1800, [9803] = 900 })
    check(next() == 9801, "that one renewed, the one with the least time left after it: " .. tostring(next()))
    ending({ [9801] = true, [9802] = 1800, [9803] = 900 })
    check(next() == 9803, "a buff with no end is not counted: " .. tostring(next()))
    ending({ [9801] = 300, [9803] = 900 })
    check(next() == 9802, "one not up is cast first, as before: " .. tostring(next()))
    W.combat = true
    local soonRefused = F.SetSoonest(flyout, false)
    W.combat = false
    check(soonRefused == false and F.Soonest(flyout), "it is not changed in a fight")
    F.SetSoonest(flyout, false)
    buffs("player", {})

    -- a friendly target: its buffs count, and the turn starts at the first again
    went(9801)
    W.target, W.friend = "friend", true
    fire("PLAYER_TARGET_CHANGED")
    check(next() == 9801, "a new target starts the turn at the first again: " .. tostring(next()))
    buffs("target", { 9801, 9803 })
    check(next() == 9802, "the target's buffs are passed over, not the player's: " .. tostring(next()))
    -- a stronger buff of the kind under another name: the game's red words at the press pass that one over
    buffs("target", { 9801 })
    tap("9")
    fire("UI_ERROR_MESSAGE", 0, SPELL_FAILED_AURA_BOUNCED)
    check(next() == 9803, "the game refusing it for a stronger buff, the next one is set: " .. tostring(next()))
    -- the same words long after a press are not that press's
    fire("PLAYER_TARGET_CHANGED")
    check(next() == 9802, "a new target: the one passed over for a stronger buff is cast again")
    tap("9")
    W.clock = W.clock + 5
    fire("UI_ERROR_MESSAGE", 0, SPELL_FAILED_AURA_BOUNCED)
    check(next() == 9802, "the game's words well after a press move nothing on")
    -- an enemy target: the buffs are the player's
    W.friend = nil
    fire("PLAYER_TARGET_CHANGED")
    buffs("player", { 9801 })
    check(next() == 9802, "with an enemy targeted, the player's buffs count: " .. tostring(next()))
    buffs("player", {})
    W.target = nil
    fire("PLAYER_TARGET_CHANGED")

    -- In a fight: the game's own /castsequence, from the one next in turn round to the one before it. Nothing is
    -- passed over in it.
    went(9801)
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    W.combat = true
    flushAll()
    local text = "reset=combat Spell 9802, Spell 9803, Spell 9801"
    check(caster().attrs.type == "macro" and caster().attrs.macrotext == "/castsequence " .. text
        and caster().attrs.spell == nil and shows() == 9802,
        ("as a fight begins its key casts the game's own /castsequence, from the one that was next: %s"):format(
        tostring(caster().attrs.macrotext)))
    casts = #W.casts
    tap("9")
    check(#W.casts == casts + 1 and W.casts[#W.casts]:find("^macro") ~= nil and not unitOf().menu:IsShown(),
        "in a fight its key casts by it, and the flyout stays shut")
    W.sequence = { [text] = 2 }
    went(9802)
    flushAll()
    check(shows() == 9803, "the bar button shows the one the game's /castsequence is at now: " .. tostring(shows()))
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    W.guard, W.sequence = nil, nil
    check(caster().attrs.type == "spell" and caster().attrs.macrotext == nil and next() == 9803,
        "the fight over, its key casts the one the fight's turn had come to: " .. tostring(next()))

    -- the game's own names for the /castsequence: a rank by its rank where the name alone is another's; a macro has
    -- no place in one
    W.ranks = { [9802] = { "Fortitude", 1 }, [9803] = { "Fortitude", 2 } }
    check(O.Named({ kind = "spell", id = 9803 }) == "Fortitude" and O.Named({ kind = "spell", id = 9802 })
        == "Fortitude(Rank 1)" and O.Named({ kind = "item", id = 117 }) == "item:117"
        and O.Named({ kind = "macro", id = 3 }) == nil,
        "a spell is named as the game reads it, its rank where the name alone gives another, an item by its number")
    W.ranks = nil

    -- "Press another ability's key to shut a flyout": its key shuts an open flyout, as another ability's does
    click(nine, true)
    click(nine, false)
    local opened = unitOf().menu:IsShown()
    tap("9")
    local stays = unitOf().menu:IsShown()
    F.SetOther(true)
    tap("9")
    local shut = not unitOf().menu:IsShown()
    click(nine, true)
    click(nine, false)
    tap("9")
    F.SetOther(false)
    check(opened and stays and not unitOf().menu:IsShown(),
        "a click on its bar button still opens it; its key casts and leaves it open, or shuts it with that setting on")
    check(shut, "with that setting on, its key pressed with the flyout open shuts it")

    -- the status report says so
    check(NS.FeedbackUI.Text(false):find("its key casts its icons in turn", 1, true) ~= nil,
        "the status report says which flyout's key casts its icons in turn")

    -- its own window: its Keybind action row, set at once, and Cancel puts it back
    NS.Icon.Open(flyout)
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    local window = W.frames.FallensFlyoutsIconPopup
    local ticked = NS.Icon.advanced.sets.keyShown.Text.text == "Casts its icons in sequence"
    pickKeyAction("Default (Opens the flyout)")
    window:CancelButton_OnClick()
    local cancelled = F.InOrder(F.At("ActionButton9"))
    NS.Icon.Open(F.At("ActionButton9"))
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    pickKeyAction("Default (Opens the flyout)")
    window:OkayButton_OnClick()
    flyout = F.At("ActionButton9")
    check(ticked and cancelled and not F.InOrder(flyout) and root().attrs["caster" .. unitOf().index] == nil
        and GetBindingAction("9", true) ~= "CLICK " .. name .. ":LeftButton",
        "its window's Keybind action row shows it; Default and Cancel leaves it; Default and Okay, its key opens it again")
    tap("9")
    check(unitOf().menu:IsShown(), "and its key opens it again")
    tap("9")
    NS.Icon.Open(flyout)
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    pickKeyAction("Casts its icons in sequence")
    window:OkayButton_OnClick()
    check(F.InOrder(F.At("ActionButton9")) and next() ~= nil, "Casts its icons in sequence and Okay, its key casts in turn again")
    -- the box under it: grayed while its key opens it, ticked and Cancel leaves it, ticked and Okay keeps it
    local soon = NS.Icon.advanced.soonest
    NS.Icon.Open(F.At("ActionButton9"))
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    local usable = soon:IsEnabled() and not soon:GetChecked()
    soon.checked = true
    soon.scripts.OnClick(soon)
    window:CancelButton_OnClick()
    local cancelledSoon = F.Soonest(F.At("ActionButton9"))
    NS.Icon.Open(F.At("ActionButton9"))
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    soon.checked = true
    soon.scripts.OnClick(soon)
    window:OkayButton_OnClick()
    local kept = F.Soonest(F.At("ActionButton9"))
    F.SetInOrder(F.At("ActionButton9"), false)
    NS.Icon.Open(F.At("ActionButton9"))
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    -- (a part of casting in turn, it is not there while that is off)
    local grayed = not soon:IsShown()
    pickKeyAction("Casts its icons in sequence")
    local comes = soon:IsShown()
    window:CancelButton_OnClick()
    F.SetInOrder(F.At("ActionButton9"), true)
    F.SetSoonest(F.At("ActionButton9"), false)
    check(usable and not cancelledSoon and kept and grayed and comes,
        "its box under the other: there while its key casts in turn, not there while not, and there the moment the other "
        .. "is ticked; Cancel leaves it, Okay keeps it")
    -- not changed in a fight
    W.combat = true
    local refused, why = F.SetInOrder(F.At("ActionButton9"), false)
    W.combat = false
    check(refused == false and why ~= nil and F.InOrder(F.At("ActionButton9")), "it is not changed in a fight")

    -- as before this
    start()
    local all = F.List()
    offBars(all)
    W.placed[9] = false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    F.Apply()
    for _ = 1, 4 do flushAll() end
    W.base["9"] = hadNine
    if not hadPlaced then W.placed = nil end
end

print("a word of the game's redraws only what it can have changed on the buttons showing the last one used")
do
    -- Show-last buttons redraw only what an event changes, not their whole look.
    local F = NS.Flyouts
    local hadPlaced, hadNine = W.placed, W.base["9"]
    W.placed = W.placed or {}
    W.base["9"] = "ACTIONBUTTON9"
    local nine = W.frames.ActionButton9
    W.combat, W.guard = false, nil
    W.cursor, W.under, W.target, W.friend, W.buffs, W.sequence = nil, nil, nil, nil, nil, nil
    F.SetOther(false)
    F.SetTwice(false)
    fire("CURSOR_CHANGED")
    fire("ACTIONBAR_HIDEGRID")
    do
        local all = F.List()
        offBars(all)
    end
    W.placed[9] = 9801
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    F.Apply()
    rebound()
    for _ = 1, 4 do flushAll() end
    for _, id in ipairs({ 9802, 9803 }) do stack("ActionButton9", id) end
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    rebound()
    for _ = 1, 4 do flushAll() end
    F.SetShowLast(true)
    for _ = 1, 4 do flushAll() end
    local function unitOf() return select(2, F.At("ActionButton9")) end
    -- the second icon picked: its bar button shows that one
    click(nine, true)
    click(nine, false)
    mouse(unitOf().entries[2])
    for _ = 1, 4 do flushAll() end
    local unit = unitOf()
    local shows = F.LastEntry(unit) and F.LastEntry(unit).id
    check(shows == 9802 and unit.face:IsShown() and unit.hushedOn == nine,
        "its button shows the second icon, picked last: " .. tostring(shows))
    -- each kind of look counted, the addon's own steps stood in for
    local n = { look = 0, dims = 0, lits = 0, cools = 0 }
    local look, dims, lits, cools = F.LastLook, F.LastDims, F.LastLits, F.LastCools
    F.LastLook = function(...) n.look = n.look + 1 return look(...) end
    F.LastDims = function(...) n.dims = n.dims + 1 return dims(...) end
    F.LastLits = function(...) n.lits = n.lits + 1 return lits(...) end
    F.LastCools = function(...) n.cools = n.cools + 1 return cools(...) end
    local function after(...)
        n.look, n.dims, n.lits, n.cools = 0, 0, 0, 0
        for _, event in ipairs({ ... }) do fire(event) end
        -- (the rest of the frame: what the words of it changed is drawn then)
        drawn()
        flushAll()
        return ("%d %d %d %d"):format(n.look, n.dims, n.lits, n.cools)
    end
    local usable = after("SPELL_UPDATE_USABLE")
    local state, cast = after("ACTIONBAR_UPDATE_STATE"), after("CURRENT_SPELL_CAST_CHANGED")
    local both = after("SPELL_UPDATE_USABLE", "ACTIONBAR_UPDATE_STATE", "CURRENT_SPELL_CAST_CHANGED", "SPELL_UPDATE_USABLE")
    local cool = after("SPELL_UPDATE_COOLDOWN")
    local bags, bar = after("BAG_UPDATE_COOLDOWN"), after("ACTIONBAR_UPDATE_COOLDOWN")
    local mixed = after("SPELL_UPDATE_USABLE", "ACTIONBAR_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_STATE")
    local whole = after("SPELL_UPDATE_COOLDOWN", "BAG_UPDATE_DELAYED")
    local none = after()
    check(usable == "0 1 0 0" and state == "0 0 1 0" and cast == "0 0 1 0" and both == "0 1 1 0" and cool == "0 0 0 1"
        and bags == "0 0 0 1" and bar == "0 0 0 1" and mixed == "0 1 1 1" and whole == "1 0 0 0" and none == "0 0 0 0",
        ("whole looks, dimmings, lights and sweeps, each alone: what can be cast %s; a cast begun or over %s and %s; "
        .. "both in one frame %s; a cooldown %s, %s and %s; a cooldown among them %s; the bags changed with one %s; no "
        .. "word %s"):format(usable, state, cast, both, cool, bags, bar, mixed, whole, none))
    -- And none of those three works out anew what the button shows.
    do
        local asked = 0
        local lastEntry = F.LastEntry
        F.LastEntry = function(...) asked = asked + 1 return lastEntry(...) end
        after("SPELL_UPDATE_USABLE")
        after("ACTIONBAR_UPDATE_STATE", "CURRENT_SPELL_CAST_CHANGED")
        after("SPELL_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_COOLDOWN")
        local light = asked
        after("PLAYER_TARGET_CHANGED")
        F.LastEntry = lastEntry
        check(light == 0 and asked > 0, ("at a word of what can be cast, of a cast and of a cooldown, what the button "
            .. "shows is worked out %d times; at a whole look it is (%d)"):format(light, asked))
    end
    -- a cooldown's word draws its sweep, and its end takes the sweep away, with no whole look
    W.cooling[9802] = { startTime = W.clock, duration = 8, isEnabled = true, modRate = 1 }
    local swept = after("SPELL_UPDATE_COOLDOWN") == "0 0 0 1" and unit.lastCool:IsShown() and unit.lastCool.sweep ~= nil
    W.cooling[9802] = nil
    local over = after("ACTIONBAR_UPDATE_COOLDOWN") == "0 0 0 1" and unit.lastCool.sweep == nil
    check(swept and over, "a cooldown begun draws its sweep on the button at that word, and one over takes it away")
    -- the range asked again a few times a second asks the game alone: what the button shows is not worked out anew,
    -- and its key is painted only where the answer is another
    do
        local hadKey = nine.HotKey
        nine.HotKey = nine:CreateFontString()
        nine.HotKey:SetText("9")
        nine.HotKey:SetVertexColor(ACTIONBAR_HOTKEY_FONT_COLOR:GetRGB())
        W.target, W.far = true, {}
        fire("PLAYER_TARGET_CHANGED")
        drawn()
        flushAll()
        local entries, paints = 0, 0
        local lastEntry, setColor = F.LastEntry, nine.HotKey.SetVertexColor
        F.LastEntry = function(...) entries = entries + 1 return lastEntry(...) end
        nine.HotKey.SetVertexColor = function(...) paints = paints + 1 return setColor(...) end
        local function passes(count)
            entries, paints = 0, 0
            for _ = 1, count do
                for _, f in ipairs(W.all) do
                    if f.scripts.OnUpdate and f:IsVisible() then f.scripts.OnUpdate(f, 0.25) end
                end
            end
            return entries, paints
        end
        local restEntries, restPaints = passes(4)
        W.far = { [9802] = true }
        local _, farPaints = passes(1)
        local red = ("%.1f %.1f %.1f"):format(nine.HotKey:GetVertexColor()) == ("%.1f %.1f %.1f"):format(RED_FONT_COLOR:GetRGB())
        local _, stillPaints = passes(3)
        W.far = {}
        local _, nearPaints = passes(1)
        F.LastEntry = lastEntry
        nine.HotKey.SetVertexColor = nil
        W.target, W.far = nil, nil
        fire("PLAYER_TARGET_CHANGED")
        drawn()
        flushAll()
        nine.HotKey = hadKey
        check(restEntries == 0 and restPaints == 0 and farPaints >= 1 and red and stillPaints == 0 and nearPaints >= 1,
            ("four passes with nothing changed: what it shows worked out %d times, its key painted %d times; out of "
            .. "reach, painted (%d) and red; three more passes out of reach, painted %d times; in reach again, painted "
            .. "(%d)"):format(restEntries, restPaints, farPaints, stillPaints, nearPaints))
    end
    -- and each is drawn as the whole look drew it: short of power blue and unusable gray at the word that what can be
    -- cast changed, in full color again after; lit at the word of a cast, and not after
    local function color() return ("%.1f %.1f %.1f"):format(unit.face:GetVertexColor()) end
    local ready = color()
    W.short[9802] = true
    after("SPELL_UPDATE_USABLE")
    local short = color()
    W.short[9802] = nil
    W.unusable[9802] = true
    after("SPELL_UPDATE_USABLE")
    local gray = color()
    W.unusable[9802] = nil
    after("SPELL_UPDATE_USABLE")
    local again = color()
    W.going = { [9802] = true }
    after("CURRENT_SPELL_CAST_CHANGED")
    local lit = nine:GetChecked() == true
    W.going = nil
    after("ACTIONBAR_UPDATE_STATE")
    local unlit = nine:GetChecked() ~= true
    check(ready == "1.0 1.0 1.0" and short ~= ready and gray ~= ready and gray ~= short and again == ready and lit
        and unlit and n.look == 0,
        ("short of power %s, unusable %s, usable again %s, each at the word that what can be cast changed; lit while "
        .. "it is cast (%s) and not after (%s); no whole look run for any of them (%d)"):format(short, gray, again,
        tostring(lit), tostring(unlit), n.look))
    -- out of reach of the target, its key stays red through a dimming drawn anew: that pass asks no range, and
    -- paints by the range last found
    local hadKey = nine.HotKey
    nine.HotKey = nine:CreateFontString()
    nine.HotKey:SetText("9")
    nine.HotKey:SetVertexColor(ACTIONBAR_HOTKEY_FONT_COLOR:GetRGB())
    local function key() return ("%.1f %.1f %.1f"):format(nine.HotKey:GetVertexColor()) end
    local red = ("%.1f %.1f %.1f"):format(RED_FONT_COLOR:GetRGB())
    W.target, W.far = true, { [9802] = true }
    fire("PLAYER_TARGET_CHANGED")
    drawn()
    for _ = 1, 3 do flushAll() end
    local far = key()
    local asked = after("SPELL_UPDATE_USABLE")
    local farStill = key()
    W.far = {}
    fire("PLAYER_TARGET_CHANGED")
    drawn()
    for _ = 1, 3 do flushAll() end
    local near = key()
    W.target, W.far = nil, nil
    fire("PLAYER_TARGET_CHANGED")
    drawn()
    for _ = 1, 3 do flushAll() end
    nine.HotKey = hadKey
    check(far == red and farStill == red and asked == "0 1 0 0" and near ~= red,
        ("out of reach its key is red (%s), and stays so through a dimming drawn anew (%s, %s); in reach it is not "
        .. "(%s)"):format(far, farStill, asked, near))
    F.LastLook, F.LastDims, F.LastLits, F.LastCools = look, dims, lits, cools

    -- as before this
    F.SetShowLast(false)
    do
        local all = F.List()
        offBars(all)
    end
    W.placed[9] = false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    F.Apply()
    for _ = 1, 4 do flushAll() end
    W.base["9"] = hadNine
    if not hadPlaced then W.placed = nil end
end

print("a flyout's keybind casts the ability its button shows, where set so, and a click still opens it")
do
    -- Keybind action: cast what the button shows; a click still opens the flyout.
    local F = NS.Flyouts
    local hadPlaced, hadNine = W.placed, W.base["9"]
    W.placed = W.placed or {}
    W.base["9"] = "ACTIONBUTTON9"
    local nine = W.frames.ActionButton9
    W.combat, W.guard = false, nil
    W.cursor, W.under, W.target, W.friend, W.buffs, W.sequence = nil, nil, nil, nil, nil, nil
    F.SetOther(false)
    F.SetTwice(false)
    F.SetShowLast(false)
    fire("CURSOR_CHANGED")
    fire("ACTIONBAR_HIDEGRID")
    do
        local all = F.List()
        offBars(all)
    end
    W.placed[9] = 9801
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    F.Apply()
    rebound()
    for _ = 1, 4 do flushAll() end
    for _, id in ipairs({ 9802, 9803 }) do stack("ActionButton9", id) end
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    rebound()
    for _ = 1, 4 do flushAll() end
    local function flyout() return (F.At("ActionButton9")) end
    local function unitOf() return select(2, F.At("ActionButton9")) end
    local function caster() return W.frames["FallensFlyoutsCaster" .. unitOf().index] end
    local function told(name) return root().attrs[name .. unitOf().index] end
    local function open() return unitOf().menu:IsShown() end
    local function settle() for _ = 1, 4 do flushAll() end end
    local function bound() return GetBindingAction("9", true) end
    local function last() local e = F.LastEntry(unitOf()) return e and e.id end
    -- a click on its bar button opens it, and a click on an icon picks that one
    local function pick(i)
        click(nine, true)
        click(nine, false)
        local opened = open()
        mouse(unitOf().entries[i])
        for _ = 1, 2 do flushAll() end
        return opened
    end
    local function fight(on)
        if on then fire("PLAYER_REGEN_DISABLED") end
        W.combat = on
        if not on then
            fire("PLAYER_REGEN_ENABLED")
            settle()
        end
    end

    -- as shipped its keybind opens it
    check(not F.KeyShown() and not F.KeyShownOn(flyout()) and told("caster") == nil and told("keyshown") == nil,
        "as shipped a flyout's keybind opens it: no button of the addon's has its key")
    tap("9")
    local keyOpens = open()
    tap("9")
    check(keyOpens and not open(), "its keybind opens it, and pressed again shuts it")

    -- set for every flyout: its key clicks the flyout's caster, which is told what to cast at each press
    check(F.SetKeyShown(true) == true and F.KeyShown() and F.KeyShownOn(flyout()), "set for every flyout")
    settle()
    local name = caster() and caster():GetName()
    check(name ~= nil and told("caster") == name and told("keyshown") == true and caster().attrs.ffshown == true
        and caster().attrs.ffindex == unitOf().index and bound() == "CLICK " .. name .. ":LeftButton",
        "its key clicks a button of the addon's, told by the secure code what to cast: " .. tostring(bound()))
    -- its button showing its own ability: the keybind casts what the button's slot holds, and the flyout stays shut
    local slot = root().attrs["slot-ActionButton9"]
    local casts = #W.casts
    press("9")
    local held = nine:GetButtonState()
    release("9")
    check(slot ~= nil and #W.casts == casts + 1 and W.casts[#W.casts] == "action:" .. tostring(slot) and not open(),
        ("its button showing its own ability, the keybind uses what the button's slot holds, and the flyout stays "
        .. "shut: %s"):format(tostring(W.casts[#W.casts])))
    check(held == "PUSHED" and nine:GetButtonState() == "NORMAL",
        "its bar button looks pressed while the key is down, and not after")

    -- its button showing the last one used: a click opens it for a pick, and the keybind casts the one shown
    F.SetShowLast(true)
    settle()
    local clickOpens = pick(2)
    local showsPicked = last()
    casts = #W.casts
    tap("9")
    check(clickOpens and showsPicked == 9802 and #W.casts == casts + 1 and W.casts[#W.casts] == "spell:9802"
        and not open(), ("a click still opens it; with the second icon picked the button shows it and the keybind "
        .. "casts it, the flyout shut: %s"):format(tostring(W.casts[#W.casts])))
    -- in a fight another is picked: the keybind casts that one
    fight(true)
    local fightOpens = pick(3)
    casts = #W.casts
    tap("9")
    local fightCast, fightCount = W.casts[#W.casts], #W.casts - casts
    fight(false)
    check(fightOpens and fightCount == 1 and fightCast == "spell:9803" and last() == 9803,
        "in a fight another icon is picked, and the keybind casts that one: " .. tostring(fightCast))

    -- with the mouse wheel changing the one shown: the wheel picks, the keybind casts, in a fight too
    F.SetWheel(true)
    settle()
    local wheel = unitOf().wheel
    local over = wheel ~= nil and wheel:IsVisible() and F.WheelOn(flyout())
    wheelTurn(wheel, -1)
    local turned = last()
    casts = #W.casts
    tap("9")
    local wheelCast = W.casts[#W.casts]
    fight(true)
    wheelTurn(wheel, -1)
    tap("9")
    local wheelFight, wheelCount = W.casts[#W.casts], #W.casts - casts
    fight(false)
    check(over and turned == 9801 and wheelCast == "spell:9801" and wheelFight == "spell:9802" and wheelCount == 2
        and not open(), ("the mouse wheel changes the one shown and the keybind casts it, in a fight too: %s, %s")
        :format(tostring(wheelCast), tostring(wheelFight)))
    -- the click set for casting casts the one shown all the same
    F.SetSets(flyout(), { clickMiddle = "cast" })
    settle()
    casts = #W.casts
    click(nine, true, "MiddleButton")
    click(nine, false, "MiddleButton")
    for _ = 1, 2 do flushAll() end
    local clicked, clickedCount = W.casts[#W.casts], #W.casts - casts
    F.SetSets(flyout(), { clickMiddle = F.DEFAULT })
    settle()
    check(clickedCount == 1 and clicked == "spell:9802" and not open(),
        "a mouse button set to cast casts the one shown as well: " .. tostring(clicked))
    F.SetWheel(false)
    settle()

    -- this flyout's own word against the setting for every flyout
    F.SetSets(flyout(), { keyShown = false })
    settle()
    local ownOff = F.KeyShown() and not F.KeyShownOn(flyout()) and told("caster") == nil and told("keyshown") == nil
    tap("9")
    local ownOpens = open()
    tap("9")
    F.SetSets(flyout(), { keyShown = F.DEFAULT })
    settle()
    check(ownOff and ownOpens and not open() and told("caster") == caster():GetName() and told("keyshown") == true,
        "a flyout's own word: for it the keybind opens it, whatever the setting for every flyout says")

    -- one whose key casts its icons in turn casts those: what its keybind casts is that box's to say
    F.SetInOrder(flyout(), true)
    settle()
    local inTurn = not F.KeyShownOn(flyout()) and told("keyshown") == nil and caster().attrs.ffshown == nil
        and caster().attrs.spell == 9801 and told("caster") == caster():GetName()
    NS.Icon.Open(flyout())
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    local adv = NS.Icon.advanced
    local row = adv.sets.keyShown
    -- (its Keybind action row says so: in-turn is one of its choices)
    local grayed = row:IsEnabled() and row.Text.text == "Casts its icons in sequence"
    local function says(frame, words)
        W.tipLines = nil
        frame.scripts.OnEnter(frame)
        local found = false
        for _, line in ipairs(W.tipLines or {}) do
            if line[1] == words then found = true end
        end
        frame.scripts.OnLeave(frame)
        return found
    end
    local why = says(row, NS.Icon.TEXT.keyTurnTip)
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    F.SetInOrder(flyout(), false)
    settle()
    check(inTurn and grayed and why and told("keyshown") == true and caster().attrs.ffshown == true
        and caster().attrs.macrotext == nil,
        ("a flyout casting its icons in turn casts those, its Keybind action row saying so; set back, its keybind "
        .. "casts the one shown again (%s %s %s)"):format(tostring(inTurn), tostring(grayed), tostring(why)))

    -- its window: "Keybind action:" first, from Default, then a row for each mouse button and the mouse wheel's, each
    -- at the left edge. Its key pressed again is nothing to it, and says so.
    NS.Icon.Open(flyout())
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    local rowOn = row:IsEnabled() and #row.rows == 3 and row.rows[1].label == "Default (Casts the ability shown)"
        and row.rows[2].label == "Opens the flyout" and row.rows[3].label == "Casts its icons in sequence"
        and adv.labels.keyShown.text == "Keybind action:"
        and adv.clicksHead.text == "Keybind and clicks"
    local at, kinds = {}, {}
    for i, item in ipairs(adv.stack) do
        if item.frame == adv.clicksHead then at.head = i end
        if item.frame == adv.modifierLabel then at.modifier = i end
        for _, key in ipairs({ "keyShown", "clickLeft", "clickRight", "clickMiddle", "wheel" }) do
            if item.frame == adv.labels[key] then at[key], kinds[#kinds + 1] = i, item.kind end
        end
    end
    local stood = at.head ~= nil and at.modifier == at.head + 1 and at.keyShown == at.modifier + 1
        and at.clickLeft == at.keyShown + 1 and at.clickRight == at.clickLeft + 1
        and at.clickMiddle == at.clickRight + 1 and at.wheel > at.clickMiddle
        and table.concat(kinds, " ") == "drop drop drop drop drop"
    local twiceOut = not adv.sets.twice:IsEnabled() and says(adv.sets.twice, NS.Icon.TEXT.twiceNot)
    local whereSet = says(row, '"Default" follows "Keybind and clicks on a flyout\'s button" on the General page (/ff).')
    row.rows[2].pick()
    local picked = F.KeyActionOwn(flyout()) == "open" and adv.sets.twice:IsEnabled()
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    settle()
    check(rowOn and stood and twiceOut and whereSet and picked and F.KeyActionOwn(flyout()) == nil
        and F.KeyShownOn(flyout()),
        ("its window: \"Keybind action:\" from Default, then each mouse button's row and the mouse wheel's, one under "
        .. "another; its key pressed again out of use, saying why; a pick the flyout's at once, Cancel puts it back "
        .. "(%s %s %s %s %s)"):format(tostring(rowOn), tostring(stood), tostring(twiceOut), tostring(whereSet),
        tostring(picked)))

    -- the settings page: the keybind's drop down first, over the mouse buttons'; a pick is every flyout's at once
    NS.ProfileUI.Build()
    NS.Arrange.Refresh()
    local w = NS.ProfileUI.panel.arrange
    local drop, first = w.clicks.keyShown, w.clicks.clickLeft
    local page = drop ~= nil and drop.template == "WowStyle1DropdownTemplate" and #drop.rows == 3
        and drop.rows[1].label == "Opens the flyout" and drop.rows[2].label == "Casts the ability shown"
        and drop.rows[3].label == "Casts its icons in sequence"
        and drop.Text.text == "Casts the ability shown" and w.clickLabels.keyShown.text == "Keybind action:"
        and w.clicksHead.text == "Keybind and clicks on a flyout's button"
    local placed = page and drop.point[2] == w.clicksHead and drop.point[4] == first.point[4]
        and drop.point[5] > first.point[5] and w.clickLabels.keyShown.point[2] == drop
    -- not changed in a fight
    W.combat = true
    local refused, whyNot = F.SetKeyShown(false)
    W.combat = false
    local kept = refused == false and whyNot ~= nil and F.KeyShown()
    drop.rows[1].pick()
    settle()
    local off = not F.KeyShown() and told("caster") == nil and told("keyshown") == nil
        and drop.Text.text == "Opens the flyout"
    tap("9")
    local opensAgain = open()
    tap("9")
    check(page and placed and kept and off and opensAgain and not open(),
        ("the settings page: \"Keybind action:\" first of the rows, over the mouse buttons'; not changed in a fight; a "
        .. "pick is every flyout's at once, and its keybind opens it again (%s %s %s %s %s)"):format(tostring(page),
        tostring(placed), tostring(kept), tostring(off), tostring(opensAgain)))

    -- as before this
    F.SetShowLast(false)
    F.SetKeyShown(false)
    do
        local all = F.List()
        offBars(all)
    end
    W.placed[9] = false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    F.Apply()
    for _ = 1, 4 do flushAll() end
    W.base["9"] = hadNine
    if not hadPlaced then W.placed = nil end
end

print("each flyout's own settings, on its Advanced side, \"Default\" going by the setting for every flyout")
do
    -- Per-flyout settings on the Advanced side, plainly this flyout's own.
    local F, Icon = NS.Flyouts, NS.Icon
    local hadPlaced = W.placed
    W.placed = W.placed or {}
    W.base["9"], W.base["0"], W.base["-"] = "ACTIONBUTTON9", "ACTIONBUTTON10", "ACTIONBUTTON11"
    local nine, eleven = W.frames.ActionButton9, W.frames.ActionButton11
    -- the settings for every flyout, as shipped
    local function shipped()
        F.SetAway(false)
        F.SetOther(false)
        F.SetTwice(false)
        F.SetHover(false)
        F.SetCloseAfter(0)
        F.SetShowKeys(true)
        F.SetSize(1)
        F.SetBack(true)
        F.SetBackAlpha(1)
        F.SetHiding(false)
        F.SetRanked(true)
    end
    -- The same start each time: a flyout of three on button 9 (A), an ability alone on button 10, a flyout of two on
    -- button 11 (B); none open, nothing carried, the settings as shipped, and no flyout with a word of its own.
    local function start()
        W.combat, W.guard, W.cursor, W.under = false, nil, nil, nil
        shipped()
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_HIDEGRID")
        local all = F.List()
        offBars(all)
        W.placed[9], W.placed[10], W.placed[11] = 9801, 9850, 9860
        for _, slot in ipairs({ 9, 10, 11 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
        F.Apply()
        rebound()
        for _ = 1, 4 do flushAll() end
        for _, id in ipairs({ 9802, 9803 }) do stack("ActionButton9", id) end
        stack("ActionButton11", 9861)
        W.cursor = nil
        fire("ACTIONBAR_HIDEGRID")
        rebound()
        for _ = 1, 4 do flushAll() end
        return F.At("ActionButton9"), F.At("ActionButton11")
    end
    local function unitOf(name) return select(2, F.At(name)) end
    local function openOn()
        for _, unit in ipairs(F.Units()) do
            if unit.menu:IsShown() then return unit.host and unit.host:GetName() or "no button" end
        end
        return "none"
    end
    -- what the secure code was told of a setting for the flyout on a button
    local function told(name, button) return root().attrs[name .. unitOf(button).index] end
    local function fight(on)
        if on then
            W.guard = true
            fire("PLAYER_REGEN_DISABLED")
            W.combat = true
            flushAll()
        else
            W.combat = false
            fire("PLAYER_REGEN_ENABLED")
            for _ = 1, 6 do flushAll() end
            W.guard = nil
        end
    end
    local function ids(flyout)
        local out = {}
        for i, one in ipairs(flyout.entries) do out[i] = tostring(one.id) end
        return table.concat(out, " ")
    end
    local laid = 0
    F.Watch(function(what)
        if what == "laid" then laid = laid + 1 end
    end)

    local a, b = start()
    local none = a.sets == nil and b.sets == nil
    for _, key in ipairs(F.SETS) do none = none and F.Own(a, key) == nil and F.Own(b, key) == nil end
    check(none and told("away", "ActionButton9") == nil and told("autoclose", "ActionButton9") == nil,
        "as shipped no flyout has a word of its own, and each goes by the setting for every flyout")

    -- A's own words on the five the secure code reads where a flyout is open: told for A alone, nothing laid out
    laid = 0
    check(F.SetSets(a, { away = true, other = true, twice = true, hover = true, close = 3 }) == true,
        "A given words of its own")
    a, b = F.At("ActionButton9"), F.At("ActionButton11")
    check(F.Away(a) and F.Other(a) and F.Twice(a) and F.Hover(a) and F.CloseAfter(a) == 3
        and not F.Away(b) and not F.Other(b) and not F.Twice(b) and not F.Hover(b) and F.CloseAfter(b) == nil
        and not F.Away() and not F.Other() and F.CloseAfter() == nil,
        "they are A's alone: B and the setting for every flyout are as they were")
    check(told("away", "ActionButton9") == true and told("other", "ActionButton9") == true
        and told("twice", "ActionButton9") == true and told("hover", "ActionButton9") == true
        and told("autoclose", "ActionButton9") == 30 and told("away", "ActionButton11") == nil
        and told("other", "ActionButton11") == nil and told("twice", "ActionButton11") == nil
        and told("hover", "ActionButton11") == nil and told("autoclose", "ActionButton11") == nil and laid == 0,
        ("the secure code is told them for A alone, and nothing is laid out for them (%d layouts)"):format(laid))

    -- a click elsewhere shuts A, and leaves B open: out of a fight and in one
    for _, inFight in ipairs({ false, true }) do
        if inFight then fight(true) end
        mousePress(nine, "LeftButton")
        local aOpen = openOn()
        mousePress(nil, "LeftButton")
        local aAfter = openOn()
        mousePress(eleven, "LeftButton")
        local bOpen = openOn()
        mousePress(nil, "LeftButton")
        local bAfter = openOn()
        mousePress(eleven, "LeftButton")
        if inFight then fight(false) end
        check(aOpen == "ActionButton9" and aAfter == "none" and bOpen == "ActionButton11"
            and bAfter == "ActionButton11",
            ("%s, a click on the world shuts A and leaves B open: A %s then %s, B %s then %s"):format(
            inFight and "in a fight" or "out of a fight", aOpen, aAfter, bOpen, bAfter))
    end
    -- left open, A closes after its own three seconds, and B stays open
    W.under = nil
    tap("9")
    driverPass(20)
    local aTimed = openOn()
    tap("-")
    driverPass(40)
    local bTimed = openOn()
    tap("-")
    check(aTimed == "none" and bTimed == "ActionButton11",
        ("left open with the mouse away, A closes after its own time and B stays open: %s, %s"):format(aTimed, bTimed))
    -- another ability's key shuts A, and leaves B open
    tap("9")
    tap("0")
    local aOther = openOn()
    tap("-")
    tap("0")
    local bOther = openOn()
    tap("-")
    check(aOther == "none" and bOther == "ActionButton11",
        ("another ability's key shuts A and leaves B open: %s, %s"):format(aOther, bOther))
    -- its key pressed again casts the last one used from A; from B it shuts it
    tap("9")
    tap("2")
    tap("9")
    local againA = tostring(GetBindingAction("9", true))
    local casts = #W.casts
    tap("9")
    local aAgain, aCast = openOn(), W.casts[casts + 1]
    tap("-")
    tap("2")
    tap("-")
    local againB = tostring(GetBindingAction("-", true))
    tap("-")
    check(againA:find("FallensFlyoutsEntry", 1, true) ~= nil and aAgain == "none" and aCast == "spell:9802"
        and againB:find("FallensFlyoutsOpener", 1, true) ~= nil and openOn() == "none",
        ("its key again casts the last one used from A (%s, %s), and shuts B (%s)"):format(againA, tostring(aCast),
        againB))
    -- the mouse onto B's button opens nothing; onto A's, A
    W.under = nil
    mouseEnter(eleven)
    local bHover = openOn()
    mouseEnter(nine)
    local aHover = openOn()
    F.Shut()
    W.under = nil
    check(bHover == "none" and aHover == "ActionButton9",
        ("the mouse moved onto B's button opens nothing, onto A's it opens A: %s, %s"):format(bHover, aHover))

    -- the keys on A's icons hidden, B's shown; nothing laid out for it
    laid = 0
    F.SetSets(a, { keys = false })
    local ua, ub = unitOf("ActionButton9"), unitOf("ActionButton11")
    check(entry(ua.index, 1).key.text == "" and entry(ub.index, 1).key.text == "1" and laid == 0,
        ("A's icons show no keys, B's do, and nothing is laid out for it (%s, %s, %d layouts)"):format(
        tostring(entry(ua.index, 1).key.text), tostring(entry(ub.index, 1).key.text), laid))
    -- A half again as large, its words at the bar's size; B as it was
    F.SetSets(a, { size = 1.5 })
    ua, ub = unitOf("ActionButton9"), unitOf("ActionButton11")
    check(math.abs(ua.menu:GetScale() / ub.menu:GetScale() - 1.5) < 0.001
        and math.abs(entry(ua.index, 1).count:GetTextScale() - 1 / 1.5) < 0.001
        and math.abs(entry(ub.index, 1).count:GetTextScale() - NS.Art.ICON / NS.Art.BUTTON) < 0.001
        and F.Size(a) == 1.5 and F.Size() == 1,
        ("A drawn half again as large as B, its words at the bar's size: %.2f"):format(
        ua.menu:GetScale() / ub.menu:GetScale()))
    -- A with no background, then a faint one; B's whole
    local function strip(unit)
        local shown = false
        for _, key in ipairs({ "first", "last", "upright", "level" }) do
            shown = shown or unit.strip[key]:IsShown()
        end
        return shown, unit.strip.first:GetAlpha()
    end
    F.SetSets(a, { back = 0 })
    ua, ub = unitOf("ActionButton9"), unitOf("ActionButton11")
    local aBare, bBack = strip(ua), strip(ub)
    F.SetSets(a, { back = 0.5 })
    ua, ub = unitOf("ActionButton9"), unitOf("ActionButton11")
    local aShown, aAlpha = strip(ua)
    local _, bAlpha = strip(ub)
    check(not aBare and bBack and aShown and aAlpha == 0.5 and bAlpha == 1,
        "A with no background, then one at half its opacity; B's as it was")

    -- an item B has none of: B leaves it out on its own word; A goes by the setting for every flyout
    W.bags = {}
    W.cursor = { "item", 601 }
    fire("ACTIONBAR_SHOWGRID")
    local tab = tabOf("ActionButton11")
    tab.scripts.OnReceiveDrag(tab)
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    b = F.At("ActionButton11")
    local kept = ids(b)
    F.SetSets(b, { hide = true })
    b = F.At("ActionButton11")
    check(kept == "9860 9861 601" and ids(b) == "9860 9861" and not F.Hiding() and F.Hiding(b),
        ("B, told to, leaves out an item of none, which it held, grayed: %s, then %s"):format(kept, ids(b)))
    -- ranks of one spell: A's left as placed on its own word, B's in rank order as every flyout's
    F.SetSets(a, { ranks = false })
    W.ranks = { [9803] = { "Mend", 1 }, [9802] = { "Mend", 2 }, [9861] = { "Heal", 1 }, [9860] = { "Heal", 2 } }
    F.Apply()
    a, b = F.At("ActionButton9"), F.At("ActionButton11")
    check(ids(a) == "9801 9802 9803" and ids(b) == "9861 9860",
        ("A's ranks as placed, B's in rank order: %s, %s"):format(ids(a), ids(b)))
    W.ranks = nil
    F.Apply()

    -- "Default": back to the setting for every flyout, which it follows from then on; an own word stands over it
    a, b = F.At("ActionButton9"), F.At("ActionButton11")
    F.SetSets(a, { away = F.DEFAULT })
    local back = F.Own(a, "away") == nil and not F.Away(a)
    F.SetAway(true)
    local both = F.Away(a) and F.Away(b) and told("away", "ActionButton9") == true
        and told("away", "ActionButton11") == true
    F.SetSets(b, { away = false })
    check(back and both and F.Away(a) and not F.Away(b) and F.Away() and told("away", "ActionButton11") == nil,
        "Default goes by the setting for every flyout, as it changes; a flyout's own Off stands over it")
    F.SetAway(false)
    -- in a fight nothing is changed
    W.combat = true
    local refused, why = F.SetSets(a, { twice = false })
    W.combat = false
    check(refused == false and why ~= nil and F.Twice(F.At("ActionButton9")), "in a fight it is not changed")
    -- the status report names each flyout's own
    check(NS.FeedbackUI.Text(false):find("its own settings: hover true", 1, true) ~= nil,
        "the status report names a flyout's own words on the settings")

    -- ITS WINDOW. The Advanced side: a drop down for each, "Default" first, naming what the setting for every flyout
    -- gives now; set at Okay, Cancel leaving it.
    a = start()
    shipped()
    F.SetAway(true)
    rightClick(nine)
    local window = W.frames.FallensFlyoutsIconPopup
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    local adv = Icon.advanced
    local away, twice, size, close = adv.sets.away, adv.sets.twice, adv.sets.size, adv.sets.close
    -- The value Default gives is not listed again on its own.
    check(#away.rows == 2 and away.rows[1].label == "Default (On)" and away.rows[2].label == "Off"
        and away.Text.text == "Default (On)" and adv.labels.away.text == "Click elsewhere:",
        "Click elsewhere: Default first, naming the setting for every flyout as it is now, then the other one: "
        .. tostring(away.rows[1].label))
    local sizes = {}
    for i, row in ipairs(size.rows) do sizes[i] = row.label end
    check(#size.rows == 16 and size.rows[1].label == "Default (100%)" and size.rows[2].label == "50%"
        and size.rows[16].label == "200%" and not table.concat(sizes, " "):find(" 100%", 1, true)
        and #close.rows == 6 and close.rows[1].label == "Default (Off)" and close.rows[2].label == "1 sec"
        and close.rows[6].label == "5 sec",
        "a size from 50% to 200% and a time of one to five seconds, each after its Default, none listed twice")
    local labels = {}
    -- (a keybind's and a click's with Ctrl, Alt or Shift held: twelve more, told by those alone)
    local held = 0
    for _, spec in ipairs(Icon.SET_SPECS) do
        if F.MOD_OF[spec.key] then held = held + 1 else labels[#labels + 1] = adv.labels[spec.key].text end
    end
    check(held == 12 and adv.labels.clickRightAlt.text == "Alt + Right-click action:"
        and adv.labels.keyCtrl.text == "Ctrl + Keybind action:", "and one for each of them with each key held")
    check(table.concat(labels, " | ") == "On mouseover: | Its key again: | Click elsewhere: | Another ability's key: | "
        .. "Left open: | Casting from it: | Size: | Background: | Automatic keybinds: | Keys on icons: | "
        .. "Items I have none of: | Spell ranks: | "
        .. "Keybind action: | Left-click action: | Right-click action: | Middle-click action: | "
        .. "Mouse wheel action: | Flyout style: | Ring style: | "
        .. "On key release: | Ring radius: | Center icon: | Indicator position: | Flyout indicator: | Hints:",
        "every setting of the settings page for a flyout has its row: " .. table.concat(labels, " | "))
    away.rows[2].pick()
    local atOnce = F.Own(F.At("ActionButton9"), "away") == false
    window:CancelButton_OnClick()
    local cancelled = atOnce and F.Own(F.At("ActionButton9"), "away") == nil
    rightClick(nine)
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    away.rows[2].pick()
    size.rows[11].pick()
    window:OkayButton_OnClick()
    flushAll()
    a = F.At("ActionButton9")
    check(cancelled and F.Own(a, "away") == false and not F.Away(a) and F.Away() and F.Size(a) == 1.5,
        "Off and 150% picked: each the flyout's at once; Cancel puts it back, Okay keeps them")
    rightClick(nine)
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    local shows = away.Text.text == "Off" and size.Text.text == "150%"
    away.rows[1].pick()
    window:OkayButton_OnClick()
    flushAll()
    a = F.At("ActionButton9")
    check(shows and F.Own(a, "away") == nil and F.Away(a) and F.Size(a) == 1.5,
        "opened again it shows them; Default picked, it goes by the setting for every flyout again")
    -- its key pressed again for the last one used asks first, saying in red what it costs, as its box does
    rightClick(nine)
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    twice.rows[2].pick()
    local asked = twice.Text.text == "Default (Shuts it)"
    acceptPopup()
    local took = twice.Text.text == "Casts the last used"
    -- and a flyout whose key casts its icons in turn has none: the drop down goes out while that box is ticked
    pickKeyAction("Casts its icons in sequence")
    local out = not twice:IsEnabled()
    pickKeyAction("Default (Opens the flyout)")
    window:OkayButton_OnClick()
    flushAll()
    check(asked and took and out and twice:IsEnabled() and F.Twice(F.At("ActionButton9")) and not F.Twice(),
        ("its key again asks first, then is this flyout's; while its key casts its icons in turn it cannot be picked "
        .. "(%s %s %s %s %s %s)"):format(tostring(asked), tostring(took), tostring(out), tostring(twice:IsEnabled()),
        tostring(F.Twice(F.At("ActionButton9"))), tostring(F.Twice())))
    check(adv.only.text:find("For this flyout only.", 1, true) ~= nil,
        "the side says first that all of it is this flyout's own: " .. adv.only.text)
    -- Picks apply at once with the flyout open; Cancel puts them back.
    start()
    tap("9")
    rightClick(nine)
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    ua = unitOf("ActionButton9")
    local keysRows = adv.sets.keys.rows
    keysRows[2].pick()
    local hidden = keysRows[2].label == "Hidden" and entry(ua.index, 1).key.text == "" and ua.menu:IsShown()
    adv.sets.size.rows[11].pick()
    ua = unitOf("ActionButton9")
    local larger = ua.menu:IsShown() and F.Size(F.At("ActionButton9")) == 1.5
    window:CancelButton_OnClick()
    flushAll()
    ua = unitOf("ActionButton9")
    check(hidden and larger and entry(ua.index, 1).key.text == "1" and F.Size(F.At("ActionButton9")) == 1
        and F.At("ActionButton9").sets == nil and ua.menu:IsShown(),
        ("with the flyout open, its keys hidden and its size picked show on it at once and it stays open; Cancel puts "
        .. "both back (%s, %s)"):format(tostring(hidden), tostring(larger)))
    tap("9")

    -- as before this
    start()
    local all = F.List()
    offBars(all)
    W.placed[9], W.placed[10], W.placed[11] = false, false, false
    for _, slot in ipairs({ 9, 10, 11 }) do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    F.Apply()
    for _ = 1, 4 do flushAll() end
    W.bags = nil
    if not hadPlaced then W.placed = nil end
end

print("the grip that turns an open flyout is part of it: a press there shuts nothing, and it is not left alone")
do
    -- A player's report (GitHub issue 5): "I activated "Click outside to close" and it made my flyouts not draggable
    -- anymore and locked in their current orientation." Steps: the setting on, "Click on any flyout and try to "Drag
    -- to turn this flyout"", "Flyouts closes and it's impossible to move it". Their setup also closed a flyout left
    -- open after 2 seconds; and one opened by the mouse closes once the mouse is off it.
    local F, Turn = NS.Flyouts, NS.Turn
    local hadPlaced = W.placed
    W.placed = W.placed or {}
    W.base["9"] = "ACTIONBUTTON9"
    local function start()
        W.combat, W.guard, W.cursor, W.under = false, nil, nil, nil
        F.SetAway(false)
        F.SetCloseAfter(0)
        F.SetHover(false)
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_HIDEGRID")
        local all = F.List()
        offBars(all)
        W.placed[9] = 9801
        fire("ACTIONBAR_SLOT_CHANGED", 9)
        F.Apply()
        rebound()
        for _ = 1, 4 do flushAll() end
        for _, id in ipairs({ 9802, 9803 }) do stack("ActionButton9", id) end
        W.cursor = nil
        fire("ACTIONBAR_HIDEGRID")
        rebound()
        for _ = 1, 4 do flushAll() end
        return select(2, F.At("ActionButton9"))
    end
    local function isOpen() return select(2, F.At("ActionButton9")).menu:IsShown() end
    -- the mouse onto the open flyout, where its grip shows, and on onto the grip
    local function toGrip(unit)
        unit.menu.over = true
        Turn.Poll()
        local grip = Turn.Grip()
        mouseEnter(grip)
        unit.menu.over = nil
        return grip
    end
    -- the left button pressed on the grip: the game tells addon code of the press first, then the grip hears it
    local function grab(grip)
        fire("GLOBAL_MOUSE_DOWN", "LeftButton")
        if grip:IsShown() then grip.scripts.OnMouseDown(grip, "LeftButton") end
    end

    -- "Click elsewhere to shut a flyout" on: the grip is grabbed, and the flyout stays open to be turned
    local unit = start()
    F.SetAway(true)
    tap("9")
    local grip = toGrip(unit)
    local over = root().attrs.turngrip
    grab(grip)
    local grabbed, open1 = Turn.Turning(), isOpen()
    grip.scripts.OnMouseUp(grip)
    local after = isOpen()
    mouseEnter(nil)
    fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    check(over == true and grabbed and open1 and after and not isOpen() and root().attrs.turngrip == nil,
        ("with a click elsewhere shutting it, a press on its grip starts a turn and the flyout stays open; a press "
        .. "off both still shuts it (on the grip %s, turning %s, open %s, after %s, then open %s)"):format(
        tostring(over), tostring(grabbed), tostring(open1), tostring(after), tostring(isOpen())))
    -- a fight begun with the mouse on the grip: the secure code is told no more of it, as the grip goes
    tap("9")
    grip = toGrip(unit)
    local before = root().attrs.turngrip
    W.guard = true
    fire("PLAYER_REGEN_DISABLED")
    check(before == true and root().attrs.turngrip == nil and not grip:IsShown(),
        "a fight begins with the mouse on the grip: the grip goes, and the secure code is told so")
    W.combat = true
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 6 do flushAll() end
    W.guard = nil
    F.Shut()

    -- "Close a flyout left open" on: the mouse resting on the grip, and a turn, keep it open
    unit = start()
    F.SetCloseAfter(1)
    tap("9")
    grip = toGrip(unit)
    driverPass(20)
    local resting = isOpen()
    grab(grip)
    driverPass(20)
    local turning = isOpen()
    grip.scripts.OnMouseUp(grip)
    mouseEnter(nil)
    driverPass(20)
    check(resting and turning and not isOpen(),
        ("left open, the mouse on its grip or turning it keeps it open; the mouse gone, it closes (%s, %s, %s)")
        :format(tostring(resting), tostring(turning), tostring(isOpen())))

    -- "Open a flyout on mouseover" on: opened so, the mouse may go on to its grip
    unit = start()
    F.SetHover(true)
    mouseEnter(W.frames.ActionButton9)
    local hovered = isOpen()
    grip = toGrip(unit)
    driverPass(10)
    local onGrip = isOpen()
    mouseEnter(nil)
    driverPass(10)
    check(hovered and onGrip and not isOpen(),
        ("opened by the mouse, it stays open with the mouse on its grip, and closes once the mouse is off both "
        .. "(%s, %s, %s)"):format(tostring(hovered), tostring(onGrip), tostring(isOpen())))

    -- as before this
    start()
    local all = F.List()
    offBars(all)
    W.placed[9] = false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    F.Apply()
    for _ = 1, 4 do flushAll() end
    if not hadPlaced then W.placed = nil end
end

print("the right-click window is near opaque, and its opacity is set on the settings page")
do
    -- Window opacity is set in General, not per flyout.
    local Icon, UI = NS.Icon, NS.ProfileUI
    local hadPlaced = W.placed
    W.placed = W.placed or {}
    W.placed[9] = 9801
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    flushAll()
    stack("ActionButton9", 9802)
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    local nine = W.frames.ActionButton9
    local window = W.frames.FallensFlyoutsIconPopup
    local function shade()
        rightClick(nine)
        local a = window.BG.colorTexture[4]
        window:CancelButton_OnClick()
        return a
    end
    local shipped = shade()
    check(shipped == 0.95 and Icon.Opacity() == 0.95 and NS.Profiles.Data().windowAlpha == nil,
        "as shipped its black is at 95%, where the game's template has 80%: " .. tostring(shipped))
    UI.Build()
    UI.Refresh()
    local slider = UI.panel.window
    check(slider ~= nil and slider.template == "MinimalSliderWithSteppersTemplate" and slider:GetValue() == 95
        and slider.label.text == "Right-click window opacity" and slider.point[2] == slider.label
        and slider.point[4] == UI.panel.opacity.point[4] and UI.panel.slider.point[4] == slider.point[4],
        "on the settings page, under the flyout background's opacity, a slider of its own, the three in one column")
    local low, high = slider.Slider:GetMinMaxValues()
    slider:SetValue(70)
    local set = Icon.Opacity()
    local drawn = shade()
    check(low == 50 and high == 100 and set == 0.7 and drawn == 0.7 and NS.Profiles.Data().windowAlpha == 0.7,
        ("from 50%% to 100%%; moved to 70%%, the window is drawn so, and the profile keeps it (%s, %s)"):format(
        tostring(set), tostring(drawn)))
    check(NS.FeedbackUI.Text(false):find("right-click window opacity 70%", 1, true) ~= nil,
        "the status report names it once changed")
    slider:SetValue(95)
    check(NS.Profiles.Data().windowAlpha == nil and shade() == 0.95, "back at 95%, nothing is kept for it")
    W.placed[9] = false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    flushAll()
    if not hadPlaced then W.placed = nil end
end

print("the game's list of every icon is built once and kept: a window of icons opened or shut builds or collects nothing")
do
    -- The game's icon list is held, so opening and shutting the window stays cheap.
    local hadPlaced = W.placed
    W.placed = W.placed or {}
    W.placed[9] = 9801
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    flushAll()
    stack("ActionButton9", 9802)
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    flushAll()
    local nine, window = W.frames.ActionButton9, W.frames.FallensFlyoutsIconPopup
    rightClick(nine)
    window:CancelButton_OnClick()
    local built, collected = W.iconListsBuilt or 0, W.iconCollections or 0
    local adv, menus = NS.Icon.advanced, 0
    local generate = adv.modifier.GenerateMenu
    adv.modifier.GenerateMenu = function(...)
        menus = menus + 1
        return generate(...)
    end
    for _ = 1, 3 do
        rightClick(nine)
        window:CancelButton_OnClick()
    end
    check(W.iconListsBuilt == built and (W.iconCollections or 0) == collected and W.iconHolders == 1,
        ("opened and shut three times: the list is built no more, and no garbage is collected for it (built %d, "
        .. "collected %d, held by %d)"):format(W.iconListsBuilt - built, (W.iconCollections or 0) - collected,
        W.iconHolders))
    -- The icon list opens alone. The cog loads this flyout's controls, with the full row for its click actions.
    rightClick(nine)
    local hidden = menus == 0
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    check(hidden and menus == 1 and adv:IsVisible() and adv.sets.wheel:GetWidth() > adv.sets.indicator:GetWidth()
        and adv.sets.clickRight:GetWidth() == adv.sets.wheel:GetWidth(),
        "the cog fills the settings when opened, and the click and wheel choices have the rest of the row")
    adv.modifier.GenerateMenu = generate
    NS.Icon.tabs[1].scripts.OnClick(NS.Icon.tabs[1])
    -- and the window finds an icon where the game's own search does
    local provider, same = window.iconDataProvider, true
    for _, icon in ipairs(provider.base.icons) do
        same = same and provider:GetIndexOfIcon(icon) == provider.base:GetIndexOfIcon(icon)
    end
    local lookup, asked = IconDataProviderMixin.GetIndexOfIcon, 0
    IconDataProviderMixin.GetIndexOfIcon = function(...)
        asked = asked + 1
        return lookup(...)
    end
    local missing = provider:GetIndexOfIcon(98765123) == nil and provider:GetIndexOfIcon(98765123) == nil
    provider.base.ShouldShowExtraIcons = function() return true end
    provider.base.extraIcons = { 98765123 }
    check(missing and asked == 1 and provider:GetIndexOfIcon(98765123) == 2
        and provider:GetIndexOfIcon(600001) == 3, "a repeated lookup uses the remembered place, with spellbook icons first")
    IconDataProviderMixin.GetIndexOfIcon = lookup
    window:CancelButton_OnClick()
    check(same and provider:GetIndexOfIcon(987654) == nil, "each icon is found where the game's own search finds it")
    -- Shut, the window still has a list to draw from: its list draws on show, before our code runs.
    local holders = W.iconHolders
    check(window.iconDataProvider ~= nil and window:GetIconByIndex(2) ~= nil and window:GetNumIcons() > 1
        and W.iconHolders == holders,
        "shut, the window still answers for its icons, from the kept list, and holds nothing more for it")
    rightClick(nine)
    window:CancelButton_OnClick()
    check(W.iconHolders == holders and (W.iconCollections or 0) == collected,
        "opened and shut again: the resting list is never let go, and nothing is collected")
    W.placed[9] = false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    flushAll()
    if not hadPlaced then W.placed = nil end
end

print("a spell that is another's form now is cast by that one, as the bar casts it")
do
    -- A spec's override form is cast by its base (Festering Strike 85948, base 316239).
    local F = NS.Flyouts
    local hadPlaced = W.placed
    W.placed = W.placed or {}
    W.base["9"] = "ACTIONBUTTON9"
    W.spellBases, W.spellOverrides = { [85948] = 316239, [9803] = 9802 }, { [316239] = 85948 }
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    local list = F.List()
    offBars(list)
    W.placed[9] = 9801
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    flushAll()
    for _, id in ipairs({ 85948, 9803 }) do stack("ActionButton9", id) end
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    rebound()
    for _ = 1, 4 do flushAll() end
    local _, unit = F.At("ActionButton9")
    local function casts(i) return entry(unit.index, i).attrs.type .. " " .. tostring(entry(unit.index, i).attrs.spell) end
    check(casts(1) == "spell 9801" and casts(2) == "spell 316239" and casts(3) == "spell 9803",
        ("the spell that is its base's form now is cast by that base; one that is its own, or whose base turns into "
        .. "another, by its own number: %s, %s, %s"):format(casts(1), casts(2), casts(3)))
    local before = #W.casts
    tap("9")
    tap("2")
    check(W.casts[before + 1] == "spell:316239", "its key casts it so: " .. tostring(W.casts[before + 1]))
    -- laid out while the base stands in for a third spell for the moment (a proc): the game's spellbook has this one
    -- only as the base's form, and it is still cast by the base
    W.spellOverrides[316239], W.formsOnly = 458128, { [85948] = true }
    F.Apply()
    for _ = 1, 2 do flushAll() end
    _, unit = F.At("ActionButton9")
    check(casts(2) == "spell 316239", "laid out while its base stands in for another spell for the moment, it is "
        .. "still cast by its base: " .. casts(2))
    W.formsOnly = nil
    -- A form spell laid out in another form: base unnamed, unknown, its name read as the spellbook's
    -- (bear Swipe 213771, "Swipe" read as 213764). A rank of a known spell stays its own.
    W.spellBases, W.spellOverrides = {}, {}
    W.ranks = { [213771] = { "Swipe", 1 }, [213764] = { "Swipe", 2 }, [9901] = { "Mend", 1 }, [9902] = { "Mend", 2 } }
    W.formsOnly, W.unknownSpells = { [213771] = true, [9901] = true }, { [213771] = true }
    check(F.CastsSpell(213771) == 213764 and F.CastsSpell(9901) == 9901 and F.CastsSpell(9801) == 9801,
        ("a form's own spell laid out in another form is cast by the spellbook's spell of its name; a rank the player "
        .. "knows by its own number: %s, %s"):format(tostring(F.CastsSpell(213771)), tostring(F.CastsSpell(9901))))
    W.ranks, W.formsOnly, W.unknownSpells = nil, nil, nil
    -- Laid out in Cat Form: the name reads as cat Swipe 106785, whose base is Swipe 213764.
    W.ranks = { [213771] = { "Swipe", 1 }, [106785] = { "Swipe", 3 }, [213764] = { "Swipe", 2 } }
    W.formsOnly, W.unknownSpells = { [213771] = true, [106785] = true }, { [213771] = true }
    W.spellBases = { [106785] = 213764 }
    check(F.CastsSpell(213771) == 213764, "laid out in another form, whose own the name is read as, it is still cast "
        .. "by the spellbook's spell of that form: " .. tostring(F.CastsSpell(213771)))
    W.ranks, W.formsOnly, W.unknownSpells, W.spellBases = nil, nil, nil, nil
    W.spellBases, W.spellOverrides = nil, nil
    local all = F.List()
    offBars(all)
    W.placed[9] = false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    F.Apply()
    for _ = 1, 4 do flushAll() end
    if not hadPlaced then W.placed = nil end
end

print("in every part of a column of settings, each kind of control stands together")
do
    -- Every column laid out from a list is held to the grouping rule, from that very list.
    local ok, why = grouped({ { kind = "drop" }, { kind = "check" }, { kind = "drop" } })
    local fine = grouped({ { kind = "drop" }, { kind = "note" }, { kind = "drop" }, { kind = "check" },
        { kind = "slider", with = true }, { kind = "head" }, { kind = "check" } })
    check(not ok and why ~= "" and fine, "the check finds a drop down, a box and a drop down; a note or a box's own "
        .. "slider goes with its row, and a heading starts a part afresh")
    NS.ProfileUI.Build()
    local window = W.frames.FallensFlyoutsIconPopup
    if not (NS.Icon.advanced and NS.Icon.advanced.stack) then
        NS.Icon.Open({ kindId = "test", auto = "test", entries = {} })
        window:CancelButton_OnClick()
    end
    for name, stack in pairs({ ["the right-click window's Advanced side"] = NS.Icon.advanced.stack,
        ["the settings page's Size and background"] = NS.ProfileUI.panel.stack }) do
        local each, broke = grouped(stack)
        check(each, name .. ": each kind of control stands together in each part " .. broke)
    end
end

-- what ships names nobody else's addon and nothing of the dev folder
print("a flyout's button read a point off its place is in the same place: nothing is laid out anew")
do
    -- A button read a point off its place, the bar not moved, causes no layout.
    local F = NS.Flyouts
    W.combat, W.guard = false, nil
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    if not F.At("ActionButton1") then stack("ActionButton1", 501) end
    for _ = 1, 4 do flushAll() end
    local host = W.frames.ActionButton1
    local hadX, hadY, hadWide, hadScale = host.cx, host.cy, host.w, host.scale
    local laid, counting = 0, false
    F.Watch(function(what) if counting and what == "laid" then laid = laid + 1 end end)
    local function at(y, wide, scale)
        host.cy, host.w, host.scale = y, wide or hadWide, scale or hadScale
        laid, counting = 0, true
        W.ticker()
        flushAll()
        counting = false
        return laid
    end
    -- laid out for where it stands, between two whole points
    host.cy = 30.4
    F.Apply()
    for _ = 1, 3 do flushAll() end
    local unit = select(2, F.At("ActionButton1"))
    local was = unit and unit.placed
    local same = at(30.4)
    local up, down, again = at(30.6), at(30.4), at(31.3)
    check(unit ~= nil and same == 0 and up == 0 and down == 0 and again == 0 and unit.placed == was,
        ("read a little higher, lower and higher again, each time at another whole point: laid out anew %d, %d and %d "
        .. "times"):format(up, down, again))
    -- two points off, it is laid out for there; and a point off that place is that place
    local far, near = at(32.5), at(33.4)
    check(far == 1 and near == 0, ("two points off it is laid out anew (%d), and for there: a point off that is the "
        .. "same place (%d)"):format(far, near))
    -- of another width or scale, or opening another way (in the upper half of the screen): laid out anew
    local wide = at(33.4, (hadWide or 100) + 4)
    local scaled = at(33.4, (hadWide or 100) + 4, (hadScale or 1) * 0.9)
    local high = at(UIParent:GetHeight() - 40, (hadWide or 100) + 4, (hadScale or 1) * 0.9)
    check(wide == 1 and scaled == 1 and high == 1,
        ("of another width %d, of another scale %d, and where it opens another way %d: each laid out anew once")
        :format(wide, scaled, high))
    -- as before this
    host.cx, host.cy, host.w, host.scale = hadX, hadY, hadWide, hadScale
    F.Apply()
    for _ = 1, 3 do flushAll() end
end

print("the first-install window's Optional setup opens with the keybind and click rows")
do
    -- Action settings at the top of the optional setup.
    local F, A = NS.Flyouts, NS.Arrange
    W.combat, W.guard = false, nil
    for _, key in ipairs({ "clickLeft", "clickRight", "clickMiddle" }) do F.SetClick(key, F.CLICK_KEYS[key]) end
    for key in pairs(F.MOD_OF) do
        if F.MOD_BASE[key] ~= "keyShown" then F.SetClick(key, "same") end
    end
    F.SetKeyShown(false)
    NS.ProfileUI.Build()
    local page = NS.ProfileUI.panel.arrange
    NS.Welcome.Show()
    local up = NS.Welcome.Frame()
    local function row(drop, label)
        for _, one in ipairs(drop.rows) do
            if one.label == label then return one end
        end
    end
    local order, placed = {}, true
    for i, key in ipairs({ "modifier", "keyShown", "clickLeft", "clickRight", "clickMiddle" }) do
        local drop, label, reset = up.clicks[key], up.clickLabels[key], up.resets[key]
        order[i] = label and label.text or "?"
        placed = placed and drop ~= nil and drop.point[2] == up.clicksHead
            and (key == "modifier" or (reset ~= nil and reset.point[2] == drop and not reset:IsEnabled()))
    end
    -- the key picked there, its rows are for it, on the settings page too
    row(up.clicks.modifier, "Alt").pick()
    local with = up.clickLabels.clickLeft.text
    row(up.clicks.modifier, "None").pick()
    placed = placed and with == "Alt + Left-click action:" and up.clickLabels.clickLeft.text == "Left-click action:"
    local words = table.concat(order, " | ")
    check(up.clicksHead.text == "Keybind and clicks on a flyout's button" and up.clicksHead.point[2] == up.each
        and up.closingHead.point[2] == up.clicksHead and placed and up.optional.h >= 5 * A.CLICK_STEP
        and words == "Modifier: | Keybind action: | Left-click action: | Right-click action: | Middle-click action:"
        and up.clicks.modifier.Text.text == "None",
        "first of what Optional setup opens: the heading and the five rows of the settings page, each with its reset "
        .. "button grayed as shipped, and the opening and closing settings under them: " .. words)
    -- a pick there is the setting at once, and the settings page shows it; its reset button gives it back
    row(up.clicks.clickLeft, "Casts the ability shown").pick()
    local set, there, here = F.Click(nil, "clickLeft"), page.clicks.clickLeft.Text.text, up.clicks.clickLeft.Text.text
    local armed = up.resets.clickLeft:IsEnabled() and page.resets.clickLeft:IsEnabled()
    up.resets.clickLeft.scripts.OnClick(up.resets.clickLeft)
    check(set == "cast" and there == "Casts the ability shown" and here == "Casts the ability shown" and armed
        and F.Click(nil, "clickLeft") == "open" and up.clicks.clickLeft.Text.text == "Opens the flyout"
        and page.clicks.clickLeft.Text.text == "Opens the flyout" and not up.resets.clickLeft:IsEnabled(),
        ("a pick there is the setting at once (%s), shown on the settings page too (%s); its reset button gives the "
        .. "row back what it ships with"):format(tostring(set), tostring(there)))
    -- and one picked on the settings page shows there: the keybind's row, and the line that names the click for a
    -- flyout's window
    row(page.clicks.keyShown, "Casts the ability shown").pick()
    local keyThere = up.clicks.keyShown.Text.text
    row(up.clicks.keyShown, "Opens the flyout").pick()
    local keyBack = not F.KeyShown() and page.clicks.keyShown.Text.text == "Opens the flyout"
    row(page.clicks.clickRight, "Opens the flyout").pick()
    row(page.clicks.clickMiddle, "Opens the editor").pick()
    local eachMoved = up.each.text
    F.SetClick("clickRight", "win")
    F.SetClick("clickMiddle", "open")
    A.Refresh()
    check(keyThere == "Casts the ability shown" and keyBack
        and eachMoved:find("by middle-clicking their flyout button", 1, true) ~= nil
        and up.each.text:find("by right-clicking their flyout button", 1, true) ~= nil
        and up.clicks.clickRight.Text.text == "Opens the editor",
        "one picked on the settings page shows in the window's rows, and its line names the click for a flyout's "
        .. "window as it is set: " .. tostring(eachMoved))
    NS.Welcome.Hide()
end

print("a keybind or click row's tooltip says what its choice does, and nothing else")
do
    -- A row's tooltip explains only the value chosen.
    local F, A, I = NS.Flyouts, NS.Arrange, NS.Icon
    W.combat, W.guard = false, nil
    for _, key in ipairs({ "clickLeft", "clickRight", "clickMiddle" }) do F.SetClick(key, F.CLICK_KEYS[key]) end
    for key in pairs(F.MOD_OF) do
        if F.MOD_BASE[key] ~= "keyShown" then F.SetClick(key, "same") end
    end
    F.SetKeyShown(false)
    NS.ProfileUI.Build()
    local page = NS.ProfileUI.panel.arrange
    A.Refresh()
    local function tipOf(frame)
        W.tipLines = nil
        frame.scripts.OnEnter(frame)
        local lines = {}
        for n, line in ipairs(W.tipLines or {}) do lines[n] = line[1] end
        if frame.scripts.OnLeave then frame.scripts.OnLeave(frame) end
        return table.concat(lines, " | ")
    end
    local win = "Right-clicking a flyout's bar button opens the editor, where its icon, name, and own "
        .. "settings are set."
    local general = tipOf(page.clicks.clickRight)
    F.SetClick("clickRight", "cast")
    A.Refresh()
    local cast = tipOf(page.clicks.clickRight)
    F.SetClick("clickRight", "win")
    A.Refresh()
    check(general == win and cast == "Right-clicking a flyout's bar button casts the ability it shows, without opening "
        .. "the flyout.",
        ("General page: the right-click row says what its choice does, one line: %s; another choice, another line: %s")
        :format(general, cast))
    local keyOpen = tipOf(page.clicks.keyShown)
    F.SetKeyShown(true)
    A.Refresh()
    local keyCast = tipOf(page.clicks.keyShown)
    F.SetKeyShown(false)
    -- with a key held: what that does, that Ctrl goes first, and whom the game's own key for it casts on
    local function pickMod(label)
        for _, one in ipairs(page.modifier.rows) do
            if one.label == label or one.label == label .. " (in use)" then one.pick() end
        end
    end
    pickMod("Shift")
    local heldNone, keyNone = tipOf(page.clicks.clickLeft), tipOf(page.clicks.keyShown)
    F.SetClick("clickLeftShift", "win")
    F.SetKeyMod("Shift", "open")
    local heldOne, keyHeld = tipOf(page.clicks.clickLeft), tipOf(page.clicks.keyShown)
    local modified = GetModifiedClick
    GetModifiedClick = function(action) return action == "FOCUSCAST" and "SHIFT" or "NONE" end
    F.SetClick("clickLeftShift", "cast")
    local heldCast = tipOf(page.clicks.clickLeft)
    GetModifiedClick = modified
    F.SetClick("clickLeftShift", "same")
    F.SetKeyMod("Shift", "same")
    pickMod("None")
    local last = "With more than one held, Ctrl goes before Alt, and Alt before Shift."
    check(keyOpen == "Pressing a flyout's keybind opens the flyout."
        and keyCast == "Pressing a flyout's keybind casts the ability its bar button shows, without opening the flyout."
        and heldNone == "Shift-left-clicking a flyout's bar button does the same as the click alone."
        and keyNone == "A flyout's keybind with Shift held is not the flyout's: it does what it is bound to."
        and heldOne == "Shift-left-clicking a flyout's bar button opens the editor, where its icon, name, and "
            .. "own settings are set. | " .. last
        and keyHeld == "Pressing a flyout's keybind with Shift held opens the flyout. | The flyout has that key "
            .. "combination, over anything else it is bound to."
        and heldCast == "Shift-left-clicking a flyout's bar button casts the ability it shows, without opening the "
            .. "flyout. | " .. last .. " | Shift is the game's Focus Cast key, so this casts at your focus.",
        ("the keybind row (%s; %s), and with Shift picked (%s; %s; %s; %s)"):format(keyOpen, keyCast, heldNone, keyNone,
        heldOne, heldCast))
    -- the first-install window: the row's name over the same line
    NS.Welcome.Show()
    local up = NS.Welcome.Frame()
    local welcome = tipOf(up.clicks.clickRight)
    NS.Welcome.Hide()
    check(welcome == "Right-click action | " .. win, "first-install window: the row's name, then that line: " .. welcome)
    -- a flyout's own window: its own choice, or what "Default" gives it; out of use, only why
    if not F.At("ActionButton1") then stack("ActionButton1", 501) end
    for _ = 1, 4 do flushAll() end
    local flyout = F.At("ActionButton1")
    I.Open(flyout)
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    local rows = I.advanced.sets
    local defaulted = tipOf(rows.clickRight)
    F.SetSets(flyout, { clickRight = "none" })
    local own = tipOf(rows.clickRight)
    F.SetSets(flyout, { clickRight = F.DEFAULT })
    local wheelOff = tipOf(rows.wheel)
    F.SetShowsLast(flyout, true)
    F.SetSets(flyout, { wheel = true })
    local wheelOn = tipOf(rows.wheel)
    F.SetSets(flyout, { wheel = F.DEFAULT })
    F.SetShowsLast(flyout, nil)
    local held = tipOf(rows.clickLeftShift)
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    check(defaulted:find("Right-click action | " .. win, 1, true) == 1 and own:find("Right-clicking a flyout's bar "
        .. "button does nothing.", 1, true) ~= nil
        and wheelOn:find("Mouse wheel action | Scrolling on a flyout's bar button changes the ability it shows", 1, true) == 1
        and wheelOff:find("Mouse wheel action | Only for a flyout whose button shows the last used ability.", 1, true) == 1
        and held:find("Shift + Left-click action | Shift-left-clicking a flyout's bar button does the same as the click "
            .. "alone.", 1, true) == 1
        and not (defaulted .. own .. held):find("opens its window (where", 1, true),
        ("a flyout's window: as Default gives it (%s); its own (%s); the wheel on (%s), and out of use (%s); "
        .. "modifier clicks (%s)"):format(defaulted, own, wheelOn, wheelOff, held))
end

print("a client without the settings list's toggle art has the plus and minus buttons beside \"Optional setup\"")
do
    -- A client without the toggle art (TBC Anniversary) gets the template's plus and minus.
    local Welcome = NS.Welcome
    local known = C_Texture.GetAtlasInfo
    C_Texture.GetAtlasInfo = function(atlas)
        if tostring(atlas):find("^common%-button%-dropdown") then return nil end
        return known(atlas)
    end
    Welcome.Show()
    local up = Welcome.Frame()
    local toggle = up.setup.toggle
    local shut, shutDown = toggle:GetNormalTexture().texture, toggle:GetPushedTexture().texture
    Welcome.Setup(true)
    local open, openDown = toggle:GetNormalTexture().texture, toggle:GetPushedTexture().texture
    Welcome.Setup(false)
    C_Texture.GetAtlasInfo = known
    Welcome.Setup(false)
    local atlas = toggle:GetNormalTexture().texture
    Welcome.Hide()
    check(shut == "Interface\\Buttons\\UI-PlusButton-Up" and shutDown == "Interface\\Buttons\\UI-PlusButton-Down"
        and open == "Interface\\Buttons\\UI-MinusButton-Up" and openDown == "Interface\\Buttons\\UI-MinusButton-Down"
        and atlas == "common-button-dropdown-closed",
        ("shut a plus (%s), open a minus (%s); with the art there, the game's own (%s)"):format(tostring(shut),
        tostring(open), tostring(atlas)))
end

print("the addon's row in the game's options list, on a client with no art for its toggle: a plus shut, a minus open")
do
    boot()
    flushAll()
    local UI, files = NS.ProfileUI, NS.Welcome.TOGGLE_FILE
    local category = NS.OptionsCategory
    local function listRow(of)
        local row = { Toggle = CreateFrame("Button", nil, UIParent) }
        function row:GetElementData() return { data = { category = self.of } } end
        row.of = of
        -- (the game's own minus, as its template has it)
        row.Toggle:SetNormalTexture("Interface\\Buttons\\UI-MinusButton-UP")
        return row
    end
    local other = { IsExpanded = function() return false end }
    local mine, theirs, plainRow = listRow(category), listRow(other), { GetElementData = function() return {} end }
    local rows = { plainRow, mine, theirs }
    local list = SettingsPanel.CategoryList
    SettingsPanel.CategoryList = { ScrollBox = { ForEachFrame = function(_, fn)
        for _, row in ipairs(rows) do fn(row) end
    end } }
    local function art(row) return row.Toggle:GetNormalTexture().texture end
    local with = not UI.ListPlain()
    W.noArt = "common-button-dropdown-closed"
    local without = UI.ListPlain()
    category:SetExpanded(false)
    UI.ListToggle()
    local shut, shutDown, left = art(mine), mine.Toggle:GetPushedTexture().texture, art(theirs)
    category:SetExpanded(true)
    UI.ListToggle()
    local open = art(mine)
    -- the game draws its own over it as the list is made anew: set again at the next look
    mine.Toggle:SetNormalTexture("Interface\\Buttons\\UI-MinusButton-UP")
    category:SetExpanded(false)
    UI.ListToggle()
    local again = art(mine)
    -- the game gives the row to another addon: that one gets the game's minus back
    mine.of = other
    UI.ListToggle()
    local given = art(mine)
    W.noArt = nil
    SettingsPanel.CategoryList = list
    category:SetExpanded(false)
    check(with and without and shut == files.closed and shutDown == files.closedDown and open == files.open
        and again == files.closed and left == "Interface\\Buttons\\UI-MinusButton-UP" and given == files.open,
        ("asked only where the client lacks the art (%s, %s); shut a plus (%s), open a minus (%s), a plus again after "
        .. "the game drew over it (%s); another addon's row is left alone (%s), and a row given to another gets the "
        .. "minus back (%s)"):format(tostring(with), tostring(without), tostring(shut), tostring(open), tostring(again),
        tostring(left), tostring(given)))
end

print("a flyout's window on a client of the classic kind: no error, the game's list its full size, classic side tabs")
do
    -- TBC Anniversary's window: no UpdateStateFromCursorType (OnEvent shows parts), no list size,
    -- and no RightSideTabTemplate (its spellbook uses SpellBookSkillLineTabTemplate).
    local mixin = IconSelectorPopupFrameTemplateMixin
    local update, onEvent = mixin.UpdateStateFromCursorType, mixin.OnEvent
    mixin.UpdateStateFromCursorType = nil
    mixin.OnEvent = function(self, event)
        if event == "CURSOR_CHANGED" then
            local kind = GetCursorInfo()
            local carried = kind == "item" or kind == "spell" or kind == "macro" or kind == "mount"
            self.BorderBox.IconDragArea:SetShown(carried)
            self.BorderBox.IconSelectionText:SetShown(not carried)
            self.BorderBox.IconTypeDropdown:SetShown(not carried)
            self.IconSelector:SetShown(not carried)
        end
        if event == "GLOBAL_MOUSE_UP" then self:SetIconFromMouse() end
    end
    ValidIconSelectorCursorTypes = { "item", "spell", "macro", "mount" }
    -- its spellbook: no skill lines to ask for; tabs, read by the game's older calls
    local lines, lineInfo, bookItem = C_SpellBook.GetNumSpellBookSkillLines, C_SpellBook.GetSpellBookSkillLineInfo,
        C_SpellBook.GetSpellBookItemInfo
    C_SpellBook.GetNumSpellBookSkillLines, C_SpellBook.GetSpellBookSkillLineInfo = nil, nil
    C_SpellBook.GetSpellBookItemInfo = nil
    GetNumSpellTabs = function() return 2 end
    GetSpellTabInfo = function(tab) return "Tab " .. tab, 1, (tab - 1) * 3, 3 end
    GetSpellBookItemName = function(slot, kind)
        if kind == "spell" then return "Old Spell " .. slot, "Rank 1", 700 + slot end
    end
    GetSpellBookItemTexture = function(slot, kind) return kind == "spell" and 700 + slot or nil end
    boot()
    flushAll()
    -- (after the login: a new session starts the test client's world afresh)
    W.noTemplate = { RightSideTabTemplate = true }
    local F, I = NS.Flyouts, NS.Icon
    if not F.At("ActionButton1") then stack("ActionButton1", 501) end
    for _ = 1, 4 do flushAll() end
    local flyout = F.At("ActionButton1")
    local errors = #W.errors
    local opened, err = pcall(I.Open, flyout)
    local popup = W.frames.FallensFlyoutsIconPopup
    local list = popup and popup.IconSelector
    local found = popup and I.Search("old spell 5")
    local spell = found == 1 and list.get(1) == 705
    local far = popup and I.Search("old spell 6") == 1 and list.get(1) == 706
    if popup then I.Search("") end
    check(spell and far, "its search finds a spell by name in the classic spellbook's tabs, the last place of the "
        .. "last tab too (" .. tostring(found) .. ")")
    local tab1, tab2 = I.tabs and I.tabs[1], I.tabs and I.tabs[2]
    local tabbed = tab1 ~= nil and tab2 ~= nil and tab1.tabTemplate == "SpellBookSkillLineTabTemplate"
        and tab2.tabTemplate == "SpellBookSkillLineTabTemplate" and tab1:IsShown() and tab2:IsShown()
        and tab1:GetChecked() == true and tab2:GetChecked() ~= true
    -- the second tab turns the window to its own settings, and a cursor change leaves them up
    if tab2 then tab2.scripts.OnClick(tab2, "LeftButton") end
    local advanced = I.advanced and I.advanced:IsShown()
    W.cursor = { "spell", 7, "spell", 501, 501 }
    fire("CURSOR_CHANGED")
    local stays = I.advanced and I.advanced:IsShown() and not list:IsShown()
    W.cursor = nil
    fire("CURSOR_CHANGED")
    if tab1 then tab1.scripts.OnClick(tab1, "LeftButton") end
    local back = list:IsShown() and not I.advanced:IsShown() and tab1:GetChecked() == true
    if popup then popup:CancelButton_OnClick() end
    check(opened and #W.errors == errors and list ~= nil and list:GetWidth() == 494 and list:GetHeight() > 300
        and tabbed and advanced and stays and back,
        ("opened with no error (%s), the list %sx%s, the classic spellbook's side tabs shown (%s); the second tab "
        .. "turns it to its settings (%s), which a cursor change leaves up (%s); the first turns it back (%s)"):format(
        tostring(err or "none"), tostring(list and list:GetWidth()), tostring(list and list:GetHeight()),
        tostring(tab1 and tab1.tabTemplate), tostring(advanced), tostring(stays), tostring(back)))
    -- as before this
    mixin.UpdateStateFromCursorType, mixin.OnEvent = update, onEvent
    C_SpellBook.GetNumSpellBookSkillLines, C_SpellBook.GetSpellBookSkillLineInfo = lines, lineInfo
    C_SpellBook.GetSpellBookItemInfo = bookItem
    GetNumSpellTabs, GetSpellTabInfo, GetSpellBookItemName, GetSpellBookItemTexture = nil, nil, nil, nil
    W.noTemplate = nil
    boot()
    flushAll()
end

-- (file-wide: the ring test near the end starts from it too)
local KEEP_BIND = {}
do
-- the same start for the two below: a flyout of three on button 9, none open, nothing carried, the settings as shipped
function KEEP_BIND.Start()
    local F = NS.Flyouts
    W.placed = W.placed or {}
    W.base["9"] = "ACTIONBUTTON9"
    W.combat = false
    W.cursor = nil
    fire("CURSOR_CHANGED")
    fire("ACTIONBAR_HIDEGRID")
    local all = F.List()
    offBars(all)
    W.placed[9] = 9801
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    F.Apply()
    rebound()
    for _ = 1, 4 do flushAll() end
    for _, id in ipairs({ 9802, 9803 }) do stack("ActionButton9", id) end
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    rebound()
    for _ = 1, 4 do flushAll() end
    return F.At("ActionButton9")
end
function KEEP_BIND.Fight(on)
    if on then
        W.guard = true
        fire("PLAYER_REGEN_DISABLED")
        W.combat = true
        flushAll()
    else
        W.combat = false
        fire("PLAYER_REGEN_ENABLED")
        for _ = 1, 6 do flushAll() end
        W.guard = nil
    end
end
-- whether a key is an icon's of this flyout while it is open
function KEEP_BIND.Icons(unit, key)
    return GetBindingAction(key, true):find("FallensFlyoutsEntry" .. unit.index .. "_", 1, true) ~= nil
end

print("with \"Keep a flyout open after casting from it\" on, a cast leaves it open with its keys, by key, by the mouse, "
    .. "with its key held and in a fight; its key shuts it")
do
    -- Keep a flyout open after casting.
    local F = NS.Flyouts
    local flyout, unit = KEEP_BIND.Start()
    check(flyout ~= nil and not F.Keep() and root().attrs["keep" .. unit.index] == nil,
        "off as shipped: the combat code is told nothing of it")
    tap("9")
    local casts = #W.casts
    tap("2")
    check(#W.casts == casts + 1 and not unit.menu:IsShown() and not KEEP_BIND.Icons(unit, "2"),
        "off, a cast from it shuts it and gives its keys back")
    -- turned on from its box on the General page
    NS.ProfileUI.Build()
    local w = NS.ProfileUI.panel.arrange
    w.keep.checked = true
    w.keep.scripts.OnClick(w.keep)
    check(F.Keep() and w.keep:GetChecked() and root().attrs["keep" .. unit.index] == true
        and w.keep.point[2] == w.closing and w.keep.words.text == "Keep a flyout open after casting from it",
        "ticked under Opening and closing a flyout, it is on, and the combat code is told so for each flyout")
    for _, fight in ipairs({ false, true }) do
        flyout, unit = F.At("ActionButton9")
        if fight then KEEP_BIND.Fight(true) end
        tap("9")
        casts = #W.casts
        tap("2")
        local byKey = #W.casts == casts + 1 and unit.menu:IsShown() and KEEP_BIND.Icons(unit, "3")
        mouse(entry(unit.index, 3))
        local byMouse = #W.casts == casts + 2 and unit.menu:IsShown() and KEEP_BIND.Icons(unit, "2")
        tap("9")
        local shut = not unit.menu:IsShown() and not KEEP_BIND.Icons(unit, "2")
        check(byKey and byMouse and shut, ("%s a cast by its key and one by the mouse each leave it open with its "
            .. "keys its icons'; its own key shuts it (%s, %s, %s)"):format(fight and "in a fight" or "out of a fight",
            tostring(byKey), tostring(byMouse), tostring(shut)))
        if fight then KEEP_BIND.Fight(false) end
    end
    -- Kept open by every click unless one closing click is picked, shown only while ticked;
    -- that click casts and shuts, in a fight too, as the tooltips say; keys keep it open either way.
    local function rightClick(icon)
        click(icon, true, "RightButton")
        click(icon, false, "RightButton")
    end
    local except = w.keepExcept
    check(except:IsShown() and except.label.text == "Except a cast by:" and #except.rows == 3
        and except.rows[1].label == "None" and except.rows[1].on() and except.row.point[2] == w.keep
        and except.row.point[1] == "TOPLEFT" and except.row.point[3] == "BOTTOMLEFT",
        "under the box, while it is ticked: Except a cast by, None picked")
    flyout, unit = F.At("ActionButton9")
    tap("9")
    casts = #W.casts
    rightClick(entry(unit.index, 3))
    check(#W.casts == casts + 1 and unit.menu:IsShown(), "with None, a right-click casts and it stays open, as before")
    tap("9")
    for _, row in ipairs(except.rows) do
        if row.data == "RightCloses" then row.pick() end
    end
    check(F.Keep() == "RightCloses" and root().attrs["keep" .. unit.index] == "RightCloses" and except.rows[2].on(),
        "Right-click picked: the setting and the secure code have it")
    for _, fight in ipairs({ false, true }) do
        flyout, unit = F.At("ActionButton9")
        if fight then KEEP_BIND.Fight(true) end
        tap("9")
        casts = #W.casts
        mouse(entry(unit.index, 2))
        tap("3")
        local kept = #W.casts == casts + 2 and unit.menu:IsShown()
        rightClick(entry(unit.index, 3))
        check(kept and #W.casts == casts + 3 and not unit.menu:IsShown() and not KEEP_BIND.Icons(unit, "2"),
            ("%s a left-click and a key keep it open, and a right-click casts and shuts it")
                :format(fight and "in a fight" or "out of a fight"))
        if fight then KEEP_BIND.Fight(false) end
    end
    flyout, unit = F.At("ActionButton9")
    tap("9")
    local icon = entry(unit.index, 3)
    W.tipLines = nil
    icon.scripts.OnEnter(icon)
    local says = false
    for _, line in ipairs(W.tipLines or {}) do says = says or line[1] == "Right-click to cast it and close the flyout." end
    icon.scripts.OnLeave(icon)
    tap("ESCAPE")
    check(says, "an icon's tooltip says a right-click casts it and closes the flyout")
    -- the other way round, for this flyout alone in its window: a left-click shuts it, a right-click keeps it open
    check(F.SetSets(flyout, { keep = "LeftCloses" }) and root().attrs["keep" .. unit.index] == "LeftCloses",
        "for this flyout alone, a left-click shuts it")
    tap("9")
    casts = #W.casts
    rightClick(entry(unit.index, 3))
    local stays = unit.menu:IsShown()
    mouse(entry(unit.index, 2))
    check(stays and #W.casts == casts + 2 and not unit.menu:IsShown(), "a right-click keeps it open, a left-click "
        .. "casts and shuts it")
    F.SetSets(flyout, { keep = F.DEFAULT })
    for _, row in ipairs(except.rows) do
        if row.data == true then row.pick() end
    end
    -- its key held: a cast while it is down, and let go, it stays open
    flyout, unit = F.At("ActionButton9")
    press("9")
    casts = #W.casts
    tap("2")
    release("9")
    local held = #W.casts == casts + 1 and unit.menu:IsShown() and KEEP_BIND.Icons(unit, "2")
    tap("9")
    check(held and not unit.menu:IsShown(), "its key held, a cast from it and the key let go leave it open; pressed "
        .. "again, it shuts")
    -- with "Press a flyout's key again for the last one used" on too: its key pressed again casts the one just cast,
    -- and it stays open; Escape shuts it
    F.SetTwice(true)
    tap("9")
    tap("2")
    mouse(entry(unit.index, 3))
    local third = W.casts[#W.casts]
    casts = #W.casts
    tap("9")
    local again = #W.casts == casts + 1 and W.casts[#W.casts] == third and unit.menu:IsShown()
    tap("ESCAPE")
    check(again and not unit.menu:IsShown(), "with its key pressed again for the last one used, that casts the one "
        .. "just cast and it stays open; Escape shuts it: " .. tostring(third) .. ", " .. tostring(W.casts[#W.casts]))
    F.SetTwice(false)
    -- off for this flyout alone, in its window
    check(F.SetSets(flyout, { keep = false }) and root().attrs["keep" .. unit.index] == nil and not F.Keep(flyout),
        "off for this flyout alone, the combat code is told so for it")
    tap("9")
    casts = #W.casts
    tap("2")
    check(#W.casts == casts + 1 and not unit.menu:IsShown(), "and a cast from it shuts it again")
    F.SetSets(flyout, { keep = F.DEFAULT })
    w.keep.checked = false
    w.keep.scripts.OnClick(w.keep)
    check(not F.Keep() and root().attrs["keep" .. unit.index] == nil and not w.keepExcept:IsShown()
        and not w.keepExcept.back:IsShown() and not w.keepExcept.forward:IsShown(),
        "unticked, it is off again, and the click that shuts it is not shown, nor its step arrows")
end

print("with \"Automatically keybind flyouts\" off, an open flyout's icons take no keys, a controller's buttons still "
    .. "pick them, and their keys are grayed where they are set")
do
    -- Automatically keybind flyouts, on by default.
    local F = NS.Flyouts
    local flyout, unit = KEEP_BIND.Start()
    local function keys(only)
        local out = {}
        for k = 1, root().attrs["pkeys" .. unit.index] or 0 do
            local key = root().attrs["pkey" .. unit.index .. "_" .. k]
            local pad = key:find("PAD", 1, true) ~= nil
            if (only == "pad") == pad then out[#out + 1] = key end
        end
        return out
    end
    check(F.Bind() and #keys("key") > 0 and #keys("pad") > 0, "on as shipped: its icons take keys and pad buttons")
    NS.ProfileUI.Build()
    NS.KeysUI.Build()
    NS.Arrange.Refresh()
    local w = NS.KeysUI.panel.arrange
    w.bind.checked = false
    w.bind.scripts.OnClick(w.bind)
    flyout, unit = F.At("ActionButton9")
    check(not F.Bind() and not w.bind:GetChecked() and #keys("key") == 0 and #keys("pad") > 0,
        "unticked on the Keybindings page: its icons are given no keys, only a controller's buttons")
    for _, fight in ipairs({ false, true }) do
        if fight then KEEP_BIND.Fight(true) end
        tap("9")
        local open = unit.menu:IsShown()
        local game = GetBindingAction("2", true) == "ACTIONBUTTON2" and not KEEP_BIND.Icons(unit, "2")
        local label = entry(unit.index, 2).key.text
        local casts = #W.casts
        tap("2")
        local own = W.casts[#W.casts] == "bar:ACTIONBUTTON2" and #W.casts == casts + 1 and unit.menu:IsShown()
        local picks = KEEP_BIND.Icons(unit, keys("pad")[1] or "none")
        tap("9")
        check(open and game and label == "" and own and picks and not unit.menu:IsShown(),
            ("%s it opens with its key, 2 stays the bar's own and does what it does with the flyout open, its icon "
            .. "shows no key, a pad button still picks, and its key shuts it (%s, %s, %q, %s, %s)"):format(
            fight and "in a fight" or "out of a fight", tostring(open), tostring(game), tostring(label), tostring(own),
            tostring(picks)))
        if fight then KEEP_BIND.Fight(false) end
    end
    -- With no flyout taking keys, what they are for is not on the Keybindings page: the words over the list, Show keys,
    -- the default binds and this flyout's bar; the box stands under the heading alone. In its window, the row of keys
    -- on its icons and its icons' keys are not there either.
    NS.Arrange.Refresh()
    local function barOf(of)
        for _, one in ipairs(w.banners) do
            if one:IsShown() and one.flyout == of then return one end
        end
    end
    local gone = barOf(flyout) == nil and not w.every:IsShown() and not w.split:IsShown() and not w.keysShow:IsShown()
        and not w.keysNote:IsShown() and w.bind.points[1][2] == w.keysHead and w.keysWait.points[1][2] == w.bind
    check(gone, "on the Keybindings page its keys, the default binds, Show keys and the words over them are not there, "
        .. "the box under the heading alone")
    NS.Icon.Open(flyout)
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    local adv = NS.Icon.advanced
    local hidden = not adv.keys[1]:IsShown() and not adv.keysHead:IsShown() and not adv.labels.keys:IsShown()
        and not adv.sets.keys:IsShown() and adv.keysWait.text == ""
    -- on for this flyout alone, from its window's row
    local bindRow = adv.sets.bind
    check(hidden and bindRow ~= nil and bindRow:IsShown() and adv.labels.bind.text == "Automatic keybinds:",
        "in its window its icons' keys and the row of keys on them are not there, and it has a row of its own for the "
        .. "setting")
    NS.Icon.PickSet({ spec = NS.Icon.SET_SPECS[9], value = true })
    flyout, unit = F.At("ActionButton9")
    tap("9")
    local back = KEEP_BIND.Icons(unit, "2") and #keys("key") > 0 and entry(unit.index, 2).key.text == "2"
    tap("9")
    local inWindow = adv.keys[1]:IsShown() and adv.keys[1]:IsEnabled() and adv.keysHead:IsShown()
        and adv.sets.keys:IsShown()
    NS.Arrange.Refresh()
    if not NS.Arrange.KeysOpen(flyout) then NS.Arrange.KeysToggle(flyout) end
    local banner = barOf(flyout)
    local row = banner and banner.rows[1]
    check(NS.Icon.SET_SPECS[9].key == "bind" and F.Bind(flyout) and back and inWindow and row ~= nil
        and row.key:IsEnabled() and row.key.warn == nil and w.keysShow:IsShown() and w.every:IsShown()
        and w.keysNote:IsShown() and w.bind.points[1][2] == w.keysNote,
        "on for this flyout alone, its icons take their keys again, shown on them, and its keys are there again in "
        .. "its window and on the Keybindings page, with Show keys and the default binds")
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    F.SetSets(flyout, { bind = F.DEFAULT })
    w.bind.checked = true
    w.bind.scripts.OnClick(w.bind)
    flyout, unit = F.At("ActionButton9")
    check(F.Bind() and #keys("key") > 0, "ticked again, every flyout's icons take keys")
end
print("a bar button showing an equipped item from its flyout has the game's green border, whatever its slot holds, "
    .. "and an open flyout's equipped items have it too")
do
    -- The green equipped border follows the shown icon.
    local F = NS.Flyouts
    local flyout, unit = KEEP_BIND.Start()
    local bar = W.frames.ActionButton9
    local border = bar.Border
    -- the game's own drawing of a bar button's border, for what its slot holds (ActionButton.lua, Update)
    local function game()
        if C_ActionBar.IsEquippedAction(bar.action) then
            border:SetVertexColor(0, 1.0, 0, 0.5)
            border:Show()
        else
            border:Hide()
        end
    end
    local function green()
        local r, g, b, a = border:GetVertexColor()
        return border:IsShown() and r == 0 and g == 1 and b == 0 and a == 0.5
    end
    local function shows(one)
        flyout.last = one
        F.Face(unit)
        drawn()
    end
    local function told(event)
        fire(event)
        for _ = 1, 2 do flushAll() end
        drawn()
    end
    -- the open flyout's icons with the border, by what each holds
    local function icons()
        local on = {}
        for _, frame in ipairs(unit.entries) do
            if frame.entry and frame:IsShown() and frame.worn:IsShown() then on[#on + 1] = tostring(frame.entry.id) end
        end
        table.sort(on)
        return table.concat(on, " ")
    end
    local hadMacros, hadItem = W.macros, W.macroItem
    W.worn, W.gearSets = { [7101] = true }, { { id = 3, name = "Tank", icon = 135, equipped = true } }
    -- gear, which the item calls say is unusable
    W.wearable = { [7101] = true, [7102] = true }
    W.macros, W.macroItem = { Trinket = { 135, "/use 13" } }, { ["/use 13"] = 7101 }
    fire("UPDATE_MACROS")
    local worn, spare = { kind = "item", id = 7101 }, { kind = "item", id = 7102 }
    local macro, gear = { kind = "macro", id = "Trinket", text = "/use 13" }, { kind = "equipmentset", id = "Tank" }
    for _, one in ipairs({ worn, spare, macro, gear }) do flyout.entries[#flyout.entries + 1] = one end
    flyout.showLast = true
    F.Apply()
    for _ = 1, 4 do flushAll() end
    flyout, unit = F.At("ActionButton9")
    game()
    local got = {}
    -- it shows the worn item, its slot holding a spell: the border
    shows(worn)
    got[#got + 1] = tostring(green())
    -- the game draws the button for its slot, and hides it: shown again at once
    game()
    got[#got + 1] = tostring(green())
    -- it shows an item not worn: none, and the game showing it does not keep it
    shows(spare)
    local spareClear = unit.faceClear
    got[#got + 1] = tostring(border:IsShown())
    border:SetVertexColor(0, 1.0, 0, 0.5)
    border:Show()
    got[#got + 1] = tostring(border:IsShown())
    check(table.concat(got, " ") == "true true false false",
        "it has the border while it shows a worn item, its slot holding a spell, and none while it shows one not worn, "
        .. "whatever the game draws for its slot: " .. table.concat(got, " "))
    -- that one put on and the other taken off: the border at the game's word that what is worn changed
    W.worn = { [7102] = true }
    told("PLAYER_EQUIPMENT_CHANGED")
    local putOn = green()
    W.worn = {}
    told("PLAYER_EQUIPMENT_CHANGED")
    local takenOff = not border:IsShown()
    W.worn = { [7101] = true }
    told("PLAYER_EQUIPMENT_CHANGED")
    check(putOn and takenOff, "it shows the border when the item it shows is put on, and takes it away when that "
        .. "item is taken off")
    -- a macro by the item it uses; a gear set none, though it is on, as the game's bar gives a set none
    shows(macro)
    local byMacro = green()
    shows(gear)
    local bySet = border:IsShown()
    check(byMacro and not bySet, "a macro using a worn item has it; a gear set has none though it is on, as the "
        .. "game's bar gives a set none")
    -- a bar addon's own green is kept, and none is drawn while the border is the game's to draw
    border:Hide()
    border:SetVertexColor(0, 1.0, 0, 0.35)
    shows(worn)
    local _, _, _, alpha = border:GetVertexColor()
    check(border:IsShown() and alpha == 0.35, "it keeps the green its bar gives the border: " .. tostring(alpha))
    border:SetVertexColor(0, 1.0, 0, 0.5)
    -- its own ability shown again (no last one used shown): the border is given back, the game's for its slot
    local ask = C_ActionBar.IsEquippedAction
    C_ActionBar.IsEquippedAction = function() return true end
    flyout.showLast = false
    F.Face(unit)
    drawn()
    local back = green()
    C_ActionBar.IsEquippedAction = ask
    border:Hide()
    local theirs = not border:IsShown()
    flyout.showLast = true
    check(back and theirs, "showing its own again, the border is given back as the game has it for its slot, and the "
        .. "game hides it at will")
    -- in a fight too
    shows(worn)
    KEEP_BIND.Fight(true)
    W.worn = {}
    told("PLAYER_EQUIPMENT_CHANGED")
    local fightOff = not border:IsShown()
    W.worn = { [7101] = true }
    told("PLAYER_EQUIPMENT_CHANGED")
    local fightOn = green()
    KEEP_BIND.Fight(false)
    check(fightOff and fightOn, "in a fight too, the border follows the worn item it shows")
    -- an open flyout's icons: the worn item and the macro using it (the set, on, has none)
    flyout, unit = F.At("ActionButton9")
    tap("9")
    drawn()
    local open = F.Open() == unit
    local first = icons()
    W.worn = { [7102] = true }
    told("PLAYER_EQUIPMENT_CHANGED")
    local swapped = icons()
    local art = entry(unit.index, 1).worn
    -- Gear drawn in full color, as the bar draws equippable gear; on its button too.
    local bright = 0
    for _, frame in ipairs(unit.entries) do
        if frame.entry and frame.entry.kind == "item" and frame:IsShown() and frame.clear then bright = bright + 1 end
    end
    check(bright == 2 and spareClear == true, ("gear in an open flyout is drawn usable, as on the bars, worn or not "
        .. "(%d of 2), and on its button showing it (%s)"):format(bright, tostring(spareClear)))
    check(open and first == "7101 Trinket" and swapped == "7102" and art.atlas == NS.Art.WORN,
        ("an open flyout's icons have the game's border while what they hold is worn, as the bar gives it: %s, then "
        .. "the other item put on: %s"):format(first, swapped))
    -- as before this, for the dev driver's before and after: none on the icons, and the game's border for its slot
    F.WornOff(true)
    local offIcons = icons()
    tap("9")
    shows(spare)
    local offBar = not border:IsShown()
    F.WornOff(false)
    local onBar = green()
    check(offIcons == "" and offBar and onBar, "held off for the dev driver, the borders are as before; let go of, "
        .. "they follow what is shown again")
    W.worn, W.gearSets, W.macros, W.macroItem, W.wearable = nil, nil, hadMacros, hadItem, nil
    fire("UPDATE_MACROS")
    flyout.showLast = nil
    F.Apply()
    for _ = 1, 4 do flushAll() end
end

print("a bar button's own sweep and count, out of sight while it shows another icon, come back as they were when its "
    .. "flyout goes, however the flyouts changed hands in between")
do
    -- A flyout's last added icon taken off: the button's own sweep shows again.
    local F = NS.Flyouts
    local all = F.List()
    offBars(all)
    F.Apply()
    flushAll()
    local wasLast = F.ShowLast()
    F.SetShowLast(true)
    W.placed = W.placed or {}
    local buttons = { "ActionButton5", "ActionButton6", "ActionButton7" }
    for i, name in ipairs(buttons) do
        W.placed[4 + i] = 9100 + i * 10
        fire("ACTIONBAR_SLOT_CHANGED", 4 + i)
        flushAll()
        stack(name, 9101 + i * 10)
        flushAll()
        local flyout = F.At(name)
        flyout.last = { kind = "spell", id = 9101 + i * 10 }
    end
    F.Apply()
    flushAll()
    local function own(name) return W.frames[name].cooldown:GetAlpha() end
    local hidden = own("ActionButton5") == 0 and own("ActionButton6") == 0 and own("ActionButton7") == 0
    -- the first flyout goes: the other two change hands, each to the frames of the one before it
    F.TakeOff(select(2, F.At("ActionButton5")), 2)
    flushAll()
    local first = own("ActionButton5") == 1 and own("ActionButton6") == 0 and own("ActionButton7") == 0
    -- then the second
    F.TakeOff(select(2, F.At("ActionButton6")), 2)
    flushAll()
    local second = own("ActionButton6") == 1 and own("ActionButton7") == 0
    F.TakeOff(select(2, F.At("ActionButton7")), 2)
    flushAll()
    local third = own("ActionButton7") == 1
    F.SetShowLast(wasLast)
    check(hidden and first and second and third, ("each button's own sweep out of sight while it shows its last one "
        .. "used, and back whole as each flyout goes, the first of them and then the ones that changed hands (%s %s %s %s; "
        .. "%s %s %s)"):format(tostring(hidden), tostring(first), tostring(second), tostring(third),
        tostring(own("ActionButton5")), tostring(own("ActionButton6")), tostring(own("ActionButton7"))))
end
end

print("a session whose bars read otherwise all through it keeps every flyout")
do
    -- A session whose slots read otherwise (spec bars, late-filled bars) takes no flyout away.
    -- Each is kept, saved at logout, and back on its button once its ability returns.
    login("Player-1-0000000C")
    local FC = NS.Flyouts
    W.placed = W.placed or {}
    W.placed[9], W.placed[10] = 901, 931
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    flushAll()
    stack("ActionButton9", 902)
    stack("ActionButton10", 932)
    local function mains()
        local one, two = FC.At("ActionButton9"), FC.At("ActionButton10")
        return one and one.main.id, two and two.main.id
    end
    local function kept()
        local n = 0
        for _, flyout in ipairs(NS.Profiles.Library()) do
            if flyout.main and (flyout.main.id == 901 or flyout.main.id == 931) then n = n + 1 end
        end
        return n
    end
    local a, b = mains()
    check(a == 901 and b == 931, "two flyouts on the bars, on ActionButton9 and ActionButton10")
    -- the next session: from the login on, one slot holds another spell and the other nothing
    boot()
    FC = NS.Flyouts
    W.placed = W.placed or {}
    W.placed[9], W.placed[10] = 904, false
    for _ = 1, 4 do flushAll() end
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    for _ = 1, 4 do flushAll() end
    local waiting = 0
    for _, flyout in ipairs(FC.List()) do
        if FC.Lost(flyout) then waiting = waiting + 1 end
    end
    check(#FC.List() == 2 and waiting == 2 and kept() == 2,
        ("past the login's first seconds, both slots reading otherwise: both flyouts kept, waiting (%d on the bars, %d "
            .. "waiting, %d in Your Flyouts)"):format(#FC.List(), waiting, kept()))
    -- logged out so, and in again with the bars as they were
    boot()
    FC = NS.Flyouts
    W.placed = W.placed or {}
    W.placed[9], W.placed[10] = 901, 931
    for _ = 1, 4 do flushAll() end
    a, b = mains()
    check(a == 901 and b == 931, ("saved at that logout, both are on their buttons at the next login (%s, %s)")
        :format(tostring(a), tostring(b)))
    -- within one session too: both slots changed, then back
    W.placed[9], W.placed[10] = 904, false
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    for _ = 1, 4 do flushAll() end
    W.placed[9], W.placed[10] = 901, 931
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    for _ = 1, 4 do flushAll() end
    a, b = mains()
    check(a == 901 and b == 931 and kept() == 2, "both slots changed by no hand and back: both flyouts on their buttons")
end

print("NEVER WIPED: a flyout goes only by the player's own hand")
do
    -- Never wiped: every removal names a player action, others refused; seen bars stay saved; deletes binned.
    -- The game's clock, by which binned flyouts are kept 30 days.
    local hadTime = time
    time = hadTime or os.time
    login("Player-1-00000004")
    local F4, P4 = NS.Flyouts, NS.Profiles
    W.placed = W.placed or {}
    W.placed[9], W.placed[10], W.placed[11] = 901, 931, 941
    for slot = 9, 11 do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    flushAll()
    stack("ActionButton9", 902)
    stack("ActionButton10", 932)
    stack("ActionButton11", 942)
    local function inLibrary(flyout)
        for _, one in ipairs(P4.Library()) do
            if one == flyout then return true end
        end
        return false
    end
    local function onBars(flyout)
        for _, one in ipairs(F4.List()) do
            if one == flyout then return true end
        end
        return false
    end
    local one, two, three = F4.At("ActionButton9"), F4.At("ActionButton10"), F4.At("ActionButton11")
    check(one and two and three and true, "three flyouts on the bars")
    -- the gate: no word, or a word that is no player's hand, is refused, and the flyout stays
    local refused = {
        F4.Forget(one) == false, F4.Forget(one, "gone") == false, P4.Remove(one) == false,
        P4.Remove(one, "auto") == false, F4.Unplace(one) == false, F4.Unplace(one, "follow") == false,
        F4.Discard(one) == false,
    }
    local all = true
    for _, ok in ipairs(refused) do all = all and ok end
    flushAll()
    check(all and inLibrary(one) and onBars(one) and F4.At("ActionButton9") == one,
        "a removal that names no hand of the player's is refused, each way there is, and the flyout stays on its button")
    -- a fault that drops a flyout from the bars' list, and one that empties the list (a login failed half way)
    for i = #F4.List(), 1, -1 do
        if F4.List()[i] == two then table.remove(F4.List(), i) end
    end
    boot()
    F4 = NS.Flyouts
    W.placed = W.placed or {}
    W.placed[9], W.placed[10], W.placed[11] = 901, 931, 941
    for _ = 1, 4 do flushAll() end
    check(F4.At("ActionButton10") ~= nil and F4.At("ActionButton10").main.id == 931,
        "a flyout dropped from the list by a fault is still saved on its button, and back at the next login")
    -- by no hand: the list emptied as a fault would empty it, nothing told to the saved data
    local list = F4.List()
    for i = #list, 1, -1 do table.remove(list, i) end
    boot()
    F4 = NS.Flyouts
    W.placed = W.placed or {}
    W.placed[9], W.placed[10], W.placed[11] = 901, 931, 941
    for _ = 1, 4 do flushAll() end
    check(F4.At("ActionButton9") and F4.At("ActionButton10") and F4.At("ActionButton11") and #F4.List() == 3 and true,
        "the list emptied by a fault: all three are saved where they were, and back at the next login")
    -- Picked from Your Flyouts and let go of with no button to take it: one off the bars
    -- stays in Your Flyouts, off them; one on them is back on its button. It was deleted, unless another character
    -- had it on its bars.
    local function letGo()
        W.cursor = nil
        fire("ACTIONBAR_HIDEGRID")
        for _ = 1, 4 do flushAll() end
    end
    local spare = F4.At("ActionButton11")
    check(F4.Unplace(spare, "x") and not onBars(spare) and inLibrary(spare), "one taken off the bars, kept in Your Flyouts")
    F4.Apply()
    NS.LibraryUI.Pick(spare)
    letGo()
    check(inLibrary(spare) and not onBars(spare) and F4.At("ActionButton11") == nil,
        "picked from Your Flyouts and let go of with no button to take it: still in Your Flyouts, off the bars")
    local mid = F4.At("ActionButton10")
    NS.LibraryUI.Pick(mid)
    letGo()
    check(inLibrary(mid) and F4.At("ActionButton10") == mid,
        "one on the bars, picked from Your Flyouts and let go of so: back on its button, as it was")
    -- In a fight its last other icon dragged out, and put back before the fight is over: a flyout still. It was
    -- deleted once the fight was over all the same.
    local fu = F4.UnitOf(mid)
    W.combat = true
    fire("PLAYER_REGEN_DISABLED")
    F4.Lifted(fu.index, 2, true)
    F4.Landed(fu.index, 2)
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 4 do flushAll() end
    check(inLibrary(mid) and F4.At("ActionButton10") == mid and #mid.entries == 2,
        "in a fight its last other icon dragged out and put back: a flyout still, on its button, once the fight is over")
    -- and one not put back goes, as the player meant
    W.combat = true
    fire("PLAYER_REGEN_DISABLED")
    F4.Lifted(fu.index, 2, true)
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    for _ = 1, 4 do flushAll() end
    check(not inLibrary(mid) and F4.At("ActionButton10") == nil and FallensFlyoutsDB.bin[1].why == "icons",
        "its last other icon dragged out in a fight and not put back: it goes once the fight is over, kept out of sight")
    -- the next cases want it on the bars again
    W.placed[10] = 931
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    flushAll()
    stack("ActionButton10", 932)
    stack("ActionButton11", 942)
    -- the player's own: deleted, it stays deleted, and is kept out of sight with why
    three = F4.At("ActionButton11")
    local ok = F4.Delete(three)
    boot()
    F4 = NS.Flyouts
    W.placed = W.placed or {}
    W.placed[9], W.placed[10], W.placed[11] = 901, 931, 941
    for _ = 1, 4 do flushAll() end
    local bin = FallensFlyoutsDB.bin or {}
    local first = NS.Profiles.Binned(1)
    check(ok == true and F4.At("ActionButton11") == nil and #F4.List() == 2 and first and first.why == "x"
        and first.flyout.main.id == 941 and #first.flyout.entries == 2 and first.spots["Player-1-00000004"]
        and first.spots["Player-1-00000004"].host == "ActionButton11",
        "deleted by the player, it stays deleted, and is kept out of sight: what it held, why it went and where it was")
    -- the bin keeps at most 50, each for 30 days
    for i = 1, 60 do bin[#bin + 1] = { pack = "TE", why = "x", at = time() - (i <= 5 and 31 * 86400 or 0) } end
    boot()
    flushAll()
    bin = FallensFlyoutsDB.bin or {}
    local stale = 0
    for _, kept in ipairs(bin) do
        if time() - (kept.at or 0) > 30 * 86400 then stale = stale + 1 end
    end
    check(#bin == 50 and stale == 0, ("out of sight, at most 50 are kept, none older than 30 days (%d kept, %d old)")
        :format(#bin, stale))
    time = hadTime
end

print("NEVER WIPED: a loading screen, a drag, the last icon and a lift")
do
    local hadTime = time
    time = hadTime or os.time
    login("Player-1-00000005")
    local F5, P5 = NS.Flyouts, NS.Profiles
    local function fill()
        W.placed = W.placed or {}
        W.placed[9], W.placed[10], W.placed[11] = 951, 961, 971
        for slot = 9, 11 do fire("ACTIONBAR_SLOT_CHANGED", slot) end
        for _ = 1, 4 do flushAll() end
    end
    fill()
    stack("ActionButton9", 952)
    stack("ActionButton10", 962)
    stack("ActionButton11", 972)
    local function inLibrary(flyout)
        for _, one in ipairs(P5.Library()) do
            if one == flyout then return true end
        end
        return false
    end
    local function relog()
        W.cursor = nil
        boot()
        F5, P5 = NS.Flyouts, NS.Profiles
        fill()
    end
    local function letGo()
        W.cursor = nil
        fire("CURSOR_CHANGED")
        fire("ACTIONBAR_HIDEGRID")
        for _ = 1, 4 do flushAll() end
    end
    local function ids()
        local a, b, c = F5.At("ActionButton9"), F5.At("ActionButton10"), F5.At("ActionButton11")
        return a and a.main.id, b and b.main.id, c and c.main.id
    end
    local a, b, c = ids()
    check(a == 951 and b == 961 and c == 971, "three flyouts on the bars")
    -- Slots that read empty after a loading screen take no flyout; each returns when they read as before.
    W.placed[9], W.placed[10], W.placed[11] = false, false, false
    fire("PLAYER_ENTERING_WORLD")
    for slot = 9, 11 do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    for _ = 1, 4 do flushAll() end
    local kept = #P5.Library() >= 3
    fill()
    a, b, c = ids()
    check(kept and a == 951 and b == 961 and c == 971,
        "a loading screen with every slot read empty for a moment: every flyout kept, on its button again after it")
    W.placed[9], W.placed[10], W.placed[11] = false, false, false
    fire("PLAYER_ENTERING_WORLD")
    for slot = 9, 11 do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    for _ = 1, 4 do flushAll() end
    relog()
    a, b, c = ids()
    check(a == 951 and b == 961 and c == 971,
        "the session ended while the slots read empty: every flyout saved on its button, and back at the next login")
    -- picked up from Your Flyouts and a reload before it is set down: on its button still (it was saved on none)
    NS.LibraryUI.Pick(F5.At("ActionButton10"))
    relog()
    a, b, c = ids()
    check(b == 961, "picked up from Your Flyouts and a reload before it was set down: on its button still")
    -- picked twice over before it is set down, and let go of: back where it was before the first pick
    local mid = F5.At("ActionButton10")
    NS.LibraryUI.Pick(mid)
    NS.LibraryUI.Pick(mid)
    letGo()
    check(F5.At("ActionButton10") == mid and inLibrary(mid), "picked twice over and let go of: back on its button")
    -- A lift is judged on the slot that changed: its button changed by no hand (another ability there for a moment),
    -- and the same ability carried in from the spellbook while some other slot changed, is no flyout lifted off its
    -- button; it waits, and is on its button again when its ability is back. It went with the cursor and was deleted.
    W.placed[10] = 999
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    W.cursor = { "spell", 7, "spell", 961, 961 }
    W.placed[5] = 555
    fire("ACTIONBAR_SLOT_CHANGED", 5)
    letGo()
    local still = inLibrary(mid)
    W.placed[5] = nil
    fire("ACTIONBAR_SLOT_CHANGED", 5)
    fill()
    check(still and F5.At("ActionButton10") == mid,
        "its ability carried in from the spellbook while another slot changed: no lift, the flyout kept, on its button")
    -- the last other icon taken out: what is kept out of sight is the flyout as it was, that icon among it
    local first = F5.At("ActionButton9")
    local two = first.entries[2] and first.entries[2].id
    F5.Remove(first, 2)
    local binned = P5.Binned(1)
    local has = false
    for _, entry in ipairs(binned.flyout.entries) do has = has or entry.id == two end
    check(not inLibrary(first) and binned.why == "icons" and #binned.flyout.entries == 2 and has,
        "its last other icon taken out: deleted, and kept out of sight as it was, that icon among it")
    -- the same on a flyout another character has on its bars: off these bars only, kept in Your Flyouts and on theirs
    local last = F5.At("ActionButton11")
    FallensFlyoutsDB.chars["Player-1-00000006"] = { placed = { [last.uid] = { host = "ActionButton3", at = 3 } } }
    F5.Remove(last, 2)
    check(inLibrary(last) and F5.At("ActionButton11") == nil
        and FallensFlyoutsDB.chars["Player-1-00000006"].placed[last.uid] ~= nil,
        "its last other icon taken out while another character has it on its bars: off these bars, kept for theirs")
    FallensFlyoutsDB.chars["Player-1-00000006"] = nil
    time = hadTime
end

print("Backups: what the addon keeps, each brought back with one click")
do
    -- Backups: packed bin and snapshots.
    local hadTime = time
    time = hadTime or os.time
    login("Player-1-00000007")
    local F7, P7, B = NS.Flyouts, NS.Profiles, NS.BackupsUI
    W.placed = W.placed or {}
    W.placed[9], W.placed[10] = 981, 991
    for slot = 9, 10 do fire("ACTIONBAR_SLOT_CHANGED", slot) end
    flushAll()
    stack("ActionButton9", 982)
    stack("ActionButton10", 992)
    local gone = F7.At("ActionButton9")
    local uid = gone.uid
    F7.Delete(gone)
    flushAll()
    check(F7.At("ActionButton9") == nil, "a flyout deleted")
    B.page:Show()
    local row = B.binRows[1]
    check(B.page.head.text == "Backups" and row and row:IsShown() and row.go.text == "Restore"
        and row.note.text:find("^Deleted, ") ~= nil and not B.page.binNone:IsShown(),
        "the Backups page lists it under Deleted flyouts: its name, when and why, and Restore")
    -- in a fight nothing is brought back, and it says why in red
    W.combat = true
    row.go.scripts.OnClick(row.go)
    check(W.errors[#W.errors] == "Flyouts change only out of a fight." and F7.At("ActionButton9") == nil,
        "in a fight Restore brings nothing back, and says why")
    W.combat = false
    row.go.scripts.OnClick(row.go)
    flushAll()
    local back = F7.At("ActionButton9")
    local still, rows, valid = false, 0, 0
    for i = 1, #(FallensFlyoutsDB.bin or {}) do
        local kept = P7.Binned(i)
        if kept then valid = valid + 1 end
        still = still or (kept ~= nil and kept.flyout.uid == uid)
    end
    for _, one in ipairs(B.binRows) do
        if one:IsShown() then rows = rows + 1 end
    end
    check(back ~= nil and back.uid == uid and back.main.id == 981 and B.page.said.text
        == "Restored: 1 in Your Flyouts, 1 on bars." and not still and rows == valid,
        "Restore: back in Your Flyouts and on its button, said on the page, and gone from the deleted ones")
    -- the snapshots, newest first, each with Restore; the one right before that restore among them
    local snaps = P7.Snapshots()
    local shown = 0
    for _, one in ipairs(B.snapRows) do
        if one:IsShown() then shown = shown + 1 end
    end
    local first = B.snapRows[1]
    check(#snaps > 0 and shown == #snaps and first.note.text:find("^Before a restore, ") ~= nil,
        ("the snapshots are listed, each with Restore, the one taken right before that restore first (%d of %d)")
            :format(shown, #snaps))
    -- nothing missing: a restore of it says so, and changes nothing
    local listed = #P7.Library()
    first.go.scripts.OnClick(first.go)
    flushAll()
    check(#P7.Library() == listed and B.page.said.text == "Nothing was missing: all of it is here already.",
        "a snapshot with nothing missing from it: nothing changes, and the page says so")
    B.page:Hide()
    -- /ff backups opens the page
    W.opened = nil
    SlashCmdList.FALLENSFLYOUTS("backups")
    check(W.opened ~= nil and W.opened == B.category:GetID(), "/ff backups opens the Backups page")
    for _, flyout in ipairs({ F7.At("ActionButton9"), F7.At("ActionButton10") }) do F7.Delete(flyout) end
    flushAll()
    time = hadTime
end

print("NEVER WIPED: no shipped file removes a flyout but through the gate, with the player's hand named")
do
    -- Every call that takes a flyout off the bars or out of Your Flyouts names why, as its second word: a word of
    -- P.HANDS, or `why` handed on from its own caller. The library is cut in two places only, each keeping what it cuts
    -- (P.Remove and Build's damaged rows; two of a kind are no longer made one).
    local hands = NS.Profiles.HANDS
    local bad, cuts, saves = {}, 0, 0
    local calls = { "Forget", "Remove", "Discard", "Unplace" }
    for _, file in ipairs(tocFiles()) do
        local n = 0
        for line in io.lines(file) do
            n = n + 1
            local code = line:gsub("%-%-.*$", "")
            for _, name in ipairs(calls) do
                for args in code:gmatch("[%w_.:]*" .. name .. "(%b())") do
                    local before = code:match("([%w_.:]*)" .. name .. "%(")
                    local defines = code:find("function%s+[%w_.:]*" .. name .. "%(")
                    -- F.Remove (an icon out of a flyout) takes an icon's place, not a flyout away
                    local icon = name == "Remove" and before and not before:find("P%.$") and not before:find("Profiles%.$")
                    if not defines and not icon and before ~= nil then
                        local second = args:match("^%(%s*[^,()]+,%s*([^,()]+)")
                        local why = second and (second:match("^\"([%w_]+)\"%s*$") or second:match("^(why)%s*$"))
                        if not (why == "why" or (why and hands[why])) then
                            bad[#bad + 1] = ("%s:%d %s%s%s"):format(file, n, before, name, args)
                        end
                    end
                end
            end
            if code:find("table%.remove%(%s*db%.library") then cuts = cuts + 1 end
            if code:find("Record%(%)%.placed%s*=") then saves = saves + 1 end
        end
    end
    check(#bad == 0, "every removal names the player's hand: " .. (#bad == 0 and "all do" or table.concat(bad, "; ")))
    check(cuts == 2, ("the library is cut in two places only, each keeping what it cuts (%d)"):format(cuts))
    check(saves == 1, ("this character's placements are written in one place only, which keeps what it had (%d)")
        :format(saves))
end

print("settings show only what applies: a box of no use on this client is not there, one another box turns off is "
    .. "grayed saying why, and a part of a mode not in use is not there")
do
    local F = NS.Flyouts
    NS.ProfileUI.Build()
    NS.KeysUI.Build()
    NS.ControllerUI.Build()
    NS.Arrange.Refresh()
    local w = NS.ProfileUI.panel.arrange
    -- Spell ranks: on a client of the classic kind the box is there, first in its row; on one with no ranks (Retail, MoP
    -- Classic) it is not, and the box beside it takes its place
    local shownRanks = w.ranks:IsShown() and w.ranks.point[4] == 0 and w.hide.point[4] > 0
    local hadBuild = GetBuildInfo
    GetBuildInfo = function() return "12.1.7", "70100", "Dec 1 2026", 120107 end
    NS.Arrange.Refresh()
    local goneRanks = not w.ranks:IsShown() and w.hide:IsShown() and w.hide.point[4] == 0
        and w.hide.point[5] == select(5, w.ranks:GetPoint())
    -- and in a flyout's window, its row of spell ranks (a flyout made for it where none is on the bars)
    if not F.At("ActionButton9") then
        W.placed = W.placed or {}
        W.placed[9] = 901
        fire("ACTIONBAR_SLOT_CHANGED", 9)
        flushAll()
        stack("ActionButton9", 902)
    end
    local flyout = F.At("ActionButton9")
    local rowGone = false
    if flyout then
        NS.Icon.Open(flyout)
        NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
        rowGone = not NS.Icon.advanced.labels.ranks:IsShown() and not NS.Icon.advanced.sets.ranks:IsShown()
        W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    end
    GetBuildInfo = hadBuild
    NS.Arrange.Refresh()
    local rowBack = false
    if flyout then
        NS.Icon.Open(flyout)
        NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
        rowBack = NS.Icon.advanced.labels.ranks:IsShown() and NS.Icon.advanced.sets.ranks:IsShown()
        W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    end
    check(shownRanks and goneRanks and w.ranks:IsShown() and flyout ~= nil and rowGone and rowBack,
        ("Keep a spell's ranks in order: there where spells have ranks; on a client with none it is not, and Hide items "
        .. "takes its place in the row; a flyout's window likewise (%s %s %s %s)"):format(tostring(shownRanks),
        tostring(goneRanks), tostring(rowGone), tostring(rowBack)))
    -- Its key pressed again: grayed, saying why in red, while every flyout's keybind casts the ability shown; usable,
    -- with what it costs in red, while one opens it
    local before = F.KeyShown()
    F.SetKeyShown(true)
    NS.Arrange.Refresh()
    local grayed = not w.twice:IsEnabled() and w.twice.warn == NS.Arrange.TEXT.twiceNot
        and w.twice:IsShown() and w.twice.words.textColor[1] == 0.5
    F.SetKeyShown(false)
    NS.Arrange.Refresh()
    local usable = w.twice:IsEnabled() and w.twice.warn == NS.Arrange.TEXT.twiceWarn and w.twice.words.textColor[1] == 1
    F.SetKeyShown(before)
    NS.Arrange.Refresh()
    check(grayed and usable, "Press a flyout's key again: grayed, saying why, while keybinds cast the ability shown; "
        .. "there to be found all the same, and usable again when they open the flyout")
end

print("a radial flyout: its icons in a ring around its button, at the mouse as it opens, or in the middle of the screen, "
    .. "in the ring's look; the settings for it only where it has a use")
do
    local F, Art = NS.Flyouts, NS.Art
    local flyout, unit = KEEP_BIND.Start()
    NS.ProfileUI.Build()
    NS.Arrange.Refresh()
    local part = NS.ProfileUI.panel.stylePart
    local count = #flyout.entries
    local function at(i)
        local p = entry(unit.index, i).point
        if not (p and p[1] == "CENTER" and p[2] == unit.menu) then return "not centered" end
        return math.floor(p[4] + 0.5) .. "," .. math.floor(p[5] + 0.5)
    end
    local function spot(i, reach, axis)
        local x, y = F.CircleSpot(i, count, reach, axis)
        return math.floor(x + 0.5) .. "," .. math.floor(y + 0.5)
    end
    check(F.Style() == "standard" and not unit.radial and part.rows.style.drop:IsShown()
        and not part.rows.ring.drop:IsShown() and part.rows.style.drop.Text.text == "Standard",
        "as shipped every flyout is standard: Flyout style shows it, and the ring's look is not there")
    -- around its button: the icons on a ring, the first at the top and on clockwise, the ring's look offered
    part.rows.style.drop.rows[2].pick()
    flyout, unit = F.At("ActionButton9")
    local reach, axis = F.CircleReach(flyout, count)
    check(F.Style() == "button" and unit.radial == true and unit.circle == "button" and unit.menu.point[2] == unit.host
        and at(1) == spot(1, reach, axis) and at(1) == "0," .. math.floor(reach + 0.5) and at(2) == spot(2, reach, axis)
        and at(3) == spot(3, reach, axis) and part.rows.ring.drop:IsShown() and part.rows.ring.drop.Text.text == "Forever"
        and unit.plate.rim.shown and unit.plate.fill.shown and unit.hub.shown and unit.dots.shown
        and root().attrs["still" .. unit.index] == true and root().attrs["atmouse" .. unit.index] == nil,
        ("Radial at its button: a ring around its button, the first icon at the top (%s), on the round plate, the "
        .. "button's icon over the plate at its middle, the ring's look offered, nothing moved in a fight"):format(at(1)))
    -- the ring's looks
    local ring = part.rows.ring.drop
    ring.rows[4].pick()
    flyout, unit = F.At("ActionButton9")
    local none = F.Ring() == "none" and not unit.plate.rim.shown and not unit.plate.fill.shown and not unit.hub.shown
    ring.rows[2].pick()
    flyout, unit = F.At("ActionButton9")
    local one = entry(unit.index, 1)
    -- A ring's gamepad wheel has a section for each icon: a spoke between each two, the rim round them, the plate seen
    -- through; the section of the icon the mouse is on lit gold.
    local spokes, rim, between = {}, 0, true
    for _, line in ipairs(unit.plate.lines) do
        if line.band.shown and line.spoke then spokes[#spokes + 1] = line.angle end
        if line.band.shown and not line.spoke then rim = rim + 1 end
    end
    for i, angle in ipairs(spokes) do
        local want = 2 * math.pi * (i - 1) / count + math.pi / count
        between = between and math.abs(angle - want) < 1e-6
    end
    local function gold(line) return line.band.colorTexture[1] == 1 and line.band.colorTexture[2] == 0.82 end
    one.scripts.OnEnter(one)
    local litSpokes, litOther = 0, 0
    for _, line in ipairs(unit.plate.lines) do
        if line.band.shown and line.spoke and gold(line) then litSpokes = litSpokes + 1 end
        if line.band.shown and not line.spoke and gold(line) then
            local off = math.abs((line.angle + math.pi) % (2 * math.pi) - math.pi)
            if off > math.pi / count + 1e-6 then litOther = litOther + 1 end
        end
    end
    local wheel = F.Ring() == "gamepad" and not unit.plate.wheel.shown and #spokes == count and between and rim == 72
        and not unit.plate.rim.shown and unit.plate.fill.shown and litSpokes == 2 and litOther == 0
    one.scripts.OnLeave(one)
    for _, line in ipairs(unit.plate.lines) do wheel = wheel and not (line.band.shown and gold(line)) end
    check(wheel, ("a ring of %d in the gamepad look: a wheel of as many sections, a spoke between each two icons (%d), "
        .. "the rim round them, the section of the icon the mouse is on lit gold and no other"):format(count, #spokes))
    ring.rows[3].pick()
    flyout, unit = F.At("ActionButton9")
    local classic = F.Ring() == "classic" and unit.plate.rim.shown and one:GetNormalTexture().texture
        == "Interface\\Buttons\\UI-Quickslot2" and one.classicLook == true
    ring.rows[1].pick()
    flyout, unit = F.At("ActionButton9")
    local back = F.Ring() == "forever" and one.classicLook == false and one:GetNormalTexture().atlas == Art.NAMES.frame
    check(none and wheel and classic and back, ("Ring style: No background shows the icons alone; Gamepad the game's "
        .. "own wheel, lit behind the icon the mouse is on; Classic the classic bar's frames on a gold-rimmed plate; "
        .. "Forever the round plate and the flyout's own frames again (%s %s %s %s)"):format(tostring(none),
        tostring(wheel), tostring(classic), tostring(back)))
    -- in the middle of the screen: pinned there, the mouse given longer to come to it from its button
    part.rows.style.drop.rows[4].pick()
    flyout, unit = F.At("ActionButton9")
    check(unit.circle == "center" and unit.menu.point[2] == UIParent and unit.hub.shown
        and root().attrs["far" .. unit.index] == F.HOVER_FAR,
        "Radial at screen center: the ring at the middle of the screen, the button's icon at its middle")
    -- at the mouse: moved there as it opens, by the secure code, and kept on the screen
    part.rows.style.drop.rows[3].pick()
    flyout, unit = F.At("ActionButton9")
    press("9")
    local opened = unit.menu:IsShown() and unit.menu.points[1][2] == "$cursor" and unit.menu.clamped == true
        and root().attrs["atmouse" .. unit.index] == true
    release("9")
    KEEP_BIND.Fight(true)
    press("9")
    local inFight = unit.menu:IsShown() and unit.menu.points[1][2] == "$cursor"
    release("9")
    KEEP_BIND.Fight(false)
    check(opened and inFight and not unit.menu:IsShown(), "Radial at the mouse: it opens with its middle at the mouse, "
        .. "kept on the screen, in a fight too")
    -- The ring gesture: the key held, the mouse moved toward an icon, and the key let go casts it and shuts the ring.
    do
        local aimer = unit.aimer
        local span = NS.Flyouts.AIM_SPAN
        -- the mouse a ring's reach from where it was as the key went down, toward place i (none: not moved)
        local function toward(i)
            if not i then
                aimer.mouseAt = { 0.5, 0.5 }
                return
            end
            local x, y = F.CircleSpot(i, count, unit.reach)
            aimer.mouseAt = { 0.5 + x / span, 0.5 + y / span }
        end
        local function casts(i) return "spell:" .. tostring(entry(unit.index, i).attrs.spell) end
        local function last() return W.casts[#W.casts] end
        -- out of a fight: held, moved toward the second, let go
        local before = #W.casts
        press("9")
        local start = unit.menu:IsShown() and root().attrs.aimx == 0.5 and root().attrs.aimy == 0.5
            and root().attrs.aimheld == unit.index
        toward(2)
        release("9")
        local cast = #W.casts == before + 1 and last() == casts(2) and not unit.menu:IsShown()
            and root().attrs.aimheld == nil
        -- the third, then the first: each the one pointed at, the first at the top
        press("9")
        toward(3)
        release("9")
        local third = last() == casts(3) and not unit.menu:IsShown()
        press("9")
        toward(1)
        release("9")
        local first = last() == casts(1) and not unit.menu:IsShown()
        local noted = flyout.last ~= nil and flyout.last.id == entry(unit.index, 1).entry.id
            and root().attrs["last" .. unit.index] == entry(unit.index, 1):GetName()
        check(noted, "the icon cast so is the one used last, as one picked is")
        check(start and cast and third and first, ("a ring's key held, the mouse moved toward an icon, and the key let "
            .. "go: that icon is cast and the ring shuts, whichever it is (%s %s %s %s)"):format(tostring(start),
            tostring(cast), tostring(third), tostring(first)))
        -- "On key release" as shipped, "Close the ring": let go not pointing, nothing is cast and the ring shuts
        before = #W.casts
        press("9")
        toward(nil)
        release("9")
        local shuts = not unit.menu:IsShown() and #W.casts == before and root().attrs["ringshut" .. unit.index] == true
        -- its own "Keep the ring open" over the setting for every flyout: it stays open; its key again shuts it
        F.SetSets(flyout, { ringShut = false })
        local toldOff = root().attrs["ringshut" .. unit.index] == nil
        press("9")
        toward(nil)
        release("9")
        local stays = unit.menu:IsShown() and #W.casts == before
        tap("9")
        F.SetSets(flyout, { ringShut = F.DEFAULT })
        check(shuts and toldOff and stays and not unit.menu:IsShown() and root().attrs["ringshut" .. unit.index] == true,
            ("On key release: as shipped a ring let go without pointing shuts and casts nothing; a flyout's own Keep "
            .. "the ring open leaves it open (%s %s %s)"):format(tostring(shuts), tostring(toldOff), tostring(stays)))
        -- every ring kept open on release: as before the setting
        F.SetRingShut(false)
        -- a tap, the mouse not moved past the dead zone: it stays open, as after a tap before; the key again shuts it
        before = #W.casts
        press("9")
        toward(nil)
        release("9")
        local open = unit.menu:IsShown() and #W.casts == before
        local x, y = F.CircleSpot(2, count, unit.reach * 0.3)
        aimer.mouseAt = { 0.5 + x / span, 0.5 + y / span }
        tap("9")
        local near = not unit.menu:IsShown() and #W.casts == before
        press("9")
        aimer.mouseAt = { 0.5 + x / span, 0.5 + y / span }
        release("9")
        local short = unit.menu:IsShown() and #W.casts == before
        tap("9")
        check(open and near and short, "let go with the mouse not moved, or moved less than the dead zone: nothing is "
            .. "cast and it stays open, as after a tap; its key again shuts it")
        F.SetRingShut(true)
        -- a number key picked while it is held: that is cast, and the release casts nothing more, as before
        press("9")
        tap("1")
        local picked = last() == casts(1)
        before = #W.casts
        toward(3)
        release("9")
        check(picked and #W.casts == before and not unit.menu:IsShown(), "a number key picked while the key is held: "
            .. "that one is cast, and the release only shuts the ring")
        -- with "Keep a flyout open after casting from it" on, it stays open after the cast, as after a pick
        local wasKeep = F.Keep()
        F.SetKeep(true)
        flyout, unit = F.At("ActionButton9")
        -- "On key release" at "Close the ring", as shipped: letting go of the key shuts it after the cast all the same
        press("9")
        toward(2)
        release("9")
        local shutAnyway = last() == casts(2) and not unit.menu:IsShown()
        F.SetRingShut(false)
        press("9")
        toward(2)
        release("9")
        local kept = last() == casts(2) and unit.menu:IsShown()
        tap("9")
        F.SetRingShut(true)
        F.SetKeep(wasKeep)
        flyout, unit = F.At("ActionButton9")
        check(shutAnyway and kept and not unit.menu:IsShown(), "kept up after casting: the icon pointed at is cast; "
            .. "with Close the ring the ring goes as its key is let go, with Keep the ring open it stays; its key "
            .. "again shuts it")
        -- in a fight, the same
        KEEP_BIND.Fight(true)
        press("9")
        toward(2)
        release("9")
        local fight = last() == casts(2) and not unit.menu:IsShown()
        KEEP_BIND.Fight(false)
        check(fight, "in a fight the icon pointed at is cast as the key is let go, too")
        -- The light on the icon pointed at while the key is held: the bar button's lit edge, where the mouse is now
        local wasX, wasY = W.mouseX, W.mouseY
        aimer.rect = { 0, span, span, 0 }
        press("9")
        local scale = aimer:GetEffectiveScale()
        local px, py = F.CircleSpot(3, count, unit.reach)
        W.mouseX, W.mouseY = (span / 2 + px) * scale, (span / 2 + py) * scale
        local look = NS.Flyouts.aimLook
        look.scripts.OnUpdate(look, 0.02)
        local lit = unit.aimLit.shown and unit.aimLit.point[2] == entry(unit.index, 3)
        W.mouseX, W.mouseY = span / 2 * scale, span / 2 * scale
        look.scripts.OnUpdate(look, 0.02)
        local dark = not unit.aimLit.shown
        W.mouseX, W.mouseY = (span / 2 + px) * scale, (span / 2 + py) * scale
        look.scripts.OnUpdate(look, 0.02)
        toward(3)
        release("9")
        look.scripts.OnUpdate(look, 0.02)
        local gone = not unit.aimLit.shown and not look.shown
        check(lit and dark and gone and last() == casts(3), ("while it is held the icon pointed at is lit, none while the "
            .. "mouse is near the middle, and the light goes with the release (%s %s %s)"):format(tostring(lit),
            tostring(dark), tostring(gone)))
        W.mouseX, W.mouseY = wasX, wasY
        aimer.rect, aimer.mouseAt = nil, nil
    end
    -- a ring around its button or in the middle of the screen: its own middle the start, the mouse pointing its way
    -- from anywhere on the screen
    do
        local aimer = unit.aimer
        local span = NS.Flyouts.AIM_SPAN
        part.rows.style.drop.rows[4].pick()
        flyout, unit = F.At("ActionButton9")
        aimer = unit.aimer
        aimer.mouseAt = { 0.2, 0.7 }
        press("9")
        local from = root().attrs.aimx == 0.5 and root().attrs.aimy == 0.5
        local x, y = F.CircleSpot(2, count, unit.reach, unit.axis)
        aimer.mouseAt = { 0.5 + x / span, 0.5 + y / span }
        local casts = #W.casts
        release("9")
        local onIt = #W.casts == casts + 1 and W.casts[#W.casts] == "spell:" .. tostring(entry(unit.index, 2).attrs.spell)
            and not unit.menu:IsShown()
        -- the mouse far off the ring that way: the second icon all the same
        press("9")
        aimer.mouseAt = { 0.5 + 12 * x / span, 0.5 + 12 * y / span }
        casts = #W.casts
        release("9")
        local farOff = #W.casts == casts + 1
            and W.casts[#W.casts] == "spell:" .. tostring(entry(unit.index, 2).attrs.spell)
        check(from and onIt and farOff, ("Radial at screen center: its own middle the start; the mouse its way on the "
            .. "ring or far off it on the screen picks the same icon (%s %s %s)"):format(tostring(from), tostring(onIt),
            tostring(farOff)))
        aimer.mouseAt = nil
        part.rows.style.drop.rows[3].pick()
        flyout, unit = F.At("ActionButton9")
    end
    -- a flyout's own: its window has the style and, while it is a ring, the ring's look; no Direction while it is one
    NS.Icon.Open(flyout)
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    local adv = NS.Icon.advanced
    local ringRows = adv.sets.style:IsShown() and adv.sets.ring:IsShown() and not adv.opens:IsShown()
        and adv.sets.style.Text.text == "Default (Radial at the mouse)"
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    part.rows.style.drop.rows[1].pick()
    flyout, unit = F.At("ActionButton9")
    NS.Icon.Open(flyout)
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    local stripRows = adv.sets.style:IsShown() and not adv.sets.ring:IsShown() and adv.opens:IsShown()
    -- this flyout alone a ring, with every other standard
    for _, row in ipairs(adv.sets.style.rows) do
        if row.label == "Radial at its button" then row.pick() end
    end
    flyout, unit = F.At("ActionButton9")
    local own = F.Own(flyout, "style") == "button" and unit.circle == "button" and F.Style() == "standard"
        and adv.sets.ring:IsShown() and not adv.opens:IsShown()
    W.frames.FallensFlyoutsIconPopup:OkayButton_OnClick()
    NS.Arrange.Refresh()
    -- (the General page goes by every flyout's style alone: its ring rows stay away for one flyout's own)
    local offered = not part.rows.ring.drop:IsShown() and part.rows.indicator.drop:IsShown()
    F.SetSets(flyout, { style = F.DEFAULT })
    NS.Arrange.Refresh()
    flyout, unit = F.At("ActionButton9")
    check(ringRows and stripRows and own and offered and not unit.radial and not part.rows.ring.drop:IsShown(),
        "in a flyout's window: its style, and its ring's look only while it is a ring, Direction only while not; "
        .. "this flyout alone a ring, its ring rows are its window's, the General page keeping to Standard")
    -- Gamepad mode: its bars open around their buttons whatever the style, so the style is not offered there; the
    -- ring's look is, while flyouts open so; with neither, nor the heading
    local padBar = W.frames.GamepadMainActionBarFrame or CreateFrame("Frame", "GamepadMainActionBarFrame", UIParent)
    padBar:Show()
    local wasAround = F.Around()
    F.SetAround(true)
    NS.Arrange.Refresh()
    -- (the style's heading goes with its one row; the ring's look is with the size and background)
    local padOn = not part.rows.style.drop:IsShown() and part.rows.ring.drop:IsShown() and not part.head:IsShown()
        and part.rows.ring.drop.points[1][5] == -(8 + 13)
    F.SetAround(false)
    NS.Arrange.Refresh()
    -- (the arrow's row where a flyout opens in a row)
    local padOff = not part.rows.style.drop:IsShown() and not part.rows.ring.drop:IsShown()
        and not part.rows.ringMark.drop:IsShown() and not part.head:IsShown() and part.rows.indicator.drop:IsShown()
    -- and a flyout on a bar of gamepad mode opens around its button as the pad's buttons lie, whatever the style
    F.SetAround(true)
    F.SetStyle("mouse")
    local NAME = "GamepadMainActionBarFrameTestActionButton7"
    local button = W.frames[NAME] or actionButton(NAME, 27, padBar)
    button.id = 27
    W.placed = W.placed or {}
    W.placed[27] = 811
    fire("ACTIONBAR_SLOT_CHANGED", 27)
    flushAll()
    for id = 812, 813 do stack(NAME, id) end
    local _, padUnit = F.At(NAME)
    local r = Art.BUTTON / 2 + 6 + Art.ICON / 2
    F.SetRing("gamepad")
    _, padUnit = F.At(NAME)
    local eight = padUnit ~= nil and padUnit.plate.wheel.shown and padUnit.plate.wheel.atlas == Art.WHEEL
        and padUnit.plate.segments == nil
    F.SetRing("forever")
    _, padUnit = F.At(NAME)
    check(eight, "a gamepad bar's dial in the gamepad look keeps the game's wheel of eight: its places are the pad's ways")
    local dial = padUnit ~= nil and padUnit.pad == true and padUnit.radial == true and padUnit.circle == nil
        and root().attrs["atmouse" .. padUnit.index] == nil and entry(padUnit.index, 1).point[5] == r
        and entry(padUnit.index, 2).point[4] == r
    F.SetStyle("standard")
    F.SetAround(wasAround)
    padBar:Hide()
    NS.Arrange.Refresh()
    check(dial, "a flyout on a bar of gamepad mode opens around its button as the pad's buttons lie, with every other "
        .. "flyout set to open at the mouse")
    check(padOn and padOff and part.rows.style.drop:IsShown(), "in gamepad mode Flyout style is not offered: the ring's "
        .. "look while flyouts open around their button, and no ring row while they do not")
    -- "Round background behind it" turned off before is the look No background; the gamepad editor's plate toggle is
    -- the look's
    local data = NS.Profiles.Data()
    data.padBare = true
    local was = F.Ring() == "none" and not F.Plate()
    F.SetPlate(true)
    local on = F.Ring() == "forever" and data.padBare == nil and F.Plate()
    F.SetPlate(false)
    local off = F.Ring() == "none" and not F.Plate()
    F.SetRing("forever")
    check(was and on and off, "a round background turned off before is No background; the gamepad editor's toggle "
        .. "sets the look")
end

print("the ring look's tooltip says which flyouts it is for; under Standard the General page shows no ring rows")
do
    local F, IT = NS.Flyouts, NS.Icon.TEXT
    local flyout = KEEP_BIND.Start()
    NS.ProfileUI.Build()
    F.SetStyle("standard")
    NS.Arrange.Refresh()
    local ring = NS.ProfileUI.panel.stylePart.rows.ring
    local function tip(frame)
        W.tipLines = nil
        frame.scripts.OnEnter(frame)
        local out = {}
        for i, line in ipairs(W.tipLines or {}) do out[i] = tostring(line[1]) end
        return out
    end
    -- this flyout alone a ring by its own style: the General page keeps to Standard
    F.SetSets(flyout, { style = "mouse" })
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    local hidden = not ring.drop:IsShown() and not ring.over:IsShown() and not ring.drop.forward:IsShown()
    F.SetSets(F.At("ActionButton9"), { style = F.DEFAULT })
    -- every flyout a ring: the row, its tip on its drop down and on its words, its step arrows with it
    F.SetStyle("button")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    local byDrop, byWords = tip(ring.drop), tip(ring.over)
    local shown = ring.drop:IsShown() and ring.over:IsShown() and ring.drop.forward:IsShown()
        and byDrop[1] == "Ring style" and byDrop[2] == IT.ringFor and byDrop[3] == IT.ringTips[F.Ring()]
        and #byDrop == 3 and table.concat(byWords, "|") == table.concat(byDrop, "|")
    local style = tip(NS.ProfileUI.panel.stylePart.rows.style.over)
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    check(hidden and shown and style[1] == "Flyout style" and style[2] == IT.styleTips.button,
        ("Ring style: not on the General page for one flyout's own ring; with every flyout a ring, its tip on its drop "
        .. "down and its words says it is only for flyouts that open as a ring and what the look is (%s %s; %s)")
        :format(tostring(hidden), tostring(shown), table.concat(byDrop, " / ")))
end

print("Close a ring when its key is let go: a box right of Flyout style for a Radial one; a row under it in a ring's window")
do
    local F, IT = NS.Flyouts, NS.Icon.TEXT
    local flyout = KEEP_BIND.Start()
    NS.ProfileUI.Build()
    F.SetStyle("standard")
    NS.Arrange.Refresh()
    local box = NS.ProfileUI.panel.arrange.ringShut
    local hidden = not box:IsShown()
    F.SetStyle("button")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    flyout = F.At("ActionButton9")
    local unit = F.UnitOf(flyout)
    local style = NS.ProfileUI.panel.styleRows.style.drop
    local shown = box:IsShown() and box:GetChecked() and F.RingShut() == true
        and root().attrs["ringshut" .. unit.index] == true and box.point[1] == "LEFT"
        and box.point[2] == (style.forward or style) and box.point[3] == "RIGHT"
    -- unticked: every ring kept open, told to the secure code
    box.checked = false
    box.scripts.OnClick(box)
    local off = F.RingShut() == false and NS.Profiles.Data().ringOpen == true and root().attrs["ringshut" .. unit.index] == nil
    box.checked = true
    box.scripts.OnClick(box)
    local back = F.RingShut() == true and NS.Profiles.Data().ringOpen == nil
    -- the flyout's window has the row while it is a ring
    NS.Icon.Open(flyout)
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    local inWindow = NS.Icon.advanced.sets.ringShut ~= nil and NS.Icon.advanced.sets.ringShut:IsShown()
    for i, item in ipairs(NS.Icon.advanced.stack) do
        if item.drop == NS.Icon.advanced.sets.style then
            inWindow = inWindow and NS.Icon.advanced.stack[i + 1].drop == NS.Icon.advanced.sets.ringShut
        end
    end
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    NS.Icon.Open(F.At("ActionButton9"))
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    local notInWindow = not NS.Icon.advanced.sets.ringShut:IsShown()
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    check(hidden and shown and off and back and inWindow and notInWindow and not box:IsShown(),
        ("Close a ring when its key is let go: not there for Standard; right of Flyout style for a Radial one, "
        .. "ticked as shipped; told at once; in a ring's own window, not in a strip's (%s %s %s %s %s %s)"):format(
        tostring(hidden), tostring(shown),
        tostring(off), tostring(back), tostring(inWindow), tostring(notInWindow)))
end

print("a ring's plate holds every icon whole, corners and frames, whatever the count")
do
    local F, Art = NS.Flyouts, NS.Art
    local flyout = KEEP_BIND.Start()
    F.SetStyle("button")
    F.SetRing("classic")
    for _ = 1, 4 do flushAll() end
    flyout = F.At("ActionButton9")
    local unit = F.UnitOf(flyout)
    local count = #flyout.entries
    -- the frame of an icon reaches past the icon itself
    local half = Art.ICON / 2 + 2
    local laid, worst = unit.plate.radius ~= nil, 0
    for i = 1, count do
        local p = entry(unit.index, i).point
        local x, y = p and p[4] or 0, p and p[5] or 0
        worst = math.max(worst, math.sqrt((math.abs(x) + half) ^ 2 + (math.abs(y) + half) ^ 2))
    end
    local radius = unit.plate.radius
    local inside = laid and worst <= radius - Art.RIM_W
    -- and for any count of icons, by the same measure the layout takes
    local every = true
    for n = 1, 12 do
        local reach, axis = F.CircleReach(flyout, n)
        local plate = F.CirclePlate(n, reach, axis)
        for i = 1, n do
            local x, y = F.CircleSpot(i, n, reach, axis)
            if math.sqrt((math.abs(x) + half) ^ 2 + (math.abs(y) + half) ^ 2) > plate - Art.RIM_W then every = false end
        end
    end
    F.SetRing("forever")
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    check(inside and every, ("a ring's plate holds each icon's frame whole, its corners at a slant too, for %d icons and "
        .. "for 1 to 12 (%s %s; farthest corner %.1f, plate %s)"):format(count, tostring(inside), tostring(every), worst,
        tostring(radius)))
end

print("the flyout indicator: shown, on mouseover of its button or of any, or hidden; a ring's dots where set")
do
    local F = NS.Flyouts
    local flyout = KEEP_BIND.Start()
    NS.ProfileUI.Build()
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    flyout = F.At("ActionButton9")
    local unit = F.UnitOf(flyout)
    local row = NS.ProfileUI.panel.styleRows.indicator
    NS.Arrange.Refresh()
    local asShipped = unit.arrow:IsShown() and row.drop:IsShown()
    F.SetIndicator("hidden")
    unit = F.UnitOf(F.At("ActionButton9"))
    local off = not unit.arrow:IsShown()
    -- on mouseover of its button: away until the mouse is on it, there while it is
    F.SetIndicator("hover")
    unit = F.UnitOf(F.At("ActionButton9"))
    local away = not unit.arrow:IsShown()
    -- frames of a hundredth of a second drawn for `seconds`
    local function pass(seconds)
        for _ = 1, math.floor(seconds * 100 + 0.5) do F.hoverWatch.scripts.OnUpdate(F.hoverWatch, 0.01) end
    end
    local function seen() return unit.arrow:IsShown() and unit.arrow.alpha or 0 end
    -- the mouse passing over it shows nothing; resting on it, it fades in
    unit.host.over = true
    pass(0.1)
    local passed = seen() == 0
    unit.host.over = nil
    pass(1)
    passed = passed and seen() == 0
    unit.host.over = true
    pass(F.MARK_REST + F.MARK_IN / 2)
    local rising = seen() > 0.2 and seen() < 0.9
    pass(F.MARK_IN)
    local onIt = rising and seen() == 1
    -- off it for a moment (the gap between two buttons) changes nothing; gone for good, it fades out
    unit.host.over = nil
    pass(F.MARK_STAY / 2)
    local held = seen() == 1
    unit.host.over = true
    pass(0.1)
    unit.host.over = nil
    pass(F.MARK_STAY / 2)
    held = held and seen() == 1
    pass(F.MARK_STAY / 2 + F.MARK_OUT / 2)
    local falling = seen() > 0.1 and seen() < 0.9
    -- back on it while it fades: it comes back at once
    local low = seen()
    unit.host.over = true
    pass(0.08)
    local back = seen() > low
    -- laid out anew meanwhile, it stays as it is
    local before = seen()
    F.Apply()
    unit = F.UnitOf(F.At("ActionButton9"))
    local kept = seen() == before and before > 0
    unit.host.over = nil
    pass(F.MARK_STAY + F.MARK_OUT + 0.1)
    local gone = seen() == 0 and not unit.arrow:IsShown()
    -- the mouse on its open flyout counts as on its button
    F.Show(unit.index)
    unit.menu.over = true
    pass(F.MARK_REST + F.MARK_IN + 0.1)
    onIt = onIt and seen() == 1
    unit.menu.over = nil
    F.Shut()
    pass(F.MARK_STAY + F.MARK_OUT + 0.1)
    check(passed and onIt and held and falling and back and kept and gone,
        ("on mouseover it fades in once the mouse has rested and out a moment after it left; passing over it, or the gap "
        .. "between two buttons, changes nothing (%s %s %s %s %s %s %s)"):format(tostring(passed), tostring(onIt),
        tostring(held), tostring(falling), tostring(back), tostring(kept), tostring(gone)))
    F.SetIndicator("shown")
    -- a flyout's own word over the setting for every flyout
    F.SetIndicator("hidden")
    F.SetSets(F.At("ActionButton9"), { indicator = "shown" })
    unit = F.UnitOf(F.At("ActionButton9"))
    local own = unit.arrow:IsShown()
    F.SetSets(F.At("ActionButton9"), { indicator = F.DEFAULT })
    F.SetIndicator("shown")
    -- a ring: its dots at the top right as shipped, at the spot picked; the indicator row for rings too
    F.SetStyle("button")
    for _ = 1, 4 do flushAll() end
    unit = F.UnitOf(F.At("ActionButton9"))
    NS.Arrange.Refresh()
    local function at() local p = unit.dots.pieces[1].dot.point return p and p[3] end
    local marked = unit.dots.shown and at() == "TOPRIGHT" and not unit.arrow:IsShown() and row.drop:IsShown()
        and NS.ProfileUI.panel.styleRows.ringMark.drop:IsShown()
    F.SetRingMark("BOTTOMLEFT")
    unit = F.UnitOf(F.At("ActionButton9"))
    local moved = unit.dots.shown and at() == "BOTTOMLEFT"
    F.SetIndicator("hidden")
    unit = F.UnitOf(F.At("ActionButton9"))
    local ringOff = not unit.dots.pieces[1].dot:IsShown() and not unit.arrow:IsShown()
    F.SetIndicator("shown")
    F.SetRingMark("TOPRIGHT")
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    check(asShipped and off and away and onIt and gone and own and marked and moved and ringOff,
        ("the indicator shown as shipped, hidden by the setting; on mouseover of its button only while the mouse is on "
        .. "it; a flyout's own word over it; a ring's dots at the spot picked, hidden with the indicator (%s %s %s %s %s "
        .. "%s %s %s %s)"):format(tostring(asShipped), tostring(off), tostring(away), tostring(onIt), tostring(gone),
        tostring(own), tostring(marked), tostring(moved), tostring(ringOff)))
end

print("the number of an item shown on its button hangs where the button's own does, sized by its own text")
do
    local F = NS.Flyouts
    KEEP_BIND.Start()
    W.bags, W.stacks, W.counts = { 7301 }, { [7301] = 20 }, { [7301] = 12 }
    local host = W.frames.ActionButton9
    F.Stack(host, { kind = "item", id = 7301 })
    for _ = 1, 4 do flushAll() end
    local flyout = F.At("ActionButton9")
    flyout.showLast = true
    flyout.last = { kind = "item", id = 7301 }
    -- the button's own number, as the game's template has it: one point, no size of its own (its slot a spell)
    local own = host.Count
    if own then
        own:ClearAllPoints()
        own:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -2, 2)
        own:SetText("")
    end
    F.Apply()
    for _ = 1, 4 do flushAll() end
    local unit = F.UnitOf(flyout)
    local count = unit.lastCount
    local hung = own ~= nil and count.allOf == nil and count.point ~= nil and count.point[1] == "BOTTOMRIGHT"
        and count.point[2] == host and count.point[4] == -2 and count.point[5] == 2
    local said = count:IsShown() and count.text == "12"
    flyout.showLast, flyout.last = nil, nil
    F.Remove(flyout, #flyout.entries)
    W.bags, W.stacks, W.counts = nil, nil, nil
    F.Apply()
    for _ = 1, 4 do flushAll() end
    check(hung and said, ("an item's number on a button showing it hangs from the point of the button's own, not over "
        .. "that number's box, which has no size while the slot holds a spell (%s %s)"):format(tostring(hung),
        tostring(said)))
end

print("an item that never stacks and is used up has its number, as on a bar button: a mana gem in a flyout")
do
    local F = NS.Flyouts
    KEEP_BIND.Start()
    local t = { hiding = F.Hiding() }
    F.SetHiding(false)
    -- a ruby held and an agate with none left, both conjured; a hearthstone, which lasts; none of them stacks
    W.items = { [8008] = { sub = 0, conjured = true }, [5514] = { sub = 0, conjured = true },
        [6948] = { sub = 0, lasts = true } }
    W.bags, W.counts, W.tipReads = { 8008, 6948 }, nil, 0
    NS.Bars.usedUp, F.conjured = {}, {}
    local host = W.frames.ActionButton9
    local flyout = F.At("ActionButton9")
    t.base = flyout and #F.Full(flyout) or 1
    for _, id in ipairs({ 8008, 5514, 6948 }) do F.Stack(host, { kind = "item", id = id }) end
    for _ = 1, 4 do flushAll() end
    flyout = F.At("ActionButton9")
    local unit = F.UnitOf(flyout)
    -- an item's number on its icon of the open flyout
    local function number(id)
        F.Show(unit.index)
        flush()
        local out
        for i, frame in ipairs(unit.entries) do
            local entry = flyout.entries[i]
            if entry and entry.kind == "item" and entry.id == id then out = frame.count.text or "" end
        end
        F.Shut()
        return out
    end
    check(number(8008) == "1" and number(5514) == "0" and number(6948) == "",
        ("in the open flyout a conjured item that never stacks has its number, 0 with none left; one that lasts has "
        .. "none ([%s] [%s] [%s])"):format(tostring(number(8008)), tostring(number(5514)), tostring(number(6948))))
    -- on its button, showing each as the one used last
    local function shown(id)
        flyout.showLast = true
        flyout.last = { kind = "item", id = id }
        F.Face(unit)
        return unit.lastCount:IsShown() and unit.lastCount.text or ""
    end
    check(shown(8008) == "1" and shown(5514) == "0" and shown(6948) == "",
        ("and on its button, showing it as the one used last ([%s] [%s] [%s])"):format(tostring(shown(8008)),
        tostring(shown(5514)), tostring(shown(6948))))
    -- the one with none left is dimmed there as a bar button holding it is, the one held in full color
    shown(5514)
    t.gone = unit.face:GetVertexColor()
    shown(8008)
    t.held = unit.face:GetVertexColor()
    check(t.gone < 0.5 and t.held > 0.9, ("its button is dimmed while it shows one the bags hold none of (%s, %s)")
        :format(tostring(t.gone), tostring(t.held)))
    -- each item's tooltip is read once, however often it is drawn
    t.reads = W.tipReads
    for _ = 1, 3 do shown(8008); shown(5514); shown(6948) end
    check(t.reads == 3 and W.tipReads == 3, ("each item's tooltip is read once (%s, then %s)"):format(tostring(t.reads),
        tostring(W.tipReads)))
    -- a client with no tooltip data: off a tooltip of the addon's own, made with no template of the game's
    F.conjured, W.noTipData = {}, true
    check(shown(8008) == "1" and shown(5514) == "0" and shown(6948) == "" and F.itemTip ~= nil
        and F.itemTip.template == nil and F.itemTip.name == F.ITEM_TIP and not F.itemTip:IsShown(),
        ("on a client that gives no tooltip data the same, read off a tooltip of the addon's own ([%s] [%s] [%s])")
        :format(tostring(shown(8008)), tostring(shown(5514)), tostring(shown(6948))))
    W.noTipData = nil
    -- An item's data not come yet: no number, and nothing kept of it; asked again once it has come.
    W.items[8010] = { sub = 0, conjured = true, unknown = true }
    W.bags[#W.bags + 1] = 8010
    t.early = F.UsedUp(8010)
    W.items[8010].unknown = nil
    check(t.early == false and F.UsedUp(8010) == true, "an item whose data has not come is asked again when it has")
    -- The bar's own word, of an item a slot holds: one used up that is not conjured gets its number, and a conjured
    -- one that lasts gets none.
    W.items[7302], W.items[8009] = { sub = 0 }, { sub = 0, conjured = true, lasts = true }
    W.bags[#W.bags + 1], W.bags[#W.bags + 2] = 7302, 8009
    F.Stack(host, { kind = "item", id = 7302 })
    F.Stack(host, { kind = "item", id = 8009 })
    for _ = 1, 4 do flushAll() end
    flyout = F.At("ActionButton9")
    unit = F.UnitOf(flyout)
    t.before = number(7302) == "" and number(8009) == "1"
    W.placed = W.placed or {}
    t.was20, t.was21 = W.placed[20], W.placed[21]
    W.placed[20], W.placed[21] = { "item", 7302 }, { "item", 8009 }
    NS.Bars.ActionAt(20)
    NS.Bars.ActionAt(21)
    check(t.before and number(7302) == "1" and number(8009) == "",
        ("the game's word on a bar slot holding the item is taken over the tooltip's: used up and not conjured, its "
        .. "number; conjured and lasting, none (%s [%s] [%s])"):format(tostring(t.before), tostring(number(7302)),
        tostring(number(8009))))
    W.placed[20], W.placed[21] = t.was20, t.was21
    -- one with charges: more uses than there are of it
    W.items[7303], W.uses = { sub = 0 }, { [7303] = 3 }
    W.bags[#W.bags + 1] = 7303
    F.Stack(host, { kind = "item", id = 7303 })
    for _ = 1, 4 do flushAll() end
    flyout = F.At("ActionButton9")
    unit = F.UnitOf(flyout)
    check(number(7303) == "3", ("an item with charges has the number of its uses ([%s])"):format(tostring(number(7303))))
    flyout.showLast, flyout.last = nil, nil
    while #F.Full(flyout) > t.base do F.Remove(flyout, #flyout.entries) end
    W.items, W.bags, W.counts, W.uses, W.tipReads = nil, nil, nil, nil, nil
    NS.Bars.usedUp, F.conjured = {}, {}
    F.SetHiding(t.hiding)
    F.Apply()
    for _ = 1, 4 do flushAll() end
end

print("a right-click set to cast the ability shown runs a macro shown from its own click")
do
    local F = NS.Flyouts
    KEEP_BIND.Start()
    local body = "/cast Spell 9802"
    CreateMacro("TEST rclick", 134400, body)
    fire("UPDATE_MACROS")
    flushAll()
    local entry = NS.Macros.Entry(GetMacroIndexByName("TEST rclick"))
    local host = W.frames.ActionButton9
    F.Stack(host, entry)
    for _ = 1, 4 do flushAll() end
    local flyout = F.At("ActionButton9")
    flyout.showLast = true
    flyout.last = { kind = "macro", id = entry.id, text = entry.text }
    F.SetSets(flyout, { clickRight = "cast" })
    for _ = 1, 4 do flushAll() end
    flyout = F.At("ActionButton9")
    local unit = F.UnitOf(flyout)
    local icon
    for _, frame in ipairs(unit.entries) do
        if frame.entry and frame.entry.kind == "macro" then icon = frame end
    end
    if icon then root():SetAttribute("last" .. unit.index, icon:GetName()) end
    local casts, within = #W.casts, W.macroWithin or 0
    rightClick(host)
    flushAll()
    local ran = W.casts[casts + 1]
    -- run by the bar button's own click, by its name, as the icon's own click runs it: no macro within a macro
    local byText = icon ~= nil and ran ~= nil and ran == "macro:" .. tostring(icon.attrs.macro)
        and host.attrs["*macro-ffcast"] == icon.attrs.macro and (W.macroWithin or 0) == within
    -- and a spell shown after it is the clicker's again, by the /click
    local spellIcon
    for _, frame in ipairs(unit.entries) do
        if frame.entry and frame.entry.kind == "spell" then spellIcon = spellIcon or frame end
    end
    if spellIcon then root():SetAttribute("last" .. unit.index, spellIcon:GetName()) end
    casts = #W.casts
    rightClick(host)
    flushAll()
    local ownIcon = spellIcon ~= nil and W.casts[casts + 1] ~= nil and W.casts[casts + 1]:find("^spell:") ~= nil
        and host.attrs["*macro-ffcast"] == nil and host.attrs["*macrotext-ffcast"] == "/click " .. unit.clicker:GetName()
    F.SetSets(flyout, { clickRight = F.DEFAULT })
    flyout.showLast, flyout.last = nil, nil
    F.Remove(flyout, #flyout.entries)
    DeleteMacro("TEST rclick")
    fire("UPDATE_MACROS")
    F.Apply()
    for _ = 1, 4 do flushAll() end
    check(byText and ownIcon, ("a right-click casting the macro its button shows runs it from the click itself, by "
        .. "its name, never from within the /click of the clicker; a spell shown after it goes by the clicker again "
        .. "(%s %s; ran %s)"):format(tostring(byText), tostring(ownIcon), tostring(ran)))
end

print("Keybind action: Casts its icons in sequence for every flyout, and a flyout's own word over it")
do
    local F = NS.Flyouts
    KEEP_BIND.Start()
    F.SetKeyAction(nil, "turn")
    for _ = 1, 4 do flushAll() end
    local flyout = F.At("ActionButton9")
    local unit = F.UnitOf(flyout)
    local every = F.InOrder(flyout) and F.KeyAction(flyout) == "turn" and F.KeyAction() == "turn"
        and root().attrs["caster" .. unit.index] ~= nil and flyout.order == nil
    -- its own "Opens the flyout" over that: its key opens it
    F.SetKeyAction(flyout, "open")
    for _ = 1, 4 do flushAll() end
    flyout = F.At("ActionButton9")
    unit = F.UnitOf(flyout)
    local own = not F.InOrder(flyout) and F.KeyAction(flyout) == "open" and F.KeyActionOwn(flyout) == "open"
        and root().attrs["caster" .. unit.index] == nil
    tap("9")
    local opens = unit.menu:IsShown()
    tap("9")
    -- back to the profile's word, and the profile's back as shipped
    F.SetKeyAction(flyout, F.DEFAULT)
    F.SetKeyAction(nil, "open")
    for _ = 1, 4 do flushAll() end
    flyout = F.At("ActionButton9")
    local back = not F.InOrder(flyout) and flyout.order == nil and NS.Profiles.Data().order == nil
        and F.KeyActionOwn(flyout) == nil and F.KeyAction() == "open"
    check(every and own and opens and back, ("Casts its icons in sequence as the setting for every flyout casts in turn; a "
        .. "flyout's own Opens the flyout over it opens it; both set back leave nothing behind (%s %s %s %s)"):format(
        tostring(every), tostring(own), tostring(opens), tostring(back)))
end

print("in turn for every flyout: its key pressed again and the wheel out of use, saying why; help or harm still offered")
do
    local F, A = NS.Flyouts, NS.Arrange
    local flyout = KEEP_BIND.Start()
    NS.ProfileUI.Build()
    local wasLast = F.ShowLast()
    F.SetShowLast(true)
    F.SetKeyAction(nil, "turn")
    for _ = 1, 4 do flushAll() end
    A.Refresh()
    local w = NS.ProfileUI.panel.arrange
    local twiceOut = not w.twice:IsEnabled() and w.twice.warn == A.TEXT.twiceNot
    local wheelOut = not w.wheel:IsEnabled() and w.wheel.warn == A.TEXT.wheelTurn
    -- a flyout in turn by the setting for every flyout alone: its help or harm box is still offered (it stands over)
    flyout = F.At("ActionButton9")
    NS.Icon.Open(flyout)
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    local box = NS.Icon.advanced.helpHarm
    local offered = F.InOrder(flyout) and flyout.order == nil
        and (box:IsEnabled() or F.HelpHarmSpells(flyout) == nil)
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    -- its own in-turn: the box out of use, saying how to get it
    F.SetKeyAction(flyout, "turn")
    flyout = F.At("ActionButton9")
    NS.Icon.Open(flyout)
    NS.Icon.tabs[2].scripts.OnClick(NS.Icon.tabs[2])
    W.tipLines = nil
    box.scripts.OnEnter(box)
    local says = false
    for _, line in ipairs(W.tipLines or {}) do
        if line[1] == NS.Icon.TEXT.helpHarmNot then says = true end
    end
    local ownOut = not box:IsEnabled() and says
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    F.SetKeyAction(F.At("ActionButton9"), F.DEFAULT)
    F.SetKeyAction(nil, "open")
    F.SetShowLast(wasLast)
    for _ = 1, 4 do flushAll() end
    A.Refresh()
    check(twiceOut and wheelOut and offered and ownOut and w.twice:IsEnabled(), ("with every flyout's key casting in "
        .. "turn, its key pressed again and the wheel are out of use, saying why; a flyout in turn by that alone still "
        .. "offers help or harm; by its own word the box is out of use, saying how to get it (%s %s %s %s)"):format(
        tostring(twiceOut), tostring(wheelOut), tostring(offered), tostring(ownOut)))
end

print("a ring's center icon: the size of its icons as shipped, the bar button's, or none; the ring closer in to match")
do
    local F = NS.Flyouts
    KEEP_BIND.Start()
    NS.ProfileUI.Build()
    F.SetStyle("center")
    for _ = 1, 4 do flushAll() end
    local flyout = F.At("ActionButton9")
    local unit = F.UnitOf(flyout)
    NS.Arrange.Refresh()
    local row = NS.ProfileUI.panel.stylePart.rows.hub
    local icons = unit.hub.shown and unit.hub:GetScale() == 1 and row.drop:IsShown()
        and row.drop.Text.text == "Same size as its icons"
    local nearIcons = unit.reach
    F.SetHub("button")
    flyout = F.At("ActionButton9")
    unit = F.UnitOf(flyout)
    local big = unit.hub.shown and unit.hub:GetScale() > 1 and unit.reach > nearIcons
    F.SetHub("hidden")
    flyout = F.At("ActionButton9")
    unit = F.UnitOf(flyout)
    local none = not unit.hub.shown and unit.reach <= nearIcons
    -- its own word over the setting for every flyout
    F.SetSets(flyout, { hub = "icons" })
    flyout = F.At("ActionButton9")
    unit = F.UnitOf(flyout)
    local own = unit.hub.shown and unit.hub:GetScale() == 1
    F.SetSets(flyout, { hub = F.DEFAULT })
    F.SetHub("icons")
    -- around its button with nothing over it, its middle is the button: no row for it
    F.SetStyle("button")
    F.SetRing("none")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    local noRow = not row.drop:IsShown()
    F.SetRing("forever")
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    check(icons and big and none and own and noRow, ("Center icon: the size of its icons as shipped, the bar button's "
        .. "with the ring further out, none with it closer in; a flyout's own word over that; no row where the button is "
        .. "its middle (%s %s %s %s %s)"):format(tostring(icons), tostring(big), tostring(none), tostring(own),
        tostring(noRow)))
end

print("a flyout's own Hints word over Show hints in tooltips, on its bar button's tooltip")
do
    local F = NS.Flyouts
    KEEP_BIND.Start()
    local host = W.frames.ActionButton9
    local flyout = F.At("ActionButton9")
    local function hinted()
        W.tipLines = nil
        GameTooltip:SetOwner(host, "ANCHOR_RIGHT")
        GameTooltip:SetAction(9)
        for _, line in ipairs(W.tipLines or {}) do
            if line[1] == NS.Icon.HINT.off then return true end
        end
        return false
    end
    local asShipped = hinted()
    F.SetSets(flyout, { hints = false })
    local ownOff = not hinted()
    NS.Profiles.SetHints(false)
    F.SetSets(flyout, { hints = true })
    local ownOn = hinted()
    F.SetSets(flyout, { hints = F.DEFAULT })
    local everyOff = not hinted()
    NS.Profiles.SetHints(true)
    check(asShipped and ownOff and ownOn and everyOff, ("its own Hidden takes its hints away with them on for every "
        .. "flyout, its own Shown gives them with them off, Default follows the setting (%s %s %s %s)"):format(
        tostring(asShipped), tostring(ownOff), tostring(ownOn), tostring(everyOff)))
end

print("every icon of a ring keeps the same gap from its center icon, those at a slant too")
do
    local F, Art = NS.Flyouts, NS.Art
    local flyout = KEEP_BIND.Start()
    -- the gap between a square icon and the square center icon: along the side nearest it
    local function gap(x, y) return math.max(math.abs(x), math.abs(y)) - Art.ICON end
    local even, least = true, math.huge
    for n = 1, 6 do
        local reach, axis = F.CircleReach(flyout, n)
        local gaps = {}
        for i = 1, n do
            local x, y = F.CircleSpot(i, n, reach, axis)
            gaps[i] = gap(x, y)
            least = math.min(least, gaps[i])
        end
        for i = 2, n do
            if math.abs(gaps[i] - gaps[1]) > 0.5 then even = false end
        end
    end
    -- as laid out: a ring of three at the screen's center, its center icon the size of its icons
    F.SetStyle("center")
    for _ = 1, 4 do flushAll() end
    flyout = F.At("ActionButton9")
    local unit = F.UnitOf(flyout)
    local laid = {}
    for i = 1, #flyout.entries do
        local p = entry(unit.index, i).point
        laid[i] = p and gap(p[4], p[5]) or -1
    end
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    local sameLaid = true
    for i = 2, #laid do
        if math.abs(laid[i] - laid[1]) > 0.5 then sameLaid = false end
    end
    check(even and least >= NS.Flyouts.RING_GAP - 0.01 and sameLaid and laid[1] >= NS.Flyouts.RING_GAP - 0.01,
        ("each icon of a ring of up to six the same gap from the center icon, none nearer than the ring's gap; laid "
        .. "out so (%s %.1f %s %s)"):format(tostring(even), least, tostring(sameLaid), table.concat(laid, ",")))
end

print("a ring picks within the mouse's quarter around its middle: an icon below it only with the mouse below")
do
    local F = NS.Flyouts
    KEEP_BIND.Start()
    F.SetStyle("button")
    for _ = 1, 4 do flushAll() end
    local flyout = F.At("ActionButton9")
    local unit = F.UnitOf(flyout)
    local span = F.AIM_SPAN
    local function casts(i) return "spell:" .. tostring(entry(unit.index, i).attrs.spell) end
    -- the mouse at dx, dy from the ring's middle as the key is let go: the icon cast, and the one lit while held
    local function pick(dx, dy)
        press("9")
        unit.aimer.mouseAt = { 0.5 + dx / span, 0.5 + dy / span }
        local lit = F.Aimed and F.Aimed(unit)
        local before = #W.casts
        release("9")
        return #W.casts == before + 1 and W.casts[#W.casts] or "none", lit
    end
    -- three icons: the top one, the lower right, the lower left
    local upLeft = pick(-88, 43)
    local upRight = pick(88, 43)
    local downLeft = pick(-88, -43)
    local downRight = pick(88, -43)
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    check(upLeft == casts(1) and upRight == casts(1) and downLeft == casts(3) and downRight == casts(2),
        ("up and to the left or right of the ring's middle the top icon; below, the lower icon on that side (%s %s %s %s)")
        :format(upLeft, upRight, downLeft, downRight))
end

print("the sample button by the indicator's row follows each pick; no sample ring; the rows keep their spacing")
do
    local F = NS.Flyouts
    KEEP_BIND.Start()
    NS.ProfileUI.Build()
    local panel = NS.ProfileUI.panel
    local rows, button = panel.styleRows, panel.lookPart.sample
    F.SetStyle("standard")
    NS.Arrange.Refresh()
    local arrowOn = button:IsShown() and button.arrow:IsShown() and button.ring == nil
        and button.icon:GetTexture() == "Interface\\Icons\\INV_Misc_Bag_10"
    -- in the indicator's row, at the page's right edge
    local function edged()
        local row = button.row
        local from, to = row.points[#row.points - 1], row.points[#row.points]
        return button.point[1] == "RIGHT" and button.point[2] == row and from[2] == rows.indicator.drop
            and from[1] == "TOPLEFT" and to[1] == "RIGHT" and to[2] == panel.content and to[4] == -16
    end
    arrowOn = arrowOn and edged()
    F.SetIndicator("hidden")
    NS.Arrange.Refresh()
    local arrowOff = button:IsShown() and not button.arrow:IsShown()
    F.SetIndicator("shown")
    -- a Radial style: the ring's dots on it where set, by the indicator's row still
    F.SetStyle("button")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    local shown = button:IsShown() and button.dots.spot == "TOPRIGHT" and not button.arrow:IsShown() and edged()
    F.SetRingMark("BOTTOMLEFT")
    NS.Arrange.Refresh()
    local moved = button.dots.spot == "BOTTOMLEFT"
    F.SetIndicator("hidden")
    NS.Arrange.Refresh()
    local gone = not button.dots.shown
    F.SetIndicator("shown")
    F.SetRingMark("TOPRIGHT")
    -- the rows a row apart
    local step = -rows.spread.drop.point[5] - -rows.ring.drop.point[5]
    local clear = step == 30
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    -- shown on mouseover: nothing on the sample until the mouse rests on it, then faded in; out again once it leaves
    for _, mode in ipairs({ "hover", "anyhover" }) do
        F.SetIndicator(mode)
        NS.Arrange.Refresh()
        local tick = button.scripts.OnUpdate
        local off = not button.arrow:IsShown()
        tick(button, 1)
        off = off and not button.arrow:IsShown()
        button.over = true
        tick(button, 0.05)
        local resting = not button.arrow:IsShown()
        tick(button, 0.15)
        tick(button, 0.05)
        local coming = button.arrow:IsShown() and button.arrow.alpha > 0
        tick(button, 1)
        local full = button.arrow.alpha == 1
        button.over = nil
        tick(button, 0.1)
        local stays = button.arrow.alpha == 1
        tick(button, 0.4)
        tick(button, 1)
        check(off and resting and coming and full and stays and not button.arrow:IsShown(),
            ("%s: the sample shows its arrow only with the mouse on it, fading as a flyout's button does "
            .. "(%s %s %s %s %s)"):format(mode, tostring(off), tostring(resting), tostring(coming), tostring(full),
            tostring(stays)))
    end
    F.SetIndicator("shown")
    NS.Arrange.Refresh()
    check(button.scripts.OnUpdate == nil and button.arrow:IsShown() and button.arrow.alpha == 1,
        "shown at all times again: the arrow is there, and nothing runs for it")
    check(arrowOn and arrowOff and shown and moved and gone and clear,
        ("the sample button by the indicator's row shows the arrow or the dots as set, or none; no sample ring; it "
        .. "stands clear of the other rows (%s %s %s %s %s %s)"):format(tostring(arrowOn), tostring(arrowOff),
        tostring(shown), tostring(moved), tostring(gone), tostring(clear)))
end

print("Ring radius: a slider under Ring style for a Radial style, with its reset; a flyout's own word over it")
do
    local F = NS.Flyouts
    KEEP_BIND.Start()
    NS.ProfileUI.Build()
    local rows = NS.ProfileUI.panel.stylePart.rows
    F.SetStyle("standard")
    NS.Arrange.Refresh()
    local hidden = not rows.spread.drop:IsShown()
    F.SetStyle("button")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    local flyout = F.At("ActionButton9")
    local unit = F.UnitOf(flyout)
    local tight = unit.reach
    local slider, reset = rows.spread.drop, rows.spread.drop.reset
    local shown = slider:IsShown() and reset:IsShown() and not reset:IsEnabled()
    -- moved to 200%: twice as far out, the reset in use; the reset back to 100%
    F.SetRingSpread(2)
    NS.Arrange.Refresh()
    flyout = F.At("ActionButton9")
    unit = F.UnitOf(flyout)
    local wide = math.abs(unit.reach - 2 * tight) < 0.01 and reset:IsEnabled()
    reset.scripts.OnClick(reset)
    flyout = F.At("ActionButton9")
    unit = F.UnitOf(flyout)
    local back = F.RingSpread() == 1 and math.abs(unit.reach - tight) < 0.01 and NS.Profiles.Data().spread == nil
    -- its own 150% over the setting for every flyout
    F.SetSets(flyout, { spread = 1.5 })
    flyout = F.At("ActionButton9")
    unit = F.UnitOf(flyout)
    local own = math.abs(unit.reach - 1.5 * tight) < 0.01
    F.SetSets(flyout, { spread = F.DEFAULT })
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    check(hidden and shown and wide and back and own, ("Ring radius: not there for Standard; a slider and its reset "
        .. "for a Radial style; 200%% puts the icons twice as far out, the reset brings them back; a flyout's own word "
        .. "over it (%s %s %s %s %s)"):format(tostring(hidden), tostring(shown), tostring(wide), tostring(back),
        tostring(own)))
end

print("moving the Ring radius slider lays the flyouts out once, after it stops")
do
    local F = NS.Flyouts
    KEEP_BIND.Start()
    NS.ProfileUI.Build()
    F.SetStyle("button")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    local slider = NS.ProfileUI.panel.styleRows.spread.drop
    local was, laid = F.Apply, 0
    F.Apply = function(...)
        laid = laid + 1
        return was(...)
    end
    for value = 110, 150, 10 do slider:SetValue(value) end
    local during = laid
    local followed = F.RingSpread() == 1.5
    flushAll()
    local after = laid
    F.Apply = was
    F.SetRingSpread(1)
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    check(during == 0 and after == 1 and followed, ("five steps of the slider: no layout while it moves, one after "
        .. "(%d, %d), the setting kept at once (%s)"):format(during, after, tostring(followed)))
end

print("Reset All Settings on the General page, Reset Settings in a flyout's window, each asked first")
do
    local F, P, Icon = NS.Flyouts, NS.Profiles, NS.Icon
    local function settled() for _ = 1, 4 do flushAll() end end
    local shownPopup = StaticPopup_Show
    local asked
    StaticPopup_Show = function(which, text, _, data) asked = { which = which, text = text, run = data } end
    KEEP_BIND.Start()
    NS.ProfileUI.Build()
    local page = NS.ProfileUI.panel
    local button = page.resetAll
    check(button ~= nil and button.parent == page and button.point[1] == "TOPLEFT" and button.point[2] == page
        and button.text == "Reset All Settings", "at the top left of the General page, level with the search box")
    W.placed = W.placed or {}
    W.placed[9] = 9801
    fire("ACTIONBAR_SLOT_CHANGED", 9)
    settled()
    stack("ActionButton9", 9802)
    local flyout = F.At("ActionButton9")
    local many = #flyout.entries
    F.SetSize(1.5)
    F.SetStyle("button")
    F.SetHover(true)
    F.SetIndicator("hover")
    NS.Icon.SetOpacity(0.6)
    F.SetSets(flyout, { size = 0.8, keep = true })
    F.SetKey(flyout, 2, "F7")
    F.SetName(flyout, "Mine")
    settled()
    button.scripts.OnClick(button)
    check(asked ~= nil and asked.which == "FALLENSFLYOUTS_CONFIRM" and F.Size() == 1.5 and F.Style() == "button"
        and asked.text:find("Your flyouts stay", 1, true) ~= nil, "a click asks first, and changes nothing yet")
    asked.run()
    settled()
    local left = {}
    for key in pairs(P.Data()) do if key ~= "flyouts" then left[#left + 1] = key end end
    check(#left == 0 and F.Size() == 1 and F.Style() == "standard" and F.Hover() == false and F.Indicator() == "shown"
        and Icon.Opacity() == 0.95, "yes: every setting is its default again: " .. table.concat(left, ", "))
    flyout = F.At("ActionButton9")
    check(flyout ~= nil and #flyout.entries == many and flyout.entries[2].key == "F7" and flyout.name == "Mine"
        and F.Own(flyout, "size") == 0.8 and F.Own(flyout, "keep") == true,
        "the flyouts stay, each with its own settings, its keys and its name")
    W.combat, asked = true, nil
    button.scripts.OnClick(button)
    W.combat = false
    check(asked == nil, "in a fight it does not ask")

    -- a flyout's window: its own settings alone
    F.SetSize(1.2)
    F.SetKeyAction(flyout, "turn")
    F.SetShape(flyout, "LEFT", "LEFT")
    F.SetFace(flyout, true)
    F.SetSoonest(flyout, true)
    F.SetTip(flyout, "text", "words")
    settled()
    Icon.Open(flyout)
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    local adv = Icon.advanced
    button = adv.resetAll
    check(button:IsVisible() and button.point[1] == "TOPLEFT" and button.point[2] == adv and adv.finder.box.point[1]
        == "TOPRIGHT" and adv.finder.box.point[2] == adv and -adv.only.point[5] >= button.h,
        "over the window's settings too: the button at the left, the search box at the right, the words under them")
    button.scripts.OnClick(button)
    check(asked ~= nil and F.Own(flyout, "size") == 0.8, "a click asks first there too")
    asked.run()
    settled()
    check(flyout.sets == nil and flyout.order == nil and not F.Soonest(flyout) and flyout.side == nil and flyout.run == nil
        and flyout.face == nil and F.Size(flyout) == 1.2, "yes: the flyout goes by the settings for every flyout again")
    check(#flyout.entries == many and flyout.entries[2].key == "F7" and flyout.name == "Mine",
        "its icons, its keys and its name stay")
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    settled()
    check(F.Own(flyout, "size") == 0.8 and F.KeyAction(flyout) == "turn" and flyout.side == "LEFT" and flyout.face == true
        and F.Soonest(flyout) and flyout.tip == "words", "Cancel puts its own settings back, as after any pick there")
    Icon.Open(flyout)
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    button.scripts.OnClick(button)
    asked.run()
    W.frames.FallensFlyoutsIconPopup:OkayButton_OnClick()
    settled()
    check(flyout.sets == nil and flyout.order == nil and flyout.side == nil and flyout.tip == nil and #flyout.entries == many,
        "Okay keeps it")
    -- asked, and the window shut before the answer: nothing
    F.SetSets(flyout, { size = 0.8 })
    Icon.Open(flyout)
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    button.scripts.OnClick(button)
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    asked.run()
    check(F.Own(flyout, "size") == 0.8, "the window shut before the answer: nothing is changed")

    -- its search box: each row there now, found by its words; one picked is scrolled to and lit
    Icon.Open(flyout)
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    local finder = adv.finder
    local function type_(text)
        finder.box:SetText(text)
        finder.box.scripts.OnTextChanged(finder.box, true)
        local out = {}
        for _, row in ipairs(finder.list.rows) do
            if row:IsShown() then out[#out + 1] = row.entry.name end
        end
        return out
    end
    local found = type_("mouseover")
    check(finder.list:IsShown() and adv.view.scroll.alpha == 0 and #found >= 1 and found[1]:lower():find("mouseover") ~= nil,
        "typed in, the settings with that word, over the others: " .. table.concat(found, " | "))
    adv.view.content.rect = { 100, 540, 900, -400 }
    for _, key in ipairs({ "hover", "indicator" }) do
        adv.sets[key].rect, adv.labels[key].rect = { 300, 480, 300, 274 }, { 100, 280, 296, 280 }
    end
    finder.list.rows[1].scripts.OnClick(finder.list.rows[1])
    check(not finder.list:IsShown() and finder.box:GetText() == "" and adv.view.scroll.alpha == 1 and adv.view.glow ~= nil
        and adv.view.glow:IsShown(), "one picked: the settings are back, scrolled to it, and it is lit")
    -- what is typed as it stands: a tooltip that has its words apart from each other is not found by them
    local turn, seq, macro, two = type_("in turn"), type_("sequence"), type_("castsequence"), type_("cast sequence")
    check(#turn == 1 and turn[1] == "Keybind action" and seq[1] == "Keybind action" and macro[1] == "Keybind action"
        and two[1] == "Keybind action", ("the keybind's row is found by \"in turn\", alone, and by the game's word for "
        .. "it, whatever its choice is now: %s | %s | %s | %s"):format(table.concat(turn, ", "), tostring(seq[1]),
        tostring(macro[1]), tostring(two[1])))
    -- found by a choice of it: the row says which, after its name; found by its name, its name alone
    local function reads(text)
        type_(text)
        return finder.list.rows[1].name.text
    end
    local bySeq, byMacro, byName = reads("sequence"), reads("castsequence"), reads("keybind")
    check(bySeq == "Keybind action -> Casts its icons in sequence" and byMacro == bySeq and byName == "Keybind action",
        ("a row found by a choice of it reads its name, then that choice: %s | %s | %s"):format(tostring(bySeq),
        tostring(byMacro), tostring(byName)))
    local ring = type_("ring radius")
    local row = finder.list.rows[1]
    check(ring[1] ~= nil and row.where.text == NS.Search.TEXT.ring and row.entry.at() == adv.sets.style,
        "a ring's row, not there for this flyout: said so, and it leads to the style")
    type_("e")
    local every, lost = finder.list:IsShown(), {}
    for _, word in ipairs({ "size", "background", "direction", "modifier", "tooltip", "delete", "keybind" }) do
        if #type_(word) == 0 then lost[#lost + 1] = word end
    end
    check(not every and #lost == 0, "from two letters on; the rows of every part are found: " .. table.concat(lost, ", "))
    type_("size")
    Icon.tabs[1].scripts.OnClick(Icon.tabs[1])
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    check(finder.box:GetText() == "" and not finder.list:IsShown() and adv.view.scroll.alpha == 1,
        "the other tab and back: the search is empty, the settings there")
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    F.SetSets(flyout, { size = F.DEFAULT })
    F.SetSize(1)
    F.SetName(flyout, nil)
    StaticPopup_Show = shownPopup
    settled()
end

print("the search box over each settings page finds a setting and goes to it")
do
    local F, S = NS.Flyouts, NS.Search
    local general, pad = NS.ProfileUI.panel, NS.ControllerUI.panel
    F.SetStyle("standard")
    F.SetBack(true)
    general:Hide()
    pad:Hide()
    general:Show()
    flushAll()
    local box, list = S.box, S.list
    local function type_(text)
        box:SetText(text)
        box.scripts.OnTextChanged(box, true)
    end
    local function names()
        local out = {}
        for _, row in ipairs(list.rows) do
            if row:IsShown() then out[#out + 1] = row.entry.name end
        end
        return out
    end
    check(box:IsShown() and box.parent == general and box.point[1] == "TOPRIGHT" and box.point[2] == general
        and box.Instructions.text == "Search settings" and not list:IsShown(),
        "at the top right of the page, the game's search box; nothing typed, the page as it is")
    type_("m")
    local one = list:IsShown()
    type_("mouseover")
    local found = names()
    check(not one and list:IsShown() and general.scroll.alpha == 0 and found[1] == "Open a flyout on mouseover"
        and #found >= 2, "from two letters on, the settings with that word, those named so first: "
        .. table.concat(found, " | "))
    -- by a tooltip's words, by a choice's, and by two words in any order
    type_("zoom")
    local byTip = names()
    type_("classic")
    local byChoice = names()
    -- the keybind's row by the game's word for casting in turn, whatever its choice is now; and words that only stand
    -- apart in a tooltip find nothing
    type_("in turn")
    local inTurn = names()
    type_("sequence")
    local bySeq = names()
    type_("castsequence")
    local byMacro = names()
    type_("cast sequence")
    local byTwo2 = names()
    check(#inTurn == 1 and inTurn[1] == "Keybind action" and bySeq[1] == "Keybind action" and byMacro[1] == "Keybind action"
        and byTwo2[1] == "Keybind action", ("\"in turn\" finds the keybind's row alone; \"sequence\", \"castsequence\" "
        .. "and \"cast sequence\" find it first: %s | %s | %s | %s"):format(table.concat(inTurn, ", "), tostring(bySeq[1]),
        tostring(byMacro[1]), tostring(byTwo2[1])))
    -- the choice is named so wherever it is named, and its tooltip says both
    do
        local IT, AT, named = NS.Icon.TEXT, NS.Arrange.TEXT, true
        for _, words in ipairs({ IT.wheelNot, IT.helpHarmNot, AT.ringShutNot, AT.twiceNot, AT.wheelTurn }) do
            named = named and words:find('"' .. IT.doesTurn .. '"', 1, true) ~= nil
        end
        check(IT.doesTurn == "Casts its icons in sequence" and named and IT.keyTurnTip:find("in turn", 1, true) ~= nil
            and IT.keyTurnTip:find("/castsequence", 1, true) ~= nil, "the choice is \"Casts its icons in sequence\" "
            .. "wherever it is named, and its tooltip says in turn and /castsequence")
    end
    -- no choice is wider than the drop down it is listed in
    do
        local wide, cut = NS.Arrange.DropW(), {}
        local rows = { general.styleRows.style.drop, general.styleRows.indicator.drop, general.arrange.clicks.keyShown,
            general.arrange.clicks.clickLeft }
        for _, drop in ipairs(rows) do
            drop:GenerateMenu()
            for _, row in ipairs(drop.rows) do
                if #row.label * 7 + 46 > drop.w then cut[#cut + 1] = row.label end
            end
        end
        check(wide >= 200 and #cut == 0, ("every choice fits its drop down, all one width (%d): %s"):format(wide,
            table.concat(cut, ", ")))
    end
    -- found by a choice of it: the row says which, after its name; found by its name, its name alone
    do
        local function reads(text)
            type_(text)
            return list.rows[1].name.text
        end
        local seq, macro, classic, plain = reads("sequence"), reads("castsequence"), reads("classic"), reads("keybind")
        check(seq == "Keybind action -> Casts its icons in sequence" and macro == seq and classic == "Ring style -> Classic"
            and plain == "Keybind action", ("a row found by a choice of it reads its name, then that choice: %s | %s | %s "
            .. "| %s"):format(tostring(seq), tostring(macro), tostring(classic), tostring(plain)))
    end
    type_("action keybind")
    local byTwo = names()
    check(byTip[1] == "Scroll on its button to change the ability shown", "by what its tooltip says: "
        .. tostring(byTip[1]))
    check(byChoice[1] == "Ring style" and byTwo[1] == "Keybind action", "by a choice of it, and by two words in any order: "
        .. tostring(byChoice[1]) .. ", " .. tostring(byTwo[1]))
    type_("on")
    local all = #S.Find("on")
    check(all > 18 and #names() == all and list.scroll:GetVerticalScrollRange() > 0,
        ("all %d results are reachable in a scrolling list"):format(all))
    list.scroll:SetVerticalScroll(72)
    type_("zzzz")
    check(list.scroll:GetVerticalScroll() == 0 and #names() == 0 and list.none:IsShown() and list.none.text == "No setting of that name.", "with none, it says so")
    -- every one of them can be gone to: its page is one of the addon's, its control there
    local every, lost = S.Find("e"), {}
    for _, entry in ipairs(every) do
        local frame = entry.at and entry.at()
        if entry.at and not frame then lost[#lost + 1] = entry.name end
        if not (entry.on.name and entry.open()) then lost[#lost + 1] = entry.name .. " (no page)" end
        if entry.name:find("[:%%]$") then lost[#lost + 1] = entry.name .. " (its words)" end
    end
    check(#every > 35 and #lost == 0, ("each of the %d settings with an e in it has its page and its control: %s"):format(
        #every, table.concat(lost, ", ")))
    -- one on this page: the search is put away, the page scrolls to it, and it is lit
    local drop = general.arrange.hover
    local rects = { general.content.rect, drop.rect, drop.words.rect }
    general.content.rect = { 100, 700, 900, -400 }
    drop.rect, drop.words.rect = { 116, 142, 300, 274 }, { 146, 320, 296, 280 }
    type_("mouseover")
    list.rows[1].scripts.OnClick(list.rows[1])
    local glow = general.glow
    check(not list:IsShown() and box:GetText() == "" and general.scroll.alpha == 1 and glow ~= nil and glow:IsShown()
        and glow.point[2] == general.content and glow.point[4] == 12 and glow.point[5] == -596 and glow.w == 212
        and glow.h == 34, "one of this page: the page is back, scrolled to it, and it is lit")
    general.content.rect, drop.rect, drop.words.rect = rects[1], rects[2], rects[3]
    for _ = 1, 8 do flushAll() end
    W.queue[#W.queue + 1] = function() end
    for _ = 1, 4 do flushAll() end
    -- a row not there for the style in use: said in the list, and it goes to the style's own
    type_("ring radius")
    local row = list.rows[1]
    local frame = row.entry.at()
    check(row.entry.name == "Ring radius" and row.where.text == S.TEXT.ring and frame == general.styleRows.style.drop,
        "a ring's setting with flyouts in a row says what it needs, and goes to Flyout style")
    -- one on another page: that page is opened, and goes to it once it is up
    type_("new flyouts pick with")
    W.opened = nil
    box.scripts.OnEnterPressed(box)
    local asked = W.opened
    general:Hide()
    pad:Show()
    flushAll()
    check(asked == "sub:Controller" and box.parent == pad and box:GetText() == "" and not list:IsShown()
        and pad.scroll.alpha ~= 0, "Enter goes to the first, on another page here: the Controller page is opened, the box "
        .. "over it")
    -- not in a fight, where the game opens no page; Escape empties it
    W.combat = true
    type_("flyout size")
    W.opened = nil
    list.rows[1].scripts.OnClick(list.rows[1])
    local kept = W.opened == nil and W.errors[#W.errors] == S.TEXT.fight and list:IsShown()
    W.combat = false
    box.scripts.OnEscapePressed(box)
    box.scripts.OnTextChanged(box, true)
    check(kept and box:GetText() == "" and not list:IsShown(), "in a fight no other page is opened, saying why; Escape "
        .. "empties the box")
    pad:Hide()
end

print("a flyout's keybind with Ctrl, Alt or Shift held opens it or casts, where that is set; else it is the game's")
do
    local F = NS.Flyouts
    W.placed = W.placed or {}
    local hadBase = W.base["SHIFT-9"]
    W.base["SHIFT-9"] = "TOGGLESHEATH"
    KEEP_BIND.Start()
    local function unit() return F.UnitOf(F.At("ActionButton9")) end
    local function does(key) return GetBindingAction(key, true) end
    check(F.KeyMod(nil, "Shift") == "same" and does("SHIFT-9") == "TOGGLESHEATH", "as shipped the combination is the game's")
    -- cast with Shift held: what the button shows, the flyout shut; alone its key still opens it
    check(F.SetKeyMod("Shift", "cast") and does("SHIFT-9") == "CLICK FallensFlyoutsCaster" .. unit().index .. ":LeftButton"
        and opener("9") == unit().index, "set to cast, the combination is the button's that casts; the key alone opens it")
    local casts = #W.casts
    W.keyDown.SHIFT = true
    tap("SHIFT-9")
    W.keyDown.SHIFT = nil
    local cast = #W.casts == casts + 1 and not unit().menu:IsShown()
    tap("9")
    local opens = unit().menu:IsShown() and #W.casts == casts + 1
    tap("9")
    check(cast and opens, ("with Shift it casts the ability shown, %s; alone it opens the flyout"):format(
        tostring(W.casts[#W.casts])))
    -- the other way round: the key casts and with Shift it opens, its icons picked with Shift still held
    F.SetKeyAction(nil, "cast")
    F.SetKeyMod("Shift", "open")
    casts = #W.casts
    tap("9")
    local alone = #W.casts == casts + 1 and not unit().menu:IsShown()
    tap("SHIFT-9")
    local held = unit().menu:IsShown() and #W.casts == casts + 1
    tap("SHIFT-2")
    local picked = #W.casts == casts + 2 and W.casts[#W.casts] == "spell:9802" and not unit().menu:IsShown()
    -- held down, it stays open until it is let go
    press("SHIFT-9")
    tap("SHIFT-2")
    local stays = unit().menu:IsShown()
    release("SHIFT-9")
    local closed = not unit().menu:IsShown()
    check(alone and held and picked and stays and closed, ("the key casts, and with Shift opens it: its icons are picked "
        .. "with Shift still held, and held down it stays open (%s %s %s %s %s)"):format(tostring(alone), tostring(held),
        tostring(picked), tostring(stays), tostring(closed)))
    -- a flyout's own word over it
    F.SetSets(F.At("ActionButton9"), { keyShift = "same" })
    local own = does("SHIFT-9") == "TOGGLESHEATH"
    F.SetSets(F.At("ActionButton9"), { keyShift = F.DEFAULT })
    check(own and opener("SHIFT-9") == unit().index, "a flyout's own word on it goes over the setting for every flyout")
    -- another flyout's own key is that flyout's, whatever Shift does for this one
    W.base["SHIFT-9"] = "ACTIONBUTTON10"
    W.placed[10] = 9811
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    for _ = 1, 4 do flushAll() end
    stack("ActionButton10", 9812)
    W.cursor = nil
    fire("ACTIONBAR_HIDEGRID")
    rebound()
    for _ = 1, 4 do flushAll() end
    local ten = F.UnitOf(F.At("ActionButton10"))
    local its = "CLICK FallensFlyoutsCaster" .. ten.index .. ":LeftButton"
    local shut = does("SHIFT-9") == its
    F.Show(ten.index)
    local opened = does("SHIFT-9") == its
    F.Shut()
    check(shut and opened, "a key that is another flyout's own does that one's work, with a flyout open too")
    -- refused in a fight, and back as shipped
    W.combat = true
    local refused = F.SetKeyMod("Shift", "cast")
    W.combat = false
    F.SetKeyMod("Shift", "same")
    F.SetKeyAction(nil, "open")
    W.base["SHIFT-9"] = "TOGGLESHEATH"
    F.Apply()
    for _ = 1, 4 do flushAll() end
    check(refused == false and does("SHIFT-9") == "TOGGLESHEATH" and NS.Profiles.Data().keyShift == nil,
        "not changed in a fight; set back, the combination is the game's again")
    W.base["SHIFT-9"] = hadBase
    W.placed[10] = false
    fire("ACTIONBAR_SLOT_CHANGED", 10)
    offBars(F.List())
    for _ = 1, 4 do flushAll() end

    -- saved before, for all three mouse buttons at once: each button's
    local old = { clickShift = "win", clickCtrl = "none", clickLeftCtrl = "open" }
    check(NS.Profiles.ClicksSplit(old) and old.clickShift == nil and old.clickCtrl == nil
        and old.clickLeftShift == "win" and old.clickRightShift == "win" and old.clickMiddleShift == "win"
        and old.clickLeftCtrl == "open" and old.clickRightCtrl == "none" and not NS.Profiles.ClicksSplit(old),
        "a click with a key held as kept before is each mouse button's, one that has a word of its own keeping it")
end

print("in red under those rows: nothing opens a flyout, or no click opens a flyout's window")
do
    local F, I = NS.Flyouts, NS.Icon
    KEEP_BIND.Start()
    NS.ProfileUI.Build()
    NS.ProfileUI.panel:Show()
    NS.Arrange.Refresh()
    local part = NS.ProfileUI.panel.clicksPart
    local quiet = not part.warn:IsShown() and I.ClicksWarn(nil) == nil
    local stood = part.foot.point[2]
    F.SetClick("clickRight", "cast")
    NS.Arrange.Refresh()
    local noWindow = part.warn:IsShown() and part.warn.text == I.TEXT.noWin and part.foot.point[2] == part.warn
    check(F.CanOpen(nil) and not I.WinClick(nil) and part.warn.text:find(I.TEXT.doesWin, 1, true)
        and part.warn.text:find("editor", 1, true) and not part.warn.text:find(I.TEXT.doesOpen, 1, true),
        "a warning about editing with right-click set to cast names the editor action only")
    -- with a key held is enough
    F.SetClick("clickLeftAlt", "win")
    NS.Arrange.Refresh()
    local enough = not part.warn:IsShown() and part.foot.point[2] == stood
    F.SetClick("clickLeftAlt", "same")
    -- a flyout's own window, by its own
    local flyout = F.At("ActionButton9")
    F.SetSets(flyout, { clickMiddle = "win" })
    I.Open(flyout)
    I.tabs[2].scripts.OnClick(I.tabs[2])
    local ownFine = not I.advanced.warn:IsShown()
    F.SetSets(flyout, { clickMiddle = F.DEFAULT })
    I.Lay()
    local ownWarns = I.advanced.warn:IsShown() and I.advanced.warn.text == I.TEXT.noWin
    W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick()
    F.SetClick("clickRight", "win")
    -- nothing opens one: its key and both other buttons cast, and the mark on its button is hidden
    F.SetKeyAction(nil, "cast")
    F.SetClick("clickLeft", "cast")
    F.SetClick("clickMiddle", "cast")
    NS.Arrange.Refresh()
    local marked = not part.warn:IsShown()
    F.SetIndicator("hidden")
    NS.Arrange.Refresh()
    local noOpen = part.warn:IsShown() and part.warn.text == I.TEXT.noOpen
    F.SetKeyMod("Ctrl", "open")
    NS.Arrange.Refresh()
    local opened = not part.warn:IsShown()
    F.SetKeyMod("Ctrl", "same")
    F.SetIndicator("shown")
    F.SetClick("clickLeft", "open")
    F.SetClick("clickMiddle", "open")
    -- with a controller in use a click is no way to open one
    local pad = F.PadInUse
    F.PadInUse = function() return true end
    local noPad = I.ClicksWarn(nil) == I.TEXT.noOpenPad
    F.PadInUse = pad
    F.SetKeyAction(nil, "open")
    NS.Arrange.Refresh()
    check(quiet and noWindow and enough and ownFine and ownWarns and marked and noOpen and opened and noPad
        and not part.warn:IsShown(), ("a red line under the rows while no click opens a flyout's window, or nothing a "
        .. "flyout, on the page and in its window; a key held with one is enough (%s %s %s %s %s %s %s %s %s)"):format(tostring(quiet), tostring(noWindow),
        tostring(enough), tostring(ownFine), tostring(ownWarns), tostring(marked), tostring(noOpen), tostring(opened),
        tostring(noPad)))
end

print("settings with no effect say why, or are away; a center ring opened by the mouse closes; B picks its icon")
do
    local F, Icon, Arrange = NS.Flyouts, NS.Icon, NS.Arrange
    local function says(frame, words)
        W.tipLines = nil
        frame.scripts.OnEnter(frame)
        for _, line in ipairs(W.tipLines or {}) do
            if line[1] == words then return true end
        end
        return false
    end
    local function window(flyout)
        Icon.Open(flyout)
        Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
        return Icon.advanced
    end
    local function shut() W.frames.FallensFlyoutsIconPopup:CancelButton_OnClick() end
    local nine = W.frames.ActionButton9

    -- a ring at the screen's center opened by the mouse: two seconds to come to it, then it closes
    KEEP_BIND.Start()
    F.SetHover(true)
    F.SetStyle("center")
    for _ = 1, 4 do flushAll() end
    local unit = F.UnitOf(F.At("ActionButton9"))
    mouseEnter(nine)
    local opened = unit.menu:IsShown()
    mouseEnter(nil)
    driverPass(7)
    local waits = unit.menu:IsShown()
    driverPass(5)
    check(opened and waits and not unit.menu:IsShown(), ("a ring at the middle of the screen opened by the mouse waits for "
        .. "it, then closes (%s %s %s)"):format(tostring(opened), tostring(waits), tostring(unit.menu:IsShown())))
    F.SetHover(false)

    -- With the face buttons first each icon has its own side's, B the right one's, and no ring has both crosses. B
    -- picks that icon; with none on it, it shuts the flyout, as its button pressed again does either way.
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    local flyout = F.At("ActionButton9")
    local whole = true
    for count = 1, 8 do
        local entries = {}
        for i = 1, count do entries[i] = {} end
        for _, faces in ipairs({ true, false }) do
            local first = {}
            for i, pad in pairs(F.RingPads(entries, faces)) do
                local face = pad:find("^PAD%d") ~= nil
                whole = whole and face == ((i <= 4) == faces)
                if i <= 4 then first[#first + 1] = pad end
            end
            whole = whole and #first == math.min(4, count)
        end
    end
    local hadPads = { flyout.entries[1].pad, flyout.entries[2].pad }
    flyout.entries[2].pad = "PAD2"
    F.Apply()
    unit = F.UnitOf(F.At("ActionButton9"))
    local f = unit.index
    local function shows() return F.UnitOf(F.At("ActionButton9")).menu:IsShown() end
    F.Show(f)
    local casts = #W.casts
    tap("PAD2")
    local picked = #W.casts == casts + 1 and W.casts[#W.casts] == "spell:9802" and not shows()
    tap("9")
    local opens = shows()
    tap("9")
    local again = opens and not shows() and #W.casts == casts + 1
    flyout.entries[1].pad, flyout.entries[2].pad = hadPads[1], hadPads[2]
    F.Apply()
    F.Show(F.UnitOf(F.At("ActionButton9")).index)
    local before = shows()
    tap("PAD2")
    local byB = before and not shows() and #W.casts == casts + 1
    NS.Keys.Listen(flyout, 1, UIParent)
    NS.Keys.Heard("PAD2", true)
    local setAs = flyout.entries[1].pad == "PAD2" and NS.Keys.Waiting() == nil
    F.SetKey(flyout, 1, nil, true)
    check(whole and picked and again and byB and setAs, ("no ring mixes the pad's crosses; B picks the icon it is on, shuts "
        .. "a flyout with none on it, and can be set as an icon's; the flyout's own key pressed again shuts it (%s %s %s "
        .. "%s %s)"):format(tostring(whole), tostring(picked), tostring(again), tostring(byB), tostring(setAs)))

    -- a ring's look is its background's; what letting go of its key does is nothing to a key that casts
    F.SetStyle("button")
    for _ = 1, 4 do flushAll() end
    flyout = F.At("ActionButton9")
    NS.ProfileUI.Build()
    NS.ProfileUI.panel:Show()
    Arrange.Refresh()
    local ring, w = NS.ProfileUI.panel.styleRows.ring.drop, NS.ProfileUI.panel.arrange
    local usable = ring:IsEnabled() and w.ringShut:IsEnabled() and says(w.keep, Icon.TEXT.keepRing)
        and says(w.twice, Icon.TEXT.twiceRing)
    local adv = window(flyout)
    local inWindow = adv.sets.ring:IsEnabled() and adv.sets.ringShut:IsShown() and says(adv.sets.keep, Icon.TEXT.keepRing)
    shut()
    F.SetBack(false)
    F.SetKeyAction(nil, "cast")
    Arrange.Refresh()
    local grayed = not ring:IsEnabled() and says(ring, Arrange.TEXT.ringNeeds) and not w.ringShut:IsEnabled()
        and says(w.ringShut, Arrange.TEXT.ringShutNot) and not says(w.keep, Icon.TEXT.keepRing)
    adv = window(F.At("ActionButton9"))
    local away = not adv.sets.ring:IsEnabled() and says(adv.sets.ring, Icon.TEXT.ringNeeds) and not adv.sets.ringShut:IsShown()
    shut()
    F.SetKeyAction(nil, "open")
    F.SetBack(true)
    check(usable and inWindow and grayed and away, ("with no background the ring's look is out of use, and with a key that "
        .. "casts what letting go of it does, each saying why (%s %s %s %s)"):format(tostring(usable), tostring(inWindow),
        tostring(grayed), tostring(away)))

    -- the pad editor's Show and Hide Background: the look it had comes back, and the background with it
    F.SetRing("classic")
    F.SetPlate(false)
    local bare = not F.Plate() and F.Ring() == "none"
    F.SetPlate(true)
    local kept = F.Plate() and F.Ring() == "classic"
    F.SetBack(false)
    local none = not F.Plate()
    F.SetPlate(true)
    check(bare and kept and none and F.Plate() and F.Back() and F.Ring() == "classic",
        "Hide Background then Show Background gives a ring its own look back, not the plain plate")
    F.SetRing("forever")

    -- a ring cannot be turned, and says so on the Controller page
    NS.ControllerUI.Build()
    Arrange.Refresh()
    local turn = NS.ControllerUI.panel.arrange.turn
    local no = not turn:IsEnabled() and says(turn, Arrange.TEXT.turnNot)
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    Arrange.Refresh()
    check(no and turn:IsEnabled() and not says(turn, Arrange.TEXT.turnNot), "Turn is out of use for a ring, saying why")

    -- a client with no disc art (the classic kind): a ring's plate and dots are the game's round file, and where
    -- the dots stand is asked as on any client
    F.SetStyle("button")
    for _ = 1, 4 do flushAll() end
    W.noArt = "common-mask-circle"
    local holder = CreateFrame("Frame", nil, UIParent)
    local plate, marks, DISC = NS.Art.Disc(holder), NS.Art.Dots(holder), NS.Art.DISC_FILE
    NS.Art.LayDisc(plate, holder, 80, "forever")
    NS.Art.LayDots(marks, holder, true)
    -- (a drawn wheel of four sections: its dark plate with no rim of the disc's)
    NS.Art.LayDisc(plate, holder, 80, "gamepad", 60, 4)
    local dark = plate.fill.shown and not plate.rim.shown
    NS.Art.LayDisc(plate, holder, 80, "classic")
    Arrange.Refresh()
    adv = window(F.At("ActionButton9"))
    local asked = NS.ProfileUI.panel.styleRows.ringMark.drop:IsShown() and adv.sets.ringMark:IsShown()
    shut()
    W.noArt = nil
    check(DISC ~= nil and plate.rim.texture == DISC and plate.fill.texture == DISC and plate.fill.atlas == nil
        and plate.rim.shown and plate.fill.shown and dark and marks.shown == true
        and marks.pieces[1].dot.texture == DISC and marks.pieces[1].rim.texture == DISC and marks.pieces[4].dot.shown
        and asked,
        "where the client has no disc art, a ring's plate and its button's dots are drawn from the game's round "
        .. "file, and where the dots stand is asked")
    F.SetStyle("standard")
    for _ = 1, 4 do flushAll() end

    -- the icons' side of one whose key casts in turn says that none picked there shows
    flyout = F.At("ActionButton9")
    Icon.Open(flyout)
    local quiet = not Icon.own.casts:IsShown()
    -- where the row, the game's list and its "Choose an Icon" stand, and how high the list is
    local iconWindow = W.frames.FallensFlyoutsIconPopup
    local function laid()
        local list, words = iconWindow.IconSelector, iconWindow.BorderBox.IconSelectionText
        return ("%d %d %d %d"):format(-Icon.own.point[5], -list.point[5], list.height, -(words.point[5] or 0))
    end
    local plain = laid()
    -- "Choose an Icon", the search box and the kinds' drop down stand on one line: the middle of the drop down
    do
        local border = iconWindow.BorderBox
        local words, kinds, box = border.IconSelectionText, border.IconTypeDropdown, Icon.search
        local middle = -kinds.point[5] + kinds:GetHeight() / 2
        local onWords = false
        for _, one in ipairs(box.points) do
            if one[1] == "LEFT" and one[2] == words and one[3] == "RIGHT" and one[5] == 0 then onWords = true end
        end
        check(kinds:GetHeight() > 0 and kinds.point[1] == "TOPRIGHT" and -kinds.point[5] == 68 and words.point[1] == "LEFT"
            and words.point[3] == "TOPLEFT" and words.point[4] == 24 and -words.point[5] == middle and onWords,
            ("the three stand on one line, the middle of the drop down (%s; the words at %s, %s)"):format(tostring(middle),
            tostring(words.point[1]), tostring(words.point[5])))
    end
    shut()
    F.SetKeyAction(flyout, "turn")
    Icon.Open(F.At("ActionButton9"))
    local told = Icon.own.casts:IsShown() and Icon.own.casts.text == Icon.TEXT.nextShown
    local pushed = laid()
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    told = told and not Icon.own.casts:IsShown()
    -- its keybind opening it again, picked on the Settings side: back on the icons' side, all is where it was
    F.SetKeyAction(F.At("ActionButton9"), "open")
    Icon.tabs[1].scripts.OnClick(Icon.tabs[1])
    local restored = not Icon.own.casts:IsShown() and laid()
    F.SetKeyAction(F.At("ActionButton9"), "turn")
    shut()
    check(quiet and told, "the icons of a flyout whose keybind casts in turn: a line says its button shows the next one")
    local a, b = { plain:match("(%d+) (%d+) (%d+) (%d+)") }, { pushed:match("(%d+) (%d+) (%d+) (%d+)") }
    local room = b[1] - a[1]
    check(room >= 12 and b[2] - a[2] == room and a[3] - b[3] == room and b[4] - a[4] == room
        and -Icon.own.casts.point[5] >= 68 and restored == plain, ("the line stands under the window's divider, and all "
        .. "under it stands that much lower, the list that much shorter; gone, all is back (%s | %s | %s)"):format(plain,
        pushed, tostring(restored)))

    -- casting in turn passes over what cannot be cast: a spell not learned, an item none is held of
    flyout = F.At("ActionButton9")
    local function next() return W.frames["FallensFlyoutsCaster" .. F.UnitOf(flyout).index].attrs.spell end
    local first = next()
    W.unlearned = { [9801] = true }
    fire("SPELLS_CHANGED")
    for _ = 1, 4 do flushAll() end
    local second = next()
    W.unlearned = nil
    fire("SPELLS_CHANGED")
    for _ = 1, 4 do flushAll() end
    check(first == 9801 and second == 9802 and next() == 9801, ("cast in turn, one that cannot be cast is passed over, and "
        .. "has its turn again once it can (%s %s %s)"):format(tostring(first), tostring(second), tostring(next())))
    F.SetKeyAction(flyout, F.DEFAULT)

    -- a key pressed over an icon in the game's Quick Keybind Mode, with the flyout's icons taking none
    local quick = KeybindFrames_InQuickKeybindMode
    KeybindFrames_InQuickKeybindMode = function() return true end
    F.SetBind(false)
    unit = F.UnitOf(F.At("ActionButton9"))
    local entry = unit.entries[1]
    NS.Keys.Enter(entry)
    NS.Keys.Pressed("G", false)
    local refused = entry.entry.key == nil and tostring(W.errors[#W.errors]):find("so its icons take no keys", 1, true) ~= nil
    F.SetBind(true)
    unit = F.UnitOf(F.At("ActionButton9"))
    NS.Keys.Enter(unit.entries[1])
    NS.Keys.Pressed("G", false)
    local set = unit.entries[1].entry.key == "G"
    F.SetKey(F.At("ActionButton9"), 1, nil, false)
    NS.Keys.Leave()
    KeybindFrames_InQuickKeybindMode = quick
    check(refused and set, "in Quick Keybind Mode a key for an icon that takes none is refused, in red; else it is set")

    -- ranks kept in order: one moved out of it by hand goes back, and that is said
    offBars(F.List())
    KEEP_BIND.Start()
    flyout = F.At("ActionButton9")
    local names, subs = C_Spell.GetSpellName, C_Spell.GetSpellSubtext
    C_Spell.GetSpellName = function(id) return (id == 9802 or id == 9803) and "Ranked Spell" or names(id) end
    C_Spell.GetSpellSubtext = function(id) return (id == 9802 and "Rank 1") or (id == 9803 and "Rank 2") or subs(id) end
    F.Apply()
    local errors = #W.errors
    F.Move(flyout, 3, 2)
    local back = flyout.entries[2].id == 9802 and #W.errors == errors + 1
        and W.errors[#W.errors]:find("so its ranks stay in order", 1, true) ~= nil
    F.Move(flyout, 1, 3)
    C_Spell.GetSpellName, C_Spell.GetSpellSubtext = names, subs
    check(back and #W.errors == errors + 1, "a rank moved by hand out of its order goes back, saying why; another spell "
        .. "moved says nothing")
    F.Move(flyout, 3, 1)

    -- a flyout that fills itself has no rows for what it goes by its kind for
    flyout.auto = "food"
    Icon.Open(flyout)
    Icon.tabs[2].scripts.OnClick(Icon.tabs[2])
    local own = not Icon.advanced.sets.hide:IsShown() and not Icon.advanced.sets.ranks:IsShown()
        and Icon.advanced.sets.bind:IsShown()
    shut()
    flyout.auto = nil
    check(own, "a flyout that fills itself: no rows for items of none or spell ranks")
end

do
    local F = NS.Flyouts
    local flyout = KEEP_BIND.Start()
    for _, cast in ipairs({ false, true }) do
        flyout.order, flyout.sets = nil, { keyShown = cast }
        F.SetKeyAction(nil, "turn")
        local own = F.KeyActionOwn(flyout)
        local before = #W.casts
        tap("9")
        local opened = F.Open() ~= nil
        local used = #W.casts - before
        check(F.KeyAction(flyout) == own and opened == (not cast) and used == (cast and 1 or 0),
            ("saved key action %s retained under a new in-turn default (actual %s, opened %s, casts %d)")
                :format(own, F.KeyAction(flyout), tostring(opened), used))
        F.Shut()
    end
    F.SetKeyAction(nil, "open")
    F.SetKeyAction(flyout, F.DEFAULT)
end

do
    local F, Art = NS.Flyouts, NS.Art
    local flyout = KEEP_BIND.Start()
    for _, hub in ipairs(F.HUBS) do
        flyout.sets = { style = "center", hub = hub }
        local closest = math.huge
        for n = 2, F.MAX do
            local reach, axis = F.CircleReach(flyout, n)
            for i = 1, n do
                local x, y = F.CircleSpot(i, n, reach, axis)
                for j = i + 1, n do
                    local u, v = F.CircleSpot(j, n, reach, axis)
                    closest = math.min(closest, math.max(math.abs(x - u), math.abs(y - v)))
                end
            end
        end
        check(closest >= Art.ICON + F.RING_GAP - 0.01,
            ("ring with center %s keeps a gap between square icons at 100%% (%.2f)"):format(hub, closest - Art.ICON))
    end
    flyout.sets = nil
    F.Apply()
end

do
    local F = NS.Flyouts
    local flyout = KEEP_BIND.Start()
    CreateMacro("TEST ring", 134400, "/cast Spell 9802")
    fire("UPDATE_MACROS")
    flushAll()
    F.Stack(W.frames.ActionButton9, NS.Macros.Entry(GetMacroIndexByName("TEST ring")))
    F.SetSets(flyout, { style = "center" })
    flushAll()
    for _, fight in ipairs({ false, true }) do
        if fight then KEEP_BIND.Fight(true) end
        local unit = F.UnitOf(flyout)
        local aim, span = unit.aimer, F.AIM_SPAN
        aim.rect = { 0, span, span, 0 }
        local wasX, wasY = W.mouseX, W.mouseY
        for _, i in ipairs({ 4, 1 }) do
            local icon = unit.entries[i]
            local before = #W.casts
            press("9")
            local x, y = icon.point[4], icon.point[5]
            aim.mouseAt = { 0.5 + x / span, 0.5 + y / span }
            W.mouseX = (span / 2 + x) * aim:GetEffectiveScale()
            W.mouseY = (span / 2 + y) * aim:GetEffectiveScale()
            local lit = F.Aimed(unit)
            release("9")
            local kind = i == 4 and "macro" or "spell"
            check(lit == icon and #W.casts == before + 1 and W.casts[#W.casts] == kind .. ":" .. tostring(icon.attrs[kind])
                and not unit.menu:IsShown(), "ring release casts just the highlighted " .. kind .. ", fight " .. tostring(fight))
        end
        W.mouseX, W.mouseY = wasX, wasY
        aim.rect, aim.mouseAt = nil, nil
        if fight then KEEP_BIND.Fight(false) end
    end
    for _, close in ipairs({ true, false }) do
        F.SetSets(flyout, { keep = true, ringShut = close })
        flushAll()
        for _, fight in ipairs({ false, true }) do
            if fight then KEEP_BIND.Fight(true) end
            local unit = F.UnitOf(flyout)
            local before = #W.casts
            press("9")
            unit.aimer.mouseAt = { 0.5, 0.8 }
            tap("2")
            local first = #W.casts
            release("9")
            check(first == before + 1 and #W.casts == first and unit.menu:IsShown() == not close,
                ("keeping a ring open after an explicit pick never casts again on release, fight %s, close %s (%d casts)")
                    :format(tostring(fight), tostring(close), #W.casts - before))
            unit.aimer.mouseAt = nil
            if not close then tap("ESCAPE") end
            if fight then KEEP_BIND.Fight(false) end
        end
    end
    F.SetSets(flyout, { keep = F.DEFAULT, ringShut = F.DEFAULT })
    F.Remove(flyout, #flyout.entries)
    DeleteMacro("TEST ring")
    fire("UPDATE_MACROS")
    F.SetSets(flyout, { style = F.DEFAULT })
    flushAll()
end

print("the sample button is a bar button's size, its indicator at the size it has on one")
do
    local Art = NS.Art
    NS.ProfileUI.Build()
    NS.Flyouts.SetStyle("button")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    local button = NS.ProfileUI.panel.lookPart.sample
    local scale = button:GetScale()
    local real = Art.ICON * scale
    local dot = button.dots.pieces[1].dot
    local dotReal = dot.w and dot.w * scale
    local arrowReal = button.arrow.w and button.arrow.w * scale
    NS.Flyouts.SetStyle("standard")
    for _ = 1, 4 do flushAll() end
    NS.Arrange.Refresh()
    check(math.abs(real - Art.BUTTON) < 0.01 and dotReal ~= nil and math.abs(dotReal - 6) < 0.01
        and arrowReal ~= nil and math.abs(arrowReal - 18) < 0.01, ("as large as a bar button (%.1f), a ring's dot %s "
        .. "and the arrow %s across, as on one"):format(real, tostring(dotReal), tostring(arrowReal)))
end

for _, file in ipairs(tocFiles()) do
    local text = io.open(file):read("a")
    check(not (text:find("FallensFlyoutsDev")),
        file .. " names nothing of the dev folder")
    -- Chat is not for telling what the player has just done and can see. No file that ships writes
    -- to it; a line for someone new or about an update is added here by name when one is wanted.
    if file:find("Welcome%.lua$") then
        -- the one line it writes: the thanks for an update (W.Announce)
        local said
        text, said = text:gsub("DEFAULT_CHAT_FRAME:AddMessage%(SAY%.thanks:format%(", "", 1)
        text = text:gsub("%-%- luacheck: read globals DEFAULT_CHAT_FRAME", "", 1)
        check(said == 1, file .. " writes one line to chat, the thanks for an update")
    end
    check(not text:find("DEFAULT_CHAT_FRAME", 1, true) and not text:find("ChatFrame", 1, true) and not text:find("ns.Say(", 1, true)
        and not text:find("[^%w_.]print%("), file .. " writes nothing to chat")
end

-- The toc's clients: Forever (16xxx), Retail (11xxxx and up), Classic Era (115xx), TBC Anniversary (205xx) and
-- MoP Classic (505xx), each listed, and no other; a release goes out to the players of every client listed
do
    local line
    for l in io.lines("FallensFlyouts.toc") do
        line = line or l:gsub("\r", ""):match("^## Interface:%s*(.+)$")
    end
    local CLIENTS = { forever = { 16000, 17000 }, retail = { 110000, 1000000 }, era = { 11500, 11600 },
        tbc = { 20500, 20600 }, mists = { 50500, 50600 } }
    local seen, others = {}, {}
    for n in (line or ""):gmatch("%d+") do
        local v, known = tonumber(n), false
        for name, span in pairs(CLIENTS) do
            if v >= span[1] and v < span[2] then seen[name], known = true, true end
        end
        if not known then others[#others + 1] = n end
    end
    local lacking = {}
    for name in pairs(CLIENTS) do
        if not seen[name] then lacking[#lacking + 1] = name end
    end
    table.sort(lacking)
    check(line ~= nil and #others == 0 and #lacking == 0,
        ("the toc lists Forever, Retail, Classic Era, TBC Anniversary and MoP Classic, and no other client: %s "
        .. "(not one of them: %s; not listed: %s)"):format(tostring(line), table.concat(others, " "),
        table.concat(lacking, " ")))
end

print(fails == 0 and "FLYOUTS TEST: PASS" or ("FLYOUTS TEST: FAIL (" .. fails .. ")"))
os.exit(fails == 0 and 0 or 1)
