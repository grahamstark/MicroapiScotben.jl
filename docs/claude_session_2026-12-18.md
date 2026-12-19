# Claude Code session: the microapi spec repo, a first implementation, and a package of its own, 18 December 2026

This is a record of a Claude Code session between Graham Stark and Claude (Opus 5.5). It follows on from `claude_session_2026-12-16.md`, which covers 16–17 December in the same session.

The user's messages are quoted exactly. Claude's replies are condensed, and tool output is left out.

Repositories:

* MicrosimAPIv1, branch `claude-dev`, then `microapi`: `~/julia/vw/MicrosimAPIv1`
* the spec: `~/julia/dev/microapi`, on GitHub as `grahamstark/microapi`
* the new package: `~/julia/dev/MicroapiScotben.jl`

---

### 1. Decisions on the spec

The revised sketch (`spec-repo-sketch-r2_2026-12-16.md`) ended with a list of open decisions. Graham answered them in `gks-replies-to claude.md`, and pasted the answers in:

> **User:** 1. The name of the spec project: Microapi? Or your better suggestion
>
> 2. The licences: current is MIT - stick with that unless you have good reason otherwise;
>
> 3. The adapter's language (Python or Julia): both?
>
> 4. Version numbering (I'd use 0.x). sounds fine.
>
> 5. Rules for runs with more than two scenarios: is every scenario compared with the first, are all pairs compared, or
> does the client name the pairs? Perhaps both optionally "compare to first", or "compare cumulatively". He's an old
> example of comparing cumulatively that works quite well:
> https://ifs.org.uk/journals/ten-years-mrs-thatcher-distributional-consequences
>
> 6. Whether help text is inline Markdown or a link, or either: markdown, since you could always embed links in it. Or
> does some other format work better with JSON?
>
> 7. ScotBen's pages: which sub-structs of TaxBenefitSystem become pages as they stand, and how lmt and nmt_bens are
> split: This is a good question. lmt and nmt are themselves split into sub-structs, so ideally we should be able to
> support a heirarchy of structs. My original draft of this (it's not in the current implementation, and may have existed
> only in my head) had a set_page instruction which set the position in the heirarchy you were working from (only look at
> lmt- subsystems, for instance). In general, I'd want to always keep the existing structs because it's a maintenance
> nightmare otherwise, but other models could do whatever they want, I suppose.

**Claude** wrote the answers into section 8 of the sketch, with its views on each:

* **The name:** it advised against "Microapi". "Micro API" is already a common term for small web services, so the project would be hard to find in searches. It suggested something plainer, such as "Microsimulation API" (`microsim-api`).
* **MIT:** fine, and it suggested using it for the spec text too.
* **Both adapter languages:** it disagreed. Two adapters would mean tracking PolicyEngine's changes twice, and users reach the adapter over HTTP, so its language doesn't matter to them. It suggested one adapter, written in Julia as a model backend inside the existing server, with thin client libraries in both Julia and Python instead.
* **0.x:** agreed.
* **The scenario comparisons:** `compare` is `first` (the default), `previous` (cumulative, as in the IFS Thatcher example), or a list of explicit pairs.
* **Markdown:** agreed. The spec says CommonMark, and that clients render it with raw HTML turned off.
* **Subsystems:** these form a tree that follows ScotBen's existing structs. Any node can be a page, chosen by its path in the URL, which does the job of the `set_page` idea.

> **User:** 3. Just use python.

**Claude** recorded Python as decided: the adapter runs as a separate server, as the sketch already described.

> **User:** yes, commit and push all three

The sketch, Graham's replies and his one-line change to the PolicyEngine mapping were committed as `d3bd3d3`. The name was the only decision left open.

> **User:** microapi

> **User:** yes, commit and push

Committed as `17a5335`.

### 2. The spec repository

> **User:** please set up the repo

**Claude** began setting it up in `~/julia/vw/microapi`. Two messages came while it worked:

> **User:** sorry, actually, would you mind moving it to ~/julia/dev/ rather than ~/julia/vw/

> **User:** and we base ourselves in ~/julia/dev/ there's the deveopment version of scotben in therer

It moved the repository to `~/julia/dev/microapi` and carried on. The repository holds:

* **The spec:** `spec/openapi.yaml` (OpenAPI 3.1), with its paths, shared components and JSON Schemas (2020-12). Every example in `spec/examples/` validates against its schema.
* **Conventions:**
  * errors are RFC 9457 problem details;
  * successful responses have no envelope;
  * sets and runs are immutable, and their ids are UUIDv5s of the content's RFC 8785 canonical JSON;
  * rate limits are 429 with `Retry-After`;
  * an optional bearer key.
* **Tools:**
  * a reference implementation of the ids in Python, with test vectors;
  * an example checker;
  * a toy server, using only Python's standard library.
* **A conformance suite** (pytest) that tests any server from outside. It passed all 15 tests against the toy server.
* **Docs:** concepts, conventions, the description format, an implementer's guide, and notes on the PolicyEngine adapter.
* **Licence and CI:** MIT, and a GitHub Actions workflow.

The Redocly linter found the spec valid.

> **User:** I've put this on Github at https://github.com/grahamstark/microapi/

The web upload had left out the dotfiles (`.github/workflows/ci.yml` and `.gitignore`). Claude added them (`a1be7f3`) and pushed, and CI passed.

### 3. Implementing the spec in MicrosimAPIv1

> **User:** that's great. What I think we/you should do now is turn the existing MicrosimAPIv1 into something that implements the spec. I'd prefer something based on that package since that gives me the best chance of understanding the code fully.

**Claude** read v1 and ScotBen's parameter code, and wrote `docs/microapi-implementation-plan.md` (`54e0f94`).

* **The approach:** the new code would sit beside v1's routes in the same server, in new files.
* **Stages:**
  1. ids and descriptions;
  2. read-only routes;
  3. stored sets;
  4. runs;
  5. the front end, later.
* **A gap in the spec:** the spec didn't say which subsystem's sets can be a scenario's base. The plan proposed a new field, `scenarios.base_subsystem`.

Claude asked four questions. Graham chose:

* to add `base_subsystem` to the spec;
* a new branch, `microapi`;
* the development ScotBen in `~/julia/dev`.

He didn't answer the fourth, which asked whether to allow exactly two scenarios for now. Claude went with its recommendation, which was two: MicroVisualisations builds its outputs for pairs.

The spec went to 0.2.0 with `base_subsystem` (`b30060c`). The toy server and conformance tests were updated to match.

**Claude** then wrote eight new files in MicrosimAPIv1.

* **The general pieces:**
  * canonical JSON and content ids, matching the spec's vectors;
  * problem responses;
  * descriptions of `@tags` structs, and validation.
* **ScotBen's editions:**
  * every sub-struct of `TaxBenefitSystem` as a page;
  * Graham's `SimpleParams` and `UBIParams` as curated pages;
  * current-law bases for Scotland and the rest of the UK.
* **The rest:** stored sets, runs, a run queue, and every route in the spec.

Things found on the way:

* **Scotland 2027-28 won't load:** one LHA rates file is missing from the data, so the bases are 2025-26 and 2026-27.
* **Oxygen catches handler errors itself,** before any middleware sees them. Each route wraps its body in `microapi_guard` instead.
* **LibPQ sends Julia's `nothing` as the string "nothing",** not SQL NULL. The fix is to pass `missing`.
* **`Base.get` was hidden:** `@oxidize`, used in v1's `uses.jl`, defines Oxygen's own `get` in the module, so the new code had to write `Base.get`.
* **A spec gap:** the spec doesn't say what resubmitting a failed run should do. Here, the run goes back in the queue.

The descriptions generated from the real ScotBen structs all validated against the spec's schema. The 14 conformance tests that don't do a run passed.

**The dev ScotBen failed on a real run.** Its code read the column `income_employee_pension_contributions`, but the data had `income_pension_contributions_employee`. Against the released ScotBen 0.1.7, all 15 conformance tests passed, including a real run.

The work was committed as `174c4eb` and `5d0a482`.

> **User:** yes, please.

That was to pushing the `microapi` branch, which Claude did.

### 4. Why the dev ScotBen failed

> **User:** I'm just checking why the claude-dev scotben didn't work. can I check: you're writing into ~/julia/vw/MicrosimAPIv1/ ?

**Claude** confirmed that it was. It added that it should have raised this, since Graham had said they were basing themselves in `~/julia/dev`. It had tried the dev ScotBen from a scratch environment, and that environment had no `LocalPreferences.toml`.

> **User:** I think the MicrosimAPIv1 was missing a file another Claude agent and added, LocalPreferences.toml so it was reading old datafiles. My mistake: I'd forgotten how much work has been done on the model since this MicrosimAPI was written a few months back.

**Claude** confirmed that this explained it:

* ScotBen reads its data directory through Preferences.jl, from the active project's `LocalPreferences.toml`.
* The scratch environment had no such file, so ScotBen read the old downloaded data.
* The file in MicrosimAPIv1 was staged for commit. ScotBen had deliberately stopped tracking its own copy, since it's machine-specific.

> **User:** Ah, good point. Unstage it please.

> **User:** there wasn't a gitignore at all.. I've added one with that in it. Well spotted

> **User:** I changed Project.toml to pick up the claude-dev versions of Scotben and the visualisations

**Claude** checked that GitHub's `claude-dev` branches matched the local copies, and noted two things:

* `Manifest.toml` pins exact commits, so later pushes need `Pkg.update`.
* The server would now find the December data.

### 5. A reading guide, and a bug

> **User:** yes, thanks. There's a lot of new code here - many thanks - but it'll take a wee while to understand it (if ever)

**Claude** committed the `.gitignore` and `Project.toml` (`c2e72ec`), and ran the conformance suite on the claude-dev versions. Graham interrupted while it was waiting for the result.

> **User:** yes, check the test result and write the guide

* **The test result:** the model run itself now worked with the December data. It then failed in MicroVisualisations, which still used `pl_from_settings`. ScotBen commit `a7acfae8` had replaced that with `pl_pre_computed` and `pl_from_official`.
* **The guide** (`docs/microapi-code-guide.md`) gives:
  * the order to read the files in;
  * the three structs everything else depends on;
  * one run traced through the code;
  * the parts that could be simpler.
* **A bug of Claude's,** found while writing it: in the first edition, a named base's unrepresentable fields (such as the BRMA tables) came from the default system, not from the chosen base. The base systems were stored with one id each, and the second edition overwrote the first one's ids.

> **User:** yes, please.

That was to fixing the bug, committing and pushing. A message arrived while Claude worked:

> **User:** I've fixed the thing in visualisation

**Claude** fixed the bug, keeping the base systems by set id, and checked it in both editions. It pulled Graham's MicroVisualisations fix in, and all 15 conformance tests passed on the claude-dev versions, including a real run with the December data. The fix and guide were committed (`3e948d3`, `5d35b64`) and pushed.

Git pointed out that the repository had been renamed to `MicrosimAPIv1`. Claude suggested updating the remote's URL.

> **User:** done

> **User:** I've cleared out STBIncomes

`uses.jl` no longer needed to accept both ScotBen versions. Claude updated the two docs that described the old check.

### 6. A package of its own

> **User:** I'm wondering if we should create a new package and database for all your changes, clearing out old stuff. It seems a bit more than just a new branch of my code.

**Claude** agreed, after checking how much of v1 the new code used.

* **What it used from v1:**
  * the database helper `execonn`;
  * 30 rows of output descriptions;
  * `SimpleParams`, `UBIParams` and their mappings;
  * about 60 lines of server plumbing.
* **What it didn't use:** v1's users, param hashes, run tables and routes. In the database, it used 1 of v1's 15 tables.

Its reasons for splitting:

* the code could be read on its own;
* tests would get their own database;
* v1 could stay live, untouched, until a new front end exists;
* moving was cheap now, with a conformance suite to check it.

It suggested two things, and asked four questions.

* **One way of loading the code,** with the routes kept in a module of their own.
* **Not splitting off a model-neutral server yet,** with only one model to go on.

> **User:** 1) MicroapiScotben.jl 2) scotben_api 3) start fresh, but please keep the dialogs in docs/ 4) leave. I've committed & pushed uses.jl

**Claude** built the package in `~/julia/dev/MicroapiScotben.jl`.

* **Source:** twelve files with plain names.
* **The routes** are in a submodule, `Routes`. `@oxidize` gives that module its own Oxygen server, so the rest of the package keeps `Base.get`. The package needs no second loading path.
* **`curated.jl`** holds Graham's `SimpleParams`, `UBIParams` and their mappings, with three small changes noted at the top of the file:
  * the structs lost a type parameter named `Float64`;
  * a unit typo ("£a pw") was fixed;
  * `map_simple_to_full!` takes the old basic rate from the system it's changing.
* **`outputs.jl`** holds the output descriptions, as data rather than a database table.
* **Databases:** `scotben_api`, and `scotben_api_test` for the tests.
* **Ports:** 9092 (live) and 8998 (development), so the package can run beside v1.
* **Scripts:** `bin/server.jl`, `bin/runner.jl`, and `bin/dev.jl`, which runs both in one process.
* **Docs:**
  * the earlier conversations and the plan;
  * a rewritten reading guide (`code-guide.md`);
  * this transcript.

All 95 tests passed. The full conformance suite passed against it, including a real run (3 min 15 s). The package was committed as `2143808`. It has no GitHub remote yet.

> **User:** yes, write today's transcript into docs

This file.
