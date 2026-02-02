import Foundation
import Logging

/// Resource counts and status for a cluster
public struct ClusterResources: Sendable {
    public struct NodeStatus: Sendable {
        public let total: Int
        public let ready: Int
        public let notReady: Int
        
        public init(total: Int, ready: Int, notReady: Int) {
            self.total = total
            self.ready = ready
            self.notReady = notReady
        }
    }
    
    public struct PodStatus: Sendable {
        public let total: Int
        public let running: Int
        public let pending: Int
        public let failed: Int
        public let succeeded: Int
        
        public init(total: Int, running: Int, pending: Int, failed: Int, succeeded: Int) {
            self.total = total
            self.running = running
            self.pending = pending
            self.failed = failed
            self.succeeded = succeeded
        }
    }
    
    public struct DeploymentStatus: Sendable {
        public let total: Int
        public let available: Int
        public let unavailable: Int
        
        public init(total: Int, available: Int, unavailable: Int) {
            self.total = total
            self.available = available
            self.unavailable = unavailable
        }
    }
    
    public struct ServiceStatus: Sendable {
        public let total: Int
        public let loadBalancers: Int
        public let clusterIPs: Int
        public let nodePorts: Int
        
        public init(total: Int, loadBalancers: Int, clusterIPs: Int, nodePorts: Int) {
            self.total = total
            self.loadBalancers = loadBalancers
            self.clusterIPs = clusterIPs
            self.nodePorts = nodePorts
        }
    }
    
    public var nodes: NodeStatus?
    public var pods: PodStatus?
    public var deployments: DeploymentStatus?
    public var services: ServiceStatus?
    public var lastUpdated: Date?
    public var error: String?
    
    public init(
        nodes: NodeStatus? = nil,
        pods: PodStatus? = nil,
        deployments: DeploymentStatus? = nil,
        services: ServiceStatus? = nil,
        lastUpdated: Date? = nil,
        error: String? = nil
    ) {
        self.nodes = nodes
        self.pods = pods
        self.deployments = deployments
        self.services = services
        self.lastUpdated = lastUpdated
        self.error = error
    }
    
    public var hasIssues: Bool {
        if error != nil { return true }
        if let nodes = nodes, nodes.notReady > 0 { return true }
        if let pods = pods, pods.failed > 0 || pods.pending > 5 { return true }
        if let deployments = deployments, deployments.unavailable > 0 { return true }
        return false
    }
}

/// Parser for kubectl resource output - separated for testability
public enum ClusterResourceParser {
    
    /// Parse nodes output from `kubectl get nodes --no-headers`
    public static func parseNodes(_ output: String) -> ClusterResources.NodeStatus {
        let lines = output.components(separatedBy: .newlines).filter { !$0.isEmpty }
        var ready = 0
        var notReady = 0
        
        for line in lines {
            if line.contains("Ready") && !line.contains("NotReady") {
                ready += 1
            } else if !line.isEmpty {
                notReady += 1
            }
        }
        
        return ClusterResources.NodeStatus(total: lines.count, ready: ready, notReady: notReady)
    }
    
    /// Parse pods output from `kubectl get pods --all-namespaces --no-headers`
    public static func parsePods(_ output: String) -> ClusterResources.PodStatus {
        let lines = output.components(separatedBy: .newlines).filter { !$0.isEmpty }
        var running = 0
        var pending = 0
        var failed = 0
        var succeeded = 0
        
        for line in lines {
            let components = line.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
            guard components.count >= 4 else { continue }
            
            let status = components[3]
            switch status {
            case "Running": running += 1
            case "Pending", "ContainerCreating", "Init": pending += 1
            case "Failed", "Error", "CrashLoopBackOff", "ImagePullBackOff": failed += 1
            case "Succeeded", "Completed": succeeded += 1
            default: break
            }
        }
        
        return ClusterResources.PodStatus(
            total: lines.count,
            running: running,
            pending: pending,
            failed: failed,
            succeeded: succeeded
        )
    }
    
    /// Parse deployments output from `kubectl get deployments --all-namespaces --no-headers`
    public static func parseDeployments(_ output: String) -> ClusterResources.DeploymentStatus {
        let lines = output.components(separatedBy: .newlines).filter { !$0.isEmpty }
        var available = 0
        var unavailable = 0
        
        for line in lines {
            let components = line.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
            guard components.count >= 4 else { continue }
            
            // Format: NAMESPACE NAME READY UP-TO-DATE AVAILABLE
            // READY format is like "1/1" or "0/1"
            let readyStr = components[2]
            let parts = readyStr.split(separator: "/")
            if parts.count == 2,
               let current = Int(parts[0]),
               let desired = Int(parts[1]) {
                if current >= desired && desired > 0 {
                    available += 1
                } else {
                    unavailable += 1
                }
            }
        }
        
        return ClusterResources.DeploymentStatus(
            total: lines.count,
            available: available,
            unavailable: unavailable
        )
    }
    
    /// Parse services output from `kubectl get services --all-namespaces --no-headers`
    public static func parseServices(_ output: String) -> ClusterResources.ServiceStatus {
        let lines = output.components(separatedBy: .newlines).filter { !$0.isEmpty }
        var loadBalancers = 0
        var clusterIPs = 0
        var nodePorts = 0
        
        for line in lines {
            let components = line.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
            guard components.count >= 3 else { continue }
            
            let svcType = components[2]
            switch svcType {
            case "LoadBalancer": loadBalancers += 1
            case "ClusterIP": clusterIPs += 1
            case "NodePort": nodePorts += 1
            default: break
            }
        }
        
        return ClusterResources.ServiceStatus(
            total: lines.count,
            loadBalancers: loadBalancers,
            clusterIPs: clusterIPs,
            nodePorts: nodePorts
        )
    }
}

/// Fetches cluster health and resources
public final class ClusterHealthChecker: @unchecked Sendable {
    private let logger = Logger(label: "com.clusterbar.health")
    private let executor: KubectlExecutor
    
    public init(executor: KubectlExecutor = RealKubectlExecutor()) {
        self.executor = executor
    }
    
    /// Check health for a specific context
    public func checkHealth(context: String) async -> ClusterResources {
        var resources = ClusterResources()
        resources.lastUpdated = Date()
        
        // Run checks sequentially
        resources.nodes = await fetchNodes(context: context)
        resources.pods = await fetchPods(context: context)
        resources.deployments = await fetchDeployments(context: context)
        resources.services = await fetchServices(context: context)
        
        return resources
    }
    
    private func fetchNodes(context: String) async -> ClusterResources.NodeStatus? {
        guard let output = await runKubectl(["get", "nodes", "--no-headers", "--context", context], timeout: 10) else {
            return nil
        }
        return ClusterResourceParser.parseNodes(output)
    }
    
    private func fetchPods(context: String) async -> ClusterResources.PodStatus? {
        guard let output = await runKubectl([
            "get", "pods", "--all-namespaces", "--no-headers", "--context", context
        ], timeout: 15) else {
            return nil
        }
        return ClusterResourceParser.parsePods(output)
    }
    
    private func fetchDeployments(context: String) async -> ClusterResources.DeploymentStatus? {
        guard let output = await runKubectl([
            "get", "deployments", "--all-namespaces", "--no-headers", "--context", context
        ], timeout: 10) else {
            return nil
        }
        return ClusterResourceParser.parseDeployments(output)
    }
    
    private func fetchServices(context: String) async -> ClusterResources.ServiceStatus? {
        guard let output = await runKubectl([
            "get", "services", "--all-namespaces", "--no-headers", "--context", context
        ], timeout: 10) else {
            return nil
        }
        return ClusterResourceParser.parseServices(output)
    }
    
    private func runKubectl(_ arguments: [String], timeout: TimeInterval) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async { [executor] in
                let process = Process()
                let pipe = Pipe()
                
                process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
                process.arguments = ["kubectl"] + arguments
                process.standardOutput = pipe
                process.standardError = FileHandle.nullDevice
                
                do {
                    try process.run()
                    
                    // Add timeout
                    let deadline = DispatchTime.now() + timeout
                    DispatchQueue.global().asyncAfter(deadline: deadline) {
                        if process.isRunning {
                            process.terminate()
                        }
                    }
                    
                    process.waitUntilExit()
                    
                    if process.terminationStatus == 0 {
                        let data = pipe.fileHandleForReading.readDataToEndOfFile()
                        continuation.resume(returning: String(data: data, encoding: .utf8))
                    } else {
                        continuation.resume(returning: nil)
                    }
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}
