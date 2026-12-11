-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

game = {}
game.w, game.h, game.flags = love.window.getMode()
game.icon = love.image.newImageData("data/images/icon.png")
game.runtime = os.time()
game.ticks = 0
game.utick_time = 0
game.dtick_time = 0

-- console toggles: /showdebug (the debug overlay and entity boxes) and
-- /showfps (the fps box)
game.debug = false
game.fps = false

-- screen area of the fps box while shown (other top-right UI stacks below it)
game.fpsbox = nil


-- the /showfps debug box, top right
function game:drawfps()
	local c = ui.theme.colors
	local fpsnow = love.timer.getFPS()
	local rows = {
		{ "fps", fpsnow, color = fpsnow >= 55 and c.good or (fpsnow >= 30 and c.warn or c.error) },
		{ "ram", math.round(collectgarbage("count")) .. " kB" },
		{ "vram", string.format("%.2f MB", love.graphics.getStats().texturememory / 1024 / 1024) },
		{ "tick", self.ticks },
		{ "update", string.format("%.1f ms", self.utick_time) },
		{ "draw", string.format("%.1f ms", self.dtick_time) },
	}

	-- a panel like the editor's status panel, in the editor's material
	-- (in game too): the rows in a well
	local material = ui.theme.material
	ui.theme.material = ui.theme.materials.editor
	local pad, margin = 14, 12
	local w, h = ui.keyvaluesize(rows, 140)
	local bw, bh = w + pad * 2, h + pad * 2
	local x = love.graphics.getWidth() - bw - margin
	ui.panel(x, margin, bw, bh, { compact = true, solid = true })
	ui.well(x + 6, margin + 6, bw - 12, bh - 12)
	ui.keyvalue(rows, x + pad, margin + pad + 1, w)
	ui.theme.material = material
	self.fpsbox = { x = x, y = margin, w = bw, h = bh }
end

Camera = require("game/STALKER-X/Camera")
camera = Camera() -- initialise a dummy camera

require("game/physics")
require("game/collision")
require("game/weather")
require("game/world")
require("game/backdrop")
require("game/hud")
require("game/doors")
require("game/player")
require("game/popups")


--[[
	Display settings, chosen in Options > Graphics and kept in game.cfg:
	vsync (game.vsyncmodes; until one is chosen, conf.lua's), fullscreen
	("true" or "false"; desktop fullscreen, as F5 toggles it) and an fps
	limit (game:fpschoices(); 0 none, the default). The limit applies only
	with vsync off: vsync already holds frames to the display's rate, and a
	limit under it leaves some refreshes without a new frame (a stutter)
--]]
game.vsyncmodes = { 0, 1, -1 }
game.vsyncnames = { [0] = "Off", [1] = "On", [-1] = "Adaptive" }
game.fpslimits = { 0, 30, 60, 120, 144, 240 }
game.fpslimit = 0


-- vsync: 1 on, 0 off, -1 adaptive (the driver may give on instead); save:
-- keep it in game.cfg
function game:setvsync(v, save)
	love.window.setVSync(v)
	if save then config:set("vsync", v) end
end


-- vsync on or adaptive: the display paces frames, not the fps limit
function game:vsynced()
	return love.window.getVSync() ~= 0
end


function game:vsyncname()
	return self.vsyncnames[love.window.getVSync()] or tostring(love.window.getVSync())
end


-- into or out of (desktop) fullscreen; save: keep it in game.cfg
function game:setfullscreen(on, save)
	local ok = love.window.setFullscreen(on, "desktop")
	if not ok then
		console:error("game", "failed to %s fullscreen", on and "enter" or "leave")
	elseif not on and (mode == "game" or mode == "editing") then
		world:resetcamera()
	end
	if save then config:set("fullscreen", on) end
	return ok
end


-- frames per second at most, 0 for no limit; save: keep it in game.cfg
function game:setfpslimit(n, save)
	self.fpslimit = n
	self.nextframe = nil
	if save then config:set("fpslimit", n ~= 0 and n or nil) end
end


-- the fps limits to choose from: game.fpslimits and the display's own
-- refresh rate, if known and not among them
function game:fpschoices()
	local list = {}
	for _, n in ipairs(self.fpslimits) do list[#list+1] = n end
	local _, _, flags = love.window.getMode()
	local rate = flags and flags.refreshrate or 0
	local found = rate <= 0
	for _, n in ipairs(list) do if n == rate then found = true end end
	if not found then
		list[#list+1] = rate
		table.sort(list)
	end
	return list
end


function game:fpslimitname()
	if self:vsynced() then return "Vsync" end
	return self.fpslimit > 0 and tostring(self.fpslimit) or "Off"
end


-- at the end of a frame: wait until the next one is due under the limit.
-- A frame that ran late starts the count again, rather than hurrying the
-- ones after it
function game:limitframe()
	if self.fpslimit <= 0 or self:vsynced() then return end
	local now = love.timer.getTime()
	local due = (self.nextframe or now) + 1 / self.fpslimit
	if due <= now then
		self.nextframe = now
	else
		love.timer.sleep(due - now)
		self.nextframe = due
	end
end


-- the saved display settings, at startup
function game:loaddisplay()
	local v = tonumber(config:get("vsync"))
	if v and self.vsyncnames[v] then love.window.setVSync(v) end
	local n = tonumber(config:get("fpslimit"))
	self:setfpslimit(n and n > 0 and math.floor(n) or 0)
	if config:get("fullscreen") == "true" then self:setfullscreen(true) end
end

game:loaddisplay()
