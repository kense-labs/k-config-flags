import os;
import std;
import config_flags from "..";
import config_flags.internal.flag_val;
import config_flags.internal.flag_yaml;
fn main() {
    var rows: config_flags::Entry[>..] = []; rows.push(config_flags::Entry { key: "db.name", value: "base", .. }); var e = config_flags::Problem { .. }; var n = 0;
    let args = ["--db.name=override", "--debug", "--count", "-2", "--empty=", "--", "--ignored"];
    assert(config_flags::parse_flags(args[..], 2, rows, e, n) == 0 && n == 6 && rows.len == 4 && rows[0].value[..] == "override" && rows[0].layer == 2);
    assert(rows[1].value[..] == "true" && rows[2].line == 3 && rows[2].value[..] == "-2" && rows[3].value.len == 0);
    assert(config_flags::has(rows, "db.name") && !config_flags::has(rows, "missing"));
    assert(config_flags::get(rows, "db.name") == "override" && config_flags::get_or(rows, "missing", "def") == "def");
    assert(config_flags::get_bool(rows, "debug", false) && !config_flags::get_bool(rows, "missing", false));
    let bad = ["--db.name=x", "--db.name=y"]; assert(config_flags::flags_diagnostic(config_flags::parse_flags(bad[..], 3, rows, e, n)) == "duplicate key" && e.line == 2 && e.key[..] == "db.name" && rows[0].value[..] == "override" && n == 6);
    var b: config_flags::Entry[>..] = []; assert(config_flags::parse_flags(args[..], 2, b, e, n) == 0 && b[0].value[..] == rows[0].value[..]);
    assert(config_flags::parse_flags(args[0..0], 3, rows, e, n) == 0 && n == 0 && rows.len == 4);
    let dir = str("config-", random_seed()); assert(make_dir(dir));
    let base = str(dir, "/config.yaml"); let drop = str(base, ".d"); assert(make_dir(drop));
    let first = str(drop, "/01.yml"); let last = str(drop, "/90.YAML"); let skip = str(drop, "/80.yaml.tmp");
    assert(write_file(base, "node-label: [a, b]\nnode-name: old\ndebug: false\n"));
    assert(write_file(last, "node-label+: d\nnode-name: ' new '\n"));
    assert(write_file(first, "node-label+: c\n") && write_file(skip, "bad: ["));
    var expanded: config_flags::Argument[>..] = [];
    let command = ["k3s", "server", "--node-name=cli"];
    assert(config_flags::expand_config(command, base, "", expanded) == 0);
    assert(expanded.len == 9 && expanded[2].text[..] == "--node-label=a" && expanded[4].text[..] == "--node-label=c" && expanded[4].file == 2 && expanded[5].text[..] == "--node-label=d");
    assert(expanded[6].text[..] == "--node-name=new" && expanded[6].line == 2 && expanded[7].text[..] == "--debug=false" && expanded[8].file == 0);
    var found = str(""); assert(config_flags::find_string([], base, "", "node-label", true, found) == 0 && found == "a,c,d");
    assert(write_file_atomic(first, "bad: [") && config_flags::expand_config(command, base, "", expanded) == 3 && expanded.len == 9);
    assert(config_flags::find_string([], base, "", "node-label", false, found) == 3 && found == "a,c,d");
    assert(config_flags::find_string(["-h"], base, "", "node-label", true, found) == 0 && found == "-h");
    assert(config_flags::expand_config(["k3s", "kubectl", "get"], base, "", expanded) == 0 && expanded.len == 3);
    assert(delete_file(first) && delete_file(last) && delete_file(skip) && delete_dir(drop) && delete_file(base));
    assert(config_flags::yaml_args(["debug: yes\nwrite-kubeconfig-mode: 0644\nnode-label: 'off'\n"], "server", expanded) == 0);
    assert(expanded.len == 3 && expanded[0].text[..] == "--debug=true" && expanded[1].text[..] == "--write-kubeconfig-mode=420" && expanded[2].text[..] == "--node-label=off");
    assert(config_flags::yaml_args(["node-name: bad\nnode-name: duplicate\n"], "server", expanded) == 3 && expanded.len == 3);
    var boot = config_flags::Startup { .. };
    assert(write_file(base, "debug: yes\nprefer-bundled-bin: true\ndata-dir: '~/local/../k3s'\n"));
    assert(config_flags::startup(["k3s", "server", "--debug=false", "--prefer-bundled-bin=0"], base, "", "", "/home/k", false, boot) == 0);
    assert(boot.debug && !boot.prefer_bundled && boot.data_dir[..] == "/home/k/k3s");
    assert(config_flags::startup(["k3s", "agent", "--data-dir", "/cli"], base, "", "/env", "", false, boot) == 0 && boot.data_dir[..] == "/env");
    assert(config_flags::startup(["k3s", "agent", "-d", "/cli"], base, "", "", "", false, boot) == 0 && boot.data_dir[..] == "/cli");
    assert(write_file_atomic(base, "broken: ["));
    assert(config_flags::startup(["k3s", "server"], base, "", "", "", true, boot) == 3 && boot.data_dir[..] == "/cli");
    assert(config_flags::startup(["/bin/k3s", "crictl", "--help"], base, "", "", "", true, boot) == 0 && boot.warning && boot.data_dir[..] == "/var/lib/rancher/k3s");
    assert(delete_file(base) && delete_dir(dir));
    exercise_yaml_branches();
    print("E2E OK");
}
fn y_ok(text: const u8[:]) {
    var p = flag_val::Pool { .. };
    let id, err = flag_yaml::parse(p, text);
    assert(id >= 0 && err.len == 0);
}

fn y_err(text: const u8[:]) {
    var p = flag_val::Pool { .. };
    let id, err = flag_yaml::parse(p, text);
    assert(id < 0 && err.len > 0);
}

fn exercise_yaml_branches() {
    var p = flag_val::Pool { .. };
    let r0, e0 = flag_yaml::parse(p, "\xef\xbb\xbf# head\r\n--- # start\r\na: 1\r\n...\r\n");
    assert(r0 >= 0 && e0.len == 0);
    assert(flag_val::as_str(p, flag_val::obj_get(p, r0, "a")).len == 0 && flag_val::as_str(p, -1).len == 0);
    assert(flag_val::clone(p, -1) == -1);
    flag_val::obj_set_span(p, r0, flag_val::intern(p, "a"), flag_val::new_int(p, 2));

    // config_flags remaining branches: UTF-8 trim, etcd-snapshot/other subcommands, -c/--config=/-c=, empty home tilde, flag_val helpers
    var cf_args: config_flags::Argument[>..] = [];
    assert(config_flags::yaml_args(["node-name: '\xe2\x81\x9f\xe2\x80\x80ok'\n"], "server", cf_args) == 0 && cf_args[0].text[..] == "--node-name=ok");
    assert(config_flags::yaml_args(["s3: true\n"], "etcd-snapshot", cf_args) == 0 && cf_args.len == 1);
    assert(config_flags::yaml_args(["nope: 1\n"], "server", cf_args) == 0 && cf_args.len == 0);
    assert(config_flags::yaml_args(["nope: 1\n"], "etcd-snapshot", cf_args) == 0 && cf_args.len == 0);
    assert(config_flags::yaml_args(["x: 1\n"], "unknown-sub", cf_args) == 0 && cf_args.len == 1);
    let cdir = str("cfg2-", random_seed()); assert(make_dir(cdir));
    let cf = str(cdir, "/c.yaml"); assert(write_file(cf, "data-dir: '~/sub'\n"));
    var b2 = config_flags::Startup { .. };
    assert(config_flags::startup(["k3s", "server"], cf, "", "", "", false, b2) == 0 && b2.warning && ends_with(b2.data_dir, "/~/sub"));
    var f2 = str("");
    let a1 = str("--config=", cf); let a2 = str("-c=", cf);
    assert(config_flags::find_string(["-c", cf[..]], "", "/nope", "data-dir", false, f2) == 0 && f2 == "~/sub");
    assert(config_flags::find_string([a1[..]], "", "/nope", "data-dir", false, f2) == 0 && f2 == "~/sub");
    assert(config_flags::find_string([a2[..]], "", "/nope", "data-dir", false, f2) == 0 && f2 == "~/sub");
    assert(config_flags::find_string(["-c"], "", "/nope", "data-dir", false, f2) == 0);
    assert(config_flags::find_string(["--other"], "", cf[..], "data-dir", false, f2) == 0 && f2 == "~/sub");
    assert(delete_file(cf) && delete_dir(cdir));
    assert(flag_val::path_join("a", "/abs")[..] == "/abs");
    assert(flag_val::path_join("", "rel")[..] == "rel");
    assert(flag_val::path_join("a", "b")[..] == "a/b");
    assert(flag_val::path_join("a/", "b")[..] == "a/b");
    assert(flag_val::path_join("a", "")[..] == "a");
    assert(flag_val::path_abs("rel/x").len > 0 && flag_val::path_abs("/a/./b")[..] == "/a/b");
    var sb = str("");
    flag_val::scalar_to_str(p, -1, sb);
    flag_val::scalar_to_str(p, flag_val::new_null(p), sb);
    flag_val::scalar_to_str(p, flag_val::new_bool(p, true), sb);
    flag_val::scalar_to_str(p, flag_val::new_int(p, 7), sb);
    flag_val::scalar_to_str(p, flag_val::new_float(p, 1.5), sb);
    flag_val::scalar_to_str(p, flag_val::new_str(p, "hi"), sb);
    flag_val::scalar_to_str(p, flag_val::new_arr(p), sb);
    assert(sb.len > 0);
    assert(flag_yaml::location(p, -1) == 0 && flag_yaml::location(p, r0) >= 0);
    assert(flag_yaml::value(p, flag_yaml::lookup(p, r0, "a")).len == 0);

    y_ok("dq: \"\\\"\\\\\\/\\ \\n\\r\\t\\0\\a\\b\\v\\f\\e\\x41\\x4a\\x4F\\u0041\\u00e9\\u4e2d\\U0001F600\\q\"\n");
    y_ok("dq_fb: \"\\xZ\\u12\\uZZZZ\\U1234\\UZZZZZZZZ\"\n");
    y_ok("dq2: \"line1 \\\r\n  line2 \\\n  line3\r\n  folded\n\n  para  \"\n");
    y_ok("sq: 'it''s\r\n  folded\n\n  para' # c\n");
    y_ok("\"dqkey\": 1 # c\n'sqkey': 2\n");
    y_ok("s1: !!str 123\nn1: !!null x\nn2: ~\nn3: null\nn4: Null\nb1: true\nb2: False\n");
    y_ok("h1: +0x1f\nh2: -0x1A\nh3: 0xZZ\no1: +0o17\no2: -0o17\no3: 0o99\n");
    y_ok("i1: +42\ni2: -42\nf1: .inf\nf2: +.inf\nf3: -.inf\nf4: .nan\nf5: +1.5e-2\nf6: 1.2E+3\nf7: 1e\nf8: 1.2x\n");
    y_ok("ml: first line\n  second line\n\n  third line # end\nnext: http://host:80/x\n");
    y_ok("ml2: a\n  b\n---\n");
    y_ok("ml3: a\n  b\n...\n");
    y_ok("l1: | # c\r\n  a\r\n\r\n  b\r\n    ind\r\n\r\n");
    y_ok("l2: |-\n  a\n\n");
    y_ok("l3: |+\n  a\n\n");
    y_ok("l4: |2\n    a\n  b");
    y_ok("f1: >\n  a\n  b\n\n  c\n    d\n    e\n  f\n\n");
    y_ok("f2: >-\n  a\n  b\n\n");
    y_ok("f3: >+\n  a\n\n");
    y_ok("f4: >2\n    a\n  b");
    y_ok("e1: |\n\ne2: |+\n\n\ne3: |-\n\nnext: 1\n");
    y_ok("n: &an ~\nb: &ab true\ni: &ai 7\nf: &af 1.5\ns: &as hi\na: &aa [1, 2]\nm: &am\n  x: 1\n  y: 2\nm2: &am2 !tag\n  y: 9\n  z: 3\ncn: *an # c\ncb: *ab\nci: *ai\ncf: *af\ncs: *as\nca: *aa\ncm: *am\nmg1:\n  x: 10\n  <<: *am\nmg2:\n  <<: [*am, *am2]\n");
    y_ok("a: &dup 1\nb: &dup 2\nc: *dup\n");
    y_ok("a: []\nb: [1, 2, ]\nc: [1, [2, 3], {k: v, \"dq\": 'sq', 'sq2': 1, emp:, bare}]\nd: {} # c\n");
    y_ok("m: &fm {a: 1, b: 2}\nm2: &fm2 {b: 3, c: 4}\nf1: {a: 9, <<: *fm}\nf2: {<<: [*fm, *fm2]}\n");
    y_ok("[a\n  b,\n  c]\n");
    y_ok("[ # c\n  1, # c2\n  2, \"dqval\", &fa !ft foo   , *fa]\n");
    y_ok("[foo # c\n, bar \n  baz, p\n\n  q]\n");
    y_ok("s0: |\n\n  leading_blank\n");
    y_ok("a: \"foo \n  bar\"\n");
    y_ok("s1: |2\n  a\n    \n  b\ns2: >\n  a\n\n    b\n");
    y_ok("mlc: a\n  # comment\nk: 1\n");
    y_err("a: 1\n- 2\n");
    y_err("- 1\nk: 2\n");
    y_ok("- - a\n  - b\n- x: 1\n  y: 2\n-\n- \"dq\"\n- 'sq'\n- |\n  blk\n- [1, 2]\n");
    y_ok("k1: # c\n  - 1\n  - 2\nk2:\nk3: v\n");
    let bads = [
        "", "# only\n", "---\n...\n",
        "a: \"unterm", "a: \"\\",
        "a: 'unterm",
        "a: |x\n  hi\n", "a: |0\n  hi\n",
        "a: & 1\n", "a: *missing\n", "a: &r [*r]\n",
        "m: &m 1\na:\n  <<: *m\n", "a:\n  <<: [1]\n",
        "a: [1", "a: {", "a: {a: 1", "a: {k: \"v\" x}",
        "a: {<<: 1}", "a: {<<: [1]}",
        "\"badkey: 1\n", "'badkey: 1\n",
        "a: [1, *missing]\n",
        "a: {k: *missing}\n",
        "[& 1]\n",
        "[\"unterm",
        "[x: y]\n",
        "a: &r\n  b: *r\n",
        "a: {a: 1, a: 2}",
        "a: \"ok\"\na: 2\n",
    ];
    for b in bads { y_err(b); }
}
