import AppKit
import ServiceManagement
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let settings = AppSettings()
    private let history = SpeedHistory()
    private var settingsWindow: NSWindow?
    private var timer: Timer?

    private var lastRx: UInt32?
    private var lastTx: UInt32?
    private var lastTime: TimeInterval = 0
    private var itemWidth: CGFloat = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem.menu = makeMenu()
        render(down: 0, up: 0)

        let timer = Timer(timeInterval: 1, target: self, selector: #selector(sample), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()

        let about = NSMenuItem(title: "关于 NetworkBar", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        menu.addItem(about)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "设置…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "退出 NetworkBar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)

        return menu
    }

    @objc private func sample() {
        guard let total = NetworkStats.totals() else { return }
        let now = Date().timeIntervalSinceReferenceDate
        defer {
            lastRx = total.rx
            lastTx = total.tx
            lastTime = now
        }
        guard let lastRx, let lastTx else { return }

        let dt = now - lastTime
        guard dt > 0 else { return }
        let down = delta(total.rx, lastRx) / dt
        let up = delta(total.tx, lastTx) / dt
        render(down: down, up: up)
        history.record(down: down, up: up)

        if ProcessInfo.processInfo.environment["NETWORKBAR_DEBUG"] == "1" {
            print(String(format: "↓ %.1f B/s  ↑ %.1f B/s", down, up))
            fflush(stdout)
        }
    }

    /// 计数器按模 2³² 回绕，模差值即真实增量；超过 2³¹ 说明计数器被重置，当次视为 0
    private func delta(_ new: UInt32, _ old: UInt32) -> Double {
        let d = new &- old
        return d > 0x8000_0000 ? 0 : Double(d)
    }

    private func render(down: Double, up: Double) {
        guard let button = statusItem.button else { return }
        let font = NSFont.monospacedDigitSystemFont(ofSize: 9, weight: .regular)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = -1
        paragraph.alignment = .left

        let text = "↓ \(SpeedFormatter.string(down))\n↑ \(SpeedFormatter.string(up))"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .paragraphStyle: paragraph,
            .foregroundColor: NSColor.black,
        ]
        let textSize = (text as NSString).size(withAttributes: attrs)

        if itemWidth == 0 {
            // 宽度按所有可能出现的最宽格式一次测得并固定，网速变化只换文字不换宽度，
            // 否则状态项宽度随网速伸缩，会带动菜单栏上相邻图标左右晃动
            itemWidth = ceil(Self.widestSpeedTextWidth(font: font)) + 4
            statusItem.length = itemWidth
        }

        let barHeight = NSStatusBar.system.thickness
        let image = NSImage(size: NSSize(width: itemWidth, height: barHeight), flipped: false) { _ in
            (text as NSString).draw(
                at: NSPoint(x: 0, y: (barHeight - textSize.height) / 2),
                withAttributes: attrs
            )
            return true
        }
        image.isTemplate = true
        button.image = image

        if ProcessInfo.processInfo.environment["NETWORKBAR_DEBUG"] == "1" {
            print(String(format: "[bar] text %.1fpt → item %.1fpt", textSize.width, itemWidth))
            fflush(stdout)
        }
    }

    /// 遍历 SpeedFormatter 各档位可能输出的最宽格式，含四舍五入进位（如 99.96 B/s → "100.0 B/s"）
    private static func widestSpeedTextWidth(font: NSFont) -> CGFloat {
        let attrs: [NSAttributedString.Key: Any] = [.font: font]
        var maxWidth: CGFloat = 0
        for arrow in ["↓", "↑"] {
            for number in ["100.0", "1023"] {
                for unit in ["B", "KB", "MB", "GB"] {
                    let line = "\(arrow) \(number) \(unit)/s"
                    maxWidth = max(maxWidth, (line as NSString).size(withAttributes: attrs).width)
                }
            }
        }
        return maxWidth
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [:])
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 540, height: 334),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "设置"
            window.center()
            window.isReleasedWhenClosed = false
            // 关窗时释放 SwiftUI 视图，避免隐藏窗口仍每秒订阅采样数据重绘图表
            NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification, object: nil, queue: .main
            ) { [weak self] notification in
                guard let window = notification.object as? NSWindow, window === self?.settingsWindow else { return }
                window.contentView = nil
            }
            settingsWindow = window
        }
        // NSWindow 会惰性生成默认 contentView，永远非 nil，因此每次打开都直接重建视图
        settingsWindow?.contentView = NSHostingView(rootView: SettingsView(settings: settings, history: history))
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}
