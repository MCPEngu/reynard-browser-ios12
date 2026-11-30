//
//  BrowserViewController+Thumbnails.swift
//  Reynard
//
//  Created by Minh Ton on 22/11/26.
//

import UIKit

extension BrowserViewController {
    // MARK: - Tab Thumbnails
    
    @discardableResult
    func captureThumbnail(for tab: Tab?) -> UIImage? {
        guard let tab else {
            return nil
        }
        
        let thumbnail = homepageOverlayCoordinator.isHomepageTab(tab)
        ? homepageOverlayCoordinator.makeThumbnail(for: tab)
        : makeWebThumbnail(for: tab)
        guard let thumbnail else {
            return nil
        }
        
        tabManager.updateThumbnail(thumbnail, for: tab)
        return thumbnail
    }
    
    func storedContentPreview(from tab: Tab) -> UIImage? {
        guard homepageOverlayCoordinator.isHomepageTab(tab) else {
            return nil
        }
        
        return tab.thumbnail
    }
    
    private static var lastLegacyHistoryCapture: (tabID: UUID, url: String, timestamp: TimeInterval)?

    func captureHistoryThumbnail(isPreparedForNavigation: Bool = false) {
        guard let tab = tabManager.selectedTab,
              let url = tab.url else {
            return
        }

        if !reynardIsAtLeastIOS(13) {
            let now = ProcessInfo.processInfo.systemUptime
            if let last = Self.lastLegacyHistoryCapture,
               last.tabID == tab.id,
               last.url == url,
               now - last.timestamp < 2.0 {
                return
            }
            Self.lastLegacyHistoryCapture = (tab.id, url, now)
        }

        guard let thumbnail = makeWebThumbnail(for: tab) else {
            return
        }
        
        tabManager.updateThumbnail(thumbnail, for: tab)
        tabManager.updateHistoryThumbnail(
            thumbnail,
            for: tab,
            url: url,
            isPreparedForNavigation: isPreparedForNavigation
        )
    }
    
    private func makeWebThumbnail(for tab: Tab) -> UIImage? {
        guard tabManager.selectedTab === tab,
              !contentView.isHidden,
              contentView.isDisplaying(session: tab.session) else {
            return nil
        }
        
        return contentView.makeWebThumbnail()
    }
}
