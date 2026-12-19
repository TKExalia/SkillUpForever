-- Run from the repository root: lua tests/package_manifest.lua
local function read(path)
	local file = assert(io.open(path, "rb"))
	local content = file:read("*a")
	file:close()
	return content
end

local toc = read("SkillUpForever.toc")
local runner = read("ForeverCoreRun.lua")
local expected = assert(tonumber(runner:match("if #chunks ~= (%d+) then")), "runner chunk count not found")
local inside, count, rows = false, 0, false
for line in toc:gmatch("[^\r\n]+") do
	if line == "ForeverCoreHost.lua" then
		inside = true
	elseif line == "ForeverCoreRun.lua" then
		assert(inside, "host must load before runner")
		inside = false
		break
	elseif inside and line:match("%.lua$") then
		count = count + 1
		rows = rows or line == "UI\\RecipeRows.lua"
	end
end
assert(rows, "native recipe row module not in the host manifest")
assert(count == expected, ("TOC has %d host chunks, runner expects %d"):format(count, expected))

-- Exercise the runner and verify it only marks partial installations incomplete.
local function run(chunkCount)
	local host = { ForeverCoreHostChunks = {} }
	local called = 0
	for i = 1, chunkCount do host.ForeverCoreHostChunks[i] = function() called = called + 1 end end
	ForeverCoreLoader = { OnReady = function(work) work() end }
	IsLoggedIn = function() return false end
	CreateFrame = function()
		return setmetatable({}, { __index = function() return function() end end })
	end
	assert(loadfile("ForeverCoreRun.lua"))("SkillUpForever", host)
	assert(called == chunkCount)
	return host.ForeverCoreHostIncomplete == true
end
assert(not run(expected), "complete manifest incorrectly marked incomplete")
assert(run(expected - 1), "incomplete manifest not rejected")
print("Package manifest and startup gate regression tests passed")
