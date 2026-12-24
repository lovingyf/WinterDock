import AppKit
import CoreGraphics

// Direction is discrete only at the head-on pose. Body width is never a turn
// parameter: a turn uses authored views with actual front surfaces and depth.
struct ActorTurn {
    let from:Double,to:Double,amount:Double
    var progress:Double {ease(amount)}
    var active:Bool {from*to<0 && amount>0 && amount<1}
    var facing:Double {progress<0.5 ? from:to}
    var weights:[Double] {
        // Hold one opaque drawing at a time, like a pose animation. Blending
        // unrelated silhouettes makes the torso translucent and doubles limbs.
        let p=progress,frame=p<0.13 ? 0:p<0.38 ? 1:p<0.62 ? 2:p<0.87 ? 3:4
        return (0..<5).map {$0==frame ? 1:0}
    }
    var middleWeight:Double {let w=weights;return w[1]+w[2]+w[3]}
    var propOffset:Double {from*cos(.pi*progress)}
}
enum TurnArt {
    static func load(_ url:URL,columns:Int,rows:Int)->[CGImage] {
        let atlas=loadTexture(url)
        return (0..<columns*rows).map {index in
            let col=index%columns,row=index/columns
            let x=atlas.width*col/columns,y=atlas.height*row/rows
            let w=atlas.width*(col+1)/columns-x,h=atlas.height*(row+1)/rows-y
            return trimPropTexture(atlas.cropping(to:box(Double(x),Double(y),Double(w),Double(h)))!)
        }
    }
    static func loadVehicles(_ url:URL)->[CGImage] {
        let atlas=loadTexture(url),sx=Double(atlas.width)/1536,sy=Double(atlas.height)/1024
        // The long deer and reins span more than half a row; do not split a
        // neighbouring sprite into the front view's transparent margin.
        return [box(25,15,750,455),box(925,15,565,455),box(20,510,800,514),box(940,490,580,534)].map {r in
            trimPropTexture(atlas.cropping(to:box(r.minX*sx,r.minY*sy,r.width*sx,r.height*sy))!)
        }
    }
    static func index(_ f:Friend)->Int? {
        switch f {
        case .santa:return 0;case .express:return 2;case .deer:return 4;case .kitten:return 6
        case .squirrel:return 8;case .rabbit:return 10;case .penguin:return 12;case .ginger:return 14
        case .robin:return nil
        }
    }
    static func height(_ f:Friend)->Double {
        switch f {
        case .express:return 0.72;case .kitten:return 0.66;case .squirrel:return 0.78
        case .rabbit:return 0.80;case .penguin:return 1;case .ginger:return 0.95
        default:return 1
        }
    }
}
enum TurnVehicle {case train,sleigh}
extension Scene {
    func turnCutout(_ img:CGImage,_ x:Double,_ y:Double,_ h:Double,_ facing:Double,_ step:Double=0) {
        let w=h*Double(img.width)/Double(img.height)
        c.scope {
            c.move(x,y);c.scaleBy(x:facing,y:1)
            // Each foot takes a small step while the torso retains its volume.
            let rect=box(-w/2,-h,w,h),ankles=h*0.12
            c.scope {c.clip(to:box(-w,-h*1.1,w*2,h*1.1-ankles));c.paint(img,rect)}
            for side in [-1.0,1] {
                let lift=h*0.024*max(0,sin(step*tau*2+(side<0 ? 0:.pi)))
                c.scope {
                    c.move(0,-lift)
                    c.clip(to:box(side<0 ? -w/2:0,-ankles,w/2,ankles+0.5))
                    c.paint(img,rect)
                }
            }
        }
    }
    func turningActor(_ f:Friend,_ x:Double,_ foot:Double,_ h:Double,_ turn:ActorTurn?,rest:Double=0,_ side:()->Void) {
        guard let turn,turn.active,let index=TurnArt.index(f) else {side();return}
        let w=turn.weights,height=h*TurnArt.height(f)*(f == .penguin ? 1-0.17*limit(rest):1)
        let smallHop=[Friend.squirrel,.rabbit].contains(f) ? h*0.035*pow(sin(.pi*turn.progress),2):0
        fadeIn(w[0]+w[4]) {side()}
        for (weight,key,facing) in [(w[1],index,turn.from),(w[2],index+1,1.0),(w[3],index,turn.to)] {
            fadeIn(weight) {turnCutout(turnArt[key],x,foot-smallHop,height,facing,turn.progress)}
        }
    }
    func turningVehicle(_ kind:TurnVehicle,_ x:Double,_ y:Double,_ h:Double,_ turn:ActorTurn?,occupied:Bool=false,cargo:Bool=false,_ side:()->Void) {
        guard let turn,turn.active else {side();return}
        let w=turn.weights,index=kind == .train ? 0:2
        fadeIn(w[0]+w[4]) {side()}
        for (weight,key,facing) in [(w[1],index,turn.from),(w[2],index+1,1.0),(w[3],index,turn.to)] {
            fadeIn(weight) {
                let img=vehicleTurnArt[key],height=h,width=height*Double(img.width)/Double(img.height)
                let front=key==index+1
                let offset=front ? 0:(kind == .train ? -0.23:0.46)*h*facing
                c.scope {
                    c.move(x+offset,y);c.scaleBy(x:facing,y:1)
                    c.paint(img,box(-width/2,-height,width,height))
                    if kind == .train,occupied {
                        let cx=front ? -h*0.12:-h*0.05,cy = -h*0.58
                        c.scope {
                            c.clip(to:box(cx-h*0.12,cy-h*0.27,h*0.24,h*0.27))
                            let bear=turnArt[front ? 3:2]
                            c.paint(bear,box(cx-h*0.15,cy-h*0.32,h*0.30,h*0.32))
                        }
                    }
                    if kind == .train,cargo,!front {figure(.parcel,-h*0.50,-h*0.37,h*0.24)}
                }
            }
        }
    }
}
