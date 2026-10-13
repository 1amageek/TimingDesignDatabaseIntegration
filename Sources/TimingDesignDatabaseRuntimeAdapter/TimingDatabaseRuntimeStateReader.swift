import CircuiteFoundation
import CircuiteFoundationCrypto
import Database
import DatabaseTypesFoundation
import DesignDatabaseRuntime
import Foundation
import TimingDesignDatabaseSchema

public struct TimingDatabaseRuntimeStateReader: Sendable {
    public init() {}

    public func read(
        expectedRoot: ContentDigest,
        from reads: DesignDatabaseRuntimeReadSnapshot,
        budget: TimingDatabaseReadBudget
    ) async throws -> TimingDatabaseState {
        var partition = DirectoryPath<TimingDatabaseFacetPage>()
        partition.set(
            TimingDatabaseFacetPage.fields.facetID,
            to: TimingDatabaseFacet.timing.rawValue
        )
        partition.set(
            TimingDatabaseFacetPage.fields.documentDigest,
            to: expectedRoot.hexadecimalValue
        )
        var pages: [TimingDatabaseFacetPage] = []
        pages.reserveCapacity(min(budget.maximumPageCount, budget.pageFetchLimit))
        var continuation: DatabaseScanContinuation?
        var payloadByteCount = 0
        repeat {
            let page = try await reads.scan(
                TimingDatabaseFacetPage.self,
                in: partition,
                after: continuation,
                limit: budget.pageFetchLimit
            )
            guard page.items.count <= budget.maximumPageCount - pages.count else {
                throw TimingDatabaseReadError.pageBudgetExceeded(
                    limit: budget.maximumPageCount
                )
            }
            for item in page.items {
                _ = try budget.documentCapacity(item.documentByteCount)
                payloadByteCount = try budget.addingPayloadBytes(item.payload.count, to: payloadByteCount)
            }
            pages.append(contentsOf: page.items)
            continuation = page.continuation
        } while continuation != nil
        return try decode(pages: pages, expectedRoot: expectedRoot,
                          payloadByteCount: payloadByteCount, budget: budget)
    }

    private func decode(
        pages: [TimingDatabaseFacetPage],
        expectedRoot: ContentDigest,
        payloadByteCount: Int,
        budget: TimingDatabaseReadBudget
    ) throws -> TimingDatabaseState {
        guard let first = pages.first else {
            throw TimingDatabaseReadError.missingFacetPages
        }
        let ordered = pages.sorted { $0.ordinal < $1.ordinal }
        guard first.documentDigest == expectedRoot.hexadecimalValue,
              first.pageCount == UInt64(ordered.count),
              ordered.allSatisfy({ page in
                  page.facetID == TimingDatabaseFacet.timing.rawValue
                      && page.pageCount == first.pageCount
                      && page.documentByteCount == first.documentByteCount
                      && page.documentDigest == first.documentDigest
              }) else {
            throw TimingDatabaseReadError.inconsistentPageMetadata
        }
        for (index, page) in ordered.enumerated() {
            guard page.ordinal == UInt64(index) else {
                throw TimingDatabaseReadError.nonContiguousPages
            }
        }
        let capacity = try budget.documentCapacity(first.documentByteCount)
        guard payloadByteCount == capacity else {
            throw TimingDatabaseReadError.byteCountMismatch(
                expected: first.documentByteCount, actual: UInt64(payloadByteCount)
            )
        }
        var data = Data()
        data.reserveCapacity(capacity)
        for page in ordered {
            page.payload.withUnsafeBytes { bytes in
                data.append(bytes.bindMemory(to: UInt8.self))
            }
        }
        guard let actualByteCount = UInt64(exactly: data.count),
              actualByteCount == first.documentByteCount else {
            throw TimingDatabaseReadError.byteCountMismatch(
                expected: first.documentByteCount,
                actual: UInt64(data.count)
            )
        }
        let actualRoot = try SHA256ContentDigester().digest(data: data)
        guard actualRoot == expectedRoot else {
            throw TimingDatabaseReadError.facetRootMismatch(
                expected: expectedRoot,
                actual: actualRoot
            )
        }
        do {
            return try TimingDatabaseCanonicalCodec.decode(data)
        } catch let error {
            throw TimingDatabaseReadError.decodeFailed(error)
        }
    }
}
