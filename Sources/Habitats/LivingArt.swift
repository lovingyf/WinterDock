import AppKit
import CoreGraphics

extension Story {
    func lifeToyShift(_ q:HabitatFrame)->Double {
        if let pose=q.life {return pose.toyShift}
        if let entry=habitat.entries[String(q.f.rawValue)],entry.event==q.beat.event {return entry.source.toyShift}
        return habitat.lives[String(q.f.rawValue)].map {$0.pose(q,span).toyShift} ?? 0
    }
    func lifeObjects(_ q:HabitatFrame)->[(HabitatObject,Double,Double,Double,Double)] {
        let l=LifeLayout(q:q,span:span),h=q.h
        switch q.f {
        case .santa:return [(.mailbox,l.mailbox,-0.5,0.65,0.9),(.sack,l.sleigh-q.direction*h*0.36,-0.4,0.5,0.6),(.companion,l.deer,-0.5,1,1),(.rest,l.home,-0.1,0.8,0.3)]
        case .deer:return [(.rest,l.home,-0.08,1.3,0.22),(.food,q.far+q.direction*h*0.38,-0.1,0.6,0.3)]
        case .express:return [(.vehicle,l.train,-0.45,1.4,0.9),(.rest,l.home,-0.15,0.8,0.3)]
        case .penguin:return [(.rod,l.fishing-h*0.6,-0.65,0.75,0.9),(.bucket,l.bucket+h*lifeToyShift(q),-0.2,0.55,0.5)]
        case .squirrel:return [(.food,l.cone,-0.15,0.9,0.4),(.perch,l.root,-q.perchHeight/h-0.03,1.1,0.35)]
        case .rabbit:return [(.toy,l.toy+q.direction*h*(q.life?.toyShift ?? 0),-0.17,0.65,0.45),(.food,l.carrot,-0.09,0.6,0.25)]
        case .ginger:return [(.toy,l.toy,-0.64,0.6,0.65),(.path,l.home+q.direction*h*1.2,-0.03,1,0.2),(.rest,l.home,-0.15,0.8,0.3)]
        case .kitten:return [(.toy,l.toy+q.direction*h*(q.life?.toyShift ?? 0),-0.12,0.6,0.35),(.rest,l.home,-0.06,1.2,0.2)]
        case .robin:return []
        }
    }
    func lifeObject(at p:CGPoint,_ q:HabitatFrame)->HabitatObject? {
        for (object,x,y,w,h) in lifeObjects(q) {
            if box(x-q.h*w/2,q.h*(y-h/2),q.h*w,q.h*h).insetBy(dx:-3,dy:-3).contains(p) {return object}
        }
        return nil
    }
}
extension Scene {
    func lifeTap(_ q:HabitatFrame,_ s:Story,_ object:HabitatObject)->Double {
        guard let r=s.response,r.target==HabitatTarget(friend:q.f,object:object),r.age<1.1 else {return 0}
        return sin(r.age*11)*exp(-r.age*3)
    }
    func lifeYarn(_ x:Double,_ h:Double,_ turn:Double=0) {
        let r=h*0.16
        c.scope {
            c.move(x,-r);c.rotate(by:turn)
            c.dot(0,0,r,0xc36c58);c.dot(-r*0.16,-r*0.18,r*0.78,0xd18b71)
            for n in -2...2 {
                let z=Double(n)*r*0.27,line=CGMutablePath()
                line.move(to:point(-r*0.78,z));line.addQuadCurve(to:point(r*0.78,z),control:point(0,z-r*0.6))
                c.line(line,0xf2c6a1,max(0.45,h*0.012))
            }
        }
        let tail=CGMutablePath();tail.move(to:point(x,-1));tail.addCurve(to:point(x+h*0.55,-1),control1:point(x+h*0.2,-h*0.19),control2:point(x+h*0.35,h*0.05))
        c.line(tail,0xcc8c6a,max(0.8,h*0.02))
    }
    // Additional functional props are shared by the story and daily life. They
    // occupy the same locations and remain present across the handoff.
    func livingExtras(_ q:HabitatFrame,_ s:Story) {
        let l=LifeLayout(q:q,span:s.span),h=q.h,d=q.direction
        let v=q.life,shift=s.lifeToyShift(q)
        switch q.f {
        case .santa:
            c.scope {c.pivot(l.mailbox,0,0.035*lifeTap(q,s,.mailbox));landmark(.mailbox,at:l.mailbox,size:h*0.9,state:s)}
            if let v,v.action == .santaMail,v.stage==2 {
                let k=sin(.pi*v.task),door=CGMutablePath()
                door.move(to:point(l.mailbox-d*h*0.19,-h*0.52));door.addLine(to:point(l.mailbox-d*h*(0.19+0.22*k),-h*(0.52-0.16*k)))
                c.line(door,0xbc5445,h*0.055)
            }
        case .squirrel:
            let stock=max(0,3-Int((v?.carry ?? 0)+(v?.storedCones ?? 0)))
            for i in 0..<stock {sprite(.cone,l.cone+Double(i-1)*h*0.17+(i==0 ? h*0.12*lifeTap(q,s,.food):0),1,h*(i==1 ? 0.29:0.23),Double(i-1)*0.12+(i==0 ? 0.4*lifeTap(q,s,.food):0))}
        case .rabbit:roll(l.toy+d*h*shift,h*0.19,d*shift*h);lifeCarrot(q,s)
        case .ginger:
            let last=q.lane.fit(l.home+d*h*3.4,h*0.3)
            for i in 1...4 {c.scope {c.move(l.home+(last-l.home)*Double(i)/4,1);c.scaleBy(x:1,y:0.3);sprite(.mint,0,0,h*0.3)}}
            lifeCandy(q,s)
        case .kitten:lifeYarn(l.toy+d*h*shift,h,d*shift*6.25+0.4*lifeTap(q,s,.toy))
        default:break
        }
    }
    func lifeBoxFront(_ q:HabitatFrame) {
        let h=q.h,bx=q.home+q.direction*h*2.05,img=dailyArt[DailySprite.emptyBox.rawValue]
        let w=h*0.72*Double(img.width)/Double(img.height)
        c.scope {c.clip(to:box(bx-w/2,-h*0.32,w,h*0.36));daily(.emptyBox,bx,1,h*0.72,q.direction)}
    }
    func livingVisitor(_ q:HabitatFrame,_ s:Story,_ v:LifePose,bodyAlpha:Double) {
        let l=LifeLayout(q:q,span:s.span),h=q.h,d=q.direction
        livingExtras(q,s)
        // Scenes keep their permanent work, even when an activity is interrupted.
        switch q.f {
        case .santa:
            seat(q.home,h)
            let pet=v.action == .santaDeer && v.stage==2 ? v.effort:0
            c.scope {c.move(l.deer,0);c.scaleBy(x:d,y:1);walkingDeer(size:h,walk:Walk(x:0),affection:pet,nod:pet*0.48)}
            let tidy=v.action == .santaBag && v.stage==2 ? sin(v.task*tau*2)*v.effort:0
            sprite(.sack,l.sleigh-d*h*0.36,-h*0.19,h*0.49,0.1*tidy+0.06*lifeTap(q,s,.sack),d)
            let reins=CGMutablePath();reins.move(to:point(l.sleigh+d*h*0.34,-h*0.43));reins.addQuadCurve(to:point(l.deer+d*h*0.08,-h*0.47),control:point(l.sleigh+d*h*0.9,-h*0.25))
            c.line(reins,0x965637,max(0.8,h*0.022));bareSleigh(l.sleigh,1,h*0.96,d)
        case .deer:
            deerNest(q.home,h)
            for i in 0..<7 {
                let k=Double(i),x=q.far+d*h*0.38+(k-3)*h*0.04,path=CGMutablePath()
                path.move(to:point(x,0));path.addQuadCurve(to:point(x+(k-3)*h*0.025,-h*(0.14+0.05*sin(k))),control:point(x+h*0.05,-h*0.08))
                c.line(path,i%2==0 ? 0x70844a:0x9a9e61,max(0.8,h*0.025))
            }
        case .express:
            for i in 0..<min(6,q.beat.completed) {let p=giftSlot(i,q.far,h);figure(.parcel,p.x,p.y,h*0.46)}
            if q.beat.completed>=7 {figure(.star,q.far,-h*1.28,h*0.29)}
            if lamps {for i in 0..<min(6,q.beat.completed) {let p=giftSlot(i,q.far,h);glow(p.x,p.y-h*0.2,h*0.14,0.4);c.dot(p.x,p.y-h*0.2,h*0.025,0xffdf8b)}}
            seat(q.home,h*0.72)
            // Driver and train are drawn separately so climbing in never creates
            // a second bear. Repaint only the cab front after drawing the actor.
            workTrain(l.train,h*0.88,d,0,false,false)
        case .penguin:lifeFishingProps(q,s,v)
        case .squirrel:squirrelLeaves(q.home,h)
        case .rabbit:
            if v.hidden<=0.01 {for i in 0..<min(3,q.beat.completed) {snowFriend(q.far-d*Double(i)*h*0.92,h*[1.12,0.88,0.67][i])}}
        case .ginger:seat(q.home,h*0.7)
        case .kitten:
            cushion(q.home,h*0.8);daily(.emptyBox,l.box,1,h*0.72,d)
            let ribbon=CGMutablePath();ribbon.move(to:point(l.box-d*h*0.22,-h*0.45));ribbon.addCurve(to:point(l.box-d*h*0.73,-h*0.025),control1:point(l.box-d*h*0.45,-h*0.38),control2:point(l.box-d*h*0.24,-h*0.04))
            c.line(ribbon,0xc64538,max(1,h*0.04))
        case .robin:break
        }
        fadeIn(bodyAlpha) {
            if !reactingBody(q,s,v) {
                turningActor(q.f,v.x,1-v.y,h,v.turn,rest:v.rest) {livingBody(q,s,v)}
            }
            if q.f == .squirrel,let turn=v.turn,v.carry>0.1 {
                fadeIn(turn.middleWeight) {sprite(.cone,v.x+turn.propOffset*h*0.22,1-v.y-h*0.31,h*0.25)}
            }
        }
        if q.f == .kitten,v.box>0.01 {lifeBoxFront(q)}
        if q.f == .express,v.cab>0.01 {
            // Opaque lower sill; feet stay behind it while the head looks out.
            c.scope {
                c.addRect(box(l.train-h*1.7,-h,h*2.5,h*1.04))
                c.addRect(box(l.train-d*h*0.183-h*0.182,-h*0.739,h*0.365,h*0.365))
                c.clip(using:.evenOdd);workTrain(l.train,h*0.88,d,0,false,false)
            }
        }
        if q.f == .rabbit,v.hidden>0.01 {for i in 0..<min(3,q.beat.completed) {snowFriend(q.far-d*Double(i)*h*0.92,h*[1.12,0.88,0.67][i])}}
        if q.f == .penguin {lifeFishingRod(q,s,v)}
    }
    func livingBody(_ q:HabitatFrame,_ s:Story,_ v:LifePose) {
        let h=q.h,x=v.x,d=v.facing,y=1-v.y,task=v.stage==2 || v.stage==4
        let e=task ? v.effort:0,g=v.gesture
        shade(x,h*0.32,0.16*(1-min(0.8,v.y/h)))
        switch q.f {
        case .santa,.express:
            let santa=q.f == .santa,size=h*(santa ? 1:0.72)
            var rest=v.rest,lower=0.0,carry=0.0,wave=0.0
            if [.santaBag,.bearGifts].contains(v.action),task {carry=0.85*e;lower=0.3*e;wave=0.35*e}
            if v.action == .santaDeer,task {lower=0.65*e;carry=0.8*e;wave=0.45*e}
            if v.action == .santaMail,task {carry=0.7*e;wave=0.3*e}
            if [.santaBench,.bearBench,.bearView,.santaDoor,.bearDoor,.santaStroll,.bearStroll].contains(v.action) {
                rest=max(0,rest-0.85*g);wave=max(wave,g*0.85)
                if task {wave=0.75*e}
            }
            if v.stage==6 && rest<0.1 {lower=max(lower,0.38*g);wave=max(wave,0.65*g)}
            if q.f == .express,v.cab>0 {
                c.scope {
                    let lean=(task ? e:g)*0.18
                    c.pivot(x,y-h*0.25,lean*d)
                    bipedStride(false,x,y,size*(1-0.18*v.cab),d,0,0,lower:0.65*v.cab,wave:0.25+0.35*(task ? e:g),time:t)
                }
            } else if rest>0 {settleBiped(santa,x,size,d,rest,t,wave:wave)}
            else {bipedStride(santa,x,y,size,d,v.distance,v.weight,lower:lower,carry:carry,wave:wave,time:t)}
        case .deer:
            let stretch=v.action == .deerStretch && task ? e:0
            let nest=v.action == .deerNest
            let rest=max(0,v.rest-(nest ? 0.62:0.9)*g)
            if rest>0.83 {
                resting(nest ? .deerSleep:.deerRest,x,-h*0.02,h*0.78,d,t,attention:g)
            } else {
                c.scope {
                    c.move(x,-v.y);c.scaleBy(x:d,y:1)
                    walkingDeer(size:h,walk:Walk(x:0,speed:v.weight+stretch*0.65,distance:v.distance+(stretch>0 ? t*h*0.3:0)),
                                affection:0,nod:v.action == .deerGraze && task ? e*0.9:v.action == .deerWander && v.stage==2 ? e*0.32:stretch*0.2+g*0.4,crouch:rest+stretch*0.35+(v.rest<0.1 ? g*0.4:0))
                }
            }
        case .penguin:
            let fishing=[LifeAction.penguinFish,.penguinHook].contains(v.action)
            let inspect=v.action == .penguinHook && task ? e:0
            let stretch=[LifeAction.penguinDoor,.penguinStroll].contains(v.action) && task ? e:g
            let rest=max(0,v.rest-(fishing ? 0.32:0.9)*stretch)
            c.scope {
                c.pivot(x,y-h*0.13,fishing ? -0.13*g:0)
                if rest>0.82 {resting(.penguinSeat,x,y,h*0.83,d,t,attention:max(g,e)*0.8)}
                else {penguinStride(x,y,h,d,v.distance,v.weight,lower:v.action == .penguinBucket && task ? e*0.65:max(rest*0.5,inspect*0.2),time:t)}
            }
        case .squirrel:
            if let hop=v.hop {
                boundAcross(hop,x,y,h,d,false)
                if v.carry>0.1 {sprite(.cone,x+d*h*0.22,y-h*0.35,h*0.25,0,d)}
            }
            else if v.action == .squirrelPick && v.carry>0.5 {
                if v.stage==6 && g>0.2 {
                    sprite(.alert,x,y,h*(0.74+0.08*g),-0.06*g*d,d)
                    sprite(.cone,x+d*h*0.22,y-h*0.35*(1-ease((g-0.2)/0.6)),h*0.25,0,d)
                } else {c.scope {c.move(0,-v.y);quietSquirrel(x,h,d,t*1.3,e+g)}}
            } else {
                let rise=task ? e:g
                c.scope {c.pivot(x,y,-0.12*rise*d);sprite(.alert,x,y,h*(0.78+0.10*rise),0,d)}
                if v.carry>0.1 {sprite(.cone,x+d*h*0.22,y-h*0.35,h*0.25,0,d)}
            }
        case .rabbit:
            if v.action == .rabbitBall,v.stage==3 {pushBall(x,h,d,phase(v.distance/(h*0.55)),limit(v.local/2))}
            else if let hop=v.hop {boundAcross(hop,x,y,h,d,true)}
            else if v.action == .rabbitSnack && v.carry>0.01 {
                c.scope {c.move(0,-v.y);quietRabbit(x,h,d,t,0.25*v.carry+0.08*sin(v.local*7)*v.carry)}
            }
            else if v.hidden>0.01 {rabbitPose(.bunny,x,y,h*0.85,d)}
            else {
                let reach=task && [.rabbitCare,.rabbitDoor,.rabbitExplore].contains(v.action) ? e:g
                if reach>0.45 {c.scope {c.move(x,y);c.scaleBy(x:1,y:0.82+0.18*reach);rabbitPose(.brace,0,0,h,d)}}
                else {c.scope {c.move(0,-v.y);quietRabbit(x,h,d,t,reach)}}
            }
        case .ginger:
            let rest=max(0,v.rest-g*0.9),arc=v.hop?.arc ?? 0,beat=v.hop?.beat ?? 0
            let bend=(beat<0.16 ? 0.15*sin(.pi*limit(beat/0.16)):0)+(v.action == .gingerMint && task ? e*0.19:0)
            if v.action == .gingerMint && v.stage>=2 && v.stage<=5 || v.carry>0.01 {
                cookie(Walk(x:x,facing:d,lift:v.y,joints:gingerCandyJoints(v)),h)
            } else if rest>0.82 {resting(.gingerSeat,x,y,h*0.76,d,t,attention:g)}
            else {
                cookie(Walk(x:x,facing:d,lift:v.y,lean:v.action == .gingerWindow ? e*0.13*d:0,
                            joints:CookiePose(arms:-0.77+1.1*arc+(task ? (v.action == .gingerMint ? -0.55:1.1)*e:0)+g,legs:0.9-0.6*arc,balance:v.stage==4 && v.action == .gingerTiles ? e:0,bend:bend+rest*0.16)),h)
            }
        case .kitten:livingCatBody(q,v)
        case .robin:bird(x,y,h*0.65,d,false,mail:false)
        }
    }
    func livingCatBody(_ q:HabitatFrame,_ v:LifePose) {
        let h=q.h,x=v.x,d=v.facing,g=v.gesture,task=v.stage==2 || v.stage==4
        let e=task ? v.effort:0
        if v.box>0.05 {
            c.scope {
                c.clip(to:box(q.home+q.direction*h*2.05-h,-h*2,h*2,h*1.68))
                let foot=1-v.y-h*0.22*v.box-h*0.19*g
                if v.box>0.8 {resting(v.stage==6 ? .catSleep:.catCrouch,x,foot,h*0.45,d,t,attention:max(e,g))}
                else {catStride(x,foot,h*0.66,d,v.distance,max(0.2,v.weight),lower:0.3*v.box,reach:v.box,time:t)}
            }
            return
        }
        if v.action == .catCushion,v.stage==6 {
            if g>0.1 {resting(.catStretch,x,1,h*0.65,d,t,attention:g)}
            else {
                // A sideways sleep uses a planted torso and a relaxed upper paw.
                c.scope {c.pivot(x,0,-0.09*sin(min(1,v.hold/25)*Double.pi/2)*d);resting(.catSleep,x,1,h*0.43,d,t)}
            }
        } else if v.rest>0.8 {
            let stretch=[LifeAction.catWarm,.catPlay,.catPatrol].contains(v.action) ? g:0
            if stretch>0.6 {resting(.catStretch,x,1-v.y,h*0.65,d,t,attention:g)}
            else {resting(.catCrouch,x,1-v.y,h*0.47,d,t,attention:g)}
        } else {
            let preparing=v.action == .catPlay && v.stage==2
            let knead=v.action == .catCushion && task
            catStride(x,1-v.y,h*0.66,d,v.distance+(knead ? v.local*h*0.25:0),knead ? 0.55:v.weight,
                      lower:preparing ? 0.65*e:v.action == .catPatrol && task ? e*0.32:v.rest*0.7,reach:(v.hop?.arc ?? 0)+(v.action == .catBox && task ? 0.7*e:0),time:t)
        }
    }
    func lifeFishingProps(_ q:HabitatFrame,_ s:Story,_ v:LifePose) {
        let l=LifeLayout(q:q,span:s.span),h=q.h
        c.line(polygon([(l.fishing+h*0.4,1),(l.fishing+h*0.42,-h*0.65),(l.fishing+h*0.52,-h*0.72)]),0x876348,max(1,h*0.035))
        let shift=h*v.toyShift
        let lift=v.action == .penguinBucket && v.stage==3 ? h*0.18*sin(.pi*limit(v.local/1.1)):0
        let tilt=v.action == .penguinBucket && v.stage==2 ? 0.06*sin(v.task*tau*2):0
        c.scope {c.move(0,-lift);c.pivot(l.bucket+shift,1,tilt+0.12*lifeTap(q,s,.bucket));penguinBucket(l.bucket+shift,h,q.beat.completed>=2)}
    }
    func lifeFishingRod(_ q:HabitatFrame,_ s:Story,_ v:LifePose) {
        let l=LifeLayout(q:q,span:s.span),h=q.h
        let fishing=[LifeAction.penguinFish,.penguinHook].contains(v.action),arrived=v.stage>=2
        var held=fishing && arrived ? (v.stage==2 ? ease(v.local/0.8):1.0):0.0
        // Put the original rod in its rack before walking away, and take that
        // same rod when returning. A hook check never creates a fish.
        if v.stage==0 && abs(v.x-l.fishing)<h*0.8 {held=1-ease(v.local/1.5)}
        let inspect=v.action == .penguinHook && v.stage==2 ? v.effort:0
        let hand=point(l.fishing-h*0.23,-h*0.45),tip=point(l.fishing-h*(0.94-0.30*inspect),-h*(0.64+0.55*inspect))
        let rackHand=point(l.fishing+h*0.45,-h*0.12),rackTip=point(l.fishing+h*0.26,-h*0.95)
        let a=point(rackHand.x+(hand.x-rackHand.x)*held,rackHand.y+(hand.y-rackHand.y)*held)
        let b=point(rackTip.x+(tip.x-rackTip.x)*held,rackTip.y+(tip.y-rackTip.y)*held)
        let rod=CGMutablePath();rod.move(to:a);rod.addQuadCurve(to:b,control:point((a.x+b.x)/2,-h*(0.8+0.25*inspect)))
        c.line(rod,0x71472b,max(1.1,h*0.035));c.line(rod,0xc79c62,max(0.5,h*0.012))
        let hook=point(b.x+h*0.03*sin(t),b.y+(h*(0.85-1.45*inspect)-b.y)*held+h*0.26*(1-held))
        let line=CGMutablePath();line.move(to:b);line.addLine(to:hook);c.line(line,0xa8b2b8,0.65)
        c.line(polygon([(hook.x,hook.y),(hook.x-h*0.04,hook.y+h*0.035),(hook.x-h*0.07,hook.y)]),0x8997a0,0.7)
    }
    func livingCatStory(_ q:HabitatFrame,_ s:Story,_ u:Double,_ origin:Double) {
        let h=q.h,d=q.direction,boxX=q.home+d*h*2.05,enter=q.beat.event%2==0
        let facing=(enter ? boxX:q.home)>=origin ? 1.0:-1.0
        var v=LifePose(action:enter ? .catBox:.catCushion,x:q.x,facing:facing)
        v.local=q.beat.storyElapsed
        if u<4 {v.rest=0;v.effort=sin(.pi*limit(u/4));v.stage=2}
        else if u<9 {v.distance=abs(q.x-origin);v.weight=motionWeight(u,4,9);v.stage=1}
        else if u<12 {
            v.stage=2;v.effort=sin(.pi*(u-9)/3)
        } else if u<14.2 && enter {
            let k=ease((u-12)/2.2);v.box=k;v.y=h*0.32*sin(.pi*k);v.weight=0.5;v.stage=3
        } else {v.rest=ease((u-(enter ? 14.2:9))/1.6);v.box=enter ? 1:0;v.stage=6;v.hold=u-14.2}
        livingCatBody(q,v)
        if enter && v.box>0 {lifeBoxFront(q)}
    }
}
