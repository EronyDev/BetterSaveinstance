--[[ Aether Decompiler (API) / Scripted by EronyDev ]]--
-- Decompiles on the Aether Decompiler server with your license key. The decompiler itself never runs here.
-- Normally loaded by Aether.luau. On its own, run this first, then Aether Save / Dex use it:
--   getgenv().Key = "AETHER-XXXXXXXX-XXXXXXXX-XXXXXXXX-XXXXXXXX"
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/EronyDev/BetterSaveinstance/main/AetherDecompilerAPI.luau"))()

local API = "https://185-232-68-100.sslip.io"
local KEY = (getgenv and (getgenv().Key or getgenv().AetherKey)) or "PUT-YOUR-KEY-HERE"

local HttpService = game:GetService("HttpService")
local httpRequest = request or http_request or (syn and syn.request) or (http and http.request)
assert(httpRequest, "this executor has no request function")
assert(type(KEY) == "string" and KEY:match("^%s*[Aa][Ee][Tt][Hh][Ee][Rr]%-"), "set getgenv().Key to your license key first")
KEY = KEY:gsub("^%s+", ""):gsub("%s+$", ""):upper()

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function toBase64(data)
	if crypt and crypt.base64encode then
		return crypt.base64encode(data)
	end
	local out = {}
	for i = 1, #data, 3 do
		local a, b, c = string.byte(data, i, i + 2)
		local v = a * 65536 + (b or 0) * 256 + (c or 0)
		local i1, i2, i3, i4 = v // 262144 + 1, (v // 4096) % 64 + 1, (v // 64) % 64 + 1, v % 64 + 1
		out[#out + 1] = ALPHABET:sub(i1, i1) .. ALPHABET:sub(i2, i2)
			.. (b and ALPHABET:sub(i3, i3) or "=") .. (c and ALPHABET:sub(i4, i4) or "=")
	end
	return table.concat(out)
end

local function decompileBytecode(bytecode, options)
	local payload = { bytecode = toBase64(bytecode) }
	local name = options and options.scriptName and tostring(options.scriptName):gsub("[^%w _%.%-]", "_"):sub(1, 64) or ""
	if name ~= "" then
		payload.options = { scriptName = name } -- left out when empty: an empty table would be sent as [] and refused
	end
	local body = HttpService:JSONEncode(payload)
	for _ = 1, 8 do
		local ok, res = pcall(httpRequest, {
			Url = API .. "/decompile",
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json", ["Authorization"] = "Bearer " .. KEY },
			Body = body,
		})
		if ok and type(res) == "table" then
			local code = tonumber(res.StatusCode) or 0
			if code == 200 then
				return res.Body
			elseif code == 429 then
				local h = res.Headers or {}
				task.wait(tonumber(h["Retry-After"] or h["retry-after"]) or 10)
			elseif code == 503 or code == 0 then
				task.wait(5) -- busy or restarting
			else
				local okJson, err = pcall(HttpService.JSONDecode, HttpService, tostring(res.Body))
				return "-- Decompile failed (HTTP " .. code .. "): " .. (okJson and type(err) == "table" and err.message or tostring(res.Body))
			end
		else
			task.wait(3)
		end
	end
	return "-- Decompile failed: the decompiler server didn't answer"
end

-- Aether Save and Dex pick this up; Remote = true lets Aether Save send several scripts at once
getgenv().AetherDecompiler = {
	Version = "1.2.0",
	Build = "api",
	Remote = true,
	decompile = decompileBytecode,
}

-- the executor-style decompile(script) for tools that call it directly
getgenv().decompile = function(scr)
	local ok, bytecode = pcall(getscriptbytecode, scr)
	if not ok or type(bytecode) ~= "string" or bytecode == "" then
		return "-- no bytecode for this script"
	end
	return decompileBytecode(bytecode, { scriptName = scr.Name })
end

task.spawn(function()
	pcall(httpRequest, { Url = API .. "/status", Method = "GET" }) -- open the connection early
end)

return getgenv().AetherDecompiler
