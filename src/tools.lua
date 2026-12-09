-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--global functions
tools = {}

function math.round(num, idp)
	-- round integer to decimal places
	local mult = 10^(idp or 0)
	return math.floor(num * mult + 0.5) / mult
end


function ripairs(t)
	--same as ipairs, but itterate from last to first
	local function ripairs_it(t,i)
		i=i-1
		local v=t[i]
		if v==nil then return v end
		return i,v
	end
	return ripairs_it, t, #t+1
end


function split(s, delimiter)
	--split string into a table
    local result = {};
    for match in (s..delimiter):gmatch("(.-)"..delimiter) do
        table.insert(result, match);
    end
    return result;
end


function table.concat(t1,t2)
    for i=1,#t2 do
        t1[#t1+1] = t2[i]
    end
    return t1
end


function table.copy(t)
    local t2 = {}
    for k,v in pairs(t) do
       t2[k] = v
    end
    return t2
 end


-- a deep copy of t: plain tables copied all the way down, each once (shared
-- and cyclic references stay so in the copy); tables with a metatable (HC
-- shapes, objects), functions and userdata (images, meshes, quads) shared
function table.deepcopy(t, memo)
	if type(t) ~= "table" or getmetatable(t) then return t end
	memo = memo or {}
	if memo[t] then return memo[t] end
	local t2 = {}
	memo[t] = t2
	for k, v in pairs(t) do
		t2[table.deepcopy(k, memo)] = table.deepcopy(v, memo)
	end
	return t2
end


function table.dump(o)
   if type(o) == 'table' then
      local s = '{ '
      for k,v in pairs(o) do
         if type(k) ~= 'number' then k = '"'..k..'"' end
         s = s .. '['..k..'] = ' .. table.dump(v) .. ','
      end
      return s .. '} '
   else
      return tostring(o)
   end
end


-- every image gets mipmaps (smaller copies LÖVE makes as it loads them),
-- so one drawn smaller than it is, as when the editor zooms out, is
-- smoothed rather than grainy; drawn 1:1 or larger they change nothing.
-- An image given its own settings keeps them.
local _newImage = love.graphics.newImage
function love.graphics.newImage(source, settings)
	if settings then return _newImage(source, settings) end
	local img = _newImage(source, { mipmaps = true })
	img:setMipmapFilter("linear")
	return img
end
