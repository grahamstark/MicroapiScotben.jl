#=
The output items a ScotBen run produces, with a line describing each: what MicrosimAPIv1
kept in its `result_description` table. `scotben_outputs` (scotben.jl) turns these into the
spec's output catalogue. An item ending `_thumb` is a thumbnail of the item without it.
=#

const SCOTBEN_OUTPUT_ROWS = [
    (item = "children_gl", datatype = "html", info = "Gain Lose Table By Number of Children in the Household (counts of individuals)"),
    (item = "costs_table", datatype = "html", info = "Short Table with headline costs of your reform"),
    (item = "dec_gl", datatype = "html", info = "Gain Lose Table By Income Decile(counts of individuals)"),
    (item = "detailed_costs", datatype = "html", info = "Huge dump of all incomes and case counts from the run."),
    (item = "gain_lose_summary", datatype = "html", info = "Short text summary of numbers of gainers and losers"),
    (item = "hhtype_gl", datatype = "html", info = "Gain Lose Table By Household Size (counts of individuals)"),
    (item = "inequality_summary", datatype = "html", info = "Short textual summmary of our standard inequality measures."),
    (item = "metrs_table", datatype = "html", info = "Summary table of our Marginal Rate estimates (if available)."),
    (item = "metrs_transitions", datatype = "html", info = "Transitions table from our Marginal Rate estimates (if available)."),
    (item = "overall_cost_table", datatype = "html", info = "One Line entry showing the net costs of your reform"),
    (item = "poverty_summary", datatype = "html", info = "Short Table with headline poverty measures"),
    (item = "poverty_transitions", datatype = "html", info = "Summary table of our Poverty estimates (if available)."),
    (item = "reg_gl", datatype = "html", info = "Gain Lose Table By Region (counts of individuals)"),
    (item = "run_settings_summary", datatype = "html", info = "Highlights from the run settings"),
    (item = "sfc", datatype = "html", info = "Table describing our SFC correction"),
    (item = "ten_gl", datatype = "html", info = "Gain Lose Table By Tenure(counts of individuals)"),
    (item = "headlines", datatype = "json", info = "Headlines summarised in json, with arrows, numbers and text."),
    (item = "deciles", datatype = "svg", info = "Average Gains and Losses by Eq, Income Decile"),
    (item = "deciles_thumb", datatype = "svg", info = "Average Gains and Losses by Eq, Income Decile, thumbnail version"),
    (item = "hbai", datatype = "svg", info = "Comparison graphs of equilvalised income in bands, similar to DWPs HBAI report graph"),
    (item = "lorenz_curve", datatype = "svg", info = "Pre- and Post- Lorenz Curve"),
    (item = "lorenz_curve_thumb", datatype = "svg", info = "Pre- and Post- Lorenz Curve (thumbnail)"),
    (item = "metrs", datatype = "svg", info = "pre- and post- Marginal Effective Tax Rates (METRs) in 2% intervals"),
    (item = "metrs2", datatype = "svg", info = "pre- and post- Marginal Effective Tax Rates (METRs) in 2% intervals, 2 graph version"),
    (item = "metrs_hist", datatype = "svg", info = "Density Plot of pre- and post- Marginal Effective Tax Rates (METRs)"),
    (item = "metrs_hist_thumb", datatype = "svg", info = "Density Plot of pre- and post- Marginal Effective Tax Rates (METRs), thumbnail version"),
    (item = "summary_graphs", datatype = "svg", info = "4 quadrant summary graph"),
    (item = "summary_graphs_v2", datatype = "svg", info = "4 quadrant summary graph, 2nd version"),
    (item = "taxable_graph", datatype = "svg", info = "Graph showing taxable income in bands against marginal tax rates"),
    (item = "phunpack", datatype = "zip", info = "Zipfile of everything."),
]
