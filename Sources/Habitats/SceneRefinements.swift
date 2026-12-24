import AppKit
import CoreGraphics

// Trim transparent gutters once on load; layout uses the visible prop footprint.
func loadPropTexture(_ url:URL)->CGImage {
    trimPropTexture(loadTexture(url))
}
func trimPropTexture(_ img:CGImage)->CGImage {
    let w=img.width,h=img.height
    let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                      space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(img,in:box(0,0,Double(w),Double(h)))
    let bytes=ctx.data!.assumingMemoryBound(to:UInt8.self)
    var left=w,top=h,right=0,bottom=0
    for y in 0..<h {for x in 0..<w {
        let at=(y*w+x)*4
        if bytes[at+3]<22 {bytes[at]=0;bytes[at+1]=0;bytes[at+2]=0;bytes[at+3]=0}
        if bytes[at+3]>50 {left=min(left,x);right=max(right,x);top=min(top,y);bottom=max(bottom,y)}
    }}
    return ctx.makeImage()!.cropping(to:box(Double(left),Double(top),Double(right-left+1),Double(bottom-top+1)))!
}
enum SquirrelHomeGeometry {
    static func height(_ size:Double)->Double {size*0.60}
    static func platformHeight(_ size:Double)->Double {height(size)*0.80}
}
struct PenguinSkateRoute {
    let start:Double,distance:Double
    init(start:Double,lane:Lane,h:Double) {
        self.start=start
        distance=max(0,min(h*8.5,(lane.right-h*0.8-start)*0.88))
    }
    func x(_ pose:Double)->Double {start+distance*(ease((pose-3)/5)-ease((pose-10)/5))}
}
// One hook carries the same fish all the way to the bucket. Only after it drops
// below the rim does the empty line return to the water.
struct PenguinCatchPose {
    let hand:CGPoint,tip:CGPoint,hook:CGPoint,fish:CGPoint
    let fishVisible:Bool,deposited:Bool,turn:Double
    init(x:Double,bucket:Double,h:Double,u:Double) {
        let lift=ease(u/3),swing=ease((u-3)/2),lower=ease((u-5)/1.4),reset=ease((u-7)/2)
        turn=swing*(1-reset)
        let idleHand=point(x-h*0.23,-h*0.45),idleTip=point(x-h*0.94,-h*0.64)
        let highTip=point(x-h*0.60,-h*1.22)
        let carryTip=point(highTip.x+(bucket-highTip.x)*swing,highTip.y+h*0.24*swing)
        hand=point(idleHand.x+h*0.46*turn,idleHand.y-h*0.06*sin(.pi*turn))
        let raised=point(idleTip.x+(carryTip.x-idleTip.x)*lift,idleTip.y+(carryTip.y-idleTip.y)*lift)
        tip=point(raised.x+(idleTip.x-raised.x)*reset,raised.y+(idleTip.y-raised.y)*reset)
        let liftedHook=point(x-h*0.60,h*(0.85-1.45*lift))
        let above=point(liftedHook.x+(bucket-liftedHook.x)*swing,liftedHook.y-h*0.27*sin(.pi*swing)+h*0.07*swing)
        let dropped=point(above.x,above.y+h*0.47*lower)
        let retract=ease((u-6.4)/0.6)
        let empty=point(dropped.x,dropped.y-h*0.48*retract)
        hook=point(empty.x+(idleTip.x-empty.x)*reset,empty.y+(h*0.85-empty.y)*reset)
        fish=point(dropped.x-h*0.075,dropped.y+h*0.025)
        fishVisible=u>0 && u<6.4;deposited=u>=6.4
    }
}
struct CatLegPose {
    let hip:CGPoint,knee:CGPoint,ankle:CGPoint,toe:CGPoint
    let planted:Bool
    init(travel:Double,front:Bool,near:Bool,weight:Double,bob:Double,reach:Double) {
        let offset=front ? (near ? 0.25:0.75):(near ? 0:0.5)
        let foot=HabitatFootfall(travel,stride:32,offset:offset)
        let lift=foot.lift*0.52*weight
        hip=point((front ? 66.0:27.0)+(near ? 0:-5),(front ? 62.0:62.0)+bob)
        toe=point((front ? 68.0:27.0)+(near ? 0:-5)+foot.x*weight+(front ? reach*9:0),100-lift-(near ? 0:1))
        ankle=point(toe.x,toe.y-5)
        knee=limbJoint(hip,ankle,front ? 18:20,front ? 17:18,front ? 1:-1)
        planted=foot.planted
    }
}
func gingerCandyJoints(_ v:LifePose)->CookiePose {
    CookiePose(arms:-0.77+1.2*v.carry+0.20*sin(v.local*3)*v.carry,legs:0.90,bend:0)
}
func cookieRightHand(_ v:LifePose,_ h:Double,_ j:CookiePose)->CGPoint {
    let angle = -j.arms,dx=64.0,dy = -12.0
    let x=181+dx*cos(angle)-dy*sin(angle),y=129+dx*sin(angle)+dy*cos(angle)
    let toe=209+60*sin(j.legs)+27*cos(j.legs)+33
    let side=point(v.x+v.facing*(x-134)*h/295,1-v.y+(y+7-toe)*h/295)
    if let turn=v.turn,turn.active {
        let front=sin(.pi*turn.progress)
        return point(v.x+turn.propOffset*abs(side.x-v.x)+turn.from*h*0.24*front,
                     side.y+(1-v.y-h*0.52-side.y)*front)
    }
    return side
}
extension Scene {
    func deerNest(_ x:Double,_ h:Double) {
        let w=h*1.38,height=w*Double(deerNestArt.height)/Double(deerNestArt.width)
        c.paint(deerNestArt,box(x-w/2,4-height,w,height))
    }
    func squirrelLeaves(_ x:Double,_ h:Double) {
        for i in 0..<3 {
            c.scope {c.move(x+Double(i-1)*h*0.18,0);c.rotate(by:Double(i-1)*0.6)
                c.setFillColor(color(i==1 ? 0xb97840:0x94724a,0.6));c.fillEllipse(in:box(-h*0.12,-h*0.03,h*0.24,h*0.06))}
        }
    }
    func penguinBucket(_ x:Double,_ h:Double,_ full:Bool,front:Bool=false) {
        // Keep the painted wood and handles, remove the two baked-in fish heads.
        if !front {
            c.setFillColor(color(0x583f32));c.fillEllipse(in:box(x-h*0.21,1-h*0.31,h*0.42,h*0.13))
            c.setStrokeColor(color(0xc8955c));c.setLineWidth(h*0.025);c.strokeEllipse(in:box(x-h*0.21,1-h*0.31,h*0.42,h*0.13))
            if full {caughtFish(point(x-h*0.035,-h*0.245),h*0.75,-0.24)}
        }
        c.scope {c.clip(to:box(x-h*0.4,1-h*0.265,h*0.8,h*0.3));sprite(.fish,x,1,h*0.43)}
    }
    func caughtFish(_ at:CGPoint,_ h:Double,_ tilt:Double) {
        c.scope {
            c.move(at.x,at.y);c.rotate(by:tilt)
            c.setFillColor(color(0x608da8));c.fillEllipse(in:box(-h*0.13,-h*0.06,h*0.26,h*0.12))
            c.addPath(polygon([(-h*0.1,0),(-h*0.21,-h*0.075),(-h*0.21,h*0.075)]));c.fillPath()
            c.setFillColor(color(0xc1d5db));c.fillEllipse(in:box(-h*0.08,0,h*0.18,h*0.04))
            c.dot(h*0.075,-h*0.017,h*0.015,0x233b48)
            c.line(polygon([(-h*0.03,-h*0.03),(-h*0.02,h*0.01)]),0x90b5ca,h*0.012)
        }
    }
    func lollipop(_ handle:CGPoint,_ h:Double,_ angle:Double) {
        c.scope {
            c.move(handle.x,handle.y);c.rotate(by:angle)
            c.line(polygon([(0,h*0.34),(0,-h*0.29)]),0xc2a47d,max(1.2,h*0.045))
            c.line(polygon([(-h*0.007,h*0.33),(-h*0.007,-h*0.29)]),0xffedce,max(0.6,h*0.023))
            sprite(.mint,0,-h*0.12,h*0.34)
        }
    }
    func lifeCandy(_ q:HabitatFrame,_ s:Story) {
        let l=LifeLayout(q:q,span:s.span),h=q.h
        let rack=point(l.toy,1-h*0.447)
        let v=q.life
        let carry=v?.carry ?? 0
        let hand=v.map {cookieRightHand($0,h,gingerCandyJoints($0))} ?? rack
        let at=point(rack.x+(hand.x-rack.x)*carry,rack.y+(hand.y-rack.y)*carry)
        // A tiny icing cup keeps the unheld candy visibly supported.
        c.setFillColor(color(0xf0ddbb));c.fillEllipse(in:box(l.toy-h*0.10,-h*0.12,h*0.20,h*0.12))
        lollipop(at,h,carry*(0.22*sin((v?.local ?? 0)*3)+0.20)*(v?.facing ?? 1)+0.08*lifeTap(q,s,.toy))
    }
    func lifeCarrot(_ q:HabitatFrame,_ s:Story) {
        let h=q.h,l=LifeLayout(q:q,span:s.span),v=q.life,held=v?.carry ?? 0,d=v?.facing ?? q.direction
        let chew=(v?.stage == 4 ? sin((v?.local ?? 0)*7):0)*held
        let aim=v?.turn?.propOffset ?? d
        let ground=point(l.carrot,1),hand=point((v?.x ?? q.home)+aim*h*(0.37+0.014*chew),1-(v?.y ?? 0)-h*(0.22+0.012*chew))
        let at=point(ground.x+(hand.x-ground.x)*held,ground.y+(hand.y-ground.y)*held)
        sprite(.carrot,at.x,at.y,h*0.18,-d*0.20*held,-d)
    }
}

// The stride always advances along the travelled path. Distance from the nest
// decreases on the way home and would play the hoof cycle backwards.
struct DeerStoryStep {
    let outward:Double,distance:Double
    init(_ q:HabitatFrame,_ phase:Double) {
        let start=q.origin ?? q.home
        outward=q.far>=start ? 1:-1
        distance=phase<14 ? abs(q.x-start):abs(q.far-start)+abs(q.x-q.far)
    }
}
