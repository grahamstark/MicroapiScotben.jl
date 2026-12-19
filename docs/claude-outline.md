The next thing I'd like you to critically review is `vw/MicrosimAPIv1/`.

It's an attempt at building a general-purpose API for microsimulation models.

The basic idea is that, instead of the api specifying every single field that can be changed or read, it returns bundles of information on sets of things, for example pages of parameters
or the list of outputs from MicroVisualisations, as well as methods to run and monitor models.

The current implementation is built in Julia and tied to ScottishTaxBenefit model, but the intention is for the API eventually to be usable by many different models and languages. I'm particularly interested i building 'mashup' sites with e.g. micro- and macro- economic models talking to each other. This implementation uses Postgres as a back-end; the schema is in `db`.

`docs/microsimapi-v1.typ` is as far as I've got with documenting.

There are three file locations and one website to look at:

    MicrosimAPIv1/ - this is the API implementation 

    ~/VirtualWorlds/vwebsites/models - front end code built with Jekyll that uses the API to build two simple oneline simulations

    /var/www/models/ - the frontend files built with Jekyll 

    https://sims.virtual-worlds.scot:8444/ - is the live versions of the online sims. 

Questions for you include:

1. where are mistakes in the code?
2. how bad is the design?
3. is there prior art?
4. is the site as implemented reasonably secure from hackers? 
5. what's the best approach do documenting (the typst thing was an abortive attempt at a paper).
