import Foundation
import CoreGraphics

extension Checks {
    static func livingScenes() {
        let pointer=point(-1000,-1000)
        func model(_ f:Friend,_ width:Double=830,_ size:Double=36,_ complete:Int=7)->Story {
            var p=Preferences();p.pinned=f;p.size=size;p.speedIndex=0
            let s=Story(p);s.allowAuto=false;s.span=width
            let event=f == .express ? complete:f == .rabbit ? min(3,complete):0
            s.habitat.times[String(f.rawValue)]=HabitatSchedule.start(f,event)+HabitatTempo(f,event).duration+0.001
            return s
        }
        for f in Friend.selectable {
            let s=model(f)
            var actions=Set<LifeAction>(),lastX=s.habitatFrame(f).x
            let initialCount=s.habitatFrame(f).beat.completed
            for tick in 0..<Int(600*30) {
                s.advance(1/30,pointer:pointer,top:220)
                let q=s.habitatFrame(f)
                precondition(abs(q.x-lastX)<max(4,q.h*0.22),"daily life teleports: \(f) \(tick) \(lastX) -> \(q.x)")
                lastX=q.x
                if let v=q.life {actions.insert(v.action)}
                if tick<17990 {precondition(q.beat.completed==initialCount,"life changes construction")}
            }
            precondition(actions.count>=4,"too few different life fragments: \(f), \(actions)")
            precondition(s.habitatFrame(f).beat.phase != nil,"ten-minute story was postponed")
            precondition(s.habitat.entries[String(f.rawValue)] != nil,"automatic story lacks a continuous handoff")
            let data=try! JSONEncoder().encode(s.habitat)
            precondition(try! JSONDecoder().decode(HabitatLedger.self,from:data)==s.habitat,"life persistence loses its endpoint")
            // Selection resumes a running story; clicking does not create a queue.
            s.advance(2,pointer:pointer,top:220)
            let time=s.habitat.time(f);s.selectHero(f)
            precondition(s.habitat.time(f)==time)
            let q=s.habitatFrame(f)
            s.responseCooldown=0;s.response=nil
            _=s.interact(at:point(q.x,-q.h*0.4-(q.life?.y ?? 0)))
            precondition(s.pendingResponse==nil)
        }
        for width in [285.0,830,1600] {for size in [36.0,80] {for f in Friend.selectable {
            let s=model(f,width,size),q=s.habitatFrame(f)
            let layout=LifeLayout(q:q,span:width)
            if f == .santa {precondition(abs(layout.mailbox-layout.deer)>q.h*0.95,"mailbox overlaps the sleigh deer")}
            if f == .kitten {precondition(abs(layout.toy-layout.box)>q.h*1.2,"yarn overlaps the box in a narrow lane")}
            for action in Set(LifeAction.sequence(f,q.beat.completed)+[LifeAction.initial(f,q.beat.completed)]) {
                s.habitat.entries=[:];s.response=nil;s.responseCooldown=0
                s.startLife(action,s.habitatFrame(f))
                var state=s.lifeState(s.habitatFrame(f))
                let duration=state.activeDuration(q,width),done=q.beat.completed
                var previous=state.pose(q,width)
                for frame in 1...Int((duration+1)*60) {
                    state.age=Double(frame)/60
                    let pose=state.pose(q,width)
                    precondition(pose.x.isFinite && pose.y.isFinite && pose.x>=0 && pose.x<=width,"life outside Dock: \(f), \(action)")
                    precondition(abs(pose.x-previous.x)<max(4,q.h*0.15),"activity jumps: \(action) at \(state.age), \(previous.x) -> \(pose.x)")
                    precondition(abs(pose.y-previous.y)<q.h*0.3,"activity loses its support: \(action)")
                    if [.gingerMint,.catPlay,.rabbitBall].contains(action) {
                        let toy=layout.toy+q.direction*q.h*pose.toyShift
                        precondition(toy-q.h*0.2>=0 && toy+q.h*0.2<=width,"moving toy leaves the Dock: \(action)")
                    }
                    previous=pose
                }
                state.age=duration+1;let stopped=state.pose(q,width)
                state.age=duration+20;let stayed=state.pose(q,width)
                precondition(abs(stopped.x-stayed.x)<0.001,"activity returns to its birthplace: \(action)")
                let next=state.next(q,width),start=next.pose(q,width)
                precondition(abs(start.x-stayed.x)<0.001,"next activity forgets its starting point")
                precondition(next.action != action,"identical back-to-back fragment")
                precondition(s.habitatFrame(f).beat.completed==done)
                // A click halfway through a walk, a climb, or a rest must keep
                // the actor's visible position and land safely before the story.
                let tm=state.timings(q,width)
                for age in [0.4,tm.rise+tm.walk*0.5,tm.rise+tm.walk+tm.task+tm.transfer*0.5,duration+8] {
                    state.age=age;state.stamp=s.habitatFrame(f).beat.idleElapsed ?? 0
                    s.habitat.lives[String(f.rawValue)]=state
                    let before=s.habitatFrame(f),count=before.beat.completed
                    s.beginHabitatStory(f)
                    precondition(abs(s.habitatFrame(f).x-before.x)<0.001,"actor click teleports: \(f), \(action)")
                    var x=before.x
                    let join=s.habitat.entries[String(f.rawValue)]!.duration
                    for _ in 0..<Int((join+0.3)*60) {
                        s.advance(1/60,pointer:pointer,top:220)
                        let frame=s.habitatFrame(f)
                        precondition(abs(frame.x-x)<max(4,q.h*0.2),"story join teleports: \(f), \(action)")
                        precondition(frame.beat.completed==count,"click invents construction")
                        x=frame.x
                    }
                    s.habitat.times[String(f.rawValue)]=HabitatSchedule.start(f,state.event)+HabitatTempo(f,state.event).duration+50
                    s.habitat.entries=[:]
                }
            }
        }}}
        for f in Friend.selectable {
            let s=model(f),q=s.habitatFrame(f)
            let before=s.habitat.time(f),count=q.beat.completed
            for _ in 0..<8 {
                s.response=nil;s.responseCooldown=0
                precondition(s.interact(at:point(s.buildingX,-s.placeSize*0.5)))
                precondition(s.habitatFrame(f).beat.phase==nil,"building click replays the full story")
                s.advance(2,pointer:pointer,top:220)
            }
            precondition(abs(s.habitat.time(f)-before-16)<0.0001,"prop input freezes the ten-minute clock")
            precondition(s.habitatFrame(f).beat.completed==count)
            s.paused=true;let frozen=s.habitat;s.advance(5,pointer:pointer,top:220)
            precondition(s.habitat==frozen)
            s.paused=false;s.shown=false;s.advance(5,pointer:pointer,top:220)
            precondition(s.habitat==frozen)
            s.shown=true;s.opts.scenery.roaming=false;s.advance(5,pointer:pointer,top:220)
            precondition(s.habitat==frozen)
        }
        for completed in 0...3 {
            let s=model(.rabbit,285,80,completed)
            if completed==0 {s.habitat.times[String(Friend.rabbit.rawValue)]=0}
            let q=s.habitatFrame(.rabbit)
            for a in LifeAction.sequence(.rabbit,q.beat.completed) {
                precondition(q.beat.completed>0 || ![.rabbitCare,.rabbitHide].contains(a),"rabbit plays with nonexistent snowmen")
            }
        }
        // Inventory is finite and travels with the same hands through storage.
        let squirrel=model(.squirrel),sq=squirrel.habitatFrame(.squirrel)
        var inventory=squirrel.lifeState(sq)
        for _ in 0..<48 {
            inventory.age=inventory.duration(sq,squirrel.span)
            let pose=inventory.pose(sq,squirrel.span)
            precondition(pose.carry>=0 && pose.storedCones>=0 && pose.carry+pose.storedCones<=3.001)
            inventory=inventory.next(sq,squirrel.span)
        }
        // Both companions retain independent actions and safe positions.
        for (i,f) in Friend.selectable.enumerated() {
            let s=model(f,285,80);s.opts.count=1;s.opts.scenery.partner=Friend.selectable[(i+1)%8];s.pair()
            if let other=s.second {s.habitat.times[String(other.rawValue)]=HabitatSchedule.start(other,0)+HabitatTempo(other).duration+1}
            for _ in 0..<900 {
                s.advance(1/15,pointer:pointer,top:220)
                for (actor,other) in [(f,false),(s.second!,true)] {
                    let frame=s.habitatFrame(actor,other:other)
                    precondition(frame.x>=0 && frame.x<=s.span && frame.h>0,"partner life leaves its Dock")
                }
            }
        }
        let scene=Scene(art:paradeArt)
        let ctx=CGContext(data:nil,width:320,height:180,bitsPerComponent:8,bytesPerRow:1280,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.move(0,180);ctx.scaleBy(x:1,y:-1);scene.c=ctx
        func pixels(_ render:()->Void)->Data {
            ctx.clear(box(0,0,320,180));render();return Data(bytes:ctx.data!,count:320*180*4)
        }
        for f in Friend.selectable {
            let s=model(f),q=s.habitatFrame(f)
            for action in Set(LifeAction.sequence(f,q.beat.completed)) {
                var state=LivingState(action:action,source:LifeAnchor(x:q.home/s.span),event:q.beat.event)
                let active=state.activeDuration(q,s.span)
                func body(_ age:Double)->Data {
                    state.age=active+age;let pose=state.pose(q,s.span)
                    return pixels {ctx.scope {ctx.move(160-pose.x,130);scene.livingBody(q,s,pose)}}
                }
                let still=body(1),changed=body(9)
                var count=0
                for index in stride(from:0,to:still.count,by:4) {
                    if (0..<4).reduce(0,{$0+abs(Int(still[index+$1])-Int(changed[index+$1]))})>24 {count+=1}
                }
                precondition(count>=12,"life rest lacks a readable posture change at 36 pt: \(action), \(count)")
            }
        }
        let ginger=model(.ginger),gq=ginger.habitatFrame(.ginger),layout=LifeLayout(q:gq,span:ginger.span)
        for i in 0...24 {
            var pose=LifePose(action:.gingerMint,x:gq.home);pose.toyShift=Double(i)/24*0.7
            var q=gq;q.life=pose
            let below=pixels {ctx.scope {
                ctx.clip(to:box(0,134,320,46));ctx.move(160-layout.toy,130);scene.livingExtras(q,ginger)
            }}
            precondition(below==Data(repeating:0,count:below.count),"lollipop stand penetrates the ground")
        }
        scene.c=nil
        print("PASS: finite pinecone inventory, independent paired lives, readable 36-point posture changes for every fragment and grounded candy stand")
        print("PASS: eight distinct life routines, lasting destinations, saved poses, 600-second replay, prop input clock, wide/narrow movement, mid-air/box/cab story handoffs and pause/hide")
    }
}
