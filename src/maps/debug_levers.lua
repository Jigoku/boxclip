world.gravity = 2000
world.mapmusic = "sounds/music/happy.ogg"
world.mapambient = 0
world.maptitle = "debug: levers"
world.mapdescription = "Touch the linked lever to open its gate; the unlinked one leaves its gate shut."
world.nextmap = "title"
world.deadzone = 2000
world:settheme("sunny")
world:setbackground("mountains")

platforms:add({x=-500,y=0,w=2500,h=240,clip=true})
portals:add(-350,-80,"spawn")

levers:add(220,-56,1)
gates:add(620,-180,180,1)
tips:add(-80,-170,"Touch the lever to open the linked gate")

levers:add(980,-56)
gates:add(1300,-180,180)
tips:add(760,-170,"This unlinked lever does not open the gate")
