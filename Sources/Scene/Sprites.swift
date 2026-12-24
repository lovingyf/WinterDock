import CoreGraphics
import Foundation

enum Sprite:Int,CaseIterable {
    case reading, stride, passing, apple, rider, sleigh, parcel, waving
    case fawn, grazing, extended, tucked, bunny, pushing, peek, hide
    case perched, wingUp, wingOut, wingDown, standing, stepping, sliding, dive
    case nibble, leap, climbing, cookie, engine, tender, mint, evergreen
    case workshop, stable, depot, hut, post, hollow, mushroom, bakery
    case hay, berries, fish, nest, bell, sack, cone, carrot

    case alert, coil, springUp, grip
    case crouch, brace, bound, land
    case stand, squat, jump, balance
    case watch, sit, reach, nap

    // Trim to the illustrated bounds, not the grid. Adjacent cells have different baselines.
    private static let bounds:[CGRect] = [
        box(44,4,236,304),box(326,3,278,306),box(646,3,241,303),box(957,40,289,265),
        box(18,314,247,301),box(315,318,310,292),box(652,315,282,302),box(970,309,253,306),
        box(46,624,236,301),box(321,701,285,220),box(633,636,311,264),box(990,635,245,254),
        box(56,937,185,306),box(325,974,274,269),box(627,935,307,308),box(956,948,274,296),
        box(33,52,245,229),box(344,8,251,260),box(627,79,315,173),box(959,60,268,234),
        box(34,317,239,293),box(331,315,243,292),box(626,362,316,216),box(963,348,264,238),
        box(12,639,274,274),box(307,653,312,206),box(638,624,275,304),box(965,623,263,282),
        box(15,961,313,282),box(334,958,284,285),box(658,975,248,248),box(941,937,301,306),
        box(14,28,292,285),box(319,44,303,270),box(631,4,306,312),box(961,46,274,273),
        box(13,332,294,293),box(313,357,308,270),box(643,332,279,294),box(945,324,296,303),
        box(26,695,271,226),box(349,652,243,271),box(645,682,270,242),box(971,636,255,300),
        box(42,962,234,271),box(345,960,252,284),box(646,976,241,255),box(929,1024,309,144),
        box(23,16,260,286),box(320,46,293,241),box(638,15,280,262),box(956,8,273,314),
        box(29,384,250,216),box(351,335,235,271),box(619,336,312,248),box(964,336,262,270),
        box(69,635,196,290),box(352,662,221,258),box(673,624,215,277),box(959,631,246,294),
        box(24,946,260,300),box(329,946,260,300),box(633,942,295,302),box(951,947,264,300)
    ]
    static func load(from dir:URL)->[CGImage] {
        var sheets=["North","Visitors","Cabins"].map{loadTexture(dir.appendingPathComponent($0+".png"))}
        let poses=loadTexture(dir.appendingPathComponent("Motion.png"))
        // Clear residual matte in the gutters once, leaving the painted edges intact.
        let w=poses.width,h=poses.height
        let context=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,
                              space:CGColorSpace(name:CGColorSpace.sRGB)!,
                              bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(poses,in:box(0,0,Double(w),Double(h)))
        let pixels=context.data!.assumingMemoryBound(to:UInt8.self)
        for i in Swift.stride(from:0,to:w*h*4,by:4) where pixels[i+3]<22 {
            pixels[i]=0;pixels[i+1]=0;pixels[i+2]=0;pixels[i+3]=0
        }
        sheets.append(context.makeImage()!)
        precondition(bounds.count == allCases.count)
        return allCases.map { sheets[$0.rawValue/16].cropping(to:bounds[$0.rawValue])! }
    }
}

extension Scene {
    func image(_ key:Sprite)->CGImage {sprites[key.rawValue]}
    func sprite(_ key:Sprite,_ x:Double,_ y:Double,_ height:Double,_ angle:Double=0,_ facing:Double=1) {
        guard height>0 else{return}
        let img=image(key)
        let width=Double(img.width)*height/Double(img.height)
        c.scope {
            c.move(x,y);c.rotate(by:angle);c.scaleBy(x:facing,y:1)
            c.paint(img,box(-width/2,-height,width,height))
        }
    }
    func fadeIn(_ alpha:Double,_ draw:()->Void) {
        guard alpha>0 else {return}
        if alpha>=1 {draw();return}
        c.scope {
            c.setAlpha(alpha);c.beginTransparencyLayer(auxiliaryInfo:nil)
            draw();c.endTransparencyLayer()
        }
    }
}
