import Foundation
import CoreGraphics

extension Walk {
    static func postalTrain(_ lane:Lane,_ time:Double) -> Walk {
        let u=time.truncatingRemainder(dividingBy:13)
        let outward=ease(u/4), back=ease((u-8.5)/3)
        let run=lane.width*0.55
        let returning=u>=8.5
        let progress=returning ? (u-8.5)/3 : u/4
        return .train(at:lane.x(0.18)+run*(outward-back),from:returning ? -1:1,
                      distance:(2*floor(time/13)+outward+back)*run,
                      speed:max(0,4*progress*(1-progress)),turn:(u-(returning ? 11.55:6.8))/1.4)
    }
    static func partyTrain(_ width:Double,_ time:Double) -> Walk {
        let arrival=ease(time/5), departure=ease((time-15)/4.8)
        return .train(at:width*(0.074+0.052*(arrival-departure)),from:1,
                      distance:width*0.052*(arrival+departure),speed:0,turn:(time-12.6)/1.8)
    }
}

extension Scene {
    func together(_ scene:Duet,_ s:Story) {
        let lane=s.lane(shared:true)
        let h=min(s.visitorSize,lane.width/6.2)
        let u=s.journey.truncatingRemainder(dividingBy:13)
        let left=lane.x(0.18),right=lane.x(0.8)
        let swap=s.hasScenery && s.buildingX<s.span/2
        if scene == .sleigh {
            let cycle=s.journey.truncatingRemainder(dividingBy:35)
            let beat:SantaBeat
            if cycle<7 {beat=SantaBeat(cycle,.feed)}
            else if cycle<16 {beat=SantaBeat(cycle-7,.sled)}
            else if cycle<26 {beat=SantaBeat(cycle-16,.sled)}
            else {beat=SantaBeat(cycle-26,.fly)}
            santa(s,lane,h,beat:beat)
            return
        }
        c.scope {
            if swap {c.move(lane.left+lane.right,0);c.scaleBy(x:-1,y:1)}
            switch scene {
            case .letters,.postalTrain:
                let trainRide=scene == .postalTrain
                let route=Walk.postalTrain(lane,s.journey)
                let x=trainRide ? route.x:lane.x(0.67)
                if trainRide {train(route,h)}
                else {sprite(u>5.95 && u<10 ? .reading:.waving,x,1,h)}
                let fly=ease((u-1.5)/4.3)-ease((u-7)/4.8)
                let target=x+(trainRide ? 0.67:0.96)*h
                let bx=(lane.right-h*0.9-target)*(1-fly)+target
                let by = -h*(0.38+0.64*sin(fly*Double.pi)+fly*(trainRide ? 0.68:0.19))
                bird(bx,by,h*0.74,u<6.8 ? -1:1,true,mail:u<5.65)
                if u>=5.65 && u<6.65 {
                    let v=ease(u-5.65)
                    let handX=x+(trainRide ? 0.15:0.25)*h
                    let start=bx-0.46*h
                    fadeIn(1-ease((v-0.6)/0.4)) {
                        envelope(start+(handX-start)*v,by-h*0.31*(1-v)+v*(-by-h*0.66),0.42*h)
                    }
                }
            case .snowPlay:
                let advance=limit(u/4)*5
                let push=phase(advance)
                let retreat=Hop(max(2,Int(ceil(lane.width*0.25/(1.4*h)))),(u-8)/4.32)
                let x=left+lane.width*0.25*((floor(advance)+ease(push/0.8))/5-retreat.progress)
                shade(x,h*0.28)
                if u<4 {pushBall(x,h,1,push,u/4)}
                else if u>8 && u<12.32 {boundAcross(retreat,x,1-retreat.arc*h*0.26,h,-1,true)}
                else {rabbitPose(.bunny,x,1,h,u>8 && u<12.5 ? -1:1)}
                let px=right+(x+1.25*h-right)*(ease((u-2)/3.2)-ease((u-7)/5.6))
                if u<5.1 || u>12.4 {
                    roll(x+0.61*h,h*0.25*(u>12.4 ? ease((u-12.4)/0.6):1),x-left)
                }
                let skating=ease((u-2)/0.45)*(1-ease((u-5.8)/0.5))
                penguinTravel(px,1,h,u>7 ? 1:-1,abs(px-right),motionWeight(u,2,12.6),skating,u)
                powder(px-0.43*h,0,h,u-5.1,-1)
            case .pinecone:
                let k=ease((u-1.8)/3.4)-ease((u-5.65)/3.6)
                let back=u>9.55
                let hop=Hop(3,(u-(back ? 9.55:0))/1.8)
                let x=left+min(0.16*lane.width,4*h)*(back ? 1-hop.progress:hop.progress)
                let pose:Sprite=u>1.8 && u<9.25 ? .alert:.nibble
                shade(x,h*0.28)
                if hop.beat>0 && hop.beat<1 {boundAcross(hop,x,1-h*0.21*hop.arc,h,back ? -1:1,false)}
                else {squirrelPose(pose,x,1,h,back && u<11.4 ? -1:1)}
                kitten(right,h,u,-1,bell:false,tap:5.36)
                if u>1.8 && u<9.25 {
                    let dist=k*(right-x-1.0*h)
                    sprite(.cone,x+h*0.38+dist,-h*0.2*abs(sin(k*3*Double.pi)),h*0.28,dist/h*6)
                }
            case .stowaway:
                let bag=right-1.02*h
                let hop=Hop(7,(u-0.4)/4.7)
                let x=left+(bag-left)*hop.progress
                let foot = -h*(0.19*hop.arc+ease((u-4.48)/0.5)*0.54)
                let travel=ease((u-7)/5.9)
                let sx=right-(right-left)*travel
                if u<6.85 {
                    sprite(.waving,right,1,h,0,-1)
                    if u<5.95 {
                        let joints=CookiePose(arms:-0.64+hop.arc,legs:0.83-hop.arc*0.49)
                        articulatedCookie(Walk(x:x),h*0.6,foot+h*0.52*ease((u-5.1)/0.84),joints)
                    }
                    sprite(.sack,bag,1,0.67*h)
                } else {
                    bipedStride(true,sx,1,h,-1,right-sx,motionWeight(u,7,12.9),carry:1,time:u)
                    sprite(.sack,sx+h*0.38,-h*0.19,h*0.57,0,-1)
                    if u>8 && u<11 {
                        let peek=sin((u-8)/3*Double.pi)
                        sprite(.cookie,sx+h*0.32,-0.62*h,h*0.34*peek)
                    }
                }
            case .bunnyRide:
                let p=ease(u/6.3)-ease((u-6.6)/6.3)
                let x=left+(right-left)*p
                let dir=u<6.45 ? 1.0 : -1.0
                team(x,h,dir,(x-left)*dir,4*p*(1-p),0,0,.bunny)
            case .sleigh:break
            }
        }
    }
    func parade(_ s:Story, time z:Double) {
        let w=s.span
        let h=min(59,s.opts.size*1.14,w/17.5)
        train(.partyTrain(w,z),h*0.95)
        let tree=w*0.925
        sprite(.evergreen,tree,1,h*1.44)
        let climb=0.45*ease((z-3.5)/0.52)+0.55*ease((z-5.86)/0.52)
        if z<3.4 {quietSquirrel(tree-h*0.57,h,1,z)}
        else {climbingSquirrel(tree-h*(0.57-0.17*climb),1-h*0.72*climb,h,1,climb,
                               motionWeight(z,3.5,4.02)+motionWeight(z,5.86,6.38))}
        if z>6.8 {
            figure(.star,tree,-h*1.34,h*0.3*ease((z-6.8)/0.5))
            if lamps {glint(tree,-1.5*h,0.19*h,2.1)}
        }
        // The two friends move together, with a clear gap even on a narrow Dock.
        let slide=ease((z-0.78)/3.48)-ease((z-7)/3.3)+ease((z-13.1)/3.24)
        let px=w*(0.39-0.082*slide)
        let returning=z>=7 && z<13.1,begin=z<7 ? 0.78:z<13.1 ? 7.0:13.1
        let duration=z<7 ? 3.48:z<13.1 ? 3.3:3.24,elapsed=z-begin
        let glide=ease((elapsed-0.35)/0.45)*(1-ease((elapsed-duration+0.6)/0.5))
        penguinTravel(px,1,h*0.87,returning ? 1:-1,w*0.082*ease(elapsed/duration),
                      motionWeight(elapsed,0,duration),glide,z)
        let track=Hop(4,(z-0.78)/3.48)
        let back=Hop(4,(z-7)/3.3)
        let again=Hop(4,(z-13.1)/3.24)
        let hop=z<7 ? track:z<13.1 ? back:again
        let rx=w*(0.491-0.082*(track.progress-back.progress+again.progress))
        let face=z>=7 && z<11 ? 1.0:-1.0
        if hop.beat>0 && hop.beat<1 {boundAcross(hop,rx,1-h*0.20*hop.arc,h*0.85,face,true)}
        else {rabbitPose(.bunny,rx,1,h*0.85,face)}
        bird(w*(0.217+0.025*sin(z*0.7)),-h*(0.64+0.10*sin(2*z)),h*0.62,cos(z*0.7)>0 ? 1:-1,true,mail:true)
        figure(.parcel,w*0.238,1,0.45*h)
        kitten(w*0.768,h,z,-1)
        let beat=phase(z/2.45)*2.45
        let clap=Hop(2,beat/1.42)
        let joints=CookiePose(arms:-0.77+clap.arc*1.22,legs:0.9-clap.arc*0.72,
                              balance:ease((beat-1.4)/0.2)*(1-ease((beat-1.83)/0.32)))
        cookie(Walk(x:w*0.65,lift:clap.arc*0.2*h,joints:joints),0.78*h)
        let k=ease((z-1)/17.7)
        let deerX=w*(0.35+0.48*k)
        let altitude=1.18+0.09*sin(2*z)
        team(deerX,h,1,deerX,1,altitude,altitude, nil)

    }
}
