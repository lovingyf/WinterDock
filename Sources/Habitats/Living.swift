import Foundation
import CoreGraphics

// A life fragment has an approach, a task and a lasting destination. The saved
// origin is normalized to the Dock; neither redraws nor resizing choose a route.
enum LifeAction:String,Codable,CaseIterable {
    case santaStroll,bearStroll,penguinStroll,squirrelExplore,rabbitExplore,gingerExplore,catPatrol
    case santaBench,santaBag,santaDeer,santaMail,santaDoor
    case deerNest,deerStretch,deerDoor,deerGraze,deerWander
    case bearBench,bearCab,bearGifts,bearView,bearDoor
    case penguinFish,penguinHook,penguinBucket,penguinDoor
    case squirrelPick,squirrelStore,squirrelClimb,squirrelRest
    case rabbitCare,rabbitHide,rabbitBall,rabbitDoor,rabbitSnack
    case gingerTiles,gingerMint,gingerWindow,gingerBench
    case catCushion,catBox,catPlay,catWarm
    var name:String {
        switch self {
        case .santaStroll:return "巡视整片小院"
        case .bearStroll:return "沿站台散步"
        case .penguinStroll:return "去远处看看冰面"
        case .squirrelExplore:return "去远处探索"
        case .rabbitExplore:return "沿雪地蹦跳"
        case .gingerExplore:return "逛逛糖果街"
        case .catPatrol:return "巡视整片地盘"
        case .santaBench:return "长椅歇脚"
        case .santaBag:return "整理礼袋"
        case .santaDeer:return "照顾小鹿"
        case .santaMail:return "查看信箱"
        case .santaDoor:return "工坊门前"
        case .deerNest:return "换个姿势睡"
        case .deerStretch:return "舒展踩草"
        case .deerDoor:return "门前避风"
        case .deerGraze:return "草边尝几口"
        case .deerWander:return "去对面散步"
        case .bearBench:return "长椅晃腿"
        case .bearCab:return "驾驶位小坐"
        case .bearGifts:return "整理礼物树"
        case .bearView:return "欣赏礼物树"
        case .bearDoor:return "回应站铃"
        case .penguinFish:return "沿边垂钓"
        case .penguinHook:return "检查空钩"
        case .penguinBucket:return "看看鱼桶"
        case .penguinDoor:return "冰屋前歇脚"
        case .squirrelPick:return "挑选剥松果"
        case .squirrelStore:return "松果收进树洞"
        case .squirrelClimb:return "跳上树桩玩耍"
        case .squirrelRest:return "树洞前舒展"
        case .rabbitCare:return "照顾雪人"
        case .rabbitHide:return "雪人后躲猫猫"
        case .rabbitBall:return "推小雪球"
        case .rabbitSnack:return "抱着萝卜啃"
        case .rabbitDoor:return "门口整理前爪"
        case .gingerTiles:return "跳几格糖果"
        case .gingerMint:return "拿棒棒糖玩"
        case .gingerWindow:return "窗前看炉火"
        case .gingerBench:return "长椅歇脚"
        case .catCushion:return "踩垫侧躺"
        case .catBox:return "探看礼盒"
        case .catPlay:return "伏低扑毛线"
        case .catWarm:return "炉前取暖"
        }
    }
    static func sequence(_ f:Friend,_ completed:Int)->[LifeAction] {
        switch f {
        case .santa:return [.santaStroll,.santaBag,.santaDeer,.santaBench,.santaMail,.santaStroll,.santaDoor,.santaBench]
        case .deer:return [.deerWander,.deerNest,.deerGraze,.deerDoor,.deerWander,.deerStretch,.deerNest]
        case .express:return completed>0 ? [.bearStroll,.bearCab,.bearGifts,.bearView,.bearBench,.bearStroll,.bearDoor]:[.bearStroll,.bearCab,.bearView,.bearBench,.bearDoor]
        case .penguin:return [.penguinStroll,.penguinHook,.penguinBucket,.penguinFish,.penguinDoor,.penguinStroll,.penguinFish]
        case .squirrel:return [.squirrelExplore,.squirrelPick,.squirrelStore,.squirrelClimb,.squirrelExplore,.squirrelRest]
        case .rabbit:return completed>0 ? [.rabbitExplore,.rabbitBall,.rabbitSnack,.rabbitCare,.rabbitHide,.rabbitExplore,.rabbitBall,.rabbitSnack,.rabbitDoor]:[.rabbitExplore,.rabbitBall,.rabbitSnack,.rabbitDoor]
        case .ginger:return [.gingerExplore,.gingerTiles,.gingerMint,.gingerWindow,.gingerBench,.gingerExplore,.gingerTiles]
        case .kitten:return [.catPatrol,.catPlay,.catWarm,.catCushion,.catBox,.catPatrol,.catWarm,.catPlay,.catCushion]
        case .robin:return []
        }
    }
    static func initialWait(_ f:Friend)->Double {
        switch f {case .rabbit:return 12;case .deer:return 24;case .kitten:return 32;case .penguin:return 27;default:return 22+Double((f.rawValue*7)%11)}
    }
    static func initial(_ f:Friend,_ completed:Int)->LifeAction {
        switch f {
        case .santa:return .santaBench
        case .deer:return .deerNest
        case .express:return .bearBench
        case .penguin:return .penguinFish
        case .squirrel:return .squirrelRest
        case .rabbit:return .rabbitDoor
        case .ginger:return .gingerBench
        case .kitten:return completed%2==1 ? .catBox:.catCushion
        case .robin:return .santaBench
        }
    }
    var exploring:Bool {
        [.santaStroll,.bearStroll,.penguinStroll,.squirrelExplore,.rabbitExplore,.gingerExplore,.catPatrol].contains(self)
    }
    var sleepy:Bool {[.deerNest,.catCushion,.catBox].contains(self)}
    var seated:Double {
        [.penguinStroll,.squirrelExplore,.rabbitExplore,.gingerExplore,.catPatrol,.santaBench,.santaDoor,.deerNest,.deerDoor,.deerWander,.bearBench,.bearCab,.bearView,.bearDoor,
         .penguinFish,.penguinHook,.penguinBucket,.penguinDoor,.squirrelPick,.squirrelStore,.squirrelClimb,.squirrelRest,
         .rabbitCare,.rabbitHide,.rabbitBall,.rabbitDoor,.rabbitSnack,.gingerTiles,.gingerMint,.gingerWindow,.gingerBench,
         .catCushion,.catBox,.catPlay,.catWarm].contains(self) ? 1:0
    }
    func hold(_ cycle:Int)->Double {
        if exploring {return 20+Double(cycle%3)*5}
        if sleepy {return 47+Double((cycle*13+rawValue.count*3)%30)}
        switch self {
        case .penguinFish,.penguinHook:return 43+Double(cycle%3)*7
        case .deerDoor,.deerGraze:return 36+Double(cycle%3)*8
        case .deerWander:return 32+Double(cycle%3)*7
        case .gingerTiles,.gingerMint,.rabbitBall,.rabbitHide:return 22+Double(cycle%4)*3
        default:return 25+Double((cycle*7+rawValue.count)%21)
        }
    }
}
struct LifeAnchor:Codable,Equatable {
    var x:Double,y=0.0,facing=1.0,rest=1.0,box=0.0,cab=0.0,carry=0.0,hidden=0.0,toyShift=0.0,storedCones=0.0
    var site:LifeAction?=nil
    var onPerch:Bool?=nil
    var perched:Bool {onPerch ?? (site == .squirrelClimb && y>0.1)}
}
struct LifePose {
    var action:LifeAction
    var x:Double,y=0.0,facing=1.0,rest=0.0,distance=0.0,weight=0.0
    var turn:ActorTurn?=nil
    var hop:Hop?=nil,box=0.0,cab=0.0,carry=0.0,hidden=0.0
    var task=0.0,effort=0.0,hold=0.0,gesture=0.0,stage=0,local=0.0,toyShift=0.0,storedCones=0.0
    func anchor(_ span:Double,_ h:Double)->LifeAnchor {
        LifeAnchor(x:x/span,y:y/h,facing:facing,rest:rest,box:box,cab:cab,carry:carry,hidden:hidden,toyShift:toyShift,storedCones:storedCones,site:action,onPerch:action == .squirrelClimb && stage>=3 && y>h*0.1)
    }
    var moving:Bool {weight>0.001 || hop != nil}
}
struct LifeLayout {
    let q:HabitatFrame
    let span:Double
    var h:Double {q.h};var d:Double {q.direction}
    var home:Double {q.home}
    var door:Double {q.lane.fit(home-d*h*0.65,h*0.52)}
    var opposite:Double {q.lane.fit(d>0 ? q.lane.right-h*1.1:q.lane.left+h*1.1,h*0.8)}
    var train:Double {home+d*h*1.9}
    var sleigh:Double {home+d*h*1.15}
    var deer:Double {home+d*h*2.44}
    var mailbox:Double {q.lane.fit(home+d*h*4.7,h*0.5)}
    var fishing:Double {q.fishingX}
    var bucket:Double {fishing+h*0.85}
    var box:Double {home+d*h*2.05}
    var root:Double {q.perchX}
    var rootExit:Double {q.lane.fit(root+(root<home ? 1:-1)*h*0.95,h*0.42)}
    var carrot:Double {q.lane.fit(home-d*h*0.7,h*0.35)}
    var peel:Double {home+d*h*1.05}
    var cone:Double {home+d*h*2.12}
    var snowman:Double {q.far-d*Double(max(0,min(3,q.beat.completed)-1))*h*0.92}
    var toy:Double {
        switch q.f {
        case .kitten:return q.lane.fit(home+d*h*3.5,h*0.6)
        case .rabbit:return q.lane.fit(home+d*h*1.6,h*0.7)
        case .ginger:return q.lane.fit(home+d*h*2.5,h*1.15)
        default:return cone
        }
    }
    func explorePoint(_ edge:Double)->Double {
        var x=q.lane.fit(q.lane.x(edge),h*0.9)
        // Keep the bear beside its gift tree, not standing inside the parcels.
        if q.f == .express && abs(x-q.far)<h*1.6 {x=q.far-d*h*1.65}
        return q.lane.fit(x,h*0.8)
    }
    func exit(_ source:LifeAnchor)->Double {
        if q.f == .squirrel && source.perched {return rootExit}
        return source.x*span+(source.box>0.1 ? -d*h*0.65:source.cab>0.1 ? -d*h*0.55:0)
    }
    func points(_ action:LifeAction,_ cycle:Int,_ toyShift:Double=0,_ storedCones:Double=0,_ carry:Double=0,_ exploreEdge:Double?=nil)->(Double,Double,Double) {
        var a=home,b=home,y=0.0
        let toyX=toy+d*h*toyShift,playDirection=toyShift>0.1 ? -d:d
        switch action {
        case .santaStroll,.bearStroll,.penguinStroll,.squirrelExplore,.rabbitExplore,.gingerExplore,.catPatrol:
            a=explorePoint(exploreEdge ?? (q.f == .penguin || d>0 ? 1:0));b=a
        case .santaBench,.bearBench,.gingerBench,.catCushion,.deerNest:break
        case .santaDoor,.deerDoor,.bearDoor,.penguinDoor,.rabbitDoor,.gingerWindow,.catWarm:a=door;b=door
        case .santaBag:a=sleigh-d*h*0.8;b=a-d*h*0.2
        case .santaDeer:a=deer+d*h*0.74;b=deer+d*h*1.0
        case .santaMail:a=mailbox-d*h*0.6;b=a
        case .deerStretch:a=home+d*h*1.3;b=a
        case .deerGraze:a=q.far;b=a
        case .deerWander:a=opposite;b=home
        case .bearCab:a=train-d*h*0.64;b=train-d*h*0.18;y=0.13
        case .bearGifts:a=q.far-d*h*0.88;b=q.far-d*h*1.42
        case .bearView:a=q.far-d*h*1.65;b=a
        case .penguinFish,.penguinHook:a=fishing;b=fishing
        case .penguinBucket:a=bucket+h*toyShift+h*0.55;b=a+h*(toyShift>0.1 ? -0.22:0.22)
        case .squirrelPick:a=carry>0.5 ? peel:storedCones>=3 ? door:cone-d*h*0.28;b=peel
        case .squirrelStore:a=door;b=home+d*h*0.35
        case .squirrelClimb:a=rootExit;b=root;y=q.perchHeight/h
        case .squirrelRest:break
        case .rabbitCare:a=snowman-d*h*0.8;b=a-d*h*0.25
        case .rabbitHide:a=snowman-d*h*0.42;b=snowman-d*h*0.98
        case .rabbitBall:a=toyX-playDirection*h*0.55;b=a+playDirection*h*1.15
        case .rabbitSnack:a=carrot-d*h*0.48;b=a
        case .gingerTiles:a=home+d*h*(cycle%2==0 ? 0.85:1.4);b=home+d*h*3.4
        case .gingerMint:a=toy-d*h*0.34;b=a
        case .catBox:a=box-d*h*0.63;b=box
        case .catPlay:a=toyX-playDirection*h*0.82;b=toyX-playDirection*h*0.15
        }
        if q.f != .penguin {a=q.lane.fit(a,h*0.42);if action != .squirrelClimb {b=q.lane.fit(b,h*0.42)}}
        return(a,b,y)
    }
}
// Save the walking budget when a fragment starts. Dock resizing may move the
// endpoints, but must never reinterpret elapsed time as a different stage.
struct DeerTravel:Codable,Equatable {
    let walk:Double,back:Double
    static func seconds(_ distance:Double,_ h:Double)->Double {
        // Smoothstep peaks at 1.5 times its mean; cap walking at 0.65 heights/s.
        max(0.8,1.5*distance/max(1,h*0.65))
    }
}
// Freeze distance-based time and hop count at departure. A resize changes only
// geometry, never the active phase or the number of planted takeoffs.
struct LifeTravel:Codable,Equatable {
    var walk:Double,hops:Int,exploreEdge:Double?=nil
    static func hopping(_ f:Friend)->Bool {[.squirrel,.rabbit,.ginger].contains(f)}
    static func hopCount(_ distance:Double,_ h:Double)->Int {max(3,Int(ceil(distance/max(1,h*1.05))))}
    static func pace(_ f:Friend)->Double {
        switch f {case .express:return 0.8;case .kitten:return 0.85;default:return 0.9}
    }
}
struct LivingState:Codable,Equatable {
    var action:LifeAction,source:LifeAnchor
    var age=0.0,stamp=0.0
    var cycle=0,event=0
    var initial=false
    var deerTravel:DeerTravel?=nil
    var travel:LifeTravel?=nil
    func prepared(_ q:HabitatFrame,_ span:Double,legacy:Bool=false)->LivingState {
        if q.f != .deer {
            guard travel==nil else {return self}
            var result=self
            let l=LifeLayout(q:q,span:span),exit=l.exit(source)
            let edge:Double?=action.exploring ? (abs(l.explorePoint(0)-exit)>abs(l.explorePoint(1)-exit) ? 0:1):nil
            let target=l.points(action,cycle,source.toyShift,source.storedCones,source.carry,edge).0
            let distance=abs(target-exit),hops=legacy ? 3:LifeTravel.hopCount(distance,q.h)
            let seconds=LifeTravel.hopping(q.f) ? Double(hops)*0.9:1.5*distance/max(1,q.h*LifeTravel.pace(q.f))
            result.travel=LifeTravel(walk:legacy ? authoredWalk(q.f):max(authoredWalk(q.f),seconds),hops:hops,exploreEdge:edge)
            return result
        }
        guard deerTravel==nil else {return self}
        var result=self
        let p=LifeLayout(q:q,span:span).points(action,cycle)
        let baseline=source.site==action ? 0.65:5.8
        result.deerTravel=DeerTravel(walk:max(baseline,DeerTravel.seconds(abs(p.0-source.x*span),q.h)),
                                    back:action == .deerWander ? DeerTravel.seconds(abs(p.1-p.0),q.h):1.1)
        if legacy {
            let old=[1.5,baseline,2.8,1.1,3.2,1.25],t=result.timings(q,span)
            let updated=[t.rise,t.walk,t.task,t.transfer,t.finish,t.settle]
            var before=0.0,after=0.0
            for i in old.indices {
                if age<before+old[i] {result.age=after+(age-before)/old[i]*updated[i];return result}
                before+=old[i];after+=updated[i]
            }
            result.age=after+max(0,age-before)
        }
        return result
    }
    private func authoredWalk(_ f:Friend)->Double {
        var walk:Double
        switch f {
        case .express:walk=8.5
        case .penguin:walk=13
        case .deer:walk=5.8
        case .rabbit:walk=4.2
        case .ginger:walk=3.2
        default:walk=3.8
        }
        if source.site==action {walk=0.65}
        if action == .bearView && source.site == .bearGifts {walk=1.0}
        if action == .bearBench && source.site == .bearCab {walk=2.0}
        if action == .penguinBucket && [.penguinFish,.penguinHook].contains(source.site) {walk=1.8}
        if [.penguinFish,.penguinHook].contains(action) && [.penguinFish,.penguinHook,.penguinBucket].contains(source.site) {walk=1.8}
        return walk
    }
    func timings(_ q:HabitatFrame,_ span:Double)->(rise:Double,walk:Double,task:Double,transfer:Double,finish:Double,settle:Double) {
        var walk=authoredWalk(q.f)
        if q.f != .deer {walk=(travel ?? prepared(q,span).travel!).walk}
        var transfer:Double
        switch action {
        case .squirrelPick:transfer=2.5
        case .squirrelClimb:transfer=1.25
        case .catBox:transfer=2.2
        case .catPlay:transfer=0.95
        case .bearCab:transfer=1.8
        case .rabbitBall:transfer=3.8
        case .gingerTiles:transfer=2.7
        case .gingerMint:transfer=1.8
        default:transfer=1.1
        }
        if q.f == .deer {
            let travel=deerTravel ?? prepared(q,span).deerTravel!
            walk=travel.walk;transfer=travel.back
        }
        return (1.5,walk,action == .deerWander ? 5.6:action.exploring ? 5.0:2.8,transfer,action == .rabbitSnack ? 8:action == .squirrelPick ? 5:action == .gingerMint ? 5:3.2,1.25)
    }
    func activeDuration(_ q:HabitatFrame,_ span:Double)->Double {
        let t=timings(q,span);return t.rise+t.walk+t.task+t.transfer+t.finish+t.settle
    }
    func duration(_ q:HabitatFrame,_ span:Double)->Double {activeDuration(q,span)+action.hold(cycle)}
    func pose(_ q:HabitatFrame,_ span:Double)->LifePose {
        let route=travel ?? (q.f == .deer ? nil:prepared(q,span).travel)
        let l=LifeLayout(q:q,span:span),p=l.points(action,cycle,source.toyShift,source.storedCones,source.carry,route?.exploreEdge),t=timings(q,span),h=q.h,d=q.direction
        let start=source.x*span,exit=l.exit(source)
        let forward=abs(p.0-exit)<0.01 ? source.facing:p.0>exit ? 1.0:-1.0
        let second=abs(p.1-p.0)<0.01 ? (action.exploring ? (p.0>(q.lane.left+q.lane.right)/2 ? -1.0:1.0):forward):p.1>p.0 ? 1.0:-1.0
        let walkAt=t.rise,taskAt=walkAt+t.walk,transferAt=taskAt+t.task,finishAt=transferAt+t.transfer,settleAt=finishAt+t.finish
        let active=settleAt+t.settle
        var v=LifePose(action:action,x:start,facing:source.facing,rest:source.rest,box:source.box,cab:source.cab,carry:source.carry)
        v.toyShift=source.toyShift;v.storedCones=source.storedCones;v.local=age
        func turn(_ a:Double,_ b:Double,_ amount:Double) {
            let pose=ActorTurn(from:a,to:b,amount:amount)
            v.facing=pose.facing;v.turn=pose.active ? pose:nil
        }
        func move(_ a:Double,_ b:Double,_ local:Double,_ seconds:Double,_ hops:Bool) {
            let k=limit(local/seconds),n=v.stage==1 ? (route?.hops ?? 3):action == .catPlay ? 1:3
            let hop=Hop(n,k),progress=hops ? hop.progress:ease(k)
            v.x=a+(b-a)*progress;v.facing=abs(b-a)<0.01 ? (v.stage==3 ? second:forward):b>=a ? 1:-1;v.rest=0
            v.distance=abs(v.x-a);v.weight=abs(b-a)>h*0.05 ? motionWeight(local,0,seconds):0
            if hops && abs(b-a)>h*0.05 && k>0 && k<1 {v.hop=hop;v.y=h*0.23*hop.arc}
        }
        if age<walkAt {
            let k=ease(age/t.rise)
            v.stage=0;v.x=start+(exit-start)*k;v.y=source.y*h*(1-k)
            v.rest=source.rest*(1-k);v.box=source.box*(1-k);v.cab=source.cab*(1-k)
            v.hidden=source.hidden*(1-k);v.effort=sin(.pi*k)
            turn(source.facing,forward,(age/t.rise-0.30)/0.70)
            if q.f == .squirrel && source.perched {
                let hop=Hop(1,age/t.rise)
                v.x=start+(exit-start)*hop.progress;v.y=source.y*h*(1-hop.progress)+h*0.23*hop.arc
                v.hop=hop;v.facing=exit>=start ? 1:-1;v.rest=0
            }
            // Box/cab exits are an actual climb over the lip before planting.
            if source.box>0.1 || source.cab>0.1 {v.y+=h*0.24*sin(.pi*k);v.weight=0.5*sin(.pi*k)}
        } else if age<taskAt {
            v.stage=1;v.box=0;v.cab=0
            move(exit,p.0,age-walkAt,t.walk,[.squirrel,.rabbit,.ginger].contains(q.f))
        } else if age<transferAt {
            v.stage=2;v.x=p.0;v.rest=0;v.box=0;v.cab=0;v.facing=forward
            v.task=limit((age-taskAt)/t.task);v.effort=sin(.pi*v.task);v.local=age-taskAt
        } else if age<finishAt {
            v.stage=3;v.box=0;v.cab=0;v.task=1
            let jumping=[LifeAction.squirrelPick,.squirrelStore,.rabbitHide,.rabbitCare,.gingerTiles,.gingerMint,.catPlay].contains(action)
            move(p.0,p.1,age-transferAt,t.transfer,jumping)
            v.local=age-transferAt;v.effort=sin(.pi*limit(v.local/t.transfer))
            if action == .squirrelClimb {
                let hop=Hop(1,v.local/t.transfer)
                v.hop=hop;v.x=p.0+(p.1-p.0)*hop.progress;v.y=h*(p.2*hop.progress+0.30*hop.arc)
            }
            if action == .catBox || action == .bearCab {
                let k=ease(v.local/t.transfer);v.y=h*(p.2*k+0.35*sin(.pi*k));v.box=action == .catBox ? k:0;v.cab=action == .bearCab ? k:0
            }
        } else {
            v.stage=age<settleAt ? 4:age<active ? 5:6
            v.x=p.1;v.y=p.2*h;v.rest=action.seated*ease((age-settleAt)/t.settle)
            v.facing=abs(p.1-p.0)>h*0.1 ? second:forward
            v.task=limit((age-finishAt)/t.finish);v.local=age-finishAt
            v.effort=age<settleAt ? sin(.pi*v.task):0
            v.hold=max(0,age-active)
            v.box=action == .catBox ? 1:0;v.cab=action == .bearCab ? 1:0
        }
        var aimed=v.stage>=3 ? second:forward
        if [.penguinFish,.penguinHook].contains(action) {aimed = -1}
        if action == .santaDeer {aimed = -d}
        if action == .penguinBucket {aimed = -1}
        if [.santaBag,.santaMail,.bearGifts,.rabbitCare,.rabbitSnack,.gingerMint].contains(action) {aimed=d}
        if [.gingerWindow,.catWarm,.squirrelStore].contains(action) {aimed = -d}
        if action == .deerWander && v.stage>=4 {aimed=d}
        if action.exploring {aimed=p.0>(q.lane.left+q.lane.right)/2 ? -1:1}
        let turnTime=q.f == .deer ? 0.9:0.6
        if v.stage==2 {
            turn(forward,aimed,(age-taskAt)/turnTime)
            if abs(p.1-p.0)>h*0.05 && age>transferAt-turnTime {turn(aimed,second,(age-transferAt+turnTime)/turnTime)}
        } else if v.stage>=4 {turn(second,aimed,(age-finishAt)/turnTime)}
        if action == .squirrelPick {
            let picked=v.stage>2 || v.stage==2 && v.task>0.65
            v.carry=picked ? 1:source.carry
            if picked && source.carry<0.5 && source.storedCones>=3 {v.storedCones=source.storedCones-1}
        }
        if action == .squirrelStore {
            let placed=v.stage>2 || v.stage==2 && v.task>0.65
            if placed {v.carry=0;v.storedCones=min(3,source.storedCones+source.carry)}
        }
        if action == .penguinBucket {v.toyShift=source.toyShift+(v.stage<3 ? 0:v.stage==3 ? (v.x-p.0)/h:(p.1-p.0)/h)}
        if action == .rabbitHide,v.stage==2 {
            v.x=l.snowman-d*h*(0.42*cos(v.task*tau));v.hidden=ease(v.task/0.12)*(1-ease((v.task-0.88)/0.12))
        }
        if action == .rabbitBall {v.toyShift=source.toyShift+(v.stage<3 ? 0:v.stage==3 ? (v.x-p.0)/(h*d):(p.1-p.0)/(h*d))}
        if action == .gingerMint {v.toyShift=0}
        if [.rabbitSnack,.gingerMint].contains(action) {
            v.carry=v.stage==0 ? source.carry*(1-ease(age/t.rise)):v.stage<2 ? 0:v.stage==2 ? ease((v.task-0.15)/0.55):v.stage<5 ? 1:1-v.rest
        }
        if q.f == .rabbit && action != .rabbitSnack || q.f == .ginger && action != .gingerMint {v.carry=source.carry*(1-ease(age/t.rise))}
        if action == .catPlay {v.toyShift=source.toyShift+(source.toyShift>0.1 ? -0.25:0.25)*(v.stage<3 ? 0:v.stage==3 ? ease((v.local/t.transfer-0.55)/0.45):1)}
        if initial && v.stage==6 {v.gesture=0;v.x=source.x*span;v.y=source.y*h;v.facing=source.facing;v.box=source.box;v.cab=source.cab;v.rest=source.rest}
        if v.stage==6 {
            // Whole-body posture changes occupy several seconds, rather than an
            // imperceptible blink. Deep sleep still gets a slower change of side.
            let period=action.sleepy ? 29.0:17+Double(cycle%3)*2
            let local=v.hold.truncatingRemainder(dividingBy:period)
            v.gesture=ease((local-7)/1.2)*(1-ease((local-11)/1.6))
            if action == .deerNest && v.hold>=26 {
                let k=limit((v.hold-26)/3)
                turn(aimed,-aimed,k);v.rest=1-0.85*sin(.pi*k)
            }
        }
        return v
    }
    static func at(_ q:HabitatFrame,_ span:Double,_ elapsed:Double)->LivingState {
        let action=LifeAction.initial(q.f,q.beat.completed)
        let source=LifeAnchor(x:q.x/span,facing:q.f == .penguin ? -1:q.direction,
                              box:q.f == .kitten && q.beat.completed%2==1 ? 1:0,carry:q.f == .squirrel ? 1:0,site:action)
        var state=LivingState(action:action,source:source,event:q.beat.event,initial:true).prepared(q,span)
        state.age=state.activeDuration(q,span)
        // A short initial rest lets the completed story settle; later pauses use
        // the individual character's longer rhythm.
        let initialWait=LifeAction.initialWait(q.f)
        if elapsed<initialWait {state.age+=elapsed;state.stamp=elapsed;return state}
        var left=elapsed-initialWait
        let first=state.pose(q,span).anchor(span,q.h)
        state=LivingState(action:LifeAction.sequence(q.f,q.beat.completed).first ?? action,source:first,event:q.beat.event).prepared(q,span)
        for _ in 0..<40 {
            let duration=state.duration(q,span)
            if left<duration {state.age=left;break}
            left-=duration;state.age=duration
            state=state.next(q,span)
        }
        state.stamp=elapsed;return state
    }
    func next(_ q:HabitatFrame,_ span:Double)->LivingState {
        let list=LifeAction.sequence(q.f,q.beat.completed),n=cycle+1
        var index=n%max(1,list.count)
        if list[index]==action {index=(index+1)%list.count}
        return LivingState(action:list[index],source:pose(q,span).anchor(span,q.h),cycle:n,event:q.beat.event).prepared(q,span)
    }
}
struct LivingEntry:Codable,Equatable {
    var source:LifeAnchor,origin:Double,event:Int,age=0.0
    var travel=0.0,finalFacing=1.0,turnDuration=0.45
    var hops:Int?=nil
    var rise:Double {
        if source.box>0.1 || source.cab>0.1 {return 1.5}
        if source.y>0.1 {return source.rest<0.15 ? 0.35:1.5}
        return 0.8
    }
    var duration:Double {rise+travel+turnDuration}
    func pose(_ q:HabitatFrame,_ span:Double)->LifePose {
        let h=q.h,k=ease(age/rise),start=source.x*span
        let exit=q.f == .squirrel && source.perched ? LifeLayout(q:q,span:span).rootExit:start+(source.box>0.1 ? -q.direction*h*0.65:source.cab>0.1 ? -q.direction*h*0.55:0)
        var v=LifePose(action:LifeAction.initial(q.f,q.beat.completed),x:start+(exit-start)*k,
                       y:source.y*h*(1-k),facing:source.facing,rest:source.rest*(1-k),
                       box:source.box*(1-k),cab:source.cab*(1-k),carry:source.carry*(1-k))
        v.effort=sin(.pi*k);v.hidden=source.hidden*(1-k);v.local=age;v.toyShift=source.toyShift;v.storedCones=source.storedCones
        if source.box>0.1 || source.cab>0.1 {v.y+=h*0.24*sin(.pi*k);v.weight=0.6*sin(.pi*k)}
        if q.f == .squirrel && source.perched && age<rise {
            let hop=Hop(1,age/rise)
            v.x=start+(exit-start)*hop.progress;v.y=h*(source.y*(1-hop.progress)+0.23*hop.arc)
            v.hop=hop;v.facing=exit>=start ? 1:-1;v.rest=0
        }
        if travel>0 && age<rise {
            let heading=origin*span>=exit ? 1.0:-1.0
            let turn=ActorTurn(from:source.facing,to:heading,amount:age/rise)
            v.facing=turn.facing;v.turn=turn.active ? turn:nil
        }
        if age>=rise && travel>0 {
            let progress=limit((age-rise)/travel),target=origin*span
            let hopping=LifeTravel.hopping(q.f),hop=Hop(hops ?? 3,progress)
            v.x=exit+(target-exit)*(hopping ? hop.progress:ease(progress));v.facing=target>=exit ? 1:-1
            v.distance=abs(v.x-exit);v.weight=motionWeight(age,rise,rise+travel);v.stage=1
            if hopping && age<rise+travel {v.hop=hop;v.y=h*0.23*hop.arc}
        }
        if age>=rise+travel {
            let from=travel>0 ? (origin*span>=exit ? 1.0:-1.0):source.facing
            let turn=ActorTurn(from:from,to:finalFacing,amount:(age-rise-travel)/turnDuration)
            v.x=origin*span;v.y=0;v.weight=0;v.hop=nil
            v.facing=turn.facing;v.turn=turn.active ? turn:nil
            if q.f == .penguin {
                v.action=event%2==0 ? .penguinDoor:.penguinFish
                v.stage=2;v.local=age-rise-travel;v.rest=event%2==0 ? 0:turn.progress
            }
        }
        return v
    }
}

extension Story {
    func lifeState(_ q:HabitatFrame)->LivingState {
        let elapsed=q.beat.idleElapsed ?? 0
        if let saved=habitat.lives[String(q.f.rawValue)],saved.event==q.beat.event,abs(saved.stamp-elapsed)<0.05 {return saved.prepared(q,span,legacy:true)}
        return LivingState.at(q,span,elapsed)
    }
    func startLife(_ action:LifeAction,_ q:HabitatFrame) {
        let pose=q.life ?? lifeState(q).pose(q,span)
        let old=lifeState(q)
        habitat.lives[String(q.f.rawValue)]=LivingState(action:action,source:pose.anchor(span,q.h),stamp:q.beat.idleElapsed ?? 0,cycle:old.cycle+1,event:q.beat.event).prepared(q,span)
    }
    func prepareLivingEntry(_ q:HabitatFrame,_ event:Int) {
        guard let pose=q.life else {return}
        let source=pose.anchor(span,q.h)
        let offset=q.f == .squirrel && source.perched ? LifeLayout(q:q,span:span).rootExit-pose.x:source.box>0.1 ? -q.direction*q.h*0.65:source.cab>0.1 ? -q.direction*q.h*0.55:0
        var origin=q.f == .penguin ? q.fishingX:pose.x+offset
        if q.f == .express {
            let train=q.home+q.direction*q.h*1.9
            // The boarding beat covers a few steps. A bear at the far gift tree
            // first walks to the platform at a normal pace instead of dashing
            // across the entire Dock in that short beat.
            if abs(origin-train)>q.h*2.5 {origin=train-q.direction*q.h*0.64}
        }
        if q.f == .deer && ((q.far-origin)*q.direction<q.h*0.5 || abs(origin-q.far)>q.h*3.5) {
            origin=q.lane.fit(q.far-q.direction*q.h*1.2,q.h*0.7)
        }
        if q.f == .rabbit && event<3 {origin=LifeLayout(q:q,span:span).toy-q.direction*q.h*0.62}
        // A remote idle destination must not turn a short authored story beat
        // into a sprint or a single enormous jump. Walk into its start first.
        if [.santa,.squirrel,.ginger,.kitten].contains(q.f) || q.f == .rabbit && event>=3 {
            if abs(origin-q.home)>q.h*3 {origin=q.home}
        }
        var destination=q.home+q.direction*q.h*3
        switch q.f {
        case .santa:destination=origin+q.direction*q.h
        case .deer:destination=q.far
        case .express:destination=q.home+q.direction*q.h*1.9
        case .penguin:destination=origin+(event%2==0 ? 1:-1)*q.h
        case .kitten:destination=event%2==0 ? q.home+q.direction*q.h*2.05:q.home
        case .ginger:destination=q.home+q.direction*min(q.h*4,abs(q.far-q.home)*0.8)
        case .rabbit:
            if event<3 {destination=origin+q.direction*q.h}
            else {
                let near=q.far-q.direction*Double(max(0,min(3,q.beat.completed)-1))*q.h*0.92-q.direction*q.h*0.9
                let offset=(near-q.home)*q.direction
                destination=q.lane.fit(offset>=q.h*1.6 ? q.home+q.direction*min(q.h*3.6,offset):q.far+q.direction*q.h*0.9,q.h*0.7)
            }
        case .squirrel:destination=q.home+q.direction*min(q.h*3,abs(q.far-q.home)*0.65)
        case .robin:break
        }
        let distance=abs(origin-pose.x-offset),hops=LifeTravel.hopCount(distance,q.h)
        let seconds=LifeTravel.hopping(q.f) ? Double(hops)*0.7:distance/max(1,q.h*1.3)
        let travel=distance>0.1 ? (q.f == .deer ? DeerTravel.seconds(distance,q.h):max(0.8,seconds)):0
        habitat.entries[String(q.f.rawValue)]=LivingEntry(source:source,origin:origin/span,event:event,travel:travel,finalFacing:destination>=origin ? 1:-1,turnDuration:q.f == .deer ? 0.9:q.f == .penguin ? 0.8:0.45,hops:hops)
    }

    func lifeAction(_ object:HabitatObject,_ q:HabitatFrame)->LifeAction {
        switch q.f {
        case .santa:return object == .mailbox ? .santaMail:object == .sack ? .santaBag:object == .companion ? .santaDeer:object == .rest ? .santaBench:.santaDoor
        case .deer:return object == .rest ? .deerNest:object == .food ? .deerGraze:.deerDoor
        case .express:return object == .vehicle ? .bearCab:object == .creation ? .bearGifts:object == .rest ? .bearBench:.bearDoor
        case .penguin:return object == .rod ? .penguinHook:object == .bucket ? .penguinBucket:.penguinDoor
        case .squirrel:return object == .food ? .squirrelPick:object == .perch ? .squirrelClimb:.squirrelStore
        case .rabbit:return object == .food ? .rabbitSnack:object == .creation && q.beat.completed>0 ? (lifeState(q).action == .rabbitCare ? .rabbitHide:.rabbitCare):object == .toy ? .rabbitBall:.rabbitDoor
        case .ginger:return object == .toy ? .gingerMint:object == .path ? .gingerTiles:object == .rest ? .gingerBench:.gingerWindow
        case .kitten:return object == .creation ? .catBox:object == .toy ? .catPlay:object == .rest ? .catCushion:.catWarm
        case .robin:return .santaBench
        }
    }
}
