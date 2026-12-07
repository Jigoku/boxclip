world.gravity = 2000
world.mapambient = 0
world.maptitle = "Spikes enemy test"
world.mapdescription = "Debug: spikes."
world.nextmap = "title"
world.deadzone = 2000
world:settheme("sunny")
world:setbackground("mountains")
platforms:add({x=-370,y=-3700,w=2770,h=380,clip=true,texture=20})
platforms:add({x=1220,y=-3880,w=160,h=560,clip=true,texture=9})
platforms:add({x=50,y=-4000,w=320,h=110,clip=true,texture=14})
platforms:add({x=530,y=-4000,w=90,h=20,movey=true,movespeed=-100,movedist=200,texture=5})
platforms:add({x=-350,y=-4000,w=360,h=130,clip=true,texture=3})
platforms:add({x=-870,y=-3660,w=410,h=180,clip=true,texture=2})
enemies:add(210,-3750,0,0,0,"spike_timer")
enemies:add(130,-3750,0,0,0,"spike_timer")
enemies:add(70,-4080,100,236,1,"walker")
enemies:add(840,-4140,0,0,0,"spikeball")
enemies:add(-230,-4060,0,0,0,"spike_timer")
props:add(-960,-4160,0,false,"tree2")
props:add(-360,-3750,0,false,"rock")
props:add(200,-3930,0,false,"mesh")
props:add(-300,-3720,0,false,"grass")
props:add(-70,-3800,0,false,"log_fence")
props:add(160,-3790,0,false,"log_fence")
props:add(350,-3760,0,false,"log_fence")
props:add(-370,-3760,0,false,"post")
props:add(-260,-3740,0,false,"rock")
portals:add(-190,-3780,"spawn")
decals:add(-1290,-3630,920,350,100,2)
