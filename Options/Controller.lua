local _, ns = ...
-- luacheck: read globals CreateFrame Settings C_Timer

local UI = {}
ns.ControllerUI = UI

local panel = CreateFrame("Frame")
panel:Hide()
panel.name = ns.Arrange.TEXT.pad
UI.panel = panel

function UI.Build()
    if panel.built then return end
    ns.Start()
    ns.Arrange.BuildPad(panel, ns.OptionsScroller(panel))
    panel.built = true
end

-- it scrolls as far as its lowest control
function UI.Fit()
    if panel.built then ns.OptionsFit(panel, panel.arrange and panel.arrange.off) end
end

panel:SetScript("OnShow", function()
    UI.Build()
    ns.Arrange.Refresh()
    -- measured once the game has placed the page in its window
    C_Timer.After(0, UI.Fit)
    if ns.OptionsPageShown then ns.OptionsPageShown(panel) end
end)
panel:SetScript("OnHide", function()
    if ns.OptionsPageHidden then ns.OptionsPageHidden() end
end)

if Settings and Settings.RegisterCanvasLayoutSubcategory and ns.OptionsCategory then
    Settings.RegisterCanvasLayoutSubcategory(ns.OptionsCategory, panel, ns.Arrange.TEXT.pad)
end
