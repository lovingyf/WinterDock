import Foundation

// Story beats use wall-clock seconds. Each authored pose interval has its own
// duration, so shortening a pause never turns walking or jumping into fast-forward.
struct HabitatTempo {
    let marks:[(pose:Double,seconds:Double)]
    init(_ f:Friend,_ event:Int=0,revision:Int=6) {
        let segments:[(Double,Double)]
        if revision<3 {
        switch f {
        case .santa:segments=[(3,1),(6,2),(10.8,1.8),(12,0.55),(16,1.3),(19,0.65),(23,1.5),(25,0.75),(28,0.9),(37,3),(45,2),(53,3.5),(56,1.3)]
        case .express:segments=[(2,0.7),(5,1.3),(13,3),(17,1.6),(19,0.6),(21,0.7),(22,0.4),(25,1.2),(30,2.4),(32,0.9)]
        case .rabbit:segments=[(1,0.4),(9,4),(11,0.45),(15,1.3),(16,0.4),(18,0.65),(23,2.4),(24,0.4)]
        case .deer:segments=[(2,0.8),(7,2.8),(14,3.3),(19,2.8),(22,1.1)]
        case .squirrel:segments=[(1,0.35),(4,2.2),(11,2.4),(14,2.2),(16,0.7)]
        case .ginger:segments=[(1,0.3),(17,6.72),(18,0.4)]
        case .penguin:
            segments=event.isMultiple(of:2) ? [(3,0.7),(8,2.8),(10,0.65),(15,2.8),(20,1)]:[(1,0.35),(4,1.4),(6.2,0.9),(9,0.8),(20,0.6)]
        case .kitten:
            segments=event.isMultiple(of:2) ? [(1.2,0.5),(3.4,1.2),(4,0.3),(9,2.2),(12,1.8),(14.2,1),(16,0.7),(17.3,0.8),(24,0.2)]:[(3.5,1.1),(4.2,0.4),(9,2.3),(10.6,0.8),(24,0.2)]
        case .robin:segments=[(8,3)]
        }
        } else if revision>=6 && f == .deer {
            segments=[(2,1.1),(7,6),(14,3.3),(19,6),(22,1.5)]
        } else if revision>=5 && f == .deer {
            segments=[(2,1.1),(7,3.6),(14,3.3),(19,3.6),(22,1.5)]
        } else if revision>=5 && f == .penguin {
            segments=event.isMultiple(of:2) ? [(3,1),(8,7.2),(10,1.1),(15,7.2),(20,1.3)]:[(1,0.55),(3,1.5),(5,1.6),(6.4,1.15),(7,0.4),(9,1.2),(20,0.7)]
        } else if revision>=4 && f == .santa {
            // Slow travel while keeping reading, gift pickup and the offscreen
            // beat short. Idle fragments retain their own authored timings.
            segments=[(3,1.3),(6,2),(10.8,1.8),(12,0.65),(16,3.4),(19,0.65),(23,2.9),(25,1),(28,1.7),(37,6.3),(45,1.6),(53,6.8),(55,1.4),(56,0.9)]
        } else if revision>=4 && f == .express {
            segments=[(2,0.9),(5,2.4),(13,6.6),(14,0.9),(17,2),(19,0.8),(21,1.1),(22,0.5),(25,2.3),(30,6),(31.5,1.2),(32,0.9)]
        } else {
        switch f {
        case .santa:segments=[(3,1.3),(6,2),(10.8,1.8),(12,0.65),(16,1.8),(19,0.65),(23,1.9),(25,0.9),(28,1.3),(37,3.3),(45,1.6),(53,3.7),(55,1),(56,0.9)]
        case .express:segments=[(2,0.9),(5,1.5),(13,3.6),(14,0.7),(17,1.5),(19,0.8),(21,1.1),(22,0.5),(25,1.8),(30,3.2),(31.5,1),(32,0.9)]
        case .rabbit:segments=[(1,0.65),(9,4.4),(11,0.6),(15,1.7),(16,0.65),(18,0.8),(23,3),(24,0.85)]
        case .deer:segments=[(2,1.1),(7,2.8),(14,3.3),(19,2.8),(22,1.5)]
        case .squirrel:segments=[(1,0.6),(4,2.7),(11,3.1),(14,2.7),(16,0.9)]
        case .ginger:segments=[(1,0.65),(17,8.6),(18,0.85)]
        case .penguin:
            segments=event.isMultiple(of:2) ? [(3,1),(8,3.2),(10,0.9),(15,3.2),(20,1.3)]:[(1,0.55),(4,1.8),(6.2,1.2),(9,1.1),(20,0.7)]
        case .kitten:
            segments=event.isMultiple(of:2) ? [(1.2,0.9),(3.4,2),(4,0.5),(9,2.5),(9.8,0.5),(10.9,0.7),(12,0.75),(14.2,1.4),(14.85,0.65),(16,0.6),(16.5,0.55),(17.3,0.9),(24,0.25)]:[(2.8,1.4),(3.5,0.7),(4.2,0.7),(9,2.8),(10.6,1.2),(24,0.25)]
        case .robin:segments=[(8,3)]
        }
        }
        var points:[(Double,Double)]=[(0,0)],elapsed=0.0
        for (pose,seconds) in segments {elapsed+=seconds;points.append((pose,elapsed))}
        marks=points
    }
    var duration:Double {marks.last!.seconds}
    func pose(at seconds:Double)->Double {
        for i in 1..<marks.count where seconds<marks[i].seconds {
            let a=marks[i-1],b=marks[i]
            return a.pose+(b.pose-a.pose)*limit((seconds-a.seconds)/(b.seconds-a.seconds))
        }
        return marks.last!.pose
    }
    func seconds(at pose:Double)->Double {
        for i in 1..<marks.count where pose<marks[i].pose {
            let a=marks[i-1],b=marks[i]
            return a.seconds+(b.seconds-a.seconds)*limit((pose-a.pose)/(b.pose-a.pose))
        }
        return duration
    }
}
struct HabitatSchedule {
    static let rest=600.0
    static func firstDelay(_ f:Friend)->Double {
        switch f {
        case .santa:return 0
        case .kitten:return 1
        case .express,.squirrel,.penguin:return 0.8
        default:return 0.5
        }
    }
    static func start(_ f:Friend,_ event:Int,revision:Int=6)->Double {
        let even=HabitatTempo(f,0,revision:revision).duration+rest,odd=HabitatTempo(f,1,revision:revision).duration+rest
        return firstDelay(f)+Double(event/2)*(even+odd)+(event.isMultiple(of:2) ? 0:even)
    }
    static func importPrevious(_ f:Friend,_ time:Double,revision:Int=2)->Double {
        let prior=HabitatBeat(f,time,revision:revision),tempo=HabitatTempo(f,prior.event)
        if time<firstDelay(f) {return time}
        let elapsed=prior.phase.map {tempo.seconds(at:$0)} ?? (tempo.duration+(prior.idleElapsed ?? 0))
        return start(f,prior.event)+elapsed
    }
    static func importLegacy(_ f:Friend,_ time:Double)->Double {
        guard time.isFinite,time>0 else {return 0}
        let start:Double,interval:Double,duration:Double,count:Int
        switch f {
        case .santa:start=0;interval=100000000;duration=56;count=1
        case .express:start=7;interval=170;duration=32;count=7
        case .rabbit:start=4;interval=150;duration=24;count=3
        case .deer:start=2;interval=190;duration=22;count=Int.max
        case .squirrel:start=5;interval=175;duration=16;count=Int.max
        case .ginger:start=3;interval=180;duration=18;count=Int.max
        case .penguin:start=6;interval=210;duration=20;count=Int.max
        case .kitten:start=12;interval=185;duration=24;count=Int.max
        case .robin:start=60;interval=240;duration=8;count=Int.max
        }
        if time<start {return firstDelay(f)*time/start}
        let event=min(count-1,Int((time-start)/interval))
        let local=time-start-Double(event)*interval,tempo=HabitatTempo(f,event)
        let elapsed=local<duration ? tempo.seconds(at:local):tempo.duration+min(60,local-duration)
        return self.start(f,event)+elapsed
    }
}
struct HabitatBeat {
    let time:Double,event:Int,phase:Double?,completed:Int,storyElapsed:Double
    let idleElapsed:Double?
    init(_ f:Friend,_ requested:Double,revision:Int=6) {
        time=requested.isFinite ? max(0,requested):0
        let first=HabitatSchedule.firstDelay(f),elapsed=max(0,time-first)
        let even=HabitatTempo(f,0,revision:revision).duration+HabitatSchedule.rest
        let odd=HabitatTempo(f,1,revision:revision).duration+HabitatSchedule.rest
        let pair=Int(elapsed/(even+odd)),local=elapsed-Double(pair)*(even+odd)
        event=pair*2+(local>=even ? 1:0)
        storyElapsed=local>=even ? local-even:local
        let tempo=HabitatTempo(f,event,revision:revision),pose=tempo.pose(at:storyElapsed)
        phase=time>=first && storyElapsed<tempo.duration ? pose:nil
        idleElapsed=time>=first && storyElapsed>=tempo.duration ? storyElapsed-tempo.duration:nil
        let commit=f == .express ? 21.0:f == .rabbit ? 16:tempo.marks.last!.pose
        completed=time<first ? 0:min(f == .express ? 7:f == .rabbit ? 3:Int.max,event+(pose>=commit ? 1:0))
    }
}
// Each rest contains short, purposeful outings. The deterministic variation keeps
// redraws and frame rates from changing the route, and leaves the replay edge clear.
struct HabitatIdle {
    let gesture:Double?,wander:Double?,cycle:Int
    init(_ f:Friend,_ elapsed:Double?,allowWander:Bool=true) {
        guard let elapsed else {gesture=nil;wander=nil;cycle=0;return}
        var begin=0.0,index=0,outing:Double?
        while index<24 {
            let wait=20+Double((f.rawValue*7+index*11)%21)
            let start=begin+wait,end=start+HabitatTrip.strollDuration
            if elapsed<end {
                if allowWander && f != .robin && elapsed>=start && end+1<HabitatSchedule.rest {outing=elapsed-start}
                break
            }
            begin=end;index+=1
        }
        cycle=index;wander=outing
        let period=18+Double(f.rawValue%4)*2,local=elapsed.truncatingRemainder(dividingBy:period)
        gesture=outing==nil && elapsed-local+9.2<=HabitatSchedule.rest && local>=2 && local<9.2 ? (local-2)*3.2/7.2:nil
    }
}

struct HabitatMotion {
    let x:Double,facing:Double,distance:Double,weight:Double,seated:Double,lift:Double
    let hop:Hop?,looking:Double,inBox:Bool
    var turn:ActorTurn?=nil
}

// Positions are fractions of the live Dock width so a resize remains continuous.
// Sitting, travel, looking, turning and settling each have their own time budget.
struct HabitatTrip {
    static let strollDuration=13.4
    let from:Double,to:Double,home:Double,startFacing:Double,restFacing:Double
    let rise:Double,outbound:Double,pause:Double,inbound:Double
    let startRest:Double,startLift:Double,boxed:Bool,returns:Bool
    var turnAt:Double {rise+outbound+pause}
    var backAt:Double {turnAt+(returns ? 0.6:0)}
    var settleAt:Double {backAt+inbound+0.6}
    var duration:Double {settleAt+1}
    init(from:Double,to:Double,home:Double,h:Double,span:Double,startFacing:Double,restFacing:Double,
         startRest:Double=1,startLift:Double=0,boxed:Bool=false,returns:Bool=true,stroll:Bool=false) {
        self.from=from/span;self.to=to/span;self.home=home/span
        self.startFacing=startFacing;self.restFacing=restFacing
        self.startRest=startRest;self.startLift=startLift;self.boxed=boxed;self.returns=returns
        rise=stroll ? 1:(startRest>0.5 ? 0.85:0.25)
        outbound=stroll ? 3.7:max(0.65,min(5,abs(to-from)/max(1,h*(returns ? 0.9:1.35))))
        pause=returns ? (stroll ? 2.8:1.8):0
        inbound=returns ? (stroll ? 3.7:max(0.65,min(5,abs(home-to)/max(1,h*0.9)))):0
    }
    func pose(_ time:Double,_ f:Friend,_ h:Double,_ span:Double)->HabitatMotion {
        let from=from*span,to=to*span,home=home*span
        let outgoing=to>=from ? 1.0:-1.0,returning=home>=to ? 1.0:-1.0
        let hopping=[Friend.squirrel,.rabbit,.ginger].contains(f)
        let back=returns && time>=backAt
        let begin=back ? backAt:rise,end=back ? backAt+inbound:rise+outbound
        let origin=back ? to:from,destination=back ? home:to
        let progress=limit((time-begin)/max(0.001,end-begin))
        let jump=Hop(max(2,min(4,Int(ceil(abs(destination-origin)/max(1,h*0.9))))),progress)
        let travel=hopping ? jump.progress:ease(progress)
        var x=origin+(destination-origin)*travel,face=outgoing
        var rotation:ActorTurn?=nil
        func turn(_ a:Double,_ b:Double,_ amount:Double) {
            let pose=ActorTurn(from:a,to:b,amount:amount)
            face=pose.facing;rotation=pose.active ? pose:nil
        }
        if time<rise {x=from;turn(startFacing,outgoing,time/rise)}
        else if returns && time>=turnAt && time<backAt {x=to;turn(outgoing,returning,(time-turnAt)/0.6)}
        else if back {face=returning}
        if time>=settleAt-0.6 {
            x=returns ? home:to
            turn(returns ? returning:outgoing,restFacing,(time-settleAt+0.6)/0.6)
        }
        let moving=time>=begin && time<end
        let seated=startRest*(1-ease(time/rise))+ease((time-settleAt)/1)
        let lift=(moving && hopping ? h*0.23*jump.arc:0)+startLift*h*(1-ease(time/0.25))
        return HabitatMotion(x:x,facing:face,distance:abs(x-origin),
                             weight:moving ? motionWeight(time,begin,end):0,seated:seated,lift:lift,
                             hop:moving && hopping ? jump:nil,
                             looking:returns ? ease((time-rise-outbound)/0.4)*(1-ease((time-turnAt+0.4)/0.4)):0,
                             inBox:boxed && (time<rise || time>=settleAt-0.6),turn:rotation)
    }
}
