import SwiftUI
import AppKit
import Darwin

// MARK: - 7z lookup (GUI apps launched from Finder don't inherit Homebrew PATH)

func find7z() -> String? {
    // Prefer the real binary over Homebrew's /bin/sh wrapper script: pausing a
    // process only stops the wrapper shell, the actual 7z child keeps running.
    func realBinary(from candidate: String) -> String? {
        let resolved = (candidate as NSString).resolvingSymlinksInPath
        let guesses = [
            ((resolved as NSString).deletingLastPathComponent as NSString)
                .appendingPathComponent("../lib/p7zip/7z"),
            "/opt/homebrew/Cellar/p7zip/17.06/lib/p7zip/7z",
        ]
        for g in guesses {
            let norm = (g as NSString).standardizingPath
            if FileManager.default.isExecutableFile(atPath: norm) { return norm }
        }
        // Cellar glob (any p7zip version)
        for base in ["/opt/homebrew/Cellar/p7zip", "/usr/local/Cellar/p7zip"] {
            if let vers = try? FileManager.default.contentsOfDirectory(atPath: base) {
                for v in vers.sorted() {
                    let p = "\(base)/\(v)/lib/p7zip/7z"
                    if FileManager.default.isExecutableFile(atPath: p) { return p }
                }
            }
        }
        return nil
    }
    let candidates = ["/opt/homebrew/bin/7z", "/usr/local/bin/7z", "/opt/local/bin/7z"]
    for c in candidates where FileManager.default.isExecutableFile(atPath: c) {
        return realBinary(from: c) ?? c
    }
    // Fallback: search a sane PATH
    let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
    for dir in (path.split(separator: ":").map(String.init) + ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin"]) {
        let p = (dir as NSString).appendingPathComponent("7z")
        if FileManager.default.isExecutableFile(atPath: p) { return realBinary(from: p) ?? p }
    }
    return nil
}

var sevenZipPath: String? = find7z()

/// Locates the Homebrew executable, if installed (needed for in-app p7zip install).
func findBrew() -> String? {
    for c in ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"] where FileManager.default.isExecutableFile(atPath: c) {
        return c
    }
    return nil
}

// MARK: - Language (pt-BR default; literal SwiftUI strings come from Localizable.strings)

enum AppLang {
    static var code: String { UserDefaults.standard.string(forKey: "appLanguage") ?? "pt-BR" }
    static var isPT: Bool { code.hasPrefix("pt") }
}

/// Translates dynamic (non-literal) strings at runtime.
func tr(_ en: String) -> String {
    guard AppLang.isPT else { return en }
    let pt: [String: String] = [
        "Store": "Armazenar", "Fastest": "Mais rápido", "Fast": "Rápido",
        "Normal": "Normal", "Maximum": "Máximo", "Ultra": "Ultra",
        "File Folder": "Pasta", "7z Archive": "Arquivo 7z", "ZIP Archive": "Arquivo ZIP",
        "TAR Archive": "Arquivo TAR", "GZIP Archive": "Arquivo GZIP", "BZIP2 Archive": "Arquivo BZIP2",
        "XZ Archive": "Arquivo XZ", "WIM Archive": "Arquivo WIM", "RAR Archive": "Arquivo RAR",
        "ISO Image": "Imagem ISO", "DMG Image": "Imagem DMG", "Text Document": "Documento de texto",
        "Image": "Imagem", "Audio": "Áudio", "Video": "Vídeo", "PDF Document": "Documento PDF",
        "Application": "Aplicativo", "File": "Arquivo",
        "items": "itens", "item": "item", "selected": "selecionado(s)", "file(s) selected": "arquivo(s) selecionado(s)",
        "Working…": "Trabalhando…", "Done": "Concluído", "Finished with errors": "Terminado com erros",
        "Back to Files": "Voltar aos Arquivos", "Listing archive…": "Listando arquivo compactado…",
        "Reload": "Recarregar", "Extract Selected…": "Extrair Selecionados…", "Extract All…": "Extrair Tudo…",
        "Packed": "Compactado", "Method": "Método", "Open": "Abrir",
        "item(s)": "item(ns)", "Delete": "Excluir", "Cancel": "Cancelar",
        "Pause": "Pausar", "Resume": "Continuar", "Paused": "Pausado",
        "Elapsed": "Decorrido", "Remaining": "Restante", "Up": "Subir",
    ]
    return pt[en] ?? en
}

// MARK: - Models

struct FileItem: Identifiable {
    let url: URL
    var id: URL { url }
    var name: String { url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent }
    var isDirectory: Bool = false
    var isArchive: Bool = false
    var size: Int64 = 0
    var modified: Date? = nil
    var fileType: String = ""
    var ext: String { url.pathExtension.lowercased() }
}

let archiveExtensions: Set<String> = [
    "7z","zip","tar","gz","tgz","bz2","tbz2","tbz","xz","txz","z","taz","tz","lzma","lz4","zst","lzip",
    "wim","swm","esd","cab","arj","lzh","lha","rar","apk","deb","rpm","jar","war","ear","egg","msi",
    "dmg","iso","img","udf","vhd","vhdx","vdi","vmdk","qcow","qcow2","squashfs","xar","cpio","chm","hxs","7zip"
]

func isArchiveURL(_ u: URL) -> Bool { archiveExtensions.contains(u.pathExtension.lowercased()) }

func humanSize(_ n: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
}

func fileTypeLabel(_ item: FileItem) -> String {
    if item.isDirectory { return tr("File Folder") }
    switch item.ext {
    case "7z": return tr("7z Archive")
    case "zip": return tr("ZIP Archive")
    case "tar": return tr("TAR Archive")
    case "gz", "tgz": return tr("GZIP Archive")
    case "bz2": return tr("BZIP2 Archive")
    case "xz": return tr("XZ Archive")
    case "wim": return tr("WIM Archive")
    case "rar": return tr("RAR Archive")
    case "iso": return tr("ISO Image")
    case "dmg": return tr("DMG Image")
    case "txt", "md", "log": return tr("Text Document")
    case "jpg", "jpeg", "png", "gif", "heic", "webp", "tiff": return tr("Image")
    case "mp3", "wav", "flac", "aac": return tr("Audio")
    case "mp4", "mov", "mkv", "avi": return tr("Video")
    case "pdf": return tr("PDF Document")
    case "app": return tr("Application")
    default: return item.ext.isEmpty ? tr("File") : "\(item.ext.uppercased()) File"
    }
}

// MARK: - Add to Archive options

struct AddOptions {
    var archivePath: String = ""
    var format: String = "7z"
    var level: Int = 5
    var method: String = "LZMA2"
    var dictionarySize: String = "32m"
    var wordSize: String = "64"
    var solid: Bool = true
    var solidSize: String = "32m"
    var threads: Int = 0 // 0 = auto
    var splitSize: String = ""
    var updateMode: String = "Add and replace files"
    var params: String = ""
    var password: String = ""
    var confirmPassword: String = ""
    var showPassword: Bool = false
    var encryptNames: Bool = false
    var deleteAfter: Bool = false

    var levelName: String {
        switch level {
        case 0: return tr("Store")
        case 1: return tr("Fastest")
        case 2,3: return tr("Fast")
        case 4,5,6: return tr("Normal")
        case 7,8: return tr("Maximum")
        default: return tr("Ultra")
        }
    }
    var passwordsMatch: Bool { password == confirmPassword }
    var suggestedFormat: String {
        let e = (archivePath as NSString).pathExtension.lowercased()
        return ["7z","zip","tar","gz","gzip","bz2","bzip2","xz","wim"].contains(e) ? e : format
    }
}

let dictSizes7z = ["4k","16k","64k","256k","1m","2m","4m","8m","16m","32m","64m","128m","256m","512m","1g","1536m"]
let dictSizesZip = ["32k","64k","128k","256k","1m","2m","4m","8m","16m","32m","64m"]
let wordSizes = ["4","8","16","32","48","64","96","128","192","273"]
let solidSizes = ["32k","64k","128k","256k","512k","1m","2m","4m","8m","16m","32m","64m","128m","256m","512m","1g","2g","4g"]

func methods(for format: String) -> [String] {
    switch format {
    case "7z": return ["LZMA2","LZMA","PPMd","BCJ","Copy"]
    case "zip": return ["Deflate","Deflate64","BZip2","LZMA","PPMd","Copy"]
    case "xz": return ["LZMA2","LZMA","Copy"]
    case "wim": return ["LZMS","LZMA","Copy"]
    default: return ["Copy","LZMA2","Deflate","BZip2"]
    }
}
func dictSizes(for format: String) -> [String] { format == "zip" || format == "gzip" || format == "bzip2" ? dictSizesZip : dictSizes7z }

// MARK: - Runner (runs 7z, streams output, parses %)

func fmtDuration(_ s: TimeInterval) -> String {
    let t = max(0, Int(s.rounded()))
    if t < 60 { return "\(t)s" }
    if t < 3600 { return String(format: "%d:%02d", t / 60, t % 60) }
    return String(format: "%d:%02d:%02d", t / 3600, (t / 60) % 60, t % 60)
}

final class Runner: ObservableObject {
    @Published var isRunning = false
    @Published var progress: Double = 0
    @Published var currentFile: String = ""
    @Published var log: String = ""
    @Published var finishedOK: Bool? = nil
    @Published var showProgress = false
    @Published var isPaused = false
    @Published var startedAt: Date? = nil
    @Published var finishedAt: Date? = nil
    var standaloneProgress = false   // quick-service mode: progress is the window itself, no sheet
    private var pausedAt: Date? = nil
    private var pausedDuration: TimeInterval = 0
    private var pausedPIDs: [pid_t] = []
    var onFinished: ((Bool) -> Void)? = nil
    var process: Process? = nil
    private var buffer = ""
    private var pendingSegment = ""   // incomplete log segment (no terminator yet)

    /// Elapsed time excluding paused time; frozen while paused and after finishing.
    func elapsed(at now: Date = Date()) -> TimeInterval {
        guard let start = startedAt else { return 0 }
        let end: Date
        if isPaused {
            end = pausedAt ?? now
        } else if !isRunning, let finishedAt = finishedAt {
            end = finishedAt
        } else {
            end = now
        }
        return max(0, end.timeIntervalSince(start) - pausedDuration)
    }

    /// All descendant PIDs of `root` (the Homebrew 7z is a shell wrapper around the real binary).
    func descendantPIDs(of root: pid_t) -> [pid_t] {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/ps")
        p.arguments = ["-axo", "pid=,ppid="]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = Pipe()
        guard (try? p.run()) != nil else { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let text = String(data: data, encoding: .utf8) ?? ""
        var children: [pid_t: [pid_t]] = [:]
        for line in text.components(separatedBy: "\n") {
            let parts = line.split(separator: " ", omittingEmptySubsequences: true)
            if parts.count == 2, let pid = pid_t(parts[0]), let ppid = pid_t(parts[1]) {
                children[ppid, default: []].append(pid)
            }
        }
        var result: [pid_t] = []
        var queue: [pid_t] = [root]
        while !queue.isEmpty {
            let cur = queue.removeFirst()
            for c in children[cur] ?? [] { result.append(c); queue.append(c) }
        }
        return result
    }

    /// Estimated remaining time from current progress (nil = not estimable yet).
    func estimatedRemaining(at now: Date = Date()) -> TimeInterval? {
        guard isRunning, !isPaused, progress > 0.005 else { return nil }
        let e = elapsed(at: now)
        guard e >= 1 else { return nil }
        return e * (1.0 - progress) / progress
    }

    func togglePause() {
        guard isRunning, let p = process else { return }
        let pid = p.processIdentifier
        if isPaused {
            for t in pausedPIDs { kill(t, SIGCONT) }
            kill(pid, SIGCONT)
            if let pausedAt = pausedAt { pausedDuration += Date().timeIntervalSince(pausedAt) }
            self.pausedAt = nil
            pausedPIDs = []
            isPaused = false
        } else {
            // Stop descendants (leaves first) and the process itself, so the
            // real 7z binary — not just a wrapper shell — actually halts.
            var targets = descendantPIDs(of: pid)
            targets.append(pid)
            pausedPIDs = targets
            for t in targets.reversed() { kill(t, SIGSTOP) }
            pausedAt = Date()
            isPaused = true
        }
    }

    func flushPendingSegment() {
        let t = pendingSegment.trimmingCharacters(in: .whitespaces)
        if !t.isEmpty { buffer += t + "\n" }
        pendingSegment = ""
        if buffer.count > 200_000 { buffer = String(buffer.suffix(150_000)) }
        log = buffer
    }

    func appendLog(_ s: String) {
        // Progress = LAST percentage in this chunk (a chunk may hold many updates).
        if let regex = try? NSRegularExpression(pattern: "(\\d{1,3})%") {
            let ns = s as NSString
            let matches = regex.matches(in: s, range: NSRange(location: 0, length: ns.length))
            if let last = matches.last, let v = Double(ns.substring(with: last.range(at: 1))) {
                progress = v / 100.0
                let tailStart = last.range.location + last.range.length
                if tailStart < ns.length {
                    let tail = ns.substring(from: tailStart)
                    let rest = tail.components(separatedBy: CharacterSet(charactersIn: "\n\r\u{08}")).first?
                        .trimmingCharacters(in: .whitespaces) ?? ""
                    // e.g. "1 + big.bin" or "1234 - file/name"
                    let cleaned = rest
                        .replacingOccurrences(of: #"^\d+\s*\+\s*"#, with: "", options: .regularExpression)
                        .replacingOccurrences(of: #"^\d+\s*-\s*"#, with: "", options: .regularExpression)
                    if !cleaned.isEmpty { currentFile = cleaned }
                }
            }
        }
        // p7zip separates progress updates with \n, \r or backspaces on the same
        // terminal line. Emit each completed segment as its own log line so the
        // percentages form a clean sequential list; keep the tail as pending.
        pendingSegment += s
        let parts = pendingSegment.components(separatedBy: CharacterSet(charactersIn: "\n\r\u{08}"))
        pendingSegment = parts.last ?? ""
        for seg in parts.dropLast() {
            let t = seg.trimmingCharacters(in: .whitespaces)
            if !t.isEmpty { buffer += t + "\n" }
        }
        if buffer.count > 200_000 { buffer = String(buffer.suffix(150_000)) }
        let tail = pendingSegment.trimmingCharacters(in: .whitespaces)
        log = tail.isEmpty ? buffer : buffer + tail
    }

    func run(executable: String, args: [String], cwd: URL? = nil, title: String) {
        startedAt = Date(); finishedAt = nil; pausedAt = nil; pausedDuration = 0; isPaused = false; pausedPIDs = []
        // `executable` wins when it exists (allows Homebrew install runs);
        // otherwise fall back to the located 7z binary.
        let bin = FileManager.default.isExecutableFile(atPath: executable) ? executable : (sevenZipPath ?? executable)
        guard FileManager.default.isExecutableFile(atPath: bin) else {
            appendLog("\(executable) não encontrado.\n"); showProgress = !standaloneProgress; finishedOK = false; isRunning = false
            finishedAt = Date()
            onFinished?(false)
            return
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: bin)
        p.arguments = args
        if let cwd = cwd { p.currentDirectoryURL = cwd }
        // GUI launches may lack Homebrew in PATH (brew itself needs it to find ruby etc.)
        var env = ProcessInfo.processInfo.environment
        let extraPath = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        env["PATH"] = ((env["PATH"] ?? "").isEmpty ? extraPath : "\(env["PATH"]!):\(extraPath)")
        p.environment = env
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        buffer = "$ \(title)\n$ \(bin) \(args.joined(separator: " "))\n\n"
        pendingSegment = ""
        log = buffer
        progress = 0; currentFile = ""; finishedOK = nil; isRunning = true; showProgress = !standaloneProgress
        process = p
        pipe.fileHandleForReading.readabilityHandler = { [weak self] fh in
            let data = fh.availableData
            guard !data.isEmpty, let s = String(data: data, encoding: .utf8) else { return }
            DispatchQueue.main.async { self?.appendLog(s) }
        }
        p.terminationHandler = { [weak self] proc in
            pipe.fileHandleForReading.readabilityHandler = nil
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isRunning = false
                self.isPaused = false
                // Cont any paused descendants so nothing is left stopped, then freeze the clock.
                for t in self.pausedPIDs { kill(t, SIGCONT) }
                self.pausedPIDs = []
                if let pausedAt = self.pausedAt { self.pausedDuration += Date().timeIntervalSince(pausedAt) }
                self.pausedAt = nil
                self.finishedAt = Date()
                let ok = proc.terminationStatus == 0
                self.finishedOK = ok
                if ok { self.progress = 1.0 }
                self.flushPendingSegment()
                self.appendLog("\nProcesso terminado com código \(proc.terminationStatus)\n")
                self.process = nil
                self.onFinished?(ok)
            }
        }
        do {
            try p.run()
        } catch {
            appendLog("Erro ao executar 7z: \(error.localizedDescription)\n")
            isRunning = false; finishedOK = false; finishedAt = Date()
            onFinished?(false)
        }
    }

    func cancel() {
        guard let p = process else { return }
        if isPaused {
            for t in pausedPIDs { kill(t, SIGCONT) }
            kill(p.processIdentifier, SIGCONT)
            isPaused = false; pausedAt = nil; pausedPIDs = []
        }
        p.terminate()
    }

    func buildAddArgs(opts: AddOptions, files: [URL]) -> [String] {
        var args: [String] = []
        // command by update mode
        switch opts.updateMode {
        case "Update (add newer files)": args.append("u")
        case "Fresh (add only new files)": args.append("f")
        case "Synchronize (delete from archive)": args.append("s")
        default: args.append("a")
        }
        args += ["-y", "-bsp1", "-sccUTF-8"]
        args.append("-t\(opts.format)")
        args.append("-mx=\(opts.level)")
        if !methods(for: opts.format).isEmpty {
            args.append("-m0=\(opts.method)")
        }
        if opts.format == "7z" || opts.format == "xz" || opts.format == "wim" {
            args.append("-md=\(opts.dictionarySize)")
            if opts.method == "LZMA" { args.append("-mw=\(opts.wordSize)") } // -mw is invalid for LZMA2 on p7zip
        } else if opts.format == "zip" {
            args.append("-md=\(opts.dictionarySize)")
        }
        if opts.format == "7z" {
            args.append(opts.solid ? "-ms=on" : "-ms=off")
            if opts.solid {
                // -mqs sets solid size (p7zip supports -mqs=on|off per docs; size via -m0s? keep simple: solid on)
            }
        }
        if opts.threads > 0 { args.append("-mmt=\(opts.threads)") } else { args.append("-mmt=on") }
        if !opts.password.isEmpty {
            args.append("-p\(opts.password)")
            if opts.encryptNames && opts.format == "7z" { args.append("-mhe=on") }
        }
        let split = opts.splitSize.trimmingCharacters(in: .whitespaces)
        if !split.isEmpty { args.append("-v\(split)") }
        if opts.deleteAfter { args.append("-sdel") }
        // advanced free-form parameters (split on whitespace)
        if !opts.params.trimmingCharacters(in: .whitespaces).isEmpty {
            args += opts.params.split(separator: " ").map(String.init)
        }
        args.append(opts.archivePath)
        args += files.map { $0.path }
        return args
    }
}

// MARK: - Archive browsing

struct ArchiveEntry: Identifiable {
    let id: String          // path inside the archive (unique key)
    var path: String
    var isFolder: Bool = false
    var size: Int64 = 0
    var packed: Int64 = 0
    var modified: String = ""
    var method: String = ""
    var encrypted: Bool = false
    var name: String { (path as NSString).lastPathComponent }
}

func parseArchiveListing(_ text: String) -> [ArchiveEntry] {
    var entries: [ArchiveEntry] = []
    var cur: [String: String] = [:]
    var inList = false
    func flush() {
        guard let p = cur["Path"], !p.isEmpty, p != "." else { cur = [:]; return }
        let isFolder = cur["Folder"] == "+" || p.hasSuffix("/") || p.hasSuffix("\\")
            || (cur["Attributes"] ?? "").hasPrefix("D")
        entries.append(ArchiveEntry(
            id: p, path: p, isFolder: isFolder,
            size: Int64(cur["Size"] ?? "") ?? 0,
            packed: Int64(cur["Packed Size"] ?? "") ?? 0,
            modified: cur["Modified"] ?? "",
            method: cur["Method"] ?? "",
            encrypted: cur["Encrypted"] == "+"))
        cur = [:]
    }
    for line in text.components(separatedBy: "\n") {
        if line.hasPrefix("----------") { inList = true; continue }
        guard inList else { continue }
        if line.isEmpty { flush(); continue }
        if let r = line.range(of: " = ") {
            cur[String(line[line.startIndex..<r.lowerBound])] = String(line[r.upperBound...])
        }
    }
    flush()
    return entries
}

// MARK: - App state

final class AppState: ObservableObject {
    @Published var currentPath: URL = FileManager.default.homeDirectoryForCurrentUser
    @Published var items: [FileItem] = []
    @Published var selection: Set<URL> = []
    @Published var pathText: String = ""
    @Published var backStack: [URL] = []
    @Published var fwdStack: [URL] = []
    @Published var showHidden = false
    @Published var searchText = ""

    @Published var showAdd = false
    @Published var showExtract = false
    @Published var addOpts = AddOptions()
    @Published var addFiles: [URL] = []

    @Published var extractPath: String = ""
    @Published var extractPassword: String = ""
    @Published var extractOverwrite: String = "Auto-rename extracted files"
    @Published var extractFullPaths: Bool = true
    @Published var extractTarget: URL? = nil
    @Published var extractFiles: [String] = []   // entries inside the archive (empty = all)

    // Archive browsing mode (view contents without extracting)
    @Published var browsingArchive: URL? = nil
    @Published var archiveEntries: [ArchiveEntry] = []
    @Published var archiveSelection: Set<String> = []
    @Published var archiveLoading = false
    @Published var archiveError: String? = nil
    @Published var archivePassword: String = ""
    @Published var archiveSearch: String = ""
    @Published var archiveInnerFile: URL? = nil   // set when we descend into teste.tar inside teste.tar.gz
    @Published var archiveFolder: String = ""     // current folder inside the archive ("" = root, "/" separators)
    @Published var langNeedsRestart = false

    func effectiveArchive() -> URL { archiveInnerFile ?? browsingArchive ?? URL(fileURLWithPath: "/") }

    let runner = Runner()

    // Files handed to us by Finder (Quick Action / Finder Sync / `open -a`)
    private var pendingOpen: [URL] = []
    private var openWorkItem: DispatchWorkItem?

    // Quick service mode (Finder Quick Actions): run op immediately with progress UI
    @Published var isQuickMode = false
    @Published var isQuickAddMode = false   // standalone "Add to Archive" window (no main window behind)
    private struct QuickItem { var args: [String]; var title: String; var cwd: URL? = nil; var cleanupOnFail: URL? = nil; var destDir: URL? = nil }
    private var quickQueue: [QuickItem] = []
    private var currentQuickCleanup: URL? = nil
    private var currentQuickDest: URL? = nil          // extraction destination (auto-rename)
    private var currentQuickBefore: Set<String> = []  // dest snapshot taken before the run

    init() {
        pathText = currentPath.path
        load()
        // Launched with file arguments? e.g. open -a 7-Zip.app --args --open-files a b
        // Quick services: open -n -a 7-Zip.app --args --quick-compress=7z <files>
        let rawArgs = Array(CommandLine.arguments.dropFirst())
        var fileArgs: [String] = []
        var quickOp: String? = nil
        if let idx = rawArgs.firstIndex(where: { $0.hasPrefix("--quick-compress") || $0 == "--quick-extract" || $0 == "--quick-extract-folder" || $0 == "--quick-test" || $0 == "--quick-add" }) {
            let a = rawArgs[idx]
            if a.hasPrefix("--quick-compress") {
                let fmt = a.split(separator: "=", maxSplits: 1).last.map(String.init) ?? "7z"
                quickOp = "compress:\(fmt.isEmpty ? "7z" : fmt)"
            } else if a == "--quick-extract-folder" {
                quickOp = "extract-folder"
            } else if a == "--quick-extract" {
                quickOp = "extract"
            } else if a == "--quick-add" {
                quickOp = "add"
            } else {
                quickOp = "test"
            }
            fileArgs = Array(rawArgs[(idx + 1)...])
        } else if let idx = rawArgs.firstIndex(of: "--open-files") {
            fileArgs = Array(rawArgs[(idx + 1)...])
        } else {
            fileArgs = rawArgs.filter { FileManager.default.fileExists(atPath: $0) }
        }
        let urls = fileArgs.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        if !urls.isEmpty {
            if let op = quickOp {
                isQuickMode = true
                if op == "add" {
                    // Standalone Add dialog from the very first frame (no main window flash)
                    currentPath = urls[0].deletingLastPathComponent()
                    load()
                    prepareAdd(files: urls)
                    isQuickAddMode = true
                    runner.standaloneProgress = true
                } else {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                        self?.startQuickOperation(op, files: urls)
                    }
                }
            } else if urls.count == 1, isArchiveURL(urls[0]) {
                // Launched via Finder double-click on a single archive file.
                // Open the in-archive browser immediately (before the first
                // render) so the window shows the archive's files instead of
                // flashing the file-manager home screen first.
                openArchive(urls[0])
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                    self?.handleOpenURLs(urls)
                }
            }
        }
        // Missing 7z on a normal launch? Offer the Homebrew install once the
        // window is up. Quick-service launches run their own op, so skip there.
        if quickOp == nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                self?.promptInstallP7zipIfNeeded()
            }
        }
    }

    /// On launch without a 7z binary: if Homebrew is available, offer to
    /// install p7zip through it. Without Homebrew there is nothing to run,
    /// so we leave the status-bar hint (see README requirements).
    func promptInstallP7zipIfNeeded() {
        guard sevenZipPath == nil, findBrew() != nil else { return }
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "7z não encontrado"
        alert.informativeText = "O motor de linha de comando do 7-Zip (p7zip) não está instalado nesta máquina. Deseja instalá-lo agora via Homebrew (`brew install p7zip`)? É necessário ter o Homebrew instalado e conexão com a internet."
        alert.addButton(withTitle: "Instalar via Homebrew")
        alert.addButton(withTitle: "Agora não")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            installP7zipViaBrew()
        }
    }

    func installP7zipViaBrew() {
        guard let brew = findBrew() else { return }
        runner.onFinished = { [weak self] ok in
            guard let self = self else { return }
            if ok {
                sevenZipPath = find7z()
                self.objectWillChange.send()
                // If the archive browser was showing the "not found" error, reload it.
                if self.browsingArchive != nil, self.archiveError != nil { self.loadArchiveContents() }
            }
        }
        runner.run(executable: brew, args: ["install", "p7zip"], cwd: nil, title: "Instalar p7zip (Homebrew)")
    }

    /// Receives files from Finder (.onOpenURL): batch rapid calls, then
    /// open Add dialog (or Extract for a single archive).
    func handleOpenURLs(_ urls: [URL]) {
        let files = urls.filter { $0.isFileURL && FileManager.default.fileExists(atPath: $0.path) }
        guard !files.isEmpty else { return }
        pendingOpen.append(contentsOf: files.filter { !pendingOpen.contains($0) })
        let parent = files[0].deletingLastPathComponent()
        if !currentPath.path.isEmpty, parent.path != currentPath.path {
            currentPath = parent
        }
        load()
        selection = Set(pendingOpen)
        openWorkItem?.cancel()
        // Single archive file: open the in-archive browser immediately
        // (no 0.35s delay), so the archive view appears without waiting.
        if pendingOpen.count == 1, isArchiveURL(pendingOpen[0]) {
            let url = pendingOpen[0]
            pendingOpen = []
            openArchive(url)
            return
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, !self.pendingOpen.isEmpty else { return }
            let pending = self.pendingOpen
            self.pendingOpen = []
            if pending.count == 1, isArchiveURL(pending[0]) {
                // Opening an archive: look inside first, extract only when asked
                self.openArchive(pending[0])
            } else {
                self.openAdd(files: pending)
            }
        }
        openWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    var filteredItems: [FileItem] {
        var list = items
        if !searchText.isEmpty {
            list = list.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        }
        return list
    }

    func load() {
        pathText = currentPath.path
        selection = []
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey, .isHiddenKey]
        guard let urls = try? fm.contentsOfDirectory(at: currentPath, includingPropertiesForKeys: keys, options: [.skipsSubdirectoryDescendants]) else {
            items = []; return
        }
        var loaded: [FileItem] = urls.map { u in
            var dir = false; var size: Int64 = 0; var date: Date? = nil; var hidden = false
            if let v = try? u.resourceValues(forKeys: Set(keys)) {
                dir = v.isDirectory ?? false; size = Int64(v.fileSize ?? 0); date = v.contentModificationDate; hidden = v.isHidden ?? false
            }
            return FileItem(url: u, isDirectory: dir, isArchive: isArchiveURL(u), size: size, modified: date, fileType: "")
        }
        if !showHidden {
            loaded = loaded.filter { !$0.url.lastPathComponent.hasPrefix(".") }
        }
        // folders first, then archives, then name
        loaded.sort {
            if $0.isDirectory != $1.isDirectory { return $0.isDirectory && !$1.isDirectory }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        items = loaded
    }

    func navigate(to url: URL, pushHistory: Bool = true) {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return }
        if !isDir.boolValue {
            // archive: browse inside (no auto-extract) / file: open in default app
            if isArchiveURL(url) { openArchive(url) } else { NSWorkspace.shared.open(url) }
            return
        }
        if pushHistory {
            backStack.append(currentPath)
            fwdStack = []
        }
        currentPath = url
        load()
    }

    func goBack() { guard let prev = backStack.popLast() else { return }; fwdStack.append(currentPath); currentPath = prev; load() }
    func goForward() { guard let nxt = fwdStack.popLast() else { return }; backStack.append(currentPath); currentPath = nxt; load() }
    func goUp() { let p = currentPath.deletingLastPathComponent(); if p.path != currentPath.path { navigate(to: p) } }
    func refresh() { load() }

    func selectedURLs() -> [URL] { Array(selection) }

    // MARK: Quick service operations (Finder Quick Actions, with progress UI)

    func quickArchiveName(_ files: [URL], ext: String) -> URL {
        if files.count == 1 {
            let f = files[0]
            var base = f.deletingPathExtension().lastPathComponent
            if base.isEmpty { base = f.lastPathComponent }
            return f.deletingLastPathComponent().appendingPathComponent(base + "." + ext)
        }
        let dir = files[0].deletingLastPathComponent()
        let base = dir.lastPathComponent.isEmpty ? "Archive" : dir.lastPathComponent
        return dir.appendingPathComponent(base + "." + ext)
    }

    func startQuickOperation(_ op: String, files: [URL]) {
        isQuickMode = true
        runner.standaloneProgress = true   // window shows only the progress view
        quickQueue = []
        if op.hasPrefix("compress:") {
            let fmt = String(op.dropFirst("compress:".count))
            let archive = quickArchiveName(files, ext: fmt)
            let args = ["a", "-y", "-bsp1", "-sccUTF-8", "-t\(fmt)", "-mx=5", "-mmt=on", archive.path] + files.map { $0.path }
            quickQueue.append(QuickItem(args: args, title: "Compress", cwd: files[0].deletingLastPathComponent(), cleanupOnFail: archive))
        } else if op == "extract" {
            for f in files where isArchiveURL(f) {
                let dest = f.deletingLastPathComponent()
                quickQueue.append(QuickItem(args: ["x", "-y", "-bsp1", "-sccUTF-8", "-aou", "-o\(dest.path)", f.path], title: "Extract", destDir: dest))
            }
        } else if op == "extract-folder" {
            // Extract into a NEW folder named after the archive (stem), next
            // to the archive itself. Compound .tar.* strips both parts. If
            // that folder (or file) already exists, use "stem (1)", (2), …
            for f in files where isArchiveURL(f) {
                var stem = f.deletingPathExtension().lastPathComponent
                let lower = stem.lowercased()
                if lower.hasSuffix(".tar") { stem = String(stem.dropLast(4)) }
                if stem.isEmpty { stem = "Archive" }
                let parent = f.deletingLastPathComponent()
                var dest = parent.appendingPathComponent(stem)
                var n = 1
                while FileManager.default.fileExists(atPath: dest.path) {
                    dest = parent.appendingPathComponent("\(stem) (\(n))")
                    n += 1
                }
                // Create now so a second archive with the same stem bumps to (1) too.
                try? FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
                quickQueue.append(QuickItem(args: ["x", "-y", "-bsp1", "-sccUTF-8", "-aou", "-o\(dest.path)", f.path], title: "Extract", destDir: dest))
            }
        } else if op == "test" {
            for f in files where isArchiveURL(f) {
                quickQueue.append(QuickItem(args: ["t", "-y", "-bsp1", "-sccUTF-8", f.path], title: "Test"))
            }
        }
        runner.onFinished = { [weak self] ok in self?.quickDidFinish(ok: ok) }
        startNextQuick()
    }

    func startNextQuick() {
        guard let item = quickQueue.first else { return }
        quickQueue.removeFirst()
        currentQuickCleanup = item.cleanupOnFail
        currentQuickDest = item.destDir
        currentQuickBefore = item.destDir.map { snapshotFilePaths($0) } ?? []
        runner.run(executable: sevenZipPath ?? "7z", args: item.args, cwd: item.cwd, title: item.title)
    }

    func quickDidFinish(ok: Bool) {
        if !ok {
            if let c = currentQuickCleanup { try? FileManager.default.removeItem(at: c) }
            currentQuickCleanup = nil
            quickQueue = []
            return
        }
        currentQuickCleanup = nil
        if let dest = currentQuickDest {
            applyAutoRename(dest: dest, before: currentQuickBefore)
            currentQuickDest = nil; currentQuickBefore = []
        }
        if !quickQueue.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.startNextQuick() }
        }
    }

    func prepareAdd(files: [URL]) {
        guard !files.isEmpty else { return }
        addFiles = files
        // default archive name next to first selection / in current folder
        let base: String
        if files.count == 1 {
            base = files[0].deletingPathExtension().lastPathComponent
        } else {
            base = currentPath.lastPathComponent.isEmpty ? "Archive" : currentPath.lastPathComponent
        }
        let dir = files.count == 1 ? files[0].deletingLastPathComponent() : currentPath
        var opts = AddOptions()
        opts.archivePath = dir.appendingPathComponent(base + ".7z").path
        opts.format = "7z"; opts.method = "LZMA2"; opts.dictionarySize = "32m"
        addOpts = opts
    }

    func openAdd(files: [URL]? = nil) {
        let files = files ?? selectedURLs()
        guard !files.isEmpty else { return }
        prepareAdd(files: files)
        showAdd = true
    }

    /// Standalone Add (service): switch the same window to the progress view.
    func beginStandaloneAdd() {
        guard !addOpts.archivePath.isEmpty, addOpts.passwordsMatch else { return }
        isQuickAddMode = false
        runner.standaloneProgress = true
        startAdd()
    }

    func openExtract(for url: URL? = nil) {
        let target = url ?? selection.first(where: isArchiveURL) ?? selection.first
        guard let target = target else { return }
        extractTarget = target
        extractPath = currentPath.path
        extractPassword = ""
        extractFiles = []
        showExtract = true
    }

    // MARK: Archive browsing (open an archive and look inside, no extraction)

    func openArchive(_ url: URL) {
        browsingArchive = url
        archiveInnerFile = nil
        archiveEntries = []
        archiveSelection = []
        archiveError = nil
        archivePassword = ""
        archiveSearch = ""
        archiveFolder = ""
        loadArchiveContents()
    }

    func closeArchive() {
        browsingArchive = nil
        archiveInnerFile = nil
        archiveEntries = []
        archiveSelection = []
        archiveError = nil
        archiveFolder = ""
        load()
    }

    func enterArchiveFolder(_ path: String) {
        var p = path.replacingOccurrences(of: "\\", with: "/")
        while p.hasSuffix("/") && p.count > 1 { p.removeLast() }
        archiveFolder = p
        archiveSelection = []
    }

    func leaveArchiveFolder() {
        if let idx = archiveFolder.lastIndex(of: "/") {
            archiveFolder = String(archiveFolder[..<idx])
        } else {
            archiveFolder = ""
        }
        archiveSelection = []
    }

    func loadArchiveContents() {
        guard let arch = browsingArchive, let bin = sevenZipPath else {
            archiveError = "7z não encontrado (brew install p7zip)"
            return
        }
        archiveLoading = true
        archiveError = nil
        archiveInnerFile = nil
        // NOTE: archiveFolder intentionally preserved (reset only on
        // openArchive/closeArchive) so reloads after e.g. deleting an
        // entry stay in the folder being browsed.
        let pw = archivePassword
        DispatchQueue.global(qos: .userInitiated).async {
            func listFile(_ path: String) -> String {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: bin)
                var a = ["l", "-slt", "-sccUTF-8"]
                if !pw.isEmpty { a.append("-p\(pw)") }
                a.append(path)
                p.arguments = a
                let pipe = Pipe()
                p.standardOutput = pipe; p.standardError = pipe
                do {
                    try p.run()
                    let d = pipe.fileHandleForReading.readDataToEndOfFile()
                    p.waitUntilExit()
                    return String(data: d, encoding: .utf8) ?? ""
                } catch { return "Erro ao executar 7z: \(error.localizedDescription)" }
            }
            var out = listFile(arch.path)
            var entries = parseArchiveListing(out)
            var inner: URL? = nil
            // .tar.gz/.tgz/.tar.bz2 etc: 7z lists only the inner .tar — descend into it (like 7zFM)
            if entries.count == 1, let only = entries.first, !only.isFolder {
                let innerName = only.path.lowercased()
                let wrapExts: Set<String> = ["gz","tgz","bz2","tbz","tbz2","xz","txz","z","tz","lzma","zst"]
                let archExt = arch.pathExtension.lowercased()
                if wrapExts.contains(archExt) && (innerName.hasSuffix(".tar") || isArchiveURL(URL(fileURLWithPath: only.path))) {
                    let tmp = FileManager.default.temporaryDirectory
                        .appendingPathComponent("7zip-inner-\(UUID().uuidString)")
                        .appendingPathComponent((only.path as NSString).lastPathComponent)
                    try? FileManager.default.createDirectory(at: tmp.deletingLastPathComponent(), withIntermediateDirectories: true)
                    let p = Process()
                    p.executableURL = URL(fileURLWithPath: bin)
                    var a = ["x", "-y", "-so", "-sccUTF-8"]
                    if !pw.isEmpty { a.append("-p\(pw)") }
                    a += [arch.path, only.path]
                    p.arguments = a
                    FileManager.default.createFile(atPath: tmp.path, contents: nil)
                    if let fh = try? FileHandle(forWritingTo: tmp) {
                        p.standardOutput = fh
                        p.standardError = Pipe()
                        do { try p.run(); p.waitUntilExit(); try? fh.close() } catch {}
                        let innerOut = listFile(tmp.path)
                        let innerEntries = parseArchiveListing(innerOut)
                        if !innerEntries.isEmpty {
                            entries = innerEntries; inner = tmp; out = innerOut
                        }
                    }
                }
            }
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.archiveLoading = false
                self.archiveEntries = entries
                self.archiveSelection = []
                self.archiveInnerFile = inner
                // Se o 7z reportou erro (texto "Error" na saída), sempre mostre o erro
                let hasError = out.contains("Error") || out.contains("error")
                if entries.isEmpty && (hasError || out.isEmpty) {
                    self.archiveError = out.isEmpty ? "Arquivo vazio ou inválido" : String(out.suffix(1200))
                }
            }
        }
    }

    /// Entries directly inside `archiveFolder`: immediate subfolders
    /// (synthesized from deeper paths when the archive has no explicit
    /// folder entries) plus files at this level. Deeper items stay hidden
    /// until the user navigates into their folder.
    var visibleArchiveEntries: [ArchiveEntry] {
        let prefix = archiveFolder.isEmpty ? "" : archiveFolder + "/"
        var folders: [String: ArchiveEntry] = [:]
        var files: [ArchiveEntry] = []
        for e in archiveEntries {
            var p = e.path.replacingOccurrences(of: "\\", with: "/")
            while p.hasSuffix("/") && p.count > 1 { p.removeLast() }
            guard p.hasPrefix(prefix), p.count > prefix.count else { continue }
            let rest = String(p.dropFirst(prefix.count))
            let comps = rest.split(separator: "/")
            guard let first = comps.first else { continue }
            let folderPath = prefix + String(first)
            if comps.count > 1 {
                if folders[folderPath] == nil {
                    folders[folderPath] = ArchiveEntry(id: folderPath, path: folderPath, isFolder: true)
                }
            } else if e.isFolder {
                // Explicit folder entry: keep its metadata.
                folders[folderPath] = ArchiveEntry(id: folderPath, path: folderPath, isFolder: true,
                                                   size: e.size, packed: e.packed, modified: e.modified,
                                                   method: e.method, encrypted: e.encrypted)
            } else {
                files.append(e)
            }
        }
        return (Array(folders.values) + files).sorted {
            if $0.isFolder != $1.isFolder { return $0.isFolder && !$1.isFolder }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    var filteredArchiveEntries: [ArchiveEntry] {
        if !archiveSearch.isEmpty {
            // Searching stays global/flat so any match in the tree is findable.
            return archiveEntries
                .filter { $0.path.localizedCaseInsensitiveContains(archiveSearch) }
                .sorted {
                    if $0.isFolder != $1.isFolder { return $0.isFolder && !$1.isFolder }
                    return $0.path.localizedCaseInsensitiveCompare($1.path) == .orderedAscending
                }
        }
        return visibleArchiveEntries
    }

    func extractFromBrowser(selectedOnly: Bool) {
        guard browsingArchive != nil else { return }
        let arch = effectiveArchive()
        extractTarget = arch
        extractFiles = selectedOnly
            ? archiveEntries.filter { e in
                guard !e.isFolder else { return false }
                if archiveSelection.contains(e.id) { return true }
                // A selected folder (real or synthesized navigation entry)
                // extracts everything under it.
                let p = e.path.replacingOccurrences(of: "\\", with: "/")
                return archiveSelection.contains { sel in
                    var s = sel.replacingOccurrences(of: "\\", with: "/")
                    while s.hasSuffix("/") && s.count > 1 { s.removeLast() }
                    return p.hasPrefix(s + "/")
                }
            }.map { $0.path }
            : []
        extractPath = arch.deletingLastPathComponent().path
        extractPassword = archivePassword
        showExtract = true
    }

    /// All real entries under an entry (itself if a file; everything beneath
    /// it if a folder — works for explicit and synthesized folder entries).
    func entriesUnder(_ entry: ArchiveEntry) -> [ArchiveEntry] {
        if !entry.isFolder { return [entry] }
        var folder = entry.path.replacingOccurrences(of: "\\", with: "/")
        while folder.hasSuffix("/") && folder.count > 1 { folder.removeLast() }
        return archiveEntries.filter {
            let p = $0.path.replacingOccurrences(of: "\\", with: "/")
            return p == folder || p.hasPrefix(folder + "/")
        }
    }

    /// Extract just this entry (or a folder's whole contents) next to the archive.
    func extractEntryHere(_ entry: ArchiveEntry) {
        guard browsingArchive != nil, sevenZipPath != nil else { return }
        let arch = effectiveArchive()
        let dest = arch.deletingLastPathComponent()
        var args = ["x", "-y", "-bsp1", "-sccUTF-8", "-aou", "-o\(dest.path)"]
        if !archivePassword.isEmpty { args.append("-p\(archivePassword)") }
        args.append(arch.path)
        args.append(contentsOf: entriesUnder(entry).filter { !$0.isFolder }.map { $0.path })
        runExtract(args: args, dest: dest, title: "Extract", autoRename: true)
    }

    func testArchiveEntry(_ entry: ArchiveEntry) {
        guard browsingArchive != nil, sevenZipPath != nil else { return }
        var args = ["t", "-y", "-bsp1", "-sccUTF-8"]
        if !archivePassword.isEmpty { args.append("-p\(archivePassword)") }
        args.append(effectiveArchive().path)
        if !entry.isFolder { args.append(entry.path) }  // folder: test whole archive
        runner.run(executable: sevenZipPath ?? "7z", args: args, cwd: nil, title: "Test")
    }

    func copyArchiveEntryPath(_ entry: ArchiveEntry) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(entry.path, forType: .string)
    }

    func showArchiveEntryInfo(_ entry: ArchiveEntry) {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = entry.name
        alert.informativeText = """
        Caminho: \(entry.path)
        Tipo: \(entry.isFolder ? "Pasta" : "Arquivo")
        Tamanho: \(entry.isFolder ? "—" : humanSize(entry.size))
        Compactado: \(entry.isFolder ? "—" : humanSize(entry.packed))
        Modificado: \(entry.modified.isEmpty ? "—" : entry.modified)
        Método: \(entry.method.isEmpty ? "—" : entry.method)
        Criptografado: \(entry.encrypted ? "Sim" : "Não")
        """
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    /// Remove just this entry (or a folder and everything under it) from the
    /// archive itself, with confirmation. Not available inside wrapped
    /// .tar.gz-style archives, whose inner file is only a temporary copy.
    func deleteArchiveEntry(_ entry: ArchiveEntry) {
        guard browsingArchive != nil, sevenZipPath != nil,
              let arch = browsingArchive else { return }
        if archiveInnerFile != nil {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "Exclusão não disponível"
            alert.informativeText = "Não é possível excluir itens dentro de um arquivo compactado duplo (ex.: .tar.gz) sem recompactá-lo. Extraia, remova o arquivo e compacte novamente."
            alert.addButton(withTitle: "OK")
            alert.runModal()
            return
        }
        let targets = entriesUnder(entry)
        let fileCount = targets.filter { !$0.isFolder }.count
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Excluir do arquivo?"
        alert.informativeText = entry.isFolder
            ? "Remover a pasta \"\(entry.name)\" e seus \(fileCount) arquivo(s) do archive \"\(arch.lastPathComponent)\"? Esta ação modifica o archive e não pode ser desfeita."
            : "Remover \"\(entry.name)\" do archive \"\(arch.lastPathComponent)\"? Esta ação modifica o archive e não pode ser desfeita."
        alert.addButton(withTitle: "Excluir")
        alert.addButton(withTitle: "Cancelar")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        var args = ["d", "-y"]
        if !archivePassword.isEmpty { args.append("-p\(archivePassword)") }
        args.append(arch.path)
        args.append(contentsOf: targets.map { $0.path })
        runner.onFinished = { [weak self] ok in
            guard let self = self else { return }
            self.runner.onFinished = nil
            if ok { self.loadArchiveContents() }
        }
        runner.run(executable: sevenZipPath ?? "7z", args: args, cwd: nil, title: "Delete")
    }

    /// Double-click an entry: folders navigate into them; files extract
    /// just that entry to a temp folder and open it.
    func openArchiveEntry(_ entry: ArchiveEntry) {
        if entry.isFolder {
            enterArchiveFolder(entry.path)
            return
        }
        guard browsingArchive != nil, let bin = sevenZipPath else { return }
        let arch = effectiveArchive()
        let pw = archivePassword
        DispatchQueue.global(qos: .userInitiated).async {
            let tmp = FileManager.default.temporaryDirectory
                .appendingPathComponent("7zip-open-\(UUID().uuidString)")
            try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
            let p = Process()
            p.executableURL = URL(fileURLWithPath: bin)
            var args = ["x", "-y", "-bsp1", "-aoa", "-o\(tmp.path)"]
            if !pw.isEmpty { args.append("-p\(pw)") }
            args.append(arch.path)
            args.append(entry.path)
            p.arguments = args
            p.standardOutput = Pipe(); p.standardError = Pipe()
            do { try p.run(); p.waitUntilExit() } catch { return }
            let extracted = tmp.appendingPathComponent(entry.path)
            DispatchQueue.main.async {
                if FileManager.default.fileExists(atPath: extracted.path) {
                    NSWorkspace.shared.open(extracted)
                } else {
                    NSWorkspace.shared.open(tmp)
                }
            }
        }
    }

    func startAdd() {
        guard !addOpts.archivePath.isEmpty, addOpts.passwordsMatch else { return }
        showAdd = false
        let args = runner.buildAddArgs(opts: addOpts, files: addFiles)
        // run in folder containing the archive so relative names behave; files are absolute, ok
        runner.run(executable: sevenZipPath ?? "7z", args: args, cwd: currentPath, title: "Add to Archive")
    }

    // MARK: Auto-rename on extract ("arquivo (1).ext" instead of overwriting)
    // 7z -aou renames collisions appending _1, _2…; we convert those to the
    // Finder-style " (1)", " (2)" naming, but only for files created by this
    // extraction whose base name already existed in the destination folder.

    func snapshotFilePaths(_ dir: URL) -> Set<String> {
        var result: Set<String> = []
        if let en = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: [.isRegularFileKey]) {
            for case let u as URL in en { result.insert(u.path) }
        }
        return result
    }

    func applyAutoRename(dest: URL, before: Set<String>) {
        let newFiles = snapshotFilePaths(dest).subtracting(before)
        for path in newFiles.sorted() {
            let url = URL(fileURLWithPath: path)
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir), !isDir.boolValue else { continue }
            let ext = url.pathExtension
            var stem = url.deletingPathExtension().lastPathComponent
            guard let m = stem.range(of: #"_\d+$"#, options: .regularExpression),
                  let num = Int(stem[m].dropFirst()), num >= 1 else { continue }
            stem = String(stem[..<m.lowerBound])
            let baseName = ext.isEmpty ? stem : "\(stem).\(ext)"
            let basePath = url.deletingLastPathComponent().appendingPathComponent(baseName).path
            guard before.contains(basePath) else { continue }  // only true collisions
            var k = 1, target = url
            while true {
                let cand = url.deletingLastPathComponent()
                    .appendingPathComponent(ext.isEmpty ? "\(stem) (\(k))" : "\(stem) (\(k)).\(ext)")
                if !FileManager.default.fileExists(atPath: cand.path) { target = cand; break }
                k += 1
            }
            try? FileManager.default.moveItem(at: url, to: target)
        }
    }

    /// Runs an extraction; on success converts 7z's _N suffixes to " (N)".
    func runExtract(args: [String], dest: URL, title: String, autoRename: Bool) {
        let before = autoRename ? snapshotFilePaths(dest) : []
        runner.onFinished = { [weak self] ok in
            guard let self = self else { return }
            self.runner.onFinished = nil
            if ok {
                if autoRename { self.applyAutoRename(dest: dest, before: before) }
                self.load()
            }
        }
        runner.run(executable: sevenZipPath ?? "7z", args: args, cwd: nil, title: title)
    }

    func startExtract(flat: Bool = false) {
        guard let target = extractTarget else { return }
        showExtract = false
        var args: [String] = [flat ? "e" : "x", "-y", "-bsp1", "-sccUTF-8"]
        switch extractOverwrite {
        case "Overwrite existing files": args.append("-aoa")
        case "Auto-rename extracted files": args.append("-aou")
        case "Auto-rename existing files": args.append("-aot")
        default: args.append("-aos")
        }
        if !extractPassword.isEmpty { args.append("-p\(extractPassword)") }
        if !extractFullPaths { args.append("-e") } // note: only meaningful with x; kept off by default path
        args.append("-o\(extractPath)")
        args.append(target.path)
        args.append(contentsOf: extractFiles)   // empty = whole archive
        let autoRename = extractOverwrite == "Auto-rename extracted files" || extractOverwrite == "Auto-rename existing files"
        runExtract(args: args, dest: URL(fileURLWithPath: extractPath), title: "Extract", autoRename: autoRename)
    }

    func startTest() {
        guard let target = selectedURLs().first(where: isArchiveURL) ?? selection.first else { return }
        runner.run(executable: sevenZipPath ?? "7z", args: ["t", "-y", "-bsp1", "-sccUTF-8", target.path], cwd: nil, title: "Test")
    }

    func extractHere() {
        guard let target = selectedURLs().first(where: isArchiveURL) else { return }
        extractTarget = target; extractPath = currentPath.path
        // -aou: never overwrite; collisions become "_1" (converted to " (1)" after)
        runExtract(args: ["x", "-y", "-bsp1", "-sccUTF-8", "-aou", "-o\(currentPath.path)", target.path],
                   dest: currentPath, title: "Extract Here", autoRename: true)
    }

    func deleteSelected() {
        let sel = selectedURLs()
        guard !sel.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = "Delete \(sel.count) item(s)?"
        alert.informativeText = sel.map { $0.lastPathComponent }.joined(separator: "\n")
        alert.addButton(withTitle: "Delete"); alert.addButton(withTitle: "Cancel")
        alert.alertStyle = .warning
        if alert.runModal() == .alertFirstButtonReturn {
            for u in sel { try? FileManager.default.trashItem(at: u, resultingItemURL: nil) }
            load()
        }
    }
}

// MARK: - Window centering helper

/// Calls back once with the hosting window when the view enters a window,
/// used to always open windows centered on screen.
struct WindowAccessor: NSViewRepresentable {
    var onWindow: (NSWindow?) -> Void
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { [weak view] in self.onWindow(view?.window) }
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

// MARK: - Settings (language)

struct SettingsView: View {
    @EnvironmentObject var state: AppState
    @AppStorage("appLanguage") private var language: String = "pt-BR"

    var body: some View {
        Form {
            Section {
                Picker("Language", selection: $language) {
                    Text("Português (Brasil)").tag("pt-BR")
                    Text("English").tag("en")
                }.pickerStyle(.radioGroup)
                if state.langNeedsRestart {
                    HStack {
                        Text("Changes take effect after restarting 7-Zip.")
                        Button("Restart 7-Zip") { relaunch() }
                    }
                }
            } header: {
                Text("Language")
            }
            Section {
                LabeledContent("7z executable") {
                    Text(sevenZipPath ?? "—").font(.system(.body, design: .monospaced)).textSelection(.enabled)
                }
            } header: {
                Text("7-Zip")
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .padding()
        .onAppear {
            if let window = NSApplication.shared.keyWindow {
                window.center()
            }
        }
        .onChange(of: language) { _, new in
            UserDefaults.standard.set([new], forKey: "AppleLanguages")
            state.langNeedsRestart = true
        }
    }

    func relaunch() {
        let appURL = URL(fileURLWithPath: "/Applications/7-Zip.app")
        let fallback = Bundle.main.bundleURL
        NSWorkspace.shared.open(appURL.path.isEmpty ? fallback : appURL)
        NSApp.terminate(nil)
    }
}

// MARK: - Archive browser (look inside an archive before extracting)

struct ArchiveBrowserView: View {
    @ObservedObject var state: AppState
    var archive: URL { state.browsingArchive ?? URL(fileURLWithPath: "/") }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { state.closeArchive() } label: {
                    Label(state.browsingArchive != nil ? tr("Back to Files") : "Files", systemImage: "chevron.left")
                }
                Image(nsImage: NSWorkspace.shared.icon(forFile: archive.path)).resizable().frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 0) {
                    Text(archive.lastPathComponent).font(.headline).lineLimit(1)
                    Text(archive.path).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                SecureField("Password", text: $state.archivePassword)
                    .textFieldStyle(.roundedBorder).frame(width: 150)
                    .onSubmit { state.loadArchiveContents() }
                Button("Reload") { state.loadArchiveContents() }.disabled(state.archiveLoading)
                TextField("Search", text: $state.archiveSearch).textFieldStyle(.roundedBorder).frame(width: 150)
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(Color(nsColor: .controlBackgroundColor))
            Divider()
            HStack(spacing: 8) {
                Button("Test") { state.extractTarget = archive; state.runner.run(executable: sevenZipPath ?? "7z", args: ["t", "-y", "-bsp1", "-sccUTF-8"] + (state.archivePassword.isEmpty ? [] : ["-p\(state.archivePassword)"]) + [state.effectiveArchive().path], cwd: nil, title: "Test") }
                    .disabled(state.archiveEntries.isEmpty || state.archiveLoading)
                if !state.archiveFolder.isEmpty, state.archiveSearch.isEmpty {
                    Button { state.leaveArchiveFolder() } label: {
                        Label(tr("Up"), systemImage: "arrow.up")
                    }
                    Text("/" + state.archiveFolder + "/")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Button("Extract Selected…") { state.extractFromBrowser(selectedOnly: true) }
                    .disabled(state.archiveSelection.isEmpty)
                Button("Extract All…") { state.extractFromBrowser(selectedOnly: false) }
                    .disabled(state.archiveEntries.isEmpty || state.archiveLoading)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            Divider()
            content
            Divider()
            HStack {
                Text("\(state.filteredArchiveEntries.count) \(state.filteredArchiveEntries.count == 1 ? tr("item") : tr("items"))")
                if !state.archiveSelection.isEmpty {
                    Text("• \(state.archiveSelection.count) \(tr("selected"))").foregroundStyle(.secondary)
                }
                Spacer()
                if let p = sevenZipPath {
                    Text(p).font(.caption).monospaced().foregroundStyle(.secondary)
                }
            }
            .font(.caption).padding(.horizontal, 8).padding(.vertical, 4)
            .background(Color(nsColor: .controlBackgroundColor))
        }
        .onAppear { }
    }

    var isArchiveEmpty: Bool { state.archiveEntries.isEmpty && state.archiveError == nil }

    @ViewBuilder var content: some View {
        if state.archiveLoading {
            VStack(spacing: 10) {
                ProgressView().controlSize(.large)
                Text("Listing archive…")
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let err = state.archiveError, !err.isEmpty {
            // Always show the error if set — mesmo que a lista esteja vazia
            ScrollView {
                Text(err).font(.system(.caption, design: .monospaced)).foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(10)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if state.archiveEntries.isEmpty && state.archiveError == nil {
            // Empty archive — nada dentro, mas sem erro. Mostra mensagem amena.
            VStack(spacing: 20) {
                Image(systemName: "doc.on.doc").font(.system(size: 48)).foregroundStyle(.secondary)
                Text("Este arquivo está vazio ou não contém itens listáveis").font(.headline).multilineTextAlignment(.center)
                Text("(" + tr("items") + "): 0").font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            Table(state.filteredArchiveEntries, selection: $state.archiveSelection) {
                TableColumn("Name") { (e: ArchiveEntry) in
                    HStack(spacing: 6) {
                        Image(systemName: e.isFolder ? "folder.fill" : "doc").foregroundStyle(e.isFolder ? .orange : .secondary)
                        // Navigating: show just the name; global search: full path.
                        Text(state.archiveSearch.isEmpty ? e.name : e.path).lineLimit(1)
                        if e.encrypted { Image(systemName: "lock.fill").foregroundStyle(.secondary).help("Encrypted") }
                    }
                    .onTapGesture(count: 2) { state.openArchiveEntry(e) }
                    .contextMenu {
                        Button("Open") { state.openArchiveEntry(e) }
                        Button("Extract Selected…") { state.archiveSelection = [e.id]; state.extractFromBrowser(selectedOnly: true) }
                        Button("Extract Here") { state.extractEntryHere(e) }
                        Divider()
                        Button("Test") { state.testArchiveEntry(e) }
                        Button("Copy Path") { state.copyArchiveEntryPath(e) }
                        Button("Get Info") { state.showArchiveEntryInfo(e) }
                        Divider()
                        Button("Delete…") { state.deleteArchiveEntry(e) }
                    }
                }.width(min: 260, ideal: 420)
                TableColumn("Size") { (e: ArchiveEntry) in
                    Text(e.isFolder ? "" : humanSize(e.size)).monospacedDigit().foregroundStyle(.secondary)
                }.width(min: 80, ideal: 110)
                TableColumn("Packed") { (e: ArchiveEntry) in
                    Text(e.isFolder ? "" : humanSize(e.packed)).monospacedDigit().foregroundStyle(.secondary)
                }.width(min: 80, ideal: 110)
                TableColumn("Modified") { (e: ArchiveEntry) in
                    Text(e.modified).foregroundStyle(.secondary)
                }.width(min: 130, ideal: 170)
                TableColumn("Method") { (e: ArchiveEntry) in
                    Text(e.method).foregroundStyle(.secondary)
                }.width(min: 110, ideal: 150)
            }
        }
    }
}

// MARK: - Views

@main
struct SevenZipMacApp: App {
    @StateObject private var state = AppState()
    var body: some Scene {
        WindowGroup {
            MainView(state: state, runner: state.runner)
                .environmentObject(state)
                .onOpenURL { url in
                    // Finder double-click / `open -a 7-Zip.app file.7z` delivers
                    // the file here (Apple Event), not via argv.
                    state.handleOpenURLs([url])
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(CGSize(width: 860, height: 520))
        // Settings window: macOS adds "Settings…" (Cmd+,) to the app menu
        // (the menu beside the Apple logo while 7-Zip is active).
        Settings {
            SettingsView()
                .environmentObject(state)
        }
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("7-Zip") {
                Button("Add to Archive…") { if !state.selection.isEmpty { state.openAdd() } }
                    .keyboardShortcut("a", modifiers: [.command, .control])
                Button("Extract…") { state.openExtract() }
                    .keyboardShortcut("e", modifiers: [.command, .control])
                Button("Test Archive") { state.startTest() }
                Divider()
                Button("Refresh") { state.refresh() }.keyboardShortcut("r", modifiers: [.command, .control])
            }
        }
    }
}

struct MainView: View {
    @ObservedObject var state: AppState
    @ObservedObject var runner: Runner

    var body: some View {
      Group {
        if state.isQuickAddMode {
            // Service "Add to Archive": standalone dialog window, no main window behind it
            AddSheet(state: state,
                     onCancel: { NSApp.terminate(nil) },
                     onOK: { state.beginStandaloneAdd() })
                .frame(width: 860, height: 640)
                .onAppear {
                    if let window = NSApp.windows.first(where: { $0.isVisible }) ?? NSApp.keyWindow {
                        let size = NSSize(width: 860, height: 640)
                        window.contentMinSize = size
                        window.contentMaxSize = size
                        if let screen = window.screen {
                            let vf = screen.visibleFrame
                            let origin = NSPoint(x: vf.minX + (vf.width - size.width) / 2,
                                                 y: vf.minY + (vf.height - size.height) / 2)
                            window.setFrame(NSRect(origin: origin, size: size), display: true)
                        }
                    }
                }
        } else if state.isQuickMode {
            // Service mode: standalone progress window, no file-manager behind it.
            // Fixed size so there is no oversized empty border around the content.
            ProgressContentView(runner: runner) { NSApp.terminate(nil) }
                .frame(width: 712, height: 484)
                .onAppear {
                    if let window = NSApp.windows.first(where: { $0.isVisible }) ?? NSApp.keyWindow {
                        let size = NSSize(width: 712, height: 484)
                        window.contentMinSize = size
                        window.contentMaxSize = size
                        if let screen = window.screen {
                            let vf = screen.visibleFrame
                            let origin = NSPoint(x: vf.minX + (vf.width - size.width) / 2,
                                                 y: vf.minY + (vf.height - size.height) / 2)
                            window.setFrame(NSRect(origin: origin, size: size), display: true)
                        } else {
                            window.setFrame(NSRect(x: window.frame.minX, y: window.frame.maxY - size.height, width: size.width, height: size.height), display: true)
                        }
                    }
                }
        } else if state.browsingArchive != nil {
            ArchiveBrowserView(state: state)
                .frame(minWidth: 860, minHeight: 520)
        } else {
        VStack(spacing: 0) {
            toolbar
            Divider()
            pathBar
            Divider()
            content
            Divider()
            statusBar
        }
        .frame(minWidth: 860, minHeight: 520)
        }
      }
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            var urls: [URL] = []
            let group = DispatchGroup()
            for p in providers {
                group.enter()
                _ = p.loadItem(forTypeIdentifier: "public.file-url") { data, _ in
                    defer { group.leave() }
                    if let d = data as? Data, let u = URL(dataRepresentation: d, relativeTo: nil) { urls.append(u) }
                }
            }
            group.notify(queue: .main) { if !urls.isEmpty { state.openAdd(files: urls) } }
            return true
        }
    }

    // Windows 7zFM-style toolbar
    var toolbar: some View {
        HStack(spacing: 4) {
            ToolButton(title: "Add", systemImage: "plus") { state.openAdd() }.disabled(state.selection.isEmpty)
            ToolButton(title: "Extract", systemImage: "archivebox") { state.openExtract() }
                .disabled(!state.selection.contains(where: isArchiveURL))
            ToolButton(title: "Test", systemImage: "checkmark.seal") { state.startTest() }
                .disabled(!state.selection.contains(where: isArchiveURL))
            Divider().frame(height: 28)
            ToolButton(title: "Copy", systemImage: "doc.on.doc") { copyPath() }.disabled(state.selection.isEmpty)
            ToolButton(title: "Move", systemImage: "folder") { moveToTrashOrReveal() }.disabled(state.selection.isEmpty)
            ToolButton(title: "Delete", systemImage: "trash") { state.deleteSelected() }.disabled(state.selection.isEmpty)
            Divider().frame(height: 28)
            ToolButton(title: "Info", systemImage: "info.circle") { showInfo() }.disabled(state.selection.isEmpty)
            Divider().frame(height: 28)
            Button { state.goBack() } label: { Image(systemName: "chevron.left") }.disabled(state.backStack.isEmpty).help("Back")
            Button { state.goForward() } label: { Image(systemName: "chevron.right") }.disabled(state.fwdStack.isEmpty).help("Forward")
            Button { state.goUp() } label: { Image(systemName: "arrow.up") }.help("Up")
            Button { state.refresh() } label: { Image(systemName: "arrow.clockwise") }.help("Refresh")
            Toggle("Hidden", isOn: $state.showHidden).toggleStyle(.checkbox).font(.caption)
            Spacer()
            TextField("Search", text: $state.searchText).textFieldStyle(.roundedBorder).frame(width: 170).padding(.trailing, 4)
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    var pathBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "folder.fill").foregroundStyle(.orange)
            TextField("Path", text: $state.pathText, onCommit: {
                let u = URL(fileURLWithPath: (state.pathText as NSString).expandingTildeInPath)
                state.navigate(to: u)
            })
            .textFieldStyle(.roundedBorder)
            .font(.system(.body, design: .monospaced))
            Button("Go") { state.navigate(to: URL(fileURLWithPath: (state.pathText as NSString).expandingTildeInPath)) }
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    var content: some View {
        Table(state.filteredItems, selection: $state.selection) {
            TableColumn("Name") { item in
                HStack(spacing: 6) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path)).resizable().frame(width: 18, height: 18)
                    Text(item.name).lineLimit(1)
                }
                .onTapGesture(count: 2) { state.navigate(to: item.url) }
                .contextMenu { rowMenu(item) }
            }.width(min: 240, ideal: 360)
            TableColumn("Size") { item in
                Text(item.isDirectory ? "" : humanSize(item.size)).monospacedDigit().foregroundStyle(.secondary)
            }.width(min: 80, ideal: 110)
            TableColumn("Modified") { item in
                Text(item.modified?.formatted(date: .abbreviated, time: .shortened) ?? "").foregroundStyle(.secondary)
            }.width(min: 130, ideal: 160)
            TableColumn("Type") { item in
                Text(fileTypeLabel(item)).foregroundStyle(.secondary)
            }.width(min: 120, ideal: 150)
        }
        .contextMenu {
            Button("Add to Archive…") { state.openAdd() }.disabled(state.selection.isEmpty)
            Button("Extract Here") { state.extractHere() }.disabled(!state.selection.contains(where: isArchiveURL))
            Button("Extract to…") { state.openExtract() }.disabled(state.selection.isEmpty)
            Button("Test") { state.startTest() }.disabled(!state.selection.contains(where: isArchiveURL))
            Divider()
            Button("Delete") { state.deleteSelected() }.disabled(state.selection.isEmpty)
            Button("Show in Finder") { reveal() }.disabled(state.selection.isEmpty)
            Button("Copy Path") { copyPath() }.disabled(state.selection.isEmpty)
        }
    }

    func rowMenu(_ item: FileItem) -> some View {
        Group {
            if item.isDirectory {
                Button("Open") { state.navigate(to: item.url) }
                Button("Add to Archive…") { state.openAdd(files: [item.url]) }
            } else if item.isArchive {
                Button("Extract Here") { state.extractTarget = item.url; state.extractPath = state.currentPath.path; state.runExtract(args: ["x","-y","-bsp1","-sccUTF-8","-aou","-o\(state.currentPath.path)", item.url.path], dest: state.currentPath, title: "Extract Here", autoRename: true) }
                Button("Extract to…") { state.openExtract(for: item.url) }
                Button("Test") { state.extractTarget = item.url; state.startTest() }
                Button("Add to Archive…") { state.openAdd(files: [item.url]) }
                Button("Open") { state.openArchive(item.url) }
            } else {
                Button("Open") { NSWorkspace.shared.open(item.url) }
                Button("Add to Archive…") { state.openAdd(files: [item.url]) }
            }
            Divider()
            Button("Delete") { state.selection = [item.url]; state.deleteSelected() }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
        }
    }

    var statusBar: some View {
        HStack(spacing: 12) {
            Text("\(state.items.count) \(state.items.count == 1 ? tr("item") : tr("items"))")
            Text(selectedStatus).foregroundStyle(.secondary)
            Spacer()
            if let p = sevenZipPath {
                Label(p, systemImage: "terminal").font(.caption).foregroundStyle(.secondary).help("7z executable em uso (p7zip)")
            } else if findBrew() != nil {
                Label("7z não encontrado", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.red)
                Button("Instalar p7zip via Homebrew") { state.installP7zipViaBrew() }
                    .font(.caption).controlSize(.small)
            } else {
                Label("7z não encontrado — instale o Homebrew e rode: brew install p7zip", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.red)
            }
        }
        .font(.caption)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    var selectedStatus: String {
        guard !state.selection.isEmpty else { return "" }
        let sel = state.items.filter { state.selection.contains($0.url) }
        let bytes = sel.filter { !$0.isDirectory }.reduce(Int64(0)) { $0 + $1.size }
        return "\(sel.count) \(tr("selected")) • \(humanSize(bytes))"
    }

    func copyPath() {
        let s = state.selectedURLs().map { $0.path }.joined(separator: "\n")
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(s, forType: .string)
    }
    func reveal() { NSWorkspace.shared.activateFileViewerSelecting(state.selectedURLs()) }
    func moveToTrashOrReveal() { reveal() }
    func showInfo() {
        guard let u = state.selection.first else { return }
        NSWorkspace.shared.open(u.deletingLastPathComponent())
        // simple info via Finder Get Info is not scriptable simply; show alert
        let a = NSAlert(); a.messageText = u.lastPathComponent
        a.informativeText = "Path: \(u.path)\nSize: \(humanSize(Int64((try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)))"
        a.runModal()
    }
}

struct ToolButton: View {
    let title: String; let systemImage: String; let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) { Image(systemName: systemImage).font(.system(size: 16)); Text(LocalizedStringKey(title)).font(.caption2) }
                .frame(minWidth: 46)
        }.buttonStyle(.plain).help(title)
    }
}

// MARK: - Add to Archive sheet (mirrors Windows dialog)

struct AddSheet: View {
    @ObservedObject var state: AppState
    var onCancel: (() -> Void)? = nil   // standalone (service) mode: terminate instead of dismiss
    var onOK: (() -> Void)? = nil       // standalone mode: switch window to progress
    @Environment(\.dismiss) var dismiss

    var formats = ["7z","zip","tar","gzip","bzip2","xz","wim"]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Add to Archive").font(.title3).bold()
            Text("\(state.addFiles.count) \(tr("file(s) selected"))").font(.caption).foregroundStyle(.secondary)

            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Archive:").frame(width: 130, alignment: .leading)
                        TextField("", text: $state.addOpts.archivePath).textFieldStyle(.roundedBorder).font(.system(.body, design: .monospaced))
                        Button("Browse…") { browseArchive() }
                    }
                    HStack {
                        Text("Archive type:").frame(width: 130, alignment: .leading)
                        Picker("", selection: $state.addOpts.format) {
                            ForEach(formats, id: \.self) { Text($0) }
                        }.pickerStyle(.menu).frame(width: 140)
                        Spacer()
                        Text("Update mode:").font(.caption)
                        Picker("", selection: $state.addOpts.updateMode) {
                            Text("Add and replace files").tag("Add and replace files")
                            Text("Update (add newer files)").tag("Update (add newer files)")
                            Text("Fresh (add only new files)").tag("Fresh (add only new files)")
                            Text("Synchronize (delete from archive)").tag("Synchronize (delete from archive)")
                        }.pickerStyle(.menu).frame(width: 260)
                    }
                }.padding(6)
            }

            GroupBox {
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                    GridRow {
                        Text("Compression level:")
                        HStack {
                            Slider(value: Binding(get: { Double(state.addOpts.level) }, set: { state.addOpts.level = Int($0.rounded()) }), in: 0...9, step: 1).frame(width: 150)
                            Text("\(state.addOpts.level) - \(state.addOpts.levelName)").frame(width: 95, alignment: .leading)
                        }
                        Text("Compression method:").gridColumnAlignment(.leading)
                        Picker("", selection: $state.addOpts.method) {
                            ForEach(methods(for: state.addOpts.format), id: \.self) { Text($0) }
                        }.pickerStyle(.menu).frame(width: 135)
                    }
                    GridRow {
                        Text("Dictionary size:")
                        Picker("", selection: $state.addOpts.dictionarySize) {
                            ForEach(dictSizes(for: state.addOpts.format), id: \.self) { Text($0) }
                        }.pickerStyle(.menu).frame(width: 110).disabled(state.addOpts.format == "tar" || state.addOpts.format == "gzip" || state.addOpts.format == "bzip2")
                        Text("Word size:")
                        Picker("", selection: $state.addOpts.wordSize) {
                            ForEach(wordSizes, id: \.self) { Text($0) }
                        }.pickerStyle(.menu).frame(width: 110).disabled(state.addOpts.method != "LZMA")
                    }
                    GridRow {
                        Toggle("Solid block", isOn: $state.addOpts.solid).disabled(state.addOpts.format != "7z")
                        Picker("", selection: $state.addOpts.solidSize) {
                            ForEach(solidSizes, id: \.self) { Text($0) }
                        }.pickerStyle(.menu).frame(width: 110).disabled(!state.addOpts.solid || state.addOpts.format != "7z")
                        Text("Threads:").gridColumnAlignment(.leading)
                        Stepper(value: $state.addOpts.threads, in: 0...32) {
                            Text(state.addOpts.threads == 0 ? "Auto" : "\(state.addOpts.threads)").frame(width: 60, alignment: .leading)
                        }
                    }
                    GridRow {
                        Text("Split volumes size:")
                        TextField("ex: 700m, 4.7g (empty = none)", text: $state.addOpts.splitSize).textFieldStyle(.roundedBorder).frame(width: 175)
                        Toggle("Delete files after", isOn: $state.addOpts.deleteAfter).font(.caption)
                    }
                    GridRow {
                        Text("Parameters:")
                        TextField("advanced: -x!*.log -mmt=2 ...", text: $state.addOpts.params).textFieldStyle(.roundedBorder).font(.system(.body, design: .monospaced)).gridCellColumns(3)
                    }
                }.padding(6)
            }

            GroupBox(label: Text("Encryption")) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Password:").frame(width: 110, alignment: .leading)
                        Group {
                            if state.addOpts.showPassword { TextField("", text: $state.addOpts.password) }
                            else { SecureField("", text: $state.addOpts.password) }
                        }.textFieldStyle(.roundedBorder)
                        Toggle("Show", isOn: $state.addOpts.showPassword).toggleStyle(.checkbox)
                    }
                    HStack {
                        Text("Confirm:").frame(width: 110, alignment: .leading)
                        Group {
                            if state.addOpts.showPassword { TextField("", text: $state.addOpts.confirmPassword) }
                            else { SecureField("", text: $state.addOpts.confirmPassword) }
                        }.textFieldStyle(.roundedBorder)
                        if !state.addOpts.password.isEmpty && !state.addOpts.passwordsMatch {
                            Text("Passwords do not match").foregroundStyle(.red).font(.caption)
                        }
                    }
                    Toggle("Encrypt file names", isOn: $state.addOpts.encryptNames)
                        .disabled(state.addOpts.format != "7z" || state.addOpts.password.isEmpty)
                        .font(.caption)
                    Text("Encrypt file names requires 7z format and a password (-mhe=on).")
                        .font(.caption2).foregroundStyle(.secondary)
                }.padding(6)
            }
            .disabled(state.addOpts.format == "tar")

            HStack {
                Text("Command preview:").font(.caption).foregroundStyle(.secondary)
                Text(preview).font(.caption).monospaced().lineLimit(4).fixedSize(horizontal: false, vertical: true).foregroundStyle(.secondary)
                Spacer()
            }

            HStack {
                Spacer()
                Button("Cancel") { if let onCancel { onCancel() } else { dismiss() } }.keyboardShortcut(.escape)
                Button("OK") { if let onOK { onOK() } else { state.startAdd() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(state.addOpts.archivePath.isEmpty || !state.addOpts.passwordsMatch)
            }
        }
        .padding(16)
        .frame(width: 860)
        .onChange(of: state.addOpts.format) { _, new in
            if !methods(for: new).contains(state.addOpts.method) { state.addOpts.method = methods(for: new).first ?? "Copy" }
            if !dictSizes(for: new).contains(state.addOpts.dictionarySize) { state.addOpts.dictionarySize = dictSizes(for: new).contains("32m") ? "32m" : dictSizes(for: new).first ?? "32m" }
            // sync extension
            let p = state.addOpts.archivePath
            let base = (p as NSString).deletingPathExtension
            state.addOpts.archivePath = base + "." + new
        }
    }

    var preview: String {
        let r = state.runner
        let args = r.buildAddArgs(opts: state.addOpts, files: state.addFiles)
        return "7z " + args.joined(separator: " ")
    }

    func browseArchive() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.data]
        panel.nameFieldStringValue = (state.addOpts.archivePath as NSString).lastPathComponent
        panel.directoryURL = URL(fileURLWithPath: (state.addOpts.archivePath as NSString).deletingLastPathComponent)
        if panel.runModal() == .OK, let u = panel.url {
            state.addOpts.archivePath = u.path
            let ext = u.pathExtension.lowercased()
            if formats.contains(ext) { state.addOpts.format = ext }
        }
    }
}

// MARK: - Extract sheet

struct ExtractSheet: View {
    @ObservedObject var state: AppState
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Extract").font(.title3).bold()
            if let t = state.extractTarget { Text(t.lastPathComponent).font(.caption).foregroundStyle(.secondary) }
            HStack {
                Text("Extract to:").frame(width: 100, alignment: .leading)
                TextField("", text: $state.extractPath).textFieldStyle(.roundedBorder).font(.system(.body, design: .monospaced))
                Button("Browse…") {
                    let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false; p.directoryURL = URL(fileURLWithPath: state.extractPath)
                    if p.runModal() == .OK, let u = p.url { state.extractPath = u.path }
                }
            }
            HStack {
                Text("Password:").frame(width: 100, alignment: .leading)
                SecureField("", text: $state.extractPassword).textFieldStyle(.roundedBorder)
            }
            HStack {
                Text("Overwrite:").frame(width: 100, alignment: .leading)
                Picker("", selection: $state.extractOverwrite) {
                    Text("Skip existing files").tag("Skip existing files")
                    Text("Overwrite existing files").tag("Overwrite existing files")
                    Text("Auto-rename extracted files").tag("Auto-rename extracted files")
                    Text("Auto-rename existing files").tag("Auto-rename existing files")
                }.pickerStyle(.menu).frame(width: 260)
            }
            Toggle("Extract with full paths", isOn: $state.extractFullPaths).font(.caption)
            Text("Full paths uses 'x'; flat extraction uses 'e' (in the 'Extract Here'/'flat' option).").font(.caption2).foregroundStyle(.secondary)
            HStack { Spacer(); Button("Cancel") { dismiss() }; Button("OK") { state.startExtract(flat: !state.extractFullPaths) }.keyboardShortcut(.defaultAction) }
        }
        .padding(16).frame(width: 620)
    }
}

// MARK: - Progress sheet

struct ProgressSheet: View {
    @ObservedObject var runner: Runner
    var onFinish: (() -> Void)? = nil
    @Environment(\.dismiss) var dismiss
    var body: some View {
        ProgressContentView(runner: runner) { dismiss(); onFinish?() }
    }
}

struct ProgressContentView: View {
    @ObservedObject var runner: Runner
    var onClose: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
            let now = timeline.date
            let elapsed = runner.elapsed(at: now)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(runner.isRunning ? tr("Working…") : (runner.finishedOK == true ? tr("Done") : tr("Finished with errors")))
                        .font(.title3).bold()
                    if runner.isPaused {
                        Text(tr("Paused"))
                            .font(.caption).bold().foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 2)
                            .background(Color.orange).cornerRadius(8)
                    }
                    Spacer()
                    Text("\(Int(runner.progress * 100))%").font(.title3).monospacedDigit().foregroundStyle(.secondary)
                }
                if !runner.currentFile.isEmpty {
                    Text(runner.currentFile).font(.caption).lineLimit(1).foregroundStyle(.secondary)
                }
                ProgressView(value: runner.progress).progressViewStyle(.linear)
                    .controlSize(.large)
                HStack(spacing: 16) {
                    Label("\(tr("Elapsed")): \(fmtDuration(elapsed))", systemImage: "timer")
                    if runner.isRunning {
                        Label(remainingText(at: now), systemImage: "hourglass")
                    }
                    Spacer()
                }
                .font(.caption).foregroundStyle(.secondary)
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(runner.log).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(6)
                            Color.clear.frame(height: 1).id("logBottom")
                        }
                    }
                    .onChange(of: runner.log) { _, _ in
                        proxy.scrollTo("logBottom", anchor: .bottom)
                    }
                    .onAppear { proxy.scrollTo("logBottom", anchor: .bottom) }
                }
                .background(Color(nsColor: .textBackgroundColor))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
                .frame(height: 240)
                HStack {
                    Spacer()
                    if runner.isRunning {
                        if runner.isPaused {
                            Button { runner.togglePause() } label: { Label("Resume", systemImage: "play.fill") }
                        } else {
                            Button { runner.togglePause() } label: { Label("Pause", systemImage: "pause.fill") }
                        }
                        Button("Cancel") { runner.cancel() }
                            .keyboardShortcut(.cancelAction)
                    } else {
                        Button("Close") { onClose() }.keyboardShortcut(.defaultAction)
                    }
                }
            }
            .padding(16).frame(width: 680)
        }
        // Auto-close shortly after a successful finish (errors stay open
        // so the log can be read; the Close button still works anytime).
        // onAppear covers tiny archives that finish before the first render
        // (finishedOK already true => onChange would never fire).
        .onChange(of: runner.finishedOK) { _, ok in
            if ok == true { scheduleAutoClose() }
        }
        .onAppear {
            if runner.finishedOK == true { scheduleAutoClose() }
        }
    }

    private func scheduleAutoClose() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            if runner.finishedOK == true, !runner.isRunning { onClose() }
        }
    }

    func remainingText(at now: Date) -> String {
        if runner.isPaused { return "\(tr("Remaining")): \(tr("Paused"))" }
        guard let rem = runner.estimatedRemaining(at: now) else { return "\(tr("Remaining")): …" }
        return "\(tr("Remaining")): ≈ \(fmtDuration(rem))"
    }
}
