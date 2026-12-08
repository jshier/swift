// RUN: env SWIFT_ONCE_ENABLE_SINGLE_CONTEXT=1 %target-swift-emit-silgen -enable-experimental-feature OnceFunctions -swift-version 6 -module-name m %s | %FileCheck %s --check-prefix=SIL
// RUN: env SWIFT_ONCE_ENABLE_SINGLE_CONTEXT=1 %target-swift-frontend -emit-sil -sil-verify-all -enable-experimental-feature OnceFunctions -swift-version 6 -module-name m %s -o /dev/null
// RUN: env SWIFT_ONCE_ENABLE_SINGLE_CONTEXT=1 %target-swift-frontend -emit-ir -O -target %target-cpu-apple-macosx99.99 -enable-experimental-feature OnceFunctions -swift-version 6 -module-name m %s | %FileCheck %s --check-prefixes=IR,IR-RUNTIME
// RUN: env SWIFT_ONCE_ENABLE_SINGLE_CONTEXT=1 %target-swift-frontend -emit-ir -O -target %target-cpu-apple-macosx13.0 -enable-experimental-feature OnceFunctions -swift-version 6 -module-name m %s | %FileCheck %s --check-prefixes=IR,IR-LOCAL
// RUN: env SWIFT_ONCE_ENABLE_SINGLE_CONTEXT=1 SWIFT_ONCE_DISABLE_CONVERSION_CHECK=1 %target-swift-emit-silgen -enable-experimental-feature OnceFunctions -swift-version 6 -module-name m %s | %FileCheck %s --check-prefix=NOCHECK

// REQUIRES: swift_feature_OnceFunctions
// REQUIRES: OS=macosx
// REQUIRES: CPU=arm64 || CPU=x86_64

// When an exactly-once closure may adopt a capture as its context,
// withoutActuallyDeiniting(_:do:) converts a value whose context already traps
// when destroyed for free, and wraps only the others in a thunk whose context
// owns the original.

// SIL-LABEL: sil [ossa] @$s1m7convertyyyyXOnF :
// SIL:   [[TRAPS:%[0-9]+]] = builtin "isTrappingOnceClosure"<@once () -> ()>([[F:%[0-9]+]]) : $Builtin.Int1
// SIL:   cond_br [[TRAPS]], [[TRAPS_BB:bb[0-9]+]], [[WRAP_BB:bb[0-9]+]]
// SIL: [[WRAP_BB]]:
// SIL:   [[THUNK:%[0-9]+]] = partial_apply [called_at_most_once] {{%[0-9]+}}([[F]])
// SIL:   br {{bb[0-9]+}}([[THUNK]])
// SIL: [[TRAPS_BB]]:
// SIL:   [[CONVERTED:%[0-9]+]] = convert_function [[F]] to [without_actually_deiniting] $@callable(once) @callee_owned () -> ()
// SIL:   br {{bb[0-9]+}}([[CONVERTED]])

// NOCHECK-LABEL: sil [ossa] @$s1m7convertyyyyXOnF :
// NOCHECK-NOT: isTrappingOnceClosure
// NOCHECK:   partial_apply [called_at_most_once]
// NOCHECK-NOT: without_actually_deiniting
// NOCHECK: } // end sil function '$s1m7convertyyyyXOnF'

// The check compares the destructor in the context's metadata header with the
// trapping one: the runtime's where it has one, so that contexts of other
// modules are recognized, otherwise this module's.
// IR-LABEL: define {{.*}}swiftcc void @"$s1m7convertyyyyXOnF"(ptr %0, ptr %1)
// IR:   icmp eq ptr %1, null
// IR:   [[METADATA:%[0-9]+]] = load ptr, ptr %1
// IR:   [[SLOT:%[0-9]+]] = getelementptr inbounds i8, ptr [[METADATA]], i64 -16
// IR:   [[DTOR:%[0-9]+]] = load ptr, ptr [[SLOT]]
// IR-RUNTIME: icmp eq ptr [[DTOR]], @swift_exactlyOnceClosureDestructor
// IR-LOCAL:   icmp eq ptr [[DTOR]], @__swift_exactly_once_closure_destructor
// IR:   call {{.*}}@swift_allocObject
public func convert(_ f: consuming @escaping @once () -> Void) {
  withoutActuallyDeiniting(f) { g in g() }
}
