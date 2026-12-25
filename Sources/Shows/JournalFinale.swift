import AppKit
import CoreText
import ImageIO

struct FinaleClock {
    private(set) var time:Double
    private(set) var idle=0.0
    private(set) var leaving=false
    private(set) var reduced:Bool
    init(reduced:Bool) {
        self.reduced=reduced
        time=reduced ? 14:0
    }
    var waiting:Bool {time==14 && !leaving}
    var ended:Bool {time>=17}
    mutating func advance(_ dt:Double) {
        if waiting {if !reduced {idle+=dt}}
        else {time=min(leaving ? 17:14,time+dt)}
    }
    mutating func skip() {if !leaving {time=14}}
    mutating func leave() {leaving=true;time=reduced ? 17:14}
    mutating func reduce() {reduced=true;time=leaving ? 17:14;idle=0}
}

// All coordinates are in a 1600 × 900 proscenium. The sky extends to the
// actual screen edges, even on a rotated display. The Dock origin is local.
struct FinaleLayout {
    let bounds:CGRect, dock:CGPoint, scale:Double, origin:CGPoint
    init(_ bounds:CGRect,dock:CGPoint,top:Double=0,bottom:Double=0) {
        self.bounds=bounds
        scale=min(bounds.width/1600,max(1,bounds.height-top-bottom)/900)
        origin=point(bounds.midX-800*scale,top+(bounds.height-top-bottom-900*scale)/2)
        self.dock=point((dock.x-origin.x)/scale,(dock.y-origin.y)/scale)
    }
    var sky:CGRect {box(-origin.x/scale,-origin.y/scale,bounds.width/scale,bounds.height/scale)}
}

final class JournalFinale {
    let scene:Scene
    let book:CGImage,hills:CGImage,cover:CGImage,tree:CGImage,title:CGImage
    let dusk:CGImage,unlitTree:CGImage
    let cast:[CGImage]
    var c:CGContext {scene.c}
    var t=0.0, beat=0.0
    static let count=Secret.allCases.count
    init(_ scene:Scene, art:URL) {
        self.scene=scene
        func texture(_ name:String)->CGImage {
            Self.solidInk(loadTexture(art.appendingPathComponent("Journal"+name+".png")))
        }
        book=texture("Book")
        hills=texture("Hills")
        let binding=texture("Cover")
        cover=binding.cropping(to:box(35,22,840,832))!
        tree=binding.cropping(to:box(900,20,860,855))!
        title=texture("Title").cropping(to:box(16,177,2140,386))!
        let sheet=texture("Cast")
        cast=[box(40,14,476,466),box(562,12,400,477),box(1044,20,452,466),
              box(28,535,440,456),box(540,518,438,475),box(1060,518,400,466)].map {sheet.cropping(to:$0)!}
        dusk=Self.twilight(hills)
        unlitTree=Self.twilight(tree)
    }

    // Atlas interiors have a faint residual matte. Preserve antialiasing at
    // the contour and unpremultiply the ink before making interiors solid.
    private static func solidInk(_ image:CGImage)->CGImage {
        let w=image.width,h=image.height
        let ctx=bitmap(w,h)
        ctx.draw(image,in:box(0,0,Double(w),Double(h)))
        let p=ctx.data!.assumingMemoryBound(to:UInt8.self)
        for i in stride(from:0,to:w*h*4,by:4) {
            let a=Int(p[i+3])
            if a<11 {
                p[i]=0;p[i+1]=0;p[i+2]=0;p[i+3]=0
            } else if a>=234 && a<255 {
                for j in i...i+2 {p[j]=UInt8(clamping:(Int(p[j])*255+a/2)/a)}
                p[i+3]=255
            }
        }
        return ctx.makeImage()!
    }

    // Keep snow and the alpha fringe intact. Cool painted gold until the
    // window lights and garlands switch on.
    static func twilight(_ image:CGImage)->CGImage {
        let w=image.width,h=image.height
        let ctx=bitmap(w,h)
        ctx.draw(image,in:box(0,0,Double(w),Double(h)))
        let p=ctx.data!.assumingMemoryBound(to:UInt8.self)
        for i in stride(from:0,to:w*h*4,by:4) where p[i+3]>0 {
            let r=Double(p[i]),g=Double(p[i+1]),b=Double(p[i+2])
            let k=ease((r-b-5)/60)*ease((g-65)/70)
            p[i]=UInt8(r*0.72*(1-k)+g*0.20*k)
            p[i+1]=UInt8(g*(0.81-0.52*k))
            p[i+2]=UInt8(b*0.96*(1-k)+g*0.50*k)
        }
        return ctx.makeImage()!
    }
    static func bitmap(_ w:Int,_ h:Int)->CGContext {
        CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                  space:CGColorSpace(name:CGColorSpace.sRGB)!,
                  bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    }

    func draw(_ ctx:CGContext,_ layout:FinaleLayout,time:Double,idle:Double=0,wallpaper:Bool=false) {
        t=time;beat=time+idle
        scene.c=ctx;scene.t=beat;scene.a=beat*0.64;scene.lamps=true
        defer {scene.c=nil}
        let night=ease(time/2.35)*ease((17-time)/1.55)
        ctx.scope {
            ctx.move(layout.origin.x,layout.origin.y)
            ctx.scaleBy(x:layout.scale,y:layout.scale)
            ctx.interpolationQuality=wallpaper ? .high:.medium
            let sky=layout.sky
            if wallpaper {backdrop(sky)}
            else {ctx.setFillColor(color(0x021434,0.65*night));ctx.fill(sky)}
            atmosphere(sky,night)
            snow(sky,night,front:false)
            let page=min((time-1.86)/2.25,(16.68-time)/1.98)
            stories(layout.dock)
            if page>0 {binding(limit(page),layout.dock)}
            if time>3.94 && time<14.86 {
                village()
                company()
            }
            lastStar(layout.dock)
            if time>6.3 && time<15 {
                flight()
                coronation()
                lettering()
            }
            snow(sky,night,front:true)
        }
    }

    func postcard(width:Int,height:Int)->CGImage {
        let ctx=Self.bitmap(width,height)
        let rect=box(0,0,Double(width),Double(height))
        ctx.move(0,rect.height);ctx.scaleBy(x:1,y:-1)
        draw(ctx,FinaleLayout(rect,dock:.zero),time:13.4,wallpaper:true)
        return ctx.makeImage()!
    }
    static func write(_ image:CGImage,to url:URL)throws {
        let data=NSMutableData()
        guard let out=CGImageDestinationCreateWithData(data,"public.png" as CFString,1,nil) else {throw CocoaError(.fileWriteUnknown)}
        CGImageDestinationAddImage(out,image,nil)
        guard CGImageDestinationFinalize(out) else {throw CocoaError(.fileWriteUnknown)}
        try data.write(to:url,options:.atomic)
    }

    func text(_ value:String,_ x:Double,_ y:Double,_ size:Double) {
        let font=NSFont(name:"Songti SC Bold",size:size) ?? NSFont.systemFont(ofSize:size,weight:.medium)
        let line=CTLineCreateWithAttributedString(NSAttributedString(string:value,attributes:[
            .font:font,.foregroundColor:NSColor(cgColor:color(0xffecc4))!,.kern:size*0.09]))
        c.scope {
            c.move(x,y);c.scaleBy(x:1,y:-1);c.textMatrix = .identity
            c.textPosition=point(-CTLineGetTypographicBounds(line,nil,nil,nil)/2,0)
            CTLineDraw(line,c)
        }
    }
    private func lettering() {
        let out=ease((14.52-t)/0.52)
        let rise=ease((t-10)/1.5)
        guard out*rise>0 else {return}
        scene.fadeIn(out) {
            c.scope {
                c.setShadow(offset:CGSize(width:0,height:2),blur:9,color:color(0x000920,0.92))
                c.scope {
                    c.clip(to:box(380,0,840*rise,165))
                    c.paint(title,box(430,15+10*(1-rise),740,133))
                }
                if rise<1 {scene.glint(380+840*rise,89+30*sin(rise*21),20,2)}
                scene.fadeIn(ease((t-11)/0.8)) {
                    text("冬日图鉴 · \(Self.count) / \(Self.count)",800,174,35)
                    for sign in [-1.0,1.0] {
                        scene.glint(800+sign*206,161,11,0)
                        c.setFillColor(color(0xffdf92))
                        c.fill(box(800+sign*267-42,160,84,1.8))
                    }
                }
                scene.fadeIn(ease((t-11.9)/0.86)) {text("谢谢你，发现了我们所有的故事。",800,212,23)}
            }
        }
    }
}
