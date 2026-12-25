import AppKit
import Combine

enum Friend:Int,CaseIterable,Codable {
    // Preserve the eight stored IDs from 0.6.
    case deer, squirrel, express, santa, rabbit, kitten, ginger, robin, penguin
    static let allCases:[Friend]=[.santa,.deer,.express,.penguin,.robin,.squirrel,.rabbit,.ginger,.kitten]
    static let selectable:[Friend] = allCases.filter { $0 != .robin }
    var name:String { ["小鹿","松鼠","小熊列车","圣诞老人","雪兔","橘猫","姜饼人","知更鸟","企鹅"][rawValue] }
    var icon:Sprite { [.fawn,.alert,.engine,.waving,.bunny,.sit,.stand,.perched,.standing][rawValue] }
    var settingName:String {
        ["林间雪径","松果树屋","松果车站","圣诞工坊","蘑菇雪屋","炉边礼盒","薄荷糖街","北极邮局","冰湖假日"][rawValue]
    }
    var terrain: Terrain { [.drifts,.grass,.rail,.snow,.drifts,.wood,.icing,.snow,.ice][rawValue] }
    var building: Building { [.stable,.hollow,.depot,.workshop,.mushroom,.fire,.bakery,.post,.hut][rawValue] }
    var anchor:Double { [0.20,0.72,0.18,0.27,0.25,0.76,0.78,0.76,0.24][rawValue] }
    var buildingAnchor:Double { [0.93,0.07,0.055,0.10,0.87,0.88,0.07,0.11,0.91][rawValue] }
    var halfWidth:Double { [0.52,0.72,1.12,0.58,0.64,0.57,0.54,0.65,0.78][rawValue] }
    var interval:Double { [10,12,14,10,12,9,16,11,12][rawValue] }
    var canReplay:Bool { [.squirrel,.rabbit,.kitten,.robin,.penguin].contains(self) }
    var platformWidth:Double { self == .express ? 2.7:1.92 }
    var accent:Building? {
        [.hay,.cone,.signal,.sack,.carrot,.books,.sweets,.mailbox,.fish][rawValue]
    }
}
enum Activity:Int,CaseIterable,Codable {
    case auto,read,deliver,feed,ride,sled,fly
    static let allCases:[Activity] = [.auto,.read,.deliver,.feed,.sled,.fly]
    var title:String { ["日常与来信","工坊读信","步行送礼","喂小鹿","雪橇出行","雪橇送礼","雪橇起飞"][rawValue] }
    var length:Double { [0,7,9,7,9,10,9][rawValue] }
}
struct SantaBeat {
    let mode:Activity
    let elapsed:Double
    let trip:Int
    var u:Double { elapsed/mode.length }
    init(_ time:Double,_ choice:Activity) {
        let lineup:[Activity] = choice == .auto ?
            [.read,.feed,.sled,.deliver,.sled,.read,.deliver,.feed,.fly] : [choice]
        let duration=lineup.reduce(0.0){$0+$1.length}
        var local=time.truncatingRemainder(dividingBy:duration)
        var index=0
        while index+1<lineup.count && local>=lineup[index].length {
            local-=lineup[index].length; index+=1
        }
        mode=lineup[index];elapsed=local;trip=Int(time/duration)*lineup.count+index
    }
}
enum Duet:Int,CaseIterable {
    case sleigh, letters, postalTrain, snowPlay, pinecone, stowaway, bunnyRide
    init?(_ first:Friend,_ second:Friend?) {
        guard let second else {return nil}
        let pair:Set<Friend>=[first,second]
        if pair == [.santa,.deer] {self = .sleigh}
        else if pair == [.santa,.robin] {self = .letters}
        else if pair == [.express,.robin] {self = .postalTrain}
        else if pair == [.penguin,.rabbit] {self = .snowPlay}
        else if pair == [.squirrel,.kitten] {self = .pinecone}
        else if pair == [.santa,.ginger] {self = .stowaway}
        else if pair == [.deer,.rabbit] {self = .bunnyRide}
        else {return nil}
    }
    var name:String {["喂鹿与送礼","北极来信","邮驿交接","雪地追逐","松果游戏","偷搭顺风车","骑鹿兜风"][rawValue]}
}
enum Terrain:Int, CaseIterable {
    case snow,grass,local,drifts,ice,rail,wood,icing
    var name:String { ["薄雪","草地","局部","雪丘","冰面","铁轨","木台","糖霜"][rawValue] }
}
enum Building:Int, CaseIterable, Codable {
    case forest,fence,toys,parcels,station,signal,mailbox,sleigh,igloo,skis,fire,books,candy,sweets,mill,well
    case workshop,stable,depot,hut,post,hollow,mushroom,bakery,hay,berries,fish,nest,bell,sack,cone,carrot
    var name:String {
        ["松林","木栅栏","玩具铺","礼物堆","小车站","信号灯","邮筒","雪橇",
         "冰屋","雪板","壁炉","书灯","糖果屋","棒棒糖","风车","水井",
         "圣诞工坊","鹿舍","松果车站","冰湖小屋","北极邮局","树洞木屋","蘑菇屋","烘焙坊",
         "干草篮","冬青果","小鱼桶","鸟屋","铃铛","礼物袋","松果","胡萝卜"][rawValue]
    }
}
enum Show:Int,CaseIterable {
    case home, landing, rescue, runner, hideCat, buildSnow, parade, midnight, curling, reunion
    static let encores:[Show] = [.landing,.reunion,.parade,.midnight]
    var title:String { ["日常","从天而降","圣诞大救援","姜饼人大逃跑","橘猫躲猫猫","一起堆雪人","伙伴巡游","下班啦","企鹅冰壶大赛","阖家欢"][rawValue] }
    var length:Double { game ? .infinity:[.infinity,15,0,0,0,0,20,24,0,20][rawValue] }
    var tall:Bool { self == .landing || self == .rescue }
    var special:Bool {self == .landing || self == .midnight}
    var game:Bool { Self.games.contains(self) }
}
struct Landscape: Codable, Equatable {
    var surface = -1    // -1 follows the first companion
    // Older preferences encoded local platforms as a terrain.
    var previousSurface: Int?
    var local: Bool {
        get { surface == Terrain.local.rawValue }
        set {
            guard newValue != local else {return}
            if newValue {
                previousSurface=surface
                surface=Terrain.local.rawValue
            } else {
                surface=previousSurface ?? -1
                previousSurface=nil
            }
        }
    }
    var time = 0        // clock, day, night
    var lighting = 0    // at night, on, off
    var roaming = true
    var landmarks = true
    var building: Building?
    var position: Int? = 1
    var calibratedSpan: Double?
    var accessory: Int?
    var partner:Friend?
    var activity:Activity?

    func isNight(hour: Int) -> Bool {
        time == 0 ? (hour < 7 || hour >= 18) : time == 2
    }
    func isLit(hour: Int) -> Bool {
        lighting == 0 ? isNight(hour: hour) : lighting == 1
    }
    var valid: Bool {
        (-1...7).contains(surface) && (-1...7).contains(previousSurface ?? -1)
            && previousSurface != Terrain.local.rawValue && [position ?? 1,time,lighting].allSatisfy { (0...2).contains($0) }
    }
}

struct Preferences:Codable,Equatable {
    var size=36.0, width=1.0, inset=2.0, offset=0.0
    var snow=1, frequency=1, count=0
    // Start with all available leads rotating every 15 minutes. Pinning keeps this list.
    var pinned:Friend? = nil
    var roster=Friend.selectable
    // The original count and landscape.partner remain the shared default.
    // Missing keys inherit it, including for settings saved before 0.26.
    var partnerOverrides:[String:Int]?
    var defaultPartner:Int {
        if count==0 {return Story.noPartner}
        if count==2 {return Story.randomCount}
        return scenery.partner?.rawValue ?? Story.randomPartner
    }
    func partnerChoice(for lead:Friend)->Int {
        partnerOverrides?[String(lead.rawValue)] ?? Story.inheritPartner
    }
    func effectivePartner(for lead:Friend)->Int {
        let choice=partnerChoice(for:lead)
        return choice == Story.inheritPartner ? defaultPartner:choice
    }
    func reservedAsPartner(_ friend:Friend)->Bool {
        effectivePartner(for:friend)==friend.rawValue
    }
    var mood=1
    var trim=true, audio=false, offers=false
    // Missing in 0.2 and 0.3 settings. Keep the stored roster and alignment intact.
    private var landscape: Landscape?
    var version:Int? = 8
    var endless:Bool?
    var keyboard:Bool?
    var storySetting:Int?
    var pointerSetting:Bool?
    var starRate:Int?
    var pace:Int? = 2
    var appearance:Int? = 0
    var countdownEnabled:Bool?
    private var opacitySettings:SmartOpacity?
    var smartOpacity:SmartOpacity {
        get {opacitySettings ?? SmartOpacity()}
        set {opacitySettings=newValue}
    }
    mutating func restoreAlignment() {
        scenery.calibratedSpan=nil
        width=1;offset=0;inset=2
    }
    var resident:ResidentScene?
    var showsCountdown:Bool {
        get { countdownEnabled ?? true }
        set { countdownEnabled = newValue }
    }
    static let speeds:[Double]=[0.25,0.50,0.75,1,1.25]
    static let speedLabels=["0.25×","0.5×","0.75×","1×","1.25×"]
    var speedIndex:Int {
        get { if let pace, Self.speeds.indices.contains(pace) {return pace};return 2 }
        set { if Self.speeds.indices.contains(newValue) {pace=newValue} }
    }
    var theme:Int {
        get { if let appearance,(0...2).contains(appearance) {return appearance};return 0 }
        set { appearance=newValue }
    }
    var candidates:[Friend] {
        let pool=roster.filter { $0 != .robin }
        let available=pool.filter{!reservedAsPartner($0)}
        return available.isEmpty ? (pool.isEmpty ? [.santa]:pool):available
    }
    var rotates:Bool {
        guard pinned==nil && roster.count>1 else {return false}
        if roster.count==2 {return !roster.contains(where:reservedAsPartner)}
        return true
    }
    var selected:Friend?
    var scenery: Landscape {
        get { landscape ?? Landscape() }
        set { landscape = newValue }
    }
    mutating func migrateLandscape() {
        if let opacitySettings, !(0.1...1.0).contains(opacitySettings.amount) {
            smartOpacity.amount=SmartOpacity().amount
        }
        if storySetting == nil {storySetting=frequency==0 ? 0:2}
        if version == nil {
            if Set(roster) == Set(Friend.allCases.filter{$0 != .penguin}) {roster=Friend.allCases}
            version=7
        }
        if (version ?? 0)<8 {
            if roster.count==1 {pinned=roster.first}
            pace=[1,2,4][mood]
            version=8
        }
        if landscape == nil {landscape=Landscape(lighting:trim ? 0 : 2)}
        roster.removeAll { $0 == .robin }
        if roster.isEmpty {roster=[.santa]}
        if pinned == .robin {pinned=roster[0]}
        if selected == .robin {selected=roster[0]}
        if landscape?.activity == .ride {landscape?.activity = .sled}
        if landscape?.position == nil {
            if landscape?.surface==0 {landscape?.surface = -1}
            landscape?.position=1
        }
    }
    var rate:Double { Self.speeds[speedIndex] }
    var rotation:Double { [1500,900,300][mood] }
    var delay:Double { [Double.infinity,3600,1200][frequency] }
}
struct Walk {
    let x: Double
    var facing = 1.0
    var speed = 0.0
    var distance = 0.0
    var lift = 0.0
    var lean = 0.0
    // Rotation towards the viewer. A side view is 0, a head-on view is 1.
    var headOn = 0.0
    var joints=CookiePose()
    var turn:ActorTurn?=nil
}

// Turn on the spot during a station stop. A single continuous wheel phase
// survives both the turnaround and the following departure.
extension Walk {
    static func train(at x:Double, from direction:Double, distance:Double,
                      speed:Double, turn:Double) -> Walk {
        let p=ease(turn)
        return Walk(x:x, facing:p<0.5 ? direction : -direction, speed:speed,
                    distance:distance, headOn:1-abs(cos(.pi*p)))
    }
}

// One four-beat walk cycle in the deer's drawing coordinates. While the hoof
// bears weight, its horizontal offset cancels the body's travel exactly.
struct Hoof {
    static let stride = 330.0, stance = 0.62
    let x: Double
    let lift: Double
    init(distance: Double, beat: Double, weight: Double) {
        let u = phase(distance / Self.stride + beat)
        let swing = limit((u - Self.stance)/(1 - Self.stance))
        x = (Self.stance/2 - u + ease(swing)) * Self.stride * weight
        lift = 58 * pow(sin(Double.pi * swing), 2) * weight
    }
}
final class Story:ObservableObject {
    @Published var tab=0
    @Published var opts:Preferences { didSet { if oldValue != opts {changed?(oldValue)} } }
    @Published var shown=true {didSet {if !shown {activities.cancel()}}}
    @Published var paused=false {didSet {if paused {activities.resetPointer()}}}
    @Published var show=Show.home
    @Published var hero:Friend = .deer
    @Published var invitation:Show?
    @Published var shelf=GameShelf() {didSet {if oldValue != shelf {shelfChanged?(shelf)}}}
    var shelfChanged:((GameShelf)->Void)?
    let activities=TownActivities()
    var opening:OpeningShow?
    var finaleLook=0.0
    var openingHint = 0.0
    var round:GameRound?
    var celebrating:Bool {round?.result != nil}
    var reduceMotion=false
    @Published var badge=""
    @Published var hour = Calendar.current.component(.hour, from: Date())
    var night: Bool { opts.scenery.isNight(hour: hour) }
    var lit: Bool { opts.scenery.isLit(hour: hour) }
    private(set) var arrivals=ArrivalCast.all
    private(set) var lateCat=false
    private(set) var previousTown:Story?
    var duration:Double {show == .landing ? arrivals.duration : show.length}
    // Transient shows and games overlay the resident scene. The daily cast,
    // rotation and idle ledger belong to the underlying town.
    var residentTime = 0.0
    var residence:ResidentScene? { show == .home ? opts.resident : nil }
    var onStage:Show { residence?.show ?? show }
    var terrain: Terrain {
        switch onStage {
        case .landing,.reunion,.parade:return .snow
        case .midnight:return .rail
        case .runner:return [.icing,.snow,.wood][((round?.stage ?? 1)-1)%3]
        case .curling:return .ice
        case .hideCat:return .wood
        case .rescue,.buildSnow:return .snow
        default:return Terrain(rawValue:opts.scenery.surface) ?? hero.terrain
        }
    }
    var building: Building { opts.scenery.building ?? (duet == .sleigh ? Friend.santa.building:hero.building) }
    var habitat=HabitatLedger() {didSet {if oldValue != habitat {habitatDirty=true}}}
    var habitatChanged:((HabitatLedger)->Void)?
    var habitatDirty=false, habitatSave=0.0
    var response:HabitatResponse?
    var pendingResponse:HabitatTarget?
    var responseCooldown=0.0
    var tapPoint:CGPoint?
    var tapAge=1.0
    var journey = 0.0, deerRest = 0.0
    var changed:((Preferences)->Void)?
    var sound:((String)->Void)?
    @Published var second:Friend?
    var age=0.0, clock=0.0, companionClock=0.0, wait=0.0, visit=0.0
    var fade=1.0
    var pet=0.0, petCool=0.0, lastX=0.0
    private var replayAt=0.0, hoverTime=0.0
    private var responded=false
    var actionTime:Double { max(0,journey-replayAt).truncatingRemainder(dividingBy:hero.interval) }
    var duet:Duet? {Duet(hero,second)}
    var santaBeat:SantaBeat { SantaBeat(journey,opts.scenery.activity ?? .auto) }
    var live:Bool {opts.scenery.roaming && terrain != .local && onStage == .home}
    var first:Friend {
        if let fixed=opts.pinned, fixed != .robin {return fixed}
        let roster=opts.candidates
        if let f=opts.selected,roster.contains(f) {return f}
        return roster.first ?? opts.roster.first ?? .santa
    }
    var acts:Bool {onStage == .home && opts.scenery.roaming && terrain != .local && second == nil}
    var span=800.0
    var lastEgg:Show?
    var allowAuto=true
    var inviteLeft=0.0
    var deck=[Friend]()
    var today:String {
        let date=Calendar.current.dateComponents([.month,.day],from:Date())
        let notes=["铃铛里藏着一声轻轻的晚安。","今天的第一颗星归你。","窗边那盏灯，一直为你留着。","雪人借走了半根胡萝卜。","小鹿在围巾里藏了一颗草莓。","今天的雪，有一点点甜。","列车今天多停一站，等你。","姜饼人找回了掉下来的糖扣。","今晚，树梢会替你接住星星。","圣诞快乐，礼物藏在雪橇里。"]
        if date.month == 12,let d=date.day,(16...25).contains(d) { return notes[d-16] }
        return notes[(date.day ?? 1)%9]
    }
    init(_ settings:Preferences=Preferences()) {
        var migrated=settings; migrated.migrateLandscape()
        opts=migrated;hero=first
        schedule()
        pair()
    }
    func schedule(){wait=opts.delay*Double.random(in:0.8...1.2)}
    func pair() {
        let choice=opts.effectivePartner(for:hero)
        if let fixed=Friend(rawValue:choice) {
            second=fixed == hero ? nil:fixed
            return
        }
        let two=choice == Self.randomPartner || (choice == Self.randomCount && Bool.random())
        let pool=opts.pinned == nil && opts.roster.count>1 ? opts.roster:Friend.allCases
        second=two ? pool.filter{$0 != hero}.randomElement():nil
    }
    func restartDailyScene() {
        activities.cancel()
        restart()
        companionClock=0
        responseCooldown=0;tapPoint=nil;tapAge=1
        for f in townCast {habitat.rewindScene(f)}
        if hero == .santa && opts.scenery.activity == .read {resetSantaActivity(.read)}
        flushHabitat()
    }
    private func updatePartner() {
        let previous=second
        pair()
        if previous != second {
            restartDailyScene()
            visit=1;fade=1
        }
    }
    func choose(_ friend:Friend?=nil, leavingResidence:Bool=false) {
        activities.cancel()
        let oldHero=hero,oldPartner=second
        if friend == nil && opts.pinned != nil {
            let others=Friend.selectable.filter{ $0 != hero && !opts.reservedAsPartner($0) }
            if let next=others.randomElement() {selectHero(next)}
            return
        }
        if let friend {
            hero=friend == .robin ? .santa:friend
        } else {
            if deck.isEmpty {deck=opts.candidates.shuffled()}
            if deck.last==hero && deck.count>1 {deck.swapAt(0,deck.count-1)}
            hero=deck.popLast() ?? first
        }
        pair();visit=0
        if leavingResidence || oldHero != hero || oldPartner != second {
            restartDailyScene()
        } else {
            flushHabitat();restart();enterHabitats()
        }
    }
    func selectHero(_ friend:Friend) {
        guard friend != .robin else {return}
        let leavingResidence=opts.resident != nil
        var p=opts
        p.resident=nil
        if p.pinned != nil {p.pinned=friend}
        else if !p.roster.contains(friend) {p.roster.append(friend)}
        if p.reservedAsPartner(friend) {p.scenery.partner=hero}
        p.selected=friend
        opts=p
        choose(friend,leavingResidence:leavingResidence); shown=true; fade=1; visit=1
    }
    // Nonnegative menu tags use the stored Friend IDs.
    static let noPartner = -2, randomPartner = -1, randomCount = -3, inheritPartner = -4
    func setPartner(_ choice:Int, for lead:Friend?) {
        let fixed=Friend(rawValue:choice)
        guard fixed != nil || [Self.noPartner,Self.randomPartner,Self.randomCount,Self.inheritPartner].contains(choice) else {return}
        var prefs=opts
        if let lead {
            guard lead != .robin, fixed != lead else {return}
            var rules=prefs.partnerOverrides ?? [:]
            rules[String(lead.rawValue)]=choice == Self.inheritPartner ? nil:choice
            prefs.partnerOverrides=rules.isEmpty ? nil:rules
        } else {
            guard choice != Self.inheritPartner else {return}
            prefs.count=choice == Self.noPartner ? 0:(choice == Self.randomCount ? 2:1)
            prefs.scenery.partner=fixed
        }
        opts=prefs
    }

    private func resetSantaActivity(_ action:Activity) {
        let key=String(Friend.santa.rawValue)
        habitat.times[key]=action == .read ? 70:0
        habitat.lives[key]=nil
        habitat.entries[key]=nil
    }

    func setSantaActivity(_ action:Activity) {
        guard action == .read || action == .auto else {return}
        if hero != .santa {
            opts.scenery.activity=action
            return
        }
        guard live else {return}
        resetSantaActivity(action)
        response=nil
        pendingResponse=nil
        opts.scenery.activity=action
        shown=true
        paused=false
        flushHabitat()
    }

    func restoreScenery() {
        var prefs=opts
        let prior=prefs.scenery
        prefs.scenery=Landscape(calibratedSpan:prior.calibratedSpan,partner:prior.partner,activity:prior.activity)
        prefs.snow=1
        prefs.trim=true
        opts=prefs
    }

    func setPinned(_ single:Bool) {
        guard single != (opts.pinned != nil) else {return}
        var p=opts
        p.pinned=single ? hero:nil
        if !single && p.roster.count==1 && p.reservedAsPartner(p.roster[0]) {
            p.scenery.partner=hero
        }
        p.selected=single || p.candidates.contains(hero) ? hero:p.candidates.first
        opts=p;deck=[]
        if first != hero {choose(first)}else{updatePartner()}
        visit=1;fade=1
    }
    func toggleMember(_ member:Friend) {
        guard opts.pinned==nil else {return}
        var p=opts
        if p.roster.contains(member) {
            guard p.roster.count>1 else {return}
            p.roster.removeAll{$0==member}
            if p.roster.count==1 && p.reservedAsPartner(p.roster[0]) {
                p.scenery.partner=member
            }
        } else {p.roster.append(member)}
        if !p.candidates.contains(hero) {p.selected=p.candidates.first}
        opts=p
    }
    func optionsChanged(_ old:Preferences){
        // Moving the opacity slider must not cancel an ongoing story.
        if old.smartOpacity != opts.smartOpacity {
            var adjusted=old
            adjusted.smartOpacity=opts.smartOpacity
            if adjusted==opts {return}
        }
        let previous=old.effectivePartner(for:hero),current=opts.effectivePartner(for:hero)
        let candidatesChanged=old.candidates != opts.candidates
        if candidatesChanged {deck=[]}
        if old.mood != opts.mood || old.rotates != opts.rotates {visit=1}

        // Editing another lead must not cancel a story or redraw a random partner.
        var unchanged=old
        unchanged.partnerOverrides=opts.partnerOverrides
        unchanged.count=opts.count
        unchanged.scenery.partner=opts.scenery.partner
        if hero != .santa {unchanged.scenery.activity=opts.scenery.activity}
        if unchanged==opts && previous==current {return}

        activities.cancel()
        if old.frequency != opts.frequency { schedule() }
        if candidatesChanged && opts.pinned == nil && !opts.candidates.contains(hero) {
            choose(first);visit=1;fade=1
        } else if previous != current {
            updatePartner()
        } else if old.roster != opts.roster,let second,
                  Friend(rawValue:current)==nil && !opts.roster.contains(second) {
            updatePartner()
        }
        if old.scenery.local != opts.scenery.local && onStage == .home {
            if opts.scenery.local {companionClock=0}
            else {restartDailyScene();visit=1;fade=1}
        }
        if old.scenery.activity != opts.scenery.activity || old.scenery.roaming != opts.scenery.roaming {restart()}
        if !opts.offers || opts.frequency==0 {invitation=nil}
    }
    func restart() {
        response=nil;pendingResponse=nil
        journey=0;deerRest=0;replayAt=0;hoverTime=0;responded=false;petCool=0;pet=0
    }
    func chime(_ name:String){if opts.audio {sound?(name)}}
    func go(_ mode:Show,cast:ArrivalCast = .all,late:Bool?=nil) {
        activities.cancel()
        dismissOpening()
        // Keep a still of the actual town for the two dissolves. No settings
        // are changed when the special temporarily needs rails or snow.
        previousTown=nil
        if mode.special {
            let town=Story(opts)
            town.hero=hero;town.second=second;town.journey=journey;town.deerRest=deerRest
            town.replayAt=replayAt;town.clock=clock;town.companionClock=companionClock;town.visit=visit
            town.habitat=habitat;town.response=response;town.residentTime=residentTime
            town.petCool=petCool;town.hour=hour;town.span=span
            previousTown=town
            arrivals=cast
            lateCat=mode == .midnight && (late ?? (Int.random(in:0..<5)==0))
        }
        invitation=nil
        let endless=opts.endless == true
        round=mode.game ? GameRound(mode,endless,shelf.records[mode.key(endless)],keyboard:opts.keyboard==true) : nil
        if mode == .runner {round?.run.starRate=opts.starRate ?? 1}
        round?.cue={ [weak self] name in self?.chime(name) }
        show=mode;age=0;fade=1
        if mode != .home {shown=true;paused=false;lastEgg=mode;schedule()}
    }
    func stopGame() {
        if let game=round,game.endless,game.result==nil {
            game.settle()
            if let result=game.result {shelf.record(result)}
            paused=false;shown=true
        } else {
            if round?.keyboard==true {paused=false}
            go(.home)
        }
    }
    func surprise(){
        var options=Show.encores
        options.removeAll{$0==lastEgg || $0==opts.resident?.show}
        let choice=options.randomElement() ?? .landing
        go(choice,cast:choice == .landing ? .surprise() : .all)
    }
    func advance(_ dt:Double, pointer:CGPoint, top:Double, allowed:Bool=true) {
        guard !paused && shown else{return}
        if let opening {
            opening.advance(dt, width:span)
            if opening.elapsed >= OpeningShow.duration {
                self.opening = nil
                openingHint = opening.firstLaunch ? 3 : 0
            }
            return
        }
        if let e=activities.episode,e.preview || e.direct {
            advanceTown(dt,pointer,allowed:allowed)
            return
        }
        openingHint = max(0, openingHint - dt)
        // Invitations and playable challenges keep real-time deadlines.
        let elapsed=dt*opts.rate
        let prior=age
        age += dt
        if show == .midnight && opts.audio {
            if prior<1.10 && age>=1.10 {chime("StationWhistle")}
            let bell=lateCat ? 16.25:13.85
            if prior<bell && age>=bell {chime("Glass")}
        }
        clock += elapsed
        if invitation != nil {
            inviteLeft-=dt
            if inviteLeft<=0 {invitation=nil}
        }
        if let game=round {
            let alreadyDone=game.result != nil
            game.advance(dt,pointer,span)
            if let result=game.result,!alreadyDone {shelf.record(result)}
            if game.celebration>=RoundResult.length {go(.home);if residence == nil {visit=1}}
            return
        }
        if show == .home {
            if let scene = residence {
                advanceResidence(scene, dt)
            } else {
                visit+=dt
                let rotates=opts.rotates
                var sceneTime=dt
                if rotates && visit>=opts.rotation {
                    // Only time after the boundary belongs to the incoming cast.
                    sceneTime=min(dt,visit-opts.rotation)
                    choose()
                    visit=sceneTime
                }
                fade=rotates ? min(ease(visit/0.8),ease((opts.rotation-visit)/0.8)):1
                if visit<1 && clock<2 {fade=1}
                journey += sceneTime*opts.rate
                if opts.scenery.roaming {companionClock += sceneTime*min(1,max(0.65,opts.rate))}
                advanceHabitat(sceneTime*opts.rate,realTime:sceneTime)
                if opts.scenery.roaming {
                    advanceTown(sceneTime,pointer,allowed:allowed)
                    advanceGuidance(sceneTime,allowed:allowed)
                }
            }
            if activities.album.finalePending != true && activities.episode == nil && openingHint == 0 && allowAuto && allowed && opts.frequency>0 {
                wait-=dt
                if wait<=0 {
                    if opts.offers && Bool.random() {
                        invitation=Show.games.randomElement()
                        inviteLeft=75;schedule()
                    } else {surprise()}
                }
            }
            return
        }
        if age>=duration {go(.home);if residence == nil {visit=1};fade=1}
    }
    var placeSize: Double {
        if building == .hollow {return min(span*0.18,min(78,max(48,opts.size*1.6)))}
        return min(span * (second == nil ? 0.15 : 0.105), min(54,max(33,opts.size*1.04)))
    }
    var hasScenery: Bool { opts.scenery.landmarks && terrain != .local }
    var accent:Building? {
        let bank=opts.scenery
        guard show == .home, hasScenery,span >= max(370,opts.size*7.5) else {return nil}
        if let id=bank.accessory, id != -1 {return Building(rawValue:id)}
        guard opts.trim,bank.building == nil,second == nil else {return nil}
        return nil // Daily scenes supply their own functional props; avoid duplicate decorations.
    }
    var buildingExtent: Double {placeSize * (accent == nil ? 0.5:1.07)}
    var accentX:Double { buildingX + (buildingX > span/2 ? -1:1)*placeSize*0.74 }
    var playWidth: Double { span - (hasScenery ? 2 * (placeSize * 1.14 + 6) : 0) }
    var buildingX: Double {
        let edge=placeSize*0.55 + 6
        switch opts.scenery.position ?? 1 {
        case 0: return edge
        case 2: return span-edge
        default:
            if second != nil || show != .home {return hero.buildingAnchor > 0.5 ? span-edge:edge}
            if hero == .kitten {
                let gap=buildingExtent+visitorSize*0.75+8
                return min(span-edge,span*hero.anchor+gap)
            }
            return max(edge,min(span-edge,span*hero.buildingAnchor))
        }
    }
    var visitorSize: Double {
        if terrain == .local {
            return min(opts.size, (span/(second == nil ? 1:2)-10)/3.8)
        }
        return min(opts.size,span / (second == nil ? 4.5 : 7.5), playWidth / (second == nil ? 2.7 : 5.2))
    }
    var homeX:Double {show == .home ? habitatFrame(hero).x:walk(hero).x}
    var hoverX:Double {
        let area=lane()
        let h=visitorSize
        switch hero {
        case .penguin:
            let k=actionTime.truncatingRemainder(dividingBy:6)
            let p=ease((k-0.68)/3.64)
            let lo=area.left+h*0.83,hi=area.right-h*0.83
            return lo+(hi-lo)*(actionTime<6 ? p:1-p)
        case .robin:
            let p=ease((actionTime-0.8)/3.9)-ease((actionTime-6.3)/4.2)
            return area.fit(area.x(hasScenery && buildingX>area.right ? p:1-p),h*0.82)
        case .rabbit:return RabbitRun(area,h,homeX<span/2 ? 1:-1,actionTime).x
        case .squirrel:return ForestRun(area,h,homeX,actionTime).x
        default:return homeX
        }
    }
    func walk(_ friend: Friend, other: Bool = false) -> Walk {
        let bank = opts.scenery
        let size=visitorSize
        let margin=(terrain == .local ? friend.platformWidth*0.5 : friend.halfWidth)*size+5
        let split=second != nil
        let atRight=hasScenery && buildingX>span/2
        var lo=split && other ? span*0.5+margin : margin
        var hi=split && !other ? span*0.5-margin : span-margin
        if hasScenery {
            let clearance=buildingExtent+margin
            if atRight {hi=min(hi,buildingX-clearance)}
            else {lo=max(lo,buildingX+clearance)}
        }
        var anchor=split ? (other ? 0.76:0.24) : friend.anchor
        if !split && hasScenery && (bank.position ?? 1) != 1 && friend != .kitten {
            let wantsRight = friend == .express ? atRight : !atRight
            if (anchor>0.5) != wantsRight {anchor=1-anchor}
        }
        let rest=min(hi,max(lo,span*anchor))
        let fixed=Walk(x:rest,facing:friend == .kitten && rest>span/2 ? -1:1)
        guard hi>lo else {return Walk(x:(lo+hi)*0.5)}
        guard bank.roaming, terrain != .local else { return fixed }
        let direction = split ? (other ? -1.0 : 1.0) : (friend == .express && atRight ? -1.0 : 1.0)
        if friend == .ginger {
            return candyRoute(other).step(journey)
        }
        let velocity: Double
        switch friend {
        case .express: velocity = 70
        case .deer: velocity = min(40,visitorSize*0.73)
        default: return fixed
        }
        let radius=(hi-lo)*0.5, center=(hi+lo)*0.5
        if radius < 3 {return Walk(x:center)}
        let travel = max(3, 2 * radius / velocity)
        let leg = travel + (friend == .express ? 3 : 6)
        let elapsed = max(0, journey - (friend == .deer ? deerRest : 0))
        let departure=friend == .express ? max(0,elapsed-0.8) : elapsed+travel*0.19
        let cycle = departure / leg
        let forward = Int(cycle).isMultiple(of: 2)
        let local = phase(cycle) * leg
        let u = limit(local / travel)
        let directionNow = direction * (forward ? 1.0 : -1.0)
        let position = center + directionNow * radius * (2 * ease(u) - 1)
        if friend == .express {
            return .train(at:position,from:directionNow,distance:(floor(cycle)+ease(u))*2*radius,
                          speed:4*u*(1-u),turn:(local-travel-0.6)/1.8)
        }
        let turning = local > (leg + travel) * 0.5
        let stopped = friend == .deer && (pet > 0 || petCool > 0)
        return Walk(x:position, facing:turning ? -directionNow : directionNow,
                    speed:stopped ? 0 : 4*u*(1-u), distance:2*radius*ease(u))
    }
}
