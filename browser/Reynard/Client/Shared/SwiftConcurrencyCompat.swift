import _Concurrency

nonisolated func withCheckedContinuation<T>(
    isolation: isolated (any Actor)? = #isolation,
    function: String = #function,
    _ body: (CheckedContinuation<T, Never>) -> Void
) async -> T {
    await withUnsafeContinuation(isolation: isolation) { unsafeContinuation in
        body(CheckedContinuation(continuation: unsafeContinuation, function: function))
    }
}

nonisolated func withCheckedThrowingContinuation<T>(
    isolation: isolated (any Actor)? = #isolation,
    function: String = #function,
    _ body: (CheckedContinuation<T, Error>) -> Void
) async throws -> T {
    try await withUnsafeThrowingContinuation(isolation: isolation) { unsafeContinuation in
        body(CheckedContinuation(continuation: unsafeContinuation, function: function))
    }
}

nonisolated func withTaskCancellationHandler<T>(
    operation: () async throws -> T,
    onCancel handler: @Sendable () -> Void
) async rethrows -> T {
    try await _unsafeInheritExecutor_withTaskCancellationHandler(
        operation: operation,
        onCancel: handler
    )
}
