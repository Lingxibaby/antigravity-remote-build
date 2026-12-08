import Foundation
import Network
import Observation

@Observable
@MainActor
final class NetworkMonitor {
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.antigravity.remote.network")

    var isReachable: Bool = true
    var transportLabelCN: String = "蜂窝网络"
    var isCellular: Bool = false

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let reachable = path.status == .satisfied
            let label: String
            let cellular: Bool
            if !reachable {
                label = "无网络"
                cellular = false
            } else if path.usesInterfaceType(.cellular) {
                label = "蜂窝网络"
                cellular = true
            } else if path.usesInterfaceType(.wifi) {
                label = "Wi-Fi"
                cellular = false
            } else if path.usesInterfaceType(.wiredEthernet) {
                label = "有线网络"
                cellular = false
            } else {
                label = "远程网络"
                cellular = false
            }

            Task { @MainActor [weak self] in
                self?.isReachable = reachable
                self?.transportLabelCN = label
                self?.isCellular = cellular
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}
