world.gravity = 2000
world.mapambient = 0
world.maptitle = "debug: claws"
world.mapdescription = "Debug: get past claws in a corridor, over a wall, on two routes and over a pit."
world.nextmap = "title"
world.deadzone = 2000
world:setbackground("mountains")
world:setcolour("sky", "#4db3ff")
world:setcolour("accent", "#5cab4f")
world:setcolour("platform", "#ffb366")
world:setcolour("platform_top", "#5cab4f")
world:setcolour("platform_behind", "#785c36")
world:setcolour("platform_move", "#edab63")
world:setcolour("crate", "#e6d6b8")
-- the floor, broken by a pit, and a wall at each end
platforms:add({x=-400,y=0,w=4300,h=120,clip=true})
platforms:add({x=4700,y=0,w=1000,h=120,clip=true})
platforms:add({x=-460,y=-900,w=60,h=1020,clip=true})
platforms:add({x=5700,y=-900,w=60,h=1020,clip=true})
-- 1: a low corridor with three claws reaching the floor; run through
-- between their drops
platforms:add({x=300,y=-320,w=1200,h=40,clip=true})
enemies:add(585,-280,0,200,0,"claw")
enemies:add(835,-280,0,200,0,"claw")
enemies:add(1085,-280,0,200,0,"claw")
pickups:add(700,-30,"gem")
pickups:add(950,-30,"gem")
pickups:add(1200,-30,"gem")
-- 2: a shield, then a high hall with a block to jump, and a claw far
-- above it that reaches down to catch a jump
pickups:add(1600,-40,"shield")
platforms:add({x=1700,y=-800,w=700,h=40,clip=true})
platforms:add({x=2000,y=-160,w=60,h=160,clip=true})
enemies:add(2015,-760,0,520,0,"claw")
pickups:add(2015,-190,"gem")
-- 3: two ledges under a ceiling: a short claw over each, and a long
-- one over the gap between them that reaches the floor; under the
-- ledges is safe, but the gems are on them
platforms:add({x=2600,y=-520,w=1200,h=40,clip=true})
platforms:add({x=2800,y=-240,w=300,h=20,clip=true})
platforms:add({x=3300,y=-240,w=300,h=20,clip=true})
enemies:add(2935,-480,0,160,0,"claw")
enemies:add(3185,-480,0,400,0,"claw")
enemies:add(3435,-480,0,160,0,"claw")
pickups:add(2860,-270,"gem")
pickups:add(3020,-270,"gem")
pickups:add(3360,-270,"gem")
pickups:add(3520,-270,"gem")
-- 4: a pit, crossed on a moving platform under two claws that reach
-- it: jump their drops, or be carried off over the pit
platforms:add({x=3600,y=-120,w=80,h=20,clip=true})
platforms:add({x=3900,y=-460,w=800,h=40,clip=true})
platforms:add({x=3920,y=-20,w=160,h=20,clip=true,movex=true,movespeed=120,movedist=620})
enemies:add(4185,-420,0,320,0,"claw")
enemies:add(4435,-420,0,320,0,"claw")
pickups:add(4800,-40,"life")
portals:add(-300,-80,"spawn")
portals:add(5500,-60,"goal")
