import AppKit

/// A short, non-interactive performance. None of its cast, clocks or scores
/// belong to the user's town. Only the host Story is connected to AppKit.
final class OpeningShow {
    static let seenKey = "WinterDock.openingSeen"
    static func claimFirstLaunch(_ defaults: UserDefaults, settingsKey: String, reducedMotion: Bool) -> Bool {
        guard !defaults.bool(forKey: seenKey) else { return false }
        // Mark on entry so quitting or opening the menu never repeats it.
        defaults.set(true, forKey: seenKey)
        let existing = [settingsKey, "span", "WinterDock.arcade.v1", "WinterDock.habitats.v1"]
        return !reducedMotion && !existing.contains { defaults.object(forKey: $0) != nil }
    }

    struct Clip {
        let mode: Show
        let start: Double
        let town = Story()
        init(_ mode: Show, _ start: Double) {
            self.mode = mode
            self.start = start
            town.hour = 20
            town.opts.size = 46
            town.show = mode
            if mode.game { town.round = GameRound(mode, false, nil) }
            if mode == .rescue, let r = town.round?.rescue {
                r.drops = [
                    ParcelFall(kind:.parcel, x:0.32, end:1, flight:1, sway:0.02),
                    ParcelFall(kind:.star, x:0.65, end:1.9, flight:1.25, sway:0.03),
                    ParcelFall(kind:.umbrella, x:0.15, end:2.8, flight:1.65, sway:0.025)
                ]
                r.possible = r.drops.reduce(0) { $0 + $1.value }
            }
            if mode == .buildSnow { town.round?.snow.formed = 2 }
        }

        func update(_ elapsed: Double, width: Double) {
            let local = elapsed - start
            town.span = width
            town.clock = elapsed
            switch mode {
            case .parade: town.age = 3 + local * 1.35
            case .midnight: town.age = 13.3 + local * 1.45
            case .reunion: town.age = 5 + local
            default: town.age = local
            }
            guard let game = town.round else { return }
            // Sample the real game physics at short intervals even at low refresh
            // rates. Play the last snowball and three accessories in time lapse.
            let target = mode == .buildSnow ? min(9.6, local * 2.55) : local
            while game.time < target && game.result == nil {
                var cursor = CGPoint.zero
                if mode == .rescue {
                    if let d = game.rescue.drops.first(where: { $0.caught == nil }) {
                        let u = ease((game.time - d.end + 0.8) / 0.52)
                        cursor.x = width * (game.rescue.sled + (d.x - game.rescue.sled) * u)
                    } else { cursor.x = width * game.rescue.sled }
                } else {
                    let h = game.snow
                    if h.dropAt == nil && h.dressedAt == nil && abs(h.dx(game.time, width) - h.target) < 1.5 {
                        game.drop(width)
                    }
                }
                game.advance(min(1.0/90, target - game.time), cursor, width)
            }
        }
    }

    static let duration = 25.0
    let firstLaunch: Bool
    init(firstLaunch: Bool) { self.firstLaunch = firstLaunch }

    let clips = [Clip(.home, 0), Clip(.parade, 3), Clip(.midnight, 7),
                 Clip(.rescue, 11), Clip(.buildSnow, 14), Clip(.reunion, 18)]
    private(set) var elapsed = 0.0
    var current: Clip { clips.last { elapsed >= $0.start }! }
    var homeMix: Double { ease(elapsed - (Self.duration - 1)) }
    func opacity(_ index: Int) -> Double {
        let enter = index == 0 ? 1 : ease((elapsed - clips[index].start) / 0.5)
        let leave = index+1 == clips.count ? homeMix : ease((elapsed - clips[index+1].start) / 0.5)
        return enter * (1 - leave)
    }

    func advance(_ dt: Double, width: Double) {
        elapsed += dt
        for i in clips.indices where opacity(i) > 0 { clips[i].update(elapsed, width:width) }
    }

    var label: String {
        switch current.mode {
        case .home: return "欢迎来到冬日小镇"
        case .parade: return "\(Friend.selectable.count) 位伙伴，随心搭配"
        case .midnight: return "\(Show.encores.count) 个惊喜彩蛋，随时点播"
        case .reunion: return "喜欢的场景，还可以常驻"
        default: return "🎮 \(Show.games.count) 款小游戏 · \(current.mode.title)"
        }
    }

    var labelOpacity: Double {
        let start = current.start
        // Leave the last four seconds of the reunion free of text.
        let end = clips.first { $0.start > start }?.start ?? Self.duration - 4
        return ease((elapsed-start)/0.45) * ease((end-elapsed)/0.5)
    }

    func labelY(_ width: Double) -> Double {
        switch current.mode {
        case .home: return -94
        case .reunion: return -max(96, width * 0.20 + 18)
        case .rescue where width < 460: return -214 // Clear the incoming parachute.
        default: return -149
        }
    }
}

extension Story {
    func startOpening(firstLaunch:Bool = false) {
        guard show == .home, shown, !paused else { return }
        openingHint = 0
        activities.cancel()
        opening = OpeningShow(firstLaunch:firstLaunch)
        opening?.advance(0, width:span)
    }

    func dismissOpening() {
        opening = nil
        openingHint = 0
    }
}

extension Scene {
    func openingCaption(_ text:String, _ x:Double, _ y:Double, _ time:Double) {
        c.scope {
            c.move(x,y)
            let width = ink(text,0,15,0xfff4d2,true)
            // Keep the highlights moving continuously across scene changes.
            a = time*tau/12
            for side in [-1.0, 1.0] {
                let edge = side * (width/2 + 13)
                glint(edge,0,6,side)
                glint(edge+side*7,-5,3,side+2)
            }
        }
    }

    func drawOpening(_ ctx: CGContext, _ host: Story, _ intro: OpeningShow, _ top: Double) {
        for i in intro.clips.indices {
            let opacity = intro.opacity(i)
            guard opacity > 0 else { continue }
            let clip = intro.clips[i], town = clip.town
            town.span = host.span
            ctx.scope {
                ctx.setAlpha(opacity)
                if opacity < 1 { ctx.beginTransparencyLayer(auxiliaryInfo:nil) }
                if clip.mode == .home {
                    c=ctx; t=town.clock; a=t*tau/12
                    lamps=true; nightSnow=true; depth=1; flakes=true
                    trail(town,preview:false)
                    let wave = ease(t/0.45) * (0.78 + 0.22*sin(t*10))
                    bipedStride(true,town.span/2,1,55,1,0,0,wave:wave,time:t)
                    c=nil
                } else {
                    drawTown(ctx,town,top,preview:false,demo:true)
                }
                if opacity < 1 { ctx.endTransparencyLayer() }
            }
        }
        c=ctx
        fadeIn(intro.labelOpacity) {
            openingCaption(intro.label,host.span/2,intro.labelY(host.span),intro.elapsed)
        }
        c=nil
    }
}
