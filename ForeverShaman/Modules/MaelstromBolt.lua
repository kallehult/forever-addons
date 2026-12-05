local _, ns = ...

-- Lightning Bolt rank 1. Namnet är samma för alla ranker.
local BOLT_ID = 403
-- Maelstrom Weapon-buffen. Fem stacks gör nästa Lightning Bolt gratis.
local AURA_IDS = { 408505, 53817, 344179 }
local STACKS = 5

local module = { name = "MaelstromBolt" }
ns:RegisterModule(module)

function module:OnEnable()
	local db = ns:ModuleDB("maelstromBolt")
	if db.locked == nil then
		db.locked = false
	end

	local SIZE = 64
	local click

	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(SIZE, SIZE)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:SetFrameStrata("HIGH")

	if db.point then
		frame:SetPoint(db.point, UIParent, db.relativePoint or "CENTER", db.x or 0, db.y or 0)
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", 180, 160)
	end

	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", 2, -2)
	icon:SetPoint("BOTTOMRIGHT", -2, 2)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetVertexColor(0.35, 0.35, 0.4)

	local function SpellName()
		if C_Spell and C_Spell.GetSpellName then
			local ok, name = pcall(C_Spell.GetSpellName, BOLT_ID)
			if ok and type(name) == "string" and name ~= "" and not ns:IsSecret(name) then
				return name
			end
		end
		if C_Spell and C_Spell.GetSpellInfo then
			local ok, info = pcall(C_Spell.GetSpellInfo, BOLT_ID)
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
			local ok, info = pcall(C_Spell.GetSpellInfo, BOLT_ID)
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
			icon:SetTexture("Interface\\Icons\\Spell_Nature_Lightning")
			if C_Spell and C_Spell.RequestLoadSpellData then
				pcall(C_Spell.RequestLoadSpellData, BOLT_ID)
			end
		end
	end

	ApplyIcon()

	local caption = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	caption:SetPoint("TOP", frame, "BOTTOM", 0, -4)
	caption:SetText("Lightning Bolt")
	caption:SetTextColor(0.65, 0.85, 1)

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

	-- In combat the stack count is hidden from addons. The game itself draws a
	-- full-color copy of this icon over the dim one, and only once the buff is
	-- above 4 stacks. That cutoff is how the client expresses "exactly 5".
	local includeIDs = {
		[408505] = true,
		[53817] = true,
		[344179] = true,
	}
	local nativeOk, nativeErr = pcall(function()
		local container = CreateFrame("AuraContainer", nil, frame, "CustomAuraContainerTemplate")
		container:SetSize(SIZE - 4, SIZE - 4)
		container:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
		container:SetFrameLevel(910)
		pcall(container.SetClipsChildren, container, false)
		PassMouseThrough(container)
		container:SetUnit("player")

		local slot = container:AddAuraSlot("mwbolt", "HELPFUL|PLAYER", {
			candidateFilters = { includeSpellIDs = includeIDs },
			initializeFrame = function(button)
				button:ClearAllPoints()
				button:SetSize(SIZE - 4, SIZE - 4)
				button:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
				button:SetFrameLevel(container:GetFrameLevel() + 1)
				pcall(button.SetClipsChildren, button, false)
				PassMouseThrough(button)
				local regions = { button:GetRegions() }
				for index = 1, #regions do
					if regions[index] and regions[index].Hide then
						regions[index]:Hide()
					end
				end
				local bar = CreateFrame("StatusBar", nil, button)
				bar:SetAllPoints(button)
				bar:SetFrameLevel(button:GetFrameLevel() + 1)
				local texture = icon:GetTexture()
				if not texture then
					texture = "Interface\\Icons\\Spell_Nature_Lightning"
				end
				bar:SetStatusBarTexture(texture)
				local art = bar:GetStatusBarTexture()
				if art then
					if art.SetTexCoord then
						art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
					end
				end
				bar:SetStatusBarColor(1, 1, 1, 1)
				PassMouseThrough(bar)
				local options = {
					minApplications = STACKS - 1,
					maxApplications = STACKS,
				}
				if Enum and Enum.StatusBarInterpolation then
					options.interpolation = Enum.StatusBarInterpolation.Immediate
				end
				button:SetApplicationBar(bar, options)
			end,
		})
		if not slot then
			error("aura slot missing")
		end
	end)
	if not nativeOk then
		ns:Print("Maelstrom-ikonen i strid kunde inte kopplas: " .. tostring(nativeErr))
	end

	local function CountFromAura(aura)
		if aura == nil or ns:IsSecret(aura) then
			return nil
		end
		local fields = { "applications", "charges" }
		for index = 1, #fields do
			local ok, count = pcall(function()
				return aura[fields[index]]
			end)
			if ok and count ~= nil then
				if ns:IsSecret(count) then
					return count
				end
				if type(count) == "number" then
					return count
				end
			end
		end
		local okPoints, points = pcall(function()
			return aura.points
		end)
		if okPoints and type(points) == "table" and not ns:IsSecret(points) then
			local okPoint, point = pcall(function()
				return points[1]
			end)
			if okPoint and point ~= nil then
				if ns:IsSecret(point) then
					return point
				end
				if type(point) == "number" then
					return point
				end
			end
		end
	end

	local function ReadStacks()
		if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then
			return nil
		end
		local failed = false
		for index = 1, #AURA_IDS do
			local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, AURA_IDS[index])
			if not ok then
				failed = true
			elseif aura ~= nil then
				local count = CountFromAura(aura)
				if count == nil then
					return 1
				end
				return count
			end
		end
		if failed then
			return nil
		end
		if InCombatLockdown() then
			return nil
		end
		if C_UnitAuras.GetAuraDataByIndex then
			for index = 1, 40 do
				local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
				if not ok or aura == nil then
					break
				end
				if ns:IsSecret(aura) then
					return nil
				end
				local spellID = aura.spellId
				local name = aura.name
				local matched = false
				if type(spellID) == "number" and not ns:IsSecret(spellID) then
					for idIndex = 1, #AURA_IDS do
						if AURA_IDS[idIndex] == spellID then
							matched = true
						end
					end
				end
				if not matched and type(name) == "string" and not ns:IsSecret(name) then
					local lower = string.lower(name)
					if string.find(lower, "maelstrom", 1, true) then
						matched = true
					end
				end
				if matched then
					local count = CountFromAura(aura)
					if count == nil then
						return 1
					end
					return count
				end
			end
		end
		return 0
	end

	local function ShowLit(lit)
		if lit then
			icon:SetVertexColor(1, 1, 1)
		else
			icon:SetVertexColor(0.35, 0.35, 0.4)
		end
	end

	local function UpdateGlow()
		local count = ReadStacks()
		if count == nil or ns:IsSecret(count) then
			-- Combat hides the count. Leave the base icon dim; the game draws
			-- the normal-colored icon on top only at 5 stacks.
			icon:SetVertexColor(0.35, 0.35, 0.4)
			return
		end
		ShowLit(type(count) == "number" and count >= STACKS)
	end

	local function CastMacro()
		local name = SpellName()
		if name then
			return "/cast " .. name, name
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
				pcall(C_Spell.RequestLoadSpellData, BOLT_ID)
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

	click = CreateFrame("Button", "ForeverShamanMaelstromBolt", frame, "SecureActionButtonTemplate")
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
		GameTooltip:SetText(SpellName() or "Lightning Bolt", 0.65, 0.85, 1)
		GameTooltip:AddLine("Ikonen får normal färg vid 5 stacks Maelstrom Weapon.", 1, 1, 1, true)
		GameTooltip:AddLine("Vänsterklick kastar Lightning Bolt på ditt target.", 1, 1, 1, true)
		GameTooltip:AddLine("Högerdra för att flytta.", 0.75, 0.75, 0.75, true)
		GameTooltip:Show()
	end)
	click:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	local highlight = click:CreateTexture(nil, "OVERLAY")
	highlight:SetAllPoints()
	highlight:SetColorTexture(0.55, 0.8, 1, 0.18)
	click:SetHighlightTexture(highlight)

	local pushed = click:CreateTexture(nil, "OVERLAY")
	pushed:SetAllPoints()
	pushed:SetColorTexture(1, 1, 1, 0.28)
	click:SetPushedTexture(pushed)

	frame:SetScript("OnEvent", function(_, event, arg)
		if event == "SPELL_DATA_LOAD_RESULT" then
			if not ns:IsSecret(arg) and arg == BOLT_ID then
				ApplyIcon()
				ApplyCast()
			end
			return
		end
		if event == "UNIT_AURA" then
			UpdateGlow()
			return
		end
		ApplyIcon()
		ApplyCast()
		UpdateGlow()
	end)

	frame:RegisterUnitEvent("UNIT_AURA", "player")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:RegisterEvent("PLAYER_REGEN_DISABLED")
	frame:RegisterEvent("PLAYER_REGEN_ENABLED")
	frame:RegisterEvent("SPELL_DATA_LOAD_RESULT")

	if C_Timer and C_Timer.NewTicker then
		C_Timer.NewTicker(0.2, UpdateGlow)
	end

	ApplyCast()
	UpdateGlow()

	local macro = CastMacro()
	if macro then
		ns:Print("Lightning Bolt: vänsterklick kör " .. macro .. ". Ikonen får normal färg vid 5 Maelstrom Weapon.")
	else
		ns:Print("Lightning Bolt är inte kopplad än. Skriv /reload när du är inne på shamanen.")
	end

	ns:RegisterButton({
		key = "maelstromBolt",
		label = "Lightning Bolt",
		frame = frame,
	})
end
