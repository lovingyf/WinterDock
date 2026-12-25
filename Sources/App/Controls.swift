import SwiftUI
import AppKit
import ServiceManagement

private struct PanelCard: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    let radius:CGFloat
    let accent:Color?
    let interactive:Bool

    private var highContrast:Bool {contrast == .increased}
    private var shape:RoundedRectangle {RoundedRectangle(cornerRadius:radius,style:.continuous)}

    @ViewBuilder private func surface(_ content:Content) -> some View {
        if reduceTransparency || highContrast {
            content.background(Color(nsColor:.controlBackgroundColor),in:shape)
        } else if #available(macOS 26,*) {
            // Keep the labels and artwork in the glass foreground.
            content.glassEffect(interactive ? .clear.interactive():.clear,in:shape)
        } else {
            content.background(shape.strokeBorder(Color.primary.opacity(0.22),lineWidth:0.75))
        }
    }

    func body(content:Content) -> some View {
        surface(content).overlay {
            if let accent {
                shape.strokeBorder(accent,lineWidth:highContrast ? 2:1.25).allowsHitTesting(false)
            } else if reduceTransparency || highContrast {
                shape.strokeBorder(Color.primary.opacity(highContrast ? 0.6:0.18),lineWidth:1)
                    .allowsHitTesting(false)
            }
        }
    }
}

private extension View {
    func panelCard(_ radius:CGFloat=13, accent:Color?=nil, interactive:Bool=false) -> some View {
        modifier(PanelCard(radius:radius,accent:accent,interactive:interactive))
    }

    @ViewBuilder func panelButton(prominent: Bool = false) -> some View {
        if #available(macOS 26, *) {
            if prominent { buttonStyle(.glassProminent) }
            else { buttonStyle(.glass) }
        } else {
            if prominent { buttonStyle(.borderedProminent) }
            else { buttonStyle(.bordered) }
        }
    }

    @ViewBuilder func glassGroup() -> some View {
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: 5) { self }
        } else { self }
    }
}

// Native buttons share a moving system glass selection on macOS 26.
// Older systems keep AppKit's segmented control, including arrow navigation.
final class ChoiceBar:NSView {
    let labels:[String]
    let large:Bool
    var onPick:((Int)->Void)?
    private var buttons=[NSButton]()
    private var native:NSSegmentedControl?
    private var selectionView:NSView?
    private var material:NSView?
    private var contrast:NSView?
    private(set) var selected = -1
    override var intrinsicContentSize:NSSize { NSSize(width:NSView.noIntrinsicMetric,height:large ? 35:29) }
    init(_ title:String,_ labels:[String],_ large:Bool) {
        self.labels=labels;self.large=large
        super.init(frame:.zero)
        identifier=NSUserInterfaceItemIdentifier(title)
        setAccessibilityLabel(title)
        setContentHuggingPriority(.defaultLow,for:.horizontal)
        if #available(macOS 26,*) {
            wantsLayer=true
            let glass=NSGlassEffectView()
            glass.style = .regular
            let thumb=NSView()
            thumb.wantsLayer=true
            let tint=NSView()
            tint.wantsLayer=true
            thumb.addSubview(glass);thumb.addSubview(tint)
            material=glass;contrast=tint
            selectionView=thumb
            addSubview(thumb)
            for (i,label) in labels.enumerated() {
                let b=NSButton(title:label,target:self,action:#selector(hitButton(_:)))
                b.tag=i;b.isBordered=false;b.focusRingType = .default
                b.setButtonType(.momentaryPushIn)
                b.setAccessibilityRole(.radioButton)
                b.setAccessibilityLabel(label)
                b.lineBreakMode = .byClipping
                b.alignment = .center
                buttons.append(b);addSubview(b)
            }
            colors()
        } else {
            let row=NSSegmentedControl(labels:labels,trackingMode:.selectOne,target:self,action:#selector(hitNative(_:)))
            row.segmentDistribution = .fillEqually
            row.controlSize=large ? .large:.regular
            if !large {row.font = .systemFont(ofSize:labelSize)}
            row.setAccessibilityLabel(title)
            addSubview(row);native=row
        }
    }
    required init?(coder:NSCoder){fatalError()}
    private func colors(){
        guard let layer else {return}
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let dark=effectiveAppearance.bestMatch(from:[.aqua,.darkAqua]) == .darkAqua
            if let overlay=contrast?.layer {
                // Keep a legible foreground across light wallpaper, dark material,
                // increased contrast and reduced transparency.
                let fill=NSColor(srgbRed:0.13,green:0.28,blue:0.28,alpha:0.78)
                overlay.backgroundColor=dark ? fill.cgColor:NSColor.white.withAlphaComponent(0.36).cgColor
                overlay.borderColor=NSColor.white.withAlphaComponent(dark ? 0.21:0.52).cgColor
                overlay.borderWidth=0.75
            }
            layer.backgroundColor=NSColor.labelColor.withAlphaComponent(dark ? 0.105:0.075).cgColor
            layer.borderWidth=NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? 1:0
            layer.borderColor=NSColor.separatorColor.cgColor
        }
    }
    override func viewDidChangeEffectiveAppearance(){super.viewDidChangeEffectiveAppearance();colors()}
    private func rect(_ i:Int)->CGRect {
        let w=max(0,bounds.width-4)/Double(labels.count)
        let start=(Double(i)*w).rounded()
        let end=(Double(i+1)*w).rounded()
        return box(2+start,2,end-start,max(0,bounds.height-4))
    }
    override func layout(){
        super.layout()
        if let native { native.frame=bounds;return }
        layer?.cornerRadius=bounds.height/2
        for (index,b) in buttons.enumerated() {b.frame=rect(index)}
        if #available(macOS 26,*),let glass=material as? NSGlassEffectView, let thumb=selectionView, selected>=0 {
            thumb.frame=rect(selected)
            glass.frame=thumb.bounds
            contrast?.frame=thumb.bounds
            glass.cornerRadius=max(0,(bounds.height-4)/2)
            contrast?.layer?.cornerRadius=glass.cornerRadius
        }
    }
    private var labelSize:CGFloat {
        if large {return 13}
        return labels.count>=5 || labels.contains(where:{$0.count>=6}) ? 11:12
    }
    func update(_ index:Int) {
        guard labels.indices.contains(index),index != selected else{return}
        let animate=selected>=0 && window?.isVisible==true && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        selected=index
        native?.selectedSegment=index
        for (i,b) in buttons.enumerated(){
            b.font = .systemFont(ofSize:labelSize,weight:i==index ? .semibold:.regular)
            b.contentTintColor = i==index ? .labelColor:.secondaryLabelColor
            b.setAccessibilityValue(i==index ? 1:0)
        }
        if let thumb=selectionView {
            let prior=thumb.layer?.presentation()?.frame.midX ?? thumb.frame.midX
            thumb.frame=rect(index)
            if animate && bounds.width>0 {
                let movement=CABasicAnimation(keyPath:"position.x")
                movement.isAdditive=true
                movement.fromValue=prior-thumb.frame.midX;movement.toValue=0
                movement.timingFunction=CAMediaTimingFunction(name:.easeInEaseOut)
                movement.duration=0.19
                thumb.layer?.add(movement,forKey:"selection")
            }
        }
    }
    @objc private func hitNative(_ sender:NSSegmentedControl) {pick(sender.selectedSegment)}
    @objc private func hitButton(_ sender:NSButton) {pick(sender.tag)}
    private func pick(_ index:Int) {
        guard labels.indices.contains(index) else{return}
        update(index);onPick?(index)
    }
    func press(_ index:Int) {
        if let native {
            native.selectedSegment=index
            native.sendAction(native.action,to:native.target)
        } else {buttons[index].performClick(nil)}
    }
    override func keyDown(with event:NSEvent) {
        if event.keyCode==123 || event.keyCode==124 {
            pick((selected+labels.count+(event.keyCode==123 ? -1:1))%labels.count)
        } else {super.keyDown(with:event)}
    }
}
private struct Segments:NSViewRepresentable {
    let title:String
    let labels:[String]
    @Binding var selection:Int
    var large=false
    func makeNSView(context:Context)->ChoiceBar {ChoiceBar(title,labels,large)}
    func updateNSView(_ control:ChoiceBar,context:Context) {
        control.onPick={ [binding=$selection] in binding.wrappedValue=$0 }
        control.update(selection)
    }
    func sizeThatFits(_ proposal:ProposedViewSize,nsView:ChoiceBar,context:Context)->CGSize? {
        CGSize(width:proposal.width ?? 200,height:nsView.intrinsicContentSize.height)
    }
}

struct SceneMenu:NSViewRepresentable {
    let scene:Scene
    enum Kind:String { case building,terrain,lead,companion,accessory,activity,rotation }
    let kind:Kind
    static let allLeads = -1
    static let sceneAction = -1
    var lead:Friend?=nil
    var defaultPartner:Int=Story.noPartner
    @Binding var selection:Int
    @Environment(\.isEnabled) var isEnabled
    final class Handler:NSObject {
        var selected:Binding<Int>
        init(_ selected:Binding<Int>) {self.selected=selected}
        @objc func pick(_ sender:NSPopUpButton) {
            selected.wrappedValue=sender.selectedTag()
        }
    }
    func makeCoordinator()->Handler {Handler($selection)}
    func makeNSView(context:Context)->NSPopUpButton {
        let button=NSPopUpButton(frame:.zero,pullsDown:false)
        button.identifier=NSUserInterfaceItemIdentifier(kind.rawValue)
        if #available(macOS 26,*) {button.bezelStyle = .glass}
        func add(_ name:String, _ tag:Int, _ img:CGImage?=nil) {
            button.addItem(withTitle:name)
            button.lastItem?.tag=tag
            if let img {
                let factor=18/Double(max(img.width,img.height))
                button.lastItem?.image=NSImage(cgImage:img,size:CGSize(width:Double(img.width)*factor,height:Double(img.height)*factor))
            }
        }
        func separate() {
            let separator=NSMenuItem.separator()
            separator.tag=Int.min
            button.menu?.addItem(separator)
        }
        if [.building,.terrain,.accessory].contains(kind) {
            add("跟随主角",-1)
            button.lastItem?.image=NSImage(systemSymbolName:"link",accessibilityDescription:nil)
            if kind == .building {add("无建筑",-2)}
            if kind == .accessory {add("无配件",-2)}
            separate()
        }
        switch kind {
        case .lead:
            button.setAccessibilityLabel("配置主角")
            add("全部主角",Self.allLeads)
            separate()
            for f in Friend.selectable {add(f.name,f.rawValue,scene.image(f.icon))}
        case .rotation:
            button.setAccessibilityLabel("轮换间隔")
            add("每 5 分钟",2)
            add("每 15 分钟",1)
            add("每 25 分钟",0)
        case .companion:
            button.setAccessibilityLabel("搭档")
            add("跟随全局",Story.inheritPartner)
            add("无搭档",Story.noPartner)
            add("随机搭档",Story.randomPartner)
            add("随机组数",Story.randomCount)
            separate()
            button.menu?.autoenablesItems=false
            for f in Friend.allCases {add(f.name,f.rawValue,scene.image(f.icon))}
        case .activity:
            button.setAccessibilityLabel("主角动作")
            add("跟随场景",Self.sceneAction)
            add("来信与出发",Activity.auto.rawValue);add("在家休息",Activity.read.rawValue)
        case .accessory:
            button.setAccessibilityLabel("配件")
            for b in [Building.sack,.berries,.hay,.fish,.nest,.bell,.cone,.carrot,.fence,.parcels,.signal,.mailbox,.skis,.books,.sweets,.forest,.sleigh,.well] {
                add(b.name,b.rawValue,scene.places[b.rawValue])
            }
        case .building:
            button.setAccessibilityLabel("建筑")
            for b in Building.allCases.prefix(24) {add(b.name,b.rawValue,scene.places[b.rawValue])}
        case .terrain:
            button.setAccessibilityLabel("地形")
            for t in [Terrain.snow,.drifts,.grass,.ice,.rail,.wood,.icing] {add(t.name,t.rawValue)}
        }
        button.target=context.coordinator
        button.action=#selector(Handler.pick(_:))
        button.setContentHuggingPriority(.defaultLow,for:.horizontal)
        return button
    }
    func updateNSView(_ button:NSPopUpButton,context:Context){
        context.coordinator.selected=$selection
        if kind == .companion {
            let inherited=button.menu?.item(withTag:Story.inheritPartner)
            inherited?.isHidden=lead==nil
            let name=Friend(rawValue:defaultPartner)?.name ?? button.menu?.item(withTag:defaultPartner)?.title
            inherited?.title=defaultPartner==lead?.rawValue ? "默认 · 不配对":"默认 · "+(name ?? "无搭档")
            inherited?.toolTip="跟随「全部主角」的搭档设置"
            for entry in button.itemArray where !entry.isSeparatorItem {
                entry.isEnabled=entry.tag != lead?.rawValue
                if let friend=Friend(rawValue:entry.tag) {
                    entry.title=friend.name+(friend==lead ? "（主角）":"")
                }
            }
        } else if kind == .activity {
            for entry in button.itemArray {
                entry.isHidden=(entry.tag == Self.sceneAction) != (selection == Self.sceneAction)
            }
        }
        button.selectItem(withTag:selection)
        button.isEnabled=isEnabled
    }
    func sizeThatFits(_ proposal:ProposedViewSize,nsView:NSPopUpButton,context:Context)->CGSize? {
        CGSize(width:proposal.width ?? 126,height:nsView.intrinsicContentSize.height)
    }
}
struct TinyArt:View {
    var scene:Scene
    var part:Part
    var dimension:CGFloat=36
    var body:some View {
        Image(decorative:scene.parts[part]!,scale:1)
            .resizable().aspectRatio(contentMode:.fit).frame(width:dimension,height:dimension)
    }
}
final class MiniScene:NSView {
    let renderer:Scene
    let model=Story()
    var frozen=false
    init(_ renderer:Scene){self.renderer=renderer;super.init(frame:.zero);model.span=340;model.allowAuto=false}
    required init?(coder:NSCoder){fatalError()}
    override var isFlipped:Bool {true}
    func advance(_ dt:Double) {
        guard !frozen,window?.isVisible==true else {return}
        model.clock+=model.opts.rate*dt
        if let scene = model.residence {
            model.advanceResidence(scene,dt)
        } else {
            model.companionClock+=dt*min(1,max(0.65,model.opts.rate))
            model.journey+=model.opts.rate*dt
            model.advanceHabitat(model.opts.rate*dt,realTime:dt)
        }
        needsDisplay=true
    }
    // Keep the ground and scenery at a stable scale. Only the preview's actors
    // need a height limit, including their props and the full path of a jump.
    private let factor = 0.82
    func previewOptions(for story: Story) -> Preferences {
        func peak(_ friend: Friend) -> Double {
            switch friend {
            case .santa: return 1.8 // Flying sleigh and reindeer
            case .squirrel where story.hasScenery && story.building == .hollow: return 1.8
            case .express: return 1.57 // Completed gift tree, including the star
            case .rabbit, .ginger, .squirrel: return 1.32
            default: return 1.12
            }
        }
        let tallest = max(peak(story.hero), story.second.map(peak) ?? 0)
        let room = 38.0 // From below the countdown (73 pt) to the ground (111 pt).
        var options = story.opts
        options.size = options.resident == .parade ? 17 : min(options.size, room / (tallest * factor))
        return options
    }

    override func draw(_ dirtyRect:NSRect){
        guard let ctx=NSGraphicsContext.current?.cgContext else{return}
        model.span=bounds.width/factor
        let sky: [(Double, Double)] = [(0.32,0.31),(0.41,0.15),(0.54,0.28),(0.40,0.48),(0.24,0.56)]
        for (i, star) in sky.enumerated() where model.night {
            let pulse = pow((sin(model.clock * 2 + Double(i) * 1.7) + 1) / 2, 3)
            ctx.scope {
                ctx.move(bounds.width * star.0, bounds.height * star.1)
                ctx.setAlpha(0.38 + 0.62 * pulse)
                ctx.scaleBy(x: 0.4 + pulse, y: 0.4 + pulse)
                ctx.dot(0, 0, 1, 0xfffada)
                ctx.setFillColor(color(0xfffada, 0.78))
                ctx.fillEllipse(in: box(-0.45, -3, 0.9, 6))
                ctx.fillEllipse(in: box(-2.4, -0.45, 4.8, 0.9))
            }
        }
        ctx.scope {
            let reunion=model.residence == .reunion
            ctx.move(0,bounds.height-(reunion ? 10:17))
            ctx.scaleBy(x:factor,y:factor)
            renderer.stage(ctx,model,reunion ? 72:100,preview:true)
        }
    }
}
struct Scenery:NSViewRepresentable {
    @ObservedObject var s:Story
    let preview:MiniScene
    func makeNSView(context:Context)->MiniScene{preview}
    func updateNSView(_ view:MiniScene,context:Context) {
        view.model.habitat=s.habitat;view.model.response=s.response
        view.model.journey=s.journey;view.model.clock=s.clock;view.model.companionClock=s.companionClock
        view.model.opts=view.previewOptions(for:s)
        view.model.residentTime=s.residentTime
        view.model.hero=s.hero;view.model.second=s.second;view.model.hour=s.hour
        view.frozen=s.paused || s.show != .home || !s.shown
        view.needsDisplay=true
    }
}

private struct LoginItemControl:View {
    @State private var status:SMAppService.Status = .notRegistered
    @State private var failure:String?
    private let service=SMAppService.mainApp
    private func refresh(){status=service.status}
    private func setEnabled(_ enable:Bool) {
        failure=nil
        do {
            if enable {try service.register()} else {try service.unregister()}
        } catch {
            failure=error.localizedDescription
        }
        refresh()
    }
    var body:some View {
        HStack(spacing:8) {
            Text("登录时启动")
            if status == .requiresApproval {
                Button("在系统设置中允许"){SMAppService.openSystemSettingsLoginItems()}
                    .controlSize(.small).panelButton()
            }
            Spacer()
            Toggle("登录时启动",isOn:Binding(get:{status == .enabled || status == .requiresApproval},set:setEnabled))
                .labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
        .onAppear{refresh()}
        .onReceive(NotificationCenter.default.publisher(for:NSWindow.didBecomeKeyNotification)){_ in refresh()}
        .alert("无法更改登录时启动",isPresented:Binding(get:{failure != nil},set:{if !$0 {failure=nil}})) {
            Button("打开登录项"){SMAppService.openSystemSettingsLoginItems()}
            Button("好",role:.cancel){}
        } message:{Text(failure ?? "")}
    }
}

private struct ChristmasReadout: View {
    let scene: Scene
    let countdown: ChristmasCountdown

    private let gold = Color(red: 1, green: 0.89, blue: 0.60)

    private func field(_ value: Int, _ unit: String) -> some View {
        HStack(spacing: 2) {
            Text(verbatim: String(format: "%02d", value))
                .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(gold)
            Text(unit)
        }
    }

    private var spokenText: String {
        switch countdown {
        case .remaining(let days, let hours, let minutes):
            return "距离圣诞节还有\(days)天\(hours)小时\(minutes)分钟"
        case .christmas:
            return "圣诞快乐"
        }
    }

    var body: some View {
        HStack(spacing: 3) {
            TinyArt(scene: scene, part: .hat, dimension: 18)
            switch countdown {
            case .remaining(let days, let hours, let minutes):
                Text("距圣诞")
                field(days, "天")
                field(hours, "时")
                field(minutes, "分")
            case .christmas:
                Text("圣诞快乐")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(gold)
            }
        }
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(.white)
        .lineLimit(1)
        .shadow(color: .black.opacity(0.32), radius: 2, y: 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenText)
    }
}

struct Controls:View {
    static let size = CGSize(width: 394, height: 622)
    @Environment(\.colorScheme) private var scheme
    @Environment(\.timeZone) private var timeZone
    private var pine: Color {panelPine(scheme)}
    private var cranberry: Color {
        scheme == .dark ? Color(red: 0.82, green: 0.21, blue: 0.27) : Color(red: 0.78, green: 0.16, blue: 0.22)
    }
    @ObservedObject var s:Story
    @ObservedObject var updates:ReleaseUpdates
    let scene:Scene
    let preview:MiniScene
    let start:(Show?)->Void
    let special:(Show,ArrivalCast,Bool?)->Void
    let change:()->Void
    let resume:()->Void
    let calibrate:()->Void
    let replay:()->Void
    var replayFinale:()->Void = {}
    var projectLinkAction = OpenURLAction { _ in .systemAction }
    enum Detail { case none, scenery, alignment, journal, storyOptions, smart }
    @State var detail:Detail = .none
    @State private var highlight:Show?
    // Follow the on-stage lead until the user explicitly chooses whom to edit.
    @State private var editedLead:Int?
    @State private var copiedVersion=false
    func icon(_ name:String,_ text:String,_ action:@escaping ()->Void)->some View {
        Button(action:action) {
            Image(systemName:name).font(.system(size:14,weight:.medium))
                .frame(width:32,height:32).contentShape(Circle())
        }.buttonStyle(.plain).modifier(SkyButton()).foregroundStyle(.white).help(text).accessibilityLabel(text)
    }
    func slider(_ title:String,_ value:Binding<Double>,_ range:ClosedRange<Double>,_ step:Double,_ label:String)->some View{
        HStack(spacing:10){
            Text(title).frame(width:61,alignment:.leading)
            Slider(value:Binding(get:{value.wrappedValue},set:{value.wrappedValue=($0/step).rounded()*step}),in:range).accessibilityLabel(title).tint(pine)
            Text(label).monospacedDigit().foregroundStyle(pine).frame(width:52,alignment:.trailing)
        }.frame(height:23)
    }
    func options(_ text:String,_ value:Binding<Int>,_ names:[String],_ width:CGFloat=81)->some View {
        HStack(spacing:7){
            Text(text).fixedSize().frame(width:width,alignment:.leading)
            Segments(title:text,labels:names,selection:value)
        }
    }
    func toggle(_ name:String,_ isOn:Binding<Bool>)->some View{
        HStack{Text(name);Spacer();Toggle(name,isOn:isOn).labelsHidden().toggleStyle(.switch).controlSize(.small)}
    }
    private struct SkyButton: ViewModifier {
        @ViewBuilder func body(content: Content) -> some View {
            if #available(macOS 26, *) {
                content.glassEffect(.regular.interactive(), in: .circle)
            } else {
                content.background(.regularMaterial, in: Circle())
            }
        }
    }
    var banner: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors:s.night
                ? [Color(red:0.045,green:0.095,blue:0.19),Color(red:0.095,green:0.21,blue:0.33)]
                : [Color(red:0.17,green:0.41,blue:0.59),Color(red:0.42,green:0.68,blue:0.8)],
                startPoint:.topLeading,endPoint:.bottomTrailing)
            Scenery(s:s,preview:preview).allowsHitTesting(false)
            VStack(alignment: .trailing, spacing: 4) {
                HStack {
                    Text("冬日小镇")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.38), radius: 3, y: 1)
                    Spacer(minLength: 0)
                    HStack(spacing: 7) {
                        if let resident=s.residence {
                            icon("pin.slash", "取消常驻，回到日常") {s.toggleResidence(resident);change()}
                        } else if s.show == .home {
                            icon("arrow.triangle.2.circlepath", "换一位伙伴") {
                                editedLead=nil
                                s.choose(); s.shown = true; s.fade = 1; s.visit = 1; change()
                            }
                        } else {
                            icon("stop.fill", s.round?.endless == true && !s.celebrating ? "结算":"结束\(s.show.title)") { start(.home) }
                        }
                        icon(s.paused ? "play.fill" : "pause.fill", s.paused ? "继续" : "暂停") {
                            s.paused.toggle(); change()
                            if s.round?.keyboard==true && !s.paused {resume()}
                        }
                        icon(s.shown ? "eye" : "eye.slash", s.shown ? "隐藏装饰" : "显示装饰") {
                            s.shown.toggle(); change()
                        }
                        icon("power", "退出冬日小镇") { NSApp.terminate(nil) }
                    }.glassGroup()
                }
                TimelineView(.everyMinute) { tick in
                    if s.opts.showsCountdown, let value = ChristmasCountdown(at: tick.date, timeZone: timeZone) {
                        ChristmasReadout(scene: scene, countdown: value)
                    }
                }
                .frame(height: 24)
            }
            .environment(\.colorScheme, .dark)
            .padding(.leading, 20).padding(.trailing, 16).padding(.top, 13)
        }.frame(width: Self.size.width, height: 128).clipped()
    }
    private var choosingOne:Bool {s.opts.pinned != nil}

    private func showHero(_ friend:Friend) {
        editedLead=nil
        if s.show != .home {start(.home)}
        s.selectHero(friend)
        change()
    }

    private func portrait(_ friend:Friend)->some View {
        let selected=choosingOne ? s.hero==friend:s.opts.roster.contains(friend)
        let current=selected && s.hero==friend
        return Button {
            if choosingOne {showHero(friend)}
            else {s.toggleMember(friend)}
        } label:{
            VStack(spacing:2){
                Image(decorative:scene.image(friend.icon),scale:1)
                    .resizable().interpolation(.high).scaledToFit().frame(width:41,height:35)
                Text(friend.name).font(.system(size:12,weight:selected ? .semibold:.medium))
                    .foregroundStyle(current ? pine:Color.primary)
            }
            .frame(maxWidth:.infinity).frame(height:61)
            .panelCard(accent:current ? pine:nil,interactive:true)
            .overlay(alignment:.topTrailing) {
                if selected {
                    Image(systemName:"checkmark.circle.fill").font(.system(size:13,weight:.medium))
                        .foregroundStyle(pine).padding(5)
                }
            }
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .help(choosingOne ? "立即切换到"+friend.name:selected ? "移出轮换，至少保留一位":"加入轮换")
            .accessibilityLabel(friend.name).accessibilityValue(current ? "已选，正在出场":selected ? "已选":"未选")
            .accessibilityAddTraits(selected ? .isSelected:[])
            .contextMenu {
                if !choosingOne {Button("立即切换到"+friend.name) {showHero(friend)}}
            }
    }

    private var castHeader:some View {
        HStack(spacing:10) {
            Text("主角").font(.system(size:14,weight:.semibold))
            Segments(title:"主角选择",labels:["固定一位","轮流出场"],selection:Binding(
                get:{choosingOne ? 0:1},set:{editedLead=nil;s.setPinned($0==0);change()}))
        }.frame(height:29)
    }

    private func castField(_ label:String,_ menu:SceneMenu,enabled:Bool=true,help:String)->some View {
        HStack(spacing:6) {
            Text(label).frame(width:28,alignment:.leading)
            menu.disabled(!enabled).frame(maxWidth:.infinity).help(help)
        }.frame(maxWidth:.infinity)
    }

    private var partners:some View {
        let lead=Friend(rawValue:editedLead ?? s.hero.rawValue)
        let canAct=lead == .santa && (s.hero != .santa || s.live)
        let activity:Binding<Int> = Binding(get:{
            guard lead == .santa else {return SceneMenu.sceneAction}
            return s.opts.scenery.activity == .read ? Activity.read.rawValue:Activity.auto.rawValue
        },set:{value in
            if let action=Activity(rawValue:value) {s.setSantaActivity(action);change()}
        })
        let partner:Binding<Int> = Binding(get:{
            lead.map {s.opts.partnerChoice(for:$0)} ?? s.opts.defaultPartner
        },set:{s.setPartner($0,for:lead)})
        return VStack(spacing:0) {
            HStack(spacing:9) {
                castField("主角",SceneMenu(scene:scene,kind:.lead,selection:Binding(
                    get:{editedLead ?? s.hero.rawValue},set:{editedLead=$0})),
                    help:"选择要配置的主角，不切换当前场景。「全部主角」设置默认搭档")
                Divider().frame(height:16)
                castField("搭档",SceneMenu(scene:scene,kind:.companion,lead:lead,
                    defaultPartner:s.opts.defaultPartner,selection:partner),
                    help:lead == nil ? "为没有单独配置的主角设置默认搭档":"只设置这位主角的搭档，选「默认」可跟随全局")
            }.frame(height:31)
            Divider()
            HStack(spacing:9) {
                castField("动作",SceneMenu(scene:scene,kind:.activity,selection:activity),
                    enabled:canAct,help:canAct ? "设置圣诞老人出场时的动作":"动作跟随场景")
                Divider().frame(height:16)
                castField("轮换",SceneMenu(scene:scene,kind:.rotation,selection:$s.opts.mood),
                    enabled:s.opts.rotates,help:s.opts.rotates ? "所有主角共用的轮换间隔":"选择「轮流出场」并保留至少两位可轮换的主角")
            }.frame(height:31)
        }.padding(.horizontal,10).panelCard(11)
    }

    private func previewStory(_ id:Secret) {
        s.finishTown()
        s.playTown(.tale(id),preview:true)
        guard s.activities.episode != nil else {return}
        change()
        resume()
    }
    private var journalEntry:some View {
        Button {detail = .journal} label:{
            HStack(spacing:6) {
                if s.activities.album.complete {
                    Image(systemName:"star.fill").foregroundStyle(.yellow).accessibilityLabel("全收集")
                } else {Image(systemName:"book.fill")}
                Text("冬日图鉴").fontWeight(.semibold)
                Spacer()
                Text("已收集 \(s.activities.album.found.count)/\(Secret.allCases.count)")
                    .font(.system(size:11)).monospacedDigit()
                Image(systemName:"chevron.right").font(.system(size:10,weight:.semibold))
                    .accessibilityHidden(true)
            }
            .font(.system(size:12)).foregroundStyle(pine)
            .padding(.horizontal,10).frame(height:28)
            .background(pine.opacity(0.09),in:RoundedRectangle(cornerRadius:9,style:.continuous))
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .help(s.today)
    }
    private var storyOptions:some View {
        VStack(alignment:.leading,spacing:12) {
            Button {detail = .none} label:{Label("偏好设置",systemImage:"chevron.left")}
                .buttonStyle(.plain).foregroundStyle(pine)
            Text("伙伴互动").font(.headline)
            VStack(spacing:0) {
                options("日常小故事",$s.opts.storyFrequency,["关闭","偶尔","适中"]).frame(height:42)
                Divider()
                toggle("指针互动",$s.opts.reacts).frame(height:40)
            }.padding(.horizontal,12).panelCard()
            Text("日常点击会穿透到后面的窗口。按住 ⌥ Option 才能点选伙伴和道具，松开即可退出。")
                .foregroundStyle(.secondary).font(.caption)
            Divider()
            Label("在伙伴头顶来回轻扫，不用按键。",systemImage:"hand.draw")
            Label("按住 ⌥，长按橘猫或雪兔，再拖动放下。",systemImage:"hand.point.up")
            Label("按住 ⌥，点伙伴打招呼，右键点伙伴投喂。点场景里的道具，看看它会怎么回应。",systemImage:"sparkles")
            Label("伙伴空闲时会自己演完故事，不操作也能收集。",systemImage:"book.closed")
        }.fixedSize(horizontal:false,vertical:true)
    }

    @ViewBuilder private func variants(_ mode:Show)->some View {
        if mode == .landing {
            Button("全员空降") {start(.landing)}
            Button("伙伴结伴") {special(.landing,.companions(),nil)}
            Menu("单独降落") {
                ForEach(Friend.selectable,id:\.self) {f in
                    Button(f == .express ? "小熊":f.name) {special(.landing,.one(f),nil)}
                }
            }
        } else if mode == .midnight {
            Button("准时发车") {special(.midnight,.all,false)}
            Button("等等橘猫") {special(.midnight,.all,true)}
        }
    }

    @ViewBuilder private func encoreAction(_ mode:Show)->some View {
        if let resident=ResidentScene(mode) {
            let active=s.opts.resident==resident
            Button {
                s.toggleResidence(resident)
                change()
            } label:{
                HStack(spacing:3) {
                    Image(systemName:active ? "pin.fill":"pin").font(.system(size:10,weight:.medium))
                    Text(active ? "已常驻":"设为常驻")
                }.font(.system(size:11.5,weight:.medium))
                    .foregroundStyle(pine)
                    .frame(maxWidth:.infinity).frame(height:24)
                    .background(pine.opacity(active ? 0.17:0.075),in:Capsule())
                    .contentShape(Capsule())
            }.buttonStyle(.plain)
                .help(active ? "取消常驻，回到之前的日常":"常驻后，演出结束时伙伴会留下来歇脚。一次只能常驻一个场景。")
                .accessibilityLabel((active ? "取消常驻":"设为常驻")+mode.title)
                .accessibilityAddTraits(active ? .isSelected:[])
        } else {
            Menu { variants(mode) } label:{
                HStack(spacing:3) {
                    Text(mode == .landing ? "降落方式":"发车方式")
                    Image(systemName:"chevron.down").font(.system(size:9,weight:.medium))
                }.frame(maxWidth:.infinity).frame(height:24).contentShape(Rectangle())
            }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
            .font(.system(size:11.5)).foregroundStyle(.secondary)
            .help("选择一种方式立即播放")
        }
    }

    private func encore(_ mode:Show,_ index:Int)->some View {
        let over=highlight == mode
        let active=s.opts.resident?.show == mode
        let artWidth:CGFloat=62
        return VStack(spacing:3){
            Button {start(mode)} label:{
                VStack(spacing:0){
                    // All four illustrations share one transparent 3:1 sheet.
                    Image(decorative:scene.encores,scale:1).resizable().interpolation(.high)
                        .frame(width:artWidth*4,height:artWidth*4/3)
                        .offset(x:(1.5-CGFloat(index))*artWidth + (index < 2 ? 3 : 0))
                        .frame(width:artWidth,height:59).clipped()
                        .mask(RoundedRectangle(cornerRadius:9).padding(1).blur(radius:2))
                        .allowsHitTesting(false)
                    HStack(spacing:4){
                        Image(systemName:"play.circle.fill").font(.system(size:13)).foregroundStyle(pine)
                        Text(mode.title).font(.system(size:11.5,weight:.medium))
                            .foregroundStyle(over ? pine:Color.primary).fixedSize()
                    }.frame(height:20)
                }.frame(maxWidth:.infinity).contentShape(Rectangle())
            }.buttonStyle(.plain).help("播放一次"+mode.title)
                .accessibilityLabel("播放一次"+mode.title)
                .contextMenu {variants(mode)}
            encoreAction(mode).frame(height:24).padding(.horizontal,6)
        }
        .padding(.bottom,4).panelCard(accent:over || active ? pine:nil)
        .onHover {inside in
            if inside {highlight=mode} else if highlight==mode {highlight=nil}
        }
    }

    private var daily:some View {
        let encores=Show.encores
        let grid=Array(repeating:GridItem(.flexible(),spacing:7),count:4)
        return VStack(alignment:.leading,spacing:0) {
            castHeader.padding(.bottom,6)
            LazyVGrid(columns:grid,spacing:7) {
                ForEach(Friend.selectable,id:\.self) {portrait($0)}
            }
            Text("搭档设置").font(.system(size:14,weight:.semibold))
                .padding(.horizontal,2).frame(height:27).accessibilityAddTraits(.isHeader)
            partners
            HStack(spacing:10) {
                Text("点播彩蛋").font(.system(size:14,weight:.semibold))
                Spacer()
                if let invitation=s.invitation {
                    Button {start(invitation)} label:{Label("接受邀请",systemImage:"gift.fill")}
                        .buttonStyle(.plain).font(.system(size:12)).foregroundStyle(pine).help(invitation.title)
                }
                if s.activities.episode != nil {
                    Button("结束小故事") {s.finishTown()}
                        .buttonStyle(.plain).font(.system(size:12)).foregroundStyle(pine)
                } else if s.show != .home {
                    Button(s.round?.endless==true && !s.celebrating ? "结算":"结束"+s.show.title) {start(.home)}
                        .buttonStyle(.plain).font(.system(size:12)).foregroundStyle(pine)
                }
            }.padding(.horizontal,2).frame(height:27)
            LazyVGrid(columns:grid) {
                ForEach(encores.indices,id:\.self) {i in encore(encores[i],i)}
            }
            Spacer(minLength:8)
            journalEntry
        }
    }

    private func heading(_ name:String)->some View {
        Text(name).font(.system(size:12,weight:.semibold)).foregroundStyle(.secondary)
            .padding(.leading,4).frame(maxWidth:.infinity,alignment:.leading).frame(height:16)
    }

    private var disclosure:some View {
        Image(systemName:"chevron.right").font(.system(size:11,weight:.semibold)).foregroundStyle(.secondary)
    }

    private func back(_ title:String)->some View {
        Button {detail = .none} label:{
            Label(title,systemImage:"chevron.left").font(.system(size:14,weight:.semibold))
                .frame(height:29).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(pine).help("返回")
    }

    private var selectedBuilding:Binding<Int> {
        Binding(get:{s.opts.scenery.landmarks ? (s.opts.scenery.building?.rawValue ?? -1) : -2},set:{value in
            var config=s.opts.scenery
            config.landmarks=value != -2
            config.building=Building(rawValue:value)
            s.opts.scenery=config
        })
    }

    private func sceneRow(_ name:String,_ kind:SceneMenu.Kind,_ selection:Binding<Int>)->some View {
        HStack {
            Text(name)
            Spacer()
            SceneMenu(scene:scene,kind:kind,selection:selection).frame(width:210)
        }.frame(height:46)
    }

    private var customScenery:some View {
        VStack(alignment:.leading,spacing:12) {
            back("自定义布景")
            VStack(spacing:0) {
                sceneRow("建筑",.building,selectedBuilding)
                if s.opts.scenery.landmarks {
                    Divider()
                    sceneRow("配件",.accessory,Binding(get:{s.opts.scenery.accessory ?? -1},set:{s.opts.scenery.accessory=$0}))
                    Divider()
                    options("建筑位置",Binding(get:{s.opts.scenery.position ?? 1},set:{s.opts.scenery.position=$0}),
                            ["左","自动","右"],121).frame(height:46)
                }
                Divider()
                sceneRow("地形",.terrain,$s.opts.scenery.surface)
            }.padding(.horizontal,12).panelCard()
            Text("选择「跟随主角」时，布景会随主角一起切换。自定义布景仅用于日常场景。")
                .font(.system(size:12)).foregroundStyle(.secondary).padding(.horizontal,5)
        }
    }

    private var landscape:some View {
        let config=s.opts.scenery
        let custom=config.surface != -1 || !config.landmarks || config.building != nil
            || (config.accessory ?? -1) != -1 || (config.position ?? 1) != 1
        return VStack(alignment:.leading,spacing:0) {
            heading("昼夜与天气").padding(.bottom,6)
            VStack(spacing:0) {
                options("时间",$s.opts.scenery.time,["自动","白天","夜晚"],58)
                    .help("自动模式在本地时间早上 7 点天亮，傍晚 6 点入夜").frame(height:42)
                options("灯光",$s.opts.scenery.lighting,["随昼夜","常亮","关闭"],58)
                    .help("控制窗灯、地形灯饰与车灯").frame(height:42)
                options("飘雪",$s.opts.snow,["关闭","小雪","大雪"],58).frame(height:42)
                Divider()
                toggle("星光与装饰",$s.opts.trim).frame(height:41)
            }.padding(.horizontal,12).padding(.vertical,2).panelCard()
            heading("伙伴").padding(.top,14).padding(.bottom,6)
            VStack(spacing:0) {
                toggle("伙伴活动",$s.opts.scenery.roaming).frame(height:40)
                    .help("控制伙伴的行动与互动。顶部的暂停按钮可以冻结整个场景")
                Divider()
                options("活动范围",Binding(get:{s.opts.scenery.local ? 1:0},set:{s.opts.scenery.local=$0==1}),
                        ["沿 Dock","局部"],93).frame(height:43)
                    .help("局部模式下，日常伙伴留在小平台，暂停完整剧情和跨区活动")
            }.padding(.horizontal,12).panelCard()
            if config.local {
                Text("局部模式下，日常伙伴留在小平台上，暂停完整剧情、跨区活动和自定义布景。")
                    .font(.system(size:12)).foregroundStyle(.secondary)
                    .fixedSize(horizontal:false,vertical:true).padding(.horizontal,5).padding(.top,14)
            } else {
                Button {detail = .scenery} label:{
                    HStack(spacing:8) {
                        VStack(alignment:.leading,spacing:4) {
                            Text("自定义布景").fontWeight(.medium)
                            Text("建筑、配件、地形与位置").font(.system(size:11.5)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(custom ? "已自定义":"跟随主角").font(.system(size:12)).foregroundStyle(.secondary)
                        disclosure
                    }.padding(.horizontal,12).frame(height:57).panelCard().contentShape(Rectangle())
                }.buttonStyle(.plain).padding(.top,14)
            }
            Spacer(minLength:6)
            Button {s.restoreScenery()} label:{
                Label("恢复场景默认值",systemImage:"arrow.counterclockwise")
                    .font(.system(size:12)).foregroundStyle(pine)
            }.buttonStyle(.plain).frame(maxWidth:.infinity,alignment:.trailing)
                .frame(height:20).padding(.trailing,3)
        }
    }

    private var awards:some View {
        Menu {
            Button("不展示装饰") {s.shelf.display=nil}
            Divider()
            ForEach(Show.games+[.reunion],id:\.self) {game in
                let title=game.prize + (s.shelf.prizes.contains(game) ? "" : game == .reunion ? " · 集齐五件":" · "+game.title)
                Button {
                    s.shelf.display=game.rawValue
                    s.opts.trim=true
                } label: {Label(title,systemImage:s.shelf.display==game.rawValue ? "checkmark":"gift")}
                .disabled(!s.shelf.prizes.contains(game))
            }
        } label:{
            HStack(spacing:8) {
                Image(systemName:"gift.fill").foregroundStyle(cranberry).font(.system(size:15))
                Text("游戏奖励").font(.system(size:13,weight:.medium))
                Spacer()
                Text("已解锁 \(s.shelf.prizes.count) / \(Show.games.count+1)").font(.system(size:12)).foregroundStyle(.secondary)
                disclosure
            }.padding(.horizontal,13).frame(height:38).panelCard().contentShape(Rectangle())
        }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
            .help("游戏获得两星后解锁装饰，雪人需要搭配完三件装饰")
    }

    @ViewBuilder private func gameArt(_ game:Show)->some View {
        if game == .runner || game == .curling {
            Image(decorative:scene.image(game == .runner ? .cookie:.sliding),scale:1)
                .resizable().interpolation(.high).scaledToFit().frame(width:39,height:39)
        } else {
            TinyArt(scene:scene,part:game == .rescue ? .umbrella:game == .hideCat ? .cat:.big,dimension:39)
        }
    }

    private func gameRow(_ game:Show,_ endless:Bool,_ keyboard:Bool)->some View {
        let hint=keyboard ? game.keyHelp:game.instructions
        let best=s.shelf.records[game.key(endless)]
        return Button {start(game)} label:{
            HStack(spacing:9) {
                gameArt(game)
                VStack(alignment:.leading,spacing:3) {
                    HStack(spacing:8) {
                        Text(game.title).font(.system(size:13.5,weight:.semibold))
                        if let best {
                            Text("最高 \(best)").monospacedDigit().font(.system(size:11)).foregroundStyle(.secondary)
                        }
                    }
                    Text(hint).font(.system(size:11.5)).foregroundStyle(.secondary)
                }.lineLimit(1).minimumScaleFactor(0.85)
                Spacer(minLength:0)
                Text(endless ? "∞":game.units).font(.system(size:12)).foregroundStyle(.secondary)
                Image(systemName:"play.circle.fill").font(.system(size:21)).foregroundStyle(pine)
            }.padding(.horizontal,11).frame(height:50)
                .panelCard(accent:highlight==game ? pine:nil,interactive:true).contentShape(Rectangle())
        }.buttonStyle(.plain)
            .onHover{inside in if inside {highlight=game} else if highlight==game {highlight=nil}}
            .help(hint+(endless ? " · 三颗心，耗尽结算":" · "+game.units)+(game == .runner ? " · 右键调整空地星星":""))
            .contextMenu {
               if game == .runner {
                   Picker("空地星星",selection:Binding(get:{s.opts.starRate ?? 1},set:{s.opts.starRate=$0})) {
                       Text("少量 · 每 12 道障碍  2 颗").tag(0)
                       Text("标准 · 每 12 道障碍  4 颗").tag(1)
                       Text("较多 · 每 12 道障碍  6 颗").tag(2)
                   }.pickerStyle(.inline)
               }
            }
    }

    private var games:some View {
        let endless=s.opts.endless == true, keyboard=s.opts.keyboard==true
        return VStack(spacing:0) {
            VStack(spacing:0) {
                options("游戏模式",Binding(get:{endless ? 1:0},set:{s.opts.endless=$0==1}),["普通","无尽 ∞"],76)
                    .frame(height:39)
                options("操作方式",Binding(get:{keyboard ? 1:0},set:{s.opts.keyboard=$0==1}),["鼠标","键盘"],76)
                    .frame(height:39).help("新开一局生效。键盘模式按 Esc 暂停或继续")
            }.padding(.horizontal,12).padding(.vertical,2).panelCard()
            VStack(spacing:7) {
                ForEach(Show.games,id:\.self){game in gameRow(game,endless,keyboard)}
            }.padding(.top,keyboard || endless ? 8:12)
            Spacer(minLength:3)
            if keyboard || endless {
                Text((keyboard ? "Esc 暂停或继续":"")+(keyboard && endless ? "  ·  ":"")+(endless ? "三颗心用尽结算，可提前结束":""))
                    .font(.system(size:11)).foregroundStyle(.secondary).frame(height:16)
                Spacer(minLength:3)
            }
            awards
        }
    }

    private func displayRow(_ title:String,_ state:String,_ target:Detail)->some View {
        Button {detail=target} label:{
            HStack(spacing:7){
                Text(title)
                Spacer()
                Text(state).font(.system(size:12)).foregroundStyle(.secondary)
                disclosure
            }.frame(height:32.5).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    private func note(_ msg:String)->some View {
        Text(msg).font(.system(size:12)).foregroundStyle(.secondary)
          .lineSpacing(3).fixedSize(horizontal:false,vertical:true).padding(.horizontal,4)
    }
    private func detailTitle(_ title:String)->some View {
        ZStack {
            Button {detail = .none} label:{Label("偏好设置",systemImage:"chevron.left")}
                .buttonStyle(.plain).foregroundStyle(pine)
                .frame(maxWidth:.infinity,alignment:.leading)
            Text(title).font(.system(size:15,weight:.semibold))
        }.frame(height:28).padding(.bottom,12)
    }
    private func restore(_ text:String,action:@escaping ()->Void)->some View {
        Button(action:action){Label(text,systemImage:"arrow.counterclockwise")}
            .buttonStyle(.plain).foregroundStyle(pine)
            .frame(maxWidth:.infinity,alignment:.trailing).padding(.trailing,4)
    }
    private var alignmentControls:some View {
        VStack(alignment:.leading,spacing:0) {
            detailTitle("位置与对齐")
            heading("Dock 宽度").padding(.bottom,6)
            HStack {
                Text(s.badge)
                Spacer()
                Button(action:calibrate) {
                    Label("校准宽度",systemImage:"ruler")
                        .font(.system(size:12,weight:.medium)).foregroundStyle(pine)
                        .padding(.horizontal,11).frame(height:25).background(pine.opacity(0.085),in:Capsule())
                }.buttonStyle(.plain).disabled(s.show != .home)
                    .help("将鼠标停在底部 Dock 任一端 1 秒即可校准")
            }.frame(height:45).padding(.horizontal,12).panelCard()
            note("小镇会自动跟随 Dock 的宽度。若两端没有对齐，点「校准宽度」，再将鼠标停在 Dock 任一端 1 秒。").padding(.top,8)
            heading("手动微调").padding(.top,18).padding(.bottom,6)
            VStack(spacing:0) {
                slider("覆盖宽度",$s.opts.width,0.4...1.6,0.01,"\(Int((100*s.opts.width).rounded()))%").frame(height:44)
                Divider()
                slider("左右偏移",$s.opts.offset,-320...320,2,"\(Int(s.opts.offset)) pt").frame(height:44)
                Divider()
                slider("嵌入深度",$s.opts.inset,-40...30,1,"\(Int(s.opts.inset)) pt").frame(height:44)
            }.padding(.horizontal,12).panelCard()
            note("嵌入越深，地面与 Dock 玻璃重叠的部分越多。").padding(.top,8)
            Spacer(minLength:8)
            restore("还原 Dock 位置"){s.opts.restoreAlignment()}.frame(height:24)
        }
    }
    private var smartControls:some View {
        VStack(alignment:.leading,spacing:0){
            detailTitle("智能透明度")
            toggle("启用智能透明度",$s.opts.smartOpacity.enabled).frame(height:44).padding(.horizontal,12).panelCard()
            note("当小镇与应用窗口重叠时，自动淡化场景。").padding(.top,8)
            heading("与窗口重叠时").padding(.top,18).padding(.bottom,6)
            VStack(spacing:0) {
                slider("不透明度",$s.opts.smartOpacity.amount,0.1...1,0.05,"\(Int((s.opts.smartOpacity.amount*100).rounded()))%").frame(height:44)
                Divider()
                toggle("与伙伴互动时恢复到 100%",$s.opts.smartOpacity.restoreOnInteraction).frame(height:42)
            }.padding(.horizontal,12).panelCard()
                .disabled(!s.opts.smartOpacity.enabled)
            heading("Dock 图标放大时").padding(.top,18).padding(.bottom,6)
            toggle("局部淡化场景",$s.opts.smartOpacity.fadeMagnifiedIcons).frame(height:44).padding(.horizontal,12).panelCard()
                .disabled(!s.opts.smartOpacity.enabled)
            note("只淡化放大图标附近的场景，其他区域保持原样。").padding(.top,8)
            Spacer(minLength:8)
            restore("恢复默认值"){s.opts.smartOpacity=SmartOpacity()}.frame(height:24)
        }
    }
    private var setting:some View {
        VStack(alignment:.leading,spacing:0) {
            heading("通用").padding(.bottom,5)
            VStack(spacing:0) {
                LoginItemControl().frame(height:31)
                Divider()
                options("面板外观",$s.opts.theme,["自动","浅色","深色"])
                    .help("自动模式在系统深色外观或小镇夜晚时切换至深色").frame(height:37)
                Divider()
                toggle("音效",$s.opts.audio).frame(height:31)
                Divider()
                toggle("显示圣诞倒计时",$s.opts.showsCountdown).frame(height:31)
            }.padding(.horizontal,12).panelCard()
            HStack {
                heading("动效与彩蛋")
                Button {detail = .storyOptions} label:{HStack {Text("伙伴互动");disclosure}}
                    .buttonStyle(.plain).foregroundStyle(pine).font(.caption)
            }.frame(height:16).padding(.top,10).padding(.bottom,5)
            VStack(spacing:0) {
                slider("角色大小",$s.opts.size,24...80,1,"\(Int(s.opts.size)) pt").frame(height:34)
                options("环境动效速度",$s.opts.speedIndex,Preferences.speedLabels)
                    .help("调节飘雪、灯光和伙伴的小动作。剧情、点击互动和彩蛋按正常速度执行")
                    .frame(height:36)
                options("自动彩蛋",$s.opts.frequency,["关闭","约 60 分钟","约 20 分钟"]).frame(height:36)
                if s.opts.frequency != 0 {toggle("随机游戏邀请",$s.opts.offers).frame(height:32)}
            }.padding(.horizontal,12).panelCard()
            Spacer(minLength:8)
            heading("Dock 显示").padding(.bottom,5)
            VStack(spacing:0) {
                displayRow("位置与对齐",s.badge,.alignment)
                Divider()
                displayRow("智能透明度",s.opts.smartOpacity.enabled ? "已开启":"已关闭",.smart)
            }.padding(.horizontal,12).panelCard()
        }
    }

    private var updateControl: some View {
        HStack(spacing: 10) {
            if updates.state == .checking {
                ProgressView().controlSize(.small)
                Text("正在检查…")
            } else if updates.state == .failed {
                Button(action: updates.checkManually) {
                    Label("检查失败，点击重试", systemImage:"arrow.clockwise")
                }
            } else if let version = updates.available {
                Link(destination: AppIdentity.installer(for: version)) {
                    Label("下载新版本 \(version)", systemImage:"arrow.down.circle")
                }
                Button(action: updates.checkManually) {
                    Image(systemName:"arrow.clockwise").frame(width:22,height:22)
                }.help("再次检查更新").accessibilityLabel("再次检查更新")
            } else {
                Button(action: updates.checkManually) {
                    if updates.state == .current {
                        Label("已是最新版本", systemImage:"checkmark.circle")
                    } else {
                        Label("检查更新", systemImage:"arrow.clockwise")
                    }
                }.help("立即检查 GitHub 正式版")
            }
        }
        .buttonStyle(.plain).foregroundStyle(pine).font(.system(size:13,weight:.medium))
        .frame(height:24).environment(\.openURL, projectLinkAction)
    }

    private var projectLinks: some View {
        HStack(spacing: 16) {
            Link(destination: AppIdentity.history) {
                Label("历史版本", systemImage: "clock.arrow.circlepath")
            }
            .help("查看所有正式版。右键可查看测试构建。")
            .contextMenu {
                Link("下载测试构建（GitHub Actions）", destination: AppIdentity.builds)
            }
            Rectangle().frame(width: 0.6, height: 12)
                .foregroundStyle(pine.opacity(0.38)).accessibilityHidden(true)
            Link(destination: AppIdentity.repository) {
                HStack(spacing: 4) {
                    Text("GitHub")
                    Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .semibold))
                        .accessibilityHidden(true)
                }
            }
            .help("在浏览器中打开 WinterDock 项目主页")
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(pine)
        .environment(\.openURL, projectLinkAction)
    }

    private func aboutLabel(_ title:String, _ symbol:String) -> some View {
        Label {
            Text(title).foregroundStyle(scheme == .dark ? Color.white.opacity(0.88):Color.black.opacity(0.78))
        } icon: {
            Image(systemName:symbol).foregroundStyle(pine)
        }
    }

    private var about:some View {
        let info=AppIdentity.current
        return VStack(spacing:10) {
            Spacer(minLength:12)
            Image(nsImage:NSApplication.shared.applicationIconImage)
                .resizable().scaledToFit().frame(width:76,height:76)
            VStack(spacing:3) {
                Text("冬日小镇").font(.system(size:22,weight:.semibold,design:.rounded))
                Text("WinterDock").font(.system(size:12)).foregroundStyle(.secondary)
            }
            Text("版本 \(info.version)  ·  作者 \(info.author)")
                .font(.system(size:12,weight:.medium))
                .monospacedDigit().textSelection(.enabled).padding(.top,3)
            updateControl
            Toggle("自动检查更新", isOn:$updates.automatic)
                .toggleStyle(.switch).controlSize(.mini).font(.system(size:12))
                .foregroundStyle(.secondary)
                .help("启动 30 秒后检查，成功后每 24 小时检查，失败后 1 小时重试")
            Button(action:replay) {
                aboutLabel("重温开场秀","play.circle")
            }.panelButton().tint(nil as Color?).controlSize(.small).padding(.top,8)
                .disabled(!s.shown || s.paused || s.show != .home)
                .help("回到日常并恢复显示和播放后，可重温开场秀")
            Button {
                let board=NSPasteboard.general
                board.clearContents();board.setString(info.summary,forType:.string)
                copiedVersion=true
                DispatchQueue.main.asyncAfter(deadline:.now()+2) {copiedVersion=false}
            } label: {
                // Both labels keep their natural space, so feedback cannot move the centered content.
                ZStack {
                    aboutLabel("复制版本信息","doc.on.doc").opacity(copiedVersion ? 0:1)
                    aboutLabel("已复制","checkmark").opacity(copiedVersion ? 1:0)
                }
            }.panelButton().tint(nil as Color?).controlSize(.small).padding(.top,8)
                .accessibilityLabel(copiedVersion ? "已复制":"复制版本信息")
            projectLinks.padding(.top, 10)
            Spacer(minLength:20)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
            .multilineTextAlignment(.center)
    }

    var body: some View {
        VStack(spacing:12) {
            banner
            VStack(spacing:12) {
                Segments(title:"栏目",labels:["日常","场景","小游戏","偏好设置","关于"],
                         selection:Binding(get:{s.tab},set:{ tab in
                             if tab == 4 { updates.markRead() }
                             s.tab = tab
                         }),large:true)
                    .overlay(alignment:.topTrailing) {
                        if updates.unread {
                            Circle().fill(Color(nsColor:.systemRed)).frame(width:7,height:7)
                                .padding(.top,7).padding(.trailing,14)
                                .allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    .accessibilityHint(updates.unread ? "关于，有新版本可用":"")
                Group {
                    switch s.tab {
                    case 1: if detail == .scenery {customScenery} else {landscape}
                    case 2: games
                    case 3:
                        switch detail {
                        case .smart: smartControls
                        case .alignment: alignmentControls
                        case .storyOptions: storyOptions
                        default: setting
                        }
                    case 4: about
                    default:
                        if detail == .journal {
                            WinterJournal(story:s,scene:scene,back:{detail = .none},watch:previewStory,finale:replayFinale)
                        } else {daily}
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
            }.padding(.horizontal,16).padding(.bottom,s.tab == 0 && detail == .none ? 8:16)
        }.font(.system(size:13)).tint(pine)
            .frame(width:Self.size.width,height:Self.size.height,alignment:.top)
            .background(Color.primary.opacity(scheme == .dark ? 0.035:0.031))
            .onChange(of:s.tab) {_ in detail = .none;highlight=nil;updates.resetFeedback()}
    }
}

private struct WinterJournal:View {
    @ObservedObject var story:Story
    let scene:Scene
    let back:()->Void
    let watch:(Secret)->Void
    let finale:()->Void
    @State private var group=0
    @State private var foundOnly=false
    @State private var filter:Friend?
    private var items:[Secret] {
        Secret.allCases.filter {id in
            guard id.group==group else {return false}
            if foundOnly && !story.activities.album.found.contains(id.id) {return false}
            if let filter,group != 2 {return id.entry.cast.contains(filter)}
            return true
        }
    }
    private func card(_ id:Secret)->some View {
        let entry=id.entry
        let known=story.activities.album.found.contains(id.id)
        let cast=entry.cast.map{$0.name}.joined(separator:"与")
        let hint=entry.cast.isEmpty ? (id.needsDark ? "入夜后，留意屋顶的天空":"偶尔在雪道上发生"):cast
        return Button {watch(id)} label:{
            HStack(spacing:10) {
                ZStack {
                    RoundedRectangle(cornerRadius:10).fill(Color.accentColor.opacity(0.09))
                    if entry.cast.isEmpty {
                        if known {Text(entry.icon).font(.title)}
                        else {Image(systemName:id.needsDark ? "moon.stars":"sparkles").foregroundStyle(.secondary)}
                    } else {
                        HStack(spacing:-2) {
                            ForEach(entry.cast,id:\.self) {f in
                                Image(decorative:scene.image(f.icon),scale:1).resizable().scaledToFit()
                                    .frame(width:entry.cast.count>1 ? 25:34,height:34)
                            }
                        }.saturation(known ? 1:0).opacity(known ? 1:0.55)
                        if known {Text(entry.icon).offset(x:19,y:14)}
                    }
                }.frame(width:56,height:49)
                VStack(alignment:.leading,spacing:4) {
                    Text(known ? entry.title:hint).font(.system(size:13,weight:.semibold))
                    Text(known ? entry.detail:entry.hint).font(.system(size:11)).foregroundStyle(.secondary)
                        .lineLimit(2).multilineTextAlignment(.leading)
                }
                Spacer(minLength:0)
                Label(known ? "回放":"预览",systemImage:known ? "play.fill":"eye")
                    .font(.system(size:11)).foregroundStyle(Color.accentColor)
            }.padding(8).panelCard(12,interactive:true).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!story.townFree || !story.live)
    }
    var body:some View {
        VStack(spacing:9) {
            HStack {
                Button(action:back) {Label("日常",systemImage:"chevron.left")}.buttonStyle(.plain)
                Spacer()
                Text("冬日图鉴").font(.headline)
                Spacer()
                Text("\(story.activities.album.found.count) / \(Secret.allCases.count)").monospacedDigit()
            }.frame(height:24)
            Segments(title:"图鉴分类",labels:["伙伴故事 32","搭档故事 28","神秘奇遇 8"],selection:$group)
            HStack {
                if group<2 {
                    Picker("伙伴",selection:$filter) {
                        Text("全部伙伴").tag(nil as Friend?)
                        ForEach(Friend.selectable,id:\.self){f in Text(f.name).tag(Optional(f))}
                    }.labelsHidden().frame(width:122)
                }
                Spacer()
                Toggle("仅看已发现",isOn:$foundOnly).toggleStyle(.checkbox)
            }
            if items.isEmpty {
                Spacer()
                Label("还没有发现，和伙伴一起玩一会儿吧",systemImage:"sparkles")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing:6) {ForEach(items){id in card(id)}}.padding(.horizontal,1)
                }.id("\(group)-\(filter?.rawValue ?? -1)-\(foundOnly)")
            }
            if story.activities.album.complete {
                Button(action:finale) {
                    HStack(spacing:6) {
                        Image(systemName:"star.fill").foregroundStyle(.yellow)
                        Text("今夜，小镇为你亮灯").fontWeight(.semibold)
                        Spacer()
                        Label("重温",systemImage:"play.circle.fill")
                    }.font(.system(size:12)).foregroundStyle(.tint)
                        .padding(.horizontal,10).frame(height:29)
                        .background(.tint.opacity(0.09),in:RoundedRectangle(cornerRadius:9))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(story.show != .home)
            } else {
                Text(story.townFree && story.live ? "在日常中发现故事。预览不改变搭档或收集进度。":"请回到沿 Dock 活动的日常场景，再预览故事。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private func panelPine(_ scheme:ColorScheme)->Color {
    scheme == .dark ? Color(red:0.48,green:0.85,blue:0.75):Color(red:0.06,green:0.42,blue:0.37)
}

struct FinaleActions:View {
    @Environment(\.colorScheme) private var scheme
    let waiting:Bool
    let primary:()->Void
    let leave:()->Void
    var body:some View {
        HStack(spacing:8) {
            Button(action:primary) {
                Label(waiting ? "保存纪念图":"跳到合影",systemImage:waiting ? "square.and.arrow.down":"forward.end.fill")
                    .foregroundStyle(panelPine(scheme))
                    .padding(.horizontal,10).frame(height:29)
                    .background(panelPine(scheme).opacity(0.12),in:RoundedRectangle(cornerRadius:9))
                    .contentShape(Rectangle())
            }.buttonStyle(.plain)
            Button(action:leave) {
                Label("回到小镇",systemImage:"house.fill")
                    .padding(.horizontal,8).frame(height:29).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }.font(.system(size:13,weight:.medium)).tint(panelPine(scheme))
            .padding(7).background(.regularMaterial,in:RoundedRectangle(cornerRadius:14,style:.continuous))
            .fixedSize()
    }
}
