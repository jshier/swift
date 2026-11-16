// RUN: %target-swift-emit-silgen-ossa -o /dev/null -enable-sil-opaque-values %s
// RUN: %target-swift-emit-silgen %s | %FileCheck %s

public enum MyError: Error {
	case myError
}

func assignTypedThrowsClosureInUntypedContext() {
	var callback: (() throws(Error) -> ())?
	// Even though the closure literal here throws a concrete error type,
	// since we are assigning it directly to a function type context throwing
	// untyped `Error`, we peephole away the conversion to avoid a thunk and
	// emit the closure literal as throwing untyped `Error`.
	// CHECK-LABEL: sil {{.*}}@$s{{.*}}assignTypedThrowsClosureInUntypedContext{{.*}}7MyErrorOYKcfU_ :
	// CHECK-SAME:    -> @error any Error
	// CHECK:         [[CONCRETE_ERROR_BUF:%.*]] = alloc_stack $MyError
	// CHECK:         [[CONCRETE_ERROR:%.*]] = load [trivial] [[CONCRETE_ERROR_BUF]]
	// CHECK:         [[ABSTRACT_ERROR:%.*]] = alloc_existential_box
	// CHECK:         [[ABSTRACT_ERROR_PAYLOAD:%.*]] = project_existential_box $MyError in [[ABSTRACT_ERROR]]
	// CHECK:         store [[ABSTRACT_ERROR]] to [init] [[ABSTRACT_ERROR_BUF:%[0-9]+]]
	// CHECK:         store [[CONCRETE_ERROR]] to [trivial] [[ABSTRACT_ERROR_PAYLOAD]]
	// CHECK:         [[ERROR_TO_THROW:%.*]] = load [take] [[ABSTRACT_ERROR_BUF]]
	// CHECK:         throw [[ERROR_TO_THROW]]
	callback = {() throws(MyError) in
			throw .myError
	}
}


// https://github.com/swiftlang/swift/issues/90291
// The same applies when the context's result type is generic, so that the
// closure is lowered with a substituted function type: its error is still
// untyped `Error`, matching the error its body throws.

func takesGenericResult<R>(_ body: (Int) throws -> R) rethrows -> R {
	try body(0)
}

func takesAsyncGenericResult<R>(_ body: (Int) async throws -> R) async throws -> R {
	try await body(0)
}

func passTypedThrowsClosureToGenericResult() throws {
	// CHECK-LABEL: sil {{.*}}@$s{{.*}}passTypedThrowsClosureToGenericResult{{.*}}7MyErrorOYKXEfU_ :
	// CHECK-SAME:    $@convention(thin) @substituted <τ_0_0> (Int) -> (@out τ_0_0, @error any Error) for <Int>
	// CHECK:         [[ABSTRACT_ERROR:%.*]] = alloc_existential_box $any Error, $MyError
	// CHECK:         store [[ABSTRACT_ERROR]] to [init] [[ABSTRACT_ERROR_BUF:%[0-9]+]]
	// CHECK:         [[ERROR_TO_THROW:%.*]] = load [take] [[ABSTRACT_ERROR_BUF]]
	// CHECK:         throw [[ERROR_TO_THROW]]
	_ = try takesGenericResult { _ throws(MyError) -> Int in
		throw .myError
	}
}

func passTypedThrowsVoidClosureToGenericResult() throws {
	// CHECK-LABEL: sil {{.*}}@$s{{.*}}passTypedThrowsVoidClosureToGenericResult{{.*}}7MyErrorOYKXEfU_ :
	// CHECK-SAME:    $@convention(thin) @substituted <τ_0_0> (Int) -> (@out τ_0_0, @error any Error) for <()>
	try takesGenericResult { _ throws(MyError) in
		throw .myError
	}
}

func passAsyncTypedThrowsClosureToGenericResult() async throws {
	// CHECK-LABEL: sil {{.*}}@$s{{.*}}passAsyncTypedThrowsClosureToGenericResult{{.*}}7MyErrorOYKXEfU_ :
	// CHECK-SAME:    $@convention(thin) @async @substituted <τ_0_0> (Int) -> (@out τ_0_0, @error any Error) for <Int>
	_ = try await takesAsyncGenericResult { _ async throws(MyError) -> Int in
		throw .myError
	}
}

struct MyErrorSequence: AsyncSequence {
	typealias Element = Int
	typealias Failure = MyError
	struct AsyncIterator: AsyncIteratorProtocol {
		mutating func next() async throws(MyError) -> Int? { nil }
	}
	func makeAsyncIterator() -> AsyncIterator { AsyncIterator() }
}

func passTypedThrowsClosureToAsyncSequenceFirst(_ s: MyErrorSequence) async throws {
	// CHECK-LABEL: sil {{.*}}@$s{{.*}}passTypedThrowsClosureToAsyncSequenceFirst{{.*}}OYKXEfU_ :
	// CHECK-SAME:    $@convention(thin) @async @substituted <τ_0_0> (@in_guaranteed τ_0_0) -> (Bool, @error any Error) for <Int>
	_ = try await s.first(where: { _ throws(MyError) in throw .myError })
}
