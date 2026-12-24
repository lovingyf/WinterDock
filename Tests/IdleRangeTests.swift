import Foundation
import CoreGraphics

extension Checks {
    static func idleRange() {
        let pointer=point(-1000,-1000)
        func model(_ f:Friend,_ width:Double=650,_ side:Int=0,_ size:Double=36)->Story {
            var p=Preferences();p.pinned=f;p.size=size;p.scenery.position=side
            let s=Story(p);s.allowAuto=false;s.span=width
            let event=f == .express ? 7:f == .rabbit ? 3:0
            s.habitat.times[String(f.rawValue)]=HabitatSchedule.start(f,event)+HabitatTempo(f,event).duration+0.01
            return s
        }
        for width in [285.0,650,1200] {for side in [0,1,2] {for size in [36.0,80] {for f in Friend.selectable {
            let s=model(f,width,side,size),q=s.habitatFrame(f),layout=LifeLayout(q:q,span:width)
            let action=LifeAction.sequence(f,q.beat.completed).first!
            precondition(action.exploring || action == .deerWander,"remote idle hidden behind local chores")
            s.startLife(action,q)
            var state=s.lifeState(s.habitatFrame(f))
            let timing=state.timings(q,width),duration=state.activeDuration(q,width)
            let start=state.pose(q,width)
            let target=f == .deer ? layout.opposite:layout.explorePoint(state.travel!.exploreEdge!)
            precondition(abs(target-start.x)>q.h*0.6,"idle still stays near home: \(f), \(width), \(side)")
            var previous=start,maximumHop=0.0
            for tick in 1...Int(ceil((duration+1)*60)) {
                state.age=Double(tick)/60
                let v=state.pose(q,width),dx=v.x-previous.x
                precondition(v.x>=0 && v.x<=width && v.y.isFinite,"idle leaves the Dock")
                precondition(abs(v.y-previous.y)<q.h*0.2,"idle jump loses ground contact")
                if v.stage==1 || v.stage==3 && f == .deer {
                    let ceiling=f == .deer ? 0.651:LifeTravel.hopping(f) ? 2.2:LifeTravel.pace(f)+0.002
                    precondition(abs(dx)*60<q.h*ceiling+0.01,"wide route causes a sprint: \(f), \(action)")
                    if abs(dx)>0.00001 && v.stage==previous.stage {precondition(dx*v.facing>0,"idle walks backwards: \(f)")}
                    if v.stage==previous.stage {precondition(v.distance>=previous.distance-0.0001,"walking cycle reverses")}
                    if let hop=v.hop {
                        maximumHop=max(maximumHop,abs(target-start.x)/Double(state.travel!.hops))
                        if hop.air==0 || hop.air==1 {precondition(v.y<0.001,"hop never lands")}
                    }
                }
                previous=v
            }
            precondition(maximumHop<=q.h*1.051,"hop spans a whole scene")
            state.age=timing.rise+timing.walk+2
            precondition(abs(state.pose(q,width).x-target)<0.001,"actor never reaches the far end")
            state.age=timing.rise+timing.walk*0.43
            let before=state.pose(q,width)
            let saved=try! JSONDecoder().decode(LivingState.self,from:JSONEncoder().encode(state))
            precondition(saved==state,"route timing or destination lost on save")
            s.span=width+1
            let resized=s.habitatFrame(f),after=state.pose(resized,s.span)
            precondition(state.timings(resized,s.span).walk==timing.walk && after.stage==before.stage,"resize changes movement phase")
            precondition(abs(after.x-before.x)<2,"resize makes remote walker jump")
            s.span=width
            state.age=duration+2
            let next=state.next(q,width),nextStart=next.pose(q,width)
            precondition(abs(nextStart.x-state.pose(q,width).x)<0.001,"local task teleports back from far end")
            if LifeTravel.hopping(f) {
                let distance=abs(LifeLayout(q:q,span:width).points(next.action,next.cycle,next.source.toyShift,next.source.storedCones,next.source.carry,next.travel?.exploreEdge).0-layout.exit(next.source))
                precondition(distance/Double(next.travel!.hops)<=q.h*1.051,"return to local task has enormous jumps")
            }
            // Both click-triggered and automatic stories use this same handoff.
            state.age=timing.rise+timing.walk+1;state.stamp=q.beat.idleElapsed!
            s.habitat.lives[String(f.rawValue)]=state
            let remote=s.habitatFrame(f)
            s.beginHabitatStory(f)
            precondition(abs(s.habitatFrame(f).x-remote.x)<0.001,"far-end click teleports")
            let entry=s.habitat.entries[String(f.rawValue)]!
            let exit=layout.exit(entry.source),travelDistance=abs(entry.origin*width-exit)
            if LifeTravel.hopping(f) {precondition(travelDistance/Double(entry.hops!)<=q.h*1.051,"story handoff has giant jumps")}
            precondition(entry.travel==0 || travelDistance/entry.travel<q.h*1.501,"story handoff races across Dock")
        }}}}
        print("PASS: eight idle routes reach remote destinations; left/automatic/right layouts, 285/650/1200 pt, 36/80 pt actors, slow strides, small planted hops, saved timing and resize")

        for f in Friend.selectable {
            let s=model(f),q=s.habitatFrame(f)
            var low=q.x,high=q.x,actions=Set<LifeAction>(),rested=false
            let completed=q.beat.completed
            for tick in 0..<6000 {
                s.advance(0.1,pointer:pointer,top:180)
                let now=s.habitatFrame(f)
                if let pose=now.life {
                    low=min(low,pose.x);high=max(high,pose.x);actions.insert(pose.action)
                    rested = rested || pose.stage==6 && pose.hold>10
                }
                if tick<5998 {precondition(now.beat.completed==completed,"idle invents construction")}
            }
            precondition(high-low>q.lane.width-q.h*4.4,"automatic idle still uses a small local area: \(f)")
            precondition(actions.count>=4 && rested,"remote outings replaced varied quiet life: \(f)")
            precondition(s.habitatFrame(f).beat.phase != nil,"idle postpones ten-minute story")
        }
        let old=model(.squirrel),q=old.habitatFrame(.squirrel)
        let source=LifeAnchor(x:q.home/old.span,facing:q.direction,site:.squirrelRest)
        let legacy=LivingState(action:.squirrelPick,source:source,age:1.5+3.8*0.4)
        let imported=legacy.prepared(q,old.span,legacy:true)
        let target=LifeLayout(q:q,span:old.span).points(.squirrelPick,0).0
        precondition(imported.travel!.walk==3.8 && imported.travel!.hops==3)
        precondition(abs(imported.pose(q,old.span).x-(q.home+(target-q.home)*Hop(3,0.4).progress))<0.001,"existing saved idle changes pose during upgrade")
        print("PASS: automatic ten-minute idle covers its full safe range and keeps varied tasks/rest; far-end story handoffs and previous saved poses stay continuous")
    }
}
