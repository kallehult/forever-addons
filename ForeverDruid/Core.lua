local addonName, ns = ...

ns.addonName = addonName
ns.modules = {}
ns.slash = {}

function ns:IsSecret(value)
	return type(issecretvalue) == "function" and issecretvalue(value) or false
end

function ns:Print(message)
	print("|cff3dcc6eForever Druid|r: " .. tostring(message))
end

function ns:GetDB()
	if type(ForeverDruidDB) ~= "table" then
		ForeverDruidDB = {}
	end
	return ForeverDruidDB
end

function ns:ModuleDB(key)
	local db = self:GetDB()
	if type(db[key]) ~= "table" then
		db[key] = {}
	end
	return db[key]
end

function ns:IsDruid()
	local _, classFile = UnitClass("player")
	return classFile == "DRUID"
end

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
	if not ns:IsDruid() then
		ns:Print("Aktiv bara på en druid.")
		return
	end

	local text = string.lower(message or "")
	text = string.match(text, "^%s*(.-)%s*$") or ""
	if text == "" or text == "help" then
		ns:Print("Kommandon:")
		for i = 1, #ns.slash do
			local entry = ns.slash[i]
			ns:Print("  /fd " .. entry.word .. " - " .. entry.help)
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

	ns:Print("Okänt kommando. Skriv /fd help.")
end

local started = false

local function Start()
	if started then
		return
	end
	started = true
	if not ns:IsDruid() then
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

SLASH_FOREVERDRUID1 = "/foreverdruid"
SLASH_FOREVERDRUID2 = "/fd"
SlashCmdList.FOREVERDRUID = HandleSlash
