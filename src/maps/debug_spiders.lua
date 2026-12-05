world.gravity = 2000
world.mapmusic = 0
world.mapambient = 0
world.maptitle = "debug: spiders"
world.mapdescription = "Debug: get past spiders in a corridor, over a wall, on two routes and over a pit."
world.nextmap = "title"
world.deadzone = 2000
world:settheme("sunny")
world:setbackground("mountains")
-- the floor, broken by a pit, and a wall at each end
platforms:add(-400,0,4300,120,true,false,false,0,0,false,0,1)
platforms:add(4700,0,1000,120,true,false,false,0,0,false,0,1)
platforms:add(-460,-900,60,1020,true,false,false,0,0,false,0,1)
platforms:add(5700,-900,60,1020,true,false,false,0,0,false,0,1)
-- 1: a low corridor with three spiders reaching the floor; run through
-- between their drops
platforms:add(300,-320,1200,40,true,false,false,0,0,false,0,1)
enemies:add(585,-280,0,200,0,"spider")
enemies:add(835,-280,0,200,0,"spider")
enemies:add(1085,-280,0,200,0,"spider")
pickups:add(700,-40,"gem")
pickups:add(950,-40,"gem")
pickups:add(1200,-40,"gem")
-- 2: a shield, then a high hall with a block to jump, and a spider far
-- above it that reaches down to catch a jump
pickups:add(1600,-60,"shield")
platforms:add(1700,-800,700,40,true,false,false,0,0,false,0,1)
platforms:add(2000,-160,60,160,true,false,false,0,0,false,0,1)
enemies:add(2015,-760,0,520,0,"spider")
pickups:add(2015,-230,"gem")
-- 3: two ledges under a ceiling: a short spider over each, and a long
-- one over the gap between them that reaches the floor; under the
-- ledges is safe, but the gems are on them
platforms:add(2600,-520,1200,40,true,false,false,0,0,false,0,1)
platforms:add(2800,-240,300,20,true,false,false,0,0,false,0,1)
platforms:add(3300,-240,300,20,true,false,false,0,0,false,0,1)
enemies:add(2935,-480,0,160,0,"spider")
enemies:add(3185,-480,0,400,0,"spider")
enemies:add(3435,-480,0,160,0,"spider")
pickups:add(2860,-280,"gem")
pickups:add(3020,-280,"gem")
pickups:add(3360,-280,"gem")
pickups:add(3520,-280,"gem")
-- 4: a pit, crossed on a moving platform under two spiders that reach
-- it: jump their drops, or be carried off over the pit
platforms:add(3600,-120,80,20,true,false,false,0,0,false,0,1)
platforms:add(3900,-460,800,40,true,false,false,0,0,false,0,1)
platforms:add(3920,-20,160,20,true,true,false,120,620,false,0,1)
enemies:add(4185,-420,0,320,0,"spider")
enemies:add(4435,-420,0,320,0,"spider")
pickups:add(4800,-60,"life")
portals:add(-300,-80,"spawn")
portals:add(5500,-60,"goal")
