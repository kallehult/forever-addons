local _, ns = ...

-- Rank 1. Namnet är samma för alla ranker, så /cast tar den högsta du kan.
local SPELL_ID = 8004
local LOW_HEALTH = 0.5

local module = { name = "LesserHealingWave" }
ns:RegisterModule(module)

function module:OnEnable()
	local db = ns:ModuleDB("lesserHealingWave")
	if db.locked == nil then
		db.locked = false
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
		frame:SetPoint("CENTER", UIParent, "CENTER", 90, 160)
	end

	local glow = frame:CreateTexture(nil, "BACKGROUND")
	glow:SetPoint("CENTER")
	glow:SetSize(SIZE * 1.7, SIZE * 1.7)
	glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	glow:SetBlendMode("ADD")
	glow:SetVertexColor(1, 0.85, 0.25)
	glow:SetAlpha(0)

	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", 2, -2)
	icon:SetPoint("BOTTOMRIGHT", -2, 2)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetVertexColor(0.45, 0.45, 0.45)

	local function SpellName()
		if C_Spell and C_Spell.GetSpellName then
			local ok, name = pcall(C_Spell.GetSpellName, SPELL_ID)
			if ok and type(name) == "string" and name ~= "" and not ns:IsSecret(name) then
				return name
			end
		end
		if C_Spell and C_Spell.GetSpellInfo then
			local ok, info = pcall(C_Spell.GetSpellInfo, SPELL_ID)
			if ok and type(info) == "table" and not ns:IsSecret(info) then
				local name = info.name
				if type(name) == "string" and name ~= "" and not ns:IsSecret(name) then
					return name
				end
			end
		end
	end

	local function ApplyIcon()
		local textureID
		if C_Spell and C_Spell.GetSpellInfo then
			local ok, info = pcall(C_Spell.GetSpellInfo, SPELL_ID)
			if ok and type(info) == "table" and not ns:IsSecret(info) then
				local candidate = info.iconID
				if type(candidate) == "number" and not ns:IsSecret(candidate) then
					textureID = candidate
				end
			end
		end
		if textureID then
			icon:SetTexture(textureID)
		else
			icon:SetTexture("Interface\\Icons\\Spell_Nature_HealingWaveLesser")
			if C_Spell and C_Spell.RequestLoadSpellData then
				pcall(C_Spell.RequestLoadSpellData, SPELL_ID)
			end
		end
	end

	ApplyIcon()

	local caption = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	caption:SetPoint("TOP", frame, "BOTTOM", 0, -4)
	caption:SetText("Lesser Healing Wave")
	caption:SetTextColor(0.6, 1, 0.7)

	local colorCurve, alphaCurve
	if C_CurveUtil and C_CurveUtil.CreateColorCurve and Enum and Enum.LuaCurveType then
		colorCurve = C_CurveUtil.CreateColorCurve()
		colorCurve:SetType(Enum.LuaCurveType.Step)
		colorCurve:AddPoint(0, CreateColor(1, 1, 1, 1))
		colorCurve:AddPoint(LOW_HEALTH, CreateColor(0.4, 0.4, 0.4, 1))

		alphaCurve = C_CurveUtil.CreateColorCurve()
		alphaCurve:SetType(Enum.LuaCurveType.Step)
		alphaCurve:AddPoint(0, CreateColor(1, 0.85, 0.25, 1))
		alphaCurve:AddPoint(LOW_HEALTH, CreateColor(1, 0.85, 0.25, 0))
	end

	local function ShowLow()
		icon:SetVertexColor(1, 1, 1)
		glow:SetVertexColor(1, 0.85, 0.25, 1)
		glow:SetAlpha(1)
	end

	local function ShowCalm()
		icon:SetVertexColor(0.4, 0.4, 0.4)
		glow:SetAlpha(0)
	end

	local function UpdateHealth()
		if colorCurve and UnitHealthPercent then
			local ok, color = pcall(UnitHealthPercent, "player", true, colorCurve)
			if ok and color and color.GetRGB then
				icon:SetVertexColor(color:GetRGB())
			end
			if alphaCurve then
				local okGlow, glowColor = pcall(UnitHealthPercent, "player", true, alphaCurve)
				if okGlow and glowColor and glowColor.GetRGBA then
					glow:SetAlpha(select(4, glowColor:GetRGBA()))
				end
			end
			return
		end

		local health, maxHealth = UnitHealth("player"), UnitHealthMax("player")
		if ns:IsSecret(health) or ns:IsSecret(maxHealth) or maxHealth == 0 then
			return
		end
		if (health / maxHealth) < LOW_HEALTH then
			ShowLow()
		else
			ShowCalm()
		end
	end

	local click
	local function CastMacro()
		local name = SpellName()
		if name then
			return "/cast [@player] " .. name, name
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
			if C_Spell and C_Spell.RequestLoadSpellData then
				pcall(C_Spell.RequestLoadSpellData, SPELL_ID)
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

	click = CreateFrame("Button", "ForeverShamanLesserHealingWave", frame, "SecureActionButtonTemplate")
	click:SetAllPoints(frame)
	click:SetFrameLevel(900)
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
		GameTooltip:SetText(SpellName() or "Lesser Healing Wave", 0.6, 1, 0.7)
		GameTooltip:AddLine("Vänsterklick helar dig, även om någon annan är markerad.", 1, 1, 1, true)
		GameTooltip:AddLine("Lyser när du är under 50% liv.", 1, 1, 1, true)
		GameTooltip:AddLine("Högerdra för att flytta.", 0.75, 0.75, 0.75, true)
		GameTooltip:Show()
	end)
	click:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	local highlight = click:CreateTexture(nil, "OVERLAY")
	highlight:SetAllPoints()
	highlight:SetColorTexture(0.6, 1, 0.7, 0.18)
	click:SetHighlightTexture(highlight)

	local pushed = click:CreateTexture(nil, "OVERLAY")
	pushed:SetAllPoints()
	pushed:SetColorTexture(1, 1, 1, 0.28)
	click:SetPushedTexture(pushed)

	frame:SetScript("OnEvent", function(_, event, unit)
		if event == "SPELL_DATA_LOAD_RESULT" then
			local spellID = unit
			if not ns:IsSecret(spellID) and spellID == SPELL_ID then
				ApplyIcon()
				ApplyCast()
			end
			return
		end
		if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
			UpdateHealth()
			return
		end
		ApplyIcon()
		ApplyCast()
		UpdateHealth()
	end)

	frame:RegisterUnitEvent("UNIT_HEALTH", "player")
	frame:RegisterUnitEvent("UNIT_MAXHEALTH", "player")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:RegisterEvent("SPELL_DATA_LOAD_RESULT")

	if C_Timer and C_Timer.NewTicker then
		C_Timer.NewTicker(0.2, UpdateHealth)
	end

	ApplyCast()
	UpdateHealth()

	local macro = CastMacro()
	if macro then
		ns:Print("Lesser Healing Wave: vänsterklick kör " .. macro .. ". Knappen lyser under 50% liv.")
	else
		ns:Print("Lesser Healing Wave är inte kopplad än. Skriv /reload när du är inne på shamanen.")
	end

	ns:RegisterButton({
		key = "lesserHealingWave",
		label = "Lesser Healing Wave",
		frame = frame,
	})
end
