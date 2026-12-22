import Foundation
import ServiceManagement

final class AppSettings: ObservableObject {
    @Published var launchAtLogin: Bool {
        didSet {
            guard launchAtLogin != oldValue else { return }
            apply(launchAtLogin)
        }
    }

    init() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func apply(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // 注册失败时回弹开关，以系统实际状态为准
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}
