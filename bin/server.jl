#=
The live server, on port 9092. Logs to ~/api-logging/. Run with
    julia --project=. -t auto bin/server.jl
Runs are done by a separate process: see runner.jl.
=#
using MicroapiScotben
serve_api()
