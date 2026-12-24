import CoreGraphics
import Foundation

struct Lane {
    let left:Double, right:Double
    var width:Double {right-left}
    func x(_ fraction:Double)->Double {left+width*limit(fraction)}
    func fit(_ x:Double,_ radius:Double)->Double {min(right-radius,max(left+radius,x))}
}
extension Story {
    func lane(_ other:Bool=false,shared:Bool=false)->Lane {
        let split = second != nil && !shared
        var left = split && other ? span/2+4:4
        var right = split && !other ? span/2-4:span-4
        if hasScenery {
            if buildingX>span/2 {right=min(right,buildingX-buildingExtent-4)}
            else {left=max(left,buildingX+buildingExtent+4)}
        }
        return Lane(left:left,right:right)
    }
}
extension Scene {
    func shade(_ x:Double,_ radius:Double,_ opacity:Double=0.16) {
        c.setFillColor(color(0x344966,opacity))
        c.fillEllipse(in:box(x-radius,-1.3,radius*2,3.1))
    }
    func powder(_ x:Double,_ y:Double,_ size:Double,_ age:Double,_ direction:Double=1) {
        guard age>=0 && age<0.85 else{return}
        let k=age/0.85
        for j in 0..<10 {
            let i=Double(j)
            let xx=x+direction*k*size*(sin(i*12.2)*0.64+0.37)
            let yy=y-4*k*(1-k)*size*(0.08+0.42*abs(sin(i*2.1)))
            c.dot(xx,yy,(1-k)*size*(0.03+0.03*abs(cos(i))),0xfffdf6,0.9)
        }
    }
    func envelope(_ x:Double,_ y:Double,_ w:Double,_ angle:Double=0) {
        c.scope {
            c.move(x,y); c.rotate(by:angle)
            let paper=CGPath(roundedRect:box(-w/2,-w*0.33,w,w*0.66),cornerWidth:w*0.08,cornerHeight:w*0.08,transform:nil)
            c.setFillColor(color(0xfff5ce));c.addPath(paper);c.fillPath();c.line(paper,0xaa5d35,0.8)
            let flap=CGMutablePath()
            flap.addLines(between:[point(-w*0.48,-w*0.29),point(0,w*0.06),point(w*0.48,-w*0.29)])
            c.line(flap,0xce7746,w*0.045);c.dot(0,0.02*w,w*0.11,0xc83032)
        }
    }
    func bird(_ x:Double,_ foot:Double,_ size:Double,_ direction:Double,_ flight:Bool,mail:Bool) {
        if flight {
            // The beak, rather than the varying wing span, is the pivot for each pose.
            let i=Int(t*13)%4
            let key:[Sprite]=[.wingUp,.wingOut,.wingDown,.wingOut]
            let h=size*[1.09,0.74,1.0,0.74][i]
            let yy=foot+size*[0.10,0,0.22,0][i]
            let px=x+direction*size*[0,-0.03,-0.08,-0.03][i]
            sprite(key[i],px,yy,h,0,direction)
            if mail {envelope(x+direction*size*0.68,foot-size*0.43,size*0.53,0.2*direction)}
        } else {
            sprite(.perched,x,foot,size,0,direction)
        }
    }
    // Project the cab and the gift wagon separately. The wagon swings behind
    // the engine and the brass boiler comes into view as the train turns.
    func train(_ way:Walk,_ h:Double,tender:Bool=true) {
        let side=1-way.headOn
        let yaw=way.facing*side
        let face=sqrt(max(0,1-side*side))
        c.scope {
            c.move(way.x,1);c.scaleBy(x:h/282,y:h/282)
            let rear = -179*yaw, nose=116.5*yaw
            c.setFillColor(color(0x6b412f));c.fill(box(-94*side,-48,188*side,9))
            func car(_ part:Sprite,_ center:Double,_ bottom:Double,_ scale:Double,_ wheels:[(Double,Double,Double)],projection:Double=1,mask:CGPath?=nil) {
                let img=image(part)
                let r=box(0,0,Double(img.width),Double(img.height))
                c.scope {
                    c.move(center,bottom)
                    c.scaleBy(x:way.facing*scale*projection,y:scale)
                    c.move(-r.midX,-r.height)
                    if let mask {c.addPath(mask);c.clip()}
                    c.paint(img,r)
                    for (cx,cy,radius) in wheels {
                        c.scope {
                            c.addEllipse(in:box(cx-radius,cy-radius,radius*2,radius*2));c.clip()
                            c.pivot(cx,cy,way.distance*282/(h*scale*radius))
                            c.paint(img,r)
                        }
                    }
                }
            }
            let recede=0.67-0.13*face
            if tender {car(.tender,rear,-18*face,recede,[(70,243,35),(193,243,35)],projection:0.65+0.35*side)}
            let lamp=238*yaw
            if lamps && nightSnow && side>0.02 {
                c.scope {
                    c.move(lamp,-132)
                    c.scaleBy(x:way.facing,y:1)
                    let beam=polygon([(0,-9),(282,76),(275,132),(110,132),(0,9)])
                    c.addPath(beam);c.clip()
                    let grad=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),
                                        colors:[color(0xffde8b,0.26*side),color(0xffe7ae,0)] as CFArray,
                                        locations:[0,1])!
                    c.drawLinearGradient(grad,start:.zero,end:point(243,60),options:[])
                }
            }
            let wheels=[(79.0,229.0,45.0),(160,242,26),(217,245,23)]
            if face<0.01 {
                car(.engine,nose,0,1,wheels)
            } else {
                // Opaque, depth-sorted layers avoid a second ghost image of the
                // bear or wheels halfway through the turn.
                if side>0.02 {
                    let body=polygon([(145,68),(192,68),(192,116),(313,116),(313,282),(145,282)])
                    car(.engine,nose,0,1,wheels,projection:side,mask:body)
                }
                let cab=polygon([(0,0),(191,0),(191,54),(155,54),(155,162),(141,196),(141,282),(0,282)])
                car(.engine,(76.5+40*side)*way.facing,0,1,[(79,229,45)],mask:cab)
                let stack=polygon([(192,12),(278,12),(278,115),(192,115)])
                car(.engine,(193*side-76.5)*way.facing,0,1,[],mask:stack)
                if face>0.08 {trainFront(lamp,face)}
            }
            steam(193*yaw,-245,21,6,69*yaw)
            if lamps {
                let y = -132.0
                glow(lamp,y,56,0.76)
                c.dot(lamp,y,10,0xffbc47)
                c.dot(lamp,y,6,0xfffddd)
            }
        }
    }

    private func trainFront(_ center:Double,_ projection:Double) {
        c.scope {
            c.move(center,0)
            c.move(0,-132)
            c.scaleBy(x:projection,y:0.62+0.38*projection)
            c.move(0,132)
            func plate(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ r:Double,_ fill:Int) {
                c.setFillColor(color(fill))
                c.addPath(CGPath(roundedRect:box(x,y,w,h),cornerWidth:r,cornerHeight:r,transform:nil))
                c.fillPath()
            }
            for x in [-79.0,49] {plate(x,-66,30,62,9,0x502616);plate(x+4,-45,22,32,6,0xb47535)}
            for (r,tint) in [(76.0,0x633213),(71,0xe19a3b),(66,0xffdd7a),(62,0x143828),(54,0x365635),
                             (39,0x732016),(34,0xefac4c),(29,0x75381b),(19,lamps ? 0xffce63:0x734219)] {
                c.dot(0,-132,r,tint)
            }
            for i in 0..<10 {
                let angle=Double(i)*tau/10
                c.dot(49*cos(angle),-132+49*sin(angle),3.4,0xffcf7c)
            }
            plate(-88,-65,176,26,9,0x842113)
            plate(-85,-63,170,8,3,0xe3a546)
            for i in -3...3 {
                let x=Double(i)
                let bar=CGMutablePath()
                bar.addLines(between:[point(x*16,-40),point(x*23,-14)])
                c.line(bar,0x872414,12);c.line(bar,0xe04425,6)
            }
            plate(-83,-20,166,11,5,0xb93c19)
        }
    }
    func roll(_ x:Double,_ r:Double,_ distance:Double) {
        guard r>0 else{return}
        c.dot(x,-r,r,0x9fcbe9);c.dot(x-r*0.07,-r*1.08,r*0.92,0xfefeff)
        c.dot(x+r*0.53*cos(distance/r),-r+r*0.53*sin(distance/r),r*0.11,0xc5e2f6)
    }

    func visitor(_ f:Friend,other:Bool,_ s:Story) {
        let way=s.walk(f,other:other), lane=s.lane(other)
        let local=s.terrain == .local
        let h=min(s.visitorSize,lane.width/f.platformWidth)
        let active=s.live
        let time=active ? (s.second == nil && f.canReplay ? s.actionTime:s.journey) : 0
        let x=way.x
        let face = x>s.span/2 ? -1.0:1.0
        if local {
            if s.opts.snow>0 {localSnow(x,h*2,h*1.65,s.opts.snow*6)}
            shelf(x,h*f.platformWidth,h,s.opts.trim)
        }
        if !active && f != .deer && f != .express {
            sprite(f == .santa ? .reading:f.icon,x,1,h,0,face)
            return
        }
        switch f {
        case .deer:
            shade(x,0.36*h)
            c.scope {
                c.move(x,0);c.scaleBy(x:way.facing,y:1)
                if active && way.speed<0.001 && s.petCool==0 && s.pet==0 {
                    sprite(.grazing,0,1,h*0.72)
                } else {walkingDeer(size:h,walk:way,affection:s.petCool)}
            }
        case .express:
            train(way,h)
        case .santa:
            santa(s,lane,h)
        case .kitten:
            let home=lane.fit(x,0.91*h)
            kitten(home,h,time,face)
        case .ginger:
            let path=s.candyRoute(other)
            if s.opts.trim {
                for j in 0...path.steps {
                    c.scope {
                        c.move(path.tile(j),1);c.scaleBy(x:1,y:0.38)
                        sprite(.mint,0,0,h*0.34)
                    }
                }
            }
            cookie(way,h,1-(s.opts.trim ? h*0.10:0))
        case .penguin:
            let dir=Int(time/6)%2==0 ? 1.0 : -1.0
            let k=time.truncatingRemainder(dividingBy:6)
            let p=ease((k-0.68)/3.64)
            let lo=lane.left+h*0.83,hi=lane.right-h*0.83
            let px=lo+(hi-lo)*(dir>0 ? p:1-p)
            if lamps && s.terrain == .ice {
                spill(px,1,h*0.82,4,0x75eeff,0.68)
                spill(px-dir*h*0.4,2,h*0.52,1.25,0xf2ffff,0.76)
            }
            shade(px,h*0.43)
            let sliding=ease((k-1.1)/0.45)*(1-ease((k-3.7)/0.5))
            penguinTravel(px,1,h,dir,(hi-lo)*p,motionWeight(k,0.68,4.32),sliding,k)
        case .robin:
            let k=time.truncatingRemainder(dividingBy:11)
            let left=s.hasScenery && s.buildingX>lane.right
            let p=ease((k-0.8)/3.9)-ease((k-6.3)/4.2)
            let q=left ? p:1-p
            let dir=(k<5.6 ? 1.0:-1.0)*(left ? 1:-1)
            let px=lane.fit(lane.x(q),h*0.82)
            let up=ease((k-0.58)/0.7)-ease((k-4.33)/0.75)+ease((k-6.1)/0.6)-ease((k-10.1)/0.8)
            let y=1-up*h*(0.54+0.25*sin(p*Double.pi)+0.1*sin(k*5))
            bird(px,y,h*0.78,dir,up>0.03,mail:k<4.7)
            if k>=4.7 && k<5.6 {
                let u=(k-4.7)/0.9
                fadeIn(1-ease((u-0.6)/0.4)) {
                    envelope(px+dir*h*(0.45+u*0.28),-h*(0.53+0.21*sin(u*Double.pi)),0.41*h)
                }
            }
        case .rabbit:
            snowBuilder(RabbitRun(lane,h,face,time),h)
        case .squirrel:
            decorator(ForestRun(lane,h,x,time),h)
        }
    }
}
