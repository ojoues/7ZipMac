import FinderSync
import AppKit
import Foundation

private final class URLsHolder: NSObject {
    let urls: [URL]
    init(_ urls: [URL]) { self.urls = urls; super.init() }
}

private func find7z() -> String? {
    for c in ["/opt/homebrew/bin/7z", "/usr/local/bin/7z", "/opt/local/bin/7z"] {
        if FileManager.default.isExecutableFile(atPath: c) { return c }
    }
    return nil
}
private let archiveExts: Set<String> = ["7z","zip","tar","gz","tgz","bz2","tbz2","tbz","xz","txz","z","taz","tz","lzma","lz4","zst","lzip","wim","swm","esd","cab","arj","lzh","lha","rar","apk","deb","rpm","jar","war","ear","egg","msi","dmg","iso","img","udf","vhd","vhdx","vdi","vmdk","qcow","qcow2","squashfs","xar","cpio","chm","hxs"]

private func notify(_ title: String, _ msg: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    let script = "display notification \"\(msg.replacingOccurrences(of: "\"", with: "\\\""))\" with title \"\(title)\""
    p.arguments = ["-e", script]
    try? p.run()
}

private func run7z(args: [String], successMsg: String) {
    guard let bin = find7z() else { notify("7-Zip", "7z nao encontrado: brew install p7zip"); return }
    DispatchQueue.global(qos: .userInitiated).async {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: bin)
        p.arguments = args
        p.standardOutput = Pipe(); p.standardError = Pipe()
        do { try p.run() } catch { notify("7-Zip", "Erro: \(error.localizedDescription)"); return }
        p.waitUntilExit()
        if p.terminationStatus == 0 {
            notify("7-Zip", successMsg)
        } else {
            notify("7-Zip", "Falhou (codigo \(p.terminationStatus))")
        }
    }
}

private func archiveName(for urls: [URL], ext: String) -> URL {
    if urls.count == 1 {
        let u = urls[0]
        return u.deletingLastPathComponent()
            .appendingPathComponent(u.deletingPathExtension().lastPathComponent + "." + ext)
    }
    let dir = urls[0].deletingLastPathComponent()
    let base = dir.lastPathComponent.isEmpty ? "Archive" : dir.lastPathComponent
    return dir.appendingPathComponent(base + "." + ext)
}

class FinderSyncExtension: FIFinderSync {
    override init() {
        super.init()
        // Show the menu everywhere (Finder windows under /)
        FIFinderSyncController.default().directoryURLs = [
            URL(fileURLWithPath: "/"),
            FileManager.default.homeDirectoryForCurrentUser
        ]
    }

    override func menu(for kind: FIMenuKind) -> NSMenu? {
        let ctrl = FIFinderSyncController.default()
        var urls: [URL] = []
        if kind == .contextualMenuForItems || kind == .contextualMenuForSidebar {
            urls = ctrl.selectedItemURLs() ?? []
            if urls.isEmpty, let t = ctrl.targetedURL() { urls = [t] }
        } else if kind == .contextualMenuForContainer {
            if let t = ctrl.targetedURL() { urls = [t] }
        } else {
            return nil
        }
        guard !urls.isEmpty else { return nil }

        let holder = URLsHolder(urls)
        let hasArchive = urls.contains { archiveExts.contains($0.pathExtension.lowercased()) }

        let menu = NSMenu()
        let sub = NSMenuItem(title: "7-Zip", action: nil, keyEquivalent: "")
        let subMenu = NSMenu()
        func add(_ title: String, _ sel: Selector) {
            let i = NSMenuItem(title: title, action: sel, keyEquivalent: "")
            i.target = self
            i.representedObject = holder
            subMenu.addItem(i)
        }
        add("Adicionar ao Arquivo…", #selector(addToArchive(_:)))
        subMenu.addItem(.separator())
        add("Comprimir para .7z", #selector(compress7z(_:)))
        add("Comprimir para .zip", #selector(compressZip(_:)))
        subMenu.addItem(.separator())
        if hasArchive {
            add("Extrair Aqui", #selector(extractHere(_:)))
            add("Extrair para Pasta", #selector(extractToFolder(_:)))
            add("Testar Arquivo", #selector(testArchive(_:)))
            subMenu.addItem(.separator())
        }
        add("Abrir o 7-Zip", #selector(openApp(_:)))
        sub.submenu = subMenu
        menu.addItem(sub)
        return menu
    }

    private func urls(from sender: NSMenuItem) -> [URL] {
        (sender.representedObject as? URLsHolder)?.urls ?? []
    }

    @objc func addToArchive(_ sender: NSMenuItem) {
        let urls = urls(from: sender)
        guard !urls.isEmpty else { return }
        // Standalone Add window (no main window): pass files as --quick-add arguments
        let appURL = URL(fileURLWithPath: "/Applications/7-Zip.app")
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.arguments = ["--quick-add"] + urls.map { $0.path }
        NSWorkspace.shared.open(appURL, configuration: cfg) { _, _ in }
    }

    @objc func openApp(_ sender: NSMenuItem) {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/7-Zip.app"))
    }

    @objc func compress7z(_ sender: NSMenuItem) { compress(sender, ext: "7z", format: "7z") }
    @objc func compressZip(_ sender: NSMenuItem) { compress(sender, ext: "zip", format: "zip") }

    private func compress(_ sender: NSMenuItem, ext: String, format: String) {
        let urls = urls(from: sender)
        guard !urls.isEmpty else { return }
        let archive = archiveName(for: urls, ext: ext)
        var args = ["a", "-y", "-bsp1", "-t\(format)", "-mx=5", "-mmt=on", archive.path]
        args += urls.map { $0.path }
        run7z(args: args, successMsg: "Criado: \(archive.lastPathComponent)")
    }

    @objc func extractHere(_ sender: NSMenuItem) {
        let archives = urls(from: sender).filter { archiveExts.contains($0.pathExtension.lowercased()) }
        guard !archives.isEmpty else { return }
        for a in archives {
            let dest = a.deletingLastPathComponent()
            run7z(args: ["x", "-y", "-bsp1", "-aou", "-o\(dest.path)", a.path],
                  successMsg: "Extraido: \(a.lastPathComponent)")
        }
    }

    @objc func extractToFolder(_ sender: NSMenuItem) {
        let archives = urls(from: sender).filter { archiveExts.contains($0.pathExtension.lowercased()) }
        guard !archives.isEmpty else { return }
        for a in archives {
            var stem = a.deletingPathExtension().lastPathComponent
            if stem.lowercased().hasSuffix(".tar") { stem = String(stem.dropLast(4)) }
            if stem.isEmpty { stem = "Archive" }
            let parent = a.deletingLastPathComponent()
            var dest = parent.appendingPathComponent(stem)
            var n = 1
            while FileManager.default.fileExists(atPath: dest.path) {
                dest = parent.appendingPathComponent("\(stem) (\(n))")
                n += 1
            }
            try? FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
            run7z(args: ["x", "-y", "-bsp1", "-aou", "-o\(dest.path)", a.path],
                  successMsg: "Extraido para: \(dest.lastPathComponent)/")
        }
    }

    @objc func testArchive(_ sender: NSMenuItem) {
        let archives = urls(from: sender).filter { archiveExts.contains($0.pathExtension.lowercased()) }
        guard !archives.isEmpty else { return }
        for a in archives {
            run7z(args: ["t", "-y", "-bsp1", a.path], successMsg: "OK: \(a.lastPathComponent)")
        }
    }
}
