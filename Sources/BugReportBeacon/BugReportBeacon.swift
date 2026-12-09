#if canImport(UIKit)
import UIKit
import BugReportShared

/// Подключается в тестируемое приложение двумя строками:
///
///     BugReportBeacon.start(appGroup: "group.com.you.bugreport")
///
/// Что делает:
/// 1. Рисует поверх окна тонкий маркер (1.5pt) у верхнего края — он попадает на каждый скриншот
///    и по пикселям однозначно определяет приложение (работает без App Group).
/// 2. В момент скриншота пишет в App Group запись {bundle id, версия, экран, время};
///    Share Extension находит её по времени (работает, если у приложения есть тот же App Group).
///
/// Маркер по умолчанию включён только в DEBUG. Для скриншотов с прода: `showMarker: true`.
public enum BugReportBeacon {
    private static var appGroup: String?
    private static var screenProvider: (() -> String?)?
    private static var observer: NSObjectProtocol?
    private static var markerWindow: MarkerWindow?
    private static var sceneObserver: NSObjectProtocol?

    #if DEBUG
    public static let defaultShowMarker = true
    #else
    public static let defaultShowMarker = false
    #endif

    public static func start(appGroup: String? = nil,
                             appName: String? = nil,
                             showMarker: Bool = defaultShowMarker) {
        self.appGroup = appGroup
        let bundleID = Bundle.main.bundleIdentifier ?? "unknown"
        let name = appName
            ?? (Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? bundleID

        observer = NotificationCenter.default.addObserver(
            forName: UIApplication.userDidTakeScreenshotNotification,
            object: nil, queue: .main
        ) { _ in
            guard let group = BugReportBeacon.appGroup else { return }
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
            var full: String?
            if let version { full = build.map { "\(version) (\($0))" } ?? version }
            BeaconStore.append(BeaconEntry(bundleId: bundleID, appName: name,
                                           version: full, screen: screenProvider?()), group: group)
        }

        guard showMarker else { return }
        let tag = BugReportMarker.tag(for: bundleID)
        sceneObserver = NotificationCenter.default.addObserver(
            forName: UIScene.didActivateNotification, object: nil, queue: .main
        ) { note in
            guard markerWindow == nil, let scene = note.object as? UIWindowScene else { return }
            install(in: scene, tag: tag)
        }
        // Сцена могла активироваться до вызова start().
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) {
            install(in: scene, tag: tag)
        }
    }

    /// Необязательно: подскажите, какой экран сейчас открыт (попадёт в beacon).
    public static func setScreenProvider(_ provider: @escaping () -> String?) {
        screenProvider = provider
    }

    private static func install(in scene: UIWindowScene, tag: UInt32) {
        guard markerWindow == nil else { return }
        let window = MarkerWindow(windowScene: scene)
        window.fitToStrip()
        window.windowLevel = UIWindow.Level.alert + 1000
        window.isUserInteractionEnabled = false
        window.backgroundColor = .clear
        let vc = UIViewController()
        vc.view = MarkerView(tag: tag)
        window.rootViewController = vc
        window.isHidden = false
        markerWindow = window
    }
}

/// Окно занимает только полосу маркера: окно во весь экран, даже прозрачное, перекрывает системные
/// окна разрешений (Apple Health), и они перестают принимать нажатия.
private final class MarkerWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? { nil }

    /// Повторяется после поворота и изменения размеров сцены.
    override func layoutSubviews() {
        super.layoutSubviews()
        fitToStrip()
    }

    func fitToStrip() {
        guard let scene = windowScene else { return }
        let strip = CGRect(x: 0, y: 0, width: scene.coordinateSpace.bounds.width,
                           height: CGFloat(BugReportMarker.heightPoints))
        if frame != strip { frame = strip }
    }
}

private final class MarkerView: UIView {
    private let cells: [Bool]

    init(tag: UInt32) {
        cells = BugReportMarker.encode(tag: tag)
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        contentMode = .redraw
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let totalWidth = bounds.width * CGFloat(BugReportMarker.widthFraction)
        let cellW = totalWidth / CGFloat(cells.count)
        let h = CGFloat(BugReportMarker.heightPoints)
        ctx.setShouldAntialias(false)
        for (i, on) in cells.enumerated() {
            ctx.setFillColor(on ? UIColor.black.cgColor : UIColor.white.cgColor)
            // Границы ячеек выравниваем по пикселям, чтобы не было размытия.
            let scale = UIScreen.main.scale
            let x0 = (CGFloat(i) * cellW * scale).rounded() / scale
            let x1 = (CGFloat(i + 1) * cellW * scale).rounded() / scale
            ctx.fill(CGRect(x: x0, y: 0, width: x1 - x0, height: h))
        }
    }
}
#endif
