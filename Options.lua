-- The options window: sections down the left, one long scrolling page on the right.
-- Built the first time it's opened. The look matches WIIIUI_RaidFrames' options.

local WIDTH, HEIGHT = 460, 430
local SIDEBAR, VIEW_TOP, VIEW_BOTTOM = 122, 42, 50
local VIEW_WIDTH = WIDTH - SIDEBAR - 40

local options, scroll, content
-- "at" is how far down the page the next control goes. "updaters" bring the controls up to date.
local at, sections, updaters = 0, {}, {}

local function Refresh()
	if options then options.Refresh() end
end

------------------------------------------------------------------------
-- Applying changes
------------------------------------------------------------------------

-- Changes that only show after a reload, by option.
local pending = {}
-- What a setting was when the window was built, which is what's on screen.
local was = {}

local function NeedsReload(option, needed)
	pending[option] = needed and true or nil
end

-- Laying out the whole UI is slow, so wait until a slider stops moving.
local waiting = CreateFrame("Frame")
waiting:Hide()
waiting:SetScript("OnUpdate", function()
	this.left = this.left - arg1
	if this.left <= 0 then
		this:Hide()
		AlignUI()
	end
end)

local function AlignSoon()
	waiting.left = 0.15
	waiting:Show()
end

------------------------------------------------------------------------
-- Controls
------------------------------------------------------------------------

local function Font(fs, size)
	if not fs:SetFont("Interface\\AddOns\\WIIIUI\\art\\other\\fonts\\blq55.TTF", size, "OUTLINE") then
		fs:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
	end
end

local function Text(parent, text, size, x, y, r, g, b)
	local fs = parent:CreateFontString(nil, "ARTWORK")
	Font(fs, size)
	fs:SetText(text)
	fs:SetTextColor(r or 1, g or 0.82, b or 0.2)
	fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	return fs
end

-- Small grey text. "lines" is how many lines to leave room for.
local function Note(text, lines)
	local fs = Text(content, text, 10, 4, at, 0.7, 0.7, 0.7)
	fs:SetWidth(VIEW_WIDTH - 8)
	fs:SetJustifyH("LEFT")
	at = at - 12 * (lines or 1) - 8
	return fs
end

local function Button(parent, name, text, width, x, y, onClick)
	local b = CreateFrame("Button", "WIIIUI_Option" .. name, parent, "UIPanelButtonTemplate")
	b:SetWidth(width)
	b:SetHeight(20)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	b:SetText(text)
	b:SetScript("OnClick", function()
		PlaySound("igMainMenuOptionCheckBoxOn")
		onClick()
	end)
	return b
end

local function Section(name)
	if at < 0 then at = at - 12 end
	table.insert(sections, { name = name, top = -at })
	Text(content, name, 14, 4, at)
	local line = content:CreateTexture(nil, "ARTWORK")
	line:SetTexture(1, 0.82, 0.2, 0.35)
	line:SetHeight(1)
	line:SetWidth(VIEW_WIDTH - 8)
	line:SetPoint("TOPLEFT", content, "TOPLEFT", 4, at - 18)
	at = at - 26
end

-- An on/off setting saved as "key". apply(on) shows the change.
local function Check(text, key, apply)
	local name = "WIIIUI_Option" .. key
	local b = CreateFrame("CheckButton", name, content, "UICheckButtonTemplate")
	b:SetWidth(24)
	b:SetHeight(24)
	b:SetPoint("TOPLEFT", content, "TOPLEFT", 0, at)
	local label = getglobal(name .. "Text")
	Font(label, 11)
	label:SetText(text)
	label:SetTextColor(1, 1, 1)
	b:SetHitRectInsets(0, -label:GetStringWidth(), 0, 0)
	b:SetScript("OnClick", function()
		PlaySound("igMainMenuOptionCheckBoxOn")
		local on = this:GetChecked() and true or false
		wc3UI_Options[key] = on
		apply(on)
		Refresh()
	end)
	was[key] = wc3UI_Options[key] and true or false
	table.insert(updaters, function() b:SetChecked(wc3UI_Options[key] and 1 or nil) end)
	at = at - 24
end

-- One choice from a list of { key, name }.
local function DropDown(title, id, choices, get, set)
	Text(content, title, 12, 4, at - 8)
	local menu = CreateFrame("Frame", "WIIIUI_Option" .. id, content, "UIDropDownMenuTemplate")
	menu:SetPoint("TOPLEFT", content, "TOPLEFT", 84, at)
	UIDropDownMenu_Initialize(menu, function()
		for i = 1, table.getn(choices) do
			local key = choices[i][1]
			UIDropDownMenu_AddButton({ text = choices[i][2], checked = get() == key and 1 or nil, func = function()
				set(key)
				Refresh()
			end })
		end
	end)
	UIDropDownMenu_SetWidth(150, menu)
	table.insert(updaters, function()
		local now, text = get(), ""
		for i = 1, table.getn(choices) do
			if choices[i][1] == now then text = choices[i][2] end
		end
		UIDropDownMenu_SetText(text, menu)
	end)
	at = at - 32
	return menu
end

-- The UI scale has another name while Scale changes it (see FitUIScale).
local function Saved(key)
	return key == "uiScale" and wc3UI_Options.pickedScale and "pickedScale" or key
end

-- A number: drag the slider or type it in the box. "zero" is what's saved for 0.
local function Number(title, key, low, high, apply, zero)
	zero = zero or 0
	local name = "WIIIUI_Option" .. key
	Text(content, title, 12, 4, at - 4)

	local slider = CreateFrame("Slider", name, content, "OptionsSliderTemplate")
	slider:SetWidth(190)
	slider:SetHeight(17)
	slider:SetPoint("TOPLEFT", content, "TOPLEFT", 4, at - 20)
	slider:SetMinMaxValues(low, high)
	slider:SetValueStep(1)
	getglobal(name .. "Text"):SetText("")
	getglobal(name .. "Low"):SetText(low)
	getglobal(name .. "High"):SetText(high)

	local box = CreateFrame("EditBox", name .. "Box", content, "InputBoxTemplate")
	box:SetWidth(40)
	box:SetHeight(18)
	box:SetAutoFocus(false)
	box:SetMaxLetters(5)
	box:SetPoint("LEFT", slider, "RIGHT", 18, 0)

	local updating
	local function Update()
		local value = math.floor(wc3UI_Options[Saved(key)] - zero + 0.5)
		updating = true
		slider:SetValue(value)
		updating = nil
		box:SetText(value)
	end
	local function Set(value)
		wc3UI_Options[Saved(key)] = value + zero
		Update()
		apply()
	end
	slider:SetScript("OnValueChanged", function()
		if not updating then Set(math.floor(this:GetValue() + 0.5)) end
	end)
	box:SetScript("OnEnterPressed", function()
		local value = tonumber(this:GetText())
		this:ClearFocus()
		if value then
			Set(math.max(low, math.min(high, math.floor(value + 0.5))))
		else
			Update()
		end
	end)
	box:SetScript("OnEscapePressed", function()
		this:ClearFocus()
		Update()
	end)
	table.insert(updaters, Update)
	at = at - 54
end

------------------------------------------------------------------------
-- The page
------------------------------------------------------------------------

local function BuildLook()
	Section("Look")
	local theme = DropDown("Theme", "Theme", {
		{ "human", "Human" }, { "orc", "Orc" }, { "undead", "Undead" }, { "nightelf", "Night Elf" },
		{ "custom1", "Custom 1" }, { "custom2", "Custom 2" }, { "custom3", "Custom 3" }, { "custom4", "Custom 4" },
		{ "custom5", "Custom 5" }, { "custom6", "Custom 6" }, { "custom7", "Custom 7" }, { "custom8", "Custom 8" },
	}, function() return wc3UI_Options.theme end, SetTheme)
	at = at - 2
	local note = Note("", 2)
	table.insert(updaters, function()
		if wc3UI_Options.EnableCustomize or pending.EnableCustomize then
			getglobal(theme:GetName() .. "Button"):Disable()
			note:SetText("To change the theme, turn off customizing (at the bottom) and reload.")
		else
			getglobal(theme:GetName() .. "Button"):Enable()
			note:SetText("The custom themes need your own art in WIIIUI\\art\\custom1 and so on.")
		end
	end)

	local colors = { purple = { 0.5, 0, 0.5, 0.5 }, blue = { 0, 0, 1, 0.5 }, none = { 0, 0, 0, 0 } }
	DropDown("Rested XP", "RestedXP", {
		{ "blue", "Blue" }, { "purple", "Purple" }, { "none", "Hidden" }, { "custom", "Pick a color..." },
	}, function()
		local now = wc3UI_Options.xpRestedXpColor
		for name, c in pairs(colors) do
			if now[1] == c[1] and now[2] == c[2] and now[3] == c[3] and now[4] == c[4] then return name end
		end
		return "custom"
	end, function(key)
		if key == "custom" then CustomColorPicker() else UpdateRestedXPColor(key) end
	end)
end

local function PartsInUse()
	if wc3UI_Options.centerSlim then return "slim" end
	if wc3UI_Options.centerSlimNoInv then return "small" end
	return "all"
end

local function BuildLayout()
	local shown = PartsInUse()
	Section("Layout")
	local fit = DropDown("Auto fit", "AutoFit", {
		{ "center", "Center" }, { "scale", "Scale" }, { "extend", "Extend" },
	}, FitMode, function(key)
		wc3UI_Options.ultraWide = key == "center"
		wc3UI_Options.autoFit = key
		AlignSoon()
	end)
	at = at - 2
	local note = Note("", 2)
	local notes = {
		center = "Keeps everything in the middle of the screen, at its normal size.",
		scale = "Makes everything bigger or smaller to match the width of the screen.",
		extend = "Keeps the normal size, and widens the chat area on wide screens.",
	}
	table.insert(updaters, function()
		if PartsInUse() == "all" then
			getglobal(fit:GetName() .. "Button"):Enable()
			note:SetText(notes[FitMode()])
		else
			getglobal(fit:GetName() .. "Button"):Disable()
			note:SetText("Without the chat area, the UI is always centered.")
		end
	end)
	DropDown("Show", "Parts", {
		{ "all", "Everything" }, { "slim", "No chat area" }, { "small", "No chat area or bags" },
	}, PartsInUse, function(key)
		wc3UI_Options.centerSlim = key == "slim"
		wc3UI_Options.centerSlimNoInv = key == "small"
		-- Parts can be hidden right away, but not brought back.
		if key ~= shown and shown == "all" then
			shown = key
			AlignSoon()
		end
		NeedsReload("layout", key ~= shown)
	end)
	at = at - 4
	Number("UI scale", "uiScale", 240, 270, AlignSoon)
	Number("Chat area height", "moveChatAreaUp", 0, 150, AlignSoon)
	Number("Chat background width", "rightPartWidth", 100, 2000, AlignSoon)
	DropDown("Zone name", "ZoneText", { { 1, "Bottom of the minimap" }, { 2, "Top of the minimap" }, { 3, "Hidden" } },
		function() return wc3UI_Options.ZoneTextPos or 1 end, function(key)
			wc3UI_Options.ZoneTextPos = key
			AlignZoneText()
		end)
	if MishiMinimapButtonBag then
		Check("Fit the button bag next to the minimap", "fitButtonBag", FitButtonBag)
	end
end

local function BuildPortrait()
	Section("Portrait")
	Number("Portrait size", "portraitScale", 0, 35, AlignSoon)
	Number("Move portrait left or right", "PortraitAlignmentX", -100, 100, AlignSoon, 100)
	Number("Move portrait down or up", "PortraitAlignmentY", -100, 100, AlignSoon, 100)
	Number("Flash red below this % health", "hpWarning", 0, 100, LowHPWarning)
	Check("Stop the portrait's animation", "StopAnimation", ModifyPlayerPortrait)
	Check("Show health as %", "HealthPercent", AlignHealthMana)
	Check("Show mana, rage and energy as %", "PowerPercent", AlignHealthMana)
	Check("Default player frame (needs a reload)", "defaultPlayerFrame", function(on)
		wc3UI_Options.resetPlayerFrame = on or nil
		NeedsReload("defaultPlayerFrame", on ~= was.defaultPlayerFrame)
	end)
end

local function BuildBars()
	Section("Bars and buffs")
	DropDown("Stance bar", "StanceBar", {
		{ 1, "Above the minimap" }, { 2, "Above the portrait" }, { 3, "Above the XP bar" },
		{ 4, "Bottom middle" }, { 5, "Hidden" },
	}, function() return wc3UI_Options.shapeshiftAuraPos end, function(key)
		wc3UI_Options.shapeshiftAuraPos = key
		AlignShapeshiftButtons()
	end)
	at = at - 4
	Number("Cast bar height", "castbarAlignmentOption", 0, 900, AlignCastBar)
	Check("Hide the action bar grid", "hideGride", AlignActionBarUIGrid)
	Check("Hide the micro buttons", "hideMicroButtons", AlignMicroButtons)
	Check("Hide the bags", "hideBagsAboveChatFrame", AlignBags)
	Check("Keep buffs at the top right", "buffTopRight", function(on)
		if on then AlignBuffFrame() end
		NeedsReload("buffTopRight", not on)
	end)
	at = at - 2
	Note("Turn it off to move the buffs with MoveAnything.")
	local function Horizontal(key)
		return function(on)
			if on then MultiBarAxis() end
			NeedsReload(key, not on)
		end
	end
	Check("Horizontal right bar (beta)", "MultiBarRightHorizontal", Horizontal("MultiBarRightHorizontal"))
	Check("Horizontal right bar 2 (beta)", "MultiBarLeftHorizontal", Horizontal("MultiBarLeftHorizontal"))
	at = at - 2
	Note("Use MoveAnything to put these where you want them.")
end

local function BuildStats()
	local choices = {
		{ "main", "Main hand" }, { "offhand", "Off hand" }, { "ranged", "Ranged" }, { "ammo", "Ammo" },
		{ "spell", "Spell power" }, { "heal", "Healing" }, { "none", "None" },
	}
	local saved = { [16] = "main", [17] = "offhand", [18] = "ranged", [0] = "ammo", [99] = "spell", [98] = "heal", none = "none" }
	Section("Stat icons")
	for i, title in ipairs({ "Top left", "Top right", "Bottom right" }) do
		local n = i
		DropDown(title, "StatIcon" .. n, choices,
			function() return saved[wc3UI_Options["weaponIconSelected" .. n]] end,
			function(key) ChangeWeaponIcon(key, n) end)
	end
	Check("Server is Vanilla+ (spell power scaling)", "VPlus", function(on)
		NeedsReload("VPlus", on ~= was.VPlus)
	end)
end

local function BuildChat()
	Section("Chat")
	Check("Type above the chat", "chatInputAbove", AlignChatFrames)
	Check("Hide the chat buttons", "HideChatArrows", function(on)
		VisibilityChatArrows()
		NeedsReload("HideChatArrows", not on)
	end)
end

local function BuildCustomize()
	Section("Customize")
	Note("Move, resize or replace each piece of the UI by hand. For making your own theme.", 2)
	Check("Enable customizing", "EnableCustomize", function(on)
		NeedsReload("EnableCustomize", not on)
		if on then
			CreateCustomizedFrames()
			ApplyCustomThemeOptions()
		end
	end)
	at = at - 4
	local edit = Button(content, "EditPieces", "Edit the pieces", 130, 4, at, function()
		options:Hide()
		CreateCustomizedFrames()
		-- The first time for each theme it asks for a reload instead.
		if not WIIIUI_ForceReload:IsShown() then WIIIUI_customizedMainFrame:Show() end
	end)
	table.insert(updaters, function()
		if wc3UI_Options.EnableCustomize then edit:Enable() else edit:Disable() end
	end)
	at = at - 30
end

------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------

-- Marks the section being read in the sidebar.
local function MarkSection(chosen)
	for i = 1, table.getn(sections) do
		local s = sections[i]
		if i == chosen then
			s.mark:Show()
			s.label:SetTextColor(1, 1, 1)
		else
			s.mark:Hide()
			s.label:SetTextColor(1, 0.82, 0.2)
		end
	end
end

local function BuildSidebar()
	local bar = getglobal(scroll:GetName() .. "ScrollBar")
	local jumping
	for i = 1, table.getn(sections) do
		local n, s = i, sections[i]
		local b = CreateFrame("Button", "WIIIUI_OptionSection" .. n, options)
		b:SetWidth(SIDEBAR - 20)
		b:SetHeight(20)
		b:SetPoint("TOPLEFT", options, "TOPLEFT", 12, -VIEW_TOP - (n - 1) * 22)
		s.mark = b:CreateTexture(nil, "BACKGROUND")
		s.mark:SetTexture(1, 0.82, 0.2, 0.25)
		s.mark:SetAllPoints(b)
		s.label = Text(b, s.name, 12, 6, -4)
		b:SetScript("OnClick", function()
			PlaySound("igMainMenuOptionCheckBoxOn")
			-- The last sections can't reach the top, so mark what was clicked.
			jumping = true
			bar:SetValue(s.top)
			jumping = nil
			MarkSection(n)
		end)
	end

	local divider = options:CreateTexture(nil, "ARTWORK")
	divider:SetTexture(1, 0.82, 0.2, 0.35)
	divider:SetWidth(1)
	divider:SetHeight(HEIGHT - VIEW_TOP - VIEW_BOTTOM)
	divider:SetPoint("TOPLEFT", options, "TOPLEFT", SIDEBAR - 4, -VIEW_TOP)

	local old = scroll:GetScript("OnVerticalScroll")
	scroll:SetScript("OnVerticalScroll", function()
		if old then old() end
		if jumping then return end
		local where, chosen = scroll:GetVerticalScroll(), 1
		for i = 1, table.getn(sections) do
			if sections[i].top <= where + 30 then chosen = i end
		end
		if where > 0 and where >= scroll:GetVerticalScrollRange() - 1 then chosen = table.getn(sections) end
		MarkSection(chosen)
	end)
	MarkSection(1)
end

-- The thin border in the theme's style: trim repeated along each edge, and a stud on each
-- corner (vines just cross there). Custom themes start from the orc art.
local TRIM, TRIM_LENGTH, CORNER = 12, 96, 14
local function BuildBorder()
	local pieces, corners = {}, {}
	local function Edge(vertical, point, length)
		for from = 0, length - 1, TRIM_LENGTH do
			local size = math.min(TRIM_LENGTH, length - from)
			local t = options:CreateTexture(nil, "ARTWORK")
			if vertical then
				t:SetTexCoord(0, 1, 0, size / TRIM_LENGTH)
				t:SetWidth(TRIM)
				t:SetHeight(size)
				t:SetPoint("TOP", options, point, 0, -from)
			else
				t:SetTexCoord(0, size / TRIM_LENGTH, 0, 1)
				t:SetWidth(size)
				t:SetHeight(TRIM)
				t:SetPoint("LEFT", options, point, from, 0)
			end
			table.insert(pieces, { t, vertical and "_v" or "_h" })
		end
	end
	Edge(true, "TOPLEFT", HEIGHT)
	Edge(true, "TOPRIGHT", HEIGHT)
	Edge(false, "TOPLEFT", WIDTH)
	Edge(false, "BOTTOMLEFT", WIDTH)
	for _, point in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
		local t = options:CreateTexture(nil, "OVERLAY")
		t:SetWidth(CORNER)
		t:SetHeight(CORNER)
		t:SetPoint("CENTER", options, point, 0, 0)
		table.insert(corners, t)
	end
	table.insert(updaters, function()
		local theme = wc3UI_Options.theme
		if theme ~= "human" and theme ~= "undead" and theme ~= "nightelf" then theme = "orc" end
		local file = "Interface\\AddOns\\WIIIUI\\art\\other\\border\\" .. theme
		for i = 1, table.getn(pieces) do pieces[i][1]:SetTexture(file .. pieces[i][2]) end
		for i = 1, 4 do
			if theme == "nightelf" then
				corners[i]:Hide()
			else
				corners[i]:SetTexture(file .. "_c")
				corners[i]:Show()
			end
		end
	end)
end

local function BuildFooter()
	local y = VIEW_BOTTOM - HEIGHT - 14
	local note = Text(options, "Some changes need a reload.", 11, 18, y - 4, 1, 0.45, 0.35)
	local reload = Button(options, "Reload", "Reload UI", 90, WIDTH - 108, y, ReloadUI)
	table.insert(updaters, function()
		if next(pending) then
			note:Show()
			reload:LockHighlight()
		else
			note:Hide()
			reload:UnlockHighlight()
		end
	end)
end

local function BuildOptions()
	options = CreateFrame("Frame", "WIIIUI_menu", UIParent)
	options:Hide()
	options:SetFrameStrata("DIALOG")
	options:SetWidth(WIDTH)
	options:SetHeight(HEIGHT)
	options:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
	options:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", tile = true, tileSize = 16 })
	options:SetBackdropColor(0, 0, 0, 0.92)
	options:EnableMouse(true)
	options:SetMovable(true)
	options:SetClampedToScreen(true)
	options:RegisterForDrag("LeftButton")
	options:SetScript("OnDragStart", function() this:StartMoving() end)
	options:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
	options:SetScript("OnHide", function() this:StopMovingOrSizing() end)
	table.insert(UISpecialFrames, "WIIIUI_menu")

	local close = CreateFrame("Button", "WIIIUI_menuCloseButton", options, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", options, "TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function() options:Hide() end)
	Text(options, "Warcraft III UI", 16, 18, -14)

	scroll = CreateFrame("ScrollFrame", "WIIIUI_menuScroll", options, "UIPanelScrollFrameTemplate")
	scroll:SetWidth(VIEW_WIDTH)
	scroll:SetHeight(HEIGHT - VIEW_TOP - VIEW_BOTTOM)
	scroll:SetPoint("TOPLEFT", options, "TOPLEFT", SIDEBAR + 4, -VIEW_TOP)
	content = CreateFrame("Frame", "WIIIUI_menuContent", scroll)
	content:SetWidth(VIEW_WIDTH)
	content:SetHeight(1)
	scroll:SetScrollChild(content)

	BuildLook()
	BuildLayout()
	BuildPortrait()
	BuildBars()
	BuildStats()
	BuildChat()
	BuildCustomize()
	content:SetHeight(-at)
	BuildSidebar()
	BuildBorder()
	BuildFooter()

	options.Refresh = function()
		for i = 1, table.getn(updaters) do updaters[i]() end
	end
end

-- Escape closes the customize window too.
table.insert(UISpecialFrames, "WIIIUI_customizedMainFrame")

-- The cogwheel in the corner opens and closes the window.
function WIIIUI_ToggleOptions()
	if WIIIUI_customizedMainFrame:IsShown() then
		WIIIUI_customizedMainFrame:Hide()
		return
	end
	if not options then BuildOptions() end
	if options:IsShown() then
		options:Hide()
	else
		options:Show()
		options.Refresh()
		scroll:UpdateScrollChildRect()
	end
end
