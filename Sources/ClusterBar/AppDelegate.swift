import AppKit
import Logging

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusController: StatusItemController?
    private let logger = Logger(label: "com.clusterbar.app")

    func applicationDidFinishLaunching(_ notification: Notification) {
        logger.info("ClusterBar starting")
        
        // Hide dock icon - menu bar only app
        NSApp.setActivationPolicy(.accessory)
        
        // Create the status bar controller
        statusController = StatusItemController()
    }

    func applicationWillTerminate(_ notification: Notification) {
        logger.info("ClusterBar terminating")
    }
}
