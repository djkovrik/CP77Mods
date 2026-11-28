# Supported binary layout

Checked against local WolvenKit sources and game 2.5 saves. This is the reader's supported layout, not a claim about every save version. Multibyte integers are little-endian.

## Source navigation for extensions

Within a WolvenKit checkout, consult:

- `WolvenKit.RED4.Save/IO/CyberpunkSaveReader.cs`: header, node table, dispatch; inspect its game-version guard.
- `WolvenKit.RED4.Save/Helper/Compression.cs`: FZLC blocks and virtual decompressed offsets.
- `WolvenKit.Core/Extensions/BinaryReaderExtensions.cs`: signed VLQ and length-prefixed names.
- `WolvenKit.RED4.Save/Parser/PackageParser.cs`, `WolvenKit.RED4.Archive/IO/RedPackageReader.cs` and `.File.cs`: wrapper, names, handles and value encodings.
- `WolvenKit.RED4.Archive/Buffer/RedPackageStructs.cs`: descriptors.
- `WolvenKit.RED4.Save/Parser/PersistencySystem2Parser.cs`: native PS envelopes and property hashes.

Use the project's source aliases to locate an existing checkout. Upstream: [WolvenKit](https://github.com/WolvenKit/WolvenKit). The bundled reader itself needs no WolvenKit installation.

## CSAV node table

File bytes start with `VASC` (little-endian CSAV magic) and end with `ENOD`. The uint32 at EOF-8 points into the **compressed source file** to `EDON`, followed by the node table.

Count and names use signed VLQ: first byte sign 0x80, continuation 0x40, six payload bits; subsequent bytes use 0x80 continuation and seven payload bits. For names, a negative length is a UTF-8 byte count, positive is a UTF-16LE character count. A node contains name, int32 next_id, child_id, offset, size. The table ends at EOF-8. Use declared nodes instead of searching for class-name strings.

## Compression and virtual offsets

The supported layout has `FZLC` at byte 25, uint32 block count at 29 and triples `(file_offset, compressed_size, decompressed_size)` at 33. A compressed block starts with `4ZLX`, uint32 decoded size, then an LZ4 block. Otherwise a raw block has equal compressed and decoded sizes.

**Critical:** construct the virtual decompressed buffer with zero padding equal to the first block's file offset, then decoded blocks in order. Node offsets address that virtual buffer. Concatenating decoded payloads without this prefix shifts every node. The zeros are offset alignment, not decoded game data.

Validate table bounds, output lengths and back-reference offsets. LZ4 matches can overlap their output; a simple non-repeating slice is not a decoder. Enforce output size before expanding literals/matches. The original decoder was independently compared with installed K4os LZ4: the complete decompressed SHA256 matched. Two scripts sharing the same decoder are not independent validation.

## ScriptableSystemsContainer / RED package

At the node offset consume uint32 node ID and uint32 package size. The package begins with uint16 version, uint16 section count, uint32 component count, then section offsets. The bundled reader accepts only tested v4/six-section packages.

After four offsets (name descriptors, name data, chunk descriptors, chunk data), consume uint32 root count and root IDs (8 bytes each). Relative section addresses use the base **after the root list**, not the save or package start.

- Name descriptor: low 24 bits relative offset, high eight bits byte length including null terminator.
- Chunk descriptor: uint32 class-name index, uint32 relative data offset.
- Class: uint16 field count, then `(uint16 name index, uint16 type index, uint32 offset relative to this class)` per field. Serialized names may differ from source names: `m_mappins` appears as `mappins`. Discover them using `--system`.
- `array:handle:SomeClass`: uint32 count plus int32 **zero-based** chunk indices; -1 is null. Check referenced chunk types. Counting every chunk of a class is not counting the target array's members.
- The reader bounds selected values using the observed monotonic chunk/field layout. Reject another layout for source investigation rather than silently interpreting it.

### Value encodings

- Bool: one byte. Missing, present 0 and present 1 are separate observations. Only code can establish a missing field's default.
- entEntityID: structured value containing a full uint64 `hash`.
- Vector4: structured float32 X/Y/Z/W fields; not four consecutive floats at the outer field offset. Validate finite values.
- **NodeRef here is int16 UTF-8 byte length plus bytes**, not a uint64 hash. Other serialization contexts use different NodeRef encodings.
- TweakDBID is uint64 in v4; older package versions can use strings. Extending the version allowlist alone is unsafe.
- The examined drop-point and fast-travel classes do not persist runtime NewMappinID handles. Disk records cannot establish live marker visibility.

## PersistencySystem2 envelopes

Skip node ID; read uint32 ID-count and that many uint32 IDs, then an unknown uint32 and uint32 entry count. Each entry starts with uint64 persistent ID. Zero means an empty entry; otherwise read uint64 class hash, uint32 payload size and payload bytes. Traversal must end at the node boundary.

The inspected class hashes use FNV-1a 64-bit. `--ps-class` finds matching envelopes and records full IDs, payload size/hash. It does **not** decode arbitrary payload properties. No matching entry, an entry with zero-byte payload, and a nonempty payload are distinct.

For Codeware request `DynamicEntitySystemPS`. A present envelope with empty payload does not establish the failing callback or a framework defect. Extending payload decoding requires the actual class schema and native serialization rules. String occurrences inside payloads are exploratory evidence only.
