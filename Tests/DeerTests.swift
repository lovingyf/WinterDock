import Foundation
import CoreGraphics

extension Checks {
    static func deerWalks() {
        func model(_ width:Double=650,_ side:Int=0,_ size:Double=36)->Story {
            var p=Preferences();p.pinned = .deer;p.size=size;p.speedIndex=3;p.scenery.position=side
            let s=Story(p);s.allowAuto=false;s.span=width
            s.habitat.times["0"]=HabitatSchedule.start(.deer,0)+HabitatTempo(.deer).duration+1
            return s
        }
        for width in [285.0,650,1200] {for side in [0,2] {for size in [36.0,80] {
            let s=model(width,side,size),q=s.habitatFrame(.deer),layout=LifeLayout(q:q,span:width)
            s.startLife(.deerWander,q)
            var state=s.lifeState(s.habitatFrame(.deer))
            let t=state.timings(q,width),duration=state.activeDuration(q,width)
            precondition((layout.opposite-(q.lane.left+q.lane.right)/2)*q.direction>0,"deer never reaches the opposite half")
            precondition(abs(layout.opposite-q.home)>q.lane.width*0.39,"deer is still confined to the nest")
            var prior=state.pose(q,width),outward=0.0,homeward=0.0
            for tick in 1...Int(ceil((duration+1)*60)) {
                state.age=Double(tick)/60
                let v=state.pose(q,width),dx=v.x-prior.x
                precondition(v.x>=q.lane.left && v.x<=q.lane.right,"deer stroll leaves the scene")
                precondition(abs(dx)*60<q.h*0.651,"deer stroll is too fast")
                if abs(dx)>0.001 {
                    precondition(dx*v.facing>0,"deer walks backwards on return")
                    if v.stage==1 {outward+=abs(dx)}
                    if v.stage==3 {homeward+=abs(dx)}
                }
                if v.stage==prior.stage && [1,3].contains(v.stage) {
                    precondition(v.distance>=prior.distance-0.001,"returning hoof cycle runs backwards")
                }
                prior=v
            }
            precondition(outward>q.h && homeward>q.h,"deer stroll is not a round trip")
            precondition(abs(prior.x-q.home)<0.001 && prior.rest>0.99,"deer fails to return and settle in its nest")
            state.age=t.rise+t.walk+2
            let pause=state.pose(q,width)
            precondition(abs(pause.x-layout.opposite)<0.001 && pause.stage==2,"no pause at the far end")
            state.age=t.rise+t.walk*0.4
            let saved=try! JSONDecoder().decode(LivingState.self,from:JSONEncoder().encode(state))
            precondition(saved==state,"saved stroll loses timing or pose")
            s.span=width+1
            let resized=s.habitatFrame(.deer),resizedPose=state.pose(resized,s.span)
            precondition(state.timings(resized,s.span).walk==t.walk && resizedPose.stage==1,"Dock resize changes the activity phase")
            precondition(abs(resizedPose.x-state.pose(q,width).x)<2,"Dock resize makes the deer jump")
        }}}
        print("PASS: deer reaches the opposite side, pauses, returns to its nest; slow pace, both layouts, narrow/wide Dock, saved route and resize")

        for side in [0,2] {
            let s=model(650,side),tempo=HabitatTempo(.deer)
            for (a,b) in [(2.0,7.0),(14.0,19.0)] {
                let start=tempo.seconds(at:a),end=tempo.seconds(at:b)
                precondition(end-start>=6-0.001,"deer story walk was not slowed")
                var previous:(x:Double,distance:Double,hooves:[Hoof],facing:Double)?
                for tick in 0...600 {
                    let seconds=start+(end-start)*Double(tick)/600
                    s.habitat.times["0"]=HabitatSchedule.start(.deer,0)+seconds
                    let q=s.habitatFrame(.deer),u=q.phase!,step=DeerStoryStep(q,u)
                    let facing=u<14 ? step.outward:-q.direction
                    let hooves=[0.0,0.25,0.5,0.75].map {Hoof(distance:step.distance*850/q.h,beat:$0,weight:1)}
                    if let prev=previous {
                        let dx=q.x-prev.x
                        precondition(step.distance>=prev.distance-0.001,"story return reverses gait phase")
                        precondition(abs(dx)*600/(end-start)<q.h*0.751,"story deer moves too fast")
                        if abs(dx)>0.001 {precondition(dx*facing>0,"story deer faces away from its travel")}
                        for i in hooves.indices where hooves[i].lift==0 && prev.hooves[i].lift==0 {
                            let worldDelta=dx+facing*(hooves[i].x-prev.hooves[i].x)*q.h/850
                            precondition(abs(worldDelta)<0.00001,"planted hoof slides in the world during return")
                        }
                    }
                    previous=(q.x,step.distance,hooves,facing)
                }
            }
        }
        print("PASS: slower story walking; forward gait phase and planted world-space hooves on outward and homeward legs")

        let s=model(),q=s.habitatFrame(.deer)
        s.startLife(.deerWander,q)
        var state=s.lifeState(s.habitatFrame(.deer));let t=state.timings(q,s.span)
        state.age=t.rise+t.walk+1;state.stamp=q.beat.idleElapsed!
        s.habitat.lives["0"]=state
        let before=s.habitatFrame(.deer)
        s.beginHabitatStory(.deer)
        precondition(abs(s.habitatFrame(.deer).x-before.x)<0.001,"click teleports a deer at the far end")
        let entry=s.habitat.entries["0"]!
        var last=s.habitatFrame(.deer)
        for _ in 0..<Int(ceil((entry.duration+0.2)*60)) {
            s.advance(1/60,pointer:point(-1000,-1000),top:180)
            let now=s.habitatFrame(.deer)
            precondition(abs(now.x-last.x)*60<q.h*0.66,"clicked deer races home or jumps")
            last=now
        }
        let legacy=model(),oldTempo=HabitatTempo(.deer,revision:5)
        for at in [oldTempo.seconds(at:5),oldTempo.duration+137] {
            let old=HabitatSchedule.start(.deer,0,revision:5)+at
            let json="{\"version\":5,\"times\":{\"0\":\(old)}}"
            let ledger=try! JSONDecoder().decode(HabitatLedger.self,from:Data(json.utf8))
            let a=HabitatBeat(.deer,old,revision:5),b=HabitatBeat(.deer,ledger.time(.deer))
            precondition(a.completed==b.completed && a.event==b.event,"migration resets deer progress")
            if let phase=a.phase {precondition(abs(phase-b.phase!)<0.001,"migration changes the story pose")}
            else {precondition(abs(a.idleElapsed!-b.idleElapsed!)<0.001,"migration resets the ten-minute rest")}
        }
        let lq=legacy.habitatFrame(.deer)
        let old=LivingState(action:.deerGraze,source:LifeAnchor(x:lq.home/legacy.span,facing:lq.direction,site:.deerNest),age:1.5+5.8*0.4)
        let migrated=old.prepared(lq,legacy.span,legacy:true).pose(lq,legacy.span)
        precondition(abs(migrated.x-(lq.home+(lq.far-lq.home)*ease(0.4)))<0.001,"existing stroll jumps when its pace changes")
        let initial=LivingState.at(lq,legacy.span,24.1)
        precondition(initial.action == .deerWander,"far stroll is hidden behind many nest activities")
        let scheduled=model(),sq=scheduled.habitatFrame(.deer),far=LifeLayout(q:sq,span:scheduled.span).opposite
        var arrived=false,returned=false
        for _ in 0..<2400 {
            scheduled.advance(0.1,pointer:point(-1000,-1000),top:180)
            let frame=scheduled.habitatFrame(.deer)
            if let pose=frame.life,pose.action == .deerWander {
                if abs(pose.x-far)<0.01 && pose.stage==2 {arrived=true}
                if arrived && abs(pose.x-sq.home)<0.01 && pose.rest>0.99 {returned=true}
            }
        }
        precondition(arrived && returned,"automatic idle never completes a real cross-scene stroll")
        print("PASS: automatic idle round trip; far-end click stays slow and continuous; v5 story/idle progress and existing walk phase preserved")
    }
}
