//
//  SidebarMenuViewController.swift
//  Reynard
//
//  Created by Minh Ton on 11/6/26.
//

final class SidebarMenuViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UINavigationControllerDelegate {
    private enum UX {
        static let topContentInset: CGFloat = 32
        static let legacyItemHeight: CGFloat = 48
        static let sidebarButtonSize: CGFloat = 30
    }
    
    private let mainSection = "main"
    private let cellReuseIdentifier = "SidebarActionCell"
    private let childSidebarButtonTag = 9101
    private(set) var shownSection: LibrarySection?
    private var diffableDataSourceStorage: AnyObject?
    weak var sidebarController: SidebarViewController?

    private var resolvedSidebarController: SidebarViewController? {
        return sidebarController ?? (splitViewController as? SidebarViewController)
    }

    @available(iOS 14.0, *)
    private var dataSource: UICollectionViewDiffableDataSource<String, LibrarySection>? {
        get { diffableDataSourceStorage as? UICollectionViewDiffableDataSource<String, LibrarySection> }
        set { diffableDataSourceStorage = newValue }
    }
    
    private lazy var sidebarButton: UIButton = {
        let button = ToolbarButton(buttonType: .sidebar, target: self, action: #selector(collapseFromRoot))
        button.frame = CGRect(x: 0, y: 0, width: UX.sidebarButtonSize, height: UX.sidebarButtonSize)
        button.tintColor = .label
        button.widthAnchor.constraint(equalToConstant: UX.sidebarButtonSize).isActive = true
        button.heightAnchor.constraint(equalToConstant: UX.sidebarButtonSize).isActive = true
        return button
    }()
    
    private lazy var collectionView: UICollectionView = {
        let layout: UICollectionViewLayout
        if reynardIsAtLeastIOS(14) {
            var configuration = UICollectionLayoutListConfiguration(appearance: .sidebar)
            configuration.backgroundColor = .systemGray6
            layout = UICollectionViewCompositionalLayout.list(using: configuration)
        } else {
            let flowLayout = UICollectionViewFlowLayout()
            flowLayout.minimumLineSpacing = 0
            flowLayout.sectionInset = .zero
            layout = flowLayout
        }
        
        let view = UICollectionView(frame: .zero, collectionViewLayout: layout)
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = .systemGray6
        view.delegate = self
        if reynardIsAtLeastIOS(14) {
            view.selectionFollowsFocus = false
        }
        return view
    }()
    
    // MARK: - Lifecycle
    
    init() {
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        navigationController?.delegate = self
        configureAppearance()
        configureCollectionView()
        configureDataSource()
        applySnapshot()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.delegate = self
        navigationController?.setNavigationBarHidden(false, animated: animated)
        refreshSidebarButton()
    }
    
    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        refreshSidebarButton()
    }
    
    // MARK: - UINavigationControllerDelegate
    
    func navigationController(_ navigationController: UINavigationController, willShow viewController: UIViewController, animated: Bool) {
        refreshSidebarButton(for: viewController)
    }
    
    func navigationController(_ navigationController: UINavigationController, didShow viewController: UIViewController, animated: Bool) {
        if viewController === self {
            shownSection = nil
        }
        refreshSidebarButton(for: viewController)
    }
    
    // MARK: - UICollectionViewDataSource & UICollectionViewDelegate

    func numberOfSections(in collectionView: UICollectionView) -> Int {
        return 1
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return LibrarySection.allCases.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: cellReuseIdentifier, for: indexPath)
        if let sidebarCell = cell as? SidebarActionCell, indexPath.item < LibrarySection.allCases.count {
            let item = LibrarySection.allCases[indexPath.item]
            sidebarCell.configure(title: item.title, symbolName: item.symbolName)
        }
        return cell
    }
    
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let section: LibrarySection?
        if reynardIsAtLeastIOS(14), let dataSource {
            section = dataSource.itemIdentifier(for: indexPath)
        } else {
            section = indexPath.item < LibrarySection.allCases.count ? LibrarySection.allCases[indexPath.item] : nil
        }
        guard let section else {
            return
        }
        
        showSection(section, animated: true)
    }
    
    func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        sizeForItemAt indexPath: IndexPath
    ) -> CGSize {
        return CGSize(width: collectionView.bounds.width, height: UX.legacyItemHeight)
    }
    
    // MARK: - Sections
    
    func showSection(
        _ section: LibrarySection,
        animated: Bool,
        startsEditingBookmarks: Bool = false
    ) {
        loadViewIfNeeded()
        shownSection = section
        
        let indexPath: IndexPath?
        if reynardIsAtLeastIOS(14), let dataSource {
            indexPath = dataSource.indexPath(for: section)
        } else if let idx = LibrarySection.allCases.firstIndex(of: section) {
            indexPath = IndexPath(item: idx, section: 0)
        } else {
            indexPath = nil
        }
        if let indexPath {
            collectionView.selectItem(at: indexPath, animated: false, scrollPosition: [])
        }
        
        let viewController = makeSectionViewController(
            for: section,
            startsEditingBookmarks: startsEditingBookmarks
        )
        navigationController?.delegate = self
        navigationController?.setViewControllers([self, viewController], animated: animated)
        refreshSidebarButton(for: viewController)
        if let indexPath {
            collectionView.deselectItem(at: indexPath, animated: animated)
        }
    }
    
    private func makeSectionViewController(
        for section: LibrarySection,
        startsEditingBookmarks: Bool
    ) -> UIViewController {
        let contentViewController: UIViewController
        
        switch section {
        case .bookmarks:
            contentViewController = BookmarksViewController(startsEditing: startsEditingBookmarks)
        case .history:
            contentViewController = HistoryViewController()
        case .downloads:
            contentViewController = DownloadsViewController()
        case .settings:
            contentViewController = SettingsViewController()
        }
        
        return SidebarDetailViewController(
            title: section.title,
            contentViewController: contentViewController
        )
    }
    
    // MARK: - Navigation Items
    
    func refreshSidebarButton() {
        let viewController = navigationController?.topViewController ?? self
        refreshSidebarButton(for: viewController)
    }
    
    private func refreshSidebarButton(for viewController: UIViewController) {
        let showChromeSidebarButton = resolvedSidebarController?.showChromeSidebarButton == true
        if viewController === self {
            if showChromeSidebarButton {
                navigationItem.leftBarButtonItem = nil
                navigationItem.leftBarButtonItems = nil
            } else if !reynardIsAtLeastIOS(14) {
                navigationItem.leftBarButtonItems = nil
                navigationItem.leftBarButtonItem = makeLegacySidebarBarButtonItem()
            } else {
                configureSidebarButton(sidebarButton)
                navigationItem.leftBarButtonItem = nil
                navigationItem.leftBarButtonItems = standaloneSidebarButtonItems(for: sidebarButton)
            }
            navigationItem.rightBarButtonItem = nil
            return
        }
        
        guard !showChromeSidebarButton else {
            removeSidebarButton(from: viewController.navigationItem)
            return
        }
        
        let item: UIBarButtonItem
        if !reynardIsAtLeastIOS(14) {
            item = makeLegacySidebarBarButtonItem()
        } else {
            let button = makeSidebarButton(action: #selector(collapseFromChild(_:)))
            configureSidebarButton(button)
            item = UIBarButtonItem(customView: button)
            item.tag = childSidebarButtonTag
        }
        viewController.navigationItem.rightBarButtonItems = rightBarButtonItemsExcludingSidebarButton(
            from: viewController.navigationItem
        ) + [item]
    }
    
    private func makeLegacySidebarBarButtonItem() -> UIBarButtonItem {
        let image = UIImage.reynardSymbol(
            named: "reynard.sidebar.left",
            pointSize: 20,
            weight: .regular
        )
        let item = UIBarButtonItem(
            image: image,
            style: .plain,
            target: self,
            action: #selector(collapseFromRoot)
        )
        item.tintColor = .label
        item.accessibilityLabel = NSLocalizedString("Hide Sidebar", comment: "")
        item.tag = childSidebarButtonTag
        return item
    }
    
    private func makeSidebarButton(action: Selector) -> UIButton {
        let button = ToolbarButton(buttonType: .sidebar, target: self, action: action)
        button.frame = CGRect(x: 0, y: 0, width: UX.sidebarButtonSize, height: UX.sidebarButtonSize)
        button.tintColor = .label
        button.widthAnchor.constraint(equalToConstant: UX.sidebarButtonSize).isActive = true
        button.heightAnchor.constraint(equalToConstant: UX.sidebarButtonSize).isActive = true
        return button
    }
    
    private func standaloneSidebarButtonItems(for button: UIButton) -> [UIBarButtonItem] {
        let item = UIBarButtonItem(customView: button)
        let leadingSpace = standaloneSidebarButtonLeadingSpace
        guard leadingSpace > 0 else {
            return [item]
        }
        
        let spacer = UIBarButtonItem(barButtonSystemItem: .fixedSpace, target: nil, action: nil)
        spacer.width = leadingSpace
        return [spacer, item]
    }
    
    private func configureSidebarButton(_ button: UIButton) {
        let image = splitViewController?.displayModeButtonItem.image
            ?? UIImage.reynardSymbol(named: "reynard.sidebar.left", pointSize: 20, weight: .regular)
        button.setImage(image, for: .normal)
        button.tintColor = .label
        button.accessibilityLabel = splitViewController?.displayModeButtonItem.accessibilityLabel
            ?? NSLocalizedString("Hide Sidebar", comment: "")
    }
    
    private var standaloneSidebarButtonLeadingSpace: CGFloat {
        if reynardIsAtLeastIOS(26) {
            let layoutInsets = view.directionalEdgeInsets(for: .safeArea(cornerAdaptation: .horizontal))
            let safeAreaLeadingInset = view.effectiveUserInterfaceLayoutDirection == .rightToLeft
            ? view.safeAreaInsets.right
            : view.safeAreaInsets.left
            return max(0, layoutInsets.leading - safeAreaLeadingInset)
        }
        
        return 0
    }
    
    private func rightBarButtonItemsExcludingSidebarButton(from navigationItem: UINavigationItem) -> [UIBarButtonItem] {
        return navigationItem.rightBarButtonItems?.filter { $0.tag != childSidebarButtonTag } ?? []
    }
    
    private func removeSidebarButton(from navigationItem: UINavigationItem) {
        let remainingItems = rightBarButtonItemsExcludingSidebarButton(from: navigationItem)
        navigationItem.rightBarButtonItems = remainingItems.isEmpty ? nil : remainingItems
    }
    
    // MARK: - Actions
    
    @objc private func collapseFromRoot() {
        resolvedSidebarController?.setVisible(false)
    }
    
    @objc private func collapseFromChild(_ sender: UIButton) {
        resolvedSidebarController?.collapse(from: sender)
    }
    
    // MARK: - View Setup
    
    private func configureAppearance() {
        view.backgroundColor = .systemGray6
    }
    
    private func configureCollectionView() {
        let topInset: CGFloat = reynardIsAtLeastIOS(13) ? UX.topContentInset : 8
        collectionView.contentInset.top = topInset
        collectionView.verticalScrollIndicatorInsets.top = topInset
        collectionView.register(SidebarActionCell.self, forCellWithReuseIdentifier: cellReuseIdentifier)
        view.addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }
    
    private func configureDataSource() {
        if reynardIsAtLeastIOS(14) {
            let cellRegistration = UICollectionView.CellRegistration<UICollectionViewListCell, LibrarySection> { cell, _, section in
                var content = cell.defaultContentConfiguration()
                content.text = section.title
                content.image = UIImage(named: section.symbolName)
                content.imageProperties.tintColor = .label
                cell.contentConfiguration = content
                cell.accessories = []
            }
            
            dataSource = UICollectionViewDiffableDataSource<String, LibrarySection>(collectionView: collectionView) { collectionView, indexPath, item in
                collectionView.dequeueConfiguredReusableCell(using: cellRegistration, for: indexPath, item: item)
            }
            return
        }
        
        collectionView.dataSource = self
    }
    
    private func applySnapshot() {
        if reynardIsAtLeastIOS(14), let dataSource {
            var snapshot = NSDiffableDataSourceSnapshot<String, LibrarySection>()
            snapshot.appendSections([mainSection])
            snapshot.appendItems(LibrarySection.allCases, toSection: mainSection)
            dataSource.apply(snapshot, animatingDifferences: false)
        } else {
            collectionView.reloadData()
        }
    }
}
