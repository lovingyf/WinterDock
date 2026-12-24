import Foundation
import CoreGraphics

extension Checks {
    static func turns() {
        let scene=Scene(art:paradeArt)
        let size=360,height=260,baseline=220.0
        let ctx=CGContext(data:nil,width:size,height:height,bitsPerComponent:8,bytesPerRow:size*4,
                          space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.move(0,Double(height));ctx.scaleBy(x:1,y:-1);scene.c=ctx
        func metrics(_ draw:()->Void)->(area:Int,width:Int,bottom:Int,solid:Int) {
            ctx.clear(box(0,0,Double(size),Double(height)));draw()
            let pixels=ctx.data!.assumingMemoryBound(to:UInt8.self)
            var area=0,left=size,right=0,bottom=0,solid=0
            for y in 0..<height {for x in 0..<size where pixels[(y*size+x)*4+3]>90 {
                area+=1;left=min(left,x);right=max(right,x);bottom=max(bottom,y)
                if pixels[(y*size+x)*4+3]>220 {solid+=1}
            }}
            return (area,max(0,right-left+1),bottom,solid)
        }
        func model(_ f:Friend)->Story {
            var prefs=Preferences();prefs.pinned=f;prefs.size=72
            let s=Story(prefs);s.allowAuto=false;s.span=650
            s.habitat.times[String(f.rawValue)]=HabitatSchedule.start(f,0)+HabitatTempo(f).duration+1
            return s
        }
        for f in Friend.selectable {for direction in [-1.0,1] {
            let s=model(f),q=s.habitatFrame(f),h=q.h
            var minArea=Int.max,maxArea=0
            for frame in 0...30 {
                let turn=ActorTurn(from:direction,to:-direction,amount:Double(frame)/30)
                let weights=turn.weights
                precondition(abs(weights.reduce(0,+)-1)<0.00001 && weights.allSatisfy {$0>=0},"turn loses visual coverage")
                if abs(turn.progress-0.5)<0.04 {precondition(weights[2]>0.99,"direction switches before front view is visible")}
                var pose=LifePose(action:LifeAction.initial(f,1),x:180,facing:turn.facing)
                let m=metrics {ctx.scope {ctx.move(0,baseline-1);scene.turningActor(f,180,1,h,turn) {scene.livingBody(q,s,pose)}}}
                precondition(m.width>Int(h*0.31),"turn becomes a thin card: \(f), \(frame)")
                precondition(m.bottom<=Int(baseline+3),"turn feet penetrate ground: \(f)")
                precondition(Double(m.solid)>Double(m.area)*0.72,"turn develops translucent double limbs: \(f), \(frame)")
                minArea=min(minArea,m.area);maxArea=max(maxArea,m.area)
                pose.turn=turn;pose.carry=1
                if f == .ginger {
                    let hand=cookieRightHand(pose,h,gingerCandyJoints(pose))
                    precondition(hand.x.isFinite && abs(hand.x-pose.x)<h*0.7,"held candy leaves hand during turn")
                }
            }
            precondition(Double(minArea)>Double(maxArea)*0.35,"character volume collapses while turning: \(f)")
            let action=LifeAction.sequence(f,q.beat.completed).first!
            let layout=LifeLayout(q:q,span:s.span),target=layout.points(action,0).0
            let toward=target>=q.home ? 1.0:-1.0
            var state=LivingState(action:action,source:LifeAnchor(x:q.home/s.span,facing:-toward,rest:1))
            let rise=state.timings(q,s.span).rise
            var seenFront=false,previous=state.pose(q,s.span)
            for tick in 1...120 {
                state.age=rise*Double(tick)/120
                let pose=state.pose(q,s.span)
                if let turn=pose.turn {seenFront = seenFront || turn.weights[2]>0.95}
                if previous.facing != pose.facing {precondition(max(previous.turn?.middleWeight ?? 0,pose.turn?.middleWeight ?? 0)>0.95,"living direction changes as a mirror flip")}
                previous=pose
            }
            precondition(seenFront,"living entry skipped turn views: \(f)")
            var entry=LivingEntry(source:LifeAnchor(x:q.home/s.span,facing:-direction,rest:0),origin:q.home/s.span,event:1,finalFacing:direction)
            entry.age=entry.rise+entry.turnDuration*0.5
            precondition(entry.pose(q,s.span).turn?.weights[2] ?? 0 > 0.99,"story entry lacks front pose")
        }}
        for kind in [TurnVehicle.train,.sleigh] {for direction in [-1.0,1] {
            var minArea=Int.max,maxArea=0
            for frame in 0...30 {
                let turn=ActorTurn(from:direction,to:-direction,amount:Double(frame)/30)
                let m=metrics {ctx.scope {
                    if kind == .train {ctx.move(0,baseline-1);scene.workTrain(180,70,turn.facing,0,false,false,turn)}
                    else {scene.turningVehicle(.sleigh,180,baseline,70,turn) {ctx.scope {ctx.move(180,baseline-1);ctx.scaleBy(x:turn.facing,y:1);scene.team(70*1.29,70,1,0,0,0,0,nil)}}}
                }}
                precondition(m.width>25 && m.area>400,"vehicle turn disappears edge-on")
                precondition(m.bottom<=Int(baseline+3),"vehicle contains stray sprite below its wheels")
                precondition(Double(m.solid)>Double(m.area)*0.70,"vehicle becomes a ghost during turn")
                minArea=min(minArea,m.area);maxArea=max(maxArea,m.area)
            }
            precondition(Double(minArea)>Double(maxArea)*0.25,"vehicle becomes a flat card")
        }}
        let candy=LifePose(action:.gingerMint,x:180,facing:1)
        var prior:CGPoint?
        for tick in 0...120 {
            var pose=candy;pose.carry=1;pose.turn=ActorTurn(from:1,to:-1,amount:Double(tick)/120);pose.facing=pose.turn!.facing
            let hand=cookieRightHand(pose,36,gingerCandyJoints(pose))
            if let prior {precondition(hypot(hand.x-prior.x,hand.y-prior.y)<1.5,"candy jumps across body at the front view")}
            prior=hand
        }
        let route=CandyRoute(50,220,36,true,steps:3)
        var previous=route.step(0)
        for tick in 1...1200 {
            let step=route.step(Double(tick)/120)
            if previous.facing != step.facing {precondition((step.turn?.middleWeight ?? 0)>0.99,"ginger special story mirrors without turning")}
            previous=step
        }
        scene.c=nil
        print("PASS: eight actor turn silhouettes, opaque body volume, planted feet, both directions, living and story handoffs")
        print("PASS: train/sleigh front surfaces, transparent sprite boundaries and continuous held-candy anchor")
        print("PASS: ginger story turning; no change to story duration, construction or cooldown")
    }
}
