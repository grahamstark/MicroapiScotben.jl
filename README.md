# MicroapiScotben

[ScotBen](https://github.com/grahamstark/ScottishTaxBenefitModel.jl), the Scottish
tax-benefit microsimulation model, served through the
[microapi](https://github.com/grahamstark/microapi) spec, version 0.2.0.

Clients can:

* browse the model's parameters as a tree of pages, each with a description of its fields
  (labels, types, limits, units and rules);
* store complete sets of page values, which are validated and given ids computed from their
  contents;
* run a base and a reform, follow the run's progress, and fetch its tables, charts and a zip
  bundle of everything.

Three editions: `simple-2026a` and `basic-income-2026a` run the whole model over the survey
data; `budget-constraint-2026a` draws one household's budget constraints under a base and a
reform, with the household as a settings page.

## Getting started

```sh
createdb -h /var/run/postgresql -U postgres scotben_api
createdb -h /var/run/postgresql -U postgres scotben_api_test
psql -h /var/run/postgresql -U postgres -d scotben_api -f db/schema.sql
psql -h /var/run/postgresql -U postgres -d scotben_api_test -f db/schema.sql

julia --project=. -e 'using Pkg; Pkg.instantiate(); Pkg.test()'
julia --project=. -t 4 bin/dev.jl      # server and runner together, on port 8998
```

Then try `curl localhost:8998/models/scotben/editions/simple-2026a`.

ScotBen finds its data through `LocalPreferences.toml`, which is machine-specific and not
in git.

For the live service, `bin/server.jl` (port 9092) and `bin/runner.jl` run as separate
processes, as MicrosimAPIv1's did.

## Reading the code

Start with [docs/code-guide.md](docs/code-guide.md).

## Licence

MIT: see [LICENSE](LICENSE).
