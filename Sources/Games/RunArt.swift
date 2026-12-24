import AppKit

// A planted paw travels backward at track speed. Hermite interpolation
// keeps the velocity continuous at lift-off and the next contact.
struct Footfall {
    let x:Double,up:Double
    init(_ phaseValue:Double,_ stride:Double,_ reach:Double,_ height:Double,compact:Bool=false) {
        let u=phase(phaseValue),contact=reach/stride
        if u<=contact {
            x=0.5*reach-stride*u;up=0
        } else {
            let p=(u-contact)/(1-contact)
            let d=p*(1-p)
            // Ease out of the backswing sooner for the cookie's shorter shins.
            let tangent=compact ? (1-4*d)*(1-4*d):1.0
            x=reach*(ease(p)-0.5)-(stride-reach)*d*(1-2*p)*tangent
            up=height*16*d*d
        }
    }
}

// Side-view pose in points, relative to the runner's ground contact.
// Use the same stride as the moving track. A half-cycle swaps the two sides.
struct GingerGait {
    let phaseRun:Double, stride:Double, jump:Double, swing:Double, hip:Double, lean:Double, flight:Double
    init(_ r:CookieRun,_ lift:Double,_ time:Double) {
        phaseRun=r.stride;stride=r.strideLength
        jump=ease(lift/26)
        flight=max(-1,min(1,r.velocity/255))*jump
        let angle=(phaseRun-7/stride)*tau
        let contact=cos(2*angle)
        let impact=limit((time-r.landing)/0.17)
        let settle=sin(.pi*impact)*(1-impact)
        hip = -12.8+1.02*contact*(1-jump)+2.45*settle+0.55*jump
        lean=0.107+0.023*contact*(1-jump)+0.11*settle-0.10*flight
        swing=sin(angle-0.13)
    }
    func leg(_ near:Bool)->(hip:CGPoint,knee:CGPoint,foot:CGPoint) {
        let side=near ? 1.0:-1.0
        let paw=Footfall(phaseRun+(near ? 0:0.5),stride,14,6.1,compact:true)
        let fx=paw.x*(1-jump)+(near ? 8.4: -8.7)*jump+1.6*flight
        let fy = -3.25-paw.up*(1-jump)-(near ? 3.6:6.4)*jump-(near ? 1:-1)*flight
        let a=point(0.65*side,hip-0.9)
        let dx=fx-a.x,dy=fy-a.y,length=max(0.01,hypot(dx,dy))
        let bend=sqrt(max(0.36,7.05*7.05-length*length/4))
        let knee=point(a.x+dx*0.5+dy/length*bend,a.y+dy*0.5-dx/length*bend)
        return (a,knee,point(fx,fy))
    }
    func arm(_ near:Bool)->(shoulder:CGPoint,elbow:CGPoint,hand:CGPoint) {
        let side=near ? 1.0:-1.0
        let drive=side*(swing*(1-jump)-jump)
        let a=point(1.0-1.4*side,hip-8.6)
        let elbow=point(a.x-2.1+7.1*drive,a.y+5.3-2.1*drive*drive-1.3*jump)
        // Keep the forearm length fixed as the wrist passes behind the hip.
        let angle=0.38-1.15*drive-0.20*jump
        let hand=point(elbow.x+5.85*cos(angle),elbow.y+5.85*sin(angle))
        return (a,elbow,hand)
    }
}

extension Scene {
    private func bakedLimb(_ a:CGPoint,_ joint:CGPoint,_ b:CGPoint,_ size:Double,_ near:Bool) {
        let line=CGMutablePath();line.move(to:a)
        line.addLine(to:point(joint.x*0.73+a.x*0.27,joint.y*0.73+a.y*0.27))
        line.addQuadCurve(to:point(joint.x*0.73+b.x*0.27,joint.y*0.73+b.y*0.27),control:joint)
        line.addLine(to:b)
        c.line(line,0x7e3519,size+1.05)
        c.line(line,near ? 0xc55f25:0x98421b,size)
        c.line(line,near ? 0xe78433:0xb45a24,size*0.72)
        c.dot(b.x,b.y,size*0.48,near ? 0xde762d:0xb15120)
        c.scope {
            c.move(b.x,b.y);c.rotate(by:atan2(b.y-joint.y,b.x-joint.x))
            let icing=CGMutablePath()
            icing.addLines(between:[point(-2.6,-size*0.43),point(-3.4,-1),point(-2,0.8),point(-3,size*0.43)])
            c.line(icing,near ? 0xfff1d2:0xe6b884,1.1)
        }
    }
    private func gingerRun(_ x:Double,_ lift:Double,_ r:CookieRun,_ end:Double) {
        let pose=GingerGait(r,lift,t)
        c.scope {
            c.move(x,-lift)
            c.setLineCap(.round);c.setLineJoin(.round)
            func leg(_ near:Bool) {
                let (a,knee,foot)=pose.leg(near)
                bakedLimb(a,knee,foot,5.9,near)
            }
            func arm(_ near:Bool) {
                let (a,elbow,hand)=pose.arm(near)
                bakedLimb(a,elbow,hand,5.3,near)
            }
            leg(false);arm(false);leg(true)
            c.scope {
                c.move(0,pose.hip);c.rotate(by:pose.lean+end*0.18)
                c.scaleBy(x:0.124,y:0.135);c.move(-137,-211)
                let body=polygon([(99,96),(171,90),(188,149),(186,182),(200,210),(152,225),(112,224),(81,209),(92,161)])
                c.addPath(body);c.clip();c.paint(image(.cookie),box(0,0,263,282))
            }
            arm(true)
            c.scope {
                c.move(1.7+pose.lean*15,pose.hip-18.6)
                c.rotate(by:0.10+0.025*pose.swing-0.10*pose.flight)
                c.scaleBy(x:0.135,y:0.135);c.move(-133,-70)
                let head=polygon([(57,81),(61,44),(85,10),(128,0),(173,2),(201,27),(199,54),(207,80),(192,104),(185,138),(103,144),(97,117),(64,103)])
                c.addPath(head);c.clip();c.paint(image(.cookie),box(0,0,263,282))
            }
            if r.wings>0 {
                for j in 0...2 {
                    let u=Double(j)
                    thread(-4,pose.hip-7+u*2,-14+u*2,pose.hip-12+u*3+3*sin(14*t),0xfff6d4,3)
                }
            }
        }
    }
    private func catRun(_ x:Double,_ r:CookieRun,_ caught:Double) {
        let cycle=r.stride*0.87,a=cycle*tau
        let arch=0.5+0.5*cos(a),bodyY = -12.0-2.7*arch
        let stretch=1.1-0.18*arch
        shade(x,21)
        c.scope {
            c.move(x,0);c.setLineCap(.round)
            let tail=CGMutablePath();tail.move(to:point(-10,bodyY))
            let tip=point(-23+2*sin(a-0.6),bodyY-6+4*sin(a-1.4))
            tail.addCurve(to:tip,control1:point(-21,bodyY+7),control2:point(-30,bodyY-14+3*sin(a)))
            c.line(tail,0x904019,5.2);c.line(tail,0xe88d42,4.2)
            c.dot(tip.x,tip.y,2.25,0xffe7bb)
            func leg(_ front:Bool,_ near:Bool) {
                let sign=front ? 1.0:-1.0
                let limb=Footfall(cycle+(front ? 0:0.46)+(near ? 0:0.14),r.strideLength/0.87,14,7.1)
                let px=sign*8+limb.x+caught*(front ? 5:1)
                let py = -2.3-limb.up-caught*(front ? 11:0)
                let mid=point(sign*6+limb.x*0.43,bodyY*0.6-0.45*limb.up)
                let paw=CGMutablePath();paw.move(to:point(sign*8,bodyY))
                paw.addQuadCurve(to:point(px,py),control:mid)
                c.line(paw,near ? 0xb9612a:0x8b4f25,5.1)
                c.line(paw,near ? 0xea934f:0xca7032,4.2)
                c.dot(px+1,py,2.45,near ? 0xffebcf:0xe3ad75)
            }
            leg(false,false);leg(true,false)
            c.scope {
                c.move(-1,bodyY);c.scaleBy(x:stretch,y:1.04+0.07*arch)
                c.addEllipse(in:box(-14,-8,26,16));c.clip()
                let colors=[color(0xb85926),color(0xef9046),color(0xffd8a2),color(0xfff0d3)]
                let grad=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors as CFArray,locations:[0,0.39,0.77,1])!
                c.drawLinearGradient(grad,start:point(0,-8),end:point(0,8),options:[])
                for i in 0...3 {
                    let dx=Double(i)*4-10
                    thread(dx,-8,dx+1,-4+cos(Double(i)*3),0xb75825,1.6)
                }
            }
            leg(false,true);leg(true,true)
            let scarf=CGMutablePath();scarf.move(to:point(5,bodyY-2))
            scarf.addCurve(to:point(-13,bodyY-10+2*sin(a)),control1:point(0,bodyY-11),control2:point(-5,bodyY-6))
            c.line(scarf,0x164b35,4.3);c.line(scarf,0x278361,3.0)
            thread(2,bodyY-4,10,bodyY+1,0x165944,3.6);c.dot(10,bodyY+1,2.2,0xffd759)
            kittenHead(0,10,bodyY-8+0.9*sin(a-0.3),0.163,0.055*sin(a)-0.14*caught)
        }
    }

    private func obstacle(_ item:Hurdle,_ distance:Double) {
        let h=item.height(t)
        shade(0,item.kind.width*0.54)
        switch item.kind {
        case .chocolate:
            enamel(box(-17,-10,34,10),3,0x713c27,0x532f27)
            for i in -1...1 {enamel(box(Double(i)*11-5,-11,10,7),2,0xa65c36,0x71351e)}
        case .cane:
            figure(.cane,0,0,h,-0.07)
        case .cake:
            enamel(box(-13,-15,26,15),4,0x9b4e29,0x6f311d)
            thread(-12,-8,12,-8,0xffd18e,2)
            enamel(box(-14,-19,28,7),3,0xffead3,0xd59569)
            for i in -1...1 {c.dot(Double(i)*8,-19,3.4,0xcf3937)}
        case .jar:
            enamel(box(-11,-21,22,21),6,0xb4dde4,0x6595a8)
            for i in 0...5 {
                c.dot(-6+6*Double(i%3),-6-7*Double(i/3),3.5,[0xc43628,0xefb541,0x339468][i%3])
            }
            thread(-7,-16,-7,-9,0xffffff,1.4)
            enamel(box(-10,-25,20,5),2,0xc54031,0x8e332b)
        case .log:
            enamel(box(-15,-14,29,14),6,0x965131,0x603325)
            c.dot(8,-7,6.2,0xffca77);c.dot(8,-7,4,0xb16b37);c.dot(8,-7,2.7,0xffd494)
            thread(-10,-14,5,-14,0xfffbf7,3)
        case .drift:
            for i in -1...1 {
                let dx=Double(i)*11,r=i==0 ? 10.5:7.0
                roll(dx,r,0)
            }
            thread(-16,-2,16,-2,0xeaf8ff,4)
        case .ball:roll(0,13,-distance*1.18)
        case .gap:
            enamel(box(-22,-5,44,8),4,0x2a6997,0xc0eaff)
            thread(-17,-2,-8,-2,0x89cef2,1.2);thread(9,0,16,0,0x96e4f8,1.1)
            for sign in [-1.0,1] {c.dot(21*sign,-4,3.4,0xe3f5ff)}
        case .blocks:
            for i in 0...2 {
                let x=[-8.0,8,0][i],y=i==2 ? -24.0:-8
                enamel(box(x-8,y-8,16,16),3,[0xac3926,0x236250,0xeaa23b][i],0x67361f)
                figure(.star,x,y+4,9)
            }
        case .gifts:
            figure(.parcel,0,0,24);sprite(.parcel,0,-19,20)
        case .puppet:
            enamel(box(-11,-11,22,11),2,0xa62827,0x722629)
            thread(-10,-6,10,-6,0xf8ca64,2)
            for i in 0...2 {
                let y = -11-Double(i)*(h-18)/3
                thread(-4,y,4,y-(h-18)/3,0xe7c565,2)
            }
            c.dot(0,-h+6,7,0xb36327);c.dot(0,-h+6,6,0xf8b853)
            c.dot(-2,-h+5,1,0x663722);c.dot(2,-h+5,1,0x663722)
        case .car:
            enamel(box(-10,-21,20,15),5,0x26624e,0x133f34)
            enamel(box(-7,-19,11,7),2,0xc7eff5)
            enamel(box(-17,-13,34,10),4,0xcb392c,0x862e20)
            c.dot(-15,-8,2.4,0xffeda2)
            for x in [-10.0,10] {
                c.dot(x,-5,5,0x4b3434);c.dot(x,-5,2.9,0xf1bc57)
                c.dot(x+1.4*cos(distance/4),-5-1.4*sin(distance/4),1,0x72361e)
            }
        }
    }
    private func token(_ kind:Treat) {
        glow(0,-7,15,0.36)
        switch kind {
        case .star:figure(.star,0,0,15,0.15*sin(t*3))
        case .bell:figure(.bell,0,0,17,0.18*sin(t*5))
        case .milk:
            enamel(box(-5,-13,10,14),3,0xfffcf4,0x93b4c9)
            enamel(box(-4,-16,8,4),1,0x2b88af)
            figure(.heart,0,-4,6)
        case .wings:
            for s in [-1.0,1] {
                for i in 0...2 {
                    let u=Double(i)
                    thread(0,-6+u*2,s*(11-u*2),-13+u*4+2*sin(9*t),0xfff4d8,3)
                }
            }
            figure(.star,0,-1,10)
        case .spring:
            for i in 0...2 {
                let y = -1-Double(i)*4
                thread(-5,y,5,y-4,0xfbe6a0,2.6)
            }
            thread(-7,-14,7,-14,0xcf4132,4)
            thread(-6,-15,5,-15,0xff9d61,1.2)
        }
    }
    func chase(_ s:Story,_ g:GameRound) {
        let r=g.run,w=s.span,p=r.origin(w),hit=g.lives==0
        let ended=g.finishAt != nil,success=ended && !hit
        let u=ended ? ease((t-g.flash)/0.91):0
        c.scope {
            c.clip(to:box(0,-127,w,134))
            c.setLineCap(.round)
            let spacing=min(430,w+63)
            let scroll=r.distance*0.32
            for i in Int(scroll/spacing)...Int((scroll+w+60)/spacing) {
                let x=Double(i)*spacing-scroll
                guard x>w*0.32 else {continue}
                let clearance=r.obstacles.reduce(130.0) { best,item in
                    min(best,abs(p+item.center(r.distance)-x-9))
                }
                let fade=ease((x-max(p+17,w*0.32))/72)*ease((clearance-38)/62)
                fadeIn(0.55*fade) {
                    let places:[Building]=[.bakery,.forest,.workshop]
                    landmark(places[max(0,i-1)%3],at:x,size:36,state:s)
                    for j in 0...2 {
                        let a=x+31+Double(j)*10
                        thread(a,-1,a,-11,0xac7953,4)
                        thread(a,-11,a,-12,0xfffaff,5)
                    }
                    thread(x+30,-6,x+52,-6,0xd89f68,2)
                }
            }
            for i in 0...Int(w/65)+1 {
                let a=Double(i)*65-r.distance.truncatingRemainder(dividingBy:65)
                c.dot(a,2,1.8,0xc0d8e3);c.dot(a+7,0,1.3,0xfffaff)
            }
            for item in r.obstacles {
                let xx=p+item.center(r.distance)
                if xx>w+30 {continue}
                c.scope {
                    c.move(xx,0)
                    fadeIn(item.struck ? 0.42:1) {obstacle(item,r.distance)}
                }
            }
            for prize in r.prizes where !prize.collected {
                let xx=p+prize.center(r.distance)
                if xx>w+18 || xx<p-16 {continue}
                c.scope {
                    c.move(xx,8-prize.height+1.6*sin(4*t+prize.x))
                    if prize.free {glint(-9,-13,3,prize.x)}
                    token(prize.kind)
                }
            }
            if success {fadeIn(ease(u*3)){sprite(.sack,p+82,0,47)}}
            let age=t-r.catDelay
            let lag=limit(age*3)*limit((4.1-age)*2)
            let close=Double(3-g.lives)/3
            let catX=max(26,p-(55+min(47,p-81))*(1-close*0.49)-35*lag)
            catRun(catX+(p-catX-13)*u*(hit ? 1:0),r,u)
            let lift=(1-u)*r.lift+(success ? 60*sin(.pi*u)+u*15:0)
            let bodyX=p+(success ? 82*u:0)
            shade(bodyX,13-limit(lift/53)*5)
            fadeIn(success ? 1-ease((u-0.67)/0.33):1) {gingerRun(bodyX,lift,r,u)}
            if success {burst(bodyX,-35,t-g.flash-0.52,true)}
            if hit && u>0 {figure(.heart,p-4,-43,14*u)}
            if t-r.boost<0.5 {burst(p,-41,t-r.boost,true)}
            if t-r.crumbs<0.65 {
                for i in 0..<10 {
                    let a=t-r.crumbs,k=Double(i)
                    c.dot(p-85*a+17*cos(k),-18-32*a*abs(sin(k))+60*a*a,2,0xb25d24,1-a/0.65)
                }
            }
        }
    }
}
