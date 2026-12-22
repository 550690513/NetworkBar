import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var history: SpeedHistory

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("登录时启动", isOn: $settings.launchAtLogin)
            Text("开机后自动在菜单栏显示网速")
                .font(.callout)
                .foregroundStyle(.secondary)
            Divider()
            DashboardView(history: history)
        }
        .padding(20)
        .frame(width: 540)
    }
}
