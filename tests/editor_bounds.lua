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
	editor_bounds: in the editor, an entity's selectable area
	(editor:bounds) must not change while it animates in place, or the
	selection box moves under the cursor
--]]

-- enemies moved by physics (gravity, walking, hopping); their bounds
-- follow real movement, not an animation, so they are allowed to change
local physicsmovers = { walker = true, roamer = true, hopper = true, blob = true, goblin = true, shadow = true }

local function key(e)
	return e.group .. (e.type and ":" .. e.type or "")
end

for _, m in ipairs(T.maps()) do
	T.job("bounds " .. m, {
		frames = 120,
		setup = function(job)
			T.loadmap(m, "editing")
			job.seen = {}
		end,
		each = function(job)
			for _, group in ipairs(editor.entorder) do
				for _, e in ipairs(world.entities[group]) do
					local b = { editor:bounds(e) }
					local first = job.seen[e]
					if not first then
						job.seen[e] = b
					elseif not (e.group == "enemy" and physicsmovers[e.type]) then
						for i = 1, 4 do
							if math.abs(b[i] - first[i]) > 0.5 then
								T.fail("%s: %s bounds moved while animating", m, key(e))
								job.seen[e] = b -- report each change once
								break
							end
						end
					end
				end
			end
		end,
	})
end


-- with the mouse held over each animated type, the selection box
-- (what the editor draws) stays where it is. Only uses editor.selbox,
-- so it also runs against older code. dy: where to aim below the placed
-- position (birds and bees fly 10-30px below it)
local hovertypes = {
	{ "coin",  function() coins:add(0, -400) end },
	{ "tip",   function() tips:add(0, -400, "tip") end },
	{ "bird",  function() enemies:add(0, -400, 100, 100, 0, "bird") end, 20 },
	{ "bee",   function() enemies:add(0, -400, 100, 100, 0, "bee") end, 20 },
	{ "spike_timer", function() enemies:add(0, -400, 0, 0, 0, "spike_timer") end },
}

for _, h in ipairs(hovertypes) do
	T.job("hover " .. h[1], {
		frames = 120,
		setup = function(job)
			T.loadmap("newmap.lua", "editing")
			-- no gravity: only animation is tested here (a hovered coin
			-- falls; see "placed pickup drops" in tests/editor.lua).
			-- the next map load sets gravity again
			world.gravity = 0
			-- only the entity under test, so nothing else can be selected
			for _, list in pairs(world.entities) do
				for i = #list, 1, -1 do table.remove(list, i) end
			end
			h[2]()
			for _, list in pairs(world.entities) do
				if list[1] then job.e = list[1] end
			end
			local e = job.e
			job.mx = (e.xorigin or e.x) + e.w/2
			job.my = (e.yorigin or e.y) + e.h/2 + (h[3] or 0)
			camera.x, camera.y = job.mx, job.my
		end,
		each = function(job)
			-- keep the entity on screen (selection only checks entities in
			-- view, and the camera follows the player) and the mouse still over it
			camera.x, camera.y = job.mx, job.my
			editor.mouse.x, editor.mouse.y = job.mx, job.my
			editor.mouse.rawx, editor.mouse.rawy = job.mx, job.my
			local sb = editor.selbox
			if job.frame < 5 then return end
			if editor.entity_selected ~= job.e or not sb then
				T.fail("%s: not selected while hovered (frame %d)", h[1], job.frame)
				job.frames = job.frame
			elseif not job.sb then
				job.sb = { sb.x, sb.y, sb.w, sb.h }
			elseif job.sb[1] ~= sb.x or job.sb[2] ~= sb.y or job.sb[3] ~= sb.w or job.sb[4] ~= sb.h then
				T.fail("%s: selection box moved (frame %d)", h[1], job.frame)
				job.frames = job.frame
			end
		end,
	})
end
