import AppKit
@main enum ComposerTest {
    static func main(){
        let pid=pid_t(CommandLine.arguments[1])!
        guard pid==getppid(),NSRunningApplication(processIdentifier:pid)?.bundleURL?.lastPathComponent=="Electron.app",
              NSWorkspace.shared.frontmostApplication?.processIdentifier==pid,let dest=Destination.current(),dest.pid==pid else {print("Missing composer");exit(2)}
        let count=NSPasteboard.general.changeCount
        let change=ProcessInfo.processInfo.environment["MANA_SWITCH"] != nil
        if change {RunLoop.current.run(until:Date(timeIntervalSinceNow:0.68))}
        let start=Date()
        var result=Destination.Result.waiting
        while result == .waiting && Date().timeIntervalSince(start)<3.5 {
            RunLoop.current.run(until:Date(timeIntervalSinceNow:0.08))
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier==pid else {exit(3)}
            result=dest.attempt("Hello Mana! (╥﹏╥) 👩🏽‍🍳")
        }
        print(result,Date().timeIntervalSince(start))
        Thread.sleep(forTimeInterval:0.24)
        guard count==NSPasteboard.general.changeCount,result == (change ? .unavailable : .inserted) else {exit(4)}
    }
}
