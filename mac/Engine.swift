import AppKit
import AVFoundation
import Carbon

struct Face: Decodable {
    var face: String
    var meaning: String
    var close: Bool
}
struct Reply: Decodable {
    var ready: Bool?
    var raw: String?
    var emphasis: String?
    var face: String?
    var choices: [Face]?
    var degraded: Bool?
    var problem: String?
}
protocol SpeechWorker:AnyObject {
    var onReply:((Reply)->Void)? {get set}
    var onExit:(()->Void)? {get set}
    func launch() throws
    func send(_ data:Data)
    func close()
}
final class Worker:SpeechWorker {
    private let writes = DispatchQueue(label:"Mana.speech.input",qos:.userInitiated)
    private let process = Process()
    private let incoming = Pipe()
    private let outgoing = Pipe()
    var onReply: ((Reply) -> Void)?
    var onExit: (() -> Void)?
    func launch() throws {
        let folder = Bundle.main.object(forInfoDictionaryKey: "ManaHome") as! String
        process.currentDirectoryURL = URL(fileURLWithPath: folder)
        process.executableURL = URL(fileURLWithPath: folder + "/.venv/bin/python")
        process.arguments = ["-Bu", "mac_worker.py"]
        process.environment = ["PATH":"/opt/homebrew/bin:/usr/bin:/bin", "HOME":NSHomeDirectory(), "PYTORCH_ENABLE_MPS_FALLBACK":"1","HF_HUB_OFFLINE":"1","PYTHONNOUSERSITE":"1","SPEECH_FP16":"1"]
        process.standardInput = incoming
        process.standardOutput = outgoing
        process.standardError = FileHandle.standardError
        process.terminationHandler = { [weak self] _ in DispatchQueue.main.async { self?.onExit?() } }
        try process.run()
        let handle = outgoing.fileHandleForReading
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var buffer = Data()
            var scratch = [UInt8](repeating:0,count:16384)
            while true {
                let size = scratch.withUnsafeMutableBytes { Darwin.read(handle.fileDescriptor,$0.baseAddress,$0.count) }
                if size < 0 && errno == EINTR { continue }
                guard size>0 else { break }
                buffer.append(contentsOf:scratch.prefix(size))
                while let end = buffer.firstIndex(of: 10) {
                    let line = Data(buffer.prefix(upTo: end))
                    buffer.removeSubrange(...end)
                    guard let message = try? JSONDecoder().decode(Reply.self, from: line) else { continue }
                    DispatchQueue.main.async { self?.onReply?(message) }
                }
            }
        }
    }
    func send(_ bytes: Data) {
        var length = UInt32(bytes.count).littleEndian
        var packet = withUnsafeBytes(of: &length) { Data($0) }
        packet.append(bytes)
        let payload = packet
        writes.async { [weak self] in
            do { try self?.incoming.fileHandleForWriting.write(contentsOf: payload) }
            catch { DispatchQueue.main.async { self?.onExit?() } }
        }
    }
    func close() {
        onExit = nil
        onReply = nil
        let handle=incoming.fileHandleForWriting
        writes.async { try? handle.close() }
        let child=process
        DispatchQueue.global().asyncAfter(deadline:.now()+2) {
            if child.isRunning {child.terminate()}
        }
    }
}


enum KeyMode: String, CaseIterable {
    case controlOption = "Control + Option", controlShift = "Control + Shift", optionShift = "Option + Shift"
    var flags: CGEventFlags {
        switch self {
        case .controlOption: return [.maskControl,.maskAlternate]
        case .controlShift: return [.maskControl,.maskShift]
        case .optionShift: return [.maskAlternate,.maskShift]
        }
    }
    var symbols: [String] {
        switch self {
        case .controlOption: return ["⌃ Control","⌥ Option"]
        case .controlShift: return ["⌃ Control","⇧ Shift"]
        case .optionShift: return ["⌥ Option","⇧ Shift"]
        }
    }
}
struct Hold {
    enum Action { case none, begin, finish, cancel }
    private var blocked = false
    private var held = false
    private var downCount: UInt32 = 0
    mutating func step(_ flags: CGEventFlags, count: UInt32, mode: KeyMode) -> Action {
        let mods = flags.intersection([.maskControl,.maskAlternate,.maskCommand,.maskShift,.maskSecondaryFn])
        let exact = mods == mode.flags
        if blocked {
            if !mods.isSuperset(of: mode.flags) { blocked = false }
            return .none
        }
        if held {
            if count != downCount || !mods.subtracting(mode.flags).isEmpty {
                held = false
                blocked = true
                return .cancel
            }
            if !exact { held = false; return .finish }
        } else if exact {
            held = true
            downCount = count
            return .begin
        } else if mods.isSuperset(of: mode.flags) { blocked = true }
        return .none
    }
}
