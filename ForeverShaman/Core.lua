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
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
	Start()
end)

SLASH_FOREVERSHAMAN1 = "/forevershaman"
SLASH_FOREVERSHAMAN2 = "/fs"
SlashCmdList.FOREVERSHAMAN = HandleSlash
