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
            for j in 2 { let index = if j == 0 { first } else { second }; let i = config_flags::lookup(rows, keys[index]); if i < 0 || rows[i].layer != layer || rows[i].line != j + 1 || rows[i].value[..] != values[index] { ok = false; } }
        }
        law(k, want, rc == 0, ok); k += 1;
    } } }
}
