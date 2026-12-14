import CircuiteFoundation
import CircuiteFoundationCrypto
import Database
import DesignDatabaseCore
import DesignDatabaseRuntime
import Foundation
import LayoutCore
import LayoutDesignDatabaseRuntimeAdapter
import LayoutDesignDatabaseSchema
import ParasiticDesignDatabaseRuntimeAdapter
import ParasiticDesignDatabaseSchema
import PDKCore
import PDKDesignDatabaseRuntimeAdapter
import PDKDesignDatabaseSchema
import PEXCore
import Testing
import TimingDesignDatabaseSchema
import TimingDesignDatabaseRuntimeAdapter
import StandardCellLibraryDesignDatabaseRuntimeAdapter
import StandardCellLibraryDesignDatabaseSchema
import LogicDesignDatabaseRuntimeAdapter
import LogicDesignDatabaseSchema
import LogicIR
import TimingCore

@Suite(.timeLimit(.minutes(1)))
struct TimingDatabaseRuntimeTests {
    @Test func exactDependenciesPublicationAndBoundedReadLifecycle() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("timing-runtime-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            do { try FileManager.default.removeItem(at: directory) }
            catch { Issue.record("The SQLite fixture could not remove its directory: \(error)") }
        }
        let containers = TimingSQLiteTestContainerProvider(
            path: directory.appendingPathComponent("database.sqlite").path
        )
        let authorizer = TimingReadTestAuthorizer()
        let registration = try DesignDatabaseRuntimeRegistrationBuilder().build(
            schemaVersion: Schema.Version(1, 0, 0),
            contributions: [
                PDKDesignDatabaseRuntimeAdapter().contribution(),
                LayoutDesignDatabaseRuntimeAdapter().contribution(),
                StandardCellLibraryDesignDatabaseRuntimeAdapter().contribution(),
                ParasiticDesignDatabaseRuntimeAdapter().contribution(),
                LogicDesignDatabaseRuntimeAdapter().contribution(),
                TimingDesignDatabaseRuntimeAdapter().contribution(),
            ]
        )
        let locator = try DesignDatabaseLocator(namespace: "tests", segments: ["timing-integration"])
        let databaseID = try DesignDatabaseID(high: 81, low: 82)
        let scope = try DesignAuthorizationSubjectScopeID(high: 83, low: 84)
        let capabilities = try DesignCapabilitySet([])
        let provider = DesignDatabaseRuntimeProvider(
            registration: registration, containerProvider: containers,
            authorizationSubjectScopeID: scope,
            creationRequestedAuthorization: DesignDatabaseAuthorizationGrantSet([
                .read, .proposeCandidate, .inspectOwnOperationOutcome, .retain,
            ]), authorizer: authorizer
        )
        let genesisRequest = try DesignDatabaseRuntimeGenesisRequest(
            locator: locator, databaseID: databaseID,
            genesisRevisionID: DesignRevisionID(high: 0, low: 1),
            authorizationSubjectScopeID: scope,
            operationID: DesignDatabaseOperationID(rawValue: "create-timing"),
            declaredFeatureCapabilities: capabilities,
            initialSchemaBundle: registration.designSchemaBundle,
            registrationDigest: registration.registrationDigest
        )
        let handle = try await provider.create(DesignDatabaseCreateRequest(
            locator: locator, databaseID: databaseID,
            genesisRevisionID: genesisRequest.genesisRevisionID,
            operationID: genesisRequest.operationID,
            initialSchemaBundle: registration.designSchemaBundle,
            declaredFeatureCapabilities: capabilities, requestDigest: genesisRequest.requestDigest
        ))
        defer {
            _ = await handle.close()
            _ = await provider.close()
        }
        let closedGenesis = try await handle.openSnapshot(at: handle.genesisRevision)
        #expect(await closedGenesis.close() == .closed)
        do {
            _ = try await TimingDesignDatabaseSnapshotReader().readState(
                from: closedGenesis, budget: TimingDatabaseReadBudget()
            )
            Issue.record("A closed absent timing facet returned successful state.")
        } catch DesignDatabaseRuntimeReadError.snapshotClosed {}

        let inputs = try TimingRuntimeInputs()
        let pdkReceipt = try await publish(.pdk(inputs.pdk), at: handle.genesisRevision,
            operation: "publish-pdk", handle: handle)
        let pdkRoot = try root(PDKDatabaseFacet.process.designFacetID, in: pdkReceipt)
        let layoutState = try LayoutDatabaseState(pdk: inputs.pdk,
            sourcePDK: PDKDatabaseFacetSourceBinding(sourceRevision: pdkReceipt.candidateRevision, sourceRootDigest: pdkRoot),
            sourceArtifact: inputs.layoutArtifact, document: inputs.layout)
        let layoutReceipt = try await publish(.layout(layoutState), at: pdkReceipt.candidateRevision,
            operation: "publish-layout", handle: handle)
        let library = try StandardCellLibraryState(libraryID: "fixture-library", pdk: inputs.pdk,
            sourcePDK: PDKDatabaseFacetSourceBinding(sourceRevision: layoutReceipt.candidateRevision, sourceRootDigest: pdkRoot),
            views: inputs.views)
        let libraryReceipt = try await publish(.library(library), at: layoutReceipt.candidateRevision,
            operation: "publish-library", handle: handle)
        let layoutRoot = try root(LayoutDatabaseFacet.layout.designFacetID, in: libraryReceipt)
        let parasiticState = try ParasiticDatabaseState(
            sourceLayout: LayoutDatabaseFacetSourceBinding(sourceRevision: libraryReceipt.candidateRevision, sourceRootDigest: layoutRoot),
            sourcePDK: PDKDatabaseFacetSourceBinding(sourceRevision: libraryReceipt.candidateRevision, sourceRootDigest: pdkRoot),
            sourceArtifact: inputs.parasiticArtifact, parasitics: inputs.ir())
        let wrongCorner = try ParasiticDatabaseState(sourceLayout: parasiticState.sourceLayout,
            sourcePDK: parasiticState.sourcePDK, sourceArtifact: inputs.parasiticArtifact, parasitics: inputs.ir(corner: "missing"))
        try await expectRefusal(.parasitic(wrongCorner), at: libraryReceipt.candidateRevision,
            operation: "wrong-source-corner", code: "PARASITIC_PDK_CORNER_MISSING", handle: handle)
        let parasiticReceipt = try await publish(.parasitic(parasiticState), at: libraryReceipt.candidateRevision,
            operation: "publish-parasitics", handle: handle)
        let rtlReceipt = try await publish(.logic(.rtl(inputs.rtl)), at: parasiticReceipt.candidateRevision,
            operation: "publish-rtl", handle: handle)
        let rtlRoot = try root(LogicDatabaseFacet.rtl.designFacetID, in: rtlReceipt)
        let gateReceipt = try await publish(.logic(.gate(inputs.gate, sourceRTL:
            LogicDatabaseFacetSourceBinding(sourceRevision: rtlReceipt.candidateRevision, sourceFacet: .rtl, sourceRootDigest: rtlRoot))),
            at: rtlReceipt.candidateRevision, operation: "publish-gate", handle: handle)
        let timingParasitics = try SPEFParser().parse(Data("*D_NET n1 0\n*CONN\n*P n1:p I\n*P n1:i O\n*RES\n1 n1:p n1:i 1\n*END\n".utf8))
        func timing(revision: DesignRevisionReference? = nil, wrong: TimingFacetInvalidation.Dependency? = nil,
            omitParasitics: Bool = false) throws -> TimingDatabaseState {
            let revision = revision ?? gateReceipt.candidateRevision
            return try TimingDatabaseState(sourceLogic: LogicDatabaseExactFacetBinding(sourceRevision: revision,
                sourceFacet: .gate, sourceRootDigest: wrong == .logic ? inputs.designArtifact.digest : root(LogicDatabaseFacet.gate.designFacetID, in: gateReceipt)),
                sourceLibrary: StandardCellLibraryFacetSourceBinding(sourceRevision: revision,
                    sourceRootDigest: wrong == .standardCellLibrary ? inputs.designArtifact.digest : root(StandardCellLibraryDatabaseFacet.library.designFacetID, in: gateReceipt)),
                sourceParasitics: omitParasitics ? nil : ParasiticDatabaseFacetSourceBinding(sourceRevision: revision,
                    sourceRootDigest: wrong == .parasitics ? inputs.designArtifact.digest : root(ParasiticDatabaseFacet.parasitics.designFacetID, in: gateReceipt)),
                designArtifact: inputs.designArtifact, constraintArtifact: inputs.constraintArtifact,
                design: inputs.design, constraints: inputs.constraints, libraries: inputs.libraries,
                parasitics: omitParasitics ? nil : timingParasitics)
        }
        for dependency in [TimingFacetInvalidation.Dependency.logic, .standardCellLibrary, .parasitics] {
            try await expectRefusal(.timing(timing(wrong: dependency)), at: gateReceipt.candidateRevision,
                operation: "wrong-root-\(dependency.rawValue)", code: "TIMING_DEPENDENCY_ROOT_MISMATCH", handle: handle)
        }
        try await expectRefusal(.timing(timing(revision: handle.genesisRevision)), at: gateReceipt.candidateRevision,
            operation: "wrong-revision", code: "TIMING_DEPENDENCY_REVISION_MISMATCH", handle: handle)
        try await expectRefusal(.timing(timing(revision: handle.genesisRevision)), at: handle.genesisRevision,
            operation: "missing-source-roots", code: "TIMING_DEPENDENCY_ROOT_MISMATCH", handle: handle)
        let withoutParasitics = try timing(omitParasitics: true)
        let noParasiticReceipt = try await publish(.timing(withoutParasitics), at: gateReceipt.candidateRevision,
            operation: "publish-without-parasitics", handle: handle)
        let noParasiticSnapshot = try await handle.openSnapshot(at: noParasiticReceipt.candidateRevision)
        defer { _ = await noParasiticSnapshot.close() }
        let reader = TimingDesignDatabaseSnapshotReader()
        #expect(try await reader.readState(from: noParasiticSnapshot, budget: TimingDatabaseReadBudget()).timing == withoutParasitics)
        #expect(await noParasiticSnapshot.close() == .closed)
        let admitted = try timing()
        let timingReceipt = try await publish(.timing(admitted), at: gateReceipt.candidateRevision,
            operation: "publish-timing", handle: handle)
        let candidate = try await handle.openSnapshot(at: timingReceipt.candidateRevision)
        defer { _ = await candidate.close() }
        let current = try await reader.readState(from: candidate, budget: TimingDatabaseReadBudget())
        #expect(current.timing == admitted && current.invalidation == nil && current.isSemanticallyCurrent)
        #expect(current.timing?.parasitics == timingParasitics)
        #expect(current.timing?.parasitics?.networks.first?.connections.count == 2)
        let document = try TimingDatabaseCanonicalDocument(state: admitted)
        let exactBudget = try TimingDatabaseReadBudget(maximumDocumentByteCount: document.canonicalData.count)
        #expect(try await reader.readState(from: candidate, budget: exactBudget) == current)
        do {
            _ = try await reader.readState(from: candidate, budget: TimingDatabaseReadBudget(maximumDocumentByteCount: document.canonicalData.count - 1))
            Issue.record("Timing bytes exceeded the caller limit.")
        } catch TimingDatabaseReadError.documentByteBudgetExceeded {}
        let originalPage = try #require(document.pages.first)
        #expect(document.pages.count == 1)
        var corruptPage = originalPage
        corruptPage.documentByteCount = UInt64.max
        try await containers.rewriteTimingPage(corruptPage)
        do {
            _ = try await reader.readState(from: candidate, budget: exactBudget)
            Issue.record("Unbounded timing metadata reached buffer reservation.")
        } catch TimingDatabaseReadError.documentByteBudgetExceeded {}
        corruptPage.documentByteCount = 1
        try await containers.rewriteTimingPage(corruptPage)
        do {
            _ = try await reader.readState(from: candidate, budget: TimingDatabaseReadBudget(maximumDocumentByteCount: 1))
            Issue.record("Timing payload exceeded cumulative byte admission.")
        } catch TimingDatabaseReadError.documentByteBudgetExceeded {}
        corruptPage = originalPage
        corruptPage.documentByteCount -= 1
        try await containers.rewriteTimingPage(corruptPage)
        do {
            _ = try await reader.readState(from: candidate, budget: exactBudget)
            Issue.record("Timing bytes did not match the complete payload.")
        } catch TimingDatabaseReadError.byteCountMismatch {}
        corruptPage = originalPage
        corruptPage.payload = ByteString(repeating: 0, count: originalPage.payload.count)
        try await containers.rewriteTimingPage(corruptPage)
        do {
            _ = try await reader.readState(from: candidate, budget: exactBudget)
            Issue.record("Timing payload corruption passed its exact root.")
        } catch TimingDatabaseReadError.facetRootMismatch {}
        corruptPage = originalPage
        corruptPage.ordinal = 1
        try await containers.rewriteTimingPage(corruptPage)
        do {
            _ = try await reader.readState(from: candidate, budget: exactBudget)
            Issue.record("Noncontiguous timing pages were accepted.")
        } catch TimingDatabaseReadError.nonContiguousPages {}
        try await containers.rewriteTimingPage(originalPage)
        #expect(await candidate.close() == .closed)
        var changedGate = inputs.gate
        changedGate.modules[0].nets[0].name = "changed-clk"
        let changedLogic = try await publish(.logic(.gate(changedGate, sourceRTL:
            LogicDatabaseFacetSourceBinding(sourceRevision: timingReceipt.candidateRevision, sourceFacet: .rtl, sourceRootDigest: rtlRoot))),
            at: timingReceipt.candidateRevision, operation: "change-gate", handle: handle)
        let changedLibrary = try StandardCellLibraryState(libraryID: "fixture-library", pdk: inputs.pdk,
            sourcePDK: PDKDatabaseFacetSourceBinding(sourceRevision: timingReceipt.candidateRevision, sourceRootDigest: pdkRoot),
            views: inputs.views, metadata: ["change": "library"])
        let libraryChange = try await publish(.library(changedLibrary), at: timingReceipt.candidateRevision,
            operation: "change-library", handle: handle)
        let changedParasitics = try ParasiticDatabaseState(
            sourceLayout: LayoutDatabaseFacetSourceBinding(sourceRevision: timingReceipt.candidateRevision, sourceRootDigest: layoutRoot),
            sourcePDK: PDKDatabaseFacetSourceBinding(sourceRevision: timingReceipt.candidateRevision, sourceRootDigest: pdkRoot),
            sourceArtifact: inputs.parasiticArtifact, parasitics: inputs.ir(resistance: 2))
        let parasiticChange = try await publish(.parasitic(changedParasitics), at: timingReceipt.candidateRevision,
            operation: "change-parasitics", handle: handle)
        for (receipt, dependency) in [(changedLogic, TimingFacetInvalidation.Dependency.logic),
                                     (libraryChange, .standardCellLibrary), (parasiticChange, .parasitics)] {
            let staleSnapshot = try await handle.openSnapshot(at: receipt.candidateRevision)
            defer { _ = await staleSnapshot.close() }
            let stale = try await reader.readState(from: staleSnapshot, budget: exactBudget)
            #expect(stale.timing == admitted && stale.invalidation?.dependency == dependency && !stale.isSemanticallyCurrent)
            #expect(stale.invalidation?.observedRevision == receipt.candidateRevision)
            #expect(await staleSnapshot.close() == .closed)
        }
        #expect(try await handle.resolve(.named(.main)) == handle.genesisRevision)
        let retainOperation = try DesignDatabaseOperationID(rawValue: "retain-timing")
        let claimID = try DesignRevisionRetentionID(rawValue: "exact-timing-input")
        let reason = try DesignRevisionRetentionReason(rawValue: "domain-input")
        let retention = DesignRevisionRetentionRequest(operationID: retainOperation, claimID: claimID,
            revision: timingReceipt.candidateRevision, reason: reason, evidenceDigest: document.facetRootDigest,
            requestDigest: try DesignRevisionRetentionDigest.retainingRequest(operationID: retainOperation,
                claimID: claimID, revision: timingReceipt.candidateRevision, reason: reason,
                evidenceDigest: document.facetRootDigest, using: SHA256ContentDigester()))
        guard case .applied = try await handle.retain(retention) else { throw TimingRuntimeTestError.expectedCommit }
        #expect(await handle.close() == .closed)
        #expect(await provider.close() == .closed)
        let reopenedProvider = DesignDatabaseRuntimeProvider(registration: registration,
            containerProvider: containers, authorizationSubjectScopeID: scope,
            creationRequestedAuthorization: DesignDatabaseAuthorizationGrantSet([.read]), authorizer: authorizer)
        let reopened = try await reopenedProvider.open(DesignDatabaseOpenRequest(locator: locator,
            expectedDatabaseID: databaseID, requiredFeatureCapabilities: capabilities,
            requestedAuthorization: DesignDatabaseAuthorizationGrantSet([.read])))
        defer {
            _ = await reopened.close()
            _ = await reopenedProvider.close()
        }
        let retained = try #require(await reopened.currentRetentionClaim(claimID: claimID))
        #expect(retained.revision == timingReceipt.candidateRevision && retained.ownerSubjectScopeID == scope)
        #expect(retained.generation == 1 && retained.state == .active)
        let retainedSnapshot = try await reopened.openSnapshot(at: retained.revision)
        defer { _ = await retainedSnapshot.close() }
        #expect(try await reader.readState(from: retainedSnapshot, budget: exactBudget) == current)
        #expect(await retainedSnapshot.close() == .closed)
        await authorizer.setReadAllowed(false)
        do {
            _ = try await reopened.openSnapshot(at: retained.revision)
            Issue.record("Revoked timing read admission opened a new snapshot.")
        } catch DesignDatabaseError.unauthorized {}
        #expect(await reopened.close() == .closed)
        #expect(await reopenedProvider.close() == .closed)
    }

    private func plan(_ mutation: TimingRuntimeMutation, at revision: DesignRevisionReference,
        handle: any DesignDatabaseHandle) async throws -> DesignMutationPlan {
        let snapshot = try await handle.openSnapshot(at: revision)
        defer { #expect(await snapshot.close() == .closed) }
        return try await mutation.compile(at: snapshot)
    }

    private func submission(_ plan: DesignMutationPlan, operation: String) throws -> DesignCommitSubmission {
        let operationID = try DesignDatabaseOperationID(rawValue: operation)
        return DesignCommitSubmission(operationID: operationID, plan: plan,
            requestDigest: try DesignMutationPlanDigest.request(operationID: operationID,
                planDigest: plan.planDigest, using: SHA256ContentDigester()))
    }

    private func publish(_ mutation: TimingRuntimeMutation, at revision: DesignRevisionReference,
        operation: String, handle: any DesignDatabaseHandle) async throws -> DesignCommitReceipt {
        let result = try await handle.submit(submission(plan(mutation, at: revision, handle: handle), operation: operation))
        guard case .committed(let receipt) = result else { throw TimingRuntimeTestError.unexpectedCommitResult(result) }
        return receipt
    }

    private func expectRefusal(_ mutation: TimingRuntimeMutation, at revision: DesignRevisionReference,
        operation: String, code: String, handle: any DesignDatabaseHandle) async throws {
        let request = try await submission(plan(mutation, at: revision, handle: handle), operation: operation)
        guard case .rejected(let rejection) = try await handle.submit(request),
              case .validationFailed(let diagnostics, _) = rejection.reason else { throw TimingRuntimeTestError.expectedRejection }
        #expect(diagnostics.contains { $0.code.rawValue == code })
        #expect(try await handle.commitStatus(operation: rejection.operation, requestDigest: request.requestDigest) == .rejected(rejection))
    }

    private func root(_ facet: DesignFacetID, in receipt: DesignCommitReceipt) throws -> ContentDigest {
        guard let root = receipt.facetRoots.first(where: { $0.facetID == facet })?.digest else { throw TimingRuntimeTestError.expectedRoot }
        return root
    }
}
