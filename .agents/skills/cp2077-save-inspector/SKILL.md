---
name: cp2077-save-inspector
description: Inspect and compare Cyberpunk 2077 sav.dat files read-only to diagnose saved registrations, persistent flags, entity IDs, and mod-state persistence. Use for CSAV parsing and save/load evidence, not archive resources or direct save editing.
---

# Cyberpunk Save Inspector

Use the bundled Python reader for targeted evidence from saves. It has no external dependencies and writes reports only. Its tested scope is the CSAV/FZLC layout used by the examined game 2.5 saves, RED package v4 with six sections, selected ScriptableSystemsContainer fields, and PersistencySystem2 entry envelopes. It is not a universal save editor.

## Workflow

1. Identify the supplied saves and the question: collection growth, stable entity identity, a saved field, or native persistent-state payload. Inspect only the relevant systems; source files remain untouched.
2. Run `scripts/inspect_save.py inspect` with the selectors below. With no selectors it returns format/source metadata. `--system` lists a unique package class's fields before you choose one. Reports retain the source SHA256 and distinguish missing systems/fields from present values.
3. For a load/save chain, inspect each save with the same selectors, then use `compare` on the resulting JSON reports. It compares collection membership and multiplicity, not just totals. Report which transitions were actually checked.
4. Relate disk evidence to code and runtime observations using [interpretation.md](references/interpretation.md). A persistent field in a save does not by itself prove a callback ran or a marker is visible.

PowerShell examples; replace placeholders with actual paths:

```powershell
python -B "<skill>/scripts/inspect_save.py" inspect "<save>/sav.dat" --system DropPointSystem --output "<research>/fields.json"
python -B "<skill>/scripts/inspect_save.py" inspect "<save>/sav.dat" --drop-points --fast-travel --field DropPointSystem.vadLegacyMappinsCleaned --ps-class DynamicEntitySystemPS --output "<research>/snapshot.json"
python -B "<skill>/scripts/inspect_save.py" compare "<research>/before.json" "<research>/after.json" --output "<research>/comparison.json"
```

`--field` and `--ps-class` are repeatable; field selectors split at the last dot so namespaced classes work. The Delivery field above is an example, not a required field or automatic cleanup criterion. Supported values include Bool, numeric primitives, EntityID, Vector4, NodeRef, and handle-array indices. Selected drop-point and fast-travel modes decode their actual array references. IDs use full hexadecimal strings; retain all 64 bits.

Outputs use exclusive creation: choose a new report filename instead of overwriting evidence. Inspection refuses an output inside the input save directory. Output parents must already exist; use the project's research directory when available. Decompression stays in memory, limited to 512 MiB. Invoke with `-B` to avoid helper caches; optimized Python (`-O`) is rejected because it disables format assertions.

## When the reader cannot answer

Read [format.md](references/format.md) before extending the parser or interpreting a format error. Unsupported package versions, layouts, or selected value types must be investigated against matching WolvenKit sources; they are not proof of save corruption. Preserve the original and extend only the needed decoder. Validate an extension on real user-authorized fixtures and boundary checks. For a changed compression implementation, compare decompressed bytes with an independent decoder such as the installed WolvenKit/K4os LZ4 library.

Do not reuse a whole old WolvenKit reader blindly: the local reader examined during development hard-coded a game 1.5 version check and rejected valid game 2.5 saves. Check the installed source/version gate first. If the project defines tool/source aliases in AGENTS.md, resolve them there rather than copying machine paths into this skill.

This skill supplies no mutation workflow. A request to inspect or diagnose does not authorize rewriting saves, installing dependencies, or running a game/editor. Duplicate positions, a large collection, or a missing Codeware tag alone do not justify deleting records.
