import UIKit

@MainActor
final class WishHUDView: UIView {
    var onRefresh: (() -> Void)?

    private let panel = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
    private let characterLabel = UILabel()
    private let weaponLabel = UILabel()
    private let messageLabel = UILabel()
    private let refreshButton = UIButton(type: .system)
    private let activityIndicator = UIActivityIndicatorView(style: .medium)
    private var successResetWorkItem: DispatchWorkItem?

    override init(frame: CGRect) {
        super.init(frame: frame)
        configureView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureView()
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !isHidden, alpha > 0.01 else { return nil }
        let buttonPoint = refreshButton.convert(point, from: self)
        return refreshButton.point(inside: buttonPoint, with: event) ? refreshButton : nil
    }

    func render(_ state: WishHUDState) {
        let presentation = WishHUDPresentation(state: state)
        characterLabel.text = presentation.characterText
        weaponLabel.text = presentation.weaponText
        messageLabel.text = presentation.message
        messageLabel.isHidden = presentation.message == nil
        refreshButton.isEnabled = presentation.isRefreshEnabled

        successResetWorkItem?.cancel()
        if presentation.isLoading {
            refreshButton.isHidden = true
            activityIndicator.startAnimating()
        } else {
            activityIndicator.stopAnimating()
            refreshButton.isHidden = false
            setRefreshSymbol(presentation.symbolName ?? "arrow.clockwise")
            if state.status == .success {
                let workItem = DispatchWorkItem { [weak self] in
                    self?.setRefreshSymbol("arrow.clockwise")
                }
                successResetWorkItem = workItem
                DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: workItem)
            }
        }
    }

    // The complete view hierarchy is intentionally assembled in one place.
    // swiftlint:disable:next function_body_length
    private func configureView() {
        backgroundColor = .clear
        isUserInteractionEnabled = true

        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.layer.cornerRadius = 12
        panel.clipsToBounds = true
        addSubview(panel)

        [characterLabel, weaponLabel, messageLabel].forEach { label in
            label.textColor = .white
            label.font = .systemFont(ofSize: 13, weight: .semibold)
            label.numberOfLines = 1
        }
        messageLabel.font = .systemFont(ofSize: 12, weight: .medium)
        messageLabel.textColor = .systemYellow
        messageLabel.isHidden = true

        refreshButton.tintColor = .white
        refreshButton.accessibilityLabel = "刷新抽卡记录"
        refreshButton.addAction(UIAction { [weak self] _ in
            self?.onRefresh?()
        }, for: .touchUpInside)

        activityIndicator.color = .white
        activityIndicator.hidesWhenStopped = true

        let separator = UIView()
        separator.backgroundColor = UIColor.white.withAlphaComponent(0.25)
        separator.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            separator.widthAnchor.constraint(equalToConstant: 1),
            separator.heightAnchor.constraint(equalToConstant: 16)
        ])

        let statusContainer = UIView()
        statusContainer.translatesAutoresizingMaskIntoConstraints = false
        refreshButton.translatesAutoresizingMaskIntoConstraints = false
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        statusContainer.addSubview(refreshButton)
        statusContainer.addSubview(activityIndicator)
        NSLayoutConstraint.activate([
            statusContainer.widthAnchor.constraint(equalToConstant: 28),
            statusContainer.heightAnchor.constraint(equalToConstant: 28),
            refreshButton.leadingAnchor.constraint(equalTo: statusContainer.leadingAnchor),
            refreshButton.trailingAnchor.constraint(equalTo: statusContainer.trailingAnchor),
            refreshButton.topAnchor.constraint(equalTo: statusContainer.topAnchor),
            refreshButton.bottomAnchor.constraint(equalTo: statusContainer.bottomAnchor),
            activityIndicator.centerXAnchor.constraint(equalTo: statusContainer.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: statusContainer.centerYAnchor)
        ])

        let counts = UIStackView(arrangedSubviews: [characterLabel, separator, weaponLabel, statusContainer])
        counts.axis = .horizontal
        counts.alignment = .center
        counts.spacing = 10

        let content = UIStackView(arrangedSubviews: [counts, messageLabel])
        content.axis = .vertical
        content.alignment = .center
        content.spacing = 2
        content.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView.addSubview(content)

        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 8),
            panel.centerXAnchor.constraint(equalTo: centerXAnchor),
            content.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor, constant: 12),
            content.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor, constant: -8),
            content.topAnchor.constraint(equalTo: panel.contentView.topAnchor, constant: 6),
            content.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor, constant: -6)
        ])

        render(WishHUDState(counts: nil, status: .idle))
    }

    private func setRefreshSymbol(_ name: String) {
        refreshButton.setImage(UIImage(systemName: name), for: .normal)
    }
}
