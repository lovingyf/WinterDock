import AppKit
import CoreText

extension Scene {
    func townProp(_ key:String,_ x:Double,_ y:Double,_ size:Double,_ angle:Double=0) {
        guard size>0.25 else {return}
        c.scope {
            c.move(x,y);c.rotate(by:angle)
            let r=size/2
            switch key {
            case "hat":figure(.hat,0,r,size)
            case "bow":figure(.bow,0,r,size)
            case "parcel":figure(.parcel,0,r,size)
            case "heart":figure(.heart,0,r,size)
            case "wagon":figure(.wagon,0,r,size)
            case "star":figure(.star,0,r,size)
            case "cane":figure(.cane,0,r,size)
            case "sack":sprite(.sack,0,r,size)
            case "carrot","🥕":sprite(.carrot,0,r,size)
            case "cone":sprite(.cone,0,r,size)
            case "bell":sprite(.bell,0,r,size)
            case "engine":sprite(.engine,0,r,size)
            case "tree":sprite(.evergreen,0,r,size)
            case "cushion":cushion(0,size)
            case "snowman":snowFriend(0,size); // shift supplied by the caller
            case "lamp":glow(0,0,size,0.9);c.dot(0,0,r*0.6,0xffdf79)
            case "glint":glint(0,0,size,1.3)
            case "letter":envelope(0,0,size)
            case "yarn":lifeYarn(0,size*3)
            case "paper":enamel(box(-r,-r*0.41,size,r*0.82),1,0xfff8da,0xa96b38,0.6)
            case "snow":c.dot(0,0,r,0xb4d8ed);c.dot(0,-0.08*r,r*0.9,0xfffefe)
            case "ripple":
                c.setStrokeColor(color(0xdffbff));c.setLineWidth(1.2)
                c.strokeEllipse(in:box(-r,-0.24*r,size,0.48*r))
            case "bob":
                c.dot(0,0,r,0xfff3da);c.dot(0,-0.28*r,r*0.71,0xdb3932)
                c.setStrokeColor(color(0x4cafca));c.setLineWidth(1.1);c.strokeEllipse(in:box(-size,r*0.66,2*size,r*0.6))
            case "ear":c.setFillColor(color(0xeaf8ff));c.fillEllipse(in:box(-r*0.35,-r,r*0.7,size))
            case "puff":c.dot(0,0,r,0xfffafa,0.82)
            case "crumb":c.dot(0,0,r,0xc77529)
            case "eye":c.dot(0,0,r,0x463024)
            case "shadow":c.setFillColor(color(0x263654,0.63));c.fillEllipse(in:box(-r,-r*0.31,size,r*0.62))
            case "tail":c.setFillColor(color(0xa16035));c.fillEllipse(in:box(-r,-r*0.48,size,r*0.96))
            case "fan":
                for _ in 0..<4 {c.rotate(by:.pi/2);enamel(box(0,-r*0.22,r,r*0.44),r*0.2,0x76c4c2,0x285765,0.7)}
            case "whale":
                c.scaleBy(x:size,y:size)
                let path=CGMutablePath()
                path.move(to:point(-0.72,0.06))
                path.addCurve(to:point(0.62,-0.04),control1:point(-0.72,-0.85),control2:point(0.12,-0.13))
                path.addCurve(to:point(-0.72,0.06),control1:point(0.41,0.41),control2:point(-0.51,0.6))
                c.setFillColor(color(0x4674ae));c.addPath(path);c.fillPath();c.line(path,0xbbf8ff,0.025)
                c.dot(-0.48,-0.06,0.04,0x102444);c.dot(-0.49,-0.07,0.013,0xffffff)
                c.scope {
                    c.move(0.55,0);c.rotate(by:0.36*sin(3*t))
                    for d in [-1.0,1.0] {c.scope {
                        c.rotate(by:d*0.69);c.setFillColor(color(0x6da4da));c.fillEllipse(in:box(-0.02,-0.07,0.46,0.14))
                    }}
                }
                for i in 0...4 {let n=Double(i);c.dot(-0.22+n*0.13,0.09*sin(n*2),0.026,0xffefbd)}
            default:
                // Render small food and costume details with the system colour font.
                let line=CTLineCreateWithAttributedString(NSAttributedString(string:key,attributes:[.font:NSFont.systemFont(ofSize:size*0.86)]))
                c.scaleBy(x:1,y:-1);c.textMatrix = .identity
                c.textPosition=point(-CTLineGetTypographicBounds(line,nil,nil,nil)/2,-size*0.29)
                CTLineDraw(line,c)
            }
        }
    }

    func performer(_ actor:PlayerPose,_ h:Double) {
        let x=actor.x*h,y = -actor.y*h,d=actor.face
        let height=h*actor.scale,dist=actor.travel*h,weight=actor.speed
        guard height>1 else {return}
        shade(x,height*0.39,0.17*limit(1-actor.y))
        c.scope {
            c.move(x,y);c.rotate(by:actor.tilt)
            if actor.train {workTrain(0,height,d,dist,true,false);return}
            if actor.asleep {
                if actor.friend == .kitten {resting(.catSleep,0,0,height*0.53,d,t);return}
                if actor.friend == .deer {resting(.deerSleep,0,0,height*0.67,d,t);return}
            }
            let bend=actor.bend,wave=actor.wave
            switch actor.friend {
            case .santa,.express:
                bipedStride(actor.friend == .santa,0,0,height,d,dist,weight,lower:bend,carry:bend,wave:wave,time:t)
            case .deer:
                c.scaleBy(x:d,y:1)
                walkingDeer(size:height,walk:Walk(x:0,speed:weight,distance:dist),affection:wave,nod:bend)
            case .kitten:catStride(0,0,height*0.74,d,dist,weight,lower:bend,reach:wave,time:t)
            case .penguin:
                if actor.slide {penguinSlide(0,0,height,d,t)}
                else {penguinStride(0,0,height,d,dist,weight,lower:bend,time:t)}
            case .rabbit,.squirrel:
                if weight>0.1 {
                    let hop=Hop(1,phase(dist/height*0.86))
                    boundAcross(hop,0,-height*0.18*hop.arc,height,d,actor.friend == .rabbit)
                } else if actor.friend == .rabbit {quietRabbit(0,height,d,t,wave+bend)}
                else {quietSquirrel(0,height,d,t,wave+bend)}
            case .ginger:
                let swing=sin(dist/height*8)*weight
                cookie(Walk(x:0,facing:d,lift:abs(swing)*0.08*height,joints:CookiePose(arms:wave-0.72+swing*0.5,legs:0.81+swing*0.52,bend:bend)),height,0)
            case .robin:bird(0,0,height*0.69,d,false,mail:false)
            }
        }
    }

    func drawEpisode(_ s:Story,_ e:Episode) {
        let frame=TownStage(s,e),h=frame.scale
        let old=t,prior=a
        t=e.age;a=t*tau/12
        defer {t=old;a=prior}
        c.scope {
            c.clip(to:box(0,-3.2*h,s.span,3.2*h+2))
            c.move(frame.mid,0)
            func draw(_ v:StageProp) {
                let x=v.x*h,y = -v.y*h,r=v.size*h
                let baseline=["snowman","yarn"].contains(v.key) ? y+r/2:y
                townProp(v.key,x,baseline,r,v.angle)
                if v.touch && s.opts.reacts && !e.helped && e.u<0.58 {
                    let shimmer=sin(.pi*limit((e.u-0.09)/0.45))
                    glint(x+r*0.43,y-r*0.42,shimmer*4.3,1.7)
                }
            }
            for v in frame.items where !v.front {draw(v)}
            for link in frame.lines {
                let path=CGMutablePath()
                path.move(to:point(link.from.x*h,-link.from.y*h))
                path.addQuadCurve(to:point(link.to.x*h,-link.to.y*h),control:point(link.control.x*h,-link.control.y*h))
                let sky=e.kind.secret == .aurora
                c.line(path,link.color,max(0.8,h*link.weight),sky ? 0.24:0.94)
            }
            for v in frame.actors {performer(v,h)}
            for v in frame.items where v.front {draw(v)}
            if e.discovered {
                let k=limit((e.u-0.78)/0.22)
                figure(.star,0,-h*(1.1+k),0.42*h*sin(k * .pi))
            }
        }
    }

    func reactingBody(_ q:HabitatFrame,_ s:Story,_ v:LifePose)->Bool {
        let m=s.activities,h=q.h
        if let l=m.lift,l.friend==q.f {
            let k=limit(l.elapsed/0.34),z=ease((l.elapsed-0.62)/0.72)
            let dest=l.landing ?? l.x
            let x=(l.x+(dest-l.x)*ease(k))*(1-z)+v.x*z
            let y=l.y*(1-k*k)+v.y*z
            let p=PlayerPose(q.f,x/h,v.facing)
            p.travel=abs(v.x-dest)*z/h;p.speed=sin(z * .pi);p.y=y/h
            p.tilt=l.swing+0.1*sin(t*6)*(1-k);p.bend=sin(.pi*limit((l.elapsed-0.3)/0.28))
            p.wave=1-k
            performer(p,h)
            if l.landing != nil {powder(dest,0,h,l.elapsed-0.34)}
            return true
        }
        guard let r=m.reaction,r.friend==q.f,v.box<0.1,v.cab<0.1,!s.reduceMotion,
              ![Greeting.knock,.smoke,.lights].contains(r.type) else {return false}
        let p=PlayerPose(q.f,v.x/h,v.facing)
        let k=r.strength,beat=sin(r.age*6)
        p.y=v.y/h;p.travel=v.distance/h;p.speed=v.weight
        p.wave=k;p.bend=k*0.35
        switch r.type {
        case .glance,.circle:
            p.face=r.side;p.tilt=r.side*k*(r.type == .circle ? beat*0.32:0.12)
            if q.f == .rabbit {p.wave=k*(0.58+0.35*beat)}
            if q.f == .squirrel {p.y+=0.08*k}
            if q.f == .penguin {p.tilt*=1.7}
        case .nap:p.asleep=true;p.bend=k
        case .wake:p.y+=k*0.15
        case .stroke:
            p.bend=k*(0.6+0.2*beat);p.tilt=k*0.11*beat
            switch q.f {
            case .deer:p.x+=v.facing*0.09*beat*k
            case .express:p.tilt=k*0.22;p.wave=k
            case .santa:p.wave=k*abs(beat);p.bend=0.18*k
            case .squirrel:p.wave=k*0.42
            case .penguin:p.tilt=k*0.26*beat
            case .rabbit:p.bend=k;p.wave=k
            case .ginger:p.wave=k*beat
            default:break
            }
            if q.f == .kitten {
                resting(.catStretch,v.x,1-v.y,h*0.67,v.facing,t,attention:k)
                return true
            }
        case .hold:
            switch q.f {
            case .penguin:p.slide=true;p.x+=0.33*k
            case .kitten:
                c.scope {c.pivot(v.x,-v.y-0.22*h,k*2.8);resting(.catSleep,v.x,-v.y,h*0.43,v.facing,t)}
                return true
            case .deer,.rabbit:p.bend=k;p.asleep=true
            case .ginger:p.tilt=0.28*beat;p.y+=abs(beat)*0.25
            default:p.wave=k
            }
        case .triple:
            if [.rabbit,.deer].contains(q.f) {p.y+=abs(beat)*k*0.38}
            if [.penguin,.kitten].contains(q.f) {p.face=beat>0 || q.f == .kitten ? -v.facing:v.facing}
            p.tilt=0.16*beat*k
        default:break
        }
        performer(p,h)
        return true
    }

    func feedbackArt(_ s:Story) {
        guard s.townFree else {return}
        let m=s.activities
        if m.optionActive,let target=s.habitatTarget(at:m.cursor),target.object != .actor {
            glint(m.cursor.x+5,m.cursor.y-6,3.5+sin(t*4),1.3)
        }
        guard let r=s.activities.reaction else {return}
        let q=s.habitatFrame(r.friend,other:r.friend==s.second)
        let x=q.x,h=q.h,y = -h-(q.life?.y ?? 0),k=r.strength
        var icon:String?
        switch r.type {
        case .stroke:icon="heart"
        case .wake:icon="☀️"
        case .nap:icon="💤"
        case .smoke:townProp("heart",s.buildingX,-s.placeSize*(1.1+r.age*0.35),h*0.44*k)
        case .knock:
            sprite(r.friend.icon,s.buildingX,-0.13*s.placeSize,s.placeSize*0.62*k)
        case .lights:
            for i in 0..<14 {let n=Double(i);glint(s.span*(n+0.5)/14,-6,6*ease((r.age-n*0.09)/0.24)*k,n)}
        case .hold:
            if q.f == .santa {icon="📜"}
            if q.f == .squirrel {icon="cone"}
        case .triple:
            switch q.f {
            case .santa:icon="parcel"
            case .squirrel:icon="cone"
            case .ginger:icon="🍬"
            case .express:icon="puff"
            default:icon="glint"
            }
        default:break
        }
        if let icon {townProp(icon,x,y-h*0.29*k,0.41*h*k)}
    }
}

extension Scene {
    // Drawn in the scene pass only, never in the settings preview or input window.
    func dockGuide(_ s:Story,_ top:Double) {
        let m=s.activities
        guard s.townFree else {return}
        if let tip=m.tip,!m.optionActive {
            let opacity=ease(m.tipAge/0.5)*ease((5.5-m.tipAge)/1.0)
            fadeIn(opacity) {
                dockCaption(tip.message,at:point(s.span-9,-top+23))
            }
        }
    }
    private func dockCaption(_ text:String,at p:CGPoint) {
        let style:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:12,weight:.medium),.foregroundColor:NSColor.white]
        let line=CTLineCreateWithAttributedString(NSAttributedString(string:text,attributes:style))
        let w=ceil(CTLineGetTypographicBounds(line,nil,nil,nil))
        let x=p.x-w-20
        let path=CGPath(roundedRect:box(x,p.y-12,w+20,24),cornerWidth:12,cornerHeight:12,transform:nil)
        c.scope {
            c.setShadow(offset:CGSize(width:0,height:-1),blur:4,color:color(0x102033,0.24))
            c.setFillColor(color(0x1c3944,0.85));c.addPath(path);c.fillPath()
        }
        c.line(path,0xffffff,0.8,0.55)
        c.scope {
            c.move(x+10,p.y+4.2);c.scaleBy(x:1,y:-1);c.textMatrix = .identity
            c.textPosition = .zero;CTLineDraw(line,c)
        }
    }
}
