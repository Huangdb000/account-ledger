import SwiftUI
import LocalAuthentication

@main
struct AccountLedgerApp: App {
    @StateObject private var store = LedgerStore()
    @AppStorage("faceIDLockEnabled") private var lockEnabled = false
    @State private var unlocked = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ZStack {
                ContentView()
                    .environmentObject(store)

                if lockEnabled && !unlocked {
                    LockView {
                        authenticate()
                    }
                }
            }
            .onAppear {
                if !lockEnabled { unlocked = true }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background && lockEnabled {
                    unlocked = false
                }
                if phase == .active && lockEnabled && !unlocked {
                    authenticate()
                }
            }
            .onChange(of: lockEnabled) { _, enabled in
                if !enabled { unlocked = true }
            }
        }
    }

    private func authenticate() {
        let context = LAContext()
        var error: NSError?
        let policy: LAPolicy = .deviceOwnerAuthentication
        guard context.canEvaluatePolicy(policy, error: &error) else {
            // 设备没有可用验证方式时不锁死用户
            unlocked = true
            return
        }
        context.evaluatePolicy(policy, localizedReason: "解锁账号台账") { success, _ in
            DispatchQueue.main.async {
                if success { unlocked = true }
            }
        }
    }
}

struct LockView: View {
    var onUnlock: () -> Void

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 20) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.tint)
                Text("账号台账已锁定")
                    .font(.title3.bold())
                Button("使用 Face ID / 密码解锁", action: onUnlock)
                    .buttonStyle(.borderedProminent)
            }
            .padding()
        }
    }
}
