// Test runner entry point
import Foundation

print("=" .repeating(50))
print("ClusterBar Test Suite")
print("=" .repeating(50))
print("")

runKubeConfigParserTests()
runClusterResourceParserTests()
runRefreshIntervalTests()

print("=" .repeating(50))
print("All tests completed!")
print("=" .repeating(50))

extension String {
    func repeating(_ count: Int) -> String {
        String(repeating: self, count: count)
    }
}
