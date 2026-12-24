import AppKit
import CoreText

extension Scene {
    // Use the glyphs themselves for contrast on both white windows and dark wallpapers.
    @discardableResult func ink(_ text:String,_ y:Double,_ size:Double,_ tint:Int=0xffffff,_ bold:Bool=false) -> Double {
        let base=NSFont.systemFont(ofSize:size,weight:bold ? .heavy:.semibold)
        let descriptor=base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor
        let font=NSFont(descriptor:descriptor,size:size) ?? base
        let style:[NSAttributedString.Key:Any]=[.font:font,.foregroundColor:NSColor(cgColor:color(tint))!]
        let line=CTLineCreateWithAttributedString(NSAttributedString(string:text,attributes:style))
        let outlineStyle:[NSAttributedString.Key:Any]=[.font:font,.foregroundColor:NSColor(cgColor:color(0x142b37,0.75))!]
        let edge=CTLineCreateWithAttributedString(NSAttributedString(string:text,attributes:outlineStyle))
        let width=CTLineGetTypographicBounds(line,nil,nil,nil)
        c.scope {
            c.move(-width/2,y+size*0.35);c.scaleBy(x:1,y:-1)
            c.setStrokeColor(color(0x122c34,0.93))
            c.setLineWidth(max(1.42,size*0.058));c.setLineJoin(.round)
            for outline in [true,false] {
                c.scope {
                    c.textMatrix = .identity;c.textPosition = .zero
                    if outline {
                        c.setShadow(offset:CGSize(width:0,height:-2),blur:5,color:color(0x091926,0.64))
                        c.setTextDrawingMode(.fillStroke)
                    } else {c.setTextDrawingMode(.fill)}
                    CTLineDraw(outline ? edge:line,c)
                }
            }
        }
        return width
    }
    func celebration(_ r:RoundResult,_ time:Double,_ w:Double,_ reduced:Bool) {
        c.move(w/2,0);t=time;a=t*tau/12
        let bounds=c.boundingBoxOfClipPath
        let scale=min(1,bounds.height/345,bounds.width/355)
        c.scaleBy(x:scale,y:scale)
        let half=min(0.5*bounds.width/scale,690)
        let fade=ease(time/0.27)*ease((RoundResult.length-time)/0.59)
        fadeIn(fade) {
            let flash=time-r.fireAt
            if r.record && !reduced {
                let delta=min(half*0.71,218)
                for k in 0..<(r.flyby ? 5:3) {
                    let dir=k%2==0 ? -1.0:1.0
                    let x=dir*delta*(k>1 ? 1.26:1)
                    let y=[-69.0,-98,14,-12,-128][k]
                    firework(x,y,flash-[0,0.31,0.72,1.26,1.51][k],k,min(bounds.height/scale*0.5-32,388))
                }
                if r.flyby && flash>1.3 && flash<4.1 {
                    let u=(flash-1.3)/2.8
                    let x = -half+(2*half+132)*u
                    c.scope {
                        c.move(0,-137-19*sin(u*Double.pi))
                        team(x,39,1,x+half,0.88,0.38,0.32,nil)
                    }
                }
            }
            let progress=reduced ? 1:1-pow(1-limit((time-0.35)/0.96),3)
            let ding=r.record && flash>=0
            let gold=0xffdb75
            if !reduced {
                for i in 0..<14 {
                    let k=Double(i),u=phase(time*0.38+k*0.236)
                    let x=(i%2==0 ? -1.0:1.0)*(76+48*abs(sin(1.89*k)))
                    glint(x,112-u*220,4.5*sin(u * .pi),k)
                }
            }
            c.scope {
                c.move(0,-74-(reduced ? 0:8*sin(.pi*limit(time/0.64))))
                switch r.mode {
                case .rescue:figure(.wave,0,0,59,0.04*sin(5*time))
                case .hideCat:boxCat(0,58,1,ease(time/0.38),0.15*sin(time*4),0)
                case .buildSnow:snowPerson(r.snow,max(1,r.snowCount),r.snowDress,0,62)
                case .runner:articulatedCookie(Walk(x:0,joints:CookiePose(arms:0.55+0.15*sin(time*5),legs:0.59)),56,0,CookiePose(arms:0.55+0.15*sin(time*5),legs:0.59))
                default:sprite(.standing,0,0,56,0.07*sin(time*4))
                }
                if ding {
                    c.move(31,-49)
                    c.rotate(by:0.25)
                    let crown=polygon([(-11,-1),(-14,-14),(-6,-9),(0,-19),(6,-9),(14,-14),(11,-1)])
                    c.setFillColor(color(0xffda59));c.addPath(crown);c.fillPath();c.line(crown,0xa86024,1.4)
                    c.dot(0,-9,2.5,0xee3b40)
                }
            }
            ink(r.mode.title+"  ·  "+(r.endless ? "无尽":"普通"),-57,14)
            c.scope {
                let pulse=ding && !reduced ? 0.09*sin(.pi*limit(flash/0.45)):0
                c.scaleBy(x:1+pulse,y:1+pulse)
                ink(String(Int((Double(r.points)*progress).rounded())),-14,min(58,284/Double(String(r.points).count)),ding ? gold:0xffffff,true)
            }
            for i in 0..<3 {
                let x=Double(i-1)*30,y=i==1 ? 41.0:44.0
                let u=reduced ? 1:limit((time-0.72-Double(i)*0.19)/0.36)
                let lit=i<r.stars && u>0,h=i==1 ? 29.0:24.0
                fadeIn(lit ? 1:0.36) {
                    if lit {glow(x,y-10,20,0.43)}
                    figure(.star,x,y,h*(lit ? 1+0.22*sin(.pi*u):0.71),0.12*Double(i-1))
                }
            }
            ink((r.record && !ding) || (r.perfect && progress<0.9995) ? "本局得分":r.message,66,19,ding ? gold:0xffffff,true)
            ink(r.detail,93,14)
            ink("历史最高  \(r.best) 分",117,15,0xffe3a0,true)
        }
    }
    private func firework(_ x:Double,_ y:Double,_ age:Double,_ seed:Int,_ base:Double) {
        guard age > -0.48 && age<1.78 else {return}
        if age<0 {
            let u=1+age/0.48
            for i in 0...12 {
                let k=Double(i)/13,q=max(0,u-0.126*k)
                c.dot(x*(1.52-0.52*q),base+(y-base)*(1-pow(1-q,1.5)),2.4*(1-k),0xffdb78,1-k)
            }
            return
        }
        let colors=[0xff7167,0xffda78,0x50e0bd,0xffc756,0xff877d]
        let tint=colors[seed]
        glow(x,y,54,0.84*exp(-12*age))
        let radius=seed<2 ? 104.0:78.0
        for i in 0..<58 {
            let n=Double(i),a=n*2.39996+Double(seed)
            let speed=radius*(0.63+0.37*sin(33*n))
            let life=1.08+0.61*abs(cos(23*n))
            let opacity=(1-ease((age-0.35)/(life-0.35)))*(0.78+0.22*cos(n+age*28))
            if opacity<=0 {continue}
            func pos(_ v:Double)->CGPoint {
                let r=speed*(1-exp(-3.8*v))
                return point(x+r*cos(a),y+r*sin(a)+v*v*42)
            }
            let tip=pos(age),tail=pos(max(0,age-0.072))
            let path=CGMutablePath()
            path.move(to:tail);path.addLine(to:tip)
            let hue=i%3==0 ? 0xffdf91:tint
            c.line(path,hue,2.5,opacity*0.87)
            c.dot(tip.x,tip.y,2.0,hue,opacity)
            c.dot(tip.x,tip.y,0.8,0xfffde2,opacity)
            if i%9==0 {glint(tip.x,tip.y,5*opacity,n)}
            if i%17==1 {figure(seed%2==0 ? .heart:.star,tip.x,tip.y,9*opacity,a*0.3)}
        }
    }
}
