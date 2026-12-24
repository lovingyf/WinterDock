import Foundation
import CoreGraphics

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
