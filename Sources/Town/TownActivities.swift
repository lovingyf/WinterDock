import Foundation
import CoreGraphics

extension Preferences {
    var storyFrequency:Int {
        get {min(2,max(0,storySetting ?? (frequency==0 ? 0:2)))}
        set {storySetting=newValue}
    }
    var reacts:Bool {
        get {pointerSetting ?? true}
        set {pointerSetting=newValue}
    }
}

final class Episode {
    let kind:Pastime, preview:Bool, direct:Bool
    let lead:Friend, partner:Friend?
    var age=0.0, helpedAt:Double?, discovered=false, resolved=false, still=0.0
    var hand:CGPoint?, released:CGPoint?, releasedAt=0.0
    var highlighted=false
    var feeding:Friend? {if case .snack(let f,_)=kind {return f};return nil}
    var mix:Double {ease(age/0.42)*ease((kind.length-age)/0.5)}
    var u:Double {limit(age/kind.length)}
    var helped:Bool {helpedAt != nil}
    init(_ kind:Pastime, _ s:Story, preview:Bool=false, direct:Bool=false) {
        self.direct=direct
        self.kind=kind;self.preview=preview
        switch kind {
        case .snack(let f,_),.play(let f):lead=f;partner=nil
        default:
            let actors=kind.secret?.entry.cast ?? []
            lead=actors.first ?? s.hero
            partner=actors.count==2 ? actors.last : actors.isEmpty ? s.second:nil
        }
    }
}

enum Greeting {case glance,stroke,triple,hold,circle,wake,nap,knock,smoke,lights}
struct Reaction {
    let friend:Friend, type:Greeting, side:Double
    var age=0.0
    var strength:Double {ease(age/0.2)*ease((2.1-age)/0.44)}
}
struct Press {
    let target:HabitatTarget, start:CGPoint
    var age=0.0, held=false, dragged=false
}
struct Lift {
    let friend:Friend
    var x:Double,y:Double, swing=0.0, landing:Double?=nil, elapsed=0.0
}
final class TownActivities {
    var album=WinterAlbum()
    var save:((WinterAlbum)->Void)?
    var sinceSave=0.0
    var episode:Episode?
    var reaction:Reaction?
    var press:Press?
    var lift:Lift?
    var lastTap:HabitatTarget?, taps=0, tapWindow=0.0, tripleWait=0.0
    var idle=0.0, strokeWait=0.0, hover:Friend?, dwell=0.0
    var pointer:CGPoint?, sweep=0.0, turns=0, trace=0.0, arc=0.0
    var lastYarn=0.0, yarnTurns=0
    var cooldown=0.0
    var nextSnack=[Friend:Int]()
    var optionActive=false
    var cursor=CGPoint.zero
    var tip:DockTip?,tipAge=0.0
    func resetPointer() {
        optionActive=false;tip=nil
        press=nil;lift=nil;hover=nil;pointer=nil;reaction=nil
        dwell=0;trace=0;sweep=0;turns=0;arc=0;taps=0;tapWindow=0
        if let e=episode {e.hand=nil}
    }
    func cancel() {
        resetPointer()
        if episode?.preview == false {cooldown=30}
        episode=nil
    }
    func claimFinale(replay:Bool=false)->Bool {
        guard replay || (episode == nil && album.finalePending == true), album.complete else {return false}
        // A replay requested during the last few beats also satisfies a
        // pending celebration. Ordinary replays never write the album.
        if album.finalePending == true {
            album.finalePending=nil
            flush()
        }
        return true
    }
    func flush() {save?(album);sinceSave=0}
    func greet(_ f:Friend,_ type:Greeting,_ side:Double=1) {
        reaction=Reaction(friend:f,type:type,side:side)
    }
}

extension Story {
    var townCast:[Friend] {[hero,second].compactMap{$0}.filter{$0 != .robin}}
    var townFree:Bool {show == .home && opening == nil && residence == nil && shown && !paused && opts.scenery.roaming}
    var readyForStory:Bool {
        guard townFree && live && activities.episode==nil && activities.lift==nil && openingHint==0,
              !opts.rotates || opts.rotation-visit>15 else {return false}
        return townCast.allSatisfy {(HabitatBeat($0,habitat.time($0)).idleElapsed ?? 600)<585}
    }
    func playTown(_ kind:Pastime, preview:Bool=false, direct:Bool=false) {
        guard townFree,live,activities.episode==nil,preview || direct || readyForStory else {return}
        activities.resetPointer()
        activities.episode=Episode(kind,self,preview:preview,direct:direct)
        objectWillChange.send()
    }
    func finishTown() {
        activities.cancel()
        objectWillChange.send()
    }
    func possibleStories()->[Secret] {
        Secret.allCases.filter {v in
            let actors=v.entry.cast
            return !actors.isEmpty && actors.allSatisfy{townCast.contains($0)} && v.available(self)
        }
    }
    func offerStory(_ now:Date) {
        let m=activities
        guard m.album.next<=0,readyForStory,m.cooldown<=0,response==nil,m.press==nil,
              opts.frequency==0 || wait>15 else {return}
        let pair=second.flatMap {Secret.pair(hero,$0)}
        if m.album.rare<=0,let rare=m.album.pick(Secret.allCases.filter{$0.group==2 && $0.available(self)}) {
            playTown(.tale(rare));m.album.rare=Double.random(in:3600...7200)
        } else if m.album.duet<=0,let pair,pair.available(self) {
            playTown(.tale(pair));m.album.duet=Double.random(in:360...720)
        } else {
            let date=Calendar.current.startOfDay(for:now).timeIntervalSince1970
            let stamp=String(Int(date))
            if let slot=TownHour.period(hour),m.album.periods[String(slot.rawValue)] != stamp,
               night == (hour<7 || hour>=18),slot != .dusk || lit,slot != .night || lit {
                playTown(.routine(slot));m.album.periods[String(slot.rawValue)]=stamp
            } else if let story=m.album.pick(possibleStories().filter{$0.group==0}) {
                playTown(.tale(story))
            }
        }
        m.album.next=Double.random(in:180...360)
        m.flush()
    }
    func townWake(_ now:Double) {
        let m=activities
        guard townFree,opts.storyFrequency>0,!reduceMotion,now-m.album.lastWake>=1800 else {return}
        m.album.lastWake=now;m.greet(hero,.wake);m.flush()
    }
    func advanceTown(_ dt:Double, _ p:CGPoint, allowed:Bool) {
        let m=activities
        if let e=m.episode {
            e.age+=dt
            if e.u>=0.78 && !e.resolved {
                e.resolved=true
                if !e.preview,let id=e.kind.secret {
                    e.discovered=m.album.record(id)
                    if e.discovered && m.album.complete {m.album.finalePending=true}
                    m.flush();objectWillChange.send()
                }
            }
            if e.age>=e.kind.length {finishTown();return}
            if opts.reacts && allowed && e.mix>0.7 && (e.kind.secret == .alive || e.kind.secret == .spot || e.kind.secret == .butterfly || e.kind.secret == .pounce) {
                let stage=TownStage(self,e)
                let nearHead=e.kind.secret == .butterfly && hypot(p.x-stage.mid-stage.first.x*stage.scale,p.y+stage.scale)<stage.scale*0.52
                if stage.hit(p) || nearHead {
                    if e.kind.secret == .alive {e.still+=dt}
                    else {
                        helpEpisode(e)
                        if e.kind.secret == .spot {e.released=stage.world(p);e.releasedAt=e.age}
                    }
                }
            }
            return
        }
        m.cooldown=max(0,m.cooldown-dt)
        advanceTouch(dt,p,allowed)
        guard allowed && live && allowAuto && !reduceMotion && opts.storyFrequency>0 && openingHint==0 else {return}
        let elapsed=dt*(opts.storyFrequency==1 ? 0.5:1)
        m.album.next=max(0,m.album.next-elapsed)
        if second != nil && second != .robin {m.album.duet=max(0,m.album.duet-elapsed)}
        m.album.rare=max(0,m.album.rare-elapsed)
        m.sinceSave+=dt
        if m.sinceSave>=30 {m.flush()}
        if m.album.next<=0 {offerStory(Date())}
    }

    func townHit(_ p:CGPoint)->Bool {
        guard p.y<0,p.y > -max(188,opts.size*2.2),p.x>=0,p.x<=span else {return false}
        if let e=activities.episode {return townFree && opts.reacts && e.mix>0.7 && TownStage(self,e).hit(p)}
        return habitatTarget(at:p) != nil
    }
    func helpEpisode(_ e:Episode) {
        if !e.helped {e.helpedAt=e.age;if !e.preview {chime("Pop");activities.learn(.objects)}}
    }
    func touchDown(_ p:CGPoint) {
        let m=activities
        guard townFree,opts.reacts,!reduceMotion else {interact(at:p);return}
        if let e=m.episode {
            let stage=TownStage(self,e)
            if e.mix>0.7 && stage.hit(p) {
                helpEpisode(e);e.hand=stage.world(p);m.lastYarn=0;m.yarnTurns=0
            }
            return
        }
        guard let target=habitatTarget(at:p) else {return}
        tapPoint=p;tapAge=0
        m.press=Press(target:target,start:p)
    }
    func touchDrag(_ p:CGPoint) {
        let m=activities
        guard townFree,opts.reacts else {return}
        if p.x<0 || p.x>span || p.y>0 || p.y < -max(144,opts.size*2.2) {
            m.resetPointer();return
        }
        if let e=m.episode,let hand=e.hand {
            helpEpisode(e)
            let next=TownStage(self,e).world(p)
            let dx=next.x-hand.x
            if abs(dx)>0.04 {
                if dx*m.lastYarn<0 {m.yarnTurns+=1}
                m.lastYarn=dx
                if m.yarnTurns>=2 {e.highlighted=true}
            }
            e.hand=next;return
        }
        guard var down=m.press,hypot(p.x-down.start.x,p.y-down.start.y)>5 || down.dragged else {return}
        let f=down.target.friend
        down.dragged=true;m.press=down
        guard live,!reduceMotion else {return}
        if down.target.object == .actor {
            guard down.held,[Friend.kitten,.rabbit].contains(f),HabitatBeat(f,habitat.time(f)).phase==nil else {return}
            let q=habitatFrame(f,other:f==second)
            let x=lane(shared:true).fit(p.x,q.h*0.62),y=max(0,-p.y-q.h*0.45)
            if m.lift==nil {m.lift=Lift(friend:f,x:q.x,y:0)}
            let old=m.lift!.x
            m.lift?.swing=min(0.5,max(-0.5,(x-old)/q.h));m.lift?.x=x;m.lift?.y=y
        } else if readyForStory && [.sack,.toy,.food,.rod,.creation,.vehicle].contains(down.target.object) {
            if f == .rabbit && down.target.object == .food {playTown(.tale(.bite))}
            else {playTown(.play(f))}
            if let e=m.episode {helpEpisode(e);e.hand=TownStage(self,e).world(p);m.lastYarn=0;m.yarnTurns=0}
        }
    }
    func touchUp(_ p:CGPoint) {
        let m=activities
        defer {m.press=nil}
        guard townFree,opts.reacts else {return}
        if let e=m.episode,let hand=e.hand {
            if e.helped {e.released=hand;e.releasedAt=e.age}
            e.hand=nil;return
        }
        if var lift=m.lift {
            if lift.friend == .kitten,townCast.contains(.express),readyToBoard(p) {
                m.lift=nil
                if readyForStory {playTown(.tale(.roof));activities.episode?.helpedAt=0;return}
            }
            let q=habitatFrame(lift.friend,other:lift.friend==second)
            lift.landing=q.lane.fit(lift.x,q.h*0.7);lift.elapsed=0;m.lift=lift;return
        }
        guard let down=m.press,!down.held,!down.dragged,hypot(p.x-down.start.x,p.y-down.start.y)<=6 else {return}
        let target=down.target,f=target.friend
        if m.lastTap != target || m.tapWindow<=0 {m.taps=0;m.tapWindow=1.2}
        m.lastTap=target;m.taps+=1
        if target.object == .building {
            if m.taps==2 {m.greet(f,.knock)}
            else if p.y < -placeSize*0.75 {m.greet(f,.smoke)}
        }
        if target.object == .creation && f == .express && m.taps>=2 && lit {
            let q=habitatFrame(f,other:f==second)
            if q.beat.completed>=7 && p.y < -q.h && abs(p.x-q.far)<q.h*0.42 {m.greet(f,.lights)}
        }
        if target.object == .actor && m.taps>=3 && m.tripleWait<=0 {
            m.greet(f,.triple);m.tripleWait=12;m.taps=0;return
        }
        if m.optionActive && target.object == .actor {
            m.learn(.meet)
            let q=habitatFrame(f,other:f==second)
            if m.taps==1,let v=q.life,v.box<0.1,v.cab<0.1 {
                m.greet(f,.glance,p.x<q.x ? -1:1)
                chime("Pop")
                return
            }
        }
        guard habitatTarget(at:p)==target else {return}
        if target.object != .actor {m.learn(.objects)}
        interact(at:p)
    }
    private func readyToBoard(_ p:CGPoint)->Bool {
        let q=habitatFrame(.express,other:second == .express)
        let train=LifeLayout(q:q,span:span).train
        return q.beat.phase==nil && abs(p.x-train)<q.h && p.y<0 && p.y > -q.h*1.7
    }
    private func advanceTouch(_ dt:Double,_ p:CGPoint,_ allowed:Bool) {
        let m=activities
        if m.reaction != nil {
            m.reaction!.age+=dt
            if m.reaction!.age>=2.1 {m.reaction=nil}
        }
        if var lift=m.lift {
            lift.swing*=exp(-6*dt)
            if lift.landing != nil {
                lift.elapsed+=dt
                m.lift=lift.elapsed>=1.35 ? nil:lift
            } else {m.lift=lift}
        }
        guard opts.reacts,!reduceMotion else {return}
        m.tapWindow-=dt;m.tripleWait-=dt;m.strokeWait-=dt
        if var down=m.press {
            down.age+=dt
            if !down.dragged && !down.held && down.age>=0.45 && down.target.object == .actor {
                down.held=true;m.greet(down.target.friend,.hold)
            }
            m.press=down;return
        }
        guard allowed else {m.pointer=nil;m.hover=nil;return}
        let previousIdle=m.idle
        m.idle+=dt
        if previousIdle<300 && m.idle>=300 && opts.storyFrequency>0 {m.greet(hero,.nap)}
        let prior=m.pointer
        m.pointer=p
        guard p.y < -3,p.y > -opts.size*2,p.x>=0,p.x<=span else {m.hover=nil;return}
        for f in townCast where !(duet == .sleigh && f == .deer) {
            let q=habitatFrame(f,other:f==second)
            let dx=p.x-q.x,dy=p.y+q.h*0.52+(q.life?.y ?? 0)
            guard abs(dx)<q.h,abs(dy)<q.h*0.7 else {continue}
            if m.hover != f {
                m.hover=f;m.dwell=0;m.arc=0;m.sweep=0;m.turns=0;m.trace=0
                if m.idle>120 {m.greet(f,.wake)}
            }
            m.idle=0
            let before=m.dwell;m.dwell+=dt
            if before<0.35 && m.dwell>=0.35 && m.reaction==nil {m.greet(f,.glance,dx<0 ? -1:1)}
            guard let prior,before>0,m.strokeWait<=0 else {return}
            m.trace+=dt
            if m.trace>1.2 {m.trace=0;m.turns=0;m.sweep=0;m.arc=0}
            let x=p.x-prior.x,y=p.y-prior.y
            if f == .kitten && hypot(dx,dy)>q.h*0.24 {
                m.arc+=atan2(dx*y-dy*x,dx*(dx-x)+dy*(dy-y))
                if abs(m.arc)>5 {m.greet(f,.circle);m.strokeWait=8;return}
            }
            guard abs(dx)<=q.h*0.6,dy<q.h*0.12,abs(x)>0.4 else {return}
            if m.sweep*x<0 {
                if abs(m.sweep)>=q.h/3 {m.turns+=1}
                m.sweep=0
            }
            m.sweep+=x
            if m.turns>=1 && abs(m.sweep)>=q.h/3 {
                m.greet(f,.stroke);m.strokeWait=8;m.learn(.stroke);chime("Pop")
            }
            return
        }
        m.hover=nil
    }
}

// The shortcut only arms clicks. Passive hovering and strokes never need it.
enum DockTip:String,CaseIterable {
    case meet,feed,stroke,objects
    var message:String {
        switch self {
        case .meet:return "按住 ⌥ Option，点点身边的伙伴"
        case .feed:return "按住 ⌥，右键点伙伴，喂它吃点心"
        case .stroke:return "在伙伴头顶来回轻扫，摸摸它"
        case .objects:return "按住 ⌥，点点场景里的小道具"
        }
    }
}
struct DockGuidance:Codable,Equatable {
    var learned=Set<String>()
    var last:String?
    var remaining=30.0
}

extension TownActivities {
    func learn(_ feature:DockTip) {
        var guide=album.guidance ?? DockGuidance()
        if tip==feature {tip=nil}
        guard guide.learned.insert(feature.rawValue).inserted else {return}
        album.guidance=guide
        flush()
    }
    func releaseOption() {
        optionActive=false
        taps=0;tapWindow=0;press=nil
        if lift?.landing==nil {lift=nil}
        episode?.hand=nil
    }
}

extension Story {
    func advanceGuidance(_ dt:Double,allowed:Bool) {
        let m=activities
        guard townFree,live,opts.reacts,!reduceMotion,allowAuto,allowed,
              openingHint==0,m.episode==nil,!m.optionActive,m.press==nil,m.lift==nil else {
            m.tip=nil
            return
        }
        if m.tip != nil {
            m.tipAge+=dt
            if m.tipAge>=5.5 {m.tip=nil}
            return
        }
        var guide=m.album.guidance ?? DockGuidance()
        guard guide.learned.count<DockTip.allCases.count else {return}
        guide.remaining=max(0,guide.remaining-dt)
        m.album.guidance=guide
        guard guide.remaining==0 else {return}
        let available=DockTip.allCases.filter {tip in
            !guide.learned.contains(tip.rawValue)
        }
        guard !available.isEmpty else {return}
        let fresh=available.filter{$0.rawValue != guide.last}
        let tip=guide.last==nil ? available[0] : (fresh.randomElement() ?? available[0])
        m.tip=tip;m.tipAge=0
        guide.remaining=Double.random(in:1800...3600)
        guide.last=tip.rawValue
        m.album.guidance=guide;m.flush()
    }

    // Called from the existing display tick and rechecked at event delivery.
    // Do not install a keyboard monitor or forward clicks to other applications.
    func armDock(_ p:CGPoint,option:Bool,available:Bool)->Bool {
        let m=activities
        guard option,available,shown,!paused,opening==nil,show == .home,opts.scenery.roaming else {
            if m.optionActive || m.press != nil || m.episode?.hand != nil {m.releaseOption()}
            return false
        }
        m.optionActive=true;m.cursor=p;m.tip=nil
        return m.press != nil || m.episode?.hand != nil || townHit(p)
    }

    func dockDown(_ p:CGPoint,right:Bool) {
        let m=activities
        guard m.optionActive,townHit(p) else {return}
        guard right else {touchDown(p);return}
        // Secondary clicks act on the same visitor or prop as primary clicks.
        // Never create a menu or a drag that needs a matching left mouse-up.
        if townFree,live,opts.reacts,m.lift==nil,m.press==nil,
           let target=habitatTarget(at:p),townCast.contains(target.friend) {
            let f=target.friend
            switch target.object {
            case .actor:
                let snacks=f.snacks
                guard !snacks.isEmpty else {return}
                let index=m.nextSnack[f,default:0] % snacks.count
                playTown(.snack(f,snacks[index]),direct:true)
                m.nextSnack[f]=(index+1)%snacks.count
                m.learn(.feed)
                return
            case .building:
                let pool=possibleStories().filter{$0.entry.cast.contains(f)}
                if let id=m.album.pick(pool) {
                    playTown(.tale(id),direct:true)
                    m.learn(.objects)
                    return
                }
            case .sack,.vehicle,.rod,.bucket,.food,.toy,.creation,.companion:
                playTown(.play(f),direct:true)
                m.learn(.objects)
                return
            default:break
            }
        }
        if m.press==nil && m.episode?.hand==nil {touchDown(p);touchUp(p)}
    }
}
