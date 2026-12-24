import AppKit
import CoreGraphics

extension Checks {
    static func dockInteractionChecks() {
        func head(_ s:Story,_ f:Friend)->CGPoint {
            let q=s.habitatFrame(f,other:s.second==f)
            return point(q.x,-q.h*0.58-(q.life?.y ?? 0))
        }
        for f in Friend.selectable {
            for width in [285.0,912,1600] {
                let s=Story()
                s.opts.size=width==285 ? 80:width==912 ? 36:24
                s.span=width;s.opts.pinned=f;s.hero=f;s.second=nil;s.allowAuto=false
                s.habitat.times[String(f.rawValue)]=90
                let m=s.activities,p=head(s,f)
                precondition(!s.armDock(p,option:false,available:true))
                s.dockDown(p,right:true)
                precondition(m.episode==nil && m.press==nil && s.response==nil)
                precondition(s.armDock(p,option:true,available:true),"actor \(f) \(width)")
                s.dockDown(p,right:false);s.touchUp(p)
                precondition(m.episode==nil && m.press==nil)
                precondition(m.reaction?.type == .glance || s.response?.target.friend==f)
                precondition(!s.armDock(point(p.x,-126),option:true,available:true))
                let origin=head(s,f),t=s.habitat.time(f)
                for snack in f.snacks {
                    precondition(s.armDock(origin,option:true,available:true))
                    s.dockDown(origin,right:true)
                    guard let episode=m.episode,case .snack(let actor,let food)=episode.kind else {
                        preconditionFailure("meal \(f) \(width)")
                    }
                    precondition(actor==f && snack==food && episode.direct && !episode.preview)
                    let stage=TownStage(s,episode)
                    precondition(stage.mid==origin.x && stage.first.x==0)
                    precondition(!s.armDock(origin,option:false,available:true))
                    s.advance(episode.kind.length,pointer:.zero,top:180)
                    precondition(m.episode==nil && s.habitat.time(f)==t)
                }
            }
        }
        let s=Story(),f=Friend.kitten
        s.opts.pinned=f;s.hero=f;s.second = .ginger
        let m=s.activities,p=head(s,f)
        let other=head(s,.ginger)
        precondition(s.armDock(other,option:true,available:true))
        s.dockDown(other,right:true)
        precondition(m.episode?.feeding == .ginger && m.nextSnack[f]==nil)
        s.finishTown()
        precondition(s.armDock(p,option:true,available:true))
        s.dockDown(p,right:false)
        precondition(m.press != nil && !s.armDock(p,option:true,available:false) && m.press==nil)
        s.paused=true
        precondition(!s.armDock(p,option:true,available:true))
        s.paused=false;s.startOpening()
        precondition(!s.armDock(p,option:true,available:true))
        s.dismissOpening();s.go(.rescue)
        precondition(!s.armDock(p,option:true,available:true))
        print("PASS: Option gating, direct greetings and 16 meals × 3 widths, dual cast, release, pause, opening and games")

        let guide=Story()
        guide.opts.pinned = .santa;guide.hero = .santa
        let g=guide.activities
        func advance(_ dt:Double,_ allowed:Bool=true) {guide.advanceGuidance(dt,allowed:allowed)}
        advance(100,false);guide.opts.reacts=false;advance(100)
        guide.opts.reacts=true;guide.startOpening();advance(100);guide.dismissOpening()
        guide.go(.rescue);advance(100);guide.go(.home)
        guide.playTown(.play(.santa),direct:true);advance(100);guide.finishTown()
        advance(29)
        precondition(g.tip==nil && g.album.guidance?.remaining==1)
        advance(1)
        precondition(g.tip == .meet && (1800...3600).contains(g.album.guidance!.remaining))
        advance(5.4);precondition(g.tip == .meet)
        advance(0.11);precondition(g.tip==nil)
        for tip in [DockTip.meet,.stroke,.objects] {g.learn(tip)}
        let stored=WinterAlbum.load(try! JSONEncoder().encode(g.album))
        precondition(stored.guidance==g.album.guidance)
        advance(3600);precondition(g.tip == .feed)
        g.learn(.feed);advance(7200);precondition(g.tip==nil)
        print("PASS: corner hints, timing, suppression, learning and saved progress")
    }

    static func townChecks() {
        dockInteractionChecks()
        let all=Secret.allCases,cast=Friend.selectable
        precondition((0...2).map { group in all.filter{$0.group==group}.count } == [32,28,8])
        precondition(Set(all.map(\.id)).count==68 && Set(all.map{$0.entry.title}).count==68)
        for f in cast {
            precondition(f.snacks.count==2 && all.filter{$0.entry.cast == [f]}.count==4)
            for g in cast where g != f {
                precondition(Secret.pair(f,g) != nil && Secret.pair(f,g)==Secret.pair(g,f))
            }
        }
        let renderer=Scene(art:paradeArt)
        func idle(_ f:Friend,_ other:Friend?=nil)->Story {
            let s=Story()
            s.hero=f;s.second=other;s.opts.pinned=f;s.visit=3;s.span=912;s.allowAuto=false
            for actor in s.townCast {s.habitat.times[String(actor.rawValue)]=90}
            precondition(s.readyForStory,"busy \(f)")
            return s
        }
        func tick(_ s:Story,_ dt:Double,_ p:CGPoint = .zero) {s.advance(dt,pointer:p,top:220)}
        var helped=Set<Secret>()
        for width in [285,912,1600] {
            let ctx=CGContext(data:nil,width:width,height:250,bitsPerComponent:8,bytesPerRow:width*4,
                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.move(0,30);ctx.scaleBy(x:1,y:-1)
            for id in all {
                autoreleasepool {
                    let actors=id.entry.cast
                    let s=idle(actors.first ?? .santa,actors.count==2 ? actors[1]:nil)
                    s.span=Double(width);s.opts.size=width==285 ? 80:width==912 ? 36:24
                    s.hour=width==912 ? 13:22
                    s.opts.scenery.position=width==912 ? 2:1
                    let m=s.activities
                    s.playTown(.tale(id))
                    let e=m.episode!
                    for fraction in [0.22,0.42,0.69,0.86] {
                        tick(s,fraction*id.duration-e.age)
                        let stage=TownStage(s,e)
                        precondition(stage.actors.allSatisfy{$0.x.isFinite && $0.y.isFinite})
                        precondition(stage.items.allSatisfy{$0.x.isFinite && $0.y.isFinite && $0.angle.isFinite})
                        precondition(!s.townHit(point(0,10)))
                        ctx.clear(box(0,-220,s.span,250))
                        renderer.stage(ctx,s,220)
                        let data=ctx.data!.assumingMemoryBound(to:UInt8.self)
                        precondition(stride(from:4*width*144+3,to:4*width*215,by:4).contains{data[$0]>75},id.id)
                        if width==912 && !e.helped,let item=stage.items.first(where:{$0.touch && $0.y*stage.scale>3}) {
                            let p=stage.location(item)
                            precondition(s.townHit(p),id.id)
                            s.touchDown(p);s.touchUp(p)
                            precondition(e.helped);helped.insert(id)
                        }
                        precondition(m.album.found.contains(id.id)==(fraction>=0.78))
                    }
                    tick(s,3);precondition(m.episode==nil && m.album.recent==[id.id])
                    let before=m.album,ledger=s.habitat
                    s.playTown(.tale(id),preview:true);tick(s,id.duration+1)
                    precondition(m.album==before && s.habitat==ledger && m.episode==nil)
                }
            }
        }
        precondition(helped.count==64 && helped.filter{$0.group != 2}.count==60,"missing \(all.filter{!helped.contains($0)})")
        print("PASS: 68 stories, 28 unordered pairs, 816 rendered frames, \(helped.count) interactive stories, discovery and preview")
        for f in cast {
            let s=idle(f)
            for kind in [Pastime.play(f)]+f.snacks.map({Pastime.snack(f,$0)}) {
                s.playTown(kind);tick(s,1.7)
                let stage=TownStage(s,s.activities.episode!)
                precondition(!stage.items.isEmpty && stage.first.friend==f)
                tick(s,kind.length)
                precondition(s.activities.episode==nil && s.activities.album.found.isEmpty)
            }
        }
        let s=idle(.kitten),m=s.activities
        func head(_ x:Double=0)->CGPoint {
            let q=s.habitatFrame(.kitten,other:false)
            return point(q.x+q.h*x,-q.h*0.72-(q.life?.y ?? 0))
        }
        s.advanceTown(0.4,head(),allowed:true)
        precondition(m.reaction?.type == .glance)
        for v in [-0.3,0.0,0.3,0.0,-0.3] {s.advanceTown(0.05,head(v),allowed:true)}
        precondition(m.reaction?.type == .stroke)
        let p=head()
        s.touchDown(p);tick(s,0.46,p);precondition(m.press?.held==true && m.reaction?.type == .hold)
        s.touchDrag(point(300,-70));precondition(m.lift != nil)
        s.touchUp(point(300,-70));tick(s,1.4);precondition(m.lift==nil && s.readyForStory)
        s.touchDown(head());s.touchDrag(point(50,10));precondition(m.press==nil)
        s.playTown(.tale(.spot));tick(s,1)
        s.paused=true;tick(s,6);precondition(m.episode?.age==1)
        s.paused=false;s.shown=false;precondition(m.episode==nil && m.album.found.isEmpty)
        s.shown=true;s.playTown(.tale(.tail));s.startOpening()
        precondition(m.episode==nil && m.album.found.isEmpty)
        var album=WinterAlbum()
        for id in all {precondition(album.record(id) && !album.record(id))}
        precondition(WinterAlbum.load(try! JSONEncoder().encode(album))==album)
        precondition(WinterAlbum.load(Data("invalid".utf8)).found.isEmpty)
        print("PASS: 8 activities, 16 meals, petting, lift, release, cancellation, pause, opening and album migration")
        var legacy=Preferences()
        legacy.frequency=0;legacy.migrateLandscape();legacy.frequency=2
        precondition(legacy.storyFrequency==0 && legacy.reacts)
        legacy.storyFrequency=1;legacy.reacts=false
        let restored=Story(try! JSONDecoder().decode(Preferences.self,from:JSONEncoder().encode(legacy)))
        precondition(restored.opts.storyFrequency==1 && !restored.opts.reacts)
        let disabled=idle(.kitten)
        disabled.opts.reacts=false
        let at=disabled.habitatFrame(.kitten)
        disabled.touchDown(point(at.x,-at.h*0.61-(at.life?.y ?? 0)))
        precondition(disabled.response != nil && disabled.activities.press==nil)
        let train=idle(.kitten,.express)
        let cat=train.habitatFrame(.kitten),bear=train.habitatFrame(.express,other:true)
        let origin=point(cat.x,-cat.h*0.68-(cat.life?.y ?? 0))
        train.touchDown(origin);train.advanceTown(0.46,origin,allowed:true)
        let car=point(LifeLayout(q:bear,span:train.span).train,-bear.h)
        train.touchDrag(car);train.touchUp(car)
        precondition(train.activities.episode?.kind.secret == .roof)
        train.go(.rescue)
        precondition(train.activities.episode==nil && train.activities.album.found.isEmpty)
        for f in cast {
            let t=idle(f)
            let q=t.habitatFrame(f)
            let props:[HabitatObject]=[.sack,.companion,.vehicle,.rod,.bucket,.food,.toy,.creation]
            let targets=t.lifeObjects(q).compactMap {object,x,y,_,_ -> CGPoint? in
                let at=point(min(t.span-1,max(1,x)),min(-8,q.h*y))
                return props.contains(object) && t.habitatTarget(at:at)?.object==object ? at:nil
            }
            guard let at=targets.first else {preconditionFailure("no visible prop \(f)")}
            precondition(t.armDock(at,option:true,available:true))
            t.dockDown(at,right:false);t.touchUp(at)
            precondition(t.response?.target.friend==f && t.activities.episode==nil)
            precondition(t.armDock(at,option:true,available:true))
            t.dockDown(at,right:true)
            guard case .play(let actor)=t.activities.episode?.kind,actor==f else {preconditionFailure("prop \(f)")}
            t.finishTown();t.opts.reacts=false
            precondition(t.armDock(at,option:true,available:true))
            t.dockDown(at,right:true);precondition(t.activities.episode==nil)
        }
        let house=idle(.kitten)
        let site=point(house.buildingX,-house.placeSize*0.5)
        precondition(house.armDock(site,option:true,available:true))
        house.dockDown(site,right:true)
        let story=house.activities.episode!.kind.secret!
        tick(house,story.duration)
        precondition(house.activities.album.found.contains(story.id))
        let tap=idle(.deer)
        for _ in 0..<3 {
            let q=tap.habitatFrame(.deer),p=point(q.x,-q.h*0.53-(q.life?.y ?? 0))
            tap.touchDown(p);tap.touchUp(p)
        }
        precondition(tap.activities.reaction?.type == .triple && tap.habitatFrame(.deer).beat.phase != nil)
        let door=idle(.santa)
        let top=point(door.buildingX,-door.placeSize*0.92)
        door.touchDown(top);door.touchUp(top);precondition(door.activities.reaction?.type == .smoke)
        door.touchDown(top);door.touchUp(top);precondition(door.activities.reaction?.type == .knock)
        door.townWake(3600);door.townWake(3720);precondition(door.activities.album.lastWake==3600)
        let yarn=idle(.kitten)
        yarn.playTown(.play(.kitten));tick(yarn,2)
        let play=yarn.activities.episode!,stage=TownStage(yarn,play)
        let ball=stage.location(stage.items.first{$0.touch}!)
        yarn.touchDown(ball)
        for dx in [18.0,-18,18] {yarn.touchDrag(point(ball.x+dx,ball.y))}
        yarn.touchUp(ball)
        precondition(play.highlighted && play.hand==nil)
        let circle=idle(.kitten)
        let c=circle.habitatFrame(.kitten)
        for i in 0...24 {
            let angle=tau*Double(i)/24
            let p=point(c.x+c.h*0.36*cos(angle),-c.h*0.52-(c.life?.y ?? 0)+c.h*0.36*sin(angle))
            circle.advanceTown(0.035,p,allowed:true)
        }
        precondition(circle.activities.reaction?.type == .circle)
        let lights=idle(.express)
        lights.hour=22
        lights.habitat.times[String(Friend.express.rawValue)]=HabitatSchedule.start(.express,6)+90
        let station=lights.habitatFrame(.express),star=point(station.far,-station.h*1.28)
        for _ in 0..<2 {lights.touchDown(star);lights.touchUp(star)}
        precondition(lights.activities.reaction?.type == .lights)
        lights.activities.resetPointer();lights.opts.scenery.lighting=2
        for _ in 0..<2 {lights.touchDown(star);lights.touchUp(star)}
        precondition(lights.activities.reaction==nil)
        let rabbit=idle(.rabbit),q=rabbit.habitatFrame(.rabbit)
        let veg=point(LifeLayout(q:q,span:rabbit.span).carrot,-q.h*0.15)
        rabbit.touchDown(veg);rabbit.touchDrag(point(408,-30))
        precondition(rabbit.activities.episode?.kind.secret == .bite)
        rabbit.touchUp(point(408,-30))
        let auto=idle(.santa)
        auto.opts.storyFrequency=1;auto.allowAuto=true;auto.activities.album.next=50
        tick(auto,10);precondition(auto.activities.album.next==45)
        auto.activities.album.next=0
        auto.habitat.times[String(Friend.santa.rawValue)]=HabitatTempo(.santa,0).duration+590
        tick(auto,1);precondition(auto.activities.episode==nil)
        tick(auto,10);precondition(auto.habitatFrame(.santa).beat.phase != nil && auto.activities.episode==nil)
        print("PASS: legacy clicks, eight in-scene props and house stories, cat boarding, triple click, six hidden gestures, wake and 600s priority")
        for hour in [7,12,15,18,21,2] {
            let t=idle(.santa)
            t.hour=hour;t.activities.album.next=0
            t.offerStory(Date())
            guard case .routine(let period)=t.activities.episode?.kind else {preconditionFailure("hour \(hour)")}
            precondition(period==TownHour.period(hour))
            t.finishTown();t.activities.cooldown=0;t.activities.album.next=0;t.offerStory(Date())
            precondition(t.activities.episode?.kind.secret != nil)
        }
        for mood in 0...2 {
            let t=idle(.santa,.kitten)
            t.opts.mood=mood;t.opts.count=1;t.opts.pinned=nil;t.opts.frequency=0;t.opts.storyFrequency=2
            t.allowAuto=true;t.activities.album.rare=3600
            var counts=[0,0,0]
            for _ in 0..<7200 {
                let before=t.activities.episode
                tick(t,1)
                if before==nil,let id=t.activities.episode?.kind.secret {counts[id.group]+=1}
            }
            precondition(counts.allSatisfy{$0>0},"missing \(counts)")
            t.finishTown();t.opts.storyFrequency=0;t.activities.album.next=0
            for _ in 0..<720 {tick(t,1);precondition(t.activities.episode==nil)}
        }
        print("PASS: 6 time slots, 2 simulated hours at each rotation speed, disabled scheduling")
    }
}
