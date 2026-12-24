import Foundation

// Physical codes are local to the game's key window. No event tap or global shortcut.
enum GameKey:Hashable {
    case left,right,a,d,w,up,space,enter,escape,number(Int)
    static func decode(_ code:UInt16)->GameKey? {
        switch code {
        case 123:return .left
        case 124:return .right
        case 0:return .a
        case 2:return .d
        case 13:return .w
        case 126:return .up
        case 49:return .space
        case 36,76:return .enter
        case 53:return .escape
        case 18,83:return .number(1)
        case 19,84:return .number(2)
        case 20,85:return .number(3)
        case 21,86:return .number(4)
        case 23,87:return .number(5)
        case 22,88:return .number(6)
        default:return nil
        }
    }
    var jump:Bool {self == .space || self == .up || self == .w}
}
extension Show {
    var keyHelp:String {
        switch self {
        case .rescue:return "← → 或 A D 移动雪橇，躲开雪球"
        case .hideCat:return "数字 1–6 点选，或 ← → 加空格"
        case .buildSnow:return "← → 选装饰，空格或回车落下"
        case .runner:return "空格、↑ 或 W 跳跃，长按跳得高"
        case .curling:return "按住空格蓄力，松开滑出"
        default:return ""
        }
    }
}
extension GameRound {
    var steer:Double {
        let left=pressed.contains(.left) || pressed.contains(.a)
        let right=pressed.contains(.right) || pressed.contains(.d)
        return left==right ? 0:left ? -1:1
    }
    func key(_ key:GameKey,_ down:Bool,_ w:Double) {
        guard keyboard,result==nil,finishAt==nil else {return}
        if !down {
            guard pressed.remove(key) != nil else {return}
            if mode == .runner && key.jump && !pressed.contains(where:{$0.jump}) {run.held=false}
            if mode == .curling && key == .space && ice.charging != nil {
                ice.charging=nil
                if ice.power>=0.06 {ice.launch(time);cue("Tink")} else {ice.power=0}
            }
            return
        }
        guard pressed.insert(key).inserted else {return}
        let delta=key == .left ? -1:key == .right ? 1:0
        let confirm=key == .space || key == .enter
        switch mode {
        case .hideCat:
            guard shuffle.opened==nil && local>=shuffle.chooseAt else {return}
            if case .number(let n)=key, (1...shuffle.count).contains(n) {
                selection=n-1;pick(selection)
            } else if delta != 0 {
                selection=(selection+delta+shuffle.count)%shuffle.count
            } else if confirm {pick(selection)}
        case .buildSnow:
            if delta != 0 && snow.dressing && snow.dropAt==nil && snow.dressedAt==nil {selection=delta>0 ? 1:0}
            else if confirm {drop(w)}
        case .runner:if key.jump {jump()}
        case .curling:
            if key == .space && ice.launched==nil {ice.charging=time;ice.power=0}
        default:break
        }
    }
}
extension Story {
    func key(_ key:GameKey,_ down:Bool) {
        guard let g=round,g.keyboard,g.result==nil,shown else {return}
        if key == .escape {
            if down {paused.toggle();g.cancelInput()}
            return
        }
        if !paused {g.key(key,down,span)}
    }
}
