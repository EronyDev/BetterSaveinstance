--[[ Aether / Scripted by EronyDev ]]--
-- Saves the game with every script decompiled by the Aether Decompiler.
--   getgenv().Key = "AETHER-XXXXXXXX-XXXXXXXX-XXXXXXXX-XXXXXXXX"
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/EronyDev/BetterSaveinstance/main/Aether.luau"))()
-- Optional, before the loadstring: getgenv().Options = { ... } with Aether Save's options.

local REPO = "https://raw.githubusercontent.com/EronyDev/BetterSaveinstance/main/"
local genv = (type(getgenv) == "function" and getgenv()) or _G

local key = genv.Key or genv.AetherKey
if type(key) ~= "string" or not key:match("^%s*[Aa][Ee][Tt][Hh][Ee][Rr]%-") then
	error("put your key in first: getgenv().Key = \"AETHER-...\"", 0)
end
genv.Key = key

local function load(file)
	local ok, source = pcall(game.HttpGet, game, REPO .. file)
	assert(ok and type(source) == "string" and source ~= "", "couldn't download " .. file)
	local chunk, err = loadstring(source, "=" .. file)
	assert(chunk, err)
	return chunk()
end

genv.AetherDecompiler = load("AetherDecompilerAPI.luau")
local AetherSave = load("saveinstance.luau")
return AetherSave.save(genv.Options)
