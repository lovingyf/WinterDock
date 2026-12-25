import AppKit

// No application delegate, preferences, live windows or screen capture.
@main struct JournalPreview {
    static func main() throws {
        let dir=URL(fileURLWithPath:"work/journal-finale",isDirectory:true)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let art=URL(fileURLWithPath:"Resources/Art",isDirectory:true)
        let scene=Scene(art:art.appendingPathComponent("Parade.png"))
        let finale=JournalFinale(scene,art:art)
        let args=CommandLine.arguments
        if args.contains("--wallpaper") {
            try JournalFinale.write(finale.postcard(width:3840,height:2160),to:dir.appendingPathComponent("souvenir.png"))
            return
        }
        let w=1920,h=1080
        let ctx=JournalFinale.bitmap(w,h)
        ctx.move(0,1080);ctx.scaleBy(x:1.2,y:-1.2)
        let bg=loadTexture(art.appendingPathComponent("Backdrop.png"))
        ctx.paint(bg.cropping(to:box(0,0,1942,566))!,box(0,0,1600,776))
        // Fit the sample Dock at its original aspect ratio and extend its
        // wallpaper continuously above it.
        for i in 0..<1550 {
            let y=Double(i)/2,k=ease((y-295)/480)
            let row=bg.cropping(to:box(0,floor(y*565/775),1942,1))!
            let inset=298*k
            ctx.paint(row,box(inset,y,1600-inset*2,0.95))
            if inset>0 {
                ctx.paint(row.cropping(to:box(0,0,2,1))!,box(0,y,inset+1,0.95))
                ctx.paint(row.cropping(to:box(1940,0,2,1))!,box(1599-inset,y,inset+1,0.95))
            }
        }
        ctx.paint(bg.cropping(to:box(0,565,32,244))!,box(0,775,300,126))
        ctx.paint(bg.cropping(to:box(1910,565,32,244))!,box(1300,775,300,126))
        ctx.paint(bg.cropping(to:box(0,565,1942,244))!,box(298,775,1004,126))
        let desktop=ctx.makeImage()!
        // Optional renderings of our own NSHostingView, produced by --check
        // in a --previews build. Neither path ever reads the screen.
        func control(_ name:String)->CGImage? {
            let url=URL(fileURLWithPath:"work/renders/finale-"+name+".png")
            return FileManager.default.fileExists(atPath:url.path) ? loadTexture(url):nil
        }
        let skip=control("skip"),save=control("save")
        let state=Story()
        state.hero = .penguin;state.second = .rabbit
        state.opts.size=57;state.hour=20;state.visit=2;state.span=914;state.allowAuto=false
        let bounds=box(0,0,1600,900),dock=point(800,788)
        let layout=FinaleLayout(bounds,dock:dock,top:24,bottom:116)
        let frames=args.dropFirst().compactMap{Int($0)}
        let fps=30
        for i in frames.isEmpty ? Array(-fps..<(20*fps)):frames {
            try autoreleasepool {
                let s=Double(i)/Double(fps)
                let time=min(17,max(0,s<14 ? s:max(14,s-2)))
                if s<0 || s>=19 {state.advance(1/Double(fps),pointer:.zero,top:200,allowed:false)}
                ctx.paint(desktop,bounds)
                ctx.scope {
                    ctx.move(343,dock.y)
                    state.finaleLook=ease(time/0.56)*ease((17-time)/0.57)
                    scene.stage(ctx,state,200)
                }
                finale.draw(ctx,layout,time:time,idle:min(2,max(0,s-14)))
                if s>=0 && s<16,let buttons=s<14 ? skip:save {
                    let width=Double(buttons.width)*0.44
                    ctx.paint(buttons,box(800-width/2,744,width,Double(buttons.height)*0.44))
                }
                if frames.isEmpty {
                    FileHandle.standardOutput.write(Data(bytesNoCopy:ctx.data!,count:w*h*4,deallocator:.none))
                } else {
                    try JournalFinale.write(ctx.makeImage()!,to:dir.appendingPathComponent("frame-\(i).png"))
                }
            }
        }
    }
}
