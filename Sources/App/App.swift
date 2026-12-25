import AppKit
import CoreGraphics

extension DockAnchor {
    static func estimatedWidth(display: CGFloat, reserved: CGFloat) -> CGFloat {
        let fallback = min(display*0.83, max(480,display*0.63))
        guard reserved > 20,let dock=UserDefaults.standard.persistentDomain(forName:"com.apple.dock"),
              let pinned=dock["persistent-apps"] as? [[String:Any]] else {return fallback}
        let ids=Set(pinned.compactMap{($0["tile-data"] as? [String:Any])?["bundle-identifier"] as? String})
        let running=NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && !$0.isTerminated
        }.compactMap(\.bundleIdentifier)
        let extras=Set(running).subtracting(ids).subtracting(["com.apple.finder"]).count
        let folders=(dock["persistent-others"] as? [Any])?.count ?? 0
        let recent=(dock["show-recents"] as? Bool == false) ? 0 : min(3,(dock["recent-apps"] as? [Any])?.count ?? 0)
        let count=pinned.count + folders + extras + recent + 2  // Finder and Trash
        let tile = min(dock["tilesize"] as? Double ?? 54, reserved*0.71)
        return min(display-28,max(285,Double(count)*(tile+8)+28+(recent>0 ? 12:0)))
    }

    // Reuse the Dock lookup's on-screen list. Only normal application windows
    // count, excluding our panels, the desktop, menus and system overlays.
    private static func applicationFrames(_ list:[[String:Any]],primaryTop:Double)->[CGRect] {
        let regular=Set(NSWorkspace.shared.runningApplications.compactMap { app -> pid_t? in
            guard app.activationPolicy == .regular, !app.isTerminated,
                  app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {return nil}
            return app.processIdentifier
        })
        return list.compactMap { info in
            guard (info[kCGWindowLayer as String] as? Int)==0,
                  let pid=(info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,regular.contains(pid),
                  (info[kCGWindowAlpha as String] as? Double ?? 1)>0,
                  let raw=info[kCGWindowBounds as String] as? [String:NSNumber],
                  let left=raw["X"]?.doubleValue,let top=raw["Y"]?.doubleValue,
                  let width=raw["Width"]?.doubleValue,let height=raw["Height"]?.doubleValue,
                  width>=64,height>=32 else {return nil}
            return CGRect(x:left,y:primaryTop-top-height,width:width,height:height)
        }
    }

    static func find(debug:Bool=false,below:Int=0,checkOverlap:Bool=false) -> DockAnchor? {
        let screens=NSScreen.screens
        guard let primary=screens.first else {return nil}
        let visible = screens.filter { $0.visibleFrame.minY - $0.frame.minY > 12 }
        let screen = visible.first ?? screens.first(where: { $0 == NSScreen.main }) ?? primary
        // Window server coordinates point down from the primary display's top left.
        let dockID=NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.dock").first?.processIdentifier
        var dockWindows=Set<Int>()
        var appWindows=[CGRect]()
        if let list=CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],kCGNullWindowID) as? [[String:Any]] {
            if checkOverlap {appWindows=applicationFrames(list,primaryTop:primary.frame.maxY)}
            if debug {print("Dock pid",dockID as Any,"level",CGWindowLevelForKey(.dockWindow))}
            for info in list {
                let layer=info[kCGWindowLayer as String] as? Int ?? 0
                let owner=info[kCGWindowOwnerName as String] as? String
                let pid=(info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value
                guard layer == Int(CGWindowLevelForKey(.dockWindow)),
                      (dockID != nil && pid == dockID) || owner=="Dock",
                      let raw=info[kCGWindowBounds as String] as? [String:NSNumber],
                      let left=raw["X"]?.doubleValue,let top=raw["Y"]?.doubleValue,let width=raw["Width"]?.doubleValue,let height=raw["Height"]?.doubleValue else { continue }
                let number=info[kCGWindowNumber as String] as? Int ?? 0
                if number > 0 { dockWindows.insert(number) }
                let dock=CGRect(x:left,y:primary.frame.maxY-top-height,width:width,height:height)
                if debug { print("Dock geometry",layer,dock) }
                for target in screens {
                    let reserved = target.visibleFrame.minY - target.frame.minY
                    guard let frame = DockGeometry.measured(dock, screen:target.frame, reserved:reserved) else { continue }
                    return DockAnchor(frame:frame,display:target.frame,measured:true,hasDock:true,
                                  dockWindow:number,appWindows:appWindows)
                }
            }
        }
        let reserved = screen.visibleFrame.minY - screen.frame.minY
        for candidate in [screen] + screens.filter({ $0 != screen }) {
            let frame = candidate.frame
            let result = DockGeometry.probe(screen:frame, reserved:candidate.visibleFrame.minY-frame.minY,
                                            dockWindows:dockWindows) { x,y in
                NSWindow.windowNumber(at:point(x,y),belowWindowWithWindowNumber:below)
            }
            if let result {
                return DockAnchor(frame:result.frame,display:frame,measured:true,hasDock:true,
                              dockWindow:result.window,appWindows:appWindows)
            }
        }
        let w = estimatedWidth(display:screen.frame.width,reserved:reserved)
        let fallback=CGRect(x:screen.frame.midX-w/2,y:screen.frame.minY,width:w,height:max(6,screen.visibleFrame.minY-screen.frame.minY))
        return DockAnchor(frame:fallback,display:screen.frame,measured:false,hasDock:!visible.isEmpty,appWindows:appWindows)
    }
}

final class SnowPanel:NSPanel {
    override var canBecomeKey:Bool {false}
    override var canBecomeMain:Bool {false}
}


// During games the scene passes clicks through. Only the local game windows
// receive input, without a global event monitor.
// A key-only window exists during an explicitly started keyboard game.
// The Dock scene and its mouse hot spots always remain non-activating.
private final class GameKeyWindow:NSWindow {
    var action:((GameKey,Bool)->Void)?
    var lost:(()->Void)?
    override var canBecomeKey:Bool {true}
    override var canBecomeMain:Bool {false}
    override func resignKey() {super.resignKey();lost?()}
    override func sendEvent(_ event:NSEvent) {
        if event.type == .keyUp || event.type == .keyDown {
            let down=event.type == .keyDown
            if !down || event.modifierFlags.intersection([.command,.control,.option]).isEmpty {
                if let key=GameKey.decode(event.keyCode) {
                    if !down || !event.isARepeat {action?(key,down)}
                    return
                }
            }
        }
        super.sendEvent(event)
    }
}

private final class GameMouseView:NSView {
    var send:((GameInput,CGPoint)->Void)?
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool {true}
    override var acceptsFirstResponder:Bool {false}
    private func forward(_ type:GameInput,_ e:NSEvent) {
        guard let window else {return}
        send?(type,window.convertPoint(toScreen:e.locationInWindow))
    }
    override func mouseDown(with e:NSEvent){forward(.down,e)}
    override func mouseDragged(with e:NSEvent){forward(.drag,e)}
    override func mouseUp(with e:NSEvent){forward(.up,e)}
}

private final class DockInputView:NSView {
    var send:((NSEvent)->Void)?
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
    override var acceptsFirstResponder:Bool {false}
    override func mouseDown(with e:NSEvent){send?(e)}
    override func rightMouseDown(with e:NSEvent){send?(e)}
    override func rightMouseUp(with e:NSEvent){}
    override func mouseDragged(with e:NSEvent){send?(e)}
    override func mouseUp(with e:NSEvent){send?(e)}
}

import SwiftUI

final class ParadeView:NSView {
    let scene=Scene(art:Bundle.main.url(forResource:"Parade",withExtension:"png")!)
    let model=Story()
    var edge=150.0
    var sceneLeft=0.0
    var frames=0
    var calibration: Calibration?
    var dockFade:DockFade?
    var allowsDockFade:Bool {
        calibration==nil && model.allowsSmartOpacity && model.opts.smartOpacity.fadeMagnifiedIcons
    }
    override var isFlipped:Bool {true}
    override var isOpaque:Bool {false}
    override func draw(_ dirtyRect:NSRect){
        guard let ctx=NSGraphicsContext.current?.cgContext else{return}
        frames+=1
        ctx.clear(bounds)
        ctx.scope {
            ctx.move(sceneLeft,edge)
            scene.stage(ctx,model,edge)
            if let dockFade,let window {
                dockFade.draw(ctx,screenOrigin:point(window.frame.minX+sceneLeft,window.frame.maxY-edge))
            }
            if let guide=calibration {
                scene.c=ctx
                let center=model.span/2
                let text=guide.span.map { "\(Int($0)) pt   ·   \(Int(guide.progress*100))%" } ?? "将鼠标停在 Dock 任一端 1 秒"
                scene.caption(text,center,-100)
                if let width=guide.span {
                    for x in [center-width/2,center+width/2] {
                        ctx.setFillColor(color(0xffffff));ctx.fill(box(x-2,-40,4,84))
                        ctx.setFillColor(color(0xb32a34));ctx.fill(box(x-1,-40,2,84))
                        ctx.dot(x,-40,5,0xb32a34)
                    }
                }
                scene.c=nil
            }
        }
    }
}

struct Calibration {
    var remaining=15.0, progress=0.0
    var span: Double?
    mutating func sample(_ width: Double?, elapsed: Double) -> Double? {
        remaining-=elapsed
        if let span, let width, abs(width-span)<=5 {
            progress+=elapsed
            if progress>=1 {return span}
        } else {span=width;progress=0}
        return nil
    }
}

@main final class WinterDock:NSObject,NSApplicationDelegate,NSPopoverDelegate {
    static func main(){
        let app=NSApplication.shared
        let delegate=WinterDock()
        app.setActivationPolicy(.accessory)
        app.delegate=delegate
        withExtendedLifetime(delegate) {app.run()}
    }
    private let panel=SnowPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],
        backing:.buffered,defer:false)
    private let view=ParadeView()
    private var s:Story {view.model}
    private let status=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
    private let pop=NSPopover()
    private let finalePreview=CommandLine.arguments.contains("--journal-finale-preview")
    private lazy var verify=finalePreview || CommandLine.arguments.contains("--check")
    private var finale:FinaleWindow?
    private var checkedLinks = [URL]()
    private let prefs=UserDefaults.standard
    private lazy var updates = ReleaseUpdates(installed: AppIdentity.current.version, defaults: verify ? nil : prefs)
    private let key="WinterDock.settings.2"
    private lazy var whistle=NSSound(data:StationWhistle.wav())
    private var timer:Timer?
    private var displayClock:AnyObject?
    private var cadence=0
    private var mini:MiniScene?
    // A screen clock keeps the preview running even when the Dock overlay is hidden.
    private func setCadence(_ rate:Int) {
        guard cadence != rate else {return}
        cadence=rate
        timer?.invalidate();timer=nil
        if #available(macOS 14.0,*), let link=displayClock as? CADisplayLink {
            link.isPaused=rate==0
            if rate>0 {
                let hz=Float(rate)
                link.preferredFrameRateRange=CAFrameRateRange(minimum:min(hz,30),maximum:hz,preferred:hz)
            }
        } else if rate>0 {
            let pulse=Timer(timeInterval:1/Double(rate),target:self,selector:#selector(tick),userInfo:nil,repeats:true)
            pulse.tolerance=0.001
            RunLoop.main.add(pulse,forMode:.common)
            timer=pulse
        }
    }
    private func startClock() {
        if #available(macOS 14.0,*) {
            (displayClock as? CADisplayLink)?.invalidate()
            displayClock=nil
            let screens = NSScreen.screens
            if let screen = screens.first(where: { $0.frame == anchor?.display }) ?? screens.first {
                let link=screen.displayLink(target:self,selector:#selector(sync(_:)))
                link.add(to:.main,forMode:.common)
                displayClock=link
            }
        }
        cadence = -1
        setCadence(asleep ? 0:60)
    }
    @available(macOS 14.0,*)
    @objc private func sync(_ link:CADisplayLink) { update(link.targetTimestamp) }
    private var anchor:DockAnchor?
    private var dockTracking=DockTracking()
    private var magnification=DockMagnification()
    private var sceneOpacity=OpacityFade(1)
    private var windowOverlap=false
    private var dockFollow=DockFollow()
    private var displayRetry:DispatchWorkItem?
    private var waitingForDock=false
    private var asleep=false,laidOut:Show?
    private var showingScore=false
    private lazy var firework=NSSound(data:StationWhistle.wav(firework:true))
    private var last=ProcessInfo.processInfo.systemUptime, nextLayout=0.0
    private var lastInvite=false
    private var minuteCheck=0.0, hourCheck=0.0
    private var saved:DispatchWorkItem?
    private func updateStatusIcon(_ invite:Bool=false) {
        guard let button=status.button else{return}
        let glyph=NSImage(systemSymbolName:invite ? "gift.fill":"snowflake",accessibilityDescription:"冬日小镇")
        let config=NSImage.SymbolConfiguration(pointSize:invite ? 15:16.5,weight:.medium)
        button.image=glyph?.withSymbolConfiguration(config) ?? glyph
        button.image?.isTemplate=true
    }
    private func updateAppearance(){
        let name:NSAppearance.Name?
        switch s.opts.theme {
        case 1: name = .aqua
        case 2: name = .darkAqua
        default: name = s.night ? .darkAqua:nil
        }
        if pop.appearance?.name != name {pop.appearance=name.flatMap(NSAppearance.init(named:))}
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        if !verify {
            s.activities.album=WinterAlbum.load(prefs.data(forKey:WinterAlbum.key))
            s.activities.save={ [weak self] album in
                if let data=try? JSONEncoder().encode(album) {self?.prefs.set(data,forKey:WinterAlbum.key)}
            }
            if let data=prefs.data(forKey:key),var old=try? JSONDecoder().decode(Preferences.self,from:data),
               (24...80).contains(old.size),[old.count,old.mood,old.frequency,old.snow].allSatisfy({(0...2).contains($0)}), !old.roster.isEmpty, old.scenery.valid {
                old.migrateLandscape()
                s.opts=old
            } else if prefs.double(forKey:"span")>0 {
                s.opts.width=max(0.4,min(1.6,prefs.double(forKey:"span")))
                s.opts.inset=max(-40,min(30,prefs.double(forKey:"inset")))
                s.opts.offset=prefs.double(forKey:"offset")
            }
            if let saved=prefs.data(forKey:"WinterDock.arcade.v1"),let shelf=try? JSONDecoder().decode(GameShelf.self,from:saved) {
                s.shelf=shelf
            }
            if let saved=prefs.data(forKey:"WinterDock.habitats.v1"),
               let ledger=try? JSONDecoder().decode(HabitatLedger.self,from:saved) {s.habitat=ledger}
            s.hero=s.first;s.pair();s.schedule()
        }
        s.opts.migrateLandscape()
        s.paused=NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        s.allowAuto = !s.paused
        s.reduceMotion=s.paused
        if !s.paused {s.enterHabitats()}
        if !verify, OpeningShow.claimFirstLaunch(prefs, settingsKey:key, reducedMotion:s.reduceMotion),
           !CommandLine.arguments.contains("--settings"), !CommandLine.arguments.contains("--about") {
            s.startOpening(firstLaunch:true)
        }
        panel.backgroundColor = .clear;panel.isOpaque=false
        panel.hasShadow=false;panel.ignoresMouseEvents=true
        panel.hidesOnDeactivate=false;panel.isReleasedWhenClosed=false
        panel.collectionBehavior=[.canJoinAllSpaces,.stationary,.ignoresCycle,.fullScreenNone]
        // Keep the scenery over the glass even while the Dock magnifies.
        panel.level=NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.dockWindow))+1)
        view.autoresizingMask=[.width,.height]
        panel.contentView=view
        s.changed={ [weak self] previous in
            guard let self else{return}
            self.s.optionsChanged(previous)
            self.updateAppearance()
            self.layout(reuse:true)
            self.saved?.cancel()
            let job=DispatchWorkItem { [weak self] in self?.store() }
            self.saved=job
            DispatchQueue.main.asyncAfter(deadline:.now()+0.25,execute:job)
        }
        s.shelfChanged={ [weak self] shelf in
            if self?.verify==false,let saved=try? JSONEncoder().encode(shelf) {
                self?.prefs.set(saved,forKey:"WinterDock.arcade.v1")
            }
        }
        s.habitatChanged={ [weak self] ledger in
            if self?.verify==false,let saved=try? JSONEncoder().encode(ledger) {
                self?.prefs.set(saved,forKey:"WinterDock.habitats.v1")
            }
        }
        s.sound={ [weak self] name in
            guard let self,!self.verify else {return}
            if name=="Firework" {self.firework?.play()}
            else if name=="StationWhistle" {self.whistle?.play()}
            else {NSSound(named:NSSound.Name(name))?.play()}
        }
        if let button=status.button {
            updateStatusIcon()
            button.toolTip="冬日小镇 \(AppIdentity.current.version)"
            button.target=self
            button.action=#selector(toggle)
        }
        let renderer=Scene(art:Bundle.main.url(forResource:"Parade",withExtension:"png")!)
        let preview=MiniScene(renderer)
        mini=preview
        var content=Controls(s:s,updates:updates,scene:renderer,preview:preview,
            start:{[weak self] mode in self?.run(mode)},
            special:{[weak self] mode,cast,late in self?.run(mode,cast:cast,late:late)},change:{[weak self] in self?.layout(reuse:true)},
            resume:{[weak self] in self?.pop.performClose(nil)},
            calibrate:{[weak self] in self?.beginCalibration()},
            replay:{[weak self] in self?.replayOpening()})
        content.replayFinale={ [weak self] in
            self?.beginFinale(replay:true)
        }
        if verify {
            // Exercise both links without launching the user's browser.
            content.projectLinkAction = OpenURLAction { [weak self] url in
                self?.checkedLinks.append(url)
                return .handled
            }
        }
        pop.contentViewController=NSHostingController(rootView:content)
        pop.contentSize=Controls.size
        pop.delegate=self
        pop.behavior = verify ? .applicationDefined : .transient
        pop.animates = !verify
        let ws=NSWorkspace.shared.notificationCenter
        ws.addObserver(self,selector:#selector(foregroundChanged),name:NSWorkspace.didActivateApplicationNotification,object:nil)
        ws.addObserver(self,selector:#selector(sleep),name:NSWorkspace.screensDidSleepNotification,object:nil)
        ws.addObserver(self,selector:#selector(wake),name:NSWorkspace.screensDidWakeNotification,object:nil)
        ws.addObserver(self,selector:#selector(resetLayout),name:NSWorkspace.activeSpaceDidChangeNotification,object:nil)
        NotificationCenter.default.addObserver(self,selector:#selector(screensChanged),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        for name in [NSWorkspace.didLaunchApplicationNotification,NSWorkspace.didTerminateApplicationNotification] {
            ws.addObserver(self,selector:#selector(dockChanged),name:name,object:nil)
        }
        layout()
        startClock()
        if !verify {
            updates.viewingAbout = { [weak self] in self?.pop.isShown == true && self?.s.tab == 4 }
            updates.start()
        }
        if finalePreview {
            beginFinale()
            if finale==nil {NSApp.terminate(nil)}
        } else if verify {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.55) { [self] in check() }
        } else if CommandLine.arguments.contains("--settings") || CommandLine.arguments.contains("--about") {
            if CommandLine.arguments.contains("--about") {s.tab=4}
            DispatchQueue.main.asyncAfter(deadline:.now()+0.55) { [self] in
                if !pop.isShown { toggle() }
            }
        }
    }
    func store(){
        if !verify,let data=try? JSONEncoder().encode(s.opts){prefs.set(data,forKey:key)}
    }
    func applicationWillTerminate(_ notification:Notification){updates.stop();s.activities.flush();s.flushHabitat();setCadence(0);store()}
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        if !pop.isShown {toggle()};return true
    }
    private func replayOpening() {
        pop.performClose(nil)
        s.startOpening()
        last=ProcessInfo.processInfo.systemUptime
        layout(reuse:true)
    }
    private func beginFinale(replay:Bool=false) {
        guard finale==nil,!asleep,s.show == .home,let anchor,
              let screen=NSScreen.screens.first(where:{$0.frame==anchor.display}),
              finalePreview || s.activities.claimFinale(replay:replay) else {return}
        pop.performClose(nil)
        dismissDockInput()
        s.dismissOpening()
        s.activities.resetPointer()
        view.dockFade=nil
        let dock=point(anchor.frame.midX,anchor.frame.maxY)
        let show=FinaleWindow(screen:screen,dock:dock,scene:view.scene,appearance:pop.appearance)
        finale=show
        show.onExit={ [weak self] in self?.endFinale() }
        last=ProcessInfo.processInfo.systemUptime
    }
    @objc private func foregroundChanged() {
        if let finale,finale.shouldYieldFocus {endFinale()}
    }
    private func endFinale() {
        guard let show=finale else {return}
        finale=nil
        show.dismiss()
        s.finaleLook=0
        view.needsDisplay=true
        last=ProcessInfo.processInfo.systemUptime
        nextLayout=0
        if finalePreview {NSApp.terminate(nil)}
    }
    @objc func toggle(){
        if finale != nil {endFinale();if finalePreview {return}}
        s.dismissOpening()
        dismissDockInput()
        s.activities.resetPointer()
        if view.calibration != nil {view.calibration=nil;layout()}
        if pop.isShown {pop.performClose(nil)}
        else if let button=status.button {
            if let app=NSWorkspace.shared.frontmostApplication,app.processIdentifier != ProcessInfo.processInfo.processIdentifier {
                priorApp=app
            }
            if s.invitation != nil {s.tab=0}
            pauseForFocusLoss()
            changingFocus=true
            updateAppearance()
            pop.show(relativeTo:button.bounds,of:button,preferredEdge:.minY)
            pop.contentViewController?.view.window?.makeKey()
            if s.tab == 4 { updates.markRead() }
            changingFocus=false
            syncInput()
        }
    }
    private func beginCalibration() {
        guard s.show == .home else {return}
        pop.performClose(nil)
        view.calibration=Calibration()
        layout()
    }
    func popoverDidClose(_ notification:Notification){updates.resetFeedback();last=ProcessInfo.processInfo.systemUptime;syncInput()}
    @objc func sleep(){endFinale();dismissDockInput();s.activities.cancel();s.activities.flush();pauseForFocusLoss();asleep=true;setCadence(0);panel.orderOut(nil);syncInput()}
    @objc func wake(){
        s.townWake(Date().timeIntervalSince1970)
        asleep=false
        updates.wake()
        screensChanged()
    }

    // Rebind independently of CADisplayLink. A disconnected screen may never
    // deliver the next frame, and macOS may move the Dock after the notification.
    @objc private func screensChanged() {
        endFinale()
        displayRetry?.cancel()
        dismissDockInput()
        view.calibration=nil
        view.dockFade=nil
        magnification=DockMagnification()
        dockTracking=DockTracking()
        anchor=nil
        dockFollow=DockFollow()
        windowOverlap=false
        waitingForDock=true
        last=ProcessInfo.processInfo.systemUptime
        refreshDisplays(0)
    }

    private func refreshDisplays(_ attempt:Int) {
        let delays = [0.15, 0.4, 1.0]
        if attempt >= delays.count { waitingForDock=false }
        layout()
        startClock()
        guard attempt < delays.count || NSScreen.screens.isEmpty else {
            displayRetry=nil
            return
        }
        let retry = DispatchWorkItem { [weak self] in self?.refreshDisplays(attempt+1) }
        displayRetry=retry
        DispatchQueue.main.asyncAfter(deadline:.now() + (attempt < delays.count ? delays[attempt] : 1), execute:retry)
    }
    @objc func resetLayout(){endFinale();dismissDockInput();s.activities.resetPointer();nextLayout=0;startClock()}
    @objc private func dockChanged(){nextLayout=0}
    func run(_ mode:Show?,cast:ArrivalCast = .all,late:Bool?=nil){
        if mode != .home || (s.round?.endless==true && !s.celebrating) {pop.performClose(nil)}
        if mode == .home && s.show.game {s.stopGame()}
        else if let mode {s.go(mode,cast:cast,late:late)}else{s.surprise()}
        last=ProcessInfo.processInfo.systemUptime
        layout(reuse:true)
    }
    private var priorApp:NSRunningApplication?
    private var changingFocus=false
    private lazy var keys:GameKeyWindow = {
        let win=GameKeyWindow(contentRect:box(0,0,1,1),styleMask:.borderless,backing:.buffered,defer:false)
        win.isReleasedWhenClosed=false;win.backgroundColor = .clear
        win.isOpaque=false;win.hasShadow=false;win.ignoresMouseEvents=true
        win.collectionBehavior=[.canJoinAllSpaces,.stationary,.ignoresCycle,.fullScreenNone]
        win.action={ [weak self] key,down in
            guard let self,self.keys.isKeyWindow,!self.pop.isShown,!self.asleep else {return}
            // Resolve key edges at arrival, including releases between display ticks.
            if !self.s.paused {self.update(ProcessInfo.processInfo.systemUptime)}
            self.s.key(key,down)
            self.view.needsDisplay=true
        }
        win.lost={ [weak self] in self?.pauseForFocusLoss() }
        return win
    }()
    private func pauseForFocusLoss() {
        guard !changingFocus,!pop.isShown,let g=s.round,g.keyboard,g.result==nil else {return}
        g.cancelInput();g.lostFocus=true;s.paused=true;view.needsDisplay=true
    }
    func applicationDidResignActive(_ notification:Notification) {
        if keys.isVisible {pauseForFocusLoss()}
    }
    private func syncKeys() {
        guard !changingFocus else {return}
        changingFocus=true
        defer {changingFocus=false}
        let playing=s.round?.keyboard==true && !s.celebrating
        let available=playing && !asleep && s.shown && !pop.isShown && panel.isVisible
        if !available || (s.paused && !keys.isKeyWindow) {
            if keys.isVisible {
                let restore=keys.isKeyWindow && NSApp.isActive && !playing && !pop.isShown
                keys.orderOut(nil)
                if restore && !verify,let priorApp,!priorApp.isTerminated {
                    priorApp.activate(options:[])
                }
            }
            if !playing && !pop.isShown {priorApp=nil}
            return
        }
        guard !keys.isVisible,!s.paused else {return}
        s.round?.lostFocus=false
        if let app=NSWorkspace.shared.frontmostApplication,app.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            priorApp=app
        }
        keys.setFrameOrigin(point(panel.frame.midX,panel.frame.minY+66))
        if #available(macOS 14.0,*) {NSApp.activate()}
        else {NSApp.activate(ignoringOtherApps:true)}
        keys.makeKeyAndOrderFront(nil)
        // If another application refused activation, stay paused until the
        // player explicitly resumes. Never reclaim focus on the next frame.
        DispatchQueue.main.asyncAfter(deadline:.now()+0.32) { [weak self] in
            guard let self,self.keys.isVisible,!self.keys.isKeyWindow else {return}
            self.pauseForFocusLoss()
        }
    }
    private func mousePad()->SnowPanel {
        let pad=SnowPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        pad.backgroundColor=NSColor.black.withAlphaComponent(0.005)
        pad.isOpaque=false;pad.hasShadow=false;pad.hidesOnDeactivate=false
        pad.isReleasedWhenClosed=false;pad.isMovable=false
        pad.collectionBehavior=panel.collectionBehavior
        // Magnified Dock icons still have priority over game and Option clicks.
        pad.level=NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.dockWindow))-1)
        return pad
    }
    private let dockInput=DockInputView()
    private lazy var dockPad:SnowPanel = {
        let pad=mousePad()
        dockInput.send={ [weak self] event in self?.dockEvent(event) }
        pad.contentView=dockInput
        return pad
    }()
    private func optionOnly(_ flags:NSEvent.ModifierFlags)->Bool {
        flags.intersection([.command,.control,.shift,.option]) == .option
    }
    private func dockPoint(_ mouse:CGPoint)->CGPoint {
        point(mouse.x-panel.frame.minX-view.sceneLeft,panel.frame.maxY-view.edge-mouse.y)
    }
    private func dismissDockInput() {
        s.activities.releaseOption()
        if dockPad.isVisible {dockPad.orderOut(nil)}
    }
    // The entire drawing window stays click-through. Only put a small
    // nonactivating window under the pointer while Option is held over a hit.
    private func syncDockInput(_ mouse:CGPoint,option:Bool,available:Bool) {
        let active=available && panel.isVisible && !asleep && !pop.isShown && view.calibration==nil
        guard s.armDock(dockPoint(mouse),option:option,available:active) else {
            if dockPad.isVisible {dockPad.orderOut(nil)}
            return
        }
        if dockPad.isVisible && (s.activities.press != nil || s.activities.episode?.hand != nil) {return}
        if !dockPad.frame.insetBy(dx:4,dy:4).contains(mouse) {
            dockPad.setFrame(box(mouse.x-8,mouse.y-8,16,16).integral,display:false)
        }
        if !dockPad.isVisible {dockPad.orderFrontRegardless()}
    }
    private func dockEvent(_ event:NSEvent) {
        let mouse=dockPad.convertPoint(toScreen:event.locationInWindow)
        let p=dockPoint(mouse)
        guard dockPad.isVisible else {return}
        let clearOfDock=anchor.map{!$0.hasDock || mouse.y >= $0.frame.maxY+4} ?? false
        syncDockInput(mouse,option:optionOnly(event.modifierFlags),available:clearOfDock)
        defer {view.needsDisplay=true}
        guard dockPad.isVisible else {return}
        switch event.type {
        case .leftMouseDown,.rightMouseDown:s.dockDown(p,right:event.type == .rightMouseDown)
        case .leftMouseDragged:s.touchDrag(p)
        case .leftMouseUp:s.touchUp(p)
        default:break
        }
    }
    private var pads=[SnowPanel]()
    private func syncInput() {
        syncKeys()
        let active=s.shown && !s.paused && !asleep && !pop.isShown && panel.isVisible
        let zones=active ? s.round?.zones(s.span) ?? []:[]
        if !active {s.round?.cancelInput()}
        while pads.count<zones.count {
            let pad=mousePad()
            let capture=GameMouseView()
            capture.send={ [weak self] type,screen in
                guard let self,let g=self.s.round,!self.s.paused,self.s.shown,!self.pop.isShown else {return}
                let x=screen.x-self.panel.frame.minX-self.view.sceneLeft
                let y=self.panel.frame.maxY-self.view.edge-screen.y
                g.input(type,point(x,y),self.s.span)
                self.view.needsDisplay=true
            }
            pad.contentView=capture
            pads.append(pad)
        }
        for (i,pad) in pads.enumerated() {
            guard i<zones.count else {if pad.isVisible {pad.orderOut(nil)};continue}
            let z=zones[i]
            let f=box(panel.frame.minX+view.sceneLeft+z.minX,panel.frame.maxY-view.edge-z.maxY,z.width,z.height).integral
            if pad.frame != f {pad.setFrame(f,display:false)}
            if !pad.isVisible {pad.orderFrontRegardless()}
        }
    }
    private func layout(reuse:Bool=false){
        defer {syncInput()}
        let now=ProcessInfo.processInfo.systemUptime
        nextLayout=now+(ProcessInfo.processInfo.isLowPowerModeEnabled ? 0.20:0.10)
        let checkOverlap=s.opts.smartOpacity.enabled && s.opts.smartOpacity.amount<1
        let resolved = reuse ? anchor : DockAnchor.find(below:panel.windowNumber,checkOverlap:checkOverlap).map {
            dockTracking.resolve($0,previous:anchor,mouse:NSEvent.mouseLocation,now:now)
        }
        guard let info=resolved, !waitingForDock || info.hasDock else {
            anchor=nil
            dockFollow=DockFollow()
            dismissDockInput()
            panel.orderOut(nil)
            return
        }
        let reacquired = anchor?.hasDock == false && info.hasDock
        anchor=info
        let base=info.frame, display=info.display, opts=s.opts
        let mode=s.show
        if mode != .home || s.opening != nil || !s.shown || s.paused || view.calibration != nil {dismissDockInput()}
        laidOut=mode
        let calibrating=view.calibration != nil
        let span=min(display.width-16,max(285,(opts.scenery.calibratedSpan ?? base.width)*opts.width))
        let label=opts.scenery.calibratedSpan != nil ? "已校准" : info.measured ? "跟随系统":(info.hasDock ? "居中估算":"屏幕下沿")
        if s.badge != label {s.badge=label}
        let middle=calibrating ? base.midX : max(display.minX+span/2,min(display.maxX-span/2,base.midX+opts.offset))
        let baseline=info.hasDock ? max(display.minY+22,base.maxY-opts.inset):display.minY+max(22,25-opts.inset)
        dockFollow.retarget(DockPlacement(left:middle-span/2,right:middle+span/2,baseline:baseline),
                            on:display,immediate:calibrating || reacquired)
        applyDockFrame(0)
        if let placement=dockFollow.current {
            windowOverlap=checkOverlap && s.overlapsWindow(at:placement,windows:info.appWindows)
        }
    }

    private func updateOpacity(_ dt:Double) {
        let m=s.activities
        let interacting=dockPad.isVisible || m.press != nil || m.lift != nil || m.hover != nil || s.response != nil
        let overlap=windowOverlap && s.allowsSmartOpacity && view.calibration==nil
        let target=s.opts.smartOpacity.target(overlap:overlap,interacting:interacting)
        sceneOpacity.advance(to:target,dt:dt,duration:s.reduceMotion ? 0.18:OpacityFade.sceneDuration)
        if panel.alphaValue != sceneOpacity.value {panel.alphaValue=sceneOpacity.value}
    }

    private func applyDockFrame(_ dt:Double) {
        dockFollow.advance(dt)
        guard let p=dockFollow.current,let info=anchor else {return}
        let mode=s.onStage,display=info.display
        s.span=p.width
        let upper:Double
        if s.opening != nil {upper=max(234,ceil(p.width*0.215)+38)}
        else if mode.tall {upper=max(185,display.maxY-p.baseline-3)}
        else if mode.game {upper=166}
        else if mode == .reunion {upper=ceil(p.width*0.215)}
        else if mode == .parade || mode == .midnight {upper=196}
        else if s.activities.episode != nil {upper=max(188,ceil(s.opts.size*2.15))}
        else {upper=max(144,ceil(s.opts.size*2.15))}
        showingScore=s.celebrating
        // Keep the transparent window's horizontal bounds stable. Only the
        // rendered origin and span move; AppKit never resizes the scene bitmap.
        let frame=showingScore ? display:box(display.minX,p.baseline-100,display.width,ceil(upper)+100)
        view.edge=showingScore ? frame.height/2:ceil(upper)
        view.sceneLeft=showingScore ? (frame.width-s.span)/2:p.left-display.minX
        if panel.frame != frame {panel.setFrame(frame,display:false)}
        if (!s.shown && view.calibration==nil) || asleep {panel.orderOut(nil)}
        else if !panel.isVisible {panel.orderFrontRegardless()}
        view.needsDisplay=true
    }
    @objc private func tick(){update(ProcessInfo.processInfo.systemUptime)}
    private func update(_ now:Double,mouse:CGPoint=NSEvent.mouseLocation){
        defer {if s.show.game {syncInput()}}
        guard !asleep,now>last else {return}
        let dt=min(0.18,now-last)
        last=now
        if let finale {
            setCadence(finale.waiting ? 15:30)
            finale.tick(dt)
            if s.finaleLook != finale.look {s.finaleLook=finale.look;view.needsDisplay=true}
            if finale.finished {endFinale()}
            return
        }
        let idle=s.paused || (!s.shown && !pop.isShown) || (s.opening == nil && s.onStage == .home && !s.live)
        let animating=dockFollow.moving || sceneOpacity.moving || view.dockFade != nil
        setCadence(idle && !animating ? 15:ProcessInfo.processInfo.isLowPowerModeEnabled ? 30:60)
        if pop.isShown {mini?.advance(dt)}
        if now>=hourCheck {
            hourCheck=now+10
            let hour=Calendar.current.component(.hour,from:Date())
            if hour != s.hour {s.hour=hour;updateAppearance();view.needsDisplay=true}
        }
        if var guide=view.calibration,let info=anchor {
            updateOpacity(dt)
            view.dockFade=magnification.release(dt:dt)
            let width=abs(mouse.x-info.frame.midX)*2
            let valid = width>=285 && width<=info.display.width-16 && mouse.y>=info.display.minY && mouse.y<info.frame.maxY+24
            let result=guide.sample(valid ? width.rounded():nil,elapsed:dt)
            if result != nil || guide.remaining<=0 {
                view.calibration=nil
                if let result {
                    var p=s.opts
                    p.scenery.calibratedSpan=result;p.width=1;p.offset=0
                    s.opts=p
                }
                layout()
            } else {view.calibration=guide;view.needsDisplay=true}
            return
        }
        if !s.shown {dismissDockInput();return}
        if now>=nextLayout {layout()}
        applyDockFrame(dt)
        guard let info=anchor,panel.isVisible else{return}
        if !pop.isShown,s.opening == nil,s.activities.album.finalePending==true {
            beginFinale()
            if finale != nil {return}
        }
        updateOpacity(dt)
        let cursor=dockPoint(mouse)
        // Use the pointer only to locate the probes. Proximity alone never fades the scene.
        if view.allowsDockFade && info.hasDock {
            view.dockFade=magnification.update(now:now,dt:dt,mouse:mouse,dock:info.frame,windowID:info.dockWindow) {
                NSWindow.windowNumber(at:$0,belowWindowWithWindowNumber:panel.windowNumber)
            }
        } else {
            view.dockFade=magnification.release(dt:dt)
        }
        let nearDock = !s.show.game && mouse.y<info.frame.maxY+4 && mouse.y>=info.display.minY && cursor.x > -18 && cursor.x<s.span+18
        syncDockInput(mouse,option:optionOnly(NSEvent.modifierFlags),available:!nearDock)
        if s.paused || (s.show.game && pop.isShown) {
            s.round?.cancelInput()
            return
        }
        let allowed = !pop.isShown && !nearDock && !verify
        if (s.opening != nil || s.activities.episode != nil) && pop.isShown {return}
        if s.activities.episode == nil && s.opening == nil && s.openingHint == 0 && now>=minuteCheck && allowed && s.allowAuto && s.show == .home && s.opts.frequency>0 {
            minuteCheck=now+60
            let date=Date()
            let parts=Calendar.current.dateComponents([.hour,.minute,.month,.day,.year],from:date)
            let stamp="\(parts.year!)-\(parts.month!)-\(parts.day!)"
            if parts.hour==22 && parts.minute==0 && prefs.string(forKey:"bedtime") != stamp {
                s.go(.midnight);prefs.set(stamp,forKey:"bedtime")
            }
            if parts.month==12 && parts.day==24 && parts.hour!>=18 && prefs.string(forKey:"paradeDate") != stamp {
                s.go(.reunion);prefs.set(stamp,forKey:"paradeDate")
            }
        }
        s.advance(dt,pointer:cursor,top:view.edge,allowed:allowed)
        if s.show != laidOut || showingScore != s.celebrating {layout(reuse:true)}
        if (s.invitation != nil) != lastInvite {
            lastInvite=s.invitation != nil
            updateStatusIcon(lastInvite)
        }
    }
    #if PANEL_PREVIEWS
    // Export only this process's view hierarchy in preview builds.
    @MainActor private func snapshot(_ host:NSView,name:String) {
        guard let ctrl=pop.contentViewController as? NSHostingController<Controls> else {return}
        // Draw a separate copy without the popover's transparent compositing layer.
        let model=Story(s.opts)
        model.hero=s.hero;model.tab=s.tab;model.hour=s.hour;model.shelf=s.shelf
        model.badge=s.badge;model.second=s.second;model.residentTime=s.residentTime
        let art=ctrl.rootView.scene
        let duplicate=NSHostingView(rootView:Controls(s:model,updates:updates,scene:art,preview:MiniScene(art),
                start:{_ in},special:{_,_,_ in},change:{},resume:{},calibrate:{},replay:{}))
        let window=NSWindow(contentRect:host.bounds,styleMask:.borderless,backing:.buffered,defer:false)
        window.appearance=host.effectiveAppearance
        window.isReleasedWhenClosed=false;window.ignoresMouseEvents=true
        window.contentView=duplicate
        window.setFrameOrigin(point(-10000,-10000))
        window.orderBack(nil)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.16) { [self] in
            renderSnapshot(duplicate,name:name)
            window.orderOut(nil)
        }
    }
    @MainActor private func renderSnapshot(_ host:NSView,name:String) {
        let path=URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("work/renders")
        host.layoutSubtreeIfNeeded()
        host.displayIfNeeded()
        guard let layer=host.layer,
              let ctx=CGContext(data:nil,width:Int(host.bounds.width*2),height:Int(host.bounds.height*2),
                    bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else {return}
        host.effectiveAppearance.performAsCurrentDrawingAppearance {
            ctx.scaleBy(x:2,y:2)
            ctx.setFillColor(NSColor.windowBackgroundColor.cgColor);ctx.fill(host.bounds)
            if host.isFlipped {ctx.move(0,host.bounds.height);ctx.scaleBy(x:1,y:-1)}
            layer.render(in:ctx)
            // A composited glass layer can return an empty snapshot.
            let data=ctx.data!.assumingMemoryBound(to:UInt8.self)
            if !stride(from:3,to:ctx.height*ctx.bytesPerRow,by:64).contains(where:{data[$0]>0}) {
                let target=NSGraphicsContext(cgContext:ctx,flipped:host.isFlipped)
                host.displayIgnoringOpacity(host.bounds,in:target)
            }
        }
        guard let image=ctx.makeImage() else {return}
        do {
            try FileManager.default.createDirectory(at:path,withIntermediateDirectories:true)
            try NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])?.write(to:path.appendingPathComponent(name+".png"))
        } catch {print("Preview error",error.localizedDescription)}
    }
    #endif
    private func segments(in view: NSView) -> [ChoiceBar] {
        if let segment = view as? ChoiceBar { return [segment] }
        return view.subviews.flatMap { segments(in: $0) }
    }
    private func sceneMenus(in view:NSView)->[NSPopUpButton] {
        if let menu=view as? NSPopUpButton {return [menu]}
        return view.subviews.flatMap{sceneMenus(in:$0)}
    }
    private func checkedMenus(_ host:NSView,_ names:[String])->[String:NSPopUpButton] {
        let menus=sceneMenus(in:host).filter {names.contains($0.identifier?.rawValue ?? "")}
        let views:[NSView]=menus + segments(in:host)
        let frames=views.map{$0.convert($0.bounds,to:host)}
        guard menus.count==names.count,frames.allSatisfy({frame in
            host.bounds.contains(frame) && frames.filter{$0.intersects(frame)}.count==1
        }) else {print("FAIL: controls",names,frames);exit(11)}
        return Dictionary(uniqueKeysWithValues:menus.map{($0.identifier!.rawValue,$0)})
    }
    private func pick(_ menu:NSPopUpButton,_ tag:Int) {
        guard menu.frame.width>=116, menu.isEnabled, menu.selectItem(withTag:tag),
              menu.sendAction(menu.action,to:menu.target) else {exit(10)}
    }
    // Only address the test popover. Do not move the system pointer.
    private func clickPanel(_ host:NSView,_ location:CGPoint) {
        guard let window=host.window else {exit(11)}
        let local=host.isFlipped ? location:point(location.x,host.bounds.height-location.y)
        for type in [NSEvent.EventType.leftMouseDown,.leftMouseUp] {
            let event=NSEvent.mouseEvent(with:type,location:host.convert(local,to:nil),modifierFlags:[],
                timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:window.windowNumber,
                context:nil,eventNumber:1,clickCount:1,pressure:1)!
            NSApp.postEvent(event,atStart:false)
        }
    }
    // Drive both new detail pages without saving the test model to user defaults.
    private func checkDisplayControls(_ host:NSView,done:@escaping ()->Void) {
        let original=s.opts
        let defaultAmount=SmartOpacity().amount
        let originalOverlap=windowOverlap
        func settle() {for _ in 0..<30 {updateOpacity(1/60)}}
        windowOverlap=false
        settle()
        precondition(panel.alphaValue==1)
        windowOverlap=true
        updateOpacity(1/30)
        precondition(panel.alphaValue>0.95 && panel.alphaValue<1)
        settle()
        precondition(abs(panel.alphaValue-defaultAmount)<0.001)
        s.activities.hover=s.hero
        updateOpacity(1/30)
        precondition(panel.alphaValue>defaultAmount && panel.alphaValue<defaultAmount+0.05)
        settle()
        precondition(panel.alphaValue==1)
        s.activities.hover=nil
        settle()
        s.opts.smartOpacity.enabled=false
        updateOpacity(1/30)
        precondition(panel.alphaValue>defaultAmount && panel.alphaValue<defaultAmount+0.05)
        settle()
        precondition(panel.alphaValue==1)
        s.opts=original
        windowOverlap=originalOverlap
        print("PASS: native scene fades on overlap, interaction and disabling smart opacity")
        s.opts.offset=18
        let steps:[(CGPoint,()->Bool)]=[
            (point(100,556),{true}),
            (point(315,594),{self.s.opts.offset==0}),
            (point(50,201),{true}),
            (point(100,590),{true}),
            (point(155,356),{self.s.opts.smartOpacity.amount<defaultAmount}),
            (point(344,483),{!self.s.opts.smartOpacity.fadeMagnifiedIcons}),
            (point(344,400),{!self.s.opts.smartOpacity.restoreOnInteraction}),
            (point(344,249),{!self.s.opts.smartOpacity.enabled}),
            (point(330,594),{self.s.opts.smartOpacity==SmartOpacity()}),
            (point(50,201),{true})
        ]
        func advance(_ index:Int) {
            guard index<steps.count else {
                s.opts=original
                print("PASS: alignment, smart opacity, switches, defaults and back navigation")
                done()
                return
            }
            let (p,check)=steps[index]
            clickPanel(host,p)
            DispatchQueue.main.asyncAfter(deadline:.now()+0.24) {
                guard check() else {print("FAIL: Dock display setting at",p);exit(17)}
                advance(index+1)
            }
        }
        advance(0)
    }
    private func awaitCheckActivation(_ attempts:Int=50,_ action:@escaping ()->Void) {
        guard !NSApp.isActive else {action();return}
        guard attempts>0 else {print("FAIL: native keyboard check could not activate its process");exit(15)}
        DispatchQueue.main.asyncAfter(deadline:.now()+0.1) { [self] in
            awaitCheckActivation(attempts-1,action)
        }
    }
    private func checkHeroLayout(_ host:NSView,done:@escaping ()->Void) {
        let heroes=Friend.selectable + [.santa]
        var baseline:[CGRect]?
        func select(_ index:Int) {
            guard index<heroes.count else {
                print("PASS: stable daily controls across eight heroes and return to Santa")
                checkLeadEditor(host,done:done)
                return
            }
            let hero=heroes[index]
            s.selectHero(hero)
            DispatchQueue.main.asyncAfter(deadline:.now()+0.12) { [self] in
                host.layoutSubtreeIfNeeded()
                let names=["lead","companion","activity","rotation"]
                let menus=checkedMenus(host,names)
                guard s.hero==hero, menus["lead"]!.selectedTag()==hero.rawValue,
                      menus["activity"]!.isEnabled == (hero == .santa),
                      menus["rotation"]!.isEnabled == s.opts.rotates,
                      menus["companion"]!.menu?.item(withTag:hero.rawValue)?.isEnabled==false else {exit(11)}
                let boxes=names.map {menus[$0]!.convert(menus[$0]!.bounds,to:host)}
                precondition(boxes[0].minX==boxes[2].minX && boxes[1].minX==boxes[3].minX &&
                             boxes[0].midY==boxes[1].midY && boxes[2].midY==boxes[3].midY &&
                             boxes.allSatisfy{$0.size==boxes[0].size && $0.width>=116})
                let controls:[NSView]=segments(in:host) + names.map{menus[$0]!}
                let frames=[host.bounds] + controls.map{$0.convert($0.bounds,to:host)}
                if let baseline,frames != baseline {
                    print("FAIL: hero switch moved daily controls",hero.name,baseline,frames)
                    exit(11)
                }
                baseline=frames
                select(index+1)
            }
        }
        select(0)
    }
    private func checkLeadEditor(_ host:NSView,done:@escaping ()->Void) {
        let menus=checkedMenus(host,["lead","companion","activity","rotation"])
        let lead=menus["lead"]!,partner=menus["companion"]!
        pick(lead,SceneMenu.allLeads)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.12) { [self] in
            precondition(partner.menu?.item(withTag:Story.inheritPartner)?.isHidden==true)
            pick(partner,Story.randomPartner)
            pick(lead,Friend.rabbit.rawValue)
            DispatchQueue.main.asyncAfter(deadline:.now()+0.12) { [self] in
                precondition(partner.selectedTag()==Story.inheritPartner && !menus["activity"]!.isEnabled)
                precondition(partner.menu?.item(withTag:Friend.rabbit.rawValue)?.isEnabled==false)
                precondition(partner.menu?.item(withTag:Friend.santa.rawValue)?.isEnabled==true)
                pick(partner,Friend.santa.rawValue)
                precondition(s.opts.effectivePartner(for:.rabbit)==Friend.santa.rawValue)
                precondition(s.hero == .santa && s.second == .robin)
                pick(partner,Story.inheritPartner)
                precondition(s.opts.effectivePartner(for:.rabbit)==Story.randomPartner)
                s.setPartner(Story.noPartner,for:nil)
                pick(lead,Friend.santa.rawValue)
                print("PASS: editing global and individual partners without changing the current cast")
                done()
            }
        }
    }
    private func checkJournalNavigation(_ host:NSView,dark:Bool,done:@escaping ()->Void) {
        func headerFrames() -> [CGRect] {
            host.layoutSubtreeIfNeeded()
            guard let window=host.window, let mini, mini.window===window,
                  let tabs=segments(in:host).first(where:{$0.identifier?.rawValue=="栏目"}) else {exit(16)}
            return [window.frame,host.bounds,mini.convert(mini.bounds,to:host),tabs.convert(tabs.bounds,to:host)]
        }
        let daily=headerFrames()
        // --check uses an isolated model without an album save callback.
        let prior=s.activities.album
        s.activities.album.found=Set(Secret.allCases.map(\.id))
        s.objectWillChange.send()
        // The entire journal row opens the same page, including the space between labels.
        clickPanel(host,point(dark ? 196:315,598))
        DispatchQueue.main.asyncAfter(deadline:.now()+0.26) { [self] in
            guard let group=segments(in:host).first(where:{$0.identifier?.rawValue=="图鉴分类"}) else {
                print("FAIL: journal entry");exit(16)
            }
            let journal=headerFrames()
            #if PANEL_PREVIEWS
            renderSnapshot(host,name:"journal-\(dark ? "dark":"light")")
            #endif
            for tab in [1,2,0] {group.press(tab);precondition(group.selected==tab)}
            clickPanel(host,point(38,199))
            DispatchQueue.main.asyncAfter(deadline:.now()+0.24) { [self] in
                let returned=headerFrames()
                guard segments(in:host).contains(where:{$0.identifier?.rawValue=="主角选择"}),
                      daily==journal, daily==returned else {
                    print("FAIL: journal round trip",daily,journal,returned);exit(16)
                }
                s.activities.album=prior
                s.objectWillChange.send()
                print("PASS: journal entry, categories and return with stable window, banner and tabs")
                done()
            }
        }
    }
    private func checkCustomScenery(_ host:NSView,dark:Bool) {
        let menus=checkedMenus(host,["building","accessory","terrain"])
        precondition(menus["terrain"]!.menu?.item(withTag:Terrain.local.rawValue)==nil)
        pick(menus["accessory"]!,Building.berries.rawValue)
        precondition(s.opts.scenery.accessory == Building.berries.rawValue)
        pick(menus["building"]!,Building.fire.rawValue)
        pick(menus["terrain"]!,Terrain.wood.rawValue)
        precondition(s.building == .fire && s.terrain == .wood)
        pick(menus["accessory"]!,-1)
        pick(menus["building"]!,-1)
        pick(menus["terrain"]!,-1)
        let position=segments(in:host).first{$0.identifier?.rawValue=="建筑位置"}!
        position.press(dark ? 0:1)
        precondition(s.opts.scenery.position==(dark ? 0:1))
        print("PASS: custom scenery, follow hero and local range")
    }
    func check(){
        setvbuf(stdout,nil,_IOLBF,0)
        print("Dock",anchor?.frame as Any,"measured",anchor?.measured as Any,"overlap",windowOverlap)
        print("status",String(describing:status.button?.window?.frame),"content",String(describing:pop.contentViewController?.view.bounds))
        precondition(panel.ignoresMouseEvents && !panel.canBecomeKey)
        let dockLevel=Int(CGWindowLevelForKey(.dockWindow))
        precondition(panel.level.rawValue>dockLevel && dockPad.level.rawValue<dockLevel)
        print("PASS: scene above Dock, input pads below Dock")
        // Exercise the most crowded menu configuration in the ephemeral test model.
        for (i,mode) in Show.games.enumerated() {s.shelf.records[mode.key(true)]=[14850,5500,2100,3820,920][i]}
        s.selectHero(.santa)
        s.opts.theme=1
        s.opts.scenery.time=1
        print("Menu symbol:",status.button?.image?.size ?? .zero)
        toggle()
        func checkPage(_ index:Int) {
            let tab=index%5, dark=index>=5
            func nextPage() {
                DispatchQueue.main.asyncAfter(deadline:.now()+0.25) {
                    if index==9 {finishPanelChecks()} else {checkPage(index+1)}
                }
            }
            if index==5 {s.opts.theme=2;s.opts.scenery.time=2}
            guard let host=pop.contentViewController?.view,
                  let control=segments(in:host).first(where:{$0.labels.first=="日常"}) else {exit(5)}
            if tab == 0 {
                // A different fixture for each appearance, always ahead of the build.
                let parts = AppIdentity.current.version.split(separator: ".")
                let next = "\(parts[0]).\(Int(parts[1])! + (dark ? 2 : 1)).0"
                let release = AppIdentity.repository.appendingPathComponent("releases/tag/v\(next)")
                updates.receive(release, status: 200)
                precondition(updates.unread && updates.available == next)
            }
            precondition(updates.unread)
            control.press(tab)
            guard s.tab==tab else {exit(6)}
            precondition(updates.unread == (tab != 4) && updates.available != nil)
            if tab == 4 { print("PASS: selecting About clears only the badge and keeps the version") }
            DispatchQueue.main.asyncAfter(deadline:.now()+0.53){ [self] in
                guard let host=pop.contentViewController?.view, host.window?.isVisible == true else {exit(2)}
                let style = host.effectiveAppearance.bestMatch(from:[.aqua,.darkAqua])
                let pickers=segments(in:host)
                print("Page",tab,style?.rawValue ?? "unknown",host.bounds,pickers.map{$0.frame.size})
                fflush(stdout)
                guard pickers.count == [2,5,3,4,1][tab],pickers.allSatisfy({$0.frame.width>=130}) else {exit(7)}
                let areas=pickers.map{$0.convert($0.bounds,to:host)}
                precondition(areas.allSatisfy{frame in host.bounds.contains(frame) && areas.filter{$0.intersects(frame)}.count==1})
                func press(_ name:String,_ index:Int) {
                    guard let control=pickers.first(where:{$0.identifier?.rawValue==name}) else {exit(8)}
                    control.press(index)
                    precondition(control.selected==index)
                }
                switch tab {
                case 0:
                    let menus=checkedMenus(host,["lead","companion","activity","rotation"])
                    let partner=menus["companion"]!
                    precondition(partner.menu?.item(withTag:Friend.santa.rawValue)?.isEnabled==false)
                    pick(partner,Friend.robin.rawValue)
                    precondition(s.second == .robin)
                    pick(menus["activity"]!,Activity.read.rawValue)
                    precondition(s.habitat.time(.santa)==70 && s.habitatFrame(.santa).phase==nil)
                    pick(menus["activity"]!,Activity.auto.rawValue)
                    precondition(s.habitatFrame(.santa).phase != nil && s.second == .robin)
                    press("主角选择",dark ? 1:0)
                    precondition((s.opts.pinned != nil) != dark)
                    let pin=point(dark ? 243:152,560)
                    clickPanel(host,pin)
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.22) { [self] in
                        precondition(s.residence == (dark ? .parade:.reunion))
                        clickPanel(host,pin)
                        DispatchQueue.main.asyncAfter(deadline:.now()+0.22) { [self] in
                            precondition(s.opts.resident==nil && s.show == .home)
                            print("PASS: partner, rotation, Santa rest/replay, pin and unpin")
                            checkHeroLayout(host) { [self] in checkJournalNavigation(host,dark:dark,done:nextPage) }
                        }
                    }
                case 1:
                    press("时间",dark ? 2:1)
                    press("灯光",dark ? 2:1)
                    press("活动范围",1)
                    precondition(s.terrain == .local)
                    press("活动范围",0)
                    precondition(s.night==dark && s.lit != dark && s.terrain != .local)
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.20) { [self] in
                        clickPanel(host,point(130,546))
                        DispatchQueue.main.asyncAfter(deadline:.now()+0.25) { [self] in
                            checkCustomScenery(host,dark:dark)
                            nextPage()
                        }
                    }
                case 2:
                    press("操作方式",dark ? 1:0)
                    press("游戏模式",dark ? 1:0)
                    precondition((s.opts.keyboard==true)==dark && (s.opts.endless==true)==dark)
                    nextPage()
                case 4:
                    let info = AppIdentity.current
                    precondition(!info.author.isEmpty && info.author != "未填写" && info.summary.hasSuffix("作者：\(info.author)"))
                    checkedLinks.removeAll()
                    clickPanel(host,point(169,409))
                    clickPanel(host,point(148,557))
                    clickPanel(host,point(249,557))
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.5) { [self] in
                        let base = AppIdentity.repository
                        guard let version=updates.available,
                              checkedLinks == [AppIdentity.installer(for:version), AppIdentity.history, base],
                              base.scheme == "https", base.host == "github.com",
                              AppIdentity.history.path == base.path + "/releases",
                              AppIdentity.latestRelease.path == base.path + "/releases/latest",
                              AppIdentity.builds.path == base.path + "/actions/workflows/dmg.yml" else {
                            print("FAIL: About link destinations", checkedLinks)
                            exit(18)
                        }
                        print("PASS: About links to the displayed version's DMG, history and repository without opening browser")
                        nextPage()
                    }
                default:
                    press("环境动效速度",dark ? 1:2)
                    press("自动彩蛋",dark ? 0:1)
                    precondition(s.opts.speedIndex==(dark ? 1:2) && s.opts.frequency==(dark ? 0:1))
                    clickPanel(host,point(344,325))
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.35) { [self] in
                        precondition(s.opts.showsCountdown == dark)
                        print("PASS: motion, timed surprises and countdown")
                        checkDisplayControls(host) { [self] in
                            clickPanel(host,point(344,360))
                            DispatchQueue.main.asyncAfter(deadline:.now()+0.27) { [self] in
                                guard let choices=segments(in:host).first(where:{$0.identifier?.rawValue=="日常小故事"}) else {
                                    print("FAIL: interaction preferences");exit(16)
                                }
                                #if PANEL_PREVIEWS
                                renderSnapshot(host,name:"story-options-\(dark ? "dark":"light")")
                                #endif
                                for option in [0,1,2] {choices.press(option);precondition(s.opts.storyFrequency==option)}
                                print("PASS: interaction preferences and story frequency")
                                nextPage()
                            }
                        }
                    }
                }
                guard style == (dark ? .darkAqua : .aqua), host.bounds.size == Controls.size else {exit(3)}
                #if PANEL_PREVIEWS
                DispatchQueue.main.asyncAfter(deadline:.now()+0.13) { [self] in
                    guard s.tab==tab else{return}
                    snapshot(host,name:"native-\(dark ? "dark":"light")-\(tab)")
                }
                #endif
            }
        }
        func finishPanelChecks() {
            print("settings:",pop.isShown,"visible:",panel.isVisible,"rendered:",view.frames)
            guard pop.isShown && view.frames>0 else {
                print("Check failed: popover or overlay not visible")
                fflush(stdout)
                exit(2)
            }
            s.opts.theme=0
            s.opts.scenery.time=2
            precondition(pop.appearance?.bestMatch(from:[.aqua,.darkAqua]) == .darkAqua)
            s.opts.scenery.time=1
            precondition(pop.appearance==nil)
            print("PASS: automatic dark appearance at night and return to system by day")
            pop.performClose(nil)
            if CommandLine.arguments.contains("--panel-only") {
                print("PASS: light and dark settings panels")
                panel.orderOut(nil)
                NSApp.terminate(nil)
                return
            }
            // Exercise the same action as the About button without sending
            // events to the user's desktop or touching their preferences.
            let controls = (pop.contentViewController as! NSHostingController<Controls>).rootView
            let original=s.activities.album
            s.activities.album.found=Set(Secret.allCases.map(\.id))
            let completed=s.activities.album
            controls.replayFinale()
            guard let show=finale else {preconditionFailure("Missing journal finale")}
            show.checkWindows()
            show.skip()
            show.checkWindows()
            precondition(show.waiting)
            show.leave()
            show.tick(3.1)
            precondition(show.finished && s.activities.album==completed)
            endFinale()
            precondition(s.finaleLook==0 && !dockPad.isVisible)
            s.activities.album.finalePending=true
            update(last+0.04)
            precondition(finale != nil && s.activities.album.finalePending==nil)
            endFinale()
            update(last+0.04)
            precondition(finale==nil)
            s.activities.album=original
            print("PASS: journal replay, transparent non-key windows, skip, hold, exit and restore")
            controls.replay()
            precondition(s.opening != nil && !panel.canBecomeKey)
            func hoverDock() {
                let mouse=point(panel.frame.minX+view.sceneLeft+s.span/2,anchor!.frame.midY)
                update(last+1.0/30,mouse:mouse)
                for _ in 0..<30 {updateOpacity(1/60)}
                precondition(panel.isVisible && panel.alphaValue==1 && panel.ignoresMouseEvents && !dockPad.isVisible)
            }
            hoverDock()
            precondition(s.opening!.elapsed>0)
            s.advance(12,pointer:.zero,top:view.edge)
            view.display()
            precondition(s.round == nil && !keys.isVisible && !pads.contains(where:{$0.isVisible}))
            precondition(panel.ignoresMouseEvents && !s.interact(at:point(s.span/2,-16)))
            precondition(s.opening != nil)
            toggle()
            precondition(pop.isShown && s.opening == nil && s.show == .home && s.openingHint == 0)
            pop.performClose(nil)
            layout(reuse:true)
            print("PASS: opening replay, click-through game preview and menu access")
            var guide=Calibration()
            precondition(guide.sample(840,elapsed:0.1)==nil)
            precondition(guide.sample(899,elapsed:0.9)==nil)
            precondition(guide.sample(901,elapsed:1.05)==899)
            let w=s.span,frameWidth=panel.frame.width
            s.opts.width=0.79
            precondition(s.span==w && dockFollow.moving)
            for _ in 0..<90 {applyDockFrame(1/60)}
            precondition(w>s.span && panel.frame.width==frameWidth)
            let beforeOffset=view.sceneLeft
            s.opts.offset=41
            precondition(view.sceneLeft==beforeOffset)
            for _ in 0..<90 {applyDockFrame(1/60)}
            precondition(view.sceneLeft>beforeOffset+35 && panel.frame.width==frameWidth)
            print("PASS: Dock resize and offset retarget without jumping, stable window bounds and smooth presentation")
            s.opts.size=58
            s.setPinned(false)
            s.opts.roster=[.express,.santa]
            precondition(s.opts.roster.contains(s.hero))
            precondition(whistle != nil)
            run(.landing,cast:.all)
            precondition(s.duration==15 && panel.frame.height>300)
            run(.midnight,late:true)
            precondition(s.lateCat && s.duration==24 && panel.frame.height>=250)
            print("PASS: special cutaways, station whistle decoding, overlay heights")
            s.opts.keyboard=false
            run(.rescue)
            precondition(panel.frame.height>300)
            s.shown=false;layout(reuse:true)
            precondition(!panel.isVisible)
            run(.runner)
            s.paused=true
            let age=s.age
            tick();precondition(s.age==age)
            s.paused=false
            precondition(firework != nil)
            for endless in [false,true] {
                s.opts.endless=endless
                for game in Show.games {
                    run(game)
                    let g=s.round!
                    precondition(g.endless==endless && panel.ignoresMouseEvents && !panel.canBecomeKey)
                    for _ in 0..<95 {s.advance(1/20,pointer:point(100,-20),top:view.edge)}
                    syncInput();view.display()
                    let active=pads.filter{$0.isVisible}
                    precondition(active.count==g.zones(s.span).count)
                    precondition(active.allSatisfy{!$0.canBecomeKey && !$0.ignoresMouseEvents && $0.frame.minY>=panel.frame.maxY-view.edge})
                    if let pad=active.first {
                        func send(_ type:NSEvent.EventType,_ dx:Double=0) {
                            let loc=point(pad.frame.width/2+dx,pad.frame.height/2)
                            let e=NSEvent.mouseEvent(with:type,location:loc,modifierFlags:[],
                                timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:pad.windowNumber,
                                context:nil,eventNumber:1,clickCount:1,pressure:1)!
                            pad.sendEvent(e)
                        }
                        send(.leftMouseDown)
                        if game == .curling {
                            send(.leftMouseDragged,-53)
                            precondition(g.ice.power>0.39 && g.ice.launched==nil)
                        }
                        send(.leftMouseUp,game == .curling ? -53:0)
                        switch game {
                        case .hideCat:precondition(g.shuffle.opened != nil)
                        case .buildSnow:precondition(g.snow.dropAt != nil)
                        case .runner:precondition(g.run.jumped != nil && !g.run.held)
                        case .curling:precondition(g.ice.launched != nil && g.ice.power>0)
                        default:break
                        }
                    }
                    s.paused=true;syncInput()
                    precondition(!pads.contains{$0.isVisible})
                    s.paused=false;g.finish(0)
                    s.advance(0.1,pointer:.zero,top:view.edge)
                    layout(reuse:true)
                    precondition(s.celebrating && panel.frame == anchor?.display && !pads.contains{$0.isVisible})
                    precondition(view.edge==panel.frame.height/2 && panel.ignoresMouseEvents)
                    s.advance(1.4,pointer:.zero,top:view.edge);view.display()
                    s.advance(6,pointer:.zero,top:view.edge);layout(reuse:true)
                    precondition(s.show == .home && !showingScore)
                }
            }
            print("PASS: 10 game layouts, local mouse down/drag/up, pause, centred non-interactive result overlay and return")
            run(.home)
            s.opts.scenery=Landscape();s.opts.count=0;s.selectHero(.kitten)
            s.habitat.times[String(Friend.kitten.rawValue)]=70
            s.response=nil;s.responseCooldown=0
            layout(reuse:true)
            let target=point(s.homeX,-s.visitorSize*0.5)
            func screenAt(_ p:CGPoint)->CGPoint {
                point(self.panel.frame.minX+self.view.sceneLeft+p.x,self.panel.frame.maxY-self.view.edge-p.y)
            }
            func clickDock(_ p:CGPoint,right:Bool=false) {
                let mouse=screenAt(p)
                self.syncDockInput(mouse,option:true,available:true)
                let pad=self.dockPad
                precondition(pad.isVisible && !pad.canBecomeKey && pad.frame.contains(mouse))
                precondition(self.panel.ignoresMouseEvents && !self.panel.canBecomeKey)
                let events:[NSEvent.EventType]=right ? [.rightMouseDown,.rightMouseUp]:[.leftMouseDown,.leftMouseUp]
                for type in events {
                    let e=NSEvent.mouseEvent(with:type,location:pad.convertPoint(fromScreen:mouse),modifierFlags:[.option],
                        timestamp:0,windowNumber:pad.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)!
                    pad.sendEvent(e)
                }
            }
            precondition(!optionOnly([]) && !optionOnly([.command,.option]) && optionOnly(.option))
            syncDockInput(screenAt(target),option:false,available:true)
            precondition(!dockPad.isVisible && panel.ignoresMouseEvents)
            clickDock(target)
            precondition(s.activities.reaction?.type == .glance || s.response?.target.friend == .kitten)
            precondition(s.activities.episode==nil)
            syncDockInput(screenAt(point(target.x,-130)),option:true,available:true)
            precondition(!dockPad.isVisible)
            clickDock(target,right:true)
            if case .snack(.kitten,_)?=s.activities.episode?.kind {} else {preconditionFailure("food")}
            hoverDock()
            precondition(s.activities.episode!.age>0)
            print("PASS: Dock hover keeps opening and town episodes visible, playing and click-through")
            s.finishTown()
            let cat=s.habitatFrame(.kitten)
            let yarn=s.lifeObjects(cat).first{$0.0 == .toy}!
            clickDock(point(yarn.1,min(-8,yarn.2*cat.h)),right:true)
            if case .play(.kitten)?=s.activities.episode?.kind {} else {preconditionFailure("yarn")}
            s.finishTown()
            syncDockInput(screenAt(target),option:false,available:true)
            precondition(!dockPad.isVisible && panel.ignoresMouseEvents)
            s.response=nil;s.responseCooldown=0
            let buildingPoint=point(s.buildingX,-s.placeSize*0.5)
            clickDock(buildingPoint)
            precondition(s.response?.target.object == .building)
            syncDockInput(screenAt(buildingPoint),option:true,available:false)
            precondition(!dockPad.isVisible && !s.activities.optionActive)
            precondition(s.habitatTarget(at:point(s.span/2,30))==nil)
            print("PASS: native mouse coordinates, Option left/right clicks, food, toy, building, Dock pass-through and non-activating window")
            // Let the popover's asynchronous focus restoration finish before
            // starting the independent keyboard scenario.
            func checkKeyboard() {
                s.opts.keyboard=true
                run(.curling)
                DispatchQueue.main.asyncAfter(deadline:.now()+0.46) { [self] in
                    let g=s.round!
                    guard keys.isKeyWindow && g.keyboard && !s.paused && !pads.contains(where:{$0.isVisible}) else {
                        print("FAIL: keyboard focus: key=\(keys.isKeyWindow), visible=\(keys.isVisible), active=\(NSApp.isActive), keyboard=\(g.keyboard), paused=\(s.paused), lost=\(g.lostFocus), pads=\(pads.filter{$0.isVisible}.count), front=\(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none")")
                        exit(16)
                    }
                    func key(_ code:UInt16,_ down:Bool,_ repeated:Bool=false) {
                        let e=NSEvent.keyEvent(with:down ? .keyDown:.keyUp,location:.zero,modifierFlags:[],
                            timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:keys.windowNumber,context:nil,
                            characters:" ",charactersIgnoringModifiers:" ",isARepeat:repeated,keyCode:code)!
                        NSApp.sendEvent(e)
                    }
                    key(49,true);precondition(g.ice.charging != nil)
                    key(53,true);key(53,true,true);key(53,false);key(49,false)
                    precondition(s.paused && g.ice.launched==nil && g.ice.charging==nil)
                    key(53,true);key(53,false)
                    precondition(!s.paused)
                    key(49,true);g.advance(0.75,.zero,s.span);key(49,false)
                    precondition(g.ice.launched != nil && g.ice.power>0.5)
                    run(.rescue)
                    key(124,true);precondition(s.round!.steer==1)
                    key(124,false);precondition(s.round!.steer==0)
                    run(.hideCat)
                    s.round!.advance(5,.zero,s.span)
                    key(19,true);key(19,false)
                    precondition(s.round!.selection==1 && s.round!.shuffle.opened != nil)
                    run(.buildSnow)
                    key(49,true);key(49,false)
                    precondition(s.round!.snow.dropAt != nil)
                    run(.runner)
                    key(13,true);precondition(s.round!.run.held)
                    keys.orderOut(nil);syncInput()
                    precondition(s.paused && s.round!.lostFocus && !s.round!.run.held && !keys.isVisible)
                    toggle()
                    precondition(pop.isShown && s.paused)
                    s.paused=false;pop.performClose(nil);syncInput()
                    precondition(keys.isKeyWindow && !s.round!.lostFocus)
                    s.round!.finish(0);s.advance(0.1,pointer:.zero,top:view.edge)
                    layout(reuse:true)
                    precondition(!keys.isVisible && s.celebrating)
                    run(.home)
                    print("PASS: five keyboard layouts, held input, Esc, release on focus loss, resume and results")
                    print("PASS: controls, pointer pass-through, selection, resizing, games, pause, hide")
                    panel.orderOut(nil);NSApp.terminate(nil)
                }
            }
            DispatchQueue.main.asyncAfter(deadline:.now()+0.40) { [self] in
                awaitCheckActivation(50,checkKeyboard)
            }
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.25) {checkPage(0)}
    }
}
