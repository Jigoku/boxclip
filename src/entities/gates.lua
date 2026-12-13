-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	Gates: an iron portcullis, 32px wide, its height dragged out in the
	editor. Shut it's a wall (physics:crates stops what moves into it);
	once the enemies it waits for are killed, its bars slide up into its
	housing and it stays open. It waits for the enemies (any type that can
	be killed) whose link id is its link; with no link, or no enemy with
	it, it stays shut. It opens only in game mode, and
	how far (open, 0 to 1) is on the gate, so a death puts it back as it
	was at the checkpoint. The images are made by tools/gengate.py
--]]

gates = {}
gates.path = "data/images/gates/"
gates.housing = love.graphics.newImage(gates.path .. "housing.png")
gates.bars = love.graphics.newImage(gates.path .. "bars.png")
gates.bars:setWrap("clamp", "repeat")
gates.tips = love.graphics.newImage(gates.path .. "tips.png")
-- the bars, drawn through this, its viewport moved as they slide up
gates.quad = love.graphics.newQuad(0, 0, 1, 1, gates.bars:getDimensions())

gates.w = 32
gates.minh = 64
-- seconds to open
gates.opentime = 1.5

entities:register("gate", gates, {
	draworder = 35, updateorder = 115, saveorder = 75,
	tab = "Hazards",
	mmap = {0.7, 0.75, 0.85, 1}, -- iron: pale steel
	save = function(e)
		local link = e.link and "," .. e.link or ""
		return "gates:add(" .. math.round(e.x) .. "," .. math.round(e.y) .. "," .. math.round(e.h) .. link .. ")"
	end,
	-- link mode (K): a killable enemy or lever joins or leaves its group
	link = function(e, target) return gates:link(e, target) end,
	links = function(e) return gates:links(e) end,
})
entities:palette("gate", "gate", {
	drag = function(x, y, w, h) gates:add(x, y, h) end,
	thumbarea = { 32, 120 },
	subtitle = function() return "opens when its enemies are killed" end,
})


-- link: the link id of the enemies it waits for (nil: none, it stays shut)
function gates:add(x, y, h, link)
	local e = {
		x = x or 0,
		y = y or 0,
		w = self.w,
		h = math.max(self.minh, h or 128),
		group = "gate",
		link = tonumber(link),
		open = 0,
		opening = false,
	}
	-- the shut part, kept up to date (gates:refit)
	e.box = { x = e.x, y = e.y, w = e.w, h = e.h }
	table.insert(world.entities.gate, e)
	return e
end


-- how far its bars travel up into the housing
function gates:travel(e)
	return e.h - self.housing:getHeight()
end


-- the shut part's box from where it is and how open: from its top to its
-- bars' tips
function gates:refit(e)
	local b = e.box
	b.x, b.y, b.w = e.x, e.y, e.w
	b.h = e.h - self:travel(e) * e.open
end


-- the solid part of a gate, as x, y, w, h; nil once it's open
function gates:solid(e)
	if e.open >= 1 then return nil end
	local b = e.box
	return b.x, b.y, b.w, b.h
end


-- the lowest link id no enemy, gate or lever has
function gates:freelink()
	local used = {}
	for _, enemy in ipairs(world.entities.enemy) do
		if enemy.link then used[enemy.link] = true end
	end
	for _, g in ipairs(world.entities.gate) do
		if g.link then used[g.link] = true end
	end
	for _, lever in ipairs(world.entities.lever) do
		if lever.link then used[lever.link] = true end
	end
	local id = 1
	while used[id] do id = id + 1 end
	return id
end


-- link mode (K) from gate e onto target: nil unlinks the gate; an enemy
-- that can be killed or a lever joins its group, or leaves it if already in it
function gates:link(e, target)
	if not target then
		e.link = nil
		return true
	end
	local def = target.group == "enemy" and enemies.types[target.type]
	if not (target.group == "lever" or (def and def.killable)) then
		return false, "A gate links to a lever or an enemy that can be killed"
	end
	if e.link and target.link == e.link then
		target.link = nil
		return true
	end
	e.link = e.link or target.link or self:freelink()
	target.link = e.link
	return true
end


-- the targets linked to a gate, for the editor's link lines
function gates:links(e)
	local t = self:waitlist(e)
	if e.link then
		for _, lever in ipairs(world.entities.lever) do
			if lever.link == e.link then t[#t + 1] = lever end
		end
	end
	return t
end


-- whether gate e waits for an enemy: one with its link id
function gates:waitsfor(e, enemy)
	return e.link ~= nil and enemy.link == e.link
end


-- the enemies gate e waits for, dead or alive
function gates:waitlist(e)
	local t = {}
	if not e.link then return t end
	for _, enemy in ipairs(world.entities.enemy) do
		if self:waitsfor(e, enemy) then t[#t + 1] = enemy end
	end
	return t
end


function gates:update(dt)
	for _, e in ipairs(world.entities.gate) do
		-- (moved in the editor: the box follows)
		if mode == "game" and e.open < 1 then
			if not e.opening then
				-- a touched lever opens it immediately; otherwise, open
				-- once it has enemies and every one is dead
				local list = self:waitlist(e)
				local waiting = #list == 0
				for _, enemy in ipairs(list) do
					if enemy.alive then waiting = true break end
				end
				local pulled = false
				if e.link then
					for _, lever in ipairs(world.entities.lever) do
						if lever.link == e.link and lever.active then
							pulled = true
							break
						end
					end
				end
				if pulled or not waiting then
					e.opening = true
					if world:inview(e) then sound:play(sound.effects["creek"]) end
					console:debug("gate", "gate at %d,%d opens", math.round(e.x), math.round(e.y))
				end
			end
			if e.opening then e.open = math.min(1, e.open + dt / self.opentime) end
		end
		self:refit(e)
	end
end


function gates:draw()
	local count = 0
	local hh = self.housing:getHeight()
	local th = self.tips:getHeight()
	for _, e in ipairs(world.entities.gate) do
		if world:inview(e) then
			count = count + 1
			love.graphics.setColor(1, 1, 1, 1)
			-- the bars, risen by how open it is: what's gone up into the
			-- housing isn't drawn, as the quad shows only below it
			local risen = self:travel(e) * e.open
			local top, bottom = e.y + hh, e.y + e.h - th - risen
			if bottom > top then
				self.quad:setViewport(0, risen, e.w, bottom - top)
				love.graphics.draw(self.bars, self.quad, e.x, top)
			end
			if bottom + th > top then
				love.graphics.draw(self.tips, e.x, bottom)
			end
			love.graphics.draw(self.housing, e.x, e.y)

			if editing or game.debug then
				local x, y, w, h = self:solid(e)
				if x then entities:debugbox(x, y, w, h, { 1, 0.58, 0, 1 }) end
			end
		end
	end
	world.gates = count
end
