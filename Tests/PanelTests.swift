import Foundation
import CoreGraphics
import ImageIO

extension Checks {
    static func panelSettings() {
        sceneSwitches()
        partnerRules()
        let legacy = #"{"size":42,"width":1.1,"inset":3,"offset":0,"snow":1,"frequency":1,"mood":1,"count":1,"roster":[0,1],"trim":false,"audio":false,"offers":false,"landscape":{"surface":2,"time":0,"lighting":0,"roaming":true,"landmarks":true,"calibratedSpan":823,"partner":7}}"#
        var prefs=try! JSONDecoder().decode(Preferences.self,from:Data(legacy.utf8))
        prefs.migrateLandscape()
        smartOpacityChecks(prefs)
        precondition(prefs.showsCountdown && prefs.resident == nil && prefs.scenery.valid && prefs.scenery.local)
        prefs.scenery.local=false
        precondition(prefs.scenery.surface == -1 && prefs.scenery.calibratedSpan==823)
        prefs.showsCountdown=false
        prefs.scenery.surface=Terrain.wood.rawValue
        prefs.scenery.local=true
        prefs.resident = .reunion
        let data=try! JSONEncoder().encode(prefs)
        let restored=Story(try! JSONDecoder().decode(Preferences.self,from:data))
        precondition(restored.opts==prefs && restored.onStage == .reunion && !restored.opts.showsCountdown)
        restored.toggleResidence(.reunion)
        precondition(restored.terrain == .local)
        restored.opts.scenery.local=false
        precondition(restored.terrain == .wood && restored.second == .robin)
        print("PASS: prior settings, countdown default, persisted residence and local terrain round trip")

        let s=Story()
        s.changed={ [weak s] old in s?.optionsChanged(old) }
        s.allowAuto=false
        precondition(Friend.selectable.count==8 && !Friend.selectable.contains(.robin))
        precondition(s.opts.pinned==nil && s.opts.rotates && s.opts.rotation==15*60)
        precondition(s.opts.roster==Friend.selectable && s.opts.candidates==Friend.selectable)
        s.selectHero(.express)
        s.setPartner(Friend.robin.rawValue,for:nil)
        precondition(s.second == .robin && s.duet == .postalTrain)
        s.setPartner(Friend.express.rawValue,for:.express)
        precondition(s.second == .robin)
        s.setPartner(Story.randomCount,for:nil)
        precondition(s.opts.count==2 && s.opts.scenery.partner==nil)
        s.setPartner(Story.randomPartner,for:nil)
        precondition(s.second != nil && s.second != s.hero && s.opts.count==1)
        s.setPartner(Story.noPartner,for:nil)
        precondition(s.second==nil)
        s.opts.roster=[.kitten,.express]
        let roster=s.opts.roster
        s.setPinned(true)
        s.selectHero(.santa)
        s.setPartner(Friend.robin.rawValue,for:nil)
        s.opts.scenery.calibratedSpan=822
        s.opts.scenery.surface=Terrain.ice.rawValue
        s.opts.scenery.building = .fire
        s.opts.scenery.position=2
        s.opts.scenery.time=2
        s.opts.scenery.lighting=2
        s.opts.snow=0
        s.opts.trim=false
        s.opts.showsCountdown=false
        s.setSantaActivity(.read)
        precondition(s.habitatFrame(.santa).phase==nil && s.second == .robin && s.terrain == .ice)
        s.setSantaActivity(.auto)
        precondition(s.habitatFrame(.santa).phase != nil && s.second == .robin && s.terrain == .ice)
        s.opts.scenery.local=true
        s.setSantaActivity(.read)
        precondition(s.terrain == .local && s.habitat.time(.santa)==0)
        s.restoreScenery()
        precondition(s.opts.scenery==Landscape(calibratedSpan:822,partner:.robin,activity:.auto))
        precondition(s.opts.trim && s.opts.snow==1 && s.opts.roster==roster && s.second == .robin)
        precondition(s.opts.pinned == .santa && !s.opts.showsCountdown && !s.opts.rotates)
        s.setPinned(false)
        precondition(s.opts.rotates && s.opts.roster==roster && roster.contains(s.hero))
        for i in 0..<3 {
            s.opts.mood=i
            precondition(s.opts.rotation==[1500.0,900,300][i])
            s.opts.frequency=i
            precondition(s.opts.delay==[Double.infinity,3600,1200][i])
        }
        s.opts.offers=true
        s.invitation = .rescue
        s.opts.frequency=0
        precondition(s.invitation==nil)
        print("PASS: daily cast, fixed and random partners, rotation, Santa actions and scoped reset")
        pinnedShows(s)
        residentFrames()
    }

    private static func partnerRules() {
        let s=Story()
        s.changed={ [weak s] old in s?.optionsChanged(old) }
        s.allowAuto=false
        s.setPartner(Story.randomPartner,for:nil)
        s.selectHero(.penguin)
        s.setPartner(Friend.rabbit.rawValue,for:.penguin)
        precondition(s.second == .rabbit && s.opts.candidates==Friend.selectable)
        s.advance(6,pointer:.zero,top:200)
        let ledger=s.habitat,visit=s.visit,journey=s.journey
        s.setPartner(Friend.kitten.rawValue,for:.rabbit)
        s.setPartner(Friend.rabbit.rawValue,for:.rabbit)
        s.setPartner(Story.noPartner,for:.express)
        s.setPartner(Friend.robin.rawValue,for:nil)
        s.setSantaActivity(.read)
        precondition(s.hero == .penguin && s.second == .rabbit && s.habitat==ledger &&
                     s.visit==visit && s.journey==journey)
        let restored=Story(try! JSONDecoder().decode(Preferences.self,from:JSONEncoder().encode(s.opts)))
        precondition(restored.opts==s.opts)
        restored.selectHero(.santa)
        precondition(restored.second == .robin && restored.habitatFrame(.santa).phase==nil)
        s.deck=[.express,.rabbit]
        for (lead,partner) in [(Friend.rabbit,Friend.kitten),(.express,nil)] as [(Friend,Friend?)] {
            s.visit=s.opts.rotation-0.1
            s.advance(0.15,pointer:.zero,top:200)
            precondition(s.hero==lead && s.second==partner)
        }
        s.setPartner(Story.inheritPartner,for:.express)
        precondition(s.second == .robin && s.opts.partnerChoice(for:.express)==Story.inheritPartner)
        s.opts.roster=[.rabbit,.express]
        s.setPartner(Friend.rabbit.rawValue,for:nil)
        precondition(s.opts.rotates && s.second == .rabbit)
        s.selectHero(.rabbit)
        precondition(s.second == .kitten && s.opts.scenery.partner == .rabbit)
        s.setPartner(Story.inheritPartner,for:.rabbit)
        precondition(s.hero == .express && s.second == .rabbit && !s.opts.rotates)
        s.setPartner(Story.randomPartner,for:.rabbit)
        precondition(s.opts.rotates)
        s.selectHero(.rabbit)
        precondition(s.second == .express)
        s.setPartner(Story.randomCount,for:.rabbit)
        for _ in 0..<20 {s.pair();precondition(s.second==nil || s.second == .express)}
        print("PASS: per-lead partners, inheritance, off-stage edits, rotation and persistence")
    }

    private static func sceneSwitches() {
        let s=Story()
        s.changed={ [weak s] old in s?.optionsChanged(old) }
        s.allowAuto=false
        func tick(_ seconds:Double) {s.advance(seconds,pointer:.zero,top:200)}
        func checkStart(_ f:Friend,_ elapsed:Double=0) {
            let q=s.habitatFrame(f,other:s.second==f)
            let key=String(f.rawValue)
            precondition(q.phase != nil && abs(q.beat.storyElapsed-elapsed)<0.000001,
                         "incorrect scene start: \(f) \(q.beat)")
            precondition(s.habitat.entries[key]==nil && s.habitat.lives[key]==nil)
        }
        _=s.activities.album.record(.boot)
        let album=s.activities.album
        for f in Friend.selectable {
            let other:Friend=f == .santa ? .rabbit:.santa
            s.selectHero(f);tick(3)
            let old=s.habitat
            s.selectHero(f)
            precondition(s.habitat==old)
            s.selectHero(other);tick(1);s.selectHero(f)
            checkStart(f)
            precondition(s.companionClock==0 && s.journey==0 && s.response==nil)
            tick(60)
            s.beginHabitatStory(f)
            s.selectHero(other);s.selectHero(f)
            checkStart(f)
        }
        for (f,limit) in [(Friend.express,7),(.rabbit,3)] {
            for count in 1...limit {
                s.selectHero(.santa)
                let event=count-1,marker=f == .express ? 21.0:16.0
                s.habitat.times[String(f.rawValue)]=HabitatSchedule.start(f,event)+HabitatTempo(f,event).seconds(at:marker)+0.1
                s.selectHero(f);checkStart(f)
                precondition(s.habitatFrame(f).beat.completed==count)
            }
        }
        s.selectHero(.santa);tick(9)
        s.setPartner(Friend.kitten.rawValue,for:nil)
        checkStart(.santa);checkStart(.kitten)
        tick(3)
        s.opts.size=42;s.opts.scenery.lighting=1
        checkStart(.santa,3);checkStart(.kitten,3)
        s.setPartner(Story.noPartner,for:nil)
        checkStart(.santa)
        s.opts.roster=[.santa,.deer]
        tick(5)
        s.deck=[.santa,.deer]
        s.visit=s.opts.rotation-0.1;tick(0.15)
        precondition(s.hero == .deer);checkStart(.deer,0.05)
        s.visit=s.opts.rotation-0.1;tick(0.1)
        precondition(s.hero == .santa);checkStart(.santa)
        tick(6)
        s.toggleResidence(.reunion);tick(3);s.toggleResidence(.reunion)
        checkStart(.santa)
        tick(6);s.opts.scenery.local=true;s.opts.scenery.local=false
        checkStart(.santa)
        precondition(s.activities.album==album)
        print("PASS: scene replay on re-entry, rotation, partner and range changes, preserved works and album")
    }

    private static func pinnedShows(_ s:Story) {
        func advance(_ dt:Double) {s.advance(dt,pointer:.zero,top:220)}
        precondition(Show.allCases.compactMap(ResidentScene.init).count==2)
        s.opts.speedIndex=0
        s.visit=33
        let hero=s.hero,partner=s.second,ledger=s.habitat,journey=s.journey
        s.go(.reunion)
        advance(4.5)
        s.toggleResidence(.reunion)
        precondition(s.residentTime==4.5 && s.show == .home && s.residence == .reunion)
        s.toggleResidence(.parade)
        precondition(s.residence == .parade && s.residentTime==0)
        for scene in ResidentScene.allCases {
            s.visit=33
            if s.residence != scene {s.toggleResidence(scene)}
            advance(scene.show.length)
            advance(599.5)
            precondition(s.onStage==scene.show && s.residentTime==619.5)
            advance(0.75)
            precondition(s.residentTime==0.25 && s.visit==33 && s.hero==hero && s.second==partner)
            precondition(s.habitatTarget(at:point(50,-5))==nil)
            s.paused=true
            advance(5)
            s.paused=false
            s.shown=false
            advance(5)
            s.shown=true
            s.opts.scenery.roaming=false
            advance(5)
            s.opts.scenery.roaming=true
            precondition(s.residentTime==0.25)
            advance(24)
            let time=s.residentTime
            for mode in [Show.landing,.midnight,.reunion,.parade] {
                s.go(mode,cast:.one(.santa),late:true)
                if mode.special {
                    precondition(s.previousTown?.residence==scene && s.previousTown?.residentTime==time)
                }
                advance(2)
                precondition(s.onStage==mode && s.residence==nil && s.residentTime==time)
                advance(s.duration-2)
                precondition(s.residence==scene && s.residentTime==time && s.visit==33)
            }
            s.go(.midnight)
            advance(3)
            s.go(.home)
            precondition(s.residence==scene && s.residentTime==time)
            s.opts.endless=false
            s.go(.runner)
            s.stopGame()
            precondition(s.residence==scene && s.residentTime==time)
            s.opts.endless=true
            s.go(.runner)
            s.stopGame()
            precondition(s.celebrating)
            advance(RoundResult.length+0.1)
            precondition(s.residence==scene && s.residentTime==time && s.visit==33)
            advance(1)
            precondition(s.residentTime==time+1)
            let target=scene == .parade ? point(s.span*0.462,-12):point(s.span*0.08,-18)
            precondition(s.habitatTarget(at:point(target.x,2))==nil)
            precondition(s.habitatTarget(at:point(target.x,-500))==nil)
            precondition(s.interact(at:target) && !s.interact(at:target) && s.residentTime==0)
            s.toggleResidence(scene)
            precondition(s.opts.resident==nil && s.onStage == .home && s.visit==1)
            precondition(s.hero==hero && s.second==partner && s.habitat==ledger && s.journey==journey)
        }
        s.toggleResidence(.parade)
        s.selectHero(.kitten)
        precondition(s.onStage == .home && s.opts.resident==nil && s.hero == .kitten)
        print("PASS: pin, replace, cancel, replay after 600s, pause/hide, four one-shots, game exit, resume, hit testing")
    }

    private static func residentFrames() {
        let scene=Scene(art:paradeArt)
        precondition(scene.encores.width==scene.encores.height*3)
        let s=Story()
        s.opts.snow=0
        s.opts.scenery.lighting=2
        s.opts.trim=false
        s.allowAuto=false
        for mode in ResidentScene.allCases {
            s.toggleResidence(mode)
            for w in [285,848,1600] {
                s.span=Double(w)
                s.opts.size=w==285 ? 80:w==848 ? 36:24
                let h=420
                let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,
                                  space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
                ctx.move(0,60)
                ctx.scaleBy(x:1,y:-1)
                func frame(_ time:Double) -> Data {
                    s.residentTime=time
                    ctx.clear(box(0,60-Double(h),s.span,Double(h)))
                    scene.stage(ctx,s,360)
                    let data=Data(bytes:ctx.data!,count:ctx.bytesPerRow*ctx.height)
                    // At the narrowest width a parade actor is just 16 pt tall.
                    // Ignore the snowbank, scale the minimum coverage to the cast.
                    let height=mode == .parade ? min(59,s.opts.size*1.14,s.span/17.5):s.span*0.08
                    let aboveGround=stride(from:3,to:(h-70)*w*4,by:4).filter {data[$0]>80}
                    precondition(aboveGround.count>Int(height*height*0.25),"empty frame \(mode) \(w) \(time) pixels=\(aboveGround.count)")
                    precondition(aboveGround.contains {($0/4)%w < w/3})
                    precondition(aboveGround.contains {($0/4)%w > w*2/3})
                    return data
                }
                let intro=frame(5),rest=frame(21)
                precondition(intro != rest && frame(23) != rest && frame(21)==rest)
                _=frame(19.95)
                _=frame(619)
                if CommandLine.arguments.contains("--panel-renders") {
                    _=frame(22.5)
                    let path=URL(fileURLWithPath:"work/renders/panels")
                    try! FileManager.default.createDirectory(at:path,withIntermediateDirectories:true)
                    let url=path.appendingPathComponent("\(mode.rawValue)-\(w).png")
                    let dest=CGImageDestinationCreateWithURL(url as CFURL,"public.png" as CFString,1,nil)!
                    CGImageDestinationAddImage(dest,ctx.makeImage()!,nil)
                    precondition(CGImageDestinationFinalize(dest))
                }
            }
        }
        print("PASS: animated resident openings, transitions and idle frames on 285, 848, 1600 pt Docks")
    }
}
