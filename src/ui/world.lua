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
	the world look: UI drawn with the game's own textures, so menus look
	like part of a level. A panel is a platform (its texture, shaded edges,
	a surface along the top), content sits in a well (a hole in it), keys
	are crates and tabs are signposts. ui.theme.material sets the textures
	and colours; the widgets in widgets.lua draw with these.

	the textures come from the entity modules (platforms, crates), which
	load after ui, so they are looked up when drawing
--]]

local quads = setmetatable({}, { __mode = "k" })

-- draws a texture in grey, for a mono material
ui.greyshader = love.graphics.newShader([[
	vec4 effect(vec4 colour, Image texture, vec2 tc, vec2 sc) {
		vec4 p = Texel(texture, tc);
		float g = dot(p.rgb, vec3(0.299, 0.587, 0.114));
		return vec4(g, g, g, p.a) * colour;
	}
]])

-- a quad that tiles image over w x h, kept per image and size
local function tilequad(image, w, h)
	local byimage = quads[image]
	if not byimage then
		byimage = {}
		quads[image] = byimage
		image:setWrap("repeat", "repeat")
	end
	local key = math.floor(w) .. "x" .. math.floor(h)
	local q = byimage[key]
	if not q then
		q = love.graphics.newQuad(0, 0, w, h, image:getDimensions())
		byimage[key] = q
	end
	return q
end


-- r, g, b times f, with alpha a
local function tint(c, f, a)
	love.graphics.setColor(c[1] * f, c[2] * f, c[3] * f, (a or 1) * ui.alpha)
end


-- text with a drop shadow, for text on a textured panel
function ui.shadowprint(text, x, y, colour, alpha, limit, align)
	local a = (alpha or 1) * ui.alpha
	love.graphics.setColor(0, 0, 0, 0.6 * a * (colour[4] or 1))
	if limit then
		love.graphics.printf(text, x + 2, y + 2, limit, align)
	else
		love.graphics.print(text, x + 2, y + 2)
	end
	love.graphics.setColor(colour[1], colour[2], colour[3], (colour[4] or 1) * a)
	if limit then
		love.graphics.printf(text, x, y, limit, align)
	else
		love.graphics.print(text, x, y)
	end
end


--[[
	a platform: the material's texture in colour (the material's tint, or
	opts.tint), rounded, its left, right and bottom edges shaded as the
	world's platforms are, the material's surface along the top, and a
	drop shadow; a plain material fills it with its plain colour instead.
	The material may scale the texture (texscale), size the shaded edges
	(edges = {small, large}) and shade the top too (edgetop) opts: compact (smaller corners, shadow and edges),
	tint, surface = false, shadow = false, alpha
--]]
function ui.platform(x, y, w, h, opts)
	opts = opts or {}
	local m = ui.theme.material
	local a = opts.alpha or 1
	local r = opts.compact and ui.theme.radius.compact or ui.theme.radius.panel
	local texture = platforms.textures[m.texture]

	love.graphics.push("all")
	if opts.shadow ~= false then
		local sx, sy = 10, 14
		if opts.compact then sx, sy = 4, 6 end
		love.graphics.setColor(0, 0, 0, 0.38 * a * ui.alpha)
		love.graphics.rectangle("fill", x + sx, y + sy, w, h, r, r)
	end

	love.graphics.setStencilTest()
	love.graphics.stencil(function() love.graphics.rectangle("fill", x, y, w, h, r, r) end, "replace", 1)
	love.graphics.setStencilTest("greater", 0)
	if m.plain and not opts.tint then
		tint(m.plain, 1, a)
		love.graphics.rectangle("fill", x, y, w, h)
	else
		local ts = m.texscale or 1
		tint(opts.tint or m.tint, 1, a)
		love.graphics.draw(texture, tilequad(texture, w / ts, h / ts), x, y, 0, ts, ts)
	end

	-- shaded edges (as platforms:drawshadow); none if the material's are 0
	local small = w < 80 or h < 80
	local edge = m.edges and m.edges[small and 1 or 2] or (small and 5 or 14)
	if edge > 0 then
		-- lighter on grey, so a light cursor stays light
		love.graphics.setColor(0, 0, 0, (m.mono and 0.2 or 0.33) * a * ui.alpha)
		love.graphics.rectangle("fill", x + w - edge, y, edge, h - edge)
		love.graphics.rectangle("fill", x, y + h - edge, w, edge)
		love.graphics.rectangle("fill", x, y, edge, h - edge)
		if m.edgetop then
			love.graphics.rectangle("fill", x + edge, y, w - edge * 2, edge)
		end
	end

	love.graphics.setStencilTest()

	if m.outline then
		love.graphics.setColor(m.outline[1], m.outline[2], m.outline[3], 0.9 * a * ui.alpha)
		love.graphics.setLineWidth(2)
		love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2, r, r)
	end

	if opts.surface ~= false and m.surface then
		ui.surface(x, y, w, h, r, a)
	end
	love.graphics.pop()
end


-- the material's surface along the top edge of x, y, w, h (r: the box's
-- corner radius), centred on the edge as a platform's is
function ui.surface(x, y, w, h, r, alpha)
	local m = ui.theme.material
	if not m.surface then return end
	local surface = platforms.grass[m.surface]
	local sh = surface:getHeight()
	love.graphics.push("all")
	love.graphics.setStencilTest()
	love.graphics.stencil(function()
		love.graphics.rectangle("fill", x, y - sh / 2, w, h + sh / 2, r, r)
	end, "replace", 1)
	love.graphics.setStencilTest("greater", 0)
	tint(m.top, 1, alpha)
	love.graphics.draw(surface, tilequad(surface, w, sh), x, y - sh / 2)
	love.graphics.pop()
end


--[[
	a well: a hole in a platform panel to put content in. Dark, so text
	reads on it, with the platform's texture on its top and left inner
	walls (as holes:drawdepth shows a hole's depth); a plain material's
	has no walls, just an outline
--]]
function ui.well(x, y, w, h, alpha)
	local m = ui.theme.material
	local a = alpha or 1
	local r, d = ui.theme.radius.row, 8
	local texture = platforms.textures[m.texture]

	love.graphics.push("all")
	love.graphics.setStencilTest()
	love.graphics.setColor(0.05, 0.05, 0.07, 0.88 * a * ui.alpha)
	love.graphics.rectangle("fill", x, y, w, h, r, r)

	if m.plain then
		love.graphics.setColor(0, 0, 0, 0.6 * a * ui.alpha)
		love.graphics.setLineWidth(1)
		love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, r, r)
		love.graphics.pop()
		return
	end

	-- the inner walls, inside the well's rounded box
	local function wall(points, f)
		love.graphics.setStencilTest()
		love.graphics.stencil(function() love.graphics.rectangle("fill", x, y, w, h, r, r) end, "replace", 1)
		love.graphics.stencil(function() love.graphics.polygon("fill", points) end, "increment", 1, true)
		love.graphics.setStencilTest("equal", 2)
		if m.plain then
			tint(m.plain, f, a)
			love.graphics.rectangle("fill", x, y, w, h)
		else
			tint(m.tint, f, a)
			love.graphics.draw(texture, tilequad(texture, w, h), x, y)
		end
	end
	wall({ x, y, x + w, y, x + w - d, y + d, x + d, y + d }, 0.55)
	wall({ x, y, x + d, y + d, x + d, y + h, x, y + h }, 0.38)
	love.graphics.setStencilTest()

	-- where the walls end
	love.graphics.setColor(0, 0, 0, 0.5 * a * ui.alpha)
	love.graphics.setLineWidth(1)
	love.graphics.line(x + d, y + h - 1, x + d, y + d + 0.5, x + w - 1, y + d + 0.5)
	love.graphics.pop()
end


-- a crate, darkened in the middle for a key name to read on
function ui.crate(x, y, w, h, alpha)
	local a = alpha or 1
	local image = crates.textures[1]
	love.graphics.push("all")
	if ui.theme.material.mono then
		love.graphics.setShader(ui.greyshader)
		love.graphics.setColor(0.7, 0.7, 0.72, a * ui.alpha)
	else
		love.graphics.setColor(0.9, 0.84, 0.72, a * ui.alpha)
	end
	love.graphics.draw(image, x, y, 0, w / image:getWidth(), h / image:getHeight())
	love.graphics.setShader()
	if ui.theme.material.mono then
		love.graphics.setColor(0.04, 0.04, 0.05, 0.62 * a * ui.alpha)
	else
		love.graphics.setColor(0.08, 0.05, 0.02, 0.62 * a * ui.alpha)
	end
	love.graphics.rectangle("fill", x + 3, y + 3, w - 6, h - 6, 3, 3)
	love.graphics.pop()
end


--[[
	a signpost: a wooden board pointing right, on a short post. lit: the
	chosen one, in full colour and raised a little; the rest darker
--]]
function ui.signpost(x, y, w, h, lit, hovered, alpha)
	local a = alpha or 1
	local m = ui.theme.material
	local wood = platforms.textures[m.wood]
	local tip = math.floor(h / 2)
	if lit then y = y - 2 end
	local board = { x, y, x + w - tip, y, x + w, y + tip, x + w - tip, y + h, x, y + h }

	love.graphics.push("all")
	-- the post, behind the board
	local post = m.mono and { 0.16, 0.16, 0.17 } or { 0.22, 0.13, 0.07 }
	love.graphics.setColor(post[1], post[2], post[3], a * ui.alpha)
	love.graphics.rectangle("fill", x + 10, y + h - 2, 6, lit and 8 or 6)
	-- shadow
	love.graphics.setColor(0, 0, 0, 0.35 * a * ui.alpha)
	love.graphics.polygon("fill", x + 3, y + 4, x + w - tip + 3, y + 4, x + w + 3, y + tip + 4,
		x + w - tip + 3, y + h + 4, x + 3, y + h + 4)

	love.graphics.setStencilTest()
	love.graphics.stencil(function() love.graphics.polygon("fill", board) end, "replace", 1)
	love.graphics.setStencilTest("greater", 0)
	local f = lit and 1.35 or (hovered and 0.85 or 0.62)
	if m.mono then
		-- grey: the chosen one much lighter than the rest
		love.graphics.setShader(ui.greyshader)
		f = lit and 1.5 or (hovered and 0.8 or 0.5)
	end
	love.graphics.setColor(f, f, f, a * ui.alpha)
	love.graphics.draw(wood, tilequad(wood, w, h), x, y)
	love.graphics.setShader()
	-- a lit top edge and a shaded bottom one
	love.graphics.setColor(1, 1, 1, 0.12 * a * ui.alpha)
	love.graphics.rectangle("fill", x, y, w, 2)
	love.graphics.setColor(0, 0, 0, 0.3 * a * ui.alpha)
	love.graphics.rectangle("fill", x, y + h - 4, w, 4)
	love.graphics.setStencilTest()

	local line = m.mono and { 0.08, 0.08, 0.09 } or { 0.15, 0.08, 0.03 }
	love.graphics.setColor(line[1], line[2], line[3], 0.9 * a * ui.alpha)
	love.graphics.setLineWidth(1.5)
	love.graphics.polygon("line", board)
	-- two nails
	love.graphics.setColor(0.75, 0.72, 0.65, a * ui.alpha)
	love.graphics.circle("fill", x + 6, y + 5, 1.5)
	love.graphics.circle("fill", x + 6, y + h - 6, 1.5)
	love.graphics.pop()
	return y
end
