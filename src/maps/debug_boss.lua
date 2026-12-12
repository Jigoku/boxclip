world.gravity = 2000
world.mapambient = 0
world.maptitle = "debug: boss"
world.mapdescription = "Debug: dodge the brute's boulders, jump on it while it's tired, and the gate past it opens."
world.nextmap = "title"
world.deadzone = 2000
world:settheme("vault")
world:setbackground("mountains")
-- the floor, a wall at each end, and the arena's ceiling
platforms:add({x=-500,y=0,w=2900,h=120,clip=true})
platforms:add({x=-560,y=-900,w=60,h=1020,clip=true})
platforms:add({x=2400,y=-900,w=60,h=1020,clip=true})
platforms:add({x=600,y=-620,w=1800,h=60,clip=true})
-- the arena's near wall, hanging from the ceiling: walk in under it
platforms:add({x=600,y=-560,w=60,h=380,clip=true})
-- low ledges to jump to while dodging
platforms:add({x=880,y=-130,w=160,h=20,clip=true})
platforms:add({x=1200,y=-250,w=160,h=20,clip=true})
platforms:add({x=1520,y=-130,w=160,h=20,clip=true})
checkpoints:add(300,-60,1)
-- the brute, three throws before it tires, and the gate past it, up to
-- the ceiling, waiting for any brute
enemies:add(1900,-112,0,3,0,"brute")
gates:add(2160,-560,560)
portals:add(-300,-80,"spawn")
portals:add(2280,-60,"goal")
