import CoreGraphics
import Foundation

// Phase follows travelled distance, not the wall clock. During stance the local
// foot retreats by exactly the body's advance, so its world position is planted.
struct HabitatFootfall {
    let x: Double, lift: Double, planted: Bool
    init(_ distance: Double, stride: Double, offset: Double = 0) {
        let u=phase(distance/stride+offset), stance=0.64
        planted=u<stance
        if planted {x=stride*(stance/2-u);lift=0}
        else {
            let v=(u-stance)/(1-stance)
            x=stride*stance*(ease(v)-0.5)-stride*(1-stance)*v*(1-v)*(1-2*v)
            lift=stride*0.28*pow(sin(.pi*v),1.25)
        }
    }
}
func motionWeight(_ time:Double,_ start:Double,_ end:Double)->Double {
    ease((time-start)/0.28)*(1-ease((time-end+0.28)/0.28))
}
// A joint between two planted endpoints. Lengths may extend slightly for the
// painted fur overlap; the knee still bends instead of scaling the entire actor.
func limbJoint(_ root:CGPoint,_ toe:CGPoint,_ upper:Double,_ lower:Double,_ bend:Double)->CGPoint {
    let dx=toe.x-root.x,dy=toe.y-root.y,d=max(0.001,hypot(dx,dy))
    let along=(upper*upper-lower*lower+d*d)/(2*d)
    let side=sqrt(max(0,upper*upper-along*along))*bend
    return point(root.x+dx/d*along-dy/d*side,root.y+dy/d*along+dx/d*side)
}

extension Scene {
    // Rig coordinates are percentages of the source cell. Only painted pieces
    // are transformed; the atlas, original texture and palette remain unchanged.
    func paintedPiece(_ img:CGImage,_ outline:[(Double,Double)],_ pivot:CGPoint = .zero,_ angle:Double=0) {
        c.scope {
            c.pivot(pivot.x,pivot.y,angle)
            c.addPath(polygon(outline));c.clip();c.paint(img,box(0,0,100,100))
        }
    }
    func paintedBone(_ img:CGImage,_ outline:[(Double,Double)],_ root:CGPoint,_ tip:CGPoint,_ toRoot:CGPoint,_ toTip:CGPoint) {
        let length=max(0.001,hypot(tip.x-root.x,tip.y-root.y))
        c.scope {
            c.move(toRoot.x,toRoot.y)
            c.rotate(by:atan2(toTip.y-toRoot.y,toTip.x-toRoot.x))
            c.scaleBy(x:hypot(toTip.x-toRoot.x,toTip.y-toRoot.y)/length,y:1)
            c.rotate(by:-atan2(tip.y-root.y,tip.x-root.x));c.move(-root.x,-root.y)
            paintedPiece(img,outline)
        }
    }
    func texturedLimb(_ img:CGImage,_ hip:CGPoint,_ knee:CGPoint,_ ankle:CGPoint,
                      _ sourceHip:CGPoint,_ sourceKnee:CGPoint,_ sourceAnkle:CGPoint,
                      _ width:Double,_ tint:Int,_ near:Bool) {
        for (a,b,sa,sb,w) in [(hip,knee,sourceHip,sourceKnee,width),(knee,ankle,sourceKnee,sourceAnkle,width*0.74)] {
            c.scope {
                let line=CGMutablePath();line.move(to:a);line.addLine(to:b)
                c.addPath(line.copy(strokingWithWidth:w,lineCap:.round,lineJoin:.round,miterLimit:1));c.clip()
                c.setFillColor(color(tint));c.fill(box(-100,-100,300,300))
                paintedBone(img,[(0,0),(100,0),(100,100),(0,100)],sa,sb,a,b)
                if !near {c.setFillColor(color(0x5b3422,0.12));c.fill(box(-100,-100,300,300))}
            }
        }
    }
    func paintedFoot(_ img:CGImage,_ outline:[(Double,Double)],_ center:CGPoint,_ toe:CGPoint,_ angle:Double,_ near:Bool) {
        let bottom=outline.map {($0.0-center.x)*sin(angle)+($0.1-center.y)*cos(angle)}.max()!
        c.scope {
            c.move(toe.x,toe.y-bottom);c.rotate(by:angle);c.move(-center.x,-center.y)
            let mask=CGMutablePath()
            let first=outline[0],last=outline[outline.count-1]
            mask.move(to:point((last.0+first.0)/2,(last.1+first.1)/2))
            for i in outline.indices {
                let a=outline[i],b=outline[(i+1)%outline.count]
                mask.addQuadCurve(to:point((a.0+b.0)/2,(a.1+b.1)/2),control:point(a.0,a.1))
            }
            mask.closeSubpath();c.addPath(mask);c.clip();c.paint(img,box(0,0,100,100))
            if !near {c.setFillColor(color(0x503020,0.12));c.fill(box(0,0,100,100))}
        }
    }
    func rigSpace(_ img:CGImage,_ x:Double,_ y:Double,_ h:Double,_ dir:Double,_ draw:()->Void) {
        c.scope {
            c.move(x,y);c.scaleBy(x:dir*h*Double(img.width)/Double(img.height)/100,y:h/100)
            c.move(-50,-99);draw()
        }
    }

    func catStride(_ x:Double,_ y:Double,_ h:Double,_ d:Double,_ distance:Double,_ weight:Double,
                   lower:Double=0,reach:Double=0,time:Double=0) {
        let img=dailyArt[DailySprite.catWalk.rawValue]
        let travel=distance*100/(h*Double(img.width)/Double(img.height))
        let cycle=travel/32, bob = -0.75*weight*cos(tau*cycle*2)+lower*13
        rigSpace(img,x,y,h,d) {
            func leg(_ front:Bool,_ near:Bool,_ offset:Double) {
                let leg=CatLegPose(travel:travel,front:front,near:near,weight:weight,bob:bob,reach:reach)
                let root=front ? point(65,61):point(26,58)
                let knee=front ? point(74,82):point(14,79)
                let ankle=front ? point(85,93):point(9,92)
                let upper:[(Double,Double)]=front ? [(59,57),(73,59),(84,81),(80,88),(67,85),(59,71)]:[(17,54),(34,57),(32,73),(23,86),(9,85),(7,75)]
                let lower:[(Double,Double)]=front ? [(68,77),(81,78),(96,91),(92,98),(79,98),(69,89)]:[(7,76),(22,78),(19,94),(11,98),(1,94),(1,85)]
                c.scope {
                    if !near {c.setAlpha(0.80)}
                    c.clip(to:box(-100,-100,300,leg.toe.y+100))
                    paintedBone(img,upper,root,knee,leg.hip,leg.knee)
                    paintedBone(img,lower,knee,ankle,leg.knee,leg.ankle)
                }
                let paw:[(Double,Double)]=front ? [(77,87),(87,88),(96,90),(100,96),(96,100),(80,100),(76,96)]:[(2,87),(10,86),(17,90),(18,96),(14,100),(3,100),(0,95)]
                paintedFoot(img,paw,front ? point(87,95):point(9,95),leg.toe,0,near)
            }
            leg(false,false,0.5);leg(true,false,0.75)
            // Tail leads the balance and settles with a different rhythm to the head.
            c.scope {c.move(0,bob)
                paintedPiece(img,[(0,0),(39,0),(39,30),(24,42),(26,54),(13,57),(0,43)],point(20,49),0.12*sin(tau*cycle-0.5)*weight+0.045*sin(time*1.4)-0.17*lower)
                c.scope {c.addEllipse(in:box(8,35,70,43));c.clip();c.paint(img,box(0,0,100,100))}
            }
            leg(false,true,0);leg(true,true,0.25)
            c.scope {c.move(0,bob)
                paintedPiece(img,[(48,0),(100,0),(100,58),(86,62),(68,60),(55,52),(51,41)],point(65,51),-0.035*weight*sin(tau*cycle)+0.12*lower-0.10*reach)
            }
        }
    }

    func bipedStride(_ santa:Bool,_ x:Double,_ y:Double,_ h:Double,_ d:Double,_ distance:Double,
                     _ weight:Double,lower:Double=0,carry:Double=0,wave:Double=0,time:Double=0) {
        let img=dailyArt[(santa ? DailySprite.santaWalk:.bearWalk).rawValue]
        let travel=distance*100/(h*Double(img.width)/Double(img.height))
        let stride=santa ? 39.0:46.0,cycle=travel/stride
        let bob = -1.4*weight*cos(2*tau*cycle)+lower*18.5-0.5*sin(time*1.4)*(1-weight)
        rigSpace(img,x,y,h,d) {
            func leg(_ near:Bool) {
                let foot=HabitatFootfall(travel,stride:stride,offset:near ? 0:0.5)
                let root=near ? point(63,76):point(35,76)
                let knee=near ? point(72,85):point(22,85)
                let toe=near ? point(83,94):point(24,96)
                let hip=point(root.x,min(90,root.y+bob))
                let end=point((near ? 62.0:37.0)+foot.x*weight+(near ? 6:-3)*lower,96-foot.lift*weight)
                let joint=limbJoint(hip,point(end.x,end.y-5),13,12,-1)
                texturedLimb(img,hip,joint,point(end.x,end.y-5),root,knee,toe,santa ? 17:20,santa ? 0xa42d22:0xba8245,near)
                let footPath:[(Double,Double)]=santa ? [(65,85),(73,79),(81,80),(92,77),(100,80),(99,88),(85,97),(76,100),(66,95)]:[(69,86),(82,81),(94,80),(100,83),(100,90),(87,98),(77,100),(69,96)]
                paintedFoot(img,footPath,point(84,91),point(end.x,100-foot.lift*weight),santa ? 0.55:0.48,near)

            }
            leg(false);leg(true)
            c.scope {
                c.move(0,bob)
                let swing=0.42*sin(tau*cycle)*weight*(1-carry)
                if santa {
                    paintedPiece(img,[(76,38),(100,38),(100,68),(77,68)],point(77,49),swing*0.6-0.35*carry)
                    paintedPiece(img,[(24,38),(46,34),(71,43),(80,55),(77,69),(85,77),(79,84),(17,84),(9,73),(23,63)])
                    paintedPiece(img,[(0,36),(29,35),(45,48),(40,61),(34,72),(12,75),(0,65)],point(29,46),-swing-0.76*carry-0.85*wave)
                    paintedPiece(img,[(0,0),(100,0),(100,39),(82,46),(79,51),(61,43),(47,36),(23,38),(0,37)],point(60,37),0.025*sin(tau*cycle)*weight-0.035*lower+0.025*sin(time*1.4)*(1-weight))
                } else {
                    paintedPiece(img,[(70,42),(100,42),(100,62),(77,62)],point(76,51),swing*0.8-0.2*carry)
                    let arm:[(Double,Double)]=[(33,48),(53,48),(71,55),(80,63),(80,70),(66,73),(43,66),(32,57)]
                    c.scope {
                        c.addEllipse(in:box(31,44,49,37));c.clip()
                        c.paint(img,box(-16,-192,134,336))
                    }
                    c.scope {
                        c.addRect(box(0,0,100,100));c.addPath(polygon(arm));c.clip(using:.evenOdd)
                        paintedPiece(img,[(0,43),(42,41),(69,46),(82,63),(80,74),(67,81),(44,81),(24,76),(21,66),(0,72)])
                    }
                    c.scope {
                        c.pivot(42,53,-swing-0.5*carry-1.15*wave)
                        let mask=CGMutablePath();mask.move(to:point(42,56));mask.addLine(to:point(69,63))
                        c.addPath(mask.copy(strokingWithWidth:18,lineCap:.round,lineJoin:.round,miterLimit:1));c.clip()
                        c.paint(img,box(0,0,100,100))
                    }
                    paintedPiece(img,[(0,0),(100,0),(100,42),(80,47),(55,47),(34,44),(15,34),(0,32)],point(60,43),0.028*sin(tau*cycle-0.3)*weight-0.04*lower+0.025*sin(time*1.4)*(1-weight))
                }
            }

        }
    }

    // Quiet does not mean frozen. The torso breathes independently from the
    // head, and a tail/hand/ear can settle without moving the feet or cushion.
    func resting(_ key:DailySprite,_ x:Double,_ y:Double,_ h:Double,_ d:Double,_ time:Double,
                 attention:Double=0) {
        let img=dailyArt[key.rawValue]
        let head:[(Double,Double)],pivot:CGPoint
        switch key {
        case .catSleep:head=[(39,0),(100,0),(100,74),(80,79),(57,71),(43,57)];pivot=point(62,68)
        case .catCrouch:head=[(49,0),(100,0),(100,79),(81,83),(58,69)];pivot=point(65,68)
        case .catStretch:head=[(40,32),(100,32),(100,79),(77,87),(58,79),(43,60)];pivot=point(62,74)
        case .deerSleep,.deerRest:head=[(6,0),(100,0),(100,76),(81,83),(65,67),(48,47),(8,39)];pivot=point(65,65)
        case .santaSeat:head=[(0,0),(100,0),(100,49),(75,54),(45,43),(16,35),(0,35)];pivot=point(61,43)
        case .bearSeat:head=[(0,0),(100,0),(100,43),(81,49),(48,46),(19,33),(0,32)];pivot=point(60,44)
        case .gingerSeat:head=[(0,0),(100,0),(100,39),(80,47),(54,47),(30,41),(0,36)];pivot=point(61,42)
        case .penguinSeat:head=[(0,0),(95,0),(95,43),(75,47),(41,43),(11,39),(0,30)];pivot=point(52,39)
        default:daily(key,x,y,h,d);return
        }
        let breath=sin(time*1.45),lookTime=phase(time/11)*11
        let look=ease((lookTime-1)/1.3)*(1-ease((lookTime-4)/1.5))
        let asleep=[DailySprite.catSleep,.deerSleep].contains(key)
        let headAngle=(asleep ? 0.028:0.043)*breath+(asleep ? 0.025:0.095)*look-0.16*attention
        var limb:[(Double,Double)]=[],root=CGPoint.zero,limbAngle=0.0
        switch key {
        case .santaSeat:
            limb=[(25,53),(48,54),(68,63),(68,75),(46,77),(28,68)];root=point(34,59)
            limbAngle = -0.18*attention+0.05*sin(time*0.9)
        case .bearSeat:
            limb=[(27,51),(49,51),(70,62),(68,73),(43,74),(29,65)];root=point(36,55)
            limbAngle = -0.16*attention+0.055*sin(time*0.95)
        case .gingerSeat:
            limb=[(0,44),(29,44),(35,58),(29,75),(0,75)];root=point(27,48)
            limbAngle=0.18*attention+0.10*sin(time*1.0)
        case .penguinSeat:
            limb=[(33,47),(100,47),(100,60),(77,65),(56,59),(33,55)];root=point(40,50)
            limbAngle = -0.08*attention+0.04*sin(time*0.8)
        case .catSleep:
            limb=[(0,73),(40,76),(50,88),(42,100),(0,100)];root=point(20,86)
            limbAngle=0.075*sin(time*0.85)
        case .catCrouch:
            limb=[(0,0),(30,0),(36,19),(27,43),(0,43)];root=point(25,37)
            limbAngle=0.13*sin(time*0.9)
        case .catStretch:
            limb=[(0,0),(25,0),(29,29),(22,50),(0,50)];root=point(18,45)
            limbAngle=0.10*sin(time*0.9)
        default:break
        }
        rigSpace(img,x,y,h,d) {
            c.scope {
                c.move(0,99);c.scaleBy(x:1+0.004*breath,y:1+0.022*breath);c.move(0,-99)
                // Subtract the union once; overlapping head/limb masks must not
                // turn a cut-out back into body pixels through even-odd filling.
                c.addRect(box(-1,-1,102,102));c.addPath(polygon(head));c.clip(using:.evenOdd)
                if !limb.isEmpty {c.addRect(box(-1,-1,102,102));c.addPath(polygon(limb));c.clip(using:.evenOdd)}
                c.paint(img,box(0,0,100,100))
            }
            c.scope {c.move(0,-0.55*breath);paintedPiece(img,head,pivot,headAngle)}
            if !limb.isEmpty {paintedPiece(img,limb,root,limbAngle)}
        }
    }
    func settleBiped(_ santa:Bool,_ x:Double,_ h:Double,_ d:Double,_ seated:Double,_ time:Double,
                     wave:Double=0) {
        let k=limit(seated),blend=ease((k-0.82)/0.18)
        fadeIn(1-blend) {bipedStride(santa,x,1,h,d,0,0,lower:k, wave:wave,time:time)}
        fadeIn(blend) {resting(santa ? .santaSeat:.bearSeat,x,1,h*(santa ? 0.81:0.833),d,time,attention:wave*0.25)}
    }

    func quietSquirrel(_ x:Double,_ h:Double,_ d:Double,_ time:Double,_ response:Double=0) {
        let img=image(.nibble),cycle=phase(time/15)*15
        let chew=sin(cycle*4.8)*sin(.pi*limit(cycle/6.3))*(cycle<6.3 ? 0.13:0)
        rigSpace(img,x,1,h*0.74,d) {
            let head:[(Double,Double)]=[(39,0),(100,0),(100,55),(81,63),(59,51),(42,38)]
            let paws:[(Double,Double)]=[(57,53),(100,53),(100,84),(72,85),(53,72)]
            let tail:[(Double,Double)]=[(0,0),(38,0),(48,26),(39,62),(27,74),(0,74)]
            c.scope {
                c.addRect(box(0,0,100,100));for part in [head,paws,tail] {c.addPath(polygon(part))};c.clip(using:.evenOdd)
                c.paint(img,box(0,0,100,100))
            }
            paintedPiece(img,tail,point(30,65),0.095*sin(time*0.95))
            paintedPiece(img,paws,point(63,65),chew-0.14*response)
            paintedPiece(img,head,point(68,48),-chew*0.5-0.12*response+0.025*sin(time*1.2))
        }
    }
    func quietRabbit(_ x:Double,_ h:Double,_ d:Double,_ time:Double,_ response:Double=0) {
        let img=image(.crouch)
        rigSpace(img,x,1,h*0.68,d) {
            let head:[(Double,Double)]=[(39,0),(100,0),(100,72),(80,78),(54,69),(38,43)]
            c.scope {
                c.move(0,99);c.scaleBy(x:1,y:1+0.016*sin(time*1.45));c.move(0,-99)
                c.addRect(box(0,0,100,100));c.addPath(polygon(head));c.clip(using:.evenOdd);c.paint(img,box(0,0,100,100))
            }
            let ear=phase(time/13)*13
            paintedPiece(img,head,point(62,60),0.025*sin(time*1.45)+0.075*sin(ear*3.2)*max(0,1-ear/2.8)-0.16*response)
        }
    }
}

extension Scene {
    @discardableResult func buildingHop(_ q:HabitatFrame,_ s:Story,_ rabbit:Bool)->Bool {
        guard q.phase==nil,let r=s.responseFor(q.f),r.target.object == .building,
              r.age>=0.7,r.age<5.3,s.hasScenery else {return false}
        let h=q.h,right=s.buildingX>s.span/2
        let destination=q.lane.fit(s.buildingX+(right ? -1:1)*s.placeSize*0.55,h*0.45)
        let n=3
        let back=r.age>3.6,hop=Hop(n,(r.age-(back ? 3.6:0.7))/(back ? 1.7:1.5))
        let dir=(destination>q.home ? 1.0:-1.0)*(back ? -1:1)
        if r.age>2.2 && r.age<3.6 {
            if rabbit {quietRabbit(q.x,h,dir,t,r.strength)} else {quietSquirrel(q.x,h,dir,t,r.strength)}
        } else {boundAcross(hop,q.x,1-h*0.23*hop.arc,h,dir,rabbit)}
        return true
    }
}


extension Scene {
    // Both feet keep their own contact phase; flippers counterbalance each step.
    // This rig also supplies the planted crouch before a belly slide.
    func penguinStride(_ x:Double,_ y:Double,_ h:Double,_ d:Double,_ distance:Double,
                       _ weight:Double,lower:Double=0,time:Double=0) {
        let img=image(.standing),travel=distance*100/(h*Double(img.width)/Double(img.height))
        let cycle=travel/32,bob = -1.8*weight*cos(tau*cycle*2)-4*lower
        let wing:[(Double,Double)]=[(37,48),(59,51),(61,65),(49,81),(32,85),(33,69)]
        let scarf:[(Double,Double)]=[(0,48),(32,47),(39,65),(26,86),(0,89)]
        let head:[(Double,Double)]=[(0,0),(100,0),(100,50),(80,55),(59,49),(34,47),(0,46)]
        rigSpace(img,x,y,h,d) {
            for near in [false,true] {
                let step=HabitatFootfall(travel,stride:32,offset:near ? 0:0.5)
                let toe=point((near ? 58.0:77.0)+step.x*weight-12*lower,100-step.lift*weight)
                paintedFoot(img,near ? [(39,91),(61,90),(70,94),(69,99),(41,100),(36,96)]:[(64,91),(80,89),(88,93),(89,99),(65,99)],
                            point(near ? 54:77,95),toe,-0.12*step.lift/9,near)
            }
            c.scope {
                c.move(5*lower,bob);c.pivot(64,88,0.33*lower+0.045*sin(tau*cycle)*weight)
                c.move(0,88);c.scaleBy(x:1,y:1-0.20*lower);c.move(0,-88)
                c.scope {
                    c.move(0,90);c.scaleBy(x:1,y:1-0.006*sin(time*1.7));c.move(0,-90)
                    c.clip(to:box(0,0,100,93));c.addRect(box(0,0,100,100))
                    for path in [wing,scarf,head] {c.addPath(polygon(path))}
                    c.clip(using:.evenOdd);c.paint(img,box(0,0,100,100))
                }
                paintedPiece(img,scarf,point(32,54),0.06*sin(tau*cycle-0.5)*weight+0.025*sin(time*2))
                paintedPiece(img,wing,point(49,53),-0.37*sin(tau*cycle)*weight-0.7*lower)
                paintedPiece(img,head,point(64,48),-0.20*lower-0.025*sin(tau*cycle)*weight+0.015*sin(time*1.7))
            }
        }
    }
    func penguinSlide(_ x:Double,_ y:Double,_ h:Double,_ d:Double,_ time:Double,_ effort:Double=1) {
        let img=image(.sliding)
        let near:[(Double,Double)]=[(27,65),(39,65),(61,79),(70,84),(70,92),(52,91),(30,77)]
        let far:[(Double,Double)]=[(66,78),(86,70),(98,62),(100,72),(88,84),(72,90)]
        let feet:[(Double,Double)]=[(0,38),(22,38),(28,58),(21,77),(0,79)]
        rigSpace(img,x,y,h*0.72,d) {
            c.scope {
                c.addRect(box(0,0,100,100));for p in [near,far,feet] {c.addPath(polygon(p))}
                c.clip(using:.evenOdd);c.paint(img,box(0,0,100,100))
            }
            paintedPiece(img,feet,point(24,65),0.10*sin(time*8)*effort)
            paintedPiece(img,far,point(73,82),-0.07*sin(time*8+0.8)*effort)
            paintedPiece(img,near,point(34,71),0.08*sin(time*8)*effort)
        }
    }
    func penguinTravel(_ x:Double,_ y:Double,_ h:Double,_ d:Double,_ distance:Double,
                       _ weight:Double,_ slide:Double,_ time:Double) {
        // One silhouette throughout the change of support, with a compressed
        // planting pose at the cut; no transparent duplicate of the character.
        if slide<0.72 {penguinStride(x,y,h,d,distance,weight*(1-slide),lower:slide/0.72,time:time)}
        else {
            c.scope {
                c.pivot(x,y,-0.18*(1-slide)*d)
                penguinSlide(x,y,h,d,time,weight)
            }
        }
    }
    // A connected image mesh is used where fur crosses the shoulder. Adjacent
    // triangles share vertices, so reaching cannot open a cut-out in the body.
    func paintedMesh(_ img:CGImage,_ deform:(CGPoint)->CGPoint) {
        let n=8,step=100.0/Double(n)
        func triangle(_ a:CGPoint,_ b:CGPoint,_ d:CGPoint) {
            let aa=deform(a),bb=deform(b),dd=deform(d)
            let ux=b.x-a.x,uy=b.y-a.y,vx=d.x-a.x,vy=d.y-a.y,det=ux*vy-uy*vx
            let ex=bb.x-aa.x,ey=bb.y-aa.y,fx=dd.x-aa.x,fy=dd.y-aa.y
            let m11=(ex*vy-fx*uy)/det,m12=(ey*vy-fy*uy)/det
            let m21=(fx*ux-ex*vx)/det,m22=(fy*ux-ey*vx)/det
            c.scope {
                c.setShouldAntialias(false)
                c.addPath(polygon([(aa.x,aa.y),(bb.x,bb.y),(dd.x,dd.y)]));c.clip()
                c.concatenate(CGAffineTransform(a:m11,b:m12,c:m21,d:m22,
                    tx:aa.x-m11*a.x-m21*a.y,ty:aa.y-m12*a.x-m22*a.y))
                c.paint(img,box(0,0,100,100))
            }
        }
        for row in 0..<n {for col in 0..<n {
            let x=Double(col)*step,y=Double(row)*step
            triangle(point(x,y),point(x+step,y),point(x+step,y+step))
            triangle(point(x,y),point(x+step,y+step),point(x,y+step))
        }}
    }
    func climbingSquirrel(_ x:Double,_ y:Double,_ h:Double,_ d:Double,_ progress:Double,_ effort:Double) {
        let img=image(.grip),angle=sin(progress*tau*2)*0.16*effort
        rigSpace(img,x,y,h*0.80,d) {
            guard abs(angle)>0.001 else {c.paint(img,box(0,0,100,100));return}
            paintedMesh(img) {p in
                func rotation(_ pivot:CGPoint,_ angle:Double,_ weight:Double)->CGPoint {
                    let dx=p.x-pivot.x,dy=p.y-pivot.y
                    return point((dx*cos(angle)-dy*sin(angle)-dx)*weight,
                                 (dx*sin(angle)+dy*cos(angle)-dy)*weight)
                }
                let reach=ease((p.x-53)/42)*ease((p.y-80+p.x*0.72)/9)*(1-ease((p.y-54)/10))
                let tail=(1-ease((p.x-26)/21))*ease((p.y-47)/24)
                let foot=ease((p.y-70)/17)*ease((p.x-33)/10)*(1-ease((p.x-53)/13))
                let arm=rotation(point(58,47),angle,reach)
                let balance=rotation(point(41,65),-angle*0.6,tail)
                let toe=rotation(point(46,72),-angle,foot)
                return point(p.x+arm.x+balance.x+toe.x,p.y+arm.y+balance.y+toe.y)
            }
        }
    }
}


extension Scene {
    // Shared travel timing, individual body mechanics. Props stay in their own
    // scene while only the character stands, walks/hops, turns and settles.
    @discardableResult func dailyOuting(_ q:HabitatFrame,_ s:Story)->Bool {
        guard let m=q.motion else {return false}
        let h=q.h,rest=limit(m.seated),y=1-m.lift
        turningActor(q.f,q.x,y,h,m.turn,rest:rest) {
            switch q.f {
            case .santa,.express:
                let santa=q.f == .santa,size=h*(santa ? 1:0.72)
                shade(q.x,h*0.3)
                if rest>0 {settleBiped(santa,q.x,size,m.facing,rest,t)}
                else {bipedStride(santa,q.x,y,size,m.facing,m.distance,m.weight,wave:m.looking*(santa ? 0.25:0.55),time:t)}
            case .deer:
                let lying=ease((rest-0.73)/0.27)
                shade(q.x,h*0.38)
                fadeIn(lying) {resting(.deerSleep,q.x,-h*0.02,h*0.78,m.facing,t)}
                fadeIn(1-lying) {c.scope {
                    c.move(q.x,-m.lift);c.scaleBy(x:m.facing,y:1)
                    walkingDeer(size:h,walk:Walk(x:0,speed:m.weight,distance:m.distance),affection:0,
                                nod:m.looking*0.45,crouch:rest)
                }}
            case .squirrel,.rabbit:
                if let hop=m.hop {boundAcross(hop,q.x,y,h,m.facing,q.f == .rabbit)}
                else if q.f == .rabbit {quietRabbit(q.x,h,m.facing,t,m.looking)}
                else {quietSquirrel(q.x,h,m.facing,t,m.looking)}
            case .ginger:
                fadeIn(rest) {resting(.gingerSeat,q.x,1,h*0.76,m.facing,t)}
                fadeIn(1-rest) {
                    let arc=m.hop?.arc ?? 0,beat=m.hop?.beat ?? 0
                    let bend=0.15*sin(.pi*limit(beat/0.16))*(beat<0.16 ? 1:0)
                    cookie(Walk(x:q.x,facing:m.facing,lift:m.lift,
                                joints:CookiePose(arms:-0.77+1.1*arc+0.3*m.looking,legs:0.9-0.6*arc,bend:bend)),h)
                }
            case .penguin:
                shade(q.x,h*0.32)
                fadeIn(rest) {resting(.penguinSeat,q.x,1,h*0.83,m.facing,t)}
                fadeIn(1-rest) {penguinStride(q.x,y,h,m.facing,m.distance,m.weight,lower:rest*0.6,time:t)}
            case .kitten:
                shade(q.x,h*0.31)
                c.scope {
                    let foot=m.inBox ? 1-rest*(1+h*0.21):y
                    if m.inBox && rest>0.05 {c.clip(to:box(q.x-h,-h*2,h*2,h*1.68))}
                    fadeIn(rest) {resting(.catSleep,q.x,foot,h*(m.inBox ? 0.45:0.43),m.facing,t)}
                    fadeIn(1-rest) {catStride(q.x,foot,h*0.66,m.facing,m.distance,m.weight,
                                             lower:rest*0.5,reach:m.looking*0.1,time:t)}
                }
            case .robin:bird(q.x,0,h*0.65,m.facing,false,mail:false)
            }
        }
        return true
    }
}
