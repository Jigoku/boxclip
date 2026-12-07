-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2026 Ricky K. Thomson and the Boxclip development team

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
