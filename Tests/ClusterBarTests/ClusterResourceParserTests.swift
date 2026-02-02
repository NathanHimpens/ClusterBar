import Foundation
import ClusterBarCore

func runClusterResourceParserTests() {
    print("Running ClusterResourceParser Tests...")
    
    // MARK: - Node Parsing
    
    // Test: Parse nodes all ready
    do {
        let output = """
        node-1   Ready    control-plane   10d   v1.28.0
        node-2   Ready    <none>          10d   v1.28.0
        node-3   Ready    <none>          10d   v1.28.0
        """
        
        let result = ClusterResourceParser.parseNodes(output)
        
        TestRunner.assertEqual(result.total, 3)
        TestRunner.assertEqual(result.ready, 3)
        TestRunner.assertEqual(result.notReady, 0)
        print("✅ testParseNodesAllReady")
    }
    
    // Test: Parse nodes with not ready
    do {
        let output = """
        node-1   Ready      control-plane   10d   v1.28.0
        node-2   NotReady   <none>          10d   v1.28.0
        node-3   Ready      <none>          10d   v1.28.0
        """
        
        let result = ClusterResourceParser.parseNodes(output)
        
        TestRunner.assertEqual(result.total, 3)
        TestRunner.assertEqual(result.ready, 2)
        TestRunner.assertEqual(result.notReady, 1)
        print("✅ testParseNodesWithNotReady")
    }
    
    // Test: Parse empty nodes
    do {
        let result = ClusterResourceParser.parseNodes("")
        TestRunner.assertEqual(result.total, 0)
        print("✅ testParseEmptyNodes")
    }
    
    // MARK: - Pod Parsing
    
    // Test: Parse pods various statuses
    do {
        let output = """
        kube-system   coredns-1234      1/1     Running     0          10d
        kube-system   coredns-5678      1/1     Running     0          10d
        default       web-app-1         1/1     Running     0          5d
        default       web-app-2         0/1     Pending     0          1h
        default       failed-job        0/1     Failed      0          2h
        default       completed-job     0/1     Completed   0          1d
        """
        
        let result = ClusterResourceParser.parsePods(output)
        
        TestRunner.assertEqual(result.total, 6)
        TestRunner.assertEqual(result.running, 3)
        TestRunner.assertEqual(result.pending, 1)
        TestRunner.assertEqual(result.failed, 1)
        TestRunner.assertEqual(result.succeeded, 1)
        print("✅ testParsePodsVariousStatuses")
    }
    
    // Test: Parse pods CrashLoopBackOff
    do {
        let output = """
        default   crashing-pod   0/1   CrashLoopBackOff   10   1h
        """
        
        let result = ClusterResourceParser.parsePods(output)
        TestRunner.assertEqual(result.failed, 1)
        print("✅ testParsePodsCrashLoop")
    }
    
    // MARK: - Deployment Parsing
    
    // Test: Parse deployments all available
    do {
        let output = """
        kube-system   coredns        2/2     2            2           10d
        default       web-app        3/3     3            3           5d
        default       api-server     1/1     1            1           5d
        """
        
        let result = ClusterResourceParser.parseDeployments(output)
        
        TestRunner.assertEqual(result.total, 3)
        TestRunner.assertEqual(result.available, 3)
        TestRunner.assertEqual(result.unavailable, 0)
        print("✅ testParseDeploymentsAllAvailable")
    }
    
    // Test: Parse deployments with unavailable
    do {
        let output = """
        default       web-app        2/3     3            2           5d
        default       api-server     0/1     1            0           1h
        """
        
        let result = ClusterResourceParser.parseDeployments(output)
        
        TestRunner.assertEqual(result.total, 2)
        TestRunner.assertEqual(result.unavailable, 2)
        print("✅ testParseDeploymentsWithUnavailable")
    }
    
    // MARK: - Service Parsing
    
    // Test: Parse services various types
    do {
        let output = """
        default       kubernetes     ClusterIP      10.96.0.1       <none>        443/TCP        10d
        default       web-app        LoadBalancer   10.96.100.1     1.2.3.4       80:30080/TCP   5d
        default       internal-api   ClusterIP      10.96.100.2     <none>        8080/TCP       5d
        monitoring    prometheus     NodePort       10.96.100.3     <none>        9090:30090/TCP 3d
        """
        
        let result = ClusterResourceParser.parseServices(output)
        
        TestRunner.assertEqual(result.total, 4)
        TestRunner.assertEqual(result.clusterIPs, 2)
        TestRunner.assertEqual(result.loadBalancers, 1)
        TestRunner.assertEqual(result.nodePorts, 1)
        print("✅ testParseServicesVariousTypes")
    }
    
    // MARK: - hasIssues
    
    // Test: hasIssues healthy
    do {
        let resources = ClusterResources(
            nodes: .init(total: 3, ready: 3, notReady: 0),
            pods: .init(total: 10, running: 10, pending: 0, failed: 0, succeeded: 0),
            deployments: .init(total: 5, available: 5, unavailable: 0)
        )
        
        TestRunner.assertFalse(resources.hasIssues)
        print("✅ testHasIssuesHealthy")
    }
    
    // Test: hasIssues nodes not ready
    do {
        let resources = ClusterResources(
            nodes: .init(total: 3, ready: 2, notReady: 1)
        )
        
        TestRunner.assertTrue(resources.hasIssues)
        print("✅ testHasIssuesNodesNotReady")
    }
    
    // Test: hasIssues pods failed
    do {
        let resources = ClusterResources(
            pods: .init(total: 10, running: 8, pending: 0, failed: 2, succeeded: 0)
        )
        
        TestRunner.assertTrue(resources.hasIssues)
        print("✅ testHasIssuesPodsFailed")
    }
    
    // Test: hasIssues with error
    do {
        let resources = ClusterResources(error: "Connection refused")
        TestRunner.assertTrue(resources.hasIssues)
        print("✅ testHasIssuesWithError")
    }
    
    print("ClusterResourceParser Tests Complete\n")
}
