The next thing I'd like to try is building a user interface for an entire Tax Benefit model.

Scotben's parameters are defined in: ~/julia/dev/ScottishTaxBenefitModel/src/STBParameters.jl
There's also run settings at: ~/julia/dev/ScottishTaxBenefitModel/src/RunSetttings.jl

A new notes:

1) I think the way we've implemented the small examples in
~/julia/dev/MicroapiScotben.jl is very good & we should build on that. I also
hope no changes to the API are needed;

2) MicroapiScotben uses StructUtils for annotations. This works fine, I think,
but if there's something better that serves the same purpose, or if you fancy
writing a new module, please do say;

3) Currently the ScotBen parameters have no annotations and StructUtils is not a
dependency. I'd like to try anyway with what's there in the 1st instance, just
using variable and struct names (which are usually fairly readable);

4) the front-end should have the ability to build a heirarchical menu of all the
parameter subsystems;

5) In the docs/ directory I've added policy_parameters_for_inputs_lmem.xml This
is from an old project but worked well in its day and might be worth referring
to. The labels, descriptions etc. that we need might be too verbose to keep
directly alongside the parameters themselves, so perhaps we need an external
file for those things. They might also be in multiple languages. The xml file is
just an example and we shouldn't be bound by it;

6) Labels and descriptions should be available for entire subsystems (julia
structs) as well as individual parameters (and are likely to be longer for the
subsystems);

7) I'm wondering if we could handle a lot of the metadata we'd need through
Julia's type system rather than annotations. For example, if we had a
TaxAllowance type, this might serve as a shorthand that a value is annual by
default, can't be < 0, is uprated a certain way, and so on. The 'logicalType'
attribute in the xml file is used in this way;

8) I'm wondering if we could handle weeklyising/annualising in some standard way
while we're at it. Are the annotations mutable?




