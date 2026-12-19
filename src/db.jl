#=
The database: stored sets, runs, their progress and their outputs. The tables are in
`db/schema.sql`. Each statement uses a throwaway connection, as MicrosimAPIv1 did. JSON is
stored as text.
=#

"""
The database in use: `scotben_api` normally, `scotben_api_test` for the tests. Set it before
anything touches the database, e.g. `MicroapiScotben.DB_NAME[] = "scotben_api_test"`.
"""
const DB_NAME = Ref( "scotben_api" )

makeconn() = LibPQ.Connection( "dbname=$(DB_NAME[]) user=postgres host=/var/run/postgresql" )

"""Execute a statement with a throwaway connection."""
function execonn( statement::String, data::AbstractArray=[] )
    conn = makeconn()
    try
        return execute( conn, statement, data )
    finally
        close( conn )
    end
end

parse_json( s ) = (ismissing( s ) || isnothing( s )) ? nothing : JSON.parse( s; dicttype=MicroapiJSON )

nothing_if_missing( x ) = ismissing( x ) ? nothing : x
# LibPQ sends `nothing` as the string "nothing": SQL NULL has to be `missing`
missing_if_nothing( x ) = isnothing( x ) ? missing : x

# Postgres formats timestamps as ISO 8601 UTC itself, so no time zone package is needed.
iso( col ) = "to_char( $col at time zone 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"' ) as $(col)_iso"
const RUN_COLUMNS = "id::text as id, model, edition, status, request_json, versions_json, error, " *
                    join( iso.( ["created", "started", "finished"] ), ", " )

# ------------------------------------------------------------------ sets

"""
Store a set unless it's already there. Returns true if it was new.
"""
function store_set!( id::String, model::String, edition::String, path::String, values, text, dates )::Bool
    r = rowtable( execonn( """
        insert into param_sets( id, model, edition, subsystem, values_json, text_json, dates_json )
        values( \$1::uuid, \$2, \$3, \$4, \$5, \$6, \$7 ) on conflict( id ) do nothing returning id
        """, [id, model, edition, path, JSON.json( values ),
              isnothing( text ) ? missing : JSON.json( text ), isnothing( dates ) ? missing : JSON.json( dates )] ))
    return ! isempty( r )
end

"""A stored set as microapi JSON, or `nothing`."""
function load_set( id::String, model::String, edition::String, path::String )
    occursin( r"^[0-9a-fA-F-]{36}$", id ) || return nothing
    r = rowtable( execonn( """
        select * from param_sets where id = \$1::uuid and model = \$2 and edition = \$3 and subsystem = \$4
        """, [id, model, edition, path] ))
    isempty( r ) && return nothing
    row = r[1]
    s = MicroapiJSON( "id"=>string( row.id ), "subsystem"=>row.subsystem, "values"=>parse_json( row.values_json ))
    t = parse_json( row.text_json ); isnothing( t ) || (s["text"] = t)
    d = parse_json( row.dates_json ); isnothing( d ) || (s["dates"] = d)
    return s
end

# ------------------------------------------------------------------ runs

"""
Insert a pending run. If the run exists and failed or was cancelled, it's put back in the
queue (the spec doesn't yet say what resubmitting one should do); otherwise it's left alone.
Returns true if the run is newly queued.
"""
function create_run!( id::String, model::String, edition::String, request, versions )::Bool
    r = rowtable( execonn( """
        insert into runs( id, model, edition, status, request_json, versions_json )
        values( \$1::uuid, \$2, \$3, 'pending', \$4, \$5 )
        on conflict( id ) do update set status = 'pending', created = now(), started = null, finished = null, error = null
            where runs.status in ( 'failed', 'cancelled' )
        returning id
        """, [id, model, edition, JSON.json( request ), JSON.json( versions )] ))
    isempty( r ) && return false
    execonn( "delete from run_progress where run_id = \$1::uuid", [id] )
    execonn( "delete from outputs where run_id = \$1::uuid", [id] )
    return true
end

function load_run_row( id::String )
    occursin( r"^[0-9a-fA-F-]{36}$", id ) || return nothing
    r = rowtable( execonn( "select $RUN_COLUMNS from runs where id = \$1::uuid", [id] ))
    return isempty( r ) ? nothing : r[1]
end

"""
Claim the oldest pending run, marking it running, or return `nothing`. `skip locked` stops two
handlers claiming the same run.
"""
function claim_next_run()
    r = rowtable( execonn( """
        update runs set status = 'running', started = now()
        where id = ( select id from runs where status = 'pending' order by created limit 1 for update skip locked )
        returning $RUN_COLUMNS
        """ ))
    return isempty( r ) ? nothing : r[1]
end

function finish_run!( id::String, status::String; error=nothing )
    execonn( "update runs set status = \$2, finished = now(), error = \$3 where id = \$1::uuid", [id, status, missing_if_nothing( error )] )
end

"""Cancel a run if it's still pending. Returns true if it was cancelled."""
function cancel_run!( id::String )::Bool
    r = rowtable( execonn( """
        update runs set status = 'cancelled', finished = now() where id = \$1::uuid and status = 'pending' returning id
        """, [id] ))
    return ! isempty( r )
end

queue_position( row ) = row.status == "pending" ? Int( rowtable( execonn( """
    select count(*) as n from runs where status = 'pending' and created < ( select created from runs where id = \$1::uuid )
    """, [row.id] ))[1].n ) : nothing

# ------------------------------------------------------------------ progress

"""
Record a progress report from the model. As in v1, once the "run" phase is over, rows for
threads other than the first are removed so they don't hang about in progress bars.
"""
function record_progress!( id::String, p::Progress )
    if p.phase != "run"
        execonn( "delete from run_progress where run_id = \$1::uuid and thread <> 1", [id] )
    end
    execonn( """
        insert into run_progress( run_id, thread, phase, done, todo, updated ) values( \$1::uuid, \$2, \$3, \$4, \$5, now() )
        on conflict( run_id, thread ) do update set phase = \$3, done = \$4, todo = \$5, updated = now()
        """, [id, max( p.thread, 1 ), p.phase, max( p.count, 0 ), max( p.size, 0 )] )
end

function load_progress( id::String )
    rows = rowtable( execonn( "select * from run_progress where run_id = \$1::uuid order by thread", [id] ))
    isempty( rows ) && return nothing
    threads = [MicroapiJSON( "thread"=>r.thread, "phase"=>r.phase, "done"=>coalesce( r.done, 0 ), "todo"=>coalesce( r.todo, 0 ))
               for r in rows]
    total = sum( t["todo"] for t in threads )
    out = MicroapiJSON( "phase"=>rows[1].phase, "threads"=>threads )
    out["fraction_done"] = total > 0 ? min( 1.0, sum( t["done"] for t in threads ) / total ) : nothing
    return out
end

# ------------------------------------------------------------------ outputs

function save_outputs!( id::String, outputs::AbstractDict )
    for ((item, fmt), data) in outputs
        execonn( """
            insert into outputs( run_id, item, format, data ) values( \$1::uuid, \$2, \$3, \$4 )
            on conflict( run_id, item, format ) do update set data = \$4
            """, [id, item, fmt, string( data )] )
    end
end

"""(item, format) pairs stored for a run."""
output_keys( id::String ) =
    [(r.item, r.format) for r in rowtable( execonn( "select item, format from outputs where run_id = \$1::uuid", [id] ))]

function load_output( id::String, item::String, fmt::String )
    r = rowtable( execonn( "select data from outputs where run_id = \$1::uuid and item = \$2 and format = \$3", [id, item, fmt] ))
    return isempty( r ) ? nothing : r[1].data
end
