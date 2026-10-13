import DesignDatabaseCore

enum TimingRuntimeTestError: Error {
    case expectedCommit
    case expectedRoot
    case expectedRejection
    case unexpectedCommitResult(DesignCommitResult)
}
