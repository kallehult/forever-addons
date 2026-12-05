local _, ns = ...

-- Alla ranker av Lightning Shield på Forever. Buffen räcker 10 min
-- eller tills de tre laddningarna är slut.
local RANKS = { 324, 325, 905, 945, 8134, 10431, 10432 }

local rankSet = {}
for i = 1, #RANKS do
	rankSet[RANKS[i]] = true
end

local function IncludeSpellIDs()
	local include = {}
	for i = 1, #RANKS do
		include[RANKS[i]] = true
	end
	return include
end

local module = { name = "LightningShield" }
ns:RegisterModule(module)

function module:OnEnable()
	local db = ns:ModuleDB("lightningShield")
	if db.locked == nil then
		db.locked = false
	end
	if db.sound == nil then
		db.sound = true
	end

	local SIZE = 64

	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(SIZE, SIZE)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:SetFrameStrata("HIGH")

	if db.point then
		frame:SetPoint(db.point, UIParent, db.relativePoint or "CENTER", db.x or 0, db.y or 0)
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
	end

	local function PassMouseThrough(widget)
		if not widget then
			return
		end
		pcall(widget.EnableMouse, widget, false)
		if widget.SetMouseClickEnabled then
			pcall(widget.SetMouseClickEnabled, widget, false)
		end
		if widget.SetPropagateMouseClicks then
			pcall(widget.SetPropagateMouseClicks, widget, true)
		end
	end

	local warningOk, warning = pcall(CreateFrame, "Frame", nil, frame, "BackdropTemplate")
	if not warningOk then
		warning = CreateFrame("Frame", nil, frame)
	end
	warning:SetAllPoints()
	PassMouseThrough(warning)
	if warning.SetBackdrop then
		warning:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8x8",
			edgeFile = "Interface\\Buttons\\WHITE8x8",
			edgeSize = 2,
		})
		warning:SetBackdropColor(0.08, 0.02, 0.02, 0.92)
		warning:SetBackdropBorderColor(0.95, 0.2, 0.12, 1)
	end

	local icon = warning:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", 2, -2)
	icon:SetPoint("BOTTOMRIGHT", -2, 2)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetDesaturated(true)
	icon:SetVertexColor(1, 0.35, 0.35)

	local function ApplyIcon()
		local textureID
		if C_Spell and C_Spell.GetSpellInfo then
			local ok, info = pcall(C_Spell.GetSpellInfo, RANKS[1])
			if ok and not ns:IsSecret(info) and type(info) == "table" then
				local candidate = info.iconID
				if type(candidate) == "number" and not ns:IsSecret(candidate) then
					textureID = candidate
				end
			end
		end
		if textureID then
			icon:SetTexture(textureID)
		else
			icon:SetTexture("Interface\\Icons\\Spell_Nature_LightningShield")
			if C_Spell and C_Spell.RequestLoadSpellData then
				pcall(C_Spell.RequestLoadSpellData, RANKS[1])
			end
		end
	end

	ApplyIcon()

	local stateText = warning:CreateFontString(nil, "OVERLAY")
	stateText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 13, "OUTLINE")
	stateText:SetPoint("CENTER", warning, "CENTER", 0, 0)
	stateText:SetText("GÅTT UT")
	stateText:SetTextColor(1, 0.9, 0.35)

	local caption = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	caption:SetPoint("TOP", frame, "BOTTOM", 0, -4)
	caption:SetText("Lightning Shield")
	caption:SetTextColor(1, 0.9, 0.45)

	local click

	local function SpellName()
		if C_Spell and C_Spell.GetSpellName then
			local ok, name = pcall(C_Spell.GetSpellName, RANKS[1])
			if ok and type(name) == "string" and name ~= "" and not ns:IsSecret(name) then
				return name
			end
		end
		if not (C_Spell and C_Spell.GetSpellInfo) then
			return nil
		end
		local ok, info = pcall(C_Spell.GetSpellInfo, RANKS[1])
		if ok and type(info) == "table" and not ns:IsSecret(info) then
			local name = info.name
			if type(name) == "string" and name ~= "" and not ns:IsSecret(name) then
				return name
			end
		end
	end

	local function KnowsSpell(spellID)
		local function IsKnown(known)
			if ns:IsSecret(known) then
				return false
			end
			return known == true
		end
		if IsPlayerSpell then
			local ok, known = pcall(IsPlayerSpell, spellID)
			if ok and IsKnown(known) then
				return true
			end
		end
		if IsSpellKnown then
			local ok, known = pcall(IsSpellKnown, spellID)
			if ok and IsKnown(known) then
				return true
			end
		end
		if C_SpellBook and C_SpellBook.IsSpellInSpellBook then
			local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
			local ok, known = pcall(C_SpellBook.IsSpellInSpellBook, spellID, bank)
			if ok and IsKnown(known) then
				return true
			end
		end
		return false
	end

	local function HighestKnownRank()
		local best
		for index = 1, #RANKS do
			if KnowsSpell(RANKS[index]) then
				best = RANKS[index]
			end
		end
		return best
	end

	local function CastMacro()
		local name = SpellName()
		if name then
			return "/cast [@player] " .. name, name
		end
		local spellID = HighestKnownRank()
		if spellID then
			return "/cast [@player] spell:" .. spellID, nil
		end
	end

	local function ApplyCast()
		if not click or InCombatLockdown() then
			return
		end
		local macro, name = CastMacro()
		if name then
			caption:SetText(name)
		end
		if not macro then
			for index = 1, #RANKS do
				if C_Spell and C_Spell.RequestLoadSpellData then
					pcall(C_Spell.RequestLoadSpellData, RANKS[index])
				end
			end
			return
		end
		click:SetAttribute("spell", nil)
		click:SetAttribute("unit", nil)
		click:SetAttribute("macrotext", macro)
		click:SetAttribute("type", "macro")
	end

	local function SavePosition()
		local point, _, relativePoint, x, y = frame:GetPoint(1)
		db.point = point
		db.relativePoint = relativePoint
		db.x = x
		db.y = y
	end

	local pulse = warning:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local fade = pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.55)
	fade:SetDuration(0.7)
	fade:SetSmoothing("IN_OUT")
	pulse:Play()

	local banner = CreateFrame("Frame", nil, UIParent)
	banner:SetSize(420, 40)
	banner:SetPoint("CENTER", UIParent, "CENTER", 0, 220)
	banner:SetFrameStrata("HIGH")
	banner:Hide()

	local bannerText = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
	bannerText:SetAllPoints()
	bannerText:SetText("Lightning Shield har gått ut")
	bannerText:SetTextColor(1, 0.3, 0.15)
	bannerText:SetShadowColor(0, 0, 0, 1)
	bannerText:SetShadowOffset(2, -2)

	local bannerGroup = banner:CreateAnimationGroup()
	local bannerFade = bannerGroup:CreateAnimation("Alpha")
	bannerFade:SetFromAlpha(1)
	bannerFade:SetToAlpha(0)
	bannerFade:SetStartDelay(1.4)
	bannerFade:SetDuration(1.2)
	bannerFade:SetSmoothing("OUT")
	bannerGroup:SetScript("OnFinished", function()
		banner:Hide()
	end)

	local function PlayAlertSound()
		if db.sound == false or not SOUNDKIT then
			return
		end
		local kit = SOUNDKIT.RAID_WARNING or SOUNDKIT.ALARM_CLOCK_WARNING_3
		if kit then
			pcall(PlaySound, kit, "Master")
		end
	end

	local function Announce()
		if not ns:IsButtonShown("lightningShield") then
			return
		end
		PlayAlertSound()
		banner:SetAlpha(1)
		banner:Show()
		bannerGroup:Stop()
		banner:SetAlpha(1)
		bannerGroup:Play()
	end

	local usesAuraSlot = false
	local knownUp
	local quietUntil = 0

	local function ApplyKnown(up)
		if usesAuraSlot or up == nil then
			return
		end
		warning:SetShown(up == false)
	end

	local function ReadShield()
		if InCombatLockdown() then
			return nil
		end
		if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then
			return nil
		end

		for index = 1, #RANKS do
			local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, RANKS[index])
			if not ok then
				return nil
			end
			if aura ~= nil then
				if ns:IsSecret(aura) then
					return nil
				end
				return true
			end
		end

		return false
	end

	local function Refresh()
		local up = ReadShield()
		if up == nil then
			return
		end
		if knownUp == true and up == false and GetTime() >= quietUntil then
			Announce()
		end
		knownUp = up
		ApplyKnown(up)
	end

	local function InitButton(button)
		button:SetAllPoints(frame)
		PassMouseThrough(button)
		pcall(button.SetClipsChildren, button, false)

		local liveIcon = button:CreateTexture(nil, "ARTWORK")
		liveIcon:SetAllPoints()
		liveIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		if button.SetIcon then
			pcall(button.SetIcon, button, liveIcon)
		end

		local count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
		count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
		local setCount = button.SetApplicationsText or button.SetApplicationText
		if setCount then
			pcall(setCount, button, count)
		end

		local duration = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		duration:SetPoint("TOP", caption, "BOTTOM", 0, -1)
		duration:SetTextColor(1, 0.95, 0.6)
		if button.SetDurationText then
			pcall(button.SetDurationText, button, duration)
		end
	end

	local containerOk, container = pcall(CreateFrame, "AuraContainer", nil, frame, "CustomAuraContainerTemplate")
	if containerOk and container and container.AddAuraSlot then
		container:SetAllPoints(frame)
		PassMouseThrough(container)
		pcall(container.SetClipsChildren, container, false)
		pcall(container.SetUnit, container, "player")

		local options = {
			candidateFilters = {
				includeSpellIDs = IncludeSpellIDs(),
			},
			initializeFrame = InitButton,
		}
		if AuraContainerSortMethod and AuraContainerSortMethod.Expiration then
			options.sortMethod = AuraContainerSortMethod.Expiration
		end
		if AuraContainerSortDirection and AuraContainerSortDirection.Normal then
			options.sortDirection = AuraContainerSortDirection.Normal
		end

		local added, err = pcall(container.AddAuraSlot, container, "LightningShield", "HELPFUL|PLAYER", options)
		if added then
			usesAuraSlot = true
			pcall(container.SetEnabled, container, true)
			if container.UpdateAllAuras then
				pcall(container.UpdateAllAuras, container)
			end
		else
			ns:Print("Lightning Shield-ikonen kunde inte kopplas (" .. tostring(err) .. "). Varningen syns utanför strid.")
		end
	end

	click = CreateFrame("Button", "ForeverShamanLightningShield", frame, "SecureActionButtonTemplate")
	click:SetAllPoints(frame)
	click:SetFrameLevel(900)
	-- Klienten kastar antingen på nedtryck eller uppsläpp. Båda måste registreras,
	-- annars händer ingenting när man vänsterklickar.
	click:RegisterForClicks("AnyDown", "AnyUp")
	click:RegisterForDrag("RightButton")
	click:SetScript("OnDragStart", function()
		if db.locked or InCombatLockdown() then
			return
		end
		frame:StartMoving()
	end)
	click:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		SavePosition()
	end)
	click:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(SpellName() or "Lightning Shield", 1, 0.9, 0.4)
		GameTooltip:AddLine("Vänsterklick lägger på buffen.", 1, 1, 1, true)
		GameTooltip:AddLine("Rutan lyser när den har gått ut.", 1, 1, 1, true)
		GameTooltip:AddLine("Högerdra för att flytta. /fs lock låser den.", 0.75, 0.75, 0.75, true)
		GameTooltip:Show()
	end)
	click:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	local highlight = click:CreateTexture(nil, "OVERLAY")
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 0.9, 0.4, 0.18)
	click:SetHighlightTexture(highlight)

	local pushed = click:CreateTexture(nil, "OVERLAY")
	pushed:SetAllPoints()
	pushed:SetColorTexture(1, 1, 1, 0.28)
	click:SetPushedTexture(pushed)

	frame:SetScript("OnEvent", function(_, event, ...)
		if event == "SPELL_DATA_LOAD_RESULT" then
			local spellID = ...
			if not ns:IsSecret(spellID) and rankSet[spellID] then
				if spellID == RANKS[1] then
					ApplyIcon()
				end
				ApplyCast()
			end
		elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
			local _, _, spellID = ...
			if not ns:IsSecret(spellID) and rankSet[spellID] then
				knownUp = true
				quietUntil = GetTime() + 1
				ApplyKnown(true)
			end
		elseif event == "PLAYER_ENTERING_WORLD" then
			quietUntil = GetTime() + 2
			ApplyIcon()
			ApplyCast()
			if C_Timer and C_Timer.After then
				C_Timer.After(1, Refresh)
			else
				Refresh()
			end
		else
			ApplyCast()
			Refresh()
		end
	end)

	frame:RegisterUnitEvent("UNIT_AURA", "player")
	frame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	frame:RegisterEvent("PLAYER_REGEN_ENABLED")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:RegisterEvent("SPELL_DATA_LOAD_RESULT")
	pcall(frame.RegisterEvent, frame, "SPELLS_CHANGED")
	pcall(frame.RegisterEvent, frame, "LEARNED_SPELL_IN_TAB")

	if C_Timer and C_Timer.NewTicker then
		C_Timer.NewTicker(0.4, function()
			if not InCombatLockdown() then
				Refresh()
			end
		end)
	end

	ns:AddSlash("lock", "låser rutan", function()
		db.locked = true
		ns:Print("Rutan är låst.")
	end)
	ns:AddSlash("unlock", "låser upp rutan så den kan dras", function()
		db.locked = false
		ns:Print("Rutan är upplåst. Högerdra för att flytta den.")
	end)
	ns:AddSlash("reset", "flyttar tillbaka rutan till mitten", function()
		db.point = nil
		db.relativePoint = nil
		db.x = nil
		db.y = nil
		frame:ClearAllPoints()
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
		ns:Print("Rutan är tillbaka i mitten.")
	end)
	ns:AddSlash("sound", "sätter på eller stänger av ljudet", function()
		db.sound = not db.sound
		if db.sound then
			ns:Print("Ljud på.")
		else
			ns:Print("Ljud av.")
		end
	end)
	ns:AddSlash("test", "visar varningen", function()
		Announce()
	end)

	ApplyCast()
	Refresh()
	local macro = CastMacro()
	if macro then
		ns:Print("Vänsterklick kör " .. macro .. ". Högerdra flyttar rutan.")
	else
		ns:Print("Klicket är inte kopplat än. Skriv /reload när du är inne på shamanen.")
	end

	ns:RegisterButton({
		key = "lightningShield",
		label = "Lightning Shield",
		frame = frame,
		extras = { banner },
	})
end
