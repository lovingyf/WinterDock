import Foundation
import CoreGraphics

extension Checks {
    static func habitatTiming() {
        for f in Friend.selectable {
            for event in [0,1,2,7,8] {
                let tempo=HabitatTempo(f,event),start=HabitatSchedule.start(f,event)
                let upper=f == .santa ? 36.0:f == .express ? 30:25
                precondition(tempo.duration>=5 && tempo.duration<upper,"story is still too slow")
                precondition(HabitatBeat(f,start+0.001).phase != nil)
                let end=start+tempo.duration
                for rest in [0.001,10,60,300,599.99] {
                    precondition(HabitatBeat(f,end+rest).phase==nil,"story repeats before its ten-minute rest")
                }
                let next=HabitatSchedule.start(f,event+1)
                precondition(abs(next-end-600)<0.000001)
                precondition(HabitatBeat(f,next+0.001).event==event+1 && HabitatBeat(f,next+0.001).phase != nil)
                var prior=0.0
                for frame in 0...Int(tempo.duration*120) {
                    let p=tempo.pose(at:Double(frame)/120)
                    precondition(p>=prior,"story retiming reverses a pose")
                    prior=p
                }
            }
            var positions:[Double]=[]
            for speed in [0,2,4] {
                var prefs=Preferences();prefs.pinned=f;prefs.speedIndex=speed
                let s=Story(prefs);s.allowAuto=false;s.span=830
                for _ in 0..<150 {s.advance(1/30,pointer:point(-1000,-1000),top:200)}
                precondition(abs(s.habitat.time(f)-5)<0.000001,"slow idle setting slows the story")
                positions.append(s.habitatFrame(f).x)
                precondition(abs(s.clock-5*Preferences.speeds[speed])<0.000001)
                precondition(s.companionClock>=3.25-0.00001 && s.companionClock<=5.00001)
                s.habitat.times[String(f.rawValue)]=70;s.response=nil;s.responseCooldown=0
                let q=s.habitatFrame(f)
                precondition(s.interact(at:point(q.x,-q.h*0.4)))
                s.advance(3.21,pointer:.zero,top:200)
                precondition(s.response==nil,"click response is slowed with the idle setting")
            }
            precondition(positions.allSatisfy{abs($0-positions[0])<0.000001})
        }
        let santa=HabitatTempo(.santa)
        precondition(santa.seconds(at:19)-santa.seconds(at:16)<0.8,"gift pickup has an empty wait")
        precondition(santa.seconds(at:10.8)-santa.seconds(at:6)<2.1,"letter reading drags")
        precondition(santa.seconds(at:45)-santa.seconds(at:37)<=2.1,"empty scene lasts too long")
        let old=Data(#"{"times":{"3":17.5,"2":1100,"4":500,"5":70}}"#.utf8)
        let migrated=try! JSONDecoder().decode(HabitatLedger.self,from:old)
        precondition(abs(HabitatBeat(.santa,migrated.time(.santa)).phase!-17.5)<0.000001)
        precondition(HabitatBeat(.express,migrated.time(.express)).completed==7)
        precondition(HabitatBeat(.rabbit,migrated.time(.rabbit)).completed==3)
        precondition(HabitatBeat(.kitten,migrated.time(.kitten)).completed==1)
        precondition(try! JSONDecoder().decode(HabitatLedger.self,from:JSONEncoder().encode(migrated))==migrated)
        for revision in [2,3] {for f in Friend.selectable {
            for event in [0,1,6,7] {
                let priorStart=HabitatSchedule.start(f,event,revision:revision),oldTempo=HabitatTempo(f,event,revision:revision)
                for local in [oldTempo.duration*0.5,oldTempo.duration+20,oldTempo.duration+599] {
                    var ledger=HabitatLedger();ledger.version=revision;ledger.times[String(f.rawValue)]=priorStart+local
                    let updated=try! JSONDecoder().decode(HabitatLedger.self,from:JSONEncoder().encode(ledger))
                    let before=HabitatBeat(f,priorStart+local,revision:revision),after=HabitatBeat(f,updated.time(f))
                    precondition(updated.version==6 && before.event==after.event && before.completed==after.completed)
                    precondition(abs((before.phase ?? -1)-(after.phase ?? -1))<0.00001)
                    precondition(abs((before.idleElapsed ?? -1)-(after.idleElapsed ?? -1))<0.00001)
                }
            }
        }}
        storyTravelPace()
        // Sit-down and entering a box need enough real frames to read as motion.
        for (f,a,b) in [(Friend.santa,55.0,56.0),(.express,31.5,32),(.kitten,14.2,14.85),(.kitten,16.0,16.5)] {
            let tempo=HabitatTempo(f)
            precondition(tempo.seconds(at:b)-tempo.seconds(at:a)>=0.5)
        }
        let s=Story();s.allowAuto=false;s.span=830
        s.opts.scenery.surface=Terrain.local.rawValue
        s.clock=6003.5;s.companionClock=6003.5
        precondition(s.responseFor(.santa) != nil,"local idle gestures stop after ten minutes")
        s.opts.scenery.surface = -1
        for speed in [0,2,4] {
            s.opts.speedIndex=speed
            for show in [Show.landing,.midnight,.parade,.reunion] {
                s.go(show);s.advance(1,pointer:.zero,top:220)
                precondition(s.age==1,"special scene inherits idle slow motion")
            }
        }
        livingScenes()
        print("PASS: normal story pace at all idle speeds, bounded waits, 600-second rest and replay, living idles, persistent construction, legacy migration and continuous transitions")
    }
}


extension Checks {
    static func storyTravelPace() {
        let pointer=point(-1000,-1000)
        for width in [285.0,830,1600] {for side in [0,1] {for f in [Friend.santa,.express] {
            var prefs=Preferences();prefs.pinned=f;prefs.size=36;prefs.scenery.position=side
            let s=Story(prefs);s.allowAuto=false;s.span=width
            let tempo=HabitatTempo(f),start=HabitatSchedule.start(f,0)
            let legs=f == .santa ? [(28.0,37.0),(45,53)]:[(5.0,13.0),(25,30)]
            for (a,b) in legs {
                let from=tempo.seconds(at:a),to=tempo.seconds(at:b)
                var prior:Double?=nil,peak=0.0
                for tick in 0...Int((to-from)*120) {
                    s.habitat.times[String(f.rawValue)]=start+from+Double(tick)/120
                    let x=s.habitatFrame(f).x
                    if let prior {peak=max(peak,abs(x-prior)*120)}
                    prior=x
                }
                let cap=(f == .santa ? 0.37:0.24)*width
                precondition(peak<cap,"special travel rushes across Dock: \(f), \(width), \(peak)")
            }
            if f == .express {
                s.habitat.times[String(f.rawValue)]=HabitatSchedule.start(f,7)+HabitatTempo(f,7).duration+60
                let q=s.habitatFrame(f)
                var life=LivingState(action:.bearGifts,source:LifeAnchor(x:q.far/width),stamp:60,event:7)
                life.age=life.activeDuration(q,width)+5
                s.habitat.lives[String(f.rawValue)]=life
                s.beginHabitatStory(f)
                var previous=s.habitatFrame(f).x,lastPose=s.habitatFrame(f).life
                let seconds=s.habitat.entries[String(f.rawValue)]!.duration+tempo.seconds(at:5)
                for _ in 0..<Int(seconds*120) {
                    s.advance(1/120,pointer:pointer,top:220)
                    let next=s.habitatFrame(f).x
                    precondition(abs(next-previous)*120<q.h*2.2,"bear dashes from gift tree to cab")
                    if let pose=s.habitatFrame(f).life,let prior=lastPose,pose.facing != prior.facing {
                        precondition(max(pose.turn?.middleWeight ?? 0,prior.turn?.middleWeight ?? 0)>0.9,"bear flips without a front-facing turn pose")
                    }
                    previous=next;lastPose=s.habitatFrame(f).life
                }
            }
        }}}
        // Retiming must preserve the running fragment, its endpoint and the
        // remaining ten-minute rest in saved 0.17/0.18 scene state.
        for f in [Friend.santa,.express] {
            let s=Story();s.selectHero(f);s.allowAuto=false;s.span=830
            s.habitat.times[String(f.rawValue)]=HabitatSchedule.start(f,2)+HabitatTempo(f,2).duration+110
            let q=s.habitatFrame(f)
            s.habitat.lives[String(f.rawValue)]=s.lifeState(q)
            let before=s.habitat.lives
            s.habitat.version=3
            s.habitat.times[String(f.rawValue)]=HabitatSchedule.start(f,2,revision:3)+HabitatTempo(f,2,revision:3).duration+110
            let loaded=try! JSONDecoder().decode(HabitatLedger.self,from:JSONEncoder().encode(s.habitat))
            precondition(loaded.lives==before && abs(HabitatBeat(f,loaded.time(f)).idleElapsed!-110)<0.00001)
        }
        for f in Friend.selectable where ![Friend.santa,.express,.deer,.penguin].contains(f) {
            for event in [0,1] {
                let old=HabitatTempo(f,event,revision:3),now=HabitatTempo(f,event)
                precondition(old.duration==now.duration)
                for t in stride(from:0.0,to:old.duration,by:0.1) {precondition(old.pose(at:t)==now.pose(at:t))}
            }
        }
        print("PASS: slower Santa sleigh and bear train travel, normal boarding from distant gifts, unchanged other stories and preserved v3 living state")
    }
}
