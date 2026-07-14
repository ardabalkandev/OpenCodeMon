import Foundation
import os

private let locatorLogger = Logger(subsystem: "com.opencodemon.app", category: "OpenCodeLocator")

public enum OpenCodeLocator {

    public static func findBinary() -> String? {
        let candidates = [
            "/opt/homebrew/bin/opencode",
            "/usr/local/bin/opencode",
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".local/bin/opencode").path,
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".npm-global/bin/opencode").path,
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/pnpm/opencode").path,
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".volta/bin/opencode").path,
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".asdf/shims/opencode").path,
        ]

        for path in candidates {
            if FileManager.default.isExecutableFile(atPath: path) {
                locatorLogger.debug("Found opencode at \(path, privacy: .public)")
                return path
            }
        }

        if let shellPath = findViaShell() {
            locatorLogger.debug("Found opencode via shell: \(shellPath, privacy: .public)")
            return shellPath
        }

        locatorLogger.warning("opencode binary not found")
        return nil
    }

    private static func findViaShell() -> String? {
        for shell in ["zsh", "bash"] {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/\(shell)")
            process.arguments = ["-lc", "command -v opencode"]
            process.environment = ProcessInfo.processInfo.environment
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            do {
                try process.run()
                process.waitUntilExit()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let result = String(data: data, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if let result, !result.isEmpty, process.terminationStatus == 0 {
                    return result
                }
            } catch {
                continue
            }
        }
        return nil
    }
}
