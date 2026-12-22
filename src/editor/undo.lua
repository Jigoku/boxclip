-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	Undo and redo (Ctrl+Z, Ctrl+Shift+Z). A step is the whole map as it
	would be saved (mapio:maptext), from before a change. Changes are found
	rather than announced: each input event in the editor is wrapped in
	beginchange / endchange (input.lua; not while play testing, nor the
	wheel's zoom and palette steps), and if the map's text differs
	after, the text from before is a step. So is a held [ / ], and a whole
	shape mode session (editor:startshape to editor:endshape). Repeats of
	the wheel or a nudge close together are one step. Undoing loads a step
	back in place (editor:restore), keeping the camera, the player and the
	score; loading a map (world:init) clears the steps.
--]]

editor.undos = {}      -- steps back, the last the most recent
editor.redos = {}      -- steps undone, to go forward again
editor.undomax = 100   -- steps kept
editor.undomerge = 0.75 -- seconds: repeats within this are one step
editor.changedepth = 0 -- changes open (nested: a shape session spans many)
editor.changebefore = nil -- the map's text when the outermost one began
editor.changelabel = nil
editor.lastchange = nil -- { label, time } of the last step, to merge repeats


function editor:clearundo()
	self.undos, self.redos = {}, {}
	self.changedepth, self.changebefore, self.lastchange = 0, nil, nil
	self.mousechange, self.attrheld = false, false
end


-- a change may begin: the map's text now, unless one is already open.
-- merge: repeats of the same label close together make one step
function editor:beginchange(label, merge)
	self.changedepth = self.changedepth + 1
	if self.changedepth == 1 then
		self.changebefore = mapio:maptext()
		self.changelabel = label
		self.changemerge = merge
	end
end


-- the change ends: a step, if the map is any different
function editor:endchange()
	if self.changedepth == 0 then return end
	self.changedepth = self.changedepth - 1
	if self.changedepth > 0 then return end

	local before = self.changebefore
	self.changebefore = nil
	-- (none if undone or redone meanwhile, or the editor was left)
	if not before or mode ~= "editing" then return end
	if mapio:maptext() == before then return end

	local now, last = love.timer.getTime(), self.lastchange
	local merged = self.changemerge and last and last.label == self.changelabel
		and now - last.time < self.undomerge
	if not merged then
		table.insert(self.undos, before)
		if #self.undos > self.undomax then table.remove(self.undos, 1) end
	end
	self.lastchange = { label = self.changelabel, time = now }
	self.redos = {}
end


-- one step back (or forward, again): the map now goes on the other list
local function step(self, from, to, done, none)
	if self.shaping then return end
	local text = from[#from]
	if not text then
		self:notice({ none })
		return
	end
	local now = mapio:maptext()
	if not self:restore(text) then
		self:notice({ "That step can't be loaded" })
		return
	end
	table.remove(from)
	table.insert(to, now)
	-- not a change of its own (input.lua wraps this key press in one)
	self.changebefore, self.lastchange = nil, nil
	self:notice({ done, "(" .. #self.undos .. " back, " .. #self.redos .. " forward)" })
end

function editor:undo() step(self, self.undos, self.redos, "Undone", "Nothing to undo") end
function editor:redo() step(self, self.redos, self.undos, "Redone", "Nothing to redo") end


-- the map loaded from a step's text, in place: the camera, the player,
-- the score and time are kept, and nothing is left selected; its music and
-- ambient sound play if they changed. False, with the map left alone, if
-- the text can't be loaded
function editor:restore(text)
	local todo, err = mapio:check(text, "undo")
	if not todo then
		console:error("editor", "undo step failed to load: %s", err)
		return false
	end

	local keep = { score = world.score, gems = world.gems, time = world.time, complete = world.complete }
	local music, ambient = world.mapmusic, world.mapambient
	self:clearsel()
	self.selbox, self.selname = nil, "null"
	self.dragging, self.drawsel = false, false

	world:reset()
	world:setdefaults()
	local ok, runerr = mapio:run(todo)
	if not ok then console:error("editor", "undo step failed to load: %s", tostring(runerr)) end
	for k, v in pairs(keep) do world[k] = v end
	-- the step's own music and ambient sound, if they differ
	if world.mapmusic ~= music then sound:playbgm(world.mapmusic) end
	if world.mapambient ~= ambient then sound:playambient(world.mapambient) end

	for _, portal in ipairs(world.entities.portal) do
		if portal.type == "spawn" then player.spawnX, player.spawnY = portal.x, portal.y end
	end
	collision:rebuild()
	-- undone while play testing: the step is the map play testing goes on from
	if not editing then self:startplaytest() end
	return true
end


-- Ctrl+Z, Ctrl+Shift+Z; true if the key was one of them
function editor:undokey(key)
	if key ~= self.binds.undo or not love.keyboard.isDown("lctrl", "rctrl") then return false end
	if love.keyboard.isDown("lshift", "rshift") then self:redo() else self:undo() end
	return true
end
