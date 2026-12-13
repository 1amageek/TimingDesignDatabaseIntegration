# Timing Database Runtime

## Purpose and Scope
Parent: [Package](../../DESIGN.md). No children. Own contribution, validated
materialization, exact timing reads and gate/library/parasitic-root invalidation.

## Responsibilities and Boundaries
Validate exact-base revision and source roots. DesignDatabase owns authenticated
admission, publication, retention and snapshot leases. TimingCore owns canonical
validation and source inventory laws; this adapter performs no STA computation or
cross-payload functional proof. Lower source adapters own their PDK/corner/net
admission when composing actual source facets.

## Related Designs
| Design | Relationship | Contract Used | Summary | Cautions |
|---|---|---|---|---|
| [Package](../../DESIGN.md) | parent | Host integration | Composes targets | Preserve declared profile |
| [Schema](../TimingDesignDatabaseSchema/DESIGN.md) | depends on | Canonical state/pages/plans | Supplies immutable payloads | Preserve v2 source inventory |
| [Database](../../../../Foundation/DesignDatabase/DESIGN.md) | depends on | Authenticated Runtime and exact leases | Owns revision authority | Public facade only |
| [Logic](../../../LogicDesignDatabaseIntegration/DESIGN.md) | depends on | Exact gate facet root | Source binding | No inferred actual-cell correspondence |
| [Library](../../../StandardCellLibraryDesignDatabaseIntegration/DESIGN.md) | depends on | Exact library root | Source binding | Lower owns PDK compatibility |
| [Parasitic](../../../ParasiticDesignDatabaseIntegration/DESIGN.md) | depends on | Optional exact IR root | Source inventory binding | Lower owns PDK/corner/net compatibility |

## Architecture
```text
exact gate/library/optional-parasitic roots + timing plan -> validate -> candidate
snapshot -> live Runtime scope -> bounded public pages -> byte/root/codec checks
    -> timing state + explicit dependency invalidation
```

## Contracts and Invariants
Facet absence is decided inside the public Runtime read scope, so closed snapshots
refuse absent facets. Authenticated handles own new snapshot read admission; no
immediate revocation of an already opened snapshot is added. Immutable caller
budget bounds pages, scan size and document bytes. Its default preserves 4,096
canonical 64-KiB pages; callers select positive representable limits. Declared and
cumulative payload bytes are admitted before retaining pages or reserving assembly
storage. Metadata, contiguous ordinals, complete bytes, exact root and canonical
codec validation remain mandatory. Existing exact-base root refusals and explicit
invalidation for each source remain unchanged; no latest substitution is used.

## Runtime Flows
A public compile/submit path validates source roots before immutable publication.
Reader lifetime enters the live scope before either absence or a page scan; after
complete canonical decoding, immutable facet roots determine invalidation.

## State, Ownership, and Lifecycle
Production readers/budgets are immutable Sendable values; page counters and buffer
are operation-local. Runtime owns leases; caller closes snapshots/providers.
Framework row decoding precedes adapter byte admission, so this owner makes no
claim about private decoder allocation. Fixture mutable container and read policy
are actor-owned; unique SQLite/artifact directories are removed after async cleanup.

## Failure, Concurrency, and Constraints
Typed byte/corruption failures never return a partial or default timing state.
No target-conditioned isolation is introduced. Both modules remain host-only;
Native SQLite evidence is not WASM/Embedded, STA numerical or process qualification.

## Verification and Change Impact
[Runtime tests](../../Tests/TimingDesignDatabaseIntegrationTests/TimingDatabaseRuntimeTests.swift)
own actual public SQLite closed-absence refusal, genuine lower facet publication,
exact dependency refusal, byte/integrity checks, each source invalidation, retained
exact reopening and revoked new snapshot admission. Framework security is disabled
only for isolated fixtures; this does not qualify production authorization policy.
Changes require Physical/Host exact-consumer verification. Existing schema tests
remain the source inventory v2 owner and do not manufacture approximation evidence.
