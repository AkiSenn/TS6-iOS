import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct CompatProminentButtonStyle: ButtonStyle {
    var tint: Color = Palette.accent
    var cornerRadius: CGFloat = 14
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.white)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(tint.opacity(isEnabled ? (configuration.isPressed ? 0.78 : 1.0) : 0.45))
            )
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

final class ChoiceMenuButton: UIButton {
    weak var contentView: UIView?

    override var isHighlighted: Bool {
        didSet { updateContentAlpha() }
    }

    override var isEnabled: Bool {
        didSet { updateContentAlpha() }
    }

    func updateContentAlpha() {
        contentView?.alpha = isEnabled ? (isHighlighted ? 0.75 : 1.0) : 0.5
    }
}

struct ChannelPasswordAlertPresenter: UIViewControllerRepresentable {
    @Binding var channel: Channel?
    let onJoin: (Channel, String) -> Void

    func makeUIViewController(context: Context) -> Presenter { Presenter() }

    func updateUIViewController(_ controller: Presenter, context: Context) {
        controller.targetChannel = channel
        controller.onFinish = { joinedChannel, password in
            if let password {
                onJoin(joinedChannel, password)
            }
            if channel?.id == joinedChannel.id {
                channel = nil
            }
        }
        controller.sync()
    }

    static func dismantleUIViewController(_ controller: Presenter, coordinator: ()) {
        controller.targetChannel = nil
        controller.alert?.dismiss(animated: false)
    }

    @MainActor final class Presenter: UIViewController {
        var targetChannel: Channel?
        var onFinish: ((Channel, String?) -> Void)?
        weak var alert: UIAlertController?
        private var presentedChannelID: UInt64?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            sync()
        }

        func sync() {
            DispatchQueue.main.async { [weak self] in
                self?.presentIfNeeded()
            }
        }

        private func presentIfNeeded() {
            guard viewIfLoaded?.window != nil else { return }
            guard let targetChannel else {
                if let alert, alert.presentingViewController != nil {
                    alert.dismiss(animated: false)
                }
                presentedChannelID = nil
                return
            }
            guard presentedChannelID != targetChannel.id, alert == nil else { return }

            let controller = UIAlertController(
                title: L10n.string("channel_password"),
                message: nil,
                preferredStyle: .alert
            )
            controller.addTextField { field in
                field.placeholder = L10n.string("password")
                field.isSecureTextEntry = true
                field.autocorrectionType = .no
                field.autocapitalizationType = .none
            }
            controller.addAction(UIAlertAction(title: L10n.string("action_cancel"), style: .cancel) { [weak self] _ in
                self?.presentedChannelID = nil
                self?.onFinish?(targetChannel, nil)
            })
            controller.addAction(UIAlertAction(title: L10n.string("action_join"), style: .default) { [weak self, weak controller] _ in
                let pwd = controller?.textFields?.first?.text ?? ""
                self?.presentedChannelID = nil
                self?.onFinish?(targetChannel, pwd)
            })
            alert = controller
            presentedChannelID = targetChannel.id
            present(controller, animated: true)
        }
    }
}

struct NetworkQualityChartView: UIViewRepresentable {
    let quality: NetworkQuality
    let labelSize: CGFloat

    func makeUIView(context: Context) -> ChartCanvasView {
        let view = ChartCanvasView()
        view.isOpaque = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ view: ChartCanvasView, context: Context) {
        view.quality = quality
        view.labelSize = labelSize
        view.setNeedsDisplay()
    }

    final class ChartCanvasView: UIView {
        var quality = NetworkQuality()
        var labelSize: CGFloat = 12

        override func draw(_ rect: CGRect) {
            guard let ctx = UIGraphicsGetCurrentContext(), rect.width > 0, rect.height > 0 else { return }

            let fontSize = min(labelSize, 16)
            let font = UIFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .regular)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor(Palette.muted)
            ]

            let upperStr = NSAttributedString(string: quality.axisText + " " + L10n.millisecondsUnit, attributes: attrs)
            let middleStr = NSAttributedString(string: quality.midAxisText + " " + L10n.millisecondsUnit, attributes: attrs)
            let upperSize = upperStr.size()
            let middleSize = middleStr.size()
            let labelWidth = max(upperSize.width, middleSize.width)
            let left = labelWidth + 8
            let plotWidth = max(0, rect.width - left)
            let top = upperSize.height / 2
            let baseline = max(top, rect.height - 1)
            let height = baseline - top

            ctx.setStrokeColor(UIColor(Palette.muted).withAlphaComponent(0.25).cgColor)
            ctx.setLineWidth(0.5)
            for fraction in [CGFloat(0), 0.5, 1] {
                let y = top + height * fraction
                ctx.move(to: CGPoint(x: left, y: y))
                ctx.addLine(to: CGPoint(x: rect.width, y: y))
                ctx.strokePath()
            }

            upperStr.draw(at: CGPoint(x: labelWidth - upperSize.width, y: top - upperSize.height / 2))
            middleStr.draw(at: CGPoint(x: labelWidth - middleSize.width, y: top + height / 2 - middleSize.height / 2))

            let step = plotWidth / 30
            let gap = min(2, step * 0.25)
            let colorSpace = CGColorSpaceCreateDeviceRGB()

            for sample in quality.samples where sample.second <= quality.nowSecond && quality.nowSecond - sample.second < 30 {
                let index = 29 - CGFloat(quality.nowSecond - sample.second)
                let barHeight = max(1, height * CGFloat(sample.rttMs / max(1e-6, quality.axisMaxMs)))
                let barRect = CGRect(
                    x: left + index * step + gap / 2,
                    y: baseline - barHeight,
                    width: max(0, step - gap),
                    height: barHeight
                )
                guard barRect.width > 0 else { continue }
                let radius = min(1.5, barRect.width / 2, barHeight / 2)
                let cgPath = UIBezierPath(
                    roundedRect: barRect,
                    byRoundingCorners: [.topLeft, .topRight],
                    cornerRadii: CGSize(width: radius, height: radius)
                ).cgPath

                ctx.saveGState()
                ctx.addPath(cgPath)
                ctx.clip()

                if let p = sample.packetLossFraction, let lossGrade = sample.packetLossGrade, p > 0 {
                    if p >= 1 {
                        ctx.setFillColor(UIColor(lossGrade.packetLossColor).cgColor)
                        ctx.fill(barRect)
                    } else {
                        let t = CGFloat(1 - p)
                        let colors = [
                            UIColor(sample.grade.color).cgColor,
                            UIColor(sample.grade.color).cgColor,
                            UIColor(lossGrade.packetLossColor).cgColor,
                            UIColor(lossGrade.packetLossColor).cgColor
                        ] as CFArray
                        let locations: [CGFloat] = [0, t, t, 1]
                        if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locations) {
                            ctx.drawLinearGradient(
                                gradient,
                                start: CGPoint(x: barRect.midX, y: barRect.minY),
                                end: CGPoint(x: barRect.midX, y: barRect.maxY),
                                options: []
                            )
                        }
                    }
                } else {
                    ctx.setFillColor(UIColor(sample.grade.color).cgColor)
                    ctx.fill(barRect)
                }
                ctx.restoreGState()
            }
        }
    }
}

private struct CompatTaskModifier<ID: Equatable>: ViewModifier {
    let id: ID
    let priority: TaskPriority
    let action: @MainActor () async -> Void
    @State private var currentTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onAppear { restart() }
            .onChange(of: id) { _ in restart() }
            .onDisappear {
                currentTask?.cancel()
                currentTask = nil
            }
    }

    private func restart() {
        currentTask?.cancel()
        let work = action
        currentTask = Task(priority: priority) { @MainActor in
            await work()
        }
    }
}

extension View {
    func compatTask<ID: Equatable>(
        id: ID,
        priority: TaskPriority = .userInitiated,
        _ action: @escaping @MainActor () async -> Void
    ) -> some View {
        modifier(CompatTaskModifier(id: id, priority: priority, action: action))
    }

    @ViewBuilder func compatTint(_ color: Color) -> some View {
        if #available(iOS 15.0, *) {
            tint(color)
        } else {
            accentColor(color)
        }
    }

    @ViewBuilder func compatInteractiveDismissDisabled(_ isDisabled: Bool = true) -> some View {
        if #available(iOS 15.0, *) {
            interactiveDismissDisabled(isDisabled)
        } else {
            self
        }
    }

    @ViewBuilder func compatTextSelectionEnabled() -> some View {
        if #available(iOS 15.0, *) {
            textSelection(.enabled)
        } else {
            self
        }
    }

    @ViewBuilder func compatMonospacedDigit() -> some View {
        if #available(iOS 15.0, *) {
            monospacedDigit()
        } else {
            self
        }
    }

    @ViewBuilder func compatDynamicTypeMaxXXXLarge() -> some View {
        if #available(iOS 15.0, *) {
            dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        } else {
            self
        }
    }
}

struct CompatDocumentPicker: UIViewControllerRepresentable {
    let onPick: (Result<URL?, Error>) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let controller = UIDocumentPickerViewController(forOpeningContentTypes: [.item])
        controller.allowsMultipleSelection = false
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {
        context.coordinator.onPick = onPick
    }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        var onPick: (Result<URL?, Error>) -> Void

        init(onPick: @escaping (Result<URL?, Error>) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onPick(.success(urls.first))
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onPick(.success(nil))
        }
    }
}
