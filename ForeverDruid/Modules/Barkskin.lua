local _, ns = ...

-- Barkskin. Ett spell, ingen rank. Egen cooldown, inte den globala.
local SPELL_ID = 22812

local module = { name = "Barkskin" }
ns:RegisterModule(module)

function module:OnEnable()
	local db = ns:ModuleDB("barkskin")
	if db.locked == nil then
		db.locked = false
	end

	local SIZE = 64
	local click
	local ignoreGCD = true

	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(SIZE, SIZE)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:SetFrameStrata("HIGH")

	if db.point then
		frame:SetPoint(db.point, UIParent, db.relativePoint or "CENTER", db.x or 0, db.y or 0)
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", -180, 160)
	end

	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", 2, -2)
	icon:SetPoint("BOTTOMRIGHT", -2, 2)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetVertexColor(0.35, 0.35, 0.4)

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
			icon:SetTexture("Interface\\Icons\\Spell_Nature_StoneClawTotem")
			if C_Spell and C_Spell.RequestLoadSpellData then
				pcall(C_Spell.RequestLoadSpellData, SPELL_ID)
			end
		end
	end

	ApplyIcon()

	local caption = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	caption:SetPoint("TOP", frame, "BOTTOM", 0, -4)
	caption:SetText("Barkskin")
	caption:SetTextColor(0.62, 0.5, 0.28)

	-- Remaining time in seconds. 0 is ready. ignoreGCD skips the global cooldown,
	-- so only Barkskin's own cooldown dims the icon.
	local readyCurve, gcdCurve
	if C_CurveUtil and C_CurveUtil.CreateColorCurve and Enum and Enum.LuaCurveType then
		readyCurve = C_CurveUtil.CreateColorCurve()
		readyCurve:SetType(Enum.LuaCurveType.Step)
		readyCurve:AddPoint(0, CreateColor(1, 1, 1, 1))
		readyCurve:AddPoint(0.05, CreateColor(0.35, 0.35, 0.4, 1))

		gcdCurve = C_CurveUtil.CreateColorCurve()
		gcdCurve:SetType(Enum.LuaCurveType.Step)
		gcdCurve:AddPoint(0, CreateColor(1, 1, 1, 1))
		gcdCurve:AddPoint(2, CreateColor(0.35, 0.35, 0.4, 1))
	end

	local function ShowReady()
		icon:SetVertexColor(1, 1, 1)
	end

	local function ShowWaiting()
		icon:SetVertexColor(0.35, 0.35, 0.4)
	end

	local function UpdateIcon()
		if not (C_Spell and C_Spell.GetSpellCooldownDuration and readyCurve) then
			ShowReady()
			return
		end
		local ok, duration
		local curve = readyCurve
		if ignoreGCD then
			ok, duration = pcall(C_Spell.GetSpellCooldownDuration, SPELL_ID, true)
			if not ok then
				ignoreGCD = false
			end
		end
		if not ignoreGCD then
			ok, duration = pcall(C_Spell.GetSpellCooldownDuration, SPELL_ID)
			curve = gcdCurve or readyCurve
		end
		if not ok or not duration or not duration.EvaluateRemainingDuration then
			ShowReady()
			return
		end
		local modifier = Enum and Enum.DurationTimeModifier and Enum.DurationTimeModifier.BaseTime
		local okColor, color = pcall(duration.EvaluateRemainingDuration, duration, curve, modifier)
		if okColor and color and color.GetRGB then
			icon:SetVertexColor(color:GetRGB())
			return
		end
		ShowWaiting()
	end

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

	click = CreateFrame("Button", "ForeverDruidBarkskin", frame, "SecureActionButtonTemplate")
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
		GameTooltip:SetText(SpellName() or "Barkskin", 0.62, 0.5, 0.28)
		GameTooltip:AddLine("Ikonen får normal färg när Barkskin inte har cooldown.", 1, 1, 1, true)
		GameTooltip:AddLine("Annars är den släckt. Vänsterklick kastar den på dig.", 1, 1, 1, true)
		GameTooltip:AddLine("Högerdra för att flytta.", 0.75, 0.75, 0.75, true)
		GameTooltip:Show()
	end)
	click:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	local highlight = click:CreateTexture(nil, "OVERLAY")
	highlight:SetAllPoints()
	highlight:SetColorTexture(0.62, 0.5, 0.28, 0.22)
	click:SetHighlightTexture(highlight)

	local pushed = click:CreateTexture(nil, "OVERLAY")
	pushed:SetAllPoints()
	pushed:SetColorTexture(1, 1, 1, 0.28)
	click:SetPushedTexture(pushed)

	frame:SetScript("OnEvent", function(_, event, arg)
		if event == "SPELL_DATA_LOAD_RESULT" then
			if not ns:IsSecret(arg) and arg == SPELL_ID then
				ApplyIcon()
				ApplyCast()
			end
			return
		end
		if event == "SPELL_UPDATE_COOLDOWN" then
			UpdateIcon()
			return
		end
		ApplyIcon()
		ApplyCast()
		UpdateIcon()
	end)

	frame:RegisterEvent("SPELL_UPDATE_COOLDOWN")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:RegisterEvent("SPELL_DATA_LOAD_RESULT")

	if C_Timer and C_Timer.NewTicker then
		C_Timer.NewTicker(0.2, UpdateIcon)
	end

	ApplyCast()
	UpdateIcon()

	local macro = CastMacro()
	if macro then
		ns:Print("Barkskin: vänsterklick kör " .. macro .. ". Ikonen tänds när den inte har cooldown.")
	else
		ns:Print("Barkskin är inte kopplad än. Skriv /reload när du är inne på druiden.")
	end

	ns:RegisterButton({
		key = "barkskin",
		label = "Barkskin",
		frame = frame,
	})
end
