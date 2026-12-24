import Foundation

private func wantsJump(_ r:CookieRun,_ lead:Double)->Bool {
    let obstacle=r.obstacles.first{!$0.passed && !$0.struck && $0.x>r.distance}?.x ?? .infinity
    let star=r.prizes.first{$0.free && !$0.collected && $0.x>r.distance}?.x ?? .infinity
    return min(obstacle,star)-r.distance<r.speed*lead
}

// Test-only driver. All actions pass through the live hit boxes and input methods.
func pilot(_ g:GameRound,_ w:Double,fail:Bool=false,showcase:Bool=false)->CGPoint {
    let away=point(w*0.24,-68)
    if g.finishAt != nil || g.result != nil {return away}
    let zones=g.zones(w)
    func click(_ index:Int)->CGPoint {
        let z=zones[index],p=point(z.midX,z.midY)
        g.input(.down,p,w);g.input(.up,p,w)
        return p
    }
    switch g.mode {
    case .rescue:
        let r=g.rescue
        if let d=r.drops.first(where:{$0.caught==nil}) {
            let avoid=(d.kind == .little) != fail
            let dest=avoid ? (d.x>0.5 ? 0.18:0.82):d.x
            let u=ease((g.local-d.end+0.84)/0.31)
            return point(w*(r.sled+(dest-r.sled)*u),-55)
        }
        return point(r.sled*w,-55)
    case .hideCat:
        let b=g.shuffle
        guard g.local>b.chooseAt && b.opened==nil else {return away}
        let targets=zones.indices.filter{b.answer.contains($0) != fail}
        let i=targets[b.marked.count]
        if g.local>b.chooseAt+0.67+0.48*Double(b.marked.count) {return click(i)}
        return point(zones[i].midX,zones[i].midY)
    case .buildSnow:
        let h=g.snow
        if h.dressedAt != nil {return away}
        if h.dressing && h.dropAt==nil && g.selection != (1-h.dress%2) && g.time>h.started+0.08 {
            return click(2-h.dress%2)
        }
        let ratio=showcase && h.dressing ? (h.dress==1 && h.misses==0 ? 1.38:0.83):0.45
        if h.dropAt==nil && g.time>h.started+0.14 && (fail || abs(h.dx(g.time,w)-h.target)<h.allowance*ratio) {
            let hit=click(0)
            return showcase ? point(w/2-42,-70):hit
        }
        return point(w/2-42,-70)
    case .runner:
        let r=g.run,p=point(r.origin(w)+26,-32)
        if fail {return p}
        if let at=r.jumped {
            if g.time-at>0.41 && r.held {g.input(.up,p,w)}
        } else if wantsJump(r,0.46) {g.input(.down,p,w)}
        return p
    case .curling:
        let f=g.ice,x=f.start(w),p=point(x,-22)
        if f.launched==nil && g.local>0.58 {
            if f.anchor==nil {g.input(.down,p,w)}
            // Solve for the target at the end of the simulated slide.
            var power=0.65
            for _ in 0..<5 {
                let arrival=g.stageAt+1.38+0.27+1.54*power/(f.drag-f.wind)
                power=sqrt(f.target(arrival)/f.reach(1))
            }
            let dx=(showcase && g.stage==1 ? 1:fail ? 0.16:power)*f.draw(w)*ease((g.local-0.58)/0.75)
            let pull=point(x-dx,-22)
            g.input(g.local>1.38 ? .up:.drag,pull,w)
            return pull
        }
        if f.launched==nil {return p}
    default:break
    }
    return away
}

// Like a real player this driver only sends discrete key transitions.
func keyboardPilot(_ g:GameRound,_ w:Double,fail:Bool=false,hz:Double=60)->CGPoint {
    let away=point(-300,0)
    guard g.keyboard,g.finishAt==nil,g.result==nil else {return away}
    func set(_ key:GameKey,_ down:Bool) {
        if g.pressed.contains(key) != down {g.key(key,down,w)}
    }
    func tap(_ k:GameKey) {set(k,true);set(k,false)}
    switch g.mode {
    case .rescue:
        let r=g.rescue
        var dx=0.0
        if let d=r.drops.first(where:{$0.caught==nil}) {
            let avoid=(d.kind == .little) != fail
            let target=avoid ? (d.x>0.5 ? d.x-0.21:d.x+0.21):d.x
            dx=target-r.sled-0.033*r.velocity
        }
        set(.left,dx < -0.009);set(.right,dx>0.009)
    case .hideCat:
        let b=g.shuffle
        if b.opened==nil && g.local>b.chooseAt+0.55+0.46*Double(b.marked.count) {
            let target=(0..<b.count).first{b.answer.contains($0) != fail && !b.marked.contains($0)}!
            tap(.number(target+1))
        }
    case .buildSnow:
        let h=g.snow
        guard h.dressedAt==nil,h.dropAt==nil else {return away}
        if h.dressing && g.selection != (1-h.dress%2) {tap(h.dress%2==0 ? .right:.left)}
        if g.time>h.started+0.14 && (fail || abs(h.dx(g.time,w)-h.target)<h.allowance*0.45) {
            tap(h.dressing ? .enter:.space)
        }
    case .runner:
        let r=g.run
        if let at=r.jumped {
            if g.time-at>0.38 {set(.space,false)}
        } else if !fail,wantsJump(r,0.435) {set(.space,true)}
        else {set(.space,false)}
    case .curling:
        let f=g.ice
        if f.launched==nil && g.local>0.4 {
            if f.charging==nil {set(.space,true)}
            let arrival=g.time+0.27+1.54*f.power/(f.drag-f.wind)
            let desired=fail ? 0.15:sqrt(f.target(arrival)/f.reach(1))
            // Choose the closest available release tick. Waiting until the
            // threshold has passed can add a whole frame of excess power.
            if f.power+0.5/(hz*1.38)>=desired {set(.space,false)}
        }
    default:break
    }
    return away
}
