import Foundation
import CoreGraphics

extension Checks {
    static func performances() {
        // An entire planted interval, at different scales and phase offsets.
        for stride in [13.0,39,46,92] {
            for offset in [0.0,0.25,0.5,0.75] {
                var previous: (Double,HabitatFootfall)?
                for i in 0...2400 {
                    let distance=Double(i)/1200*stride
                    let foot=HabitatFootfall(distance,stride:stride,offset:offset)
                    precondition(foot.x.isFinite && foot.lift.isFinite && foot.lift>=0)
                    if let (d,p)=previous {
                        if p.planted && foot.planted {
                            precondition(abs((distance+foot.x)-(d+p.x))<0.000001,"support foot slides")
                        }
                        precondition(abs(foot.x-p.x)<stride*0.012 && abs(foot.lift-p.lift)<stride*0.012,"foot snaps at phase boundary")
                    }
                    previous=(distance,foot)
                }
            }
        }
        let scene=Scene(art:paradeArt)
        let ctx=CGContext(data:nil,width:320,height:280,bitsPerComponent:8,bytesPerRow:1280,
                          space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.move(0,280);ctx.scaleBy(x:1,y:-1);scene.c=ctx
        func pixels(_ clip:CGRect?=nil,_ draw:()->Void)->Data {
            ctx.clear(box(0,0,320,280))
            ctx.scope {if let clip {ctx.clip(to:clip)};draw()}
            return Data(bytes:ctx.data!,count:320*280*4)
        }
        let zero=Data(repeating:0,count:320*280*4)
        for kind in 0..<3 {
            let h=136.0,key:DailySprite=kind==0 ? .catWalk:kind==1 ? .bearWalk:.santaWalk
            let img=scene.dailyArt[key.rawValue],stride=kind==0 ? 40.0:kind==1 ? 46.0:39.0
            let cycle=stride/100*h*Double(img.width)/Double(img.height)
            for face in [-1.0,1.0] {
                func render(_ fraction:Double) {
                    if kind==0 {scene.catStride(160,230,h,face,cycle*fraction,1,time:0)}
                    else {scene.bipedStride(kind==2,160,230,h,face,cycle*fraction,1,time:0)}
                }
                let legs=box(0,230-h*0.29,320,h*0.32)
                let first=pixels(legs){render(0.1)}
                let later=pixels(legs){render(0.6)}
                precondition(first != zero && first != later,"moving actor has frozen legs")
                precondition(first==pixels(legs){render(0.1)},"pose depends on render history")
                for i in 0..<16 {
                    precondition(pixels(box(0,233,320,47)){render(Double(i)/16)}==zero,"foot penetrates the ground: kind=\(kind), facing=\(face), frame=\(i)")
                }
            }
        }
        for facing in [-1.0,1.0] {
            let feet=box(0,210,320,26)
            let first=pixels(feet){scene.penguinStride(160,230,136,facing,3,1)}
            precondition(first != zero && first != pixels(feet){scene.penguinStride(160,230,136,facing,19,1)},"penguin feet stay frozen")
            for i in 0..<16 {
                precondition(pixels(box(0,234,320,46)){scene.penguinStride(160,230,136,facing,Double(i)*3,1)}==zero,"penguin feet penetrate the surface")
            }
        }
        for i in 0...10 {
            precondition(pixels(box(0,234,320,46)){scene.penguinStride(160,230,136,1,0,0,lower:Double(i)/10)}==zero,"penguin crouch sinks through the Dock")
        }
        precondition(pixels{scene.penguinSlide(160,230,136,1,0)} != pixels{scene.penguinSlide(160,230,136,1,0.3)},"slide flippers stay frozen")
        precondition(pixels{scene.climbingSquirrel(160,230,136,1,0,1)} != pixels{scene.climbingSquirrel(160,230,136,1,0.13,1)},"climbing paws stay frozen")
        for key in [DailySprite.catSleep,.deerSleep,.bearSeat,.santaSeat,.penguinSeat,.gingerSeat] {
            let a=pixels {scene.resting(key,160,230,130,1,0)}
            let b=pixels {scene.resting(key,160,230,130,1,1)}
            precondition(a != b,"resting actor is a frozen image")
        }
        precondition(pixels{ctx.scope {ctx.move(0,229);scene.quietSquirrel(160,130,1,0)}} != pixels{ctx.scope {ctx.move(0,229);scene.quietSquirrel(160,130,1,1)}})
        precondition(pixels{ctx.scope {ctx.move(0,229);scene.quietRabbit(160,130,1,0)}} != pixels{ctx.scope {ctx.move(0,229);scene.quietRabbit(160,130,1,1)}})
        // Check the actual 36-point actors at the slowest setting, including a
        // cat resting inside its box. Large rig renders alone miss frozen-looking
        // animation at the size the desktop actually displays.
        let companion=Story();companion.allowAuto=false;companion.span=640;companion.opts.size=36;companion.opts.speedIndex=0
        for f in Friend.selectable {
            companion.selectHero(f);companion.paused=false;companion.opts.scenery.roaming=true
            companion.habitat.times[String(f.rawValue)]=HabitatSchedule.start(f,0)+HabitatTempo(f).duration+10
            companion.companionClock=0
            let origin=companion.habitatFrame(f).x
            func frame()->Data {
                pixels(box(110,165,100,70)) {ctx.scope {ctx.move(160-origin,220);scene.dailyVisitor(f,companion)}}
            }
            let first=frame()
            var maximum=0
            for _ in 0..<4 {
                companion.advance(2,pointer:point(-1000,-1000),top:220)
                let next=frame()
                var changed=0
                for p in stride(from:0,to:first.count,by:4) {
                    let difference=(0..<4).reduce(0) {$0+abs(Int(first[p+$1])-Int(next[p+$1]))}
                    if difference>24 {changed+=1}
                }
                maximum=max(maximum,changed)
            }
            precondition(maximum>=12,"36-point idle is visually frozen: \(f), changed \(maximum) pixels")
            companion.paused=true;let frozen=frame();companion.advance(3,pointer:.zero,top:220)
            precondition(frame()==frozen,"paused companion still moves")
        }
        scene.c=nil
        print("PASS: visible 36-point idle actors at the slowest setting, cat visible inside box and pause freezes motion")
        print("PASS: planted-foot invariance, continuous gait phase, articulated leg pixels, penguin feet/flippers, climbing paws, grounded soles, mirrored gait and eight living idle poses")
    }
}
