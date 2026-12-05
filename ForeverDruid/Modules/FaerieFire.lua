local _, ns = ...

-- Rank 1. Namnet är samma för alla ranker. Feral-varianten är ett eget spell.
local SPELL_ID = 770
local FERAL_ID = 16857
-- Debuffen på målet har rankens spell-id. Både vanlig och feral räknas.
local AURA_IDS = {
	770, 778, 9749, 9907, 26993,
	16857, 17390, 17391, 17392, 27011,
}

local auraSet = {}
for i = 1, #AURA_IDS do
	auraSet[AURA_IDS[i]] = true
end

local module = { name = "FaerieFire" }
ns:RegisterModule(module)

function module:OnEnable()
	local db = ns:ModuleDB("faerieFire")
	if db.locked == nil then
		db.locked = false
	end

	local SIZE = 64
	local click
	local container

	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(SIZE, SIZE)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:SetFrameStrata("HIGH")

	if db.point then
		frame:SetPoint(db.point, UIParent, db.relativePoint or "CENTER", db.x or 0, db.y or 0)
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", -90, 160)
	end

	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", 2, -2)
	icon:SetPoint("BOTTOMRIGHT", -2, 2)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetVertexColor(0.35, 0.35, 0.4)

	local function SpellName(spellID)
		if C_Spell and C_Spell.GetSpellName then
			local ok, name = pcall(C_Spell.GetSpellName, spellID)
			if ok and type(name) == "string" and name ~= "" and not ns:IsSecret(name) then
				return name
			end
		end
		if C_Spell and C_Spell.GetSpellInfo then
			local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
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
			icon:SetTexture("Interface\\Icons\\Spell_Nature_FaerieFire")
			if C_Spell and C_Spell.RequestLoadSpellData then
				pcall(C_Spell.RequestLoadSpellData, SPELL_ID)
				pcall(C_Spell.RequestLoadSpellData, FERAL_ID)
			end
		end
	end

	ApplyIcon()

	local caption = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	caption:SetPoint("TOP", frame, "BOTTOM", 0, -4)
	caption:SetText("Faerie Fire")
	caption:SetTextColor(0.78, 0.55, 1)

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

	-- I strid går det inte att läsa debuffs. Containern ritar en vanlig ikon
	-- ovanpå den släckta, och bara medan Faerie Fire sitter på target.
	local includeIDs = {}
	for i = 1, #AURA_IDS do
		includeIDs[AURA_IDS[i]] = true
	end
	local nativeOk, nativeErr = pcall(function()
		container = CreateFrame("AuraContainer", nil, frame, "CustomAuraContainerTemplate")
		container:SetSize(SIZE - 4, SIZE - 4)
		container:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
		container:SetFrameLevel(910)
		pcall(container.SetClipsChildren, container, false)
		PassMouseThrough(container)
		container:SetUnit("target")

		local slot = container:AddAuraSlot("faeriefire", "HARMFUL", {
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
				local art = button:CreateTexture(nil, "ARTWORK")
				art:SetAllPoints(button)
				local texture = icon:GetTexture()
				if not texture then
					texture = "Interface\\Icons\\Spell_Nature_FaerieFire"
				end
				art:SetTexture(texture)
				art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				PassMouseThrough(art)
			end,
		})
		if not slot then
			error("aura slot missing")
		end
	end)
	if not nativeOk then
		container = nil
		ns:Print("Faerie Fire-ikonen i strid kunde inte kopplas: " .. tostring(nativeErr))
	end

	local function EnemyTargeted()
		if not UnitExists("target") then
			return false
		end
		local ok, attack = pcall(UnitCanAttack, "player", "target")
		if not ok or attack == nil or ns:IsSecret(attack) then
			return true
		end
		return attack and true or false
	end

	local function SyncContainer()
		if not container then
			return
		end
		if EnemyTargeted() then
			container:Show()
			if container.UpdateAllAuras then
				pcall(container.UpdateAllAuras, container)
			end
		else
			container:Hide()
		end
	end

	local function TargetHasFaerieFire()
		if InCombatLockdown() then
			return nil
		end
		if not EnemyTargeted() then
			return false
		end
		if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
			return nil
		end
		for index = 1, 40 do
			local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "target", index, "HARMFUL")
			if not ok or aura == nil then
				break
			end
			if ns:IsSecret(aura) then
				return nil
			end
			local spellID = aura.spellId
			if type(spellID) == "number" and not ns:IsSecret(spellID) and auraSet[spellID] then
				return true
			end
		end
		return false
	end

	local function UpdateIcon()
		SyncContainer()
		local up = TargetHasFaerieFire()
		if up == nil then
			icon:SetVertexColor(0.35, 0.35, 0.4)
			return
		end
		if up then
			icon:SetVertexColor(1, 1, 1)
		else
			icon:SetVertexColor(0.35, 0.35, 0.4)
		end
	end

	local function CastMacro()
		local name = SpellName(SPELL_ID)
		local feral = SpellName(FERAL_ID)
		if name and feral then
			return "/cast [noform] " .. name .. "; " .. feral, name
		end
		if name then
			return "/cast " .. name, name
		end
		if feral then
			return "/cast " .. feral, feral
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
				pcall(C_Spell.RequestLoadSpellData, FERAL_ID)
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

	click = CreateFrame("Button", "ForeverDruidFaerieFire", frame, "SecureActionButtonTemplate")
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
		GameTooltip:SetText(SpellName(SPELL_ID) or "Faerie Fire", 0.78, 0.55, 1)
		GameTooltip:AddLine("Ikonen får normal färg när Faerie Fire sitter på ditt target.", 1, 1, 1, true)
		GameTooltip:AddLine("Annars är den släckt. Vänsterklick kastar den på target.", 1, 1, 1, true)
		GameTooltip:AddLine("I katt eller björn kastas feral-varianten.", 0.85, 0.85, 0.85, true)
		GameTooltip:AddLine("Högerdra för att flytta.", 0.75, 0.75, 0.75, true)
		GameTooltip:Show()
	end)
	click:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	local highlight = click:CreateTexture(nil, "OVERLAY")
	highlight:SetAllPoints()
	highlight:SetColorTexture(0.75, 0.45, 1, 0.18)
	click:SetHighlightTexture(highlight)

	local pushed = click:CreateTexture(nil, "OVERLAY")
	pushed:SetAllPoints()
	pushed:SetColorTexture(1, 1, 1, 0.28)
	click:SetPushedTexture(pushed)

	frame:SetScript("OnEvent", function(_, event, arg)
		if event == "SPELL_DATA_LOAD_RESULT" then
			if not ns:IsSecret(arg) and (arg == SPELL_ID or arg == FERAL_ID) then
				ApplyIcon()
				ApplyCast()
			end
			return
		end
		if event == "UNIT_AURA" or event == "PLAYER_TARGET_CHANGED" then
			UpdateIcon()
			return
		end
		ApplyIcon()
		ApplyCast()
		UpdateIcon()
	end)

	frame:RegisterUnitEvent("UNIT_AURA", "target")
	frame:RegisterEvent("PLAYER_TARGET_CHANGED")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:RegisterEvent("PLAYER_REGEN_DISABLED")
	frame:RegisterEvent("PLAYER_REGEN_ENABLED")
	frame:RegisterEvent("SPELL_DATA_LOAD_RESULT")

	if C_Timer and C_Timer.NewTicker then
		C_Timer.NewTicker(0.2, UpdateIcon)
	end

	ApplyCast()
	UpdateIcon()

	local macro = CastMacro()
	if macro then
		ns:Print("Faerie Fire: vänsterklick kör " .. macro .. ". Ikonen tänds när den sitter på target.")
	else
		ns:Print("Faerie Fire är inte kopplad än. Skriv /reload när du är inne på druiden.")
	end

	ns:RegisterButton({
		key = "faerieFire",
		label = "Faerie Fire",
		frame = frame,
	})
end
