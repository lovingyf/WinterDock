import Foundation
import CoreGraphics

extension Checks {
    static func sceneUI() {
        func model(_ f:Friend,_ width:Double=650,_ side:Int=0)->Story {
            var p=Preferences();p.pinned=f;p.size=36;p.scenery.position=side
            let s=Story(p);s.allowAuto=false;s.span=width
            let event=f == .rabbit ? 3:0
            s.habitat.times[String(f.rawValue)]=HabitatSchedule.start(f,event)+HabitatTempo(f,event).duration+1
            return s
        }
        let deer=HabitatTempo(.deer),oldDeer=HabitatTempo(.deer,revision:5)
        for (a,b) in [(2.0,7.0),(14.0,19.0)] {
            let ratio=(deer.seconds(at:b)-deer.seconds(at:a))/(oldDeer.seconds(at:b)-oldDeer.seconds(at:a))
            precondition(ratio>1.6 && ratio<1.7,"deer walking should be moderately slower")
        }
        precondition(abs(deer.seconds(at:14)-deer.seconds(at:7)-3.3)<0.0001,"grazing was unnecessarily slowed")
        for width in [285.0,650,1200] {for side in [0,2] {
            let s=model(.penguin,width,side),q=s.habitatFrame(.penguin),route=q.skateRoute
            precondition(route.distance>=min(q.h*6,(q.lane.right-q.h*0.8-route.start)*0.85),"skate still stays in a tiny patch")
            precondition(route.x(8)<q.lane.right-q.h*0.7 && route.x(8)>route.start,"skate leaves its ice")
            precondition(abs(route.x(20)-route.start)<0.001,"skate fails to return to fishing position")
            var last=route.x(3)
            let tempo=HabitatTempo(.penguin),begin=tempo.seconds(at:3),end=tempo.seconds(at:8)
            for i in 1...432 {
                let at=begin+(end-begin)*Double(i)/432,x=route.x(tempo.pose(at:at))
                precondition(abs(x-last)/(end-begin)*432<q.h*2,"longer skating became a sprint")
                last=x
            }
        }}
        for shift in [-0.22,0.0,0.22] {
            let h=36.0,bucket=h*(1.37+shift),x=h*0.52
            var last=PenguinCatchPose(x:x,bucket:bucket,h:h,u:0)
            for i in 1...1080 {
                let u=Double(i)/120,v=PenguinCatchPose(x:x,bucket:bucket,h:h,u:u)
                precondition(hypot(v.hook.x-last.hook.x,v.hook.y-last.hook.y)<h*0.04,"hook jumps during handoff")
                if u<6.4 {
                    precondition(abs(v.hook.x-v.fish.x-h*0.075)<0.001 && abs(v.hook.y-v.fish.y+h*0.025)<0.001,"fish leaves its hook before the bucket")
                }
                last=v
            }
            let drop=PenguinCatchPose(x:x,bucket:bucket,h:h,u:6.39)
            precondition(abs(drop.fish.x+h*0.075-bucket)<0.001 && drop.fish.y > -h*0.265,"fish disappears above bucket rim")
        }
        print("PASS: deer pace; longer bounded skating; continuous hook-to-bucket transfer")
        let changes:[(Friend,LifeAction)]=[(.deer,.deerGraze),(.squirrel,.squirrelClimb),(.rabbit,.rabbitBall),(.rabbit,.rabbitSnack),(.ginger,.gingerMint),(.kitten,.catPlay)]
        for width in [285.0,650] {for side in [0,2] {for (f,action) in changes {
            let s=model(f,width,side),q=s.habitatFrame(f),l=LifeLayout(q:q,span:width)
            s.startLife(action,q)
            var state=s.lifeState(s.habitatFrame(f)),last=state.pose(q,width)
            let active=state.activeDuration(q,width),count=q.beat.completed
            for frame in 1...Int((active+1)*60) {
                state.age=Double(frame)/60;let v=state.pose(q,width)
                precondition(v.x.isFinite && v.y.isFinite && v.x>=0 && v.x<=width,"modified action outside Dock")
                precondition(abs(v.x-last.x)<q.h*0.20 && abs(v.y-last.y)<q.h*0.20,"modified action teleports: \(action) at \(state.age)")
                if action == .rabbitBall {
                    let ball=l.toy+q.direction*q.h*v.toyShift
                    precondition(ball-q.h*0.19>=0 && ball+q.h*0.19<=width,"snowball leaves Dock")
                    if v.stage==3 {precondition(abs(abs(ball-v.x)-q.h*0.55)<0.001,"paws lose the snowball")}
                }
                if action == .gingerMint {precondition(v.toyShift==0,"lollipop still rolls away")}
                last=v
            }
            precondition(s.habitatFrame(f).beat.completed==count,"new activity changes completed snowmen")
            if action == .squirrelClimb {
                precondition(abs(last.x-s.buildingX)<0.001 && abs(last.y-SquirrelHomeGeometry.platformHeight(s.placeSize))<0.001,"squirrel misses its own roof")
                var exit=LivingState(action:.squirrelPick,source:last.anchor(width,q.h))
                var previous=exit.pose(q,width)
                for i in 1...90 {
                    exit.age=Double(i)/60;let v=exit.pose(q,width)
                    precondition(abs(v.x-previous.x)<q.h*0.2 && abs(v.y-previous.y)<q.h*0.2,"squirrel drops vertically from roof")
                    previous=v
                }
                precondition(previous.y<0.01 && abs(previous.x-l.rootExit)<0.01,"squirrel does not land beside house")
                s.habitat.lives[String(f.rawValue)]=state
                let before=s.habitatFrame(f);s.beginHabitatStory(f)
                precondition(abs(s.habitatFrame(f).x-before.x)<0.01,"click teleports squirrel from roof")
                let entry=s.habitat.entries[String(f.rawValue)]!
                var end=entry;end.age=end.duration
                precondition(abs(end.pose(q,width).x-l.rootExit)<0.01,"story entry does not leave roof safely")
            }
            if action == .rabbitSnack || action == .gingerMint {
                let tm=state.timings(q,width);state.age=tm.rise+tm.walk+tm.task+tm.transfer+1
                precondition(state.pose(q,width).carry>0.99,"prop is not held while playing")
                state.age=active+1;precondition(state.pose(q,width).carry==0,"prop was not returned")
            }
        }}}
        for (f,object,action) in [(Friend.rabbit,HabitatObject.food,LifeAction.rabbitSnack),(.rabbit,.toy,.rabbitBall),(.ginger,.toy,.gingerMint),(.squirrel,.perch,.squirrelClimb)] {
            let s=model(f),q=s.habitatFrame(f),hit=s.lifeObjects(q).first {$0.0==object}!
            let at=point(hit.1,hit.2*q.h)
            precondition(s.habitatTarget(at:at)?.object==object,"new prop hit area is blocked: \(f) \(object)")
            precondition(s.interact(at:at) && s.lifeState(s.habitatFrame(f)).action==action,"click does not start prop action")
        }
        for (f,action) in [(Friend.ginger,LifeAction.gingerMint),(.rabbit,.rabbitSnack)] {
            let s=model(f);s.startLife(action,s.habitatFrame(f))
            var lastLocal = -1.0
            for frame in 1...1200 {
                s.advance(1.0/60,pointer:point(-1000,-1000),top:180)
                let v=s.habitatFrame(f).life!
                if frame>600 && v.stage==4 {precondition(v.local>lastLocal,"held prop animation freezes");lastLocal=v.local}
            }
        }
        for completed in 0...3 {
            let rabbitSequence=LifeAction.sequence(.rabbit,completed)
            precondition(Array(rabbitSequence.prefix(3)) == [.rabbitExplore,.rabbitBall,.rabbitSnack],"rabbit should explore, then play with the snowball and eat")
        }
        print("PASS: six changed activities; roof ascent/descent and click; carrot, snowball and candy interactions")
        for front in [false,true] {for near in [false,true] {
            var prior:CatLegPose?
            for i in 0...640 {
                let travel=Double(i)*0.1,v=CatLegPose(travel:travel,front:front,near:near,weight:1,bob:0,reach:0)
                precondition(v.toe.y<=100.001 && v.toe.y>=94,"cat lifts paws too high or below floor")
                precondition(hypot(v.hip.x-v.knee.x,v.hip.y-v.knee.y)<=20.01,"cat upper leg stretches")
                if let p=prior,p.planted && v.planted && abs(v.toe.x-p.toe.x)<1 {
                    precondition(abs(v.toe.x-p.toe.x+0.1)<0.0001,"cat planted paw slides")
                }
                prior=v
            }
        }}
        for f in [Friend.deer,.penguin] {for event in [0,1,2] {
            for resting in [false,true] {
                let old=HabitatTempo(f,event,revision:4)
                let at=HabitatSchedule.start(f,event,revision:4)+(resting ? old.duration+137:old.seconds(at:5))
                let json="{\"version\":4,\"times\":{\"\(f.rawValue)\":\(at)}}"
                let ledger=try! JSONDecoder().decode(HabitatLedger.self,from:Data(json.utf8))
                let before=HabitatBeat(f,at,revision:4),after=HabitatBeat(f,ledger.time(f))
                precondition(after.event==before.event && after.completed==before.completed,"timing migration loses progress")
                if resting {precondition(abs(after.idleElapsed!-137)<0.001,"migration resets cooldown")}
                else {precondition(abs(after.phase!-5)<0.001,"migration jumps story phase")}
            }
        }}
        print("PASS: cat planted feet and leg lengths; v4 deer/penguin progress migration")
    }
}
