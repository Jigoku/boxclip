-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

-- the themes: starting sets of colours for a map, picked in the editor (T,
-- or F2). A map keeps the colours themselves, so changing one here leaves
-- maps already saved as they are.
-- Each gives every colour slot (world.colourslots) as "#rrggbb"; accent is
-- the background's front layers. nostars: no stars, however dark its sky,
-- for one indoors or underground
return {
	autumn = {
		sky = "#4db3ff", accent = "#e96254",
		platform = "#b6a560", platform_top = "#e96254",
		platform_behind = "#807366", platform_move = "#edab63",
		crate = "#e6d6b8",
	},
	default = {
		sky = "#4db3ff", accent = "#8c8c8c",
		platform = "#dcdcdc", platform_top = "#8c8c8c",
		platform_behind = "#a0a0a0", platform_move = "#646464",
		crate = "#ffffff",
	},
	dust = {
		sky = "#4db3ff", accent = "#875014",
		platform = "#ae4d2b", platform_top = "#875014",
		platform_behind = "#966446", platform_move = "#902f0d",
		crate = "#c8aaaa",
	},
	frost = {
		sky = "#4db3ff", accent = "#aab4be",
		platform = "#78bec8", platform_top = "#aab4be",
		platform_behind = "#3c828c", platform_move = "#73aaaa",
		crate = "#c8ffff",
	},
	mist = {
		sky = "#4db3ff", accent = "#6ea050",
		platform = "#a0aaaa", platform_top = "#6ea050",
		platform_behind = "#aa8caa", platform_move = "#aaaaaa",
		crate = "#c8aaaa",
	},
	neon = {
		sky = "#4db3ff", accent = "#964486",
		platform = "#21fadc", platform_top = "#964486",
		platform_behind = "#aa517b", platform_move = "#6cd0c5",
		crate = "#add7e6",
	},
	-- a moonlit night: a deep sky, dim blue platforms and dark trees, so
	-- lanterns and other lights stand out
	night = {
		sky = "#0c1228", accent = "#1e2a46",
		platform = "#525c7c", platform_top = "#46707c",
		platform_behind = "#303652", platform_move = "#605888",
		crate = "#9696ba",
	},
	sunny = {
		sky = "#4db3ff", accent = "#5cab4f",
		platform = "#ffb366", platform_top = "#5cab4f",
		platform_behind = "#785c36", platform_move = "#edab63",
		crate = "#e6d6b8",
	},
	swamp = {
		sky = "#4db3ff", accent = "#326900",
		platform = "#af9b46", platform_top = "#326900",
		platform_behind = "#507450", platform_move = "#755d4d",
		crate = "#af9b46",
	},
	-- an underground bonus room: a black sky with no stars (best with no
	-- background), deep blue brick walls (platform texture 2), dimmer blue
	-- ledges behind, and gold crates and amber moving platforms that shine
	-- out of the dark
	vault = {
		sky = "#06060e", accent = "#121830",
		platform = "#5c8adc", platform_top = "#78aae6",
		platform_behind = "#5070b4", platform_move = "#e6a046",
		crate = "#ffcd6e",
		nostars = true,
	},
}
