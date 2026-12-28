local _, ns = ...
-- luacheck: read globals GamepadActionBarEditFrame hooksecurefunc InCombatLockdown GetCursorInfo ClearCursor
-- luacheck: read globals CreateFrame UIParent unpack geterrorhandler PlaceAction InputPromptLegends
-- luacheck: read globals C_Spell C_Item PickupMacro GetMacroInfo GAMEPAD_FACE_LEFT GAMEPAD_FACE_TOP GAMEPAD_FACE_RIGHT
-- luacheck: read globals GAMEPAD_PROMPT_DIVIDER_SLASH FRAME_ACTION_EDIT_ACTION_BAR FRAME_ACTION_CANCEL
-- luacheck: read globals GAMEPAD_FACE_BOTTOM GetTime C_Timer FRAME_ACTION_UNBIND
-- luacheck: read globals SetOverrideBindingClick ClearOverrideBindings HasAction PickupAction
-- luacheck: read globals GamepadActionBarBindingUtil GAMEPAD_EDIT_FRAME_BIND_INFO_FRAME_TITLE FRAME_ACTION_BACK
-- luacheck: read globals ACTION_LABEL_SELECT FRAME_ACTION_CONFIRM FRAME_ACTION_EXIT InputUtil ScrollBoxConstants
-- luacheck: read globals GAMEPAD_SMARTNAV_CURSOR_COLOR C_Texture MenuInputContext

-- The game's gamepad mode, binding an ability or moving one about (Edit
-- Action Bar). Put onto a button that holds an ability, the new one takes its
-- place, as ever. The hint bar under the dialog then names both ways on: swap
-- the old one out, or keep it there and add the new one to its flyout.
--
-- The game's dialog is only watched. None of its fields is written and none
-- of its calls is made: its code never runs under ours. It takes every pad
-- button itself while it is up, so the press is read off its own handler.
local G, E, IP = {}, {}, {}
-- (IP: the icon and name window under the pad, made further down)
ns.PadBind, ns.PadEdit, ns.IconPad = G, E, IP
local F, Bars, Art = ns.Flyouts, ns.Bars, ns.Art

-- The face buttons, as the game names them. The bottom one is ours: the
-- game's dialog uses the other three, in a bind or while moving abilities.
local KEY_ADD, KEY_LEFT = GAMEPAD_FACE_BOTTOM or "PAD1", GAMEPAD_FACE_LEFT or "PAD3"
local KEY_EDIT, KEY_BACK = GAMEPAD_FACE_TOP or "PAD4", GAMEPAD_FACE_RIGHT or "PAD2"
local TEXT = {
    add = "Add to Flyout",
    swap = "Swap Out",
    close = "Done",
    edit = "Edit Action Bar",
    cancel = "Cancel",
    -- the flyout just made: which of the pad's crosses picks from it
    faces = "Use Face Buttons",
    dpad = "Use D-Pad",
    -- the round plate behind a flyout that stands around its button
    plateOn = "Show Background",
    plateOff = "Hide Background",
    -- Edit Action Bar, on a button that has a flyout
    editFlyout = "Edit Flyout",
    nextTool = "Next Option",
    toolNext = "Select Next Icon",
    toolMove = "Move Icon On",
    toolOff = "Take Icon Off",
    unbind = "Unbind",
    icon = "Icon and Name",
    -- the icon and name window under the pad: the game's own words on its own hint bar for this window
    -- (SharedUIPanelTemplates.lua, IconSelectorPopupFrameTemplateMixin:SetupGamepad)
    iconSelect = ACTION_LABEL_SELECT or "Select",
    iconConfirm = FRAME_ACTION_CONFIRM or "Confirm",
    iconExit = FRAME_ACTION_EXIT or "Exit",
    -- (B while a box of the window is typed in: out of the box)
    iconBack = FRAME_ACTION_BACK or "Back",
    -- Edit Flyout: asked for in the game's dialog, done in an editor of ours once the dialog is left
    editTitle = "Edit Flyout",
    openEditor = "Open Flyout Editor",
    note1 = "Press %s to leave Edit Action Bar.",
    note2 = "The flyout editor opens then.",
    note3 = "The D-pad moves the icons there. Pressed here it changes nothing.",
    editHint = "Editing: %s is selected. The D-pad moves it to that side of the button.",
    editRing = "Press the same side again for the next ring out.",
    -- the editor inside the game's dialog: the box's words
    inSelected = "%s is selected.",
    inMove = "The D-pad moves it to that side of the button.",
    -- the game's Unbind on a flyout's button does away with the button, and its flyout with it
    unbindFlyout = "Unbind and Remove Flyout",
    -- a bind handed over by another addon, onto a taken button: first the question, in a box as the game's Bind to
    -- Action Bar box, then the flyout shaped around its button before it is saved
    askTitle = GAMEPAD_EDIT_FRAME_BIND_INFO_FRAME_TITLE or "Bind to Action Bar",
    ask = "Swap out %s, or make a flyout with both?",
    make = "Make Flyout",
    save = "Save",
    back = "Back",
    -- a bar button that would not take back what it held
    refused = "That button could not be changed back.",
    askMove = "The D-pad moves %s to that side of the button.",
}
G.TEXT, G.KEY = TEXT, KEY_ADD

local watched, offer
-- the flyout the last Add to Flyout made, while the dialog is still up: its picks can be swapped
local latest
-- Edit Action Bar: a flyout's button was picked up (its ability is held by the dialog); and the flyout
-- being edited, with the icon marked and the option the bottom button does
local picked, armed
-- Edit Action Bar picked up the button of a flyout made by hand, around its button or along it: with that ability
-- then on no button, the flyout goes with it
local lifted
-- the flyout editor's state while it is up: inside the game's dialog (`inside`) or after it
local editing
-- learned in play: a frame of ours is given no pad press ahead of the game's dialog on this client
local cannotCatch
-- the flyouts' marks on the dialog's copies of the bar's buttons, and how often they are looked at
local Marks
local MARK_LOOK = 0.25
-- the slot of the flyout last made, for its picture
local latestSlot
-- how far under the dialog the picture of the flyout stands (the hint bar is between)
local VIEW_DOWN = 56
local view
-- Our notice in the game's box, and the pieces of the box put out of sight for it: how far down its
-- first line stands, the room a line takes, the size of a button symbol in it, and how wide it may run.
local panel, covered
local PANEL_LEVEL = 100
local NOTE_Y, NOTE_STEP, NOTE_GLYPH, NOTE_WIDTH = 56, 28, 18, 430
-- The editor: the pad button that shows or hides the plate, what the names of its bound buttons begin
-- with, the room between its picture, its bar and its hint, and the sides a ring has.
-- In Edit Flyout LB shows or hides the background and RB opens the icon and name window, RB as the
-- right-click a mouse gives a flyout's bar button for it.
local KEY_PLATE, KEY_ICON, EDIT_BUTTON, EDIT_GAP, RING_SIDES = "PADLSHOULDER", "PADRSHOULDER", "FallensFlyoutsPadEdit",
    8, 4
-- how often the open editor looks at its button, and how long the button may be out of view
local EDIT_LOOK, EDIT_UNSEEN = 0.2, 1
-- a prompt for the hint bar, made by the game's own maker once the bar is
local MakePrompt
-- between the dialog's opening for a bind and its shutting; else abilities are being moved
local binding = false
-- when the dialog last placed an ability: that press is not also a press on a hint
local placedAt
-- how long after the dialog shuts a flyout looks for its button
local FIND_AFTER = 0.3
-- our hint bar, made by the game's own maker; false when that failed
local legend, holder
local prompts = {}
-- An offer made outside the game's dialog, for a bind another addon handed over (FallensFlyoutsAPI.PadBind): the
-- frame that is up while it stands (it dims the screen, as the game's dialog does), whose own buttons the pad's
-- answer it; and whether a bind is being placed now. Its box asks first; the hint over the flyout's picture after.
local asking, handing = nil, false
local askBox, askHint
-- The game's Bind to Action Bar box (ActionBarEditFrame.xml): its size and place, how far down its words stand, the
-- size of its ability icon, and how dark the screen is behind it.
local BOX_W, BOX_H, BOX_Y, BOX_TEXT_Y, BOX_ICON, BOX_DIM = 485, 180, 75, -50, 40, 0.75
-- the two icons in the box: how far down, how far each stands from the middle, and the room their names may take
local BOX_ICON_Y, BOX_ICON_X, BOX_NAME_W = -82, 80, 200

local function Same(a, b) return a ~= nil and b ~= nil and a.kind == b.kind and a.id == b.id end

-- what one of the game's pick up calls would put on the cursor, as an entry
local function Entry(fn, params)
    local id = type(params) == "table" and params[1]
    if not id then return nil end
    if C_Spell and fn == C_Spell.PickupSpell then return { kind = "spell", id = id } end
    if C_Item and fn == C_Item.PickupItem then return { kind = "item", id = id } end
    if fn == PickupMacro then
        local entry = ns.Macros.Entry(id)
        if entry then return entry end
        local name = GetMacroInfo(id)
        return name and { kind = "macro", id = name } or nil
    end
    return nil
end

-- which of the game's pick up calls the dialog holds, for the log
local function CallName(fn)
    if fn == nil then return "none" end
    if C_Spell and fn == C_Spell.PickupSpell then return "PickupSpell" end
    if C_Item and fn == C_Item.PickupItem then return "PickupItem" end
    if fn == PickupMacro then return "PickupMacro" end
    return "another call (" .. type(fn) .. ")"
end

-- The bar button that shows a slot: a shown one first. The game's console bar
-- is put away while its dialog is up, and may be on another page: none found
-- is no fault, the flyout finds its button later.
local function Live(slot)
    local hidden
    for _, button in ipairs(Bars.All(true)) do
        local its = Bars.Slot(button) == slot or (Bars.Pad(button) and button:GetID() == slot)
        if its then
            if button:IsVisible() then return button end
            hidden = hidden or button
        end
    end
    return hidden
end

-- The flyout the old ability leads on that button, else a new one there; never one from another button.
-- With no button known, the one it leads anywhere.
local function Led(button, old)
    if button then return F.OnButton(old, button:GetName()) end
    return F.Of(old)
end

-- Whether the new one can be with the old one: it is in its flyout already
-- (then the old one only goes back on its button), or there is room for it.
local function Fits(button, old, new)
    local flyout = Led(button, old)
    if not flyout then return true end
    for _, entry in ipairs(F.Full(flyout)) do
        if Same(entry, new) then return true end
    end
    return #F.Full(flyout) < F.MAX
end

-- one prompt of a hint bar of the game's make: its one pad button, and its words
local function PromptOn(made, key, text)
    local divider = GAMEPAD_PROMPT_DIVIDER_SLASH
    local frame = made:GetOrCreatePromptFrameUsingTemplateAndInputs("StandardOneIcon", { key }, divider)
    frame:SetPromptText(text)
    frame:EnablePrompt()
    return frame
end

-- The game's own hint bar, from its own maker and its own prompt template,
-- so ours is drawn as the one it stands on. Its keys are the game's to take.
local function Legend()
    if legend ~= nil then return legend or nil end
    legend = false
    local maker = InputPromptLegends and InputPromptLegends.CreateInputLegend
    if not maker then return nil end
    holder = CreateFrame("Frame", nil, UIParent)
    holder:Hide()
    holder:SetFrameStrata("DIALOG")
    local ok, made = pcall(maker, holder, "legend")
    if not ok or type(made) ~= "table" then return nil end
    local function Prompt(key, text) return PromptOn(made, key, text) end
    -- In the order the game lists its buttons (PromptedBindingFooter.lua): bottom, left, top, the shoulders, and the
    -- right one last, its Back or Cancel at the bar's right end. The bar lays them in the order they were made, so the
    -- shoulders' (Edit Flyout's) are made here too, ahead of it, and stay hidden till they are wanted.
    local built = pcall(function()
        prompts.add = Prompt(KEY_ADD, TEXT.add)
        prompts.left = Prompt(KEY_LEFT, TEXT.swap)
        prompts.edit = Prompt(KEY_EDIT, FRAME_ACTION_EDIT_ACTION_BAR or TEXT.edit)
        prompts.plate = Prompt(KEY_PLATE, TEXT.plateOff)
        prompts.icon = Prompt(KEY_ICON, TEXT.icon)
        prompts.plate:Hide()
        prompts.icon:Hide()
        prompts.back = Prompt(KEY_BACK, FRAME_ACTION_BACK or TEXT.back)
    end)
    if not built then return nil end
    legend = made
    MakePrompt = function(key, text)
        local good, frame = pcall(Prompt, key, text)
        return good and frame or nil
    end
    return legend
end

-- A picture of a flyout under the hint bar, as it stands around its button: its icons, the pad button
-- that picks each, the plate behind it where one is wanted, and a mark on the icon being edited. It is
-- drawn afresh whenever a choice on the bar changes.
local function View()
    if view then return view end
    view = CreateFrame("Frame", nil, holder)
    view.plate = Art.Disc(view)
    view.tokens = {}
    for i = 0, F.MAX do
        local token = Art.Token(view)
        token.key = token:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
        token.key:SetPoint("TOPRIGHT", Art.KEY_X, Art.KEY_Y)
        -- Selection mark: the game's lit bar button edge, laid twice over the light under it.
        token.ring = token:CreateTexture(nil, "OVERLAY", nil, 1)
        token.ring.more = token:CreateTexture(nil, "OVERLAY", nil, 2)
        for _, ring in ipairs({ token.ring, token.ring.more }) do
            ring:SetAtlas(Art.NAMES.frameOver)
            ring:SetSize(Art.OVER_W, Art.OVER_H)
            ring:SetPoint("TOPLEFT", token, "TOPLEFT")
            ring:SetBlendMode("ADD")
            ring:Hide()
        end
        view.tokens[i] = token
    end
    return view
end
local function NoPicture()
    if view then view:Hide() end
    return false
end
-- `where`: a button to stand around (in place), or a box to stand under. `flyout`: the one drawn, nil
-- for one not made yet; `lead`: what its button holds; `marked`: an icon's place; `button`: the bar
-- button a flyout not made yet will be on, whose cross says how it will pick. `look`: the plate and the cross
-- as they are to be once saved ({ plate = , faces = }), where they differ from the flyout's own.
local function Picture(where, flyout, lead, entries, marked, button, look)
    -- only a flyout that will stand around its button is drawn so
    if not holder or not F.Around() or (flyout and flyout.side) then return NoPicture() end
    local v = View()
    -- over the game's dialog and its copies of the bar's buttons
    v:SetFrameStrata("TOOLTIP")
    v:SetFrameLevel(PANEL_LEVEL)
    local reach = Art.BUTTON / 2 + F.RING_GAP + Art.ICON / 2
    local spots = F.Spots(entries)
    local radius = F.PlateReach(F.TopSpot(entries), reach)
    v:SetSize(2 * radius, 2 * radius)
    v:ClearAllPoints()
    if where.button then
        -- at the button's own size, its middle on the button's
        v:SetScale(Bars.Scale(where.button))
        v:SetPoint("CENTER", where.button, "CENTER")
    else
        v:SetScale(1)
        v:SetPoint("TOP", where.box, "BOTTOM", 0, -VIEW_DOWN)
    end
    v.around = where.button
    local plate = F.Plate()
    if look and look.plate ~= nil then plate = look.plate end
    -- in the ring's look, as the flyout itself has it (F.Ring)
    v.plate.bare = not F.RingRim(flyout) or nil
    Art.LayDisc(v.plate, v, plate and radius or nil, F.Ring(flyout), reach)
    local faces
    if look and look.faces ~= nil then
        faces = look.faces
    else
        faces = F.Faces(flyout or { cross = true, dpadFirst = true, host = button and button:GetName() or "" })
    end
    local pads = F.RingPads(entries, faces)
    local hub = v.tokens[0]
    hub:ClearAllPoints()
    hub:SetPoint("CENTER", v, "CENTER")
    hub:SetScale(Art.BUTTON / Art.ICON)
    hub.icon:SetTexture((flyout and flyout.icon) or (lead and F.Icon(lead)) or nil)
    hub.key:SetText("")
    hub:Show()
    for i = 1, F.MAX do
        local token, entry = v.tokens[i], entries[i]
        token:SetShown(entry ~= nil)
        if entry then
            token:ClearAllPoints()
            token:SetPoint("CENTER", v, "CENTER", F.RingSpot(spots[i], reach))
            token.spot = spots[i]
            token.icon:SetTexture(F.Icon(entry))
            -- an icon of the third ring has no pad button
            token.key:SetText(pads[i] and F.PadText(pads[i]) or "")
            token.pad = pads[i]
            token.ring:SetShown(marked == i)
            token.ring.more:SetShown(marked == i)
        end
    end
    v.count, v.faces, v.marked = #entries, faces, marked
    v:Show()
    return true
end

-- the flyout an offer would make or add to, and its icons as they would be
local function WouldBe(o)
    local flyout = Led(o.button, o.old)
    local entries, has = {}, false
    for _, entry in ipairs(flyout and F.Full(flyout) or { o.old }) do
        entries[#entries + 1] = entry
        has = has or Same(entry, o.new)
    end
    if not has then entries[#entries + 1] = o.new end
    return flyout, entries
end

-- The game's hint bar is hidden by alpha while ours is up: ours names every button that matters.
-- Only its alpha is set, and restored after.
local FrameAlpha = UIParent.SetAlpha
local veiled
local function Veil(theirs)
    if veiled and veiled ~= theirs then FrameAlpha(veiled, 1) end
    veiled = theirs or nil
    if veiled then FrameAlpha(veiled, 0) end
end

-- `selecting`: the dialog is at Edit Action Bar's first step, whose box has a hint bar of its own;
-- otherwise the game's bar is the one under its box of the held ability.
local function Up(frame, bar, selecting)
    bar:ApplyDefaultPromptPositioning()
    local footer = frame[selecting and "editModeFooter" or "bindingModeFooter"]
    local theirs = type(footer) == "table" and footer.inputLegend or nil
    if type(theirs) ~= "table" then theirs = nil end
    bar:ClearAllPoints()
    if theirs then
        bar:SetPoint("TOPLEFT", theirs, "TOPLEFT")
    else
        bar:SetPoint("TOPLEFT", frame.BindingInfoFrame or frame, "BOTTOMLEFT")
    end
    Veil(theirs)
    bar:Show()
    holder:Show()
end

-- where a flyout's picture stands: around the dialog's own copy of the slot's button (in place, where
-- the eyes are), or under the box when no such button is in view
local function Where(frame, slot)
    local copy = slot and Bars.Copy(slot)
    if copy then return { button = copy } end
    return { box = frame.BindingInfoFrame or frame }
end

-- Our hint bar over the game's, saying what each of its buttons does now.
-- In a bind the right button backs out, leaving the swap; while abilities
-- are moved the left one lets the old one go and the right one undoes.
local function Show(frame, moving, done)
    local bar = Legend()
    if not bar then return end
    -- once the flyout is made, the same button swaps what picks from it: the other cross of the pad
    prompts.add:SetShown(not done or latest ~= nil)
    if done and latest then
        prompts.add:SetPromptText(F.Faces(latest) and TEXT.dpad or TEXT.faces)
    else
        prompts.add:SetPromptText(TEXT.add)
    end
    -- the flyout as it will be, or as it is now
    local drawn = false
    if latest then
        drawn = Picture(Where(frame, latestSlot), latest, latest.main, latest.entries)
    elseif offer then
        local flyout, entries = WouldBe(offer)
        drawn = Picture(Where(frame, offer.slot), flyout, offer.old, entries, nil, offer.button)
    else
        NoPicture()
    end
    -- The left button is the game's while abilities are moved about. In a bind it is free: there it
    -- shows or hides the plate behind the flyout, when a flyout is pictured.
    if moving then
        prompts.left:Show()
        prompts.left:SetPromptText(done and TEXT.close or TEXT.swap)
    else
        prompts.left:SetShown(drawn)
        prompts.left:SetPromptText(F.Plate() and TEXT.plateOff or TEXT.plateOn)
    end
    prompts.edit:SetShown(not moving)
    prompts.edit:SetPromptText(FRAME_ACTION_EDIT_ACTION_BAR or TEXT.edit)
    if prompts.plate then prompts.plate:Hide() end
    if prompts.icon then prompts.icon:Hide() end
    prompts.back:SetShown(not (moving and done))
    -- B is the game's own here, named as the game names it: it backs out, leaving the game's swap.
    if moving then
        prompts.back:SetPromptText(FRAME_ACTION_CANCEL or TEXT.cancel)
    else
        prompts.back:SetPromptText(done and TEXT.close or (FRAME_ACTION_BACK or TEXT.back))
    end
    Up(frame, bar)
end

-- The box that asks, made of the game's own Bind to Action Bar box: its border, its title box and glow, its words
-- in white, and under them the two abilities, the one on the button first. A piece whose template this client
-- lacks is left out.
local function Part(parent, template)
    local ok, frame = pcall(CreateFrame, "Frame", nil, parent, template)
    return ok and frame or nil
end
local function AskBox()
    if askBox then return askBox end
    askBox = CreateFrame("Frame", nil, asking)
    askBox:SetFrameStrata("DIALOG")
    askBox:SetSize(BOX_W, BOX_H)
    askBox:SetPoint("CENTER", UIParent, "CENTER", 0, BOX_Y)
    local border = Part(askBox, "DialogBorderTemplate")
    if border then border:SetAllPoints(askBox) end
    local glow = Part(askBox, "DialogFrameGlowTemplate")
    if glow then
        glow:SetPoint("TOPLEFT", askBox, "TOPLEFT", -6, 6)
        glow:SetPoint("BOTTOMRIGHT", askBox, "BOTTOMRIGHT", 6, -6)
    end
    local title = Part(askBox, "GamepadActionBarEditFrameInfoFrameTitleBoxTemplate")
    if title and title.TitleText then
        title:SetPoint("CENTER", askBox, "TOP", 0, -7)
        -- its words, and its size around them, as its own OnLoad sets them (ActionBarEditFrame.lua); that handler
        -- is the game's and is not called from here
        title.TitleText:SetText(TEXT.askTitle)
        title:SetSize(title.TitleText:GetWidth() + 60, title.TitleText:GetHeight() + 34)
        askBox.title = title.TitleText
    else
        askBox.title = askBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge2")
        askBox.title:SetPoint("CENTER", askBox, "TOP", 0, -7)
        askBox.title:SetText(TEXT.askTitle)
    end
    askBox.text = askBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    askBox.text:SetPoint("TOP", askBox, "TOP", 0, BOX_TEXT_Y)
    askBox.text:SetWidth(BOX_W - 40)
    for i, side in ipairs({ -1, 1 }) do
        local icon = askBox:CreateTexture(nil, "OVERLAY")
        icon:SetSize(BOX_ICON, BOX_ICON)
        icon:SetPoint("TOP", askBox, "TOP", side * BOX_ICON_X, BOX_ICON_Y)
        local name = askBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        name:SetPoint("TOP", icon, "BOTTOM", 0, -6)
        name:SetWidth(BOX_NAME_W)
        askBox[i == 1 and "oldIcon" or "newIcon"], askBox[i == 1 and "oldName" or "newName"] = icon, name
    end
    return askBox
end

-- The offer, in two steps over a dimmed screen: a box (A swap, X make a flyout, B cancel the bind),
-- then the flyout preview: D-pad moves, A saves, X background, Y swaps crosses, B back to the box.
local function AskDraw()
    local o, bar = offer, Legend()
    local button = o and Live(o.slot)
    if not (bar and button and button:IsVisible()) then return false end
    local box = AskBox()
    if prompts.plate then prompts.plate:Hide() end
    if prompts.icon then prompts.icon:Hide() end
    Veil(nil)
    bar:ClearAllPoints()
    if o.step == "ask" then
        NoPicture()
        if askHint then askHint:Hide() end
        box.text:SetText(TEXT.ask:format(F.Name(o.old) or ""))
        box.oldIcon:SetTexture(F.Icon(o.old))
        box.oldName:SetText(F.Name(o.old) or "")
        box.newIcon:SetTexture(F.Icon(o.new))
        box.newName:SetText(F.Name(o.new) or "")
        box:Show()
        prompts.add:Show()
        prompts.add:SetPromptText(TEXT.swap)
        prompts.left:Show()
        prompts.left:SetPromptText(TEXT.make)
        prompts.edit:Hide()
        prompts.back:Show()
        prompts.back:SetPromptText(FRAME_ACTION_CANCEL or TEXT.cancel)
        -- under the box, where the game's own box has its hint bar
        bar:SetPoint("TOPLEFT", box, "BOTTOMLEFT")
    else
        if not Picture({ button = button }, Led(o.button, o.old), o.old, o.entries, o.mark, button, o.look) then
            return false
        end
        box:Hide()
        prompts.add:Show()
        prompts.add:SetPromptText(TEXT.save)
        prompts.left:Show()
        prompts.left:SetPromptText(o.look.plate and TEXT.plateOff or TEXT.plateOn)
        prompts.edit:Show()
        prompts.edit:SetPromptText(o.look.faces and TEXT.dpad or TEXT.faces)
        prompts.back:Show()
        prompts.back:SetPromptText(FRAME_ACTION_BACK or TEXT.back)
        bar:SetPoint("BOTTOM", view, "TOP", 0, EDIT_GAP)
        if not askHint then askHint = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge") end
        askHint:ClearAllPoints()
        askHint:SetPoint("BOTTOM", bar, "TOP", 0, EDIT_GAP)
        askHint:SetText(TEXT.askMove:format(F.Name(o.new) or "") .. "\n" .. TEXT.editRing)
        askHint:Show()
    end
    -- Laid out after every prompt is shown or hidden with its text, so prompts never overlap.
    bar:ApplyDefaultPromptPositioning()
    bar:Show()
    holder:Show()
    return true
end

-- the offer's picture and hint bar afresh, wherever the offer stands
local function Redraw(moving, done)
    if asking and asking:IsShown() then return AskDraw() end
    if watched then Show(watched, moving, done) end
end

-- The pieces of the game's box that speak of binding an ability: its title, its instruction, and the
-- ability's name and icon. Only looked up; none of the box's fields is written.
local function Theirs(frame)
    local box = type(frame) == "table" and frame.BindingInfoFrame
    local out = {}
    if type(box) ~= "table" then return out, nil end
    local title = type(box.TitleBox) == "table" and box.TitleBox.TitleText or nil
    for _, region in ipairs({ box.BindInstructionText, box.ActionName, box.ActionIcon, title }) do
        if type(region) == "table" and region.SetAlpha then out[#out + 1] = region end
    end
    return out, title
end

-- While our notice stands in the box, the game's words there (about binding the ability it holds) are
-- made unseen, not changed, and seen again after.
local function Cover(frame, on)
    -- the dialog puts its tooltip up afresh at every ability it takes hold of
    local tip = on and frame.ActionTooltip
    if type(tip) == "table" and tip.Hide then tip:Hide() end
    if on == (covered ~= nil) then return end
    if on then
        covered = Theirs(frame)
        for _, region in ipairs(covered) do region:SetAlpha(0) end
    else
        for _, region in ipairs(covered) do region:SetAlpha(1) end
        covered = nil
        if panel then panel:Hide() end
    end
end

-- Our notice in the game's box, in the top layer: the box's own border and title box are frames of
-- their own, and words a few levels over the box stood behind their dark fill.
local function Notice(frame, words)
    local box = frame.BindingInfoFrame or frame
    if not panel then
        panel = CreateFrame("Frame", nil, holder)
        panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge2")
        panel.lines = {}
        for i, font in ipairs({ "GameFontHighlightLarge", "GameFontHighlight", "GameFontNormal" }) do
            panel.lines[i] = panel:CreateFontString(nil, "OVERLAY", font)
        end
    end
    panel:SetFrameStrata("TOOLTIP")
    panel:SetFrameLevel(PANEL_LEVEL)
    panel:ClearAllPoints()
    panel:SetAllPoints(box)
    local _, title = Theirs(frame)
    panel.title:ClearAllPoints()
    if title then
        panel.title:SetPoint("CENTER", title, "CENTER")
    else
        panel.title:SetPoint("TOP", panel, "TOP", 0, -NOTE_STEP)
    end
    panel.title:SetText(TEXT.editTitle)
    for i, line in ipairs(panel.lines) do
        line:ClearAllPoints()
        line:SetPoint("TOP", panel, "TOP", 0, -(NOTE_Y + (i - 1) * NOTE_STEP))
        line:SetWidth(NOTE_WIDTH)
        line:SetText(words[i])
    end
    panel:Show()
end

-- The bar in Edit Action Bar, on a button that has a flyout. Picked up: the bottom button offers to
-- edit the flyout, the others are the game's, named as it names them. Once that is asked for, the
-- ability is back on its button and the editor opens when the dialog is left: the box says so, and
-- the bar names the one button to press.
local function ShowPicked(frame)
    local bar = Legend()
    if not bar then return end
    local on = armed or picked
    -- edited and done with: the game's own dialog has the screen again
    if not on or on.done then return end
    local flyout = on.flyout
    Picture(Where(frame, on.slot), flyout, flyout.main, flyout.entries)
    prompts.add:SetShown(armed == nil)
    prompts.add:SetPromptText(TEXT.editFlyout)
    prompts.edit:Hide()
    prompts.left:SetShown(armed == nil)
    prompts.left:SetPromptText(TEXT.unbindFlyout)
    prompts.back:Show()
    prompts.back:SetPromptText(armed and TEXT.openEditor or (FRAME_ACTION_CANCEL or TEXT.cancel))
    if prompts.plate then prompts.plate:Hide() end
    if prompts.icon then prompts.icon:Hide() end
    -- Waiting to be left, the dialog is either still holding (its box of the held ability is up, and the
    -- notice stands in it) or back at its first step, where the bar alone says it. Just picked up, the
    -- box of the held ability is the one the game is about to put up.
    local box = frame.BindingInfoFrame
    local holding = armed ~= nil and type(box) == "table" and box:IsShown()
    Up(frame, bar, armed ~= nil and not holding)
    Cover(frame, holding)
    if holding then
        Notice(frame, { TEXT.note1:format(F.PadText(KEY_BACK, NOTE_GLYPH)), TEXT.note2, TEXT.note3 })
    end
end

-- The offer made outside the game's dialog put away: the pad's buttons are the game's again, and the flyouts look
-- for their buttons once more, as when the game's dialog goes.
local function AskClose()
    if not (asking and asking:IsShown()) then return end
    if not InCombatLockdown() then ClearOverrideBindings(asking) end
    asking:Hide()
    ns.Log("pad bind: the offer at the button is put away")
    F.Moved()
    C_Timer.After(FIND_AFTER, F.Follow)
end

local function Hide()
    if watched then Cover(watched, false) end
    Veil(nil)
    AskClose()
    if askHint then askHint:Hide() end
    if holder then holder:Hide() end
end

local function Clear()
    offer, latest, picked, latestSlot = nil, nil, nil, nil
    Hide()
end

-- the plate behind flyouts that stand around their button, shown or hidden: for every such flyout
function G.Plate()
    if InCombatLockdown() or not (offer or latest) then return false end
    if not F.SetPlate(not F.Plate()) then return false end
    ns.Log(("pad bind: the plate behind such flyouts is now %s"):format(F.Plate() and "shown" or "hidden"))
    Redraw(false, latest ~= nil)
    return true
end

-- Armed, the dialog sets its held ability down at any bar button pressed: each press is undone.
-- The slot gets back what it held at the edit request, or is emptied; the dialog's record restores the rest.
local OTHER = "other"
local function Heal(frame, slot, possess)
    local was = armed.bars[slot]
    if possess or InCombatLockdown() or type(slot) ~= "number" or was == nil then
        return ns.Log(("pad bind: a press for slot %s while waiting to edit; no slot this can undo"):format(
            tostring(slot)))
    end
    ClearCursor()
    if was == false then
        if HasAction(slot) then PickupAction(slot) end
    elseif was == OTHER then
        local fn, params = frame.pickupFunc, frame.pickupParams
        if type(fn) == "function" and type(params) == "table" and not Entry(fn, params) then
            fn(unpack(params))
            if GetCursorInfo() then PlaceAction(slot) end
        end
    elseif not F.Same(Bars.ActionAt(slot), was) then
        F.Pickup(was)
        if GetCursorInfo() then PlaceAction(slot) end
    end
    ClearCursor()
    local now = Bars.ActionAt(slot)
    local back
    if was == false then
        back = not HasAction(slot)
    elseif was == OTHER then
        back = HasAction(slot) and now == nil
    else
        back = F.Same(now, was)
    end
    ns.Log(("pad bind: a press for slot %d while waiting to edit was undone: %s"):format(slot,
        back and "the slot is as it was" or "THE SLOT IS NOT AS IT WAS"))
    if not back then ns.Warn(TEXT.refused) end
    if not editing then ShowPicked(frame) end
end

-- Edit Action Bar took a flyout's ability and the bottom button was pressed: it goes back at once.
-- The editor opens when the dialog is left; until then Heal undoes what the dialog sets down.
function G.Edit()
    local p = picked
    if not p or InCombatLockdown() then return false end
    ClearCursor()
    p.fn(unpack(p.params))
    if GetCursorInfo() then PlaceAction(p.slot) end
    ClearCursor()
    if not Same(Bars.ActionAt(p.slot), p.lead) then
        ns.Log(("pad bind: slot %d did not take the flyout's ability back"):format(p.slot))
        ns.Warn(TEXT.refused)
        Clear()
        return false
    end
    -- every slot the dialog can set an ability down on, as it stands now
    local bars = {}
    for slot in pairs(Bars.Copies()) do bars[slot] = Bars.ActionAt(slot) or (HasAction(slot) and OTHER) or false end
    picked, armed, lifted = nil, { flyout = p.flyout, slot = p.slot, bars = bars }, nil
    F.Apply()
    if not watched then return true end
    -- The editor, here and now, the pad's presses kept from the dialog. Where that cannot be (learned
    -- the first time it fails), the box says to leave the dialog and the editor opens after it.
    if not cannotCatch and E.Open(p.flyout, watched) then return true end
    ns.Log(("pad bind: the flyout on %s is to be edited once the dialog is left"):format(tostring(p.flyout.host)))
    ShowPicked(watched)
    return true
end
function G.Armed() return armed end
function G.Picked() return picked end
function G.View() return view end
function G.Panel() return panel end
function G.Veiled() return veiled end

-- The flyout editor of gamepad mode. It is up only outside the game's dialog, where the pad's buttons
-- can be bound to buttons of ours: the D-pad puts the selected icon on that side of the button, taken
-- or empty (an icon there changes places with it), and the face buttons select, take off, swap the
-- pad's crosses and end it. The flyout is pictured in place, around its own button.
local EDIT_KEYS = {
    { key = "PADDUP", act = "side", side = 1 }, { key = "PADDRIGHT", act = "side", side = 2 },
    { key = "PADDDOWN", act = "side", side = 3 }, { key = "PADDLEFT", act = "side", side = 4 },
    { key = KEY_ADD, act = "next" }, { key = KEY_LEFT, act = "off" }, { key = KEY_EDIT, act = "pads" },
    { key = KEY_PLATE, act = "plate" }, { key = KEY_ICON, act = "icon" }, { key = KEY_BACK, act = "done" },
    { key = "ESCAPE", act = "done" },
}
local editor
E.KEYS = EDIT_KEYS

function E.Editing() return editing end
function E.Hint() return editor and editor.hint:IsShown() and editor.hint:GetText() or "" end

-- Inside the game's dialog the pad's presses are the dialog's unless a frame of ours, over it, is given
-- them first and keeps them. That frame: up only while the editor is up in the dialog, it keeps every
-- pad button but the one that ends the editing, which goes on to the dialog as its own Cancel.
local catcher, caughtAt
local BY_KEY = {}
for _, bind in ipairs(EDIT_KEYS) do BY_KEY[bind.key] = bind end
local function Caught(self, button)
    local e = editing
    local pass = not (e and e.inside)
    if not pass and e.window then
        -- the icon and name window over the dialog has every press, B too (its Exit, back to the editor)
        caughtAt = GetTime()
        xpcall(IP.Press, geterrorhandler(), button, true)
    elseif not pass then
        caughtAt = GetTime()
        local bind = BY_KEY[button]
        -- the press that opened the editor is not one in it
        if bind and e.openedAt ~= caughtAt then
            pass = bind.act == "done"
            ns.Log(("pad edit: %s kept from the game's dialog%s"):format(tostring(button),
                pass and ", then passed on to it" or ""))
            xpcall(E.Do, geterrorhandler(), bind)
        end
    end
    if self.SetPropagateKeyboardInput and not InCombatLockdown() then self:SetPropagateKeyboardInput(pass) end
    return pass
end
local function Catch(on)
    if not on then
        if catcher then catcher:Hide() end
        return
    end
    if not catcher then
        catcher = CreateFrame("Frame", "FallensFlyoutsPadCatcher", UIParent)
        catcher:Hide()
        catcher:SetFrameStrata("TOOLTIP")
        catcher:SetAllPoints(UIParent)
        if catcher.EnableGamePadButton then catcher:EnableGamePadButton(true) end
        catcher:SetScript("OnGamePadButtonDown", Caught)
        -- a D-pad side let go, for the icon and name window over the dialog: holding it goes on moving
        catcher:SetScript("OnGamePadButtonUp", function(_, button)
            if editing and editing.inside and editing.window then xpcall(IP.Press, geterrorhandler(), button, false) end
        end)
        -- never up without the editor under it: a frame that keeps the pad must not outlive its use
        catcher:SetScript("OnUpdate", function(self)
            if not (editing and editing.inside and watched and watched:IsShown()) then self:Hide() end
        end)
    end
    catcher:Show()
end
function E.Catcher() return catcher end
function G.CannotCatch() return cannotCatch == true end
-- what was learned of this client is forgotten: the next edit tries inside the dialog again
function G.Relearn() cannotCatch = nil end

-- The pad's buttons go back to the game before anything else. (A fight's beginning is still time
-- enough; should one ever be on already, it is done when the fight ends.) `waiting`: closed inside
-- the dialog only to open after it; otherwise an edit inside the dialog is over and done with.
function E.Close(waiting)
    if editor and not InCombatLockdown() then ClearOverrideBindings(editor) end
    Catch(false)
    if not editing then return true end
    ns.Log("pad edit: closed")
    -- the icon and name window it had over the game's dialog goes with it, as Exit (nothing changed)
    local window = editing.window
    editing.window = nil
    if window and ns.Icon and ns.Icon.Target() then ns.Icon.popup:CancelButton_OnClick() end
    local inside = editing.inside
    editing = nil
    F.SetBare("edit", nil)
    if editor then
        editor.hint:Hide()
        editor:Hide()
    end
    if inside and armed and waiting ~= true then armed.done = true end
    Hide()
    return true
end

-- While it is up: it ends when its button is gone from view for a while (the pad put down, another
-- bar page), when the game's dialog comes up, or in a fight; and it is drawn anew when the button is
-- resized (a group of the pad's bar zoomed).
local function Watch(self, elapsed)
    self.since = (self.since or 0) + elapsed
    if self.since < EDIT_LOOK then return end
    local e, waited = editing, self.since
    self.since = 0
    local unit = e and F.UnitOf(e.flyout)
    if not unit or InCombatLockdown() or (watched and watched:IsShown()) then return E.Close() end
    e.unseen = unit.host:IsVisible() and 0 or (e.unseen or 0) + waited
    if e.unseen > EDIT_UNSEEN then return E.Close() end
    local width = unit.host:GetWidth()
    if width ~= e.width then
        e.width = width
        E.Draw()
    end
end

-- the picture around the flyout's own button, the selected icon marked, and the bar saying what each
-- button does now
function E.Draw()
    local e = editing
    -- the icon and name window up over it: the editor is drawn again once that goes
    if e and e.window then return true end
    local bar = e and Legend()
    local unit = e and F.UnitOf(e.flyout)
    if not (bar and unit) then return E.Close() end
    local flyout = e.flyout
    -- in the dialog the flyout's button is the dialog's copy of it; after it, the button itself
    local where = { button = unit.host }
    if e.inside then where = Where(e.inside, armed and armed.slot) end
    if not Picture(where, flyout, flyout.main, flyout.entries, e.mark) then return E.Close() end
    prompts.add:Show()
    prompts.add:SetPromptText(TEXT.toolNext)
    prompts.left:Show()
    prompts.left:SetPromptText(TEXT.toolOff)
    prompts.edit:Show()
    prompts.edit:SetPromptText(F.Faces(flyout) and TEXT.dpad or TEXT.faces)
    prompts.back:Show()
    prompts.back:SetPromptText(TEXT.close)
    if not prompts.plate then prompts.plate = MakePrompt(KEY_PLATE, TEXT.plateOff) end
    if prompts.plate then
        prompts.plate:Show()
        prompts.plate:SetPromptText(F.Plate() and TEXT.plateOff or TEXT.plateOn)
    end
    if not prompts.icon then prompts.icon = MakePrompt(KEY_ICON, TEXT.icon) end
    if prompts.icon then
        prompts.icon:Show()
        prompts.icon:SetPromptText(TEXT.icon)
    end
    local entry = flyout.entries[e.mark]
    if e.inside then
        -- the game's box holds the words, and our bar stands where the game's does
        Up(e.inside, bar)
        Cover(e.inside, true)
        Notice(e.inside, { TEXT.inSelected:format(entry and F.Name(entry) or ""), TEXT.inMove, TEXT.editRing })
        return true
    end
    bar:ApplyDefaultPromptPositioning()
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOM", view, "TOP", 0, EDIT_GAP)
    bar:Show()
    editor.hint:ClearAllPoints()
    editor.hint:SetPoint("BOTTOM", bar, "TOP", 0, EDIT_GAP)
    editor.hint:SetText(TEXT.editHint:format(entry and F.Name(entry) or "") .. "\n" .. TEXT.editRing)
    editor.hint:Show()
    holder:Show()
    return true
end

-- RB in the editor opens the icon and name window at once, over what is up; it returns to the editor.
-- Inside the dialog the editor's frame passes the pad's presses on to the window (Caught).
function E.Icon()
    local e = editing
    if not (e and ns.Icon) then return false end
    local flyout, mark = e.flyout, e.mark
    ns.Log(("pad edit: the icon and name window for the flyout on %s"):format(tostring(flyout.host)))
    if e.inside then
        local token = {}
        e.window = token
        if holder then holder:Hide() end
        if panel then panel:Hide() end
        ns.Icon.Open(flyout, { over = true, closed = function()
            local now = editing
            if not (now and now.window == token) or IP.Leaving() then return end
            now.window = nil
            if watched and watched:IsShown() then return E.Draw() end
            E.Close()
        end })
        return true
    end
    E.Close()
    ns.Icon.Open(flyout, { closed = function()
        if IP.Leaving() or InCombatLockdown() or (watched and watched:IsShown()) then return end
        E.Open(flyout, nil, mark)
    end })
    return true
end

-- one press in the editor
function E.Do(bind)
    local e = editing
    if not e then return false end
    if InCombatLockdown() or bind.act == "done" then return E.Close() end
    if bind.act == "icon" then return E.Icon() end
    local flyout = e.flyout
    local spots = F.Spots(flyout.entries)
    if bind.act == "side" then
        -- Toward a side: move there, taken or empty; pressed for its own side, a ring further out, wrapping.
        local to, at = bind.side, spots[e.mark]
        if (at - 1) % RING_SIDES + 1 == to then
            to = at + RING_SIDES
            if to > F.SPOTS then to = bind.side end
        end
        F.Place(flyout, e.mark, to)
    elseif bind.act == "next" then
        -- round the dial as it lies: the icon on the next spot on, the first after the last
        local at, best, first = spots[e.mark], nil, nil
        for i, spot in ipairs(spots) do
            if spot > at and (not best or spot < spots[best]) then best = i end
            if not first or spot < spots[first] then first = i end
        end
        e.mark = best or first or e.mark
    elseif bind.act == "off" then
        local ok, gone = F.Remove(flyout, e.mark)
        if ok and (gone or #flyout.entries == 0) then return E.Close() end
        e.mark = math.max(1, math.min(e.mark, #flyout.entries))
    elseif bind.act == "pads" then
        F.SetFace(flyout, not F.Faces(flyout))
    elseif bind.act == "plate" then
        F.SetPlate(not F.Plate())
    end
    ns.Log(("pad edit: %s; icon %d selected"):format(bind.act == "side" and ("side " .. bind.side) or bind.act, e.mark))
    -- the flyout itself stays shut: open, its own picks would be on these buttons
    F.Shut()
    return E.Draw()
end

-- `dialog`: the game's dialog, to edit inside it; none, to edit after it with the pad's buttons bound. `selected`: the
-- icon to have selected (back from the icon and name window), where the flyout still has it.
function E.Open(flyout, dialog, selected)
    if InCombatLockdown() or not flyout or flyout.auto or not Legend() then return false end
    if not F.UnitOf(flyout) then return false end
    F.Shut()
    F.SetBare("edit", flyout)
    -- the first icon round the dial is the one selected
    local mark, low = 1, nil
    for i, spot in ipairs(F.Spots(flyout.entries)) do
        if not low or spot < low then mark, low = i, spot end
    end
    if selected and flyout.entries[selected] then mark = selected end
    if dialog then
        editing = { flyout = flyout, mark = mark, inside = dialog, openedAt = GetTime() }
        Catch(true)
        ns.Log(("pad edit: open inside the game's dialog for the flyout on %s"):format(tostring(flyout.host)))
        return E.Draw()
    end
    if not editor then
        editor = CreateFrame("Frame", "FallensFlyoutsPadEditor", UIParent)
        editor:Hide()
        editor:SetScript("OnUpdate", Watch)
        for _, bind in ipairs(EDIT_KEYS) do
            local button = CreateFrame("Button", EDIT_BUTTON .. bind.key, editor)
            button:RegisterForClicks("AnyDown")
            -- on the press only
            button:SetScript("OnClick", function(_, _, down)
                if down == false then return end
                xpcall(E.Do, geterrorhandler(), bind)
            end)
        end
        editor.hint = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    end
    editing = { flyout = flyout, mark = mark, width = F.UnitOf(flyout).host:GetWidth() }
    editor.since = 0
    editor:Show()
    for _, bind in ipairs(EDIT_KEYS) do SetOverrideBindingClick(editor, true, bind.key, EDIT_BUTTON .. bind.key) end
    ns.Log(("pad edit: open for the flyout on %s"):format(tostring(flyout.host)))
    return E.Draw()
end

-- The flyout just made picks with the pad's other cross: the face buttons for the D-pad, or back.
function G.Swap()
    local flyout = latest
    if not flyout or InCombatLockdown() then return false end
    local ok = F.SetFace(flyout, not F.Faces(flyout))
    if not ok then return false end
    ns.Log(("pad bind: the flyout on %s now picks with the %s first"):format(tostring(flyout.host),
        F.Faces(flyout) and "face buttons" or "D-pad"))
    Redraw(G.moving == true, true)
    return true
end

-- The old ability back on its button, the new one into its flyout.
function G.Stack()
    local o = offer
    if not o or InCombatLockdown() then return false end
    offer = nil
    -- placed over the new one, which comes off onto the cursor and is let go; a bind handed over by another addon
    -- knows the old one only as what the button held
    ClearCursor()
    if o.oldFn then o.oldFn(unpack(o.oldParams)) else F.Pickup(o.old) end
    if GetCursorInfo() then PlaceAction(o.slot) end
    ClearCursor()
    if not Same(Bars.ActionAt(o.slot), o.old) then
        ns.Log(("pad bind: slot %d did not take the old ability back"):format(o.slot))
        ns.Warn(TEXT.refused)
        Hide()
        return false
    end
    local flyout, why = F.StackLed(o.old, o.new, o.button)
    if not flyout then
        ns.Log(("pad bind: not stacked on slot %d: %s"):format(o.slot, tostring(why)))
        if why then ns.Warn(why) end
        Hide()
        return false
    end
    ns.Log(("pad bind: %s:%s stacked with %s:%s on %s"):format(o.new.kind, tostring(o.new.id), o.old.kind,
        tostring(o.old.id), o.button and o.button:GetName() or "a button to be found"))
    -- the dialog is still up: the bar now names the button that ends it, and the one that swaps the picks
    latest, latestSlot, G.moving = flyout, o.slot, o.moving
    Redraw(o.moving, true)
    return true
end

-- no offer this time, and why: read back when it is said not to have shown
local function Skip(why)
    ns.Log("pad bind: no offer: " .. why)
    return Clear()
end

-- The pad's buttons while an offer stands outside the game's dialog: the face buttons, each doing what its hint bar
-- names in the step that is up (AskDraw), the D-pad to move the new icon about, and Escape as B.
local ASK_KEYS = { { key = KEY_ADD, act = "a" }, { key = KEY_LEFT, act = "x" }, { key = KEY_EDIT, act = "y" },
    { key = KEY_BACK, act = "b" }, { key = "ESCAPE", act = "b" },
    { key = "PADDUP", act = "side", side = 1 }, { key = "PADDRIGHT", act = "side", side = 2 },
    { key = "PADDDOWN", act = "side", side = 3 }, { key = "PADDLEFT", act = "side", side = 4 } }
local ASK_NAME = "FallensFlyoutsPadAsk"

-- The flyout as it would be, for its picture: its icons copied, so that moving one there moves nothing yet, the new one
-- marked; the plate and the cross as they stand now, and no spot chosen. Afresh each time the box asks.
local function Fresh(o)
    local flyout, entries = WouldBe(o)
    o.entries, o.spot = {}, nil
    for i, entry in ipairs(entries) do
        local copy = {}
        for k, v in pairs(entry) do copy[k] = v end
        o.entries[i] = copy
        if Same(entry, o.new) then o.mark = i end
    end
    local host = o.button and o.button:GetName() or ""
    o.look = { plate = F.Plate(), faces = F.Faces(flyout or { cross = true, dpadFirst = true, host = host }) }
end

-- B in the box: the bind is called off, and the button has the old ability again (the new one is let go).
local function Undo()
    local o = offer
    ClearCursor()
    F.Pickup(o.old)
    if GetCursorInfo() then PlaceAction(o.slot) end
    ClearCursor()
    local back = Same(Bars.ActionAt(o.slot), o.old)
    ns.Log(("pad bind: the bind on slot %d is called off: %s"):format(o.slot,
        back and "the old ability is back on it" or "THE OLD ABILITY IS NOT BACK ON IT"))
    if not back then ns.Warn(TEXT.refused) end
    Clear()
    return back
end

-- The new icon to that side of the button, in the picture only: as the flyout editor's D-pad moves an icon (an icon
-- standing there takes its place; its own side again is a ring further out). Saved, the flyout gets the same.
local function Move(o, side)
    local spots = F.Spots(o.entries)
    local at, to = spots[o.mark], side
    if (at - 1) % RING_SIDES + 1 == to then
        to = at + RING_SIDES
        if to > F.SPOTS then to = side end
    end
    for k, entry in ipairs(o.entries) do
        entry.spot = spots[k]
        if k ~= o.mark and spots[k] == to then entry.spot = at end
    end
    o.entries[o.mark].spot, o.spot = to, to
end

-- A once the flyout is shaped: the old ability back on its button and the new one in its flyout, where it was put,
-- with the cross and the background chosen. Nothing is changed before this.
local function Save()
    local o = offer
    if not o then return Clear() end
    if not G.Stack() then return false end
    local flyout = latest
    if flyout and o.spot then
        for i, entry in ipairs(flyout.entries) do
            if Same(entry, o.new) then
                F.Place(flyout, i, o.spot)
                break
            end
        end
    end
    if flyout and o.look.faces ~= F.Faces(flyout) then F.SetFace(flyout, o.look.faces) end
    if o.look.plate ~= F.Plate() then F.SetPlate(o.look.plate) end
    ns.Log(("pad bind: saved on slot %d: spot %s, picks with the %s, background %s"):format(o.slot,
        tostring(o.spot or "as it came"), o.look.faces and "face buttons" or "D-pad",
        o.look.plate and "shown" or "hidden"))
    Clear()
    return true
end

-- one press while that offer stands: `act` the button ("a", "x", "y", "b", or "side" with its side)
function G.Answer(act, side)
    if not (asking and asking:IsShown()) or InCombatLockdown() then return false end
    local o = offer
    ns.Log(("pad bind: %s at the button while %s"):format(act == "side" and "side " .. tostring(side) or act,
        not o and "nothing is offered" or o.step == "ask" and "the box asks" or "the flyout is shaped"))
    if not o then
        Clear()
        return true
    end
    if o.step == "ask" then
        -- A: Swap Out, the game's swap stands; B: Cancel; X: Make Flyout
        if act == "a" then
            Clear()
            return true
        end
        if act == "b" then return Undo() end
        if act ~= "x" then return false end
        o.step = "shape"
        -- a flyout that will not stand around its button has nothing to shape here: made as it is
        if AskDraw() then return true end
        return Save()
    end
    -- A: Save; B: Back to the box, the shaping let go; X: the background; Y: the cross; the D-pad: the new icon's side
    if act == "a" then return Save() end
    if act == "b" then
        Fresh(o)
        o.step = "ask"
    elseif act == "x" then
        o.look.plate = not o.look.plate
    elseif act == "y" then
        o.look.faces = not o.look.faces
    elseif act == "side" then
        Move(o, side)
    end
    AskDraw()
    return true
end

-- While it stands: it ends when its button is out of view for a while (another page of the bar, the pad's bars
-- put away), or when the game's dialog comes up. A fight's beginning ends it too (the events at the end).
local function AskWatch(self, elapsed)
    self.since = (self.since or 0) + elapsed
    if self.since < EDIT_LOOK then return end
    local waited = self.since
    self.since = 0
    if InCombatLockdown() then return end
    if not offer or (watched and watched:IsShown()) then return Clear() end
    local button = Live(offer.slot)
    self.unseen = button and button:IsVisible() and 0 or (self.unseen or 0) + waited
    if self.unseen > EDIT_UNSEEN then return Clear() end
end

-- The offer at the button put up, the screen dimmed behind it as the game's dialog dims it, and the pad's buttons
-- given to it.
local function Ask()
    if not asking then
        asking = CreateFrame("Frame", ASK_NAME, UIParent)
        asking:Hide()
        asking:SetFrameStrata("HIGH")
        asking:SetAllPoints(UIParent)
        local dim = asking:CreateTexture(nil, "BACKGROUND")
        dim:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -6, 6)
        dim:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 6, -6)
        dim:SetColorTexture(0, 0, 0, BOX_DIM)
        asking.dim = dim
        asking:SetScript("OnUpdate", AskWatch)
        for _, bind in ipairs(ASK_KEYS) do
            local button = CreateFrame("Button", ASK_NAME .. bind.key, asking)
            button:RegisterForClicks("AnyDown")
            -- on the press only
            button:SetScript("OnClick", function(_, _, down)
                if down == false then return end
                xpcall(G.Answer, geterrorhandler(), bind.act, bind.side)
            end)
        end
    end
    asking.since, asking.unseen = 0, 0
    asking:Show()
    if not AskDraw() then
        asking:Hide()
        return false
    end
    for _, bind in ipairs(ASK_KEYS) do SetOverrideBindingClick(asking, true, bind.key, ASK_NAME .. bind.key) end
    return true
end
function G.Asking() return asking end
function G.AskBox() return askBox, askHint end

-- A bind from another addon's Bind to Action Bar (GamepadActionBarBindingUtil, no dialog): offer here.
-- Returns whether placed here, and the frame owning the pad's face buttons and D-pad while offered.
function G.Handed(slot, pickup, ...)
    local util = GamepadActionBarBindingUtil
    if InCombatLockdown() or type(slot) ~= "number" or type(pickup) ~= "function"
        or not (util and util.AssignActionToGamepadStandardSlot) then
        return false
    end
    -- an empty button, or one holding what no flyout holds, is the caller's to bind as ever
    local old = Bars.ActionAt(slot)
    if not old then return false end
    handing = true
    local ok, placed = pcall(util.AssignActionToGamepadStandardSlot, slot, pickup, ...)
    handing = false
    if not ok then
        geterrorhandler()(placed)
        return true
    end
    ns.Log(("pad bind: a bind handed over for slot %d, which held %s:%s; the game's utility %s it"):format(slot,
        old.kind, tostring(old.id), placed and "placed" or "refused"))
    if not placed then return true end
    local new = Bars.ActionAt(slot)
    if not new then return true, Skip("what was placed is no spell, item or macro") end
    if Same(old, new) then return true, Skip("the same ability") end
    local button = Live(slot)
    if not Fits(button, old, new) then return true, Skip("the flyout is full") end
    Clear()
    offer = { slot = slot, button = button, old = old, new = new, step = "ask" }
    Fresh(offer)
    local shown = Ask()
    ns.Log(("pad bind: offer at the button on slot %d (%s): keep %s:%s, add %s:%s; %s"):format(slot,
        button and button:GetName() or "no button of it up", old.kind, tostring(old.id), new.kind, tostring(new.id),
        shown and "drawn" or "NOT DRAWN, the button is out of view"))
    if not shown then
        offer = nil
        return true
    end
    return true, asking
end

-- For other addons: put onto a gamepad bar slot as the game's placement utility would (see G.Handed).
FallensFlyoutsAPI = FallensFlyoutsAPI or {}
function FallensFlyoutsAPI.PadBind(slot, pickup, ...)
    local ok, placed, frame = xpcall(G.Handed, geterrorhandler(), slot, pickup, ...)
    if not ok then return false end
    return placed == true, frame
end

-- The dialog just took a press and placed what it held; `slot` is the button's.
local function Placed(frame, slot, possess)
    placedAt = GetTime()
    -- Each step the dialog hands over is logged.
    local holds, info = frame.pickupParams, frame.BindingInfoFrame
    ns.Log(("pad bind: the dialog placed on slot %s (%s%s); it holds %s %s; its box %s, the dialog %s"):format(
        tostring(slot), binding and "a bind" or "moving", armed and ", an edit asked for" or "",
        CallName(frame.pickupFunc), tostring(type(holds) == "table" and holds[1] or nil),
        type(info) == "table" and (info:IsShown() and "up" or "down") or "missing", frame:IsShown() and "up" or "down"))
    -- set down or put back: a flyout's ability picked up is on a button again
    lifted = nil
    if armed then return Heal(frame, slot, possess) end
    -- set down, the picked up ability is the game's to move: Edit Flyout is no longer offered for it
    picked = nil
    if possess then return Skip("a pet bar button") end
    F.PutPlain(slot, true)
    if InCombatLockdown() then return Skip("in a fight") end
    if type(slot) ~= "number" then return Skip("no slot given") end
    local box = frame.BindingInfoFrame
    if not frame:IsShown() or (box and not box:IsShown()) then return Skip("the button was empty: placed") end
    -- on a taken button the dialog now holds what it took off it, and the slot the new one
    local fn, params = frame.pickupFunc, frame.pickupParams
    local old, new = Entry(fn, params), Bars.ActionAt(slot)
    if not old then
        return Skip(("what the button held is no spell, item or macro (%s)"):format(CallName(fn)))
    end
    if not new then return Skip("what was placed is no spell, item or macro") end
    if Same(old, new) then return Skip("the same ability") end
    local button = Live(slot)
    if not Fits(button, old, new) then return Skip("the flyout is full") end
    offer = { slot = slot, button = button, old = old, new = new, oldFn = fn, oldParams = { unpack(params) },
        moving = not binding }
    ns.Log(("pad bind: offer on slot %d (%s, %s): keep %s:%s, add %s:%s; hint bar %s"):format(slot,
        button and button:GetName() or "no button of it up", binding and "a bind" or "moving", old.kind,
        tostring(old.id), new.kind, tostring(new.id), Legend() and "drawn" or "could not be made"))
    Show(frame, offer.moving, false)
end

-- a pad button the dialog was handed; one that placed an ability is not a hint's
local function Pressed(frame, key)
    -- The editor is up in the dialog and the dialog was still given a press that is the editor's: on this
    -- client a frame of ours cannot keep the pad from it. Said once in the log, and from then on the
    -- editor opens after the dialog instead (whatever the press set down has been undone already).
    if editing and editing.inside and key ~= KEY_BACK and editing.openedAt ~= GetTime() then
        cannotCatch = true
        ns.Log(("pad edit: the game's dialog was given %s while the editor was up in it (our frame %s it first): "
            .. "the editor will open after the dialog"):format(tostring(key),
            caughtAt == GetTime() and "saw" or "never saw"))
        E.Close(true)
        ShowPicked(frame)
        return
    end
    if placedAt == GetTime() then return end
    if picked then
        if key == KEY_ADD then G.Edit() end
        return
    end
    if not (offer or latest) then return end
    ns.Log(("pad bind: %s pressed while %s"):format(tostring(key),
        offer and "the offer is up" or "a flyout was just made"))
    if key == KEY_ADD then
        if offer then G.Stack() else G.Swap() end
    elseif key == KEY_LEFT and not (offer and offer.moving) and not (latest and G.moving) then
        G.Plate()
    end
end

-- Edit Action Bar picked an ability up off a button. Where that button has a flyout, the bar offers
-- to edit the flyout.
local function Picked(frame, slot, possess)
    -- another ability picked up: an edit asked for before is off
    if armed then
        armed = nil
        Clear()
    end
    lifted = nil
    if possess or InCombatLockdown() or type(slot) ~= "number" then return end
    local fn, params = frame.pickupFunc, frame.pickupParams
    local lead = Entry(fn, params)
    -- the flyout on the button picked up, not another the same ability leads (F.OnSlot)
    local flyout = lead and F.OnSlot(lead, slot)
    if not flyout or flyout.auto then return end
    local host = Bars.Named(flyout.host)
    if not host or not (Bars.Slot(host) == slot or (Bars.Pad(host) and host:GetID() == slot)) then return end
    -- The flyout's own button picked up: other buttons holding the ability are passed over (F.Apart).
    lifted = flyout
    F.Apart(flyout, slot)
    -- the editor moves icons around the button: only a flyout that stands around its button has one
    if flyout.side or not F.Around() then return end
    Clear()
    picked = { slot = slot, flyout = flyout, lead = lead, fn = fn, params = { unpack(params) } }
    ns.Log(("pad bind: the button of a flyout was picked up (slot %d, %s): Edit Flyout is offered"):format(slot,
        tostring(flyout.host)))
    ShowPicked(frame)
end

-- The dialog's button copies lack the bar's marks: a copy whose ability leads a flyout wears its dots.
local marks
-- A copy of a button showing the flyout's own face (F.Face) shows the same picture.
local function CopyFace(mark, copy, flyout)
    local unit = F.UnitOf(flyout)
    local face = unit and unit.face
    local picture = face and face:IsShown() and face:GetTexture()
    local tex = mark.face
    if tex and mark.mask then
        tex:RemoveMaskTexture(mark.mask)
        mark.mask = nil
    end
    if not picture then
        if tex then tex:Hide() end
        return
    end
    if not tex then
        tex = mark:CreateTexture(nil, "BACKGROUND")
        mark.face = tex
    end
    local own = copy.icon or copy.Icon
    if type(own) ~= "table" or type(own.GetDrawLayer) ~= "function" then own = nil end
    local layer, level = "BACKGROUND", 0
    if own then layer, level = own:GetDrawLayer() end
    -- on the copy, over its icon and under its key and its rim, as on the bar button
    tex:SetParent(copy)
    tex:SetDrawLayer(layer, math.min(7, (level or 0) + 1))
    tex:ClearAllPoints()
    tex:SetAllPoints(own or copy)
    tex:SetTexture(picture)
    local mask = copy.IconMask
    if type(mask) == "table" and type(mask.GetObjectType) == "function" then
        tex:AddMaskTexture(mask)
        mark.mask = mask
    end
    tex:Show()
end
-- a mark no longer laid: its picture, which stands on a copy, goes too
local function Unlay(mark)
    mark:Hide()
    mark.on = nil
    if mark.face then mark.face:Hide() end
end
local function LayMarks()
    local seen, n = Bars.Copies(true), 0
    for slot, copy in pairs(seen) do
        local lead = Bars.ActionAt(slot)
        local flyout = lead and F.OnSlot(lead, slot)
        -- the same ability on two buttons: the flyout is on the one it was last on, where that still holds it
        local home = flyout and Bars.Named(flyout.host)
        local homeSlot = home and Bars.Pad(home) and home:GetID() or nil
        if homeSlot and homeSlot ~= slot and seen[homeSlot] and F.Same(Bars.ActionAt(homeSlot), lead) then
            flyout = nil
        end
        -- only on the copy of its own button: the same ability on another button has no flyout by that (F.OnButton)
        if flyout and not (home and (Bars.Slot(home) == slot or homeSlot == slot)) then flyout = nil end
        if flyout then
            n = n + 1
            local mark = marks.pool[n]
            if not mark then
                mark = CreateFrame("Frame", nil, marks)
                mark.dots = Art.Dots(mark)
                marks.pool[n] = mark
            end
            mark:SetScale(Bars.Scale(copy))
            mark:ClearAllPoints()
            mark:SetAllPoints(copy)
            -- where the flyout's own setting puts its mark, or none
            Art.LayDots(mark.dots, copy, F.Indicator(flyout) ~= "hidden", nil, F.RingMark(flyout))
            CopyFace(mark, copy, flyout)
            mark.on = copy
            mark:Show()
        end
    end
    for i = n + 1, #marks.pool do Unlay(marks.pool[i]) end
    marks.count = n
end
function Marks(on)
    if not on then
        if marks then marks:Hide() end
        return
    end
    if not marks then
        marks = CreateFrame("Frame", nil, UIParent)
        marks:Hide()
        -- over the dialog and its copies, under the picture of a flyout
        marks:SetFrameStrata("FULLSCREEN_DIALOG")
        marks.pool, marks.count, marks.since = {}, 0, 0
        marks:SetScript("OnUpdate", function(self, elapsed)
            self.since = self.since + elapsed
            if self.since < MARK_LOOK then return end
            self.since = 0
            if not (watched and watched:IsShown()) then return self:Hide() end
            xpcall(LayMarks, geterrorhandler())
        end)
        -- the marks put away with the dialog: the pictures on its copies too, till they are laid again
        marks:SetScript("OnHide", function(self)
            for _, mark in ipairs(self.pool) do
                if mark.face then mark.face:Hide() end
            end
        end)
    end
    marks:Show()
    LayMarks()
end
function G.Marks() return marks end

function G.Install(frame)
    if watched or not (frame and hooksecurefunc) then return false end
    for _, name in ipairs({ "EnterBindingMode", "PlaceOrClearHeldActionCapturedInputHandler", "ExitBindingMode",
        "StartListeningForButtons", "TransitionToSelectActionToPickup", "ExitEditMode" }) do
        if type(frame[name]) ~= "function" then return false end
    end
    watched = frame
    -- while the dialog is up the console bar is put away: a flyout stays on its button
    F.StillWhile(function() return frame:IsShown() end)
    local function Guard(fn)
        return function(...) xpcall(fn, geterrorhandler(), ...) end
    end
    hooksecurefunc(frame, "EnterBindingMode", Guard(function()
        Clear()
        lifted = nil
        binding = true
        ns.Log("pad bind: the dialog began a bind")
    end))
    hooksecurefunc(frame, "PlaceOrClearHeldActionCapturedInputHandler", Guard(Placed))
    -- the dialog gone, the console bar is back: a flyout looks for its button again
    local function Gone()
        -- Left while it still held a flyout's ability picked up: the game sets it down on no button (its
        -- ExitEditMode), as its Unbind does, and the flyout is off these bars with it; leaving chose no deleting, so
        -- it is kept in Your Flyouts (F.Discard's keep).
        local held = lifted
        lifted = nil
        if held and not armed then F.Discard(held, "unbind", true) end
        -- an edit asked for in the dialog begins now that the dialog is gone
        if editing and editing.inside then E.Close() end
        local next = armed
        armed = nil
        if next and next.done then next = nil end
        Marks(false)
        Clear()
        F.Moved()
        C_Timer.After(FIND_AFTER, function()
            F.Follow()
            if next then E.Open(next.flyout) end
        end)
    end
    hooksecurefunc(frame, "ExitBindingMode", Guard(function()
        binding = false
        ns.Log("pad bind: the dialog's bind ended")
        Gone()
    end))
    -- moving abilities: the held one was set down, let go or put back, or the mode left
    hooksecurefunc(frame, "TransitionToSelectActionToPickup", Guard(function(self)
        -- Picked up and neither set down nor put back: the game's Unbind. With its ability on no button
        -- the flyout is removed (set down elsewhere or put back, it is on one and stays).
        local gone = lifted
        lifted = nil
        if gone and not armed then F.Discard(gone, "unbind") end
        -- Back at the dialog's first step with the editor still up in it: the dialog acted on a press
        -- that was the editor's (ended by its own button, the editor is closed before the dialog hears of
        -- it). A frame of ours cannot keep the pad from it here: the editor will open after the dialog.
        if editing and editing.inside then
            cannotCatch = true
            ns.Log("pad edit: the game's dialog stepped back while the editor was up in it: "
                .. "the editor will open after it")
            E.Close(true)
        end
        if armed and armed.done then armed = nil end
        Clear()
        -- still waiting to be left for the editor: the bar goes on saying which button does it
        if armed then ShowPicked(self) end
    end))
    -- an ability picked up off a button, where this client's dialog has that step
    if type(frame.SelectActionToPickupCapturedInputHandler) == "function" then
        hooksecurefunc(frame, "SelectActionToPickupCapturedInputHandler", Guard(Picked))
    end
    hooksecurefunc(frame, "ExitEditMode", Guard(Gone))
    -- the game sets its button handler afresh each time it listens: ours rides behind each one
    local pressed = Guard(Pressed)
    hooksecurefunc(frame, "StartListeningForButtons", Guard(function(self)
        ns.Log("pad bind: the dialog listens for the pad")
        self:HookScript("OnGamePadButtonDown", pressed)
        -- the dialog is up: its copies of the bar's buttons are found afresh and wear the flyouts' marks
        Bars.ForgetCopies()
        Marks(true)
    end))
    return true
end

function G.Offer() return offer end
function G.Bar() return legend or nil, prompts end

ns.OnStart(function() G.Install(GamepadActionBarEditFrame) end)
-- while a bind handed over is placed, and while its offer stands, the flyouts stay where they are, as they do while
-- the game's dialog is up
F.StillWhile(function() return handing or (asking ~= nil and asking:IsShown()) end)

-- Icon window under the pad (ns.IconPad): A Select, Y Confirm, B Exit, X reset icon, D-pad moves.
-- The game's navigator taints if an addon drives it; ours moves to the nearest part within 45 degrees.
do
    local NAME = "FallensFlyoutsIconPad"
    local KEYS = { "PADDUP", "PADDDOWN", "PADDLEFT", "PADDRIGHT", KEY_ADD, KEY_LEFT, KEY_EDIT, KEY_BACK }
    -- a D-pad side: its step in the game's list (by its icons' numbers); on the screen it is the same, upside down
    local MOVES = { PADDUP = { 0, -1 }, PADDDOWN = { 0, 1 }, PADDLEFT = { -1, 0 }, PADDRIGHT = { 1, 0 } }
    -- a D-pad side held: how long before it goes on by itself, and how often then
    local HOLD, AGAIN = 0.4, 0.08
    -- the game's pointer: its art, its scale, and how far over the button's left edge its point stands
    local POINTER, POINTER_SCALE, POINTER_X = "gamepad-largecursor-white", 0.8, 10
    local LIST_STRIDE = 10
    -- how far round from the side pressed the next part may stand: the game's 45 degrees (as far across as along);
    -- with none there, three times as far across as along
    local ROUND, FURTHER = 1, 3
    -- the room kept over and under a part of the Settings side scrolled into its view
    local ROOM = 8

    local function Win() return ns.Icon and ns.Icon.popup end
    local function PadUI()
        return InputUtil ~= nil and InputUtil.IsGamepadUIEnabled ~= nil and InputUtil.IsGamepadUIEnabled() == true
    end
    local function Shown(frame)
        return type(frame) == "table" and frame.IsVisible ~= nil and frame:IsVisible() == true
    end
    -- the row's choices as they stand, the last one used first
    local function Row()
        local own, out = ns.Icon.own, {}
        if not (own and own:IsVisible()) then return out end
        if own.last:IsShown() then out[1] = own.last end
        for _, button in ipairs(own.buttons) do
            if button:IsShown() then out[#out + 1] = button end
        end
        return out
    end
    local function List() return Win().IconSelector end
    local function Count()
        local list = List()
        if not (list and list:IsVisible() and list.GetNumSelections) then return 0 end
        return list:GetNumSelections() or 0
    end
    local function Stride()
        local list = List()
        return list.GetStride and list:GetStride() or LIST_STRIDE
    end
    -- the list's button for an icon, the list scrolled to it first where it is out of view
    local function InList(i)
        local list = List()
        if list.ScrollToElementDataIndex then
            list:ScrollToElementDataIndex(i, ScrollBoxConstants and ScrollBoxConstants.AlignNearest or nil)
        end
        if not list.EnumerateButtons then return nil end
        for button in list:EnumerateButtons() do
            if button.GetSelectionIndex and button:GetSelectionIndex() == i then return button end
        end
    end
    -- the Settings side up (the window's second tab), and the icon picked at the window's top
    local function Settings() return Shown(ns.Icon.advanced) end
    local function IconUp()
        local area = Win().BorderBox.SelectedIconArea
        return area and area.SelectedIconButton
    end
    -- the window's typing boxes (its name, the search, the tooltip's words of one's own), and the one typed in
    local function Finder() return ns.Icon.advanced and ns.Icon.advanced.finder or {} end
    local function Boxes()
        return { Win().BorderBox.IconSelectorEditBox, ns.Icon.search, ns.Icon.tipBox, Finder().box }
    end
    local function Typing()
        for _, box in ipairs(Boxes()) do
            if type(box) == "table" and box.HasFocus and box:HasFocus() then return box end
        end
    end
    local function IsBox(frame) return frame.IsObjectType ~= nil and frame:IsObjectType("EditBox") end
    local function IsDrop(frame)
        return frame.GetMenuDescription ~= nil and frame.Pick ~= nil and frame:GetMenuDescription() ~= nil
    end

    -- A part of the Settings side stands as wide as its row: a drop down with its words before it, a box to tick with
    -- its words after it. The pointer goes up and down the column row by row, as down the game's Settings window,
    -- whose rows are its parts; by the drop downs alone it would go past every box to tick.
    local rows = setmetatable({}, { __mode = "k" })
    -- the Settings side's column as it stands, top to bottom, and the icons' keys in a row at its foot
    local function Column()
        local I, column, keys = ns.Icon, {}, {}
        for _, item in ipairs(I.advanced.stack or {}) do
            local part, words
            if item.kind == "box" then
                part = I.tipBox
            elseif item.drop then
                part, words = item.drop, item.frame
            elseif item.kind == "check" then
                part, words = item.frame, item.frame.Text or item.frame.text or item.frame.label
            elseif item.kind ~= "head" then
                part = item.frame
            end
            if Shown(part) then
                column[#column + 1] = part
                if words then rows[part] = { part, words } end
            end
        end
        for _, key in ipairs(I.advanced.keys or {}) do
            if Shown(key) then keys[#keys + 1] = key end
        end
        return column, keys
    end
    -- Every part of the window the pointer can stand on but the icons of the game's list, on the side that is up: the
    -- name box and the icon picked; on the icons' side the search box, the kinds of icons, the row of the flyout's own
    -- and the reset button; on the Settings side each of its parts, its icons' keys too; and the two tabs.
    local function Parts()
        local I, out = ns.Icon, {}
        local function Add(frame) if Shown(frame) then out[#out + 1] = frame end end
        local border = Win().BorderBox
        Add(border.IconSelectorEditBox)
        Add(IconUp())
        if Settings() then
            Add(I.advanced.resetAll)
            Add(Finder().box)
            local list = Finder().list
            if Shown(list) then
                -- what its search found, over the settings
                for _, row in ipairs(list.rows) do Add(row) end
            else
                local column, keys = Column()
                for _, part in ipairs(column) do Add(part) end
                for _, key in ipairs(keys) do Add(key) end
            end
        else
            Add(I.search)
            Add(border.IconTypeDropdown)
            for _, button in ipairs(Row()) do Add(button) end
            Add(I.reset)
        end
        for _, tab in ipairs(I.tabs or {}) do Add(tab) end
        return out
    end
    IP.Parts = Parts

    -- a part's rectangle on the screen, its row's where it stands for one: left, right, bottom, top (the row's words
    -- are in the part's own frame of reference, the column)
    local function Rect(frame)
        if not (type(frame) == "table" and frame.GetLeft) then return nil end
        local left, right, bottom, top
        for _, one in ipairs(rows[frame] or { frame }) do
            local l, r, t, b
            if one.GetLeft then l, r, t, b = one:GetLeft(), one:GetRight(), one:GetTop(), one:GetBottom() end
            if l and r and t and b then
                left, right = math.min(left or l, l), math.max(right or r, r)
                bottom, top = math.min(bottom or b, b), math.max(top or t, t)
            end
        end
        if not left then return nil end
        local scale = frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
        return { left * scale, right * scale, bottom * scale, top * scale }
    end
    -- The part the pointer goes to from the rectangle `from` on the D-pad's side `key`: the nearest whose nearest point
    -- stands on that side within the game's 45 degrees of it; with none, the nearest a little further round.
    local function Toward(from, key, frames, skip)
        local wayX, wayY = MOVES[key][1], -MOVES[key][2]
        local x, y = (from[1] + from[2]) / 2, (from[3] + from[4]) / 2
        local best, bestFar, near, nearFar
        for _, frame in ipairs(frames) do
            local rect = frame ~= skip and Rect(frame)
            if rect then
                local dx = math.max(rect[1], math.min(rect[2], x)) - x
                local dy = math.max(rect[3], math.min(rect[4], y)) - y
                local along, across = dx * wayX + dy * wayY, math.abs(dx * wayY - dy * wayX)
                local far = dx * dx + dy * dy
                if along > 0 and across <= along * ROUND then
                    if not best or far < bestFar then best, bestFar = frame, far end
                elseif along > 0 and across <= along * FURTHER then
                    if not near or far < nearFar then near, nearFar = frame, far end
                end
            end
        end
        return best or near
    end
    -- the game's list's icons in its view, as the game's navigator takes a scroll frame's buttons (IsButtonValid)
    local function Listed()
        local out, list = {}, List()
        if Count() == 0 or not list.EnumerateButtons then return out end
        local room = Rect(list)
        for button in list:EnumerateButtons() do
            local rect = Rect(button)
            local x, y = rect and (rect[1] + rect[2]) / 2, rect and (rect[3] + rect[4]) / 2
            if rect and (not room or (x > room[1] and x < room[2] and y > room[3] and y < room[4])) then
                out[#out + 1] = button
            end
        end
        return out
    end
    local function Button(at)
        if not at then return nil end
        if at.kind == "list" then
            local n = Count()
            return n > 0 and InList(math.min(at.i, n)) or nil
        end
        return Shown(at.frame) and at.frame or nil
    end

    -- A part of the Settings side gone to is scrolled into its view, as the game's navigator scrolls a frame to the
    -- button it goes to (HandleScroll).
    local function IntoView(frame)
        local advanced = ns.Icon.advanced
        local content = advanced and advanced.content
        local scroll = advanced and advanced.view and advanced.view.scroll
        if not (content and scroll and scroll.SetVerticalScroll and Settings()) then return end
        local up = frame
        while up and up ~= content do up = up.GetParent and up:GetParent() or nil end
        if not up then return end
        local top, from, to = content:GetTop(), frame:GetTop(), frame:GetBottom()
        if not (top and from and to) then return end
        local was, tall = scroll:GetVerticalScroll() or 0, scroll:GetHeight() or 0
        local at = was
        if top - from - ROOM < at then
            at = top - from - ROOM
        elseif top - to + ROOM > at + tall then
            at = top - to + ROOM - tall
        end
        at = math.max(0, math.min(scroll:GetVerticalScrollRange() or 0, at))
        if at ~= was then scroll:SetVerticalScroll(at) end
    end

    -- The button pointed at, as the game's navigator points at one: its highlight held, what it does on the mouse's
    -- coming done (its tooltip), and the pointer at its left.
    local function Leave()
        local was = IP.lit
        IP.lit = nil
        if not was then return end
        if was.UnlockHighlight then was:UnlockHighlight() end
        local leave = was:GetScript("OnLeave")
        if leave then xpcall(leave, geterrorhandler(), was) end
    end
    local function Point()
        Leave()
        local button = IP.on and Button(IP.at) or nil
        local pointer = IP.pointer
        if not button then
            if pointer then pointer:Hide() end
            return
        end
        IntoView(button)
        IP.lit = button
        if button.LockHighlight then button:LockHighlight() end
        local enter = button:GetScript("OnEnter")
        if enter then xpcall(enter, geterrorhandler(), button) end
        if pointer then
            pointer:ClearAllPoints()
            pointer:SetPoint("RIGHT", button, "LEFT", POINTER_X / POINTER_SCALE, 0)
            pointer:Show()
        end
    end
    function IP.At() return IP.on and IP.at or nil, IP.lit end

    -- Where the pointer starts: on what the bar button shows, a picture of the game's list (the list has it chosen) or
    -- the one of the row marked, else the list's first icon. On the Settings side, its tab.
    local function Start()
        if Settings() then
            local tab = ns.Icon.tabs and ns.Icon.tabs[2]
            return { kind = "frame", frame = Shown(tab) and tab or Parts()[1] }
        end
        local row, n, flyout, list = Row(), Count(), ns.Icon.Target(), List()
        local chosen = list.GetSelectedIndex and list:GetSelectedIndex()
        local listed = type(chosen) == "number" and chosen >= 1 and chosen <= n
        if listed and flyout and flyout.icon then return { kind = "list", i = chosen } end
        for _, button in ipairs(row) do
            local marked = button.SelectedTexture and button.SelectedTexture:IsShown()
            if marked then return { kind = "frame", frame = button } end
        end
        if listed then return { kind = "list", i = chosen } end
        if n > 0 then return { kind = "list", i = 1 } end
        return { kind = "frame", frame = row[1] or Parts()[1] }
    end

    -- Up or down the Settings side's column: the next part of it that way, in its order, as up and down the game's
    -- Settings window (from its last part down, the icons' keys; from them up, its last part). Laid out, a box to tick
    -- stands at the left with its words, a drop down at the right past its row's words, and the delete button alone at
    -- the left: the nearest that way would go past those. Nil where the column has none that way (its top: the parts
    -- over it are the nearest's).
    local function Down(frame, step)
        local column, keys = Column()
        for i, part in ipairs(column) do
            if part == frame then return column[i + step] or (step > 0 and keys[1]) or (step > 0 and part) or nil end
        end
        for _, part in ipairs(keys) do
            if part == frame then return step < 0 and column[#column] or part end
        end
    end

    -- One step of the pointer: about the game's list by its rows of icons, the list as it stands now (a search changes
    -- it); up and down the Settings side's column; off their edges, or from any other part, to the nearest part that
    -- way, the list's icons in view among them.
    local function Step(key)
        local box = Typing()
        if box then box:ClearFocus() end
        local at, n, stride = IP.at, Count(), Stride()
        local down = at.kind == "frame" and MOVES[key][1] == 0 and Settings() and Down(at.frame, MOVES[key][2])
        if down then
            IP.at = { kind = "frame", frame = down }
            return Point()
        end
        if at.kind == "list" and n > 0 then
            local dx, dy = MOVES[key][1], MOVES[key][2]
            local i = math.min(at.i, n)
            local column, to = (i - 1) % stride, nil
            if dx < 0 and column > 0 then
                to = i - 1
            elseif dx > 0 and column < stride - 1 and i < n then
                to = i + 1
            elseif dy < 0 and i > stride then
                to = i - stride
            elseif dy > 0 and i + stride <= n then
                to = i + stride
            elseif dy > 0 and math.ceil(i / stride) < math.ceil(n / stride) then
                to = n
            end
            if to then
                IP.at = { kind = "list", i = to }
                return Point()
            end
            -- off the list's edge: the nearest part that way, and under its last row the reset button
            local from = Rect(InList(i))
            local frame = from and Toward(from, key, Parts())
            if not frame and dy > 0 and Shown(ns.Icon.reset) then frame = ns.Icon.reset end
            if frame then IP.at = { kind = "frame", frame = frame } end
            return Point()
        end
        local frames, listed = Parts(), {}
        local from = at.kind == "frame" and Shown(at.frame) and Rect(at.frame)
        if not from then
            IP.at = Start()
            return Point()
        end
        for _, button in ipairs(Listed()) do
            frames[#frames + 1] = button
            listed[button] = true
        end
        local frame = Toward(from, key, frames, at.frame)
        if frame and listed[frame] then
            IP.at = { kind = "list", i = frame:GetSelectionIndex() }
        elseif frame then
            IP.at = { kind = "frame", frame = frame }
        end
        Point()
    end

    -- A drop down's next choice, past its last back to its first: as a turn of the mouse wheel over it changes it (the
    -- game's own Pick of the drop down), its list never opened. A menu of the game's opened by an addon's code under
    -- the pad is given the game's controller focus (FrameControlsManager.lua, at MenuProxy.OnShow) by code that refuses
    -- an addon's call (SmartNavigation's EnsureIsSecure): the game's own dialog under the window could be left
    -- without it.
    -- A drop down whose choices are menus of their own (a click with a key held) has no one next choice.
    local function Turn(drop)
        if not drop:IsEnabled() then return end
        if drop.GenerateMenu then drop:GenerateMenu() end
        local menu = drop:GetMenuDescription()
        if not (menu and menu.EnumerateElementDescriptions) then return end
        local radios, at = {}, nil
        for _, choice in menu:EnumerateElementDescriptions() do
            if choice.IsRadio and choice:IsRadio() and choice:CanSelect() then
                radios[#radios + 1] = choice
                if not at and choice:IsSelected() then at = #radios end
            end
        end
        if #radios == 0 then return end
        drop:Pick(radios[(at or 0) % #radios + 1], MenuInputContext and MenuInputContext.MouseWheel or nil)
    end

    -- a D-pad side held goes on stepping
    local function Held(_, elapsed)
        local held = IP.held
        if not held then return end
        held.wait = held.wait - elapsed
        if held.wait > 0 then return end
        held.wait = AGAIN
        if IP.on then Step(held.key) end
    end
    local function Owner()
        if IP.owner then return IP.owner end
        local owner = CreateFrame("Frame", NAME, UIParent)
        owner:Hide()
        owner:SetScript("OnUpdate", Held)
        for _, key in ipairs(KEYS) do
            local button = CreateFrame("Button", NAME .. key, owner)
            -- the press and the letting go: a D-pad side held goes on
            button:RegisterForClicks("AnyDown", "AnyUp")
            button:SetScript("OnClick", function(_, _, down)
                xpcall(IP.Press, geterrorhandler(), key, down ~= false)
            end)
        end
        IP.owner = owner
        return owner
    end
    local function Pointer(win)
        if IP.pointer then return IP.pointer end
        local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(POINTER)
        if not info then return nil end
        local pointer = CreateFrame("Frame", nil, win)
        pointer:SetSize(info.width or 1, info.height or 1)
        pointer:SetScale(POINTER_SCALE)
        pointer:SetFrameLevel(win:GetFrameLevel() + PANEL_LEVEL)
        local art = pointer:CreateTexture(nil, "OVERLAY")
        art:SetAtlas(POINTER)
        art:SetAllPoints(pointer)
        local color = GAMEPAD_SMARTNAV_CURSOR_COLOR
        if type(color) == "table" and color.GetRGBA then art:SetVertexColor(color:GetRGBA()) end
        pointer:Hide()
        IP.pointer = pointer
        return pointer
    end
    -- the hint bar under the window, of the game's make, in the game's order (bottom, left, top), the right button last
    local function Bar(win)
        if IP.bar ~= nil then return IP.bar or nil end
        IP.bar = false
        local maker = InputPromptLegends and InputPromptLegends.CreateInputLegend
        if not maker then return nil end
        local ok, made = pcall(maker, win, "iconPad")
        if not ok or type(made) ~= "table" then return nil end
        local built = pcall(function()
            IP.prompts = { select = PromptOn(made, KEY_ADD, TEXT.iconSelect),
                reset = PromptOn(made, KEY_LEFT, ns.Icon.TEXT.reset),
                confirm = PromptOn(made, KEY_EDIT, TEXT.iconConfirm), exit = PromptOn(made, KEY_BACK, TEXT.iconExit) }
        end)
        if not built then return nil end
        IP.bar = made
        return made
    end
    function IP.Bar() return IP.bar or nil, IP.prompts end
    -- the hint bar as the window stands: X while its reset button is there, B Back while a box is typed in
    local function Relabel()
        local bar, said = IP.bar, IP.prompts
        if not (bar and said) then return end
        said.reset:SetShown(Shown(ns.Icon.reset))
        said.exit:SetPromptText(Typing() and TEXT.iconBack or TEXT.iconExit)
        bar:ApplyDefaultPromptPositioning()
    end
    -- A typing box: the hint bar follows its being typed in, however that came, and a pad button it is given while it
    -- has the keyboard is the window's here too (a press heard both ways is done once).
    local function Hook(box)
        IP.hooked = IP.hooked or {}
        if type(box) ~= "table" or not box.HookScript or IP.hooked[box] then return end
        IP.hooked[box] = true
        local function Typed() if IP.on then Relabel() end end
        box:HookScript("OnEditFocusGained", Typed)
        box:HookScript("OnEditFocusLost", Typed)
        local function Pad(down)
            return function(_, key)
                if IP.on and type(key) == "string" and key:find("^PAD") then
                    xpcall(IP.Press, geterrorhandler(), key, down, box)
                end
            end
        end
        box:HookScript("OnKeyDown", Pad(true))
        box:HookScript("OnKeyUp", Pad(false))
    end

    -- The window came up: in the game's gamepad mode, out of a fight, the pad is its own until it goes.
    function IP.Shown()
        local win = Win()
        if not (win and win:IsShown()) or InCombatLockdown() or not PadUI() then return end
        IP.on, IP.held = true, nil
        local owner = Owner()
        owner:Show()
        -- over the game's dialog the editor's frame hands the presses on; bound keys are never the dialog's
        local over = editing ~= nil and editing.inside ~= nil and editing.window ~= nil
        if not over then
            for _, key in ipairs(KEYS) do SetOverrideBindingClick(owner, true, key, NAME .. key) end
        end
        for _, box in ipairs(Boxes()) do Hook(box) end
        -- The window puts the cursor in its name box as it opens (the game's own does so for a macro's name): under the
        -- pad it starts on the pointer, the box typed in only once A is pressed on it. In it from the start, the
        -- first B only left the box: B is Exit at one press.
        local typing = Typing()
        if typing then typing:ClearFocus() end
        Pointer(win)
        local bar = Bar(win)
        if bar then
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", win, "BOTTOMLEFT")
            bar:Show()
            Relabel()
        end
        IP.at = Start()
        Point()
        -- (the game's list lays out its buttons as it is shown: pointed at again once it has)
        C_Timer.After(0, function() if IP.on then Point() end end)
        ns.Log(("pad: the icon and name window has the pad%s"):format(over and ", over Edit Action Bar" or ""))
    end
    -- the window gone: the pad's buttons are the game's again
    function IP.Hidden()
        if not IP.on then return end
        IP.on, IP.held, IP.at = false, nil, nil
        Leave()
        if IP.pointer then IP.pointer:Hide() end
        local owner = IP.owner
        if owner then
            if not InCombatLockdown() then ClearOverrideBindings(owner) end
            owner:Hide()
        end
        ns.Log("pad: the icon and name window gave the pad back")
    end
    -- A fight: the pad is the game's at once, and the window it had goes, as Exit (with no pad of its own left there
    -- would be no way out of it). Nothing waits on its going.
    function IP.Off()
        if not IP.on then return end
        IP.leaving = true
        local win = Win()
        if win and win:IsShown() then win:CancelButton_OnClick() end
        IP.Hidden()
        IP.leaving = false
    end
    function IP.Leaving() return IP.leaving == true end

    -- What A does on the part pointed at: types in a box, takes a drop down's next choice, shows the icon picked in the
    -- list (the pointer goes to it there), else clicks it as the mouse does.
    local function Choose(frame)
        if IsBox(frame) then return frame:SetFocus() end
        if IsDrop(frame) then return Turn(frame) end
        if not frame:IsEnabled() then return end
        -- (a click as the mouse's: let go of the left button, which every one of them listens for)
        frame:Click("LeftButton", false)
        if frame ~= IconUp() then return end
        local i = List().GetSelectedIndex and List():GetSelectedIndex()
        if type(i) == "number" and i >= 1 and i <= Count() then IP.at = { kind = "list", i = i } end
    end

    -- One pad button pressed (`down`) or let go, while the window has the pad; `via`, a typing box that was given it.
    function IP.Press(key, down, via)
        if not IP.on then return false end
        local now = GetTime()
        if via ~= IP.via and key == IP.key and down == IP.down and now == IP.when then return true end
        IP.via, IP.key, IP.down, IP.when = via, key, down, now
        if not down then
            if IP.held and IP.held.key == key then IP.held = nil end
            return true
        end
        -- an icon's key waited for on the Settings side: this press is it (inside the game's dialog the editor's frame
        -- over it has every press first)
        local K = ns.Keys
        if K and K.Waiting() and K.Heard then
            K.Heard(key, true)
            return true
        end
        local win, box = Win(), Typing()
        if MOVES[key] then
            IP.held = { key = key, wait = HOLD }
            Step(key)
        elseif key == KEY_ADD then
            local frame = Button(IP.at)
            if box then box:ClearFocus() end
            if frame and frame ~= box then Choose(frame) end
            Point()
        elseif key == KEY_LEFT then
            local reset = ns.Icon.reset
            if Shown(reset) and reset:IsEnabled() then reset:Click("LeftButton", false) end
        elseif key == KEY_EDIT then
            win:OkayButton_OnClick()
        elseif key == KEY_BACK then
            if box then box:ClearFocus() else win:CancelButton_OnClick() end
        end
        if IP.on then Relabel() end
        return true
    end
end

-- nothing on the bars changes in a fight
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    -- first of all the pad's buttons go back to the game: in a fight they could not
    if event == "PLAYER_REGEN_DISABLED" then IP.Off() end
    E.Close()
    if event == "PLAYER_REGEN_ENABLED" then
        -- an offer put away in the fight gives the pad's buttons back now
        if asking and not asking:IsShown() then ClearOverrideBindings(asking) end
        return
    end
    armed = nil
    Clear()
end)
