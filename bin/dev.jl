#=
For development: the server on port 8998 and two run handlers in one process, logging to
the terminal. Run with
    julia --project=. -t 4 bin/dev.jl
=#
using MicroapiScotben
import MicroapiScotben as M
M.start_logging( nothing )
M.initialise!()
M.create_queues( 2 )
M.Routes.serve( ; middleware=[M.CorsMiddleware], port=M.DEV_PORT, async=false, show_banner=false )
