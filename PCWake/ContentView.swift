import SwiftUI

struct ContentView: View {
    @AppStorage("baseURL") private var baseURL = ""
    @AppStorage("token") private var token = ""

    @State private var busy = false
    @State private var message = ""
    @State private var showSettings = false
    @State private var confirmShutdown = false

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

            VStack(spacing: 26) {
                VStack(spacing: 8) {
                    Text("开关机")
                        .font(.system(size: 34, weight: .regular, design: .serif))
                        .tracking(8)
                    Text("REMOTE POWER")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .tracking(3)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 40)

                Button {
                    Task { await call("wake") }
                } label: {
                    card(
                        title: "启 动",
                        subtitle: "唤醒这台电脑",
                        icon: "power",
                        bg: Color(red: 0.18, green: 0.42, blue: 0.32),
                        fg: .white
                    )
                }
                .disabled(busy)

                Button {
                    confirmShutdown = true
                } label: {
                    card(
                        title: "关 闭",
                        subtitle: "远程关机",
                        icon: "poweroff",
                        bg: Color(red: 0.66, green: 0.23, blue: 0.18),
                        fg: .white
                    )
                }
                .disabled(busy)

                if busy {
                    ProgressView().tint(.black)
                }

                Text(message)
                    .font(.system(size: 13, design: .serif))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                    .frame(minHeight: 40)

                Spacer()

                Button {
                    showSettings = true
                } label: {
                    Label("设置", systemImage: "gearshape")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 24)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(baseURL: $baseURL, token: $token)
        }
        .alert("确定关机？", isPresented: $confirmShutdown) {
            Button("取消", role: .cancel) {}
            Button("关机", role: .destructive) {
                Task { await call("shutdown") }
            }
        } message: {
            Text("电脑会立即关闭，请确认没有未保存的工作。")
        }
    }

    private func card(
        title: String,
        subtitle: String,
        icon: String,
        bg: Color,
        fg: Color
    ) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 26, weight: .light))
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 22, weight: .medium, design: .serif))
                    .tracking(4)
                Text(subtitle)
                    .font(.system(size: 12))
                    .opacity(0.75)
            }
            Spacer()
        }
        .foregroundStyle(fg)
        .padding(.horizontal, 26)
        .frame(height: 96)
        .background(bg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 12, y: 6)
        .padding(.horizontal, 24)
    }

    private func call(_ action: String) async {
        if baseURL.isEmpty || token.isEmpty {
            message = "请先在设置里填写地址和令牌"
            showSettings = true
            return
        }
        busy = true
        message = "正在发送…"
        defer { busy = false }

        let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var comps = URLComponents(string: trimmed + "/" + action) else {
            message = "地址无效"
            return
        }
        comps.queryItems = [URLQueryItem(name: "token", value: token)]
        guard let url = comps.url else {
            message = "地址无效"
            return
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let ok = obj?["ok"] as? Bool ?? false
            if ok {
                if action == "wake" {
                    message = "已发送唤醒包，等 10–30 秒开机。"
                } else {
                    message = "关机指令已发送。"
                }
            } else {
                let err = obj?["error"] as? String ?? "未知错误"
                message = "失败：" + err
            }
        } catch {
            message = "请求失败：" + error.localizedDescription
        }
    }
}

struct SettingsView: View {
    @Binding var baseURL: String
    @Binding var token: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("服务地址") {
                    TextField("https://…/wake/api", text: $baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                }
                Section("访问令牌") {
                    TextField("token", text: $token)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section {
                    Text("地址填到 /wake/api 为止，App 会自动拼接 /wake 或 /shutdown。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
