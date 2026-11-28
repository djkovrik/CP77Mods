# Interpreting save/load evidence

## Identity and ownership

For drop points, compare actual array members using full owner IDs and positions. Report total rows, null references, unique IDs, repeated owner rows and unique positions separately. Thousands of records can have different owners at a few repeated positions: deduplication by owner would change nothing.

Game EntityID.GetHash exposes low 32 bits; use the full value (EntityID.ToHash through Codeware when instrumenting). Keep hexadecimal IDs intact in JSON/JavaScript: JS Number cannot exactly represent every uint64.

The local RED4extSDK used in the investigation defines dynamic IDs as `0 < id <= 0xFFFFFF` and persistable IDs as `9000000 <= id < 10000000`. These are versioned SDK rules, not mod ownership evidence. Native EntityID.IsDynamic is the gameplay predicate. Missing Codeware tags / IsManaged=false may mean an orphan, an unmanaged entity, or a system not yet ready.

Position is not identity. A vanilla static drop point can share a position with a mod replacement; this happened at Eisenhower. Small configuration/save differences can be float32 rounding. A tolerance is task-specific evidence grouping, not permission to delete objects. The Delivery investigation's 1 cm criterion and counts 127/128/19 are not generic save rules.

## Persistence

Preserve missing field, present false and present true separately. Check intended defaults in the owning class. True in two files establishes serialized state across the tested chain; without a trace it does not independently prove a callback's invocation count. Inspect the early-return guard too.

`persistSpawn=true` alone need not preserve an entity's ID. In reviewed Codeware code, `persistState=false` restores a spawn with a new transient ID. With `persistState=true`, compare real saved/restored IDs instead of trusting configuration alone.

Compare PS size/hash alongside logical owners. Nonempty or unchanged payload proves persisted bytes, not that every runtime object attached. A previously empty PS can recover after another defect is removed; do not overstate causality.

A one-time migration removes historical data once. Its completion flag may prevent repair of future identity churn. Distinguish historical cleanup, prevention of new registrations, and recurring cleanup.

## Fast travel and visibility

Compare full `(pointRecord, markerRef)` identities, not only totals or requesterID. A requester can be missing/zero. Ordinary metro/quest registration during loading can change saved membership.

The examined vanilla restore walks saved nodes and checks record conditions; it does not imply unlocking the whole game catalog. Inspect registration/fact-writing paths and node identities before claiming that a mod opens points.

Mappin registration is asynchronous. A returned nonzero handle may initially be absent from the live registry. Check after session readiness/recovery and corroborate with the user's map observation. GetAllMappins copies the native registry: collect/index once per diagnostic snapshot, not once per marker. A disappearance threshold is not proof of the native queue's exact capacity.

## Chain reports

For each supplied transition report flag presence/value, collection deltas, added/removed identities, preserved positions and relevant native payload evidence. Retain source SHA256 and name the files actually parsed. A deleted intermediate save cannot be reconstructed from a prior count-only report. Runtime state after loading is not a second on-disk save unless that file was supplied.

Keep targeted reports in the project's research directory. Do not copy unrelated inventory/messages to a report. Preserve originals when parsing is unsupported; do not turn partial evidence into a save repair.
