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
        navigationBar.isTranslucent = false
        navigationBar.barTintColor = Paper.sheet
        navigationBar.tintColor = Paper.orange
        let title: [NSAttributedString.Key: Any] = [.font: Paper.text(17, bold: true), .foregroundColor: Paper.ink]
        navigationBar.titleTextAttributes = title
        if #available(iOS 13.0, *) {
            let look = UINavigationBarAppearance()
            look.configureWithOpaqueBackground()
            look.backgroundColor = Paper.sheet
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

/// The table of contents: lessons by level, and the field guide.
final class LearnViewController: UITableViewController {

    private let progress: LearnProgress
    private let darkroom: Darkroom
    private let choose: (ManualChoice) -> Void
    private let part = UISegmentedControl(items: ["Lessons", "Field guide"])
    private let levels = Lesson.Level.allCases.map { level in Lesson.all.filter { $0.level == level } }

    private var showsLessons: Bool { return part.selectedSegmentIndex == 0 }

    init(progress: LearnProgress, darkroom: Darkroom, choose: @escaping (ManualChoice) -> Void) {
        self.progress = progress
        self.darkroom = darkroom
        self.choose = choose
        super.init(style: .grouped)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        part.selectedSegmentIndex = 0
        part.tintColor = Paper.orange
        if #available(iOS 13.0, *) { part.overrideUserInterfaceStyle = .light }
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

    override func numberOfSections(in tableView: UITableView) -> Int { return showsLessons ? levels.count : 1 }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return showsLessons ? levels[section].count : Situation.all.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard showsLessons else { return "I am at …" }
        let done = levels[section].filter(progress.isFinished).count
        return "\(section + 1). \(levels[section][0].level.title)   \(done) of \(levels[section].count)"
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
        cell.tintColor = Paper.orange
        cell.textLabel?.font = Paper.text(17, bold: true)
        cell.textLabel?.textColor = Paper.ink
        cell.detailTextLabel?.font = Paper.text(13)
        cell.detailTextLabel?.textColor = Paper.pencil
        cell.detailTextLabel?.numberOfLines = 2
        if showsLessons {
            let lesson = levels[indexPath.section][indexPath.row]
            cell.textLabel?.text = "\(lesson.number)  \(lesson.title)"
            cell.detailTextLabel?.text = lesson.steps.count == 1 ? "1 photo" : "\(lesson.steps.count) photos"
            cell.accessoryType = progress.isFinished(lesson) ? .checkmark : .disclosureIndicator
        } else {
            let situation = Situation.all[indexPath.row]
            cell.textLabel?.text = situation.name
            cell.detailTextLabel?.text = situation.setup.summary
            cell.accessoryType = .disclosureIndicator
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let page = showsLessons
            ? ManualPageViewController(lesson: levels[indexPath.section][indexPath.row], progress: progress,
                                       darkroom: darkroom, choose: choose)
            : ManualPageViewController(situation: Situation.all[indexPath.row], choose: choose)
        navigationController?.pushViewController(page, animated: true)
    }
}
