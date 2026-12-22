import Foundation

struct SpeedSample {
    let t: TimeInterval
    let down: Double
    let up: Double
}

final class SpeedHistory: ObservableObject {
    /// 保留窗口：最长 24 小时，更早的样本自动清除
    static let retention: TimeInterval = 24 * 3600

    private(set) var samples: [SpeedSample] = []

    func record(down: Double, up: Double, at t: TimeInterval = Date().timeIntervalSinceReferenceDate) {
        objectWillChange.send()
        samples.append(SpeedSample(t: t, down: down, up: up))
        prune(before: t - Self.retention)
    }

    /// 只有最早样本真正越界时才批量移除，避免每秒触发数组搬移
    private func prune(before cutoff: TimeInterval) {
        guard let first = samples.first, first.t < cutoff else { return }
        let expired = samples.firstIndex(where: { $0.t >= cutoff }) ?? samples.count
        samples.removeFirst(expired)
    }
}
