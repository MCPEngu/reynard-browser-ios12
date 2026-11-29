import _Concurrency

nonisolated func withCheckedContinuation<T>(
    _ body: (CheckedContinuation<T, Never>) -> Void
) async -> T {
    await withUnsafeContinuation { unsafeContinuation in
        body(CheckedContinuation(continuation: unsafeContinuation))
    }
}

nonisolated func withCheckedThrowingContinuation<T>(
    _ body: (CheckedContinuation<T, Error>) -> Void
) async throws -> T {
    try await withUnsafeThrowingContinuation { unsafeContinuation in
        body(CheckedContinuation(continuation: unsafeContinuation))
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
