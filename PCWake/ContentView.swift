import SwiftUI

struct ContentView: View {
    @AppStorage("baseURL") private var baseURL = ""
    @AppStorage("token") private var token = ""

    @State private var isOn: Bool? = nil
    @State private var busy = false
    @State private var showSettings = false
    @State private var confirmShutdown = false
    @State private var timer: Timer?
    @State private var uptime: Int? = nil
    @State private var uptimeAt: Date? = nil
    @State private var tick = Date()
    @State private var tickTimer: Timer?

    private var ringColor: Color {
        switch isOn {
        case .some(true):  return Color(red: 0.66, green: 0.23, blue: 0.18)
        case .some(false): return Color(red: 0.18, green: 0.42, blue: 0.32)
        case .none:        return Color(red: 0.55, green: 0.53, blue: 0.48)
        }
    }

    private var uptimeText: String? {
        guard let on = isOn else { return nil }
        if !on { return "已关机" }
        guard let base = uptime, let at = uptimeAt else { return nil }
        let total = max(0, base + Int(tick.timeIntervalSince(at)))
        let d = total / 86400
        let h = (total % 86400) / 3600
        let m = (total % 3600) / 60
        if d > 0 { return "已开机 \(d)天 \(h)小时 \(m)分" }
        if h > 0 { return "已开机 \(h)小时 \(m)分" }
        return "已开机 \(m)分 \(total % 60)秒"
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.96, green: 0.94, blue: 0.89),
                    Color(red: 0.90, green: 0.87, blue: 0.80)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            Button {
                tapped()
            } label: {
                ZStack {
                    Circle()
                        .fill(ringColor)
                        .frame(width: 230, height: 230)
                        .shadow(color: ringColor.opacity(0.35), radius: 24, y: 12)

                    Circle()
                        .stroke(Color.white.opacity(0.35), lineWidth: 1)
                        .frame(width: 196, height: 196)

                    Image(systemName: "power")
                        .font(.system(size: 64, weight: .ultraLight))
                        .foregroundStyle(.white)
                        .opacity(busy ? 0.35 : 1)
                }
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(busy || isOn == nil)
            .overlay {
                if busy || isOn == nil {
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(1.2)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 15))
                        .foregroundStyle(.black.opacity(0.35))
                        .padding(14)
                }
                .offset(x: 8, y: 8)
            }

            if let text = uptimeText {
                VStack {
                    Spacer()
                    Text(text)
                        .font(.system(size: 13, weight: .medium).monospacedDigit())
                        .foregroundColor(.black.opacity(0.55))
                        .padding(.bottom, 64)
                }
                .allowsHitTesting(false)
            }
        }
        .onAppear {
            refresh()
            timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
                refresh()
            }
            tickTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
                tick = Date()
            }
        }
        .onDisappear {
            timer?.invalidate()
            timer = nil
            tickTimer?.invalidate()
            tickTimer = nil
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(baseURL: $baseURL, token: $token)
        }
        .alert("确定关机？", isPresented: $confirmShutdown) {
            Button("取消", role: .cancel) {}
            Button("关机", role: .destructive) {
                Task { await call("shutdown") }
            }
        }
    }

    private func tapped() {
        guard let on = isOn else { return }
        if on {
            confirmShutdown = true
        } else {
            Task { await call("wake") }
        }
    }

    private func request(_ path: String) -> URL? {
        if baseURL.isEmpty || token.isEmpty { return nil }
        let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var comps = URLComponents(string: trimmed + "/" + path) else { return nil }
        comps.queryItems = [URLQueryItem(name: "token", value: token)]
        return comps.url
    }

    private func refresh() {
        guard let url = request("state"), !busy else { return }
        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data = data,
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let on = obj["on"] as? Bool else { return }
            let up = obj["uptime"] as? Int
            DispatchQueue.main.async {
                isOn = on
                if on, let up = up {
                    uptime = up
                    uptimeAt = Date()
                } else {
                    uptime = nil
                    uptimeAt = nil
                }
            }
        }.resume()
    }

    private func call(_ action: String) async {
        guard let url = request(action) else {
            showSettings = true
            return
        }
        busy = true
        defer { busy = false }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            _ = try? JSONSerialization.jsonObject(with: data)
        } catch {
            // 失败也继续刷新状态
        }

        if action == "shutdown" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { refresh() }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 12) { refresh() }
        }
    }
}

struct SettingsView: View {
    @Binding var baseURL: String
    @Binding var token: String
    @Environment(\.dismiss) private var dismiss
    @State private var draftURL = ""
    @State private var draftToken = ""

    var body: some View {
        NavigationView {
            Form {
                Section("服务地址") {
                    TextField("https://…/wake/api", text: $draftURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                }
                Section("访问令牌") {
                    TextField("token", text: $draftToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .navigationTitle("设置")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        baseURL = draftURL
                        token = draftToken
                        dismiss()
                    }
                }
            }
            .onAppear {
                draftURL = baseURL
                draftToken = token
            }
        }
    }
}
