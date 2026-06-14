import Foundation
import Combine

/// tail /tmp/app.fortibridge.helper.log，实时把 helper/openfortivpn 输出推给 UI。
@MainActor
final class LogStore: ObservableObject {
    struct LogLine: Identifiable, Hashable {
        let id = UUID()
        let text: String
        let isError: Bool
    }

    @Published private(set) var lines: [LogLine] = []
    @Published var autoScroll = true

    private let path = "/tmp/app.fortibridge.helper.log"
    private var offset: UInt64 = 0
    private var timer: Timer?

    init() { start() }

    func start() {
        guard timer == nil else { return }
        let st = try? FileManager.default.attributesOfItem(atPath: path)
        offset = (st?[.size] as? UInt64) ?? 0
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.readNew()
        }
    }

    private func readNew() {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path), options: [.mappedIfSafe]) else { return }
        guard data.count > Int(offset) else { return }
        let start = data.startIndex + Int(offset)
        let chunk = data.subdata(in: start..<data.endIndex)
        offset = UInt64(data.count)
        guard let s = String(data: chunk, encoding: .utf8) else { return }
        let new: [LogLine] = s.split(separator: "\n", omittingEmptySubsequences: true).map { line in
            let t = String(line); let low = t.lowercased()
            return LogLine(text: t, isError: low.contains("error") || low.contains("fail") || t.contains("ERROR"))
        }
        lines.append(contentsOf: new)
        if lines.count > 3000 { lines.removeFirst(lines.count - 3000) }
    }

    func clear() { lines.removeAll() }
    func exportText() -> String { lines.map(\.text).joined(separator: "\n") }
}
