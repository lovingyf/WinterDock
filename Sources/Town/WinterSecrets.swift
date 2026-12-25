import Foundation

// Stable keys, independent of presentation order and the user's casting order.
enum Secret:String,CaseIterable,Identifiable {
    case leak, list, chimney, crumbs, butterfly, antlers, sneeze, shadow
    case steam, cargo, roadblock, cocoa, boot, bigFish, spin, starFish
    case avalanche, lost, giant, powder, wink, twin, bite, tunnel
    case button, icing, skis, dip, spot, tail, eyes, yarn
    case cap, ribbon, wetLetter, wreath, gloves, biscuit, bagCat
    case whistle, tow, fare, tracks, candyHorns, pounce
    case fridge, wagon, lamp, wheel, roof
    case swap, snowFight, candyRod, thief
    case pantry, nut, scarf, shoulders, shareBox, bow
    case aurora, meteors, whale, gold, footprints, fireworks, nightTrain, alive

    var id:String {rawValue}
    struct Entry {
        let title:String, detail:String, hint:String, cast:[Friend], icon:String
        init(_ title:String,_ detail:String,_ hint:String,_ icon:String,_ cast:Friend...) {
            self.title=title;self.detail=detail;self.hint=hint;self.cast=cast;self.icon=icon
        }
    }
    var entry:Entry {
        switch self {
        case .leak:return Entry("破了个洞","礼物漏一路，老人用围巾补袋","帮捡礼物，换成蝴蝶结封口","🎁",.santa)
        case .list:return Entry("一卷名单","名单长得滚下台阶，读到最后发现写的是自己","展开长长的名单，末尾会是谁？","📜",.santa)
        case .chimney:return Entry("卡住啦","烟囱卡住礼盒，老人向上推，帽子先飞出来","在圣诞工坊，看看烟囱口卡住了什么","🎅",.santa)
        case .crumbs:return Entry("偷吃曲奇","偷吃曲奇，胡子上的碎屑出卖了他","曲奇吃完了，胡子上还藏着什么？","🍪",.santa)
        case .butterfly:return Entry("不速之客","蝴蝶停在鼻尖，喷嚏惊飞它","轻扫鹿角，蝴蝶改停角尖","🦋",.deer)
        case .antlers:return Entry("鹿角灯串","鹿角挂彩灯，转身发现自己照亮了路","亮灯后，留意鹿角上的星光","💡",.deer)
        case .sneeze:return Entry("阿嚏","喷嚏震落屋檐雪，抖出两只耳朵","点一点头顶摇摇欲坠的雪团","❄️",.deer)
        case .shadow:return Entry("影子朋友","追着灯下的影子跑，停下试着抬蹄","灯亮的夜晚，谁在跟着小鹿？","🌙",.deer)
        case .steam:return Entry("爱心汽笛","蒸汽绕成半颗心又散开","点汽笛，第二股蒸汽补齐","💗",.express)
        case .cargo:return Entry("满车惊喜","空车厢忽然弹开，满车都是缎带礼盒","轻点列车后面蹦起来的礼物","🚂",.express)
        case .roadblock:return Entry("雪人请上车","迷你雪人挡道，小熊把它请到站台","谁挡住了小熊的去路？","⛄",.express)
        case .cocoa:return Entry("可可太烫","热可可太烫，借车头的小风扇吹凉","可可正烫，试试车头的小风扇","☕",.express)
        case .boot:return Entry("今天钓到靴子","靴子倒扣头顶","点浮漂，翻出藏在里面的小鱼","🥾",.penguin)
        case .bigFish:return Entry("大鱼带路","大鱼反向拉竿，企鹅肚皮贴冰滑行","鱼漂一沉，谁会被拖着走？","🐟",.penguin)
        case .spin:return Entry("冰上谢幕","脚下打滑，顺势转圈鞠躬","点一下冰面上的星星","⛸️",.penguin)
        case .starFish:return Entry("捞起星星","捞到一颗星，把冰洞照成一盏灯","湖里闪闪发亮的会是什么？","⭐",.penguin)
        case .avalanche:return Entry("松果雪崩","松果堆倒下，尾巴从中探出来","帮捡一颗，露出它偷偷藏的坚果","🌰",.squirrel)
        case .lost:return Entry("藏在哪里","忘了埋藏处，按脚印兜回原地","点点脚印，帮忙找回藏好的冬粮","🗺️",.squirrel)
        case .giant:return Entry("巨型松果","巨型松果滚下坡，松鼠骑在上面刹车","松果太大，试试看能不能骑上去","🌰",.squirrel)
        case .powder:return Entry("白色毛团","树上落雪裹成白团，抖掉雪露出原色","树下的白毛团动了一下","❄️",.squirrel)
        case .wink:return Entry("雪人眨眼","雪人挥手，兔子回头它就不动","点帽子，两位一起挥手","⛄",.rabbit)
        case .twin:return Entry("雪兔分身","捏出雪兔分身，试着同步摆耳","雪球也长出了一对耳朵","🐇",.rabbit)
        case .bite:return Entry("谁咬了一口","胡萝卜少了一口，照着牙印发现是自己","拖动胡萝卜，看看谁会跟来","🥕",.rabbit)
        case .tunnel:return Entry("地下通道","钻进雪洞，先从另一头冒出一双耳朵","雪地上为什么有两个洞？","🕳️",.rabbit)
        case .button:return Entry("丢了一颗糖","糖豆滚走，追上后粘错位置","点糖豆，接回胸前做纽扣","🍬",.ginger)
        case .icing:return Entry("糖霜胡子","糖霜挤多了，给自己画出白胡子","轻点糖霜，看看谁长了胡子","🧁",.ginger)
        case .skis:return Entry("薄荷滑雪杖","拐杖糖当滑雪杖，滑到终点敬礼","两根拐杖糖能做什么？","🎿",.ginger)
        case .dip:return Entry("可可浴","循着可可香气走，差点把自己当蘸饼","可可杯旁，帮它站稳脚跟","☕",.ginger)
        case .spot:return Entry("神秘光点","光点跳到尾巴上，猫转圈追","指针靠近光点，引它扑向坐垫","✨",.kitten)
        case .tail:return Entry("尾巴惊魂","被自己尾巴吓到，假装若无其事地洗脸","碰一碰橘猫身后的尾巴","🐈",.kitten)
        case .eyes:return Entry("盒子里的眼睛","盒盖合上，只剩两只眼睛，随后探出猫爪","盒盖合上后，留意那双眼睛","📦",.kitten)
        case .yarn:return Entry("毛线大作战","毛线球越滚越大，自己被缠成蝴蝶结","轻推越滚越大的毛线球","🧶",.kitten)
        case .cap:return Entry("飞来的帽子","小鹿甩了甩头，把挂在角上的帽子送回老人头上","点帽尖，让铃铛摇起来","🎅",.santa,.deer)
        case .ribbon:return Entry("一起打个结","两人从礼袋两端各拉出一节缎带，最后系成大蝴蝶结","点缎带，提前收紧","🎀",.santa,.express)
        case .wetLetter:return Entry("冰湖来信","企鹅钓起湿漉漉的信，老人捂干后读出鱼形图案","点信，抖掉水珠","✉️",.santa,.penguin)
        case .wreath:return Entry("松果花环","松鼠藏进礼袋数松果，老人掏出一串松果花环","点袋口，松鼠先探头","🌰",.santa,.squirrel)
        case .gloves:return Entry("长耳手套","兔子帮老人把两只丢失的手套套在长耳朵上送回来","点其中一只手套","🧤",.santa,.rabbit)
        case .biscuit:return Entry("真饼干在这儿","老人把姜饼人错当点心，姜饼人跳开递上真饼干","点曲奇，替姜饼人解围","🍪",.santa,.ginger)
        case .bagCat:return Entry("礼袋有猫","礼袋怎么也扎不上，里面伸出一只睡迷糊的猫爪","点袋口，猫钻出来","🎁",.santa,.kitten)
        case .whistle:return Entry("双声汽笛","小鹿站在站台学汽笛，两股白气在空中相遇","点车头回应","💨",.deer,.express)
        case .tow:return Entry("围巾救援","冰面太滑，小鹿叼住围巾拉企鹅上岸","点围巾末端","🧣",.deer,.penguin)
        case .fare:return Entry("一颗松果的车费","松鼠爬到鹿角上搭便车，在终点留一颗松果作车费","点松果，换到另一边鹿角","🌰",.deer,.squirrel)
        case .tracks:return Entry("爱心足迹","两位合力用蹄印和兔爪印踩出一颗心","点缺口补最后一个印记","💛",.deer,.rabbit)
        case .candyHorns:return Entry("糖果鹿角","姜饼人用拐杖糖模仿鹿角，小鹿跟着摆头","点糖杖换方向","🍭",.deer,.ginger)
        case .pounce:return Entry("逗猫尾巴","猫把鹿尾巴当逗猫棒，扑空后钻到鹿肚子下","轻扫鹿尾巴","🐾",.deer,.kitten)
        case .fridge:return Entry("冰箱乘客","小熊送来小冰箱，企鹅打开后钻进去纳凉","点箱门，看看谁在里面晃动","🧊",.express,.penguin)
        case .wagon:return Entry("漏斗车厢","松鼠往货斗放松果，另一端滚出一颗，小熊忙着接","点车厢挡板","🚂",.express,.squirrel)
        case .lamp:return Entry("长耳剪影","小熊用车灯照雪地，雪兔把耳朵投成大影子","点灯，影子缩小","💡",.express,.rabbit)
        case .wheel:return Entry("曲奇车轮","姜饼人拿曲奇当备用车轮，试转时撒出糖屑","点曲奇让它多转一圈","🍪",.express,.ginger)
        case .roof:return Entry("车顶小乘客","猫趴上停稳的车顶，发车时惊醒，慌忙抱住小烟囱","把猫轻放到停稳的车厢上","🐈",.express,.kitten)
        case .swap:return Entry("寄错了","冰洞与树洞之间传错包裹，两人交换小鱼和松果","点小鱼帮忙交换","📦",.penguin,.squirrel)
        case .snowFight:return Entry("雪花碰撞","两边同时扔雪球，雪球在半空撞成雪花","点雪球，让其中一颗飞高","❄️",.penguin,.rabbit)
        case .candyRod:return Entry("冰糖鱼竿","姜饼人把糖杖借给企鹅当竿，钓上来一串冰糖","点糖杖收线","🍬",.penguin,.ginger)
        case .thief:return Entry("抓个现行","猫伸爪偷鱼，企鹅早有准备，递来一条小鱼干","点鱼桶提醒企鹅","🐟",.penguin,.kitten)
        case .pantry:return Entry("冬粮交换","两人交换过冬粮，发现彼此的口粮都不好藏","点树洞，把两份并排放好","🥕",.squirrel,.rabbit)
        case .nut:return Entry("糖霜坚果","松鼠以为糖豆是坚果，姜饼人用糖霜替它做一颗","点糖霜袋","🌰",.squirrel,.ginger)
        case .scarf:return Entry("拆了又织","松鼠卷毛线，橘猫在另一端拆，最后围成一条围巾","反向拖毛线球","🧶",.squirrel,.kitten)
        case .shoulders:return Entry("雪人指挥家","雪兔把姜饼人当雪人装饰，姜饼人站在雪人肩上指挥","点雪帽让它滑下来","☃️",.rabbit,.ginger)
        case .shareBox:return Entry("纸箱合租","两人抢一个纸箱，最后一对长耳和一条猫尾一起露出来","点盒盖，交换位置","📦",.rabbit,.kitten)
        case .bow:return Entry("缎带领结","猫追着绸带跑，姜饼人顺势给它打了领结","拖动缎带，换领结方向","🎀",.ginger,.kitten)
        case .aurora:return Entry("极光之夜","夜间一条柔和的绿紫色光带掠过屋顶","角色摘帽或抬头看","🌌")
        case .meteors:return Entry("流星雨","几颗流星分批划过，两位伙伴同时许愿","点落在雪道上的星屑，闪出小星座","🌠")
        case .whale:return Entry("星空鲸鱼","小鲸鱼从一侧云层游向另一侧，身后带一串星点","伙伴挥手，鲸鱼摆尾告别","🐋")
        case .gold:return Entry("神秘礼盒","金色盒子轻轻落地，丝带自己松开","点礼盒提前打开，飞出星星","🎁")
        case .footprints:return Entry("神秘脚印","足迹一个个出现，尽头钻出一只小访客","点最后的脚印，它会回头","🐾")
        case .fireworks:return Entry("冬日烟花","低空开出两三朵慢速雪花，避开频闪和游戏结算","伙伴一起鼓掌","🎆")
        case .nightTrain:return Entry("神秘列车","载着星光的金色列车滑过远景","已有列车时改演星光车厢经过站台","🚂")
        case .alive:return Entry("雪人复活","雪人趁伙伴背对时挪动两步，被发现后努力装作没动","指针靠近就定住，移开继续走","⛄")
        }
    }
    var group:Int {entry.cast.isEmpty ? 2 : entry.cast.count-1}
    var duration:Double {[7.0,9.0,13.0][group]}
    var needsDark:Bool {[.aurora,.meteors,.whale,.nightTrain,.shadow].contains(self)}
    var needsLight:Bool {[.antlers,.lamp,.shadow,.nightTrain,.aurora,.fireworks].contains(self)}
    func available(_ s:Story)->Bool {
        if needsDark && !s.night || needsLight && !s.lit {return false}
        if self == .chimney && (!s.hasScenery || s.building != .workshop) {return false}
        return true
    }
    static func pair(_ a:Friend,_ b:Friend)->Secret? {
        allCases.first {let f=$0.entry.cast;return f.count==2 && f.contains(a) && f.contains(b)}
    }
}

struct WinterSnack:Equatable {
    let icon:String,name:String
    init(_ icon:String,_ name:String) {self.icon=icon;self.name=name}
}
extension Friend {
    var snacks:[WinterSnack] {
        switch self {
        case .santa:return [.init("🥛","牛奶"),.init("🍪","曲奇")]
        case .deer:return [.init("🍎","苹果"),.init("🥕","胡萝卜")]
        case .express:return [.init("🍯","蜂蜜"),.init("☕","热可可")]
        case .penguin:return [.init("🐟","小鱼"),.init("🦐","鲜虾")]
        case .squirrel:return [.init("🌲","松果"),.init("🌰","坚果")]
        case .rabbit:return [.init("🥕","胡萝卜"),.init("🥬","白菜")]
        case .ginger:return [.init("🧁","糖霜"),.init("🍬","糖果")]
        case .kitten:return [.init("🐟","小鱼干"),.init("🥫","猫罐头")]
        case .robin:return []
        }
    }
}

enum TownHour:Int,CaseIterable {
    case dawn,lunch,tea,dusk,bed,night
    static func period(_ hour:Int)->Self? {
        switch hour {
        case 7..<9:return .dawn
        case 12:return .lunch
        case 15:return .tea
        case 18:return .dusk
        case 21:return .bed
        case 0..<5:return .night
        default:return nil
        }
    }
}

enum Pastime {
    case tale(Secret), snack(Friend,WinterSnack), play(Friend), routine(TownHour)
    var secret:Secret? {if case .tale(let v)=self {return v};return nil}
    var length:Double {
        switch self {
        case .tale(let id):return id.duration
        case .snack:return 4.6
        case .play:return 7
        case .routine:return 5
        }
    }
}

struct WinterAlbum:Codable,Equatable {
    static let key="WinterDock.album.v1"
    var found=Set<String>()
    var complete:Bool { Secret.allCases.allSatisfy { found.contains($0.id) } }
    // Optional so v1 albums (including already complete ones) never trigger on load.
    var finalePending:Bool?
    var recent=[String]()
    var hints=Set<Int>()
    var guidance:DockGuidance?
    var periods=[String:String]()
    var next=Double.random(in:180...360)
    var duet=Double.random(in:360...720)
    var rare=Double.random(in:3600...7200)
    var lastWake=0.0
    mutating func record(_ id:Secret)->Bool {
        recent=Array((recent+[id.rawValue]).suffix(3))
        return found.insert(id.rawValue).inserted
    }
    static func load(_ data:Data?)->Self {
        guard let data,var a=try? JSONDecoder().decode(Self.self,from:data) else {return Self()}
        a.found=a.found.intersection(Secret.allCases.map(\.rawValue))
        a.next=min(360,max(0,a.next));a.duet=min(720,max(0,a.duet));a.rare=min(7200,max(0,a.rare))
        return a
    }
    func pick(_ pool:[Secret])->Secret? {
        let unseen=pool.filter{!found.contains($0.id)}
        let fresh=pool.filter{!recent.contains($0.id)}
        return (unseen.isEmpty ? fresh.isEmpty ? pool:fresh:unseen).randomElement()
    }
}
