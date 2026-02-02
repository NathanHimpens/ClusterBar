import Foundation
import ClusterBarCore

// Simple test runner
struct TestRunner {
    static func assertEqual<T: Equatable>(_ a: T, _ b: T, file: String = #file, line: Int = #line) {
        if a != b {
            print("❌ FAIL at \(file):\(line) - Expected \(b), got \(a)")
        }
    }
    
    static func assertTrue(_ condition: Bool, file: String = #file, line: Int = #line) {
        if !condition {
            print("❌ FAIL at \(file):\(line) - Expected true")
        }
    }
    
    static func assertFalse(_ condition: Bool, file: String = #file, line: Int = #line) {
        if condition {
            print("❌ FAIL at \(file):\(line) - Expected false")
        }
    }
    
    static func assertNil<T>(_ value: T?, file: String = #file, line: Int = #line) {
        if value != nil {
            print("❌ FAIL at \(file):\(line) - Expected nil")
        }
    }
    
    static func assertNotNil<T>(_ value: T?, file: String = #file, line: Int = #line) {
        if value == nil {
            print("❌ FAIL at \(file):\(line) - Expected not nil")
        }
    }
}

func runKubeConfigParserTests() {
    print("Running KubeConfigParser Tests...")
    
    // Test: Parse current context
    do {
        let line = "*         pitchoune   pitchoune   nathan-pitchoune   all"
        let result = KubeConfigParser.parseContextLine(line)
        
        TestRunner.assertNotNil(result)
        TestRunner.assertEqual(result?.context.name, "pitchoune")
        TestRunner.assertEqual(result?.context.cluster, "pitchoune")
        TestRunner.assertEqual(result?.context.authInfo, "nathan-pitchoune")
        TestRunner.assertEqual(result?.context.namespace, "all")
        TestRunner.assertTrue(result?.isCurrent ?? false)
        print("✅ testParseCurrentContext")
    }
    
    // Test: Parse non-current context
    do {
        let line = "          app         app         nathan-app         all"
        let result = KubeConfigParser.parseContextLine(line)
        
        TestRunner.assertNotNil(result)
        TestRunner.assertEqual(result?.context.name, "app")
        TestRunner.assertFalse(result?.isCurrent ?? true)
        print("✅ testParseNonCurrentContext")
    }
    
    // Test: Parse context without namespace
    do {
        let line = "          demo        demo        nathan-demo"
        let result = KubeConfigParser.parseContextLine(line)
        
        TestRunner.assertNotNil(result)
        TestRunner.assertEqual(result?.context.name, "demo")
        TestRunner.assertNil(result?.context.namespace)
        print("✅ testParseContextWithoutNamespace")
    }
    
    // Test: Parse empty line
    do {
        let result = KubeConfigParser.parseContextLine("")
        TestRunner.assertNil(result)
        print("✅ testParseEmptyLine")
    }
    
    // Test: Parse whitespace line
    do {
        let result = KubeConfigParser.parseContextLine("     ")
        TestRunner.assertNil(result)
        print("✅ testParseWhitespaceLine")
    }
    
    // Test: Parse invalid line
    do {
        let result = KubeConfigParser.parseContextLine("only two")
        TestRunner.assertNil(result)
        print("✅ testParseInvalidLine")
    }
    
    // Test: Parse multiple contexts
    do {
        let output = """
                      app         app         nathan-app         all
                      bpaura      bpaura      nathan-bpaura      all
        *         pitchoune   pitchoune   nathan-pitchoune   all
                      demo        demo        nathan-demo        all
        """
        
        let (contexts, currentContext) = KubeConfigParser.parseContextsOutput(output)
        
        TestRunner.assertEqual(contexts.count, 4)
        TestRunner.assertEqual(currentContext, "pitchoune")
        print("✅ testParseMultipleContexts")
    }
    
    // Test: Parse empty output
    do {
        let (contexts, currentContext) = KubeConfigParser.parseContextsOutput("")
        TestRunner.assertTrue(contexts.isEmpty)
        TestRunner.assertNil(currentContext)
        print("✅ testParseEmptyOutput")
    }
    
    print("KubeConfigParser Tests Complete\n")
}
