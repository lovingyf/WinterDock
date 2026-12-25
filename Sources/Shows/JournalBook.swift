import CoreGraphics
import Foundation

extension JournalFinale {
    // The spine is the local origin. The board and four loose leaves have
    // different turn angles, with a continuously changing camera elevation.
    func binding(_ p:Double,_ dock:CGPoint) {
        let rise=ease(p/0.39),open=ease((p-0.38)/0.62)
        let rect=box(-780,-250,1560,506)
        let scale=(0.04+rise*0.63)+open*0.33
        let x=dock.x+(800-dock.x)*rise-362*scale*(1-open)
        let y=dock.y+(663-dock.y)*rise-21*open
        c.scope {
            c.move(x,y);c.scaleBy(x:scale,y:scale)
            c.rotate(by:-0.115*(1-open)*rise)
            if open==1 {c.paint(book,rect);return}
            let h=700-530*open
            let board=ease((p-0.38)/0.42)
            func leaf(_ angle:Double,_ bend:Double,_ u:Double,_ v:Double)->CGPoint {
                let z=sin(angle)*u
                let perspective=1/(1+0.11*(1-v)-0.08*z)
                let lift=sin(angle)*(u*(137+244*open)+bend*sin(u*Double.pi))
                return point(768*cos(angle)*u*perspective,(h*(v-1)-lift)*perspective)
            }
            func sheet(_ turn:Double,_ bend:Double,_ tint:Int,_ shift:Double,page:Int?=nil) {
                let angle=turn*Double.pi
                var rim=[CGPoint]()
                for i in 0...24 {rim.append(leaf(angle,bend,Double(i)/24,0))}
                for i in (0...24).reversed() {rim.append(leaf(angle,bend,Double(i)/24,1))}
                let path=CGMutablePath()
                path.addLines(between:rim);path.closeSubpath()
                c.scope {
                    c.move(0,shift);c.addPath(path);c.setFillColor(color(tint));c.fillPath()
                    c.line(path,0xc28b46,2)
                    c.addPath(path);c.clip()
                    let ramp=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),
                        colors:[color(0x713917,0.42),color(0xffffee,0.02),color(0xffe9a1,0.2)] as CFArray,
                        locations:[0,0.2,1])!
                    c.drawLinearGradient(ramp,start:.zero,end:point(765*cos(angle),0),options:[])
                    if let page {
                        let margin=CGMutablePath()
                        for v in [0.09,0.91] {
                            margin.move(to:leaf(angle,bend,0.06,v))
                            for i in 2...28 {margin.addLine(to:leaf(angle,bend,Double(i)/30,v))}
                        }
                        c.line(margin,0xb18335,1.7,0.69)
                        for i in 0..<3 {
                            let u=0.25+Double(i)*0.25
                            let q=leaf(angle,bend,u,0.53)
                            c.scope {
                                c.move(q.x,q.y)
                                let sign=cos(angle)
                                let shear = -sin(angle)*(137+244*open+bend*Double.pi*cos(u*Double.pi))/770
                                c.concatenate(CGAffineTransform(a:sign,b:shear,c:0,d:h/710,tx:0,ty:0))
                                c.setAlpha(0.73)
                                let pictures:[[Part]]=[[.fir,.house,.star],[.santa,.deer,.parcel],
                                    [.ginger,.tree,.bow],[.bunny,.cat,.loco]]
                                scene.figure(pictures[page][i],0,72,144)
                            }
                        }
                    }
                }
            }
            if open>0.13 {
                c.scope {
                    c.setAlpha(ease((open-0.13)/0.34))
                    c.clip(to:box(0,-300,800,600))
                    c.paint(book,rect)
                }
            }
            if board<1 {
                let thick=76*(1-board)
                scene.fadeIn(ease((1-board)*4)) {
                    for i in (0...9).reversed() {
                        sheet(0,0,i==9 ? 0x0c4334:(i%2==0 ? 0xf9dfad:0xffefce),thick*Double(i)/9)
                    }
                }
                if board<0.5 {
                    sheet(board,0,0x0b3929,12)
                    scene.paintedMesh(cover) {v in leaf(board*Double.pi,0,v.x/100,v.y/100)}
                } else {
                    sheet(board,0,0x104335,16)
                    sheet(board,0,0xffe4ac,0)
                }
            }
            if board>0.5 {
                c.scope {
                    c.clip(to:box(-800,-950,800.5,1250))
                    let k = -cos(board*Double.pi)
                    c.concatenate(CGAffineTransform(a:k,b:0.38*sin(board*Double.pi),c:0,d:1,tx:0,ty:0))
                    c.paint(book,rect)
                }
            }
            for i in 0..<4 {
                let u=ease((p-0.49-Double(i)*0.052)/0.35)
                if u>0 && u<1 && board>=0.5 {
                    scene.fadeIn(ease(u*12)*ease((1-u)*10)*ease((board-0.5)*6)) {
                        sheet(u,84, i%2==0 ? 0xfff0cb:0xfff7e6,-Double(4-i)*3,page:i)
                    }
                }
            }
            scene.glow(0,-60,310,sin(open*Double.pi)*0.55)
        }
    }

    func village() {
        // Pop-up tabs hinge around their own foot lines. The small overshoot
        // settles first in the mountains and last at the tree.
        func erect(_ x:Double,_ y:Double,_ delay:Double,_ draw:()->Void) {
            let u=limit((t-3.94-delay)/0.74)*ease((14.86-t-delay*0.57)/0.42)
            guard u>0 else {return}
            let lift=ease(u)+0.075*sin(.pi*u)*ease(u)
            c.scope {
                c.move(x,y)
                c.concatenate(CGAffineTransform(a:1,b:0,c:(800-x)/1950*(1-lift),d:lift,tx:0,ty:0))
                draw()
            }
        }
        let far=ease((t-5.3)/1.25)
        erect(800,506,0) {
            let r=box(-713,-391,1426,483)
            if far<1 {c.paint(dusk,r)}
            c.scope {c.setAlpha(far);c.paint(hills,r)}
        }
        for (x,h) in [(108.0,238.0),(528,174),(1070,158),(1486,255)] {
            erect(x,523,0.16+0.06*cos(x)) {scene.figure(.fir,0,0,h)}
        }
        for (i,p) in [(473.0,494.0,146.0,Building.post),(1127,494,153,.depot),
                      (267,520,218,.workshop),(1333,520,211,.bakery)].enumerated() {
            let (x,y,h,kind)=p
            let light=ease((t-6.28-Double(i)*0.49)/0.46)
            erect(x,y,0.27+Double(i)*0.045) {
                let art=scene.places[kind.rawValue]
                let w=Double(art.width)*h/Double(art.height),r=box(-w/2,-h,w,h)
                scene.spill(0,0,w*0.97,h*0.19,0xf4bb6b,light*0.51)
                if light<1 {c.paint(scene.unlitBuilding(kind),r)}
                c.scope {c.setAlpha(light);c.paint(art,r)}
                for side in [-1.0,1.0] {scene.glow(side*w*0.25,-h*0.28,w*0.19,light*0.36)}
            }
        }
        erect(800,563,0.51) {
            let rect=box(-166,-310,332,316)
            let k=ease((t-8.25)/0.75)
            scene.spill(0,0,221,52,0xf5bc63,0.7*k)
            if k<1 {c.paint(unlitTree,rect)}
            c.scope {c.setAlpha(k);c.paint(tree,rect)}
            for (i,p) in [(-48.0,-78.0),(62,-120),(-73,-143),(4,-159),
                          (-49,-221),(32,-238),(-9,-263)].enumerated() {
                scene.glow(p.0,p.1,25,k*(0.52+0.29*sin(beat*3+Double(i)*4)))
            }
        }
        let warmth=ease((t-8.68)/0.74)
        if warmth>0 {
            for i in 0..<35 {
                let u=phase(Double(i)*0.382+beat*0.46)
                let x=796+58*cos(u*5+0.25)+15*sin(Double(i)*9)
                scene.glow(x,538+u*145,6+u*10,warmth*sin(.pi*u)*0.67)
            }
        }
    }
}
