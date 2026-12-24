import CoreGraphics
import Foundation

/// Only the two ensemble scenes have an ending that can become a living town.
enum ResidentScene: String, Codable, CaseIterable {
    case reunion, parade

    var show: Show { self == .reunion ? .reunion : .parade }
    var cycle: Double { show.length + HabitatSchedule.rest }

    init?(_ mode: Show) {
        switch mode {
        case .reunion: self = .reunion
        case .parade: self = .parade
        default: return nil
        }
    }
}

extension Story {
    func toggleResidence(_ next: ResidentScene) {
        activities.cancel()
        let enabled = opts.resident != next
        // Pinning the currently playing episode continues it without restarting.
        let adopting = enabled && show == next.show
        residentTime = adopting ? age : 0
        opts.resident = enabled ? next : nil
        if !enabled {
            restartDailyScene()
            visit=1;fade=1
        }
        if enabled && !show.game && show != .home { go(.home) }
        if enabled && show == .home {
            shown = true
            paused = false
            fade = 1
            schedule()
        }
    }

    func advanceResidence(_ scene: ResidentScene, _ delta: Double) {
        guard opts.scenery.roaming else { return }
        residentTime = (residentTime + delta).truncatingRemainder(dividingBy: scene.cycle)
        responseCooldown = max(0, responseCooldown - delta)
        tapAge += delta
    }

    // Picking a character or the house after the opening plays the group story.
    // Blank sky and gaps between performers must remain click-through.
    func residentTarget(_ scene: ResidentScene, at p: CGPoint) -> HabitatTarget? {
        guard residentTime >= scene.show.length, p.y < 0, p.x >= 0, p.x <= span else { return nil }
        if scene == .reunion {
            let scale = span / 1824
            let location = point((p.x - span/2)/scale + 971, p.y/scale + 590)
            if box(79,352,242,238).contains(location) { return HabitatTarget(friend:.santa,object:.building) }
            let santa = Stroll(790, 130, residentTime - scene.show.length, 28)
            for (friend, x, w, h) in [(Friend.ginger,330.0,64.0,96.0),(.express,523,370,155),
                (.santa,santa.walk.x,120,147),(.deer,1055,127,155),(.rabbit,1255,126,150),
                (.squirrel,1370,135,178),(.rabbit,1570,160,200),(.kitten,1785,126,158)] {
                if box(x-w/2,590-h,w,h).contains(location) {return HabitatTarget(friend:friend,object:.actor)}
            }
        } else {
            let layout = ParadeRest(span, opts.size, residentTime - scene.show.length)
            for (friend,x) in layout.positions {
                let w = layout.h * (friend == .express ? 1.7 : 0.92)
                if box(x-w/2,-layout.h,w,layout.h).contains(p) {
                    return HabitatTarget(friend:friend,object:.actor)
                }
            }
        }
        return nil
    }
}

// A short excursion, a pause at the destination, a turn and an unhurried return.
// Distance drives the feet; the same path is used for drawing and hit testing.
private struct Stroll {
    let walk: Walk
    init(_ origin: Double, _ run: Double, _ time: Double, _ period: Double) {
        let u = time.truncatingRemainder(dividingBy: period)
        let d = run < 0 ? -1.0 : 1.0
        let out = ease(u/3.4), back = ease((u-7)/3.4)
        let turn = u < 9 ? ActorTurn(from:d,to:-d,amount:(u-5.7)/0.9)
                         : ActorTurn(from:-d,to:d,amount:(u-11.4)/0.9)
        let weight = motionWeight(u,0,3.4) + motionWeight(u,7,10.4)
        walk = Walk(x:origin+run*(out-back),facing:turn.facing,speed:weight,
                    distance:abs(run)*(out+back),turn:turn.active ? turn:nil)
    }
}

private struct ParadeRest {
    let h: Double
    let penguin: Walk
    let cat: Walk
    let span: Double
    let rabbit: Hop
    let cookie: Hop
    let rabbitX: Double

    init(_ w: Double, _ size: Double, _ time: Double) {
        span = w
        h = min(59, size*1.14, w/17.5)
        penguin = Stroll(w*0.235,min(w*0.058,h*1.65),time,23).walk
        cat = Stroll(w*0.805,-min(w*0.067,h*1.8),time+11,31).walk
        let jump = time.truncatingRemainder(dividingBy: 17)
        rabbit = Hop(2,(jump-5)/1.65)
        rabbitX = w*0.377
        cookie = Hop(2,(time.truncatingRemainder(dividingBy: 19)-12)/1.5)
    }

    var positions: [(Friend,Double)] {
        [(.express,span*0.08),(.robin,span*0.162),(.penguin,penguin.x),(.rabbit,rabbitX),
         (.santa,span*0.462),(.deer,span*0.544),(.ginger,span*0.643),(.kitten,cat.x),(.squirrel,span*0.893)]
    }
}

extension Scene {
    // The original reunion set stays in place. Santa visits the fawn on foot.
    func reunionRest(_ seconds: Double) {
        let santa = Stroll(790,130,seconds,28).walk
        turningActor(.santa,santa.x,590,143,santa.turn) {
            bipedStride(true,santa.x,590,143,santa.facing,santa.distance,santa.speed,
                        wave:sin(.pi*limit((seconds.truncatingRemainder(dividingBy:28)-3.4)/2.3)),time:seconds)
        }
        let grazing = seconds.truncatingRemainder(dividingBy:19)
        c.scope {
            c.move(1055,589);c.scaleBy(x:-1,y:1)
            walkingDeer(size:150,walk:Walk(x:0),affection:0,
                        nod:ease((grazing-3)/1.2)*(1-ease((grazing-9)/1.5)))
        }
        let u = seconds.truncatingRemainder(dividingBy:25)
        let flight = ease((u-7)/4.6)-ease((u-14)/4.8)
        bird(451+flight*853,442-abs(sin(flight * .pi))*100,71,u<14 ? 1:-1,
             flight>0 && flight<1,mail:false)
    }

    func paradeRest(_ s: Story, _ seconds: Double) {
        let group = ParadeRest(s.span,s.opts.size,seconds)
        let h = group.h
        let tree = s.span*0.946
        sprite(.evergreen,tree,1,h*1.43)
        figure(.star,tree,-h*1.32,h*0.30)
        if lamps {glint(tree,-h*1.49,h*0.16,1.6)}
        for (f,x) in group.positions {
            switch f {
            case .express: train(Walk(x:x),h*0.94)
            case .robin:
                figure(.parcel,x,1,h*0.4)
                bird(x,-h*0.36,h*0.55,1,false,mail:false)
            case .penguin:
                let p=group.penguin
                turningActor(f,x,1,h*0.89,p.turn) {
                    penguinStride(x,1,h*0.89,p.facing,p.distance,p.speed,time:seconds)
                }
            case .rabbit:
                let hop=group.rabbit
                if hop.arc>0 {boundAcross(hop,x,1-hop.arc*h*0.24,h*0.81,-1,true)}
                else {quietRabbit(x,h,-1,seconds)}
            case .santa:
                let u=seconds.truncatingRemainder(dividingBy:24)
                settleBiped(true,x,h,1,ease((u-6)/1.3)*(1-ease((u-19)/1.5)),seconds,
                            wave:sin(.pi*limit((u-1)/3)))
            case .deer:
                let u=seconds.truncatingRemainder(dividingBy:18)
                c.scope {
                    c.move(x,0);c.scaleBy(x:-1,y:1)
                    walkingDeer(size:h,walk:Walk(x:0),affection:0,nod:ease((u-4)/1.5)*(1-ease((u-10)/1.6)))
                }
            case .ginger:
                let hop=group.cookie
                if hop.arc>0 {
                    cookie(Walk(x:x,lift:h*0.22*hop.arc,joints:CookiePose(arms:-0.75+hop.arc,legs:0.8-hop.arc*0.5)),h*0.8)
                } else {resting(.gingerSeat,x,1,h*0.73,1,seconds)}
            case .kitten:
                let p=group.cat
                turningActor(f,x,1,h,p.turn) {
                    catStride(x,1,h*0.66,p.facing,p.distance,p.speed,time:seconds)
                }
            case .squirrel: quietSquirrel(x,h,-1,seconds)
            }
        }
    }
}
