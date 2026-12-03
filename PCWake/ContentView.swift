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
            LinearGradient(colors: [Color(red: 0.96, green: 0.94, blue: 0.89),
                                    Color(red: 0.90, green: 0.87, blue: 0.80)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 26) {
                VStack(spacing: 8) {
                    Text("寮€鍏虫満")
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
                    card(title: "鍚?鍔?, subtitle: "鍞ら啋杩欏彴鐢佃剳", icon: "power",
                         bg: Color(red: 0.18, green: 0.42, blue: 0.32), fg: .white)
                }
                .disabled(busy)

                Button {
                    confirmShutdown = true
                } label: {
                    card(title: "鍏?闂?, subtitle: "杩滅▼鍏虫満", icon: "poweroff",
                         bg: Color(red: 0.66, green: 0.23, blue: 0.18), fg: .white)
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
                    Label("璁剧疆", systemImage: "gearshape")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 24)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(baseURL: $baseURL, token: $token)
        }
        .alert("纭畾鍏虫満锛?, isPresented: $confirmShutdown) {
            Button("鍙栨秷", role: .cancel) {}
            Button("鍏虫満", role: .destructive) {
                Task { await call("shutdown") }
            }
        } message: {
            Text("鐢佃剳浼氱珛鍗冲叧闂紝璇风‘璁ゆ病鏈夋湭淇濆瓨鐨勫伐浣溿€?)
        }
    }

    private func card(title: String, subtitle: String, icon: String,
                      bg: Color, fg: Color) -> some View {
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
        busy = true
        message = "姝ｅ湪鍙戦€佲€?
        defer { busy = false }
        if baseURL.isEmpty || token.isEmpty { message = "请先在设置里填写地址和令牌"; showSettings = true; return }
        guard var comps = URLComponents(string: baseURL.trimmingCharacters(in: .whitespaces) + "/" + action) else {
            message = "鍦板潃鏃犳晥"
            return
        }
        comps.queryItems = [URLQueryItem(name: "token", value: token)]
        guard let url = comps.url else { message = "鍦板潃鏃犳晥"; return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let ok = obj?["ok"] as? Bool ?? false
            if ok {
                message = action == "wake" ? "宸插彂閫佸敜閱掑寘锛岀瓑 10鈥?0 绉掑紑鏈恒€? : "鍏虫満鎸囦护宸插彂閫併€?
            } else {
                message = "澶辫触锛? + ((obj?["error"] as? String) ?? "鏈煡閿欒")
            }
        } catch {
            message = "璇锋眰澶辫触锛? + error.localizedDescription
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
                Section("鏈嶅姟鍦板潃") {
                    TextField("https://鈥?wake/api", text: $baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                }
                Section("璁块棶浠ょ墝") {
                    TextField("token", text: $token)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section {
                    Text("鍦板潃濉埌 /wake/api 涓烘锛孉pp 浼氳嚜鍔ㄦ嫾 /wake 鎴?/shutdown銆?)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("璁剧疆")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("瀹屾垚") { dismiss() }
                }
            }
        }
    }
}


