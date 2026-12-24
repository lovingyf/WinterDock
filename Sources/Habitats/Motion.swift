import Foundation
import CoreGraphics

// Each jump has a planted takeoff and landing. Travel only happens in the air.
struct Hop {
    let beat:Double, air:Double, progress:Double, arc:Double
    init(_ count:Int,_ elapsed:Double) {
        let n=Double(count),t=limit(elapsed)*n
        let i=min(floor(t),n-1)
        beat=t-i
        air=limit((beat-0.16)/0.62)
        progress=(i+0.7*air+0.3*ease(air))/n
        arc=4*air*(1-air)
    }
}

extension Story {
    func candyRoute(_ other:Bool=false)->CandyRoute {
        let area=lane(other),h=visitorSize
        let right=hasScenery && buildingX>span/2
        let a=max(area.left+h*0.54+1,second == nil ? span*(right ? 0.11:0.20):area.left)
        let b=min(area.right-h*0.54-1,second == nil ? span*(right ? 0.80:0.89):area.right)
        return CandyRoute(a,b,h,right)
    }
}

struct CookiePose {
    var arms:Double = -0.77
    var legs:Double = 0.90
    var balance:Double = 0
    var bend:Double = 0
}

struct CandyRoute {
    let left:Double, right:Double, h:Double, startsLeft:Bool, steps:Int
    init(_ a:Double,_ b:Double,_ size:Double,_ forward:Bool,steps fixed:Int?=nil) {
        left=a;right=max(a,b);h=size;startsLeft=forward
        steps=fixed ?? max(1,Int(ceil((right-left)/(h*1.42))))
    }
    func tile(_ i:Int)->Double {left+(right-left)*Double(i)/Double(steps)}
    // Short-short-high, a one-foot landing, then a look back before the next run.
    func step(_ time:Double)->Walk {
        let rhythm=[0.59,0.54,0.77,1.02]
        let group=rhythm.reduce(0,+)
        let duration=Double(steps/4)*group+rhythm.prefix(steps%4).reduce(0,+)
        let period=duration+1.46
        let run=time/period
        var t=phase(run)*period
        let dir=Int(run).isMultiple(of:2)==startsLeft ? 1.0 : -1.0
        if t>=duration {
            let rest=t-duration
            let turn=ActorTurn(from:dir,to:-dir,amount:(rest-0.3)/0.95)
            return Walk(x:dir>0 ? right:left,facing:turn.facing,joints:CookiePose(),turn:turn.active ? turn:nil)
        }
        let section=Int(t/group)
        t-=Double(section)*group
        var i=0
        while i<3 && t>=rhythm[i] {t-=rhythm[i];i+=1}
        let index=min(steps-1,section*4+i)
        let airtime=[0.37,0.33,0.48,0.41][i]
        let u=limit((t-0.11)/airtime)
        let arc=4*u*(1-u)
        let start=dir>0 ? index:steps-index
        let travel=0.72*u+0.28*ease(u)
        let x=tile(start)+dir*travel*(right-left)/Double(steps)
        let landing=t-airtime-0.11
        let crouch=ease(t/0.075)*(1-ease((t-0.075)/0.105))
                   + ease((landing+0.065)/0.12)*(1-ease((landing-0.035)/min(0.115,rhythm[i]-airtime-0.145)))
        let leap=ease((t-0.055)/0.135)*(1-ease((landing+0.11)/0.15))
        let balance=i==3 ? ease((landing-0.09)/0.17)*(1-ease((landing-0.35)/0.15)):0
        let joints=CookiePose(arms:-0.77-0.20*crouch+1.17*leap+0.82*balance,
                              legs:0.90-0.52*crouch-(i==2 ? 0.92:0.32)*leap,
                              balance:balance,bend:0.19*crouch-0.055*leap)
        let lean=0.047*sin((t-0.62)*13)*balance+0.065*sin(tau*u)
        return Walk(x:x,facing:dir,lift:arc*h*[0.23,0.19,0.32,0.26][i],lean:dir*lean,joints:joints)
    }
}

struct RabbitRun {
    let t:Double,dir:Double,x:Double,ball:Double,r:Double,rotation:Double
    let push:Double,back:Hop
    init(_ area:Lane,_ h:Double,_ direction:Double,_ time:Double) {
        t=time.truncatingRemainder(dividingBy:12);dir=direction
        let distance=min(h*4.9,max(0,area.width-1.86*h),area.width*0.50)
        let offset=min(max(h*0.61,area.width*0.13),max(h*0.61,area.width-distance-1.23*h))
        let start=dir>0 ? area.left+offset:area.right-offset
        let p=limit((t-0.66)/4.65)
        let strokes=ceil(max(3,distance/(h*0.66)))
        push=phase(p*strokes)
        // Let the ball coast between shoves instead of stopping eight times.
        let progress=0.64*ease(p)+0.36*(floor(p*strokes)+ease(push))/strokes
        back=Hop(max(1,Int(ceil(distance/(1.4*h)))),(t-8.73)/2.67)
        x=start+dir*distance*(progress-back.progress)
        r=h*(0.225+0.095*progress)
        // The ball is tangent to the outstretched paws and rolls as its radius grows.
        ball=start+dir*(distance*progress+0.345*h+r)
        rotation=dir*(distance+0.095*h)/(0.095*h)*log(r/(h*0.225))
    }
}

struct ForestRun {
    let tree:Double,dir:Double,x:Double,t:Double,hop:Hop,departure:Double
    init(_ area:Lane,_ h:Double,_ home:Double,_ time:Double) {
        t=time.truncatingRemainder(dividingBy:12)
        tree=area.fit(home,h*0.67)
        dir=tree>area.x(0.5) ? 1:-1
        let perch=area.fit(tree-dir*h*0.49,h*0.56)
        let start=area.fit(perch-dir*min(h*4.4,area.width*0.5),h*0.58)
        let n=max(1,Int(ceil(abs(start-perch)/(h*1.5))))
        let returning=t>=8.15
        let duration=Double(n)*0.56
        departure=2.72-duration
        hop=Hop(n,(t-(returning ? 8.15:departure))/duration)
        x=start+(perch-start)*(returning ? 1-hop.progress:hop.progress)
    }
}

extension Scene {
    func cookie(_ step:Walk,_ h:Double,_ ground:Double=1) {
        shade(step.x,h*0.30*(1-step.lift/h),0.16-0.24*step.lift/h)
        turningActor(.ginger,step.x,ground-step.lift,h,step.turn) {articulatedCookie(step,h,ground,step.joints)}
    }
    func rabbitPose(_ pose:Sprite,_ x:Double,_ y:Double,_ h:Double,_ dir:Double,_ tilt:Double=0) {
        let scale:Double
        switch pose {
        case .bound:scale=0.67
        case .crouch:scale=0.68
        case .land:scale=0.78
        case .brace:scale=0.84
        case .pushing:scale=0.81
        default:scale=1
        }
        sprite(pose,x,y,h*scale,tilt*dir,dir)
    }
    func snowBuilder(_ run:RabbitRun,_ h:Double) {
        let x=run.x,t=run.t,d=run.dir,ball=run.ball
        let back=run.back
        let turn=t>8.67 && t<11.62
        let face=turn ? -d:d
        let pop=Hop(1,(t-5.64)/0.89)
        let rise=0.25*pop.arc+0.29*back.arc
        var pose:Sprite = .bunny
        if t>=5.51 && t<6.53 {pose=pop.air>0 && pop.air<1 ? .brace:.crouch}
        if t>8.31 && t<8.67 {pose = .brace}
        shade(x,h*(0.30-rise*0.31))
        let pushing=t>0.4 && t<5.51
        if pushing {
            pushBall(x,h,d,run.push,limit((t-0.66)/4.65))
        } else if t>=8.67 && t<11.43 {
            boundAcross(back,x,1-h*rise,h,face,true)
        } else {
            rabbitPose(pose,x,1-h*rise,h,face)
        }
        let alpha=ease(t/0.36)*(1-ease((t-10.38)/1.0))
        fadeIn(alpha) {
            roll(ball,run.r,run.rotation*run.r)
            guard t>5.81 else {return}
            let u=limit((t-5.81)/0.68)
            let top=0.4+0.428*u+0.3*4*u*(1-u)
            let center=ball-d*0.29*h*(1-u)
            let r=h*0.22*(0.3+0.7*ease(u/0.55))
            c.dot(center,-h*top,r,0xd8ecfc)
            c.dot(center-0.01*h,-h*(top+0.012),r*0.92,0xffffff)
            if t>=6.49 {
                for side in [-1.0,1.0] {c.dot(ball+h*0.081*side,-0.86*h,h*0.026,0x503934)}
            }
        }
        if t>6.6 && t<11.85 {
            let take=ease((t-8.28)/0.42)
            let mouth=x+d*h*(0.36-0.725*ease((t-8.57)/0.22))
            let aboutFace=1-2*ease((t-8.57)/0.22)
            let level=turn ? 0.328-0.071*back.arc+0.036*sin(tau*back.air):pose == .bunny ? 0.57:0.32
            let y=0.75+(level+rise-0.75)*take
            fadeIn(ease((t-6.6)/0.25)*(1-ease((t-11.22)/0.39))) {
                sprite(.carrot,ball-d*h*0.07+(mouth-ball+d*h*0.07)*take,-h*(y-0.07),0.147*h,-0.12*aboutFace*d,-d*aboutFace)
            }
        }
    }

    func squirrelPose(_ key:Sprite,_ x:Double,_ y:Double,_ h:Double,_ d:Double,_ tilt:Double=0) {
        let scale:Double
        switch key {
        case .coil:scale=0.60
        case .leap:scale=0.59
        case .springUp:scale=0.67
        case .grip:scale=0.80
        case .climbing:scale=0.82
        default:scale=0.74
        }
        sprite(key,x,y,h*scale,tilt*d,d)
    }
    func decorator(_ run:ForestRun,_ h:Double) {
        let x=run.x,d=run.dir,t=run.t,tree=run.tree
        sprite(.evergreen,tree,1,h*1.32)
        let jump=run.hop
        let returning=t>=7.36 && t<10.77
        let face=returning ? -d:d
        let first=ease((t-2.88)/0.37)
        let second=ease((t-3.58)/0.39)
        let down=limit((t-7.36)/0.55)
        let up=(0.29*first+0.34*second)*(1-down*down)
        let lift=up+0.23*jump.arc+0.16*4*down*(1-down)
        let pose:Sprite
        if t>=2.78 && t<7.91 {
            if down>0 {pose = down<0.42 ? .springUp:.leap}
            else if t>3.58 && t<4.54 {pose = .climbing}
            else {pose = .grip}
        }
        else if (t>=2.72 && t<=8.15) || (t>=run.departure-0.16 && t<run.departure) {pose = .coil}
        else if t>=10.91 {pose = .nibble}
        else {pose = .alert}
        let reach=0.13*h*(first+second)*0.5*(1-ease(down))
        let angle = -0.08*sin(tau*first)-0.06*sin(tau*second)+0.18*sin(Double.pi*down)
        shade(x,h*0.32,0.16*limit(1-1.7*lift))
        if jump.beat>0 && jump.beat<1 {
            boundAcross(jump,x,1-h*lift,h,face,false)
        } else {
            if t>=2.78 && t<7.36 {
                climbingSquirrel(x+reach*d,1-h*lift,h,face,(first+second)*0.5,
                                  motionWeight(t,2.88,3.25)+motionWeight(t,3.58,3.97))
            } else {squirrelPose(pose,x+reach*d,1-h*lift,h,face,angle)}
        }
        if t>=4.54 {
            fadeIn(1-ease((t-10.24)/1.44)) {
                if lamps {glow(tree,-1.31*h,h*0.44,0.65)}
                figure(.star,tree,-1.22*h,h*0.23)
                if lamps {
                    glint(tree,-1.35*h,h*0.10,0.6)
                    for i in 0..<5 {
                        let strength=ease((t-4.6-Double(i)*0.24)/0.32)
                        glow(tree+sin(Double(i)*3.7)*0.24*h,-h*(1-Double(i)*0.17),h*0.19,0.78*strength)
                    }
                }
            }
        }
    }

    // Align all four poses using the lower corners of the gift box. The bell
    // starts its pendulum motion at paw contact and settles before the next tap.
    func kitten(_ x:Double,_ h:Double,_ time:Double,_ dir:Double,bell:Bool=true,tap:Double?=nil) {
        let t=phase(time/9)*9
        let first=tap ?? 1.39
        let k=tap == nil ? t:time
        let dt=k-first
        func tapWeight(_ delta:Double)->Double {
            ease((delta+0.16)/0.20)*(1-ease((delta-0.10)/0.31))
        }
        let strike=tapWeight(dt)+(bell ? tapWeight(dt-1.18):0)
        let peek=ease((t-0.18)/0.60)*(1-ease((t-8.36)/0.54))
        let doze=ease((t-5.15)/0.68)*(1-ease((t-7.80)/0.48))
        boxCat(x,h,dir,peek,strike,doze)
        guard bell else {return}
        func impulse(_ age:Double)->Double {
            age<0 ? 0:sin(age*8.2)*exp(-age*1.65)
        }
        let swing=impulse(dt)*1.13+impulse(dt-1.18)*0.84
        let bx=x+dir*h*0.43,by = -h*0.43
        let ex=bx+dir*h*(0.079+0.32*sin(swing)),ey=by+h*0.32*cos(swing)
        let ribbon=CGMutablePath()
        ribbon.move(to:point(bx,by));ribbon.addQuadCurve(to:point(ex,ey),control:point((bx+ex)/2,by+h*0.14))
        c.line(ribbon,0xb72935,max(0.8,h*0.033))
        sprite(.bell,ex,ey+0.10*h,h*0.235,-swing*dir)
    }
}
extension Scene {
    // All pieces rotate as rigid parts in the same coordinates as the illustration.
    private func piece(_ key:Sprite,_ path:[CGPoint],pivot:CGPoint = .zero,angle:Double=0) {
        let img=image(key)
        c.scope {
            if angle != 0 { c.pivot(pivot.x,pivot.y,angle) }
            let outline=CGMutablePath()
            outline.addLines(between:path);outline.closeSubpath()
            c.addPath(outline);c.clip()
            c.paint(img,box(0,0,Double(img.width),Double(img.height)))
        }
    }

    func articulatedCookie(_ step:Walk,_ h:Double,_ ground:Double,_ j:CookiePose) {
        let a=j.legs, b=a-1.04*j.balance
        let toeA=209+60*sin(a)+27*cos(a)+33
        let toeB=209+51*sin(b)+30*cos(b)+34
        let scale=h/295
        let hip=134-13*j.balance
        c.scope {
            c.move(step.x,ground-step.lift);c.scaleBy(x:scale*step.facing,y:scale)
            c.move(-hip,7-max(toeA,toeB))
            let inward=14*ease(a/0.9)
            c.move(inward,0)
            piece(.cookie,[point(0,189),point(72,189),point(82,178),point(126,184),point(132,217),point(126,234),point(125,282),point(0,282)],pivot:point(100,209),angle:-a)
            c.move(-2*inward,0)
            piece(.cookie,[point(148,206),point(158,180),point(192,180),point(263,207),point(263,282),point(150,282)],pivot:point(172,209),angle:b)
            c.move(inward,0)
            c.pivot(136,208,j.bend+step.lean*step.facing-0.09*j.balance)
            piece(.cookie,[point(0,95),point(57,95),point(109,121),point(107,164),point(0,170)],pivot:point(95,140),angle:j.arms)
            piece(.cookie,[point(182,112),point(213,80),point(263,80),point(263,155),point(180,159)],pivot:point(181,129),angle:-j.arms)
            piece(.cookie,[point(97,110),point(160,98),point(185,113),point(193,130),point(188,176),point(189,214),point(173,231),point(136,239),point(94,232),point(83,212),point(84,173),point(88,156),point(88,129)])
            piece(.cookie,[point(59,0),point(202,0),point(202,76),point(190,91),point(174,108),point(151,117),point(111,117),point(91,111),point(74,97),point(59,86)],pivot:point(137,110),angle:-j.bend*0.44)
        }
    }

    func boxCat(_ x:Double,_ h:Double,_ dir:Double,_ peek:Double,_ strike:Double,_ doze:Double) {
        c.scope {
            c.move(x,1);c.scaleBy(x:dir*h/300,y:h/300);c.move(-130,-296)
            // Fixed lid, rim, ribbon and left paw. Clip the rising kitten behind the rim.
            piece(.sit,[point(0,0),point(214,0),point(214,23),point(178,91),point(89,55),point(74,126),point(58,168),point(38,296),point(0,296)])
            let inside=CGMutablePath()
            inside.addLines(between:[point(54,161),point(79,59),point(199,32),point(162,137),point(238,172),point(62,178)])
            inside.closeSubpath()
            c.setFillColor(color(0x613312));c.addPath(inside);c.fillPath()
            c.scope {
                c.clip(to:box(36,0,216,176))
                c.move(6*strike,52*(1-peek)+10*strike+11*doze)
                c.pivot(145,150,0.13*strike+0.10*doze)
                if doze>0.88 {
                    c.move(-6,-13)
                    piece(.nap,[point(53,171),point(87,129),point(87,81),point(134,93),point(184,85),point(218,58),point(220,101),point(228,158),point(210,171),point(77,170)])
                } else {
                    piece(.sit,[point(61,174),point(79,134),point(85,110),point(82,79),point(89,59),point(121,65),point(164,56),point(198,27),point(201,66),point(222,97),point(228,119),point(218,147),point(232,179)])
                }
            }
            piece(.sit,[point(32,160),point(97,175),point(231,170),point(252,169),point(260,178),point(260,300),point(28,300)])
            piece(.sit,[point(97,172),point(103,151),point(139,150),point(155,161),point(152,184),point(115,184)])
            if strike<0.18 {
                piece(.sit,[point(185,179),point(184,161),point(200,152),point(219,154),point(225,170),point(222,181)])
            } else {
                c.scope {
                    c.move(-26*(1-strike),-4)
                    c.pivot(211,164,0.48*(1-strike))
                    c.clip(to:box(180,141,115,42+38*strike))
                    piece(.reach,[point(205,174),point(224,154),point(237,155),point(273,176),point(289,191),point(286,216),point(260,216),point(245,192)])
                }
            }
        }
    }
}
extension Scene {
    // Forepaws stay on the rolling ball. The rear foot recovers under the hip
    // while the body tips around the forepaws, with a small lag at the ears.
    func pushBall(_ x:Double,_ h:Double,_ d:Double,_ phase:Double,_ progress:Double) {
        let load=sin(tau*phase)
        let lift=pow(sin(Double.pi*limit((phase-0.44)/0.54)),2)
        c.scope {
            c.move(x,1);c.scaleBy(x:d*h/330,y:h/330)
            c.move(-140,-261)
            c.pivot(254,150,-0.026*load+0.032*lift)
            piece(.pushing,[point(0,189),point(64,162),point(111,195),point(94,239),point(87,267),point(0,269)],
                  pivot:point(78,201),angle:0.24*load+0.17*lift)
            piece(.pushing,[point(0,111),point(140,99),point(132,85),point(161,44),point(218,70),point(232,118),point(239,137),point(177,159),point(205,223),point(193,265),point(106,262),point(99,230),point(59,240),point(11,234),point(0,226)])
            piece(.pushing,[point(51,0),point(167,0),point(190,65),point(154,93),point(51,93)],pivot:point(162,78),angle:0.095*sin(tau*(phase-0.11)))
            piece(.pushing,[point(123,142),point(207,139),point(261,115),point(274,115),point(274,180),point(152,180)],pivot:point(155,163),angle:0.17*(1-progress))
        }
    }

    // The two animals share flight timing, but have different joint positions.
    func boundAcross(_ hop:Hop,_ x:Double,_ ground:Double,_ size:Double,_ dir:Double,_ rabbit:Bool) {
        let prepare=sin(.pi*limit(hop.beat/0.16))*(hop.beat<0.16 ? 1.0:0.0)
        let settle=sin(.pi*limit((hop.beat-0.78)/0.22))*(hop.beat>0.78 ? 1.0:0.0)
        let rear = -0.82+0.82*ease(hop.air/0.20)-0.90*ease((hop.air-0.36)/0.50)+0.08*(prepare+settle)
        let fore=(rabbit ? 1.50:0.38)-(rabbit ? 1.57:0.66)*ease(hop.air/0.25)+(rabbit ? 1.57:0.66)*ease((hop.air-0.48)/0.44)-0.12*(prepare+settle)
        let pitch = -0.11*sin(tau*hop.air)+0.025*(settle-prepare)
        let center=rabbit ? point(156,163):point(146,146)
        func rotate(_ p:CGPoint,_ pivot:CGPoint,_ angle:Double)->CGPoint {
            let dx=p.x-pivot.x,dy=p.y-pivot.y
            return point(pivot.x+dx*cos(angle)-dy*sin(angle),pivot.y+dx*sin(angle)+dy*cos(angle))
        }
        let rearToe=rotate(rotate(rabbit ? point(20,240):point(76,198),rabbit ? point(77,187):point(113,150),rear),center,pitch)
        let foreToe=rotate(rotate(rabbit ? point(302,145):point(294,182),rabbit ? point(196,156):point(208,148),fore),center,pitch)
        let bottom=max(rearToe.y,foreToe.y),scale=size/(rabbit ? 372:354)
        let airborne=ease((hop.beat-0.10)/0.11)*(1-ease((hop.beat-0.78)/0.11))
        fadeIn(1-airborne) {
            c.scope {
                c.move(x,ground);c.scaleBy(x:dir*(1+0.025*(prepare+settle)),y:1-0.055*(prepare+settle))
                sprite(rabbit ? .crouch:.coil,0,0,size*(rabbit ? 0.68:0.60))
            }
        }
        fadeIn(airborne) {c.scope {
            c.move(x,ground);c.scaleBy(x:dir*scale,y:scale)
            c.move(rabbit ? -156:-157,-bottom)
            c.pivot(center.x,center.y,pitch)
            if rabbit {
                piece(.bound,[point(0,154),point(84,151),point(107,197),point(96,248),point(0,248)],pivot:point(77,187),angle:rear)
                piece(.bound,[point(173,149),point(255,132),point(312,100),point(312,175),point(177,185)],pivot:point(196,156),angle:fore)
                piece(.bound,[point(22,37),point(90,61),point(165,92),point(193,53),point(271,61),point(286,103),point(277,129),point(250,155),point(200,174),point(173,202),point(65,218),point(46,191),point(20,164)])
                piece(.bound,[point(82,0),point(188,0),point(214,63),point(202,86),point(82,86)],pivot:point(197,71),angle:0.13*sin(tau*hop.air))
            } else {
                piece(.leap,[point(0,0),point(171,0),point(156,113),point(127,129),point(62,110),point(0,130)],pivot:point(132,108),angle:0.29*sin(tau*hop.beat-0.62))
                piece(.leap,[point(0,125),point(127,126),point(137,173),point(86,206),point(0,206)],pivot:point(113,150),angle:rear)
                piece(.leap,[point(190,130),point(255,133),point(312,136),point(312,196),point(210,179)],pivot:point(208,148),angle:fore)
                piece(.leap,[point(107,134),point(129,107),point(163,67),point(195,76),point(185,0),point(312,0),point(312,134),point(261,134),point(227,154),point(206,171),point(136,180),point(96,165)])
            }
        }}
    }
}
