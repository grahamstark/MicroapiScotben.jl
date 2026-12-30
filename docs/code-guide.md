# A reading guide to MicroapiScotben

MicroapiScotben serves ScotBen through the microapi spec, version 0.2.0
(https://github.com/grahamstark/microapi). It's about 2,600 lines in thirteen files, plus tests.
This guide says what each file is for, the order to read them in, and how one run travels
through them. It ends with the parts that could be simpler.

The code began on the `microapi` branch of MicrosimAPIv1 (18 December 2026) and moved here
the same day. The plan and the conversations that led to it are in this folder (see the end
of this guide).

## The idea in one paragraph

A **model** (ScotBen) has **editions** (`simple-2026a`, `basic-income-2026a`). An edition is a
tree of **subsystems** (pages): `it`, `ni`, `lmt.premia`, `SimpleParams`, and so on. Each
subsystem has a **description**, the spec's JSON form of its struct: labels, types, limits,
units and rules. A client sends a page's complete **values**. The server validates them,
stores them as an immutable **set**, and returns an id computed from the content. A **run**
names a base set and some page sets for each scenario. The runner rebuilds each scenario's
`TaxBenefitSystem` from those sets, runs ScotBen exactly as MicrosimAPIv1 did, and stores the
outputs.

## Reading order

Read in this order. Each file uses only the ones before it.

| # | File | Lines | What it does | How much to read |
|---|------|------:|--------------|------------------|
| 1 | `MicroapiScotben.jl` | 54 | The module: imports and includes | All of it |
| 2 | `problems.jl` | 72 | Error responses | All of it: every route uses it |
| 3 | `editions.jl` | 186 | The edition registry and the structs everything shares | All of it: this is the core |
| 4 | `routes.jl` | 292 | One handler per URL in the spec | Skim: most handlers are 5 lines |
| 5 | `curated.jl` | 220 | `SimpleParams`, `UBIParams` and their mappings | You wrote most of it, in v1 |
| 6 | `scotben.jl` | 417 | ScotBen's editions, composing scenarios, running | Carefully |
| 6a | `budget-constraints.jl` | 169 | The budget constraint edition and its household page | After `scotben.jl` |
| 7 | `runner.jl` | 187 | Checking run requests; the run queue | The queue is v1's pattern |
| 8 | `db.jl` | 165 | SQL for sets, runs, progress and outputs | Skim, with `db/schema.sql` beside it |
| 9 | `server.jl` | 96 | Starting the server and the runner; logging | Skim |
| 10 | `descriptions.jl` | 602 | Structs to descriptions, JSON to structs, validation | As needed: the biggest and most general file |
| 11 | `ids.jl` | 129 | Canonical JSON and content ids | Probably never: tested against the spec's vectors |

The thirteenth, `outputs.jl`, is just data: the 30 output items, with a line describing each
(v1's `result_description` table).

### 1. `MicroapiScotben.jl`

The `using` lines name exactly what the package takes from ScotBen: seven of its modules, and a few
names from each. The includes are in reading order.

### 2. `problems.jl`: errors

* **`MicroapiProblem`** is an exception carrying an HTTP status, a title and an optional list
  of field errors.
* **Helpers** for the common ones: `not_found`, `bad_request`, `conflict`, and `invalid`
  (a 422 with field errors).
* **`microapi_guard`** wraps every route's body. A thrown `MicroapiProblem` becomes an
  `application/problem+json` response; anything else is logged and becomes a plain 500.
  It's needed because Oxygen catches handler errors itself, before any middleware sees them.

### 3. `editions.jl`: the shared shapes

The whole design hangs on three structs.

* **`SubsystemNode`**: one page. It holds:
  * its path (`"lmt.premia"`);
  * its role (`system`, or `settings`);
  * its origin: `model` if it's one of ScotBen's own structs, `curated` if it's a hand-made
    page like `SimpleParams`;
  * its children;
  * `covers`: the model paths it sets, so that two overlapping pages can't go in one
    scenario;
  * its `description`.
* **`NamedSet`**: a set built in at start-up, such as `scotland-2026-27`. Named sets aren't
  stored in the database.
* **`MicroapiEdition`**: everything about one edition, including two functions:
  * `compose(base, pages)` builds a scenario's system object;
  * `run(run_id, scenarios, settings, progress)` runs the model and returns the outputs.
    `settings` holds the values of the run's settings pages, by path.

  These two are the only places the general code calls into ScotBen.

Editions live in the `EDITIONS` dictionary, filled by `register_edition!` at start-up. The
rest of the file turns these structs into the spec's JSON (`edition_json`, `node_json`, …),
finds sets by name or id (`find_named`), and checks that a scenario's pages exist and don't
overlap (`page_problems`).

### 4. `routes.jl`: the URLs

The routes are in a submodule, `Routes`. Oxygen's `@oxidize` gives the module it's called in
its own server, and defines `get`, `post` and the rest there, which hides `Base.get`. Keeping
that inside `Routes` means the rest of the package uses `get` as normal. The `using` line at
the top lists everything the routes take from the package.

Each `@get`/`@post` matches one path in the spec's `openapi.yaml`, in the same order. A typical
handler looks up the edition, and perhaps the node, calls one function from another file, and
returns `json_response(...)`. The handlers with real logic are:

* `POST …/sets`;
* `…/changes`, which uses `value_changes`;
* `GET …/outputs/{item}`.

### 5. `curated.jl`: the hand-made pages

`SimpleParams`, `UBIParams`, `map_full_to_simple`, `map_full_to_ubi` and the two
`map_simple_to_full!` methods are as in v1's `scotben-functions.jl`, with three changes,
listed at the top of the file:

* the structs lost the type parameter, which was named `Float64`;
* a unit typo was fixed;
* `map_simple_to_full!` now takes the old basic rate from the system it's changing.

`DEFAULT_PARAMS` (Scotland 2026-27) and `CURATED_DEFAULTS` are here too.

### 6. `scotben.jl`: ScotBen as a microapi model

Start at the bottom, with `register_scotben_editions!`. It builds both editions, using
`scotben_context` (what all ScotBen editions share, worked out once) and
`scotben_system_pages` (steps 1 to 4 below). For each one:

1. **Model nodes.** `add_model_nodes!` walks `DEFAULT_PARAMS` and makes a node for every
   sub-struct, recursively. A node's description comes from `describe_struct` (file 10).
2. **The base node.** A `TaxBenefitSystem` node covers the whole system. Its named sets are
   the bases. It's the edition's `base_subsystem`, the field added to the spec in 0.2.0.
3. **The curated node** (`SimpleParams` or `UBIParams`). `SIMPLE_MAPS_TO` and `UBI_MAPS_TO` say
   which model fields each curated field sets. They're used for the description and for
   `covers`. The real mapping is `map_simple_to_full!`.
4. **Named sets.** For each base from `scotben_bases()` (Scotland and rUK, 2025-26 and
   2026-27), it makes a named set for every node. Curated pages get theirs through
   `map_full_to_simple` and `map_full_to_ubi`.

The supporting pieces:

* **`detect_periods`** works out which amounts are annual or monthly. It runs `weeklyise!` on
  a copy and looks for values that were divided by `WEEKS_PER_YEAR` or `WEEKS_PER_MONTH`.
* **The rules** (`SCOTBEN_MODEL_RULES`, `SCOTBEN_CURATED_RULES`) say, for example, that there's
  one fewer income tax threshold than rates. `keep_valid_rules` drops any rule that current
  law itself breaks (the empty property tax arrays). That's the warning printed at start-up.
* **`scotben_compose`** builds one scenario's system:
  1. take the base: a named base's own Julia system (from `SCOTBEN_BASE_SYSTEMS`), so that
     fields the API can't show, like the BRMA tables, are right for that base;
  2. apply the model pages with `apply_values!`;
  3. apply a curated page with `map_simple_to_full!`;
  4. `weeklyise!`.
* **`scotben_run`** is v1's `do_run`, with two changes: the base is the first scenario instead
  of always the default system, and the results are keyed `(item, format)`. Base results are
  cached, as in v1.
* **`scotben_outputs`** turns the rows in `outputs.jl` into the spec's output catalogue.

### 6a. `budget-constraints.jl`: household budget constraints

The edition `budget-constraint-2026a` replaces the Dash app `bcd.jl` in Visualisations.jl.
Its system pages come from `scotben_system_pages`, as `simple-2026a`'s do. It adds a
**settings** page, `household` (the struct `BCHousehold`): the household, the wage and the
income measure to draw. It's a settings page because it's the same for both scenarios, and a
run request gives it under `settings`. Its named sets are `default` (used when a request names
none), `couple-two-children` and `lone-parent`.

`bc_run` builds the household with ScotBen's `ExampleHelpers.crude_construct_hh` (the
"built-in one" `bcd.jl`'s FIXME asked for), and draws each scenario's constraint with
`BCCalcs.makebc`. That takes under a second per scenario once compiled, so these runs don't
cache anything. Its three outputs are:

* `budget_constraints` (json): the points of both constraints, for clients that draw their
  own charts. The output item carries a JSON Schema of it;
* `budget_constraint_chart` (svg): MicroVisualisations' `draw_bc`;
* `budget_constraint_tables` (html): MicroVisualisations' table for each scenario.

`enum_labels` methods give the household's enums their display labels (see `descriptions.jl`).
The wage's help text warns that ScotBen raises wages below the minimum wage. At £10 an hour,
`bcd.jl`'s default, the model pays £12.71, so the chart's earnings understated what was paid.

### 7. `runner.jl`: runs

* **`resolve_run_request`** checks a `POST …/runs` body and reports every problem at once. It
  turns set names into ids and fills in defaults. The result is exactly what the run's id is
  computed from, so two identical requests get the same run.
* **`execute_run`** is what a queue handler does with a claimed run:
  1. load each set's values;
  2. `compose` each scenario;
  3. call `run`;
  4. store the outputs that were asked for;
  5. mark the run succeeded.
* **`grab_runs_from_queue`** and **`create_queues`** are v1's pattern: poll, claim with
  `skip locked`, catch and log failures.

### 8. `db.jl`: the database

Four tables (`db/schema.sql`): `param_sets`, `runs`, `run_progress` and `outputs`. JSON is
stored as text, as in v1. Each statement opens and closes its own connection (`execonn`).
Some details:

* **Which database:** `DB_NAME` says which database is used: `scotben_api` normally,
  `scotben_api_test` in the tests.
* **Timestamps** are formatted as ISO 8601 by Postgres (`RUN_COLUMNS`), which avoids adding a
  time zone package.
* **Nulls:** LibPQ sends Julia's `nothing` as the string "nothing", so SQL nulls are passed as
  `missing`.
* **Resubmitting** a failed or cancelled run puts it back in the queue (`create_run!`).

### 9. `server.jl`: starting up

* **`serve_api`** starts the server, on port 9092.
* **`run_queues`** starts the runner.
* **Both** call `initialise!()` first, which registers the editions.
* **The rest** is v1's: CORS, the flushing logger, and `watch_handlers`, which exits if a run
  handler dies, so that systemd can restart it.

The ports (9092 live, 8998 for development) differ from v1's, so the two can run side by
side.

### 10. `descriptions.jl`: structs ⇄ the spec's JSON

This file is general: it knows nothing about ScotBen, and works on any `@tags` struct. Its
three jobs:

* **Describing:** `describe_struct` turns a struct and its `edit` tags into a description:
  * `spec_type` maps Julia types to the spec's types;
  * `parameter_item` describes one field. The tags it reads are `label`, `help` (the field's
    description), `min`, `max`, `unit`, `prec` and `widget` (e.g. `slider`, `radio`);
  * `struct_items` collects the fields that share an `agroup` into one group, placed where
    its first field is;
  * `enum_labels(T)` gives display labels for enum `T`'s values. None by default: a model
    adds methods for its own enums, as `budget-constraints.jl` does;
  * fields with no JSON form (e.g. `Vector{SomeStruct}`) are listed under `x-unsupported`
    and left alone.
* **Values:** `struct_values` turns a struct into JSON values; `apply_values!` writes them
  back, into the struct you give it.
* **Validation:** `validate_values` checks values against a description. It checks types,
  limits, lengths, unknown or missing keys, and the rules, and returns every error with its
  key. Rules are checked only when the fields themselves are valid.

### 11. `ids.jl`: content ids

An id is `UUIDv5(namespace, kind + "\n" + canonical JSON of the content)`. Canonical JSON
(RFC 8785) fixes key order and number formatting, so every implementation gets the same id.
The UUIDv5 is written out by hand because `UUIDs.uuid5` unescapes backslashes in its input.

## One run, end to end

What happens when the basic-income page asks for a run in which the basic rate is 22%.

1. **Store the page.** The client posts the complete `SimpleParams` values to
   `POST /models/scotben/editions/simple-2026a/subsystems/SimpleParams/sets`:
   * the handler calls `validate_values` against the node's description;
   * if anything is wrong, the client gets a 422 listing every bad field;
   * otherwise `set_id` computes the id and `store_set!` inserts the set (201). If the same
     values were stored before, nothing is inserted and the answer is a 200 with the same id.
2. **Submit the run** to `POST …/runs`:

   ```json
   {"scenarios": [
       {"label": "Now", "base": "scotland-2026-27"},
       {"label": "22p", "base": "scotland-2026-27", "system": {"SimpleParams": "<id from 1>"}}]}
   ```

   * `resolve_run_request` checks it and swaps the names for ids;
   * `content_id("run", …)` gives the run's id;
   * `create_run!` inserts a pending row;
   * the client gets 202 and the run's JSON.
3. **Claim it.** In the runner process, a handler (`grab_runs_from_queue`) claims the run.
4. **Build and run.** `execute_run` composes each scenario and calls `scotben_run`. That
   reports progress through `record_progress!`, then stores the outputs with
   `save_outputs!`.
5. **Poll and fetch.** The client polls `GET …/runs/{id}` (`Retry-After: 2`) until the status
   is `succeeded`. Then it fetches `GET …/runs/{id}/outputs/deciles?format=svg`, or the bundle
   at `…/bundle.zip`.

## Running it

```sh
# once: create the databases (see db/schema.sql for the commands)
julia --project=. -e 'using Pkg; Pkg.test()'     # the tests, on scotben_api_test
julia --project=. -t 4 bin/dev.jl                 # server and runner in one process, port 8998
julia --project=. -t auto bin/server.jl           # live server, port 9092
julia --project=. -t auto bin/runner.jl           # live runner
```

ScotBen reads its data directory from `LocalPreferences.toml` in this folder. That file is
machine-specific and isn't in git: copy it from another ScotBen project.

To run the spec's conformance tests against the development server, from the microapi repo:

```sh
cd conformance
pytest --server http://localhost:8998 --model scotben --edition simple-2026a --runs
```

## Tests

| File | Needs | Checks |
|------|-------|--------|
| `test/ids-tests.jl` | nothing | ids against the spec's vectors (`test/data/ids.json`); number and string formatting |
| `test/descriptions-tests.jl` | nothing | descriptions, round trips and validation, on small test structs |
| `test/routes-tests.jl` | `scotben_api_test` | every kind of route, on a toy edition made from the same test structs |
| `test/bc-tests.jl` | ScotBen's data | the budget constraint edition: its household page, run requests, and a real run (about 2 minutes, mostly compiling) |

`test/data/ids.json` is a copy of `conformance/vectors/ids.json` in the microapi repo. Copy
it again when the spec's vectors change.

## Candidates for simplification

1. **`descriptions.jl` handles more types than ScotBen uses** (dates, Symbol-keyed maps, sets
   of enums). They're tested, but if only ScotBen's structs will ever be described, some of
   it could go.
2. **Weekly amounts have no `period`.** `detect_periods` can find annual and monthly amounts,
   but weekly amounts and rates both come out of `weeklyise!` unchanged, so neither gets a
   period. Edit tags on ScotBen's own structs, like those on `SimpleParams`, would settle it,
   and would also give the model pages proper labels.

## The documents in this folder

* **`code-guide.md`:** this guide.
* **`microapi-implementation-plan.md`:** the plan for implementing the spec, with progress
  notes. It was written while the code was in MicrosimAPIv1, so its file names have a `v2-`
  prefix, and its table names a `v2_` prefix.
* **The conversations**, in order:
  * `claude-outline.md`: the request for a review of MicrosimAPIv1;
  * `claude_session_2026-12-08_to_09.md`;
  * `claude_review_2026-12-09.md`;
  * `policyengine_mapping_2026-12-09.md`;
  * `claude_session_2026-12-16.md` (16–17 December);
  * `spec-repo-sketch_2026-12-16.md`, then Graham's `spec-repo-notes.md`, then
    `spec-repo-sketch-r2_2026-12-16.md`;
  * `gks-replies-to claude.md`;
  * `claude_session_2026-12-18.md`: the spec decisions, the spec repo, the first implementation in
    MicrosimAPIv1, and the move to this package.
