import Foundation
import CoreGraphics

struct SmartOpacity: Codable, Equatable {
    var enabled = true
    var amount = 0.80
    var restoreOnInteraction = true
    var fadeMagnifiedIcons = true

    func target(overlap: Bool, interacting: Bool) -> Double {
        guard enabled, overlap, !(restoreOnInteraction && interacting) else { return 1 }
        return amount
    }

    // Ignore edge contact and slivers from rounded window corners.
    static func overlaps(_ scene: CGRect, windows: [CGRect]) -> Bool {
        windows.contains { frame in
            let contact = frame.intersection(scene)
            return !contact.isNull && contact.width >= min(32, scene.width * 0.25) && contact.height >= 4
        }
    }
}

// A reversal starts at the last rendered alpha, even halfway through a fade.
struct OpacityFade {
    static let sceneDuration=0.44
    private var start:Double, target:Double
    private var elapsed=0.0
    private(set) var value:Double
    var moving:Bool {value != target}

    init(_ initial:Double) {
        start=initial;target=initial;value=initial
    }

    mutating func advance(to next:Double,dt:Double,duration:Double) {
        if target != next {
            start=value;target=next;elapsed=0
        }
        guard moving,dt>0 else {return}
        // A stalled display link must not skip the beginning of a new fade.
        elapsed+=min(dt,1.0/15)
        value=elapsed>=duration ? target:start+(target-start)*ease(elapsed/duration)
    }
}

extension Story {
    var allowsSmartOpacity: Bool {
        opts.smartOpacity.enabled && onStage == .home && opening == nil && activities.episode == nil
    }

    // Use the inhabited strip, not the screen-wide transparent drawing panel.
    func overlapsWindow(at placement: DockPlacement, windows: [CGRect]) -> Bool {
        guard !windows.isEmpty else { return false }
        if terrain == .local {
            for friend in [hero,second].compactMap({$0}) {
                let q = habitatFrame(friend,other:friend == second)
                let shelf = box(placement.left+q.home-q.h*1.4,placement.baseline,q.h*2.8,q.h)
                if SmartOpacity.overlaps(shelf,windows:windows) { return true }
            }
            return false
        }
        let height = max(visitorSize, hasScenery ? placeSize : 0)
        return SmartOpacity.overlaps(box(placement.left,placement.baseline,placement.width,height),windows:windows)
    }
}
