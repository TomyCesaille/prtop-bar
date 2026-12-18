import AppKit

let arguments = CommandLine.arguments

if arguments.contains("--version") {
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    print("PrtopBar \(version ?? "development build")")
    exit(0)
}

if let index = arguments.firstIndex(of: "--snapshot"), index + 1 < arguments.count {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    MainActor.assumeIsolated {
        Snapshot.write(to: URL(fileURLWithPath: arguments[index + 1]))
    }
    exit(0)
}

if let index = arguments.firstIndex(of: "--icon"), index + 1 < arguments.count {
    let png = MainActor.assumeIsolated { PrtopMark.appIcon(side: 1024).representation(using: .png, properties: [:]) }
    try png?.write(to: URL(fileURLWithPath: arguments[index + 1]))
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = MainActor.assumeIsolated { AppDelegate(demo: arguments.contains("--demo")) }
app.delegate = delegate
app.run()
