//
//  ApplicationMenuBuilder.swift
//  Reynard
//
//  Created by Minh Ton on 16/8/26.
//

import UIKit

enum ApplicationMenuBuilder {
    private static func makeKeyCommand(
        title: String,
        action: Selector,
        input: String,
        modifierFlags: UIKeyModifierFlags,
        propertyList: Any? = nil
    ) -> UIKeyCommand {
        if #available(iOS 13.0, *) {
            return UIKeyCommand(
                title: title,
                action: action,
                input: input,
                modifierFlags: modifierFlags,
                propertyList: propertyList
            )
        }
        return UIKeyCommand(
            input: input,
            modifierFlags: modifierFlags,
            action: action,
            discoverabilityTitle: title
        )
    }

    private static let commands: (
        file: [UIKeyCommand], edit: [UIKeyCommand], view: [UIKeyCommand],
        history: [UIKeyCommand], bookmarks: [UIKeyCommand], window: [UIKeyCommand]
    ) = {
        let fileCommands = [
            makeKeyCommand(
                title: NSLocalizedString("New Tab", comment: ""),
                action: #selector(BrowserViewController.newTabKeyCommand(_:)),
                input: "t",
                modifierFlags: .command
            ),
            makeKeyCommand(
                title: NSLocalizedString("New Private Tab", comment: ""),
                action: #selector(BrowserViewController.newPrivateTabKeyCommand(_:)),
                input: "n",
                modifierFlags: [.command, .shift]
            ),
            makeKeyCommand(
                title: NSLocalizedString("Open Location", comment: ""),
                action: #selector(BrowserViewController.focusAddressBarKeyCommand(_:)),
                input: "l",
                modifierFlags: .command
            ),
            makeKeyCommand(
                title: NSLocalizedString("Close Tab", comment: ""),
                action: #selector(BrowserViewController.closeTabKeyCommand(_:)),
                input: "w",
                modifierFlags: .command
            ),
            makeKeyCommand(
                title: NSLocalizedString("Print", comment: ""),
                action: #selector(BrowserViewController.printPageKeyCommand(_:)),
                input: "p",
                modifierFlags: .command
            ),
            makeKeyCommand(
                title: NSLocalizedString("Downloads", comment: ""),
                action: #selector(BrowserViewController.showDownloadsKeyCommand(_:)),
                input: "j",
                modifierFlags: .command
            ),
            makeKeyCommand(
                title: NSLocalizedString("Settings", comment: ""),
                action: #selector(BrowserViewController.showSettingsKeyCommand(_:)),
                input: ",",
                modifierFlags: .command
            ),
        ]
        
        let editCommands = [
            makeKeyCommand(
                title: NSLocalizedString("Find in Page", comment: ""),
                action: #selector(BrowserViewController.findInPageKeyCommand(_:)),
                input: "f",
                modifierFlags: .command
            ),
        ]
        
        let viewCommands = [
            makeKeyCommand(
                title: NSLocalizedString("Reload Page", comment: ""),
                action: #selector(BrowserViewController.reloadPageKeyCommand(_:)),
                input: "r",
                modifierFlags: .command
            ),
            makeKeyCommand(
                title: NSLocalizedString("Show or Hide Reader", comment: ""),
                action: #selector(BrowserViewController.toggleReaderKeyCommand(_:)),
                input: "r",
                modifierFlags: [.command, .shift]
            ),
            makeKeyCommand(
                title: NSLocalizedString("Zoom In", comment: ""),
                action: #selector(BrowserViewController.zoomInKeyCommand(_:)),
                input: "+",
                modifierFlags: .command
            ),
            makeKeyCommand(
                title: NSLocalizedString("Zoom Out", comment: ""),
                action: #selector(BrowserViewController.zoomOutKeyCommand(_:)),
                input: "-",
                modifierFlags: .command
            ),
            makeKeyCommand(
                title: NSLocalizedString("Actual Size", comment: ""),
                action: #selector(BrowserViewController.actualSizeKeyCommand(_:)),
                input: "0",
                modifierFlags: .command
            ),
            makeKeyCommand(
                title: NSLocalizedString("Show Tab Overview", comment: ""),
                action: #selector(BrowserViewController.showTabOverviewKeyCommand(_:)),
                input: "\\",
                modifierFlags: [.command, .shift]
            ),
            makeKeyCommand(
                title: NSLocalizedString("Show or Hide Sidebar", comment: ""),
                action: #selector(BrowserViewController.toggleSidebarKeyCommand(_:)),
                input: "l",
                modifierFlags: [.command, .shift]
            ),
        ]
        
        let historyCommands = [
            makeKeyCommand(
                title: NSLocalizedString("Back", comment: ""),
                action: #selector(BrowserViewController.goBackKeyCommand(_:)),
                input: "[",
                modifierFlags: .command
            ),
            makeKeyCommand(
                title: NSLocalizedString("Forward", comment: ""),
                action: #selector(BrowserViewController.goForwardKeyCommand(_:)),
                input: "]",
                modifierFlags: .command
            ),
            makeKeyCommand(
                title: NSLocalizedString("Show History", comment: ""),
                action: #selector(BrowserViewController.showHistoryKeyCommand(_:)),
                input: "y",
                modifierFlags: .command
            ),
            makeKeyCommand(
                title: NSLocalizedString("Reopen Last Closed Tab", comment: ""),
                action: #selector(BrowserViewController.reopenLastClosedTabKeyCommand(_:)),
                input: "t",
                modifierFlags: [.command, .shift]
            ),
        ]
        
        let bookmarksCommands = [
            makeKeyCommand(
                title: NSLocalizedString("Show Bookmarks", comment: ""),
                action: #selector(BrowserViewController.showBookmarksKeyCommand(_:)),
                input: "o",
                modifierFlags: [.command, .shift]
            ),
            makeKeyCommand(
                title: NSLocalizedString("Add Bookmark", comment: ""),
                action: #selector(BrowserViewController.addBookmarkKeyCommand(_:)),
                input: "d",
                modifierFlags: .command
            ),
            makeKeyCommand(
                title: NSLocalizedString("Edit Bookmarks", comment: ""),
                action: #selector(BrowserViewController.editBookmarksKeyCommand(_:)),
                input: "b",
                modifierFlags: [.alternate, .command]
            ),
        ]
        
        let tabSelectionCommands = (1...9).map { number in
            makeKeyCommand(
                title: String(format: NSLocalizedString("Show Tab %d", comment: ""), number),
                action: #selector(BrowserViewController.selectTabKeyCommand(_:)),
                input: String(number),
                modifierFlags: .command,
                propertyList: NSNumber(value: number)
            )
        }
        
        let tabCyclingCommands = [
            makeKeyCommand(
                title: NSLocalizedString("Previous Tab", comment: ""),
                action: #selector(BrowserViewController.previousTabKeyCommand(_:)),
                input: "\t",
                modifierFlags: [.control, .shift],
                propertyList: "previousTabControl"
            ),
            makeKeyCommand(
                title: NSLocalizedString("Next Tab", comment: ""),
                action: #selector(BrowserViewController.nextTabKeyCommand(_:)),
                input: "\t",
                modifierFlags: .control,
                propertyList: "nextTabControl"
            ),
        ]
        
        if #available(iOS 15.0, *) {
            tabCyclingCommands.forEach { $0.wantsPriorityOverSystemBehavior = true }
        }
        
        let windowCommands = [
            makeKeyCommand(
                title: NSLocalizedString("Previous Tab", comment: ""),
                action: #selector(BrowserViewController.previousTabKeyCommand(_:)),
                input: "[",
                modifierFlags: [.command, .shift]
            ),
            makeKeyCommand(
                title: NSLocalizedString("Next Tab", comment: ""),
                action: #selector(BrowserViewController.nextTabKeyCommand(_:)),
                input: "]",
                modifierFlags: [.command, .shift]
            ),
        ] + tabCyclingCommands + tabSelectionCommands + [
            makeKeyCommand(
                title: NSLocalizedString("Close Other Tabs", comment: ""),
                action: #selector(BrowserViewController.closeOtherTabsKeyCommand(_:)),
                input: "w",
                modifierFlags: [.alternate, .command]
            ),
        ]
        
        return (
            fileCommands, editCommands, viewCommands,
            historyCommands, bookmarksCommands, windowCommands
        )
    }()
    
    static let keyCommands = commands.file + commands.edit + commands.view +
    commands.history + commands.bookmarks + commands.window
    
    @available(iOS 13.0, *)
    static func build(with builder: UIMenuBuilder) {
        guard builder.system == UIMenuSystem.main else {
            return
        }
        
        builder.remove(menu: .preferences)
        builder.remove(menu: .close)
        builder.remove(menu: .find)
        builder.remove(menu: .textSize)
        
        if #available(iOS 15.0, *) {
            builder.remove(menu: .sidebar)
        }
        
        builder.insertChild(UIMenu(title: "", options: .displayInline, children: commands.file), atEndOfMenu: .file)
        builder.insertChild(UIMenu(title: "", options: .displayInline, children: commands.edit), atEndOfMenu: .edit)
        builder.insertChild(UIMenu(title: "", options: .displayInline, children: commands.view), atEndOfMenu: .view)
        
        let historyMenu = UIMenu(
            title: NSLocalizedString("History", comment: ""),
            identifier: UIMenu.Identifier("com.mcpengu1.Reynard.ApplicationMenu.History"),
            children: commands.history
        )
        builder.insertSibling(historyMenu, beforeMenu: .window)
        
        let bookmarksMenu = UIMenu(
            title: NSLocalizedString("Bookmarks", comment: ""),
            identifier: UIMenu.Identifier("com.mcpengu1.Reynard.ApplicationMenu.Bookmarks"),
            children: commands.bookmarks
        )
        builder.insertSibling(bookmarksMenu, afterMenu: historyMenu.identifier)
        
        builder.insertChild(UIMenu(title: "", options: .displayInline, children: commands.window), atEndOfMenu: .window)
    }
}
