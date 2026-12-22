-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	Reads a map's text without running it. A map looks like Lua, but only
	these are understood, and anything else is an error:

		name:method(value, ...)
		name.field = value

	with -- comments between them. A value is a number, a quoted string,
	true, false, nil, or a table of values ({ 1, 2 } or { x = 1 }). What a
	map may call and set is mapio's to say (mapio:check).

	Plain Lua, with nothing of LOVE's or the game's: tools/checkmaps.lua
	reads maps with it too
--]]

mapdata = {}

-- how deep tables may nest (a platform's points are 2 deep)
mapdata.maxdepth = 4

local escapes = {
	a = "\a", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", v = "\v",
	["\\"] = "\\", ['"'] = '"', ["'"] = "'", ["\n"] = "\n",
}
local words = { ["true"] = true, ["false"] = false }


-- the line of text that position at is on
function mapdata.line(text, at)
	local _, n = text:sub(1, at - 1):gsub("\n", "")
	return n + 1
end


-- the statements in text, in order, each { object, name, at (its position)
-- } and either args and n (a call, and how many it has: some may be nil) or
-- set = true and value. Or nil and an error, with its line
function mapdata.parse(text)
	local at = 1 -- the next character to read

	local function fail(message)
		error({ message = "line " .. mapdata.line(text, at) .. ": " .. message })
	end

	-- on to the next character that isn't a space or in a comment
	local function skip()
		while true do
			at = text:find("%S", at) or #text + 1
			if text:sub(at, at + 1) ~= "--" then return end
			if text:find("^%[=*%[", at + 2) then fail("block comments aren't allowed in a map") end
			at = text:find("\n", at, true) or #text + 1
		end
	end

	-- take the character c, if it's next
	local function take(c)
		skip()
		if text:sub(at, at) ~= c then return false end
		at = at + 1
		return true
	end

	local function need(c)
		if not take(c) then fail("expected " .. c) end
	end

	local function name()
		skip()
		local word = text:match("^[%a_][%w_]*", at)
		if not word then fail("expected a name") end
		at = at + #word
		return word
	end

	local function quoted()
		local quote = text:sub(at, at)
		local s = ""
		at = at + 1
		while true do
			local stop = text:find('[\\\n"\']', at)
			local c = stop and text:sub(stop, stop)
			if not stop or c == "\n" then fail("unfinished string") end
			s = s .. text:sub(at, stop - 1)
			at = stop + 1
			if c == quote then
				return s
			elseif c ~= "\\" then
				s = s .. c
			else
				local digits = text:match("^%d%d?%d?", at)
				local char = digits and tonumber(digits) < 256 and string.char(tonumber(digits))
					or escapes[text:sub(at, at)]
				if not char then fail("unknown escape in a string") end
				s = s .. char
				at = at + (digits and #digits or 1)
			end
		end
	end

	local function number()
		local digits = text:match("^%-?%s*%d+%.?%d*", at) or text:match("^%-?%s*%.%d+", at)
		if not digits then return nil end
		digits = digits .. (text:match("^[eE][%+%-]?%d+", at + #digits) or "")
		local n = tonumber((digits:gsub("%s", "")))
		if not n or n == math.huge or n == -math.huge or text:find("^[%w_%.]", at + #digits) then
			fail("not a number")
		end
		at = at + #digits
		return n
	end

	local value

	local function list(depth)
		if depth > mapdata.maxdepth then fail("tables nested too deep") end
		local t, n = {}, 0
		while not take("}") do
			local key = text:match("^([%a_][%w_]*)%s*=", at)
			if key then
				name()
				need("=")
				t[key] = value(depth)
			else
				n = n + 1
				t[n] = value(depth)
			end
			if not take(",") then
				need("}")
				break
			end
		end
		return t
	end

	-- a value, inside depth tables
	function value(depth)
		skip()
		local c = text:sub(at, at)
		if c == '"' or c == "'" then return quoted() end
		if c == "{" then
			at = at + 1
			return list(depth + 1)
		end
		local n = number()
		if n then return n end
		local start = at
		local word = text:match("^[%a_][%w_]*", at)
		if word == "nil" or words[word] ~= nil then
			at = at + #word
			return words[word]
		end
		at = start
		fail("expected a plain value (a number, a string, true, false or a table)")
	end

	local function statement()
		local s = { at = at }
		s.object = name()
		if take(":") then
			s.name = name()
			s.args, s.n = {}, 0
			need("(")
			if not take(")") then
				repeat
					s.n = s.n + 1
					s.args[s.n] = value(0)
				until not take(",")
				need(")")
			end
		elseif take(".") then
			s.name = name()
			need("=")
			s.set, s.value = true, value(0)
		else
			fail("expected a call (name:method) or a setting (name.field = value)")
		end
		return s
	end

	local ok, result = pcall(function()
		local statements = {}
		while true do
			repeat until not take(";")
			if at > #text then return statements end
			statements[#statements + 1] = statement()
		end
	end)
	if ok then return result end
	return nil, type(result) == "table" and result.message or tostring(result)
end
