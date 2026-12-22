-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

-- Check that maps can be read, with the game's own reader (src/mapdata.lua),
-- running nothing in them:
--
--     luajit tools/checkmaps.lua [map file...]    (default: all in src/maps)
--
-- Prints each map that can't be, and why, and exits 1; or prints nothing and
-- exits 0. Which calls and settings a map may have is checked by the game
-- (mapio:check), not here.

local root = (arg[0]:match("^(.*)[/\\]") or ".") .. "/.."
dofile(root .. "/src/mapdata.lua")

local files = { unpack(arg) }
if #files == 0 then
	local list = assert(io.popen('ls "' .. root .. '/src/maps/"*.lua'))
	for file in list:lines() do files[#files + 1] = file end
	list:close()
	if #files == 0 then
		io.stderr:write("no maps in " .. root .. "/src/maps\n")
		os.exit(1)
	end
end

local failed = false
for _, file in ipairs(files) do
	local handle, err = io.open(file, "rb")
	local statements
	if handle then
		statements, err = mapdata.parse(handle:read("*a"))
		handle:close()
	end
	if not statements then
		io.stderr:write(file .. ": " .. err .. "\n")
		failed = true
	end
end
os.exit(failed and 1 or 0)
