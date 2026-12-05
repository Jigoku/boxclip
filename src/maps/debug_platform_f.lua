world.gravity = 2000
world.mapmusic = 0
world.mapambient = 0
world.maptitle = "Falling platforms"
world.mapdescription = "Platforms that sink while you stand on them, and float back up."
world.nextmap = "title"
world.deadzone = 1600
world:settheme("sunny")
world:setbackground("mountains")
platforms:add(-200,0,800,300,true,false,false,0,0,false,0,1,2,false)
platforms:add(720,-40,160,30,false,false,false,0,0,false,0,1,2,true)
platforms:add(1000,-80,160,30,false,false,false,0,0,false,0,1,2,true)
platforms:add(1280,-40,160,30,false,false,false,0,0,false,0,1,2,true)
platforms:add(1560,0,600,300,true,false,false,0,0,false,0,1,2,false)
platforms:add(2200,0,240,40,true,false,false,0,0,false,0,1,2,true)
platforms:add(2480,-200,200,800,true,false,false,0,0,false,0,1,2,false)
platforms:add(1900,900,1000,300,true,false,false,0,0,false,0,1,2,false)
platforms:add(3000,820,160,30,false,false,false,0,0,false,0,1,2,true)
platforms:add(3240,720,160,30,false,false,false,0,0,false,0,1,2,true)
platforms:add(3480,620,160,30,false,false,false,0,0,false,0,1,2,true)
platforms:add(3720,540,600,300,true,false,false,0,0,false,0,1,2,false)
materials:add(600,450,960,60,"death")
portals:add(0,-100,"spawn")
portals:add(4100,480,"goal")
coins:add(200,-30)
coins:add(260,-30)
coins:add(320,-30)
coins:add(780,-70)
coins:add(1060,-110)
coins:add(1340,-70)
coins:add(2520,870)
coins:add(2580,870)
coins:add(2640,870)
coins:add(2700,870)
coins:add(2760,870)
coins:add(2820,870)
coins:add(3060,790)
coins:add(3300,690)
coins:add(3540,590)
