import Foundation

final class CodexServerProcess {
    let process = Process()
    let stdoutPipe = Pipe()
    let stdinPipe = Pipe()
    let stderrPipe = Pipe()

    private(set) var stderrBuffer = ""

    func start() throws {
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["codex", "app-server", "--listen", "stdio://"]
        process.standardInput = stdinPipe
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        stderrPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            self?.stderrBuffer.append(String(decoding: data, as: UTF8.self))
        }

        try process.run()
    }

    func stop() {
        stderrPipe.fileHandleForReading.readabilityHandler = nil

        if process.isRunning {
            process.terminate()
        }
    }
}
