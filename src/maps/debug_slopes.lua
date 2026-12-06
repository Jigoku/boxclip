world.gravity = 2000
world.mapmusic = "sounds/music/happy.ogg"
world.mapambient = 0
world.maptitle = "debug: slopes"
world.mapdescription = "Debug: shaped platforms. Hills, a hexagon, a valley, an overhang, a steep wall and a shaped lift."
world.nextmap = "title"
world.deadzone = 2000
world:settheme("sunny")
world:setbackground("mountains")
platforms:add(-600,-900,200,1020,true,false,false,0,0,false,0,1)
platforms:add(-400,0,2400,120,true,false,false,0,0,false,0,1)
platforms:add(2500,0,1700,120,true,false,false,0,0,false,0,1)
platforms:add(4200,-900,200,1020,true,false,false,0,0,false,0,1)
-- a hill: up at 37 degrees, a flat top, down again
platforms:add(400,-230,800,230,true,false,false,0,0,false,0,1,2,false,{0,230,300,0,500,0,800,230})
-- a hexagon in the air, solid: stand on its top, bump its underside
platforms:add(1480,-460,240,208,true,false,false,0,0,false,0,1,2,false,{60,0,180,0,240,104,180,208,60,208,0,104})
-- a valley in the ground
platforms:add(2000,0,500,120,true,false,false,0,0,false,0,1,2,false,{0,0,250,110,500,0,500,120,0,120})
-- an overhang, its underside sloping down to the left
platforms:add(2800,-330,400,150,true,false,false,0,0,false,0,1,2,false,{0,0,400,0,0,150})
-- a steep wall (too steep to stand on) with a flat top
platforms:add(3300,-300,200,300,true,false,false,0,0,false,0,1,2,false,{0,300,110,0,200,0,200,300})
-- a shaped one-way lift, moving side to side
platforms:add(3600,-250,160,30,false,true,false,100,300,false,0,1,2,false,{0,0,160,0,130,30,30,30})
portals:add(0,-80,"spawn")
portals:add(4000,-60,"goal")
