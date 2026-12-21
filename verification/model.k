import std;
import config_flags from "..";
fn law(index: i64, expected: bool, actual: bool, post: bool) {
    print(index, " ", if expected { 1 } else { 0 }, " ", if actual { 1 } else { 0 }, " ", if post { 1 } else { 0 });
}
fn main() {
    let flags = ["--a=1", "--b=", "--x.y=3", "--bad..key=4", "--=5", "--6=6"]; let values = ["1", "", "3"]; let keys = ["a", "b", "x.y"];
    var k = 0; for first in 3 { for second in 6 { for layer in 4 {
        var rows: config_flags::Entry[>..] = []; rows.push(config_flags::Entry { key: "a", value: "old", layer: 1, line: 7 }); var err = config_flags::Problem { .. }; var n = 9;
        let args = [flags[first], flags[second]]; let rc = config_flags::parse_flags(args[..], layer, rows, err, n);
        let blocked = first == 0 && layer <= 1;
        let want = !blocked && second < 3 && first != second && (second != 0 || layer > 1);
        var ok = rows.len == 1 && rows[0].value[..] == "old" && n == 9 && err.line == (if blocked { 1 } else { 2 });
        if want {
            ok = n == 2 && rows.len == (if first == 0 || second == 0 { 2 } else { 3 });
            for j in 2 { let index = if j == 0 { first } else { second }; let i = config_flags::lookup(rows, keys[index]); if i < 0 || !config_flags::has(rows, keys[index]) || config_flags::get(rows, keys[index]) != values[index] || rows[i].layer != layer || rows[i].line != j + 1 { ok = false; } }
        }
        law(k, want, rc == 0, ok); k += 1;
    } } }
    let commands = ["agent", "server", "etcd-snapshot"];
    let docs = ["# gap\n", "node-label: red\n", "node-label+: green\n", "node-label+: [blue, cyan]\n", "node-label: []\n", "node-label: [bad\n"];
    for cmd in commands { for a in 6 { for b in 6 { for c in 6 {
        let choices = [a, b, c];
        let layers = ["node-label: base\ndebug: true\n", docs[a], docs[b], docs[c]];
        var out: config_flags::Argument[>..] = []; out.push(config_flags::Argument { "old", 7, 9 });
        let rc = config_flags::yaml_args(layers, cmd, out);
        let valid = a != 5 && b != 5 && c != 5;
        var post = rc == 3 && out.len == 1 && out[0].text[..] == "old" && out[0].file == 7 && out[0].line == 9;
        if valid {
            // Oracle works backwards from the last reset, without reusing the merge code.
            var start = 0;
            for j in 3 { let m = choices[2 - j]; if m == 1 || m == 4 { start = 3 - j; break; } }
            var expected = str("");
            if cmd != "etcd-snapshot" {
                if start == 0 { expected.append("1--node-label=base|"); }
                for j in 3 {
                    if j + 1 < start { continue; }
                    if choices[j] == 1 { expected.append(str(j + 2, "--node-label=red|")); }
                    if choices[j] == 2 { expected.append(str(j + 2, "--node-label=green|")); }
                    if choices[j] == 3 { expected.append(str(j + 2, "--node-label=blue|", j + 2, "--node-label=cyan|")); }
                }
            }
            expected.append("1--debug=true|");
            var actual = str(""); for item in out { actual.append(str(item.file, item.text[..], "|")); }
            post = actual == expected;
        }
        law(k, valid, rc == 0, post); k += 1;
    } } } }
    let selectors = ["-c", "--config", "-c=one", "--config=two", "--config=", "--config-extra", "--unknown"];
    let by_flag = ["file", "file", "one", "two", "", "base", "base"];
    for i in selectors.len { for has_env in 2 { for missing in 2 {
        let argv = ["k3s", "server", selectors[i], "file"];
        let env_value = if has_env == 1 { "env" } else { "" };
        let path = config_flags::config_path(argv[..4 - missing], env_value, "base");
        let want = if has_env == 1 { "env" } else if missing == 1 && i < 2 { "" } else { by_flag[i] };
        law(k, true, path == want, config_flags::split_point(argv) == 2); k += 1;
    } } }
    let items = ["server", "agent", "etcd-snapshot", "other"];
    let actions = ["save", "--debug", "-c"];
    for i in items.len { for j in actions.len {
        let argv = ["k3s", items[i], actions[j]];
        let want = if i == 3 { -1 } else if i == 2 && j == 0 { 3 } else { 2 };
        law(k, true, config_flags::split_point(argv) == want, config_flags::split_point(argv[..2]) == (if i == 3 { -1 } else { 2 })); k += 1;
    } }
    let toggles = ["--unknown", "--prefer-bundled-bin", "--prefer-bundled-bin=false"];
    // The debug-only pflag pass sees the h in -d/short as the help shorthand and stops before --debug.
    let dirs = ["--other", "--data-dir=/long", "-d/short", "-d=/equals"];
    let paths = ["/var/lib/rancher/k3s", "/long", "/short", "/equals"];
    for i in toggles.len { for j in toggles.len { for p in dirs.len { for env_set in 2 { for stop in 2 {
        let argv = ["k3s", "agent", toggles[i], if stop == 1 { "--" } else { "--unknown" }, toggles[j], dirs[p], "--debug"];
        var state = config_flags::Startup { .. };
        let rc = config_flags::startup(argv, "", if env_set == 1 { "true" } else { "" }, if env_set == 1 { "/env" } else { "" }, "", true, state);
        let on = if stop == 1 || j == 0 { i == 1 } else { j == 1 };
        let directory = if env_set == 1 { "/env" } else if stop == 1 { paths[0] } else { paths[p] };
        law(k, true, rc == 0, state.debug == (env_set == 1 || (stop == 0 && p != 2)) && state.prefer_bundled == on && state.data_dir[..] == directory && !state.warning); k += 1;
    } } } } }
}
