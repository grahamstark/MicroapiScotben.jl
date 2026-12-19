#=
The two hand-made ("curated") pages, and how they map onto a full `TaxBenefitSystem`.
Brought over from MicrosimAPIv1's `scotben-functions.jl`, with three changes:

* the structs have no type parameter (v1's `SimpleParams{Float64}` named its parameter
  `Float64`, which hid the real `Float64` inside the struct) and no `Subsys` supertype;
* `nibands` in `SimpleParams` had the unit "£a pw", a typo for "£s pw";
* `map_simple_to_full!` finds the basic rate's old value in the system it's changing, not
  in `DEFAULT_PARAMS`. That's the same thing when the base is the default system, as it
  always was in v1, but runs can now start from other bases.
=#

@tags mutable struct SimpleParams
    taxrates :: Vector{Float64} & (edit=(; label="Rates", min=0.0, max=100.0, agroup="Scottish Income Tax", unit="%", prec=2))
    taxbands :: Vector{Float64} & (edit=(; label="Thresholds", min=0.0, agroup="Scottish Income Tax", unit="£s pa", prec=0 ))
    nirates :: Vector{Float64} & (edit=(; label="Rates", min=0.0, max=100.0, agroup="Employee National Insurance", unit="%", prec=2))
    nibands :: Vector{Float64} & (edit=(; label="Bands", min=0.0, agroup="Employee National Insurance", unit="£s pw", prec=2))
    taxallowance :: Float64  & (edit=(; label="Income Tax Allowance", min=0.0, agroup="Scottish Income Tax", unit="£s pa", prec=0))
    scottish_child_payment :: Float64 & (edit=(; label="Scottish Child Payment (Per Child)", min=0.0, agroup="Scottish Benefits", unit="£s pw", prec=2))
    scp_age :: Int & (edit=(; label="Scottish Child Payment Maximum Age", min=0, max=18, agroup="Scottish Benefits", unit="Years", prec=0))
    child_benefit :: Float64 & (edit=(; label="Child Benefit (1st Child)", min=0.0, agroup="Reserved Benefits", unit="£s pw", prec=2))
    pension :: Float64 & (edit=(; label="New State Pension", min=0.0, agroup="Reserved Benefits", unit="£s pw", prec=2))
    uc_single :: Float64 & (edit=(; label="Universal Credit: Allowance for Single Person", min=0.0, agroup="Reserved Benefits", unit="£s pm", prec=2))
    uc_taper :: Float64 & (edit=(; label="Universal Credit: Withdrawal Rate", min=0.0, max=100.0, agroup="Reserved Benefits", unit="%", prec=2))
end

@tags mutable struct UBIParams
    abolished :: Bool & (edit=(; label="Don't Have A UBI (Please!)"))
    taxrates :: Vector{Float64} & (edit=(; label="Rates", min=0.0, max=100.0, agroup="Scottish Income Tax", unit="%", prec=2))
    taxbands :: Vector{Float64} & (edit=(; label="Thresholds", min=0.0, agroup="Scottish Income Tax", unit="£s pa", prec=0 ))
    nirates :: Vector{Float64} & (edit=(; label="Rates", min=0.0, max=100.0, agroup="Employee National Insurance", unit="%", prec=2))
    nibands :: Vector{Float64} & (edit=(; label="Bands", min=0.0, agroup="Employee National Insurance", unit="£s pw", prec=2))
    taxallowance :: Float64  & (edit=(; label="Income Tax Allowance", min=0.0, agroup="Scottish Income Tax", unit="£s pa", prec=0))

    adult_amount :: Float64 & (edit=(; label="UBI: Amount Per Adult", min=0.0, unit="£s pw", prec=2))
    child_amount :: Float64 & (edit=(; label="UBI: Amount Per Child", min=0.0, unit="£s pw", prec=2))
    universal_pension :: Float64 & (edit=(; label="UBI: Amount Per Pension Age Person", min=0.0, unit="£s pw", prec=2))
    adult_age :: Int & (edit=(; label="UBI: Age of Adulthood", min=0, max=21, unit="Years"))
    retirement_age :: Int & (edit=(; label="UBI: Age of Retirement", min=50, unit="Years"))

    mt_bens_treatment :: UBIMTBenTreatment & (edit=(; label="How to treat means-tested benefits" ))

    abolish_sickness_bens :: Bool & (edit=(; label="Abolish Sickness and Disablement Benefits?"))
    abolish_jsa_esa:: Bool & (edit=(; label="Abolish Contributory ESA/JSA?"))
    abolish_pensions :: Bool & (edit=(; label="Abolish The State Pension"))
    abolish_others :: Bool & (edit=(; label="Abolish All Other Benefits?"))

    ubi_as_mt_income :: Bool & (edit=(; label="Treat The UBI As Income for Means-Tested Benefits?"))
    ubi_taxable :: Bool & (edit=(; label="Make the UBI Taxable?"))
end

"""
The default system: Scotland, 2026-27, not weeklyised. Used where a scenario has no base,
and as the template for the subsystem tree.
"""
const DEFAULT_PARAMS :: TaxBenefitSystem = get_default_system_for_fin_year( 2026; scotland=true, autoweekly=false )

"""
Chop off the top band if needed: the curated pages keep one fewer band than rates.
"""
function copyArrays( r :: Vector, b :: Vector ) :: Tuple
    ar = copy(r)
    ab = copy(b)
    start = firstindex(ar)
    tstop = lastindex(ab)
    rstop = lastindex(ar)
    @assert (rstop - tstop) <= 1
    if rstop == tstop
        tstop -= 1
    end
    (ar,ab[start:tstop])
end

function map_full_to_simple( sys :: TaxBenefitSystem )::SimpleParams
    itr, itb = copyArrays(
        sys.it.non_savings_rates,
        sys.it.non_savings_thresholds )
    nr, nb = copyArrays(
        sys.ni.primary_class_1_rates,
        sys.ni.primary_class_1_bands )
    return SimpleParams(
        itr,
        itb,
        nr,
        nb,
        sys.it.personal_allowance,
        sys.scottish_child_payment.amounts[1],
        sys.scottish_child_payment.maximum_ages[1],
        sys.nmt_bens.child_benefit.first_child,
        sys.nmt_bens.pensions.new_state_pension,
        sys.uc.age_25_and_over,
        sys.uc.taper )
end

function map_full_to_ubi( sys :: TaxBenefitSystem )::UBIParams
    itr, itb = copyArrays(
        sys.it.non_savings_rates,
        sys.it.non_savings_thresholds )
    nr, nb = copyArrays(
        sys.ni.primary_class_1_rates,
        sys.ni.primary_class_1_bands )
    return UBIParams(
        false, # don't abolish by default if we get here at all
        itr,
        itb,
        nr,
        nb,
        sys.it.personal_allowance,

        sys.ubi.adult_amount,
        sys.ubi.child_amount,
        sys.ubi.universal_pension,
        sys.ubi.adult_age,
        sys.ubi.retirement_age,
        sys.ubi.mt_bens_treatment,
        sys.ubi.abolish_sickness_bens,
        sys.ubi.abolish_jsa_esa,
        sys.ubi.abolish_pensions,
        sys.ubi.abolish_others,
        sys.ubi.ub_as_mt_income,
        sys.ubi.ub_taxable )
end

function roundm( v::T, m::T, digits=2)::T where T<:Number
    v *= m
    round(v,digits=digits)
end

function nearest( a :: AbstractArray, v :: Number)
    m = 999999999999999
    p = 0
    n = length(a)
    for i in 1:n
        d = abs( a[i]-v )
        if d <= m # <= is a bit of a hack - suppose you have 2 20s...
            m = d
            p = i
        end
    end
    return p
end

function map_simple_to_full!( sys ::  TaxBenefitSystem, sm :: SimpleParams )
    orig = sys.it.non_savings_rates[sys.it.non_savings_basic_rate]
    sys.it.non_savings_rates = copy(sm.taxrates)
    sys.it.non_savings_basic_rate = nearest( sys.it.non_savings_rates, orig )
    sys.it.non_savings_thresholds = copy(sm.taxbands)
    sys.ni.primary_class_1_rates = copy(sm.nirates)
    sys.ni.primary_class_1_bands = copy(sm.nibands)
    sys.it.personal_allowance = sm.taxallowance

    p = sm.child_benefit/sys.nmt_bens.child_benefit.first_child
    sys.nmt_bens.child_benefit.first_child = sm.child_benefit
    sys.nmt_bens.child_benefit.other_children = roundm( sys.nmt_bens.child_benefit.other_children, p)

    p = sm.pension / sys.nmt_bens.pensions.new_state_pension
    sys.nmt_bens.pensions.new_state_pension = sm.pension
    sys.nmt_bens.pensions.cat_a  = roundm( sys.nmt_bens.pensions.cat_a, p )
    sys.nmt_bens.pensions.cat_b  = roundm( sys.nmt_bens.pensions.cat_b, p )
    sys.nmt_bens.pensions.cat_d  = roundm( sys.nmt_bens.pensions.cat_d, p )
    sys.nmt_bens.pensions.cat_b_survivor  = roundm( sys.nmt_bens.pensions.cat_b_survivor, p )

    sys.scottish_child_payment.amounts[1] = sm.scottish_child_payment
    sys.scottish_child_payment.maximum_ages[1] = sm.scp_age

    sys.uc.taper = sm.uc_taper
    p = sm.uc_single/sys.uc.age_25_and_over
    sys.uc.age_25_and_over = sm.uc_single
    sys.uc.threshold = roundm( sys.uc.threshold, p )
    sys.uc.age_18_24  = roundm( sys.uc.age_18_24 , p )
    # age_25_and_over is set directly from sm.uc_single above: scaling it again here gave new^2/old.
    sys.uc.couple_both_under_25  = roundm( sys.uc.couple_both_under_25 , p )
    sys.uc.couple_oldest_25_plus  = roundm( sys.uc.couple_oldest_25_plus , p )
    # minimum_income_floor_hours is hours, not money, so isn't scaled.
    sys.uc.first_child   = roundm( sys.uc.first_child  , p )
    sys.uc.subsequent_child  = roundm( sys.uc.subsequent_child , p )
    sys.uc.disabled_child_lower  = roundm( sys.uc.disabled_child_lower , p )
    sys.uc.disabled_child_higher  = roundm( sys.uc.disabled_child_higher , p )
    sys.uc.limited_capcacity_for_work_activity = roundm( sys.uc.limited_capcacity_for_work_activity, p )
    sys.uc.carer  = roundm( sys.uc.carer , p )
    sys.uc.ndd = roundm( sys.uc.ndd, p )
    sys.uc.childcare_max_2_plus_children  = roundm( sys.uc.childcare_max_2_plus_children , p )
    sys.uc.childcare_max_1_child  = roundm( sys.uc.childcare_max_1_child , p )
    sys.uc.work_allowance_w_housing = roundm( sys.uc.work_allowance_w_housing, p )
    sys.uc.work_allowance_no_housing = roundm( sys.uc.work_allowance_no_housing, p )
end

function map_simple_to_full!( sys ::  TaxBenefitSystem, ubi :: UBIParams )
    sys.ubi.abolished = ubi.abolished
    orig = sys.it.non_savings_rates[sys.it.non_savings_basic_rate]
    sys.it.non_savings_rates = copy(ubi.taxrates)
    sys.it.non_savings_basic_rate = nearest( sys.it.non_savings_rates, orig )
    sys.it.non_savings_thresholds = copy(ubi.taxbands)
    sys.ni.primary_class_1_rates = copy(ubi.nirates)
    sys.ni.primary_class_1_bands = copy(ubi.nibands)
    sys.it.personal_allowance = ubi.taxallowance
    sys.ubi.mt_bens_treatment = ubi.mt_bens_treatment
    sys.ubi.abolish_sickness_bens = ubi.abolish_sickness_bens
    sys.ubi.abolish_jsa_esa = ubi.abolish_jsa_esa
    sys.ubi.abolish_pensions = ubi.abolish_pensions
    sys.ubi.abolish_others = ubi.abolish_others
    sys.ubi.ub_as_mt_income = ubi.ubi_as_mt_income
    sys.ubi.ub_taxable = ubi.ubi_taxable
    sys.ubi.adult_amount = ubi.adult_amount
    sys.ubi.child_amount = ubi.child_amount
    sys.ubi.universal_pension = ubi.universal_pension
    sys.ubi.adult_age = ubi.adult_age
    sys.ubi.retirement_age = ubi.retirement_age
    if ! sys.ubi.abolished
        make_ubi_pre_adjustments!( sys )
    end
end

"""Each curated page's values for the default system, by page name."""
const CURATED_DEFAULTS = Dict{String,Any}(
    "SimpleParams" => map_full_to_simple( DEFAULT_PARAMS ),
    "UBIParams"    => map_full_to_ubi( DEFAULT_PARAMS ))

"""Makie isn't thread-safe: charts are drawn one run at a time."""
const GRAPH_LOCK = ReentrantLock()
