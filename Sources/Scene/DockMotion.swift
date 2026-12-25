import Foundation
import CoreGraphics

struct DockAnchor {
    let frame: CGRect
    let display: CGRect
    let measured: Bool
    let hasDock: Bool
    var dockWindow=0
    var appWindows=[CGRect]()
}

// During a monitor handoff the window server and visibleFrame can update in
// different orders. All coordinates below are AppKit points on the new screen.
enum DockGeometry {
    static func measured(_ dock: CGRect, screen: CGRect, reserved: Double) -> CGRect? {
        guard dock.width > 180, dock.width < screen.width * 0.995,
              dock.height > 20, dock.height < 260, abs(dock.minY-screen.minY) < 38,
              screen.contains(CGPoint(x:dock.midX,y:dock.midY)),
              dock.minX >= screen.minX-8, dock.maxX <= screen.maxX+8 else { return nil }
        // A sliding-out or stale Dock window must not pull the snow below the icons.
        let top = max(dock.maxY, screen.minY + reserved)
        guard top-screen.minY > 20, top-screen.minY < 260 else { return nil }
        return CGRect(x:dock.minX,y:screen.minY,width:dock.width,height:top-screen.minY)
    }

    // When visibleFrame still reports no inset, probe only a verified Dock window.
    // Never treat an ordinary application at the bottom of a display as the Dock.
    static func probe(screen: CGRect, reserved: Double, dockWindows: Set<Int>,
                      hit: (Double,Double) -> Int) -> (frame: CGRect, window: Int)? {
        guard reserved < 260, reserved > 20 || !dockWindows.isEmpty else { return nil }
        let bottom = screen.minY, cx = screen.midX
        let y = bottom + (reserved > 20 ? reserved * 0.52 : 16)
        let center = hit(cx,y)
        guard center > 0, reserved > 20 || dockWindows.contains(center),
              hit(screen.minX+12,y) != center, hit(screen.maxX-12,y) != center else { return nil }
        func boundary(_ inside: Double, _ outside: Double, _ matches: (Double)->Bool) -> Double {
            var a = inside, b = outside
            while abs(a-b) > 1 {
                let mid = (a+b)/2
                if matches(mid) { a=mid } else { b=mid }
            }
            return a
        }
        var height = reserved
        if reserved <= 20 {
            guard hit(cx,bottom+260) != center else { return nil }
            height = ceil(boundary(y,bottom+260) { hit(cx,$0) == center } - bottom)
        }
        guard height > 20, hit(cx,bottom+height+12) != center else { return nil }
        let left = boundary(cx,screen.minX) { hit($0,y) == center }
        let right = boundary(cx,screen.maxX) { hit($0,y) == center }
        guard abs((left+right)/2-cx) < 8, right-left > 180 else { return nil }
        return (CGRect(x:left,y:bottom,width:right-left,height:height),
                dockWindows.contains(center) ? center : 0)
    }
}

// The Dock can expand under the pointer, then shrink over several samples.
// Keep its resting bounds until the pointer leaves and the animation settles.
struct DockHover {
    private var holdUntil=0.0
    mutating func hold(previous:CGRect?,sample:CGRect,mouse:CGPoint,now:Double)->Bool {
        guard let previous else {holdUntil=0;return false}
        let region=previous.union(sample).insetBy(dx:-18,dy:-4)
        if mouse.y>=previous.minY && region.contains(mouse) {holdUntil=now+0.3}
        return now<holdUntil
    }
}

struct DockTracking {
    private var hover = DockHover()
    private var missingSince: Double?

    mutating func resolve(_ sample: DockAnchor, previous: DockAnchor?, mouse: CGPoint, now: Double) -> DockAnchor {
        guard let previous, previous.hasDock, previous.display == sample.display else {
            self = DockTracking()
            return sample
        }
        if sample.measured {
            missingSince = nil
            let hovering = hover.hold(previous: previous.frame, sample: sample.frame, mouse: mouse, now: now)
            guard hovering && previous.measured else { return sample }
        } else {
            // Closing a Dock stack can briefly lose both the window and the screen inset.
            // Time the outage itself, independently of how long the pointer was over the Dock.
            let start = missingSince ?? now
            missingSince = start
            guard previous.measured, now - start < 0.8 else { return sample }
        }
        var held = previous
        held.appWindows = sample.appWindows
        if sample.measured { held.dockWindow = sample.dockWindow }
        return held
    }
}

// Analytic critically damped spring. Retargeting keeps the current position and
// velocity, including when a second app opens before the first resize settles.
struct DockSpring {
    var value:Double
    var velocity=0.0
    mutating func advance(to target:Double,dt:Double) {
        guard dt>0 else {return}
        let omega=20.0,d=value-target,j=velocity+omega*d,e=exp(-omega*dt)
        value=target+(d+j*dt)*e
        velocity=(velocity-omega*j*dt)*e
        if abs(value-target)<0.002 && abs(velocity)<0.02 {value=target;velocity=0}
    }
}
struct DockPlacement:Equatable {
    var left:Double,right:Double,baseline:Double
    var width:Double {right-left}
    var middle:Double {(left+right)/2}
}
struct DockFollow {
    private(set) var target:DockPlacement?
    private var left=DockSpring(value:0),right=DockSpring(value:0),baseline=DockSpring(value:0)
    private(set) var display:CGRect?
    var current:DockPlacement? {
        guard target != nil else {return nil}
        return DockPlacement(left:left.value,right:right.value,baseline:baseline.value)
    }
    var moving:Bool {
        guard let p=current,let t=target else {return false}
        return abs(p.left-t.left)+abs(p.right-t.right)+abs(p.baseline-t.baseline)>0.03 ||
            abs(left.velocity)+abs(right.velocity)+abs(baseline.velocity)>0.1
    }
    mutating func retarget(_ p:DockPlacement,on screen:CGRect,immediate:Bool=false) {
        // Display/space changes are a new coordinate space, not a resize journey.
        if target==nil || display != screen || immediate {
            left=DockSpring(value:p.left);right=DockSpring(value:p.right);baseline=DockSpring(value:p.baseline)
        }
        target=p;display=screen
    }
    mutating func advance(_ dt:Double) {
        guard let t=target else {return}
        left.advance(to:t.left,dt:dt);right.advance(to:t.right,dt:dt);baseline.advance(to:t.baseline,dt:dt)
    }
}
