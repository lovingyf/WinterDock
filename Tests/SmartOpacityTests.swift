import Foundation
import CoreGraphics

extension Checks {
    static func smartOpacityChecks(_ legacy:Preferences) {
        precondition(legacy.smartOpacity == SmartOpacity())
        let s=Story(legacy)
        s.changed={ [weak s] old in s?.optionsChanged(old) }
        let placement=DockPlacement(left:-1200,right:-400,baseline:88)
        let covered=box(-1400,90,1440,860)
        s.span=placement.width
        s.opts.scenery.local=false
        precondition(s.overlapsWindow(at:placement,windows:[covered]))
        precondition(!s.overlapsWindow(at:placement,windows:[box(-1200,200,800,400),box(10,90,900,400)]))
        precondition(!s.overlapsWindow(at:placement,windows:[box(-403,90,600,400)]))
        precondition(s.overlapsWindow(at:placement,windows:[box(-900,100,500,400)]))
        s.opts.scenery.local=true
        precondition(s.overlapsWindow(at:placement,windows:[covered]))
        precondition(!s.overlapsWindow(at:placement,windows:[box(-850,90,100,500)]))

        let config=s.opts.smartOpacity
        precondition(config.enabled && config.fadeMagnifiedIcons && config.restoreOnInteraction)
        precondition(config.target(overlap:true,interacting:false)==0.8)
        precondition(config.target(overlap:false,interacting:false)==1)
        precondition(config.target(overlap:true,interacting:true)==1)
        var previous=legacy
        previous.smartOpacity.amount=0.6
        precondition(Story(previous).opts.smartOpacity.amount==0.6)
        for fps in [15,30,60,120] {
            var fade=OpacityFade(1)
            let dt=1/Double(fps)
            for frame in 1...fps {
                let prior=fade.value
                fade.advance(to:0.6,dt:dt,duration:OpacityFade.sceneDuration)
                precondition(fade.value>=0.6 && fade.value<=prior)
                if frame==1 {precondition(fade.value>0.97 && fade.value<1)}
                if frame==fps/5 {precondition((0.82...0.84).contains(fade.value))}
                if Double(frame)*dt<0.44 {precondition(fade.moving)}
            }
            precondition(fade.value==0.6 && !fade.moving)
            for _ in 0..<fps/5 {fade.advance(to:1,dt:dt,duration:OpacityFade.sceneDuration)}
            let halfway=fade.value
            fade.advance(to:0.6,dt:0,duration:OpacityFade.sceneDuration)
            precondition(fade.value==halfway && halfway>0.75 && halfway<0.8)
            fade.advance(to:0.6,dt:0.18,duration:OpacityFade.sceneDuration)
            precondition(fade.value<halfway && halfway-fade.value<0.02)
        }
        s.opts.smartOpacity.amount=0.35
        s.opts.smartOpacity.restoreOnInteraction=false
        s.opts.smartOpacity.fadeMagnifiedIcons=false
        precondition(s.opts.smartOpacity.target(overlap:true,interacting:true)==0.35)
        s.opts.smartOpacity.enabled=false
        precondition(!s.allowsSmartOpacity && s.opts.smartOpacity.target(overlap:true,interacting:false)==1)
        let data=try! JSONEncoder().encode(s.opts)
        let saved=try! JSONDecoder().decode(Preferences.self,from:data)
        precondition(saved==s.opts)
        s.opts.smartOpacity=SmartOpacity()
        precondition(s.opts.scenery.calibratedSpan==823 && s.opts.width==1.1 && s.allowsSmartOpacity)
        s.opts.smartOpacity.amount=0.45
        s.opts.restoreAlignment()
        precondition(s.opts.scenery.calibratedSpan==nil && s.opts.width==1 && s.opts.inset==2 && s.opts.offset==0)
        precondition(s.opts.smartOpacity.amount==0.45)
        s.startOpening()
        precondition(!s.allowsSmartOpacity)
        s.dismissOpening()
        s.go(.runner)
        precondition(!s.allowsSmartOpacity)
        s.go(.home)
        s.opts.scenery.local=false
        s.playTown(.tale(.bite),preview:true)
        precondition(!s.allowsSmartOpacity)
        s.opts.smartOpacity.amount=0.75
        precondition(s.activities.episode != nil)
        s.finishTown()
        precondition(s.allowsSmartOpacity)
        s.opts.resident = .parade
        precondition(!s.allowsSmartOpacity)
        print("PASS: smart opacity, settings migration, displays, local shelves, fades, interaction and independent resets")
    }
}
