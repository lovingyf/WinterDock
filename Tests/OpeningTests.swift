import Foundation
import CoreGraphics

extension Checks {
    static func openingShow() {
        let suite = "WinterDock.tests." + UUID().uuidString
        let defaults = UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName:suite) }
        func first(_ reduced:Bool = false) -> Bool {
            OpeningShow.claimFirstLaunch(defaults, settingsKey:"saved", reducedMotion:reduced)
        }
        precondition(first() && !first())
        defaults.removeObject(forKey:OpeningShow.seenKey)
        precondition(!first(true) && !first())
        for key in ["saved", "WinterDock.habitats.v1", "WinterDock.arcade.v1", "span"] {
            defaults.removeObject(forKey:OpeningShow.seenKey)
            defaults.set(1, forKey:key)
            precondition(!first())
            defaults.removeObject(forKey:key)
            precondition(!first())
        }
        print("PASS: first launch only, upgrades, legacy settings and reduced motion")

        let timeline = OpeningShow(firstLaunch:true)
        let labels = ["欢迎来到冬日小镇", "8 位伙伴，随心搭配", "4 个惊喜彩蛋，随时点播",
                      "🎮 5 款小游戏 · 圣诞大救援", "🎮 5 款小游戏 · 一起堆雪人", "喜欢的场景，还可以常驻"]
        for (i, start) in [0.0,3,7,11,14,18].enumerated() {
            timeline.advance(start-timeline.elapsed, width:912)
            precondition(timeline.label == labels[i] && timeline.labelOpacity == 0)
            timeline.advance(0.25, width:912)
            precondition(timeline.labelOpacity > 0 && timeline.labelOpacity < 1)
            timeline.advance(0.5, width:912)
            precondition(timeline.labelOpacity == 1)
            let end = [3.0,7,11,14,18,21][i]
            timeline.advance(end-0.25-timeline.elapsed, width:912)
            precondition(timeline.labelOpacity > 0 && timeline.labelOpacity < 1)
        }
        timeline.advance(0.25,width:912)
        precondition(timeline.elapsed == 21 && timeline.labelOpacity == 0)
        print("PASS: six feature captions, game names, fades and four-second text-free finale")

        let renderer = Scene(art:paradeArt)
        for width in [285, 912, 1600] {
            let s = Story(), w = Double(width)
            s.span = w
            s.enterHabitats()
            if width != 912 {
                s.selectHero(.kitten)
                s.toggleResidence(width == 285 ? .reunion:.parade)
                s.residentTime = 34
            }
            s.shelf.records[Show.rescue.key(false)] = 500
            s.wait = 0.01
            let ledger = s.habitat, opts = s.opts, shelf = s.shelf, resident = s.residentTime
            let hero = s.hero, visit = s.visit
            s.shelfChanged = { _ in preconditionFailure("demo score persisted") }
            s.habitatChanged = { _ in preconditionFailure("demo progress persisted") }
            s.startOpening(firstLaunch:width == 912)
            let intro = s.opening!
            let h = 460
            let ctx = CGContext(data:nil,width:width,height:h,bitsPerComponent:8,bytesPerRow:4*width,
                                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.move(0,60); ctx.scaleBy(x:1,y:-1)
            func advance(_ dt:Double) { s.advance(dt,pointer:point(1,-20),top:400) }
            func frame() -> Data {
                ctx.clear(box(0,-400,w,460))
                renderer.stage(ctx,s,400)
                let data = Data(bytes:ctx.data!,count:ctx.bytesPerRow*h)
                let visible = stride(from:4*width*312+3,to:4*width*395,by:4).filter { data[$0]>60 }
                precondition(visible.count>100,"empty opening frame \(w) \(intro.elapsed)")
                return data
            }
            s.paused=true;advance(1);s.paused=false
            s.shown=false;advance(1);s.shown=true
            precondition(intro.elapsed==0)
            var order = [Show]()
            let rate = width == 285 ? 15 : width == 912 ? 60 : 120
            for tick in 0..<(25*rate) {
                if intro.current.mode != order.last { order.append(intro.current.mode) }
                if tick % (rate/4) == 0 {
                    _ = frame()
                    if intro.elapsed >= 21 { precondition(intro.labelOpacity == 0) }
                    for p in [point(w/2,intro.labelY(w)),point(w/2,-16),point(s.homeX,-12),point(w/2,12)] {
                        precondition(s.habitatTarget(at:p) == nil && !s.interact(at:p))
                    }
                    precondition(s.opening === intro)
                }
                precondition(s.round == nil && s.show == .home && s.opening != nil)
                advance(1/Double(rate))
            }
            if s.opening != nil { advance(0.001) }
            precondition(order == [.home,.parade,.midnight,.rescue,.buildSnow,.reunion])
            let games = intro.clips.compactMap { $0.town.round }
            precondition(games[0].rescue.saved == 1 && games[0].rescue.caught == 2 && games[1].snow.built == 1)
            precondition(s.opening == nil && s.openingHint == (width == 912 ? 3 : 0) && s.round == nil)
            precondition(s.hero == hero && s.visit == visit && s.residentTime == resident && s.wait == 0.01)
            precondition(s.opts == opts && s.habitat == ledger && s.shelf == shelf)
            let home = frame()
            for time in [0.1, 5, 9, 12, 16, 24.5] {
                s.startOpening(); advance(time)
                precondition(!s.interact(at:point(w/2,1)))
                precondition(!s.interact(at:point(w/2,time < 10 ? -16 : s.opening!.labelY(w))))
                precondition(s.opening != nil)
                s.dismissOpening()
                precondition(s.opening == nil && s.openingHint == 0 && s.hero == hero && s.habitat == ledger)
                precondition(frame() == home)
            }
            if width == 912 {
                precondition(s.hero == .santa && s.second == nil && s.residence == nil)
                s.wait = 100
                advance(0.1)
                precondition(s.habitat != ledger)
            }
            s.startOpening(); s.go(.runner)
            precondition(s.opening == nil && s.round?.mode == .runner)
            s.startOpening()
            precondition(s.opening == nil)
        }
        print("PASS: opening frames, demo catches and snowman, replay, click-through, untouched saves, Santa and resident return")
    }
}
