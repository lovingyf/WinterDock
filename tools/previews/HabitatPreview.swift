import AppKit
import ImageIO
@main struct HabitatPreview {
    static func main() throws {
        let args=CommandLine.arguments
        let scene=Scene(art:URL(fileURLWithPath:"Resources/Art/Parade.png"))
        let movie=args.contains("--movie")
        let atmosphere=args.contains("--atmosphere")
        let single=Int(args.first(where:{$0.hasPrefix("--actor=")})?.split(separator:"=").last ?? "")
        let column=args.contains("--wide") ? 1200.0:800.0
        let w=movie ? 1440:Int(column*2),h=movie ? (args.contains("--scene-ui-movie") ? 720:args.contains("--overview") ? 900:420):atmosphere ? (single == nil ? 1920:240):1440
        let flags=CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:flags)!
        ctx.move(0,Double(h));ctx.scaleBy(x:1,y:-1)
        func writeReview(_ filename: String) throws {
            let path: String
            if let requestedPath = args.first(where: { $0.hasSuffix(".png") }) {
                path = requestedPath
            } else {
                let directory = "work/renders"
                try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
                path = "\(directory)/\(filename)"
            }
            let destination = CGImageDestinationCreateWithURL(
                URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil)!
            CGImageDestinationAddImage(destination, ctx.makeImage()!, nil)
            precondition(CGImageDestinationFinalize(destination))
            print(path)
        }
        let actors=Friend.selectable
        func model(_ f:Friend,_ time:Double,_ width:Double=450)->Story {
            var prefs=Preferences();prefs.pinned=f;prefs.speedIndex=3;prefs.size=46;prefs.snow=0
            if let paceArg=args.first(where:{$0.hasPrefix("--pace=")}),let pace=Int(paceArg.dropFirst(7)) {prefs.speedIndex=pace}
            if let sizeArg=args.first(where:{$0.hasPrefix("--size=")}),let size=Double(sizeArg.dropFirst(7)) {prefs.size=size}
            if let sideArg=args.first(where:{$0.hasPrefix("--side=")}),let side=Int(sideArg.dropFirst(7)) {prefs.scenery.position=side}
            if args.contains("--local") {prefs.scenery.surface=Terrain.local.rawValue}
            let s=Story(prefs);s.allowAuto=false;s.span=args.contains("--narrow") ? 285:width;s.hour=args.contains("--day") ? 12:21;s.visit=2
            s.habitat.times[String(f.rawValue)]=time;s.clock=time;s.companionClock=time*min(1,max(0.65,prefs.rate))
            return s
        }
        func glassDock(_ width:Double,_ night:Bool) {
            let glass=CGPath(roundedRect:box(0,0,width,54),cornerWidth:17,cornerHeight:17,transform:nil)
            ctx.setFillColor(color(night ? 0xb8c5d4:0xf9fcff,night ? 0.30:0.56));ctx.addPath(glass);ctx.fillPath();ctx.line(glass,night ? 0xe0e9f6:0xa6b4bd,0.65,0.4)
            let count=movie ? 12:max(5,Int(width/41))
            for icon in 0..<count {
                let x=21+Double(icon)*(width-42)/Double(count-1)
                ctx.setFillColor(color([0x6caaed,0xf3bb64,0x6bc3ad,0xe47a86,0xaaa0c8][icon%5],0.9))
                ctx.addPath(CGPath(roundedRect:box(x-13,13,26,29),cornerWidth:6,cornerHeight:6,transform:nil));ctx.fillPath()
                ctx.dot(x,47,1.2,night ? 0xe1e9ee:0x55636d,0.7)
            }
        }
        func background() {
            ctx.setFillColor(color(0x24384d));ctx.fill(box(0,0,Double(w),Double(h)))
        }
        func turnActor(_ f:Friend,_ x:Double,_ y:Double,_ h:Double,_ amount:Double,_ direction:Double=1) {
            let turn=ActorTurn(from:direction,to:-direction,amount:amount)
            scene.turningActor(f,x,y,h,turn) {
                switch f {
                case .santa,.express:scene.bipedStride(f == .santa,x,y,h*(f == .santa ? 1:0.72),turn.facing,0,0,time:amount)
                case .deer:ctx.scope {ctx.move(x,y-1);ctx.scaleBy(x:turn.facing,y:1);scene.walkingDeer(size:h,walk:Walk(x:0),affection:0)}
                case .kitten:scene.catStride(x,y,h*0.66,turn.facing,0,0,time:amount)
                case .squirrel:scene.sprite(.alert,x,y,h*0.78,0,turn.facing)
                case .rabbit:ctx.scope {ctx.move(0,y-1);scene.quietRabbit(x,h,turn.facing,amount)}
                case .penguin:scene.penguinStride(x,y,h,turn.facing,0,0,time:amount)
                case .ginger:scene.cookie(Walk(x:x,facing:turn.facing),h,y)
                case .robin:break
                }
            }
        }
        if args.contains("--turn-review") {
            background();scene.c=ctx
            for (row,f) in actors.enumerated() {for col in 0..<7 {
                let x=Double(col)*210+140,y=Double(row)*140+130,p=Double(col)/6
                turnActor(f,x,y,82,p)
            }}
            for row in 0..<2 {for col in 0..<7 {
                let x=Double(col)*210+145,y=Double(row)*145+1270,p=Double(col)/6,turn=ActorTurn(from:1,to:-1,amount:p)
                if row==0 {ctx.scope {ctx.move(0,y-1);scene.workTrain(x,65,turn.facing,0,false,false,turn)}}
                else {scene.turningVehicle(.sleigh,x,y,70,turn) {ctx.scope {ctx.move(x,y-1);ctx.scaleBy(x:turn.facing,y:1);scene.team(70*1.29,70,1,0,0,0,0,nil)}}}
            }}
            scene.c=nil
            try writeReview("Turn-Poses-0.19.1.png")
            return
        }
        if movie && args.contains("--turn-movie") {
            let seconds=12.0
            for tick in 0..<Int(seconds*30) {
                background();scene.c=ctx
                let clock=Double(tick)/30,lap=Int(clock/3),local=clock-Double(lap)*3
                let direction=lap%2==0 ? 1.0:-1.0,progress=limit((local-0.75)/0.95)
                for (i,f) in actors.enumerated() {
                    let row=i/4,col=i%4
                    turnActor(f,Double(col)*330+180,Double(row)*145+150,95,progress,direction)
                }
                let turn=ActorTurn(from:direction,to:-direction,amount:progress)
                ctx.scope {ctx.move(420,395);scene.workTrain(0,75,turn.facing,0,false,false,turn)}
                scene.turningVehicle(.sleigh,1030,396,85,turn) {ctx.scope {ctx.move(1030,395);ctx.scaleBy(x:turn.facing,y:1);scene.team(85*1.29,85,1,0,0,0,0,nil)}}
                scene.c=nil;FileHandle.standardOutput.write(Data(bytes:ctx.data!,count:w*h*4))
            }
            return
        }
        if args.contains("--scene-ui-review") {
            background();scene.c=ctx
            for row in 0..<3 {for col in 0..<8 {
                let x=Double(col)*200+100,y=Double(row)*350+300,u=Double(col)/7,h=140.0
                ctx.setStrokeColor(color(0x8595a5));ctx.setLineWidth(1);ctx.stroke(box(x-90,y+1,180,0))
                if row==0 {
                    let img=scene.dailyArt[DailySprite.catWalk.rawValue]
                    scene.catStride(x,y,h,1,u*32/100*h*Double(img.width)/Double(img.height),1,time:u)
                } else {let hop=Hop(1,u);scene.boundAcross(hop,x,y-h*0.23*hop.arc,h,1,row==1)}
            }}
            scene.c=nil
            try writeReview("Scene-UI-Poses-0.19.png")
            return
        }
        if args.contains("--gait") {
            background();scene.c=ctx
            for row in 0..<3 {
                for col in 0..<8 {
                    let x=Double(col)*200+100,y=Double(row)*420+300
                    let h=150.0,key:DailySprite=row==0 ? .catWalk:row==1 ? .bearWalk:.santaWalk
                    let img=scene.dailyArt[key.rawValue],stride=row==0 ? 40.0:row==1 ? 46.0:39.0
                    let distance=Double(col)/8*stride/100*h*Double(img.width)/Double(img.height)
                    ctx.setStrokeColor(color(0x8595a5));ctx.setLineWidth(1);ctx.stroke(box(x-90,y+1,180,0))
                    if row==0 {scene.catStride(x,y,h,1,distance,1,time:Double(col)/8)}
                    else {scene.bipedStride(row==2,x,y,h,1,distance,1,time:Double(col)/8)}
                }
            }
            scene.c=nil
            try writeReview("Gait-Review.png")
            return
        }
        if args.contains("--rig-sources") {
            background()
            for (i,key) in [Sprite.standing,.sliding,.grip].enumerated() {
                let x=Double(i)*520+45,y=100.0
                ctx.paint(scene.image(key),box(x,y,420,420))
                for n in 0...10 {
                    let z=Double(n)*42
                    ctx.setStrokeColor(color(0xff99aa,0.6));ctx.setLineWidth(0.6);ctx.stroke(box(x+z,y,0,420));ctx.stroke(box(x,y+z,420,0))
                }
            }
            let out=CGImageDestinationCreateWithURL(URL(fileURLWithPath:"/private/tmp/winterdock-rig-sources.png") as CFURL,"public.png" as CFString,1,nil)!
            CGImageDestinationAddImage(out,ctx.makeImage()!,nil);precondition(CGImageDestinationFinalize(out));return
        }
        if args.contains("--motion-review") {
            background();scene.c=ctx
            for row in 0..<4 {for col in 0..<8 {
                let x=Double(col)*200+100,y=Double(row)*330+245,u=Double(col)/8
                ctx.setStrokeColor(color(0x8595a5));ctx.setLineWidth(1);ctx.stroke(box(x-90,y+1,180,0))
                switch row {
                case 0:scene.penguinStride(x,y,144,1,u*144*239/293*0.32,1,time:u)
                case 1:scene.penguinSlide(x,y,144,1,u*1.1)
                case 2:scene.climbingSquirrel(x,y,144,1,u,1)
                default:scene.boundAcross(Hop(1,u),x,y,144,1,true)
                }
            }}
            scene.c=nil
            try writeReview("All-Motion-Review.png")
            return
        }
        if args.contains("--life-review") {
            background();scene.c=ctx
            for (row,f) in actors.enumerated() {
                let event=f == .express ? 7:f == .rabbit ? 3:0
                let at=HabitatSchedule.start(f,event)+HabitatTempo(f,event).duration+1
                let s=model(f,at,650),q=s.habitatFrame(f)
                var used=Set<LifeAction>()
                let list=LifeAction.sequence(f,q.beat.completed).filter {used.insert($0).inserted}.prefix(4)
                for (col,action) in list.enumerated() {
                    s.startLife(action,q)
                    var state=s.lifeState(s.habitatFrame(f));let timing=state.timings(q,s.span)
                    state.age=args.contains("--rest-review") ? state.activeDuration(q,s.span)+9:timing.rise+timing.walk+timing.task*0.55
                    s.habitat.lives[String(f.rawValue)]=state
                    let pose=s.habitatFrame(f)
                    ctx.scope {
                        ctx.clip(to:box(Double(col)*400,Double(row)*180+25,400,150))
                        ctx.move(Double(col)*400+200-pose.x*2,Double(row)*180+140);ctx.scaleBy(x:2,y:2)
                        scene.stage(ctx,s,160)
                    }
                    let label=CTLineCreateWithAttributedString(NSAttributedString(string:action.name,attributes:[.font:NSFont.systemFont(ofSize:14),.foregroundColor:NSColor.white]))
                    ctx.scope {ctx.move(Double(col)*400+15,Double(row)*180+22);ctx.scaleBy(x:1,y:-1);ctx.textPosition = .zero;CTLineDraw(label,ctx)}
                }
            }
            scene.c=nil
            let path=args.first(where:{$0.hasSuffix(".png")}) ?? "/private/tmp/life-review.png"
            let out=CGImageDestinationCreateWithURL(URL(fileURLWithPath:path) as CFURL,"public.png" as CFString,1,nil)!
            CGImageDestinationAddImage(out,ctx.makeImage()!,nil);precondition(CGImageDestinationFinalize(out));print(path);return
        }
        if movie && args.contains("--scene-ui-movie") {
            let friends:[Friend]=[.deer,.penguin,.squirrel,.rabbit,.ginger,.kitten]
            let actions:[LifeAction?]=[nil,nil,.squirrelClimb,.rabbitBall,.gingerMint,.catPlay]
            let models=friends.enumerated().map {i,f -> Story in
                let event=f == .rabbit ? 3:0
                let start=actions[i]==nil ? 0:HabitatSchedule.start(f,event)+HabitatTempo(f,event).duration+1
                let s=model(f,start,650)
                if let action=actions[i] {s.startLife(action,s.habitatFrame(f))}
                return s
            }
            let seconds=Double(args.first(where:{$0.hasPrefix("--seconds=")})?.split(separator:"=").last ?? "40") ?? 40
            for tick in 0..<Int(seconds*30) {
                autoreleasepool {
                    background()
                    for (i,s) in models.enumerated() {
                        if tick==20*30 {
                            let q=s.habitatFrame(s.hero)
                            if s.hero == .penguin {_=s.interact(at:point(q.x,-q.h*0.4))}
                            if [.squirrel,.rabbit].contains(s.hero),let hit=s.lifeObjects(q).first(where:{$0.0 == .food}) {
                                _=s.interact(at:point(hit.1,hit.2*q.h))
                            }
                        }
                        s.advance(1/30,pointer:point(-1000,-1000),top:180)
                        let row=i/2,col=i%2
                        ctx.scope {
                            ctx.clip(to:box(Double(col)*720,Double(row)*240,720,240))
                            ctx.move(Double(col)*720+35,Double(row)*240+160)
                            glassDock(s.span,s.night);scene.stage(ctx,s,145)
                        }
                        let label="场景 \([2,4,5,6,7,8][i]) · \(s.hero.name) · \(s.habitatFrame(s.hero).life?.action.name ?? "特殊动画")"
                        let line=CTLineCreateWithAttributedString(NSAttributedString(string:label,attributes:[.font:NSFont.systemFont(ofSize:16),.foregroundColor:NSColor.white]))
                        ctx.scope {ctx.move(Double(col)*720+25,Double(row)*240+27);ctx.scaleBy(x:1,y:-1);ctx.textPosition = .zero;CTLineDraw(line,ctx)}
                    }
                    FileHandle.standardOutput.write(Data(bytes:ctx.data!,count:w*h*4))
                }
            }
            return
        }
        if movie && args.contains("--overview") {
            let seconds=Double(args.first(where:{$0.hasPrefix("--seconds=")})?.split(separator:"=").last ?? "24") ?? 24
            let idle=args.contains("--idle")
            let models=actors.map { f -> Story in
                let event=f == .express ? 7:f == .rabbit ? 3:0
                let start=idle ? HabitatSchedule.start(f,event)+HabitatTempo(f,event).duration+(args.contains("--outings") ? LifeAction.initialWait(f):0):0
                return model(f,start,650)
            }
            let clickFrame=Int((Double(args.first(where:{$0.hasPrefix("--click-at=")})?.split(separator:"=").last ?? "1") ?? 1)*30)
            for frame in 0..<Int(seconds*30) {
                autoreleasepool {
                    background()
                    for (i,s) in models.enumerated() {
                        if frame==clickFrame {
                            if args.contains("--reselect") {s.selectHero(s.hero)}
                            if args.contains("--click") {_=s.interact(at:point(s.homeX,-s.visitorSize*0.4))}
                            if args.contains("--click-building") {_=s.interact(at:point(s.buildingX,-s.placeSize*0.5))}
                        }
                        s.advance(1/30,pointer:point(-1000,-1000),top:150)
                        let row=i/2,col=i%2
                        ctx.scope {
                            ctx.move(Double(col)*720+35,Double(row)*225+170)
                            scene.stage(ctx,s,150)
                        }
                        let beat=HabitatBeat(s.hero,s.habitat.time(s.hero))
                        let label=s.hero.name+" · "+(s.habitatFrame(s.hero).life?.action.name ?? (beat.phase == nil ? "日常陪伴":"剧情进行中"))
                        let line=CTLineCreateWithAttributedString(NSAttributedString(string:label,attributes:[.font:NSFont.systemFont(ofSize:16),.foregroundColor:NSColor.white]))
                        ctx.scope {ctx.move(Double(col)*720+25,Double(row)*225+24);ctx.scaleBy(x:1,y:-1);ctx.textPosition = .zero;CTLineDraw(line,ctx)}
                    }
                    FileHandle.standardOutput.write(Data(bytes:ctx.data!,count:w*h*4))
                }
            }
            return
        }
        if movie {
            let raw=Int(args.first(where:{$0.hasPrefix("--actor=")})?.split(separator:"=").last ?? "3") ?? 3
            let f=Friend(rawValue:raw) ?? .santa
            let start=Double(args.first(where:{$0.hasPrefix("--start=")})?.split(separator:"=").last ?? "0") ?? 0
            let seconds=Double(args.first(where:{$0.hasPrefix("--seconds=")})?.split(separator:"=").last ?? "60") ?? 60
            let idleStart=args.contains("--idle") ? HabitatSchedule.start(f,f == .express ? 7:f == .rabbit ? 3:0)+HabitatTempo(f,f == .express ? 7:f == .rabbit ? 3:0).duration+1:start
            let s=model(f,idleStart,650)
            if let arg=args.first(where:{$0.hasPrefix("--life-action=")}),let action=LifeAction(rawValue:String(arg.dropFirst(14))) {s.startLife(action,s.habitatFrame(f))}
            if let show=Int(args.first(where:{$0.hasPrefix("--show=")})?.split(separator:"=").last ?? ""),let mode=Show(rawValue:show) {s.go(mode);s.age=start}
            var follow=DockFollow()
            follow.retarget(DockPlacement(left:70,right:1370,baseline:290),on:box(0,0,1440,420))
            for i in 0..<Int(seconds*30) {
                autoreleasepool {
                    background()
                    let clickAt=Double(args.first(where:{$0.hasPrefix("--click-at=")})?.split(separator:"=").last ?? "1") ?? 1
                    if i==Int(clickAt*30) {
                        if args.contains("--click") {_=s.interact(at:point(s.homeX,-s.visitorSize*0.4))}
                        if args.contains("--reselect") {s.selectHero(f)}
                        if args.contains("--click-building") {_=s.interact(at:point(s.buildingX,-s.placeSize*0.5))}
                        if let arg=args.first(where:{$0.hasPrefix("--click-prop=")}),let object=HabitatObject(rawValue:String(arg.dropFirst(13))),let hit=s.lifeObjects(s.habitatFrame(f)).first(where:{$0.0==object}) {
                            _=s.interact(at:point(hit.1,hit.2*s.habitatFrame(f).h))
                        }
                        if args.contains("--click-box") {_=s.interact(at:point(s.habitatFrame(f).home+s.habitatFrame(f).direction*s.habitatFrame(f).h*2.05,-s.habitatFrame(f).h*0.1))}
                    }
                    s.advance(1/30,pointer:point(-1000,-1000),top:180)
                    if args.contains("--dock-resize") {
                        let time=Double(i)/30
                        let desired=time<1 ? 650.0:time<3 ? 430:time<3.5 ? 600:time<6 ? 500:650
                        follow.retarget(DockPlacement(left:720-desired,right:720+desired,baseline:290),on:box(0,0,1440,420))
                        follow.advance(1/30);s.span=follow.current!.width/2
                    }
                    ctx.scope {
                        let scale=args.contains("--closeup") ? 4.0:2.0
                        let camera=args.contains("--closeup") ? 720-s.habitatFrame(f).x*scale:args.contains("--dock-resize") ? follow.current!.left:70
                        ctx.move(camera,args.contains("--closeup") ? 340:290);ctx.scaleBy(x:scale,y:scale)
                        if args.contains("--dock-resize") {glassDock(s.span,s.night)}
                        scene.stage(ctx,s,145)
                    }
                    FileHandle.standardOutput.write(Data(bytes:ctx.data!,count:w*h*4))
                }
            }
            return
        }
        background()
        let active:[Double]=[3.7,5,8,630,3.8,6.2,4.2,7.1]
        let lineup=atmosphere ? actors.filter{single == nil || $0.rawValue==single}:actors
        for (row,f) in lineup.enumerated() {
            for col in 0..<2 {
                let time=col==0 && !atmosphere ? active[row]:(f == .express ? 4400:f == .rabbit ? 1400:atmosphere && f == .kitten ? 650:70)
                let s=model(f,time,args.contains("--wide") ? 720:450),rowHeight=atmosphere ? 240.0:180.0
                if atmosphere {
                    s.hour=col==0 ? 21:12
                    if args.contains("--off") {s.opts.scenery.lighting=2}
                    ctx.setFillColor(color(col==0 ? 0x24384d:0xe9e9e5));ctx.fill(box(Double(col)*column,Double(row)*rowHeight,column,rowHeight))
                }
                ctx.scope {
                    ctx.move(Double(col)*column+42,Double(row)*rowHeight+(atmosphere ? 135:125));ctx.scaleBy(x:1.55,y:1.55)
                    if atmosphere {glassDock(s.span,s.night)}
                    scene.stage(ctx,s,100)
                }
                let title="\(f.name) · \(atmosphere ? (col==0 ? "夜间 · Dock 示意":"白天 · Dock 示意"):(col==0 ? "活动":"常态"))"
                let attr=NSAttributedString(string:title,attributes:[.font:NSFont.systemFont(ofSize:16),.foregroundColor:atmosphere && col==1 ? NSColor.darkGray:NSColor.white])
                let line=CTLineCreateWithAttributedString(attr)
                ctx.scope {ctx.move(Double(col)*column+24,Double(row)*(atmosphere ? 240:180)+25);ctx.scaleBy(x:1,y:-1);ctx.textPosition = .zero;CTLineDraw(line,ctx)}
            }
        }
        try writeReview("Habitats-Review.png")
    }
}
