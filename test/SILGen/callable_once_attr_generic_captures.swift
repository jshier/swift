// RUN: %target-swift-emit-silgen -enable-experimental-feature OnceFunctions %s | %FileCheck %s
// RUN: %target-swift-frontend -emit-sil -enable-experimental-feature OnceFunctions -sil-verify-all %s -o /dev/null

// REQUIRES: swift_feature_OnceFunctions

// Lowering the captures of an escaping exactly-once closure in a generic
// context must not ask an interface type whether it's copyable.

func later(_ f: @escaping @callable(once) () -> Void) { f() }
func laterOnce(_ f: @escaping @once () -> Void) { f() }

// CHECK-LABEL: sil private [closure] [ossa] @$s35callable_once_attr_generic_captures0E5ArrayyySayxGlFyyXOofU_ :
// CHECK-SAME: <T> (@owned Array<T>) -> ()
func capturesArray<T>(_ xs: [T]) { later { print(xs.count) } }

// CHECK-LABEL: sil private [closure] [ossa] @$s35callable_once_attr_generic_captures0E6ObjectyyxRlzClFyyXOfU_ :
// CHECK-SAME: <T where T : AnyObject> (@owned T) -> ()
func capturesObject<T: AnyObject>(_ x: T) { laterOnce { print(x) } }
