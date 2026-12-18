--!native
--!optimize 2
--[[ Aether Save / Scripted by EronyDev / Version 2.0.0 ]]--

--[[Services]]--
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

--[[Variables]]--
local NAME = "Aether"
local VERSION = "2.0.0"
local DEFAULT_DECOMPILER_URL = ""
local DATA_FOLDER = "Aether"
local NONE = newproxy(false)
local NIL = newproxy(false)

local genv = (type(getgenv) == "function" and getgenv()) or _G

local function grab(...)
	for i = 1, select("#", ...) do
		local ok, value = pcall((select(i, ...)))
		if ok and type(value) == "function" then
			return value
		end
	end
	return nil
end

local Env = {
	gethiddenproperty = grab(function() return gethiddenproperty end, function() return get_hidden_property end),
	getscriptbytecode = grab(function() return getscriptbytecode end, function() return get_script_bytecode end, function() return dumpstring end),
	getnilinstances = grab(function() return getnilinstances end, function() return get_nil_instances end),
	gethui = grab(function() return gethui end, function() return get_hidden_gui end),
	protectgui = grab(function() return protectgui end, function() return syn.protect_gui end),
	setthreadidentity = grab(function() return setthreadidentity end, function() return set_thread_identity end, function() return setidentity end, function() return setthreadcontext end),
	identifyexecutor = grab(function() return identifyexecutor end, function() return getexecutorname end),
	base64encode = grab(function() return crypt.base64encode end, function() return crypt.base64.encode end, function() return base64_encode end, function() return base64encode end, function() return base64.encode end),
	request = grab(function() return request end, function() return http_request end, function() return syn.request end, function() return http.request end),
	loadstring = grab(function() return loadstring end),
	writefile = grab(function() return writefile end),
	appendfile = grab(function() return appendfile end),
	readfile = grab(function() return readfile end),
	isfile = grab(function() return isfile end),
	makefolder = grab(function() return makefolder end),
	isfolder = grab(function() return isfolder end),
	decompile = grab(function() return decompile end),
}

local EXECUTOR = "Unknown"
if Env.identifyexecutor then
	local ok, name = pcall(Env.identifyexecutor)
	if ok and type(name) == "string" then
		EXECUTOR = name
	end
end

local function index(object, key)
	return object[key]
end

local function commas(n)
	local text = tostring(math.floor(n))
	local formatted = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1,")))
	return (string.gsub(formatted, "^,", ""))
end

local function formatBytes(bytes)
	if bytes < 1024 then
		return bytes .. " B"
	elseif bytes < 1048576 then
		return string.format("%.1f KB", bytes / 1024)
	elseif bytes < 1073741824 then
		return string.format("%.1f MB", bytes / 1048576)
	end
	return string.format("%.2f GB", bytes / 1073741824)
end

local function httpGet(url)
	local ok, body = pcall(function()
		return game:HttpGet(url, true)
	end)
	if ok and type(body) == "string" and body ~= "" then
		return body
	end
	if Env.request then
		local okRequest, response = pcall(Env.request, { Url = url, Method = "GET" })
		if okRequest and type(response) == "table" and type(response.Body) == "string" and response.Body ~= "" then
			local code = tonumber(response.StatusCode)
			if not code or (code >= 200 and code < 300) then
				return response.Body
			end
		end
	end
	local okAsync, asyncBody = pcall(HttpService.GetAsync, HttpService, url, true)
	if okAsync and type(asyncBody) == "string" and asyncBody ~= "" then
		return asyncBody
	end
	return nil
end

local function runWithTimeout(timeout, fn, ...)
	if not timeout or timeout <= 0 or not coroutine.isyieldable() then
		return pcall(fn, ...)
	end
	local args = table.pack(...)
	local caller = coroutine.running()
	local state = { done = false, waiting = false }
	task.spawn(function()
		local result = table.pack(pcall(fn, table.unpack(args, 1, args.n)))
		if state.done then
			return
		end
		state.done = true
		state.result = result
		if state.waiting then
			task.spawn(caller)
		end
	end)
	if state.done then
		return table.unpack(state.result, 1, state.result.n)
	end
	state.waiting = true
	local timer = task.delay(timeout, function()
		if state.done then
			return
		end
		state.done = true
		state.result = table.pack(false, "timed out after " .. timeout .. "s")
		task.spawn(caller)
	end)
	coroutine.yield()
	pcall(task.cancel, timer)
	return table.unpack(state.result, 1, state.result.n)
end

--[[Base64]]--
local base64

do
	local alphabet = buffer.fromstring("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/")

	local function encode(input)
		local length = #input
		if length == 0 then
			return ""
		end
		local source = buffer.fromstring(input)
		local output = buffer.create(((length + 2) // 3) * 4)
		local o = 0
		local whole = length - length % 3
		for i = 0, whole - 1, 3 do
			local v = buffer.readu8(source, i) * 65536 + buffer.readu8(source, i + 1) * 256 + buffer.readu8(source, i + 2)
			buffer.writeu8(output, o, buffer.readu8(alphabet, v // 262144))
			buffer.writeu8(output, o + 1, buffer.readu8(alphabet, v // 4096 % 64))
			buffer.writeu8(output, o + 2, buffer.readu8(alphabet, v // 64 % 64))
			buffer.writeu8(output, o + 3, buffer.readu8(alphabet, v % 64))
			o += 4
		end
		local rest = length - whole
		if rest == 1 then
			local v = buffer.readu8(source, whole) * 65536
			buffer.writeu8(output, o, buffer.readu8(alphabet, v // 262144))
			buffer.writeu8(output, o + 1, buffer.readu8(alphabet, v // 4096 % 64))
			buffer.writeu8(output, o + 2, 61)
			buffer.writeu8(output, o + 3, 61)
		elseif rest == 2 then
			local v = buffer.readu8(source, whole) * 65536 + buffer.readu8(source, whole + 1) * 256
			buffer.writeu8(output, o, buffer.readu8(alphabet, v // 262144))
			buffer.writeu8(output, o + 1, buffer.readu8(alphabet, v // 4096 % 64))
			buffer.writeu8(output, o + 2, buffer.readu8(alphabet, v // 64 % 64))
			buffer.writeu8(output, o + 3, 61)
		end
		return buffer.tostring(output)
	end

	local function verified(fn)
		local ok, result = pcall(function()
			return fn("\1\0\0\0\1") == "AQAAAAE=" and fn("ab") == "YWI=" and fn("abc") == "YWJj" and fn("\255\254") == "//4="
		end)
		return ok and result
	end

	local candidates = { encode }
	pcall(function()
		local EncodingService = game:GetService("EncodingService")
		local native = function(input)
			if input == "" then
				return ""
			end
			return buffer.tostring(EncodingService:Base64Encode(buffer.fromstring(input)))
		end
		if verified(native) then
			table.insert(candidates, native)
		end
	end)
	if Env.base64encode then
		local executor = Env.base64encode
		local wrapped = function(input)
			if input == "" then
				return ""
			end
			return executor(input)
		end
		if verified(wrapped) then
			table.insert(candidates, wrapped)
		end
	end

	base64 = encode
	if #candidates > 1 then
		local sample = string.rep("\0\1\2\3aether\255\128", 400)
		local best = math.huge
		for _, fn in candidates do
			local started = os.clock()
			local ok = pcall(function()
				for _ = 1, 12 do
					fn(sample)
				end
			end)
			local spent = os.clock() - started
			if ok and spent < best then
				best = spent
				base64 = fn
			end
		end
	end
end

--[[Bytes]]--
local function newBytes(size)
	return { b = buffer.create(size or 64), n = 0 }
end

local function reserve(w, count)
	local need = w.n + count
	local size = buffer.len(w.b)
	if need > size then
		local grown = buffer.create(math.max(need, size * 2))
		buffer.copy(grown, 0, w.b, 0, w.n)
		w.b = grown
	end
end

local function putU8(w, v)
	reserve(w, 1)
	buffer.writeu8(w.b, w.n, v)
	w.n += 1
end

local function putU16(w, v)
	reserve(w, 2)
	buffer.writeu16(w.b, w.n, v)
	w.n += 2
end

local function putU32(w, v)
	reserve(w, 4)
	buffer.writeu32(w.b, w.n, v)
	w.n += 4
end

local function putI32(w, v)
	reserve(w, 4)
	buffer.writei32(w.b, w.n, v)
	w.n += 4
end

local function putF32(w, v)
	reserve(w, 4)
	buffer.writef32(w.b, w.n, v)
	w.n += 4
end

local function putF64(w, v)
	reserve(w, 8)
	buffer.writef64(w.b, w.n, v)
	w.n += 8
end

local function putRaw(w, s)
	local length = #s
	reserve(w, length)
	buffer.writestring(w.b, w.n, s)
	w.n += length
end

local function putString(w, s)
	putU32(w, #s)
	putRaw(w, s)
end

local function bytesOf(w)
	return buffer.readstring(w.b, 0, w.n)
end

--[[Attributes]]--
local ATTRIBUTE_IDS = {
	string = 0x02,
	boolean = 0x03,
	number = 0x06,
	UDim = 0x09,
	UDim2 = 0x0A,
	BrickColor = 0x0E,
	Color3 = 0x0F,
	Vector2 = 0x10,
	Vector3 = 0x11,
	CFrame = 0x14,
	EnumItem = 0x15,
	NumberSequence = 0x17,
	ColorSequence = 0x19,
	NumberRange = 0x1B,
	Rect = 0x1C,
	Font = 0x21,
}

local ATTRIBUTE_WRITERS = {
	string = function(w, v)
		putString(w, v)
	end,
	boolean = function(w, v)
		putU8(w, v and 1 or 0)
	end,
	number = function(w, v)
		putF64(w, v)
	end,
	UDim = function(w, v)
		putF32(w, v.Scale)
		putI32(w, v.Offset)
	end,
	UDim2 = function(w, v)
		putF32(w, v.X.Scale)
		putI32(w, v.X.Offset)
		putF32(w, v.Y.Scale)
		putI32(w, v.Y.Offset)
	end,
	BrickColor = function(w, v)
		putU32(w, v.Number)
	end,
	Color3 = function(w, v)
		putF32(w, v.R)
		putF32(w, v.G)
		putF32(w, v.B)
	end,
	Vector2 = function(w, v)
		putF32(w, v.X)
		putF32(w, v.Y)
	end,
	Vector3 = function(w, v)
		putF32(w, v.X)
		putF32(w, v.Y)
		putF32(w, v.Z)
	end,
	CFrame = function(w, v)
		local components = { v:GetComponents() }
		putF32(w, components[1])
		putF32(w, components[2])
		putF32(w, components[3])
		putU8(w, 0)
		for i = 4, 12 do
			putF32(w, components[i])
		end
	end,
	EnumItem = function(w, v)
		putString(w, tostring(v.EnumType))
		putU32(w, v.Value)
	end,
	NumberSequence = function(w, v)
		local keypoints = v.Keypoints
		putU32(w, #keypoints)
		for _, keypoint in keypoints do
			putF32(w, keypoint.Envelope)
			putF32(w, keypoint.Time)
			putF32(w, keypoint.Value)
		end
	end,
	ColorSequence = function(w, v)
		local keypoints = v.Keypoints
		putU32(w, #keypoints)
		for _, keypoint in keypoints do
			putF32(w, 0)
			putF32(w, keypoint.Time)
			putF32(w, keypoint.Value.R)
			putF32(w, keypoint.Value.G)
			putF32(w, keypoint.Value.B)
		end
	end,
	NumberRange = function(w, v)
		putF32(w, v.Min)
		putF32(w, v.Max)
	end,
	Rect = function(w, v)
		putF32(w, v.Min.X)
		putF32(w, v.Min.Y)
		putF32(w, v.Max.X)
		putF32(w, v.Max.Y)
	end,
	Font = function(w, v)
		local okWeight, weight = pcall(index, v, "Weight")
		local okStyle, style = pcall(index, v, "Style")
		putU16(w, okWeight and weight and weight.Value or 400)
		putU8(w, okStyle and style and style.Value or 0)
		putString(w, v.Family)
		putString(w, "")
	end,
}

local function serializeAttributes(attributes, emptyValue)
	local names = {}
	for name, value in attributes do
		if type(name) == "string" and ATTRIBUTE_IDS[typeof(value)] then
			table.insert(names, name)
		end
	end
	if #names == 0 then
		return emptyValue
	end
	table.sort(names)
	local w = newBytes(32 + #names * 32)
	putU32(w, #names)
	for _, name in names do
		local value = attributes[name]
		local kind = typeof(value)
		putString(w, name)
		putU8(w, ATTRIBUTE_IDS[kind])
		ATTRIBUTE_WRITERS[kind](w, value)
	end
	return bytesOf(w)
end

--[[Computed]]--
local TERRAIN_MATERIALS = {
	"Grass", "Slate", "Concrete", "Brick", "Sand", "WoodPlanks", "Rock", "Glacier", "Snow", "Sandstone", "Mud",
	"Basalt", "Ground", "CrackedLava", "Asphalt", "Cobblestone", "Ice", "LeafyGrass", "Salt", "Limestone", "Pavement",
}

local function readAttributes(inst)
	return serializeAttributes(inst:GetAttributes(), "")
end

local function readTags(inst)
	local tags = CollectionService:GetTags(inst)
	if #tags == 0 then
		return ""
	end
	return table.concat(tags, "\0")
end

local function readCollisionGroups()
	local groups = game:GetService("PhysicsService"):GetRegisteredCollisionGroups()
	local w = newBytes(16 + #groups * 24)
	putU8(w, 1)
	putU8(w, #groups)
	for i, group in groups do
		local name = group.name or group.Name or ""
		local mask = tonumber(group.mask or group.Mask) or -1
		if mask >= 2147483648 then
			mask -= 4294967296
		end
		putU8(w, tonumber(group.id or group.Id) or (i - 1))
		putU8(w, 4)
		putI32(w, mask)
		putU8(w, #name)
		putRaw(w, name)
	end
	return bytesOf(w)
end

local function readMaterialColors(terrain)
	local w = newBytes(6 + #TERRAIN_MATERIALS * 3)
	for _ = 1, 6 do
		putU8(w, 0)
	end
	for _, material in TERRAIN_MATERIALS do
		local color = terrain:GetMaterialColor(Enum.Material[material])
		putU8(w, math.clamp(math.floor(color.R * 255 + 0.5), 0, 255))
		putU8(w, math.clamp(math.floor(color.G * 255 + 0.5), 0, 255))
		putU8(w, math.clamp(math.floor(color.B * 255 + 0.5), 0, 255))
	end
	return bytesOf(w)
end

local function readPathPoints(path)
	local points = path:GetControlPoints()
	local w = newBytes(4 + #points * 49)
	putU32(w, #points)
	for _, point in points do
		putU8(w, 0x23)
		for _, udim2 in { point.Position, point.LeftTangent, point.RightTangent } do
			putF32(w, udim2.X.Scale)
			putI32(w, udim2.X.Offset)
			putF32(w, udim2.Y.Scale)
			putI32(w, udim2.Y.Offset)
		end
	end
	return bytesOf(w)
end

--[[Fixes]]--
local FIXES = {}

local function addFix(class, name, read, last)
	FIXES[name] = FIXES[name] or {}
	table.insert(FIXES[name], { class = class, read = read, last = last })
end

local function alias(class, name, target)
	addFix(class, name, function(inst)
		return inst[target]
	end)
end

addFix("Instance", "AttributesSerialize", readAttributes)
addFix("Instance", "Tags", readTags)
addFix("Workspace", "CollisionGroupData", readCollisionGroups)
addFix("Terrain", "MaterialColors", readMaterialColors)
addFix("Model", "ScaleFactor", function(inst)
	return inst:GetScale()
end)
addFix("LocalizationTable", "Contents", function(inst)
	return inst:GetContents()
end)
addFix("StyleRule", "PropertiesSerialize", function(inst)
	return serializeAttributes(inst:GetProperties(), "\0\0\0\0")
end)
addFix("StyleQuery", "ConditionsSerialize", function(inst)
	return serializeAttributes(inst:GetConditions(), "\0\0\0\0")
end)
addFix("Path2D", "PropertiesSerialize", readPathPoints, true)
alias("Instance", "DefinesCapabilities", "Sandboxed")
alias("Model", "WorldPivotData", "WorldPivot")
alias("BasePart", "Color3uint8", "Color")
alias("BasePart", "size", "Size")
alias("BasePart", "MaterialVariantSerialized", "MaterialVariant")
alias("Part", "shape", "Shape")
alias("FormFactorPart", "formFactorRaw", "FormFactor")
alias("TrussPart", "style", "Style")
alias("MeshPart", "InitialSize", "MeshSize")
alias("PartOperation", "InitialSize", "MeshSize")
alias("TriangleMeshPart", "FluidFidelityInternal", "FluidFidelity")
alias("Fire", "heat_xml", "Heat")
alias("Fire", "size_xml", "Size")
alias("Smoke", "size_xml", "Size")
alias("Smoke", "opacity_xml", "Opacity")
alias("Smoke", "riseVelocity_xml", "RiseVelocity")
alias("Humanoid", "Health_XML", "Health")
alias("Sound", "xmlRead_MaxDistance_3", "RollOffMaxDistance")
alias("IntConstrainedValue", "value", "Value")
alias("DoubleConstrainedValue", "value", "Value")
alias("BallSocketConstraint", "MaxFrictionTorqueXml", "MaxFrictionTorque")
alias("WeldConstraint", "Part0Internal", "Part0")
alias("WeldConstraint", "Part1Internal", "Part1")
alias("StarterPlayer", "AvatarJointUpgrade_Serialized", "AvatarJointUpgrade")
alias("MaterialService", "Use2022MaterialsXml", "Use2022Materials")
alias("Players", "MaxPlayersInternal", "MaxPlayers")
alias("Players", "PreferredPlayersInternal", "PreferredPlayers")
alias("PackageLink", "PackageIdSerialize", "PackageId")
alias("PackageLink", "VersionIdSerialize", "VersionNumber")

--[[Api]]--
local Api = { classes = {}, inherited = {}, source = nil }

local PROPERTY_SKIP = {
	["Instance.UniqueId"] = true,
	["Instance.HistoryId"] = true,
	["LuaSourceContainer.ScriptGuid"] = true,
	["TriangleMeshPart.CollisionFidelity"] = true,
}

local PROPERTY_KEEP = {}

local FORCED_PROPERTIES = {
	{ "Instance", "AttributesSerialize", "BinaryString" },
	{ "Instance", "Tags", "BinaryString" },
	{ "Workspace", "CollisionGroupData", "BinaryString" },
	{ "Terrain", "MaterialColors", "BinaryString" },
}

local TRACKER = "https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/"

local function compactDump(raw)
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(decoded) ~= "table" or type(decoded.Classes) ~= "table" or #decoded.Classes == 0 then
		return nil
	end
	local compact = {}
	local hasSerialization = false
	for _, class in decoded.Classes do
		local flags = 0
		for _, tag in class.Tags or {} do
			if tag == "NotCreatable" then
				flags += 1
			elseif tag == "Service" then
				flags += 2
			end
		end
		local properties = {}
		for _, member in class.Members or {} do
			if member.MemberType ~= "Property" then
				continue
			end
			local serialization = member.Serialization
			if type(serialization) == "table" then
				hasSerialization = true
			end
			local key = class.Name .. "." .. member.Name
			if PROPERTY_SKIP[key] then
				continue
			end
			if not (PROPERTY_KEEP[key] or (type(serialization) == "table" and serialization.CanSave and serialization.CanLoad)) then
				continue
			end
			local hidden, preferred = 0, ""
			for _, tag in member.Tags or {} do
				if tag == "NotScriptable" then
					hidden = 1
				elseif type(tag) == "table" and type(tag.PreferredDescriptorName) == "string" then
					preferred = tag.PreferredDescriptorName
				end
			end
			local valueType = member.ValueType or {}
			table.insert(properties, { member.Name, valueType.Name or "", valueType.Category or "", hidden, preferred })
		end
		compact[class.Name] = { class.Superclass or "", flags, properties }
	end
	if not hasSerialization or not compact.Instance then
		return nil
	end
	return compact
end

function Api.isA(className, baseName)
	local class = Api.classes[className]
	while class do
		if class.Name == baseName then
			return true
		end
		class = Api.classes[class.Superclass]
	end
	return false
end

local function newProperty(name, valueType, category, hidden, preferred, owner)
	return {
		Name = name,
		Type = valueType,
		Category = category,
		Hidden = hidden,
		Preferred = preferred,
		Owner = owner,
		fixFails = 0,
		directFails = 0,
		hiddenFails = 0,
	}
end

function Api.build(compact)
	local classes = {}
	for name, data in compact do
		local own = {}
		for i, p in data[3] do
			own[i] = newProperty(p[1], p[2], p[3], p[4] == 1, p[5] ~= "" and p[5] or nil, name)
		end
		classes[name] = {
			Name = name,
			Superclass = data[1],
			NotCreatable = data[2] % 2 == 1,
			Service = data[2] >= 2,
			Own = own,
		}
	end
	Api.classes = classes
	table.clear(Api.inherited)

	for _, forced in FORCED_PROPERTIES do
		local class = classes[forced[1]]
		if class then
			local exists = false
			for _, prop in Api.propsOf(forced[1]) do
				if prop.Name == forced[2] then
					exists = true
					break
				end
			end
			if not exists then
				table.insert(class.Own, newProperty(forced[2], forced[3], "Primitive", true, nil, forced[1]))
			end
		end
	end
	table.clear(Api.inherited)

	for className, class in classes do
		for _, prop in class.Own do
			local fixes = FIXES[prop.Name]
			if fixes then
				for _, entry in fixes do
					if Api.isA(className, entry.class) or Api.isA(entry.class, className) then
						prop.Fix = entry
						break
					end
				end
			end
		end
	end
end

function Api.propsOf(className)
	local cached = Api.inherited[className]
	if cached then
		return cached
	end
	local list, seen = {}, {}
	local class = Api.classes[className]
	while class do
		for _, prop in class.Own do
			if not seen[prop.Name] then
				seen[prop.Name] = true
				table.insert(list, prop)
			end
		end
		class = Api.classes[class.Superclass]
	end
	Api.inherited[className] = list
	return list
end

function Api.load(setStatus)
	local clientVersion = "unknown"
	pcall(function()
		clientVersion = version()
	end)
	local cacheFile = DATA_FOLDER .. "/api2-" .. string.gsub(clientVersion, "[^%w%.]", "") .. ".json"

	if Env.isfile and Env.readfile then
		local ok, raw = pcall(function()
			return Env.isfile(cacheFile) and Env.readfile(cacheFile)
		end)
		if ok and type(raw) == "string" and raw ~= "" then
			local okDecode, compact = pcall(HttpService.JSONDecode, HttpService, raw)
			if okDecode and type(compact) == "table" and compact.Instance then
				Api.build(compact)
				Api.source = "cache"
				return true
			end
		end
	end

	setStatus("Downloading API dump")
	local sources = {}
	local minor = string.match(clientVersion, "^%d+%.(%d+)")
	if minor then
		local history = httpGet("https://setup.rbxcdn.com/DeployHistory.txt")
		if history then
			local lines = string.split(history, "\n")
			for i = #lines, 1, -1 do
				local line = lines[i]
				local hash = string.match(line, "Studio64 (version%-%x+)")
				if hash and string.match(line, "file version: %d+, (%d+),") == minor then
					table.insert(sources, "https://setup.rbxcdn.com/" .. hash .. "-Full-API-Dump.json")
					table.insert(sources, "https://setup.rbxcdn.com/" .. hash .. "-API-Dump.json")
					break
				end
			end
		end
	end
	table.insert(sources, TRACKER .. "Full-API-Dump.json")
	table.insert(sources, TRACKER .. "API-Dump.json")

	for _, url in sources do
		local raw = httpGet(url)
		local compact = raw and compactDump(raw)
		if compact then
			Api.build(compact)
			Api.source = url
			if Env.writefile then
				pcall(function()
					if Env.makefolder and not (Env.isfolder and Env.isfolder(DATA_FOLDER)) then
						Env.makefolder(DATA_FOLDER)
					end
					Env.writefile(cacheFile, HttpService:JSONEncode(compact))
				end)
			end
			return true
		end
	end
	return false
end

--[[Reading]]--
local VALUE_TYPEOF = {
	bool = "boolean",
	int = "number",
	int64 = "number",
	float = "number",
	double = "number",
	string = "string",
	ProtectedString = "string",
	BinaryString = "string",
	SharedString = "string",
	ContentId = "string",
	Content = "Content",
	Vector2 = "Vector2",
	Vector3 = "Vector3",
	Vector2int16 = "Vector2int16",
	Vector3int16 = "Vector3int16",
	CFrame = "CFrame",
	OptionalCoordinateFrame = "CFrame",
	Color3 = "Color3",
	Color3uint8 = "Color3",
	BrickColor = "BrickColor",
	UDim = "UDim",
	UDim2 = "UDim2",
	Rect = "Rect",
	NumberRange = "NumberRange",
	NumberSequence = "NumberSequence",
	ColorSequence = "ColorSequence",
	PhysicalProperties = "PhysicalProperties",
	Ray = "Ray",
	Faces = "Faces",
	Axes = "Axes",
	Font = "Font",
	SecurityCapabilities = "SecurityCapabilities",
}

local NILLABLE = { OptionalCoordinateFrame = true, PhysicalProperties = true }

local function typeMatches(prop, value)
	if value == nil then
		return prop.Category == "Class" or NILLABLE[prop.Type] == true
	end
	local kind = typeof(value)
	if prop.Category == "Enum" then
		return kind == "EnumItem" or kind == "number"
	elseif prop.Category == "Class" then
		return kind == "Instance"
	end
	local expected = VALUE_TYPEOF[prop.Type]
	if not expected or expected == kind then
		return true
	end
	return kind == "buffer" and expected == "string"
end

local function readProperty(ctx, inst, prop, quiet)
	local fix = prop.Fix
	if fix and not fix.last and not prop.fixDead then
		local ok, value = pcall(fix.read, inst)
		if ok then
			return value
		end
		if not quiet then
			prop.fixFails += 1
			prop.fixDead = prop.fixFails > 4
		end
	end

	if not prop.Hidden and not prop.directDead then
		local ok, value = pcall(index, inst, prop.Name)
		if ok then
			return value
		end
		if not quiet then
			prop.directFails += 1
			prop.directDead = prop.directFails > 4
		end
	end

	local hidden = ctx.hidden
	if hidden and not prop.hiddenDead and not (prop.Category == "Class" and ctx.noHiddenRefs) then
		local ok, value = pcall(hidden, inst, prop.Name)
		if ok and typeMatches(prop, value) then
			if type(value) == "buffer" then
				value = buffer.tostring(value)
			end
			return value
		end
		if not quiet then
			prop.hiddenFails += 1
			prop.hiddenDead = prop.hiddenFails > 8
		end
	end

	if prop.Preferred then
		local ok, value = pcall(index, inst, prop.Preferred)
		if ok then
			return value
		end
	end

	if fix and fix.last then
		local ok, value = pcall(fix.read, inst)
		if ok then
			return value
		end
	end

	if ctx.ugc then
		local ok, value = pcall(ctx.ugc.GetPropertyValue, ctx.ugc, inst, prop.Name)
		if ok and value ~= nil and typeMatches(prop, value) then
			return value
		end
	end

	return NONE
end

local function defaultValue(ctx, className, prop)
	local entry = ctx.defaults[className]
	if entry == nil then
		entry = false
		local class = Api.classes[className]
		if class and not class.NotCreatable and not class.Service then
			local ok, inst = pcall(Instance.new, className)
			if ok then
				entry = { inst = inst, values = {} }
			end
		end
		ctx.defaults[className] = entry
	end
	if not entry then
		return NONE
	end
	local value = entry.values[prop]
	if value == nil then
		value = readProperty(ctx, entry.inst, prop, true)
		if value == nil then
			value = NIL
		end
		entry.values[prop] = value
	end
	return value
end

--[[Xml]]--
local ENTITIES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;" }
for code = 1, 31 do
	if code ~= 9 and code ~= 10 then
		ENTITIES[string.char(code)] = "&#" .. code .. ";"
	end
end

local function xmlText(s)
	if string.find(s, "\0", 1, true) then
		s = string.gsub(s, "\0", "")
	end
	if string.find(s, "[\1-\8\11-\31]") then
		return (string.gsub(s, '[&<>"\1-\8\11-\31]', ENTITIES))
	end
	if string.find(s, "[&<>]") then
		return "<![CDATA[" .. (string.gsub(s, "%]%]>", "]]]]><![CDATA[>")) .. "]]>"
	end
	return s
end

local function xmlAttribute(s)
	return (string.gsub(string.gsub(s, "\0", ""), '[&<>"\1-\8\11-\31]', ENTITIES))
end

local function f32(n)
	if n ~= n then
		return "NAN"
	elseif n == math.huge then
		return "INF"
	elseif n == -math.huge then
		return "-INF"
	end
	return string.format("%.9g", n)
end

local function f64(n)
	if n ~= n then
		return "NAN"
	elseif n == math.huge then
		return "INF"
	elseif n == -math.huge then
		return "-INF"
	end
	return tostring(n)
end

local function int(n)
	if n ~= n or n == math.huge or n == -math.huge then
		return "0"
	end
	return string.format("%d", n // 1)
end

local function xyz(x, y, z, fmt)
	local text = "<X>" .. fmt(x) .. "</X><Y>" .. fmt(y) .. "</Y>"
	if z then
		text ..= "<Z>" .. fmt(z) .. "</Z>"
	end
	return text
end

local function cframeText(v)
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = v:GetComponents()
	return xyz(x, y, z, f32)
		.. "<R00>" .. f32(r00) .. "</R00><R01>" .. f32(r01) .. "</R01><R02>" .. f32(r02)
		.. "</R02><R10>" .. f32(r10) .. "</R10><R11>" .. f32(r11) .. "</R11><R12>" .. f32(r12)
		.. "</R12><R20>" .. f32(r20) .. "</R20><R21>" .. f32(r21) .. "</R21><R22>" .. f32(r22) .. "</R22>"
end

local function udimText(scaleTag, offsetTag, v)
	return "<" .. scaleTag .. ">" .. f32(v.Scale) .. "</" .. scaleTag .. "><" .. offsetTag .. ">" .. int(v.Offset) .. "</" .. offsetTag .. ">"
end

local function anonymize(ctx, s)
	local anon = ctx.anon
	if not anon then
		return s
	end
	s = string.gsub(s, anon.idPattern, anon.id)
	return (string.gsub(s, anon.namePattern, anon.name))
end

local ENCODERS = {
	bool = function(v)
		return "bool", v and "true" or "false"
	end,
	int = function(v)
		return "int", int(v)
	end,
	int64 = function(v)
		return "int64", int(v)
	end,
	float = function(v)
		return "float", f32(v)
	end,
	double = function(v)
		return "double", f64(v)
	end,
	string = function(v, ctx)
		return "string", xmlText(anonymize(ctx, v))
	end,
	ProtectedString = function(v)
		return "ProtectedString", xmlText(v)
	end,
	BinaryString = function(v)
		return "BinaryString", v == "" and "" or base64(v)
	end,
	SharedString = function(v, ctx)
		return "SharedString", ctx.shareString(v)
	end,
	ContentId = function(v)
		if v == "" then
			return "Content", "<null></null>"
		end
		return "Content", "<url>" .. xmlText(v) .. "</url>"
	end,
	Content = function(v)
		local sourceType = v.SourceType
		if sourceType == Enum.ContentSourceType.None then
			return "Content", "<null></null>"
		elseif sourceType == Enum.ContentSourceType.Uri then
			return "Content", "<uri>" .. xmlText(v.Uri) .. "</uri>"
		end
		return nil
	end,
	Vector2 = function(v)
		return "Vector2", xyz(v.X, v.Y, nil, f32)
	end,
	Vector3 = function(v)
		return "Vector3", xyz(v.X, v.Y, v.Z, f32)
	end,
	Vector2int16 = function(v)
		return "Vector2int16", xyz(v.X, v.Y, nil, int)
	end,
	Vector3int16 = function(v)
		return "Vector3int16", xyz(v.X, v.Y, v.Z, int)
	end,
	CFrame = function(v)
		return "CoordinateFrame", cframeText(v)
	end,
	OptionalCoordinateFrame = function(v)
		if v == nil then
			return nil
		end
		return "OptionalCoordinateFrame", "<CFrame>" .. cframeText(v) .. "</CFrame>"
	end,
	Color3 = function(v)
		return "Color3", "<R>" .. f32(v.R) .. "</R><G>" .. f32(v.G) .. "</G><B>" .. f32(v.B) .. "</B>"
	end,
	Color3uint8 = function(v)
		local r = math.clamp(math.floor(v.R * 255 + 0.5), 0, 255)
		local g = math.clamp(math.floor(v.G * 255 + 0.5), 0, 255)
		local b = math.clamp(math.floor(v.B * 255 + 0.5), 0, 255)
		return "Color3uint8", int(4278190080 + r * 65536 + g * 256 + b)
	end,
	BrickColor = function(v)
		return "BrickColor", int(v.Number)
	end,
	UDim = function(v)
		return "UDim", udimText("S", "O", v)
	end,
	UDim2 = function(v)
		return "UDim2", udimText("XS", "XO", v.X) .. udimText("YS", "YO", v.Y)
	end,
	Rect = function(v)
		return "Rect2D", "<min>" .. xyz(v.Min.X, v.Min.Y, nil, f32) .. "</min><max>" .. xyz(v.Max.X, v.Max.Y, nil, f32) .. "</max>"
	end,
	NumberRange = function(v)
		return "NumberRange", f32(v.Min) .. " " .. f32(v.Max) .. " "
	end,
	NumberSequence = function(v)
		local parts = {}
		for _, keypoint in v.Keypoints do
			table.insert(parts, f32(keypoint.Time) .. " " .. f32(keypoint.Value) .. " " .. f32(keypoint.Envelope) .. " ")
		end
		return "NumberSequence", table.concat(parts)
	end,
	ColorSequence = function(v)
		local parts = {}
		for _, keypoint in v.Keypoints do
			local c = keypoint.Value
			table.insert(parts, f32(keypoint.Time) .. " " .. f32(c.R) .. " " .. f32(c.G) .. " " .. f32(c.B) .. " 0 ")
		end
		return "ColorSequence", table.concat(parts)
	end,
	PhysicalProperties = function(v)
		if v == nil then
			return "PhysicalProperties", "<CustomPhysics>false</CustomPhysics>"
		end
		local text = "<CustomPhysics>true</CustomPhysics><Density>" .. f32(v.Density) .. "</Density><Friction>" .. f32(v.Friction)
			.. "</Friction><Elasticity>" .. f32(v.Elasticity) .. "</Elasticity><FrictionWeight>" .. f32(v.FrictionWeight)
			.. "</FrictionWeight><ElasticityWeight>" .. f32(v.ElasticityWeight) .. "</ElasticityWeight>"
		local ok, absorption = pcall(index, v, "AcousticAbsorption")
		if ok and type(absorption) == "number" then
			text ..= "<AcousticAbsorption>" .. f32(absorption) .. "</AcousticAbsorption>"
		end
		return "PhysicalProperties", text
	end,
	Ray = function(v)
		local o, d = v.Origin, v.Direction
		return "Ray", "<origin>" .. xyz(o.X, o.Y, o.Z, f32) .. "</origin><direction>" .. xyz(d.X, d.Y, d.Z, f32) .. "</direction>"
	end,
	Faces = function(v)
		local bits = (v.Right and 1 or 0) + (v.Top and 2 or 0) + (v.Back and 4 or 0) + (v.Left and 8 or 0) + (v.Bottom and 16 or 0) + (v.Front and 32 or 0)
		return "Faces", "<faces>" .. bits .. "</faces>"
	end,
	Axes = function(v)
		local bits = (v.X and 1 or 0) + (v.Y and 2 or 0) + (v.Z and 4 or 0)
		return "Axes", "<axes>" .. bits .. "</axes>"
	end,
	Font = function(v)
		local okWeight, weight = pcall(index, v, "Weight")
		local okStyle, style = pcall(index, v, "Style")
		return "Font", "<Family><url>" .. xmlText(v.Family) .. "</url></Family><Weight>"
			.. (okWeight and weight and weight.Value or 400) .. "</Weight><Style>"
			.. (okStyle and style and style.Name or "Normal") .. "</Style>"
	end,
}

local function encodeValue(ctx, prop, value)
	local category = prop.Category
	if category == "Class" then
		if value == nil then
			return "Ref", "null"
		end
		if typeof(value) ~= "Instance" then
			return nil
		end
		local ref = ctx.refs[value]
		if not ref or (ctx.converted[value] and prop.Type ~= "Instance") then
			return "Ref", "null"
		end
		return "Ref", ref
	elseif category == "Enum" then
		local kind = typeof(value)
		if kind == "EnumItem" then
			return "token", tostring(value.Value)
		elseif kind == "number" then
			return "token", int(value)
		end
		return nil
	end
	local encoder = ENCODERS[prop.Type]
	if not encoder then
		return nil
	end
	return encoder(value, ctx)
end

--[[Status]]--
local Status = {}

local function makeLabel(parent, text, font, color, position, frameSize, alignment)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextSize = 15
	label.Font = font
	label.TextColor3 = color
	label.Position = position
	label.Size = frameSize
	label.TextXAlignment = alignment or Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = parent
	return label
end

local function randomName()
	local chars = table.create(16)
	for i = 1, 16 do
		chars[i] = string.char(math.random(97, 122))
	end
	return table.concat(chars)
end

function Status.create()
	local gui = Instance.new("ScreenGui")
	gui.Name = randomName()
	gui.IgnoreGuiInset = false
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2147483647
	pcall(function()
		gui.OnTopOfCoreBlur = true
	end)

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 6)
	bar.Size = UDim2.fromOffset(400, 30)
	bar.BackgroundColor3 = Color3.fromRGB(46, 46, 46)
	bar.BorderSizePixel = 0
	bar.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 3)
	corner.Parent = bar

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(24, 24, 24)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = bar

	makeLabel(bar, NAME, Enum.Font.SourceSansBold, Color3.fromRGB(232, 232, 232), UDim2.fromOffset(10, 0), UDim2.new(0, 50, 1, -2))
	local line = makeLabel(bar, "Starting", Enum.Font.SourceSans, Color3.fromRGB(178, 178, 178), UDim2.fromOffset(62, 0), UDim2.new(1, -120, 1, -2))
	local percent = makeLabel(bar, "", Enum.Font.SourceSans, Color3.fromRGB(130, 130, 130), UDim2.new(1, -52, 0, 0), UDim2.new(0, 42, 1, -2), Enum.TextXAlignment.Right)

	local fill = Instance.new("Frame")
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.new(0, 0, 0, 2)
	fill.BackgroundColor3 = Color3.fromRGB(0, 162, 255)
	fill.BorderSizePixel = 0
	fill.Parent = bar

	local parented = false
	if Env.gethui then
		parented = pcall(function()
			gui.Parent = Env.gethui()
		end)
	end
	if not parented and Env.protectgui then
		pcall(Env.protectgui, gui)
	end
	if not parented then
		parented = pcall(function()
			gui.Parent = game:GetService("CoreGui")
		end)
	end
	if not parented then
		local player = Players.LocalPlayer
		parented = player ~= nil and pcall(function()
			gui.Parent = player:WaitForChild("PlayerGui", 5)
		end)
	end
	if not parented then
		gui:Destroy()
		return nil
	end

	return { gui = gui, line = line, percent = percent, fill = fill }
end

function Status.set(status, text, progress)
	if not status then
		return
	end
	status.line.Text = text
	if progress then
		progress = math.clamp(progress, 0, 1)
		status.fill.Size = UDim2.new(progress, 0, 0, 2)
		status.percent.Text = math.floor(progress * 100) .. "%"
	else
		status.percent.Text = ""
	end
end

function Status.finish(status, ok, text)
	if not status then
		return
	end
	status.line.Text = text
	status.percent.Text = ""
	status.fill.Size = UDim2.new(1, 0, 0, 2)
	status.fill.BackgroundColor3 = ok and Color3.fromRGB(80, 190, 100) or Color3.fromRGB(220, 70, 70)
	task.delay(ok and 6 or 10, function()
		status.gui:Destroy()
	end)
end

--[[Decompiler]]--
local function loadModule(url)
	if not Env.loadstring then
		return nil
	end
	local source = httpGet(url)
	if not source then
		return nil
	end
	local ok, chunk = pcall(Env.loadstring, source)
	if not ok or type(chunk) ~= "function" then
		return nil
	end
	local okRun, result = pcall(chunk)
	return okRun and result or nil
end

local function resolveDecompiler(option, timeLimit)
	local module = option
	if type(option) == "string" and option ~= "" then
		module = loadModule(option)
	end
	if module == nil then
		module = genv.AetherDecompiler
	end
	if module == nil and DEFAULT_DECOMPILER_URL ~= "" then
		module = loadModule(DEFAULT_DECOMPILER_URL)
		if type(module) == "table" and type(module.decompile) == "function" then
			genv.AetherDecompiler = module -- the next save (and Dex) reuse it instead of downloading it again
		end
	end
	if type(module) == "table" and type(module.decompile) == "function" then
		local decompileBytecode = module.decompile
		local name = "Aether Decompiler v" .. tostring(module.Version or "?") .. (module.Build and " (build " .. tostring(module.Build) .. ")" or "")
		-- a decompiler that runs elsewhere (e.g. on a server) sets Remote = true, so several scripts are sent at once
		return function(bytecode, inst)
			-- header: "-- Decompiled with Aether Decompiler v... (build ...)" and the Discord link
			return decompileBytecode(bytecode, { header = true, cache = false, timeLimit = timeLimit, scriptName = inst.Name })
		end, name, true, module.Remote == true
	end
	if type(option) == "function" then
		return function(_, inst)
			return option(inst)
		end, "custom", false
	end
	if Env.decompile then
		local executorDecompile = Env.decompile
		return function(_, inst)
			return executorDecompile(inst)
		end, "executor", false
	end
	return nil, "none", true
end

--[[Options]]--
local DEFAULTS = {
	FileName = false,
	Folder = "",
	Mode = "optimized",
	Object = false,
	IsModel = "auto",
	ExtraInstances = {},
	Decompile = true,
	Decompiler = false,
	DecompileThreads = 16, -- scripts in flight at once with a remote decompiler (the server queues the rest)
	DecompileTimeout = 15,
	DecompileIgnore = {},
	SaveBytecode = false,
	ScriptCache = true,
	IgnoreDefaultProperties = true,
	IgnoreList = { "CoreGui", "CorePackages", "RobloxPluginGuiService", "RobloxReplicatedStorage" },
	IgnoreProperties = {},
	SaveNotArchivable = true,
	RemovePlayerCharacters = true,
	IsolateLocalPlayer = false,
	PlayerGui = true,
	SavePlayer = true,
	SavePlayerIn = "ServerStorage",
	IsolatePlayers = false,
	NilInstances = false,
	SkipDefaultPlayerScripts = true,
	SkipDefaultChat = true,
	Unions = "auto",
	SharedStrings = "auto",
	HiddenProperties = true,
	HiddenRefs = true,
	UGCFallback = "auto",
	CollisionFidelity = "Default",
	CollisionData = true,
	AntiIdle = true,
	SafeMode = false,
	ShowStatus = true,
	Callback = false,
	StreamWrite = "auto",
	AvoidOverwrite = true,
	Anonymous = false,
	Info = false,
	Debug = false,
}

local ALIASES = {
	noscripts = { "Decompile", function(v) return not v end },
	timeout = { "DecompileTimeout" },
	filepath = { "FileName" },
	instancesblacklist = { "IgnoreList" },
	ignoredefaultprops = { "IgnoreDefaultProperties" },
	ignorenotarchivable = { "SaveNotArchivable" },
	ignorearchivable = { "SaveNotArchivable" },
	saveplayers = { "IsolatePlayers" },
	isolateplayergui = { "IsolateLocalPlayer" },
	treatunionsasparts = { "Unions", function(v) return v and "parts" or "auto" end },
	ignoresharedstrings = { "SharedStrings", function(v) return not v end },
	ignorespecialproperties = { "HiddenProperties", function(v) return not v end },
	savecallback = { "Callback" },
	readme = { "Info" },
	saveplayerto = { "SavePlayerIn" },
}

local CANONICAL = {}
for key in DEFAULTS do
	CANONICAL[string.lower(key)] = key
end

local function readOptions(a, b)
	local options = {}
	for key, value in DEFAULTS do
		options[key] = type(value) == "table" and table.clone(value) or value
	end

	local user
	if typeof(a) == "Instance" then
		user = type(b) == "table" and b or {}
		if a == game then
			options.Mode = "full"
		else
			options.Object = a
		end
	elseif type(a) == "table" and typeof(a[1]) == "Instance" then
		user = type(b) == "table" and b or {}
		options.ExtraInstances = table.clone(a)
		options.Mode = "none"
		options.IsModel = true
	else
		user = type(a) == "table" and a or (type(b) == "table" and b) or {}
	end

	for key, value in user do
		if type(key) ~= "string" then
			continue
		end
		local lower = string.lower(key)
		local canonical = CANONICAL[lower]
		if canonical then
			options[canonical] = value
		else
			local aliasEntry = ALIASES[lower]
			if aliasEntry then
				options[aliasEntry[1]] = aliasEntry[2] and aliasEntry[2](value) or value
			end
		end
	end

	if options.Object == game then
		options.Object = false
		options.Mode = "full"
	end
	if options.IsModel == "auto" then
		options.IsModel = options.Object ~= false
	end
	if type(options.Mode) == "string" then
		options.Mode = string.lower(options.Mode)
	end
	return options
end

--[[Collect]]--
local COLLISION_SHARED = { PhysicalConfigData = true, MeshData2 = true, ChildData2 = true }

local SCRIPT_CLASSES = { LocalScript = true, ModuleScript = true, Script = true }
local UNION_CLASSES = { UnionOperation = true, IntersectOperation = true }
local ALWAYS_SKIP = { TouchTransmitter = true }

local DEFAULT_PLAYER_SCRIPTS = {
	PlayerModule = "ModuleScript",
	PlayerScriptsLoader = "LocalScript",
	RbxCharacterSounds = "LocalScript",
	ChatScript = "LocalScript",
	BubbleChat = "LocalScript",
}

-- what SavePlayer = true (the default) saves; pass a table to pick, e.g. { PlayerGui = true, PlayerScripts = true },
-- or SavePlayer = false to leave the player out
local PLAYER_PARTS = { PlayerGui = true, PlayerScripts = true, Backpack = true, StarterGear = true, Character = true, Other = true }
local PLAYER_PART_CLASSES = { PlayerGui = true, PlayerScripts = true, Backpack = true, StarterGear = true }

local ROBLOX_PLAYER_GUIS = { TouchGui = true, Freecam = true, BubbleChat = true, Chat = true, ProximityPrompts = true }

local CONVERT = {
	Player = false,
	PlayerGui = "Folder",
	PlayerScripts = "Folder",
	PlayerMouse = false,
	InputObject = false,
	AnimationTrack = false,
	ScreenshotHud = false,
	StudioData = false,
	TextChatMessage = "Folder",
	TextSource = "Folder",
	Translator = "Folder",
	LodDataEntity = "Folder",
	LodDataService = "Folder",
	Dragger = "Folder",
	AdvancedDragger = "Folder",
	CloudLocalizationTable = "LocalizationTable",
	Platform = "Part",
	Status = "Model",
}

local OPTIMIZED_SERVICES = {
	"Workspace", "Players", "Lighting", "MaterialService", "ReplicatedFirst", "ReplicatedStorage", "ServerScriptService",
	"ServerStorage", "StarterGui", "StarterPack", "StarterPlayer", "Teams", "SoundService", "Chat", "TextChatService",
	"LocalizationService", "JointsService",
}

local NIL_HOLDERS = {
	{ "Attachment", "Part", "Attachments" },
	{ "Animator", "AnimationController", "Animators" },
	{ "BaseWrap", "MeshPart", "Wraps" },
}

local function tick(ctx)
	local now = os.clock()
	if now - ctx.lastYield > 0.025 then
		if ctx.onYield then
			ctx.onYield()
		end
		RunService.Heartbeat:Wait()
		ctx.lastYield = os.clock()
	end
end

local function newRef(ctx, key)
	ctx.refCount += 1
	local ref = "RBX" .. string.format("%X", ctx.refCount)
	ctx.refs[key] = ref
	return ref
end

local function virtualNode(ctx, className, name, extra)
	return { virtual = true, class = className, name = name, extra = extra, ref = newRef(ctx, {}), children = {} }
end

local function buildMatcher(list)
	local matcher = {}
	for key, value in list do
		if type(key) == "number" then
			if typeof(value) == "Instance" or type(value) == "string" then
				matcher[value] = true
			end
		elseif type(key) == "string" then
			if value == true then
				matcher[key] = true
			elseif value == false then
				matcher[key] = "self"
			elseif type(value) == "table" then
				local names = {}
				for _, name in value do
					names[name] = true
				end
				matcher[key] = names
			end
		elseif typeof(key) == "Instance" then
			matcher[key] = value == false and "self" or true
		end
	end
	return matcher
end

local function matches(matcher, inst, className)
	local direct = matcher[inst]
	if direct ~= nil then
		return direct
	end
	local byClass = matcher[className]
	if byClass == true or byClass == "self" then
		return byClass
	end
	if type(byClass) == "table" and byClass[inst.Name] then
		return true
	end
	return nil
end

local function isIgnored(ctx, inst, className)
	if ALWAYS_SKIP[className] or ctx.characters[inst] then
		return true
	end
	if matches(ctx.ignore, inst, className) then
		return true
	end
	if not ctx.options.SaveNotArchivable and not inst.Archivable then
		return true
	end
	if ctx.options.SkipDefaultPlayerScripts and DEFAULT_PLAYER_SCRIPTS[inst.Name] == className then
		local parent = inst.Parent
		if parent and (parent.ClassName == "StarterPlayerScripts" or parent.ClassName == "PlayerScripts") then
			return true
		end
	end
	return false
end

local function hasBytes(value)
	return (type(value) == "string" and #value > 0) or (type(value) == "buffer" and buffer.len(value) > 0)
end

local function unionHasData(ctx, inst)
	for _, name in { "AssetId", "MeshData", "ChildData", "MeshData2", "ChildData2" } do
		if (name == "MeshData2" or name == "ChildData2") and not ctx.sharedStrings and not ctx.collisionShared then
			continue
		end
		if ctx.hidden then
			local ok, value = pcall(ctx.hidden, inst, name)
			if ok and hasBytes(value) then
				return true
			end
		end
		if ctx.ugc then
			local ok, value = pcall(ctx.ugc.GetPropertyValue, ctx.ugc, inst, name)
			if ok and hasBytes(value) then
				return true
			end
		end
	end
	return false
end

local function resolveClass(ctx, inst, className)
	if UNION_CLASSES[className] then
		local mode = ctx.options.Unions
		if mode == "parts" or (mode == "auto" and not unionHasData(ctx, inst)) then
			ctx.stats.unionParts += 1
			return "Part", className
		end
		ctx.stats.unions += 1
		return className
	end
	local convert = ctx.convert[className]
	if convert ~= nil then
		if convert == false then
			return nil
		end
		return convert, className
	end
	if not Api.classes[className] then
		return "Folder", className
	end
	return className
end

local function collect(ctx, inst)
	tick(ctx)
	if ctx.refs[inst] then
		return nil
	end
	local className = inst.ClassName
	if isIgnored(ctx, inst, className) then
		return nil
	end
	local saveClass, originalClass = resolveClass(ctx, inst, className)
	if not saveClass then
		return nil
	end

	local node = { inst = inst, class = saveClass, originalClass = originalClass, ref = newRef(ctx, inst), children = {} }
	if originalClass then
		ctx.converted[inst] = true
	end
	ctx.found += 1

	local ignoreMatch = matches(ctx.decompileIgnore, inst, className)
	if SCRIPT_CLASSES[className] and saveClass == className then
		node.isScript = true
		node.skipDecompile = ctx.decompileIgnoring > 0 or ignoreMatch ~= nil
		table.insert(ctx.scripts, node)
	end

	local deep = ignoreMatch == true
	if deep then
		ctx.decompileIgnoring += 1
	end
	local ok, children = pcall(inst.GetChildren, inst)
	if ok then
		for _, child in children do
			local childNode = collect(ctx, child)
			if childNode then
				table.insert(node.children, childNode)
			end
		end
	end
	if deep then
		ctx.decompileIgnoring -= 1
	end
	return node
end

local function collectChildren(ctx, holder, inst)
	local ok, children = pcall(inst.GetChildren, inst)
	if not ok then
		return
	end
	for _, child in children do
		local node = collect(ctx, child)
		if node then
			table.insert(holder.children, node)
		end
	end
end

--[[Scripts]]--
local SERVER_NOTE = "-- Server-side script: its code never reaches the client, so it can't be saved."

local function scriptSource(ctx, node)
	local inst = node.inst
	if inst.ClassName == "Script" then
		local ok, context = pcall(index, inst, "RunContext")
		if not (ok and context == Enum.RunContext.Client) then
			ctx.stats.server += 1
			return SERVER_NOTE
		end
	end
	if node.skipDecompile then
		ctx.stats.skipped += 1
		return "-- Skipped by DecompileIgnore"
	end

	local bytecode
	if Env.getscriptbytecode then
		local ok, result = runWithTimeout(5, Env.getscriptbytecode, inst)
		if ok and type(result) == "string" then
			bytecode = result
		elseif ok and type(result) == "buffer" then
			bytecode = buffer.tostring(result)
		end
	end

	if not bytecode or bytecode == "" then
		local okSource, source = pcall(index, inst, "Source")
		if okSource and type(source) == "string" and source ~= "" then
			return source
		end
		if bytecode == "" then
			return "-- Empty script"
		end
		if not ctx.decompiler or ctx.needsBytecode ~= false then
			ctx.stats.failed += 1
			return "-- Could not read this script's bytecode"
		end
	end

	if bytecode and string.byte(bytecode, 1) == 0 then
		return "-- This script has a compile error:\n-- " .. string.gsub(string.sub(bytecode, 2), "\n", "\n-- ")
	end

	local prefix = ""
	if bytecode and ctx.options.SaveBytecode then
		prefix = "-- Bytecode (base64): " .. base64(bytecode) .. "\n\n"
	end

	if not ctx.options.Decompile then
		return prefix .. "-- Decompiling is turned off"
	end
	if not ctx.decompiler then
		return prefix .. "-- No decompiler available"
	end

	if bytecode then
		local cached = ctx.scriptCache[bytecode]
		if cached then
			ctx.stats.cached += 1
			return prefix .. cached
		end
	end

	local ok, output = runWithTimeout(ctx.options.DecompileTimeout + 5, ctx.decompiler, bytecode, inst)
	if not ok or type(output) ~= "string" or output == "" then
		ctx.stats.failed += 1
		output = "-- Decompile failed: " .. tostring(output)
		if bytecode and not ctx.options.SaveBytecode then
			output ..= "\n-- Bytecode (base64): " .. base64(bytecode)
		end
		return output
	end

	output = string.gsub(output, "\0", "\\0")
	ctx.stats.decompiled += 1
	if bytecode then
		ctx.scriptCache[bytecode] = output
	end
	return prefix .. output
end

--[[Writing]]--
-- Roblox keeps a legacy Id property and a newer *Content twin (MeshId/MeshContent, TextureID/TextureContent,
-- Image/ImageContent...). Studio refuses a file where both are written with different values, so only one is kept.
local function contentTwins(name)
	local base = string.match(name, "^(.-)Content$")
	if not base or base == "" then
		return nil
	end
	return { base .. "Id", base .. "ID", base }
end

local function isEmptyValue(value)
	if value == nil or value == "" or value == 0 then
		return true
	end
	if typeof(value) == "Content" then
		local ok, sourceType = pcall(function()
			return value.SourceType
		end)
		return ok and sourceType == Enum.ContentSourceType.None
	end
	return false
end

local function writeProperties(ctx, node, emit)
	local realEmit = emit
	local written = {}
	local order = {}
	emit = function(line, name, value)
		if name then
			written[name] = { line = line, empty = isEmptyValue(value) }
		end
		table.insert(order, name or line)
		if not name then
			written[line] = { line = line, raw = true }
		end
	end
	local inst = node.inst
	local compareDefaults = ctx.options.IgnoreDefaultProperties
	local hasCollisionData = false
	for _, prop in Api.propsOf(node.class) do
		local name = prop.Name
		if ctx.ignoreProps[name] or (prop.Type == "SharedString" and not ctx.sharedStrings and not (prop.Fix and not prop.Fix.last) and not (ctx.collisionShared and COLLISION_SHARED[name])) then
			continue
		end
		if name == "Source" and node.isScript then
			emit('<ProtectedString name="Source">' .. xmlText(node.source or "") .. "</ProtectedString>")
			continue
		end

		local value
		local marksCollision = name == "AttributesSerialize" and ctx.collisionMarker and not hasCollisionData and Api.isA(node.class, "TriangleMeshPart")
		if marksCollision then
			ctx.stats.fidelity += 1
		end
		if name == "AttributesSerialize" and (node.originalClass or marksCollision) then
			local ok, attributes = pcall(inst.GetAttributes, inst)
			attributes = ok and attributes or {}
			if node.originalClass then
				attributes.AetherClass = node.originalClass
			end
			if marksCollision then
				attributes.AetherRebuildCollision = ctx.collisionMarker
			end
			value = serializeAttributes(attributes, "")
		else
			value = readProperty(ctx, inst, prop, node.originalClass ~= nil)
			if value == NONE then
				continue
			end
			if name == "PhysicalConfigData" and type(value) == "string" and #value > 0 then
				hasCollisionData = true
			end
		end

		if compareDefaults and name ~= "Name" then
			local default = defaultValue(ctx, node.class, prop)
			if default ~= NONE and (default == value or (default == NIL and value == nil)) then
				continue
			end
		end

		local ok, tag, text = pcall(encodeValue, ctx, prop, value)
		if ok and tag then
			emit("<" .. tag .. ' name="' .. name .. '">' .. text .. "</" .. tag .. ">", name, value)
		elseif ctx.options.Debug and not ctx.warned[prop.Type] then
			ctx.warned[prop.Type] = true
			warn("can't write value type", prop.Type, "(" .. node.class .. "." .. name .. ")", ok and "" or tag)
		end
	end

	for name, entry in written do
		local twins = not entry.raw and contentTwins(name)
		if twins then
			for _, legacyName in twins do
				local legacy = written[legacyName]
				if legacy and not legacy.raw and legacy ~= entry then
					if legacy.empty and not entry.empty then
						written[legacyName] = nil
					else
						written[name] = nil
					end
					break
				end
			end
		end
	end
	for _, key in order do
		local entry = written[key]
		if entry then
			realEmit(entry.line)
			written[key] = nil
		end
	end
end

local function writeNode(ctx, node, emit)
	tick(ctx)
	emit('<Item class="' .. node.class .. '" referent="' .. node.ref .. '"><Properties>')
	if node.virtual then
		emit('<string name="Name">' .. xmlText(node.name) .. "</string>")
		if node.extra then
			emit(node.extra)
		end
	else
		writeProperties(ctx, node, emit)
	end
	emit("</Properties>")
	for _, child in node.children do
		writeNode(ctx, child, emit)
	end
	emit("</Item>")
	ctx.written += 1
end

local function fileNameFor(ctx)
	local options = ctx.options
	local extension = options.IsModel and ".rbxmx" or ".rbxlx"
	local base
	if type(options.FileName) == "string" and options.FileName ~= "" then
		base = options.FileName
	else
		local placeName = tostring(game.PlaceId)
		pcall(function()
			placeName ..= " " .. game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId).Name
		end)
		if options.IsModel then
			local target = options.Object or options.ExtraInstances[1]
			base = "model " .. placeName .. " " .. (target and target.Name or "")
		else
			base = "place " .. placeName
		end
	end
	base = string.gsub(base, "[^%w%s_%-%(%)]", "")
	base = string.gsub(string.gsub(base, "%s+", " "), "^%s*(.-)%s*$", "%1")
	base = string.sub(base, 1, 120)
	if base == "" then
		base = "aether save"
	end

	local folder = options.Folder
	if type(folder) == "string" and folder ~= "" then
		if Env.makefolder and not (Env.isfolder and Env.isfolder(folder)) then
			pcall(Env.makefolder, folder)
		end
		base = folder .. "/" .. base
	end

	local path = base .. extension
	if options.AvoidOverwrite and Env.isfile then
		local n = 1
		while select(2, pcall(Env.isfile, path)) == true do
			n += 1
			path = base .. " (" .. n .. ")" .. extension
		end
	end
	return path
end

--[[Main]]--
local AetherSave = { Name = NAME, Version = VERSION }

local function testHidden(fn)
	if not fn then
		return nil
	end
	local part = Instance.new("Part")
	local fire = Instance.new("Fire")
	local probes = {
		{ part, "size", "Vector3" },
		{ fire, "heat_xml", "number" },
		{ part, "formFactorRaw", "EnumItem" },
		{ workspace, "StreamOutBehavior", "EnumItem" },
	}
	local works = false
	for _, probe in probes do
		local ok, value = pcall(fn, probe[1], probe[2])
		local kind = typeof(value)
		if ok and value ~= nil and (kind == probe[3] or (probe[3] == "EnumItem" and kind == "number")) then
			works = true
			break
		end
	end
	part:Destroy()
	fire:Destroy()
	return works and fn or nil
end

local function run(options, cleanup)
	local started = os.clock()
	if Env.setthreadidentity then
		pcall(Env.setthreadidentity, 8)
	end

	local status = options.ShowStatus and Status.create() or nil
	if status then
		table.insert(cleanup, function(ok, message)
			Status.finish(status, ok, message)
		end)
	end
	local function setStatus(text, progress)
		Status.set(status, text, progress)
	end

	local ctx = {
		options = options,
		refs = {},
		refCount = 0,
		converted = {},
		characters = {},
		scripts = {},
		defaults = {},
		warned = {},
		found = 0,
		written = 0,
		decompileIgnoring = 0,
		lastYield = os.clock(),
		stats = { decompiled = 0, cached = 0, failed = 0, server = 0, skipped = 0, unions = 0, unionParts = 0, fidelity = 0, playerGuis = 0 },
		convert = table.clone(CONVERT),
		ignore = buildMatcher(options.IgnoreList),
		decompileIgnore = buildMatcher(options.DecompileIgnore),
		ignoreProps = {},
	}
	for _, name in options.IgnoreProperties do
		ctx.ignoreProps[name] = true
	end
	if status then
		ctx.ignore[status.gui] = true
	end

	if options.HiddenProperties then
		ctx.hidden = testHidden(Env.gethiddenproperty)
	end
	ctx.noHiddenRefs = options.HiddenRefs == false
	if type(options.CollisionFidelity) == "string" then
		local okEnum, item = pcall(function()
			return Enum.CollisionFidelity[options.CollisionFidelity]
		end)
		if okEnum and item then
			ctx.collisionMarker = item.Name
		end
	end
	if options.UGCFallback == true or (options.UGCFallback == "auto" and not ctx.hidden) then
		pcall(function()
			ctx.ugc = game:GetService("UGCValidationService")
		end)
	end
	ctx.collisionShared = options.CollisionData ~= false and (ctx.hidden ~= nil or ctx.ugc ~= nil)
	if options.SharedStrings == "auto" then
		ctx.sharedStrings = ctx.hidden ~= nil and table.find({ "Wave", "Zenith", "Swift", "Potassium", "Volcano", "Velocity", "Codex", "Nihon", "Seliware" }, EXECUTOR) ~= nil
	else
		ctx.sharedStrings = options.SharedStrings == true
	end

	local sharedKeys, sharedList = {}, {}
	ctx.shareString = function(value)
		local key = sharedKeys[value]
		if not key then
			key = base64(string.format("aether%010d", #sharedList + 1))
			sharedKeys[value] = key
			table.insert(sharedList, { key, value })
		end
		return key
	end

	if options.Anonymous and Players.LocalPlayer then
		local player = Players.LocalPlayer
		local replacement = type(options.Anonymous) == "table" and options.Anonymous or {}
		ctx.anon = {
			id = tostring(replacement.UserId or "1"),
			name = tostring(replacement.Name or "Player"),
			idPattern = tostring(player.UserId),
			namePattern = string.gsub(player.Name, "%a", function(c)
				return "[" .. string.lower(c) .. string.upper(c) .. "]"
			end),
		}
	end

	setStatus("Loading API dump")
	if not Api.load(setStatus) then
		error("couldn't download the Roblox API dump (check HttpGet)", 0)
	end

	if options.Decompile then
		setStatus("Loading decompiler")
		ctx.decompiler, ctx.decompilerName, ctx.needsBytecode, ctx.decompilerRemote =
			resolveDecompiler(options.Decompiler or nil, options.DecompileTimeout)
		if ctx.decompilerRemote then
			-- a remote decompiler can need a while for big scripts (and to wake a sleeping server)
			options.DecompileTimeout = math.max(tonumber(options.DecompileTimeout) or 0, 150)
		end
	end
	if options.ScriptCache then
		genv.__AetherScriptCache = genv.__AetherScriptCache or {}
		ctx.scriptCache = genv.__AetherScriptCache
	else
		ctx.scriptCache = {}
	end

	if options.SafeMode then
		pcall(RunService.Set3dRenderingEnabled, RunService, false)
		table.insert(cleanup, function()
			pcall(RunService.Set3dRenderingEnabled, RunService, true)
		end)
	end

	local localPlayer = Players.LocalPlayer
	if options.AntiIdle and localPlayer then
		local okIdle, connection = pcall(function()
			local VirtualUser = game:GetService("VirtualUser")
			return localPlayer.Idled:Connect(function()
				pcall(function()
					VirtualUser:CaptureController()
					VirtualUser:ClickButton2(Vector2.zero)
				end)
			end)
		end)
		if okIdle then
			table.insert(cleanup, function()
				connection:Disconnect()
			end)
		end
	end

	if options.RemovePlayerCharacters then
		for _, player in Players:GetPlayers() do
			if player.Character then
				ctx.characters[player.Character] = true
			end
		end
	end

	if options.SkipDefaultChat then
		pcall(function()
			local chat = game:FindService("Chat")
			if chat and chat.LoadDefaultChat then
				for _, child in chat:GetChildren() do
					ctx.ignore[child] = true
				end
			end
		end)
		pcall(function()
			local textChat = game:FindService("TextChatService")
			if textChat then
				local channels = textChat:FindFirstChild("TextChannels")
				if channels and textChat.CreateDefaultTextChannels then
					ctx.ignore[channels] = true
				end
				local commands = textChat:FindFirstChild("TextChatCommands")
				if commands and textChat.CreateDefaultCommands then
					ctx.ignore[commands] = true
				end
			end
		end)
	end

	local roots = {}
	ctx.onYield = function()
		setStatus("Scanning  " .. commas(ctx.found) .. " instances")
	end
	setStatus("Scanning")

	local function addRoot(inst)
		local node = collect(ctx, inst)
		if node then
			table.insert(roots, node)
		end
	end

	if options.Object then
		addRoot(options.Object)
	elseif options.Mode == "full" then
		for _, child in game:GetChildren() do
			addRoot(child)
		end
	elseif options.Mode == "optimized" or type(options.Mode) == "table" then
		for _, serviceName in (type(options.Mode) == "table" and options.Mode or OPTIMIZED_SERVICES) do
			local ok, service = pcall(game.FindService, game, serviceName)
			if ok and service then
				addRoot(service)
			end
		end
	end
	for _, extra in options.ExtraInstances do
		if typeof(extra) == "Instance" then
			addRoot(extra)
		end
	end

	local playerParts = nil
	local savePlayer = options.SavePlayer
	if not savePlayer and options.IsolateLocalPlayer then
		savePlayer = true -- older option name
	end
	if savePlayer and localPlayer then
		playerParts = type(savePlayer) == "table" and savePlayer or PLAYER_PARTS
	end

	-- UI the game builds or clones at runtime lives only in PlayerGui. Save every ScreenGui (etc.) that StarterGui
	-- doesn't already have into StarterGui, so the place shows the same UI in Studio. Roblox's own guis are skipped.
	if options.PlayerGui and localPlayer and not options.Object then
		local starterGui = game:FindService("StarterGui")
		local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
		local holder
		for _, root in roots do
			if root.inst == starterGui then
				holder = root
				break
			end
		end
		if starterGui and playerGui and holder then
			local present = {}
			for _, child in starterGui:GetChildren() do
				present[child.ClassName .. "\0" .. child.Name] = true
			end
			local added = 0
			for _, gui in playerGui:GetChildren() do
				if gui:IsA("LayerCollector") and not ROBLOX_PLAYER_GUIS[gui.Name] and not present[gui.ClassName .. "\0" .. gui.Name] then
					local node = collect(ctx, gui)
					if node then
						table.insert(holder.children, node)
						added += 1
					end
				end
			end
			ctx.stats.playerGuis = added
		end
	end

	-- SavePlayer: a folder named after the player with a sub-folder per part (PlayerGui, PlayerScripts, Backpack,
	-- StarterGear), the character model and everything else under the Player (leaderstats, values, folders).
	-- It goes into SavePlayerIn (ServerStorage by default) so none of its scripts run when the place is opened.
	if playerParts then
		-- the folder carries the Player's own attributes and tags, so scripts reading them still find them
		local extra = {}
		local okAttributes, attributes = pcall(localPlayer.GetAttributes, localPlayer)
		if okAttributes and type(attributes) == "table" then
			if ctx.anon then
				for name, value in attributes do
					if type(value) == "string" then
						attributes[name] = anonymize(ctx, value)
					end
				end
			end
			local serialized = serializeAttributes(attributes, "")
			if serialized ~= "" then
				table.insert(extra, '<BinaryString name="AttributesSerialize">' .. base64(serialized) .. "</BinaryString>")
			end
		end
		local okTags, tags = pcall(CollectionService.GetTags, CollectionService, localPlayer)
		if okTags and type(tags) == "table" and #tags > 0 then
			table.insert(extra, '<BinaryString name="Tags">' .. base64(table.concat(tags, "\0")) .. "</BinaryString>")
		end
		local holder = virtualNode(ctx, "Folder", ctx.anon and ctx.anon.name or localPlayer.Name, #extra > 0 and table.concat(extra) or nil)
		local function section(name, container)
			if not container then
				return
			end
			local folder = virtualNode(ctx, "Folder", name)
			collectChildren(ctx, folder, container)
			table.insert(holder.children, folder)
		end
		for _, part in { "PlayerGui", "PlayerScripts", "Backpack", "StarterGear" } do
			if playerParts[part] then
				section(part, localPlayer:FindFirstChildOfClass(part))
			end
		end
		local character = localPlayer.Character
		if playerParts.Character and character then
			ctx.characters[character] = nil
			local node = collect(ctx, character)
			if node then
				table.insert(holder.children, node)
			end
		end
		if playerParts.Other then
			for _, child in localPlayer:GetChildren() do
				if not PLAYER_PART_CLASSES[child.ClassName] and child ~= character then
					local node = collect(ctx, child)
					if node then
						table.insert(holder.children, node)
					end
				end
			end
		end
		local parentNode
		if type(options.SavePlayerIn) == "string" and options.SavePlayerIn ~= "" then
			for _, root in roots do
				if root.inst and root.inst.ClassName == options.SavePlayerIn then
					parentNode = root
					break
				end
			end
		end
		table.insert(parentNode and parentNode.children or roots, holder)
	end

	if options.IsolatePlayers then
		local holder = virtualNode(ctx, "Folder", "Players")
		ctx.convert.Player = "Folder"
		collectChildren(ctx, holder, Players)
		ctx.convert.Player = false
		table.insert(roots, holder)
	end

	if options.NilInstances and Env.getnilinstances then
		local okNil, nilInstances = pcall(Env.getnilinstances)
		if okNil and type(nilInstances) == "table" then
			local holder = virtualNode(ctx, "Folder", "Nil Instances")
			local groups = {}
			for _, inst in nilInstances do
				if typeof(inst) ~= "Instance" or inst == game then
					continue
				end
				local okParent, parent = pcall(index, inst, "Parent")
				local class = Api.classes[inst.ClassName]
				if not okParent or parent ~= nil or (class and class.Service) then
					continue
				end
				local target = holder
				for _, rule in NIL_HOLDERS do
					if inst:IsA(rule[1]) then
						target = groups[rule[1]]
						if not target then
							local extra = rule[2] == "Part" and '<bool name="Anchored">true</bool><float name="Transparency">1</float>' or nil
							target = virtualNode(ctx, rule[2], "Nil " .. rule[3], extra)
							groups[rule[1]] = target
							table.insert(holder.children, target)
						end
						break
					end
				end
				local node = collect(ctx, inst)
				if node then
					table.insert(target.children, node)
				end
			end
			table.insert(roots, holder)
		end
	end

	local total = ctx.found
	local scripts = ctx.scripts
	local scriptCount = #scripts
	ctx.onYield = nil
	local threads = math.clamp(math.floor(tonumber(options.DecompileThreads) or 1), 1, 16)
	if not ctx.decompilerRemote or scriptCount < 2 then
		threads = 1 -- a decompiler running in this game uses the same CPU either way
	end
	if threads == 1 then
		for i, node in scripts do
			setStatus("Decompiling scripts  " .. commas(i) .. " / " .. commas(scriptCount), i / scriptCount)
			tick(ctx)
			node.source = scriptSource(ctx, node)
		end
	else
		-- several requests in flight hide the round trip to the API; each worker takes the next script
		local nextIndex, done, running, waiting = 1, 0, threads, false
		local caller = coroutine.running()
		local function worker()
			while nextIndex <= scriptCount do
				local node = scripts[nextIndex]
				nextIndex += 1
				local ok, source = pcall(scriptSource, ctx, node)
				node.source = ok and source or ("-- Decompile failed: " .. tostring(source))
				done += 1
				setStatus("Decompiling scripts  " .. commas(done) .. " / " .. commas(scriptCount), done / scriptCount)
			end
			running -= 1
			if running == 0 and waiting then
				task.spawn(caller)
			end
		end
		for _ = 1, threads do
			task.spawn(worker)
		end
		if running > 0 then
			waiting = true
			coroutine.yield()
		end
	end

	if options.Info then
		local lines = {
			"--[[",
			"\tSaved with " .. NAME .. " Save v" .. VERSION,
			"\tPlace: " .. game.PlaceId .. " (version " .. game.PlaceVersion .. ")",
			"\tExecutor: " .. EXECUTOR,
			"\tInstances: " .. total .. ", scripts: " .. scriptCount,
			"\tDecompiler: " .. tostring(ctx.decompilerName),
			"\tHidden properties: " .. (ctx.hidden and "yes" or "no") .. ", shared strings: " .. (ctx.sharedStrings and "yes" or "no"),
			"]]",
		}
		table.insert(roots, virtualNode(ctx, "ModuleScript", NAME .. " Info", '<ProtectedString name="Source">' .. xmlText(table.concat(lines, "\n")) .. "</ProtectedString>"))
	end

	local path = not options.Callback and fileNameFor(ctx) or nil
	if not path and not options.Callback then
		error("no file path", 0)
	end
	if not options.Callback and not Env.writefile then
		error("this executor has no writefile; pass a Callback option instead", 0)
	end

	local stream = options.StreamWrite
	if stream == "auto" then
		stream = Env.appendfile ~= nil and not table.find({ "Xeno", "Zorara", "JJSploit", "Solara" }, EXECUTOR)
	end
	stream = stream and not options.Callback and Env.appendfile ~= nil

	local SEGMENT = 2097152
	local chunks, pieces, pieceCount, pieceBytes, totalBytes = {}, {}, 0, 0, 0
	local function sink(text)
		totalBytes += #text
		if stream then
			for i = 1, #text, SEGMENT do
				Env.appendfile(path, string.sub(text, i, i + SEGMENT - 1))
			end
		else
			table.insert(chunks, text)
		end
	end
	local function flush()
		if pieceCount == 0 then
			return
		end
		local text = table.concat(pieces, "", 1, pieceCount)
		table.clear(pieces)
		pieceCount, pieceBytes = 0, 0
		sink(text)
	end
	local function emit(text)
		pieceCount += 1
		pieces[pieceCount] = text
		pieceBytes += #text
		if pieceBytes > 1048576 then
			flush()
		end
	end

	if stream then
		Env.writefile(path, "")
	end

	ctx.onYield = function()
		setStatus("Saving instances  " .. commas(ctx.written) .. " / " .. commas(total), total > 0 and ctx.written / total or 0)
	end
	emit('<roblox version="4">')
	if options.IsModel then
		emit('<Meta name="ExplicitAutoJoints">true</Meta>')
	end
	for _, node in roots do
		writeNode(ctx, node, emit)
	end
	if #sharedList > 0 then
		setStatus("Writing shared strings", 1)
		emit("<SharedStrings>")
		for _, entry in sharedList do
			tick(ctx)
			emit('<SharedString md5="' .. xmlAttribute(entry[1]) .. '">' .. base64(entry[2]) .. "</SharedString>")
		end
		emit("</SharedStrings>")
	end
	emit("</roblox>")
	flush()
	ctx.onYield = nil

	for _, entry in ctx.defaults do
		if entry then
			pcall(entry.inst.Destroy, entry.inst)
		end
	end

	if not stream then
		setStatus("Writing file  " .. formatBytes(totalBytes), 1)
		RunService.Heartbeat:Wait()
		local text = table.concat(chunks)
		table.clear(chunks)
		if options.Callback then
			options.Callback(text, { size = totalBytes, instances = ctx.written })
		else
			Env.writefile(path, text)
		end
	end

	if path and Env.isfile then
		local okCheck, exists = pcall(Env.isfile, path)
		if okCheck and exists == false then
			error("the file was not created: " .. path, 0)
		end
	end

	local elapsed = os.clock() - started
	local result = {
		path = path,
		size = totalBytes,
		time = elapsed,
		instances = ctx.written,
		scripts = scriptCount,
		decompiled = ctx.stats.decompiled,
		cached = ctx.stats.cached,
		failed = ctx.stats.failed,
		serverScripts = ctx.stats.server,
		unions = ctx.stats.unions,
		unionsAsParts = ctx.stats.unionParts,
		collisionFidelitySet = ctx.stats.fidelity,
		ugcFallback = ctx.ugc ~= nil,
		executor = EXECUTOR,
		decompiler = ctx.decompilerName,
		runtimeGuis = ctx.stats.playerGuis,
		hiddenProperties = ctx.hidden ~= nil,
		sharedStrings = ctx.sharedStrings,
		api = Api.source,
	}
	local summary = string.format("Saved %s (%s, %.1fs)", path or "to callback", formatBytes(totalBytes), elapsed)
	print(string.format("saved %s (%s, %s instances, %d/%d scripts decompiled, %.1fs)", path or "to callback", formatBytes(totalBytes), commas(ctx.written), ctx.stats.decompiled + ctx.stats.cached, scriptCount, elapsed))
	print(string.format("hidden properties: %s, fallback reader: %s, shared strings: %s", ctx.hidden and "yes" or "no", ctx.ugc and "yes" or "no", ctx.sharedStrings and "yes" or "no"))
	if ctx.stats.fidelity > 0 then
		warn(string.format("%s mesh parts: collision data couldn't be read, they'll load as Box unless the Aether Collision Fix plugin rebuilds them as %s", commas(ctx.stats.fidelity), ctx.collisionMarker))
	end
	if ctx.stats.playerGuis > 0 then
		print(string.format("%d gui(s) built at runtime were saved into StarterGui", ctx.stats.playerGuis))
	end
	if ctx.stats.unionParts > 0 and options.Unions == "auto" then
		warn(string.format("%d of %d unions couldn't be read on this executor and were saved as Parts", ctx.stats.unionParts, ctx.stats.unionParts + ctx.stats.unions))
	end
	return result, summary
end

function AetherSave.save(a, b)
	if genv.__AetherSaving then
		warn("a save is already running")
		return nil
	end
	genv.__AetherSaving = true
	local options = readOptions(a, b)
	local cleanup = {}
	local ok, result, summary = xpcall(run, debug.traceback, options, cleanup)
	genv.__AetherSaving = nil
	for i = #cleanup, 1, -1 do
		pcall(cleanup[i], ok, ok and summary or "Save failed, check the console (F9)")
	end
	if not ok then
		warn("save failed:\n" .. tostring(result))
		return nil, result
	end
	return result
end

genv.__AetherSaving = nil

setmetatable(AetherSave, {
	__call = function(_, a, b)
		return AetherSave.save(a, b)
	end,
})

return AetherSave
