import CoreGraphics
import Foundation

extension JournalFinale {
    func backdrop(_ sky:CGRect) {
        let ramp=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),
            colors:[color(0x061332),color(0x1b3e68),color(0x536595),color(0x152344)] as CFArray,
            locations:[0,0.35,0.68,1])!
        c.drawLinearGradient(ramp,start:point(0,sky.minY),end:point(0,sky.maxY),options:[])
        for i in 0..<1300 {
            let n=Double(i)
            c.dot(sky.minX+sky.width*phase(sin(n*78.713)*178.21),sky.minY+sky.height*phase(cos(n*1.731)*53.187),
                  0.3+phase(n*0.736),0xe1eaff,0.15+0.6*phase(n*0.754))
        }
        for side in [-1.0,1.0] {
            for i in 0..<8 {
                let n=Double(i)
                scene.spill(800+side*(550+150*cos(n)),30+102*n,350,125,0x967ee2,0.13)
            }
        }
    }

    func atmosphere(_ sky:CGRect,_ night:Double) {
        guard night>0 else {return}
        for i in 1...196 {
            let n=Double(i),x=sky.minX+sky.width*phase(n*0.618),y=sky.minY+sky.height*phase(sin(n*0.88193)*26.703)
            let twinkle=0.52+0.34*cos(n+beat*2)
            c.dot(x,y,0.66+phase(0.83*n),0xfff6e8,night*twinkle)
        }
        let k=ease((t-1.4)/2.4)*night
        guard k>0 else {return}
        for side in [-1.0,1.0] {
            let ribbon=CGMutablePath()
            for i in 0...96 {
                let u=Double(i)/96,x=800+side*(382+u*(sky.width/2-320))
                let y=198-133*u+32*sin(8*u+beat*0.44+side)+11*sin(19*u-beat*0.6)
                if i==0 {ribbon.move(to:point(x,y))} else {ribbon.addLine(to:point(x,y))}
                let strength=sin(u*Double.pi)*k
                scene.spill(x,y-35,23,92+25*cos(u*14+beat),side>0 ? 0x55ffce:0x68cacc,0.068*strength)
                scene.spill(x,y-88,32,92,0xb097ff,0.041*strength)
            }
            for w in [28.0,14,6] {c.line(ribbon,0x82ffdd,w,0.028*k)}
        }
    }

    func snow(_ sky:CGRect,_ night:Double,front:Bool) {
        let k=ease((t-1.4)/2)*night
        guard k>0 else {return}
        for i in 0..<(front ? 44:180) {
            let n=Double(i)+(front ? 231:0),depth=phase(0.721*n)
            let u=phase(n*0.618+beat*(0.033+0.037*depth)*(front ? 1.9:1))
            let x=sky.minX+sky.width*phase(n*0.41787)+22*sin(beat*0.85+n)
            let y=sky.minY+sky.height*u
            let alpha=k*ease(u*9)*ease((1-u)*9)
            if front {
                scene.spill(x,y,5+depth*7,6+depth*7,0xfffafa,alpha*0.34)
                c.dot(x,y,1+depth*1.8,0xffffff,alpha*0.51)
            } else {c.dot(x,y,0.8+depth*1.95,0xf3fdff,alpha*0.66)}
        }
    }

    // One trajectory per stable story, with the last mote reserved for the
    // tree. Reverse the waterfall on the way back to the Dock.
    func lastStar(_ dock:CGPoint) {
        let rise=ease((t-0.38)/2.1),fall=ease((t-7.74)/1.12)
        let x=dock.x+(247+50*sin(t*1.07))*(1-fall)*rise+(800-dock.x)*rise
        let y=dock.y+(258-(157+21*cos(t*2))*(1-fall)-dock.y)*rise
        let flash=exp(-pow((t-8.91)*4.6,2))
        let size=(16+49*fall+16*flash)*ease((14.51-t)/0.42)*ease(rise*4)
        guard size>0 else {return}
        scene.glow(x,y,size*(1.65+flash),0.6+0.1*cos(beat*3))
        scene.figure(.star,x,y+size/2,size,(1-fall)*sin(t*3))
        scene.glint(x+size*0.16,y-size*0.22,size*0.34,Double(Self.count-1))
    }

    func stories(_ dock:CGPoint) {
        let returning=t>15.45
        if !returning && t>4.5 {return}
        for i in 0..<Self.count {
            let n=Double(i),seed=phase(n*0.618)
            let u=returning ? limit((t-15.45-seed*0.5)/1.03):limit((t-0.18-seed*0.94)/1.74)
            guard u>0 else {continue}
            if !returning && i==Self.count-1 {continue}
            let end=point(62+1476*phase(12.7*sin(n*3.819+0.21)),35+338*phase(9.38*cos(n*0.709)))
            let alpha=returning ? sin(u*Double.pi):ease(u*6)*ease((4.44-t-seed*0.5)/1.3)
            guard alpha>0 else {continue}
            func path(_ p:Double)->CGPoint {
                let v=ease(p)
                if returning {
                    return point(800+(dock.x-800)*v+sin(n*16)*290*sin(.pi*p),
                                 510+(dock.y-510)*v-175*sin(.pi*p)*seed)
                }
                let x=dock.x+(phase(n*0.719)-0.5)*590
                return point(x+(end.x-x)*v+sin(n+5*p)*95*sin(.pi*p),
                             dock.y+(end.y-dock.y)*v-102*sin(.pi*p)-14*sin(t+n)*v)
            }
            let q=path(u),r=(3.5+4.2*seed)*alpha
            if u<1 {
                let trail=CGMutablePath();trail.move(to:q)
                for j in 1...6 {trail.addLine(to:path(max(0,u-Double(j)*0.009)))}
                c.line(trail,0xffce71,1.4,0.58*alpha*sin(.pi*u))
            }
            scene.glow(q.x,q.y,3*r,0.85*alpha)
            scene.figure(.star,q.x,q.y+r*0.74,1.5*r,0.4*sin(beat*2+n))
        }
    }

    func flight() {
        let u=limit((t-6.45)/3.55)
        guard u>0 else {return}
        let departure=ease((t-14)/0.9)
        let x = -138+1646*(u+u*u-u*u*u)+departure*620
        func path(_ p:Double)->Double {158-51*cos((p-550)*0.006)+16*sin(p*0.012)}
        let y=path(x)+65*ease((x-1200)/264)+6*sin(beat*3)-departure*100
        let h=105+19*ease(u)
        for i in 1...218 {
            let n=Double(i),v=phase(n*0.618+beat*0.29)
            let px=x-h*1.65-v*505
            let py=y+26*sin(v*5)+39*v+sin(n*94+beat*2)*(5+v*13)
            let k=(1-v)*ease(v*10)*ease((px-1090)/106)*ease((t-7.6)*2)
            let strength=max(k,(1-ease((t-8.2)/1.0))*(1-v)*ease(v*10))
            if strength>0 {
                scene.glow(px,py,5.5+5*sin(n),strength*0.69)
                c.dot(px,py,0.86+phase(n*0.787)*1.58,0xffedaa,strength)
                if i%11==0 {scene.glint(px,py,8*strength,n)}
            }
        }
        c.scope {
            c.move(x,y);c.rotate(by:-0.08+0.06*sin(beat*3))
            c.scope {
                c.move(0,6*sin(beat*6))
                scene.walkingDeer(size:h,walk:Walk(x:0,speed:1,distance:x+beat*145),affection:0,air:1)
            }
            scene.figure(.santa,-1.24*h,0.1*h,h)
            for j in [0.0,0.085] {
                let path=CGMutablePath()
                path.move(to:point(-0.77*h,(-0.26-j)*h))
                path.addQuadCurve(to:point(0.09*h,-0.52*h+6*sin(beat*6)),control:point(-0.38*h,(-0.1-j)*h))
                c.line(path,0xfed083,1.8)
            }
        }
    }

    func coronation() {
        for (i,start) in [8.88,9.31,9.73,10.25,12.54,12.89].enumerated() {
            let u=limit((beat-start)/1.72)
            if u<=0 || u>=1 {continue}
            let cx=[255.0,1240,116,353,152,272][i],cy=[112.0,260,160,201,142,100][i]
            for j in 0..<28 {
                let n=Double(j),angle=n*tau/28+0.25
                let r=(i==0 ? 102.0:72.0)*(0.58+0.42*phase(n*0.413))
                func q(_ p:Double)->CGPoint {
                    let d=r*(1-pow(1-p,3))
                    return point(cx+d*cos(angle),cy+d*sin(angle)+74*p*p)
                }
                let tip=q(u),k=ease((1-u)*1.8)
                let line=CGMutablePath();line.move(to:tip)
                for step in 1...6 {line.addLine(to:q(max(0,u-Double(step)*0.022)))}
                c.line(line,0xffbb51,3,k*0.4);c.line(line,0xffebaf,1.2,k)
                scene.glow(tip.x,tip.y,8,k)
            }
        }
    }
}
