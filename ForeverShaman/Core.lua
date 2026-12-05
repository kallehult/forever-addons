local addonName, ns = ...

ns.addonName = addonName
ns.modules = {}
ns.slash = {}

function ns:IsSecret(value)
	return type(issecretvalue) == "function" and issecretvalue(value) or false
end

function ns:Print(message)
	print("|cff4db8ffForever Shaman|r: " .. tostring(message))
end

function ns:GetDB()
	if type(ForeverShamanDB) ~= "table" then
		ForeverShamanDB = {}
	end
	return ForeverShamanDB
end

function ns:ModuleDB(key)
	local db = self:GetDB()
	if type(db[key]) ~= "table" then
		db[key] = {}
	end
	return db[key]
end

function ns:IsShaman()
	local _, classFile = UnitClass("player")
	return classFile == "SHAMAN"
end

-- En modul är en tabell med name och OnEnable(self).
-- Lägg filen i Modules/ och en rad i ForeverShaman.toc.
function ns:RegisterModule(module)
	self.modules[#self.modules + 1] = module
end

function ns:AddSlash(word, help, func)
	self.slash[#self.slash + 1] = {
		word = string.lower(word),
		help = help,
		func = func,
	}
end

local function HandleSlash(message)
	if not ns:IsShaman() then
		ns:Print("Aktiv bara på en shaman.")
		return
	end

	local text = string.lower(message or "")
	text = string.match(text, "^%s*(.-)%s*$") or ""
	if text == "" or text == "help" then
		ns:Print("Kommandon:")
		for i = 1, #ns.slash do
			local entry = ns.slash[i]
			ns:Print("  /fs " .. entry.word .. " - " .. entry.help)
		end
		return
	end

	local word, rest = string.match(text, "^(%S+)%s*(.*)$")
	for i = 1, #ns.slash do
		local entry = ns.slash[i]
		if entry.word == word then
			entry.func(rest)
			return
		end
	end

	ns:Print("Okänt kommando. Skriv /fs help.")
end

ns.buttons = {}

function ns:IsButtonShown(key)
	return self:ModuleDB(key).shown ~= false
end

function ns:RegisterButton(entry)
	self.buttons[#self.buttons + 1] = entry
	if not self:IsButtonShown(entry.key) then
		entry.frame:Hide()
		if entry.extras then
			for i = 1, #entry.extras do
				entry.extras[i]:Hide()
			end
		end
	end
end

function ns:SetButtonShown(entry, shown)
	self:ModuleDB(entry.key).shown = shown and true or false
	if shown then
		entry.frame:Show()
	else
		entry.frame:Hide()
		if entry.extras then
			for i = 1, #entry.extras do
				entry.extras[i]:Hide()
			end
		end
	end
end

local optionsPanel

local function PlaceMinimap(button)
	local angle = ns:GetDB().minimapAngle or math.rad(40)
	local radius = (Minimap:GetWidth() / 2) + 8
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

function ns:ToggleOptions()
	if not optionsPanel then
		return
	end
	if optionsPanel:IsShown() then
		optionsPanel:Hide()
	else
		optionsPanel:Show()
	end
end

local function BuildOptions()
	local panel = CreateFrame("Frame", "ForeverShamanOptions", UIParent, "BackdropTemplate")
	panel:SetFrameStrata("DIALOG")
	panel:SetClampedToScreen(true)
	panel:SetMovable(true)
	panel:EnableMouse(true)
	panel:RegisterForDrag("LeftButton")
	panel:SetScript("OnDragStart", panel.StartMoving)
	panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
	panel:Hide()
	if panel.SetBackdrop then
		panel:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8x8",
			edgeFile = "Interface\\Buttons\\WHITE8x8",
			edgeSize = 2,
		})
		panel:SetBackdropColor(0.03, 0.05, 0.08, 0.94)
		panel:SetBackdropBorderColor(0.3, 0.72, 1, 1)
	end

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOP", 0, -14)
	title:SetText("Forever Shaman")
	title:SetTextColor(0.3, 0.72, 1)

	local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint:SetPoint("TOP", title, "BOTTOM", 0, -6)
	hint:SetText("Välj vilka knappar som syns.")

	local y = -64
	for i = 1, #ns.buttons do
		local entry = ns.buttons[i]
		local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
		check:SetPoint("TOPLEFT", 18, y)
		check:SetChecked(ns:IsButtonShown(entry.key))
		check:SetScript("OnClick", function(self)
			ns:SetButtonShown(entry, self:GetChecked() and true or false)
		end)
		local label = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		label:SetPoint("LEFT", check, "RIGHT", 2, 0)
		label:SetText(entry.label)
		y = y - 30
	end

	local close = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	close:SetSize(100, 22)
	close:SetPoint("BOTTOM", 0, 14)
	close:SetText("Stäng")
	close:SetScript("OnClick", function()
		panel:Hide()
	end)

	panel:SetSize(300, 78 + (#ns.buttons * 30) + 36)
	panel:SetPoint("CENTER")
	if UISpecialFrames then
		UISpecialFrames[#UISpecialFrames + 1] = "ForeverShamanOptions"
	end
	optionsPanel = panel

	if Minimap then
		local button = CreateFrame("Button", "ForeverShamanMinimapButton", Minimap)
		button:SetSize(31, 31)
		button:SetFrameStrata("MEDIUM")
		button:SetFrameLevel(8)
		button:RegisterForClicks("AnyUp")
		button:RegisterForDrag("RightButton")
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		icon:SetTexture("Interface\\Icons\\Spell_Nature_LightningShield")
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		local ring = button:CreateTexture(nil, "OVERLAY")
		ring:SetPoint("CENTER")
		ring:SetSize(52, 52)
		ring:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		ring:SetBlendMode("ADD")
		ring:SetVertexColor(0.3, 0.72, 1)
		PlaceMinimap(button)
		button:SetScript("OnClick", function(_, mouse)
			if mouse == "LeftButton" then
				ns:ToggleOptions()
			end
		end)
		button:SetScript("OnDragStart", function(self)
			self:SetScript("OnUpdate", function()
				local mx, my = Minimap:GetCenter()
				local scale = Minimap:GetEffectiveScale()
				local cx, cy = GetCursorPosition()
				cx, cy = cx / scale, cy / scale
				ns:GetDB().minimapAngle = math.atan2(cy - my, cx - mx)
				PlaceMinimap(self)
			end)
		end)
		button:SetScript("OnDragStop", function(self)
			self:SetScript("OnUpdate", nil)
		end)
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:SetText("Forever Shaman", 0.3, 0.72, 1)
			GameTooltip:AddLine("Vänsterklick väljer vilka knappar som syns.", 1, 1, 1, true)
			GameTooltip:AddLine("Högerdra flyttar ikonen runt minimapen.", 0.75, 0.75, 0.75, true)
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", function()
			GameTooltip:Hide()
		end)
	end

	if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
		AddonCompartmentFrame:RegisterAddon({
			text = "Forever Shaman",
			icon = "Interface\\Icons\\Spell_Nature_LightningShield",
			notCheckable = true,
			func = function()
				ns:ToggleOptions()
			end,
		})
	end

	ns:AddSlash("config", "välj vilka knappar som syns", function()
		ns:ToggleOptions()
	end)
end

local started = false

local function Start()
	if started then
		return
	end
	started = true
	if not ns:IsShaman() then
		return
	end

	for i = 1, #ns.modules do
		local module = ns.modules[i]
		if type(module.OnEnable) == "function" then
			local ok, err = pcall(module.OnEnable, module)
			if not ok then
				ns:Print((module.name or "En modul") .. " startade inte: " .. tostring(err))
			end
		end
	end

	local optionsOk, optionsErr = pcall(BuildOptions)
	if optionsOk then
		ns:Print("Vänsterklicka på ikonen vid minimapen för att välja knappar.")
	else
		ns:Print("Knapplistan kunde inte skapas: " .. tostring(optionsErr))
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
	Start()
end)

SLASH_FOREVERSHAMAN1 = "/forevershaman"
SLASH_FOREVERSHAMAN2 = "/fs"
SlashCmdList.FOREVERSHAMAN = HandleSlash
