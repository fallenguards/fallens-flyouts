local _, ns = ...
-- luacheck: read globals GamepadActionBarEditFrame hooksecurefunc InCombatLockdown GetCursorInfo ClearCursor
-- luacheck: read globals CreateFrame UIParent unpack geterrorhandler PlaceAction InputPromptLegends
-- luacheck: read globals C_Spell C_Item PickupMacro GetMacroInfo GAMEPAD_FACE_LEFT GAMEPAD_FACE_TOP GAMEPAD_FACE_RIGHT
-- luacheck: read globals GAMEPAD_PROMPT_DIVIDER_SLASH FRAME_ACTION_EDIT_ACTION_BAR FRAME_ACTION_CANCEL
-- luacheck: read globals GAMEPAD_FACE_BOTTOM GetTime C_Timer FRAME_ACTION_UNBIND
-- luacheck: read globals SetOverrideBindingClick ClearOverrideBindings HasAction PickupAction
-- luacheck: read globals GamepadActionBarBindingUtil GAMEPAD_EDIT_FRAME_BIND_INFO_FRAME_TITLE FRAME_ACTION_BACK

-- The game's gamepad mode, binding an ability or moving one about (Edit
-- Action Bar). Put onto a button that holds an ability, the new one takes its
-- place, as ever. The hint bar under the dialog then names both ways on: swap
-- the old one out, or keep it there and add the new one to its flyout.
--
-- The game's dialog is only watched. None of its fields is written and none
-- of its calls is made: its code never runs under ours. It takes every pad
-- button itself while it is up, so the press is read off its own handler.
local G, E = {}, {}
ns.PadBind, ns.PadEdit = G, E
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
    iconNote = "The icon and name window opens then.",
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

-- the flyout the old one leads, on that button or wherever it is
local function Led(button, old)
    local flyout = button and F.At(button:GetName())
    if flyout and Same(flyout.main, old) then return flyout end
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
    local function Prompt(key, text)
        local divider = GAMEPAD_PROMPT_DIVIDER_SLASH
        local frame = made:GetOrCreatePromptFrameUsingTemplateAndInputs("StandardOneIcon", { key }, divider)
        frame:SetPromptText(text)
        frame:EnablePrompt()
        return frame
    end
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
        token.ring = token:CreateTexture(nil, "OVERLAY", nil, 1)
        token.ring:SetAtlas(Art.NAMES.frameOver)
        token.ring:SetSize(Art.OVER_W, Art.OVER_H)
        token.ring:SetPoint("TOPLEFT")
        token.ring:Hide()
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
    Art.LayDisc(v.plate, v, plate and radius or nil)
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
    prompts.back:SetPromptText(armed and (armed.icon and TEXT.icon or TEXT.openEditor)
        or (FRAME_ACTION_CANCEL or TEXT.cancel))
    if prompts.plate then prompts.plate:Hide() end
    if prompts.icon then prompts.icon:Hide() end
    -- Waiting to be left, the dialog is either still holding (its box of the held ability is up, and the
    -- notice stands in it) or back at its first step, where the bar alone says it. Just picked up, the
    -- box of the held ability is the one the game is about to put up.
    local box = frame.BindingInfoFrame
    local holding = armed ~= nil and type(box) == "table" and box:IsShown()
    Up(frame, bar, armed ~= nil and not holding)
    Cover(frame, holding)
    if holding and armed.icon then
        Notice(frame, { TEXT.note1:format(F.PadText(KEY_BACK, NOTE_GLYPH)), TEXT.iconNote })
    elseif holding then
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
    picked, armed = nil, { flyout = p.flyout, slot = p.slot, bars = bars }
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
    if not pass then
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
    local inside = editing.inside
    editing = nil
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

-- RB in the editor: the icon and name window for the flyout being edited, as a right-click on its bar
-- button opens it. The editor closes, so that the window has the pad. Inside the game's dialog, which keeps
-- the pad while it is up, the window opens once the dialog is left.
function E.Icon()
    local e = editing
    if not (e and ns.Icon) then return false end
    local flyout = e.flyout
    if e.inside then
        if armed then armed.icon = true end
        E.Close(true)
        ShowPicked(watched)
        ns.Log("pad edit: the icon and name window opens once the dialog is left")
        return true
    end
    E.Close()
    ns.Icon.Open(flyout)
    ns.Log(("pad edit: the icon and name window for the flyout on %s"):format(tostring(flyout.host)))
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

-- `dialog`: the game's dialog, to edit inside it; none, to edit after it with the pad's buttons bound
function E.Open(flyout, dialog)
    if InCombatLockdown() or not flyout or flyout.auto or not Legend() then return false end
    if not F.UnitOf(flyout) then return false end
    F.Shut()
    -- the first icon round the dial is the one selected
    local mark, low = 1, nil
    for i, spot in ipairs(F.Spots(flyout.entries)) do
        if not low or spot < low then mark, low = i, spot end
    end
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
    if armed then return Heal(frame, slot, possess) end
    -- set down, the picked up ability is the game's to move: Edit Flyout is no longer offered for it
    picked = nil
    if possess then return Skip("a pet bar button") end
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
    if possess or InCombatLockdown() or type(slot) ~= "number" then return end
    local fn, params = frame.pickupFunc, frame.pickupParams
    local lead = Entry(fn, params)
    local flyout = lead and F.Of(lead)
    if not flyout or flyout.auto then return end
    -- the editor moves icons around the button: only a flyout that stands around its button has one
    if flyout.side or not F.Around() then return end
    local host = Bars.Named(flyout.host)
    if not host or not (Bars.Slot(host) == slot or (Bars.Pad(host) and host:GetID() == slot)) then return end
    Clear()
    picked = { slot = slot, flyout = flyout, lead = lead, fn = fn, params = { unpack(params) } }
    ns.Log(("pad bind: the button of a flyout was picked up (slot %d, %s): Edit Flyout is offered"):format(slot,
        tostring(flyout.host)))
    ShowPicked(frame)
end

-- The dialog's button copies lack the bar's marks: a copy whose ability leads a flyout wears its dots.
local marks
local function LayMarks()
    local seen, n = Bars.Copies(true), 0
    for slot, copy in pairs(seen) do
        local lead = Bars.ActionAt(slot)
        local flyout = lead and F.Of(lead)
        -- the same ability on two buttons: the flyout is on the one it was last on, where that still holds it
        local home = flyout and Bars.Named(flyout.host)
        local homeSlot = home and Bars.Pad(home) and home:GetID() or nil
        if homeSlot and homeSlot ~= slot and seen[homeSlot] and F.Same(Bars.ActionAt(homeSlot), lead) then
            flyout = nil
        end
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
            Art.LayDots(mark.dots, copy, true)
            mark.on = copy
            mark:Show()
        end
    end
    for i = n + 1, #marks.pool do
        marks.pool[i]:Hide()
        marks.pool[i].on = nil
    end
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
        binding = true
        ns.Log("pad bind: the dialog began a bind")
    end))
    hooksecurefunc(frame, "PlaceOrClearHeldActionCapturedInputHandler", Guard(Placed))
    -- the dialog gone, the console bar is back: a flyout looks for its button again
    local function Gone()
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
            if next and next.icon and ns.Icon then
                ns.Icon.Open(next.flyout)
            elseif next then
                E.Open(next.flyout)
            end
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
        if picked and not armed then F.Discard(picked.flyout) end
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

-- nothing on the bars changes in a fight
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    -- first of all the pad's buttons go back to the game: in a fight they could not
    E.Close()
    if event == "PLAYER_REGEN_ENABLED" then
        -- an offer put away in the fight gives the pad's buttons back now
        if asking and not asking:IsShown() then ClearOverrideBindings(asking) end
        return
    end
    armed = nil
    Clear()
end)
