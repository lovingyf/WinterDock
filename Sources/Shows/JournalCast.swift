import Foundation
import CoreGraphics

extension JournalFinale {
    private func powder(_ x:Double,_ y:Double,_ start:Double) {
        let u=limit((t-start)/0.52)
        guard u>0 && u<1 else {return}
        for i in 1...24 {
            let n=Double(i)
            c.dot(x+sin(n*23)*(52+52*u),y-4*u*(1-u)*(11+44*phase(n*0.673)),
                  1+4*phase(n*0.312),0xfffefe,(1-u)*0.92)
        }
    }
    private func footprint(_ x:Double,_ y:Double,_ width:Double,_ lift:Double=0) {
        scene.spill(x,y,width,width*0.16,0x222448,0.47-0.29*limit(lift/80))
    }
    private func cheer(_ index:Int,_ x:Double,_ y:Double,_ height:Double,_ tilt:Double,_ stretch:Double=1) {
        let img=cast[index]
        c.scope {
            c.move(x,y);c.rotate(by:tilt);c.scaleBy(x:1/sqrt(stretch),y:stretch)
            c.scaleBy(x:height/Double(img.height),y:height/Double(img.height))
            let rect=box(-Double(img.width)/2,-Double(img.height)+5,Double(img.width),Double(img.height))
            if index==4 || index==1 {
                // Shoulder fixed to the chest, with independent wrist motion.
                c.move(rect.minX,rect.minY);c.scaleBy(x:rect.width/100,y:rect.height/100)
                let angle=(index==4 ? 0.22:-0.15)*sin(beat*7.5)*max(0.24,ease((10.8-t)/0.7))
                scene.paintedMesh(img) {p in
                    let weight=index==4 ? ease((43-p.x)/15)*ease((53-p.y)/19):
                        ease((p.x-72)/18)*ease((64-p.y)/19)
                    let dx=p.x-(index==4 ? 34:78),dy=p.y-50
                    return point(p.x+weight*(dx*cos(angle)-dy*sin(angle)-dx),
                                 p.y+weight*(dy*cos(angle)+dx*sin(angle)-dy))
                }
            } else {c.paint(img,rect)}
        }
    }
    private func express() {
        let u=limit((t-4.95)/2.04)
        guard u>0 else {return}
        let x = -161+395*(1-pow(1-u,2)),y=595.0
        let h=254.0,k=h/466
        footprint(x,y,161)
        c.scope {
            c.move(x-238*k,y-h+3);c.scaleBy(x:k,y:k)
            let rect=box(0,0,476,466)
            c.paint(cast[0],rect)
            for (cx,cy,r) in [(188.0,364.0,89.0),(312,402,38),(383,402,34)] {
                c.scope {
                    c.addEllipse(in:box(cx-r,cy-r,2*r,2*r));c.clip()
                    c.pivot(cx,cy,(x-234)/(k*r));c.paint(cast[0],rect)
                }
            }
        }
        for i in 0..<11 {
            let p=phase(beat*0.79+Double(i)/11)
            let prior=limit(u-p*0.42)
            let px = -161+395*(1-pow(1-prior,2))+70-23*p+6*sin(7*p+beat)
            scene.spill(px,394-110*p,13+21*p,11+22*p,0xfff8ec,0.44*(1-p))
        }
    }

    func company() {
        let exit=ease((14.55-t)/0.48)
        guard t>=4.95 && exit>0 else {return}
        scene.fadeIn(exit) {
            c.scope {
                c.move(800,635);c.scaleBy(x:1,y:exit);c.move(-800,-635)
                express()
                let arrival=ease((t-5.92)/1.25)
                if arrival>0 {
                    let x=1705-477*arrival
                    footprint(x,610,92)
                    if t<7.36 {
                        scene.catStride(x,610,134,-1,477*arrival,1-ease((t-6.96)/0.3),lower:0.3*ease((t-7.18)/0.18),time:t)
                    } else {
                        let up=ease((t-7.36)/0.29)
                        cheer(4,x,610,157+47*up,0.023*sin(beat*3),0.87+0.13*up)
                    }
                    powder(x,610,7.3)
                }
                let hop=Hop(3,(t-5.06)/2.07)
                if t>5.06 {
                    let x=1690-674*hop.progress,y=627.0
                    let lift=hop.arc*109
                    footprint(x,y,92,lift)
                    if t<6.63 {scene.boundAcross(hop,x,y-lift,197,-1,true)}
                    else {
                        let leap=Hop(1,(t-8.73)/0.88)
                        let stretch=1-0.11*exp(-pow((t-6.99)*14,2))-0.05*sin(leap.beat*Double.pi)*cos(leap.beat*tau)
                        cheer(2,x,y-lift-leap.arc*64,145+73*ease((t-6.63)/0.23),-0.04+0.028*sin(beat*2.65)+0.14*sin(hop.air*tau),stretch)
                    }
                    for j in 0...2 {powder(x,y,5.61+0.69*Double(j))}
                    powder(x,y,9.42)
                }
                let slide=limit((t-5.42)/1.79)
                if slide>0 {
                    let x = -155+766*(1-pow(1-slide,2))
                    let y=639.0
                    footprint(x,y,92)
                    if t<7.18 {
                        scene.penguinTravel(x,y,183,1,x+155,1-slide,1-ease((t-6.89)/0.29),t)
                    }
                    else {
                        let up=ease((t-7.18)/0.23)
                        cheer(1,x,y-25*sin(.pi*up),183+32*up,0.032*sin(beat*3.4)+0.12*(1-up))
                    }
                    powder(x,y,7.04)
                }
                for i in 0...1 {
                    let start=[6.77,6.54][i]
                    guard t>start else {continue}
                    let u=limit((t-start)/1.51),h=Hop(i==0 ? 3:2,u)
                    let x=i==0 ? -100+533*h.progress:1698-293*h.progress
                    let y=i==0 ? 631.0:624.0
                    let jump=Hop(1,(t-8.83-Double(i)*0.1)/0.79)
                    let lift=65*h.arc+76*jump.arc
                    footprint(x,y,99,lift)
                    if u<0.951 && i==0 {scene.boundAcross(h,x,y-lift,188,1,false)}
                    else {
                        let bounce=sin(.pi*limit((t-start-1.46)/0.26))
                        cheer(i==0 ? 3:5,x,y-lift,i==0 ? 138+47*ease((t-start-1.42)/0.23):205,
                              (i==0 ? -1:1)*(0.045*sin(beat*3.7)+0.13*jump.arc),1-0.12*bounce)
                    }
                    powder(x,y,start+1.44)
                    powder(x,y,9.48+Double(i)*0.1)
                }
            }
        }
    }
}
