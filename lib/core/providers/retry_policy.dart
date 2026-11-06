/// Disables automatic retries for providers performing financial data reads.
///
/// Financial state should fail fast and require explicit user action (e.g. pull-to-refresh
/// or tapping a "Try again" button) rather than silently polling or retrying in the background.
Duration? noAutoRetry(int retryCount, Object error) => null;
