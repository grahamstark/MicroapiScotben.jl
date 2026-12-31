#=
ScotBen's budget constraint edition, `budget-constraint-2026a`: how one household's net
income changes with its gross earnings, under a base system and a reform. It replaces the
Dash app `bcd.jl` in Visualisations.jl.

The system pages are those of `simple-2026a` (the base, `SimpleParams`, and every model
page). The household is a settings page, `household`, since it's the same for both
scenarios. A run is quick (under a second per system once compiled): `BCCalcs.makebc` on
one example household, built as `bcd.jl` built it, now `ExampleHelpers.crude_construct_hh`.

The outputs are the points of both constraints as JSON, for clients that draw their own
charts; MicroVisualisations' `draw_bc` chart as SVG; and its HTML tables.
=#

const BC_EDITION = "budget-constraint-2026a"
const BC_HOUSEHOLD = "household"

@enum BCTenure owner_occupier private_renter council_renter
@enum BCAdults single_adult couple

enum_labels( ::Type{BCTenure} ) = Dict( "owner_occupier"=>"Owner occupier", "private_renter"=>"Private rented",
                                        "council_renter"=>"Council or housing association" )
enum_labels( ::Type{BCAdults} ) = Dict( "single_adult"=>"Single", "couple"=>"Couple" )
enum_labels( ::Type{TargetBCIncomes} ) = Dict( string( k )=>v for (k, v) in TARGET_BC_INCOMES_STRS )

"""
The household whose budget constraint is drawn, and what is drawn. As in `bcd.jl`: the adults
are 30; only the head works, at a fixed hourly wage, any number of hours; there's no other
income, no savings and no disability. Children under 5 are aged 1, 2, …; older ones 8, 9, ….
"""
@tags mutable struct BCHousehold
    wage :: Float64 & (edit=(; label="Hourly wage", min=1.0, max=100.0, unit="£ per hour", prec=2, widget="slider", agroup="Work",
        help="The working adult's gross wage. Wages below the minimum wage (£12.71 an hour in 2026-27) are raised to it by the model, so the earnings on the chart would understate what's paid."))
    adults :: BCAdults & (edit=(; label="Adults", widget="radio", agroup="Family"))
    children_under_5 :: Int & (edit=(; label="Children aged under 5", min=0, max=5, widget="slider", agroup="Family"))
    children_5_plus :: Int & (edit=(; label="Children aged 5 and over", min=0, max=8, widget="slider", agroup="Family"))
    tenure :: BCTenure & (edit=(; label="Tenure", widget="radio", agroup="Housing"))
    bedrooms :: Int & (edit=(; label="Bedrooms", min=1, max=5, widget="slider", agroup="Housing"))
    housing_costs :: Float64 & (edit=(; label="Rent or mortgage", min=0.0, max=600.0, unit="£s pw", prec=0, widget="slider", agroup="Housing"))
    income_measure :: TargetBCIncomes & (edit=(; label="Income measure", widget="radio", agroup="What to Show",
        help="What the chart's vertical axis shows."))
end

const BC_DEFAULT_HOUSEHOLD = BCHousehold( 15.0, single_adult, 0, 0, private_renter, 2, 100.0, ahc_hh )

"""The edition's named households: `default`, used when a run names none, and two more."""
const BC_NAMED_HOUSEHOLDS = [
    ("default", "Single person renting privately, £15 an hour", BC_DEFAULT_HOUSEHOLD),
    ("couple-two-children", "Couple renting from the council, two children, £15 an hour",
        BCHousehold( 15.0, couple, 1, 1, council_renter, 3, 120.0, ahc_hh )),
    ("lone-parent", "Lone parent renting privately, two children, £13 an hour",
        BCHousehold( 13.0, single_adult, 1, 1, private_renter, 2, 180.0, ahc_hh )) ]

"""ScotBen's `Household` for a `BCHousehold`."""
function bc_household( h::BCHousehold )
    tenure = Dict( owner_occupier=>"owner", private_renter=>"private", council_renter=>"council" )[h.tenure]
    return ExampleHelpers.crude_construct_hh( 
        tenure, 
        h.bedrooms, 
        h.housing_costs,
        h.adults == couple ? "couple" : "single", 
        h.children_under_5, 
        h.children_5_plus )
end

# makebc's marginal rate when the constraint jumps: an absolute value of at least this
const BC_DISCONTINUITY = 9999

"""One constraint from `makebc` as JSON points. Marginal rates are in per cent."""
function bc_points( bc, wage::Real )
    map( eachrow( bc )) do r
        components = MicroapiJSON[]
        for i in 1:30
            name = r[Symbol( "item_$i" )]
            name == "" || push!( components, MicroapiJSON( "name"=>name, "value"=>r[Symbol( "value_$i" )] ))
        end
        jump = abs( r.mr ) >= BC_DISCONTINUITY
        MicroapiJSON( "label"=>string( r.char_labels ),
            "gross"=>round( r.gross; digits=2 ), "net"=>round( r.net; digits=2 ),
            "hours"=>round( r.gross / wage; digits=2 ),
            "marginal_rate"=>jump ? nothing : round( 100 * r.mr; digits=2 ), "discontinuity"=>jump,
            "tax_credit"=>jump ? nothing : round( r.credit; digits=2 ),
            "benefit_cap"=>round( r.cap; digits=2 ), "cap_reduction"=>round( r.reduction; digits=2 ),
            "components"=>components )
    end
end

"""
Draw the budget constraints of both scenarios, for the household in `settings`. Returns
`(item, format) => data`.
"""
function bc_run( run_id::String, scenarios, settings, progress::Function )
    @argcheck length( scenarios ) == 2
    h = apply_values!( deepcopy( BC_DEFAULT_HOUSEHOLD ), settings[BC_HOUSEHOLD] )
    hh = bc_household( h )
    rs = Settings()
    rs.means_tested_routing = uc_full
    rs.target_bc_income = h.income_measure
    n = length( scenarios )
    progress( Progress( rs.uuid, "starting", 0, 0, 0, n ))
    bcs = map( enumerate( scenarios )) do (i, sc)
        progress( Progress( rs.uuid, "budget_constraint", 0, i - 1, 0, n ))
        BCCalcs.makebc( hh, sc.system, rs, h.wage; to_html=true )
    end
    measure = string( h.income_measure )
    out = Dict{Tuple{String,String},Any}()
    out[("budget_constraints", "json")] = JSON.json( MicroapiJSON(
        "income_measure"=>measure, "income_measure_label"=>TARGET_BC_INCOMES_STRS[h.income_measure],
        "wage"=>h.wage, "household"=>struct_values( h ),
        "scenarios"=>[MicroapiJSON( "label"=>sc.label, "points"=>bc_points( bc, h.wage )) for (sc, bc) in zip( scenarios, bcs )] ))
    out[("budget_constraint_chart", "svg")] = lock( GRAPH_LOCK ) do   # Makie isn't thread-safe
        mv.fig_to_svg_string( mv.draw_bc( rs, "Budget Constraints", bcs[1], bcs[2] ))
    end
    out[("budget_constraint_tables", "html")] = join(
        [mv.render( mv.budget_constraint_table( sc.label, bc ), mv.MV_HTML() ) for (sc, bc) in zip( scenarios, bcs )], "\n" )
    progress( Progress( rs.uuid, "completed", -99, -99, -99, -99 ))
    return out
end

const BC_POINT_SCHEMA = MicroapiJSON(
    "type"=>"object",
    "properties"=>MicroapiJSON(
        "income_measure"=>MicroapiJSON( "type"=>"string" ),
        "wage"=>MicroapiJSON( "type"=>"number" ),
        "household"=>MicroapiJSON( "type"=>"object" ),
        "scenarios"=>MicroapiJSON( "type"=>"array", "items"=>MicroapiJSON( "type"=>"object",
            "properties"=>MicroapiJSON( "label"=>MicroapiJSON( "type"=>"string" ),
                "points"=>MicroapiJSON( "type"=>"array", "items"=>MicroapiJSON( "type"=>"object",
                    "required"=>["gross", "net"],
                    "properties"=>MicroapiJSON(
                        "label"=>MicroapiJSON( "type"=>"string" ),
                        "gross"=>MicroapiJSON( "type"=>"number" ), "net"=>MicroapiJSON( "type"=>"number" ),
                        "hours"=>MicroapiJSON( "type"=>"number" ),
                        "marginal_rate"=>MicroapiJSON( "type"=>["number", "null"] ),
                        "discontinuity"=>MicroapiJSON( "type"=>"boolean" ),
                        "tax_credit"=>MicroapiJSON( "type"=>["number", "null"] ),
                        "benefit_cap"=>MicroapiJSON( "type"=>"number" ),
                        "cap_reduction"=>MicroapiJSON( "type"=>"number" ),
                        "components"=>MicroapiJSON( "type"=>"array" )))))))))

const BC_OUTPUTS = [
    MicroapiJSON( "item"=>"budget_constraints", "formats"=>["json"], "kind"=>"dataset", "scenarios"=>"all",
        "schema"=>BC_POINT_SCHEMA,
        "text"=>MicroapiJSON( "label"=>"Budget constraints",
            "description"=>"The points where each scenario's constraint changes slope, in £s a week: gross earnings, " *
                "net income on the chosen measure, hours at the household's wage, the marginal rate (per cent; null at a " *
                "jump), benefit cap details, and the household's incomes at that point." )),
    MicroapiJSON( "item"=>"budget_constraint_chart", "formats"=>["svg"], "kind"=>"chart", "scenarios"=>"pair",
        "text"=>MicroapiJSON( "label"=>"Budget constraint chart", "description"=>"Net income against gross earnings, base and reform." )),
    MicroapiJSON( "item"=>"budget_constraint_tables", "formats"=>["html"], "kind"=>"table", "scenarios"=>"all",
        "text"=>MicroapiJSON( "label"=>"Budget constraint tables", "description"=>"Each scenario's points, with a breakdown of each." )) ]

"""Build and register the budget constraint edition."""
function register_bc_edition!( ; ctx=scotben_context() )
    nodes, top, named = scotben_system_pages( ctx, BC_EDITION, "SimpleParams", "Basic set of ScotBen parameters", SIMPLE_MAPS_TO )
    text = MicroapiJSON( "label"=>"Household",
        "description"=>"The household whose budget constraint is drawn, and the income measure to draw." )
    desc = describe_struct( BC_DEFAULT_HOUSEHOLD; subsystem=BC_HOUSEHOLD, role="settings", origin="curated", text=text )
    nodes[BC_HOUSEHOLD] = SubsystemNode( BC_HOUSEHOLD, "settings", "curated", text, String[], String[], desc )
    named[BC_HOUSEHOLD] = [make_named_set( SCOTBEN, BC_EDITION, nodes[BC_HOUSEHOLD], name,
        MicroapiJSON( "label"=>label ), struct_values( h )) for (name, label, h) in BC_NAMED_HOUSEHOLDS]
    register_edition!( MicroapiEdition(
        model = SCOTBEN, edition = BC_EDITION, model_text = ctx.model_text,
        text = MicroapiJSON( "label"=>"Household budget constraints, 2026",
            "description"=>"How much one household keeps as its earnings rise, under a base system and a reform. " *
                "The household is a settings page, the same for both scenarios." ),
        versions = scotben_versions(),
        min_scenarios = 2, max_scenarios = 2, base_required = true, base_subsystem = SCOTBEN_BASE,
        capabilities = ["progress", "changes", "named_sets"],
        nodes = nodes, top = vcat( top[1:2], [BC_HOUSEHOLD], top[3:end] ), named = named,
        outputs = BC_OUTPUTS,
        compose = (base, pages) -> scotben_compose( base, pages, nodes ),
        run = bc_run ))
end
