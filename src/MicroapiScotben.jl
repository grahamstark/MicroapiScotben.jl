"""
ScotBen as a microapi server: an implementation of the microapi spec
(https://github.com/grahamstark/microapi), version 0.2.0.

Start with `docs/code-guide.md`. In brief:

* `ids.jl`, `problems.jl`, `descriptions.jl`: general pieces, with no ScotBen in them;
* `editions.jl`: what a model offers through the API, and the registry of editions;
* `curated.jl`, `outputs.jl`, `scotben.jl`: ScotBen's editions, pages, runs and outputs;
* `budget-constraints.jl`: the budget constraint edition, with its household settings page;
* `db.jl`, `runner.jl`: stored sets and runs, and the run queue;
* `routes.jl`: the URLs, in the submodule `Routes`;
* `server.jl`: starting the server and the runner.
"""
module MicroapiScotben

using ArgCheck
using Dates
using HTTP
using JSON
using LibPQ
using Logging
using Observables
using StructUtils
using Tables: rowtable

import StructUtils.fieldtags as ftags
import StructUtils.DefaultStyle as DefStyle

using ScottishTaxBenefitModel
using .Definitions: WEEKS_PER_YEAR, WEEKS_PER_MONTH, UBIMTBenTreatment
using .Monitor: Progress
using .Runner: do_one_run
using .RunSettings: Settings, TargetBCIncomes, TARGET_BC_INCOMES_STRS, ahc_hh, uc_full
using ScottishTaxBenefitModel: BCCalcs, ExampleHelpers
using .SFCBehavioural
using .STBOutput: summarise_frames!
using .STBParameters: TaxBenefitSystem, weeklyise!, get_default_system_for_fin_year, make_ubi_pre_adjustments!

import MicroVisualisations as mv

include( "ids.jl" )
include( "problems.jl" )
include( "descriptions.jl" )
include( "editions.jl" )
include( "db.jl" )
include( "curated.jl" )
include( "outputs.jl" )
include( "scotben.jl" )
include( "budget-constraints.jl" )
include( "runner.jl" )
include( "routes.jl" )
include( "server.jl" )

export serve_api, run_queues

end # module
