import Foundation
import CoreGraphics
@main struct Checks {
    static let paradeArt = URL(fileURLWithPath: "Resources/Art/Parade.png")

    static func trains() {
        func verify(_ seconds:Int,_ route:(Double)->Walk) {
            var previous=route(0),changes=0
            for i in 1...(seconds*30) {
                let current=route(Double(i)/30)
                let dx=current.x-previous.x
                precondition((0...1).contains(current.headOn))
                precondition(abs(current.headOn-previous.headOn)<0.13)
                if abs(dx)>0.00001 {
                    precondition(dx*current.facing>0 && current.headOn<0.0001)
                }
                if previous.facing != current.facing {
                    precondition(abs(dx)<0.00001 && current.headOn>0.87 && previous.headOn>0.87)
                    changes+=1
                }
                precondition(abs(current.distance-previous.distance-abs(dx))<0.0001)
                previous=current
            }
            precondition(changes>0)
        }
        let route=Story()
        route.opts.size=46
        for w in [376.0,912,1640] {
            route.span=w
            for side in [0,1,2] {
                route.opts.scenery.position=side
                route.choose(.express)
                verify(60){route.journey=$0;return route.walk(.express)}
                route.second = .squirrel
                verify(60){route.journey=$0;return route.walk(.express)}
                route.choose(.squirrel)
                route.second = .express
                verify(60){route.journey=$0;return route.walk(.express,other:true)}
                verify(26){.postalTrain(route.lane(shared:true),$0)}
                verify(20){.partyTrain(w,$0)}
            }
        }
        print("PASS: stationary turnarounds, forward travel, continuous wheel rotation in both directions")
    }

    static func lighting() {
        let scene=Scene(art:paradeArt)
        let model=Story()
        model.span=640;model.hour=21;model.visit=2
        let w=720,h=270
        let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,
                          space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.move(40,50);ctx.scaleBy(x:1,y:-1)
        func pixels(_ mode:Int) -> Data {
            model.opts.scenery.lighting=mode
            ctx.clear(box(-40,-220,Double(w),Double(h)))
            scene.stage(ctx,model,220)
            return Data(bytes:ctx.data!,count:w*h*4)
        }
        for actor in Friend.allCases {
            model.choose(actor)
            model.journey=3
            model.hour=21
            let on=pixels(1)
            precondition(pixels(0)==on)
            let off=pixels(2)
            precondition(off != on)
            model.hour=12
            let day=pixels(0)
            precondition(day==pixels(2) && day != pixels(1))
        }
        model.opts.scenery.surface=Terrain.local.rawValue
        precondition(pixels(1) != pixels(2))
        model.opts.scenery.surface=Terrain.wood.rawValue
        model.opts.scenery.partner = .robin
        model.second = .robin
        model.hour=21
        for mode in [Show.reunion,.parade] {
            model.go(mode)
            model.age=8
            precondition(model.terrain == .snow && pixels(1) != pixels(2))
            model.advance(30,pointer:.zero,top:220)
            precondition(model.show == .home && model.terrain == .wood && model.second == .robin)
        }
        model.go(.reunion);model.age=6
        let group=pixels(1)
        model.hero = .ginger
        model.opts.scenery.surface=Terrain.grass.rawValue
        precondition(pixels(1)==group)
        model.go(.parade);model.age=6
        precondition(pixels(1) != group)
        print("PASS: nine day/night light switches, local lights, independent classic and nine-companion scenes, return home")
    }
    static func rescueHUD() {
        let rescue=Rescue()
        for w in [285.0,830,1600] {
            let bounds=box(w/2-60,-112,120,36)
            for top in [295.0,980] {
                for kind in [Part.parcel,.cane,.little,.star,.heart,.umbrella] {
                    func drop(_ x:Double)->ParcelFall {
                        ParcelFall(kind:kind,x:x,end:2,flight:2,sway:0)
                    }
                    func opacity(_ time:Double)->Double {
                        rescue.hudOpacity(bounds,at:time,width:w,top:top)
                    }
                    rescue.drops=[drop(0.5)]
                    let samples=(0...220).map{opacity(Double($0)/100)}
                    let hidden=samples.firstIndex(of:0)!
                    precondition(samples.first==1 && samples.last==1)
                    precondition(samples[..<hidden].contains{$0>0 && $0<1})
                    precondition(samples[hidden...].contains{$0>0 && $0<1})
                    rescue.drops=[drop(0.05),drop(0.95)]
                    precondition(opacity(Double(hidden)/100)==1)
                    rescue.drops.append(drop(0.5))
                    precondition(opacity(Double(hidden)/100)==0)
                }
            }
        }
        print("PASS: all six rescue drops fade and restore the centre HUD, clear sides, concurrent drops")
    }
    static func holidayShows() {
        let model=Story()
        model.allowAuto=false
        model.opts.speedIndex=3
        model.opts.scenery.surface=Terrain.icing.rawValue
        model.choose(.kitten);model.second = .squirrel
        let opts=model.opts
        let all=ArrivalCast.all.flights
        precondition(Set(all.map(\.visitor))==Set(Friend.allCases) && all.count==9)
        for who in Friend.allCases {
            model.go(.landing,cast:.one(who))
            precondition(model.duration==7.8 && model.arrivals.flights[0].visitor==who)
            model.advance(7.81,pointer:.zero,top:940)
            precondition(model.show == .home && model.round==nil && model.previousTown==nil)
        }
        for width in [285.0,376,834,1600] {
            model.span=width
            for top in [185.0,295,960,1800] {
                for flight in all {
                    let h=min(width/16.4,56,top/3.35)
                    let start=flight.position(flight.start,span:width,h:h,top:top)
                    precondition(abs(start.y+top)<0.0001)
                    var y=start.y
                    for frame in 0...300 {
                        let t=flight.start+flight.duration*Double(frame)/300
                        let point=flight.position(t,span:width,h:h,top:top)
                        precondition(point.y>=y-0.00001 && point.x>0 && point.x<width && point.y<=1.0001)
                        y=point.y
                    }
                    let goal=flight.visitor == .robin ? -h*0.87:1
                    precondition(abs(y-goal)<0.0001)
                }
            }
            for late in [true,false] {
                model.go(.midnight,late:late)
                precondition(model.duration==24 && model.previousTown?.hero == .kitten)
                var prev=Homebound(model)
                for i in 0...1440 {
                    model.age=Double(i)/60
                    let trip=Homebound(model)
                    precondition(trip.engine>=prev.engine && (trip.engine-prev.engine)<width/65)
                    precondition(trip.stop+trip.h*1.65<width*0.79)
                    for seat in Homebound.riders.indices {
                        let r=trip.boarding(seat)
                        if r.seated {precondition(abs(r.x-trip.seat(seat))<0.0001)}
                        if trip.leaving>0 {precondition(r.seated)}
                        if r.t>=r.start && !r.seated {
                            precondition(r.foot<=1 && r.x>=trip.doorway && r.x<=trip.seat(seat)+0.001)
                        }
                    }
                    prev=trip
                }
                precondition(prev.coach(2)-prev.h*0.86>width && prev.windows==0)
                model.advance(0.05,pointer:.zero,top:196)
                precondition(model.opts==opts && model.show == .home && model.second == .squirrel)
            }
        }
        model.go(.landing,cast:.companions())
        precondition((2...3).contains(model.arrivals.flights.count) && model.duration==9.4)
        model.advance(2,pointer:.zero,top:940)
        model.paused=true
        model.advance(1,pointer:.zero,top:940)
        precondition(model.age==2 && model.hero == .kitten && model.opts==opts)
        model.paused=false
        model.go(.home)
        precondition(model.terrain == .icing && model.previousTown==nil)
        var sounds=[String]()
        model.sound={sounds.append($0)}
        model.opts.audio=true
        model.go(.midnight,late:true)
        for _ in 0..<720 {model.advance(1.0/30,pointer:.zero,top:196)}
        precondition(sounds==["StationWhistle","Glass"])
        print("PASS: nine arrivals, 3 casts, screen heights, boarding, on-time and late trains, sound, restore")
    }
    static func main() {
        setbuf(stdout,nil)
        if CommandLine.arguments.contains("--repeat-keys") {
            for _ in 0..<20 {verifyKeys()}
            return
        }
        if CommandLine.arguments.contains("--town-only") {townChecks();return}
        if CommandLine.arguments.contains("--opening-only") {openingShow();return}
        if CommandLine.arguments.contains("--panel-only") {panelSettings();christmasCountdown();releaseUpdates();dockMotion();return}
        if CommandLine.arguments.contains("--countdown-only") {christmasCountdown();return}
        if CommandLine.arguments.contains("--idle-range-only") {idleRange();livingScenes();return}
        if CommandLine.arguments.contains("--deer-only") {deerWalks();return}
        if CommandLine.arguments.contains("--turn-only") {turns();return}
        if CommandLine.arguments.contains("--scene-ui-only") {sceneUI();return}
        if CommandLine.arguments.contains("--living-only") {
            habitats();habitatTiming();performances();dockMotion();return
        }
        townChecks()
        journalFinale()
        openingShow()
        panelSettings()
        christmasCountdown()
        releaseUpdates()
        habitats()
        habitatTiming()
        performances()
        dockMotion()
        holidayShows()
        trains()
        lighting()
        rescueHUD()
        let old = #"{"size":42,"width":1.1,"inset":3,"offset":0,"snow":1,"frequency":1,"mood":1,"count":0,"roster":[0,1],"trim":false,"audio":false,"offers":false}"#
        var p=try! JSONDecoder().decode(Preferences.self,from:Data(old.utf8))
        p.migrateLandscape()
        precondition(p.size==42 && p.width==1.1 && p.roster == [.deer,.squirrel] && p.scenery.lighting==2)
        p.scenery=Landscape(surface:1,calibratedSpan:988)
        p.trim=true
        let roundTrip=try! JSONDecoder().decode(Preferences.self,from:JSONEncoder().encode(p))
        precondition(p==roundTrip)
        var migrating=Preferences()
        migrating.scenery=Landscape(surface:0,position:nil,calibratedSpan:790)
        migrating.migrateLandscape()
        precondition(migrating.scenery.surface == -1 && migrating.scenery.calibratedSpan==790)
        migrating.scenery=Landscape(surface:0)
        migrating.migrateLandscape()
        precondition(migrating.scenery.surface==0)
        for hour in 0..<24 {
            for time in 0...2 {
                for light in 0...2 {
                    let setup=Landscape(time:time,lighting:light)
                    let night=time==2 || (time==0 && !(7..<18).contains(hour))
                    precondition(night==setup.isNight(hour:hour))
                    precondition(setup.isLit(hour:hour)==(light==1 || (light==0 && night)))
                }
            }
        }
        print("PASS: 0.3 settings migration, 24-hour time and light overrides")
        var legacy=try! JSONDecoder().decode(Preferences.self,from:Data(old.replacingOccurrences(of:"[0,1]",with:"[0,1,2,3,4,5,6,7]").utf8))
        legacy.migrateLandscape()
        precondition(legacy.roster.count==8 && legacy.roster.first == .santa)
        legacy.roster.removeAll{$0 == .penguin}
        legacy.migrateLandscape()
        precondition(!legacy.roster.contains(.penguin))
        var one=Preferences()
        one.version=7;one.roster=[.rabbit];one.pace=nil;one.mood=0
        one.migrateLandscape()
        precondition(one.pinned == .rabbit && one.rate==0.5 && !one.rotates)
        one.pinned=nil;one.speedIndex=3;one.migrateLandscape()
        precondition(one.pinned==nil && one.rate==1)
        let selection=Story(p)
        selection.changed={ [weak selection] old in selection?.optionsChanged(old) }
        let saved=selection.opts.roster
        selection.setPinned(true)
        selection.selectHero(.rabbit)
        selection.allowAuto=false
        selection.advance(1900,pointer:.zero,top:200)
        precondition(selection.hero == .rabbit && selection.opts.roster==saved && selection.fade==1)
        let single=Story(try! JSONDecoder().decode(Preferences.self,from:JSONEncoder().encode(selection.opts)))
        precondition(single.hero == .rabbit && single.opts.pinned == .rabbit)
        selection.setPinned(false)
        precondition(saved.contains(selection.hero))
        selection.toggleMember(.kitten)
        let first=selection.hero
        precondition(selection.opts.roster.contains(.kitten) && selection.hero==first)
        selection.toggleMember(first)
        precondition(selection.opts.roster.contains(selection.hero) && selection.hero != first)
        for f in selection.opts.roster {selection.toggleMember(f)}
        precondition(selection.opts.roster.count==1 && selection.hero==selection.opts.roster[0])
        selection.opts.roster=Friend.selectable
        selection.opts.count=1
        selection.opts.scenery.partner = .santa
        selection.setPinned(true)
        let previous=selection.hero
        selection.selectHero(.santa)
        precondition(selection.hero == .santa && selection.second==previous)
        selection.setPinned(false)
        precondition(selection.opts.roster==Friend.selectable && selection.hero != selection.second)
        print("PASS: pin and restore pool, edit without interrupting, last member, partner swap")
        for (i,rate) in Preferences.speeds.enumerated(){
            var prefs=Preferences()
            prefs.speedIndex=i; prefs.theme=i%3
            let model=Story(try! JSONDecoder().decode(Preferences.self,from:JSONEncoder().encode(prefs)))
            model.advance(3,pointer:.zero,top:200)
            let pos=model.journey
            precondition(pos==3*rate && model.clock==pos && model.visit==3 && model.opts.theme==i%3)
            model.opts.mood=0
            precondition(model.opts.rate==rate && model.opts.rotation==1500)
            model.opts.speedIndex=0
            model.advance(1,pointer:.zero,top:200)
            precondition(model.journey==pos+0.25)
            model.go(.runner)
            model.advance(1,pointer:.zero,top:200)
            precondition(model.age==1)
            model.go(.reunion)
            model.advance(1,pointer:.zero,top:200)
            precondition(model.age==1)
        }
        print("PASS: five speed choices, rotation, saved appearance, real-time games")
        let gallery=Story()
        for actor in Friend.selectable {
            gallery.opts.scenery=Landscape()
            gallery.choose(actor)
            precondition(gallery.building == actor.building && gallery.terrain == actor.terrain)
            precondition(gallery.habitatFrame(actor).x.isFinite)
            for location in Building.allCases {
                gallery.opts.scenery.building=location
                gallery.choose(actor)
                for ground in Terrain.allCases {
                    gallery.opts.scenery.surface=ground.rawValue
                    precondition(gallery.building==location && gallery.hero==actor && gallery.terrain==ground)
                    let data=try! JSONEncoder().encode(gallery.opts)
                    let reloaded=try! JSONDecoder().decode(Preferences.self,from:data)
                    precondition(reloaded.scenery.building==location && reloaded.scenery.surface==ground.rawValue)
                }
            }
        }
        var combos=Set<Duet>()
        for a in Friend.selectable {
            for b in Friend.allCases where a != b {
                var prefs=Preferences()
                prefs.count=1; prefs.selected=a; prefs.scenery.partner=b
                prefs.scenery.accessory=Building.hay.rawValue
                let restored=try! JSONDecoder().decode(Preferences.self,from:JSONEncoder().encode(prefs))
                let pair=Story(restored)
                precondition(pair.hero==a && pair.second==b && pair.accent == .hay)
                precondition(pair.duet == Duet(b,a))
                if let duet=pair.duet {combos.insert(duet)}
                for _ in 0..<10 {
                    pair.choose()
                    precondition(pair.hero != b && pair.second == b)
                }
            }
        }
        precondition(combos.count==7)
        var states=Set<Activity>()
        for tick in 0..<900 {
            let beat=SantaBeat(Double(tick)/10,.auto)
            precondition(beat.u>=0 && beat.u<1)
            states.insert(beat.mode)
            for mode in Activity.allCases where mode != .auto {
                precondition(SantaBeat(Double(tick)/10,mode).mode==mode)
            }
        }
        precondition(states.count==5)
        print("PASS: five legacy Santa activities without riding, fixed modes, 64 partner orders, seven special pairs, migration")
        for beat in [0.0,0.25,0.5,0.75] {
            for i in 1..<2000 {
                let d=Double(i)
                let a=Hoof(distance:d-1,beat:beat,weight:1), b=Hoof(distance:d,beat:beat,weight:1)
                if a.lift==0 && b.lift==0 {precondition(abs(a.x-b.x-1)<0.000001)}
                precondition(abs(b.x-a.x)<4 && abs(b.lift-a.lift)<2)
            }
        }
        print("PASS: automatic scenes, 9 companions × 32 props × 7 terrain types plus local mode, stationary props and hoof contacts")
        let lane=Lane(left:4,right:600)
        for d in [1.0,-1.0] {
            let candy=CandyRoute(53,548,46,d>0)
            var raised=false,balanced=false
            var last=candy.step(0)
            var snow=RabbitRun(lane,46,d,0)
            var pine=ForestRun(lane,46,d>0 ? 479:121,0)
            for tick in 0...3600 {
                let t=Double(tick)/120
                let step=candy.step(t)
                precondition(abs(last.x-step.x)<2.0,"step \(t) \(last.x) to \(step.x)")
                if step.lift==0 {
                    precondition((0...candy.steps).contains{abs(step.x-candy.tile($0))<0.001})
                }
                precondition(abs(step.joints.arms-last.joints.arms)<0.16)
                precondition(abs(step.joints.legs-last.joints.legs)<0.16)
                precondition(abs(step.joints.bend-last.joints.bend)<0.05)
                if step.joints.arms>0.35 {raised=true}
                if step.joints.balance>0.95 {balanced=true}
                last=step
                let rabbit=RabbitRun(lane,46,d,t)
                let squirrel=ForestRun(lane,46,d>0 ? 479:121,t)
                precondition(abs(squirrel.x-pine.x)<2.1 && abs(rabbit.x-snow.x)<2.1)
                if rabbit.t<5.31 {
                    precondition(abs((rabbit.ball-rabbit.x)*d-rabbit.r-46*0.345)<0.001)
                    if rabbit.t>snow.t {precondition(rabbit.r>=snow.r)}
                }
                snow=rabbit;pine=squirrel
            }
            precondition(raised && balanced)
        }
        print("PASS: planted cookie feet, squirrel and rabbit trajectories, snowball contact, both directions")
        let mobile=Story()
        func checkSpace(_ f:Friend,other:Bool=false) {
            let motion=mobile.walk(f,other:other)
            let edge=mobile.visitorSize*(mobile.terrain == .local ? f.platformWidth/2:f.halfWidth)
            let left=other ? mobile.span/2:0
            let right=other || mobile.second == nil ? mobile.span:mobile.span/2
            precondition(motion.x-edge>=left && motion.x+edge<=right,"\(f) outside \(left)...\(right)")
            precondition(motion.lift>=0 && motion.lift<=0.32*mobile.visitorSize)
            if mobile.hasScenery {
                precondition(abs(mobile.buildingX-motion.x)>=mobile.buildingExtent+edge,
                             "\(f) crosses building at \(mobile.span)pt")
            }
        }
        for width in [285.0,376,420,720,834,1920] {
            mobile.span=width
            for size in [24.0,46,80] {
                mobile.opts.size=size
                for f in Friend.allCases {
                    mobile.choose(f)
                    for position in 0...2 {
                        mobile.opts.scenery=Landscape(position:position)
                        for other in [nil,Friend.express,.ginger,.deer] where other != f {
                            mobile.second=other
                            for tick in 0..<160 {
                                mobile.journey=Double(tick)*0.83
                                checkSpace(f)
                                if let other {checkSpace(other,other:true)}
                            }
                            if other != nil {precondition(!mobile.acts && mobile.accent == nil)}
                        }
                    }
                    mobile.opts.scenery.surface=Terrain.local.rawValue
                    mobile.second=f == .express ? .squirrel:.express
                    precondition(!mobile.acts && !mobile.hasScenery)
                    checkSpace(f); checkSpace(mobile.second!,other:true)
                }
            }
        }
        mobile.opts.scenery=Landscape()
        mobile.choose(.deer)
        let origin=mobile.homeX
        mobile.advance(8,pointer:.zero,top:200)
        precondition(abs(mobile.homeX-origin)>1)
        mobile.opts.scenery.roaming=false
        let resting=mobile.homeX
        mobile.advance(30,pointer:.zero,top:200)
        precondition(mobile.homeX==resting)
        print("PASS: bounds, accents, building clearances, solo, pairs, local platforms and resting")
        var shelf=GameShelf()
        for mode in Show.games {
            for endless in [false,true] {
                for width in [285.0,830,1600] {
                    for hz in [12,30,60] {
                        for win in [true,false] {
                            let model=Story()
                            model.opts.endless=endless;model.opts.audio=true
                            model.opts.speedIndex=win ? 0:4;model.span=width
                            var bursts=0
                            model.sound={if $0=="Firework" {bursts+=1}}
                            let key=mode.key(endless)
                            if hz==30 {model.shelf.records[key]=100}
                            if hz==60 {model.shelf.records[key]=1000}
                            model.go(mode)
                            let g=model.round!,dt=1/Double(hz)
                            var stopped=false
                            for _ in 0..<(hz*175) {
                                if model.show == .home {break}
                                let fail = !win && (endless || mode != .buildSnow || g.snow.misses<1)
                                if endless && win && !stopped && g.points>1100 && g.finishAt==nil {
                                    model.stopGame();stopped=true
                                }
                                let p=pilot(g,width,fail:fail)
                                model.advance(dt,pointer:p,top:890)
                            }
                            let info="\(mode) endless=\(endless) width=\(width) Hz=\(hz) win=\(win) points=\(g.points) \(g.detail)"
                            precondition(model.show == .home && g.result != nil,info)
                            let r=g.result!
                            if endless {
                                precondition(win ? (stopped && r.points>1000 && !r.perfect):(g.lives==0 && !stopped),info)
                            } else if win {precondition(r.perfect,info)}
                            else if mode != .buildSnow {precondition(!r.won,info)}
                            precondition(bursts==(r.record ? 1:0) && model.shelf.records[key]==r.best,info)
                            if win {shelf.record(r)}
                        }
                    }
                }
            }
            print("PASS",mode.title,"36 rounds")
        }
        let savedShelf=try! JSONDecoder().decode(GameShelf.self,from:JSONEncoder().encode(shelf))
        precondition(savedShelf.records.count==10 && savedShelf.prizes.count==6)
        for level in 1...31 {
            let g=GameRound(.hideCat,true,nil)
            g.stage=level;g.shuffle=Shuffle(level,true)
            let b=g.shuffle
            precondition(b.cats.count==(level<5 ? 1:level<18 ? 2:3))
            precondition(b.answer.count==b.cats.count && b.count<=6)
            let zones=g.zones(285)
            func select(_ id:Int) {g.input(.down,point(zones[id].midX,zones[id].midY),285)}
            select(0);precondition(g.shuffle.marked.isEmpty)
            g.advance(b.chooseAt+48,.zero,285)
            precondition(g.stage==level && g.shuffle.opened==nil && g.shuffle.marked.isEmpty)
            if b.cats.count>1 {
                select(0);g.advance(32,.zero,285)
                precondition(g.shuffle.marked==[0] && g.shuffle.opened==nil)
                select(0);precondition(g.shuffle.marked.isEmpty)
            }
            for id in b.answer {select(id)}
            precondition(g.found==1 && g.shuffle.opened != nil)
            g.advance(1.5,.zero,285);precondition(g.stage==level+1)
        }
        let rescue=GameRound(.rescue,true,nil)
        rescue.rescue.start(32,true)
        precondition(rescue.rescue.drops.contains{$0.kind == .heart} && rescue.rescue.drops.first!.flight>1)
        let normalCats=GameRound(.hideCat,false,nil)
        normalCats.advance(95,.zero,830)
        precondition(normalCats.stage==1 && normalCats.shuffle.opened==nil && normalCats.result==nil)
        let hearts=GameRound(.rescue,true,nil)
        hearts.rescue.drops=(0...4).map{ParcelFall(kind:.parcel,x:0.85,end:Double($0+1),flight:0.8,sway:0)}
        hearts.rescue.drops.append(ParcelFall(kind:.heart,x:0.15,end:6,flight:0.8,sway:0))
        hearts.rescue.drops.append(ParcelFall(kind:.umbrella,x:0.85,end:7,flight:0.8,sway:0))
        hearts.advance(5.1,point(120,0),800);precondition(hearts.lives==2 && hearts.rescue.missed==0)
        hearts.advance(1,point(120,0),800);precondition(hearts.lives==3)
        hearts.advance(1,point(120,0),800);precondition(hearts.lives==2 && hearts.rescue.saved==0)
        let legacyShelf=GameShelf(records:["2-1":1000],collected:[3],display:3)
        precondition(legacyShelf.records[Show.rescue.key(true)]==nil && legacyShelf.prizes.contains(.runner))
        let game=GameRound(.curling,true,nil)
        for _ in 0..<1850 {
            let cursor=pilot(game,830)
            game.advance(1/30,cursor,830)
        }
        precondition(game.ice.shots>10 && game.lives==3 && game.ice.motion>0 && game.points>1000)
        let paused=GameRound(.curling,false,nil)
        paused.input(.down,point(paused.ice.start(440),-22),440)
        paused.cancelInput();paused.input(.up,point(12,-22),440)
        precondition(paused.ice.launched==nil && paused.ice.shots==0)
        let short=GameRound(.runner,false,nil),long=GameRound(.runner,false,nil)
        for g in [short,long] {g.input(.down,point(150,-40),285)}
        short.input(.up,.zero,285)
        for g in [short,long] {g.advance(0.26,.zero,285)}
        precondition(long.run.lift>short.run.lift+20 && short.run.lift>0)
        verifyKeys()
        verifyWinterGames()
        let cancelled=Story()
        cancelled.go(.runner);cancelled.stopGame()
        precondition(cancelled.shelf.records.isEmpty && cancelled.round==nil)
        print("PASS: 180 sessions, waits and multi-select through level 31, life depletion, uncapped records, ice, jumps")
        let s=Story()
        s.allowAuto=false
        var all=Set<Friend>()
        for _ in Friend.selectable {
            s.advance(902,pointer:.zero,top:700)
            all.insert(s.hero);precondition(s.second==nil)
        }
        precondition(all.count==8)
        s.go(.rescue);s.paused=true
        s.advance(9,pointer:.zero,top:700)
        precondition(s.age==0)
        s.paused=false;s.shown=false;s.advance(9,pointer:.zero,top:700)
        precondition(s.age==0)
        s.shown=true
        for mode in Show.allCases where !mode.game && mode != .home {
            s.go(mode);s.advance(mode.length+0.1,pointer:.zero,top:700);precondition(s.show == .home)
        }
        s.allowAuto=true;s.wait=0;s.advance(1,pointer:.zero,top:700)
        precondition(!s.show.game && s.show != .home)
        s.go(.home);s.choose(.deer)
        s.habitat.times[String(Friend.deer.rawValue)]=70
        precondition(s.interact(at:point(s.homeX,-20)) && s.response != nil)
        print("PASS: eight selectable companions, pause, hide, scheduled events, clicking")
    }
}


private func verifyKeys() {
    func check(_ condition:Bool,_ detail:String="",line:Int = #line) {
        guard !condition else {return}
        FileHandle.standardError.write(Data("Failed keyboard check at Tests.swift line \(line) \(detail)\n".utf8))
        exit(1)
    }
    for mode in Show.games {
        for w in [285.0,830,1600] {
            for endless in [false,true] {
                for fail in [false,true] {
                    let story=Story()
                    story.span=w;story.opts.keyboard=true;story.opts.endless=endless
                    story.go(mode)
                    let game=story.round!
                    check(game.keyboard && game.zones(w).isEmpty)
                    let hz=mode == .curling ? 240:60
                    for _ in 0..<(hz*155) {
                        if game.result != nil {break}
                        let miss=fail && (mode != .buildSnow || endless || game.snow.misses==0)
                        _=keyboardPilot(game,w,fail:miss,hz:Double(hz))
                        story.advance(1/Double(hz),pointer:point(w,0),top:890)
                        if endless && !fail && game.points>1100 {story.stopGame()}
                    }
                    let info="keyboard \(mode) endless=\(endless) fail=\(fail) w=\(w) \(game.detail) \(game.points)"
                    check(game.result != nil,info)
                    if endless {check(fail ? game.lives==0:game.points>1100,info)}
                    else if !fail {check(game.result!.perfect,info)}
                    else if mode != .buildSnow {check(!game.result!.won,info)}
                }
            }
        }
        print("PASS",mode.title,"12 keyboard rounds")
    }
    let mouse=GameRound(.runner,false,nil),keys=GameRound(.runner,false,nil,keyboard:true)
    mouse.key(.up,true,830);keys.input(.down,point(200,-20),830)
    check(mouse.run.jumped==nil && keys.run.jumped==nil)
    keys.key(.w,true,830);keys.advance(0.91,.zero,830);keys.key(.w,true,830)
    check(keys.run.jumped==nil && keys.run.held)
    keys.key(.w,false,830);keys.key(.up,true,830);keys.advance(0.76,.zero,830)
    keys.key(.up,false,830);keys.key(.space,true,830)
    check(keys.run.buffer != nil)
    keys.advance(0.10,.zero,830)
    check(keys.run.lift>0 && keys.run.velocity>0 && keys.run.buffer==nil)
    let boosted=GameRound(.runner,true,nil,keyboard:true)
    boosted.run.wings=3
    for _ in 0...3 {
        boosted.key(.space,true,830);boosted.advance(0.2,.zero,830)
        boosted.key(.space,false,830);boosted.advance(0.44,.zero,830)
    }
    check(boosted.run.wings==0)
    let cats=GameRound(.hideCat,true,nil,keyboard:true)
    cats.shuffle=Shuffle(18,true)
    func press(_ k:GameKey) {cats.key(k,true,830);cats.key(k,false,830)}
    press(.number(1));check(cats.shuffle.marked.isEmpty)
    cats.advance(38,.zero,830);press(.left);check(cats.selection==5)
    press(.enter);cats.advance(32,.zero,830)
    check(cats.shuffle.marked==[5] && cats.shuffle.opened==nil)
    press(.space);press(.right);check(cats.selection==0 && cats.shuffle.marked.isEmpty)
    for index in cats.shuffle.answer {press(.number(index+1))}
    check(cats.found==1)
    let focus=Story()
    focus.opts.keyboard=true;focus.go(.curling);focus.key(.space,true)
    focus.advance(0.61,pointer:.zero,top:600)
    let ice=focus.round!.ice
    check(ice.charging != nil && ice.power>0.3)
    focus.key(.escape,true);focus.key(.space,false)
    check(focus.paused && ice.charging==nil && ice.launched==nil && ice.power==0)
    focus.key(.escape,true);check(!focus.paused)
    for _ in 0..<100 {
        let old=ice.goal;ice.prepare(false)
        check(abs(ice.goal-old)>=0.145)
    }
    for hz in [30.0,60] {
        let game=GameRound(.curling,false,nil,keyboard:true)
        for _ in 0..<1800 {
            _=keyboardPilot(game,1600,hz:hz)
            game.advance(1/hz,.zero,1600)
            if game.result != nil {break}
        }
        check(game.ice.shots==5 && game.points>=700,"\(hz) Hz shots=\(game.ice.shots) points=\(game.points)")
    }
    let sled=GameRound(.rescue,true,nil,keyboard:true)
    sled.key(.a,true,830);sled.advance(0.25,.zero,830)
    check(sled.rescue.sled<0.3)
    sled.key(.a,false,830);sled.key(.d,true,830);sled.advance(0.31,.zero,830)
    check(sled.rescue.sled>0.4)
    var lanes=Set<Int>()
    for wave in 1...65 {
        sled.rescue.start(wave,true)
        let drops=sled.rescue.drops.dropLast()
        for (a,b) in zip(drops,drops.dropFirst()) {
            lanes.insert(Int(((a.x-0.092)/0.136).rounded()))
            check(abs(a.x-b.x)>=0.099 && abs(a.x-b.x)<(b.end-a.end-0.10)*1.33)
        }
    }
    check(lanes.count==7)
    let snow=GameRound(.buildSnow,true,nil,keyboard:true)
    for _ in 0..<14000 {
        _=keyboardPilot(snow,285);snow.advance(1/60,.zero,285)
        if snow.snow.built>=12 {break}
    }
    let gallery=snow.snow.gallery
    check(gallery.map(\.layers)==[3,3,4,4,5] && snow.lives==3)
    for look in gallery {
        check(look.offsets?.count==look.layers)
        for i in 1..<look.layers {
            let a=look.radius(i-1),b=look.radius(i)
            let dy=look.base(i)-b-look.base(i-1)+a
            check(hypot(dy,look.shift(i)-look.shift(i-1))<a+b)
        }
    }
    for stride in [55.0,78,90] {
        for phase in [0,13/stride,1] {
            let a=Footfall(phase-0.00001,stride,13,7),b=Footfall(phase+0.00001,stride,13,7)
            check(abs((b.x-a.x)/0.00002+stride)<0.02 && abs(a.up-b.up)<0.00001)
        }
    }
    print("PASS: 60 keyboard sessions, mixed input isolation, focus, held keys, buffering, wings, lanes, 5-layer snow, foot contacts")
}


private func verifyWinterGames() {
    let legacy=try! JSONDecoder().decode(SnowLook.self,from:Data(#"{"green":true,"redNose":false,"topHat":false,"layers":2}"#.utf8))
    precondition(legacy.tilt(1)==0 && legacy.shift(0)==0)
    for width in [285.0,830,1600] {
        for keyboard in [false,true] {
            let g=GameRound(.buildSnow,true,nil,keyboard:keyboard)
            let h=g.snow
            h.formed=3;h.look.offsets=[0,4,9]
            func tap(_ key:GameKey,_ index:Int) {
                if keyboard {g.key(key,true,width);g.key(key,false,width)}
                else {
                    let z=g.zones(width)[index],p=point(z.midX,z.midY)
                    g.input(.down,p,width);g.input(.up,p,width)
                }
            }
            func release(_ ratio:Double) {
                let t=h.started
                let goal=h.target+ratio*h.allowance
                var low=t,high=t+3.0
                for _ in 0..<32 {
                    let mid=(low+high)/2
                    if (h.dx(mid,width)<goal) == (h.dx(t,width)<goal) {low=mid} else {high=mid}
                }
                g.advance(high-g.time,.zero,width)
                tap(.space,0)
                precondition(h.dropAt != nil && abs(h.fitError-max(-1,min(1,ratio)))<0.0001)
            }
            for i in 0..<3 {
                tap(.right,2);precondition(g.selection==1 && h.dropAt==nil)
                if i<2 {
                    release(i==0 ? 1.05:-1.4)
                    let points=g.points
                    tap(.left,1);precondition(g.selection==1)
                    g.advance(0.5,.zero,width)
                    precondition(h.dress==i && h.dropAt != nil)
                    g.advance(0.65,.zero,width)
                    precondition(h.dress==i && h.dropAt==nil && h.misses==i+1 && g.points==points)
                }
                let tilt=i==1 ? -0.76:0.64
                release(tilt);tap(.enter,0)
                g.advance(0.6,.zero,width);precondition(h.dress==i)
                g.advance(0.14,.zero,width)
                precondition(h.dress==i+1 && abs(h.look.tilt(i)-tilt)<0.00001)
            }
            precondition(h.gallery.count==1 && h.look.green && h.look.topHat && h.look.redNose && g.lives==1)
            let saved=try! JSONDecoder().decode(SnowLook.self,from:JSONEncoder().encode(h.gallery[0]))
            precondition(saved==h.look)
            let miss=GameRound(.buildSnow,true,nil,keyboard:keyboard)
            miss.snow.formed=3
            for _ in 0..<3 {miss.drop(width);miss.advance(1.35,.zero,width)}
            precondition(miss.lives==0 && miss.finishAt != nil && miss.snow.dress==0)
        }
        for rate in 0...2 {
            let game=GameRound(.runner,false,nil,keyboard:true),r=game.run
            r.starRate=rate
            var free=[Double:Double](),obstacles=Set<Double>()
            for _ in 0..<3000 {
                _=keyboardPilot(game,width)
                game.advance(1/60,.zero,width)
                for a in r.obstacles {obstacles.insert(a.x)}
                for p in r.prizes where p.free {free[p.x]=p.height}
                if game.finishAt != nil {break}
            }
            precondition(obstacles.count==12 && free.count==[2,4,6][rate])
            precondition(game.points==1000 && game.lives==3 && r.stars==12)
            for p in free.keys {
                precondition(obstacles.allSatisfy{abs(p-$0)>165})
            }
            precondition(free.values.contains{$0<56} && free.values.contains{$0>70})
        }
        let missed=GameRound(.runner,false,nil)
        missed.run.count=12;missed.run.prizes=[TrackPrize(kind:.star,x:60,height:53,free:true)]
        missed.advance(0.65,.zero,width)
        precondition(missed.run.stars==0 && missed.points==0 && missed.lives==3 && missed.run.passed==0)
        let landed=GameRound(.runner,false,nil)
        landed.run.count=12;landed.run.prizes=[TrackPrize(kind:.star,x:65,height:72,free:true)]
        landed.jump();landed.advance(0.50,.zero,width)
        precondition(landed.run.stars==1 && landed.run.passed==0 && landed.points>0)
        let ice=IceGame()
        for distance in [width-0.25,width,width+0.25] {
            ice.launched=0;ice.window=1.8;ice.travel=(distance-ice.start(width))/ice.span(width)
            precondition((ice.exitTime(width) != nil)==(distance>width))
        }
        for keyboard in [true,false] {
            let g=GameRound(.curling,true,nil,keyboard:keyboard),ice=g.ice
            for i in 0..<3 {
                if keyboard {
                    g.key(.space,true,width);g.advance(1.38,.zero,width);g.key(.space,false,width)
                } else {
                    g.input(.down,point(ice.start(width),-20),width)
                    g.input(.up,point(0,-20),width)
                }
                let at=ice.exitTime(width)!
                precondition(abs(ice.start(width)+ice.pos(at)*ice.span(width)-width)<0.0001)
                precondition(ice.flight(at-0.001,width)==nil)
                let mid=ice.flight(at+0.28,width)!
                precondition(mid.x>width && mid.x<=width+18 && mid.y>25 && mid.alpha==1)
                precondition(ice.flight(at+0.48,width)!.alpha==0)
                g.advance(at-g.time+0.6,.zero,width)
                precondition(ice.shots==i+1 && ice.grade==0 && g.lives==2-i && g.points==0)
                g.advance(1.6,.zero,width)
            }
            precondition(g.result != nil && g.lives==0 && ice.shots==3)
        }
    }
    let run=CookieRun()
    for v in [165.0,220,320] {
        run.speed=v
        for i in 0..<600 {
            run.stride=Double(i)/600
            let pose=GingerGait(run,0,1)
            let front=pose.leg(true),back=pose.leg(false)
            precondition(front.foot.y <= -3.24 && back.foot.y <= -3.24)
            if i==0 {precondition(front.foot.x>0 && pose.arm(true).hand.x<0)}
            if i==300 {precondition(back.foot.x>0 && pose.arm(false).hand.x<0)}
            for arm in [pose.arm(true),pose.arm(false)] {
                precondition(abs(hypot(arm.hand.x-arm.elbow.x,arm.hand.y-arm.elbow.y)-5.85)<0.0001)
            }
            for leg in [front,back] {
                precondition(hypot(leg.hip.x-leg.knee.x,leg.hip.y-leg.knee.y)<7.6)
                precondition(hypot(leg.foot.x-leg.knee.x,leg.foot.y-leg.knee.y)<7.6)
            }
        }
    }
    print("PASS: tilted clothes, drop/retry, save, independent stars, runner gait, ice exits and exact edge, both inputs")
}
