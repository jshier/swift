// RUN: %target-run-simple-swift(-parse-as-library -Onone) | %FileCheck %s
// RUN: %target-run-simple-swift(-parse-as-library -O) | %FileCheck %s

// REQUIRES: executable_test
// REQUIRES: concurrency
// REQUIRES: concurrency_runtime
// UNSUPPORTED: back_deployment_runtime

// https://github.com/swiftlang/swift/issues/90291
//
// A closure literal that throws a concrete error type, passed as an argument
// whose type throws untyped `any Error` and returns a generic result, must
// deliver the error it throws, not a box of it.

enum E: Error, Equatable { case first, second }

@inline(never)
func fail() throws(E) { throw .second }

func w<R>(_ body: (Int) throws -> R) rethrows -> R { try body(1) }
func wThrows<R>(_ body: (Int) throws -> R) throws -> R { try body(1) }
func wAsync<R>(_ body: (Int) async throws -> R) async throws -> R {
  try await body(1)
}

func check<R>(_ name: String, _ body: () throws -> R) {
  do {
    _ = try body()
    print("\(name): no error")
  } catch {
    print("\(name): \((error as? E) == .second ? "second" : "wrong error")")
  }
}

@main
struct Main {
  static func main() async {
    // CHECK: Int: second
    check("Int") { try w { _ throws(E) -> Int in try fail(); return 1 } }
    // CHECK-NEXT: String: second
    check("String") { try w { _ throws(E) -> String in try fail(); return "x" } }
    // CHECK-NEXT: Optional: second
    check("Optional") { try w { _ throws(E) -> Int? in try fail(); return nil } }
    // CHECK-NEXT: AnyObject: second
    check("AnyObject") {
      try w { _ throws(E) -> AnyObject in try fail(); return E.self as AnyObject }
    }
    // CHECK-NEXT: Void: second
    check("Void") { try w { _ throws(E) in try fail() } }
    // CHECK-NEXT: Tuple: second
    check("Tuple") { try w { _ throws(E) -> (Int, Int) in try fail(); return (1, 2) } }
    // CHECK-NEXT: Throws: second
    check("Throws") { try wThrows { _ throws(E) -> Int in throw .second } }

    // CHECK-NEXT: Async: second
    do {
      _ = try await wAsync { _ async throws(E) -> Int in try fail(); return 1 }
      print("Async: no error")
    } catch {
      print("Async: \((error as? E) == .second ? "second" : "wrong error")")
    }
  }
}
