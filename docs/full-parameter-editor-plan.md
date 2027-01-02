# A plan for a full ScotBen parameter editor

A plan for discussion before any code is written. Drafted 2 January 2027, with Claude.

The aim is a web interface for the whole ScotBen tax-benefit system. It builds on the small examples in this package, ideally with no changes to the microapi API. Graham's starting notes:

1. The small examples in MicroapiScotben work well; build on them, and ideally don't change the API.
2. StructUtils annotations are fine, but say if something else would serve better, or if a new module is worth writing.
3. ScotBen's parameters have no annotations, and StructUtils isn't a dependency. Start with what's there: struct and field names.
4. The front end should build a hierarchical menu of all the parameter subsystems.
5. `docs/policy_parameters_for_inputs_lmem.xml`, from an old project, is worth referring to. Labels and descriptions may be too long to keep next to the parameters, so they may need an external file, possibly in several languages.
6. Whole subsystems (Julia structs), as well as single parameters, need labels and descriptions; those for subsystems will be longer.
7. Could Julia's type system carry much of the metadata? For example, a `TaxAllowance` type could mean annual, non-negative and uprated a certain way, as `logicalType` did in the XML.
8. Could weeklyising and annualising be done in one standard way? Can the annotations be changed at run time?

The numbers below come from reading the source, not from a run: the datasets weren't available, and the API can't start without them (see "Working without the datasets").

---

## Where we are already

More of this exists than the notes assume.

**The whole tree is already served.** Both ScotBen editions (`simple-2026a`, `basic-income-2026a`) publish every sub-struct of `TaxBenefitSystem` as a page, built from the struct and field names (`add_model_nodes!` in `src/scotben.jl`). That's about 50 structs and 440 fields, counting fields that hold sub-structs. Each page comes with:

* its current-law values, and named sets for all four bases (Scotland and the rest of the UK, 2025-26 and 2026-27);
* periods, worked out by comparing values before and after `weeklyise!` (`detect_periods`);
* the rate/band rules for income tax and National Insurance;
* council codes, for maps keyed by council.

**The spec already has what the front end needs:**

* a subsystem tree (`children`, `has_children`);
* text in several languages (`{"en": …, "gd": …}`);
* `label`, `short`, `description` and Markdown `help`;
* `period`, `unit`, `min`/`max`, `as_percent`, `display`, `enabled_when` and `sums_to`.

It maps closely onto the old XML:

| XML | microapi |
|---|---|
| `Description type="label"` | `text.label` |
| `Description type="journalese"` | `text.short` |
| `Description type="description"` | `text.description` |
| `lang="en"` | `{"en": …}` |
| `EditInfo min`, `max`, `prec` | `edit.min`, `max`, `precision` |
| `treatAsPercentage` | `as_percent` |
| `display="hidden"` | `display: "hidden"` |
| `enabled="false"` | `enabled: false` |
| `sumsTo100` | a `sums_to` rule |

So **I don't expect any API changes.** (This particular XML file has no `logicalType` attribute, so point 7 is taken from Graham's description.)

**What's missing:**

* the front end only ever shows the curated page;
* labels are field names made readable (`uc_taper` → "Uc taper"), apart from 23 hand-written labels for the top level (`SCOTBEN_LABELS`);
* there are no descriptions;
* a few field types can't be represented yet, such as the LHA area tables. The generator lists those under `x-unsupported`, and leaves their values alone when a page is applied.

---

## 1. Metadata in three layers (points 3, 5, 6, 7)

Each layer overrides the one before:

1. **Worked out from the code:** names, runtime types, current-law values, and periods from the `weeklyise!` comparison. This already exists.
2. **Logical types** (point 7).
3. **External files** for text and editing details (points 5 and 6).

`@tags` on the curated structs (`SimpleParams`, `UBIParams`, `BCHousehold`) stays as it is and overrides everything else.

### Logical types: traits, not wrapper types

A real `TaxAllowance <: Real` wrapper would get into all the model's arithmetic: 187 fields are plain `RT`, used throughout the calculations. It would also become wrong after `weeklyise!`, when the value is no longer annual.

Instead, use a hierarchy of singleton types attached to fields by name:

```julia
abstract type LogicalType end
abstract type Amount <: LogicalType end
abstract type AnnualAmount <: Amount end
struct TaxAllowance <: AnnualAmount end
struct TaxThreshold <: AnnualAmount end
abstract type MonthlyAmount <: Amount end
struct UCElement <: MonthlyAmount end
struct PercentRate <: LogicalType end      # stored as 20, used as 0.2
struct Age <: LogicalType end
# ...
period( ::Type{<:AnnualAmount} ) = :year
minimum( ::Type{<:Amount} ) = 0.0
unit( ::Type{<:Amount} ) = "£"
```

That gives the shorthand in point 7: declare a field a `TaxAllowance` and it inherits annual, non-negative, pounds and its uprating rule. Subtypes can override any of these. The external file names the type as a string (`logical_type = "TaxAllowance"`), as `logicalType` did, so the files stay language-neutral.

Logical types get assigned from name patterns first, then explicit entries in the file:

| Field names | Logical type |
|---|---|
| `*_rates`, `taper` | `PercentRate` |
| `*_thresholds`, `*_bands` | thresholds |
| `*_age` | `Age` |

The `weeklyise!` comparison is kept as a cross-check on the assigned periods.

### External files: TOML

TOML is in the standard library, allows comments and long multi-line strings, and diffs well. Two kinds of file:

* **`structure.toml`** (language-neutral): logical type, min/max, precision, hidden/read-only, `enabled_when`, grouping and order.
* **`text.en.toml`, `text.gd.toml`, …**: `label`, `short`, `description`, `help`.

Entries are keyed by **struct type and field**:

```toml
[IncomeTaxSys]
label = "Income Tax"
description = """
Rates, bands and allowances for income tax on earnings, savings and dividends.
"""

[IncomeTaxSys.personal_allowance]
label = "Personal allowance"
short = "PA"
help = """
The amount of income each person can have before paying tax. It is withdrawn
at `personal_allowance_withdrawal_rate` above `personal_allowance_income_limit`.
"""
```

Some structs appear in more than one place, such as `HoursLimits`, which is at the top level and inside another struct. So path overrides are allowed where needed, for example `[paths."lmt.hours_limits"]`. The texts for a whole struct (point 6) go under the struct's own key, and can be as long as needed.

### Keeping external files in step with the code

This is their weak point compared with inline annotations, so two tools:

* **A skeleton generator:** writes every struct and field with readable labels marked `TODO`. It can copy in the inline comments from `STBParameters.jl` (`# pm`, `# NOT USED`, `# pct`) as hints.
* **A checker, run in the tests:** reports entries for fields that no longer exist, and fields with no entry.

### Where the files live

They start in MicroapiScotben, so ScotBen doesn't change (point 3). Later they could move to ScotBen's `params/`, since they describe the model and its own reports could use them too.

---

## 2. StructUtils, and whether annotations can change at run time (points 2 and 8)

**Keep StructUtils.** It's fine for the curated structs, and the model pages won't use inline annotations anyway. The alternatives don't help:

* **FieldMetadata.jl** takes the same compile-time approach.
* **ModelParameters.jl** is already a ScotBen dependency. It wraps values in `Param` objects, which changes the field types, so it's too intrusive.
* **Parameters.jl** (`@with_kw`) has no metadata.

**A new module:** worth writing, but not as an annotation macro. Once this settles, `descriptions.jl` plus the metadata and logical-type layer could be split out as a small package that any Julia model could use.

**The annotations can't be changed at run time.** `@tags` defines a method, `StructUtils.fieldtags(::StructStyle, ::Type{T})`, that returns a constant NamedTuple. The only way to change the tags is to redefine that method, which works under Revise but isn't a data store. The external files load into ordinary Dicts, and `M.initialise!()` reloads them.

---

## 3. Converting periods in one standard way (point 8)

**Today** there are about 20 hand-written `weeklyise!` methods, and `annualise!` only for income tax, `OtherBenefits` and `OtherScottishBenefits`. The hand-written code has bugs:

* income tax `annualise!` multiplies `pension_contrib_basic_amount` twice;
* it skips `property_rates`, `property_thresholds` and `personal_property_allowance`, which `weeklyise!` does convert;
* `weeklyise!(::HousingBenefits)` has a default argument of `WEEKS_PER_YEARs`, a typo that only fails when the default is used.

Nothing in the model calls `annualise!` now, so these bugs are dormant.

**The proposal:** one generic `convert_periods!(sys; to=:weekly)` that walks the system and uses each field's logical type: its period, and whether it's stored as a percentage. The awkward cases become logical types of their own:

* the child benefit withdrawal (`*= wpy/100`);
* `uc.capital_tariff` (`*= 4.35`);
* the minimum income floor, which is in monthly hours.

Going back to stored periods then comes free, as the exact inverse.

**Before switching over:** a test that compares the generic version with the current `weeklyise!` for every base from 2019 to 2027, Scotland and the rest of the UK. The only differences allowed would be the known bugs.

**What it also gives the front end:** a weekly, monthly or annual display toggle, converting on the client from the `period` it already receives. Values are still exchanged in their stored period, as the spec says.

This is a change to ScotBen, so it comes later and stands on its own.

---

## 4. The front end (point 4)

* **A new edition, `full-2026a`,** with the model pages and no curated page. This avoids mixing curated and model pages that set the same values (a curated page's `covers`). Registering an edition is server code, not an API change.
* **Page `/scotben-full/`:**
  * **On the left,** a tree menu built from `GET /subsystems`. It can be collapsed, searched by label, and marks pages you've edited.
  * **On the right,** the page editor, using `microapi-form.js`, which can already draw any description.
  * Choosing a base, resetting a page, and "show changes" (from the existing `changes` endpoint).
  * Edits kept in browser storage, so a long session survives a reload.
* **Running:** each edited page is stored as a set, and the scenario is the base plus those pages. Results reuse scotben-next's output code.
* **New widgets:**
  * rate and band pairs as one two-column table (the `length` rules already say which arrays pair up);
  * a table editor for large maps, such as the 32 councils.

---

## 5. Run settings

`RunSettings.Settings` has about 70 fields, and most are internal: paths, the uuid, data years, file names. Expose a chosen list as a `settings` subsystem, as the budget-constraint household does. Candidates:

* the means-tested and disability routing;
* the poverty-line source and the inequality measure;
* marginal rates and behavioural responses on or off;
* local runs by council.

This needs `scotben_run` to use its `settings` argument. At the moment it ignores it and starts from a fresh `Settings()`. Some settings change which outputs exist (the METR charts need marginal rates); the output catalogue's `needs` already covers that.

---

## Working without the datasets

ScotBen reads data when it loads, so the API can't start, even just to serve parameter descriptions, on a machine without the datasets. Front-end and metadata work shouldn't need them. Worth considering: load the data only when the first run starts.

---

## Phases

1. The metadata layer, skeleton generator and checker in MicroapiScotben. English text for the top level and the main pages (income tax, National Insurance, UC, …). The `full-2026a` edition.
2. The tree menu, the generic page editor and runs.
3. The run settings page.
4. Period conversion from logical types in ScotBen, tested against `weeklyise!`, plus the `annualise!` fixes.
5. Translations, and possibly splitting out the generic package.

---

## Questions for discussion

1. Logical types as traits, as above, or real wrapper types despite the cost?
2. Metadata keyed by struct type with path overrides, in TOML, starting in MicroapiScotben: does that suit?
3. A separate `full-2026a` edition, or the tree added to the existing editions' pages?
4. Which `Settings` fields should users see?
5. Which languages, and who would write the translations?
6. Fix the `annualise!` bugs now, as a small separate commit, or leave them for phase 4?
