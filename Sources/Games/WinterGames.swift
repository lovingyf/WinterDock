import Foundation
import CoreGraphics

struct ParcelFall {
    let kind:Part,x:Double,end:Double,flight:Double,sway:Double
    var caught:Bool?
    var value:Int {
        switch kind {case .little,.heart:return 0;case .umbrella:return 100;case .star:return 50;case .cane:return 30;default:return 20}
    }
    func pos(_ t:Double)->Double {
        let k=limit((end-t)/flight)
        return x+sway*k*sin(9*k)
    }
}
final class Rescue {
    var drops=[ParcelFall]()
    var sled=0.5, slideUntil=0.0, drift=0.0,velocity=0.0,braked = -1.0
    var caught=0, saved=0, missed=0, hits=0, total=0, possible=0
    var banked=0, waveScore=0
    var duration:Double {drops.last!.end+1.45}
    func start(_ wave:Int,_ endless:Bool) {
        drops.removeAll(keepingCapacity:true)
        let level=endless ? min(10,wave-1):2*(wave-1)
        let n=endless ? 8+level:[8,11,14][wave-1]
        // Shuffle seven lanes in reachable runs. Prefer the least visited lanes
        // and leave enough time to cross the gap even with keyboard acceleration.
        var visits=Array(repeating:0,count:7),lane=Int.random(in:0...6)
        let interval=7.2/Double(n-1)
        let maxHop=min(5,max(2,Int((interval-0.13)*7.3)))
        var before = -1
        for i in 0..<n {
            if i>0 {
                let candidates=(0...6).filter{$0 != lane && $0 != before && abs($0-lane)<=maxHop}
                let least=candidates.map{visits[$0]}.min()!
                let fresh=candidates.filter{visits[$0]==least}
                before=lane;lane=fresh.randomElement()!
            }
            visits[lane]+=1
            let x=0.092+0.136*Double(lane)+Double.random(in:-0.018...0.018)
            var part:Part=[.parcel,.cane,.star,.parcel,.parcel,.cane][(i+wave)%6]
            if i%5==3 {part = .little}
            if endless && wave%4==0 && i==2 {part = .heart}
            let sway=wave>=5 || (!endless && wave==3) ? 0.076:0.017
            drops.append(ParcelFall(kind:part,x:x,end:2.15+interval*Double(i),
                                    flight:1.9-0.066*Double(level),sway:sway))
        }
        drops.append(ParcelFall(kind:.umbrella,x:Double.random(in:0.12...0.88),end:10.84,
                                flight:2.57-0.079*Double(level),sway:0.105))
        waveScore=0
        possible=drops.reduce(0){$0+$1.value}
    }
}
extension GameRound {
    func moveSled(_ dt:Double,_ w:Double) {
        let r=rescue
        if r.slideUntil>time {r.sled+=r.drift*dt*85/w}
        else if keyboard {
            let goal=steer*1.33
            if goal*r.velocity < -0.52 {r.braked=time}
            r.velocity+=(goal-r.velocity)*(1-exp(-dt*(goal==0 ? 27:16)))
            r.sled+=r.velocity*dt
        } else {r.sled+=(limit(pointer.x/w)-r.sled)*(1-exp(-23*dt))}
        r.sled=max(33/w,min(1-33/w,r.sled))
        for i in r.drops.indices where r.drops[i].caught==nil && local>=r.drops[i].end {
            let item=r.drops[i]
            let ok=abs(r.sled-item.x)*w <= (item.kind == .little ? 29:item.kind == .umbrella ? 45:38)
            r.drops[i].caught=ok
            switch item.kind {
            case .little:
                if ok {
                    r.slideUntil=time+0.37;r.drift=r.sled>0.5 ? -1:1;r.hits+=1
                    feedback(false,"打滑啦")
                }
            case .heart:
                if ok {lives=min(3,lives+1);feedback(true,"暖心礼物")}
            case .umbrella:
                if ok {r.saved+=1;feedback(true,"圣诞老人平安到家！")}
                else {lose("圣诞老人掉进了雪堆")}
            default:
                if ok {r.caught+=1;cue("Pop")}
                else if endless {
                    r.missed+=1
                    if r.missed==5 {r.missed=0;lose("漏接五件礼物")}
                }
            }
            if ok {r.total+=item.value;r.waveScore+=item.value}
            points=endless ? r.total:max(0,r.banked+[300,325,375][stage-1]*r.waveScore/r.possible-r.hits*10)
            if finishAt != nil {return}
        }
        if local>=r.duration {
            if !endless && stage==3 {finish(0)}
            else {r.banked=points;r.hits=0;next();r.start(stage,endless)}
        }
    }
}

struct Shuffle {
    struct Trade {
        let dest:[Int],lift:[Double],duration:Double
    }
    let count:Int,cats:[Int],beats:Double,steps:[Trade]
    let watch:Double
    var marked=Set<Int>()
    var opened:Double?
    var chooseAt:Double {watch+steps.reduce(0){$0+$1.duration}}
    init(_ stage:Int,_ endless:Bool) {
        let n=endless ? (stage<3 ? 3:stage<9 ? 4:stage<14 ? 5:6):[3,3,4,4,5][stage-1]
        let k=endless ? (stage<5 ? 1:stage<18 ? 2:3):(stage<4 ? 1:2)
        let initial=Array((0..<n).shuffled().prefix(k))
        cats=initial;count=n;watch=1.4+Double(k-1)*0.26
        let speed=endless ? max(0.32,0.55-Double(stage-1)*0.014):[0.55,0.52,0.49,0.46,0.43][stage-1]
        beats=speed
        let rounds=endless ? min(9,3+stage/2):[3,4,4,5,6][stage-1]
        let identity=Array(0..<n)
        var order=identity,plan=[Trade](),last = -1
        for index in 0..<rounds {
            var dest=identity,lift=Array(repeating:0.0,count:n),seconds=speed
            let available=(0..<(n-1)).filter{$0 != last}
            let near=available.filter{initial.contains(order[$0]) != initial.contains(order[$0+1])}
            let a=(near.isEmpty || index%3==2 ? available:near).randomElement()!
            let start=min(a,n-3)
            if endless && stage>=10 && index==2 {
                // A feint lifts one box without changing the permutation.
                lift[a]=0.36;seconds*=0.9
            } else if n>=4 && index%4==3 {
                dest.swapAt(0,1);dest.swapAt(n-2,n-1)
                lift[0]=1;lift[n-1]=1
            } else if stage>=2 && index%4==1 {
                // The outside parcel hops over two neighbours as they slide together.
                let right=Bool.random()
                for j in 0..<3 {dest[start+j]=start+(j+(right ? 1:2))%3}
                lift[start+(right ? 2:0)]=1.1;seconds*=1.23
            } else if stage>=3 && index%4==0 {
                // The middle gift lifts out of the path. The outer two cross on
                // separate levels and arrive before the middle gift lands.
                dest.swapAt(start,start+2)
                lift[start]=1;lift[start+1]=2.04;seconds*=1.50
            } else {
                dest.swapAt(a,a+1);lift[a]=1
            }
            var updated=order
            for j in identity {updated[dest[j]]=order[j]}
            order=updated;last=a
            plan.append(Trade(dest:dest,lift:lift,duration:seconds))
        }
        steps=plan
    }
    func pose(_ id:Int,_ t:Double)->(slot:Double,arc:Double) {
        var pos=id,elapsed=t-watch
        for step in steps {
            if elapsed<=0 {break}
            let dest=step.dest[pos]
            if elapsed<step.duration {
                let u=elapsed/step.duration
                let flight=ease(min(u,1-u)/0.28)
                let x=ease((u-0.10)/0.80)
                return (Double(pos)+Double(dest-pos)*x,step.lift[pos]*flight)
            }
            elapsed-=step.duration;pos=dest
        }
        return (Double(pos),0)
    }
    var answer:Set<Int> {Set(cats.map{Int(pose($0,chooseAt+1).slot)})}
    func spacing(_ w:Double)->Double {min(106,(w-58)/Double(count-1))}
    func height(_ w:Double)->Double {min(45,spacing(w)*0.83)}
    func x(_ slot:Double,_ w:Double)->Double {w*0.5+(slot-Double(count-1)/2)*spacing(w)}
}
extension GameRound {
    func pick(_ i:Int) {
        guard local>=shuffle.chooseAt && shuffle.opened==nil else {return}
        if !shuffle.marked.insert(i).inserted {shuffle.marked.remove(i);return}
        guard shuffle.marked.count==shuffle.cats.count else {cue("Tink");return}
        shuffle.opened=time
        if shuffle.marked==shuffle.answer {
            found+=1;points+=endless ? 100*shuffle.cats.count+stage*10:200
            feedback(true,"全都找到啦！")
        } else {lose("喵，在这里！",1.4)}
        if !endless && stage==5 {finish(1.4)}
    }
}

extension SnowLook {
    func radius(_ layer:Int)->Double {
        if layer==layers-1 {return 14}
        if layers==2 {return 22}
        return 16+Double(layers-2-layer)*2.6
    }
    func base(_ layer:Int)->Double {
        guard layer>0 else {return 0}
        return (1...layer).reduce(0.0) {v,i in
            let a=radius(i-1),b=radius(i)
            return v-(a+b)*0.69-a+b
        }
    }
    func shift(_ layer:Int)->Double {
        guard let offsets,offsets.indices.contains(layer) else {return 0}
        return offsets[layer]
    }
    var fit:Double {min(1,80/(-base(layers-1)+37))}
    func anchor(_ index:Int)->Double {base(layers-1)+[-2.0,-25,-12][index]}
    func tilt(_ index:Int)->Double {
        guard let tilts,tilts.indices.contains(index) else {return 0}
        return tilts[index]
    }
    mutating func choose(_ index:Int,_ style:Int) {
        if index==0 {green=style==1}
        else if index==1 {topHat=style==1}
        else {redNose=style==1}
    }
}
final class SnowStack {
    var look=SnowLook(layers:3),gallery=[SnowLook]()
    var formed=0,dress=0,exact=0,built=0,misses=0
    var started=0.0,dropAt:Double?,offset=0.0
    var dressedAt:Double?
    var size:Double {max(0.83,1-0.023*Double(built))}
    var scale:Double {size*look.fit}
    var dressing:Bool {formed==look.layers}
    var radius:Double {dressing ? 0:look.radius(formed)*scale}
    var bottom:Double {
        if dressing {return look.anchor(dress)*scale}
        return look.base(formed)*scale
    }
    var target:Double {look.shift(formed-1)*scale}
    var allowance:Double {
        dressing ? max(9,[19.0,16,13][min(2,dress)]*size):max(10,radius+3)
    }
    var error:Double {offset-target}
    var fitError:Double {max(-1,min(1,error/allowance))}
    var resting:Double {target+error*0.64}
    var fall:Double {dressing ? 0.46:0.38}
    var landed:Bool {abs(error)<=allowance}
    var duration:Double {fall+(landed ? 0.24:dressing ? 0.56:0.45)}
    func sweep(_ w:Double)->Double {min(84+Double(min(6,built))*4,w*0.29)}
    func dx(_ t:Double,_ w:Double)->Double {
        let speed=dressing ? min(1.55,1.02+Double(dress)*0.08+Double(built)*0.045):
            min(2.1,1.16+Double(formed)*0.12+Double(built)*0.085)
        return sweep(w)*cos(max(0,t-started)*speed)*((formed+dress)%2==0 ? -1:1)
    }
    func choice(_ i:Int,_ w:Double)->CGPoint {point(w/2+(i==0 ? -1:1)*min(93,w*0.29),-31)}
}
extension GameRound {
    func drop(_ w:Double) {
        let h=snow
        guard h.dropAt==nil && h.dressedAt==nil && time>=h.started else {return}
        h.offset=h.dx(time,w);h.dropAt=time;cue("Tink")
    }
    func stack(_ w:Double) {
        let h=snow
        if let at=h.dressedAt,time-at>1.5 {
            next();h.formed=0;h.dress=0
            h.look=SnowLook(layers:stage>=12 ? 5:stage>=10 ? 4:3)
            h.dressedAt=nil;h.started=time
        }
        guard let at=h.dropAt,time-at>=h.duration else {return}
        let center=abs(h.fitError)<=0.46
        h.dropAt=nil;h.started=time+0.18
        if !h.landed {
            h.misses+=1;lose(h.dressing ? "滑掉了，再试一次":"滚远啦，再试一次")
            if !endless {points=max(0,points-20)}
            return
        }
        if center {h.exact+=1;streak+=1} else {streak=0}
        if !h.dressing {
            h.look.offsets=(h.look.offsets ?? [])+[h.resting/h.scale]
            h.formed+=1
            points+=endless ? (center ? 160+min(50,(streak-1)*10):90):(center ? 250:190)
            feedback(true,center ? "正中！":"稳稳接住")
            return
        }
        h.look.choose(h.dress,selection)
        h.look.tilts=(h.look.tilts ?? [])+[h.fitError]
        let score=endless ? 60:[80,80,90][h.dress]
        points+=center ? score:score*2/3
        selection=0;h.dress+=1
        if h.dress==3 {
            h.built+=1;h.gallery.append(h.look)
            if h.gallery.count>5 {h.gallery.removeFirst()}
            h.dressedAt=time;feedback(true,center ? "雪人做好啦！":"歪鼻子也很可爱！")
            if !endless {finish(1.65)}
        } else {feedback(true,center ? "正合适！":"歪了一点，挂住啦")}
    }
}

enum TrackItem:Int,CaseIterable {
    case chocolate,cane,cake,jar,log,drift,ball,gap,blocks,gifts,puppet,car
    var width:Double {[34,16,28,23,29,38,26,45,31,28,23,34][rawValue]}
    var height:Double {[11,27,22,25,15,21,26,6,32,39,31,21][rawValue]}
}
enum Treat {case star,wings,milk,bell,spring}
struct TrackPrize {
    let kind:Treat,x:Double,height:Double,free:Bool
    var collected=false
    func center(_ distance:Double)->Double {x-distance}
}
struct Hurdle {
    let kind:TrackItem,x:Double
    var struck=false, passed=false
    var reach:Double {kind.width/2+5}
    func center(_ distance:Double)->Double {
        let dx=x-distance
        if kind == .ball || kind == .car {return dx+min(44,max(-44,dx*0.18))}
        return dx
    }
    func height(_ time:Double)->Double {
        kind == .puppet ? 18+18*pow(sin(time*3.2),2):kind.height
    }
}
final class CookieRun {
    var obstacles=[Hurdle](),prizes=[TrackPrize]()
    var starRate=1,freeStars=0
    var distance=0.0,count=0,stars=0,cleared=0,passed=0,wings=0
    var held=false,jumped:Double?,velocity=0.0,lift=0.0,landing = -1.0
    var buffer:Double?,boost = -3.0,catDelay = -6.0,crumbs = -5.0
    var next=0.0,speed=0.0
    var stride=0.0
    var strideLength:Double {max(56,speed/4.1)}
    func origin(_ w:Double)->Double {min(160,max(85,w*0.27))}
    func startJump(_ t:Double,_ v:Double=280) {
        jumped=t;velocity=v;buffer=nil
    }
}
extension GameRound {
    func jump() {
        let r=run
        if r.held {return}
        r.held=true
        if r.jumped==nil {r.startJump(time);cue("Tink")}
        else if r.velocity<0 && r.lift<abs(r.velocity)*0.10+3.4 {r.buffer=time}
        else if r.wings>0 && r.lift<60 && time-(r.jumped ?? time)>0.12 {
            r.wings-=1;r.boost=time;r.startJump(time,min(234,sqrt(max(0,2*680*(80-r.lift)))))
            cue("Glass")
        }
    }
    func runStep(_ dt:Double,_ w:Double) {
        let r=run
        let target=min(320,min(w*0.69,165+Double(stage-1)*22))
        r.speed=r.speed==0 ? target:r.speed+(target-r.speed)*(1-exp(-dt*3.8))
        r.distance+=dt*r.speed
        r.stride+=dt*r.speed/r.strideLength
        if let jump=r.jumped {
            let age=time-jump
            let gravity=r.velocity>0 && !r.held && age>0.04 && age<0.22 && time-r.boost>0.26 ? 2320.0:680.0
            r.lift+=r.velocity*dt-0.5*gravity*dt*dt;r.velocity-=gravity*dt
            if r.lift<=0 {
                r.jumped=nil;r.lift=0;r.landing=time;r.velocity=0
                if let buffered=r.buffer,time-buffered<=0.105 {r.startJump(time);cue("Tink")}
                r.buffer=nil
            }
        }
        if r.count==0 {r.next=2.4*r.speed}
        while r.next-r.distance<w+45 && (endless || r.count<12) {
            let k=r.count%12
            let index=r.count<12 ? k:k/4*4+Int.random(in:0...3)
            let treat:Treat
            switch k {
            case 2:treat = .wings
            case 4:treat = .bell
            case 7:treat = .milk
            case 9:treat = .spring
            default:treat = .star
            }
            let at=r.next
            r.obstacles.append(Hurdle(kind:TrackItem.allCases[index],x:at))
            r.count+=1
            let gap=max(1.13,1.68-Double(r.count/4)*0.079)
            let future=min(320,min(w*0.69,165+Double(r.count/4)*22))
            // Reserve two separate landing windows around a free star.
            // Redistribute the same twelve prizes so a round is always worth 1,000.
            let rate=k==0 || k==6 ? 0:(k==3 || k==8 ? 1:2)
            let free=treat == .star && k != 11 && k != 10 && r.starRate>=rate
            if free {
                let seconds=max(1.15,1.32-Double(r.count/12)*0.04)
                let star=at+future*(seconds+Double.random(in:-0.04...0.07))
                let y=Double.random(in:r.freeStars%2==0 ? 51...55:71...76)
                r.prizes.append(TrackPrize(kind:.star,x:star,height:y,free:true))
                r.next=star+future*(seconds+Double.random(in:-0.02...0.10))
                r.freeStars+=1
            } else {
                r.prizes.append(TrackPrize(kind:treat,x:at,height:62,free:false))
                let pause=treat == .spring ? 1.47:gap+Double.random(in:-0.07...0.12)
                r.next=at+future*pause
            }
        }
        r.obstacles.removeAll{$0.center(r.distance)+r.origin(w) < -45}
        for i in r.obstacles.indices {
            let obstacle=r.obstacles[i],dx=obstacle.center(r.distance)
            if obstacle.passed || obstacle.struck {continue}
            if abs(dx)<obstacle.reach && r.lift<obstacle.height(time)-2 {
                r.obstacles[i].struck=true;r.passed+=1;r.crumbs=time
                lose(lives==1 ? "橘猫抱住了姜饼人":"小心，橘猫追上来啦",1.4)
                if lives==0 {return}
            }
            if dx < -obstacle.reach {
                r.obstacles[i].passed=true;r.cleared+=1;r.passed+=1
            }
        }
        r.prizes.removeAll{$0.center(r.distance)+r.origin(w) < -30}
        for i in r.prizes.indices where !r.prizes[i].collected {
            let prize=r.prizes[i],dx=prize.center(r.distance)
            if dx < -16 {continue}
            guard abs(dx)<=16,r.lift>0,r.lift+40>=prize.height,r.lift<=prize.height+10 else {continue}
            r.prizes[i].collected=true;r.stars+=1;streak+=1;cue("Tink")
            switch prize.kind {
            case .wings:r.wings=3;notice="小翅膀 · 可二段跳 3 次"
            case .milk:lives=min(3,lives+1);notice="热牛奶 · 恢复爱心"
            case .bell:r.catDelay=time;notice="铃铛引开了橘猫"
            case .spring:r.boost=time;r.startJump(time,169);notice="糖果弹跳！"
            case .star:continue
            }
            good=true;flash=time
        }
        points=endless ? r.cleared*90+r.stars*35:(r.cleared*4+r.stars)*1000/60
        if !endless && r.passed>=12 {
            feedback(true,"钻进礼物袋啦！");finish(1.48)
        } else if r.passed>=stage*4 {next()}
    }
}

final class IceGame {
    var anchor:Double?,charging:Double?,launched:Double?,stopped:Double?
    var power=0.0,travel=0.0,window=0.0,stopTarget=0.0
    var shots=0,bulls=0,grade=0
    var goal=Double.random(in:0.43...0.77),wind=0.0,drag=1.0,motion=0.0
    var aiming:Bool {anchor != nil || charging != nil}
    func start(_ w:Double)->Double {min(w*0.32,143)}
    func draw(_ w:Double)->Double {start(w)-20}
    func span(_ w:Double)->Double {w-start(w)-32}
    func radius(_ w:Double)->Double {min(79,max(30,span(w)*0.135))*max(0.57,1-Double(shots-(stopped==nil ? 0:1))*0.032)}
    func target(_ t:Double)->Double {goal+motion*sin(t*1.6)}
    func reach(_ amount:Double)->Double {1.25*amount*amount/(drag-wind)}
    func launch(_ time:Double) {
        launched=time;travel=reach(power)
        window=0.27+1.54*power/(drag-wind)
    }
    func pos(_ time:Double)->Double {
        guard let start=launched else {return 0}
        let u=limit((time-start)/window)
        return travel*u*(2-u)
    }
    // Solve the sliding parabola at the actual end of the ice. The last
    // 32 pt between the scoring scale and the edge still support the penguin.
    func exitTime(_ w:Double)->Double? {
        guard let at=launched else {return nil}
        let distance=span(w)*travel, edge=w-start(w)
        guard distance>edge else {return nil}
        return at+window*(1-sqrt(1-edge/distance))
    }
    func flight(_ time:Double,_ w:Double)->(x:Double,y:Double,angle:Double,alpha:Double)? {
        guard let at=exitTime(w),time>=at,let launch=launched else {return nil}
        let v=2*travel*span(w)*(1-(at-launch)/window)/window
        let u=time-at
        let dx=18*(1-exp(-u*max(62,v)/18))
        return (w+dx,405*u*u,1.82*ease(u/0.49),1-ease((u-0.31)/0.14))
    }
    func prepare(_ endless:Bool) {
        anchor=nil;charging=nil;launched=nil;stopped=nil;power=0;travel=0
        let prior=goal
        repeat {goal=Double.random(in:0.36...0.77)} while abs(goal-prior)<0.145
        if endless {
            if shots>=3 {drag=[1.12,0.88,1.0][shots%3]}
            if shots>=5 {wind=shots%2==0 ? 0.09:-0.09}
            if shots>=8 {motion=0.075}
        }
    }
}
extension GameRound {
    func slide(_ w:Double) {
        let f=ice
        if let start=f.charging {
            f.power=1-abs(2*phase((time-start)/2.76)-1)
        }
        guard let at=f.launched else {return}
        if let stopped=f.stopped {
            if time-stopped>=1.4 {f.prepare(endless);next()}
            return
        }
        if let edge=f.exitTime(w) {
            guard time>=edge+0.48 else {return}
            f.stopped=time;f.shots+=1;f.grade=0;streak=0;f.stopTarget=f.target(time)
            lose("哎呀，滑出冰面啦！",1.4)
            if !endless && f.shots==5 {finish(1.45)}
            return
        }
        guard time-at>=f.window else {return}
        f.stopTarget=f.target(time)
        let error=abs(f.travel-f.stopTarget)*f.span(w)/f.radius(w)
        f.stopped=time;f.shots+=1
        f.grade=error<0.18 ? 3:error<0.58 ? 2:error<=1 ? 1:0
        if f.grade==3 {f.bulls+=1;streak+=1} else {streak=0}
        if f.grade==0 {lose(f.travel>f.stopTarget ? "太远啦，轻一点":"差一点，再用力些",1.5)}
        else {
            points+=[0,80,140,200][f.grade]+(endless ? min(60,max(0,streak-1)*15):0)
            feedback(true,["","擦边入圈","很接近了","正中靶心！"][f.grade])
        }
        if !endless && f.shots==5 {finish(1.55)}
    }
}
