#=
Run with `julia --project=. -e 'using Pkg; Pkg.test()'`, or `include("test/runtests.jl")`.
Uses the `scotben_api_test` database (see db/schema.sql), never the live one.
=#
using Test
using HTTP
using JSON
using StructUtils

using MicroapiScotben
# internals the tests use
using MicroapiScotben: Routes, DB_NAME, execonn,
    MICROAPI_NAMESPACE, canonical_json, content_id,
    MicroapiJSON, MicroapiProblem, DescribeOptions, describe_struct, struct_values, apply_values!,
    flat_items, validate_values,
    MicroapiEdition, SubsystemNode, MICROAPI_SPEC_VERSION, register_edition!, get_edition,
    find_named, make_named_set, resolve_run_request, compare_pairs, queue_position

DB_NAME[] = "scotben_api_test"

include( "ids-tests.jl" )
include( "descriptions-tests.jl" )
include( "routes-tests.jl" )
include( "bc-tests.jl" )
