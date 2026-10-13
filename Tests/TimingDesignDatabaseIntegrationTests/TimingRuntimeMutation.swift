import CircuiteFoundation
import DesignDatabaseCore
import LogicDesignDatabaseSchema
import ParasiticDesignDatabaseSchema
import PDKDesignDatabaseSchema
import LayoutDesignDatabaseSchema
import StandardCellLibraryDesignDatabaseSchema
import TimingDesignDatabaseSchema

/// Uses each domain's public compiler against one live exact base snapshot.
enum TimingRuntimeMutation: Sendable {
    case pdk(PDKDatabaseProcessState)
    case layout(LayoutDatabaseState)
    case library(StandardCellLibraryState)
    case parasitic(ParasiticDatabaseState)
    case logic(LogicDatabaseImport)
    case timing(TimingDatabaseState)

    func compile(at snapshot: any DesignReadSnapshot) async throws -> DesignMutationPlan {
        switch self {
        case .pdk(let state):
            return try PDKDatabaseMutationPlanCompiler().compile(state,
                segmentID: DesignMutationPlanSegmentID(rawValue: "pdk"), databaseID: snapshot.revision.databaseID,
                baseRevision: snapshot.revision, designSchemaBundleDigest: snapshot.designSchemaBundleDigest,
                dependencyRootDigest: snapshot.dependencyRootDigest,
                semanticDependencyGraphDigest: snapshot.semanticDependencyGraphDigest,
                sourceEvidenceDigest: state.manifestArtifact.digest)
        case .layout(let state):
            return try LayoutDatabaseMutationPlanCompiler().compile(state,
                segmentID: DesignMutationPlanSegmentID(rawValue: "layout"), databaseID: snapshot.revision.databaseID,
                baseRevision: snapshot.revision, designSchemaBundleDigest: snapshot.designSchemaBundleDigest,
                dependencyRootDigest: snapshot.dependencyRootDigest,
                semanticDependencyGraphDigest: snapshot.semanticDependencyGraphDigest,
                sourceEvidenceDigest: state.sourceArtifact.digest)
        case .library(let state):
            return try StandardCellLibraryMutationPlanCompiler().compile(state,
                segmentID: DesignMutationPlanSegmentID(rawValue: "library"), databaseID: snapshot.revision.databaseID,
                baseRevision: snapshot.revision, designSchemaBundleDigest: snapshot.designSchemaBundleDigest,
                dependencyRootDigest: snapshot.dependencyRootDigest,
                semanticDependencyGraphDigest: snapshot.semanticDependencyGraphDigest,
                sourceEvidenceDigest: state.sourcePDK.sourceRootDigest)
        case .parasitic(let state):
            return try ParasiticDatabaseMutationPlanCompiler().compile(state,
                segmentID: DesignMutationPlanSegmentID(rawValue: "parasitic"), databaseID: snapshot.revision.databaseID,
                baseRevision: snapshot.revision, designSchemaBundleDigest: snapshot.designSchemaBundleDigest,
                dependencyRootDigest: snapshot.dependencyRootDigest,
                semanticDependencyGraphDigest: snapshot.semanticDependencyGraphDigest,
                sourceEvidenceDigest: state.sourceArtifact.digest)
        case .timing(let state):
            return try TimingDatabaseMutationPlanCompiler().compile(state,
                segmentID: DesignMutationPlanSegmentID(rawValue: "timing"), databaseID: snapshot.revision.databaseID,
                baseRevision: snapshot.revision, designSchemaBundleDigest: snapshot.designSchemaBundleDigest,
                dependencyRootDigest: snapshot.dependencyRootDigest,
                semanticDependencyGraphDigest: snapshot.semanticDependencyGraphDigest,
                sourceEvidenceDigest: state.designArtifact.digest)
        case .logic(let value):
            return try await LogicDatabaseMutationPlanCompiler().compile(value,
                segmentID: DesignMutationPlanSegmentID(rawValue: "logic"), baseSnapshot: snapshot,
                sourceEvidenceDigest: LogicDatabaseCanonicalDocument(importValue: value).facetRootDigest)
        }
    }
}
