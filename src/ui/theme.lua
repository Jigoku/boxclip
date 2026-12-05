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
	the look shared by every UI element (title menus, editor panels,
	console, debug overlays). Change it here, not in the widgets' callers.
	colours are {r, g, b, a}; widgets multiply a by their own alpha and ui.alpha
--]]

ui.theme = {
	colors = {
		-- panels
		backdrop   = {0.02, 0.04, 0.08, 0.45}, -- dims the scene behind a menu
		shadow     = {0.04, 0.05, 0.07, 0.55},
		panel      = {0.09, 0.11, 0.15, 0.94},
		console    = {0.09, 0.11, 0.15, 0.85}, -- the drop down console
		border     = {1, 1, 1, 0.08},
		accent     = {0.95, 0.72, 0.28, 1},    -- bar along the top of a panel
		rule       = {1, 1, 1, 0.08},          -- divider lines

		-- text
		eyebrow    = {0.95, 0.74, 0.32, 0.9},  -- small label above a title
		eyebrowworld = {1, 0.86, 0.5, 1},      -- the same, on a textured panel
		subtitleworld = {1, 1, 1, 0.8},
		title      = {1, 1, 1, 0.96},
		subtitle   = {1, 1, 1, 0.48},
		text       = {1, 1, 1, 1},
		textdim    = {1, 1, 1, 0.55},
		textfaint  = {1, 1, 1, 0.4},
		value      = {0.95, 0.78, 0.42, 0.95}, -- values and keys, in the accent hue

		-- list rows and the selection cursor
		row        = {1, 1, 1, 0.035},
		rowhover   = {1, 1, 1, 0.08},
		cursorglow = {0.95, 0.68, 0.24, 0.18},
		cursor     = {0.98, 0.78, 0.36, 1},
		-- button accents, to tell them apart at a glance (ui.button)
		confirm    = {0.3, 0.62, 0.34, 1},  -- save, apply: green
		cancel     = {0.7, 0.25, 0.24, 1},  -- cancel, back: red
		cursormark = {1, 0.92, 0.7, 0.9},
		textactive = {0.12, 0.08, 0.05, 1},    -- text on the cursor
		hintactive = {0.25, 0.18, 0.1, 0.75},

		-- key hint chips
		chip       = {1, 1, 1, 0.06},
		chipkey    = {0.95, 0.78, 0.42, 0.95},
		chiptext   = {1, 1, 1, 0.55},

		-- states
		good       = {0.58, 1, 0.58, 1},
		warn       = {1, 0.85, 0.3, 1},
		error      = {1, 0.35, 0.35, 1},

		-- console lines, by log level
		log = {
			error = {1, 0.35, 0.35, 1},
			warn  = {1, 0.85, 0.3, 1},
			info  = {1, 1, 1, 0.9},
			debug = {0.6, 0.8, 1, 0.9},
			trace = {1, 1, 1, 0.45},
		},
	},

	radius = {
		panel = 18,
		compact = 10, -- small panels: debug overlays, toasts, tooltips
		row = 10,
		glow = 12,
		chip = 8,
	},

	-- the world look's textures and colours (see ui/world.lua). Meadow is
	-- checker dirt with grass, in the sunny theme's colours. The editor's
	-- is dark and grey, with no surface, so its windows stay quiet over
	-- the map (mono: crates and signposts drawn in grey too)
	materials = {
		meadow = {
			texture = 1,                 -- platforms/0001
			surface = 2,                 -- surfaces/0002
			wood = 9,                    -- platforms/0009, for signposts
			tint = {1, 0.7, 0.4},        -- the platform
			top = {0.36, 0.67, 0.31},    -- its surface
			move = {0.93, 0.67, 0.39},   -- the cursor, a moving platform
		},
		editor = {
			texture = 1,
			surface = false,
			wood = 9,
			tint = {0.36, 0.37, 0.4},
			move = {0.95, 0.96, 1},
			outline = {0.03, 0.03, 0.04},  -- a dark border round each panel
			mono = true,
			-- panels and wells in this flat colour, not the texture (about
			-- the textured panel's average: its tint by the texture's grey)
			plain = {0.18, 0.18, 0.2},
			texscale = 0.5,                -- the texture (buttons, cursor) at half size
			edges = {0, 8},                -- shaded edges, px: small things (buttons,
			                               -- toasts) have just the outline, panels 8
			edgetop = true,                -- shaded along the top too
			titlebar = {0.11, 0.11, 0.125}, -- behind a window's heading and X
		},
	},

	fonts = {
		eyebrow  = fonts.menu,
		title    = fonts.huge,
		subtitle = fonts.menu,
		heading  = fonts.menu,     -- title of a compact panel
		item     = fonts.titlemenu, -- title menu rows
		body     = fonts.default,
		small    = fonts.default,
		mono     = fonts.console,
	},
}


-- the material in use; the editor switches to its own while it draws
ui.theme.material = ui.theme.materials.meadow
