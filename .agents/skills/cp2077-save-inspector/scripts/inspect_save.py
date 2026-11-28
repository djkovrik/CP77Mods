"""Read-only targeted CSAV/RED package inspection, based on local WolvenKit sources.

The supported chunk format is independently checked against the installed K4os
LZ4 decoder. No writes to the save directory or decompressed files are needed.
"""
import argparse
import collections
import hashlib
import json
import math
import pathlib
import struct
import sys

if not __debug__:
    raise RuntimeError("Run without -O: format validation assertions must remain enabled")

MAX_BYTES = 512 * 1024 * 1024


class Reader:
    def __init__(self, data, position=0):
        self.data, self.pos = data, position

    def read(self, fmt):
        values = struct.unpack_from('<' + fmt, self.data, self.pos)
        self.pos += struct.calcsize('<' + fmt)
        return values[0] if len(values) == 1 else values

    def vlq(self):
        first = self.read('B')
        value, shift, more = first & 63, 6, first & 64
        while more:
            assert shift <= 27
            byte = self.read('B')
            value |= (byte & 127) << shift
            shift += 7
            more = byte & 128
        return -value if first & 128 else value

    def string(self):
        length = self.vlq()
        size = abs(length) * (2 if length > 0 else 1)
        value = self.data[self.pos:self.pos + size].decode('utf-16le' if length > 0 else 'utf-8')
        assert self.pos + size <= len(self.data)
        self.pos += size
        return value


def save_nodes(data):
    assert data[:4] == b'VASC' and data[-4:] == b'ENOD'
    offset = struct.unpack_from('<I', data, len(data) - 8)[0]
    r = Reader(data, offset)
    assert r.read('4s') == b'EDON'
    count = r.vlq()
    assert 0 <= count <= 1000000
    nodes = []
    for _ in range(count):
        name = r.string()
        next_id, child_id, position, size = r.read('iiii')
        nodes.append(dict(name=name, next_id=next_id, child_id=child_id, offset=position, size=size))
    assert r.pos == len(data) - 8
    return nodes


class Package:
    def __init__(self, data, node):
        self.data = data
        r = Reader(data, node['offset'])
        self.node_id, self.size = r.read('II')
        self.start = r.pos
        self.version, self.sections, self.components = r.read('HHI')
        assert (self.version, self.sections) == (4, 6), "Supported RED package layout: version 4, sections 6"
        name_desc, name_data, chunk_desc, chunk_data = r.read('IIII')
        roots = r.read('I')
        r.pos += roots * 8
        self.base = r.pos
        assert self.start + self.size <= node['offset'] + node['size']
        assert self.base <= self.start + self.size
        assert 0 <= name_desc <= name_data <= chunk_desc <= chunk_data <= self.start + self.size - self.base
        assert (name_data - name_desc) % 4 == 0 and (chunk_data - chunk_desc) % 8 == 0
        self.names = []
        for pos in range(name_desc, name_data, 4):
            descriptor = struct.unpack_from('<I', data, self.base + pos)[0]
            offset, size = descriptor & 0xffffff, descriptor >> 24
            assert size > 0 and name_data <= offset and offset + size <= chunk_desc
            value = data[self.base + offset:self.base + offset + size]
            assert value[-1:] == b'\0'
            self.names.append(value[:-1].decode('utf-8'))
        self.chunks = []
        for pos in range(chunk_desc, chunk_data, 8):
            type_id, offset = struct.unpack_from('<II', data, self.base + pos)
            assert type_id < len(self.names)
            self.chunks.append((self.names[type_id], self.base + offset))
        self.end = self.start + self.size
        assert [pos for _, pos in self.chunks] == sorted(set(pos for _, pos in self.chunks)), 'Unsupported chunk ordering'
        assert all(self.base + chunk_data <= pos < self.end for _, pos in self.chunks)

    def fields(self, offset):
        r = Reader(self.data, offset)
        count = r.read('H')
        result = {}
        for _ in range(count):
            name_id, type_id, relative = r.read('HHI')
            assert name_id < len(self.names) and type_id < len(self.names)
            position = offset + relative
            assert offset + 2 + count * 8 <= position < self.end
            name = self.names[name_id]
            assert name not in result, 'Duplicate serialized field name'
            result[name] = (self.names[type_id], position)
        return result

    def value(self, type_name, offset):
        primitives = {'Uint64': 'Q', 'Int64': 'q', 'Uint32': 'I', 'Int32': 'i',
                      'Float': 'f', 'Bool': 'B', 'TweakDBID': 'Q', 'CRUID': 'Q'}
        if type_name in primitives:
            return struct.unpack_from('<' + primitives[type_name], self.data, offset)[0]
        if type_name == 'NodeRef':
            length = struct.unpack_from('<h', self.data, offset)[0]
            assert 0 <= length and offset + 2 + length <= self.end
            return self.data[offset + 2:offset + 2 + length].decode('utf-8')
        if type_name.startswith('array:handle:'):
            count = struct.unpack_from('<I', self.data, offset)[0]
            assert offset + 4 + count * 4 <= self.end
            pointers = list(struct.unpack_from('<' + 'i' * count, self.data, offset + 4))
            for pointer in pointers:
                assert pointer == -1 or (0 <= pointer < len(self.chunks) and self.chunks[pointer][0] == type_name[13:])
            return pointers
        if type_name in ('entEntityID', 'Vector4'):
            return {name: self.value(*field) for name, field in self.fields(offset).items()}
        raise ValueError(('Unsupported target field', type_name, offset))

    def target(self, type_name):
        targets = [(i, offset) for i, (name, offset) in enumerate(self.chunks) if name == type_name]
        assert len(targets) == 1
        index, offset = targets[0]
        return index, self.fields(offset)


def lz4_block(data, expected):
    result = bytearray()
    r = Reader(data)
    while r.pos < len(data):
        token = r.read('B')
        literals = token >> 4
        if literals == 15:
            while True:
                extension = r.read('B')
                literals += extension
                if extension != 255:
                    break
        assert r.pos + literals <= len(data)
        assert len(result) + literals <= expected
        result.extend(data[r.pos:r.pos + literals])
        r.pos += literals
        if r.pos == len(data):
            break
        offset = r.read('H')
        assert 0 < offset <= len(result)
        length = (token & 15) + 4
        if token & 15 == 15:
            while True:
                extension = r.read('B')
                length += extension
                if extension != 255:
                    break
        assert len(result) + length <= expected
        sequence = result[-offset:]
        result.extend((sequence * ((length + offset - 1) // offset))[:length])
        assert len(result) <= expected
    assert len(result) == expected
    return result


def decompress(data):
    assert data[25:29] == b'FZLC'
    count = struct.unpack_from('<I', data, 29)[0]
    assert 0 < count < 4096
    entries = [struct.unpack_from('<III', data, 33 + i * 12) for i in range(count)]
    assert 33 + count * 12 <= entries[0][0] <= len(data)
    assert entries[0][0] + sum(e[2] for e in entries) <= MAX_BYTES, 'Decompressed save exceeds reader memory limit'
    result = bytearray(entries[0][0])
    for offset, compressed, size in entries:
        assert offset >= entries[0][0] and compressed > 0
        assert 0 < size <= 1048576 and offset + compressed <= len(data)
        if data[offset:offset + 4] == b'4ZLX':
            assert struct.unpack_from('<I', data, offset + 4)[0] == size
            result.extend(lz4_block(data[offset + 8:offset + compressed], size))
        else:
            assert compressed == size
            result.extend(data[offset:offset + size])
    return result


def fnv1a64(text):
    value = 14695981039346656037
    for byte in text.encode('utf-8'):
        value = ((value ^ byte) * 1099511628211) & 0xffffffffffffffff
    return value


def unique_node(nodes, name):
    matches = [node for node in nodes if node['name'] == name]
    assert len(matches) <= 1, f'Ambiguous save node: {name}'
    return matches[0] if matches else None


def class_fields(package, name):
    matches = [i for i, (kind, _) in enumerate(package.chunks) if kind == name]
    assert len(matches) <= 1, f'Class selector is not unique: {name}'
    return chunk_fields(package, matches[0]) if matches else None


def bounded_fields(package, offset, end):
    fields = package.fields(offset)
    offsets = sorted(pos for _, pos in fields.values())
    assert len(offsets) == len(set(offsets)), 'Overlapping field offsets'
    assert all(offset <= pos < end for pos in offsets), 'Field outside its class'
    limits = dict(zip(offsets, offsets[1:] + [end]))
    return {name: (kind, pos, limits[pos]) for name, (kind, pos) in fields.items()}


def chunk_fields(package, index):
    end = package.chunks[index + 1][1] if index + 1 < len(package.chunks) else package.end
    return bounded_fields(package, package.chunks[index][1], end)


def decode(package, kind, offset, end):
    formats = {'Uint64': 'Q', 'Int64': 'q', 'Uint32': 'I', 'Int32': 'i',
               'Uint16': 'H', 'Int16': 'h', 'Uint8': 'B', 'Int8': 'b',
               'Float': 'f', 'Double': 'd', 'Bool': 'B', 'TweakDBID': 'Q', 'CRUID': 'Q'}
    if kind in formats:
        fmt = '<' + formats[kind]
        assert offset + struct.calcsize(fmt) <= end
        value = struct.unpack_from(fmt, package.data, offset)[0]
        if kind == 'Bool':
            assert value in (0, 1), 'Invalid Bool'
            return bool(value)
        if isinstance(value, float):
            assert math.isfinite(value), 'Non-finite selected numeric field'
        return value
    if kind in ('entEntityID', 'Vector4'):
        return {name: decode(package, *field) for name, field in bounded_fields(package, offset, end).items()}
    if kind == 'NodeRef':
        assert offset + 2 <= end
        length = struct.unpack_from('<h', package.data, offset)[0]
        assert length >= 0 and offset + 2 + length <= end
        return package.data[offset + 2:offset + 2 + length].decode('utf-8')
    if kind.startswith('array:handle:'):
        assert offset + 4 <= end
        count = struct.unpack_from('<I', package.data, offset)[0]
        assert offset + 4 + count * 4 <= end
        return package.value(kind, offset)
    raise ValueError(f'Unsupported selected field type: {kind}')


def select_field(package, fields, name, expected):
    assert name in fields, f'Missing required field: {name}'
    assert fields[name][0] == expected, f'Unexpected type of {name}: {fields[name][0]}'
    return decode(package, *fields[name])


def id_hex(value):
    return f'{value:016X}'


def drop_points(package):
    fields = class_fields(package, 'DropPointSystem')
    if fields is None:
        return dict(present=False)
    refs = select_field(package, fields, 'mappins', 'array:handle:DropPointMappinRegistrationData')
    rows = []
    for reference in refs:
        if reference == -1:
            rows.append(None)
        else:
            fields = chunk_fields(package, reference)
            owner = select_field(package, fields, 'ownerID', 'entEntityID')
            position = select_field(package, fields, 'position', 'Vector4')
            assert set(owner) == {'hash'} and set(position) == {'X', 'Y', 'Z', 'W'}
            rows.append(dict(owner=id_hex(owner['hash']), position=[position[a] for a in ('X','Y','Z','W')]))
    defined = [row for row in rows if row is not None]
    unique = len({row['owner'] for row in defined})
    return dict(present=True, count=len(rows), null_rows=len(rows)-len(defined), unique_owners=unique,
                repeated_owner_rows=len(defined)-unique,
                unique_positions=len({tuple(row['position']) for row in defined}), rows=rows)


def fast_travel(package):
    fields = class_fields(package, 'FastTravelSystem')
    if fields is None:
        return dict(present=False)
    refs = select_field(package, fields, 'fastTravelNodes', 'array:handle:gameFastTravelPointData')
    rows = []
    for reference in refs:
        if reference == -1:
            rows.append(None)
        else:
            fields = chunk_fields(package, reference)
            requester = select_field(package, fields, 'requesterID', 'entEntityID') if 'requesterID' in fields else None
            rows.append(dict(
                record=id_hex(select_field(package, fields, 'pointRecord', 'TweakDBID')),
                marker=select_field(package, fields, 'markerRef', 'NodeRef'),
                requester=id_hex(requester['hash']) if requester and 'hash' in requester else None,
                is_ep1=select_field(package, fields, 'isEP1', 'Bool') if 'isEP1' in fields else None))
    return dict(present=True, count=len(rows), null_rows=rows.count(None), rows=rows)


def query_field(package, selector):
    name, separator, field = selector.rpartition('.')
    if not separator or not name or not field:
        raise ValueError('Field selector must be ClassName.fieldName')
    fields = class_fields(package, name)
    if fields is None or field not in fields:
        return dict(system_present=fields is not None, present=False)
    kind = fields[field][0]
    value = decode(package, *fields[field])
    if kind in ('Uint64', 'Int64', 'CRUID'):
        value = str(value)
    elif kind == 'TweakDBID':
        value = id_hex(value)
    elif kind == 'entEntityID':
        value = {k: id_hex(v) for k, v in value.items()}
    return dict(system_present=True, present=True, type=kind, value=value)


def persistent_states(raw, nodes, classes):
    node = unique_node(nodes, 'PersistencySystem2')
    matches = {name: [] for name in classes}
    if node is None:
        return dict(node_present=False, classes=matches)
    r = Reader(raw, node['offset'] + 4)
    end = node['offset'] + node['size']
    count = r.read('I')
    r.pos += count * 4
    assert r.pos + 8 <= end
    unknown, entries = r.read('II')
    assert entries <= (end-r.pos)//8
    hashes = {fnv1a64(name): name for name in classes}
    assert len(hashes) == len(set(classes))
    for _ in range(entries):
        assert r.pos + 8 <= end
        persistent_id = r.read('Q')
        if persistent_id:
            assert r.pos + 12 <= end
            class_hash, size = r.read('QI')
            assert r.pos + size <= end
            name = hashes.get(class_hash)
            if name is not None:
                matches[name].append(dict(persistent_id=id_hex(persistent_id), class_hash=id_hex(class_hash),
                                          payload_bytes=size, payload_sha256=hashlib.sha256(raw[r.pos:r.pos+size]).hexdigest()))
            r.pos += size
    assert r.pos == end, 'PersistencySystem2 boundary mismatch'
    return dict(node_present=True, entry_count=entries, classes=matches)


def inspect(args):
    path = args.save.resolve(strict=True)
    assert 0 < path.stat().st_size <= MAX_BYTES, 'Unsupported save size'
    source = path.read_bytes()
    digest = hashlib.sha256(source).hexdigest()
    nodes = save_nodes(source)
    raw = decompress(source)
    assert all(n['offset'] >= 0 and n['size'] >= 0 and n['offset']+n['size'] <= len(raw) for n in nodes)
    result = dict(report_type='cp2077-save-snapshot-v1', source=str(path), source_sha256=digest,
                  source_bytes=len(source), decompressed_bytes=len(raw), decompressed_sha256=hashlib.sha256(raw).hexdigest(),
                  save_nodes=[dict(name=n['name'], size=n['size']) for n in nodes])
    if args.drop_points or args.fast_travel or args.field or args.system:
        node = unique_node(nodes, 'ScriptableSystemsContainer')
        if node is None:
            raise ValueError('No ScriptableSystemsContainer node for selected package inspection')
        package = Package(raw, node)
        result['package'] = dict(version=package.version, sections=package.sections, chunks=len(package.chunks))
        if args.drop_points:
            result['drop_points'] = drop_points(package)
        if args.fast_travel:
            result['fast_travel'] = fast_travel(package)
        if args.field:
            result['fields'] = {selector: query_field(package, selector) for selector in args.field}
        if args.system:
            result['systems'] = {}
            for name in args.system:
                fields = class_fields(package, name)
                result['systems'][name] = dict(present=fields is not None, fields={k: f[0] for k,f in fields.items()} if fields is not None else {})
    if args.ps_class:
        result['persistent_states'] = persistent_states(raw, nodes, args.ps_class)
    if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        raise ValueError('Source changed during inspection; retry when saving is finished')
    result['source_unchanged'] = True
    return result


def frozen(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':'))


def compare(args):
    before = json.loads(args.before.read_text(encoding='utf-8-sig'))
    after = json.loads(args.after.read_text(encoding='utf-8-sig'))
    for report in (before, after):
        if report.get('report_type') != 'cp2077-save-snapshot-v1':
            raise ValueError('Compare requires snapshots produced by this skill reader')
    result = dict(report_type='cp2077-save-comparison-v1', before_source=before['source'], after_source=after['source'],
                  before_sha256=before['source_sha256'], after_sha256=after['source_sha256'])
    for section in ('drop_points', 'fast_travel'):
        a, b = before.get(section), after.get(section)
        if a is None and b is None:
            continue
        if a is None or b is None or not a.get('present') or not b.get('present'):
            result[section] = dict(before_selected=a is not None, after_selected=b is not None,
                                   before_present=a.get('present') if a else None, after_present=b.get('present') if b else None)
            continue
        identity = (lambda r: r['owner']) if section == 'drop_points' else (lambda r: [r['record'], r['marker']])
        old = collections.Counter(frozen(identity(r)) for r in a['rows'] if r is not None)
        new = collections.Counter(frozen(identity(r)) for r in b['rows'] if r is not None)
        result[section] = dict(before_count=a['count'], after_count=b['count'], delta=b['count']-a['count'],
                              same_rows_and_order=a['rows']==b['rows'],
                              same_rows_with_multiplicity=collections.Counter(map(frozen,a['rows']))==collections.Counter(map(frozen,b['rows'])),
                              added_identities=[dict(identity=json.loads(k), occurrences=v) for k,v in (new-old).items()],
                              removed_identities=[dict(identity=json.loads(k), occurrences=v) for k,v in (old-new).items()])
    result['fields'] = {name: dict(before=before.get('fields',{}).get(name), after=after.get('fields',{}).get(name),
                                  changed=before.get('fields',{}).get(name)!=after.get('fields',{}).get(name))
                        for name in sorted(set(before.get('fields',{})) | set(after.get('fields',{})))}
    a, b = before.get('persistent_states'), after.get('persistent_states')
    if a is not None or b is not None:
        # Envelope order is storage detail; compare per-class multisets without losing duplicates.
        same_payloads = (a is not None and b is not None and a['node_present'] == b['node_present']
            and {name: collections.Counter(map(frozen, entries)) for name, entries in a['classes'].items()}
            == {name: collections.Counter(map(frozen, entries)) for name, entries in b['classes'].items()})
        result['persistent_states'] = dict(before=a, after=b,
            same_selected_payloads=same_payloads,
            same_envelope_order=(a is not None and b is not None and a['node_present']==b['node_present'] and a['classes']==b['classes']))
    return result


def check_output(path, save=None):
    target = path.resolve()
    if target.exists():
        raise ValueError(f'Report already exists: {target}')
    if not target.parent.is_dir():
        raise ValueError('Output parent directory must already exist')
    if save is not None and target.is_relative_to(save.resolve().parent):
        raise ValueError('Report output must be outside the input save directory')


def main():
    cli = argparse.ArgumentParser(description='Read-only targeted CSAV inspection; see the skill format reference for supported layouts.')
    commands = cli.add_subparsers(dest='command', required=True)
    scan = commands.add_parser('inspect')
    scan.add_argument('save', type=pathlib.Path)
    scan.add_argument('--drop-points', action='store_true')
    scan.add_argument('--fast-travel', action='store_true')
    scan.add_argument('--field', action='append', default=[])
    scan.add_argument('--system', action='append', default=[])
    scan.add_argument('--ps-class', action='append', default=[])
    scan.add_argument('--output', type=pathlib.Path)
    diff = commands.add_parser('compare')
    diff.add_argument('before', type=pathlib.Path)
    diff.add_argument('after', type=pathlib.Path)
    diff.add_argument('--output', type=pathlib.Path)
    args = cli.parse_args()
    try:
        if args.output:
            check_output(args.output, args.save if args.command == 'inspect' else None)
        result = inspect(args) if args.command == 'inspect' else compare(args)
        encoded = json.dumps(result, ensure_ascii=False, indent=2, allow_nan=False) + '\n'
        if args.output:
            with args.output.open('x', encoding='utf-8', newline='\n') as stream:
                stream.write(encoded)
            print(f'Wrote {args.output.resolve()}')
        else:
            print(encoded, end='')
    except (AssertionError, ValueError, OSError, struct.error, IndexError, KeyError) as error:
        print(f'Inspection stopped: {error or "unsupported or inconsistent binary layout"}', file=sys.stderr)
        return 2
    return 0


if __name__ == '__main__':
    raise SystemExit(main())

