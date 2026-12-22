import Darwin
import Foundation

enum NetworkStats {
    /// 累计收发字节数（u32，模 2³²）。只统计 en* 物理网卡（Wi-Fi / 以太网 / USB），
    /// 排除回环与 utun、bridge 等虚拟接口，避免 VPN、网络共享时重复计数。
    /// 字节计数来自路由 socket（NET_RT_IFINFO2，即 netstat -ib 的数据源），
    /// 接口名来自 getifaddrs，按接口 index 关联。
    ///
    /// 注意：实测内核在 IFINFO2 消息里把 ifi_ibytes 截断成 32 位（netstat 显示的
    /// 64 位累计值比消息值恰好多出整数个 2³²）。因此这里只保留 32 位并让调用方
    /// 用模 2³² 差值计算速率——每秒流量远小于 4GB，模差值恒等于真实增量。
    static func totals() -> (rx: UInt32, tx: UInt32)? {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, AF_UNSPEC, NET_RT_IFLIST2, 0]
        var size: Int = 0
        guard sysctl(&mib, u_int(mib.count), nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, u_int(mib.count), &buffer, &size, nil, 0) == 0 else { return nil }
        let names = interfaceNamesByIndex()

        var rx: UInt32 = 0
        var tx: UInt32 = 0
        buffer.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            var offset = 0
            while offset + MemoryLayout<if_msghdr2>.size <= size {
                let msgLen = Int(raw.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
                guard msgLen > 0, offset + msgLen <= size else { break }
                defer { offset += msgLen }
                // 消息头：u_short msglen / u_char version / u_char type
                let type = raw.load(fromByteOffset: offset + 3, as: UInt8.self)
                guard type == UInt8(RTM_IFINFO2) else { continue }
                let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                guard let name = names[header.ifm_index], name.hasPrefix("en") else { continue }
                let flags = UInt32(bitPattern: header.ifm_flags)
                if flags & UInt32(IFF_UP) != 0 && flags & UInt32(IFF_LOOPBACK) == 0 {
                    rx &+= UInt32(truncatingIfNeeded: header.ifm_data.ifi_ibytes)
                    tx &+= UInt32(truncatingIfNeeded: header.ifm_data.ifi_obytes)
                }
            }
        }
        return (rx, tx)
    }

    private static func interfaceNamesByIndex() -> [UInt16: String] {
        var map: [UInt16: String] = [:]
        var ifap: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifap) == 0, let first = ifap else { return map }
        defer { freeifaddrs(first) }
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let ptr = cursor {
            let ifa = ptr.pointee
            cursor = ifa.ifa_next
            guard let addr = ifa.ifa_addr, addr.pointee.sa_family == sa_family_t(AF_LINK),
                  let name = ifa.ifa_name else { continue }
            let dl = UnsafeRawPointer(addr).assumingMemoryBound(to: sockaddr_dl.self).pointee
            map[dl.sdl_index] = String(cString: name)
        }
        return map
    }
}
