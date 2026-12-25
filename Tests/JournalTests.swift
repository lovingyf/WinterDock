import Foundation
import CoreGraphics

extension Checks {
    static func journalFinale() {
        let story=Story(),a=story.activities
        let secrets=Secret.allCases
        precondition(JournalFinale.count==68 && Set(secrets.map(\.id)).count==68)
        for id in secrets.dropLast() {precondition(a.album.record(id))}
        a.album.found.insert("not-a-story")
        precondition(!a.album.complete)
        let encode={ (album:WinterAlbum) in try! JSONEncoder().encode(album) }
        a.album=WinterAlbum.load(encode(a.album))
        let before=a.album
        let last=secrets.last!
        func resolve(preview:Bool) {
            let e=Episode(.tale(last),story,preview:preview)
            a.episode=e
            story.advanceTown(e.kind.length*0.8,.zero,allowed:false)
            precondition(!a.claimFinale())
            story.advanceTown(e.kind.length*0.21,.zero,allowed:false)
            precondition(a.episode==nil)
        }
        var saved:Data?
        a.save={saved=encode($0)}
        resolve(preview:true)
        precondition(a.album==before && saved==nil && !a.claimFinale())
        resolve(preview:false)
        precondition(a.album.complete && a.album.finalePending==true)
        a.album=WinterAlbum.load(saved)
        precondition(a.claimFinale() && !a.claimFinale())
        let legacy=WinterAlbum.load(saved)
        precondition(legacy.complete && legacy.finalePending==nil)
        saved=nil
        precondition(a.claimFinale(replay:true) && saved==nil)
        a.album=legacy
        resolve(preview:false)
        precondition(a.album.complete && !a.claimFinale())
        var clock=FinaleClock(reduced:false)
        clock.advance(16)
        precondition(clock.waiting && !clock.ended)
        clock.advance(100)
        precondition(clock.waiting && clock.time==14)
        clock.leave();clock.advance(2.99)
        precondition(!clock.ended)
        clock.advance(0.02)
        precondition(clock.ended)
        var still=FinaleClock(reduced:true)
        still.advance(1)
        precondition(still.waiting && still.idle==0)
        still.leave();precondition(still.ended)
        var skip=FinaleClock(reduced:false)
        skip.skip();precondition(skip.waiting)
        skip.leave();skip.reduce();precondition(skip.ended)
        print("PASS: 68 stable IDs, preview isolation, once-only completion across reloads, legacy albums, skip and reduced motion")

        let scene=Scene(art:paradeArt)
        let finale=JournalFinale(scene,art:paradeArt.deletingLastPathComponent())
        for (w,h) in [(800,450),(390,800),(1024,400)] {
            let c=JournalFinale.bitmap(w,h),bounds=box(0,0,Double(w),Double(h))
            let layout=FinaleLayout(bounds,dock:point(120,Double(h)-35),top:20,bottom:50)
            let pixels=c.data!.assumingMemoryBound(to:UInt8.self)
            c.move(0,Double(h));c.scaleBy(x:1,y:-1)
            func frame(_ time:Double)->Data {
                c.clear(bounds)
                finale.draw(c,layout,time:time)
                precondition(scene.c==nil)
                return Data(bytes:pixels,count:w*h*4)
            }
            let empty=frame(0)
            precondition(empty==Data(count:4*w*h))
            precondition(frame(17)==empty)
            precondition(frame(2.76) != frame(3.43))
            let all=frame(13.4)
            let x=Int(layout.origin.x+800*layout.scale),y=Int(layout.origin.y+590*layout.scale)
            precondition(all[(y*w+x)*4+3]==255)
            let veil=(0..<(w*h)).lazy.filter { (164...168).contains(all[4*$0+3]) }.count
            precondition(veil>w*h/10)
            let image=finale.postcard(width:w,height:h)
            let ctx=JournalFinale.bitmap(w,h)
            ctx.draw(image,in:bounds)
            let out=ctx.data!.assumingMemoryBound(to:UInt8.self)
            precondition((0..<(w*h)).allSatisfy{out[$0*4+3]==255})
            precondition(frame(13.4)==all)
        }
        print("PASS: transparent opening/return, 65% veil, opaque book and independent wallpaper in wide, portrait and 16:9")
    }
}
