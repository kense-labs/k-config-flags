namespace config_flags;
import std;
struct Entry { key: u8[..127] = "", value: u8[..1023] = "", layer: i64 = 0, line: i64 = 0 }
struct Problem { key: u8[..127] = "", line: i64 = 0, layer: i64 = 0 }
fn problem(err: Problem&, key: const u8[:], line: i64, layer: i64, code: i64) -> i64 {
    err.key = key[0..(if key.len > 127 { 127 } else { key.len })]; err.line = line; err.layer = layer; return code;
}
fn valid_key(key: const u8[:]) -> bool {
    if key.len == 0 || key.len > 127 { return false; }
    var first = true; for c in key {
        if c == 46 { if first { return false; } first = true; continue; }
        if c != 95 && !ascii::is_alpha(c) && (first || (c != 45 && !ascii::is_digit(c))) { return false; } first = false;
    }
    return !first;
}
fn lookup(rows: const Entry[:], key: const u8[:]) -> i64 {
    for i in rows.len { if rows[i].key[..] == key { return i; } } return -1;
}
fn check_rows(rows: const Entry[:], err: Problem&) -> i64 {
    for i in rows.len { let r = rows[i];
        if r.layer < 0 || r.line < 0 || !valid_key(r.key[..]) || contains(r.value[..], 0) { return problem(err, r.key[..], r.line, r.layer, 1); }
        if lookup(rows[0..i], r.key[..]) >= 0 { return problem(err, r.key[..], r.line, r.layer, 2); }
    } return 0;
}
fn flags_diagnostic(rc: i64) -> const u8[:] { if rc == 0 { return "ok"; } if rc == 1 { return "invalid field"; } if rc == 2 { return "duplicate key"; } return "invalid layer"; }
// Parse --key=value, --key value and valueless boolean switches, stopping at --.
fn parse_flags(args: const u8[:][:], layer: i64, rows: Entry[>..]&, err: Problem&, consumed: i64&) -> i64 {
    let rc = check_rows(rows, err); if rc != 0 { return rc; }
    if layer < 0 { return problem(err, "", 0, layer, 3); }
    var changes: Entry[>..] = []; var i = 0;
    while i < args.len {
        let s = args[i]; i += 1; let line = i; if s == "--" { break; }
        if s.len < 3 || s[0..2] != "--" { return problem(err, s, line, layer, 1); }
        let key, value, explicit = split_once(s[2..], 61);
        let name = if explicit { key } else { s[2..] };
        if !valid_key(name) { return problem(err, name, line, layer, 1); }
        if lookup(changes, name) >= 0 { return problem(err, name, line, layer, 2); }
        let old = lookup(rows, name); if old >= 0 && rows[old].layer >= layer { return problem(err, name, line, layer, if rows[old].layer == layer { 2 } else { 3 }); }
        var item = Entry { key: name, layer: layer, line: line, .. };
        if explicit { if value.len > 1023 || contains(value, 0) { return problem(err, name, line, layer, 1); } item.value = value; }
        else if i < args.len && (args[i].len < 2 || args[i][0..2] != "--") {
            if args[i].len > 1023 || contains(args[i], 0) { return problem(err, name, line, layer, 1); } item.value = args[i]; i += 1;
        } else { item.value = "true"; }
        changes.push(item);
    }
    for item in changes { let old = lookup(rows, item.key[..]); if old < 0 { rows.push(item); } else { rows[old] = item; } }
    consumed = i; return 0;
}
