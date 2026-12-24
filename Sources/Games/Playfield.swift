import AppKit

private extension ParcelFall {
    // Use the same trajectory and size for drawing and for fading the text.
    func projection(_ time:Double,_ width:Double,_ top:Double) -> (progress:Double,frame:CGRect) {
        let u=limit(1+(time-end)/flight)
        let curve=kind == .umbrella ? u:0.53*u+0.47*u*u
        let h=kind == .umbrella ? 78.0:kind == .little ? 28.0:29.0
        let w=kind == .little ? h:h*kind.rect.width/kind.rect.height
        return (u,box(width*pos(time)-w/2,-top+(top-22)*curve-h,w,h))
    }
}

extension Rescue {
    func hudOpacity(_ bounds:CGRect,at time:Double,width:Double,top:Double) -> Double {
        var opacity=1.0
        for drop in drops where time>drop.end-drop.flight && time<drop.end+0.14 {
            let frame=drop.projection(time,width,top).frame
            let dx=abs(frame.midX-bounds.midX)-(frame.width+bounds.width)/2
            let dy=abs(frame.midY-bounds.midY)-(frame.height+bounds.height)/2
            let fadeDistance=max(26,min(120,0.095*(top-22)/drop.flight))
            // Let the label recover smoothly even if an overlapping drop has just landed.
            let clear=max(ease((dx-5)/28),ease((dy-4)/fadeDistance),ease((time-drop.end)/0.14))
            opacity=min(opacity,clear)
        }
        return opacity
    }
}

extension Scene {
    func play(_ s:Story,_ g:GameRound,_ top:Double, demo:Bool=false) {
        let w=s.span,keys=g.keyboard
        trail(s,preview:false)
        if demo {
            if g.mode == .rescue {sky(s,g,122)}
            if g.mode == .buildSnow {snowShop(s,g)}
            return
        }
        var y = -103.0,line="",count=""
        switch g.mode {
        case .rescue:
            let r=g.rescue
            sky(s,g,top)
            count=g.endless ? "第 \(g.stage) 波":"\(g.stage)/3 波"
            if t<3 {line=keys ? "← → 移动，躲雪球":"左右接礼物，躲雪球"}
            else if g.local>8.4 && r.drops.last?.caught==nil {line="接住圣诞老人！"}
            else if g.endless && r.missed>0 {line="漏接 \(r.missed)/5"}
        case .hideCat:
            let b=g.shuffle
            gifts(s,g);y = -136
            count=g.endless ? "第 \(g.stage) 关":"\(g.stage)/5 关"
            if g.local<b.watch {line="记住 \(b.cats.count) 只猫"}
            else if g.local<b.chooseAt {line="跟紧礼盒"}
            else {
                line=keys ? "数字选盒 · ← → + 空格":"点击藏猫的礼盒"
                if b.cats.count>1 {line=keys ? "数字选盒":"点选礼盒";line+=" \(b.marked.count)/\(b.cats.count)"}
            }
        case .buildSnow:
            snowShop(s,g);y = -144
            let h=g.snow
            count=g.endless ? "完成 \(h.built) 个":"堆雪人"
            if h.formed<h.look.layers {
                line=(keys ? "对齐按空格":"对齐后点击")+" \(h.formed+1)/\(h.look.layers)"
            } else if h.dress<3 {
                line=["围巾","帽子","鼻子"][h.dress]+(keys ? " · ← → 选，空格落下":" · 两侧换款，中间落下")
            }
        case .runner:
            chase(s,g);y = -145
            count=["糖果街","积雪森林","圣诞工坊"][(g.stage-1)%3]
            if g.time<3.2 {line=keys ? "空格跳跃，长按高跳":"点跑道跳，按住高跳"}
            else if g.run.wings>0 {line="二段跳 × \(g.run.wings)"}
            else {line=g.endless ? "第 \(g.stage) 段":"\(g.stage)/3 段"}
        case .curling:
            curling(s,g);y = -106
            let f=g.ice
            count=g.endless ? "第 \(g.stage) 投":"\(g.stage)/5 投"
            if f.aiming {line="松开滑出"}
            else if f.launched==nil && g.stage<=2 {line=keys ? "按住空格蓄力，松手":"向左拖企鹅，松手"}
        default:return
        }
        if t-g.flash<1.04 || g.finishAt != nil {line=g.notice}
        if s.paused {
            line=g.lostFocus ? "点雪花菜单继续":keys ? "Esc 继续":"已暂停"
            count="暂停"
        }
        let hearts=g.endless || g.mode == .runner
        let compact=g.mode == .rescue && w<485 && !line.isEmpty && !s.paused
        let label=compact ? count:count+"  ·  "+(line.isEmpty ? "\(g.points) 分":line)
        let offset=hearts ? (g.mode == .rescue ? 25.0:22.0):0
        let width=hearts || g.mode == .rescue ? (label as NSString).size(withAttributes:[.font:NSFont.systemFont(ofSize:12.5,weight:.semibold)]).width:0
        func drawStatus() {
            c.move(w/2+offset,y)
            ink(label,0,12.5,g.flash>t-1.05 && g.good ? 0xffdd78:0xffffff)
            if hearts {
                for i in 0..<3 {
                    let x = -width/2-44+Double(i)*14
                    c.dot(x,0,6.6,0x462533,0.52)
                    fadeIn(i<g.lives ? 1:0.15) {
                        figure(.heart,x,5.6,12.7);c.dot(x-2,-3,1.1,0xffffe9,0.84)
                    }
                }
            }
            if !line.isEmpty && !s.paused && (g.mode != .hideCat || g.local>=g.shuffle.chooseAt) {
                if g.mode == .rescue {c.move(-offset,0)}
                if compact {ink(line,16,11.5,0xfffafa)}
                ink("\(g.points) 分",compact ? 31:17,11.5,0xffe6aa)
            }
        }
        c.scope {
            guard g.mode == .rescue,!s.paused,g.finishAt==nil else {drawStatus();return}
            let hintWidth=compact ? (line as NSString).size(withAttributes:[.font:NSFont.systemFont(ofSize:11.5,weight:.semibold)]).width:0
            let span=max(width+2*offset,hintWidth)
            let bounds=box((w-span)/2,y-9,span,18+(compact ? 31:line.isEmpty ? 0:17))
            let opacity=g.rescue.hudOpacity(bounds,at:g.local,width:w,top:top)
            // Fade the outline, shadow and hearts together in a small transparency layer.
            if opacity<1 {c.clip(to:bounds.insetBy(dx:-16,dy:-16))}
            fadeIn(opacity,drawStatus)
        }
        let age=t-g.gainAt
        if g.gain>0 && age<0.68 && !s.reduceMotion {
            let pos:Double
            switch g.mode {
            case .rescue:pos=g.rescue.sled*w+(g.rescue.sled>0.5 ? -48:48)
            case .runner:pos=g.run.origin(w)+33
            case .curling:pos=g.ice.start(w)+g.ice.span(w)*g.ice.stopTarget
            case .buildSnow:pos=w/2+65
            default:pos=g.shuffle.x(Double(g.shuffle.answer.min() ?? 0),w)
            }
            fadeIn(ease(age/0.08)*ease((0.68-age)/0.24)){
                c.scope {
                    c.move(min(w-29,max(29,pos)),-53-23*ease(age/0.7))
                    ink("+\(g.gain)",0,12,0xffdf78,true)
                }
            }
        }
    }
    private func ring(_ center:CGPoint,_ r:Double,_ amount:Double,_ thickness:Double=3) {
        let base=CGPath(ellipseIn:box(center.x-r,center.y-r,2*r,2*r),transform:nil)
        c.line(base,0x143339,thickness+2,0.55)
        c.line(base,0xffffff,thickness,0.67)
        if amount>0 {
            let arc=CGMutablePath()
            arc.addArc(center:center,radius:r,startAngle:-tau/4,endAngle:tau*(amount-0.25),clockwise:false)
            c.line(arc,0xffad2e,thickness+0.6)
        }
    }
    private func sky(_ s:Story,_ g:GameRound,_ top:Double) {
        let r=g.rescue,w=s.span,x=r.sled*w
        if w>390 {
            landmark(.workshop,at:29,size:43,state:s)
            sprite(.evergreen,w-21,1,41)
        }
        shade(x,39)
        if t-r.braked<0.36 {powder(x,0,27,t-r.braked,r.velocity<0 ? 1:-1)}
        c.scope {
            c.move(x,0)
            if r.slideUntil>t {c.rotate(by:0.12*sin(t*25))}
            for i in 0..<min(5,r.drops.filter{$0.caught==true && $0.value>0}.count) {
                figure(.parcel,Double(i%3-1)*14,-13-Double(i/3)*12,17,0.15*sin(Double(i)*4))
            }
            if let end=r.drops.last,end.caught==true {
                let dt=g.local-end.end,leaving=ease((dt-0.93)/0.51)
                fadeIn(1-leaving){
                    figure(.wave,0,-7-6*sin(.pi*limit(dt/0.48))-leaving*11,57,0.09*sin(t*9))
                }
            }
            figure(.empty,0,0,41)
        }
        for d in r.drops {
            let age=g.local-d.end
            if age>=0 {
                if d.caught==true {burst(d.x*w,-25,age,d.kind != .little)}
                else if d.kind == .umbrella {
                    figure(.boots,d.x*w,1,33,0.16*exp(-4*age)*sin(17*age))
                    burst(d.x*w,-9,age,false)
                }
                continue
            }
            let (u,frame)=d.projection(g.local,w,top)
            if u<=0 {continue}
            let xx=frame.midX,yy=frame.maxY,h=frame.height
            if d.kind == .little {
                c.scope {c.move(xx,yy);roll(0,h/2,100*t)}
            } else {
                if d.kind == .heart {
                    glow(xx,yy-h/2,31,0.94);glint(xx+11,yy-22,6,0)
                    for side in [-1.0,1.0] {
                        for j in 0...2 {
                            let dy=Double(j)*3
                            let tip=xx+side*(23-dy)
                            thread(xx+9*side,yy-15+dy,tip,yy-17+dy+4*sin(13*t),0xfff8d9,3.2)
                        }
                    }
                }
                if d.kind == .star {glow(xx,yy-h/2,26,0.55)}
                figure(d.kind,xx,yy,h,sin(9*u)*0.16)
                if depth>0 {glint(xx-5,yy-h-5,4,u*7)}
            }
        }
    }
    private func coat(_ index:Int)->CGImage {
        if index==0 {return image(.sit)}
        if let existing=kittenCoats[index] {return existing}
        // Reuse the painted fur and whiskers. Keep eyes, nose and cream markings.
        let original=image(.sit),w=original.width,h=original.height
        guard let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,
              space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else {return original}
        ctx.draw(original,in:box(0,0,Double(w),Double(h)))
        let pixels=ctx.data!.assumingMemoryBound(to:UInt8.self)
        for i in stride(from:0,to:w*h*4,by:4) {
            let r=Double(pixels[i]),g=Double(pixels[i+1]),b=Double(pixels[i+2])
            if r<g+4 || g<b+3 {continue}
            let mix=limit((r-b)/65)*limit((g-b)/21)
            let lum=(r*0.41+g*0.53+b*0.06)/255
            let tone=index==1 ? 255*pow(lum,3.1):252*pow(lum,0.39)
            for channel in 0...2 {
                let sample=Double(pixels[i+channel])
                pixels[i+channel]=UInt8(max(0,min(255,sample+(tone+Double(channel-1)*6-sample)*mix)))
            }
        }
        let fur=ctx.makeImage() ?? original
        kittenCoats[index]=fur
        return fur
    }
    func kittenHead(_ index:Int,_ x:Double,_ y:Double,_ scale:Double,_ tilt:Double) {
        c.scope {
            c.move(x,y);c.rotate(by:tilt);c.scaleBy(x:scale,y:scale)
            c.move(-154,-98)
            let outline=polygon([(79,133),(90,113),(84,90),(88,65),(96,63),(123,72),(143,62),
                                 (164,57),(185,34),(198,27),(204,31),(207,66),(219,87),(221,102),
                                 (227,113),(222,132),(205,147),(176,157),(153,158),(118,146),(90,143)])
            c.addPath(outline);c.clip()
            c.paint(coat(index),box(0,0,260,300))
        }
    }
    private func openGift(_ h:Double,_ peek:Double,_ index:Int) {
        let unit=h*0.80/157
        c.scope {
            c.move(0,1);c.scaleBy(x:unit,y:unit)
            func parcel(_ top:Double,_ bottom:Double) {
                c.scope {
                    c.clip(to:box(-84,top-157,168,bottom-top))
                    c.paint(parts[.parcel]!,box(-83.5,-157,167,157))
                }
            }
            if peek>0 {
                c.setFillColor(color(0x712918));c.fillEllipse(in:box(-63,-99,126,26))
            }
            c.scope {
                c.move(-27*peek,-86-58*peek)
                c.rotate(by:-0.49*peek);c.move(0,86)
                parcel(0,73)
            }
            if peek>0.001 {
                c.scope {
                    c.clip(to:box(-80,-192,160,114))
                    c.scaleBy(x:index==1 ? -1:1,y:1)
                    kittenHead(index,5,-50-72*peek,0.73,0.065*sin(t*5))
                }
            }
            parcel(71,157)
            if peek>0.45 {
                for dx in [-26.0,29.0] {
                    c.dot(dx,-84,11*peek,0xe2ad78)
                    c.dot(dx,-86,10*peek,0xffebc9)
                }
            }
        }
    }
    private func gifts(_ s:Story,_ g:GameRound) {
        let w=s.span,b=g.shuffle,h=b.height(w)
        if b.x(0,w)>100 {
            landmark(.fire,at:43,size:54,state:s)
            sprite(.sack,w-35,1,35)
        }
        let isOpen=b.opened != nil,ready=g.local>=b.chooseAt
        let reveal=isOpen ? ease((t-g.flash)/0.21):1-ease((g.local-b.watch+0.37)/0.31)
        for id in 0..<b.count {
            let pose=b.pose(id,g.local)
            let x=b.x(pose.slot,w),slot=Int(pose.slot.rounded())
            let cat=b.cats.firstIndex(of:id)
            let peek=cat==nil ? 0:reveal
            let selected=ready && b.marked.contains(slot)
            let hover=ready && !isOpen && (g.keyboard ? g.selection==slot:abs(g.pointer.x-x)<h/2 && g.pointer.y > -h && g.pointer.y<0)
            let wrong=isOpen && selected && cat==nil
            shade(x,h*0.38,0.19*(1-max(0,pose.arc)))
            c.scope {
                c.move(x,-max(0,pose.arc)*h*0.90-(hover ? 2:0))
                c.rotate(by:0.06*pose.arc)
                if hover || selected {glow(0,-h*0.38,h*0.84,0.76)}
                openGift(h,peek,cat ?? 0)
                if ready && !isOpen && g.keyboard {
                    c.scope {
                        c.move(0,-h-7);c.dot(0,0,9,hover ? 0xac2734:0x184337,0.96)
                        ink(String(slot+1),0,11,0xfff2c9,true)
                    }
                }
                if wrong {sprite(.fish,0,-h*0.63,h*0.39*reveal)}
                if selected {
                    let xx=h*0.29,yy = -h*0.76
                    c.dot(xx,yy,8.6,0xffffff);c.dot(xx,yy,7.3,wrong ? 0xc33120:0x01745d)
                    if wrong {
                        thread(xx-3,yy-3,xx+3,yy+3,0xffffff,1.6);thread(xx+3,yy-3,xx-3,yy+3,0xffffff,1.6)
                    } else {
                        thread(xx-4,yy,xx-1,yy+3,0xffffff,1.8);thread(xx-1,yy+3,xx+4,yy-3,0xffffff,1.8)
                    }
                }
            }
            if isOpen && cat != nil {burst(x,-h,t-g.flash,g.good)}
        }
    }

    func snowPerson(_ look:SnowLook,_ count:Int,_ dress:Int,_ x:Double,_ h:Double) {
        c.scope {
            let zoom=h/80*look.fit
            c.move(x,0);c.scaleBy(x:zoom,y:zoom)
            if count>0 {shade(look.shift(0),23)}
            for i in 0..<min(count,look.layers) {
                let r=look.radius(i)
                c.scope {
                    c.move(look.shift(i),look.base(i))
                    roll(0,r,2+Double(i)*7)
                    if i>0 && i<look.layers-1 {
                        c.dot(0,-r,2.1,0x43312b)
                        c.dot(-0.55,-r-0.6,0.65,0xeee2c7)
                    }
                }
            }
            if count<look.layers {return}
            let last=look.layers-1
            let head=look.base(last)-14,neck=head+12
            c.move(look.shift(last),0)
            for d in [-1.0,1.0] {
                let body=look.shift(last-1)-look.shift(last)
                thread(body+d*9,neck+13,body+d*27,neck+1,0x82472b,2.8)
                thread(body+d*22,neck+4,body+d*23,neck-3,0x82472b,2)
            }
            for dx in [-5.0,5.0] {c.dot(dx,head-2,1.8,0x172736);c.dot(dx+0.5,head-2.6,0.58,0xffffff)}
            for i in -2...2 {c.dot(Double(i)*2.1,head+7-0.45*Double(i*i),0.8,0x542e26)}

            for i in 0..<min(dress,3) {
                c.scope {c.move(0,look.anchor(i));snowAccessory(look,i,look.tilt(i))}
            }
        }
    }
    // Same local coordinates for the moving piece, contact, and saved prize.
    private func snowAccessory(_ look:SnowLook,_ index:Int,_ tilt:Double) {
        c.scope {
            c.move(tilt*[4.5,6.0,8.0][index],index==2 ? 1.7*abs(tilt):1.0*abs(tilt))
            c.rotate(by:tilt*[0.26,0.42,0.68][index])
            switch index {
            case 0:
                let wool=look.green ? 0x13785a:0xb91f38
                let shine=look.green ? 0x40af80:0xf1584b
                c.scope {
                    c.move(7,-1);c.rotate(by:-0.22-tilt*0.25)
                    enamel(box(-3.5,0,7,16),2,wool)
                    thread(-3,12,3,12,0xffdc7c,1.9)
                    for dx in [-2.0,0,2] {thread(dx,15,dx,17,wool,1)}
                }
                enamel(box(-14.5,-3,29,6.6),3,wool)
                thread(-11,-1.3,11,-1.3,shine,1.9)
                for dx in [-8.0,4] {thread(dx,-2,dx,2,0xffdb90,1.5)}
            case 1:
                if look.topHat {
                    enamel(box(-10,-13,20,14),2,0x193541)
                    enamel(box(-10,-5,20,4),1,0xc23532)
                    enamel(box(-15,-1,30,4),2,0x18313a)
                    c.dot(6,-3,1.7,0xffcf65)
                } else {figure(.hat,0,4,21,-0.1)}
            default:
                if look.redNose {c.dot(0,0,4.1,0xcf3736);c.dot(-1,-1,1.4,0xffae94)}
                else {
                    c.addPath(polygon([(-2,-3),(12,1),(-2,3)]));c.setFillColor(color(0xf47b19));c.fillPath()
                    c.dot(-1,0,3,0xf9882a);thread(-2,-1,3,-0.7,0xffc464,0.9)
                }
            }
        }
    }
    private func dressDrop(_ g:GameRound,_ w:Double) {
        let h=g.snow,index=h.dress,x=w/2
        let age=h.dropAt.map{max(0,t-$0)} ?? 0
        let u=limit(age/h.fall),v=limit((age-h.fall)/(h.duration-h.fall))
        let aimed=h.dropAt==nil ? h.dx(t,w):h.offset
        var look=h.look
        look.choose(index,g.selection)
        let scale=h.scale,finish=h.bottom
        let from = -99.0
        let waiting=h.dropAt==nil
        let diff=aimed-h.target
        let aligned=abs(diff)<=h.allowance
        let accept=aligned ? 0x159f79:0xda742f
        if waiting {
            c.scope {
                c.setLineDash(phase:t*11,lengths:[2,4])
                thread(x+h.target,-90,x+h.target,min(finish,h.look.anchor(1)*scale-12),0x2d6378,1.2)
            }
            for side in [-1.0,1.0] {
                let near=x+h.target+side*h.allowance,far=near+side*6
                thread(near,finish,far,finish,0xfff8de,3.5)
                thread(near,finish,far,finish,accept,2)
            }
            let hook=x+aimed
            thread(hook,-117,hook,from-3,0xc83431,2.5)
            c.scope {
                c.setLineDash(phase:0,lengths:[2,3])
                thread(hook,-117,hook,from-3,0xfffcf2,1.7)
            }
            if aligned {glow(hook,from,19,0.58)}
        }
        for id in 0...1 {
            let p=h.choice(id,w),selected=g.selection==id
            var sample=look;sample.choose(index,id)
            let hover = !g.keyboard && hypot(g.pointer.x-p.x,g.pointer.y-p.y)<22
            fadeIn(waiting ? 1:0.65) {
                c.dot(p.x,p.y,20,selected ? 0x174a45:0x203146,0.9)
                ring(p,20,selected ? 1:0,hover ? 3:2)
                c.scope {
                    c.move(p.x,p.y+[ -5.0,4,0][index])
                    let z=index==2 ? 1.45:1.0
                    c.scaleBy(x:z,y:z);snowAccessory(sample,index,0)
                }
            }
        }
        let side=diff<0 ? -1.0:1.0
        let wobble=0.09*sin((t-h.started)*4.2)*(1-u)
        var px=x+aimed,py=from+(finish-from)*u*u
        var angle=wobble,alpha=1.0,tilt=0.0
        if aligned {
            let slide=ease(v)
            px-=diff*slide;py-=4*sin(.pi*v)
            angle+=side*0.09*sin(tau*v)*(1-v)
            tilt=h.fitError*slide
        } else {
            let glances=abs(diff)<h.allowance+10
            px+=side*(glances ? 24:9)*v
            py+=(28-finish)*(glances ? v*v:v)-((glances ? 13:0)*sin(.pi*v))
            angle+=side*v*(glances ? 2.7:1.3);alpha=1-ease((v-0.56)/0.44)
        }
        fadeIn(alpha*ease((t-h.started+0.12)/0.23)) {
            c.scope {
                c.move(px,py);c.rotate(by:angle)
                let z=scale+(1-scale)*(1-u)
                c.scaleBy(x:z,y:z);snowAccessory(look,index,tilt)
            }
        }
        if age>h.fall && aligned {powder(px,finish,11,age-h.fall,side)}
    }
    private func snowShop(_ s:Story,_ g:GameRound) {
        let w=s.span,h=g.snow,x=w/2
        if w>500 {landmark(.hut,at:w-45,size:54,state:s)}
        for (i,look) in h.gallery.reversed().enumerated() {
            let shift=h.dressedAt.map{1-ease((t-$0-0.76)/0.7)} ?? 0
            let dx=x+131+(Double(i)-shift)*37
            if dx>w-90 || (h.dressedAt != nil && i==0) {continue}
            snowPerson(look,look.layers,3,dx,42)
        }
        let left=max(18,x-h.sweep(w)-70)
        let retry=t-g.flash
        if w>=352 {
            if !g.good && retry<1.55 {
                let back=retry>=0.775,hop=Hop(1,(retry-(back ? 0.775:0))/0.775)
                let x=left+(back ? 1-hop.progress:hop.progress)*(h.dressing ? 10:34)
                boundAcross(hop,x,-8*hop.arc,38,back ? -1:1,true)
            } else {quietRabbit(left,48,1,t)}
        }
        let settle=h.dressedAt.map{ease((t-$0-0.76)/0.7)} ?? 0
        let walk=g.endless && x+131<=w-90 ? settle:0
        let actor=x+131*walk
        let shake=0.06*sin(retry*24)*exp(-5*retry)
        c.scope {
            c.pivot(actor,0,g.good ? shake:0)
            snowPerson(h.look,h.formed,h.dress,actor,80*h.size+(42-80*h.size)*walk)
        }
        if h.formed<h.look.layers {
            let r=h.radius,base=h.bottom
            let drop=h.dropAt.map{max(0,t-$0)} ?? 0
            let fall=limit(drop/h.fall)
            let error=h.error,miss=abs(error)>h.allowance
            let after=ease((drop-h.fall)/(h.duration-h.fall))
            var dx=h.dropAt==nil ? h.dx(max(t,h.started),w):h.offset
            var y = -78+(78+base)*fall*fall
            if miss {
                dx+=after*(error>0 ? 1:-1)*27
                y+=after*(-base)-10*sin(.pi*after)
            } else {
                dx+=(h.resting-h.offset)*after-0.19*error*sin(.pi*after)
                y-=4*sin(.pi*after)
            }
            let center=x+h.target
            if h.dropAt==nil {
                let aligned=abs(dx-h.target)<=h.allowance
                let tint=aligned ? 0x21c597:0xffc365
                c.scope {
                    c.setLineDash(phase:t*12,lengths:[2,4])
                    thread(center,-83,center,base,0x24616a,1.4)
                }
                enamel(box(center-h.allowance,base-3,h.allowance*2,3.5),2,tint,0xffffff,0.75)
                if aligned {glow(center,base-10,21,0.49)}
                let hook=x+dx,cap=y-2*r+3
                thread(hook,-116,hook,cap,0xa42c34,2.45)
                c.scope {
                    c.setLineDash(phase:0,lengths:[2,3])
                    thread(hook,-116,hook,cap,0xffebcb,1.75)
                }
                figure(.bow,hook,cap+3,9)
            }
            if drop>0.38 {powder(x+dx,base,17,drop-0.38,error>0 ? 1:-1)}
            fadeIn(ease((t-h.started+0.12)/0.22)*(miss ? 1-ease((after-0.62)/0.38):1)) {
                c.scope {
                    c.move(x+dx,y)
                    c.setShadow(offset:CGSize(width:0,height:-1),blur:3,color:color(0x0a3e6b,0.35))
                    roll(0,r,dx*0.53)
                }
            }
        } else if h.dress<3 {
            dressDrop(g,w)
        } else {burst(x,-55,t-g.flash,true)}
    }

    private func curling(_ s:Story,_ g:GameRound) {
        let w=s.span,f=g.ice,x=f.start(w),r=f.radius(w)
        let target=x+f.span(w)*(f.stopped==nil ? f.target(t):f.stopTarget)
        let stopped=f.stopped.map{t-$0} ?? 0
        let miss=f.stopped != nil && f.grade==0
        if f.drag>1 {
            for j in 0..<Int(w/9) {
                let a=Double(j)
                c.dot(phase(a*0.618)*w,-1-4*phase(3.17*a),1.8+sin(a),0xf9fdff,0.87)
            }
        } else if f.drag<1 {
            for j in 0..<Int(w/63) {
                let dx=Double(j)*63+5
                thread(dx,0,dx+43,-4,0xb4ecff,2.4)
                glint(dx+20,-4,4,dx)
            }
        }
        // Frost and coloured inlays sit inside the existing 8 pt ice shelf.
        // A low pair of snow banks marks the two edges of the scoring area.
        c.scope {
            c.move(target,0)
            let hit=f.stopped != nil && f.grade>0
            if hit {glow(0,-4,r*0.76,0.67*ease(stopped*5))}
            c.scope {
                // Paint a translucent reflection under the surface, preserving
                // the grain of the trail and the highlights along its top edge.
                c.clip(to:box(-r,-2.3,2*r,6.8))
                let stops=[color(0x4589ae,0.18),color(0x3fa6ba,0.79),color(0xbffaf9,0.98),
                           color(0xffde95,0.99),color(0xbffaf9,0.98),color(0x3fa6ba,0.79),color(0x4589ae,0.18)]
                let ice=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:stops as CFArray,
                                   locations:[0,0.22,0.40,0.5,0.60,0.78,1])!
                c.drawLinearGradient(ice,start:point(-r,0),end:point(r,0),options:[])
                for j in 0..<Int(r/3) {
                    let a=Double(j),x=r*(phase(a*0.618)*2-1)
                    c.dot(x,-1+4*phase(a*0.39),0.45+0.38*phase(a*0.17),0xffffff,0.8)
                }
                thread(-r*0.18,0,r*0.18,0,0xffca69,2.6)
                thread(-r*0.18,-0.7,r*0.18,-0.7,0xfff7ca,1.2)
            }
            for sign in [-1.0,1] {
                let edge=r*sign
                for ratio in [0.58,1.0] {
                    let px=edge*ratio
                    thread(px-1,-1.6,px+1,2.4,0xf5feff,1.45)
                }
                // The snow sits behind the skating lane, not over the marker.
                c.scope {
                    c.move(edge,-2);c.scaleBy(x:sign,y:1)
                    let bank=polygon([(-7,0),(-1,-3),(3,-5),(9,-4),(17,0)])
                    c.addPath(bank);c.setFillColor(color(0xe9f8ff));c.fillPath()
                    c.dot(5,-3.5,3.1,0xf4fcff)
                    thread(-5,-0.5,14,-0.5,0xf9ffff,1.4)
                }
            }
            let pole=r+1
            sprite(.evergreen,pole+9,-2,min(27,0.26*r+9))
            thread(pole,-4,pole,-31,0x724126,2.8)
            thread(pole-0.45,-5,pole-0.45,-30,0xe9ab65,1)
            c.dot(pole,-32,2.3,0xffdc86)
            let d=f.wind>0 ? 1.0:-1.0
            let flap=sin(t*(f.wind==0 ? 2.4:7.5))*(f.wind==0 ? 0.8:2.6)
            c.scope {
                c.move(pole,-30);c.scaleBy(x:d,y:1)
                let ribbon=polygon([(0,0),(9,-0.5),(19,1+flap),(15,5+flap),(19,10+flap),(8,9),(0,10)])
                c.addPath(ribbon);c.setFillColor(color(0xb92236));c.fillPath();c.line(ribbon,0xffdb9a,0.75)
                thread(3,1,3,9,0xffeda9,1.3)
                c.dot(9,4.5,1.55,0xffdd85)
            }
            figure(.bell,pole,-8,11,0.06*sin(3*t)+0.54*sin(stopped*22)*exp(-stopped*3))
            // A single ice crystal over the centre, with a reflection on the ice.
            for i in 0..<3 {
                let a=Double(i)*Double.pi/3,dx=cos(a)*5,dy=sin(a)*5
                thread(-dx,-8-dy,dx,-8+dy,0xffffff,1.45)
            }
            c.dot(0,-8,2.1,0xffbf51)
            if !hit {glow(0,-5,9,0.22)}
            if hit {glint(0,-9,7,stopped)}
            if f.wind != 0 {
                for j in 0..<9 {
                    let u=phase(t*0.91+Double(j)*0.231),y = -37+Double(j)*3
                    let x=d*(u-0.5)*r*2
                    fadeIn(0.92*sin(u * .pi)) {thread(x,y,x-d*(3+Double(j%3)),y,0xffffff,1.25)}
                }
            }
        }
        if let air=f.flight(t,w),let edge=f.exitTime(w) {
            let age=t-edge
            powder(w-4,0,22,age,-1)
            if air.alpha>0 {
                fadeIn(air.alpha) {
                    c.scope {
                        c.move(air.x,air.y-16)
                        c.rotate(by:air.angle)
                        sprite(.sliding,0,16,33)
                    }
                }
            }
            return
        }
        let flying=f.launched != nil && f.stopped==nil
        let xx=x+f.span(w)*f.pos(t)
        let stretch=f.aiming ? f.power:0
        let snap=f.launched.map{1-ease((t-$0)/0.14)} ?? 0
        if f.launched==nil || snap>0 {
            let power=stretch+snap*f.power
            let length=14+power*(f.draw(w)-22)
            let end=xx-12-length
            func scarfPoint(_ u:Double)->CGPoint {
                point(xx-11-length*u,-18+sin(u*4.2+t*4)*u*(4-3*power))
            }
            for j in 0..<20 {
                let a=scarfPoint(Double(j)/20),b=scarfPoint(Double(j+1)/20)
                thread(a.x,a.y,b.x,b.y,j%4==2 ? 0xffefcd:0xc52235,5.4-1.9*power)
            }
            let v=scarfPoint(1)
            for j in -1...1 {thread(end,v.y+Double(j),end-4,v.y+Double(j)*3,0xe04436,1.4)}
            if stretch>0.75 {
                for j in 0...5 {
                    let u=phase(t*2+Double(j)/6)
                    c.dot(x-8-18*u,-1-6*sin(.pi*u),1.6,0xe8f7ff,1-u)
                }
            }
        }
        shade(xx,min(18,max(0,w-xx)))
        if flying {
            for k in 0..<13 {
                let p=phase(t*2.5+Double(k)*0.37)
                c.dot(xx-14-p*32,-1-9*sin(.pi*p)*abs(cos(Double(k))),1.55*(1-p),0xffffff,0.82)
            }
        }
        if miss {
            sprite(.dive,xx,1,37,0.14*sin(stopped*16)*exp(-stopped*3))
            burst(xx,-7,stopped,false)
        } else if f.stopped != nil {
            let u=1-ease(stopped/0.48)
            penguinTravel(xx,0,44,1,0,0,u,t)
            burst(xx,-38,stopped,true)
        } else {
            c.scope {
                let shake=max(0,stretch-0.78)*4.2*sin(57*t)
                c.move(xx+shake,0);c.scaleBy(x:1+0.045*stretch,y:1-0.16*stretch)
                penguinSlide(0,0,46,1,t,flying ? 1:0.15)
            }
        }
    }

    func apple(_ x:Double,_ y:Double,_ size:Double) {
        c.scope {
            c.move(x,y);c.scaleBy(x:size/7,y:size/7)
            thread(0,-3,1,-9,0x694021,1.6)
            c.setFillColor(color(0x2e8753));c.fillEllipse(in:box(0,-10,6,3.3))
            for d in [-1.0,1.0] {
                c.dot(d*2,0,5.1,0xbb3023)
                c.dot(d*1.85,-0.75,4.55,0xe84a31)
            }
            c.dot(-3.1,-2.7,1.4,0xffdbc3)
        }
    }
    func prize(_ s:Story) {
        guard let value=s.shelf.display,let mode=Show(rawValue:value),s.shelf.prizes.contains(mode) else {return}
        let x=s.terrain == .local ? s.homeX+(s.homeX>s.span/2 ? -1:1)*s.visitorSize :
            (s.buildingX<s.span*0.5 ? s.span-23:23)
        switch mode {
        case .rescue:figure(.parcel,x,1,23);glint(x+3,-21,5,0)
        case .hideCat:
            c.dot(x,-5,4,0x805949)
            for i in -1...1 {c.dot(x+Double(i)*4,-11+Double(i*i),1.7,0x87533b)}
        case .buildSnow:snowPerson(s.shelf.snowman,s.shelf.snowman.layers,3,x,36)
        case .runner:sprite(.bell,x,1,23)
        case .curling:sprite(.hay,x,0,17);apple(x,-13,6)
        default:figure(.tree,x,1,41);glint(x,-39,5,0)
        }
    }
}
