import Foundation
import CoreGraphics

// Distances are in character heights above the snow. Rendering and picking
// evaluate the same choreography, including when the Dock is resized.
final class PlayerPose {
    let friend:Friend
    var x:Double, y=0.0, face:Double, tilt=0.0, bend=0.0, wave=0.0
    var travel=0.0, speed=0.0, scale=1.0, slide=false, train=false, asleep=false
    init(_ f:Friend,_ x:Double,_ face:Double) {friend=f;self.x=x;self.face=face}
    func walk(_ distance:Double,_ p:Double) {
        let u=limit(p),amount=distance*ease(u)
        x+=amount;travel+=abs(amount)
        if u>0 && u<1 {face=distance<0 ? -1:1;speed=sin(.pi*u)}
    }
}
struct StageProp {
    let key:String,x:Double,y:Double,size:Double,angle:Double,front:Bool
    var touch=false
}
struct StageLine {
    let from:CGPoint,to:CGPoint,control:CGPoint,color:Int,weight:Double
}
final class TownStage {
    let scale:Double,mid:Double,episode:Episode
    let first:PlayerPose,second:PlayerPose?
    let u:Double,t:Double,help:Double
    var items=[StageProp](),lines=[StageLine]()
    var actors:[PlayerPose] {[first,second].compactMap{$0}}
    init(_ s:Story,_ e:Episode) {
        episode=e;u=e.u;t=e.age
        help=e.helpedAt.map{ease((e.age-$0)/0.32)} ?? 0
        if case .snack(let f,_)=e.kind {
            let q=s.habitatFrame(f,other:f==s.second)
            scale=q.h
            mid=q.x
        } else {
            let lane=s.lane(shared:true)
            scale=min(56,max(28,s.opts.size*1.14),lane.width/7.6)
            mid=(lane.left+lane.right)/2
        }
        first=PlayerPose(e.lead,-1.25,1)
        second=e.partner.map{PlayerPose($0,1.25,-1)}
        first.wave=sin(.pi*ramp(0.56,0.86))
        second?.bend=0.34*sin(.pi*ramp(0.23,0.45))
        switch e.kind {
        case .tale(let id):
            switch id.group {
            case 0:solo(id)
            case 1:duo(id)
            default:wonder(id)
            }
        case .play(let f):activity(f)
        case .snack(let f,let snack):meal(snack,s.habitatFrame(f,other:s.second==f))
        case .routine(let slot):routine(slot)
        }
    }
    func world(_ p:CGPoint)->CGPoint {point(max(-3,min(3,(p.x-mid)/scale)),max(0.2,min(2.2,-p.y/scale)))}
    func location(_ item:StageProp)->CGPoint {point(mid+item.x*scale,-item.y*scale)}
    func hit(_ p:CGPoint)->Bool {
        guard p.y < -3 else {return false}
        return items.contains {item in
            guard item.touch else {return false}
            let at=location(item)
            return hypot(at.x-p.x,at.y-p.y)<max(8,item.size*scale*0.55)
        }
    }
    func ramp(_ start:Double,_ end:Double)->Double {ease((u-start)/(end-start))}
    func jump(_ start:Double,_ end:Double)->Double {let k=limit((u-start)/(end-start));return 4*k*(1-k)}
    func prop(_ key:String,_ x:Double,_ y:Double,_ size:Double=0.48,_ angle:Double=0, tap:Bool=false,back:Bool=false) {
        guard size>0.01 else {return}
        var p=point(x,y)
        let target=tap && u<0.79
        if target {
            if let hand=episode.hand {p=hand}
            else if let old=episode.released {
                let v=ease((t-episode.releasedAt)/0.45)
                p=point(old.x+(x-old.x)*v,old.y+(y-old.y)*v)
            }
        }
        items.append(StageProp(key:key,x:p.x,y:p.y,size:size,angle:angle,front:!back,touch:target))
    }
    func line(_ x:Double,_ y:Double,_ x2:Double,_ y2:Double,_ dy:Double=0,_ color:Int=0x973c30,_ width:Double=0.045) {
        lines.append(StageLine(from:point(x,y),to:point(x2,y2),control:point((x+x2)/2,(y+y2)/2+dy),color:color,weight:width))
    }
    func sparkle(_ x:Double,_ y:Double,_ start:Double,_ count:Int=7) {
        let k=ramp(start,start+0.27)
        for i in 0..<count {
            let a=Double(i)*tau/Double(count)
            prop("glint",x+cos(a)*k,y+sin(a)*k*0.65,0.14*sin(.pi*k))
        }
    }
    func meal(_ food:WinterSnack,_ q:HabitatFrame) {
        // Step toward the open side of this visitor's lane, then settle back
        // onto the original mark before the daily animation resumes.
        let a=first,k=ramp(0.48,0.8)
        let d=mid-q.lane.left<q.lane.right-mid ? 1.0 : -1.0
        a.x=0;a.face=d;a.wave=0
        a.y=(q.life?.y ?? 0)/scale
        a.walk(d*0.54,(u-0.13)/0.3)
        a.walk(-d*0.54,(u-0.82)/0.17)
        a.bend=jump(0.4,0.84)*(0.67+0.14*sin(17*t))
        let fall=limit((u-0.02)/0.18)
        let y=a.y+0.22+1.1*(1-fall*fall)+0.08*jump(0.2,0.27)+0.19*k
        prop(food.name=="松果" ? "cone":food.icon,d*(1.16-0.36*k),y,0.46*(1-k),sin(k*6)*0.23)
        if a.friend == .squirrel {prop("cone",a.x-d*0.3,a.y+0.4-0.25*k,0.3*k)}
        prop("heart",a.x,a.y+1.1+0.4*k,0.32*jump(0.62,1))
    }
    func routine(_ slot:TownHour) {
        let a=first,b=second
        if b==nil {a.x = -0.5}
        let k=jump(0.16,0.84)
        for v in actors {
            v.bend=k*0.35;v.wave=k
            switch slot {
            case .dawn:v.y=0.22*jump(0.33,0.54);prop("🥐",v.x+v.face*0.4,0.2+k*0.32,0.36)
            case .lunch:prop("🍱",v.x*(1-k*0.69),0.28,0.48)
            case .tea:prop("☕",v.x+v.face*0.4,0.33+k*0.21);prop("puff",v.x+v.face*0.46,0.85+phase(t)*0.32,0.26*(1-phase(t)))
            case .dusk:prop("🏮",v.x+v.face*0.57,0.68,0.48,sin(t*4)*0.2);prop("glint",v.x+v.face*0.57,0.71,0.24*k)
            case .bed:v.asleep=u>0.44;prop("hat",v.x,0.95-0.38*ramp(0.3,0.55),0.45);prop("💤",v.x+0.55,1.1,0.36*k)
            case .night:v.walk(v.face*0.72,u);prop("🕯️",v.x+v.face*0.45,0.43,0.4);prop("star",v.x,1.65,0.24*k)
            }
        }
    }
    func activity(_ f:Friend) {
        let a=first
        let k=max(ramp(0.54,0.82),help*ramp(0.14,0.48))
        a.bend=0.6*sin(.pi*k);a.wave=k
        switch f {
        case .santa:
            prop("sack",-0.45,0.4,0.84)
            prop("parcel",1.4-1.85*k,0.23+0.3*k+sin(.pi*k),0.46*(1-k*0.9),tap:true)
            prop("bow",-0.46,0.71,0.4*k);sparkle(-0.45,0.85,0.71)
        case .deer:
            prop("tree",1.4,0.77,1.58,back:true)
            prop("🍎",1.16-2*k,1.04-0.53*k,0.42*(1-ramp(0.8,0.95)),tap:true)
            a.bend=0.4*k;prop("heart",a.x,1.35,0.3*jump(0.68,1))
        case .express:
            a.train=true;a.x = -1.7
            a.walk(3.15,k*2);a.walk(-3.15,k*2-1)
            prop(k>0 ? "🟢":"🔴",2.2,0.9,0.36,tap:true);line(2.2,0,2.2,0.83)
        case .penguin:fish(.boot)
        case .squirrel:
            prop("🪵",-1.93,0.37,0.8)
            for i in 0...2 {
                let n=Double(i),p=ease((k-n*0.2)/0.6)
                prop("cone",0.28+n*0.58-(2+n*0.58)*p,0.2+sin(.pi*p)*0.62,0.42-p*0.18,p*5,tap:i==2)
            }
        case .rabbit:
            prop("snowman",0.75,0.54,1.08)
            prop("hat",1.8-k,0.25+0.8*k+sin(.pi*k),0.57,0.28*(1-k),tap:true)
            a.walk(1.2,k);a.y=0.22*jump(0.74,0.91)
        case .ginger:
            prop("tree",0.78,0.84,1.68,back:true)
            prop("🍬",-0.57+1.28*k,0.27+0.75*k+0.45*sin(.pi*k),0.48,k*1.2,tap:true)
            for i in 0...4 {let n=Double(i);prop("glint",0.8+cos(3*n)*0.38,0.36+n*0.22,0.16*ease(5*k-n))}
        case .kitten:
            let x=1.1+sin(4*t)*0.77
            prop("yarn",x,0.24,0.5,t*4,tap:true)
            let goal=items.last!.x, lunge=episode.highlighted ? 1.0:k
            a.face=goal<a.x ? -1:1;a.bend=0.62*(1-lunge)
            a.walk((goal-a.x-a.face*0.39)*0.85,lunge)
            a.y=sin(.pi*lunge)*0.52
        case .robin:break
        }
    }
    func fish(_ id:Secret) {
        let a=first
        let k=ramp(0.22,0.42),pull=max(ramp(0.44,0.69),help*ramp(0.23,0.54))
        let drag=id == .bigFish
        a.bend=0.79*k*(1-pull);a.tilt = -0.25*sin(.pi*pull)
        if drag {a.slide=pull>0.1;a.walk(2.69,pull)}
        let x=drag ? a.x+1.02 : 0.9
        let y=0.25+0.04*sin(11*t)-0.05*k+0.16*pull
        line(a.x+0.16,0.54,x-0.3,1.28-0.55*k+0.83*pull,0.62*k,0x90482b,0.06)
        line(x-0.3,1.28-0.55*k+0.83*pull,x,y,0,0x577794,0.022)
        prop("bob",x,y,0.31,tap:true)
        if let at=episode.helpedAt {prop("ripple",x,y,1.38*jump(at/episode.kind.length,at/episode.kind.length+0.12))}
        if id == .boot {prop("🪣",a.x-0.62,0.24,0.48,back:true)}
        if pull>0 {
            let loot=id == .starFish ? "star":drag ? "🐟":"🥾"
            let settle=id == .boot ? ramp(0.81,0.95):0
            let target=a.x+0.48*help-(0.25+0.48*help)*settle
            let height=drag ? 0.32:(1.1-0.58*help)*(1-settle)+0.28*settle
            if id == .boot {
                a.bend+=0.4*jump(0.74,0.93)
                for i in 0...3 {
                    let n=Double(i),splash=jump(0.41+n*0.019,0.69+n*0.019)
                    prop("💧",x+(n-1.5)*0.22*splash,0.15+0.6*splash,0.14*splash)
                }
            }
            prop(loot,drag ? x:x+(target-x)*pull,0.15+(height-0.15)*pull+sin(.pi*pull),0.62*ease(pull*5),pull*(drag ? 0:3.14-1.6*help))
            if id == .boot {prop("🐟",target+0.51,0.26+0.35*jump(0.69,0.87),0.4*help*ramp(0.68,0.8))}
            if !drag {sparkle(x,0.46,0.44)}
            if id == .starFish {prop("glint",a.x,1.18,0.55*pull)}
        }
    }
    func solo(_ id:Secret) {
        let a=first,k=ramp(0.26,0.74),bounce=jump(0.36,0.64)
        let act=max(k,help*ramp(0.18,0.47))
        a.bend=0.48*bounce
        switch id {
        case .leak:
            a.walk(1.75,(u-0.05)/0.36)
            prop("sack",a.x-0.47,0.46,0.85,k*0.22)
            for n in 0...2 {
                let d=Double(n),drop=ramp(0.11+0.07*d,0.27+0.07*d),gather=max(ramp(0.58,0.83),help*ramp(0.4,0.66))
                let x = -1.66+0.49*d
                prop("parcel",x*(1-gather),0.55-drop*0.35+sin(.pi*gather)*0.88,0.39*drop*(1-gather),d*0.3,tap:n==0)
            }
            prop(episode.helped ? "bow":"🧣",-0.02,0.76,0.47*ramp(0.68,0.83))
        case .list:
            a.x = -0.68;let l=1.96*jump(0.05,1)*(1-help*0.64)
            prop("📜",a.x+0.39,0.52,0.66,tap:true)
            for i in 0...7 {let v=Double(i)*0.25;prop("paper",v,0.12,0.31*ease((l-v)*5))}
            prop("🎅",1.9,0.49,0.43*bounce)
        case .chimney:
            prop("🧱",0,0.56,1.2,back:true);a.walk(0.67,k)
            prop("parcel",0,1.28+0.55*bounce+0.45*help,0.57,0.18*sin(t*8),tap:true)
            prop("hat",-0.57+1.5*k,0.95+1.1*bounce,0.46,t*2)
        case .crumbs:
            a.x=0;prop("🍪",0.52-0.28*k,0.39+0.3*k,0.46-0.31*k,tap:true);prop("heart",-0.5,1.3,0.31*help)
            for i in 0...5 {let n=Double(i);prop("crumb",0.2+sin(n*5)*0.14,0.58+cos(n)*0.09,0.08*k)}
        case .butterfly:
            a.x = -0.45;a.bend=0.36*jump(0.61,0.74)
            let fly=ramp(0.62,0.9)*(1-help)
            prop("🦋",2.2-1.36*ramp(0.04,0.39)+fly-0.93*help,1.65-ramp(0.02,0.4)+fly+0.4*help,0.39+0.07*sin(17*t),sin(t*5)*0.35,tap:true)
        case .antlers:
            a.x=0;a.face=u<0.52 ? 1:-1;prop("star",0.56,1.17,0.32+help*0.14,tap:true)
            for i in 0...5 {let n=Double(i);prop("glint",a.face*(0.06+n*0.12),0.9+0.11*sin(n),0.13*ease(act*6-n))}
        case .sneeze:
            a.x=0;a.tilt=0.19*sin(20*t)*bounce;prop("snow",0.28,1.11+help,0.38,tap:true)
            for i in 0...10 {let n=Double(i),z=ramp(0.32+n*0.017,0.58+n*0.017);prop("snow",sin(n*1.4)*(0.56+ramp(0.78,0.94)),1.8-z*1.54,0.55*z)}
        case .shadow:
            a.walk(2.1,k);prop("shadow",a.x+0.92,0.19,1.02-0.3*k,tap:true,back:true);a.y=(0.18+help*0.21)*jump(0.72,0.87)
        case .steam:
            a.train=true;prop("bell",a.x+0.5,1,0.36,tap:true)
            for i in 0...16 {
                let v=Double(i)*tau/16
                let r=0.55*sin(v)*sin(v)*sin(v)
                prop("puff",a.x+0.44+r,1.42+0.4*cos(v)-0.18*cos(v*2)+0.24*k,0.19*ease(k*15-Double(i)*0.4)*(i>8 ? help:1))
            }
        case .cargo:
            a.train=true;a.x=0.4;a.walk(1.48,k)
            for i in 0...4 {let n=Double(i);prop("parcel",a.x-1.1-0.32*n,0.3+0.62*jump(0.22+n*0.05,0.55+n*0.05),0.44,k*6+help*n,tap:i==3)}
        case .roadblock:
            a.train=true;a.walk(2.15,ramp(0.45,0.96));prop("snowman",0.34+act*1.96,0.38+bounce,0.78,act*0.21,tap:true)
        case .cocoa:
            prop("engine",1.16,0.5,1,back:true);prop("☕",-0.5,0.39,0.59)
            prop("fan",0.31,0.63,0.54,t*(11+help*12),tap:true)
            for i in 0...3 {let z=phase(t*0.72+Double(i)/4);prop("puff",-0.51-z*k,0.72+z*0.53,0.3*(1-z))}
        case .boot,.bigFish,.starFish:fish(id)
        case .spin:
            a.walk(2.4,k);a.tilt=sin(k*19)*0.36;a.y=bounce*(0.27+0.32*help)
            prop("star",1.48,0.36+0.75*help,0.32,tap:true)
            a.face=cos(k*19)>0 ? 1:-1;a.bend=jump(0.75,0.96)
        case .avalanche:
            a.x=0
            for i in 0...9 {
                let n=Double(i),z=ramp(0.2+n*0.013,0.61+n*0.013)
                prop("cone",-1.38*(1-z)+sin(n*11)*(0.5+help)+0.2*sin(n),0.22+(1-z)*n*0.12+z*abs(cos(n))*0.35,0.45,z*n,tap:i==3)
            }
            prop("🌰",0.45,0.64,0.36*act*help)
        case .lost:
            a.walk(2.42,(u-0.08)/0.36);a.walk(-2.42,(u-0.55)/0.34)
            for n in 0...5 {prop("🐾",Double(n)*0.43-1.18,0.18,0.24,1.57,tap:n==3,back:true)}
            prop("cone",-1.9,0.16,0.42*max(help,ramp(0.72,0.92)))
        case .giant:
            a.walk(2.36,k);a.y=1.03*jump(0.19,0.87)
            prop("cone",a.x+1.1-a.y,0.58,1.14,act*5,tap:true)
        case .powder:
            a.x=0;prop("tree",-0.86,0.98,1.96,0.11*sin(11*t)*bounce,back:true)
            prop("snow",0,1.86-1.32*ramp(0.25,0.43),1.04*jump(0.05,0.92)*(1-0.61*help),tap:true);sparkle(0,0.66,0.68)
        case .wink:
            a.wave=help*jump(0.52,0.91);a.y=help*0.31*bounce
            prop("snowman",0.48,0.58,1.16,0.14*sin(t*5)*k)
            prop("hat",0.48,1.17+0.22*bounce,0.46,0.24*sin(t*4),tap:true)
            line(0.81,0.5,1.18,0.69+0.23*sin(t*8))
        case .twin:
            a.y=0.31*bounce;prop("snow",0.58,0.34,0.62,tap:true);a.wave=help
            for d in [-1.0,1.0] {prop("ear",0.58+d*0.14,0.69+0.1*bounce,0.6*k,0.32*d+0.23*sin(t*4))}
            for d in [-1.0,1.0] {prop("eye",0.58+d*0.11,0.41,0.06*k)}
        case .bite:
            prop("carrot",0.08,0.41,0.68-0.29*k,0.41,tap:true)
            let target=items.last!.x
            a.x = -0.43;a.face=target<a.x ? -1:1
            a.walk((target-a.face*0.51-a.x)*help,help)
            a.y=0.24*sin(.pi*help)
            prop("💭",0.62,1.31,0.64*jump(0.47,1));prop("crumb",0.31,0.12,0.09*k)
        case .tunnel:
            a.x = -1.23+2.46*ramp(0.34,0.57);a.y = -1.08*(ramp(0.16,0.33)-ramp(0.58,0.79))
            for x in [-1.23,1.23] {prop("shadow",x,0.19,0.96,tap:x>0,back:true)}
            prop("ear",1.23,0.35,0.5*help*jump(0.2,0.7))
        case .button:
            a.walk(1.25,k);let catchUp=max(ramp(0.47,0.83),help)
            prop("🍬",a.x+0.19+1.35*jump(0.06,0.76)-help*0.14,0.18+0.33*(1-k+catchUp),0.31,k*8,tap:true)
        case .icing:
            prop("🧁",-0.53,0.53,0.49,0.9*act,tap:true)
            for i in 0...4 {prop("puff",a.x-0.16+Double(i)*0.084,0.59-0.09*sin(Double(i)*0.8),0.22*act)}
        case .skis:
            a.walk(2.65,k);a.y=bounce*(0.3+help*0.38)
            for d in [-1.0,1.0] {prop("cane",a.x+d*0.42,0.36+a.y,0.76,0.44*sin(10*t),tap:d>0)}
        case .dip:
            a.walk(1.42,k);a.tilt=0.59*bounce*(1-help)
            prop("☕",0.77,0.35,0.7,tap:true);prop("puff",0.56-0.52*phase(t),0.87+0.39*phase(t),0.32*(1-phase(t)))
        case .spot:
            let x=0.49+0.8*sin(3*t),p=jump(0.36,0.74)
            prop("glint",x-(1-help)*ramp(0.61,0.86)*1.42,0.33+0.17*sin(5*t),0.26,tap:true)
            a.walk(1.18+0.48*help,k);a.y=p*0.44
            a.bend=jump(0.19,0.39)*0.94+0.64*jump(0.73,0.96)
            a.wave=jump(0.71,0.98);a.tilt=0.18*sin(t*11)*a.wave
            if help<0.5 && u>0.71 {a.face = -1}
            prop("cushion",0.54,0.1,1.03,back:true)
        case .tail:
            a.x=0;a.face=u<0.39 ? 1:-1;prop("tail",-0.54,0.35,0.45,sin(t*5),tap:true);a.y=(0.52+help*0.22)*jump(0.36,0.57);a.bend=ramp(0.64,0.88)
        case .eyes:
            a.x=0;a.scale=1-ramp(0.14,0.38);prop("📦",0,0.48,1.04,0.11*help*sin(t*6),tap:true)
            prop("shadow",0,0.55,0.71*k)
            for d in [-1.0,1.0] {prop("glint",0.13*d,0.55,0.13*k)}
            prop("🐾",0.36,0.75,0.36*jump(0.62,0.96))
        case .yarn:
            a.walk(2.11,k);a.y=0.29*bounce
            prop("yarn",a.x+0.69,0.22+k*0.21,0.44+0.52*act,k*11,tap:true)
            line(-1.7,0.02,a.x+0.6,0.27)
            prop("bow",a.x+0.11,0.42,0.53*max(help,ramp(0.69,0.9)))
        default:break
        }
    }
}

extension TownStage {
    func duo(_ id:Secret) {
        guard let b=second else {return}
        let a=first, k=ramp(0.26,0.71), fly=sin(.pi*k),bounce=jump(0.28,0.56)
        let v=max(k,help*ramp(0.13,0.49)),arc=sin(.pi*v)
        let left = -0.84,right=0.84
        a.bend=0.38*bounce;b.wave=0.6*fly
        switch id {
        case .cap:
            prop("hat",b.x-2.5*v,1.01+arc*0.94,0.48,0.27*sin(12*t),tap:true)
            b.bend=0.6*arc;prop("bell",b.x-2.5*v+0.22,1.07+arc*0.94,0.2*help,t*5)
        case .ribbon:
            a.walk(0.52,k);b.walk(-0.52,k)
            line(a.x,0.51,b.x,0.51,-0.72*(1-v))
            prop("bow",0,0.45,0.27+0.51*v,0.26*arc,tap:true)
        case .wetLetter:
            line(b.x,0.5,0.38,1.3,0.27);line(0.38,1.3,0.33,0.29+k*0.62)
            prop("letter",0.34-1.18*v,0.29+0.34*v+arc*0.66,0.68,0.16*sin(t*8),tap:true)
            prop("🐟",left,0.65,0.28*ramp(0.69,0.86));prop("💧",0.22,0.52-bounce*0.39,0.23*bounce)
        case .wreath:
            b.walk(-1.41,k);b.y=0.43*bounce
            prop("sack",0,0.37,0.78,tap:true)
            for i in 0..<9 {let n=Double(i)*tau/9;prop("cone",left+0.32*cos(n),0.49+0.33*sin(n)+0.48*v,0.24*v,n)}
            b.wave=help
        case .gloves:
            b.walk(-1.47,k);b.y=0.28*arc
            for d in [-1.0,1.0] {
                let h=d<0 ? help:0
                prop("🧤",b.x+d*0.13-0.61*h,0.88+b.y-0.28*h,0.36,d*0.34,tap:d<0)
            }
        case .biscuit:
            a.walk(1.1,k);b.x=0.04;b.walk(1.42,v);b.y=0.58*arc
            prop("🍪",b.x-0.29-1.12*v,0.28+0.48*arc,0.47,k*5,tap:true)
        case .bagCat:
            b.x=0.24;b.scale=0.82*v;b.y=0.39*arc; b.walk(0.89,v)
            prop("sack",0,0.49,1,tap:true);prop("🐾",0.15,0.88+0.1*sin(t*6),0.35*(1-v))
            a.walk(0.62,k)
        case .whistle:
            b.train=true;prop("bell",right,0.96,0.33,tap:true)
            for d in [-1.0,1.0] {let z=d<0 ? k:v;prop("puff",d*(1-z),0.78+z*0.83,0.28+0.34*z)}
            sparkle(0,1.53,0.63)
        case .tow:
            b.slide=true;a.x = -0.6;a.walk(-1.46,v);b.walk(-1.46,v)
            line(a.x+0.27,0.56,b.x-0.27,0.29,-0.24*(1-v))
            prop("🧣",b.x-0.91,0.41,0.47,1.23,tap:true)
        case .fare:
            a.walk(1.16,ramp(0.51,0.86));b.x=1.28-2.47*v+a.x+1.25;b.y=v*0.75+arc*0.8
            b.scale=1-0.29*v;prop("cone",b.x-0.34+0.6*help,b.y+0.4-0.94*ramp(0.73,0.9),0.32,tap:true)
        case .tracks:
            for i in 0..<16 {
                let n=Double(i)*tau/16
                prop("🐾",0.79*sin(n)*sin(n)*sin(n),0.65+0.49*cos(n)-0.21*cos(2*n),0.2*ease(v*16-Double(i)),n)
            }
            prop("heart",0,0.62,0.36,tap:true);b.y=0.31*bounce
        case .candyHorns:
            a.bend=0.66*fly;b.tilt=0.23*sin(5*t)
            for d in [-1.0,1.0] {prop("cane",b.x+d*0.29,1.04,0.67,d*(0.33+help)+b.tilt,tap:d<0)}
        case .pounce:
            a.face = -1;a.walk(-0.7,v);b.walk(-1.71,v);b.y=0.44*arc
            prop("tail",a.x+0.46,0.41+0.12*sin(12*t),0.42,sin(9*t),tap:true)
        case .fridge:
            b.walk(-1.24,v);b.scale=1-0.68*v;b.y=0.39*v+0.4*arc
            prop("🧊",0,0.42,0.96,0.12*help*sin(t*11),tap:true,back:true)
            prop("❄️",0.44,1.08,0.34*jump(0.68,0.93))
        case .wagon:
            a.train=true;b.walk(-0.46,k)
            prop("📦",0.15,0.34,0.68,tap:true)
            for i in 0...2 {let z=phase(t/2+Double(i)/3);prop("cone",0.66-z*(1.37-help*0.88),0.8-z*0.54+sin(z*6)*0.13,0.3,z*6)}
        case .lamp:
            prop("lamp",left,0.43,0.51,tap:true)
            b.x=0.23;b.y=0.13*fly
            for d in [-1.0,1.0] {prop("ear",1.64+d*0.24,0.96,1.52-0.71*help,d*0.24+0.12*sin(3*t),back:true)}
        case .wheel:
            a.train=true;a.walk(0.75,k);b.walk(-0.44,k)
            prop("🍪",a.x+0.36,0.24,0.52,k*7+t*help,tap:true);sparkle(a.x+0.36,0.39,0.56)
        case .roof:
            a.train=true;a.walk(1.85,ramp(0.48,0.94));b.asleep=u<0.51
            let on=max(ramp(0.09,0.34),help)
            b.x=a.x+2.46*(1-on);b.y=0.92*on+0.66*jump(0.09,0.34)+0.24*jump(0.48,0.61)
            b.scale=0.71;prop("puff",a.x+0.44,1.07+0.6*phase(t),0.32*(1-phase(t)),tap:true)
        case .swap:
            prop("🐟",left+1.68*v,0.36+0.89*arc,0.47,arc,tap:true)
            prop("cone",right-1.68*v,0.41+0.19*arc,0.45,v*6)
        case .snowFight:
            for d in [-1.0,1.0] {prop("snow",d*0.88*(1-k),0.42+k*0.56+fly*(d<0 ? 0.58+0.39*help:0.58),0.36*(1-ramp(0.66,0.74)),tap:d<0)}
            sparkle(0,1.12,0.65,13);a.y=0.16*bounce;b.y=0.18*bounce
        case .candyRod:
            prop("cane",-0.38,0.89,1.23,0.77-v,tap:true)
            line(0,1.36,0.29,0.21+0.64*v)
            for i in 0...3 {let n=Double(i);prop("🍬",0.29,0.2+v*(0.76-n*0.2),0.23*v)}
        case .thief:
            b.walk(-0.78,k);b.bend=0.62*bounce
            prop("🪣",0,0.36,0.67,tap:true)
            prop("🐟",left+1.14*v,0.44+0.56*arc,0.47,arc*2)
            a.wave=help;b.wave=jump(0.62,0.94)
        case .pantry:
            prop("🪵",0,0.37,0.8,tap:true,back:true)
            for d in [-1.0,1.0] {prop(d<0 ? "cone":"carrot",d*(0.91-1.82*k+0.7*help),0.27+fly*(0.51+d*0.33),0.42)}
        case .nut:
            prop("🧁",0.43,0.68,0.54,-0.45*v,tap:true);prop("🌰",-0.26,0.29,0.51*v)
            prop("🍬",-0.63,0.62-0.49*k,0.26);a.walk(0.51,v)
        case .scarf:
            line(left,0.44,right,0.39,-0.56*(1-k))
            prop("yarn",0.62*sin(t*3),0.31,0.49,t*5,tap:true)
            prop("🧣",a.x+0.28,0.45,0.48*v);prop("🧣",b.x-0.34,0.42,0.48*help)
        case .shoulders:
            prop("snowman",0,0.52,1.08,back:true);b.x=1.25*(1-k)-help*ramp(0.65,0.9)
            b.y=0.76*k+0.69*fly-0.76*help*ramp(0.65,0.9);b.scale=0.68
            prop("hat",0,1.1,0.46,tap:true);a.y=0.27*bounce
        case .shareBox:
            a.walk(1.04,k);b.walk(-1.04,k)
            a.x+=0.44*help;b.x-=0.44*help;a.y=0.46*fly;b.y=0.61*fly
            prop("📦",0,0.35,0.86,tap:true)
        case .bow:
            b.walk(-0.69,k);b.y=0.26*fly
            line(left,0.56,b.x,0.44,-0.41*sin(t*4))
            prop("bow",left+(b.x-left-0.12)*k,0.51+0.45*fly,0.51,help*0.47,tap:true)
        default:break
        }
        if episode.helped {sparkle(0,1.21,0.72)}
    }

    func wonder(_ id:Secret) {
        first.x = -2.1;second?.x=2.1
        for a in actors {a.wave=jump(0.18,0.88);a.tilt = -a.face*0.14*a.wave}
        let k=ramp(0.12,0.84)
        switch id {
        case .aurora:
            for i in 0..<33 {
                let n=Double(i),x=n*0.2-3.2,y=1.55+0.26*sin(n*0.32+t)
                line(x,y,x+0.17,y+0.48+0.26*cos(n*0.51-t),0.1,i<16 ? 0x6cffdf:0xb3a4ff,0.23)
            }
        case .meteors:
            for i in 0...4 {
                let n=Double(i),z=phase(t*0.32+n*0.2)
                let x=3.3-6*z,y=2.27-1.1*z+0.19*sin(n)
                line(x,y,x+0.42,y+0.11,0,0xffedb8,0.036);prop("star",x,y,0.19*sin(.pi*z))
            }
            prop("star",0,0.24,0.4,tap:true)
            if episode.helped {for i in 0...5 {let n=Double(i);line(-1+n*0.36,1+sin(n)*0.35,-0.64+n*0.36,1+sin(n+1)*0.35,0,0xffeecc,0.03)}}
        case .whale:
            let x=2.6-5.2*k,y=1.69+0.22*sin(2*t)
            prop("whale",x,y,1.08,0.11*cos(t))
            for n in 0...6 {let d=Double(n);prop("glint",x+0.87+d*0.25,y+0.21*sin(t*3+d),0.17-d*0.019)}
        case .gold:
            let open=max(help,ramp(0.51,0.65))
            prop("parcel",0,0.46+1.63*(1-ramp(0.04,0.36)),0.89,tap:true)
            prop("bow",0,0.79+open*0.89,0.58*jump(0.25,0.81),open*5)
            for i in 0...6 {let d=Double(i)-3;prop("star",d*0.48*open,0.57+open*(1.2-0.26*abs(d)),0.31*open,t)}
        case .footprints:
            for i in 0...7 {let n=Double(i);prop("🐾",-1.45+0.36*n,0.17+0.08*cos(n*3),0.28*ease(k*10-n),1.4,tap:i==7)}
            prop("🦔",1.22,0.32,0.56*max(help,ramp(0.67,0.83)),0.19*help)
        case .fireworks:
            for i in 0...2 {let n=Double(i);sparkle(n*1.74-1.74,1.65,0.13+0.22*n,15)}
        case .nightTrain:
            for i in 0...3 {
                let n=Double(i),x = -3.9+10.8*k-n*0.98
                prop(i==0 && !actors.contains(where:{$0.friend == .express}) ? "engine":"wagon",x,1.44,0.81,back:true)
                prop("star",x,1.96,0.37,0.28*sin(t*3+n))
            }
        case .alive:
            let step=(t-episode.still)*1.5
            let f=phase(step),hop=episode.still>0 && f<0.01 ? 0:sin(f * .pi)
            first.face=phase(step/4)<0.76 ? -1:1
            prop("snowman",sin(step*0.55),0.5+0.1*hop,1,0.11*sin(step * .pi),tap:true)
        default:break
        }
    }
}
