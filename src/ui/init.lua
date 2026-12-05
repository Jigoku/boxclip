--[[
 * Copyright (C) 2015 - 2026 Ricky K. Thomson
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 * u should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 --]]

--[[
	shared UI look and widgets; use these for any new UI so it matches
	the title screen. Needs fonts, so it is loaded after fonts.lua
--]]

ui = {}

-- true while a tool (the console) draws: widgets take the plain flat look
-- instead of the world's (see ui/world.lua)
ui.flat = false

require("ui/theme")
require("ui/widgets")
require("ui/world")
require("ui/list")
require("ui/grid")
require("ui/colour")
