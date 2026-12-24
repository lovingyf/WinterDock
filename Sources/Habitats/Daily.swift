import AppKit
import CoreGraphics

// Stored separately from preferences: switching a cast does not erase its work.
struct HabitatLedger: Codable, Equatable {
    var times: [String: Double] = [:]
    var version=6
    var lives: [String:LivingState] = [:]
    var entries: [String:LivingEntry] = [:]
    init() {}
    enum CodingKeys:String,CodingKey {case times,version,lives,entries}
    init(from decoder:Decoder) throws {
        let data=try decoder.container(keyedBy:CodingKeys.self)
        times=try data.decodeIfPresent([String:Double].self,forKey:.times) ?? [:]
        lives=try data.decodeIfPresent([String:LivingState].self,forKey:.lives) ?? [:]
        entries=try data.decodeIfPresent([String:LivingEntry].self,forKey:.entries) ?? [:]
        let prior=try data.decodeIfPresent(Int.self,forKey:.version) ?? 1
        if prior<6 {
            for f in Friend.allCases {
                if let old=times[String(f.rawValue)] {
                    times[String(f.rawValue)]=prior<2 ? HabitatSchedule.importLegacy(f,old):HabitatSchedule.importPrevious(f,old,revision:prior)
                }
            }
        }
    }
    func time(_ f: Friend) -> Double { max(0, times[String(f.rawValue)] ?? 0) }
    mutating func rewindScene(_ f:Friend) {
        let key=String(f.rawValue)
        // A delivered present or completed snowman belongs to the scene even
        // if we left while its maker was still walking home.
        let event=HabitatBeat(f,time(f)).completed
        let start=HabitatSchedule.start(f,event)
        // Subtracting the initial delay can round into the previous idle period.
        times[key]=event==0 ? start:start.nextUp
        entries[key]=nil
        lives[key]=nil
    }
    mutating func advance(_ f: Friend, _ dt: Double) {
        times[String(f.rawValue)] = time(f) + max(0, dt)
    }
}
enum HabitatObject: String { case actor, building, creation, mailbox, sack, companion, rest, food, vehicle, rod, bucket, perch, toy, path }
struct HabitatTarget: Equatable { let friend: Friend; let object: HabitatObject }
struct HabitatResponse {
    let target: HabitatTarget
    var age = 0.0
    var ambient=false
    var trip:HabitatTrip?
    var replay=false,busy=false
    var duration: Double { trip?.duration ?? (busy ? 1.1:target.object == .building ? 6:3.2) }
    var strength: Double { ease(age / (ambient ? 0.65:0.3)) * (1 - ease((age - duration + 0.6) / 0.6)) }
}
struct HabitatFrame {
    let f: Friend, lane: Lane, h: Double, home: Double, far: Double, direction: Double, beat: HabitatBeat
    var x: Double
    var motion:HabitatMotion? = nil
    var life:LifePose? = nil
    var origin:Double? = nil
    var fishingX=0.0
    var perchX=0.0,perchHeight=0.0
    var skateRoute:PenguinSkateRoute {PenguinSkateRoute(start:fishingX,lane:lane,h:h)}
    var phase: Double? {life == nil ? beat.phase:nil}
}

extension Story {
    func flushHabitat() {
        guard habitatDirty else {return}
        habitatDirty=false; habitatSave=0
        habitatChanged?(habitat)
    }
    // A click within the current scene keeps the actor's starting pose.
    func beginHabitatStory(_ f:Friend) {
        guard live,f != .robin else {return}
        let beat=HabitatBeat(f,habitat.time(f))
        guard beat.phase==nil else {return}
        let event=habitat.time(f)<HabitatSchedule.firstDelay(f) ? 0:beat.event+1
        let q=habitatFrame(f,other:f==second)
        if beat.idleElapsed != nil {prepareLivingEntry(q,event)}
        else {habitat.entries[String(f.rawValue)]=nil}
        habitat.times[String(f.rawValue)]=HabitatSchedule.start(f,event)
    }
    func enterHabitats() {
        guard live else {return}
        for f in [hero,second].compactMap({$0}) {beginHabitatStory(f)}
    }
    func resetHabitatRest(_ f:Friend) {
        let beat=HabitatBeat(f,habitat.time(f))
        guard beat.phase==nil else {return}
        habitat.times[String(f.rawValue)]=HabitatSchedule.start(f,beat.event)+HabitatTempo(f,beat.event).duration
    }
    func advanceHabitat(_ dt:Double, realTime:Double) {
        guard show == .home, shown, !paused else {return}
        responseCooldown=max(0,responseCooldown-realTime);tapAge+=realTime
        if var r=response {r.age+=realTime;response=r.age>=r.duration ? nil:r}
        if live {
            for f in [hero,second].compactMap({$0}) where f != .robin {
                let key=String(f.rawValue),before=habitatFrame(f,other:f==second)
                var remaining=realTime
                if var entry=habitat.entries[key],entry.event==before.beat.event,entry.age<entry.duration,before.beat.phase != nil {
                    let used=min(remaining,entry.duration-entry.age)
                    entry.age+=used;remaining-=used;habitat.entries[key]=entry
                }
                let life=before.beat.phase==nil ? lifeState(before):nil
                habitat.advance(f,remaining)
                let after=HabitatBeat(f,habitat.time(f))
                if before.beat.idleElapsed != nil,after.phase != nil {
                    prepareLivingEntry(before,after.event)
                } else if let elapsed=after.idleElapsed {
                    if var state=life {
                        state.age+=remaining
                        if state.initial {
                            let wait=LifeAction.initialWait(f)
                            if elapsed>=wait {
                                let source=state.pose(before,span).anchor(span,before.h)
                                state=LivingState(action:LifeAction.sequence(f,after.completed).first!,source:source,event:after.event).prepared(before,span)
                                state.age=max(0,elapsed-wait)
                            }
                        }
                        for _ in 0..<40 where !state.initial && state.age>=state.duration(before,span) {
                            let excess=state.age-state.duration(before,span)
                            state.age=state.duration(before,span)
                            state=state.next(before,span);state.age=excess
                        }
                        state.stamp=elapsed;habitat.lives[key]=state
                    } else {
                        // The story's actual final position becomes the first rest.
                        let props=habitat.entries[key]?.source
                        habitat.entries[key]=nil
                        var end=habitatFrame(f,other:f==second)
                        if f == .ginger {end.x=before.origin ?? end.home}
                        var settled=LivingState.at(end,span,elapsed)
                        if let props {
                            settled.source.toyShift=props.toyShift
                            settled.source.storedCones=min(props.storedCones,3-settled.source.carry)
                        }
                        habitat.lives[key]=settled
                    }
                }
            }
        }
        habitatSave+=realTime
        if habitatSave>=10 {flushHabitat()}
    }
    func responseFor(_ f:Friend)->HabitatResponse? {
        if response?.target.friend == f {return response}
        guard show == .home,shown,opts.scenery.roaming else {return nil}
        let beat=HabitatBeat(f,habitat.time(f))
        let idle=HabitatIdle(f,terrain == .local ? companionClock.truncatingRemainder(dividingBy:HabitatSchedule.rest):beat.idleElapsed,
                             allowWander:terrain != .local)
        guard let age=idle.gesture else {return nil}
        return HabitatResponse(target:HabitatTarget(friend:f,object:.actor),age:age,ambient:true)
    }
    func habitatFrame(_ f:Friend, other:Bool=false)->HabitatFrame {
        let area=lane(other,shared:f == .santa && duet == .sleigh)
        let h=min(visitorSize,max(12,area.width/(f == .express ? 7.2:f == .rabbit ? 6.2:f == .santa ? 6.6:f == .kitten ? 6.4:f == .ginger ? 5.4:4.2)))
        let right=hasScenery && buildingX>span/2
        let d=other ? -1.0:(right ? -1.0:1.0)
        let home=area.fit(d>0 ? area.left+h*1.4:area.right-h*1.4,h*0.75)
        var far=area.fit(d>0 ? area.right-h*1.1:area.left+h*1.1,h*0.8)
        if f == .deer {far=home+d*min(h*3,abs(far-home)*0.7)}
        if f == .rabbit {far=home+d*min(h*4.5,abs(far-home)*0.9)}
        let beat=HabitatBeat(f,habitat.time(f))
        func besideSnowmen()->Double {
            // Stay outside the group both during a visit and an idle outing.
            // Tight lanes have more room beyond the far end of the group.
            let near=far-d*Double(max(0,min(3,beat.completed)-1))*h*0.92-d*h*0.9
            let offset=(near-home)*d
            return area.fit(offset>=h*1.6 ? home+d*min(h*3.6,offset):far+d*h*0.9,h*0.7)
        }
        let entry=habitat.entries[String(f.rawValue)].flatMap {$0.event==beat.event ? $0:nil}
        let origin=entry.map {$0.origin*span} ?? home
        let p=live ? beat.phase:nil
        var x=home
        if let u=p {
            switch f {
            case .santa:
                let seat=home+d*h*1.15
                let door=(hasScenery ? buildingX:home-d*h*1.2)-d*h*0.62
                if u<12 {x=origin}
                else if u<16 {x=origin+(door-origin)*ease((u-12)/4)}
                else if u<19 {x=door}
                else if u<24 {x=door+(seat-door)*ease((u-19)/5)}
                else if u<28 {x=seat}
                else if u<37 {x=seat+d*(span+h*4)*ease((u-28)/9)}
                else if u<45 {x=seat+d*(span+h*4)}
                else if u<53 {x=seat+d*(span+h*4)*(1-ease((u-45)/8))}
                else {x=seat+(home-seat)*ease((u-53)/3)}
            case .deer:
                x=u<14 ? origin+(far-origin)*ease((u-2)/5):far+(home-far)*ease((u-14)/5)
            case .express:
                let trainHome=home+d*h*1.9, stop=far-d*h*1.15
                if u<5 {x=origin+(trainHome-origin)*ease((u-2)/3)}
                else if u<13 {x=trainHome+(stop-trainHome)*ease((u-5)/8)}
                else if u<17 {x=stop+(far-d*h*0.35-stop)*ease((u-13)/4)}
                else if u<22 {x=far-d*h*0.35}
                else if u<25 {x=far-d*h*0.35+(stop-far+d*h*0.35)*ease((u-22)/3)}
                else if u<30 {x=stop+(trainHome-stop)*ease((u-25)/5)}
                else {x=trainHome+(home-trainHome)*ease((u-30)/2)}
            case .rabbit:
                if beat.event<3 {
                    let goal=far-d*Double(beat.event)*h*0.92
                    x=u<18 ? origin+(goal-d*h*0.62-origin)*ease((u-1)/8):goal-d*h*0.62+(home-goal+d*h*0.62)*Hop(3,(u-18)/5).progress
                } else {
                    let end=besideSnowmen()
                    x=u<18 ? origin+(end-origin)*Hop(3,(u-1)/8).progress:end+(home-end)*Hop(3,(u-18)/5).progress
                }
            case .squirrel:
                let end=home+d*min(h*3,abs(far-home)*0.65)
                let hop=Hop(3,(u-1)/3)
                let back=Hop(3,(u-11)/3)
                x=u<11 ? origin+(end-origin)*hop.progress:end+(home-end)*back.progress
            case .ginger:
                let end=home+d*min(h*4.0,abs(far-home)*0.8)
                let route=CandyRoute(min(origin,end),max(origin,end),h,end>origin,steps:3)
                let duration=route.roundTrip
                x=route.step(limit((u-1)/16)*duration).x
            case .kitten:
                let boxX=home+d*h*2.05
                if let _=entry {
                    let goal=beat.event%2==0 ? boxX:home
                    let approach=beat.event%2==0 ? boxX-d*h*0.65:home
                    x=origin+(approach-origin)*ease((u-4)/5)
                    if u>=12 {x=approach+(goal-approach)*ease((u-12)/2.2)}
                } else if beat.event%2==0 {
                    let end=boxX-d*h*0.99
                    x=home+(end-home)*ease((u-4)/5)
                    if u>=9 {x=end+d*h*0.24*Hop(1,(u-9.8)/1.1).progress}
                    if u>=12 {x=end+d*h*0.24+(boxX-end-d*h*0.24)*ease((u-12)/2)}
                } else {x=boxX+(home-boxX)*ease((u-4)/5)}
            default: break
            }
        }
        if f == .penguin {
            x=other ? area.left+h*0.6:h*0.52
            if let u=p,beat.event%2==0 {x=PenguinSkateRoute(start:x,lane:area,h:h).x(u)}
        }
        if f == .kitten,p==nil,beat.completed%2==1 {x=home+d*h*2.05}
        if f == .ginger,p==nil,entry != nil {x=origin}
        if f == .robin {x=area.fit(home,h*0.5)}
        if terrain == .local {x=home}
        var frame=HabitatFrame(f:f,lane:area,h:h,home:home,far:far,direction:d,beat:beat,x:x)
        frame.fishingX=other ? area.left+h*0.6:h*0.52
        frame.perchX=hasScenery && building == .hollow ? buildingX:home
        frame.perchHeight=hasScenery && building == .hollow ? SquirrelHomeGeometry.platformHeight(placeSize):0
        frame.origin=entry.map {$0.origin*span}
        if live,p==nil,f != .robin {
            frame.life=lifeState(frame).pose(frame,span)
            frame.x=frame.life!.x
        } else if live,let entry,entry.age<entry.duration {
            let pose=entry.pose(frame,span)
            frame.life=pose;frame.x=pose.x
        }
        return frame
    }
    func habitatTarget(at point:CGPoint)->HabitatTarget? {
        guard activities.episode == nil, opening == nil, show == .home, shown,!paused,opts.scenery.roaming else {return nil}
        if let scene = residence {return residentTarget(scene, at: point)}
        for (f,other) in [(hero,false),(second,true)] {
            guard let f else {continue}
            if duet == .sleigh && f == .deer {continue}
            let q=habitatFrame(f,other:other),h=q.h
            let boxedPhase=q.phase.map {q.beat.event%2==1 ? $0<3.5:$0>=14.2} ?? (q.beat.completed%2==1 && q.motion==nil)
            let catInBox=f == .kitten && (q.life.map {$0.box>0.5} ?? q.motion?.inBox ?? boxedPhase)
            let actorRect=catInBox ? box(q.x-h*0.42,-h*0.88,h*0.84,h*0.52):box(q.x-h*0.65,-h*1.12,h*1.3,h*1.16)
            let behindSnowman=f == .rabbit && (q.life?.hidden ?? 0)>0.2 && abs(point.x-LifeLayout(q:q,span:span).snowman)<h*0.44
            if !behindSnowman && actorRect.offsetBy(dx:0,dy:-(q.life?.y ?? 0)).contains(point) {
                return HabitatTarget(friend:f,object:.actor)
            }
            if terrain != .local,let object=lifeObject(at:point,q) {return HabitatTarget(friend:f,object:object)}
            if terrain != .local,f == .express,q.beat.completed>0,box(q.far-h*0.85,-h*1.8,h*1.7,h*1.8).contains(point) {
                return HabitatTarget(friend:f,object:.creation)
            }
            if terrain != .local,f == .kitten,box(q.home+q.direction*h*2.05-h*0.55,-h*0.73,h*1.1,h*0.77).contains(point) {
                return HabitatTarget(friend:f,object:.creation)
            }
            if terrain != .local,f == .rabbit,q.beat.completed>0,box(min(q.far,q.far-q.direction*h*1.84)-h*0.5,-h*1.1,h*2.84,h*1.1).contains(point) {
                return HabitatTarget(friend:f,object:.creation)
            }
        }
        if hasScenery,box(buildingX-placeSize*0.55,-placeSize*1.2,placeSize*1.1,placeSize*1.23).contains(point) {
            return HabitatTarget(friend:duet == .sleigh ? .santa:hero,object:.building)
        }
        return nil
    }
    @discardableResult func interact(at point:CGPoint)->Bool {
        guard let target=habitatTarget(at:point),responseCooldown<=0 else {return false}
        responseCooldown=0.4;tapPoint=point;tapAge=0
        if residence != nil {residentTime=0;chime("Pop");return true}
        if response != nil {return true}
        let f=target.friend,q=habitatFrame(f,other:f==second)
        var r=HabitatResponse(target:target)
        if !live {response=r;return true}
        if q.beat.phase != nil {
            r.busy=true
        } else if target.object == .actor {
            beginHabitatStory(f);r.busy=true
        } else {
            startLife(lifeAction(target.object,q),q)
            r.busy=true
        }
        response=r;pendingResponse=nil;chime("Pop")
        return true
    }

}
extension CandyRoute {
    var roundTrip:Double {
        let r=[0.59,0.54,0.77,1.02]
        return 2*(Double(steps/4)*r.reduce(0,+)+r.prefix(steps%4).reduce(0,+)+1.46)
    }
}

enum DailySprite:Int,CaseIterable {
    case deerSleep,deerRest,penguinSeat,gingerSeat,bearStand,bearWalk,bearSeat,bearGift
    case catSleep,catWalk,catStretch,catCrouch,santaCatch,santaSeat,santaWalk,emptyBox
    static func load(_ dir:URL)->[CGImage] {
        let source=loadTexture(dir.appendingPathComponent("Daily.png"))
        // Runtime atlas extraction, retaining the generated alpha and painted edges.
        return allCases.map { item in
            let col=item.rawValue%4,row=item.rawValue/4
            let x=source.width*col/4,y=source.height*row/4
            let w=source.width*(col+1)/4-x,h=source.height*(row+1)/4-y
            let cell=source.cropping(to:box(Double(x),Double(y),Double(w),Double(h)))!
            let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,
                              space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(cell,in:box(0,0,Double(w),Double(h)))
            let pixels=ctx.data!.assumingMemoryBound(to:UInt8.self)
            var left=w,top=h,right=0,bottom=0
            for j in 0..<h {for i in 0..<w where pixels[(j*w+i)*4+3]>50 {
                left=min(left,i);right=max(right,i);top=min(top,j);bottom=max(bottom,j)
            }}
            guard right>left,bottom>top else {return cell}
            return cell.cropping(to:box(Double(max(0,left-2)),Double(max(0,top-2)),Double(min(w-1,right+2)-max(0,left-2)+1),Double(min(h-1,bottom+2)-max(0,top-2)+1)))!
        }
    }
}

extension Scene {
    func daily(_ key:DailySprite,_ x:Double,_ y:Double,_ height:Double,_ direction:Double=1,_ angle:Double=0) {
        let img=dailyArt[key.rawValue]
        let width=height*Double(img.width)/Double(img.height)
        c.scope {
            c.move(x,y);c.rotate(by:angle);c.scaleBy(x:direction,y:1)
            c.paint(img,box(-width/2,-height,width,height))
        }
    }
    func cushion(_ x:Double,_ h:Double,_ tint:Int=0xb83e37) {
        c.setFillColor(color(0x693f2c,0.20));c.fillEllipse(in:box(x-h*0.62,-h*0.06,h*1.24,h*0.13))
        c.setFillColor(color(tint));c.fillEllipse(in:box(x-h*0.6,-h*0.12,h*1.2,h*0.19))
        c.setStrokeColor(color(0xf4d298));c.setLineWidth(0.7)
        c.strokeEllipse(in:box(x-h*0.53,-h*0.095,h*1.06,h*0.13))
    }
    func seat(_ x:Double,_ h:Double) {
        c.setFillColor(color(0x70482e))
        c.fill(box(x-h*0.42,-h*0.26,h*0.84,h*0.08))
        for d in [-1.0,1.0] {c.fill(box(x+d*h*0.31-h*0.035,-h*0.2,h*0.07,h*0.21))}
    }
    func dailyVisitor(_ f:Friend,_ s:Story,other:Bool=false,bodyAlpha:Double=1) {
        let q=s.habitatFrame(f,other:other)
        let priorTime=t,priorAngle=a
        t=s.live && q.phase != nil ? q.beat.storyElapsed:s.companionClock+Double(f.rawValue)*1.7
        a=t*tau/12
        defer {t=priorTime;a=priorAngle}
        if s.terrain == .local {
            shelf(q.home,q.h*2.8,q.h,s.opts.trim)
            let reaction=s.activities.reaction
            let attention=max(s.responseFor(f)?.strength ?? 0,reaction?.friend==f ? reaction?.strength ?? 0:0)
            if [.santa,.express,.ginger].contains(f) {seat(q.home,q.h*0.9)}
            if [.deer,.kitten].contains(f) {cushion(q.home,q.h*0.8)}
            switch f {
            case .santa:resting(.santaSeat,q.x,1,q.h*0.85,1,s.opts.scenery.roaming ? t:0,attention:attention)
            case .deer:
                fadeIn(1-attention) {resting(.deerSleep,q.x,1,q.h*0.78,1,s.opts.scenery.roaming ? t:0)}
                fadeIn(attention) {resting(.deerRest,q.x,1,q.h*0.78,1,s.opts.scenery.roaming ? t:0,attention:attention)}
            case .express:resting(.bearSeat,q.x,1,q.h*0.72,1,s.opts.scenery.roaming ? t:0,attention:attention)
            case .penguin:resting(.penguinSeat,q.x,1,q.h*0.83,1,s.opts.scenery.roaming ? t:0,attention:attention)
            case .squirrel:quietSquirrel(q.x,q.h,1,s.opts.scenery.roaming ? t:0,attention)
            case .rabbit:quietRabbit(q.x,q.h,1,s.opts.scenery.roaming ? t:0,attention)
            case .ginger:resting(.gingerSeat,q.x,1,q.h*0.76,1,s.opts.scenery.roaming ? t:0,attention:attention)
            case .kitten:
                fadeIn(1-attention) {resting(.catSleep,q.x,1,q.h*0.45,1,s.opts.scenery.roaming ? t:0)}
                fadeIn(attention) {resting(.catCrouch,q.x,1,q.h*0.45,1,s.opts.scenery.roaming ? t:0,attention:attention)}
            case .robin:bird(q.x,0,q.h*0.65,1,false,mail:false)
            }
            return
        }
        if let pose=q.life {livingVisitor(q,s,pose,bodyAlpha:bodyAlpha);return}
        livingExtras(q,s)
        fadeIn(bodyAlpha) {dailyAction(q,s)}
    }
    private func dailyAction(_ q:HabitatFrame,_ s:Story) {
        switch q.f {
        case .santa:dailySanta(q,s)
        case .deer:dailyDeer(q,s)
        case .express:dailyBear(q,s)
        case .penguin:dailyPenguin(q,s)
        case .squirrel:dailySquirrel(q,s)
        case .rabbit:dailyRabbit(q,s)
        case .ginger:dailyGinger(q,s)
        case .kitten:dailyCat(q,s)
        case .robin:bird(q.x,0,q.h*0.65,1,false,mail:false)
        }
    }
    func habitatFeedback(_ s:Story) {
        if let p=s.tapPoint,s.tapAge<0.45 {
            let k=s.tapAge/0.45,r=4+8*k
            c.setStrokeColor(color(0xffd386,(1-k)*0.7));c.setLineWidth(1)
            c.strokeEllipse(in:box(p.x-r,p.y-r,2*r,2*r))
        }
        guard let r=s.response,r.target.object == .building,s.hasScenery else {return}
        let h=s.placeSize,x=s.buildingX
        if s.hero == .kitten {glow(x,-h*0.4,h*0.55,0.45*r.strength)}
        else {sprite(.bell,x+h*0.35,-h*0.46,h*0.22,sin(r.age*8)*0.3*exp(-r.age),1)}
    }

}

extension Scene {
    func dailyDeer(_ q:HabitatFrame,_ s:Story) {
        let h=q.h,d=q.direction,u=s.live ? q.phase:nil
        deerNest(q.home,h)
        // A real tuft at the destination, with snow displaced only by the hoof.
        let grassX=q.far+d*h*0.38
        for i in 0..<7 {
            let k=Double(i),path=CGMutablePath()
            path.move(to:point(grassX+(k-3)*h*0.035,0))
            path.addQuadCurve(to:point(grassX+(k-3)*h*0.055,-h*(0.14+0.05*sin(k))),control:point(grassX+(k-3)*h*0.07,-h*0.08))
            c.line(path,i%2==0 ? 0x70844a:0x9a9e61,max(0.8,h*0.025))
        }
        if dailyOuting(q,s) {return}
        if let u {
            if u<2 || u>19 {
                let up=u<2 ? (q.origin == nil ? ease(u/2):1):1-ease((u-19)/3)
                if up<0.10 {resting(.deerRest,q.x,1,h*0.78,d,t)}
                else {
                    let turn=u>19 ? ActorTurn(from:-d,to:d,amount:(u-19)/1.5):nil
                    turningActor(.deer,q.x,1,h,turn,rest:1-up) {c.scope {
                        c.move(q.x,0);c.scaleBy(x:turn?.facing ?? d,y:1)
                        walkingDeer(size:h,walk:Walk(x:0),affection:0,crouch:1-up)
                    }}
                }
            } else {
                let step=DeerStoryStep(q,u),outward=u<14,turn=ActorTurn(from:step.outward,to:-d,amount:(u-12.5)/1.5)
                let dir=turn.active ? turn.facing:outward ? step.outward:-d
                let progress=outward ? ease((u-2)/5):ease((u-14)/5)
                let moving=u<7 || u>14
                shade(q.x,h*0.38)
                if u>8.2 && u<12.4 {
                    sprite(.grazing,q.x+d*h*0.06,1,h*0.72,0.01*sin(u*5),d)
                    return
                }
                turningActor(.deer,q.x,1,h,turn.active ? turn:nil) {c.scope {
                    c.move(q.x,0);c.scaleBy(x:dir,y:1)
                    let nod=u>7 && u<14 ? ease((u-7)/1.2)*(1-ease((u-12.5)/1.5)):0
                    let chew=nod*(0.88+0.12*sin(u*4))
                    walkingDeer(size:h,walk:Walk(x:0,speed:moving ? 4*progress*(1-progress):0,distance:step.distance),affection:0,nod:chew)
                    if u>7 && u<9 {
                        let paw=sin((u-7)*Double.pi)
                        c.line(polygon([(h*0.23,-h*0.13),(h*(0.34+0.08*paw),0)]),0xad703f,h*0.06)
                    }
                }}
            }
        } else {
            let attention=s.responseFor(.deer)?.strength ?? 0,clock=s.opts.scenery.roaming ? t:0
            fadeIn(1-attention) {resting(.deerSleep,q.x,-h*0.02,h*0.78,d,clock)}
            fadeIn(attention) {resting(.deerRest,q.x,-h*0.02,h*0.78,d,clock,attention:attention)}
        }
    }
    func dailySquirrel(_ q:HabitatFrame,_ s:Story) {
        let h=q.h,d=q.direction
        squirrelLeaves(q.home,h)
        if dailyOuting(q,s) {return}
        if buildingHop(q,s,false) {return}
        if let u=s.live ? q.phase:nil {
            if u<4 || u>11 && u<14 {
                let back=u>11,hop=Hop(3,(u-(back ? 11:1))/3)
                let end=q.home+d*min(h*3,abs(q.far-q.home)*0.65)
                let outward=end>=(q.origin ?? q.home) ? 1.0:-1.0
                boundAcross(hop,q.x,1-h*0.25*hop.arc,h,back ? -d:outward,false)
            } else {
                let turn=u<11 ? ActorTurn(from:d,to:-d,amount:(u-9.5)/1.5):ActorTurn(from:-d,to:d,amount:(u-14)/1.5)
                let facing=turn.facing
                turningActor(.squirrel,q.x,1,h,turn.active ? turn:nil) {quietSquirrel(q.x,h,facing,t)}
                if turn.active {fadeIn(turn.middleWeight) {sprite(.cone,q.x+turn.propOffset*h*0.22,1-h*0.31,h*0.25)}}
            }
        } else {
            quietSquirrel(q.x,h,d,s.opts.scenery.roaming ? t:0,s.responseFor(.squirrel)?.strength ?? 0)
        }
    }
    func snowFriend(_ x:Double,_ h:Double,_ amount:Double=1) {
        figure(h<30 ? .little:.big,x,1,h*0.98)
    }
    func dailyRabbit(_ q:HabitatFrame,_ s:Story) {
        let h=q.h,d=q.direction,done=min(3,q.beat.completed)
        for i in 0..<done {snowFriend(q.far-d*Double(i)*h*0.92,h*[1.12,0.88,0.67][i])}
        if dailyOuting(q,s) {return}
        if let u=s.live ? q.phase:nil, q.beat.event<3 {
            let goal=q.far-d*Double(q.beat.event)*h*0.92
            let size=h*[1.12,0.88,0.67][q.beat.event]
            let r=size*0.29
            let progress=ease((u-1)/8)
            if u<16 {
                let start=(q.origin ?? q.home)+d*h*0.62
                let ballX=start+(goal-start)*progress
                roll(ballX,r,abs(ballX-q.home))
                let lift=ease((u-11)/4)
                let headX=goal-d*size*0.44*(1-lift)
                let y = -size*(0.20+0.49*lift+0.18*sin(lift*Double.pi))
                c.dot(headX,y,size*0.20,0xf6fcff)
            }
            if u>1 && u<9 {
                pushBall(q.x,h,d,phase(abs(q.x-q.home)/(h*0.55)),progress)
            } else if u>=18 && u<23 {
                let hop=Hop(3,(u-18)/5)
                boundAcross(hop,q.x,1-h*0.23*hop.arc,h,-d,true)
            } else {
                let turn=u<18 ? ActorTurn(from:d,to:-d,amount:(u-16)/2):ActorTurn(from:-d,to:d,amount:(u-23)/1)
                turningActor(.rabbit,q.x,1,h,turn.active ? turn:nil) {rabbitPose(u>10 && u<15 ? .brace:.bunny,q.x,1,h,turn.facing)}
            }
        } else {
            let r=s.responseFor(.rabbit)
            if buildingHop(q,s,true) {return}
            if let u=s.live ? q.phase:nil,q.beat.event>=3 {
                let back=u>=18,hop=Hop(3,(u-(back ? 18:1))/(back ? 5:8))
                if u<9 || u>=18 {
                    let origin=q.origin ?? q.home
                    let outward=u<9 && abs(q.x-origin)>0.001 ? (q.x>origin ? 1.0:-1.0):d
                    boundAcross(hop,q.x,1-h*0.20*hop.arc,h,back ? -d:outward,true)
                }
                else {
                    let turn=ActorTurn(from:d,to:-d,amount:(u-9)/1.5)
                    turningActor(.rabbit,q.x,1,h,turn.active ? turn:nil) {quietRabbit(q.x,h,turn.facing,t,0.6*sin(.pi*limit((u-9)/9)))}
                }
            } else {
                quietRabbit(q.x,h,d,s.opts.scenery.roaming ? t:0,r?.strength ?? 0)
            }
        }
    }
    func dailyGinger(_ q:HabitatFrame,_ s:Story) {
        let h=q.h,d=q.direction
        seat(q.home,h*0.7)
        if dailyOuting(q,s) {return}
        if let u=s.live ? q.phase:nil {
            let end=q.home+d*min(h*4,abs(q.far-q.home)*0.8)
            let begin=q.origin ?? q.home
            let route=CandyRoute(min(begin,end),max(begin,end),h,end>begin,steps:3)
            for i in 0...route.steps {
                c.scope {c.move(route.tile(i),1);c.scaleBy(x:1,y:0.35);sprite(.mint,0,0,h*0.25)}
            }
            cookie(route.step(limit((u-1)/16)*route.roundTrip),h)
        } else {
            let r=s.responseFor(.ginger)
            if let r,r.target.object == .building,r.age>0.7 && r.age<5.4 {
                let destination=q.lane.fit(s.buildingX+(s.buildingX>s.span/2 ? -1:1)*s.placeSize*0.55,h*0.45)
                let out=r.age<3.1,face=(destination<q.home ? -1.0:1.0)*(out ? 1:-1)
                let n=3
                let hop=Hop(n,(r.age-(out ? 0.7:3.6))/(out ? 1.5:1.7))
                let bend=0.12*sin(.pi*limit(hop.beat/0.16))*(hop.beat<0.16 ? 1.0:0.0)
                cookie(Walk(x:q.x,facing:face,lift:h*0.23*hop.arc,joints:CookiePose(arms:-0.77+1.1*hop.arc,legs:0.9-0.6*hop.arc,bend:bend)),h)
            } else {
                resting(.gingerSeat,q.x,1,h*0.76,d,s.opts.scenery.roaming ? t:0,attention:r?.strength ?? 0)
            }
        }
    }
    func dailyPenguin(_ q:HabitatFrame,_ s:Story) {
        let h=q.h,x=q.x,u=s.live ? q.phase:nil
        let bucketX=q.fishingX+h*(0.85+s.lifeToyShift(q)),full=q.beat.completed>=2
        if q.motion != nil {
            let rod=CGMutablePath();rod.move(to:point(q.fishingX+h*0.45,0));rod.addLine(to:point(q.fishingX+h*0.30,-h*0.9))
            c.line(rod,0x906445,max(1,h*0.035));penguinBucket(bucketX,h,full)
            dailyOuting(q,s);return
        }
        if let u,q.beat.event%2==0 {
            let stand=CGMutablePath();stand.move(to:point(q.fishingX+h*0.5,0));stand.addLine(to:point(q.fishingX+h*0.5,-h*0.65))
            c.line(stand,0x906445,h*0.035);penguinBucket(bucketX,h,full)
            let back=u>=9,begin=back ? 10.0:3.0,end=begin+5
            let distance=q.skateRoute.distance*ease((u-begin)/5)
            let sliding=ease((u-begin-0.35)/0.45)*(1-ease((u-end+0.6)/0.5))
            penguinTravel(x,1,h,back ? -1:1,distance,motionWeight(u,begin,end),sliding,t)
            return
        }
        let r=s.responseFor(.penguin),catching=PenguinCatchPose(x:x,bucket:bucketX,h:h,u:u ?? 0)
        let rotation=ActorTurn(from:-1,to:1,amount:catching.turn),facing=rotation.facing
        shade(x,h*0.32)
        turningActor(.penguin,x,1,h,rotation.active ? rotation:nil,rest:1) {
            resting(.penguinSeat,x,1,h*0.83,facing,s.opts.scenery.roaming ? t:0,attention:r?.strength ?? 0)
        }
        penguinBucket(bucketX,h,full || catching.deposited)
        let rod=CGMutablePath();rod.move(to:catching.hand)
        rod.addQuadCurve(to:catching.tip,control:point((catching.hand.x+catching.tip.x)/2,-h*(0.9+0.2*sin(.pi*catching.turn))))
        c.line(rod,0x71472b,max(1.1,h*0.035));c.line(rod,0xc79c62,max(0.5,h*0.012))
        c.line(polygon([(catching.tip.x,catching.tip.y),(catching.hook.x,catching.hook.y)]),0x9ba6ac,0.65)
        c.line(polygon([(catching.hook.x,catching.hook.y),(catching.hook.x-h*0.04,catching.hook.y+h*0.03)]),0x657984,0.7)
        if catching.fishVisible {caughtFish(catching.fish,h,0.10*sin((u ?? 0)*6))}
        penguinBucket(bucketX,h,false,front:true)
    }
    func dailyCat(_ q:HabitatFrame,_ s:Story) {
        let h=q.h,d=q.direction,bx=q.home+d*h*2.05
        let u=s.live ? q.phase:nil,r=s.responseFor(.kitten),clock=s.opts.scenery.roaming ? t:0
        let restFacing=q.beat.completed>0 ? -d:d
        cushion(q.home,h*0.8)
        daily(.emptyBox,bx,1,h*0.72,d)
        let ribbon=CGMutablePath()
        ribbon.move(to:point(bx-d*h*0.22,-h*0.45))
        let press=u.map {ease(($0-10.5)/0.22)*(1-ease(($0-11.2)/0.7))} ?? 0
        ribbon.addCurve(to:point(bx-d*h*(0.73-0.12*press),-h*0.025),
                        control1:point(bx-d*h*0.45,-h*0.38),control2:point(bx-d*h*0.24,-h*0.04))
        c.line(ribbon,0xc64538,max(1,h*0.04))
        func boxFront() {
            let img=dailyArt[DailySprite.emptyBox.rawValue],width=h*0.72*Double(img.width)/Double(img.height)
            c.scope {c.clip(to:box(bx-width/2,-h*0.32,width,h*0.36));daily(.emptyBox,bx,1,h*0.72,d)}
        }
        func boxInteriorClip() {
            // Everything below the front rim is inside the box. The source
            // illustration has transparent side corners, so clip before painting.
            c.clip(to:box(bx-h,-h*2,h*2,h*1.68))
        }
        func inBox(_ amount:Double,_ asleep:Bool=false) {
            c.scope {
                // The head may lean past the rim; only the box front occludes it.
                boxInteriorClip()
                resting(asleep ? .catSleep:.catCrouch,bx,-h*0.31+h*0.10*amount,h*(asleep ? 0.45:0.48),d,clock,attention:r?.strength ?? 0)
            }
            boxFront()
        }
        if dailyOuting(q,s) {boxFront();return}
        func walk(_ from:Double,_ face:Double,_ weight:Double,_ y:Double=1,_ lower:Double=0) {
            shade(q.x,h*0.31)
            catStride(q.x,y,h*0.66,face,abs(q.x-from),weight,lower:lower,time:clock)
        }
        func sleep(_ amount:Double) {
            let k=ease(amount)
            fadeIn(1-k) {catStride(q.x,1,h*0.66,-d,0,0,lower:amount,time:clock)}
            fadeIn(k) {resting(.catSleep,q.x,1,h*0.43,-d,clock)}
        }
        if let u,let origin=q.origin {
            livingCatStory(q,s,u,origin)
            return
        }
        if let u {
            if q.beat.event%2==1 {
                if u<3.5 {
                    let wake=ease(u/1.1)
                    fadeIn(1-wake) {inBox(1,true)}
                    fadeIn(wake) {inBox(1-ease(u/2.8)+4*ease((u-2.8)/0.7))}
                }
                else if u<9 {
                    let rise=ease((u-3.5)/0.7)
                    c.scope {
                        c.clip(to:box(q.x-h,-h*2,h*2,h*2))
                        if rise<0.999 {boxInteriorClip()}
                        walk(bx,-d,motionWeight(u,4,9),1-h*0.31*(1-ease((u-4.2)/1.0))+h*0.8*(1-rise))
                    }
                    if u<4.8 {boxFront()}
                } else {sleep(limit((u-9)/1.6))}
                return
            }
            if u<1.2 {
                resting(.catSleep,q.x,1,h*0.43,q.beat.event>0 ? -d:d,clock,attention:ease(u/1.2))
            } else if u<3.4 {
                let stretch=sin(.pi*limit((u-1.2)/2.2))
                let wake=ease((u-1.2)/0.4)
                fadeIn(1-wake) {resting(.catSleep,q.x,1,h*0.43,q.beat.event>0 ? -d:d,clock,attention:1)}
                fadeIn(wake) {c.scope {
                    c.move(q.x,1);c.scaleBy(x:1+0.08*stretch,y:1-0.045*stretch);c.move(-q.x,-1)
                    resting(.catStretch,q.x,1,h*0.65,restFacing,clock,attention:stretch)
                }}
            } else if u<9 {
                walk(q.home,d,motionWeight(u,4,9),1,1-ease((u-3.4)/0.6))
            } else if u<12 {
                let hop=Hop(1,(u-9.8)/1.1)
                let prepare=ease((u-9)/0.6)*(1-ease((u-10.0)/0.35))
                let land=ease((u-10.7)/0.2)*(1-ease((u-11.2)/0.6))
                catStride(q.x,1-h*0.21*hop.arc,h*0.66,d,0,0,lower:0.70*(prepare+land),reach:hop.arc,time:clock)
            } else if u<14.2 {
                let enter=ease((u-12)/2),duck=ease((u-13.65)/0.55)
                c.scope {
                    c.clip(to:box(bx-h,-h*2,h*2,h*2))
                    if duck>0 {boxInteriorClip()}
                    walk(bx-d*h*0.75,d,motionWeight(u,12,14),1-h*0.34*enter+h*0.8*duck,0.6*duck)
                }
                boxFront()
            } else if u<16 {
                inBox(4-3*ease((u-14.2)/0.65))
            } else if u<16.5 {
                inBox(1+3*ease((u-16)/0.5))
            } else {
                inBox(4-3*ease((u-16.5)/0.8),true)
            }
        } else if let r {
            if q.beat.completed%2==1 {
                fadeIn(1-r.strength) {inBox(1,true)}
                fadeIn(r.strength) {inBox(1-0.4*r.strength)}
            }
            else if r.target.object == .creation {
                let out=r.age<1.6,from=out ? q.home:q.home+d*h*1.30,face=out ? d:-d
                walk(from,face,motionWeight(r.age,out ? 0:2,out ? 1.2:3.2),1,out ? 0:0.1)
            } else if r.target.object == .building {
                let stretch=sin(.pi*r.age/r.duration)
                fadeIn(1-r.strength) {resting(.catSleep,q.x,1,h*0.43,restFacing,clock)}
                fadeIn(r.strength) {resting(.catStretch,q.x,1,h*0.65,restFacing,clock,attention:stretch)}
            } else {
                fadeIn(1-r.strength) {resting(.catSleep,q.x,1,h*0.43,restFacing,clock)}
                fadeIn(r.strength) {resting(.catCrouch,q.x,1,h*0.43,restFacing,clock,attention:r.strength)}
            }
        } else if q.beat.completed%2==1 {inBox(1,true)}
        else {resting(.catSleep,q.x,1,h*0.43,q.beat.completed>0 ? -d:d,clock)}
    }
    func workTrain(_ x:Double,_ h:Double,_ d:Double,_ distance:Double,_ occupied:Bool,_ cargo:Bool,_ turn:ActorTurn?=nil) {
        if let turn,turn.active {
            turningVehicle(.train,x,1,h,turn,occupied:occupied,cargo:cargo) {workTrain(x,h,turn.facing,distance,occupied,cargo)}
            return
        }
        c.scope {
            c.move(x,1);c.scaleBy(x:d*h/282,y:h/282)
            let img=image(.engine)
            let frame=box(-156,-282,313,282),cab=box(-118,-237,117,117)
            c.setFillColor(color(0x563b2b));c.fill(cab)
            if occupied {
                c.scope {
                    c.clip(to:cab)
                    daily(.bearStand,-61,-76,161,1)
                }
            }
            c.scope {
                c.addRect(frame);c.addRect(cab);c.clip(using:.evenOdd)
                c.paint(img,frame)
            }
            for (cx,cy,radius) in [(79.0,229.0,45.0),(160,242,26),(217,245,23)] {
                c.scope {
                    c.addEllipse(in:box(cx-156-radius,cy-282-radius,2*radius,2*radius));c.clip()
                    c.pivot(cx-156,cy-282,distance*282/(h*radius))
                    c.paint(img,frame)
                }
            }
            let wagon=image(.tender)
            c.scope {
                c.move(-255,0);c.scaleBy(x:0.68,y:0.68)
                c.clip(to:box(-142,-160,284,160))
                c.paint(wagon,box(-142,-285,284,285))
            }
            if cargo {figure(.parcel,-255,-89,88)}
        }
    }
    func giftSlot(_ i:Int,_ x:Double,_ h:Double)->CGPoint {
        let offsets:[(Double,Double)]=[(-0.48,0),(0,0),(0.48,0),(-0.24,-0.41),(0.24,-0.41),(0,-0.82),(0,-1.28)]
        return point(x+offsets[min(6,i)].0*h,offsets[min(6,i)].1*h)
    }
    func dailyBear(_ q:HabitatFrame,_ s:Story) {
        let h=q.h,d=q.direction,u=s.live ? q.phase:nil
        let count=min(7,q.beat.completed)
        for i in 0..<min(6,count) {
            let p=giftSlot(i,q.far,h)
            figure(.parcel,p.x,p.y,h*0.46)
        }
        if count==7 {
            figure(.star,q.far,-h*1.28,h*0.29)
            let pulse=s.responseFor(.express)?.target.object == .creation ? s.responseFor(.express)!.strength:0
            for i in 0..<6 {
                let p=giftSlot(i,q.far,h)
                if lamps {
                    glow(p.x,p.y-h*0.22,h*0.15,0.35+0.55*pulse)
                    c.dot(p.x,p.y-h*0.22,h*0.025,0xffdc82)
                }
            }
        }
        seat(q.home,h*0.72)
        let start=q.home+d*h*1.9,stop=q.far-d*h*1.15
        let outbound=u.map {ease(($0-5)/8)} ?? 0
        let inbound=u.map {ease(($0-25)/5)} ?? 0
        let trainX=start+(stop-start)*(outbound-inbound)
        let drive=u.map {($0>=5 && $0<13) || ($0>=25 && $0<30)} ?? false
        let turn=u.flatMap {v -> ActorTurn? in
            if v>=23 && v<25 {return ActorTurn(from:d,to:-d,amount:(v-23)/2)}
            if v>=30 && v<31 {return ActorTurn(from:-d,to:d,amount:v-30)}
            return nil
        }
        let facing=turn?.facing ?? (u.map {$0>=25 && $0<30} == true ? -d:d)
        workTrain(trainX,h*0.88,facing,abs(stop-start)*(outbound+inbound),drive,u.map {$0>=4 && $0<13 && q.beat.event<6} ?? false,turn)
        if q.beat.completed<=q.beat.event && q.beat.event<7 && (u==nil || u!<2) {
            if q.beat.event==6 {figure(.star,q.home-d*h*0.5,0,h*0.28)}
            else {figure(.parcel,q.home-d*h*0.5,0,h*0.34)}
        }
        if dailyOuting(q,s) {return}
        if let u {
            if drive {return}
            let move=(u>=2 && u<5)||(u>=13 && u<17)||(u>=22 && u<25)||(u>=30)
            let lift=q.beat.event>=3 && u>=17 && u<22 ? h*0.3*(ease((u-17)/1)-ease((u-21)/1)):0
            if q.beat.event>=3 {seat(q.far-d*h*0.35,h*0.9)}
            shade(q.x,h*0.27)
            let from=u<5 ? (q.origin ?? q.home):u<17 ? stop:u<25 ? q.far-d*h*0.35:start
            let weight=u<5 ? motionWeight(u,2,5):u<17 ? motionWeight(u,13,17):u<25 ? motionWeight(u,22,25):motionWeight(u,30,32)
            let carrying=q.beat.event<7 && ((u>=2 && u<4)||(u>=13 && u<21))
            let startFacing=start>=(q.origin ?? q.home) ? 1.0:-1.0
            if u<2 {settleBiped(false,q.x,h*0.72,startFacing,q.origin == nil ? 1-ease(u/1.5):0,t)}
            else {
                let dismount=u>=13 && u<14 ? h*0.18*(1-ease((u-13)/0.65)):0
                let sit=u>31.5 ? ease((u-31.5)/0.5):0
                fadeIn(1-sit) {
                    bipedStride(false,q.x,1-lift-dismount,h*0.72,u<5 ? startFacing:u>=22 ? -d:d,abs(q.x-from),move ? weight:0,lower:0.35*sit,carry:carrying ? 1:0,wave:q.beat.event>=7 && u>=17 && u<22 ? 0.65*sin(.pi*(u-17)/5):0,time:t)
                }
                fadeIn(sit) {resting(.bearSeat,q.x,1,h*0.60,d,t)}
            }
            if q.beat.event<7 && (u>=2 && u<4 || u>=13 && u<21) {
                let place=ease((u-19)/2)
                let goal=giftSlot(q.beat.event,q.far,h)
                let x=q.x+d*h*0.25+(goal.x-q.x-d*h*0.25)*place
                let y = -h*0.30-lift+(goal.y+h*0.30+lift)*place
                figure(q.beat.event==6 ? .star:.parcel,x,y,h*(q.beat.event==6 ? 0.29:0.34+0.12*place))
            }
        } else {
            let r=s.responseFor(.express)
            if let r,r.target.object == .building {
                let destination=q.lane.fit(s.buildingX+(s.buildingX>s.span/2 ? -1:1)*s.placeSize*0.55,h*0.45)
                let out=r.age<3.1,dir=(destination>q.home ? 1.0:-1.0)*(out ? 1:-1)
                if r.age<0.7 || r.age>5.3 {
                    settleBiped(false,q.x,h*0.72,d,r.age<0.7 ? 1-ease(r.age/0.7):ease((r.age-5.3)/0.7),t)
                } else {
                    bipedStride(false,q.x,1,h*0.72,dir,abs(q.x-(out ? q.home:destination)),motionWeight(r.age,out ? 0.7:3.6,out ? 2.2:5.3),time:t)
                }
            } else if let r,r.target.object == .creation {
                settleBiped(false,q.x,h*0.72,d,1-r.strength,t,wave:r.strength*0.35)
            } else if let r,r.ambient {
                resting(.bearSeat,q.x,1,h*0.60,d,t,attention:r.strength)
            } else if let r,r.target.object == .actor {
                settleBiped(false,q.x,h*0.72,d,1-r.strength,t,wave:r.strength*(0.85+0.12*sin(r.age*7)))
            } else {
                resting(.bearSeat,q.x,1,h*0.60,d,s.opts.scenery.roaming ? t:0,attention:r?.strength ?? 0)
            }
        }
    }
    func bareSleigh(_ x:Double,_ y:Double,_ h:Double,_ d:Double) {
        c.scope {
            c.move(x,y);c.scaleBy(x:d*h/292,y:h/292);c.move(-155,-292)
            let panel=polygon([(0,123),(38,122),(77,125),(107,141),(129,159),(144,188),
                               (162,199),(196,205),(220,200),(238,189),(251,158),(261,136),
                               (288,122),(310,122),(310,292),(0,292)])
            c.addPath(panel);c.clip();c.paint(image(.sleigh),box(0,0,310,292))
        }
    }
    func dailySanta(_ q:HabitatFrame,_ s:Story) {
        let h=q.h,d=q.direction,u=s.live ? q.phase:nil
        let seatX=q.home+d*h*1.15,deerX=seatX+d*h*1.29
        let door=s.hasScenery ? s.buildingX:q.home-d*h*1.2
        let r=s.responseFor(.santa)
        if let u,u>=28 && u<53 {
            if u>=37 && u<45 {return}
            let flying=u<37 ? ease((u-29)/3):1-ease((u-46)/4)
            let turn=ActorTurn(from:-d,to:d,amount:(u-51.5)/1.5)
            let facing=u<37 ? d:turn.facing
            turningVehicle(.sleigh,q.x,1-flying*h*0.70,h,turn.active ? turn:nil) {
                c.scope {
                    c.move(q.x,0);c.scaleBy(x:facing,y:1)
                    team(h*1.29,h,1,abs(q.x-seatX),0.7,flying*0.75,flying*0.70,nil)
                }
            }
            return
        }
        shade(deerX,h*0.36)
        c.scope {c.move(deerX,0);c.scaleBy(x:d,y:1);walkingDeer(size:h,walk:Walk(x:0),affection:0)}
        // Bag exists before the letter arrives and remains on the same vehicle.
        sprite(.sack,seatX-d*h*0.36,-h*0.19,h*0.49,0,d)
        let line=CGMutablePath();line.move(to:point(seatX+d*h*0.34,-h*0.43))
        line.addQuadCurve(to:point(deerX+d*h*0.08,-h*0.47),control:point(seatX+d*h*0.9,-h*0.25))
        c.line(line,0x965637,max(0.8,h*0.022))
        if let u {
            if !s.hasScenery && u<19 {figure(.parcel,door-d*h*0.4,1,h*0.3)}
            if s.hasScenery && u>=16 && u<19 {
                bareSleigh(seatX,1,h*0.96,d)
                return
            }
            let mounting=u>=25 && u<28
            let dismount=u>=53
            let mount=mounting ? ease((u-25)/3):(dismount ? 1-ease((u-53)/3):0)
            let y=1-h*(0.20*mount+0.15*sin(mount*Double.pi))
            shade(q.x,h*0.32)
            c.scope {
                if s.hasScenery && u>=12 && u<24 {
                    if d>0 {c.clip(to:box(door,-h*2,s.span+h*3,h*3))}
                    else {c.clip(to:box(-h*3,-h*2,door+h*3,h*3))}
                }
                if u<1.2 || (dismount && u>55) {
                    settleBiped(true,q.x,h,d,u<1.2 ? (q.origin == nil ? 1-ease(u/1.2):0):ease(u-55),t)
                } else if mounting || dismount {
                    let k=ease((mount-0.35)/0.65)
                    fadeIn(1-k) {bipedStride(true,q.x,y,h,d,abs(q.x-seatX),dismount ? motionWeight(u,53,56):0,lower:mount*0.6,time:t)}
                    fadeIn(k) {resting(.santaSeat,q.x,y,h*0.82,d,t)}
                } else if u>=6 && u<10.8 {
                    sprite(.reading,q.x,1,h,0,d)
                } else if u>=3 && u<6 || u>=10.8 && u<12 {
                    daily(.santaCatch,q.x,1,h,d)
                } else if u>=19 && u<25 {
                    bipedStride(true,q.x,1,h,d,abs(q.x-(door-d*h*0.62)),motionWeight(u,19,24),carry:1-ease((u-23)/2),time:t)
                    let put=ease((u-23)/2)
                    let gx=q.x+d*h*0.3+(seatX-d*h*0.36-q.x-d*h*0.3)*put
                    let gy = -h*0.46+h*0.25*put
                    c.scope {
                        c.clip(to:box(-h*3,-h*3,s.span+h*6,h*2.78))
                        figure(.parcel,gx,gy,h*0.3)
                    }
                } else {
                    let back=u>=12 && u<16
                    let from=q.origin ?? (back ? q.home+d*h*0.45:q.home)
                    bipedStride(true,q.x,1,h,back ? -d:d,abs(q.x-from),motionWeight(u,back ? 12:1.2,back ? 16:3),time:t)
                }
            }
            if u>=3 && u<6 {
                let p=ease((u-3)/3)
                let start=d>0 ? s.span+h:h * -1
                let target=q.x+d*h*0.33
                envelope(start+(target-start)*p,-h*(0.62+0.3*sin(p*Double.pi)),h*0.36,(1-p)*0.28*sin(u*5))
            }
            if u>=10.8 && u<11.8 {
                let p=ease((u-10.8))
                c.scope {
                    c.clip(to:box(q.x-h,-h*2,h*2,h*1.64))
                    envelope(q.x+d*h*(0.33-0.14*p),-h*(0.62-0.3*p),h*0.36,0.2*p)
                }
            }
        } else {
            seat(q.home,h)
            if q.motion != nil {
                bareSleigh(seatX,1,h*0.96,d)
                dailyOuting(q,s)
                return
            }
            if let r,r.target.object == .building {
                let destination=q.lane.fit(s.buildingX+(s.buildingX>s.span/2 ? -1:1)*s.placeSize*0.55,h*0.45)
                let out=r.age<3.1,dir=(destination>q.home ? 1.0:-1.0)*(out ? 1:-1)
                if r.age<0.7 || r.age>5.3 {
                    settleBiped(true,q.x,h,d,r.age<0.7 ? 1-ease(r.age/0.7):ease((r.age-5.3)/0.7),t)
                } else {bipedStride(true,q.x,1,h,dir,abs(q.x-(out ? q.home:destination)),motionWeight(r.age,out ? 0.7:3.6,out ? 2.2:5.3),time:t)}
            } else if let r,r.ambient {
                resting(.santaSeat,q.x,1,h*0.81,d,t,attention:r.strength)
            } else if let r {
                settleBiped(true,q.x,h,d,1-r.strength,t,wave:r.strength*(0.8+0.16*sin(r.age*7)))
            } else {
                resting(.santaSeat,q.home,1,h*0.81,d,s.opts.scenery.roaming ? t:0)
            }
        }
        bareSleigh(seatX,1,h*0.96,d)
    }
}
