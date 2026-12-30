#=
The budget constraint edition: its household page, its run requests, and a real run (a few
seconds: two budget constraints for one household). Needs no database.
=#
using MicroapiScotben: register_bc_edition!, BC_EDITION, BC_HOUSEHOLD, bc_run, flat_items

@testset "budget constraint edition" begin
    register_bc_edition!()
    ed = get_edition( "scotben", BC_EDITION )

    @testset "household page" begin
        node = ed.nodes[BC_HOUSEHOLD]
        @test node.role == "settings"
        @test BC_HOUSEHOLD in ed.top
        desc = node.description
        items = Dict( i["key"] => i for i in flat_items( desc["items"] ))
        @test items["tenure"]["type"] == "enum"
        @test items["tenure"]["edit"]["widget"] == "radio"
        @test items["wage"]["edit"]["widget"] == "slider"
        @test occursin( "minimum wage", items["wage"]["text"]["description"] )
        @test items["housing_costs"]["edit"]["period"] == "week"
        tenure_values = desc["enums"]["BCTenure"]["values"]
        @test any( v -> v["value"] == "council_renter" && v["text"]["label"] == "Council or housing association", tenure_values )
        @test any( v -> v["value"] == "ahc_hh" && haskey( v, "text" ), desc["enums"]["TargetBCIncomes"]["values"] )
        @test ! isnothing( find_named( ed, BC_HOUSEHOLD, "default" ))
        # a settings page can't be a scenario's page
        @test_throws MicroapiProblem resolve_run_request( ed, Dict( "scenarios"=>[
            Dict( "base"=>"scotland-2026-27", "system"=>Dict( BC_HOUSEHOLD=>"default" )),
            Dict( "base"=>"scotland-2026-27" )] ))
    end

    @testset "run request" begin
        req = resolve_run_request( ed, Dict( "scenarios"=>[Dict( "base"=>"scotland-2026-27" ), Dict( "base"=>"scotland-2026-27" )] ))
        @test req["settings"][BC_HOUSEHOLD] == find_named( ed, BC_HOUSEHOLD, "default" ).id
        req = resolve_run_request( ed, Dict( "scenarios"=>[Dict( "base"=>"scotland-2026-27" ), Dict( "base"=>"scotland-2026-27" )],
                                             "settings"=>Dict( BC_HOUSEHOLD=>"lone-parent" )))
        @test req["settings"][BC_HOUSEHOLD] == find_named( ed, BC_HOUSEHOLD, "lone-parent" ).id
    end

    @testset "a run" begin
        base = find_named( ed, "TaxBenefitSystem", "scotland-2026-27" )
        simple = deepcopy( find_named( ed, "SimpleParams", "scotland-2026-27" ).values )
        simple["uc_taper"] = 75.0
        scenarios = [
            (system = ed.compose( (base.id, base.values), Pair{String,MicroapiJSON}[] ), label = "Current law", key = "a"),
            (system = ed.compose( (base.id, base.values), ["SimpleParams" => simple] ), label = "Taper 75%", key = "b")]
        household = find_named( ed, BC_HOUSEHOLD, "lone-parent" ).values
        phases = String[]
        out = bc_run( "test", scenarios, Dict( BC_HOUSEHOLD => household ), p -> push!( phases, p.phase ))
        @test last( phases ) == "completed"
        @test Set( keys( out )) == Set( [("budget_constraints", "json"), ("budget_constraint_chart", "svg"),
                                         ("budget_constraint_tables", "html")] )
        @test Set( o["item"] for o in ed.outputs ) == Set( k[1] for k in keys( out ))
        data = JSON.parse( out[("budget_constraints", "json")] )
        @test data["income_measure"] == "ahc_hh"
        @test [s["label"] for s in data["scenarios"]] == ["Current law", "Taper 75%"]
        pre, post = (s["points"] for s in data["scenarios"])
        @test pre[1]["gross"] == 0
        @test all( p -> p["discontinuity"] || p["marginal_rate"] isa Number, pre )
        @test any( c -> c["name"] == "Universal Credit", pre[1]["components"] )
        # a higher taper takes UC away faster: at some earnings, the household keeps less
        net_at( pts, g ) = begin   # net income at gross g, by linear interpolation
            i = findlast( p -> p["gross"] <= g, pts )
            i == length( pts ) && return pts[i]["net"]
            a, b = pts[i], pts[i+1]
            a["net"] + (b["net"] - a["net"]) * (g - a["gross"]) / (b["gross"] - a["gross"])
        end
        @test any( g -> net_at( post, g ) < net_at( pre, g ) - 1, 100:50:600 )
        @test startswith( out[("budget_constraint_chart", "svg")], "<?xml" ) || occursin( "<svg", out[("budget_constraint_chart", "svg")] )
        @test occursin( "Taper 75%", out[("budget_constraint_tables", "html")] )
    end
end
