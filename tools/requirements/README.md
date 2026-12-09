# Requirements catalog scripts

These three scripts write and check the generated parts of the requirements catalog in [`docs/design/requirements/`](../../docs/design/requirements/README.md). The tooling is owned by R1 (`@Cruz1122`). The catalog content is owned by R5 (`@altamayo02`).

The scripts use only the standard library. They were last run with Python 3.14. Run them from the repository root, and keep the `-I` flag: `trace.py` has the same name as a standard library module, and isolated mode keeps the script directory off the import path.

| Script | Writes | Reads |
|---|---|---|
| `decisions.py` | `16_resolved_questions.md` and the `Resolution` lines of files `01` to `15` | The resolution data inside the script |
| `trace.py` | `17_traceability.md`, only with `--write` | The GDD text and the catalog |
| `balance.py` | `18_balance_baseline.md`, only with an output path | The balance values inside the script |

## What you edit by hand, and what you do not

- Requirements in files `01` to `15`: edit the file. Do not edit the `Resolution` lines or a `Status` of `Resolved`. `decisions.py` writes both.
- Resolved questions: edit the `D`, `SOURCES`, and `SHORT_FOR` tables in `decisions.py`. The next run overwrites a hand edit of `16_resolved_questions.md` or of a `Resolution` line.
- Balance values: edit the constants at the top of `balance.py`.
- `17_traceability.md` and `18_balance_baseline.md`: never edit them. Run the script again.

## Run order after a change

`trace.py` reads what `decisions.py` writes, so run them in this order:

```bash
python3 -I tools/requirements/decisions.py docs/design/requirements
python3 -I tools/requirements/trace.py <gdd.txt> docs/design/requirements --write
python3 -I tools/requirements/balance.py docs/design/requirements/18_balance_baseline.md
git diff --stat docs/design/requirements
```

A second run of the same commands must leave `git diff` unchanged.

## `decisions.py`

```bash
python3 -I tools/requirements/decisions.py docs/design/requirements
```

It writes `16_resolved_questions.md` from the tables inside the script. Then it removes every `Resolution` line from files `01` to `15` and writes them again, so a run is idempotent. A requirement with the status `Open` becomes `Resolved` when every question that affects it is `Closed`. It goes back to `Open` when one of them is not. The script leaves every other status as it is.

It stops with an assertion error when a question names a requirement that no file contains, or when the number of questions is not 52.

## `trace.py`

```bash
python3 -I tools/requirements/trace.py <gdd.txt> docs/design/requirements          # check only
python3 -I tools/requirements/trace.py <gdd.txt> docs/design/requirements --write  # check, then write the matrix
```

`<gdd.txt>` is the GDD v1.1.0 exported as plain text. That file is not in the repository. Ask R1 or R5 for it, and do not commit it.

The script prints the counts and one `ERROR` line per problem. It exits with `1` on any error and writes nothing in that case. The errors are:

- A requirement or a question cites an item that the GDD does not contain.
- A requirement lacks a field, has an unknown status, or has a duplicated or out-of-order ID.
- A file names a requirement that does not exist.
- An acceptance check names a test or a table that its `Source` line lacks.
- A resolved question and a requirement that it affects do not cite each other.
- A GDD section, table, figure, resource, scene, or test has no requirement and no reason in `NO_REQUIREMENT`.

## `balance.py`

```bash
python3 -I tools/requirements/balance.py                                               # check only
python3 -I tools/requirements/balance.py docs/design/requirements/18_balance_baseline.md  # check, then write
```

The script asserts the values that the GDD fixes and the three balance hypotheses of GDD section 3.7. A value change that breaks one stops the run with an assertion error before it writes the file. It prints a three-line summary on success.

## Limits

- CI does not run these scripts. `trace.py` needs the GDD text, which is not in the repository.
- The date in the generated files is a constant in each script, not the day of the run.
