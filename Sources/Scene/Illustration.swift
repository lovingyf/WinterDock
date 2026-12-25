import AppKit

extension Scene {
    func figure(_ part:Part,_ x:Double,_ y:Double,_ height:Double,_ angle:Double=0) {
        put(part,x,y,height*part.rect.width/part.rect.height,angle)
    }
    func localSnow(_ x:Double,_ width:Double,_ height:Double,_ number:Int){
        for i in 0..<number {
            let seed=Double(i)
            let u=phase(t*(0.24+0.04*sin(seed))+seed*0.732)
            let xx=x+width*(phase(seed*0.3819)-0.5)+5*sin(seed+u*6)
            let yy=height*(u-1)
            c.dot(xx,yy,0.58+0.8*phase(seed*0.72),0xfffcf5,ease(u*5)*ease((1-u)*6)*0.94)
        }
    }
    func shelf(_ x:Double,_ w:Double,_ size:Double,_ ribbon:Bool){
        let h=min(14,0.2*size+3)
        Self.snowbank(c,in:box(x-w/2,-h*0.42,w,h),night:nightSnow)
        if ribbon {
            if lamps {festoon(x-w*0.42,x+w*0.42,y:2,sag:3,count:5,palette:[0xffc063])}
            figure(.bell,x+w*0.35,h+4,h+2,0.11*sin(3*a))
        }
    }
    // One body for the entire walk, including takeoff. Angles and joint coordinates
    // use the fawn's own 236 × 301 drawing space. The ground is at y = 296.
    func walkingDeer(size:Double,walk:Walk,affection:Double,air:Double=0,nod:Double=0,crouch:Double=0) {
        let scale=size/296
        let weight=ease(walk.speed/0.17)
        let distance=walk.distance*850/size
        let bob=(1-air)*weight*3*cos(2*tau*distance/Hoof.stride)+72*crouch
        let gallop=tau*walk.distance/(size*1.65)
        c.scope {
            c.move(0,1);c.scaleBy(x:scale,y:scale);c.move(-118,-296)
            func leg(_ front:Bool,near:Bool,beat:Double) {
                let hoof=Hoof(distance:distance,beat:beat,weight:weight)
                let hip=front ? (near ? 127.0:147.0):(near ? 56.0:78.0)
                let root=(front ? 188.0:185.0)+bob
                let sign=front ? 1.0 : -1.0
                let swing=sin(gallop+(near ? 0:0.84)+(front ? 0:0.38))
                let walkX=hip+(front ? (near ? 2:9):(near ? -28:8))+hoof.x*296/850
                let toe=walkX+(hip+sign*(34+53*swing)-walkX)*air
                let lift=hoof.lift*296/850*(1-air)+air*(50+13*swing)
                let ground=(near ? 296.0:291.0)-lift
                let elbow=hip+(toe-hip)*0.44+sign*(lift*0.48+(front ? 4:11)+21*crouch)
                let knee=root+(ground-root)*0.47
                let spine=CGMutablePath()
                spine.move(to:point(hip,root))
                spine.addQuadCurve(to:point(elbow,knee),control:point((hip+elbow)/2,root+9))
                spine.addQuadCurve(to:point(toe,ground-10),control:point((elbow+toe)/2,ground-19))
                let shape=CGMutablePath()
                shape.move(to:point(hip-16,root))
                shape.addCurve(to:point(elbow-10,knee),control1:point(hip-16,root+18),control2:point(elbow-10,knee-11))
                shape.addCurve(to:point(toe-10,ground-9),control1:point(elbow-10,knee+10),control2:point(toe-10,ground-22))
                shape.addLine(to:point(toe+10,ground-9))
                shape.addCurve(to:point(elbow+10,knee),control1:point(toe+8,ground-22),control2:point(elbow+12,knee+10))
                shape.addCurve(to:point(hip+16,root),control1:point(elbow+12,knee-11),control2:point(hip+16,root+18))
                shape.closeSubpath()
                c.scope {
                    // Rounded bone strokes keep the leg full at a horizontal gallop.
                    if air>0 {
                        let outline=spine.copy(strokingWithWidth:19,lineCap:.round,lineJoin:.round,miterLimit:1)
                        c.addPath(outline)
                    } else { c.addPath(shape) }
                    c.clip()
                    let tones = near ? [color(0xb9662c),color(0xd59a61),color(0xffdfaf)] :
                                       [color(0x744321),color(0xa56737),color(0xc79560)]
                    let fur=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:tones as CFArray,locations:[0,0.54,1])!
                    c.drawLinearGradient(fur,start:point(hip,root),end:point(toe,ground-14),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
                }
                c.scope {
                    c.move(toe,ground-6)
                    c.rotate(by:-lift*0.009*sign)
                    c.scaleBy(x:0.84,y:0.84)
                    c.move(-131,-291)
                    let foot=polygon([(117,278),(134,275),(148,298),(120,302)])
                    c.addPath(foot);c.clip()
                    c.paint(image(.fawn),box(0,0,236,301))
                }
            }
            leg(false,near:false,beat:0.5);leg(true,near:false,beat:0.75)
            leg(false,near:true,beat:0);leg(true,near:true,beat:0.25)
            c.scope {
                c.move(0,bob)
                let body=CGMutablePath()
                body.move(to:point(0,0));body.addLine(to:point(236,0))
                body.addLine(to:point(236,192));body.addLine(to:point(182,192))
                body.addQuadCurve(to:point(118,207),control:point(151,223))
                body.addQuadCurve(to:point(90,201),control:point(96,199))
                body.addQuadCurve(to:point(41,215),control:point(63,225))
                body.addLine(to:point(0,185));body.closeSubpath()
                c.addPath(body);c.clip()
                let head=polygon([(55,0),(55,116),(124,118),(161,139),(236,136),(236,0)])
                let whole=box(0,0,236,301)
                if nod>0 {
                    c.scope {
                        c.addRect(whole);c.addPath(head);c.clip(using:.evenOdd)
                        c.paint(image(.fawn),whole)
                    }
                    c.setFillColor(color(0xbe7c4c));c.fillEllipse(in:box(140,114,35,24))
                    c.pivot(156,129,nod*0.36)
                    c.addPath(head);c.clip()
                }
                c.paint(image(.fawn),whole)
                if affection>0 {
                    c.dot(186,81,13,0xf0b979)
                    let eye=CGMutablePath()
                    eye.move(to:point(178,83));eye.addQuadCurve(to:point(195,82),control:point(186,71))
                    c.line(eye,0x643418,4)
                }
            }
        }
        if affection>0 {
            let age=2.4-affection
            for i in 0..<3 {
                let u=(age-Double(i)*0.3)/1.8
                guard u>0 && u<1 else {continue}
                let x=size*(0.3+0.26*sin(Double(i)*4+u*2))
                figure(.heart,x,-size*(0.9+u*0.74),sin(u*3.14159)*size*0.29,0.2*sin(u*6))
            }
        }
    }
    func caption(_ text:String,_ x:Double,_ y:Double,_ emphasis:Bool=false){
        let style:[NSAttributedString.Key:Any] = [.font:NSFont.systemFont(ofSize:emphasis ? 14:12,weight:.semibold),.foregroundColor:NSColor.white]
        let line=CTLineCreateWithAttributedString(NSAttributedString(string:text,attributes:style))
        let w=ceil(CTLineGetTypographicBounds(line,nil,nil,nil))
        let rect=box(x-w/2-13,y-14,w+26,28)
        c.scope {
            c.setShadow(offset:CGSize(width:0,height:-2),blur:5,color:color(0x162035,0.2))
            c.addPath(CGPath(roundedRect:rect,cornerWidth:14,cornerHeight:14,transform:nil))
            c.setFillColor(color(emphasis ? 0x9f333b:0x173e3b,0.96)); c.fillPath()
        }
        c.scope {
            c.move(x-w/2,y+4.5);c.scaleBy(x:1,y:-1)
            c.textMatrix = .identity;c.textPosition = .zero
            CTLineDraw(line,c)
        }
    }
    func burst(_ x:Double,_ y:Double,_ age:Double,_ success:Bool) {
        guard age>=0 && age<1.2 else {return}
        let amount=success ? 19:26
        for i in 0..<amount {
            let u=Double(i)*2.4
            let velocity=42+abs(sin(u*3))*64
            let xx=x+cos(u)*velocity*age
            let yy=y-abs(sin(u))*velocity*age+62*age*age
            if yy>3 {continue}
            if success {glint(xx,yy,(1-age/1.2)*7,u)}
            else {c.dot(xx,yy,3.5*(1-age/1.2),0xfffaf3,1-age/1.2)}
        }
    }
    // Coordinates are in logical points, with the Dock edge at y = 0.
    func stage(_ ctx:CGContext,_ s:Story,_ top:Double, preview:Bool=false) {
        if !preview, let intro=s.opening {
            drawOpening(ctx,s,intro,top)
            guard intro.homeMix>0 else {return}
            ctx.scope {
                ctx.setAlpha(intro.homeMix)
                ctx.beginTransparencyLayer(auxiliaryInfo:nil)
                drawTown(ctx,s,top,preview:false,demo:false)
                ctx.endTransparencyLayer()
            }
            return
        }
        drawTown(ctx,s,top,preview:preview,demo:false)
        if !preview && s.openingHint>0 {
            c=ctx
            fadeIn(ease((3-s.openingHint)/0.26)*ease(s.openingHint/0.45)) {
                openingCaption("点击菜单栏 ❄，探索更多玩法", s.span/2, -min(top-18,max(85,s.opts.size*1.8)), 3-s.openingHint)
            }
            c=nil
        }
    }
    func drawTown(_ ctx:CGContext,_ s:Story,_ top:Double,preview:Bool,demo:Bool) {
        if let game=s.round {
            c=ctx;t=game.time;a=t*tau/12
            depth=s.opts.trim ? 1:0;flakes=s.opts.snow>0;lamps=s.lit;nightSnow=s.night
            ctx.scope {
                ctx.interpolationQuality = .medium
                if let result=game.result {
                    celebration(result,game.celebration,s.span,s.reduceMotion)
                } else {play(s,game,top,demo:demo)}
            }
            c=nil
            return
        }
        if s.show.special {
            let mix=ease(s.age/0.58)*ease((s.duration-s.age)/0.88)
            if mix<1,let town=s.previousTown {
                town.span=s.span
                town.clock=s.clock
                ctx.scope {
                    ctx.setAlpha(1-mix)
                    ctx.beginTransparencyLayer(auxiliaryInfo:nil)
                    stage(ctx,town,top,preview:preview)
                    ctx.endTransparencyLayer()
                }
            }
            c=ctx;t=s.age;a=t*tau/12
            lamps=s.lit;nightSnow=s.night;flakes=s.opts.snow>0;depth=s.opts.trim ? 1:0
            ctx.scope {
                ctx.interpolationQuality = .medium
                fadeIn(mix) {
                    if s.show == .landing {airdrop(s,top)}
                    else {lastTrain(s)}
                }
            }
            c=nil
            return
        }
        let mode=s.onStage
        let groupTime = s.residence == nil ? s.age : (s.opts.scenery.roaming ? s.residentTime : mode.length + 1)
        c=ctx; t=mode == .home ? s.clock:groupTime; a=t*tau/12
        let opts=s.opts, mid=s.span/2
        depth=opts.trim ? 1:0; flakes=opts.snow>0
        lamps=s.lit
        nightSnow=s.night
        ctx.scope {
            ctx.interpolationQuality = .medium
            if s.terrain != .local && mode != .reunion {
                let old=t
                t=s.clock; a=t*tau/12
                trail(s,preview:preview)
                t=old; a=t*tau/12
            }
            let alpha: Double
            if let scene = s.residence {
                // Preserve the ground while the company settles or enters again.
                alpha = min(ease(groupTime/0.35),ease((scene.cycle-groupTime)/0.45))
            } else {
                alpha = s.show == .home ? s.fade : min(ease(s.age/0.25),ease((s.show.length-s.age)/0.56))
            }
            let fade=alpha < 0.999
            if fade {ctx.setAlpha(alpha);ctx.beginTransparencyLayer(auxiliaryInfo:nil)}
            switch mode {
            case .home:
                let episode=preview ? nil:s.activities.episode
                let meal=episode?.feeding
                fadeIn(meal == nil ? 1-(episode?.mix ?? 0):1) {
                    if !preview && s.activities.optionActive && s.townFree,
                       let target=s.habitatTarget(at:s.activities.cursor),target.object == .actor {
                        let q=s.habitatFrame(target.friend,other:s.second==target.friend)
                        glow(q.x,-q.h*0.52-(q.life?.y ?? 0),q.h*0.95,0.65)
                    }
                    func visitor(_ f:Friend,_ other:Bool=false) {
                        let bodyAlpha=meal==f ? 1-(episode?.mix ?? 0):1
                        if s.finaleLook>0 {
                            let q=s.habitatFrame(f,other:other)
                            ctx.scope {
                                ctx.pivot(q.x,0,(q.x<mid ? -1:1)*0.17*s.finaleLook)
                                dailyVisitor(f,s,other:other,bodyAlpha:bodyAlpha)
                            }
                        } else {dailyVisitor(f,s,other:other,bodyAlpha:bodyAlpha)}
                    }
                    if s.duet == .sleigh {visitor(.santa)}
                    else {
                        visitor(s.hero)
                        if let other=s.second {visitor(other,true)}
                    }
                    if meal==nil {habitatFeedback(s)}
                    if !preview {feedbackArt(s)}
                    if !preview && s.opts.trim {prize(s)}
                    if s.invitation != nil && !preview {figure(.parcel,s.homeX+s.visitorSize*0.98,-3,16+3*abs(sin(t*2.5)))}
                }
                if let episode {fadeIn(episode.mix) {drawEpisode(s,episode)}}
                else if !preview {dockGuide(s,top)}
            case .parade:
                let rest = s.residence == nil ? 0 : ease((groupTime-mode.length+0.6)/0.9)
                fadeIn(1-rest) { parade(s,time:groupTime) }
                fadeIn(rest) { paradeRest(s,max(0,groupTime-mode.length)) }
            case .reunion:
                // The original tableau already includes snow, reflections and
                // a garland. Render it once in its native aspect ratio.
                let scale = min(s.span/1824,(top-3)/365)
                ctx.move(mid,0);ctx.scaleBy(x:scale,y:scale);ctx.move(-971,-590)
                render(ctx,time:groupTime,resident:s.residence != nil)
                c=ctx
            default:break // Games and special cutaways are composited above.
            }
            if fade {ctx.endTransparencyLayer()}
        }
        c=nil
    }
}
