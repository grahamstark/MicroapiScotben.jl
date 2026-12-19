#=
The live runner: takes runs from the queue and does them. Logs to ~/api-logging/. Run with
    julia --project=. -t auto bin/runner.jl
If a handler dies, the process exits, so systemd can restart it.
=#
using MicroapiScotben
run_queues( handlers=2 )
