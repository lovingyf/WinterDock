import Foundation
import CoreGraphics

// A coach and its two seats share one coordinate system while stopping,
// boarding, waiting for the cat and pulling out of the station.
struct Homebound {
    let w:Double,h:Double,t:Double,late:Bool
    init(_ s:Story) {
        w=s.span;h=min(58,w/14,max(34,s.opts.size*1.16));t=s.age;late=s.lateCat
    }
    var depot:Double {0.055*w}
    var doorway:Double {depot+0.41*h}
    var stop:Double {0.45*w+2.6*h}
    var departure:Double {late ? 16.6:14.15}
    var arrived:Double {ease((t-0.52)/4.95)}
    var early:Double {late ? h*0.62*ease((t-13.05)/1.26):0}
    // Move only after the final passenger is seated. At the right edge
    // every coach is already beyond the frame before the train resets.
    var leaving:Double {
        let p=limit((t-departure)/(21.23-departure))
        return p*p*(1.68-0.68*p)
    }
    var travel:Double {arrived*(stop+1.20*h)+early+leaving*(w+5.98*h-stop)}
    var engine:Double {travel-1.2*h}
    var moonTrain:Double {ease((t-departure+1.8)/6.05)}
    var up:Double {ease((t-departure+1.87)/1.96)}
    var signal:Double {
        let brake=late ? ease((t-12.8)/0.23)-ease((t-13.69)/0.25):0
        return brake+ease((t-departure+0.63)/0.37)
    }
    var windows:Double {1-ease((t-20.50)/1.41)}
    func coach(_ i:Int) -> Double {engine-h*(1.12+1.81*Double(i))}
    func seat(_ index:Int) -> Double {coach(index/2)+h*(index%2==0 ? 0.386:-0.386)}
    static let riders:[Friend]=[.penguin,.ginger,.rabbit,.squirrel,.kitten]
    func boarding(_ index:Int) -> Boarding {
        let start=[4.65,5.97,7.32,8.77,late ? 13.59:10.46][index]
        let end=[7.93,9.16,10.46,11.69,late ? 16.04:13.28][index]
        return Boarding(who:Self.riders[index],start:start,end:end,t:t,origin:doorway,seat:seat(index),h:h)
    }
}

struct Boarding {
    let who:Friend,start:Double,end:Double,t:Double,origin:Double,seat:Double,h:Double
    var approach:Double {limit((t-start)/(end-start-0.62))}
    var board:Double {limit((t-end+0.62)/0.62)}
    var distance:Double {max(0,seat-origin-0.48*h)}
    var hops:Hop {
        let count=max(1,min(6,Int(ceil(distance/(h*1.16)))))
        return Hop(count,approach)
    }
    var x:Double {
        let p:Double
        switch who {
        case .rabbit,.squirrel,.ginger:p=hops.progress
        default:p=ease(approach)*0.65+approach*0.35
        }
        let before=origin+distance*p
        return before+(seat-before)*Hop(1,board).progress
    }
    var arc:Double {Hop(1,board).arc}
    // Behind the sill only after the feet clear its top edge.
    var seated:Bool {board>=1}
    var foot:Double {1-h*(0.19*Hop(1,board).progress+0.309*arc)}
}

extension Scene {
    func lastTrain(_ s:Story) {
        let trip=Homebound(s)
        let w=trip.w,h=trip.h
        winterSky(s,h,196,true)
        if depth>0 {
            firGroup(w*0.964,h*1.24)
            figure(.fir,w*0.145,0,h*0.86)
        }
        // A thin snow lip under the track ties the rails into the Dock.
        Self.snowbank(c,in:box(0,-4.5,w,6),night:s.night)
        trail(s,preview:false)
        if lamps {
            let n=max(3,Int(ceil(w/82)))
            for i in 0..<n {
                let x=(Double(i)+0.5)*82
                let fade=1-ease((t-19.5-x/w*1.36)/1.35)
                fadeIn(fade*ease((w-x-5)/25)*ease((t-x/w*0.76)/0.68)) {
                    spill(x,4,12,5,0xffb741,0.65)
                    c.dot(x,4,1.75,0xae6127)
                    c.dot(x,4,1.28,0xffe19d)
                }
            }
        }
        let stationPower=ease(t/0.76)*trip.windows
        if depth>0 {
            bench(w*0.192,h)
            firGroup(trip.depot-h*0.35,h*1.19)
        }
        lamppost(w*0.956,h*1.19,stationPower)
        if w/h>16.5 {lamppost(w*0.236,h*1.06,stationPower)}
        c.scope {
            c.clip(to:box(0,-196,w,205))
            for i in (0..<3).reversed() {
                let x=trip.coach(i)
                let visibility=ease((x+0.73*h)/(1.13*h))*ease((w-x+0.70*h)/(1.28*h))
                fadeIn(visibility) {coach(trip,i)}
            }
            if trip.engine<w+1.1*h {
                let visibility=ease((trip.engine+0.94*h)/(1.15*h))*ease((w-trip.engine+0.22*h)/h)
                fadeIn(visibility) {train(Walk(x:trip.engine,distance:trip.travel),h,tender:false)}
            }
            for i in Homebound.riders.indices {
                let run=trip.boarding(i)
                if t>=run.start && !run.seated {catchTrain(run)}
            }
            fadeIn(ease((w-trip.coach(2)+h*0.70)/(h*1.28))) {conductorBird(trip)}
            homeSleigh(trip)
        }
        holidayHouse(.depot,trip.depot,h*1.39,s,stationPower)
        if depth>0 {figure(.parcel,trip.depot-0.46*h,1,h*0.31)}
        lamppost(trip.depot+0.65*h,h*0.95,ease(t/0.51))
        if trip.late && t>=13.6 {powder(trip.doorway,0,h*0.6,t-13.6,-1)}
        let goodnight=ease((t-20.75)/0.83)
        fadeIn(goodnight) {
            caption("今天也辛苦啦，我们一起回家吧。",w*0.5,-max(42,h*(1.12+0.14*goodnight)))
        }
    }

    private func bench(_ x:Double,_ h:Double) {
        c.scope {
            c.move(x,0);c.scaleBy(x:h/100,y:h/100)
            for dx in [-25.0,25] {
                thread(dx,-33,dx,-1,0x343c36,4)
                thread(dx,-10,dx+4,-1,0x343c36,3)
            }
            for y in [-35.0,-27,-16] {
                enamel(box(-36,y,72,6.5),2,0xb5562b,0x6c3918,1.8)
                thread(-32,y+1,32,y+1,0xefac64,1.4)
            }
            thread(-32,-36,26,-36,0xfffcf2,3.5)
        }
    }

    private func coach(_ trip:Homebound,_ index:Int) {
        let x=trip.coach(index),h=trip.h
        guard x > -h && x<trip.w+h else {return}
        c.scope {
            c.move(x,1);c.scaleBy(x:h/100,y:h/100)
            let paint=index==1 ? 0x9f2c22:0x15493c
            let trim=index==1 ? 0xdd4932:0x357455
            let edge=0x632f19,gold=0xf5bf5f
            if index<2 {thread(-106,-21,-75,-21,edge,4)}
            for wx in [-57.0,57] {
                c.scope {
                    c.move(wx,-12.5);c.rotate(by:trip.travel*100/(h*12.5))
                    c.dot(0,0,12.5,0x512e22);c.dot(0,0,10.7,0xd59341);c.dot(0,0,8.25,0x542e19)
                    for i in 0..<4 {
                        let a=Double(i)*Double.pi/4
                        thread(-8*cos(a),-8*sin(a),8*cos(a),8*sin(a),0xfad587,1.49)
                    }
                    c.dot(0,0,3.9,gold);c.dot(0,0,2.6,0xac2a19)
                }
            }
            enamel(box(-84,-90,168,71),7,paint,edge,2.5)
            enamel(box(-81,-44,162,22),2,trim)
            for y in [-85.0,-38,-23] {thread(-80,y,80,y,gold,2)}
            for px in [-77.0,0,77] {
                thread(px,-80,px,-41,gold,2.8)
                c.dot(px,-30,2.05,gold)
            }
            for i in 0...1 {
                let seat=index*2+i,px=i==0 ? 38.6:-38.6
                let window=box(px-30,-81,60,42)
                let path=CGPath(roundedRect:window,cornerWidth:6,cornerHeight:6,transform:nil)
                c.scope {
                    c.addPath(path);c.clip()
                    c.setFillColor(color(lamps ? 0xfac479:0x5b6775));c.fill(window)
                    if lamps {glow(px,-61,40,0.78)}
                    for sign in [-1.0,1] {
                        let a=px+sign*30
                        c.setFillColor(color(0xab3424))
                        c.addPath(polygon([(a,-82),(a-sign*12,-82),(a-sign*3,-54),(a-sign*6,-39),(a,-39)]));c.fillPath()
                    }
                    if seat<Homebound.riders.count {
                        let run=trip.boarding(seat)
                        if run.seated {
                            let foot=(run.foot-1)*100/h
                            passenger(run.who,px,foot,59.5,max(0,t-run.end))
                        }
                    } else {
                        figure(.parcel,px-10,-36,29);figure(.parcel,px+15,-38,23)
                    }
                }
                c.line(path,edge,3.6);c.line(path,gold,1.85)
                thread(px-27,-37,px+27,-37,0xffecae,1.8)
                if lamps {spill(px,-61,42,32,0xffc373,0.11)}
            }
            figure(.star,0,-23,15)
            enamel(box(-87,-95,174,11),5,0x9b2f21,edge,2)
            thread(-83,-91,83,-91,0xfe9c41,2.1)
            Self.snowbank(c,in:box(-87,-102,174,12),night:nightSnow)
            if index==2 {
                let hue=trip.signal>0.5 ? 0x57de89:0xec4533
                enamel(box(-88,-49,9,16),3,edge)
                c.dot(-84,-41,4.8,hue)
                spill(-84,-41,14,14,hue,0.67)
            }
        }
    }

    private func passenger(_ f:Friend,_ x:Double,_ y:Double,_ h:Double,_ seated:Double) {
        let wave=sin(seated*3.1)*ease(seated/0.48)
        switch f {
        case .penguin:penguinStride(x,y,h,1,0,0,time:seated)
        case .rabbit:c.scope {c.move(0,y-1);quietRabbit(x,h*1.24,1,seated,max(0,wave)*0.4)}
        case .squirrel:c.scope {c.move(0,y-1);quietSquirrel(x,h*1.24,1,seated,max(0,wave)*0.4)}
        case .kitten:resting(.catCrouch,x,y,h*0.70,1,seated,attention:max(0,wave)*0.4)
        case .ginger:
            let joints=CookiePose(arms:-0.4+0.63*wave,legs:0.75)
            articulatedCookie(Walk(x:x,lean:0.054*wave),h,y,joints)
        default:break
        }
    }
    private func catchTrain(_ run:Boarding) {
        let h=run.h,x=run.x,p=run.approach,k=run.board
        let size=h*(0.73-0.135*ease(k))
        let fromDoor=ease((t-run.start)/0.19)
        let going=1-ease((k-0.04)/0.44)
        let hoper=run.hops
        fadeIn(fromDoor) {
            shade(x,h*0.26,0.19*going)
            c.scope {
                if k>=0.56 {c.clip(to:box(x-h,-3*h,2*h,2.607*h+1))}
                let hop=k>0 ? Hop(1,k):hoper
                let ground=k>0 ? run.foot:1
                switch run.who {
                case .penguin:
                    let skating=(1-ease((p-0.72)/0.28))*ease(p/0.13)
                    penguinTravel(x,ground,size,1,x-run.origin,k>0 ? 0:motionWeight(p,0,1),skating,t)
                    if p>0.71 {powder(x-h*0.27,0,h*0.59,(p-0.71)*2.6,-1)}
                case .rabbit,.squirrel:
                    let rabbit=run.who == .rabbit
                    boundAcross(hop,x,ground-(k>0 ? 0:hop.arc*h*(rabbit ? 0.255:0.19)),size,1,rabbit)
                case .ginger:
                    let j=CookiePose(arms:-0.67+0.98*hop.arc,legs:0.90-hop.arc*0.47)
                    articulatedCookie(Walk(x:x,lift:k>0 ? 0:h*0.22*hop.arc),size,ground,j)
                case .kitten:
                    catStride(x,ground,size,1,x-run.origin,k>0 ? 0:motionWeight(p,0,1),
                              lower:k>0 ? 0.65*(1-hop.arc):0,reach:k>0 ? hop.arc:0,time:t)
                default:break
                }
            }
        }
    }

    private func conductorBird(_ trip:Homebound) {
        let h=trip.h
        let u=ease((t-6.54)/4.73)
        let roof=trip.coach(2)-h*0.38
        let x=roof+(trip.w*0.57-roof)*(1-u)
        let y = -h*(0.95+0.43*(1-u)+sin(.pi*u)*1.14)
        let perch=ease((t-11.04)/0.34)
        fadeIn(ease((t-6.51)/0.51)*(1-perch)) {bird(x,y,h*0.54,-1,true,mail:false)}
        fadeIn(perch) {sprite(.perched,x,y,h*0.44,0,1)}
    }

    private func homeSleigh(_ trip:Homebound) {
        let h=trip.h*0.85,w=trip.w
        let start=w*0.802,seat=start+h*1.29
        let walk=ease((t-5.2)/1.75)
        let mount=limit((t-7.02)/0.91)
        let away=trip.moonTrain
        let x=start-(start+2.08*h)*away
        if mount<1 {
            let arc=4*mount*(1-mount)
            let approach=0.84-0.38*walk
            let santaX=seat+h*(approach-(approach+0.024)*ease(mount))
            let y=1-h*(0.40*arc+0.205*ease(mount))
            // Change to the seated pose at the apex. His feet pass behind
            // the red side panel instead of dissolving into a second sleigh.
            if t<5.20 {
                let fold=ease((t-4.07)/0.46)
                sprite(fold<0.55 ? .reading:.waving,santaX,y,h,-0.058*sin(.pi*fold),-1)
            } else if mount<0.49 {
                bipedStride(true,santaX,y,h,-1,h*0.38*walk,motionWeight(t,5.2,6.95),
                            lower:mount>0 ? (1-arc)*0.5:0,carry:0.3,time:t)
            } else {
                resting(.santaSeat,santaX,y,h*0.80,-1,t)
            }
            c.scope {
                c.move(start,0);c.scaleBy(x:-1,y:1)
                let nod=ease((t-2.06)/0.85)*(1-ease((t-3.76)/0.52))
                walkingDeer(size:h,walk:Walk(x:0),affection:0,nod:nod)
            }
            let tuck=ease((mount-0.23)/0.36)
            if tuck>0 {
                fadeIn(tuck) {
                    sprite(.sack,seat+h*0.285,y-h*0.18+0.22*h*arc,h*0.54,-0.09*arc)
                }
            }
            c.scope {
                c.move(seat,1)
                c.scaleBy(x:-h*0.96/292,y:h*0.96/292)
                c.move(-155,-292)
                let panel=polygon([(0,123),(38,122),(77,125),(107,141),(129,159),(144,188),
                                   (162,199),(196,205),(220,200),(238,189),(251,158),(261,136),
                                   (288,122),(310,122),(310,292),(0,292)])
                c.addPath(panel);c.clip()
                c.paint(image(.sleigh),box(0,0,310,292))
            }
            let reins=CGMutablePath()
            reins.move(to:point(seat-h*0.33,-h*(0.45+0.12*ease(mount))))
            reins.addQuadCurve(to:point(start-h*0.08,-h*0.47),control:point(start+h*0.40,-h*0.21))
            c.line(reins,0x963c1e,max(1.25,h*0.042));c.line(reins,0xf6c363,max(0.55,h*0.018))
            return
        }
        let altitude=trip.up*(1.74+0.074*sin(t*2.35))
        fadeIn(ease((x+1.88*h)/(1.98*h))) {
            team(x,h,-1,start-x,limit(trip.up*1.8),altitude,altitude,nil)
        }
        if trip.up>0 && trip.up<1 {powder(start,0,h,t-trip.departure+1.77,1)}
    }
}
