namespace config_flags;
import os;
import .internal.flag_yaml;
import .internal.flag_val;
import std;
struct Entry { key: u8[..127] = "", value: u8[..1023] = "", layer: i64 = 0, line: i64 = 0 }
struct Problem { key: u8[..127] = "", line: i64 = 0, layer: i64 = 0 }
fn problem(err: Problem&, key: const u8[:], line: i64, layer: i64, code: i64) -> i64 {
    err.key = key[0..(if key.len > 127 { 127 } else { key.len })]; err.line = line; err.layer = layer; return code;
}
inline fn valid_key(key: const u8[:]) -> bool {
    if key.len == 0 || key.len > 127 { return false; }
    var first = true; for c in key {
        if c == 46 { if first { return false; } first = true; continue; }
        if c != 95 && !ascii::is_alpha(c) && (first || (c != 45 && !ascii::is_digit(c))) { return false; } first = false;
    }
    return !first;
}
inline fn lookup(rows: const Entry[:], key: const u8[:]) -> i64 {
    for i in rows.len { if rows[i].key[..] == key { return i; } } return -1;
}
inline fn has(rows: const Entry[:], key: const u8[:]) -> bool { return lookup(rows, key) >= 0; }
inline fn get(rows: const Entry[:], key: const u8[:]) -> const u8[:] {
    let i = lookup(rows, key);
    return if i < 0 { "" } else { rows[i].value[..] };
}
inline fn get_or(rows: const Entry[:], key: const u8[:], fallback: const u8[:]) -> const u8[:] {
    let i = lookup(rows, key);
    return if i < 0 { fallback } else { rows[i].value[..] };
}
inline fn get_bool(rows: const Entry[:], key: const u8[:], fallback: bool) -> bool {
    let i = lookup(rows, key);
    if i < 0 { return fallback; }
    let b = bool_value(rows[i].value[..]);
    return if b < 0 { fallback } else { b == 1 };
}
fn check_rows(rows: const Entry[:], err: Problem&) -> i64 {
    for i in rows.len { let r = rows[i];
        if r.layer < 0 || r.line < 0 || !valid_key(r.key[..]) || contains(r.value[..], 0) { return problem(err, r.key[..], r.line, r.layer, 1); }
        if lookup(rows[0..i], r.key[..]) >= 0 { return problem(err, r.key[..], r.line, r.layer, 2); }
    } return 0;
}
inline fn flags_diagnostic(rc: i64) -> const u8[:] { if rc == 0 { return "ok"; } if rc == 1 { return "invalid field"; } if rc == 2 { return "duplicate key"; } return "invalid layer"; }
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
fn space_width(s: const u8[:]) -> i64 {
    if s.len == 0 { return 0; }
    if s[0] == 32 || (s[0] >= 9 && s[0] <= 13) { return 1; }
    if s.len < 2 { return 0; }
    if s[0] == 194 && (s[1] == 133 || s[1] == 160) { return 2; }
    if s.len < 3 { return 0; }
    if s[0] == 225 && s[1] == 154 && s[2] == 128 { return 3; }
    if s[0] == 227 && s[1] == 128 && s[2] == 128 { return 3; }
    if s[0] == 226 {
        if s[1] == 129 && s[2] == 159 { return 3; }
        if s[1] == 128 && ((s[2] >= 128 && s[2] <= 138) || s[2] == 168 || s[2] == 169 || s[2] == 175) { return 3; }
    }
    return 0;
}
fn trim_name(s: const u8[:]) -> const u8[:] {
    var start = 0; var end = 0; var i = 0;
    while i < s.len {
        let width = space_width(s[i..]);
        if width == 0 { i += 1; end = i; }
        else { i += width; if end == 0 { start = i; } }
    }
    if start >= end { return ""; }
    return s[start..end];
}
inline fn contains_word(names: const u8[:], key: const u8[:]) -> bool {
    let n = names.len;
    let kn = key.len;
    var pos = 0;
    while pos < n {
        var end = pos;
        while end < n && names[end] != 32 { end += 1; }
        if end - pos == kn && names[pos..end] == key { return true; }
        pos = end + 1;
    }
    return false;
}
// K3s e9ea7119, pkg/cli/cmds ServerFlags and EtcdSnapshotFlags, including aliases.
inline fn accepted(command: const u8[:], key: const u8[:]) -> bool {
    if command == "server" {
        let names = "advertise-address advertise-port agent-token agent-token-file airgap-extra-registry alsologtostderr apiserver-bind-address apiserver-lb-policy apiserver-port bind-address c cluster-cidr cluster-dns cluster-domain cluster-init cluster-reset cluster-reset-restore-path config container-runtime-endpoint d data-dir datastore-cafile datastore-certfile datastore-endpoint datastore-keyfile debug default-local-storage-path default-runtime disable disable-agent disable-apiserver disable-cloud-controller disable-controller-manager disable-default-registry-endpoint disable-etcd disable-helm-controller disable-kube-proxy disable-network-policy disable-scheduler docker egress-selector-mode embedded-registry enable-pprof etcd-arg etcd-disable-snapshots etcd-expose-metrics etcd-s3 etcd-s3-access-key etcd-s3-bucket etcd-s3-bucket-lookup-type etcd-s3-config-secret etcd-s3-endpoint etcd-s3-endpoint-ca etcd-s3-folder etcd-s3-insecure etcd-s3-proxy etcd-s3-region etcd-s3-retention etcd-s3-secret-key etcd-s3-session-token etcd-s3-skip-ssl-verify etcd-s3-timeout etcd-snapshot-compress etcd-snapshot-dir etcd-snapshot-name etcd-snapshot-reconcile-interval etcd-snapshot-restrictions etcd-snapshot-retention etcd-snapshot-schedule-cron flannel-backend flannel-cni-conf flannel-conf flannel-external-ip flannel-iface flannel-ipv6-masq helm-controller-arg helm-job-image https-listen-port i image-credential-provider-bin-dir image-credential-provider-config image-service-endpoint kine-tls kube-apiserver-arg kube-cloud-controller-arg kube-cloud-controller-manager-arg kube-controller-arg kube-controller-manager-arg kube-proxy-arg kube-scheduler-arg kubelet-arg l lb-server-port log node-external-dns node-external-ip node-internal-dns node-ip node-label node-name node-taint nonroot-devices o pause-image prefer-bundled-bin private-registry protect-kernel-defaults resolv-conf rootless s secrets-encryption secrets-encryption-provider selinux server service-cidr service-node-port-range servicelb-namespace snapshotter supervisor-metrics supervisor-port system-default-registry t tls-san tls-san-security token token-file v vmodule vpn-auth vpn-auth-file with-node-id write-kubeconfig write-kubeconfig-group write-kubeconfig-mode write-kubeconfig-name";
        return contains_word(names, key);
    }
    if command == "etcd-snapshot" {
        let names = "alsologtostderr c config d data-dir debug dir etcd-s3 etcd-s3-access-key etcd-s3-bucket etcd-s3-bucket-lookup-type etcd-s3-config-secret etcd-s3-endpoint etcd-s3-endpoint-ca etcd-s3-folder etcd-s3-insecure etcd-s3-proxy etcd-s3-region etcd-s3-retention etcd-s3-secret-key etcd-s3-session-token etcd-s3-skip-ssl-verify etcd-s3-timeout etcd-server etcd-snapshot-compress etcd-snapshot-dir etcd-snapshot-restrictions etcd-snapshot-retention etcd-token l log name node-name s s3 s3-access-key s3-bucket s3-bucket-lookup-type s3-config-secret s3-endpoint s3-endpoint-ca s3-folder s3-insecure s3-proxy s3-region s3-retention s3-secret-key s3-session-token s3-skip-ssl-verify s3-timeout snapshot-compress snapshot-retention t";
        return contains_word(names, key);
    }
    return true;
}

struct Argument { text: u8[..4096], file: i64 = 0, line: i64 = 0 }
struct Group { name: u8[..127], first: i64 = -1, last: i64 = -1, null_scalar: bool = false }
struct Value { arg: Argument, next: i64 = -1 }
struct Source { path: u8[..2048] }

fn config_path(argv: const u8[:][:], environment: const u8[:], fallback: const u8[:]) -> const u8[:] {
    if environment.len > 0 { return environment; }
    for i in argv.len {
        let a = argv[i];
        if a == "-c" || a == "--config" { return if i + 1 < argv.len { argv[i + 1] } else { "" }; }
        if starts_with(a, "--config=") { return a[9..]; }
        if starts_with(a, "-c=") { return a[3..]; }
    }
    return fallback;
}
fn split_point(argv: const u8[:][:]) -> i64 {
    for i in argv.len {
        let word = argv[i];
        if word == "agent" || word == "server" { return i + 1; }
        if word == "etcd-snapshot" {
            return if i + 1 < argv.len && !starts_with(argv[i + 1], "-") { i + 2 } else { i + 1 };
        }
    }
    return -1;
}
fn sources(base: const u8[:], out: Source[>..]&) -> bool {
    if base.len == 0 { out.clear(); return true; }
    if base.len > 2045 || contains(base, 0) || find(base, "://") >= 0 || contains(base, 10) { return false; }
    var files: Source[>..] = []; let kind = stat_kind(base, false);
    if kind != 0 && kind != 1 { return false; }
    let dir = str(base, ".d"); let ty = stat_kind(dir, false);
    if ty != 0 {
        var listing = str("");
        if ty != 2 || !list_dir(dir, listing) { return false; }
        for name in split(listing, 10) {
            var lower = str(name); to_lower(lower);
            if !ends_with(lower, ".yaml") && !ends_with(lower, ".yml") { continue; }
            let path = str(dir, "/", name);
            let file_type = stat_kind(path, false); if file_type == 2 { continue; }
            if file_type != 1 || path.len > 2048 || files.len >= 256 { return false; }
            files.push(Source { path });
        }
        sort(files) { a, b => compare(a.path, b.path) < 0 }
    }
    out.clear(); if kind == 1 { out.push(Source { base }); }
    out.append(files); return true;
}
fn scalar(p: const flag_val::Pool&, id: i64, out: u8[>..]&) -> bool {
    if id < 0 || p.vals[id].kind >= flag_val::KIND_ARR { return false; }
    var buf = str(""); flag_val::scalar_to_str(p, id, buf);
    if contains(buf, 0) || buf.len > 4096 { return false; }
    out.clear(); out.append(trim_name(buf)); return true;
}
// Preserve the first position of each key. Replacing a group detaches its
// previous values, while a '+' links the new values after its surviving tail.
fn apply_yaml(text: const u8[:], layer: i64, groups: Group[>..]&, values: Value[>..]&, target: const u8[:], found: u8[>..]&) -> bool {
    if text.len > 1048576 || contains(text, 0) { return false; }
    var p = flag_val::Pool { .. };
    let doc, error = flag_yaml::parse(p, text);
    if doc < 0 { return error == "EOF"; }
    if p.vals[doc].kind != flag_val::KIND_OBJ { return false; }
    var cur = p.vals[doc].first;
    while cur >= 0 {
        let e = p.entries[cur]; cur = e.next;
        let raw = trim_name(flag_val::sget(p, e.key));
        let plus = ends_with(raw, "+");
        let name = if plus { raw[..raw.len - 1] } else { raw };
        if !valid_key(name) { return false; }
        var slot = -1;
        for i in groups.len { if groups[i].name[..] == name { slot = i; break; } }
        let append_mode = plus && slot >= 0;
        if slot < 0 {
            if groups.len >= 1024 { return false; }
            slot = groups.len; groups.push(Group { name: name, .. });
        }
        if !append_mode || groups[slot].null_scalar {
            groups[slot].first = -1; groups[slot].last = -1;
        }
        let v = p.vals[e.val]; let array = v.kind == flag_val::KIND_ARR;
        let nil = v.kind == flag_val::KIND_NULL;
        groups[slot].null_scalar = nil && !append_mode;
        let count = if array { v.count } else { 1 };
        var pos = v.first;
        if target == name && !plus { found.clear(); }
        if target == name && plus { found.push(44); }
        for i in count {
            var id = e.val;
            if array { id = p.entries[pos].val; pos = p.entries[pos].next; }
            var part = str(""); if !scalar(p, id, part) { return false; }
            if target == name && i == 0 { found.append(part); }
            if append_mode && nil { continue; }
            let arg = str(if name.len == 1 { "-" } else { "--" }, name, "=", part);
            if arg.len > 4096 || values.len >= 4096 { return false; }
            let last = groups[slot].last;
            if last < 0 { groups[slot].first = values.len; } else { values[last].next = values.len; }
            groups[slot].last = values.len;
            values.push(Value { arg: Argument { arg, layer, v.keyline }, .. });
        }
    }
    return true;
}
fn flatten(groups: const Group[:], values: const Value[:], command: const u8[:], out: Argument[>..]&) -> bool {
    var staged: Argument[>..] = [];
    for group in groups {
        if !accepted(command, group.name) { continue; }
        var j = group.first;
        while j >= 0 {
            if j >= values.len || staged.len >= 4096 { return false; }
            staged.push(values[j].arg);
            let next = values[j].next; if next >= 0 && next <= j { return false; }
            j = next;
        }
    }
    out.clear(); out.append(staged); return true;
}
fn yaml_args(documents: const u8[:][:], command: const u8[:], out: Argument[>..]&) -> i64 {
    if documents.len > 257 { return 1; }
    var groups: Group[>..] = []; var values: Value[>..] = []; var ignored = str("");
    var budget = 8388608;
    for i in documents.len {
        let text = documents[i];
        if text.len > min(1048576, budget) { return 2; }
        budget -= text.len;
        if !apply_yaml(text, i + 1, groups, values, "", ignored) { return 3; }
    }
    return if flatten(groups, values, command, out) { 0 } else { 4 };
}
fn read_bounded(path: const u8[:], size: i64, text: u8[>..]&) -> bool {
    let fd = os_reader::open(path); if fd == 0 { return false; } defer os_reader::close(fd);
    loop {
        let count = os_reader::read(fd, text, min(65536, size + 1 - text.len));
        if count < 0 || text.len > size { return false; }
        if count == 0 { return text.len == size; }
    }
}
fn load_files(base: const u8[:], command: const u8[:], target: const u8[:], out: Argument[>..]&, found: u8[>..]&) -> i64 {
    var files:  Source[>..] = []; if !sources(base, files) { return 1; }
    var groups: Group[>..]  = []; var values: Value[>..] = []; var result = str("");
    var remaining = 8388608;
    for i in files.len {
        let path = files[i].path; let size = stat_size(path, false); let stamp = stat_mtime(path, false);
        if size < 0 || size > min(remaining, 1048576) { return 2; }
        var text = str("");
        if !read_bounded(path, size, text) || stat_kind(path, false) != 1 || stat_size(path, false) != size || stat_mtime(path, false) != stamp { return 2; }
        remaining -= size;
        if !apply_yaml(text, i + 1, groups, values, target, result) { return 3; }
    }
    if !flatten(groups, values, command, out) { return 4; }
    found.clear(); found.append(result); return 0;
}
fn expand_config(argv: const u8[:][:], environment: const u8[:], fallback: const u8[:], out: Argument[>..]&) -> i64 {
    if argv.len > 4096 { return 4; }
    for a in argv { if a.len > 4096 || contains(a, 0) { return 4; } }
    let point = split_point(argv);
    var generated: Argument[>..] = [];
    if point >= 0 {
        let command = if argv.len > 1 { argv[1] } else { "" };
        var ignored = str("");
        let rc = load_files(config_path(argv, environment, fallback), command, "", generated, ignored);
        if rc != 0 { return rc; }
    }
    if generated.len + argv.len > 4096 { return 4; }
    var staged: Argument[>..] = [];
    for i in argv.len {
        staged.push(Argument { argv[i], 0, i + 1 });
        if i + 1 == point { staged.append(generated); }
    }
    out.clear(); out.append(staged); return 0;
}
fn k3s_args(argv: const u8[:][:], out: Argument[>..]&) -> i64 {
    var path = str(""); let present = env("K3S_CONFIG_FILE", path);
    return expand_config(argv, path, "/etc/rancher/k3s/config.yaml", out);
}
fn find_string(argv: const u8[:][:], environment: const u8[:], fallback: const u8[:], target: const u8[:], overrides: bool, out: u8[>..]&) -> i64 {
    if overrides {
        for a in argv {
            if a == "--help" || a == "-h" || a == "--version" || a == "-v" {
                let flag = str(a); out.clear(); out.append(flag); return 0;
            }
        }
    }
    var skipped: Argument[>..] = [];
    return load_files(config_path(argv, environment, fallback), "", target, skipped, out);
}

struct Startup { debug: bool = false, prefer_bundled: bool = false, data_dir: u8[..4096] = "", warning: bool = false }
fn bool_value(value: const u8[:]) -> i64 {
    if value == "1" || value == "t" || value == "T" || value == "true" || value == "True" || value == "TRUE" { return 1; }
    if value == "0" || value == "f" || value == "F" || value == "false" || value == "False" || value == "FALSE" { return 0; }
    return -1;
}
// Early pflag passes use separate single-flag sets and ignore parser errors.
fn early_option(argv: const u8[:][:], name: const u8[:], initial: const u8[:], out: u8[>..]&) {
    var result = str(initial); var i = 0;
    while i < argv.len {
        let arg = argv[i]; i += 1;
        if arg == "--" { break; }
        if arg.len < 2 || arg[0] != '-' { continue; }
        if arg[1] == '-' {
            if arg[2] == '-' || arg[2] == '=' { break; }
            let key, value, explicit = split_once(arg[2..], '=');
            if key == "help" { break; }
            if key != name {
                if !explicit && i < argv.len && !starts_with(argv[i], "-") { i += 1; }
                continue;
            }
            if name == "data-dir" {
                if explicit { result.clear(); result.append(value); }
                else if i < argv.len { result.clear(); result.append(argv[i]); i += 1; }
                else { break; }
            } else {
                let b = if explicit { bool_value(value) } else { 1 };
                result.clear(); result.append(if b == 1 { "true" } else { "false" });
                if b < 0 { break; }
            }
        } else {
            let next_arg = i; var j = 1; var stop = false;
            while j < arg.len {
                i = next_arg; if starts_with(arg[j..], "test.") { break; }
                let flag = arg[j]; j += 1;
                if flag == 'h' { stop = true; break; }
                let explicit = j + 1 < arg.len && arg[j] == '=';
                if flag == 'd' && name == "data-dir" {
                    if j < arg.len { result.clear(); result.append(arg[if explicit { j + 1 } else { j }..]); }
                    else if i < argv.len { result.clear(); result.append(argv[i]); i += 1; }
                    break;
                }
                if explicit { break; }
                if i < argv.len && !starts_with(argv[i], "-") { i += 1; }
            }
            if stop { break; }
        }
    }
    out.clear(); out.append(result);
}
fn external_command(argv: const u8[:][:]) -> bool {
    if argv.len == 0 { return false; }
    var i = 0; if flag_val::path_base(argv[0]) == "k3s" { i = 1; }
    if i >= argv.len { return false; }
    let cmd = flag_val::path_base(argv[i]);
    return cmd == "ctr" || cmd == "crictl" || cmd == "kubectl";
}
fn startup(argv: const u8[:][:], config: const u8[:], debug_env: const u8[:], data_env: const u8[:], home: const u8[:], privileged: bool, out: Startup&) -> i64 {
    if data_env.len > 4096 || home.len > 4096 || contains(data_env, 0) || contains(home, 0) || argv.len > 4096 { return 4; }
    for a in argv { if a.len > 4096 || contains(a, 0) { return 4; } }
    var next = Startup { .. };
    let external = external_command(argv);
    var override = str("");
    if !external {
        for a in argv { if a == "--help" || a == "-h" || a == "--version" || a == "-v" { override.append(a); break; } }
    }
    var debug = str(""); var path = str(""); var prefer = str("");
    early_option(argv, "debug", "false", debug); early_option(argv, "data-dir", "", path);
    next.debug = bool_value(debug_env) == 1 || debug == "true";
    if !next.debug && override.len == 0 {
        var value = str(""); let rc = find_string([], config, "", "debug", false, value);
        if rc != 0 && !external { return rc; }
        next.warning = rc != 0; next.debug = bool_value(value) == 1;
    }
    if data_env.len > 0 { next.data_dir = data_env; }
    else if path.len > 0 { next.data_dir = path[..]; }
    else {
        var value = str(override);
        if override.len == 0 {
            let rc = find_string([], config, "", "data-dir", false, value);
            if rc != 0 && !external { return rc; }
            next.warning = next.warning || rc != 0;
        }
        if value.len == 0 { value.append(if privileged { "/var/lib/rancher/k3s" } else { "$HOME/.rancher/k3s" }); }
        var expanded = str(""); var i = 0;
        while i < value.len {
            let tail = value[i..];
            let width = if starts_with(tail, "$HOME") { 5 } else if starts_with(tail, "${HOME}") { 7 } else if tail[0] == '~' { 1 } else { 0 };
            if width == 0 { expanded.push(value[i]); i += 1; }
            else if home.len == 0 { expanded.clear(); expanded.append(value); next.warning = true; break; }
            else { expanded.append(home); i += width; }
            if expanded.len > 4096 { return 4; }
        }
        let absolute = flag_val::path_abs(expanded); if absolute.len > 4096 { return 4; }
        next.data_dir = absolute[..];
    }
    var base = str("");
    if override.len == 0 {
        let rc = find_string([], config, "", "prefer-bundled-bin", false, base);
        if rc != 0 && !external { return rc; }
        next.warning = next.warning || rc != 0;
    }
    early_option(argv, "prefer-bundled-bin", base, prefer);
    next.prefer_bundled = bool_value(prefer) == 1;
    out = next; return 0;
}
fn k3s_startup(argv: const u8[:][:], privileged: bool, out: Startup&) -> i64 {
    var conf = str(""); var dir = str(""); var debug = str(""); var home = str("");
    let a = env("K3S_CONFIG_FILE", conf); let b = env("K3S_DATA_DIR", dir);
    let c = env("K3S_DEBUG", debug); let d = env("HOME", home);
    if conf.len == 0 { conf.append("/etc/rancher/k3s/config.yaml"); }
    return startup(argv, conf, debug, dir, home, privileged, out);
}
