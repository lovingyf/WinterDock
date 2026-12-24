import Foundation
import CoreGraphics

enum ArrivalCast {
    case one(Friend), friends([Friend]), all

    static func companions() -> Self {
        .friends([[Friend.santa,.deer,.robin],[.rabbit,.penguin],[.express,.kitten,.squirrel],
                  [.ginger,.squirrel],[.santa,.kitten]].randomElement()!)
    }
    static func surprise() -> Self {
        let pick=Int.random(in:0..<10)
        if pick==0 {return .all}
        if pick<4 {return .companions()}
        return .one(Friend.selectable.randomElement()!)
    }
    var duration:Double {
        switch self {
        case .one:return 7.8
        case .friends:return 9.4
        case .all:return Show.landing.length
        }
    }
    var flights:[Flight] {
        switch self {
        case .one(let f):return [Flight(f,0.55,0.56)]
        case .friends(let group):
            return group.enumerated().map {i,f in
                Flight(f,0.51+0.184*(Double(i)-Double(group.count-1)*0.5),0.52+Double(i)*0.79)
            }
        case .all:
            // Stagger by height as well as time. Each wave has its own landing area.
            return [Flight(.penguin,0.203,0.42),Flight(.rabbit,0.298,0.93),Flight(.robin,0.933,1.46),
                    Flight(.deer,0.575,3.62),Flight(.santa,0.483,3.04),Flight(.ginger,0.397,4.34),
                    Flight(.squirrel,0.662,6.75),Flight(.express,0.755,7.23),Flight(.kitten,0.848,8.20)]
        }
    }
}
struct Flight {
    let visitor:Friend, place:Double, start:Double
    init(_ who:Friend,_ at:Double,_ time:Double) {visitor=who;place=at;start=time}
    var duration:Double {
        switch visitor {
        case .rabbit:return 2.42
        case .penguin,.kitten:return 2.98
        case .robin:return 3.36
        case .santa:return 4.35
        case .deer,.squirrel,.ginger:return 3.50
        case .express:return 4.03
        }
    }
    func position(_ time:Double,span:Double,h:Double,top:Double) -> CGPoint {
        let delay=visitor == .santa ? 0.89:0
        let u=limit((time-start-delay)/(duration-delay))
        let drift=sin(.pi*u)
        let isBird=visitor == .robin
        let breeze=isBird ? -1.39+0.8*sin(u*7) : 0.64*sin(6.5*u+place*8.0)
        var x=place*span+drift*h*breeze
        if visitor == .penguin {
            x-=h*0.8*(1-ease((time-start-duration+0.45)/1.47))
        }
        // Hermite descent with a little residual speed at impact. The canopy
        // decelerates a long fall more than a short one.
        let impact=visitor == .santa ? min(0.35,3*h/top):min(0.42,1.55*h*duration/top)
        let v=ease(u)-impact*u*u*(1-u)
        let target=isBird ? -h*0.87:1
        return point(x,-top+(top+target)*v)
    }
}

extension Scene {
    func airdrop(_ s:Story,_ top:Double) {
        let w=s.span
        let flights=s.arrivals.flights
        let h=min(flights.count>3 ? w/16.4:w/9.4,56,max(32,s.opts.size*1.10),top/3.35)
        let station=w*0.064
        let power=ease((t-0.15)/0.74)
        winterSky(s,h,top,false)
        if depth>0 {firGroup(station-h*0.49,h*0.94)}
        trail(s,preview:false)
        holidayHouse(.post,station,h*1.28,s,power)
        lamppost(w*0.132,h*0.88,power)
        if depth>0 {
            figure(.parcel,station+h*0.49,1,h*0.29)
            figure(.parcel,station+h*0.69,1,h*0.2)
        }
        // The bird can land on the arrow of the wooden arrival sign.
        let perch=flights.first(where:{$0.visitor == .robin})?.place ?? 0.933
        if perch>0.88 {arrivalSign(perch*w,h)}
        else if depth>0 {arrivalSign(0.926*w,h)}
        lamppost(w*0.979,h*0.81,ease((t-0.38)/0.71))
        if lamps {
            let n=max(4,Int(w/101))
            for i in 0..<n {
                let x=(Double(i)+0.5)*w/Double(n)
                let light=ease((t-0.2-0.38*x/w)/0.68)
                let shimmer=0.82+0.14*sin(t*1.25+Double(i)*1.3)
                fadeIn(light) {
                    spill(x,3.5,13,7,0xffb549,0.56*shimmer)
                    c.dot(x,4,1.75,0xfa9d35)
                    c.dot(x,3.8,1.08,0xfffadc)
                }
            }
        }
        // A little pass along the ground keeps the first pair engaged as
        // the second wave arrives. The ball settles without looping.
        let bunny=flights.first{$0.visitor == .rabbit}
        let sled=flights.first{$0.visitor == .penguin}
        let pass=t-max((bunny?.start ?? 0)+2.42,(sled?.start ?? 0)+2.98)-1.49
        if let bunny,let sled,pass>=0 && pass<3.18 {
            let sign=bunny.place>sled.place ? 1.0:-1.0
            let distance=(bunny.place-sled.place)*w-0.87*h*sign
            let slide=ease(pass/1.14)-ease((pass-1.35)/1.49)
            let rise=0.13*h*abs(sin(.pi*slide))
            let radius=h*0.105*ease(pass/0.18)*ease((3.18-pass)/0.44)
            c.scope {
                c.move(0,-rise)
                roll(sled.place*w+sign*h*0.51+slide*distance,radius,slide*distance)
            }
        }
        for f in flights where t>=f.start {
            var p=f.position(t,span:w,h:h,top:top)
            if f.visitor == .robin && perch<=0.88 {
                p.y+=h*0.88*ease((t-f.start-f.duration+1)/1.0)
            }
            let after=t-f.start-f.duration
            let progress=limit((t-f.start)/f.duration)
            let endX=f.place*w
            var face=endX>w*0.52 ? -1.0:1.0
            if f.visitor == .rabbit,let sled {face=sled.place<f.place ? -1:1}
            let sway=sin(.pi*progress)*sin(8.0*progress+f.place*9)
            let bounce=after>0 ? sin(limit(after/0.46)*Double.pi)*exp(-after*1.9):0
            let close=ease((h*1.7+p.y)/(1.7*h))
            if f.visitor != .robin {
                shade(p.x,h*0.29*(0.5+close*0.5),0.2*close)
                powder(p.x,0,h*0.84,after,face)
            }
            driftingStar(p.x,p.y,h,progress)
            let x=p.x,y=p.y
            switch f.visitor {
            case .santa:
                parachute(f,x,y,h,w,top,after,sway)
            case .deer:
                let float=1-ease((after+0.22)/0.56)
                cloud(x,y,h*1.16,float)
                let lift=h*(0.13*float+0.084*bounce)
                c.scope {
                    c.move(x,y-lift-1);c.scaleBy(x:face,y:1)
                    c.pivot(0,-h*0.4,0.075*sway)
                    let nod=ease((after-0.45)/0.36)*(1-ease((after-1.05)/0.64))
                    walkingDeer(size:h,walk:Walk(x:0,speed:0,distance:0),affection:0,
                                air:1-ease((after+0.5)/0.53),nod:nod)
                }
                if after>=0.54 {powder(x+face*0.17*h,-h*0.57,h*0.46,after-0.54,-face)}
            case .penguin:
                let skid=ease((after+0.6)/0.55)*(1-ease((after-0.58)/0.51))
                c.scope {
                    c.move(x,y-h*0.1*bounce)
                    c.rotate(by:0.21*sway-0.12*skid)
                    woodenSled(h,1)
                    penguinStride(0,-h*0.085,h*0.78,1,0,0,lower:skid*0.5,time:t)
                }
                if after>=0.36 {powder(x-0.34*h,0,h*0.58,after-0.36,-1)}
            case .rabbit:
                let sink=ease((after+0.12)/0.34)-ease((after-0.63)/0.34)
                let leap=Hop(1,(after-0.73)/0.89)
                let hop=leap.arc
                let tap=sled == nil ? 0:sin(.pi*limit((pass-1.11)/0.52))
                c.scope {
                    c.clip(to:box(x-h,-top-4,h*2,top+6))
                    if after>0.65 && after<1.7 {
                        boundAcross(leap,x+face*h*0.11*tap,y+h*(0.52*sink-0.34*hop-0.10*tap),h*0.82,face,true)
                    } else {
                        c.move(0,y-1+h*0.52*sink)
                        quietRabbit(x,h*1.07,face,t,tap)
                    }
                }
                if after>0 {
                    let pile=ease(after/0.17)*(1-ease((after-0.65)/0.65))
                    cloud(x,1,h*0.96,pile)
                    powder(x,0,h*0.65,after-0.78)
                }
            case .express:
                balloonBear(x,y-h*0.106*bounce,h,sway,after)
            case .squirrel:
                c.scope {
                    c.move(0,y-1-h*0.11*bounce)
                    quietSquirrel(x,h,face,t,(1-ease((after-0.06)/1.5))*0.8)
                }
                let letGo=ease((after-0.06)/1.5)
                fadeIn(1-ease((letGo-0.48)/0.52)) {
                    leaf(x+face*h*(0.16+0.49*letGo),y-h*(0.80-0.64*letGo),h*0.9,
                         -0.28+0.29*sway+1.74*letGo)
                }
            case .ginger:
                let release=ease((after-0.16)/0.62)
                let raised=1-release
                let clap=pow(max(0,sin((after-1.3)*3.8)),4)*release
                let arm=raised+clap
                let joints=CookiePose(arms:-0.71+1.29*arm,legs:0.91-0.45*(bounce+raised))
                articulatedCookie(Walk(x:x,lift:h*0.14*bounce,lean:0.15*sway),h*0.81,y,joints)
                let fly=limit((after-0.17)/1.95)
                fadeIn(1-ease((fly-0.46)/0.50)) {
                    let sx=x+h*(0.29+0.12*sway+0.24*fly),ty=y-h*(0.72+1.43*fly*fly)
                    thread(x+h*0.29,ty+0.22*h,sx,ty-h*0.51,0xa5672b,0.88)
                    figure(.star,sx,ty-h*0.48,h*0.57,0.2*sway+0.4*fly)
                    spill(sx,ty-h*0.73,h*0.42,h*0.42,0xffcd48,0.41)
                }
            case .kitten:
                let peek=ease((after-0.15)/0.47)
                c.scope {
                    c.move(x,y-1-h*0.12*bounce)
                    c.rotate(by:sway*0.17)
                    giftKitten(h*0.88,face,peek,after)
                }
            case .robin:
                let seat=perch>0.88 ? -h*0.87:1
                let sender=flights.first(where:{$0.visitor == .santa})
                let approach=sender.map{ease((t-($0.start+$0.duration+0.35))/1.85)} ?? 0
                let back=sender.map{ease((t-($0.start+$0.duration+2.85))/1.95)} ?? 0
                let trip=approach-back
                let tx=(sender?.place ?? perch)*w+0.48*h
                let clearance=(flights.count>3 && back>0) ? 1.93:0.70
                let bx=x+trip*(tx-x),by=y+trip*(-h*1.01-seat)-h*clearance*sin(trip*Double.pi)
                let glide=1-ease((after-0.04)/0.15)
                let flight=glide>0 || (trip>0 && trip<=1)
                let mail=sender != nil && approach<0.99
                if flight {
                    bird(bx,by,h*0.57,back>0 ? 1:face,true,mail:mail)
                } else {
                    sprite(.perched,x,y,h*0.53,0,face)
                    if mail {envelope(x+face*h*0.32,y-h*0.25,h*0.24)}
                }
                if let sender,approach>=0.99 && back==0 {
                    let v=limit((t-sender.start-sender.duration-2.09)/0.72)
                    fadeIn(1-ease((v-0.6)/0.4)) {
                        envelope(tx-h*(0.36+0.08*v),-h*(1.25-0.65*ease(v)),h*0.27,0.20*v)
                    }
                }
            }
        }
    }

    private func arrivalSign(_ x:Double,_ h:Double) {
        c.scope {
            c.move(x,0);c.scaleBy(x:h/100,y:h/100)
            enamel(box(-5,-84,10,85),3,0x99502d,0x623719,1.3)
            thread(-1,-71,-1,-5,0xd4914e,1.7)
            c.addPath(polygon([(-34,-74),(-19,-86),(32,-86),(32,-61),(-19,-61)]))
            c.setFillColor(color(0x99392a));c.fillPath()
            thread(-19,-86,31,-86,0xfffff2,4.8)
            thread(-21,-73,8,-73,0xffde84,3.4)
            thread(-21,-73,-13,-78,0xffde84,3.4)
            thread(-21,-73,-13,-68,0xffde84,3.4)
            figure(.star,20,-64,17)
            if depth>0 {figure(.fir,7,0,39)}
        }
    }

    private func parachute(_ flight:Flight,_ x:Double,_ y:Double,_ h:Double,_ w:Double,
                           _ top:Double,_ after:Double,_ sway:Double) {
        let q=t-flight.start
        if q<2.57 {
            let p=limit(q/2.35)
            let px=w*flight.place+0.47*h*sin(p*6.5)
            let py = -top+top*(p*p)
            fadeIn(1-ease((q-2.32)/0.25)) {figure(.hat,px,py,h*0.46,0.55*sin(8*p))}
        }
        if q<0.89 {return}
        let u=limit((q-0.89)/(flight.duration-0.89))
        let foot=y
        let open=ease((u-0.19)/0.065)
        let stand=ease((after+0.05)/0.23)
        if open<1 {fadeIn(1-open){figure(.falling,x,foot,h*0.92,sway*0.43)}}
        if stand<1 {fadeIn(open*(1-stand)){figure(.umbrella,x,foot,h*1.38,0.15*sway)}}
        if stand>0 {
            fadeIn(stand) {
                let settle=max(0,after)
                let pop=sin(limit(settle/0.57)*Double.pi)*exp(-settle*1.7)
                let mitten=polygon([(705,493),(783,471),(800,542),(772,592),(735,562)])
                put(.wave,x,1-h*0.12*pop,h*0.88) {
                    self.cut(.wave,[mitten])
                    self.piece(.wave,mitten,742,552,0.28*sin(settle*7.7)*pow(max(0,cos(settle*1.28)),2))
                }
            }
        }
    }

    private func giftKitten(_ h:Double,_ face:Double,_ peek:Double,_ after:Double) {
        // The bow and the box itself are the same through the landing.
        // Uncover the painted hinge underneath the lid as it springs open.
        let lift=ease((after-0.03)/0.34)
        c.scope {
            let height=h*(0.459+ease((lift-0.4)/0.6)*0.58)
            c.clip(to:box(-h,-height,h*2,height+2))
            boxCat(0,h,face,peek,0.46*sin(.pi*peek),0)
        }
        if lift<1 {
            fadeIn(1-ease((lift-0.36)/0.42)) {
                c.scope {
                    c.move(0,-0.44*h)
                    c.scaleBy(x:face*h/100,y:h/100)
                    c.pivot(-36,0,-1.29*lift)
                    enamel(box(-38,-12,84,13),3,0xffe6b8,0xa65e36,1.8)
                    thread(-35,-10,42,-10,0xfff8dd,1.7)
                    enamel(box(4,-12,12,13),0.8,0xba291d)
                }
            }
        }
    }

    func woodenSled(_ h:Double,_ dir:Double) {
        c.scope {
            c.scaleBy(x:h*dir/100,y:h/100)
            let rail=CGMutablePath()
            rail.move(to:point(-43,-2));rail.addLine(to:point(26,-2))
            rail.addQuadCurve(to:point(49,-15),control:point(43,-2))
            rail.addCurve(to:point(42,-17),control1:point(54,-24),control2:point(39,-25))
            c.line(rail,0x793318,5.7);c.line(rail,0xffcd64,3.3)
            for px in [-23.0,23] {thread(px,-9,px,-2,0x923615,4)}
            enamel(box(-45,-14,85,7),3,0xbf2720,0x753411,1.6)
            thread(-40,-13,36,-13,0xff9963,1.5)
        }
    }

    private func leaf(_ x:Double,_ y:Double,_ w:Double,_ angle:Double) {
        c.scope {
            c.move(x,y);c.rotate(by:angle);c.scaleBy(x:w/100,y:w/100)
            let blade=CGMutablePath()
            blade.move(to:point(-51,0))
            blade.addCurve(to:point(51,0),control1:point(-26,-33),control2:point(24,-24))
            blade.addCurve(to:point(-51,0),control1:point(23,19),control2:point(-29,17))
            c.setFillColor(color(0x487742));c.addPath(blade);c.fillPath()
            c.line(blade,0x274b36,2.5)
            thread(-43,-1,48,-1,0xe9c868,2)
            for i in -2...2 {
                let dx=Double(i)*12
                thread(dx,-1,dx+8,-10,0xa3ba54,2.3)
            }
            thread(0,0,4,29,0x997139,3.1)
            for dx in [-8.0,0,8] {c.dot(dx,2-abs(dx)*0.4,4.8,0xc82a22)}
        }
    }

    private func balloonBear(_ x:Double,_ foot:Double,_ h:Double,_ sway:Double,_ after:Double) {
        let lift=ease((after-0.32)/1.94)
        c.scope {
            c.move(x,foot);c.rotate(by:0.107*sway)
            c.scaleBy(x:h/100,y:h/100)
            fadeIn(1-ease((lift-0.43)/0.57)) {
                c.scope {
                    c.move(0,-145*lift)
                    for dx in [-1.0,1.0] {
                        thread(dx*30,-31,dx*18,-116,0x89592e,2)
                        thread(dx*30,-31,dx*43,-150,0xc58540,1.9)
                    }
                    let silk=CGMutablePath()
                    silk.move(to:point(-14,-111))
                    silk.addCurve(to:point(0,-211),control1:point(-77,-165),control2:point(-50,-211))
                    silk.addCurve(to:point(14,-111),control1:point(50,-211),control2:point(77,-165))
                    silk.closeSubpath()
                    c.setFillColor(color(0xb52824));c.addPath(silk);c.fillPath()
                    c.line(silk,0x80261e,2.4)
                    for sign in [-1.0,1.0] {
                        let stripe=CGMutablePath()
                        stripe.move(to:point(0,-210))
                        stripe.addCurve(to:point(sign*11,-112),control1:point(sign*38,-209),control2:point(sign*40,-161))
                        stripe.addCurve(to:point(0,-210),control1:point(sign*22,-162),control2:point(sign*17,-209))
                        c.setFillColor(color(0xffe4a4));c.addPath(stripe);c.fillPath()
                    }
                    figure(.star,0,-147,26)
                    enamel(box(-16,-116,32,8),3,0xffbd51,0x7b4121,2)
                    c.setFillColor(color(0xffffff,0.36))
                    c.fillEllipse(in:box(-34,-196,12,16))
                }
            }
            // The conductor comes from his painted cab, clipped at the basket rim.
            c.scope {
                c.move(-1,-30)
                c.rotate(by:0.045*sin(t*2))
                let head=CGMutablePath()
                head.move(to:point(-24,-32))
                head.addCurve(to:point(17,-42),control1:point(-18,-61),control2:point(9,-64))
                head.addLine(to:point(23,-25));head.addLine(to:point(22,3))
                head.addLine(to:point(-20,3));head.addLine(to:point(-21,-21))
                head.addCurve(to:point(-24,-32),control1:point(-32,-18),control2:point(-35,-31))
                c.addPath(head);c.clip()
                c.paint(image(.engine),box(-43,-74,145,131))
                c.dot(-23,-27,6,0xf7d6ab,0.55)
            }
            enamel(box(-30,-34,60,33),6,0xb76d36,0x6a311b,2.2)
            for y in [-25.0,-17,-9] {thread(-26,y,26,y,0xe6974e,3)}
            for x in [-19.0,-9,1,11,21] {thread(x,-31,x,-4,0x865026,1.5)}
            enamel(box(-34,-37,68,9),4,0xf9ba65,0x803916,1.8)
            figure(.bow,0,-9,26)
        }
    }
}
