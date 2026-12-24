import Foundation
import CoreGraphics

extension Show {
    static let games:[Show]=[.rescue,.hideCat,.buildSnow,.runner,.curling]
    var units:String {
        switch self {
        case .rescue:return "3 波"
        case .hideCat:return "5 关"
        case .buildSnow:return "1 个"
        case .runner:return "3 段"
        case .curling:return "5 次"
        default:return ""
        }
    }
    var instructions:String {
        switch self {
        case .rescue:return "左右接礼物，躲雪球，救圣诞老人"
        case .hideCat:return "记住猫咪，交换后点选礼盒"
        case .buildSnow:return "点两侧换装饰，点中间落下"
        case .runner:return "点跑道小跳，按住跳得更高"
        case .curling:return "向左拖企鹅蓄力，松手滑向靶心"
        default:return ""
        }
    }
    var prize:String {
        switch self {
        case .rescue:return "金色礼盒"
        case .hideCat:return "猫爪印"
        case .buildSnow:return "我的雪人"
        case .runner:return "圣诞金钟"
        case .curling:return "苹果篮"
        default:return "星光圣诞树"
        }
    }
    // Keep v1 scores in the same archive but never compare unlike scoring rules.
    func key(_ endless:Bool)->String {"v2-\(rawValue)-\(endless ? 1:0)"}
}
struct SnowLook:Codable,Equatable {
    var green=false, topHat=false, redNose=false
    var layers=2
    var offsets:[Double]?
    var tilts:[Double]?
}
struct GameShelf:Codable,Equatable {
    var records=[String:Int]()
    var collected=Set<Int>()
    var snowman=SnowLook()
    var display:Int?
    var prizes:[Show] {
        let list=Show.games.filter{collected.contains($0.rawValue)}
        return list.count==Show.games.count ? list+[.reunion]:list
    }
    mutating func record(_ result:RoundResult) {
        records[result.mode.key(result.endless)]=result.best
        if result.won {
            collected.insert(result.mode.rawValue)
            if result.mode == .buildSnow {snowman=result.snow}
        }
    }
}
struct RoundResult {
    let mode:Show,endless:Bool,points:Int,previous:Int?,detail:String,snow:SnowLook
    let snowCount:Int, snowDress:Int
    var best:Int {max(previous ?? 0,points)}
    var record:Bool {previous.map{points>$0} ?? false}
    var perfect:Bool {!endless && points==1000}
    var flyby:Bool {record && (perfect || points-(previous ?? 0)>=max(300,(previous ?? 0)/2))}
    var stars:Int {points>=850 ? 3:points>=550 ? 2:points>0 ? 1:0}
    var won:Bool {mode == .buildSnow ? snowDress==3:stars>=2}
    var message:String {
        if record {return perfect ? "满分！刷新纪录":"刷新纪录！"}
        if perfect {return "今晚的圣诞奇迹属于你！"}
        if mode == .buildSnow && won {return "雪人做好啦！"}
        return ["雪很软，再试一次吧","又收集了一点冬日快乐","今天的你，闪闪发光","圣诞老人都在为你鼓掌"][stars]
    }
    static let length=5.5
    var fireAt:Double {
        let ratio=Double(previous ?? 0)/Double(max(1,points))
        return 0.35+0.96*(1-pow(1-limit(ratio),1.0/3))
    }
}

enum GameInput {case down,drag,up}

final class GameRound {
    let mode:Show,endless:Bool,previous:Int?
    let keyboard:Bool
    var pressed=Set<GameKey>()
    var selection=0,lostFocus=false
    var gain=0, gainAt = -10.0, streak=0
    var time=0.0, pointer=CGPoint.zero, celebration=0.0
    var result:RoundResult?
    var finishAt:Double?
    var points=0, lives=3, stage=1, stageAt=0.0
    var local:Double {time-stageAt}
    var cue:(String)->Void = {_ in}
    var flash = -9.0, good=false, notice=""
    let rescue=Rescue(), snow=SnowStack(), run=CookieRun(), ice=IceGame()
    var shuffle=Shuffle(1,false)
    var found=0
    init(_ mode:Show,_ endless:Bool,_ previous:Int?,keyboard:Bool=false) {
        self.keyboard=keyboard
        self.mode=mode;self.endless=endless;self.previous=previous
        if mode == .rescue {rescue.start(1,endless)}
        if mode == .hideCat {shuffle=Shuffle(1,endless)}
    }
    func feedback(_ success:Bool,_ line:String) {
        flash=time;good=success;notice=line
        cue(success ? "Pop":"Tink")
    }
    func finish(_ delay:Double) {if finishAt==nil {finishAt=time+delay}}
    func lose(_ reason:String,_ delay:Double=1.2) {
        streak=0;feedback(false,reason)
        if endless || mode == .runner {
            lives=max(0,lives-1)
            if lives==0 {finish(delay)}
        }
    }
    var detail:String {
        switch mode {
        case .rescue:return "第 \(stage) 波  ·  营救 \(rescue.saved) 次  ·  接住 \(rescue.caught) 件"
        case .hideCat:return "找对 \(found) / \(stage) 关"
        case .buildSnow:return "完成 \(snow.built) 个雪人  ·  精准落点 \(snow.exact) 次"
        case .runner:return "跨过 \(run.cleared) 道障碍  ·  收集 \(run.stars) 件奖励"
        case .curling:return "投出 \(ice.shots) 次  ·  正中靶心 \(ice.bulls) 次"
        default:return ""
        }
    }
    func settle() {
        guard result==nil else {return}
        let done=snow.built>0
        result=RoundResult(mode:mode,endless:endless,points:points,previous:previous,detail:detail,
                           snow:done ? snow.gallery.last! : snow.look,
                           snowCount:done ? snow.gallery.last!.layers:snow.formed,snowDress:done ? 3:snow.dress)
        cue(points>=550 ? "Glass":"Pop")
    }
    func next() {stage+=1;stageAt=time;selection=0}
    func advance(_ dt:Double,_ cursor:CGPoint,_ w:Double) {
        if let result {
            let old=celebration
            celebration+=dt
            if result.record && old<result.fireAt && celebration>=result.fireAt {cue("Firework")}
            return
        }
        guard dt>0 else {return}
        if !keyboard {pointer=cursor}
        let initial=points
        defer {if points>initial {gain=points-initial;gainAt=time}}
        // Integrate collisions independently of the display refresh rate.
        let steps=max(1,Int(ceil(dt*90))),delta=dt/Double(steps)
        for _ in 0..<steps {
            time+=delta
            if let deadline=finishAt {
                if time>=deadline {settle();break}
                continue
            }
            switch mode {
            case .rescue:moveSled(delta,w)
            case .hideCat:
                if let at=shuffle.opened,time-at>=1.38 {
                    next();shuffle=Shuffle(stage,endless)
                }
            case .buildSnow:stack(w)
            case .runner:runStep(delta,w)
            case .curling:slide(w)
            default:break
            }
        }
    }
    // Each rectangle has its own non-activating mouse surface in AppKit.
    // Coordinates match Scene, where y=0 is the top of the Dock.
    func zones(_ w:Double)->[CGRect] {
        guard !keyboard && result==nil && finishAt==nil else {return []}
        switch mode {
        case .hideCat:
            let h=shuffle.height(w),side=min(shuffle.spacing(w)-2,h*1.09)
            return (0..<shuffle.count).map{i in
                box(shuffle.x(Double(i),w)-side/2,-h*1.04,side,h*1.04-1)
            }
        case .buildSnow:
            guard snow.dressedAt==nil else {return []}
            let half=snow.sweep(w)+23
            if !snow.dressing {return [box(w/2-half,-123,2*half,121)]}
            let styles=(0...1).map{i in let p=snow.choice(i,w);return box(p.x-22,p.y-22,44,44)}
            return [box(w/2-half,-123,2*half,69)]+styles+[box(w/2-56,-54,112,52)]
        case .runner:return [box(0,-76,w,74)]
        case .curling:
            if ice.launched==nil {return [box(ice.start(w)-29,-51,58,49)]}
        default:break
        }
        return []
    }
    func input(_ event:GameInput,_ p:CGPoint,_ w:Double) {
        guard !keyboard,result==nil,finishAt==nil else {return}
        pointer=p
        if event != .down {
            if mode == .runner && event == .up {run.held=false}
            if mode == .curling,let anchor=ice.anchor {
                ice.power=limit((anchor-p.x)/ice.draw(w))
                if event == .up {
                    ice.anchor=nil
                    if ice.power<0.06 {ice.power=0;return}
                    ice.launch(time)
                    cue("Tink")
                }
            }
            return
        }
        guard let i=zones(w).firstIndex(where:{$0.contains(p)}) else {return}
        switch mode {
        case .hideCat:pick(i)
        case .buildSnow:
            if snow.dressing && (1...2).contains(i) {
                if snow.dropAt==nil {selection=i-1}
            } else {drop(w)}
        case .runner:
            jump()
        case .curling:ice.anchor=p.x
        default:break
        }
    }
    func cancelInput() {
        pressed.removeAll();run.held=false;run.buffer=nil;ice.anchor=nil;ice.charging=nil
        rescue.velocity=0
        if ice.launched==nil {ice.power=0}
    }
}
