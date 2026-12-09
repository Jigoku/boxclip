-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

-- snapping in the editor: the grid's step, snapping a value or an
-- entity's anchor to it, and N turning snapping off and on


-- N: entities snap to the grid, or move freely (the grid still shows)
function editor:togglesnap()
	self.snapping = not self.snapping
	self:toast("Snapping: " .. (self.snapping and "on" or "off"))
end


function editor:snapsize()
	return self.gridscale * self.gridunit
end


-- how visible the grid is, 0 - 1: it fades out as zooming out brings its
-- lines closer than gridfadepx[2] pixels apart, and is gone (not drawn)
-- at gridfadepx[1]
function editor:gridfade()
	local apart = self:snapsize() * camera.scale
	local low, high = self.gridfadepx[1], self.gridfadepx[2]
	return math.max(0, math.min(1, (apart - low) / (high - low)))
end


-- the snap step in use: the grid's, or 0 with no grid or snapping off (N)
function editor:snapstep()
	return self.snapping and self:snapsize() or 0
end


function editor:snap(value)
	local size = self:snapstep()
	if size <= 0 then return value end
	return math.floor(value / size + 0.5) * size
end


-- an entity's anchor, the point that snaps to the grid as it moves: its
-- top left (where it starts, for a mover; a swing's pivot)
function editor:anchor(e)
	return e.xorigin or e.x, e.yorigin or e.y
end


-- the next grid line from a, a whole snap step on in direction dir (1 or
-- -1), or a step of size on from a with snapping off
function editor:stepfrom(a, dir, size)
	local step = self:snapstep()
	if step <= 0 then return a + dir * size end
	local on = a / step
	on = dir > 0 and math.floor(on + 1e-9) or math.ceil(on - 1e-9)
	return (on + dir) * step
end


-- the point nearest x, y on the line from ax, ay to bx, by
function editor:nearestonline(x, y, ax, ay, bx, by)
	local dx, dy = bx - ax, by - ay
	local len = dx * dx + dy * dy
	if len == 0 then return ax, ay end
	local t = math.max(0, math.min(1, ((x - ax) * dx + (y - ay) * dy) / len))
	return ax + dx * t, ay + dy * t
end
