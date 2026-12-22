world.gravity = 2000
world.mapmusic = "sounds/music/happy.ogg"
world.mapambient = 0
world.maptitle = "debug: levers"
world.mapdescription = "Touch the linked lever to open its gate; the unlinked one leaves its gate shut."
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

platforms:add({x=-500,y=0,w=2500,h=240,clip=true})
portals:add(-350,-80,"spawn")

levers:add(220,-56,1)
gates:add(620,-180,180,1)
tips:add(-80,-170,"Touch the lever to open the linked gate")

levers:add(980,-56)
gates:add(1300,-180,180)
tips:add(760,-170,"This unlinked lever does not open the gate")
