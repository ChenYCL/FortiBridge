import SwiftUI
import UniformTypeIdentifiers

struct LogView: View {
    @EnvironmentObject var logStore: LogStore

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("实时日志").font(.headline)
                Spacer()
                Toggle("自动滚动", isOn: $logStore.autoScroll).toggleStyle(.switch).controlSize(.mini)
                Button { logStore.clear() } label: { Label("清空", systemImage: "trash") }
                Button { exportLog() } label: { Label("导出", systemImage: "square.and.arrow.down") }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 1) {
                        if logStore.lines.isEmpty {
                            Text("暂无日志，连接后这里会实时显示 openfortivpn 输出。")
                                .foregroundStyle(.secondary).padding()
                        }
                        ForEach(logStore.lines) { line in
                            Text(line.text)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(line.isError ? Color.red : Color.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(line.id)
                        }
                    }
                    .padding(8)
                }
                .onChange(of: logStore.lines.count) { _, _ in
                    if logStore.autoScroll, let last = logStore.lines.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }
        }
    }

    private func exportLog() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "fortibridge.log"
        panel.allowedContentTypes = [.text]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? logStore.exportText().data(using: .utf8)?.write(to: url)
    }
}
