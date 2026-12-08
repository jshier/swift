// RUN: %target-swift-frontend -emit-sil -enable-experimental-feature OnceFunctions -sil-verify-all %s -o /dev/null
// RUN: %target-swift-frontend -emit-sil -enable-experimental-feature OnceFunctions -sil-verify-all -O %s -o /dev/null

// REQUIRES: swift_feature_OnceFunctions
// REQUIRES: concurrency

// Reabstracting an `@isolated(any)` exactly-once function borrows it to extract
// its isolation, then consumes it into the thunk. The move checker must treat
// the isolation extraction as a use of the whole function, like a switch_enum.

func takeGeneric<T>(_ f: @escaping @once @isolated(any) () async -> T) async -> T {
  await f()
}

func reabstract(_ f: @escaping @once @isolated(any) () async -> Int) async -> Int {
  await takeGeneric(f)
}

func reabstractLocal() async -> Int {
  let f: @isolated(any) @once () async -> Int = { @MainActor in 1 }
  return await takeGeneric(f)
}

func convert(_ f: @escaping @once @isolated(any) () async -> Void) async {
  await withoutActuallyDeiniting(f) { g in await g() }
}
