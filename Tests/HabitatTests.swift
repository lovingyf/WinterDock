import Foundation
import CoreGraphics
extension Checks {
    static func habitats() {
        var old=Preferences();old.roster=[.robin];old.pinned = .robin;old.selected = .robin;old.scenery.activity = .ride
        old.migrateLandscape()
        precondition(old.roster == [.santa] && old.pinned == .santa && old.selected == .santa)
        precondition(old.scenery.activity == .sled && !Activity.allCases.contains(.ride))
        precondition(Friend.selectable.count==8 && !Friend.selectable.contains(.robin))
        let encoded=try! JSONEncoder().encode(old)
        precondition(try! JSONDecoder().decode(Preferences.self,from:encoded)==old)
        for f in Friend.selectable {
            var active=0
            for sec in 0..<3600 {if HabitatBeat(f,Double(sec)).phase != nil {active+=1}}
            precondition(active<560,"\(f) spends too much time moving: \(active)")
        }
        precondition(HabitatBeat(.santa,56).phase==nil)
        precondition(HabitatBeat(.santa,HabitatSchedule.start(.santa,1)+0.01).phase != nil)
        for f in [Friend.express,.rabbit] {
            var previous=0
            for tick in 0...8000 {
                let beat=HabitatBeat(f,Double(tick)/2)
                precondition(beat.completed>=previous)
                previous=beat.completed
            }
            precondition(previous==(f == .express ? 7:3))
            let replay=HabitatBeat(f,HabitatSchedule.start(f,8)+0.5)
            precondition(replay.phase != nil && replay.completed==(f == .express ? 7:3))
        }
        var prefs=Preferences();prefs.pinned = .express;prefs.speedIndex=3
        let s=Story(prefs);s.allowAuto=false
        s.advance(30,pointer:point(-1000,-1000),top:200)
        precondition(HabitatBeat(.express,s.habitat.time(.express)).completed==1)
        let kept=s.habitat
        s.selectHero(.rabbit);s.advance(22,pointer:.zero,top:200);s.selectHero(.express)
        precondition(HabitatBeat(.express,s.habitat.time(.express)).phase != nil)
        precondition(HabitatBeat(.express,s.habitat.time(.express)).completed==HabitatBeat(.express,kept.time(.express)).completed)
        let recovered=try! JSONDecoder().decode(HabitatLedger.self,from:JSONEncoder().encode(s.habitat))
        precondition(recovered==s.habitat)
        s.habitat.times[String(Friend.express.rawValue)]=70
        let x=s.habitatFrame(.express).x
        precondition(s.interact(at:point(x,-s.visitorSize*0.35)))
        precondition(s.response?.target.object == .actor)
        let before=s.habitat.time(.express)
        guard let entry=s.habitat.entries[String(Friend.express.rawValue)] else {
            preconditionFailure("点击小熊后应从当前站位接入下一趟列车剧情")
        }
        precondition(entry.event==HabitatBeat(.express,before).event && entry.age==0)
        s.advance(entry.duration,pointer:.zero,top:200)
        precondition(s.habitat.time(.express)==before)
        for _ in 0..<90 {s.advance(1/30,pointer:.zero,top:200)}
        precondition(s.habitat.time(.express)>before && HabitatBeat(.express,s.habitat.time(.express)).phase != nil)
        s.advance(1,pointer:.zero,top:200)
        precondition(s.response==nil && s.habitat.time(.express)>before)
        precondition(!s.interact(at:point(-1000,-1000)))
        s.habitat.times[String(Friend.express.rawValue)]=5;s.response=nil;s.responseCooldown=0
        let moving=s.habitatFrame(.express)
        precondition(s.interact(at:point(moving.x,-moving.h*0.4)))
        precondition(s.pendingResponse==nil && s.response?.busy==true)
        for _ in 0..<100 { _=s.interact(at:point(moving.x,-moving.h*0.4)) }
        s.advance(25,pointer:.zero,top:200)
        precondition(s.pendingResponse==nil && s.response==nil)
        s.response=nil;s.paused=true
        let frozen=s.habitat
        s.advance(100,pointer:.zero,top:200)
        precondition(s.habitat==frozen && !s.interact(at:point(x,-20)))
        s.paused=false;s.opts.scenery.roaming=false
        s.advance(100,pointer:.zero,top:200)
        precondition(s.habitat==frozen)
        s.opts.scenery.roaming=true
        for game in Show.games {
            s.go(game)
            s.advance(5,pointer:.zero,top:200)
            precondition(s.show==game && s.habitat==frozen && !s.interact(at:point(x,-20)))
            s.go(.home)
        }
        for width in [285.0,450,830,1600] {
            s.span=width
            for size in [24.0,36,80] {
                s.opts.size=size
                for side in 0...2 {
                    s.opts.scenery.position=side
                    for f in Friend.selectable {
                        s.selectHero(f)
                        for tick in 0...800 {
                            s.habitat.times[String(f.rawValue)]=Double(tick)/4
                            let q=s.habitatFrame(f)
                            precondition(q.x.isFinite && q.h>0 && q.h.isFinite)
                            if f != .santa {precondition(q.x>=0 && q.x<=width,"\(f) outside lane")}
                        }
                    }
                }
            }
        }
        s.selectHero(.penguin);s.opts.size=36;s.span=800
        s.habitat=HabitatLedger();s.habitat.times[String(Friend.penguin.rawValue)]=0
        let p=s.habitatFrame(.penguin)
        precondition(abs(p.x-p.h*0.52)<0.001)
        for f in Friend.selectable {
            s.selectHero(f);s.opts.scenery=Landscape();s.span=830;s.response=nil;s.habitat=HabitatLedger()
            var previous:Double?=nil
            for tick in 0...72000 {
                s.habitat.times[String(f.rawValue)]=Double(tick)/120
                let q=s.habitatFrame(f)
                if let prior=previous {
                    precondition(abs(q.x-prior)<8,"\(f) teleports at \(Double(tick)/120): \(prior) -> \(q.x)")
                }
                previous=q.x
            }
        }
        for f in Friend.selectable {
            s.selectHero(f);s.opts.scenery=Landscape();s.span=830
            s.habitat.times[String(f.rawValue)]=f == .express ? 4400:f == .rabbit ? 1400:70
            let q=s.habitatFrame(f)
            s.response=nil;s.responseCooldown=0
            precondition(s.interact(at:point(q.x,-q.h*0.5-(q.life?.y ?? 0))))
            precondition(s.response?.target == HabitatTarget(friend:f,object:.actor))
            s.response=nil;s.responseCooldown=0
            let buildingCenter=point(s.buildingX,-s.placeSize*0.5)
            if f == .squirrel {
                precondition(s.habitatTarget(at:buildingCenter)?.object == .perch)
            }
            let buildingPoint=f == .squirrel ? point(s.buildingX,-s.placeSize*0.15):buildingCenter
            precondition(s.interact(at:buildingPoint))
            precondition(s.response?.target.object == .building)
            if [.express,.rabbit,.kitten].contains(f) {
                s.response=nil;s.responseCooldown=0
                let x=f == .kitten ? q.home+q.direction*q.h*2.05:q.far
                precondition(s.interact(at:point(x,-q.h*0.1)))
                precondition(s.response?.target.object == .creation)
            }
        }
        s.response=nil
        var writes=0;s.habitatChanged={_ in writes+=1}
        s.advance(11,pointer:.zero,top:200);s.flushHabitat()
        precondition(writes==1)
        print("PASS: eight habitats, low activity budget, finite construction, persistence, migration, immediate input, pause and bounds")
    }
}
