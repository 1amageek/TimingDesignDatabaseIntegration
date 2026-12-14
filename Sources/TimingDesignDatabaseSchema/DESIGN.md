# Timing Database Schema

## Purpose and Scope
Parent: [Package](../../DESIGN.md). No children. Own canonical TimingCore state,
exact source bindings, codec, immutable pages and mutation plans.

## Responsibilities and Boundaries
Retain timing design, constraints, libraries and complete parasitic source inventory
with their input content identities. TimingCore owns canonical semantic validation;
DesignDatabase owns persistence, identities and candidate publication.

## Related Designs
| Design | Relationship | Contract Used | Summary | Cautions |
|---|---|---|---|---|
| [Package](../../DESIGN.md) | parent | Host-only integration | Composes targets | No portable dependency reversal |
| [Runtime](../TimingDesignDatabaseRuntimeAdapter/DESIGN.md) | used by | Codec/pages/plans | Publishes validated state | Preserve exact roots |
| [TimingCore](../../../../Products/TimingEngine/Sources/TimingCore/DESIGN.md) | depends on | Canonical validator and v2 inventories | Owns domain meanings | Persisted values do not prove STA |
| [Logic schema](../../../LogicDesignDatabaseIntegration/Sources/LogicDesignDatabaseSchema/DESIGN.md) | depends on | Exact gate binding | Names logical source | No actual-cell proof from draft gate state |
| [Library schema](../../../StandardCellLibraryDesignDatabaseIntegration/Sources/StandardCellLibraryDesignDatabaseSchema/DESIGN.md) | depends on | Exact library binding | Names library source | Preserve content identity |
| [Parasitic schema](../../../ParasiticDesignDatabaseIntegration/Sources/ParasiticDesignDatabaseSchema/DESIGN.md) | depends on | Optional exact parasitic binding | Names source inventory | Binding/data occur together |

## Architecture
```text
TimingCore values + exact gate/library/optional-parasitic bindings
    -> canonical codec -> immutable pages -> one-database plan
```

## Contracts and Invariants
Existing TimingDatabaseState schema v2 requires all dependencies to name one
revision, gate source facet, paired optional parasitic data/binding, input Verilog
and SDC content identities and TimingCore-valid canonical state. Source inventory
v2 retains CAP identities, endpoints, owners, declarations and values; the schema
performs no equipotential reduction. The registration v1, binding manifest,
64-KiB page layout and all persisted models remain unchanged.

## Verification and Change Impact
[Schema tests](../../Tests/TimingDesignDatabaseIntegrationTests/TimingDatabaseSchemaTests.swift)
own canonical v2 roundtrip, aliases/constants, complete distributed parasitic
inventory and invalid constraint/binding refusal. Runtime tests own persisted
exact dependency admission. Changes require downstream Physical/Host checks.

## Distributed SPEF inventory

| TimingCore input | Canonical state and readback |
| --- | --- |
| Version 3 | Preserve delimiter, endpoint owners, complete RES and CAP records including source IDs and lines, declared capacitance and resistance inventory. Sort networks by name, CAP and RES by source, connections by endpoint. |
| Version 2 | Preserve an already canonical inventory and its legacy version. Refuse noncanonical order when normalization would promote a legacy record to distributed topology. |

Two routes with the same totals but different edges must have different
canonical bytes. Preserve exact zero resistance. Unresolved scoped pins must
fail SPEF ownership admission before publication. The pure projection uses
the existing document limits, O(n) transient storage and O(n log n) sorting.
It adds no runtime state. Schema tests check delimiter, topology, legacy
identity and ordering. The runtime suite reads a declared connection pair
through a bounded SQLite snapshot and a retained revision after reopening.
