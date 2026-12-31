#=
For development: the server on port 8998 and two run handlers in one process, logging to
the terminal, with Revise. Run with

    julia --project=. -t 4 -i bin/dev.jl

`-i` leaves you at a REPL with the server running. Without it, the script just serves until
it's stopped.

Revise picks up changes to function bodies as soon as a file is saved (`revise=:eager`): route
handlers, `scotben_run`, `bc_run`, and so on. The editions themselves (descriptions, named sets,
output catalogues) are built once at start-up, so after changing the code that builds them,
rebuild them at the REPL with

    M.initialise!()

Revise has to be loaded before Oxygen (which MicroapiScotben loads) for Oxygen's `revise`
option to work, hence the order below. It comes from your default environment.
=#
using Revise
using MicroapiScotben
import MicroapiScotben as M
M.start_logging( nothing )
M.initialise!()
M.create_queues( 2 )
M.Routes.serve( ; middleware=[M.CorsMiddleware], port=M.DEV_PORT, async=isinteractive(),
    revise=:eager, show_banner=false )
