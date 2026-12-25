import CoreGraphics
import Foundation

// Window positions are normalised to each cropped building, including the
// small accessory version. Radius is measured against the width of the art.
private struct Window {
    let x:Double, y:Double, radius:Double
    init(_ x:Double,_ y:Double,_ r:Double) {self.x=x;self.y=y;self.radius=r}
}
private extension Building {
    var windows:[Window] {
        switch self {
        case .fence:return [Window(0.46,0.37,0.09)]
        case .toys:return [Window(0.50,0.69,0.068)]
        case .workshop:return [Window(0.25,0.73,0.079),Window(0.50,0.72,0.07),Window(0.75,0.73,0.079)]
        case .mushroom:return [Window(0.24,0.72,0.073),Window(0.51,0.76,0.073),Window(0.76,0.72,0.073)]
        case .post:return [Window(0.22,0.78,0.08),Window(0.78,0.78,0.08),Window(0.30,0.68,0.047),Window(0.70,0.68,0.047)]
        case .hollow:return [Window(0.39,0.61,0.064),Window(0.72,0.49,0.050)]
        case .bakery:return [Window(0.24,0.74,0.105),Window(0.5,0.78,0.07),Window(0.76,0.74,0.105)]
        case .hut:return [Window(0.48,0.42,0.096),Window(0.90,0.65,0.067)]
        case .station:return [Window(0.31,0.76,0.07),Window(0.51,0.78,0.07),Window(0.71,0.76,0.07)]
        case .depot:return [Window(0.21,0.81,0.078),Window(0.50,0.80,0.07),Window(0.78,0.77,0.06)]
        case .igloo:return [Window(0.53,0.78,0.114)]
        case .fire:return [Window(0.51,0.78,0.165),Window(0.51,0.13,0.072),Window(0.39,0.19,0.04),Window(0.63,0.19,0.04)]
        case .books:return [Window(0.29,0.31,0.20)]
        case .candy:return [Window(0.5,0.39,0.096)]
        case .mill:return [Window(0.50,0.60,0.067)]
        case .signal:return [Window(0.34,0.29,0.06)]
        default:return []
        }
    }
}

extension Scene {
    // The artwork has gold baked into the panes. Only cool those pixels on
    // switch-off, retaining the mullions, outlines and original transparency.
    private func darkWindows(_ kind:Building?,_ original:CGImage,_ panes:[Window]) -> CGImage {
        if let cached=unlitPlaces[kind] {return cached}
        let w=original.width,h=original.height
        guard !panes.isEmpty,let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,
                    bytesPerRow:w*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,
                    bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else {return original}
        ctx.draw(original,in:box(0,0,Double(w),Double(h)))
        let pixels=ctx.data!.assumingMemoryBound(to:UInt8.self)
        for pane in panes {
            let x=Double(w)*pane.x, y=Double(h)*pane.y, r=Double(w)*pane.radius
            let ry=kind == .books ? r*0.79:r*1.23
            for row in max(0,Int(y-ry))..<min(h,Int(y+ry)+1) {
                for col in max(0,Int(x-r))..<min(w,Int(x+r)+1) {
                    let d=hypot((Double(col)-x)/r,(Double(row)-y)/ry)
                    let offset=(row*w+col)*4
                    let red=Double(pixels[offset]),green=Double(pixels[offset+1]),blue=Double(pixels[offset+2])
                    let mix=ease((1-d)*4)*ease((red-136)/69)*ease((green-77)/70)*ease((red-blue-3)/42)
                    let v=green*0.33
                    pixels[offset]=UInt8(red*(1-mix)+v*0.59*mix)
                    pixels[offset+1]=UInt8(green*(1-mix)+v*0.86*mix)
                    pixels[offset+2]=UInt8(blue*(1-mix)+v*1.18*mix)
                }
            }
        }
        let result=ctx.makeImage() ?? original
        unlitPlaces[kind]=result
        return result
    }
    func unlitBuilding(_ kind:Building)->CGImage {
        darkWindows(kind,places[kind.rawValue],kind.windows)
    }
    func cottage() -> CGImage {
        let original=parts[.house]!
        guard !lamps else {return original}
        return darkWindows(nil,original,[Window(0.63,0.34,0.094),Window(0.80,0.49,0.052),
                                         Window(0.27,0.76,0.097),Window(0.44,0.76,0.097),Window(0.77,0.75,0.083)])
    }
    private func building(_ s: Story) {
        landmark(s.building,at:s.buildingX,size:s.placeSize,state:s)
        if let accent=s.accent {
            landmark(accent,at:s.accentX,size:s.placeSize*0.64,state:s)
        }
    }
    func landmark(_ kind:Building,at x:Double,size:Double,state s:Story,lit:Bool?=nil) {
        let on=lit ?? s.lit
        let art=places[kind.rawValue], panes=kind.windows
        let sprite=on ? art:darkWindows(kind,art,panes)
        let factor=size/Double(max(sprite.height,sprite.width))
        let w=Double(sprite.width)*factor, h=kind == .hollow ? SquirrelHomeGeometry.height(size):Double(sprite.height)*factor
        let rect=box(x-w/2,1-h,w,h)
        let fire=kind == .fire
        let heat=fire ? 0.85+0.08*sin(4.9*t)+0.055*sin(8.2*t):0.93+0.035*sin(0.84*t+x)
        let tint=fire ? 0xff9032:0xffb951
        if on && !panes.isEmpty && kind != .signal {
            // A low pool of light on the actual bank and a separate soft bloom
            // behind the silhouette keep painted edges and frames readable.
            spill(x,-h*0.22,w*0.91,h*0.64,tint,heat*(s.night ? 0.34:0.16))
            spill(x,2,w*1.35,9,tint,heat*(s.night ? 0.59:0.30))
        }
        if kind == .mill && s.opts.scenery.roaming {
            windmill(sprite,in:rect)
        } else { c.paint(sprite,rect) }
        guard on else {return}
        if kind == .signal {
            let px=rect.minX+w*0.34, py=rect.minY+h*0.29
            var go=false
            if s.onStage == .home && s.live && (s.hero == .express || s.second == .express) {
                let train=s.duet == .postalTrain ? Walk.postalTrain(s.lane(shared:true),s.journey)
                                                : s.walk(.express,other:s.hero != .express)
                go=train.speed>0.001
            }
            let tint=go ? 0x4befa1:0xff4437
            spill(px,py,w*0.43,w*0.43,tint,0.68)
            c.dot(px,py,w*0.057,tint)
            c.dot(px-w*0.014,py-h*0.012,w*0.023,0xffffdb)
            return
        }
        for pane in panes {
            let px=rect.minX+w*pane.x, py=rect.minY+h*pane.y, r=w*pane.radius
            spill(px,py,r*2.55,r*2.84,tint,heat*(s.night ? 0.5:0.28))
            glow(px,py,r*1.23,heat*(fire ? 0.57:0.38))
        }
        if kind == .stable {
            // The open stable has no windows. Hang a brass lamp from the beam.
            lantern(x-w*0.28,rect.minY+h*0.55,min(1.12,w/39),s.night)
        }
    }

    // The vanes share one painted blade. The snow cap and the wall behind
    // the original blades stay fixed in the mill's local coordinate space.
    private func windmill(_ sprite:CGImage,in rect:CGRect) {
        c.scope {
            c.move(rect.minX,rect.minY)
            c.scaleBy(x:rect.width/522,y:rect.height/616)
            let canvas=box(0,0,522,616)
            let wall=polygon([(110,282),(408,282),(408,494),(110,494)])
            c.setFillColor(color(0xf6d0a1));c.addPath(wall);c.fillPath()
            c.line(wall,0xbf7948,6)
            c.scope {
                c.addPath(polygon([(239,297),(287,297),(396,423),(518,432),(522,616),(0,616),(0,431),(131,420)]))
                c.clip();c.paint(sprite,canvas)
            }
            let roof=polygon([(62,294),(255,59),(454,294)])
            c.setFillColor(color(0xab3027));c.addPath(roof);c.fillPath()
            c.setLineJoin(.round); c.line(roof,0x7a261a,13)
            let snow=CGMutablePath()
            snow.move(to:point(58,271))
            snow.addCurve(to:point(221,76),control1:point(63,235),control2:point(176,134))
            snow.addQuadCurve(to:point(300,76),control:point(264,24))
            snow.addCurve(to:point(460,270),control1:point(370,151),control2:point(446,225))
            snow.addQuadCurve(to:point(397,239),control:point(467,319))
            snow.addQuadCurve(to:point(329,171),control:point(368,247))
            snow.addQuadCurve(to:point(259,113),control:point(309,190))
            snow.addQuadCurve(to:point(184,174),control:point(217,183))
            snow.addQuadCurve(to:point(113,249),control:point(158,244))
            snow.addQuadCurve(to:point(58,271),control:point(51,321))
            c.setFillColor(color(0xfff5ed));c.addPath(snow);c.fillPath();c.line(snow,0xe9b899,7)
            let blade=polygon([(59,89),(135,16),(243,149),(229,166),(273,207),
                               (256,224),(209,181),(199,193)])
            let turn=t*0.58+0.18*sin(t*1.13)
            for i in 0..<4 {
                c.scope {
                    c.pivot(265,213,turn+Double(i)*tau/4)
                    c.addPath(blade);c.clip();c.paint(sprite,canvas)
                }
            }
            c.addEllipse(in:box(233,181,64,64));c.clip();c.paint(sprite,canvas)
        }
    }

    private func bulb(_ x:Double,_ y:Double,_ tint:Int,_ radius:Double,_ phase:Double) {
        let level=0.84+0.13*sin(1.25*t+phase)
        spill(x,y,radius*5.6,radius*4.7,tint,level*(nightSnow ? 0.68:0.38))
        c.dot(x,y,radius+0.36,0x9c552c,0.8)
        c.dot(x,y,radius,tint)
        c.dot(x-radius*0.14,y-radius*0.22,radius*0.58,0xfffce2,level)
    }

    func festoon(_ start:Double,_ end:Double,y:Double,sag:Double,count:Int,palette:[Int]) {
        let wire=CGMutablePath()
        wire.move(to:point(start,y))
        wire.addQuadCurve(to:point(end,y),control:point((start+end)/2,y+sag*2))
        c.line(wire,0x8d542b,1.16,0.82)
        c.line(wire,0xffdfa5,0.48,0.94)
        let r=min(2.1,(end-start)/Double(count)*0.135)
        for i in 0..<count {
            let u=(Double(i)+0.5)/Double(count)
            let px=start+(end-start)*u,py=y+4*sag*u*(1-u)
            c.setFillColor(color(0x895529))
            c.fill(box(px-0.78,py-0.3,1.56,2.5))
            bulb(px,py+2.66,palette[i%palette.count],r,px*0.065)
        }
    }
    func lantern(_ x:Double,_ y:Double,_ scale:Double,_ night:Bool) {
        c.scope {
            c.move(x,y);c.scaleBy(x:scale,y:scale)
            spill(0,0,17,18,0xffbf45,night ? 0.68:0.44)
            c.setStrokeColor(color(0x6e371d));c.setLineWidth(1.05)
            c.strokeEllipse(in:box(-1.4,-7,2.8,3.5))
            c.setFillColor(color(0x703719))
            c.addPath(polygon([(-4.7,-3.2),(0,-5.9),(4.7,-3.2),(3.25,-2.6),(2.6,3.3),
                               (3.9,4.8),(-3.9,4.8),(-2.6,3.3),(-3.25,-2.6)]));c.fillPath()
            c.setFillColor(color(0xffb535))
            c.addPath(polygon([(-2.45,-2.5),(2.45,-2.5),(1.79,3),(-1.79,3)]));c.fillPath()
            c.fill(box(-3.7,-3.9,7.4,0.68))
            c.setFillColor(color(0xffffdc));c.fillEllipse(in:box(-1.14,-1.88,2.15,4.4))
            glow(0,0,6.4,0.58+0.09*sin(t*1.8+x))
        }
    }
    private func trailLights(_ s:Story) {
        let w=s.span,edge=min(119,w*0.22)
        let warm=0xffbb49
        let base=s.hasScenery ? s.buildingX:w*s.hero.buildingAnchor
        let far=base<w/2 ? w-24:24.0
        let direction=base<w/2 ? 1.0:-1.0
        if s.onStage == .parade {
            for i in 0..<Int(ceil(w/110)) {
                let x=7+Double(i)*110
                c.scope {
                    c.clip(to:box(0,-10,w,35))
                    festoon(x,x+110,y:2,sag:3.8,count:4,palette:[warm,0xffdd87])
                }
            }
            return
        }
        switch s.terrain {
        case .snow,.icing:
            // Warm double swags on the workshop, ruby and gold at the post
            // office, peppermint glass on the gingerbread street.
            let sugar=s.terrain == .icing, post=s.hero == .robin
            let glass=sugar ? [0xff7770,0xffdfa0,0x4fd6bd] : post ? [0xff7357,warm,warm]:[warm,0xffde85]
            for side in [0,1] {
                let near=(side==0) == (base<w/2)
                let n=near ? 2:1
                let length=edge*(post ? 0.74:1.0)
                for i in 0..<n {
                    let start=side==0 ? 6+length*Double(i):w-6-length*Double(i+1)
                    fadeIn(i==0 ? 1:ease((w-430)/90)) {
                        festoon(start,start+length,y:2.5,sag:sugar ? 3:4.7,count:sugar ? 6:4,palette:glass)
                    }
                }
                if post && s.opts.trim {
                    let pieces=1+(near ? ease((w-430)/90):0)
                    let end=side==0 ? 6+length*pieces:w-6-length*pieces
                    figure(.bell,end,13,11)
                }
            }
        case .drifts:
            if s.hero == .rabbit {
                for end in [0.0,w] {
                    let d=end==0 ? 1.0:-1.0
                    for i in 0..<4 {
                        let x=end+d*(11+Double(i)*edge/4)
                        let len=i.isMultiple(of:2) ? 7.6:4.6
                        spill(x,3,11,8,0x83daff,0.5)
                        c.setFillColor(color(0x80bedf))
                        c.addPath(polygon([(x-2.3,2),(x+2.3,2),(x,3+len)]));c.fillPath()
                        c.setFillColor(color(0xedffff))
                        c.addPath(polygon([(x-1.55,2),(x+0.84,2),(x,2+len)]));c.fillPath()
                        bulb(x,3.5,i.isMultiple(of:2) ? 0x7ce2fc:warm,1.58,x)
                    }
                }
            } else {
                lantern(far,-6.8,1.2,s.night)
                spill(far,0,24,4,warm,0.58)
                for i in 1...3 {
                    let x=far-direction*Double(i)*13
                    bulb(x,1.8,0xffd177,1.35,x*0.1)
                }
            }
        case .grass:
            // Fireflies float close to the tufts, out of the central lane.
            for i in 0..<7 {
                let k=Double(i)
                let x=(i<4 ? 0:w)+(i<4 ? 1.0:-1.0)*edge*(0.11+0.24*Double(i%4))+4*sin(t*0.67+k)
                let y = -10-4*sin(t*0.93+k*2.1)-Double(i%3)*4
                let pulse=0.45+0.51*pow(sin(t*0.64+2.17*k),2)
                spill(x,y,8.5,8.5,0xffdb59,pulse*0.68)
                c.dot(x,y,1.27,0xffec82,pulse)
                c.dot(x,y,0.68,0xffffd4)
            }
        case .ice:
            for i in 0..<Int(w/54) {
                let k=Double(i)
                let x=22+54*k+7*cos(k*2.8),v=(0.55+0.37*sin(t*1.24+k*1.72))*ease((w-54*k)/54)
                spill(x,1,25,5,0x75eeff,v)
                spill(x,2.5,14,1.14,0xf2ffff,v)
                if i%3==0 {
                    let h=4.5*v
                    let spark=polygon([(x,-h),(x+0.66,-0.75),(x+h,0),(x+0.66,0.75),
                                       (x,h),(x-0.66,0.75),(x-h,0),(x-0.66,-0.75)])
                    c.setFillColor(color(0xf0ffff));c.addPath(spark);c.fillPath()
                }
            }
        case .rail:
            // Low brass lamps sit on sleepers, below the wheels.
            for x in stride(from:17.5,to:w-7,by:80) {
                spill(x,3,14,3.4,warm,0.56)
                c.setFillColor(color(0x623b21))
                c.fill(box(x-2.5,2.7,5,3.8))
                bulb(x,4.8,0xffbb51,1.59,x*0.02)
            }
        case .wood:
            lantern(far,-5.2,1.07,s.night)
            spill(far,0,36,5,0xff9a40,0.61)
            for end in [0.0,w] {
                let dir=end==0 ? 1.0:-1.0
                for i in 0..<3 {
                    let x=end+dir*(14+Double(i)*edge/3)
                    bulb(x,3.3,0xffad42,1.48,x*0.06)
                }
            }
        case .local:break
        }
    }

    // A visible top surface and a softly shaded front edge meet at the same
    // foot baseline. The lower half is allowed to overlap the Dock's glass.
    func paintBank(width w:Double, terrain:Terrain, night:Bool) -> CGImage {
        let ctx=CGContext(data:nil,width:Int(ceil(w*2)),height:104,bitsPerComponent:8,bytesPerRow:0,
                          space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.move(0,48);ctx.scaleBy(x:2,y:-2)
        func band(_ rect:CGRect,_ radius:Double,_ tint:Int,_ opacity:Double=1) {
            ctx.setFillColor(color(tint,opacity))
            ctx.addPath(CGPath(roundedRect:rect,cornerWidth:radius,cornerHeight:radius,transform:nil));ctx.fillPath()
        }
        func body(_ rect:CGRect,_ radius:Double,_ tones:[CGColor]) {
            ctx.scope {
                ctx.addPath(CGPath(roundedRect:rect,cornerWidth:radius,cornerHeight:radius,transform:nil));ctx.clip()
                let gradient=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:tones as CFArray,locations:nil)!
                ctx.drawLinearGradient(gradient,start:point(0,rect.minY),end:point(0,rect.maxY),options:[])
            }
        }
        func snowCover(_ drifts:Bool) {
            let cap=12.0,step=24.0
            func crest(_ x:Double)->Double {
                let edge=drifts ? 8.0:3.0
                return -3.5-1.6*sin(x/47)-0.8*sin(x/19)
                    - edge*exp(-pow((x-35)/50,2))-edge*1.2*exp(-pow((x-w+45)/60,2))
            }
            func hem(_ x:Double)->Double {5+2*pow((sin(x/29)+1)/2,3)}
            let path=CGMutablePath();path.move(to:point(cap,crest(cap)))
            func trace(_ begin:Double,_ end:Double,_ fn:(Double)->Double) {
                var x=begin
                let direction=end>begin ? 1.0:-1.0
                while (end-x)*direction>0.001 {
                    let next=direction>0 ? min(end,x+step):max(end,x-step),third=(next-x)/3
                    let slopeA=(fn(x+0.1)-fn(x-0.1))/0.2,slopeB=(fn(next+0.1)-fn(next-0.1))/0.2
                    path.addCurve(to:point(next,fn(next)),control1:point(x+third,fn(x)+slopeA*third),control2:point(next-third,fn(next)-slopeB*third))
                    x=next
                }
            }
            trace(cap,w-cap,crest)
            path.addCurve(to:point(w-cap,hem(w-cap)),control1:point(w+2,crest(w-cap)),control2:point(w+2,hem(w-cap)))
            trace(w-cap,cap,hem)
            path.addCurve(to:point(cap,crest(cap)),control1:point(-2,hem(cap)),control2:point(-2,crest(cap)))
            path.closeSubpath()
            ctx.scope {
                ctx.addPath(path);ctx.clip()
                let ramp=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),
                    colors:[color(0xffffff),color(night ? 0xe6f2fb:0xf4fafc),color(night ? 0xb7d8ec:0xd0e7ee)] as CFArray,locations:[0,0.65,1])!
                ctx.drawLinearGradient(ramp,start:point(0,-13),end:point(0,8),options:.drawsBeforeStartLocation)
            }
        }
        switch terrain {
        case .snow,.drifts:
            snowCover(terrain == .drifts)
        case .grass:
            body(box(0,-5,w,11),5.5,[color(night ? 0x83a993:0xa0bc77),color(night ? 0x46776a:0x6b965c),color(night ? 0x28544e:0x476b45,0.8)])
            for x in stride(from:9.0,to:w-8,by:12.5) {
                ctx.saveGState();ctx.setAlpha(ease((w-x-8)/18))
                defer {ctx.restoreGState()}
                let k=x/12.5,tuft=CGMutablePath(),height=3+2*sin(k*2.4)
                tuft.addLines(between:[point(x-2,-6-height),point(x,-3.5),point(x+2.5,-7-height*0.7)])
                ctx.line(tuft,night ? 0x84ad96:0xabc780,1.4)
                ctx.dot(x+4,3+sin(k)*1.2,0.8,night ? 0x234d42:0x4b794a,0.6)
            }
            for x in stride(from:44.0,to:w-18,by:116) {
                ctx.saveGState();ctx.setAlpha(ease((w-x-18)/22))
                defer {ctx.restoreGState()}
                let k=x/116
                for j in 0..<5 {let a=Double(j)*tau/5;ctx.dot(x+1.5*cos(a),-4+1.5*sin(a),1.2,0xfffbed)}
                ctx.dot(x,-4,1.1,0xe8b649)
                band(box(x+18,2+sin(k),7,1.3),0.6,0xa3ba83,0.6)
            }
        case .ice:
            body(box(0,-6,w,12),6,[color(0xe3f9ff),color(night ? 0x85c1df:0xb3e4ef),color(night ? 0x498cbd:0x79b9d7,0.76)])
            band(box(10,-4.8,w-20,1.3),0.7,0xf4ffff,0.88)
            for x in stride(from:20.0,to:w-28,by:76) {
                ctx.saveGState();ctx.setAlpha(ease((w-x-28)/40))
                defer {ctx.restoreGState()}
                let facet=CGMutablePath();facet.addLines(between:[point(x,-4),point(x+13,1),point(x+7,6)])
                ctx.line(facet,0xe5fbff,0.75,0.6)
                band(box(x+23,-1,22,0.8),0.4,0xeaffff,0.65)
                band(box(x+36,3,11,0.8),0.4,0x4b9dc9,0.32)
            }
        case .rail:
            snowCover(false)
            body(box(9,-4,w-18,10),4,[color(night ? 0x9da8af:0xc7c9c8),color(night ? 0x677c88:0xa5b1b6,0.85)])
            for x in stride(from:11.0,to:w-10,by:12) {
                ctx.saveGState();ctx.setAlpha(ease((w-x-10)/16))
                defer {ctx.restoreGState()}
                band(box(x,-4.7,4.5,11),1,night ? 0x775b46:0xa97950)
                band(box(x+0.7,-3.8,0.7,8.5),0.3,0xd5ae7a,0.65)
                for y in [-2.0,3.3] {ctx.dot(x+2.2,y,0.65,0x3c434b)}
            }
            for y in [-3.0,2.3] {
                band(box(6,y,w-12,2.2),1.0,0x465b69)
                band(box(7,y,w-14,0.8),0.4,night ? 0xc1d8e6:0xf1f3ed)
            }
        case .wood:
            body(box(0,-4,w,10),5,[color(night ? 0xd3a375:0xe8bd8c),color(night ? 0x9f6f4d:0xc08b5a),color(night ? 0x654b40:0x8f623f,0.88)])
            band(box(9,-3.3,w-18,1.0),0.5,0xffdbab,0.75)
            band(box(8,3.6,w-16,0.7),0.35,0x653f30,0.4)
            for x in stride(from:19.0,to:w-12,by:59) {
                ctx.saveGState();ctx.setAlpha(ease((w-x-12)/48))
                defer {ctx.restoreGState()}
                band(box(x,-3.2,0.8,8),0.4,0x774b36,0.6)
                let grain=CGMutablePath();grain.move(to:point(x+7,-1))
                grain.addQuadCurve(to:point(min(w-10,x+45),-1.4),control:point(x+24,-3))
                ctx.line(grain,0xf2c794,0.65,0.47)
                if x+41<w-10 {ctx.setStrokeColor(color(0x855937,0.35));ctx.setLineWidth(0.7);ctx.strokeEllipse(in:box(x+32,-1,6,1.8))}
            }
        case .icing:
            body(box(0,-4,w,12),6,[color(0xf6ce90),color(night ? 0xbf8756:0xdca366),color(night ? 0x805537:0xa37245,0.88)])
            ctx.scope {
                ctx.addPath(CGPath(roundedRect:box(0,-4,w,12),cornerWidth:6,cornerHeight:6,transform:nil));ctx.clip()
                Self.snowbank(ctx,in:box(0,-9,w,13),night:night)
            }
            for x in stride(from:19.0,to:w-17,by:67) {
                ctx.saveGState();ctx.setAlpha(ease((w-x-17)/24))
                defer {ctx.restoreGState()}
                let drip=CGMutablePath();drip.move(to:point(x-6,-0.8))
                drip.addCurve(to:point(x+6,-0.8),control1:point(x-6,8),control2:point(x+5,7))
                drip.closeSubpath();ctx.setFillColor(color(0xf7f4e9));ctx.addPath(drip);ctx.fillPath()
            }
            for i in 0..<Int(w/23) {
                let x=12+Double(i)*23,y = -4+sin(Double(i)*2.3)*1.5
                ctx.saveGState();ctx.setAlpha(ease((w-x-10)/23))
                defer {ctx.restoreGState()}
                let sprinkle=CGMutablePath();sprinkle.addLines(between:[point(x,y),point(x+2.8,y+1.2)])
                ctx.line(sprinkle,[0xd77971,0x64ab98,0xe6b969][i%3],1.7)
            }
        case .local:break
        }
        return ctx.makeImage()!
    }

    // The material's colour and light continue down onto the rounded Dock glass,
    // disappearing before the icon bodies rather than ending in a floating line.
    func dockContact(_ s:Story) {
        let w=s.span,tint:Int
        switch s.terrain {
        case .grass:tint=0x82af91
        case .wood,.icing:tint=0xe8b981
        case .rail:tint=0xc2d6e1
        default:tint=0xc2e9ff
        }
        c.scope {
            let glass=CGPath(roundedRect:box(0,-1,w,68),cornerWidth:20,cornerHeight:20,transform:nil)
            c.addPath(glass);c.clip()
            let shade=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),
                colors:[color(0x1e3447,0.24),color(0x1e3447,0)] as CFArray,locations:[0,1])!
            c.drawLinearGradient(shade,start:point(0,3),end:point(0,17),options:[])
            let wash=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),
                colors:[color(tint,s.night ? 0.43:0.35),color(tint,0.16),color(tint,0)] as CFArray,locations:[0,0.42,1])!
            c.drawLinearGradient(wash,start:point(0,3),end:point(0,34),options:[])
            // The same material continues over the glass, with a translucent
            // feathered end. The opaque walking surface stays above the icons.
            for i in 0...Int(w/76) {
                let x=16+Double(i)*76+8*sin(Double(i)*2.1)
                let visible=ease((w-x-8)/26)
                guard visible>0 else {continue}
                c.scope {
                    c.setAlpha(visible)
                    switch s.terrain {
                    case .snow,.drifts,.ice,.rail:
                        let ice=s.terrain == .ice,span=ice ? 23.0:29.0,reach=13+5*sin(Double(i)*1.7+0.8)
                        let frost=CGMutablePath();frost.move(to:point(x-span,3))
                        if ice {
                            frost.addLines(between:[point(x+span,3),point(x+8,reach+5),point(x+3,reach-1),point(x-10,reach+2)])
                        } else {
                            frost.addCurve(to:point(x+span,3),control1:point(x-span*0.5,reach*1.9),control2:point(x+span*0.4,reach*1.65))
                        }
                        frost.closeSubpath();c.addPath(frost);c.clip()
                        let ramp=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),
                            colors:[color(ice ? 0xc8f5ff:0xf2faff,ice ? 0.62:0.74),color(0xc9e9f7,0)] as CFArray,locations:[0,1])!
                        c.drawLinearGradient(ramp,start:point(0,4),end:point(0,reach+5),options:[])
                    case .grass:
                        let root=CGMutablePath();root.move(to:point(x,3));root.addCurve(to:point(x+12,21),control1:point(x-4,12),control2:point(x+14,13))
                        c.line(root,0x789a61,1.1,0.5)
                        c.scope {c.move(x+7,12);c.rotate(by:0.65);c.setFillColor(color(0x92b276,0.46));c.fillEllipse(in:box(-5,-1.5,10,3))}
                    case .icing:
                        let drip=CGMutablePath();drip.move(to:point(x-3,3));drip.addLine(to:point(x+4,3))
                        drip.addCurve(to:point(x-3,3),control1:point(x+6,20),control2:point(x-4,17));drip.closeSubpath()
                        c.setFillColor(color(0xfff2df,0.65));c.addPath(drip);c.fillPath()
                    case .wood,.local:break
                    }
                }
            }
            if s.lit {
                if s.hasScenery {spill(s.buildingX,7,s.placeSize*1.45,15,0xffbe79,s.night ? 0.30:0.15)}
                for x in [25.0,w-25] {spill(x,7,48,16,tint,s.night ? 0.24:0.13)}
            }
        }
        for right in [false,true] {
            c.scope {
                c.move(right ? w:0,0);c.scaleBy(x:right ? -1:1,y:1)
                let seam=CGMutablePath();seam.move(to:point(2,22))
                seam.addCurve(to:point(20,1),control1:point(2,9),control2:point(8,1))
                c.line(seam,tint,1.0,0.36)
            }
        }
    }

    // Small environmental groups occupy the gaps between the story's permanent
    // props. Their visibility is continuous as the Dock grows or shrinks.
    private func habitatSurroundings(_ s:Story) {
        guard s.onStage == .home,s.opts.trim,s.hasScenery else {return}
        let w=s.span,baseSize=min(42,max(30,s.visitorSize)),wide=ease((w-330)/150)
        guard wide>0 else {return}
        var occupied:[(Double,Double)]=[(s.buildingX,s.placeSize*0.64)]
        if s.accent != nil {occupied.append((s.accentX,s.placeSize*0.4))}
        for (f,other) in [(s.hero,false),(s.second,true)] {
            guard let f else {continue}
            let q=s.habitatFrame(f,other:other),size=q.h,d=q.direction
            occupied.append((q.home,size*0.82))
            for (_,x,_,w,_) in s.lifeObjects(q) {occupied.append((x,size*(w/2+0.35)))}
            switch f {
            case .santa:occupied.append((q.home+d*size*1.8,size*1.5))
            case .express:
                occupied.append((q.home+d*size*2.1,size*1.5));occupied.append((q.far,size*1.2))
            case .rabbit:occupied.append((q.far-d*size*0.95,size*1.8))
            case .kitten:occupied.append((q.home+d*size*1.85,size*0.8))
            case .deer:occupied.append((q.far,size*0.65))
            case .penguin:occupied.append((size*1.5,size*1.5))
            default:break
            }
        }
        for (index,fraction) in [0.17,0.40,0.62,0.83].enumerated() {
            let x=w*fraction
            let room=occupied.reduce(min(x,w-x)) {min($0,abs(x-$1.0)-$1.1)}
            let fit=wide*ease((room-20)/30)
            guard fit>0.02 else {continue}
            let h=baseSize*fit
            c.scope {
                c.setFillColor(color(0x263d3e,0.10));c.fillEllipse(in:box(x-h*0.75,-0.5,h*1.5,3))
                func prop(_ kind:Building,_ offset:Double,_ scale:Double) {
                    c.scope {c.move(0,-1);landmark(kind,at:x+offset*h,size:h*scale,state:s)}
                }
                func parcels() {prop(.parcels,-0.10,0.72);sprite(.sack,x+h*0.48,0,h*0.48)}
                func snowballs() {
                    for (dx,y,r) in [(-0.28,-0.13,0.16),(0.08,-0.12,0.15),(-0.08,-0.37,0.13)] {
                        c.dot(x+dx*h,y*h,r*h,0xd5e9f4);c.dot(x+(dx-0.025)*h,(y-0.025)*h,r*h*0.85,0xf9fdff)
                    }
                }
                func iceChips() {
                    for (i,dx) in [-0.4,-0.06,0.24].enumerated() {
                        let height=h*[0.39,0.63,0.29][i],width=h*0.23
                        let chip=polygon([(x+dx*h-width/2,0),(x+dx*h-width*0.32,-height*0.8),(x+dx*h,-height),
                                          (x+dx*h+width*0.42,-height*0.72),(x+dx*h+width/2,0)])
                        c.setFillColor(color(0xa3d8e9,0.8));c.addPath(chip);c.fillPath()
                        c.line(polygon([(x+dx*h,-height),(x+dx*h+width*0.1,-1)]),0xecfcff,1.0,0.8)
                    }
                }
                switch s.terrain {
                case .snow:
                    switch index {
                    case 0:prop(.fence,0,0.88)
                    case 1:parcels()
                    case 2:prop(.fence,-0.2,0.88);figure(.parcel,x+h*0.4,0,h*0.36)
                    default:prop(.toys,0,0.95)
                    }
                case .drifts:
                    if s.hero == .rabbit || s.second == .rabbit {
                        switch index {
                        case 0:prop(.hay,0,0.64)
                        case 1:prop(.fence,-0.18,0.85);snowballs()
                        case 2:snowballs()
                        default:prop(.berries,0,0.74)
                        }
                    } else {
                        switch index {
                        case 0:prop(.forest,0,1.10)
                        case 1:prop(.hay,0,0.86)
                        case 2:prop(.berries,-0.25,0.75);prop(.fence,0.4,0.61)
                        default:prop(.fence,0,0.88)
                        }
                    }
                case .grass:
                    switch index {
                    case 0:prop(.forest,0,0.95)
                    case 1:prop(.berries,0,0.86)
                    case 2:prop(.berries,-0.15,0.55);prop(.fence,0.35,0.65)
                    default:prop(.nest,0,0.82)
                    }
                case .rail:
                    switch index {
                    case 0:prop(.signal,0,0.92)
                    case 1:prop(.parcels,0,0.86)
                    case 2:prop(.fence,0,0.9)
                    default:prop(.sack,-0.22,0.78);figure(.parcel,x+h*0.37,0,h*0.36)
                    }
                case .ice:
                    switch index {
                    case 0:prop(.skis,0,0.96)
                    case 1:iceChips()
                    case 2:snowballs();iceChips()
                    default:prop(.fence,0,0.76)
                    }
                case .wood:
                    switch index {
                    case 0:prop(.books,0,0.88)
                    case 1:prop(.books,0,0.72)
                    case 2:prop(.parcels,0,0.77)
                    default:prop(.sack,-0.10,0.65);figure(.bell,x+h*0.4,0,h*0.32)
                    }
                case .icing:
                    switch index {
                    case 0:prop(.sweets,0,0.92)
                    case 1:figure(.cane,x-h*0.18,0,h*0.86)
                    case 2:prop(.parcels,0,0.80)
                    default:prop(.sweets,-0.1,0.6)
                    }
                case .local:break
                }
                if s.lit {
                    spill(x,2,h,8,s.terrain == .ice ? 0xb4edff:0xffc778,0.26)
                }
            }
        }
    }

    private func bankDress(_ s:Story) {
        guard s.opts.trim else {return}
        let w=s.span,length=min(174,w*0.25)
        if [.snow,.drifts,.wood,.rail].contains(s.terrain) {
            for right in [false,true] {
                c.scope {
                    c.move(right ? w-7:7,3);c.scaleBy(x:right ? -1:1,y:1)
                    // Reuse the painted evergreen art so the front edge belongs
                    // to the same toy world as the cottages and characters.
                    c.paint(parts[.green]!,box(0,0,length,11))
                    for x in [length*0.22,length*0.77] {
                        for (dx,dy) in [(-1.3,0.0),(1.2,0.4),(0,2.0)] {
                            c.dot(x+dx,5.2+dy,1.25,0xa83f39);c.dot(x+dx-0.3,4.8+dy,0.4,0xf2aa83)
                        }
                    }
                }
            }
            let middle=ease((w-520)/200)
            if middle>0 {
                c.scope {
                    c.move(w*0.5,3);c.scaleBy(x:middle,y:middle)
                    c.paint(parts[.green]!,box(-length*0.5,0,length,10))
                    if s.lit {festoon(-length*0.48,length*0.48,y:0,sag:3.4,count:6,palette:[0xffc773,0xffdfac])}
                }
            }
        } else if s.terrain == .grass {
            for right in [false,true] {
                c.scope {
                    c.move(right ? w-9:9,0);c.scaleBy(x:right ? -1:1,y:1)
                    for i in 0..<6 {
                        let x=Double(i)*17+5,y=5+2*sin(Double(i)*1.9)
                        let stem=CGMutablePath();stem.move(to:point(x,2));stem.addQuadCurve(to:point(x+6,y+4),control:point(x+4,3))
                        c.line(stem,0x52754d,0.8)
                        c.scope {c.move(x+4,y);c.rotate(by:-0.5);c.setFillColor(color(s.night ? 0x779e73:0x8ba968));c.fillEllipse(in:box(-4,-1,8,3))}
                    }
                }
            }
        } else if s.terrain == .ice {
            for right in [false,true] {
                for i in 0..<5 {
                    let x=(right ? w-13:13)+(right ? -1.0:1.0)*Double(i)*14
                    let tip=9+3*cos(Double(i)*2.1),shard=polygon([(x-2.3,4),(x+2.3,4),(x+0.3,tip)])
                    c.setFillColor(color(0xc1edff,0.8));c.addPath(shard);c.fillPath()
                    c.line(polygon([(x-0.7,4),(x+0.3,tip)]),0xf5ffff,0.65,0.8)
                }
            }
        }
    }

    func trail(_ s: Story, preview: Bool) {
        let w=s.span, night=s.night, terrain=s.terrain
        if s.opts.snow>0 {
            localSnow(w*0.5,w,preview ? 68:65,Int(w/54)*s.opts.snow)
        }
        let key=TrailKey(width:w,terrain:terrain,night:night)
        if trailImage?.key != key {trailImage=(key,paintBank(width:w,terrain:terrain,night:night))}
        dockContact(s)
        c.paint(trailImage!.image,box(0,-28,w,52))
        bankDress(s)
        if s.show.special || s.show.game {return}
        habitatSurroundings(s)
        if s.hasScenery && s.onStage != .reunion && s.onStage != .parade {building(s)}
        if s.lit {trailLights(s)}
        if s.opts.trim && night && !preview {
            for i in 0..<min(4,Int(w/155)) {
                let n=Double(i)
                fadeIn(ease((w-155*Double(i+1))/70)) {
                    glint(w*(0.15+n*0.22),-33-14*sin(3.75*n),3.5,2.3*n)
                }
            }
        }
    }
}
