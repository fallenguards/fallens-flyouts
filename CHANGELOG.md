# Changelog

## [1.26.0] - 2027-01-02

### Added
- New "Casts on tap, opens on hold" choice for "Keybind action" on the General page, for a flyout where you mostly use the ability on its button but want the rest one key away. A tap of the flyout's key casts the ability its button shows. Held a moment longer, the flyout opens, so you can press another ability's key, or on a radial flyout point the mouse at one and let go. Let go with nothing picked and it closes with nothing cast. For one flyout, right-click its button and set "Keybind action" on the "Settings (this flyout)" tab.
- New "Health Potions" and "Mana Potions" on the Automatic Flyouts page: ready-made flyouts of the potions in your bags that give health, and of those that give mana.
- Flyouts you make under "Make Your Own" on the Automatic Flyouts page can be narrowed to the items you mean, for when a ready-made kind holds more than you want. Type words in "Must say" and only items whose name or tooltip holds one of them go in, such as protection for your protection potions. "Must not say" keeps items out. "Holds now" shows what the flyout would hold as you type, and a click on an item there leaves that one out. The gear on one of yours changes what it holds, and a new "Any usable item" kind reaches items the other kinds do not.

### Fixed
- After a login or /reload in the middle of a fight, a flyout key set to "Casts the ability shown" casts the ability on its button. Before, on bars other than Action Bar 1 it could do nothing until the fight ended.

## [1.25.0] - 2026-12-31

### Added
- New "Remake conjured items" setting on the General page, for mages and warlocks who keep a Mana Gem, a Healthstone or conjured food or water in a flyout made by hand. With it on, when you run out of the item, its icon casts the spell that makes it, if your character knows that spell, and uses the item again once you have one. If you use up your last one in a fight, the icon changes when the fight ends. For one flyout, right-click its button and set "Remake conjured items" on the "Settings (this flyout)" tab.

## [1.24.0] - 2026-12-31

### Added
- New "Pet Commands" automatic flyout on the Automatic Flyouts page, for characters with a pet. It puts everything on your pet's action bar (Attack, Follow, Stay, its stances and its abilities) on one bar button. When you switch pets or change what is on that bar, the flyout changes with it.
- New "Item count size" setting on the General page, for when the numbers on item icons are hard to read. It makes the numbers that show how many you have larger or smaller, from 50% to 200%. For one flyout, right-click its button and set "Item counts" on the "Settings (this flyout)" tab.

## [1.23.0] - 2026-12-30

### Added
- New "Professions" automatic flyout on the Automatic Flyouts page. It puts your professions on one bar button, along with what goes with them, such as Smelting, Disenchant and the cooking campfire, so they no longer take a button each. A profession you learn later is added by itself.
- New "Hearthstones" automatic flyout. It holds your Hearthstone, the toys you own that take its place, and Astral Recall if you are a shaman. A new hearthstone toy is added by itself.

### Fixed
- With a bar addon such as Bartender4, two flyouts saved on the same bar button caused a small stutter every second and closed any open flyout right away. The flyouts now stay open and the stutter is gone.

## [1.22.0] - 2026-12-29

### Added
- New "Target Markers" automatic flyout on the Automatic Flyouts page. It puts the eight target markers (skull, cross and the rest) on one bar button, so you can mark targets for your group without the right-click menu. Each icon sets its marker on your target or takes it off again, and with no target the marker goes on you. Drag it onto an action bar like the other automatic flyouts.
- New "World Markers" automatic flyout, on game versions that have world markers. It holds the eight world markers and one icon that clears them all. Each icon sets its marker on the ground or takes it off again.

## [1.21.0] - 2026-12-29

### Added
- New "Hide spells I have not learned" setting on the General page, off by default. A flyout can hold a spell your character does not have, such as a talent from your other spec or a spell an alt sharing your profile has not trained yet. Until now it showed grayed. With the setting on, it is left out of the flyout and comes back by itself once the character has it. For one flyout, right-click its button and set "Spells not learned" on the "Settings (this flyout)" tab.

## [1.20.0] - 2026-12-29

### Added
- New "Standard flyout", "Dark", "Class color" and "Custom" choices for "Ring style" under "Size and background" on the General page. "Standard flyout" gives a ring the see-through dark background and thin gray border of a "Standard" flyout. "Dark" is a black background with a thin gray border, and "Class color" a black background with a border in your class color. For one flyout, right-click its button and set "Ring style" on the "Settings (this flyout)" tab.
- The "Custom" ring style has colors of your own. With it picked, a "Ring colors" row appears under "Ring style", with a color and an opacity each for the background and the border.
- New "Show a ring's border" setting beside "Ring style". With it off, a ring keeps its background and has no border around it. It does not apply to the "Gamepad" and "No background" ring styles. For one flyout, right-click its button and set "Ring border" on the "Settings (this flyout)" tab.

## [1.19.0] - 2026-12-28

### Added
- New "Flyout's inner abilities" column under "Keybind and clicks" on the General page. It sets what a key or a click does on an ability inside an open flyout: "Casts it", as before, or "Puts it on the button", which shows it on the flyout's button and casts nothing. "Modifier" applies to its clicks too, and each flyout can have its own on its "Settings (this flyout)" tab.
- New "Copy from another spec or character" section on the Your Flyouts page. Pick another spec or character in "Copy bars from" and press Copy, and its flyouts go on the same buttons of the bars you are on. A button that holds something else is left as it is.
- New FAQ page in the settings, with answers to common questions and a search box. /ff faq opens it.
- The first-install window has a new "Automatic flyouts" section that lists every automatic flyout, ready to drag onto a bar.
- A code from "Export and import" can now hold one character's bars alone. Tick that character alone in "Include" and pick its bars in the list that appears under it.

### Changed
- "Keybind and clicks" on the General page is now a table with two columns, "Flyout button" and "Flyout's inner abilities". Each choice in its lists has a tooltip that says what it does.
- "Chooses the ability shown" is no longer a choice for "Keybind action" and the click actions. "Puts it on the button" in the new column replaces it. If you had it set, that keybind or click now opens the flyout, and "Puts it on the button" is set for you in the new column.

## [1.18.0] - 2026-12-27

### Added
- New "Chooses the ability shown" choice for "Keybind action" and the click actions. On a flyout that shows the last used ability on its button, it opens the flyout so you can choose the ability the button shows, and the icon you pick is not cast.
- New "Casts a random icon" choice for "Keybind action" and the click actions. It casts one of the flyout's icons at random without opening the flyout, and never the same icon twice in a row.
- New "Nested flyouts" setting on the General page. With it on, an icon in a flyout can hold a flyout of its own, which opens sideways from it. Out of combat, drag an ability onto the + beside an icon of an open flyout to make one. This works with the "Standard" flyout style.

### Changed
- A flyout icon you lack the mana, rage or energy for now takes the same color as your action bar buttons when another addon colors them. Before, it was always the game's own blue.

## [1.17.0] - 2026-12-25

### Added
- You can now make a new flyout in combat. Drag a spell, item or macro onto the + of a bar button, as you do out of combat. This works with the "Standard" flyout style, for up to two new flyouts per fight in each direction your flyouts open.
- In combat, dragging an ability onto a flyout's + or over an open flyout now shows where the ability will go, as out of combat. The icons move apart where it will go in, and an icon it will replace lights up.

### Fixed
- In combat, an icon dragged out of a flyout now goes where you let go of it. Before, letting go did nothing and you had to click again to place it.
- In combat, a flyout you have open now stays in front of your action bars while you drag an ability to it. Before, the bars covered it.
- In combat, clicking an icon in a flyout with an ability on your cursor no longer casts that icon and drops the ability. If it came out of that flyout, the click puts it back in. Otherwise it stays on your cursor and a red line tells you to drag it in.
- Moving a flyout's button to another slot in combat now takes the flyout along when another flyout starts with the same ability. Before, it could stay behind until combat ended.

## [1.16.1] - 2026-12-24

### Fixed
- Fixed a "FontString:SetPoint()" error on a flyout button that shows the last used ability, seen on action bars from other addons.

## [1.16.0] - 2026-12-24

### Added
- New "Flyout direction" setting on the General page. It sets the default direction your flyouts open in, for all action bars or bar by bar. You can still change a single flyout by hovering over it while it is open and dragging the icon that appears at its end.
- You can now lock a single flyout, so nothing dragged onto it changes it. Right-click its button and set "Lock" on the "Settings (this flyout)" tab. You can still lock them all at once with "Lock flyouts" on the General page or /ff lock.

## [1.15.0] - 2026-12-24

### Added
- New "Quest Items" automatic flyout. It holds the quest items in your bags that you can use. Drag it onto a bar from the Automatic Flyouts page.

### Fixed
- Flyouts no longer disappear when another addon covers the game's action bars with its own and leaves the game's bars invisible underneath. Ones that already disappeared this way come back to their buttons.
- After you take a flyout off your bars, dragging its spell from the spellbook back to the same button no longer brings the flyout back.

## [1.14.1] - 2026-12-23

### Fixed
- Flyouts on another addon's action bars no longer disappear when you log in and that addon's buttons take a few seconds to load. Ones that already disappeared this way come back to their buttons.

## [1.14.0] - 2026-12-23

### Added
- New "Keep a flyout open when another opens" setting on the General page, so several flyouts can be open at once. It is off by default, and a flyout can have its own choice in its window. While it is on, the keys and controller buttons for icons inside flyouts are off, and you pick the icons with the mouse. The keys you set are kept and work again when you turn it off.

### Fixed
- In gamepad mode, using one of the addon's drop downs no longer leads to "Fallen's Flyouts has been blocked from an action only available to the Blizzard UI" and controller bars that stop working until a reload.
- On a controller's action bars, flyouts now appear on their buttons as soon as you change the bar's page, instead of a moment later.

## [1.13.0] - 2026-12-21

### Added
- New "Number icons left to right" setting on the Keybindings page. A flyout that opens to the left then reads 1, 2, 3 from its left end. It is off by default, and each flyout can have its own choice in its window.

### Changed
- On action bars with round or rounded buttons, the icons inside a flyout now have the same shape as the button it opens from.

### Fixed
- Flyouts no longer go missing after you switch talent specs or loadouts. When you switch back, each one is on the button it had in that spec.
- Removing a flyout in one talent spec or loadout no longer removes it from the others.
- Setting a "Default flyout binds" key, such as Q or E, no longer takes that key off your action bars. It picks an icon only while a flyout is open. A bar key that was already lost has to be set again once.
- An icon you choose for a flyout now has the same shape as the rest of your action bar's buttons, instead of staying square.

## [1.12.0] - 2026-12-20

### Added
- New "Lock flyouts" setting on the General page, or type /ff lock and /ff unlock. While locked, nothing dragged onto a flyout is added to it or swapped in, in combat too, and no + appears. A flyout's own icons can still be moved and dragged off.

### Fixed
- Pressing a flyout's icon for an aspect, form, stealth or any other spell that is already on now turns it off, as it does on an action bar.
- While one of those spells is on, its icon in the flyout now changes the way the action bar's does, and so does the icon of a macro that casts it.
- With "Show the last used ability on its button" on, turning one of those spells off now shows the turn-off icon on the button. Turning it on shows the spell's own icon.
- Opening Edit Mode after right-clicking a flyout no longer causes party frame errors.

## [1.11.0] - 2026-12-18

### Added
- Fallen's Flyouts now runs on Classic Era (Season of Discovery and Hardcore too), TBC Anniversary, and MoP Classic.
- A new "Reset All Settings" button at the top of the settings puts every setting back to its default. Your flyouts stay, with their own settings and keybinds.
- A flyout's "Settings (this flyout)" tab has a "Reset Settings" button for that flyout alone, and a search box.

### Changed
- A flyout's keybind and each click on its button now offer the same five choices. A click can cast its icons in sequence while the keybind opens the flyout, and the keybind can open the editor or do nothing.
- "Casts its icons in turn" is now named "Casts its icons in sequence".
- Settings search now looks for what you type as a whole. It also finds a setting by one of its choices and shows which one, like "Keybind action -> Casts its icons in sequence".

### Fixed
- Spamming a keybind set to "Casts its icons in sequence" could start a spell with a cast time a second time before moving on. It now moves to the next icon as soon as the cast begins.
- The red out-of-range tint on a flyout now checks whoever the cast will land on. That is you with the Self Cast key held, your focus with the Focus Cast key held, or your mouseover with Mouseover Cast on.
- Conjured items that do not stack, such as Mana Gems and Healthstones, now show their count on a flyout's icons and on its button, as they do on an action bar.

## [1.10.1] - 2026-12-17

### Fixed
- On a controller, B picks the icon on the right of a flyout that uses the face buttons again. In 1.10.0 that icon was on the D-pad's right. Cast from the flyout or press its button again to close it.

## [1.10.0] - 2026-12-17

### Added
- New radial flyouts. A flyout can now open as a ring of icons around its button, at your mouse, or at the center of the screen. Pick one under "Flyout style" in the settings.
- Hold a radial flyout's key, point the mouse toward an icon, and let go to cast it. A click on its button opens it too.
- Radial flyouts have their own looks. "Ring style" changes the background, "Ring radius" moves the icons in or out, and "Center icon" resizes or hides the one in the middle.
- A flyout's keybind can do something different with Shift, Ctrl, or Alt held. Pick the key under "Modifier". The flyout then uses that key combination instead of whatever it was bound to.
- The arrow on a flyout's button can now be hidden, or shown only on mouseover. Look for "Flyout indicator".
- Every settings page has a search box at the top right.

### Changed
- Each mouse button now has its own Shift, Ctrl, and Alt actions. Before, one action covered all three buttons.
- Casting a flyout's icons in turn is now a choice under "Keybind action", and you can set it for every flyout at once.
- With "Hide items I have none of" on, those items now show grayed out while you edit a flyout or drag something.
- Tooltip hints can now be turned off for a single flyout.
- On a controller, B now closes a flyout instead of picking an icon on some of them.

### Fixed
- A click set to "Casts the ability shown" now runs macros too. It did nothing when the ability shown was a macro.
- A flyout's button showing the last item you used now shows how many you have. The number could be missing.
- The settings pages no longer start expanded in the Options list after every reload.

## [1.9.3] - 2026-12-16

### Fixed
- Flyouts on ConsolePort and Bartender4 buttons that change while a trigger or modifier is held are ready the moment it's held, instead of a second later.
- With L2 held and a flyout open, its icons' D-pad and face buttons can no longer close it instead of casting.
- Flyouts made on the game's action bars before Bartender4 was turned on can no longer stay hidden from its button for the same slot.
- Hidden drop-down menus in the settings can no longer leave their arrows behind.

## [1.9.2] - 2026-12-15

### Added
- A "Backups" page, also opened with "/ff backups", brings back flyouts deleted in the last 30 days, and your flyouts as they were on recent days.
- "Open a flyout on mouseover" has a new "Only while holding" option for Alt, Ctrl, or Shift.
- "Keep a flyout open after casting from it" can let a right-click or a left-click close the flyout.

### Fixed
- Flyouts on the gamepad bar's top row can no longer open behind its trigger buttons.

## [1.9.1] - 2026-12-14

### Changed
- A flyout whose ability is taken off the bars waits on its button again, as it did before 1.9.0.

### Fixed
- Flyouts can no longer disappear after logging in.

## [1.9.0] - 2026-12-14

### Added
- With a controller, a flyout's window now has the game's hint bar under it, the D-pad moves around it, and A, X, Y, and B do what the hint bar says.
- With a controller, RB in "Edit Flyout" opens a flyout's window right away, over Edit Action Bar.
- A flyout's "Settings (this flyout)" tab has a row each for "Ctrl-click action", "Alt-click action", and "Shift-click action".

### Changed
- With a controller, new flyouts pick with the D-pad wherever their button is, unless "New flyouts pick with" says otherwise. Flyouts you have keep how they pick.
- The selected icon in "Edit Flyout" is easier to see.
- Edit Action Bar shows a flyout's button with the same icon as the action bar.
- A flyout whose ability is taken off the bars is now removed, instead of waiting on its button for the ability to come back.

### Fixed
- A flyout unbound in Edit Action Bar can no longer come back when its ability is bound to the same button again.

## [1.8.3] - 2026-12-13

### Fixed
- A flyout with "Its key casts its icons in turn" can no longer raise an error when its target's buffs change near a fight.

## [1.8.2] - 2026-12-12

### Changed
- "/ff status" opens the status report in a window of its own, ready to copy, and "/ff feedback" opens the Feedback page.

### Fixed
- Conjured Crystal Water is in the Drink flyout, not the Food one.
- A bar button can no longer stop showing its cooldown after the flyout on it is removed.

## [1.8.1] - 2026-12-12

### Added
- An open flyout's icons have the green border of equipped items, as the action bars do.

### Fixed
- With "Show the last used ability on its button" on, a flyout's button showing an equipped item can no longer be missing the green border.
- Items you can equip are no longer grayed out in a flyout as if they could not be used.

## [1.8.0] - 2026-12-12

### Added
- A new setting, "Keep a flyout open after casting from it", leaves a flyout open after a cast, so you can cast several in a row.
- A new setting, "Automatically keybind flyouts", can be turned off so an open flyout's icons take no keys.

### Changed
- "Automatic Flyouts" has its own page in the settings again.
- "Flyout keybindings" is now on its own page, "Keybindings".

### Fixed
- Renaming the macro of an automatic flyout can no longer stop it from working.

## [1.7.0] - 2026-12-11

### Added
- A new setting, "Keybind action", lets a flyout's keybind cast the ability its button shows instead of opening the flyout.
- A new setting, "Scroll on its button to change the ability shown", changes the ability a flyout's button shows with the mouse wheel, without opening the flyout.
- A new setting, "Modifier-click actions", sets what a click on a flyout's button does with Ctrl, Alt, or Shift held.
- Each keybind and click setting now has a button beside it that resets it to the default.

### Changed
- The click settings are now "Left-click action", "Right-click action", and "Middle-click action", each with a list of what that click does. Clicks set in 1.6.0 carry over.
- The "Advanced settings" tab of a flyout's window is now "Settings (this flyout)".
- The General page now says where to change settings for a single flyout.
- The first-install window's "Optional setup" now opens with the keybind and click settings.
- Headings on the settings pages now have a line under them.
- Flyouts now use less CPU, most of all in combat.

### Fixed
- The "Flyout size" and "Background opacity" sliders no longer stutter while dragged.

## [1.6.0] - 2026-12-10

### Added
- A new setting, "Help a friend, harm an enemy", in a flyout's "Advanced settings" tab. A flyout of one helpful and one harmful spell casts the right one from its key, with no macro to write.
- New settings under "Clicks on a flyout's button" choose which click opens a flyout, which casts, and which opens its window.
- A new setting, "When all are up, renew the one ending first", for a flyout whose key casts its icons in turn.
- Profiles now have their own page in the settings.

### Changed
- The key on a flyout's bar button now turns red by the range of the ability it shows.
- A flyout's bar button now lights up while the ability it shows is being cast.
- A flyout whose key casts now looks pressed when you press its key.
- "Flyout keys" is now "Flyout keybindings", and "Default flyout binds" is set apart from your flyouts.
- Each "Default" in a flyout's "Advanced settings" tab now says where to change it.

### Fixed
- A macro that uses a trinket or other item now shows its cooldown in a flyout.
- A spell you have not learned now shows gray in a flyout.
- Icon keys in a flyout's "Advanced settings" tab no longer overlap.

## [1.5.0] - 2026-12-10

### Added
- "Your Flyouts", a new page of the settings, lists every flyout you have made, under General, your class, or your character. Drag one from there onto any character's bars, or hover it for the x that deletes it.
- Export and Import on "Your Flyouts" turn the flyouts you pick into a code, to take to another computer or give to someone.
- A new setting, "Open a flyout on mouseover". A flyout opened this way closes when the mouse leaves, and a click on its button keeps it open.
- A new setting, "Show keys on flyout icons", hides the keys on flyout icons.
- A new setting, "Right-click window opacity".
- A flyout's "Advanced settings" tab now has its own choice for every setting, each starting on "Default".
- A new setting, "Its key casts its icons in turn", in a flyout's "Advanced settings" tab, skips buffs you already have.

### Changed
- Profiles now hold only the settings, under "Profile" on the General page. Flyouts are no longer in profiles: every one is on "Your Flyouts", and each character keeps its own on its bars.
- A flyout no longer moves to another button that holds the same ability.
- The key, count, and cooldown timer on flyout icons now match the bar button's, scaled to the icon.
- The right-click window is now nearly opaque.
- The turn grip shows the game's four arrows on Forever too.

### Fixed
- Festering Strike (Retail), and any other spell that turns into another, now casts from a flyout.
- A mount in a flyout now summons.
- Items in a flyout no longer show gray with no count when opened soon after logging in.
- The right-click window now opens and closes without a hitch.
- Pressing a flyout's turn grip no longer shuts it when "Click elsewhere to shut a flyout" is on.

## [1.4.0] - 2026-12-08

### Added
- A new setting, "Press another ability's key to shut a flyout", shuts an open flyout when you press the key of another action bar button.
- The first-install window's "Optional setup" now offers the settings that close a flyout.

### Changed
- The settings that close a flyout now stand together under "Closing a flyout".
- "Close a flyout left open" is now a checkbox, with its slider beside it.
- A spell dropped on an icon in a flyout now takes its place at once.
- A flyout now opens a gap for a spell you are carrying only where you hold it between two icons.

### Fixed
- Hovering a gear set in a flyout no longer raises an error.

## [1.3.0] - 2026-12-08

### Added
- A new setting, "Click elsewhere to shut a flyout", shuts an open flyout on a click anywhere else.
- A new slider, "Close a flyout left open", closes an open flyout by itself after 1 to 5 seconds.

### Fixed
- Automatic flyouts now work on every character, also when their macro is dragged from the macro window.
- Automatic flyouts no longer come up short or empty after a login until the bags change.
- A flyout's bar button with "Show the last used ability on its button" no longer flashes a blue star.

## [1.2.1] - 2026-12-06

### Fixed
- Transmog outfits can now go in flyouts, like mounts and gear sets.

## [1.2.0] - 2026-12-06

### Added
- A flyout's "Advanced settings" tab now sets the direction it opens and its icon keys, and, while a controller is in use, which buttons pick its icons.

### Changed
- "Show the last one used on its button" is now named "Show the last used ability on its button". Its "Default for all flyouts" row has left the "Advanced settings" tab.

### Fixed
- Hovering enemies no longer drops frames when a flyout's bar button is hidden or gone and a mouseover macro is on the bars.

## [1.1.12] - 2026-12-04

### Changed
- The right-click window of a flyout's bar button now has "Last used ability" as the first choice in its row of icons, in place of the "This flyout" drop down on the "Advanced settings" tab.
- An ability or icon picked in that window now stays on the button, also with "Show the last one used on its button" on.
- "Reset to default icon" now also puts the flyout back on the "Default for all flyouts".

### Fixed
- A spell dropped on a flyout's bar button takes that spot, and the flyout comes onto the cursor with its own spell to set down elsewhere, as on any bar button.
- A flyout moved to another slot no longer jumps to a second button that holds the same spell.
- A flyout picked up from its bar button now shows the same icon on the cursor as it did on the bar.
- "Cancel" in Quick Keybind Mode now also undoes the flyout keys set in it.
- Mouse buttons 3 and up and the mouse wheel can now be a flyout icon's key, set under "Flyout keys" in the settings or in Quick Keybind Mode.
- In Quick Keybind Mode, a mouse button can now be set as the key of a flyout's own bar button.
- A long key name on a flyout icon is now cut at the icon's edge, as on the game's own bar buttons.

## [1.1.11] - 2026-12-02

### Added
- A flyout's "Advanced settings" tab has "Make flyout icon the last used ability", for "This flyout" and as the "Default for all flyouts".

## [1.1.10] - 2026-11-30

### Added
- The right-click window of a flyout's bar button has an "Advanced settings" tab, where the button's tooltip can be the ability's, the flyout's name only, or text of your own.

### Changed
- "Hide items I have none of" is now off unless you tick it, so in a flyout you made by hand an item you have none of stays, grayed. Automatic flyouts are unchanged and still show only what is in your bags.

### Fixed
- A flyout removed by dragging its button off the bars no longer comes back when that spell is put on a bar again.
- A spell dropped on a flyout's own bar button now just swaps the button's spell, as on any bar button, and the flyout stays where it is.
- Dragging everything else off a flyout always ends it now, also when it still held an item you have none of.
- Adding to a button whose old flyout had nothing left to show now keeps the button's own item in the flyout.
- A "forbidden object" error that could come up at random no longer does.

## [1.1.9] - 2026-11-26

### Added
- "Show the last one used on its button" in `/ff` makes a flyout's bar button show the icon you picked from it last.

## [1.1.8] - 2026-11-24

### Added
- Mages have "Portals" and "Teleports" preset flyouts, each holding the ones you know.

### Fixed
- The + on a bar button no longer shows through windows over the bars.

## [1.1.7] - 2026-11-24

### Added
- Gear sets go in flyouts, like mounts and pets.
- Adding to a flyout shows where it goes. Bring a spell or item to a button's + or onto an open flyout, then let go between two icons to insert it or on an icon to replace it.
- A "Default flyout binds" bar in `/ff` sets the keys every flyout picks with, above each flyout's own keys.
- A Feedback page in the settings has "Report a Bug", "Suggest an Idea", and "What's New". Reports come with your setup filled in, and `/ff status` opens the page.
- "Match Base Icon Size", "Show the flyout background", and "Background opacity" settings.
- A hint at the foot of a flyout button's tooltip says how to change what it shows. You can turn hints off in `/ff`.
- With a controller, RB in "Edit Flyout" changes a flyout button's icon and name, and LB shows or hides the background.

### Changed
- Inside a flyout, let go of an icon on another to swap the two, or between two icons to insert it.
- A right-click on a flyout icon casts it, so `[button:2]` macros work. Drag an icon off to take it off.
- With a controller, a new flyout picks with the other cross from its button's, so one on the D-pad picks with the face buttons. The "New flyouts pick with" setting on the Controller page changes this, and flyouts you have keep how they pick.
- Settings only a controller needs have their own Controller page.

## [1.1.6] - 2026-11-23

### Added
- Mounts and battle pets go in a flyout. Drag one from the Mounts or Pet Journal tab of the Collections window, or off a bar, onto a bar button's plus, as you would a spell: its icon in the flyout summons it, shows its tooltip, and grays out where it cannot be used, as on a bar. A mount or a pet on a bar button can be the first of a flyout too. In combat they are refused with a word in red; add them out of combat.

### Fixed
- Toys work in flyouts as on a bar. A toy added to a flyout (a hearthstone toy, say) vanished from it at once, and dropped again it was refused with "That is in the flyout already.": "Hide items I have none of" took it for an item you had none of, since toys are kept in the Toy Box, never in the bags. A toy of your own now shows in its flyout, in color where it can be used, with the toy's own tooltip, and a click uses it as from the Toy Box. Until now it showed the tooltip of the item that teaches the toy ("Use: Adds this toy to your Toy Box."). Dragged out of a flyout, a toy is picked up as from the Toy Box.

## [1.1.5] - 2026-11-23

### Added
- A setting, off unless turned on, under Arrange a flyout in the settings (`/ff`): Press a flyout's key again for the last one used. With a flyout open, pressing its key again casts the icon you picked from it last and shuts it, in combat too. A key that is also one of the flyout's own picks stays that pick.

### Fixed
- A flyout on Action Bar 1 follows the bar at once when a druid's form, a stance or stealth turns the bar to another page, in combat too. Each page is a bar of its own: a flyout made out of form is on its button only out of form, even where the form's page holds the same ability in that place, and one made in Bear Form only in Bear Form. Until now a flyout caught up only about a second after each shift, and in combat not until the fight was over: in between, a click on its button cast the button's ability, or opened the other page's flyout.
- In combat the plus for adding to a flyout stands where it does out of combat, past the tip of the flyout's arrow, and a drop there adds to the flyout. It stood on the arrow itself, pulled down onto the button's edge.
- Dragging an ability off a bar in combat could be refused, with an error naming Fallen's Flyouts ("tried to call the protected function 'PickupAction()'"), once the flyout icon window (a right-click on a flyout's bar button) had been open in that session. The icon window no longer touches what the game's bar buttons check at the start of a drag. While it is open, an ability dragged off a bar is picked up as by any drag.

## [1.1.4] - 2026-11-23

### Added
- Automatic flyouts of your own. On the Automatic Flyouts page of the settings, tick the kinds one flyout should hold (Food and Drink together, say) and press Create: it joins a row of yours on that page, is dragged onto a bar like the ready-made ones, and keeps itself filled the same way, each kind's best first. Besides the seven ready-made kinds the list has the game's other kinds of consumable. Right-click one of yours on that page to give it an icon and a name of its own, as you would a flyout on a bar: its macro takes them too. The x on its corner deletes it.
- A flyout can be given a name, as a macro can. Right-click the flyout's bar button: the icon window has a name box, sixteen letters as for a macro, and the name is written on the button where a macro's name stands. The window's search has a box of its own now, beside Choose an Icon.
- An ability dropped on an icon of a flyout takes that icon's place, as on a bar slot: the icon casts it from then on, on its spot and with its key, and the one it held comes onto the cursor. In combat too. A click sets it down the same way out of combat. Until now a drop on an icon did nothing.
- Flyout keys, in the settings (`/ff`): every flyout has a bar there, with its picture and name, that opens as a section of the game's Keybindings options does, to a row for each of its icons with the key that picks it. Click a key and press another to give that icon a key of its own in that flyout; right-click gives it its spot's key back.

### Changed
- The Fallen's Flyouts section of the game's Keybindings options is now only the twelve rows for the spots of every flyout. The heading and six rows it had for each of eight flyouts, used or not, are gone: they made eight look like a limit, which it is not. A key for one icon of one flyout is set in the addon's settings, under Flyout keys, or as before by hovering the icon in Quick Keybind Mode, and the section says so. A key already set on one of the old rows goes on working: it is that icon's own key now.
- The window someone sees after a first install says that a right-click on a flyout's bar button gives the flyout an icon and a name of its own.

### Fixed
- A flyout's bar button dragged to another bar slot in combat takes its flyout along at once: its arrow, its keys and a click on the button all open it there. Until now the flyout stayed on the old button until combat ended. A flyout whose button was dropped on, its ability left on the cursor, follows that ability to the button it is set down on.
- An icon dragged out of its flyout in combat leaves it at once: the icons after it move up a spot, and a flyout left with only its button's own ability is no flyout any more, as out of combat. Let go over another icon of the same flyout, it takes that icon's spot. An icon with a key of its own keeps that key wherever it goes; the others take the keys of the spots they stand on. Until now nothing in a flyout could be changed until combat ended. Out of combat it lifts and slides as before. A flyout that fills itself, and one whose icons stand around its button, keep their icons in combat.
- A flyout's icon shows when its ability is out of range of the target, as a bar button does: its key turns red, and an icon with no key shows the game's range dot. Where the bars are set up to tint a whole button out of range, the flyout's icons take that same tint. Until now a flyout showed no range at all.
- An ability can be added to a flyout in combat: drag it onto the plus, which stands on the flyout's arrow in combat. It takes the next spot, with its key, at once. Until now nothing could be added until combat ended. A flyout that fills itself, and one whose icons stand around its button, take none in combat, and a new flyout is still made out of combat.
- The plus for adding to a flyout stands on the side that flyout opens from. For a flyout turned to open another way it stood on the bar's usual side.

## [1.1.3] - 2026-11-22

### Added
- A first login with the addon shows a small window, once: one line on how a flyout is made, and the preset flyouts that keep themselves filled from your bags (Food, Drink, Potions and the rest) in a row, each ready to be dragged onto a bar from there. It is one of the game's own windows in look and can be dragged about. Okay or its x closes it for good. Anyone who already has a flyout never sees it.

### Fixed
- Holding a flyout's key to keep it open did not work when that key was also one of the flyout's own pick keys (a flyout on the 1 button, say): it shut after the first pick. Such a key can now be held like any other. While it is down it keeps the flyout open, and once let go it is its icon's key again.
- The key text of a bar button lying under an open flyout showed through the flyout's icon. A flyout is now drawn over the bar buttons' texts as well as the buttons.
- An error in another addon that listens to this one could stop flyouts being laid out and followed: a flyout then stayed on a button whose ability had been dragged off. Such an error is now reported and stops nothing.
- A flyout's icons did not say how many of an item there are. Each icon now shows it in its corner, as a bar button does: the number in the bags for anything used up or stacked, and a spell's charges or uses.
- The settings page was taller than the game's Options window, so its last check boxes hung out under it. The page now scrolls inside the window, with the game's own scroll bar, and a controller's cursor scrolls it too.

### Changed
- An open flyout's keys are always the flyout's. With Fallen's Modifier Keys, a key set as a modifier there used to be skipped, so icons began at 2: they begin at 1 again, and the modifier key is left alone only while it is being held down. This needs the Fallen's Modifier Keys release that comes out alongside this one.
- A flyout now holds up to twelve, up from six, picked with the bar's own twelve keys: 1 to 9, 0, - and =. The game's Keybindings options have a row for each of the twelve spots of every flyout. In gamepad mode a ninth to twelfth icon stand on a third ring around the button; no pad button picks that ring, so there they are picked by key or by a click.
- The settings page says, over Arrange a flyout, that none of it is needed with a mouse: a flyout is made by dragging a spell, item or macro onto a bar button, where the + appears. That section is for a controller.

### Removed
- Set Keys is gone from the settings page. A key for an icon inside a flyout is set the game's own ways: in its Keybindings options, or by hovering the icon in Quick Keybind Mode and pressing the key.

## [1.1.2] - 2026-11-21

### Fixed
- The game's mouseover casting was ignored by a flyout's icons: a heal picked from a flyout went to the target, not to the friend under the mouse as it does from a bar button. A flyout's icons now obey it as the bar's own buttons do, with its key where one is set, and the focus cast key as well.

## [1.1.1] - 2026-11-21

### Added
- In gamepad mode a flyout opens around its button, each icon on the side its pad button is: the first above the button on D-pad up, then right, down and left. A fifth and sixth stand a step further out and take the face buttons of their sides. A check box under Arrange a flyout in the settings (`/ff`) turns this off, and a flyout given a shape of its own keeps it.
- The face buttons can pick before the D-pad: a check box under Arrange a flyout sets it for every flyout, and in gamepad mode, right after Add to Flyout, the same button swaps it for the flyout just made (the hint bar names it: Use Face Buttons, Use D-Pad).
- A button whose flyout opens around it is marked by four small dots at its corner, laid out like the pad's buttons, in place of the arrow: an arrow there looked like a D-pad direction to press.
- A flyout that opens around its button has a round background with a rim behind it, so an open flyout is seen at a glance. A check box under Arrange a flyout turns it off; in gamepad mode the hint bar does too (Hide Background, Show Background).
- In gamepad mode, binding an ability onto a taken button shows the flyout in place, around that button: its icons and the pad button that picks each. It changes at once when the face buttons, the D-pad or the background are swapped there.
- Edit Flyout, in gamepad mode: in Edit Action Bar, pick up a button that has a flyout and the hint bar offers Edit Flyout. The ability goes back on its button and the flyout editor is up at once, there in Edit Action Bar, around that button. In it the D-pad puts the selected icon on that side of the button, whether an icon is there or not (one that is there changes places with it), and the same side again puts it on the outer ring. Each icon stays where it is put. The hint bar names the rest: select the next icon, take it off, pick with the face buttons or the D-pad, show or hide the background, done.
- In gamepad mode, the buttons shown in Bind to Action Bar and Edit Action Bar wear the flyout mark too, so the buttons that have flyouts can be told there.
- The icon window (right-click a flyout's button) has a row of the flyout's own icons over the game's list. Pick one and it goes onto the bar button itself, so its icon, tooltip and cooldown are there to see without opening the flyout. What was on the button stays in the flyout.
- Reset to default icon, in the same window: the button gets back the ability it had, and any icon picked for it is taken off.
- A flyout lying along a side of its button can be centered on the button. Drag its grip to the middle of that side of the button and it snaps there; the Turn button under Arrange a flyout in the settings steps through the centered shapes too.

### Changed
- A flyout now goes with its button when the button is thrown away. Drag the button off the bar and let go, or unbind it in gamepad mode, and its flyout is removed: it no longer comes back when the same spell is put on a bar again. Moving the button to another spot keeps its flyout, as before.
- Turning a flyout by its grip is steadier: a shape takes over only when the mouse is clearly nearer to it and has stayed there a moment, so the flyout no longer jumps through every shape passed on the way.
- Macros that cast ranks of one spell are kept in rank order in a flyout, Rank 1 first, as the spells themselves are.

### Fixed
- Macros that share a name were taken for one and the same macro. This is common: many players name their macros with a single space to keep the name off the button. A second such macro dropped on the first was refused with "That is in the flyout already.", and a flyout could show or run the wrong one. Macros are now told apart by their text as well as their name.
- A macro's icon in a flyout now shows the tooltip its bar button would: the spell or the item the macro stands for. It used to show only the macro's name.
- A macro with a blank name is listed in the game's Keybindings options by what it casts.
- An error from the spellbook while the addon looked for bar buttons ("attempt to index a nil value" in the game's spellbook code).
- Flyouts showed through windows that were over the action bars. A flyout is now in the same layer as its bar, so such a window covers it too.
- The arrow on a flyout's button could stay dimmed after a click.
- In gamepad mode the mark on a flyout's button was sized late when its group grew or shrank. It keeps the button's size at every moment now.
- A flyout lying along a side of its button had no edge at its near end. It is closed at both ends now.
- A spell dragged out of a flyout had to be clicked onto a bar spot. Letting go over the spot now places it, as with a spell dragged from anywhere else.

## [1.1.0] - 2026-11-21

### Added
- Automatic flyouts, on a page of their own in the settings (`/ff`): Food, Drink, Potions, Elixirs, Flasks, Scrolls and Bandages. Drag one onto an action bar and it fills itself with what is in your bags, the best first, and keeps up as your bags change: the last of something used up, it is gone; more of it or something new in your bags, it is back. Each sits on your bar as a macro with an icon of its own. Nothing on a bar changes in a fight, so a flyout catches up when the fight ends. `/ff food`, `/ff drink` and so on put one on your cursor from chat.
- A flyout can be turned: out of combat, with the mouse on an open flyout, a grip appears at its far end. Drag the grip to where the flyout should end and it snaps there as you go: straight out from any side of its button, or lying along a side as a row or a column. Let go and it stays; drag it back and it opens the bar's own way again. With no mouse, the Turn button under Arrange a flyout in the settings steps through the same shapes.
- Ranks of one spell in the same flyout are kept in rank order, Rank 1 first, whichever of them the button holds. Other icons stay where you put them. A check box under Arrange a flyout in the settings (`/ff`) turns this off.

### Changed
- Flyouts you make by hand now leave out the items you have none of, and take them back, each in its old place, when you have some again. Untick Hide items I have none of under Arrange a flyout in the settings to keep them in place, grayed, as before.
- The Fallen's Flyouts section of the game's Keybindings options is laid out by flyout: each flyout on your bars, up to eight of them, has a heading, with a row for each of its spots. A key set on a row picks that spot while its flyout is open. Under them are rows for the spots of every flyout alike. A flyout on a bar of gamepad mode says so in its heading, and a flyout whose ability is on no bar keeps a heading only while a key is set under it.
- The rows there that set an extra key to open a flyout are gone: a flyout opens with its bar button's own key.

### Fixed
- A flyout on an upright bar opened along the bar, not to the side, while the buttons beside its own were empty and hidden.
- A key given to a flyout's bar button in the moment after the addon had bound its own keys was not taken up until keys changed again.
- Shift-dragging an icon out of a flyout cast it first. A mouse click on an icon now casts when the button is let go, as on the game's own flyouts; the keys still cast on the press.
- A spell's tooltip in a flyout now shows its rank.
- On a controller, the button that opened a flyout while a shoulder was held only shut it when pressed again. It now picks the spot it stands for, as a plain key does.

## [1.0.0] - 2026-11-21

### Added
- Your own flyouts on any action bar button: pick up a spell, an item or a macro and drop it on the plus that appears on a button. Up to six on each button, and as many flyouts as you like.
- Open a flyout with the button's key or a click, then press 1 to 6 to cast. It works in combat.
- Hold the button's key to keep the flyout open and press as many as you like; it closes when you let go.
- Controller support: pick with the D-pad and face buttons, shown with your controller's own symbols.
- The game's own flyout look and size, with cooldowns and out-of-mana dimming on every icon. A size setting makes them bigger or smaller.
- Your own key for any icon in a flyout: use Set Keys in the settings or the game's Quick Keybind Mode, hover the icon and press a key. A flyout's keys only count while it is open, so your normal keybinds are never changed.
- A section of its own in the game's Keybindings options: a key for each flyout, and the keys that pick each icon of an open one. Hover a flyout's row there and its bar button lights up.
- A flyout follows its ability when you move it to another button.
- Shift-drag an icon to move it inside its flyout: it lifts, the others slide out of its way, and it lands where you let go. Drag it out of the flyout to take it off.
- In gamepad mode, binding or moving an ability onto a button that already has one still replaces it, and the game's hint bar then names both ways on: Add to Flyout, which keeps the old ability on the button and stacks the new one into its flyout, or Swap Out.
- No mouse drag needed: the settings (`/ff`) have an Arrange section where you pick an icon and then the place it goes, made for a controller's cursor.
- Right-click an icon to take it off a flyout. Right-click the button to pick an icon for the flyout.
- Profiles for a character, a class or everyone, in the settings (`/ff`).
