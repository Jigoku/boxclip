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

Camera = require("game/STALKER-X/Camera")
camera = Camera() -- initialise a dummy camera

require("game/physics")
require("game/collision")
require("game/weather")
require("game/world")
require("game/player")
require("game/popups")
