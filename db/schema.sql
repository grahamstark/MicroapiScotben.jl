-- The tables for MicroapiScotben. Create the databases and load this into each:
--   createdb -h /var/run/postgresql -U postgres scotben_api
--   createdb -h /var/run/postgresql -U postgres scotben_api_test
--   psql -h /var/run/postgresql -U postgres -d scotben_api -f db/schema.sql
--   psql -h /var/run/postgresql -U postgres -d scotben_api_test -f db/schema.sql

-- Stored parameter sets. Immutable: the id is the content id of (model, edition, subsystem,
-- values), so a row is never updated. Named sets (current law etc.) are built in memory when
-- the server starts and aren't stored here.
create table if not exists param_sets(
    id          uuid primary key,
    model       text not null,
    edition     text not null,
    subsystem   text not null,
    values_json text not null,
    text_json   text,
    dates_json  text,
    created     timestamptz not null default now() );
create index if not exists param_sets_by_subsystem on param_sets( model, edition, subsystem );

-- Runs. The id is the content id of the resolved request plus the model versions.
create table if not exists runs(
    id            uuid primary key,
    model         text not null,
    edition       text not null,
    status        text not null default 'pending'
                  check ( status in ( 'pending', 'running', 'succeeded', 'failed', 'cancelled' )),
    request_json  text not null,
    versions_json text not null,
    created       timestamptz not null default now(),
    started       timestamptz,
    finished      timestamptz,
    error         text );
create index if not exists runs_queue on runs( status, created );

-- Progress, one row per worker thread, as v1's run_state.
create table if not exists run_progress(
    run_id  uuid not null references runs on delete cascade,
    thread  integer not null,
    phase   text not null,
    done    integer,
    todo    integer,
    updated timestamptz not null default now(),
    primary key( run_id, thread ));

-- Outputs, by run. For a zip bundle, `data` is the file's path, as in v1.
create table if not exists outputs(
    run_id uuid not null references runs on delete cascade,
    item   text not null,
    format text not null,
    data   text not null,
    primary key( run_id, item, format ));
