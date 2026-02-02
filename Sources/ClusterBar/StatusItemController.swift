import AppKit
import ClusterBarCore
import Logging
import SwiftUI

@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let kubeManager: KubeConfigManager
    private let healthChecker: ClusterHealthChecker
    private let settings: SettingsStore
    private let logger = Logger(label: "com.clusterbar.status")
    private var menu: NSMenu?
    
    // Resources cache for all contexts
    private var resourcesCache: [String: ClusterResources] = [:]
    private var isRefreshing = false
    
    // Auto-refresh timer
    private var refreshTimer: Timer?
    private var lastRefresh: Date?
    
    // Background fetch task
    private var backgroundFetchTask: Task<Void, Never>?

    override init() {
        self.kubeManager = KubeConfigManager()
        self.healthChecker = ClusterHealthChecker()
        self.settings = SettingsStore.shared
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        super.init()
        
        setupStatusItem()
        updateTitle()
        setupRefreshTimer()
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshIntervalChanged),
            name: .refreshIntervalChanged,
            object: nil
        )
        
        startBackgroundFetch()
    }

    private func setupStatusItem() {
        guard let button = statusItem.button else { return }
        
        let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        if let image = NSImage(systemSymbolName: "cube.transparent", accessibilityDescription: "Kubernetes")?
            .withSymbolConfiguration(config) {
            image.isTemplate = true
            button.image = image
        }
        
        let menu = NSMenu()
        menu.delegate = self
        self.menu = menu
        statusItem.menu = menu
    }

    private func updateTitle() {
        guard let button = statusItem.button else { return }
        
        if let context = kubeManager.currentContext {
            let displayName = abbreviateContextName(context)
            button.title = " \(displayName)"
        } else {
            button.title = ""
        }
    }

    private func abbreviateContextName(_ name: String) -> String {
        if name.count > 14 {
            return String(name.prefix(12)) + "…"
        }
        return name
    }
    
    // MARK: - Background Fetch
    
    private func startBackgroundFetch() {
        backgroundFetchTask?.cancel()
        isRefreshing = true
        
        backgroundFetchTask = Task {
            await fetchAllContextsResources()
            await MainActor.run {
                self.isRefreshing = false
            }
        }
    }
    
    private func fetchAllContextsResources() async {
        let contexts = kubeManager.fetchContexts()
        logger.info("Starting background fetch for \(contexts.count) contexts")
        
        for context in contexts {
            guard !Task.isCancelled else { break }
            
            let resources = await healthChecker.checkHealth(context: context.name)
            await MainActor.run {
                self.resourcesCache[context.name] = resources
            }
        }
        
        await MainActor.run {
            self.lastRefresh = Date()
        }
        logger.info("Background fetch completed")
    }
    
    // MARK: - Auto Refresh
    
    private func setupRefreshTimer() {
        refreshTimer?.invalidate()
        refreshTimer = nil
        
        guard let interval = settings.refreshInterval.timeInterval else { return }
        
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.startBackgroundFetch()
            }
        }
    }
    
    @objc private func refreshIntervalChanged() {
        setupRefreshTimer()
    }

    // MARK: - NSMenuDelegate

    func menuWillOpen(_ menu: NSMenu) {
        refreshMenu()
    }

    private func refreshMenu() {
        guard let menu = self.menu else { return }
        
        menu.removeAllItems()
        
        // Header
        addHeader(to: menu)
        
        let contexts = kubeManager.fetchContexts()
        let currentContext = kubeManager.currentContext
        
        if contexts.isEmpty {
            let emptyItem = NSMenuItem(title: "No clusters found", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
        } else {
            // Context items
            for context in contexts {
                let isCurrent = context.name == currentContext
                let resources = resourcesCache[context.name]
                
                // Main context item
                let item = createContextMenuItem(context: context, isCurrent: isCurrent, resources: resources)
                menu.addItem(item)
            }
        }
        
        // Actions
        addActionsSection(to: menu)
    }
    
    private func addHeader(to menu: NSMenu) {
        // Title
        let titleItem = NSMenuItem(title: "Kubernetes Clusters", action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        
        // Style the title
        let titleAttr = NSMutableAttributedString(string: "Kubernetes Clusters")
        titleAttr.addAttributes([
            .font: NSFont.systemFont(ofSize: 11, weight: .semibold),
            .foregroundColor: NSColor.secondaryLabelColor
        ], range: NSRange(location: 0, length: titleAttr.length))
        titleItem.attributedTitle = titleAttr
        menu.addItem(titleItem)
        
        // Status line
        var statusText = ""
        if isRefreshing {
            statusText = "Syncing..."
        } else if let lastRefresh = lastRefresh {
            let formatter = RelativeDateTimeFormatter()
            formatter.unitsStyle = .abbreviated
            statusText = "Updated \(formatter.localizedString(for: lastRefresh, relativeTo: Date()))"
        }
        
        if !statusText.isEmpty {
            let statusItem = NSMenuItem(title: statusText, action: nil, keyEquivalent: "")
            statusItem.isEnabled = false
            let statusAttr = NSAttributedString(string: statusText, attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 10, weight: .regular),
                .foregroundColor: NSColor.tertiaryLabelColor
            ])
            statusItem.attributedTitle = statusAttr
            menu.addItem(statusItem)
        }
        
        menu.addItem(.separator())
    }
    
    private func createContextMenuItem(context: KubeContext, isCurrent: Bool, resources: ClusterResources?) -> NSMenuItem {
        let item = NSMenuItem()
        item.target = self
        item.action = #selector(switchContext(_:))
        item.representedObject = context.name
        
        // Build the title
        let title = NSMutableAttributedString()
        
        // Context name
        let nameFont = isCurrent ? NSFont.systemFont(ofSize: 13, weight: .semibold) : NSFont.systemFont(ofSize: 13)
        title.append(NSAttributedString(string: context.name, attributes: [
            .font: nameFont,
            .foregroundColor: NSColor.labelColor
        ]))
        
        // Namespace
        if let namespace = context.namespace, !namespace.isEmpty {
            title.append(NSAttributedString(string: "  ", attributes: [:]))
            title.append(NSAttributedString(string: "[\(namespace)]", attributes: [
                .font: NSFont.systemFont(ofSize: 11),
                .foregroundColor: NSColor.secondaryLabelColor
            ]))
        }
        
        // Resources summary
        if let resources = resources {
            title.append(NSAttributedString(string: "\n", attributes: [:]))
            title.append(createResourcesSummary(resources: resources))
        } else if isRefreshing {
            title.append(NSAttributedString(string: "\n", attributes: [:]))
            title.append(NSAttributedString(string: "Loading...", attributes: [
                .font: NSFont.systemFont(ofSize: 10),
                .foregroundColor: NSColor.tertiaryLabelColor
            ]))
        }
        
        item.attributedTitle = title
        
        if isCurrent {
            item.state = .on
        }
        
        // Status indicator icon
        if let resources = resources {
            let hasIssues = resources.hasIssues
            let symbolName = hasIssues ? "exclamationmark.circle.fill" : "checkmark.circle.fill"
            let color = hasIssues ? NSColor.systemOrange : NSColor.systemGreen
            
            if let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) {
                let config = NSImage.SymbolConfiguration(pointSize: 12, weight: .medium)
                if let configured = image.withSymbolConfiguration(config) {
                    let coloredImage = configured.copy() as! NSImage
                    coloredImage.isTemplate = false
                    item.image = coloredImage.tinted(with: color)
                }
            }
        }
        
        return item
    }
    
    private func createResourcesSummary(resources: ClusterResources) -> NSAttributedString {
        let summary = NSMutableAttributedString()
        
        var parts: [String] = []
        
        // Nodes
        if let nodes = resources.nodes {
            let icon = nodes.notReady > 0 ? "⚠" : "✓"
            parts.append("\(icon) \(nodes.ready)/\(nodes.total) nodes")
        }
        
        // Pods
        if let pods = resources.pods {
            var podStr = "\(pods.running) pods"
            if pods.failed > 0 {
                podStr += " (\(pods.failed) failed)"
            } else if pods.pending > 0 {
                podStr += " (\(pods.pending) pending)"
            }
            parts.append(podStr)
        }
        
        // Deployments
        if let deployments = resources.deployments {
            let icon = deployments.unavailable > 0 ? "⚠" : "✓"
            parts.append("\(icon) \(deployments.available)/\(deployments.total) deploy")
        }
        
        let text = parts.joined(separator: "  •  ")
        
        summary.append(NSAttributedString(string: text, attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: NSColor.secondaryLabelColor
        ]))
        
        return summary
    }
    
    private func addActionsSection(to menu: NSMenu) {
        menu.addItem(.separator())
        
        // Refresh interval submenu
        let refreshIntervalItem = NSMenuItem(title: "Refresh Interval", action: nil, keyEquivalent: "")
        if let image = NSImage(systemSymbolName: "clock.arrow.circlepath", accessibilityDescription: nil) {
            image.isTemplate = true
            refreshIntervalItem.image = image
        }
        refreshIntervalItem.submenu = makeRefreshIntervalSubmenu()
        menu.addItem(refreshIntervalItem)
        
        menu.addItem(.separator())
        
        // Refresh now
        let refreshTitle = isRefreshing ? "Syncing..." : "Refresh Now"
        let refreshItem = NSMenuItem(title: refreshTitle, action: isRefreshing ? nil : #selector(refreshContexts), keyEquivalent: "r")
        refreshItem.target = self
        if let image = NSImage(systemSymbolName: "arrow.clockwise", accessibilityDescription: nil) {
            image.isTemplate = true
            refreshItem.image = image
        }
        menu.addItem(refreshItem)
        
        // Settings
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        if let image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil) {
            image.isTemplate = true
            settingsItem.image = image
        }
        menu.addItem(settingsItem)
        
        menu.addItem(.separator())
        
        // Quit
        let quitItem = NSMenuItem(title: "Quit ClusterBar", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }
    
    private func makeRefreshIntervalSubmenu() -> NSMenu {
        let submenu = NSMenu(title: "Refresh Interval")
        
        for interval in RefreshInterval.allCases {
            let item = NSMenuItem(
                title: interval.displayName,
                action: #selector(setRefreshInterval(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = interval
            item.state = settings.refreshInterval == interval ? .on : .off
            submenu.addItem(item)
        }
        
        return submenu
    }

    // MARK: - Actions

    @objc private func switchContext(_ sender: NSMenuItem) {
        guard let contextName = sender.representedObject as? String else { return }
        
        logger.info("Switching to context: \(contextName)")
        
        if kubeManager.switchContext(to: contextName) {
            updateTitle()
            menu?.cancelTracking()
            logger.info("Successfully switched to context: \(contextName)")
        } else {
            logger.error("Failed to switch to context: \(contextName)")
            showAlert(title: "Error", message: "Failed to switch to context: \(contextName)")
        }
    }

    @objc private func refreshContexts() {
        kubeManager.refresh()
        startBackgroundFetch()
    }
    
    @objc private func setRefreshInterval(_ sender: NSMenuItem) {
        guard let interval = sender.representedObject as? RefreshInterval else { return }
        settings.refreshInterval = interval
    }

    @objc private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        if #available(macOS 14.0, *) {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        } else {
            NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    private func showAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}

// MARK: - NSImage Extension

extension NSImage {
    func tinted(with color: NSColor) -> NSImage {
        let image = self.copy() as! NSImage
        image.lockFocus()
        color.set()
        let rect = NSRect(origin: .zero, size: image.size)
        rect.fill(using: .sourceAtop)
        image.unlockFocus()
        return image
    }
}
