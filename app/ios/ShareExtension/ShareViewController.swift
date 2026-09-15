import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
    private let stack = UIStackView()
    private let titleField = UITextField()
    private let noteField = UITextField()
    private let linkButton = UIButton(type: .system)
    private let saveButton = UIButton(type: .system)
    private let status = UILabel()
    private var selectedURL: URL?
    private var candidates: [URL] = []
    private var loaded = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.97, green: 0.98, blue: 0.95, alpha: 1)
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
        stack.axis = .vertical
        stack.spacing = 18
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 28),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -28),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -48)
        ])
        let heading = UILabel()
        heading.text = "담고봄에 담기"
        heading.font = .preferredFont(forTextStyle: .title1)
        heading.adjustsFontForContentSizeCategory = true
        heading.numberOfLines = 0
        stack.addArrangedSubview(heading)
        status.text = "공유한 링크를 확인하고 있어요."
        status.font = .preferredFont(forTextStyle: .subheadline)
        status.adjustsFontForContentSizeCategory = true
        status.numberOfLines = 0
        stack.addArrangedSubview(status)
        linkButton.contentHorizontalAlignment = .leading
        linkButton.titleLabel?.numberOfLines = 3
        linkButton.titleLabel?.lineBreakMode = .byTruncatingMiddle
        linkButton.accessibilityLabel = "저장할 링크 선택"
        linkButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        stack.addArrangedSubview(linkButton)
        for (field, placeholder) in [(titleField, "제목 (선택)"), (noteField, "메모 (선택)")] {
            field.placeholder = placeholder
            field.accessibilityLabel = placeholder
            field.borderStyle = .roundedRect
            field.font = .preferredFont(forTextStyle: .body)
            field.adjustsFontForContentSizeCategory = true
            field.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
            stack.addArrangedSubview(field)
        }
        var config = UIButton.Configuration.filled()
        config.title = "보관함에 담기"
        config.baseBackgroundColor = UIColor(red: 0.21, green: 0.39, blue: 0.30, alpha: 1)
        config.cornerStyle = .large
        saveButton.configuration = config
        saveButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 52).isActive = true
        saveButton.isEnabled = false
        saveButton.addTarget(self, action: #selector(save), for: .touchUpInside)
        stack.addArrangedSubview(saveButton)
        let cancel = UIButton(type: .system)
        cancel.setTitle("닫기", for: .normal)
        cancel.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        cancel.addTarget(self, action: #selector(close), for: .touchUpInside)
        stack.addArrangedSubview(cancel)
        loadLinks()
    }

    private func loadLinks() {
        guard !loaded else { return }
        loaded = true
        let group = DispatchGroup()
        for item in extensionContext?.inputItems as? [NSExtensionItem] ?? [] {
            if titleField.text?.isEmpty ?? true { titleField.text = item.attributedTitle?.string }
            for provider in item.attachments ?? [] {
                let type: String
                if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) { type = UTType.url.identifier }
                else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) { type = UTType.plainText.identifier }
                else { continue }
                group.enter()
                provider.loadItem(forTypeIdentifier: type, options: nil) { [weak self] value, _ in
                    var urls: [URL] = []
                    if let url = value as? URL, ShareInbox.validURL(url.absoluteString) != nil {
                        urls = [url]
                    } else if let text = value as? String {
                        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
                        urls = (detector?.matches(in: text, range: NSRange(text.startIndex..., in: text)) ?? [])
                            .compactMap { $0.url }.filter { ShareInbox.validURL($0.absoluteString) != nil }
                    }
                    DispatchQueue.main.async {
                        self?.candidates.append(contentsOf: urls)
                        group.leave()
                    }
                }
            }
        }
        group.notify(queue: .main) { [weak self] in self?.showLinks() }
    }

    private func showLinks() {
        var seen = Set<String>()
        candidates = candidates.filter { seen.insert($0.absoluteString).inserted }
        guard !candidates.isEmpty else {
            status.text = "저장할 웹 링크를 찾지 못했어요. Safari나 YouTube의 공유 버튼에서 다시 시도해 주세요."
            return
        }
        if candidates.count == 1 { choose(candidates[0]) }
        else {
            status.text = "링크가 여러 개예요. 저장할 링크 하나를 선택해 주세요."
            linkButton.setTitle("링크 선택 (\(candidates.count)개)", for: .normal)
            linkButton.menu = UIMenu(children: candidates.map { url in
                UIAction(title: url.absoluteString) { [weak self] _ in self?.choose(url) }
            })
            linkButton.showsMenuAsPrimaryAction = true
        }
    }

    private func choose(_ url: URL) {
        selectedURL = url
        linkButton.setTitle(url.absoluteString, for: .normal)
        status.text = "이 기기에 먼저 저장해요. 앱을 열면 보관함에서 확인할 수 있어요. AI 요약은 자동으로 시작하지 않아요."
        saveButton.isEnabled = true
    }

    @objc private func save() {
        guard let url = selectedURL else { return }
        let title = titleField.text ?? "", note = noteField.text ?? ""
        guard title.count <= 200, note.count <= 1000 else {
            status.text = "제목은 200자, 메모는 1,000자 이내로 입력해 주세요."
            return
        }
        saveButton.isEnabled = false
        do {
            try ShareInbox.save(url: url, title: title, note: note)
            status.text = "기기에 저장했어요."
            extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
        } catch {
            status.text = "저장하지 못했어요. 앱의 App Group 설정과 기기 저장 공간을 확인하고 다시 시도해 주세요."
            saveButton.isEnabled = true
        }
    }
    @objc private func close() { extensionContext?.completeRequest(returningItems: nil, completionHandler: nil) }
}
