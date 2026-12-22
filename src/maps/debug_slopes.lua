world.gravity = 2000
world.mapmusic = "sounds/music/happy.ogg"
world.mapambient = 0
world.maptitle = "debug: slopes"
world.mapdescription = "Debug: shaped platforms. Hills, a hexagon, a valley, an overhang, a steep wall and a shaped lift."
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
platforms:add({x=-600,y=-900,w=200,h=1020,clip=true})
platforms:add({x=-400,y=0,w=2400,h=120,clip=true})
platforms:add({x=2500,y=0,w=1700,h=120,clip=true})
platforms:add({x=4200,y=-900,w=200,h=1020,clip=true})
-- a hill: up at 37 degrees, a flat top, down again
platforms:add({x=400,y=-230,w=800,h=230,clip=true,points={0,230,300,0,500,0,800,230}})
-- a hexagon in the air, solid: stand on its top, bump its underside
platforms:add({x=1480,y=-460,w=240,h=208,clip=true,points={60,0,180,0,240,104,180,208,60,208,0,104}})
-- a valley in the ground
platforms:add({x=2000,y=0,w=500,h=120,clip=true,points={0,0,250,110,500,0,500,120,0,120}})
-- an overhang, its underside sloping down to the left
platforms:add({x=2800,y=-330,w=400,h=150,clip=true,points={0,0,400,0,0,150}})
-- a steep wall (too steep to stand on) with a flat top
platforms:add({x=3300,y=-300,w=200,h=300,clip=true,points={0,300,110,0,200,0,200,300}})
-- a shaped one-way lift, moving side to side
platforms:add({x=3600,y=-250,w=160,h=30,movex=true,movespeed=100,movedist=300,points={0,0,160,0,130,30,30,30}})
portals:add(0,-80,"spawn")
portals:add(4000,-60,"goal")
