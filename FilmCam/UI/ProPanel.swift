import FilmCamCore
import UIKit

/// Shutter, ISO, focus and white balance. Each is automatic until its slider is moved, and again after AUTO.
final class ProPanel: UIView {

    private enum Control: Int, CaseIterable {
        case shutter, iso, focus, whiteBalance
        var title: String { return ["SHUTTER", "ISO", "FOCUS", "WB"][rawValue] }
    }

    private static let kelvin: ClosedRange<Float> = 2500...10000

    var onChange: (ManualControls) -> Void = { _ in }

    private(set) var controls = ManualControls()
    private var capabilities: DeviceCapabilities?
    private var metered: Exposure?

    private let picker = UISegmentedControl(items: Control.allCases.map { $0.title })
    private let value = Theme.label(15)
    private lazy var slider = Theme.slider(target: self, action: #selector(sliderMoved))
    private lazy var auto = Theme.button("AUTO", target: self, action: #selector(autoTapped))

    private var control: Control { return Control(rawValue: picker.selectedSegmentIndex) ?? .shutter }

    init() {
        super.init(frame: .zero)
        backgroundColor = Theme.panel
        picker.selectedSegmentIndex = 0
        picker.tintColor = Theme.accent
        picker.setTitleTextAttributes([.font: Theme.font(11)], for: .normal)
        if #available(iOS 13.0, *) { picker.overrideUserInterfaceStyle = .dark }
        picker.addTarget(self, action: #selector(update), for: .valueChanged)

        let row = UIStackView(arrangedSubviews: [auto, slider])
        row.spacing = 12
        auto.setContentHuggingPriority(.required, for: .horizontal)
        auto.setContentCompressionResistancePriority(.required, for: .horizontal)
        let stack = UIStackView(arrangedSubviews: [value, row, picker])
        stack.axis = .vertical
        stack.spacing = 8
        add(stack, [
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        ])
        update()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Starts over, all automatic, for a new camera.
    func reset(for capabilities: DeviceCapabilities) {
        self.capabilities = capabilities
        controls = ManualControls()
        picker.setEnabled(capabilities.hasManualFocus, forSegmentAt: Control.focus.rawValue)
        picker.setEnabled(capabilities.hasManualWhiteBalance, forSegmentAt: Control.whiteBalance.rawValue)
        if !picker.isEnabledForSegment(at: picker.selectedSegmentIndex) { picker.selectedSegmentIndex = 0 }
        update()
    }

    func resetToAutomatic() {
        controls = ManualControls()
        onChange(controls)
        update()
    }

    func show(metered exposure: Exposure) {
        metered = exposure
        if !isHidden, !slider.isTracking { update() }
    }

    // MARK: Actions

    @objc private func sliderMoved() {
        guard let limits = capabilities?.exposure else { return }
        let t = Double(slider.value)
        switch control {
        case .shutter:
            controls.shutter = ExposureMath.logValue(slider: t, lo: limits.shutter.lowerBound,
                                                     hi: limits.shutter.upperBound)
        case .iso:
            controls.iso = ExposureMath.logValue(slider: t, lo: limits.iso.lowerBound, hi: limits.iso.upperBound)
        case .focus:
            controls.focus = slider.value
        case .whiteBalance:
            let range = ProPanel.kelvin
            controls.kelvin = range.lowerBound + slider.value * (range.upperBound - range.lowerBound)
        }
        onChange(controls)
        update()
    }

    @objc private func autoTapped() {
        switch control {
        case .shutter: controls.shutter = nil
        case .iso: controls.iso = nil
        case .focus: controls.focus = nil
        case .whiteBalance: controls.kelvin = nil
        }
        onChange(controls)
        update()
    }

    // MARK: Display

    @objc private func update() {
        guard let limits = capabilities?.exposure else { return }
        let isAutomatic: Bool
        var position: Float?
        switch control {
        case .shutter:
            isAutomatic = controls.shutter == nil
            let seconds = controls.shutter ?? metered?.seconds
            value.text = seconds.map(ExposureMath.shutterLabel)
            position = seconds.map { Float(ExposureMath.logSlider(value: $0, lo: limits.shutter.lowerBound,
                                                                  hi: limits.shutter.upperBound)) }
        case .iso:
            isAutomatic = controls.iso == nil
            let iso = controls.iso ?? metered?.iso
            value.text = iso.map { "ISO \(Int($0.rounded()))" }
            position = iso.map { Float(ExposureMath.logSlider(value: $0, lo: limits.iso.lowerBound,
                                                              hi: limits.iso.upperBound)) }
        case .focus:
            isAutomatic = controls.focus == nil
            value.text = controls.focus.map { String(format: "%.2f", $0) } ?? "Auto focus"
            position = controls.focus
        case .whiteBalance:
            isAutomatic = controls.kelvin == nil
            value.text = controls.kelvin.map { "\(Int($0 / 50) * 50) K" } ?? "Auto white balance"
            position = controls.kelvin.map {
                ($0 - ProPanel.kelvin.lowerBound) / (ProPanel.kelvin.upperBound - ProPanel.kelvin.lowerBound)
            }
        }
        auto.isSelected = isAutomatic
        value.textColor = isAutomatic ? .white : Theme.accent
        if !slider.isTracking { slider.value = position ?? 0.5 }
        slider.accessibilityLabel = control.title
        slider.accessibilityValue = value.text
    }
}
