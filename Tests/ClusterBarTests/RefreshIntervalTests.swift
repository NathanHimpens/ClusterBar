import Foundation
import ClusterBarCore

func runRefreshIntervalTests() {
    print("Running RefreshInterval Tests...")
    
    // Test: Manual has no interval
    do {
        TestRunner.assertNil(RefreshInterval.manual.timeInterval)
        print("✅ testManualHasNoInterval")
    }
    
    // Test: Five minutes interval
    do {
        TestRunner.assertEqual(RefreshInterval.fiveMinutes.timeInterval, 300)
        print("✅ testFiveMinutesInterval")
    }
    
    // Test: Ten minutes interval
    do {
        TestRunner.assertEqual(RefreshInterval.tenMinutes.timeInterval, 600)
        print("✅ testTenMinutesInterval")
    }
    
    // Test: Fifteen minutes interval
    do {
        TestRunner.assertEqual(RefreshInterval.fifteenMinutes.timeInterval, 900)
        print("✅ testFifteenMinutesInterval")
    }
    
    // Test: Thirty minutes interval
    do {
        TestRunner.assertEqual(RefreshInterval.thirtyMinutes.timeInterval, 1800)
        print("✅ testThirtyMinutesInterval")
    }
    
    // Test: All cases available
    do {
        TestRunner.assertEqual(RefreshInterval.allCases.count, 5)
        print("✅ testAllCasesAvailable")
    }
    
    // Test: Display names readable
    do {
        TestRunner.assertEqual(RefreshInterval.manual.displayName, "Manual")
        TestRunner.assertEqual(RefreshInterval.fiveMinutes.displayName, "5 minutes")
        TestRunner.assertEqual(RefreshInterval.tenMinutes.displayName, "10 minutes")
        TestRunner.assertEqual(RefreshInterval.fifteenMinutes.displayName, "15 minutes")
        TestRunner.assertEqual(RefreshInterval.thirtyMinutes.displayName, "30 minutes")
        print("✅ testDisplayNamesReadable")
    }
    
    // Test: IDs unique
    do {
        let ids = RefreshInterval.allCases.map { $0.id }
        let uniqueIds = Set(ids)
        TestRunner.assertEqual(ids.count, uniqueIds.count)
        print("✅ testIdsUnique")
    }
    
    print("RefreshInterval Tests Complete\n")
}
