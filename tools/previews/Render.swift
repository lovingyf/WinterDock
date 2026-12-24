import AppKit
import ImageIO
@main struct Demo {
    static func main(){
        let renders=URL(fileURLWithPath:"work/renders",isDirectory:true)
        let art=URL(fileURLWithPath:"Resources/Art",isDirectory:true)
        let scene=Scene(art:art.appendingPathComponent("Parade.png"))
        let backdrop=loadTexture(art.appendingPathComponent("Backdrop.png"))
        let tall=CommandLine.arguments.contains("--tall")
        let w=1942, h=tall ? 2160:810, row=w*4
        let flags=CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:row,
            space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:flags)!
        ctx.move(0,Double(h));ctx.scaleBy(x:1,y:-1)
        let motion=CommandLine.arguments.contains("--motion")
        let closeup=CommandLine.arguments.contains("--closeup")
        let secrets=CommandLine.arguments.contains("--secrets")
        let stories:[Secret]=[.boot,.wink,.spot,.thief,.roof,.whale]
        let opening=CommandLine.arguments.contains("--opening")
        let tour=CommandLine.arguments.contains("--tour")
        let collection=CommandLine.arguments.contains("--collection")
        let pairs=CommandLine.arguments.contains("--pairs")
        let santa=CommandLine.arguments.contains("--santa")
        let gait=CommandLine.arguments.contains("--gait")
        let lights=CommandLine.arguments.contains("--lights")
        let train=CommandLine.arguments.contains("--train")
        let reunion=CommandLine.arguments.contains("--reunion")
        let arrival=CommandLine.arguments.contains("--airdrop")
        let homeward=CommandLine.arguments.contains("--last-train")
        let seasonal=arrival || homeward
        let late=CommandLine.arguments.contains("--late")
        let narrow=CommandLine.arguments.contains("--narrow")
        let nightTour=lights || train || reunion || seasonal
        let party=CommandLine.arguments.contains("--party")
        let postal=CommandLine.arguments.contains("--postal")
        let right=CommandLine.arguments.contains("--right")
        let shots=Set(CommandLine.arguments.dropFirst().compactMap{Int($0)})
        let movie=shots.isEmpty
        if !movie {try! FileManager.default.createDirectory(at:renders,withIntermediateDirectories:true)}
        let state=Story()
        state.opts.speedIndex=3
        state.span=912;state.allowAuto=false;state.visit=2
        let fps=motion || (seasonal && CommandLine.arguments.contains("--60fps")) ? 60:30,top=tall ? 970.0:295.0
        if CommandLine.arguments.contains("--whistle") {
            try! StationWhistle.wav().write(to:URL(fileURLWithPath:"build/whistle.wav"))
        }
        let trio=CommandLine.arguments.contains("--trio")
        if CommandLine.arguments.contains("--arcade") || trio {
            var frame=0
            state.span=narrow ? 285:912;state.hour=CommandLine.arguments.contains("--day") ? 11:21
            let rate=trio ? 60.0:30.0
            let preview:[(Show,Bool)]=trio ? [(.buildSnow,false),(.runner,false),(.curling,false)]:[(.rescue,false),(.hideCat,false),(.hideCat,true),(.buildSnow,false),(.runner,false),(.curling,false)]
            for (mode,endless) in preview {
                state.opts.endless=endless
                state.opts.keyboard=(mode == .hideCat && endless) || mode == .runner || (mode == .buildSnow && !trio)
                if mode == .curling {state.shelf.records[mode.key(endless)]=600}
                state.go(mode)
                let game=state.round!
                while state.show==mode && game.time<195 {
                    let p=game.keyboard ? keyboardPilot(game,state.span,hz:rate):pilot(game,state.span,showcase:trio)
                    state.advance(1/rate,pointer:p,top:295)
                    guard state.show==mode else {break}
                    let include:Bool
                    switch mode {
                    case .rescue:include=game.stage==1
                    case .hideCat:
                        include=game.stage==(endless ? 21:1)
                        if game.stage>(endless ? 21:1) {state.go(.home)}
                    case .buildSnow:include=game.result==nil
                    case .runner:
                        include=game.result==nil
                    default:include=game.stage==1 || (trio ? game.stage==2:game.stage==5)
                    }
                    if !include {continue}
                    defer {frame+=1}
                    if !movie && !shots.contains(frame) {continue}
                    autoreleasepool {
                        ctx.paint(backdrop,box(0,0,1942,810))
                        ctx.scope {
                            if game.result != nil {
                                ctx.move(971-state.span*0.73,405);ctx.scaleBy(x:1.46,y:1.46)
                            } else {
                                let zoom=trio && mode == .curling ? 1.92:2.0
                                ctx.move(971-state.span*zoom/2,590);ctx.scaleBy(x:zoom,y:zoom)
                            }
                            scene.stage(ctx,state,295)
                            if game.result==nil && !game.keyboard {
                                ctx.dot(p.x,p.y,5.8,0x153643,0.81);ctx.dot(p.x,p.y,4,0xffffff);ctx.dot(p.x,p.y,2,0xff8b3c)
                            }
                        }
                        if movie {
                            FileHandle.standardOutput.write(Data(bytesNoCopy:ctx.data!,count:h*row,deallocator:.none))
                        } else {
                            let url=renders.appendingPathComponent("arcade-\(frame).png")
                            let dest=CGImageDestinationCreateWithURL(url as CFURL,"public.png" as CFString,1,nil)!
                            CGImageDestinationAddImage(dest,ctx.makeImage()!,nil)
                            precondition(CGImageDestinationFinalize(dest))
                        }
                    }
                }
            }
            return
        }
        let seconds:Int
        switch true {
        case secrets:seconds=stories.reduce(0){$0+Int($1.duration)}
        case arrival:
            seconds=CommandLine.arguments.contains("--group") ? 10 :
                CommandLine.arguments.contains(where:{$0.hasPrefix("--solo=")}) ? 8:15
        case homeward:seconds=24
        case lights:seconds=40
        case train:seconds=30
        case reunion:seconds=20
        case motion:seconds=48
        case gait:seconds=6
        case collection:seconds=64
        case pairs:seconds=104
        case santa:seconds=74
        case tour:seconds=24
        default:seconds=30
        }
        let maxFrame=movie ? seconds*fps : (shots.max() ?? 0)+1
        for i in 0..<maxFrame {
            autoreleasepool {
                if secrets {
                    var frame=i
                    for id in stories {
                        let length=Int(id.duration)*fps
                        if frame>=length {frame-=length;continue}
                        if frame==0 {
                            state.finishTown()
                            state.hero=id.entry.cast.first ?? .santa
                            state.second=id.entry.cast.count>1 ? id.entry.cast.last:nil
                            state.hour=21;state.opts.size=50
                            for actor in state.townCast {state.habitat.times[String(actor.rawValue)]=90}
                            state.playTown(.tale(id),preview:true)
                        }
                        if frame==2*fps,let e=state.activities.episode {
                            let stage=TownStage(state,e)
                            if let prop=stage.items.first(where:{$0.touch}) {
                                let p=stage.location(prop)
                                state.touchDown(p);state.touchUp(p)
                            }
                        }
                        break
                    }
                } else if opening {
                    if i==0 {
                        state.hour=CommandLine.arguments.contains("--day") ? 11:21
                        state.opts.speedIndex=2
                        state.enterHabitats()
                        state.startOpening(firstLaunch:true)
                    }
                } else if nightTour {
                    if i==0 || (lights && i%(5*fps)==0) {
                        state.opts.size=46
                        state.hour=21;state.opts.snow=1
                        state.choose(lights ? Friend.selectable[min(Friend.selectable.count-1,i/(5*fps))]:.express)
                        state.visit=2
                        state.clock=0
                        if reunion {state.go(party ? .parade:.reunion)}
                        if seasonal {
                            if narrow {state.span=320;state.opts.size=58}
                            if CommandLine.arguments.contains("--quiet") {state.opts.trim=false;state.opts.snow=0}
                            state.choose(.deer)
                            state.visit=2;state.journey=4.5
                            var cast=ArrivalCast.all
                            if let flag=CommandLine.arguments.first(where:{$0.hasPrefix("--solo=")}),
                               let id=Int(flag.dropFirst(7)),let who=Friend(rawValue:id) {cast = .one(who)}
                            if CommandLine.arguments.contains("--group") {cast = .friends([.santa,.deer,.robin])}
                            state.go(arrival ? .landing:.midnight,cast:cast,late:late)
                        }
                        if lights && state.hero == .santa {state.journey=66}
                        if lights && state.hero == .squirrel {state.journey=2.6}
                        if train && postal {state.second = .robin}
                        if train && right {state.opts.scenery.position=2}
                        if CommandLine.arguments.contains("--off") {state.opts.scenery.lighting=2}
                        if CommandLine.arguments.contains("--day") {state.hour=11}
                    }
                } else if motion {
                    if i%(12*fps)==0 {
                        let actor:[Friend]=[.squirrel,.rabbit,.ginger,.kitten]
                        state.opts.size=closeup ? 58:46
                        state.span=closeup ? 632:912
                        state.choose(actor[i/(12*fps)]);state.visit=2
                        state.opts.snow=0; state.hour=i/360==1 ? 10:21
                    }
                } else if collection || pairs || santa {
                    state.opts.size=46
                    if collection && i%240==0 && i/240<Friend.selectable.count {
                        let actor=Friend.selectable[i/240]
                        state.choose(actor);state.visit=2
                        state.hour=[Friend.santa,.express,.squirrel,.kitten,.robin].contains(actor) ? 21:11
                        state.opts.snow=actor == .kitten ? 0:1
                        if actor == .santa {state.journey=65.4}
                        state.clock=0
                    } else if pairs && i%360==0 && i/360<=Duet.allCases.count {
                        let casting:[(Friend,Friend)]=[(.santa,.deer),(.santa,.robin),(.express,.robin),(.penguin,.rabbit),(.squirrel,.kitten),(.santa,.ginger),(.deer,.rabbit)]
                        let n=i/360
                        if n<casting.count {
                            state.choose(casting[n].0);state.second=casting[n].1;state.visit=2
                            if n==0 {state.journey=4.2}
                            state.hour=[0,2,4].contains(n) ? 21:10
                        } else {state.choose(.santa);state.go(.reunion);state.hour=21}
                        state.clock=0
                    } else if santa && i==0 {
                        state.choose(.santa);state.visit=2;state.hour=21
                    }
                } else if gait {
                    if i==0 {state.choose(.deer);state.visit=2}
                    state.hour=10;state.opts.size=80
                } else if tour {
                    switch i {
                    case 0: state.hour=11;state.opts.snow=0
                    case 150: state.opts.scenery.surface=1;state.choose(.ginger)
                    case 270: state.opts.scenery.lighting=1
                    case 330:
                        state.hour=21; state.opts.scenery=Landscape()
                        state.opts.snow=1;state.choose(.express);state.journey=8.3
                    case 570: state.opts.scenery.lighting=2;state.choose(.squirrel)
                    case 645: state.opts.scenery.lighting=0
                    default:break
                    }
                } else { switch i {
                case 90:state.go(.rescue)
                case 342:state.go(.landing)
                case 564:state.go(.home);state.choose(.express)
                case 654:state.go(.parade)
                case 900:state.go(.runner)
                case 1410:state.go(.hideCat)
                case 1800:state.go(.buildSnow)
                case 2250:state.go(.curling)
                default:break
                }}
                let cursor=state.round.map{pilot($0,state.span)} ?? point(state.span/2,-160)
                state.advance((gait ? 0.25:1)/Double(fps),pointer:cursor,top:top)
                if !movie && !shots.contains(i) {return}
                if tall {
                    // Extend only the empty top row of the demo wallpaper.
                    ctx.paint(backdrop.cropping(to:box(0,0,1942,1))!,box(0,0,1942,1350))
                }
                ctx.paint(backdrop,box(0,Double(h-810),1942,810))
                ctx.scope {
                    ctx.move(0,Double(h-810))
                    if narrow && seasonal {
                        ctx.move(651,590);ctx.scaleBy(x:2,y:2)
                    } else if motion && closeup {
                        ctx.move(23,590);ctx.scaleBy(x:3,y:3)
                    } else if gait {
                        ctx.move(690,590);ctx.scaleBy(x:6,y:6);ctx.move(-160,0)
                    } else {
                        ctx.move(59,590);ctx.scaleBy(x:2,y:2)
                    }
                    scene.stage(ctx,state,top)
                }
                if movie {
                    FileHandle.standardOutput.write(Data(bytesNoCopy:ctx.data!,count:h*row,deallocator:.none))
                } else {
                    let label=secrets ? "story":opening ? "opening":arrival ? "air":homeward ? "homeward":lights ? "lights":train ? "train":reunion ? "reunion":motion ? "motion":pairs ? "duet":santa ? "santa":gait ? "hooves":(collection ? "collection":"new")
                    let url=renders.appendingPathComponent("\(label)-\(i).png")
                    let destination=CGImageDestinationCreateWithURL(url as CFURL,"public.png" as CFString,1,nil)!
                    CGImageDestinationAddImage(destination,ctx.makeImage()!,nil)
                    precondition(CGImageDestinationFinalize(destination))
                }
            }
        }
    }
}
