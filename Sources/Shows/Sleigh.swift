import CoreGraphics
import Foundation

extension Scene {
    // Coordinates are measured from the reindeer's feet and mirror as a unit.
    func team(_ x:Double,_ h:Double,_ direction:Double,_ distance:Double,
              _ speed:Double,_ flight:Double,_ runnerLift:Double,_ rider:Sprite?) {
        let stride=distance/max(h,1)
        let step=sin(stride*tau/1.26)
        let deerLift=h*(flight+0.033*step*flight)
        c.scope {
            c.move(x,0);c.scaleBy(x:direction,y:1)
            shade(0,h*0.35,0.18*(1-limit(flight*1.8)))
            c.scope {
                c.move(0,-deerLift)
                let air=ease(flight/0.45)
                c.pivot(0,-h*0.42,air*0.042*step)
                walkingDeer(size:h,walk:Walk(x:0,speed:speed,distance:distance),affection:0,air:air)
            }
            if let rider {
                let bob=h*0.012*cos(2*tau*distance/(h*Hoof.stride/850))*speed
                let mount=rider == .rider
                sprite(rider,-0.185*h,-deerLift-h*(mount ? 0.37:0.54)+bob,h*(mount ? 0.84:0.57))
            } else {
                let sledX = -h*1.29
                let sledY = -runnerLift*h
                shade(sledX,h*0.54,0.17*(1-limit(runnerLift*1.8)))
                sprite(.sleigh,sledX,sledY+1,h*0.96)
                let line=CGMutablePath()
                line.move(to:point(sledX+h*0.33,sledY-h*0.57))
                let drop=h*(0.25-0.17*speed)
                line.addQuadCurve(to:point(h*0.08,-deerLift-h*0.47),control:point(-0.4*h,(sledY-deerLift)/2-h*0.46+drop))
                c.line(line,0x963c1e,max(1.25,h*0.042))
                c.line(line,0xf6c363,max(0.55,h*0.018))
                if runnerLift>0.05 && depth>0 {
                    for j in 0..<10 {
                        let u=phase(t*1.22+Double(j)*0.1)
                        let y=sledY-h*0.12*sin(u*6+Double(j))
                        c.dot(sledX-h*(0.38+u*0.95),y,h*0.037*(1-u),0xffd77b,limit(3*runnerLift))
                    }
                }
            }
        }
    }
    func santa(_ s:Story,_ lane:Lane,_ requested:Double,beat:SantaBeat?=nil) {
        dailySanta(s.habitatFrame(.santa),s)
    }
}
