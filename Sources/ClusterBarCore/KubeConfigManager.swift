import Foundation
import Logging

/// Represents a Kubernetes context
public struct KubeContext: Equatable, Hashable, Sendable {
    public let name: String
    public let cluster: String
    public let authInfo: String
    public let namespace: String?
    
    public init(name: String, cluster: String, authInfo: String, namespace: String?) {
        self.name = name
        self.cluster = cluster
        self.authInfo = authInfo
        self.namespace = namespace
    }
}

/// Parser for kubectl output - separated for testability
public enum KubeConfigParser {
    /// Parse a single line from `kubectl config get-contexts --no-headers`
    /// Format: CURRENT   NAME        CLUSTER     AUTHINFO           NAMESPACE
    /// Returns (context, isCurrent) tuple
    public static func parseContextLine(_ line: String) -> (context: KubeContext, isCurrent: Bool)? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        
        // The line format is: [*] NAME CLUSTER AUTHINFO [NAMESPACE]
        // * indicates current context, may be empty (spaces)
        var components = trimmed.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        
        // Check if first component is the current marker
        let isCurrent = components.first == "*"
        if isCurrent {
            components.removeFirst()
        }
        
        guard components.count >= 3 else {
            return nil
        }
        
        let name = components[0]
        let cluster = components[1]
        let authInfo = components[2]
        let namespace = components.count > 3 ? components[3] : nil
        
        let context = KubeContext(
            name: name,
            cluster: cluster,
            authInfo: authInfo,
            namespace: namespace
        )
        
        return (context, isCurrent)
    }
    
    /// Parse multiple lines from kubectl get-contexts output
    public static func parseContextsOutput(_ output: String) -> (contexts: [KubeContext], currentContext: String?) {
        var contexts: [KubeContext] = []
        var currentContext: String?
        
        let lines = output.components(separatedBy: .newlines)
        
        for line in lines {
            if let (context, isCurrent) = parseContextLine(line) {
                contexts.append(context)
                if isCurrent {
                    currentContext = context.name
                }
            }
        }
        
        return (contexts, currentContext)
    }
}

/// Protocol for kubectl command execution - allows mocking in tests
public protocol KubectlExecutor {
    func execute(_ arguments: [String]) -> String?
}

/// Default executor that runs real kubectl commands
public final class RealKubectlExecutor: KubectlExecutor {
    private let logger = Logger(label: "com.clusterbar.kubectl")
    
    public init() {}
    
    public func execute(_ arguments: [String]) -> String? {
        let process = Process()
        let pipe = Pipe()
        
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["kubectl"] + arguments
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        
        do {
            try process.run()
            process.waitUntilExit()
            
            if process.terminationStatus == 0 {
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                return String(data: data, encoding: .utf8)
            } else {
                logger.debug("kubectl command failed with status: \(process.terminationStatus)")
                return nil
            }
        } catch {
            logger.error("Failed to run kubectl: \(error.localizedDescription)")
            return nil
        }
    }
}

/// Manages kubectl configuration and context switching
public final class KubeConfigManager {
    private let logger = Logger(label: "com.clusterbar.kube")
    private let executor: KubectlExecutor
    
    private var cachedContexts: [KubeContext] = []
    private var cachedCurrentContext: String?
    
    public var currentContext: String? {
        cachedCurrentContext
    }
    
    public var contexts: [KubeContext] {
        cachedContexts
    }
    
    public init(executor: KubectlExecutor = RealKubectlExecutor()) {
        self.executor = executor
        refresh()
    }
    
    /// Refresh the cached contexts and current context
    public func refresh() {
        cachedCurrentContext = fetchCurrentContext()
        cachedContexts = fetchContexts()
    }
    
    /// Fetch all available kubectl contexts
    @discardableResult
    public func fetchContexts() -> [KubeContext] {
        guard let output = executor.execute(["config", "get-contexts", "--no-headers"]) else {
            logger.warning("Failed to fetch kubectl contexts")
            return []
        }
        
        let (contexts, current) = KubeConfigParser.parseContextsOutput(output)
        cachedContexts = contexts
        
        if let current = current {
            cachedCurrentContext = current
        }
        
        logger.debug("Fetched \(contexts.count) contexts")
        return contexts
    }
    
    /// Fetch the current kubectl context
    private func fetchCurrentContext() -> String? {
        let output = executor.execute(["config", "current-context"])
        return output?.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// Switch to a different kubectl context
    /// - Parameter contextName: The name of the context to switch to
    /// - Returns: true if successful, false otherwise
    public func switchContext(to contextName: String) -> Bool {
        let output = executor.execute(["config", "use-context", contextName])
        if output != nil {
            cachedCurrentContext = contextName
            logger.info("Switched to context: \(contextName)")
            return true
        }
        logger.error("Failed to switch to context: \(contextName)")
        return false
    }
}
