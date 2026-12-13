# Timing DesignDatabase Integration

## Purpose and Scope

Host-only package integrating canonical TimingCore values with exact database
facets. Parent: [LSI](../../DESIGN.md). Existing schema and runtime-adapter targets
retain their public responsibilities. Child designs own schema and Runtime details.

Children: [Schema](Sources/TimingDesignDatabaseSchema/DESIGN.md),
[Runtime](Sources/TimingDesignDatabaseRuntimeAdapter/DESIGN.md).

## Responsibilities and Boundaries

The schema validates and canonically encodes timing state with exact logic,
library and optional parasitic facet bindings. The runtime adapter validates
candidate publication against the exact base revision and dependency roots.
TimingEngine owns timing semantics; DesignDatabase owns database persistence.

## Related Designs

| Design | Relationship | Contract Used | Summary | Cautions |
|---|---|---|---|---|
| [LSI](../../DESIGN.md) | parent | Domain integration boundary | Host-only composition | Portable engines remain independent |
| [TimingEngine](../../Products/TimingEngine/DESIGN.md) | depends on | TimingCore value types and canonical validator | Domain state admission | Adopt the same exact revision as the composing host |
| [DesignDatabase](../../Foundation/DesignDatabase/DESIGN.md) | depends on | Exact revision, facet and candidate validation | Immutable state publication | Exact base and source roots remain required |
| [Xcircuite](../../Platform/Xcircuite/DESIGN.md) | used by | Schema and runtime adapter products | Host composition | Revision requirements must resolve without overrides |

## Architecture

```text
TimingCore + exact source facet bindings -> TimingDesignDatabaseSchema
    -> TimingDesignDatabaseRuntimeAdapter -> DesignDatabase candidate validation
```

## Contracts and Invariants

Source bindings retain one exact base revision and exact facet roots.
[Package.swift](Package.swift) is the authority for the exact dependency closure
shared with Xcircuite. Adopted TimingEngine contracts include
[TimingCore strict source characterization](../../Products/TimingEngine/Sources/TimingCore/DESIGN.md).
Domain semantics remain owned by those dependencies; this package preserves its
schema semantics while the [Runtime owner](Sources/TimingDesignDatabaseRuntimeAdapter/DESIGN.md)
defines bounded authenticated reads. Transitive dependency source and behavior
remain under their own owners.

[Schema](Sources/TimingDesignDatabaseSchema/DESIGN.md) owns canonical state and
source inventory contracts; [Runtime](Sources/TimingDesignDatabaseRuntimeAdapter/DESIGN.md)
owns exact dependency admission, bounded reads and explicit invalidation.

## Verification and Change Impact

The package manifest consumes the [CoreSpice host deployment contract](../../Products/CoreSpice/DESIGN.md#responsibilities-and-boundaries) through its exact dependency closure. Changes to that contract require resolution and affected host-product verification.

Manifest inspection checks every exact requirement before host resolution.
Xcircuite compiles and exercises the consumed products against that closure.
Existing schema/runtime behavioral tests own state admission and publication;
dependency source-contract changes require the corresponding composing host
verification and remain distinct from process qualification.

Schema version and source inventory verification are owned by the [schema design](Sources/TimingDesignDatabaseSchema/DESIGN.md#verification-and-change-impact).

## Exact PDK Identity Dependency Adoption

[Package.swift](Package.swift) owns the exact revisions consumed by this package.
This adoption consumes the updated PDKCore product directly or transitively.
[Checked PDK identity values](../../Foundation/PDKKit/Sources/PDKCore/Identity/DESIGN.md)
and their immutable schema-2 representation remain owned by the lower contract.
Manifest discovery/exact loading remains owned by
[PDKDiscovery](../../Foundation/PDKKit/Sources/PDKDiscovery/ManifestLoading/DESIGN.md).
Transitive revisions must agree with the composing Xcircuite graph without overrides.
This dependency change preserves this package's domain implementation; lower
behavioral evidence and host identity/provenance tests establish the consumed
contract, not process qualification or unexecuted domain test coverage.

## Actual-Cell Host Contract Adoption

The exact dependency closure consumes validated host serialization and checked actual-cell Runtime contracts. Legacy domain state remains under its existing owner; no stored structure or execution status becomes functional proof. The package manifest owns revision identity. Resolution and composing host integration verify dependency adoption; semantic evidence remains owned by the changed lower components.

The [schema design](Sources/TimingDesignDatabaseSchema/DESIGN.md) consumes TimingCore canonical models and owns codec verification. The [Runtime design](Sources/TimingDesignDatabaseRuntimeAdapter/DESIGN.md) consumes exact source bindings; stored state grants no STA or functional proof.

## Final Dependency Floor Compatibility

[Package.swift](Package.swift) owns the final exact lower dependency selectors.
Canonical timing/source-inventory and database source contracts remain unchanged.
The existing public SQLite `exactDependenciesPublicationAndBoundedReadLifecycle`
method composes six lower contributions and verifies exact source-root/revision
correspondence, optional parasitic absence/presence, explicit invalidation, bounded
live reads, retained exact reopening and authorization. Existing schema/reader
evidence remains valid. This adoption changes no model, codec, source inventory,
facet or STA law; stored canonical timing evidence does not qualify numerical STA
or a manufacturing process.

The exact Logic database integration selector now consumes the lower LogicEngine
closure after retirement of its legacy logical representation and CLI. This
package uses current LogicIR RTL/gate models and preserves its existing schema,
reader and source-binding contracts. The same public SQLite method verifies this
caller compatibility; unchanged domain proofs remain owned by their original
components and are not expanded by this dependency adoption.
