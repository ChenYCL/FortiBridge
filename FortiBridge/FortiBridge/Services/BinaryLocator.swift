import Foundation

/// 定位 app 内嵌的 openfortivpn 二进制（Contents/Resources/openfortivpn-arm64，平铺布局）。
enum BinaryLocator {
    static var openfortivpnPath: String? {
        Bundle.main.url(forResource: "openfortivpn-arm64", withExtension: nil)?.path
    }
}
