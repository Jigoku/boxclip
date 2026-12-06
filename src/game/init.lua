game = {}
game.w, game.h, game.flags = love.window.getMode()
game.max_fps = tonumber(game.flags.refreshrate) or 60
if game.max_fps <= 0 then game.max_fps = 60 end
game.min_dt = 1 / game.max_fps
game.icon = love.image.newImageData("data/images/icon.png")
game.runtime = os.time()
game.ticks = 0
game.utick_time = 0
game.dtick_time = 0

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

	local pad, margin = 10, 12
	local w, h = ui.keyvaluesize(rows, 140)
	local bw, bh = w + pad * 2, h + pad * 2
	local x = love.graphics.getWidth() - bw - margin
	ui.panel(x, margin, bw, bh, { compact = true, solid = true, flat = true })
	ui.keyvalue(rows, x + pad, margin + pad + 1, w)
	self.fpsbox = { x = x, y = margin, w = bw, h = bh }
end

Camera = require("game/STALKER-X/Camera")
camera = Camera() -- initialise a dummy camera

require("game/physics")
require("game/collision")
require("game/weather")
require("game/world")
require("game/player")
require("game/popups")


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
