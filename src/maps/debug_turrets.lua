world.gravity = 2000
world.mapmusic = 0
world.mapambient = 0
world.maptitle = "debug: turrets"
world.mapdescription = "Debug: run past turrets on floors, ledges, walls and ceilings."
world.nextmap = "title"
world.deadzone = 2000
world:settheme("sunny")
world:setbackground("mountains")
-- the floor, and a wall at each end
platforms:add(-400,0,4600,120,true,false,false,0,0,false,0,1)
platforms:add(-460,-700,60,820,true,false,false,0,0,false,0,1)
platforms:add(4200,-700,60,820,true,false,false,0,0,false,0,1)
-- 1: a turret on the floor, with a block and crates to hide behind
platforms:add(480,-90,40,90,true,false,false,0,0,false,0,1)
crates:add(860,-50,"gem")
crates:add(860,-100,"gem")
enemies:add(1060,-32,0,0,0,"turret")
-- 2: a ledge to run under, with a turret under it facing down
platforms:add(1300,-60,120,60,true,false,false,0,0,false,0,1)
platforms:add(1520,-200,480,20,true,false,false,0,0,false,0,1)
enemies:add(1740,-180,0,0,2,"turret")
-- 3: a pillar to climb, with a turret on its far side, and steps on
-- past it
platforms:add(1960,-120,100,20,true,false,false,0,0,false,0,1)
platforms:add(2100,-240,60,240,true,false,false,0,0,false,0,1)
enemies:add(2160,-190,0,0,1,"turret")
platforms:add(2280,-150,140,20,true,false,false,0,0,false,0,1)
platforms:add(2500,-270,160,20,true,false,false,0,0,false,0,1)
platforms:add(2740,-150,140,20,true,false,false,0,0,false,0,1)
-- and one on a ledge above the steps
enemies:add(2558,-302,0,0,0,"turret")
-- 4: a hanging wall to pass under, with a turret on its far side that
-- sees you once you're past, and two on the floor beyond
platforms:add(3200,-700,60,560,true,false,false,0,0,false,0,1)
enemies:add(3260,-260,0,0,1,"turret")
enemies:add(3560,-32,0,0,0,"turret")
crates:add(3420,-50,"gem")
enemies:add(3800,-32,0,0,0,"turret")
portals:add(-300,-80,"spawn")
portals:add(4060,-60,"goal")
