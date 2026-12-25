import Foundation
import CoreGraphics

extension Checks {
    private static func magnificationChecks() {
        let dock=box(-1300,100,1000,90),mouse=point(-800,141)
        var effect=DockMagnification()
        func sample(_ t:Double,_ p:CGPoint,_ raised:Double,window:Int=21,gap:Bool=false)->DockFade? {
            effect.update(now:t,dt:1/30,mouse:p,dock:dock,windowID:window) { location in
                if dock.contains(location) {return 21}
                if gap && abs(location.x-p.x)<45 {return 74}
                return location.y<=dock.maxY+raised ? 21:74
            }
        }
        precondition(sample(1,mouse,0)==nil)
        precondition(sample(2,mouse,6)==nil)
        precondition(sample(3,mouse,56,window:0)==nil)
        precondition(sample(4,mouse,56,window:72)==nil)
        var probes=0
        let far=effect.update(now:5,dt:1/60,mouse:point(-800,490),dock:dock,windowID:21) {_ in probes+=1;return 21}
        precondition(far==nil && probes==0)
        for i in 0..<12 {
            let fade=sample(6+Double(i)/25,mouse,48,gap:i.isMultiple(of:2))
            precondition(fade != nil && fade!.x==mouse.x && fade!.y==dock.maxY)
            if i==0 {precondition(fade!.strength<0.15)}
        }
        let moved=point(-760,140)
        let fade=sample(6.5,moved,56)!
        precondition(fade.x==moved.x && fade.strength>0.98)
        let ctx=CGContext(data:nil,width:720,height:320,bitsPerComponent:8,bytesPerRow:2880,
                          space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(color(0xffffff));ctx.fill(box(0,0,720,320))
        fade.draw(ctx,screenOrigin:point(moved.x-360,dock.maxY+152))
        let bytes=ctx.data!.assumingMemoryBound(to:UInt8.self)
        func alpha(_ x:Int,_ y:Int)->UInt8 {bytes[y*2880+x*4+3]}
        precondition(alpha(360,160)<30 && alpha(360,20)==255 && alpha(10,160)==255)
        precondition(alpha(360,160)<alpha(560,160) && alpha(560,160)<255)
        precondition(sample(6.54,moved,0)?.strength==1)
        let releasing=sample(6.60,moved,0)!
        precondition(releasing.strength>0.9 && releasing.strength<1)
        precondition(sample(6.65,moved,48)!.strength>releasing.strength)
        var end:DockFade?
        for i in 1...15 {end=sample(6.65+Double(i)/30,moved,0)}
        precondition(end==nil)
        for i in 0...6 {_=sample(7.3+Double(i)/25,moved,48)}
        let disabled=effect.release(dt:1/30)!
        precondition(disabled.strength>0.9 && disabled.strength<1)
        for _ in 0...8 {end=effect.release(dt:1/30)}
        precondition(end==nil)
        precondition(sample(8,moved,48) != nil && sample(8.01,moved,48,window:0)==nil)
        print("PASS: Dock magnification, gaps, window identity, negative display origin, local alpha and recovery")
    }

    private static func displayHandoff() {
        // Simulate unplugging the primary, then promoting a smaller display to (0,0).
        let old = box(-1920,-140,1920,1080), screen = box(0,0,1285,820)
        let removed = box(-1560,-140,1200,88), dock = box(245,0,795,79)
        precondition(DockGeometry.measured(removed,screen:screen,reserved:79) == nil)
        precondition(DockGeometry.measured(removed,screen:old,reserved:88) == removed)
        precondition(DockGeometry.measured(box(0,0,1285,96),screen:screen,reserved:79) == nil)
        precondition(DockGeometry.measured(box(245,-21,795,60),screen:screen,reserved:79) == dock)
        precondition(DockGeometry.measured(dock,screen:screen,reserved:0) == dock)

        func hit(_ x: Double,_ y: Double) -> Int { dock.contains(point(x,y)) ? 81 : 33 }
        let recovered = DockGeometry.probe(screen:screen,reserved:0,dockWindows:[81],hit:hit)!
        precondition(recovered.window == 81 && abs(recovered.frame.width-dock.width)<2)
        precondition(abs(recovered.frame.maxY-dock.maxY)<1)
        precondition(DockGeometry.probe(screen:screen,reserved:0,dockWindows:[33],hit:hit) == nil)
        precondition(DockGeometry.probe(screen:screen,reserved:0,dockWindows:[],hit:hit) == nil)
        precondition(DockGeometry.probe(screen:screen,reserved:0,dockWindows:[81]) { _,_ in 81 } == nil)
        let fallback = DockGeometry.probe(screen:screen,reserved:79,dockWindows:[],hit:hit)!
        precondition(fallback.window==0 && abs(fallback.frame.width-795)<2)
        let negative = DockGeometry.probe(screen:old,reserved:0,dockWindows:[42]) { x,y in
            removed.contains(point(x,y)) ? 42 : 0
        }!
        precondition(abs(negative.frame.maxY-removed.maxY)<1 && abs(negative.frame.width-1200)<2)
        print("PASS: monitor handoff, stale bounds, missing insets, verified Dock probes and negative origins")
    }

    private static func stackDismissal() {
        // Downloads stack, 1920 x 1080 display. During dismissal the bottom
        // inset can disappear for one lookup, leaving a 63%-wide fallback.
        let display=box(0,0,1920,1080)
        let dock=DockAnchor(frame:box(533.4375,0,853.125,80),display:display,
                            measured:true,hasDock:true,dockWindow:21)
        let missing=DockAnchor(frame:box(355.2,0,1209.6,6),display:display,
                               measured:false,hasDock:false,appWindows:[box(10,60,1200,680)])
        let estimate=DockAnchor(frame:box(574,0,772,80),display:display,measured:false,hasDock:true)
        var tracking=DockTracking()
        var last:DockAnchor?
        let inside=point(1180,43),outside=point(1000,500)
        func sample(_ anchor:DockAnchor,_ t:Double,_ mouse:CGPoint)->DockAnchor {
            let result=tracking.resolve(anchor,previous:last,mouse:mouse,now:t)
            last=result
            return result
        }
        precondition(!sample(missing,0,outside).hasDock)
        precondition(sample(dock,1,outside).measured)
        for i in 1...20 { _=sample(dock,1+Double(i)/10,inside) }
        let held=sample(missing,3.1,inside)
        precondition(held.frame==dock.frame && held.hasDock && held.measured && held.dockWindow==21)
        precondition(held.appWindows==missing.appWindows)
        precondition(sample(dock,3.2,inside).frame==dock.frame)
        // A later outage gets its own timeout, even after the hover lock expires.
        precondition(sample(estimate,3.6,outside).frame==dock.frame)
        precondition(sample(missing,4.3,outside).frame==dock.frame)
        precondition(!sample(missing,4.5,inside).hasDock)
        precondition(sample(dock,4.6,outside).frame==dock.frame)
        let resized=DockAnchor(frame:box(505,0,910,80),display:display,measured:true,hasDock:true)
        precondition(sample(resized,4.7,outside).frame==resized.frame)
        _=sample(missing,4.8,outside)
        let other=DockAnchor(frame:box(-1120,0,800,76),display:box(-1440,0,1440,900),measured:false,hasDock:true)
        precondition(sample(other,4.9,inside).display==other.display)
        print("PASS: Dock stack dismissal, missing inset, timeout, real resize and display switch")
    }

    static func dockMotion() {
        displayHandoff()
        stackDismissal()
        magnificationChecks()
        var hover=DockHover()
        let rest=box(300,0,1100,88),expanded=box(245,0,1210,148)
        let inside=point(820,50),outside=point(820,220)
        precondition(!hover.hold(previous:nil,sample:rest,mouse:inside,now:1))
        precondition(hover.hold(previous:rest,sample:expanded,mouse:inside,now:2))
        precondition(hover.hold(previous:rest,sample:expanded,mouse:point(1430,120),now:6))
        precondition(hover.hold(previous:rest,sample:expanded,mouse:outside,now:6.2))
        precondition(!hover.hold(previous:rest,sample:rest,mouse:outside,now:6.4))
        precondition(hover.hold(previous:rest,sample:rest,mouse:inside,now:7))
        precondition(!hover.hold(previous:nil,sample:rest,mouse:outside,now:7.1))
        precondition(!hover.hold(previous:rest,sample:rest,mouse:point(820,-1),now:7.2))
        print("PASS: Dock hover, magnified edge icons, settling and display reset")
        let screen=box(0,0,1728,1117),start=DockPlacement(left:304,right:1424,baseline:88)
        let narrow=DockPlacement(left:504,right:1224,baseline:83)
        var final:[DockPlacement]=[]
        for fps in [15,30,60,120] {
            var follow=DockFollow();follow.retarget(start,on:screen)
            follow.retarget(narrow,on:screen)
            precondition(follow.current==start,"retarget jumps before a frame is rendered")
            var last=start
            for _ in 0..<fps {
                follow.advance(1/Double(fps));let p=follow.current!
                precondition(p.left>=last.left && p.right<=last.right && p.width>=narrow.width)
                precondition(abs(p.middle-screen.midX)<0.000001)
                last=p
            }
            precondition(abs(last.width-narrow.width)<0.01)
            final.append(last)
            // Reverse while the first resize still has momentum, without restarting.
            follow.retarget(start,on:screen);follow.advance(0.12)
            let before=follow.current!
            follow.retarget(narrow,on:screen)
            precondition(follow.current==before)
            for _ in 0..<fps {follow.advance(1/Double(fps))}
            precondition(abs(follow.current!.width-narrow.width)<0.01)
            let other=box(-1440,0,1440,900),new=DockPlacement(left:-1000,right:-400,baseline:70)
            follow.retarget(new,on:other)
            precondition(follow.current==new && !follow.moving,"cross-display travel must reset coordinates")
        }
        precondition(final.allSatisfy{abs($0.width-final[0].width)<0.0001},"frame cadence affects settling")
        // A width threshold must not rebuild the snow crests across the entire Dock.
        let ctx=CGContext(data:nil,width:600,height:30,bitsPerComponent:8,bytesPerRow:2400,
                          space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        func bank(_ width:Double)->Data {
            ctx.clear(box(0,0,600,30))
            ctx.scope {ctx.clip(to:box(0,0,420,30));Scene.snowbank(ctx,in:box(0,4,width,10),night:true)}
            return Data(bytes:ctx.data!,count:600*30*4)
        }
        precondition(bank(469)==bank(471),"width changes reposition existing snow crests")
        let s=Story();s.allowAuto=false;s.opts.speedIndex=3;s.opts.size=46
        for f in Friend.selectable {
            s.choose(f)
            for time in [0.0,7,12,21,225,426] {
                s.span=285
                s.habitat=HabitatLedger()
                s.habitat.times[String(f.rawValue)]=time
                s.advance(0,pointer:.zero,top:200)
                var last:Double?
                for i in 0...3660 {
                    s.span=285+Double(i)*0.25
                    let q=s.habitatFrame(f)
                    if let last {precondition(abs(q.x-last)<1,"actor teleports when Dock width changes: \(f) at \(s.span), time \(time), delta \(q.x-last)")}
                    last=q.x
                }
            }
        }
        print("PASS: Dock resize continuity, 15–120 Hz equivalence, reversal, display changes, stable snow crests and eight actor width sweeps")
    }
}
