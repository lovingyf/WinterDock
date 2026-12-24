import CoreGraphics
import Foundation

// All probes use screen coordinates. The Dock may own a full-screen window;
// only its actual hit region above the resting edge is evidence of enlargement.
struct DockMagnification {
    private var nextSample=0.0, lastHit = -1.0
    private var peak=0.0, center=0.0
    private var fade=OpacityFade(0)
    private var window=0
    private var bounds=CGRect.zero

    mutating func update(now:Double,dt:Double,mouse:CGPoint,dock:CGRect,windowID:Int,
                         hit:(CGPoint)->Int) -> DockFade? {
        if bounds != dock || window != windowID {
            self=DockMagnification()
            bounds=dock;window=windowID
        }
        guard windowID>0 else {return nil}
        let nearby=mouse.y>=dock.minY && mouse.y<=dock.maxY+128 &&
            mouse.x>=dock.minX-160 && mouse.x<=dock.maxX+160
        if nearby && now>=nextSample {
            nextSample=now+1.0/30
            if hit(mouse)==windowID {
                // A gap between two magnified tiles can miss the centre probe.
                for dx in [0.0,-32,32,-56,56] {
                    let x=mouse.x+dx
                    guard hit(point(x,dock.maxY+8))==windowID else {continue}
                    var height=8.0
                    while height<120 && hit(point(x,dock.maxY+height+16))==windowID {height+=16}
                    peak=max(height,peak-8)
                    center=mouse.x
                    lastHit=now
                    break
                }
            }
        }
        return advance(active:nearby && now-lastHit<0.075,dt:dt)
    }

    // Finish the last mask without probing the Dock after the user disables it.
    mutating func release(dt:Double) -> DockFade? {
        lastHit = -1
        return advance(active:false,dt:dt)
    }

    private mutating func advance(active:Bool,dt:Double) -> DockFade? {
        fade.advance(to:active ? 1:0,dt:dt,duration:active ? 0.16:0.24)
        guard fade.value>0 else {peak=0;return nil}
        return DockFade(x:center,y:bounds.maxY,radius:min(300,max(100,(bounds.height+peak)*1.9)),
                        height:peak*1.4+24,strength:fade.value)
    }
}

struct DockFade {
    let x:Double,y:Double,radius:Double,height:Double,strength:Double
    private static let mask=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),
        colors:[0.96,0.95,0.90,0.58,0.15,0.0].map{color(0,$0)} as CFArray,
        locations:[0,0.38,0.60,0.76,0.90,1])!

    // The scene has a transparent backing store. Only remove its pixels.
    func draw(_ ctx:CGContext,screenOrigin:CGPoint) {
        ctx.scope {
            ctx.setBlendMode(.destinationOut)
            ctx.setAlpha(strength)
            ctx.move(x-screenOrigin.x,screenOrigin.y-y+8)
            ctx.scaleBy(x:radius,y:height)
            ctx.drawRadialGradient(Self.mask,startCenter:.zero,startRadius:0,endCenter:.zero,endRadius:1,options:[])
        }
    }
}
