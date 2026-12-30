#=
Starting the server and the runner, and logging. Adapted from MicrosimAPIv1 (its module
file, `microsim-api-oxygen.jl`, `scotben-runner.jl` and `utils.jl`).

The server and the runner are separate processes, as in v1: the server answers requests and
queues runs; the runner takes runs from the queue and does them. Both register the editions
first. See `bin/`.

The ports differ from v1's (9091 and 8999), so the two can run side by side.
=#

const LIVE_PORT = 9092
const DEV_PORT = 8998

const CORS_HEADERS = [
    "Access-Control-Allow-Headers" => "*",
    "Access-Control-Allow-Methods" => "POST, GET, OPTIONS" ]

"""Answer browsers' pre-flight requests. See https://juliaweb.github.io/HTTP.jl/stable/examples/#Cors-Server"""
function CorsMiddleware( handler )
    return function( req::HTTP.Request )
        HTTP.method( req ) == "OPTIONS" && return HTTP.Response( 200, CORS_HEADERS )
        return handler( req )
    end
end

"""A logger that flushes after every message, so logs are complete if the process dies."""
struct FlushingLogger <: AbstractLogger
    logger :: AbstractLogger
    io :: IO
end

Logging.min_enabled_level( fl::FlushingLogger ) = Logging.min_enabled_level( fl.logger )
Logging.shouldlog( fl::FlushingLogger, args... ) = Logging.shouldlog( fl.logger, args... )
Logging.catch_exceptions( fl::FlushingLogger ) = Logging.catch_exceptions( fl.logger )

function Logging.handle_message( fl::FlushingLogger, args...; kwargs... )
    Logging.handle_message( fl.logger, args...; kwargs... )
    flush( fl.io )
end

"""
Log to `~/api-logging/MicroapiScotben-<date>-<postfix>.log`, or to `stderr` if `postfix`
is `nothing`.
"""
function start_logging( postfix::Union{String,Nothing} )
    io = if isnothing( postfix )
        stderr
    else
        dir = joinpath( homedir(), "api-logging" )
        mkpath( dir )
        open( joinpath( dir, "MicroapiScotben-$(Dates.format( now(), "dd-u-YYYY" ))-$(postfix).log" ), "a" )
    end
    global_logger( FlushingLogger( SimpleLogger( io, Logging.Info ), io ))
end

"""Build and register the editions. Both the server and the runner do this first."""
function initialise!()
    ctx = scotben_context()
    register_scotben_editions!( ; ctx )
    register_bc_edition!( ; ctx )
end

"""
Start the server. `revise=:eager` (with Revise loaded) reloads changed routes, for
development.
"""
function serve_api( ; port=LIVE_PORT, log="server-live", revise=nothing, async=false )
    start_logging( log )
    initialise!()
    kw = isnothing( revise ) ? (;) : (; revise)
    Routes.serve( ; middleware=[CorsMiddleware], port, async, kw... )
end

"""
Stop the process if any handler stops, so that systemd restarts it, as v1 does.
"""
function watch_handlers( tasks :: Vector{Task}; poll_seconds = 5 )
    while true
        for (i, t) in enumerate( tasks )
            if istaskdone( t )
                try
                    fetch( t )
                    @error "runner handler $i returned unexpectedly; exiting"
                catch e
                    @error "runner handler $i failed; exiting" exception=(e, catch_backtrace())
                end
                exit( 1 )
            end
        end
        sleep( poll_seconds )
    end
end

"""Start the runner: `handlers` tasks taking runs from the queue. Doesn't return."""
function run_queues( ; handlers=2, log="runner-live" )
    start_logging( log )
    initialise!()
    watch_handlers( create_queues( handlers ))
end
