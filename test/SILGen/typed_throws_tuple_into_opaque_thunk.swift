// RUN: %target-swift-emit-silgen-ossa -o /dev/null -enable-sil-opaque-values %s

// RUN: %target-swift-emit-silgen %s | %FileCheck %s
// RUN: %target-swift-emit-sil %s -sil-verify-all > /dev/null

// https://github.com/swiftlang/swift/issues/77880
// (and related: https://github.com/swiftlang/swift/issues/88027)
//
// When passing a `(T) throws(E) -> R` closure literal to a parameter of
// type `(T) throws -> U` where `U` is a generic type variable substituted
// to `R` (which is itself a tuple — possibly `Void`), the closure is
// emitted directly at the parameter's abstraction, `@out U` with an
// untyped `any Error`, so no reabstraction thunk is needed. The closure
// used to be lowered with `@error E` instead, and the thunk that converted
// it crashed in the ResultPlanner (and earlier in IRGen with a
// `SmallVector grow_pod` crash).
//
// Each case below covers a different combination of tuple arity, element
// types, and outer throws convention.

enum E: Error { case foo }

struct Holder {
  // Three distinct entry points, differing only in the outer throws
  // convention the thunk must target. All three used to crash.

  mutating func rethrowsBytes<T>(_ body: (UnsafeMutableRawPointer) throws -> T) rethrows -> T {
    fatalError()
  }
  mutating func throwsBytes<T>(_ body: (UnsafeMutableRawPointer) throws -> T) throws -> T {
    fatalError()
  }
  mutating func throwsAnyBytes<T>(_ body: (UnsafeMutableRawPointer) throws(any Error) -> T) throws(any Error) -> T {
    fatalError()
  }
}

// ----------------------------------------------------------------------------
// Case 1: empty tuple (Void) via `rethrows`.
// ----------------------------------------------------------------------------

// CHECK-LABEL: sil hidden [ossa] @$s36typed_throws_tuple_into_opaque_thunk12compilesVoidyyKF
// CHECK: function_ref @$s36typed_throws_tuple_into_opaque_thunk12compilesVoidyyKFySvAA1EOYKXEfU_ : $@convention(thin) @substituted <τ_0_0> (UnsafeMutableRawPointer) -> (@out τ_0_0, @error any Error) for <()>
// CHECK-NOT: _TR
// CHECK: } // end sil function '$s36typed_throws_tuple_into_opaque_thunk12compilesVoidyyKF'
func compilesVoid() throws {
  var h = Holder()
  try h.rethrowsBytes { (p) throws(E) in
  }
}

// ----------------------------------------------------------------------------
// Case 2: trivial 2-tuple via `rethrows`.
// ----------------------------------------------------------------------------

// CHECK-LABEL: sil hidden [ossa] @$s36typed_throws_tuple_into_opaque_thunk14compilesPairOfSi_SitSgyKF
// CHECK: function_ref @$s36typed_throws_tuple_into_opaque_thunk14compilesPairOfSi_SitSgyKFSi_SitSvAA1EOYKXEfU_ : $@convention(thin) @substituted <τ_0_0> (UnsafeMutableRawPointer) -> (@out τ_0_0, @error any Error) for <(Int, Int)>
// CHECK-NOT: _TR
// CHECK: } // end sil function '$s36typed_throws_tuple_into_opaque_thunk14compilesPairOfSi_SitSgyKF'
func compilesPairOf() throws -> (Int, Int)? {
  var h = Holder()
  return try h.rethrowsBytes { (p) throws(E) -> (Int, Int) in
    return (1, 2)
  }
}

// ----------------------------------------------------------------------------
// Case 3: heterogeneous 3-tuple containing a reference-counted element
// (`String`) via `throws` (rather than `rethrows`).
// ----------------------------------------------------------------------------

// CHECK-LABEL: sil hidden [ossa] @$s36typed_throws_tuple_into_opaque_thunk14compilesTripleSi_SSSbtSgyKF
// CHECK: function_ref @$s36typed_throws_tuple_into_opaque_thunk14compilesTripleSi_SSSbtSgyKFSi_SSSbtSvAA1EOYKXEfU_ : $@convention(thin) @substituted <τ_0_0> (UnsafeMutableRawPointer) -> (@out τ_0_0, @error any Error) for <(Int, String, Bool)>
// CHECK-NOT: _TR
// CHECK: } // end sil function '$s36typed_throws_tuple_into_opaque_thunk14compilesTripleSi_SSSbtSgyKF'
func compilesTriple() throws -> (Int, String, Bool)? {
  var h = Holder()
  return try h.throwsBytes { (p) throws(E) -> (Int, String, Bool) in
    return (42, "hi", true)
  }
}

// ----------------------------------------------------------------------------
// Case 4: throws(any Error) on the outer function, which lowers the same
// way as `rethrows`.
// ----------------------------------------------------------------------------

// CHECK-LABEL: sil hidden [ossa] @$s36typed_throws_tuple_into_opaque_thunk20compilesThrowsAnyAllSi_SitSgyKF
// CHECK: function_ref @$s36typed_throws_tuple_into_opaque_thunk20compilesThrowsAnyAllSi_SitSgyKFSi_SitSvAA1EOYKXEfU_ : $@convention(thin) @substituted <τ_0_0> (UnsafeMutableRawPointer) -> (@out τ_0_0, @error any Error) for <(Int, Int)>
// CHECK-NOT: _TR
// CHECK: } // end sil function '$s36typed_throws_tuple_into_opaque_thunk20compilesThrowsAnyAllSi_SitSgyKF'
func compilesThrowsAnyAll() throws -> (Int, Int)? {
  var h = Holder()
  return try h.throwsAnyBytes { (p) throws(E) -> (Int, Int) in
    return (3, 4)
  }
}

// Sibling: outer pattern is a tuple `(opaque T, String?)` whose first
// element substitutes to `()`. The fix's interface-type gate prevents
// the whole-tuple-into-opaque branch from mis-claiming the sibling
// `String?` slot when recursively processing the empty-tuple element.

protocol DonutFryer {}

extension DonutFryer {
  @discardableResult
  func fry<T>(perform: () throws -> (donut: T, glaze: String?)) rethrows -> T {
    let (d, _) = try perform()
    return d
  }
}

func drainOil() {}

struct DonutShop {
  let fryer: DonutFryer
  func openForBusiness(_ fn: () -> (donut: (), glaze: String?)) {
    self.fryer.fry(perform: fn)
  }
}

// CHECK-LABEL: sil shared {{.*}}[reabstraction_thunk] {{.*}}@$sSSSgs5Error_pIgozo_ytAAsAB_pIegrozo_TR
// CHECK: bb0([[OUT:%.*]] : $*(), [[INNER:%.*]] : @guaranteed $@noescape @callee_guaranteed () -> (@owned Optional<String>, @error any Error)):
// CHECK-NEXT: try_apply [[INNER]]()

