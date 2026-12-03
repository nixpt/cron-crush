# cron.crush

5-field cron expressions in Crush, built on [kaal.crush](../kaal-crush): parse
an expression, ask whether an instant matches, and get the next occurrences as
instants or as timeline slots.

```crush
import cron
import kaal

fn main() {
    let job = cron.cron_parse("0 9 * * 1-5")      // weekdays at 09:00 UTC
    let from = kaal.ts_from_civil(2024, 1, 1, 0, 0, 0, 0)
    let runs = cron.cron_occurrences(job, from, 3)
    let i = 0
    while i < len(runs) {
        io.print("run ", kaal.ts_to_rfc3339(runs[i]))
        i = i + 1
    }
    // run 2024-01-01T09:00:00Z
    // run 2024-01-02T09:00:00Z
    // run 2024-01-03T09:00:00Z
}
```

## Grammar

```
┌─ minute        0-59
│ ┌─ hour        0-23
│ │ ┌─ day of month  1-31
│ │ │ ┌─ month       1-12   (JAN..DEC)
│ │ │ │ ┌─ day of week 0-7  (SUN..SAT; 0 and 7 are Sunday)
0 9 * * 1-5
```

Each field accepts:

| Form | Meaning |
|---|---|
| `*` | every value |
| `5` | exactly 5 |
| `MON`, `JAN` | a name, any case, 3 letters |
| `1-5` | a range, inclusive |
| `1,15,30` | a list |
| `*/15` | every 15th value from the start of the range |
| `1-5/2` | every 2nd value inside the range |
| `5/10` | from 5 to the maximum, every 10 (Vixie's shorthand) |

Macros: `@hourly` `@daily` `@midnight` `@weekly` `@monthly` `@yearly`
`@annually`. `cron_text` returns the expression as written, so `@daily` stays
`@daily` rather than expanding to `0 0 * * *`.

Parsing never throws. `cron_parse` always returns a complete schedule; ask
`cron_is_valid`, and `cron_error` when it is not:

```crush
let bad = cron.cron_parse("0 25 * * *")
io.print(cron.cron_error(bad))   // hour: out of range 0-23: 25
```

## API

| Function | Result |
|---|---|
| `cron_parse(text)` | a schedule map, valid or not |
| `cron_is_valid(schedule)` | `Bool` |
| `cron_error(schedule)` | `String` (empty when valid) |
| `cron_text(schedule)` | the expression as given |
| `cron_matches(schedule, instant)` | `Bool` — does this minute match? |
| `cron_occurrences(schedule, after, limit)` | `[Int]` instants, strictly after `after` |
| `cron_next(schedule, after)` | `{ ok, value }` — first occurrence, or `ok: false` |
| `cron_timeline(schedule, after, end, limit, slot)` | kaal `Interval` list of fixed-length slots |

Instants are `Int` epoch milliseconds, as in kaal. `cron_timeline` clips slots
to `end` (`null` for no end) and merges overlaps through
`kaal.timeline_insert`, so a one-hour job that runs every 45 minutes comes back
as one continuous interval.

A schedule is a **map**, because a Crush struct field cannot hold an array:

```
"ok": Bool          "error": String       "text": String
"minutes", "hours", "days", "months", "weekdays": [Int]   sorted, unique
"dom_any", "dow_any": Bool                 the field was exactly `*`
```

Any map you build with those keys works as a schedule, so a caller can hand
`cron_matches` a set built at runtime instead of parsing text.

## Semantics

- **UTC, minute granularity.** Cron has no time-zone concept and neither does
  this module; a DST-aware runner belongs in the embedder. Seconds are ignored,
  so `0 9 * * *` matches 09:00:00 through 09:00:59.
- **Day rule (Vixie cron).** When both day-of-month and day-of-week are
  restricted, a day matches if **either** does: `0 0 13 * 5` fires on the 13th
  and on every Friday. When one field is `*`, only the other is consulted.
  `*/1` counts as restricted, not as `*`.
- **Strictly after.** An occurrence equal to `after` is not returned again.
- **Occurrences jump, they don't scan.** A disallowed month moves to the first
  allowed month, a disallowed day to the next midnight (or the next month when
  day-of-month can no longer match), and a disallowed hour to the next allowed
  hour. "Every 15 minutes" and "Feb 29" cost about the same.
- **Ten-year horizon.** The search stops ten years after `after`, which is what
  makes an impossible expression such as `0 0 30 2 *` return `[]` instead of
  looping forever. Every real expression finds its occurrences long before that.

## Not implemented

Seconds, years, time zones/DST, `@reboot`, and the Quartz extensions (`L`, `W`,
`#`). `MON#2` is a parse error, not a silently ignored field.

## Tests and style

```sh
./run-tests.sh                 # five crush-test suites
./scripts/style.sh             # polish: fmt --check + lint
./scripts/style.sh --fix       # rewrite with `polish fmt`
examples/cron-cli/tests.sh     # CLI smoke tests
```

The tests need `kaal.crush` and `crush_test.crush`: `run-tests.sh` looks in
`../kaal-crush` (`KAAL_DIR=`) and `../crush-test/src` (`CRUSH_TEST_DIR=`), and
runs each `tests/test_*.crush` as a crush-test suite. `tests/test_property.crush`
checks seeded invariants: the next occurrence is after the start and matches, a
matching minute is its own next, and occurrence lists are strictly ascending.

`scripts/style.sh` runs [polish](../polish) (`POLISH_DIR=`, default `../polish`)
and is strict: any finding fails, `P-LINE-LEN` included. A formatting failure
prints the patch `polish fmt` would apply, not just the file name. Long import
lists are split across several `import` statements of the same module, since a
single list cannot be wrapped and polish never reflows.

The package declares `kaal` as a path dependency, so `crush-pkg check` /
`crush-pkg build` resolve it from `capsule.toml`:

```sh
crush-pkg build      # 150 function(s), no capabilities
```

## Example CLI

`examples/cron-cli` is a small command line over the library, built with
[facet](../facet) for argument parsing and [table.crush](../table-crush) for
the listing. Every command takes the instant explicitly, so the CLI needs no
clock and no host capability:

```sh
cd examples/cron-cli
./run.sh next "0 9 * * 1-5" 2024-01-01T00:00:00Z   # 2024-01-01T09:00:00Z
./run.sh list "0 9 * * 1-5" 2024-01-01T00:00:00Z 3 # a table of three runs
./run.sh match "*/15 * * * *" 2024-01-01T00:15:00Z # match
./run.sh validate "0 25 * * *"                    # prints the reason, exits 1
./run.sh --help
./tests.sh                                         # exact-output smoke tests
```

`run.sh` puts `../kaal-crush/src`, `../table-crush/src` and the facet checkout
on the import path (`FACET_DIR=` picks another facet). Exit status: 0 ok, 1
invalid expression, 2 bad arguments.

## License

Licensed under either of [MIT](LICENSE-MIT) or [Apache License 2.0](LICENSE-APACHE) at
your option.
