import FilmCamCore
import UIKit

/// One page of the manual: a lesson, with its photos once it is done, a situation, or what a control does.
final class ManualPageViewController: UIViewController {

    /// nil if there is nothing to try.
    private let choice: ManualChoice?
    private let choose: (ManualChoice) -> Void
    private let column = UIStackView()
    private let button = UIButton(type: .custom)

    private init(_ choice: ManualChoice?, title: String, choose: @escaping (ManualChoice) -> Void) {
        self.choice = choice
        self.choose = choose
        super.init(nibName: nil, bundle: nil)
        self.title = title
        column.axis = .vertical
        column.spacing = 12
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    convenience init(feature: Feature) {
        self.init(nil, title: feature.name, choose: { _ in })
        column.addArrangedSubview(DemoView(named: feature.demo))
        addText(feature.text)
        addHint()
        button.isHidden = true
    }

    convenience init(situation: Situation, choose: @escaping (ManualChoice) -> Void) {
        self.init(.situation(situation), title: situation.name, choose: choose)
        column.addArrangedSubview(DemoView(named: situation.demo))
        addText(situation.setup.summary, size: 19, bold: true, color: Paper.orange)
        addText(situation.tip)
        addText("A starting point: adjust it with the ruler.", size: 14, color: Paper.pencil)
        button.setTitle("Set up camera", for: .normal)
    }

    convenience init(lesson: Lesson, progress: LearnProgress, darkroom: Darkroom,
                     choose: @escaping (ManualChoice) -> Void) {
        self.init(.lesson(lesson), title: "\(lesson.number)  \(lesson.title)", choose: choose)
        let isFinished = progress.isFinished(lesson)
        if isFinished {
            addPhotos(progress.shots(of: lesson), from: darkroom)
            addText(lesson.question, bold: true)
            addAnswer(lesson.answer)
        } else {
            column.addArrangedSubview(DemoView(named: lesson.demo))
        }
        addText(lesson.idea)
        addText("Your task", size: 17, bold: true, color: Paper.orange)
        // Twelve equal steps need no list.
        let steps = lesson.steps.count > 4 ? ["\(lesson.steps.count) photos with one film and one theme"]
            : lesson.steps.map { $0.text }
        for (index, step) in steps.enumerated() { addText(steps.count == 1 ? step : "\(index + 1).  \(step)") }
        addText(lesson.setup.summary, size: 14, color: Paper.pencil)
        button.setTitle(isFinished ? "Do it again" : "Try it", for: .normal)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Paper.sheet
        button.backgroundColor = Theme.ink
        button.setTitleColor(.white, for: .normal)
        button.titleLabel?.font = Paper.text(18, bold: true)
        button.layer.cornerRadius = 10
        button.addTarget(self, action: #selector(tried), for: .touchUpInside)

        let scroll = UIScrollView()
        // Gives way past its edge even when the page fits on the screen.
        scroll.alwaysBounceVertical = true
        for child in [scroll, button] {
            child.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(child)
        }
        column.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(column)
        let guide = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: guide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: button.topAnchor, constant: -10),
            column.topAnchor.constraint(equalTo: scroll.topAnchor, constant: 12),
            column.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -12),
            column.leadingAnchor.constraint(equalTo: scroll.leadingAnchor, constant: 16),
            column.trailingAnchor.constraint(equalTo: scroll.trailingAnchor, constant: -16),
            column.widthAnchor.constraint(equalTo: scroll.widthAnchor, constant: -32),
            button.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 16),
            button.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -16),
            button.bottomAnchor.constraint(equalTo: guide.bottomAnchor, constant: -12),
            button.heightAnchor.constraint(equalToConstant: 48)
        ])
    }

    @objc private func tried() { choice.map(choose) }

    // MARK: Contents

    @discardableResult
    private func addText(_ text: String, size: CGFloat = 16, bold: Bool = false, color: UIColor = Paper.ink) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = Paper.text(size, bold: bold)
        label.textColor = color
        label.numberOfLines = 0
        column.addArrangedSubview(label)
        return label
    }

    private func addHint() {
        addText("Drag across the picture to look at each step, tap it to pause. The examples are simulated.", size: 13,
                color: Paper.pencil)
    }

    /// Hidden until asked for, so that the learner looks first.
    private func addAnswer(_ answer: String) {
        let show = UIButton(type: .system)
        show.setTitle("Show the answer", for: .normal)
        show.titleLabel?.font = Paper.text(16, bold: true)
        show.tintColor = Paper.orange
        show.contentHorizontalAlignment = .left
        show.heightAnchor.constraint(equalToConstant: 44).isActive = true
        show.addTarget(self, action: #selector(showAnswer), for: .touchUpInside)
        column.addArrangedSubview(show)
        addText(answer).isHidden = true
    }

    @objc private func showAnswer(_ button: UIButton) {
        guard let index = column.arrangedSubviews.firstIndex(of: button) else { return }
        button.isHidden = true
        column.arrangedSubviews[index + 1].isHidden = false
    }

    /// Side by side, two on a screen; swipe for more.
    private func addPhotos(_ shots: [Shot], from darkroom: Darkroom) {
        let row = UIStackView()
        row.spacing = 8
        let strip = UIScrollView()
        strip.addSubview(row)
        row.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: strip.topAnchor),
            row.bottomAnchor.constraint(equalTo: strip.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: strip.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: strip.trailingAnchor),
            row.heightAnchor.constraint(equalTo: strip.heightAnchor),
            strip.heightAnchor.constraint(equalToConstant: 190)
        ])
        column.addArrangedSubview(strip)
        darkroom.proofs(ofPhotos: shots.map { $0.photoID }, longSide: 500) { [weak self] images in
            // Only the newest 50 originals are kept.
            guard !images.isEmpty else {
                strip.isHidden = true
                self?.addText("The photos of this lesson are no longer kept.", size: 14, color: Paper.pencil)
                return
            }
            for (index, image) in images.enumerated() {
                let picture = UIImageView(image: image)
                picture.isAccessibilityElement = true
                picture.accessibilityLabel = "Photo \(index + 1)"
                picture.widthAnchor.constraint(equalTo: picture.heightAnchor,
                                               multiplier: image.size.width / image.size.height).isActive = true
                row.addArrangedSubview(picture)
            }
        }
    }
}
