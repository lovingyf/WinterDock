import AppKit
import SwiftUI

private final class FinaleButtons:NSHostingView<FinaleActions> {
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
}

private final class FinaleCanvas:NSView {
    let renderer:JournalFinale
    let layout:FinaleLayout
    var clock:FinaleClock
    override var isFlipped:Bool {true}
    init(renderer:JournalFinale,layout:FinaleLayout,reduced:Bool) {
        self.renderer=renderer;self.layout=layout
        clock=FinaleClock(reduced:reduced)
        super.init(frame:layout.bounds)
        setAccessibilityLabel("今夜，小镇为你亮灯。谢谢你，发现了我们所有的故事。")
    }
    required init?(coder:NSCoder){fatalError()}
    override func draw(_ dirtyRect:NSRect) {
        guard let ctx=NSGraphicsContext.current?.cgContext else {return}
        ctx.clear(bounds)
        renderer.draw(ctx,layout,time:clock.time,idle:clock.idle)
    }
}

// The only interactive surface is a small, non-activating button strip.
// Never install a global keyboard or mouse monitor for the show.
final class FinaleWindow {
    private let veil=SnowPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    private let actions=SnowPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    private let canvas:FinaleCanvas
    private var dialog:NSSavePanel?
    private let screen:NSScreen
    private let bottom:Double
    private var escape:Any?
    var waiting:Bool {canvas.clock.waiting}
    var finished:Bool {canvas.clock.ended}
    var look:Double {canvas.clock.reduced ? 0:ease(canvas.clock.time/0.56)*ease((17-canvas.clock.time)/0.57)}
    var onExit:(()->Void)?
    private var focusGrace=ProcessInfo.processInfo.systemUptime+0.65
    var shouldYieldFocus:Bool {!saving && ProcessInfo.processInfo.systemUptime>focusGrace}
    private var saving:Bool {dialog != nil}
    init(screen:NSScreen,dock:CGPoint,scene:Scene,appearance:NSAppearance?) {
        self.screen=screen
        let frame=screen.frame
        bottom=max(12,screen.visibleFrame.minY-frame.minY+6)
        let layout=FinaleLayout(CGRect(origin:.zero,size:frame.size),
            dock:point(dock.x-frame.minX,frame.maxY-dock.y),
            top:max(12,frame.maxY-screen.visibleFrame.maxY),bottom:bottom+51)
        let art=Bundle.main.resourceURL!
        canvas=FinaleCanvas(renderer:JournalFinale(scene,art:art),layout:layout,
                            reduced:NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        for window in [veil,actions] {
            window.isOpaque=false;window.backgroundColor = .clear;window.hasShadow=false
            window.hidesOnDeactivate=false;window.isReleasedWhenClosed=false;window.isMovable=false
            window.collectionBehavior=[.stationary,.ignoresCycle,.fullScreenNone]
            window.level=NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.dockWindow))+2)
        }
        actions.appearance=appearance
        veil.ignoresMouseEvents=true
        veil.contentView=canvas
        veil.setFrame(frame,display:false)
        veil.orderFrontRegardless()
        updateActions()
        escape=NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] e in
            guard let self,e.keyCode==53,!self.saving else {return e}
            self.onExit?();return nil
        }
    }
    private func updateActions() {
        guard !canvas.clock.leaving else {actions.orderOut(nil);return}
        let view=FinaleButtons(rootView:FinaleActions(waiting:waiting,primary:{ [weak self] in
            guard let self else {return}
            if self.waiting {self.save()} else {self.skip()}
        },leave:{ [weak self] in self?.leave() }))
        let size=view.fittingSize
        actions.contentView=view
        actions.setFrame(box(screen.frame.midX-size.width/2,screen.frame.minY+bottom,size.width,size.height).integral,display:true)
        actions.orderFrontRegardless()
    }
    func checkWindows() {
        precondition(veil.ignoresMouseEvents && !veil.canBecomeKey && !veil.isOpaque)
        precondition(!actions.ignoresMouseEvents && !actions.canBecomeKey)
        precondition(veil.frame==screen.frame && screen.frame.contains(actions.frame))
        precondition(actions.frame.width>120 && actions.frame.height>24 && actions.frame.height<80)
        canvas.display()
        #if PANEL_PREVIEWS
        if let host=actions.contentView,let rep=host.bitmapImageRepForCachingDisplay(in:host.bounds) {
            host.layoutSubtreeIfNeeded()
            host.cacheDisplay(in:host.bounds,to:rep)
            let url=URL(fileURLWithPath:"work/renders/finale-\(waiting ? "save":"skip").png")
            try? rep.representation(using:.png,properties:[:])?.write(to:url)
        }
        #endif
    }
    func skip() {canvas.clock.skip();canvas.needsDisplay=true;updateActions()}
    func leave() {
        if !waiting {onExit?();return}
        canvas.clock.leave();updateActions()
    }
    func tick(_ dt:Double) {
        guard !saving else {return}
        let prior=waiting
        if !canvas.clock.reduced && NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            canvas.clock.reduce()
        } else if canvas.clock.reduced {return}
        // Hold the photograph without continually repainting a Retina screen.
        else if waiting && canvas.clock.idle>=4 {return}
        else {canvas.clock.advance(dt)}
        if prior != waiting {updateActions()}
        canvas.needsDisplay=true
    }
    func dismiss() {
        if let escape {NSEvent.removeMonitor(escape);self.escape=nil}
        let panel=dialog;dialog=nil;panel?.cancel(nil)
        actions.orderOut(nil);veil.orderOut(nil)
    }
    private func save() {
        guard !saving else {return}
        let panel=NSSavePanel()
        panel.allowedContentTypes=[.png]
        panel.nameFieldStringValue="今夜，小镇为你亮灯.png"
        panel.canCreateDirectories=true
        dialog=panel
        let prior=NSWorkspace.shared.frontmostApplication
        actions.orderOut(nil)
        veil.orderOut(nil)
        if #available(macOS 14.0,*) {NSApp.activate()} else {NSApp.activate(ignoringOtherApps:true)}
        panel.begin { [weak self] result in
            guard let self,self.dialog === panel else {return}
            if result == .OK,let url=panel.url {
                let size=self.screen.frame.size
                let scale=3840/max(size.width,size.height)
                let image=self.canvas.renderer.postcard(width:Int((size.width*scale).rounded()),height:Int((size.height*scale).rounded()))
                do {try JournalFinale.write(image,to:url)}
                catch {NSAlert(error:error).runModal()}
            }
            self.focusGrace=ProcessInfo.processInfo.systemUptime+0.65
            self.dialog=nil
            self.veil.orderFrontRegardless();self.actions.orderFrontRegardless()
            if NSApp.isActive,let prior,prior.processIdentifier != ProcessInfo.processInfo.processIdentifier {
                prior.activate(options:[])
            }
        }
    }
}
