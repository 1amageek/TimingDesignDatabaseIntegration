# TimingDesignDatabaseIntegration

Host-only DesignDatabase integration for timing design, constraints, libraries,
parasitics, and exact dependency bindings.

## Responsibility

| This package owns | This package does not own |
|---|---|
| `TimingDesignDatabaseSchema`: canonical timing state, validation, source contracts, and paging | STA, signal-integrity analysis, or Liberty parsing |
| `TimingDesignDatabaseRuntimeAdapter`: exact-base plan compilation and bounded snapshots | Database provider/workspace selection |
| Exact logic, standard-cell, and parasitic binding admission | Timing verdict or production qualification evidence |
| Stale-binding rejection before candidate publication | Approval, promotion, or release policy |

Timing results remain exact-revision evidence.

## Verification

```bash
swift build --build-tests -j 4 \
  -Xswiftc -Xfrontend -Xswiftc -disable-round-trip-debug-types
```
