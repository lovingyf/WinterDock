import Foundation
import CoreGraphics

// All distances in these cutaways are relative to the real Dock edge.
// Keep a fixed-size stroke and let the spaces between props absorb width.
extension Scene {
    func enamel(_ rect:CGRect,_ radius:Double,_ tint:Int,_ rim:Int?=nil,_ pen:Double=1) {
        let path=CGPath(roundedRect:rect,cornerWidth:radius,cornerHeight:radius,transform:nil)
        c.setFillColor(color(tint));c.addPath(path);c.fillPath()
        if let rim {c.line(path,rim,pen)}
    }

    func thread(_ x:Double,_ y:Double,_ ex:Double,_ ey:Double,_ tint:Int,_ width:Double) {
        let path=CGMutablePath()
        path.addLines(between:[point(x,y),point(ex,ey)])
        c.line(path,tint,width)
    }

    func cloud(_ x:Double,_ foot:Double,_ w:Double,_ opacity:Double) {
        fadeIn(opacity) {
            c.scope {
                c.move(x,foot);c.scaleBy(x:w/100,y:w/100)
                for (px,r) in [(-34.0,11.0),(-20,16),(-4,21),(13,16),(28,13),(40,8)] {
                    c.dot(px,-r*0.68,r,0xbedbee)
                    c.dot(px,-r*0.68-2.5,r,0xf5fcff)
                    c.dot(px-r*0.1,-r*1.1,r*0.54,0xffffff)
                }
                enamel(box(-39,-9,82,10),5,0xf5fcff)
            }
        }
    }

    func lamppost(_ x:Double,_ h:Double,_ brightness:Double) {
        c.scope {
            c.move(x,0);c.scaleBy(x:h/48,y:h/48)
            let iron=0x213e3d,brass=0xba7438
            enamel(box(-3.5,-5,7,6),1,iron)
            enamel(box(-2,-35,4,33),1,iron)
            thread(-0.7,-33,-0.7,-6,0x62917b,0.94)
            for y in [-5.0,-8,-30] {enamel(box(-2.6,y,5.2,1.7),0.8,brass)}
            enamel(box(-5,-33.2,10,2.7),1.15,iron)
            enamel(box(-4,-44,8,11),1.7,0x223f48,brass,0.8)
            if lamps {
                fadeIn(brightness) {
                    lantern(0,-38.2,1.04,nightSnow)
                    spill(0,-38,22,25,0xffc257,0.42)
                    spill(0,0,23,4,0xffc359,0.72)
                }
            }
            c.setFillColor(color(iron))
            c.addPath(polygon([(-6,-43),(0,-49),(6,-43)]));c.fillPath()
            thread(-5.5,-43,5.5,-43,brass,1)
            thread(-3.9,-45,0,-48,0xfffbf2,2)
            thread(0,-48,3.2,-45.5,0xfffbf2,2)
            if depth>0 {figure(.bow,0,-20.5,10)}
        }
    }

    func winterSky(_ s:Story,_ h:Double,_ top:Double,_ station:Bool) {
        guard s.opts.trim else {return}
        let w=s.span
        if station {
            if s.night {
                let x=0.82*w,y = -min(h*2.9,top-25)
                // A true crescent with a transparent cutout on any wallpaper.
                let moon=CGMutablePath()
                let r=h*0.225
                moon.move(to:point(x+0.23*r,y-r))
                moon.addCurve(to:point(x+r,y+0.49*r),control1:point(x-0.6*r,y-0.12*r),control2:point(x+0.17*r,y+0.72*r))
                moon.addCurve(to:point(x-0.83*r,y+0.6*r),control1:point(x+0.58*r,y+r*1.24),control2:point(x-0.42*r,y+1.24*r))
                moon.addCurve(to:point(x+0.23*r,y-r),control1:point(x-1.35*r,y-0.15*r),control2:point(x-0.64*r,y-1.08*r))
                glow(x,y,r*2,0.24)
                c.setFillColor(color(0xffefbb));c.addPath(moon);c.fillPath()
            } else {cloud(w*0.78,-h*2.08,h*0.91,0.68)}
        } else {
            let y=min(top-0.72*h,max(h*2.76,top*0.78))
            for (f,d) in [(0.19,0.0),(0.77,1.7)] {
                cloud(w*f+h*0.31*sin(0.37*t+d),-y+0.24*h*d,h*(1.15+d*0.1),0.47)
            }
        }
        if s.night {
            for (i,f) in [0.155,0.35,0.69,0.925].enumerated() {
                let altitude=min(top-12,h*(1.72+0.52*abs(sin(Double(i)*1.78))))
                glint(f*w,-altitude,min(3.5,h*0.075),Double(i)*1.83)
            }
        }
    }

    func firGroup(_ x:Double,_ h:Double) {
        fadeIn(0.94) {
            figure(.fir,x-h*0.35,1,h*0.65)
            figure(.fir,x,1,h)
        }
    }

    // Windows dim in place, preserving the roof, edges and hand-painted frame.
    func holidayHouse(_ kind:Building,_ x:Double,_ h:Double,_ s:Story,_ power:Double) {
        if power<1 || !lamps {landmark(kind,at:x,size:h,state:s,lit:false)}
        if lamps {fadeIn(power){landmark(kind,at:x,size:h,state:s,lit:true)}}
    }

    func driftingStar(_ x:Double,_ y:Double,_ h:Double,_ u:Double) {
        guard depth>0 else {return}
        for j in 0..<5 {
            let i=Double(j)
            let p=phase(t*1.16+i/5)
            let scale=sin(.pi*p)*ease(u*6)*ease((1-u)*7)
            if scale>0.01 {
                let xx=x+h*(0.25+0.26*p)*sin(4*i+2*p)
                let yy=y-h*(0.62+p*1.07)
                if j==1 || j==4 {glint(xx,yy,0.084*h*scale,1.7*i)}
                else {c.dot(xx,yy,0.032*h*scale,0xffeca7)}
            }
        }
    }
}

// A short steam whistle. Generate mono PCM once, only when sound is enabled.
enum StationWhistle {
    static func wav(firework:Bool=false) -> Data {
        let rate=22050, count=Int(Double(rate)*1.18)
        var data=Data()
        func tag(_ value:String) {data.append(contentsOf:value.utf8)}
        func word(_ value:Int) {
            var n=UInt16(truncatingIfNeeded:value).littleEndian
            withUnsafeBytes(of:&n) { data.append(contentsOf:$0) }
        }
        func long(_ n:Int) {word(n);word(n>>16)}
        tag("RIFF");long(36+2*count);tag("WAVEfmt ");long(16)
        word(1);word(1);long(rate);long(rate*2);word(2);word(16)
        tag("data");long(count*2)
        var rumble=0.0
        for i in 0..<count {
            let u=Double(i)/Double(rate)
            if firework {
                rumble+=0.13*(Double.random(in:-1...1)-rumble)
                let tail=exp(-6*u)*ease(u*120)
                let shimmer=sin(tau*1318.5*u)+0.6*sin(tau*1975.5*u)
                word(Int(13000*tail*rumble+760*ease(11*u)*exp(-3.7*u)*shimmer))
                continue
            }
            let envelope=ease(u/0.14)*(1-ease((u-0.44)/0.70))
            let time=u-0.008*(1-exp(-u*16))+0.00019*sin(16.3*u)
            let note=sin(tau*494*time)+0.45*sin(tau*623*time)+0.24*sin(tau*742*time)
            word(Int(2100*envelope*note))
        }
        return data
    }
}
