import FilmCamCore
import UIKit

/// The camera's printed manual: ink on paper.
enum Paper {
    static let sheet = UIColor(red: 0.957, green: 0.925, blue: 0.863, alpha: 1)
    static let ink = UIColor(red: 0.17, green: 0.15, blue: 0.13, alpha: 1)
    static let pencil = UIColor(red: 0.42, green: 0.38, blue: 0.33, alpha: 1)
    static let orange = UIColor(red: 0.76, green: 0.36, blue: 0.05, alpha: 1)

    static func text(_ size: CGFloat, bold: Bool = false) -> UIFont {
        return UIFont(name: bold ? "AvenirNext-DemiBold" : "AvenirNext-Medium", size: size)
            ?? .systemFont(ofSize: size)
    }
}

/// What the user wants to try on the camera.
enum ManualChoice {
    case lesson(Lesson)
    case situation(Situation)
}

final class ManualNavigationController: UINavigationController {

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { return .portrait }
    override var prefersStatusBarHidden: Bool { return true }

    override init(rootViewController: UIViewController) {
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
        // The camera's leatherette across the top, the manual's paper below.
        navigationBar.isTranslucent = false
        navigationBar.barTintColor = Theme.ink
        navigationBar.tintColor = .white
        let title: [NSAttributedString.Key: Any] = [.font: Paper.text(17, bold: true), .foregroundColor: UIColor.white]
        navigationBar.titleTextAttributes = title
        if #available(iOS 13.0, *) {
            let look = UINavigationBarAppearance()
            look.configureWithOpaqueBackground()
            look.backgroundColor = Theme.leather
            look.titleTextAttributes = title
            navigationBar.standardAppearance = look
            navigationBar.scrollEdgeAppearance = look
        }
        rootViewController.navigationItem.leftBarButtonItem =
            UIBarButtonItem(title: "Close", style: .plain, target: self, action: #selector(close))
        viewControllers = [rootViewController]
    }

    override init(nibName: String?, bundle: Bundle?) { super.init(nibName: nibName, bundle: bundle) }

    required init?(coder: NSCoder) { fatalError("not used") }

    @objc private func close() { dismiss(animated: true) }
}

/// The table of contents: lessons by level, the field guide, and what each control and film effect does.
final class LearnViewController: UITableViewController {

    private let progress: LearnProgress
    private let darkroom: Darkroom
    private let choose: (ManualChoice) -> Void
    private let part = UISegmentedControl(items: ["Lessons", "Guide", "Effects"])
    private let levels = Lesson.Level.allCases.map { level in Lesson.all.filter { $0.level == level } }

    private let features = [false, true].map { isFilm in Feature.all.filter { $0.isFilmEffect == isFilm } }

    private enum Part: Int { case lessons, guide, effects }
    private var thumbnails: [String: UIImage] = [:]
    private var shown: Part { return Part(rawValue: part.selectedSegmentIndex) ?? .lessons }

    init(progress: LearnProgress, darkroom: Darkroom, choose: @escaping (ManualChoice) -> Void) {
        self.progress = progress
        self.darkroom = darkroom
        self.choose = choose
        super.init(style: .grouped)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.alwaysBounceVertical = true
        part.selectedSegmentIndex = 0
        part.tintColor = .white
        if #available(iOS 13.0, *) {
            part.selectedSegmentTintColor = Theme.cream
            part.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .normal)
            part.setTitleTextAttributes([.foregroundColor: Theme.ink], for: .selected)
        }
        part.addTarget(self, action: #selector(partChanged), for: .valueChanged)
        navigationItem.titleView = part
        navigationItem.backBarButtonItem = UIBarButtonItem(title: "Back", style: .plain, target: nil, action: nil)
        tableView.backgroundColor = Paper.sheet
        tableView.separatorColor = Paper.pencil.withAlphaComponent(0.3)
        tableView.estimatedRowHeight = 60
    }

    @objc private func partChanged() {
        tableView.reloadData()
        tableView.setContentOffset(CGPoint(x: 0, y: -tableView.adjustedContentInset.top), animated: false)
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        switch shown {
        case .lessons: return levels.count
        case .guide: return Situation.Group.allCases.count
        case .effects: return features.count
        }
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch shown {
        case .lessons: return levels[section].count
        case .guide: return Situation.all(in: Situation.Group.allCases[section]).count
        case .effects: return features[section].count
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch shown {
        case .lessons:
            let done = levels[section].filter(progress.isFinished).count
            return "\(section + 1). \(levels[section][0].level.title)   \(done) of \(levels[section].count)"
        case .guide: return Situation.Group.allCases[section].title
        case .effects: return section == 0 ? "What the controls do" : "What is in the films"
        }
    }

    override func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
        let label = (view as? UITableViewHeaderFooterView)?.textLabel
        label?.font = Paper.text(15, bold: true)
        label?.textColor = Paper.orange
        label?.text = self.tableView(tableView, titleForHeaderInSection: section)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "row")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "row")
        cell.backgroundColor = .clear
        cell.imageView?.image = nil
        cell.tintColor = Paper.orange
        cell.textLabel?.font = Paper.text(17, bold: true)
        cell.textLabel?.textColor = Paper.ink
        cell.detailTextLabel?.font = Paper.text(13)
        cell.detailTextLabel?.textColor = Paper.pencil
        cell.detailTextLabel?.numberOfLines = 2
        switch shown {
        case .lessons:
            let lesson = levels[indexPath.section][indexPath.row]
            cell.textLabel?.text = "\(lesson.number)  \(lesson.title)"
            cell.detailTextLabel?.text = lesson.steps.count == 1 ? "1 photo" : "\(lesson.steps.count) photos"
            cell.imageView?.image = thumbnail(of: lesson.demo)
            cell.accessoryType = progress.isFinished(lesson) ? .checkmark : .disclosureIndicator
        case .guide:
            let situation = self.situation(at: indexPath)
            cell.textLabel?.text = situation.name
            cell.detailTextLabel?.text = situation.setup.summary
            cell.imageView?.image = thumbnail(of: situation.demo)
            cell.accessoryType = .disclosureIndicator
        case .effects:
            cell.textLabel?.text = features[indexPath.section][indexPath.row].name
            cell.detailTextLabel?.text = nil
            cell.accessoryType = .disclosureIndicator
        }
        return cell
    }

    private func situation(at indexPath: IndexPath) -> Situation {
        return Situation.all(in: Situation.Group.allCases[indexPath.section])[indexPath.row]
    }

    /// The last frame of the animated example, small.
    private func thumbnail(of demo: String) -> UIImage? {
        if let cached = thumbnails[demo] { return cached }
        // Not by name: that would keep every large sheet in memory.
        guard let path = Bundle.main.path(forResource: "demo-\(demo)", ofType: "jpg"),
              let sheet = UIImage(contentsOfFile: path)?.cgImage,
              let frame = sheet.cropping(to: CGRect(x: 0, y: sheet.height - sheet.height / 12,
                                                    width: sheet.width, height: sheet.height / 12)) else { return nil }
        let size = CGSize(width: 66, height: 44)
        let small = UIGraphicsImageRenderer(size: size).image { _ in
            let bounds = CGRect(origin: .zero, size: size)
            UIBezierPath(roundedRect: bounds, cornerRadius: 6).addClip()
            UIImage(cgImage: frame).draw(in: bounds)
        }
        thumbnails[demo] = small
        return small
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let page: UIViewController
        switch shown {
        case .lessons:
            page = ManualPageViewController(lesson: levels[indexPath.section][indexPath.row], progress: progress,
                                            darkroom: darkroom, choose: choose)
        case .guide:
            page = ManualPageViewController(situation: situation(at: indexPath), choose: choose)
        case .effects:
            page = ManualPageViewController(feature: features[indexPath.section][indexPath.row])
        }
        navigationController?.pushViewController(page, animated: true)
    }
}
