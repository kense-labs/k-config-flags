import std;
import config_flags from "..";
fn main() {
    var rows: config_flags::Entry[>..] = []; rows.push(config_flags::Entry { key: "db.name", value: "base", .. }); var e = config_flags::Problem { .. }; var n = 0;
    let args = ["--db.name=override", "--debug", "--count", "-2", "--empty=", "--", "--ignored"];
    assert(config_flags::parse_flags(args[..], 2, rows, e, n) == 0 && n == 6 && rows.len == 4 && rows[0].value[..] == "override" && rows[0].layer == 2);
    assert(rows[1].value[..] == "true" && rows[2].line == 3 && rows[2].value[..] == "-2" && rows[3].value.len == 0);
    let bad = ["--db.name=x", "--db.name=y"]; assert(config_flags::flags_diagnostic(config_flags::parse_flags(bad[..], 3, rows, e, n)) == "duplicate key" && e.line == 2 && e.key[..] == "db.name" && rows[0].value[..] == "override" && n == 6);
    var b: config_flags::Entry[>..] = []; assert(config_flags::parse_flags(args[..], 2, b, e, n) == 0 && b[0].value[..] == rows[0].value[..]);
    assert(config_flags::parse_flags(args[0..0], 3, rows, e, n) == 0 && n == 0 && rows.len == 4);
    print("E2E OK");
}
