import AppKit
import ImageIO

let tau = Double.pi * 2
func limit(_ x: Double) -> Double { min(1, max(0, x)) }
func ease(_ x: Double) -> Double { let k = limit(x); return k*k*(3-2*k) }
func phase(_ x: Double) -> Double { x - floor(x) }
func point(_ x: Double,_ y: Double) -> CGPoint { CGPoint(x:x,y:y) }
func box(_ x:Double,_ y:Double,_ w:Double,_ h:Double)->CGRect { CGRect(x:x,y:y,width:w,height:h) }
func color(_ rgb:Int,_ a:Double=1) -> CGColor {
    CGColor(srgbRed:Double((rgb>>16)&255)/255,green:Double((rgb>>8)&255)/255,
            blue:Double(rgb&255)/255,alpha:limit(a))
}
func loadTexture(_ url:URL) -> CGImage {
    let options = [kCGImageSourceShouldCacheImmediately:true] as CFDictionary
    guard let src = CGImageSourceCreateWithURL(url as CFURL,nil),
          let img = CGImageSourceCreateImageAtIndex(src,0,options) else {fatalError(url.lastPathComponent)}
    return img
}
extension CGContext {
    func scope(_ body: ()->Void) { saveGState(); body(); restoreGState() }
    func move(_ x:Double,_ y:Double){translateBy(x:x,y:y)}
    func pivot(_ x:Double,_ y:Double,_ angle:Double) {
        move(x,y); rotate(by:angle); move(-x,-y)
    }
    func paint(_ img:CGImage, _ r:CGRect) {
        scope { move(r.minX,r.maxY); scaleBy(x:1,y:-1)
            draw(img,in:box(0,0,r.width,r.height)) }
    }
    func dot(_ x:Double,_ y:Double,_ r:Double,_ rgb:Int,_ alpha:Double = 1) {
        setFillColor(color(rgb,alpha)); fillEllipse(in:box(x-r,y-r,r*2,r*2))
    }
    func line(_ path:CGPath,_ rgb:Int,_ thick:Double,_ opacity:Double = 1) {
        setLineCap(.round); setLineWidth(thick); setStrokeColor(color(rgb,opacity)); addPath(path); strokePath()
    }
}
enum Part:CaseIterable {
    case hat,falling,umbrella,empty,wave,boots,heart,fawn,happy
    case house,ginger,loco,wagon,fir,santa,deer,bunny,tree,star,big,little,cat,parcel,bow,bell,cane,green
    case doe,nap
    var rect:CGRect {
        switch self {
        case .hat: return box(37,99,348,262)
        case .falling: return box(444,45,348,355)
        case .umbrella: return box(879,0,336,418)
        case .empty: return box(9,509,404,266)
        case .wave: return box(439,425,355,385)
        case .boots: return box(832,490,418,301)
        case .heart: return box(53,866,311,352)
        case .fawn: return box(457,837,315,394)
        case .happy: return box(878,838,302,394)
        case .house: return box(125,2,318,262)
        case .ginger: return box(560,100,145,170)
        case .loco: return box(780,26,338,247)
        case .wagon: return box(1212,90,183,180)
        case .fir: return box(1478,85,156,186)
        case .santa: return box(125,272,331,244)
        case .deer: return box(589,274,285,243)
        case .bunny: return box(951,282,184,243)
        case .tree: return box(1210,284,214,241)
        case .star: return box(1478,317,166,153)
        case .big: return box(103,520,220,216)
        case .little: return box(383,553,153,175)
        case .cat: return box(601,524,182,207)
        case .parcel: return box(850,557,167,157)
        case .bow: return box(1091,557,210,169)
        case .bell: return box(1376,542,164,173)
        case .cane: return box(1591,565,92,150)
        case .green: return box(69,798,1635,84)
        case .doe: return box(125,10,645,858)
        case .nap: return box(894,110,840,658)
        }
    }
}

struct TrailKey: Equatable {
    let width: Double
    let terrain: Terrain
    let night: Bool
}
final class Scene {
    var kittenCoats=[Int:CGImage]()
    var trailImage: (key: TrailKey, image: CGImage)?
    var nightSnow = false
    var lamps = true
    let parts: [Part:CGImage]
    let places: [CGImage]
    let sprites:[CGImage]
    private let artDirectory:URL
    lazy var encores=loadTexture(artDirectory.appendingPathComponent("Encores.png"))
    let light:CGImage
    private var haloes = [Int:CGImage]()
    // The classic reunion cottage has its own atlas, keyed by nil.
    var unlitPlaces = [Building?:CGImage]()
    let turnArt:[CGImage]
    let vehicleTurnArt:[CGImage]
    let deerNestArt:CGImage
    let dailyArt:[CGImage]
    var c:CGContext!
    var t=0.0, a=0.0
    var depth=1.0, flakes=true
    init(art:URL) {
        let sprite = loadTexture(art)
        let games = loadTexture(art.deletingLastPathComponent().appendingPathComponent("Surprises.png"))
        let dir=art.deletingLastPathComponent()
        artDirectory=dir
        let friends=loadTexture(dir.appendingPathComponent("Companions.png"))
        let towns=loadTexture(dir.appendingPathComponent("Places.png"))
        let bounds = [
            box(18,18,286,294),box(334,21,276,290),box(639,5,293,309),box(950,29,293,284),
            box(5,323,311,291),box(335,324,276,291),box(647,323,261,294),box(942,340,306,276),
            box(3,669,313,249),box(319,626,303,295),box(634,621,291,302),box(949,630,299,291),
            box(12,943,295,301),box(322,941,295,304),box(648,937,261,308),box(950,950,284,294)
        ]
        turnArt=TurnArt.load(dir.appendingPathComponent("Turns.png"),columns:4,rows:4)
        vehicleTurnArt=TurnArt.loadVehicles(dir.appendingPathComponent("VehicleTurns.png"))
        deerNestArt=loadPropTexture(dir.appendingPathComponent("DeerNest.png"))
        dailyArt=DailySprite.load(dir)
        sprites=Sprite.load(from:dir)
        var buildings=bounds.map {towns.cropping(to:$0)!} + Array(sprites[32...])
        buildings[Building.hollow.rawValue]=loadPropTexture(dir.appendingPathComponent("SquirrelHome.png"))
        places=buildings
        parts = Dictionary(uniqueKeysWithValues: Part.allCases.map{ p in
            let sheet:CGImage
            switch p {
            case .doe,.nap: sheet=friends
            case .hat,.falling,.umbrella,.empty,.wave,.boots,.heart,.fawn,.happy:sheet=games
            default:sheet=sprite
            }
            return (p,sheet.cropping(to:p.rect)!)
        })
        let rgb = CGColorSpaceCreateDeviceRGB()
        let glow = CGContext(data:nil,width:128,height:128,bitsPerComponent:8,bytesPerRow:0,space:rgb,
                             bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        let grad = CGGradient(colorsSpace:rgb,colors:[color(0xffffe6),color(0xffd071,0.76),
                                 color(0xffb047,0.21),color(0xffb750,0)] as CFArray,
                              locations:[0,0.17,0.51,1])!
        glow.drawRadialGradient(grad,startCenter:point(64,64),startRadius:0,endCenter:point(64,64),endRadius:64,options:[])
        light=glow.makeImage()!
    }
    func glow(_ x:Double,_ y:Double,_ r:Double,_ strength:Double,_ ratio:Double=1){
        c.scope {
            c.setAlpha(limit(strength))
            c.paint(light,box(x-r,y-r*ratio,2*r,2*r*ratio))
        }
    }
    // Coloured spill has no white centre. Only the light source itself gets
    // a small highlight. Reuse the same texture for each glass colour.
    func spill(_ x:Double,_ y:Double,_ width:Double,_ height:Double,_ tint:Int,_ strength:Double) {
        guard lamps, strength>0, width>0, height>0 else {return}
        if haloes[tint] == nil {
            let space=CGColorSpaceCreateDeviceRGB()
            let ctx=CGContext(data:nil,width:96,height:96,bitsPerComponent:8,bytesPerRow:0,
                              space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            let ramp=CGGradient(colorsSpace:space,colors:[color(tint),color(tint,0.55),
                              color(tint,0.11),color(tint,0)] as CFArray,locations:[0,0.31,0.72,1])!
            ctx.drawRadialGradient(ramp,startCenter:point(48,48),startRadius:0,endCenter:point(48,48),endRadius:48,options:[])
            haloes[tint]=ctx.makeImage()
        }
        c.scope {
            c.setAlpha(limit(strength))
            c.paint(haloes[tint]!,box(x-width,y-height,2*width,2*height))
        }
    }
    func glint(_ x:Double,_ y:Double,_ r:Double,_ offset:Double){
        let f=pow((sin(a*4+offset)+1)/2,3)
        let h=r*(0.3+0.84*f)
        glow(x,y,r*2,0.22+f*0.63)
        c.scope {
            c.move(x,y); c.rotate(by:sin(a*2+offset)*0.22)
            c.beginPath()
            c.move(to:point(0,-h*1.25))
            for i in 0..<4 {
                c.addQuadCurve(to:point(0.9*h*sin(Double(i+1)*tau/4),-1.25*h*cos(Double(i+1)*tau/4)),control:point(0,0))
            }
            c.setFillColor(color(0xfff9da,0.68+0.32*f)); c.fillPath()
        }
    }
    // Sprite-local coordinates match the original atlas, so the joints are resolution-independent.
    func put(_ p:Part,_ x:Double,_ y:Double,_ width:Double,_ tilt:Double=0,
             _ customize: (()->Void)? = nil) {
        let b=p.rect, s=width/b.width
        c.scope {
            c.move(x,y); c.rotate(by:tilt); c.scaleBy(x:s,y:s); c.move(-b.midX,-b.maxY)
            if let fn=customize {fn()} else {draw(p)}
        }
    }
    func draw(_ p:Part) {c.paint(parts[p]!,p.rect)}
    func cut(_ p:Part,_ paths:[CGPath]) {
        c.scope {
            c.addRect(p.rect)
            for path in paths {c.addPath(path)}
            c.clip(using:.evenOdd); draw(p)
        }
    }
    func piece(_ p:Part,_ path:CGPath,_ x:Double,_ y:Double,_ radians:Double) {
        c.scope { c.pivot(x,y,radians); c.addPath(path); c.clip(); draw(p) }
    }
    func polygon(_ pts:[(Double,Double)]) -> CGPath {
        let path=CGMutablePath()
        path.addLines(between:pts.map {point($0.0,$0.1)}); path.closeSubpath()
        return path
    }
    func steam(_ x:Double,_ y:Double,_ radius:Double,_ times:Double,_ drift:Double){
        for i in 0..<4 {
            let u=phase(times*t/12 + Double(i)/4)
            let xx=x-drift*u*u+sin(6*u)*4
            let yy=y-u*radius*5
            let r=radius*(0.25+u*0.9)
            let alpha=0.88*ease(u*12)*ease((1-u)*1.5)
            c.dot(xx,yy,r,0xfff2df,alpha);c.dot(xx-r*0.6,yy+r*0.2,r*0.64,0xfffbfa,alpha*0.8)
            c.dot(xx+r*0.64,yy-r*0.2,r*0.64,0xfff5ea,alpha*0.82)
        }
    }
    func wheel(_ p:Part,_ x:Double,_ y:Double,_ r:Double,_ theta:Double) {
        let mask=CGPath(ellipseIn:box(x-r,y-r,2*r,2*r),transform:nil)
        piece(p,mask,x,y,theta)
    }
    func station(resting:Bool=false){
        put(.house,195,590,247) {
            self.c.paint(self.cottage(),Part.house.rect)
            guard self.lamps else {return}
            let pulse = 0.60+0.16*sin(self.a*6)+0.11*sin(self.a*11)
            for (x,y,r) in [(325.0,91.0,43.0),(379,132,29),(212,184,22),(370,197,39),(263,201,51)] {
                self.glow(x,y,r,pulse)
            }
        }
        put(.fir,93,591,100)
        steam(150,394,15,4,43)
        let hop=Hop(1,resting ? t.truncatingRemainder(dividingBy:16)/1.2 : phase(t/3.1))
        articulatedCookie(Walk(x:330,lift:hop.arc*19),94,592,
                          CookiePose(arms:-0.77+hop.arc,legs:0.9-hop.arc*0.6))
        locomotive(-16+39*ease(t/4.5))
    }
    func locomotive(_ dx:Double, roll: Double? = nil){
        let bodyX=573+dx
        let trailerX=429+dx
        c.setFillColor(color(0xb55c29)); c.fill(box(trailerX+41,563,44,5))
        put(.wagon,trailerX,591,106) {
            self.draw(.wagon)
            for x in [1264.0,1342] {self.wheel(.wagon,x,241,22,(roll ?? dx)/14)}
        }
        put(.loco,bodyX,591,198) {
            self.draw(.loco)
            self.wheel(.loco,897,229,35,(roll ?? dx)/22)
            for x in [971.0,1027] {self.wheel(.loco,x,242,21,(roll ?? dx)/14)}
            if self.lamps {self.glow(1090,190,39,0.73+0.23*sin(self.a*4))}
        }
        steam(bodyX+54,488,18,6,51)
    }
    func sleigh() {
        let lift = pow((1+sin(a*2-0.2))/2,2)*46
        let sway = 12*sin(a*2)
        let stride = a*8
        let dX = 1074+sway+4*cos(stride)
        let dY = 581-lift*1.07-13*(1+sin(stride))
        let sX = 831+sway, sY = 589-lift
        let reins=CGMutablePath()
        reins.move(to:point(sX+77,sY-67))
        reins.addQuadCurve(to:point(dX+50,dY-71),control:point(997+sway,sY-24-20*sin(stride)))
        c.scope {
            c.move(dX,dY-1)
            walkingDeer(size:194,walk:Walk(x:0,speed:1,distance:t*135),affection:0,air:0.75)
        }
        c.line(reins,0xa94f2d,5); c.line(reins,0xf9bf56,3.1)
        let hand=polygon([(355,334),(364,303),(403,294),(418,336),(391,359),(373,353)])
        let wave=sin(a*10)*0.31*pow(max(0,cos(a*2-0.5)),2)
        put(.santa,sX,sY,239,-0.04*sin(a*2+0.2)){
            self.cut(.santa,[hand])
            self.piece(.santa,hand,376,348,wave)
        }
        guard depth>0 else {return}
        glint(dX+102,dY-110,13,3.6);glint(dX+122,dY-124,9,2.7)
        for i in 0..<9{
            let u=phase(t/2+Double(i)*0.131)
            let y=565-u*6-lift-12*sin(u*5+Double(i))
            c.dot(sX-85-82*u,y,3.6*(1-u),0xfff1ac,limit(lift/17)*(1-u))
        }
    }
    func lights(_ x:Double,_ y:Double,_ end:Double,_ endY:Double,_ drop:Double,_ count:Int,_ seed:Double) {
        guard lamps else {return}
        let path=CGMutablePath()
        path.move(to:point(x,y))
        path.addQuadCurve(to:point(end,endY),control:point((x+end)*0.5,(y+endY)*0.5+drop*2))
        c.line(path,0xb57236,2.6);c.line(path,0xffce72,1.35)
        for i in 1...count {
            let u=Double(i)/Double(count+1)
            let bx=x+(end-x)*u,by=y+(endY-y)*u+drop*4*u*(1-u)+5
            let f=0.55+0.32*sin(1.9*a-Double(i)*1.13+seed)
            glow(bx,by,13+10*f,0.28+0.59*f)
            c.dot(bx,by,4.9,0xffb240);c.dot(bx,by,2.6+1.45*f,0xffffde)
        }
    }
    func festival(){
        lights(1399,426,1550,441,22+3*sin(a*2),5,0)
        lights(1560,444,1807,463,17+2*sin(a*2+1),7,1.2)
        firTree()
        friends()
    }
    func firTree(star:Double=1) {
        put(.tree,1360,591,166){
            self.draw(.tree)
            guard self.lamps else {return}
            for (i,pt) in [(1290.0,358.0),(1342,375),(1291,412),(1324,459),(1269,473)].enumerated(){
                self.glow(pt.0,pt.1,21,0.47+0.43*sin(self.a*4+Double(i)*1.9))
            }
        }
        let reach=pow((1+cos(2*a))/2,3)
        put(.bunny,1262,592,129,-0.025+0.045*reach)
        put(.parcel,1201,593,60);put(.parcel,1444,591,60,0.05)
        guard star>0 else {return}
        let sx=1330+24*reach,sy=443-30*reach
        let f=0.5+0.5*sin(a*4+0.8)
        if lamps {glow(sx,sy-21,50+22*f,star*(0.42+f*0.48))}
        put(.star,sx,sy,(51+3*f)*star,0.08*sin(3*a))
        guard lamps else {return}
        glint(sx+7,sy-32,(11+6*f)*star,0.25)
        for i in 0..<6 {
            let p=Double(i)*tau/6 + 0.35*sin(a)
            glint(sx+42*cos(p),sy-21+38*sin(p),(3+4*f)*star,Double(i))
        }
    }
    func friends() {
        put(.big,1567,591,161)
        put(.little,1667,593,104)
        put(.cat,1790,598,131,0.025*sin(a*3))
        guard depth>0 else {return}
        for (i,p) in [(84.0,414.0),(344,399),(471,435),(680,446),(969,388),
                     (1190,470),(1513,383),(1661,412),(1857,425)].enumerated() {
            glint(p.0,p.1,Double(i%3)*4+8,Double(i)*1.8)
        }
    }
    func snowfall(_ foreground:Bool) {
        guard flakes else{return}
        let count=foreground ? 34 : 73
        for i in 0..<count {
            let seed=Double(i)+(foreground ? 301:4)
            let j=phase(sin(seed*125.2)*419.1)
            let k=phase(sin(33.3*seed)*900.8)
            let z=phase(j+t/12*(foreground ? 3 : (i%2==0 ? 1:2)))
            let x=k*1800+70+sin(z*5+seed)*26+sin(z*11+seed)*8
            let y=244+z*366
            let b=ease(z*3)*ease((1-z)*13)
            c.dot(x,y,(foreground ? 3.4:2)*j+1,0xfffcf6,b*(foreground ? 0.87:0.72))
        }
    }
    // A few broad drifts retain their shape on both the tiny platforms and a wide Dock.
    static func snowbank(_ ctx: CGContext, in rect: CGRect, night: Bool) {
        let h = rect.height, w = rect.width
        let cap = min(w / 4, h * 0.7)
        let path = CGMutablePath()
        let step=max(9,3.2*h)
        func crest(_ x:Double)->CGPoint {
            let u=(x-cap)/step
            return point(x,h*(0.23+0.15*sin(2.48*u+0.8)+0.07*sin(1.53*u)))
        }
        func slope(_ x:Double)->Double {
            let u=(x-cap)/step
            return h/step*(0.15*2.48*cos(2.48*u+0.8)+0.07*1.53*cos(1.53*u))
        }
        let left=crest(cap),right=crest(w-cap)
        path.move(to:left)
        var x=cap
        while x<w-cap {
            let end=min(w-cap,x+step),p=crest(x),q=crest(end),third=(end-x)/3
            path.addCurve(to:q,control1:point(x+third,p.y+slope(x)*third),
                          control2:point(end-third,q.y-slope(end)*third))
            x=end
        }
        path.addCurve(to:point(w-cap,h*0.91),control1:point(w+cap*0.38,right.y),
                      control2:point(w+cap*0.28,h*0.91))
        path.addLine(to:point(cap,h*0.91))
        path.addCurve(to:left,control1:point(-cap*0.28,h*0.91),control2:point(-cap*0.38,left.y))
        path.closeSubpath()
        let shades = [color(0xffffff),color(night ? 0xf0f8ff:0xf9fdff),
                      color(night ? 0xbbdafa:0xd5ebff)]
        let gradient = CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB)!,
                                  colors:shades as CFArray, locations:[0,0.59,1])!
        ctx.scope {
            ctx.move(rect.minX,rect.minY)
            ctx.addPath(path)
            ctx.clip()
            ctx.drawLinearGradient(gradient,start:.zero,end:point(0,h*0.94),options:.drawsAfterEndLocation)
        }
    }
    func rim(){
        let width=1820.0
        c.scope{
            let contact=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),
                colors:[color(0xc9e8ff,0.19),color(0xc9e8ff,0)] as CFArray,locations:[0,1])!
            c.clip(to:box(61,575,width,45))
            c.drawLinearGradient(contact,start:point(61,590),end:point(61,615),options:[])
            Self.snowbank(c,in:box(61,582,width,12),night:nightSnow)
        }
        guard depth>0.05 else {return}
        // Small downward swags leave the icons and the running application dots legible.
        c.scope {
            c.move(0,582)
            c.scaleBy(x:1,y:0.77+0.23*depth)
            c.setShadow(offset:CGSize(width:0,height:-4),blur:6,color:color(0x1d2240,0.28))
            c.paint(parts[.green]!,box(66,2,430,39))
            c.paint(parts[.green]!,box(1447,2,430,39))
        }
        for (i,x) in [266.0,730,1180,1698].enumerated(){
            let length=(i==0 || i==3) ? 36.0:23.0
            let bob=0.13*sin(a*4+Double(i)*1.9)
            let y=586+length*depth
            c.scope {
                c.pivot(x,y-7,bob)
                put(i%2==1 ? .bow:.bell,x,y+36,47)
            }
            if lamps {glow(x,y+20,34,0.34+0.19*sin(4*a+Double(i)))}
        }
        guard lamps else {return}
        let edges=[454.0,730,955,1180,1478]
        for i in 0..<4 {
            lights(edges[i],587,edges[i+1],587,15*depth+2*cos(a*2+Double(i)),6,Double(i))
        }
        for x in [100.0,159,210,300,380,425,1512,1570,1620,1735,1785,1840] {
            glow(x,609,18,0.3+0.29*sin(a*4+x*0.022))
        }
    }
    func render(_ ctx:CGContext,time:Double,resident:Bool=false) {
        c=ctx;t=time;a=t*tau/12
        let quiet = resident ? ease((time-Show.reunion.length+0.5)/0.9) : 0
        ctx.scope {
            ctx.interpolationQuality = .medium
            if depth>0.01 {
                ctx.scope {
                    ctx.addPath(CGPath(roundedRect:box(58,590,1824,180),cornerWidth:59,cornerHeight:59,transform:nil));ctx.clip()
                    ctx.setAlpha(0.11*depth)
                    ctx.beginTransparencyLayer(auxiliaryInfo:nil)
                    ctx.move(0,590);ctx.scaleBy(x:1,y:-0.27);ctx.move(0,-590)
                    put(.house,195,590,247) {self.c.paint(self.cottage(),Part.house.rect)}
                    put(.tree,1360,591,166)
                    let lift=pow((1+sin(a*2-0.2))/2,2)*46
                    if quiet == 0 {
                        put(.santa,830+12*sin(a*2),589-lift,239)
                        put(.deer,1074+12*sin(a*2),581-lift*1.07-13*(1+sin(8*a)),194)
                    }
                    put(.cat,1790,598,131)
                    ctx.endTransparencyLayer()
                }
                for (i,x) in [203.0,658,912,1338,1752].enumerated() where lamps {
                    glow(x,601,112,depth*(0.21+0.19*sin(4*a+Double(i)*1.78)),0.82)
                }
            }
            snowfall(false)
            station(resting:quiet>0.5); festival()
            fadeIn(1-quiet) { sleigh() }
            fadeIn(quiet) { reunionRest(max(0,time-Show.reunion.length)) }
            rim()
            snowfall(true)
        }
        c=nil
    }
}
