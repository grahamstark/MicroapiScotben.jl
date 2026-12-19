# Claude Code session: on GitHub, and a front end for the new API, 18–19 December 2026

This is a record of a Claude Code session between Graham Stark and Claude (Opus 5.5). It follows on from `claude_session_2026-12-18.md`, in the same session.

The user's messages are quoted exactly. Claude's replies are condensed, and tool output is left out.

Repositories:

* this package: `~/julia/dev/MicroapiScotben.jl`, on GitHub as `grahamstark/MicroapiScotben.jl`
* the web sites: `~/VirtualWorlds/vwebsites`, on GitHub as `grahamstark/vwebsites`; the model pages are in `models/`

---

### 1. The package goes on GitHub

> **User:** yes, please

**Claude** committed the 18 December transcript. It turned out to be in the package already.

> **User:** I'v put MicroapiScotBen on github at https://github.com/grahamstark/MicroapiScotben.jl

Graham had uploaded the files through the GitHub web page. That replaced the local history with one commit, `fce1b59` "Add files via upload", and it left out `.gitignore`.

**Claude** made the local folder a clone of the GitHub repository. It restored `.gitignore` (which keeps `LocalPreferences.toml` and `Manifest.toml` out of git), and offered to push it.

> **User:** yes, please

Pushed as `79689ca`.

### 2. What the existing front end does

> **User:** thanks. Next, we have to build something with it. The existing front ends are built using Jeckyl from material in /home/graham_s/VirtualWorlds/vwebsites/models, writing to /var/www/models/ . there's a local Apache pointing to http://models/scotben-dev/ , but that doesn't do much anymore as it's listening for the old server.

> **User:** jekyll, rather

**Claude** read the site, its JavaScript and the local Apache setup.

* **Build:** `jlcomp` runs `jekyll build --source models/ --dest /var/www/models/`.
* **Pages:** `scotben-dev.md` uses the `scotben-2026` layout, and calls `http://microapi-dev/`. Apache passes that to `localhost:8999`, v1's test port.
* **v1's flow:** a user id kept in `localStorage`; `params/get`, then `params/set` and `run/submit`; polling for progress; and fetching each output from `output/fetch/…?uid=`.
* **What depends on the API:** about 300 lines of JavaScript, in `microapi-impl.js`, `handle_submissions.js`, `progress-bar.js` and part of `utils.js`. None of the HTML does: the input form, the headline panels and the pop-ups can all be reused.

It proposed:

* **A new page beside the old ones,** `scotben-next.md` at `/scotben-next/`, with a copy of the layout. The HTML includes stay; only the API code is replaced, by one new file, `microapi-scotben.js`. The v1 pages are left alone.
* **The new flow:**
  * **Loading:** fetch the base's `SimpleParams` set (`scotland-2026-27`) and fill the form. No user ids.
  * **Run:** `POST …/subsystems/SimpleParams/sets`, then `POST …/runs` with two scenarios: the base, and the base plus the stored set.
  * **Errors:** a 422 lists every bad field, so the page can mark each one on the form.
  * **Progress:** poll `GET …/runs/{id}` and draw bars from `progress.threads`.
  * **Results:** fetch each output from `…/outputs/{item}?format=…`, and the zip from `…/bundle.zip`.
* **Results on first load:** v1 showed cached base results at once. Here the page asks for a "no change" run, base against base. Runs are identified by their content, so only the first visitor waits for it.
* **Later:** have the page build its form from the server's description of the parameters. That would make the basic income page, and pages for other parts of the model, much cheaper.
* **A hostname for the new server:** a new Apache virtual host, `microapi-scotben-dev`, pointing at port 8998. This needs `sudo`, so Claude would write the file and Graham would install it. The alternative, pointing `microapi-dev` at 8998, would take that name away from v1.

Claude noted that the vwebsites repo had uncommitted changes in `bootstrap/wada-241/`, and said it would leave them alone.

> **User:** yes, go ahead

> **User:** the wada was a failed attemp at a Japanese colour scheme

### 3. Building the page

**Claude** wrote three files in `vwebsites/models`:

* **`_includes/js/microapi-scotben.js`:** about 300 lines. It keeps the form code (`rate-table-edit.js`, `scotben-params-edit.js`) and the headline helpers in `utils.js`.
  * Server errors come back as RFC 9457 problems. A 422's field errors are mapped back to the form's inputs, e.g. `taxbands` row 2 to `#tax-b-2`, outlined in red with the message as a tooltip.
  * The last set stored from the browser is remembered in `localStorage`, so a reload carries on from it.
* **`_layouts/scotben-next.html`:** a copy of `scotben-2026.html`, with only the script section changed. It defines `MODEL`, `EDITION`, `PAGE` and `BASE`.
* **`scotben-next.md`:** the page, at `/scotben-next/`, with `whichapi: http://microapi-scotben-dev/`.

And one in this package: **`deploy/apache/microapi-scotben-dev.conf`**, the virtual host, copied from v1's `005-microapi-dev.conf` with the port changed, and with install instructions at the top. The Apache modules it needs (rewrite, proxy_http, headers) were already enabled.

It rebuilt the site with the `jlcomp` command.

### 4. Testing it

**Claude** tested the page in headless Chromium, driven over the DevTools protocol by a small Node script. A short Python proxy stood in for the Apache virtual host. Claude tried to start the dev server, but port 8998 was taken: a server and a `bin/runner.jl` of Graham's were already running from this package, so the test used those.

* **First load:** the form filled from the base. The page asked for the "no change" run, and the runner did it in about 4 minutes.
* **Missing outputs:** two outputs, `metrs_transitions` and `metrs2`, came back 404. `LocalPreferences.toml` has `do_marginal_rates = false`, so the model doesn't produce them. Claude changed the page to ask the server which outputs a run has (`GET …/runs/{id}/outputs`) and fetch only those. The marginal-rates panel shows "-".
* **Second load:** the stored "no change" results appeared in 2 seconds.
* **A bad value:** with the second tax band set below the first, the server rejected the set, and the page marked the box with "taxbands (row 2): must be increasing".
* **A real change:** with the basic rate at 22%, the run took about 3.5 minutes. The government gained £653m (£668m more tax, £16m more benefit spending), with 3,874,917 losers and 5,145 gainers. Tables, charts and the zip link were all filled in.

The only console error left was the browser logging the deliberate 422.

To use the page, Graham needs to install the virtual host and add `microapi-scotben-dev` to the `127.0.1.1` line in `/etc/hosts`:

```
sudo cp ~/julia/dev/MicroapiScotben.jl/deploy/apache/microapi-scotben-dev.conf /etc/apache2/sites-available/006-microapi-scotben-dev.conf
sudo mkdir -p /var/www/microapi-scotben-dev
sudo a2ensite 006-microapi-scotben-dev
sudo systemctl reload apache2
```

Then http://models/scotben-next/ works with the dev server on 8998.

> **User:** yes, please.

Committed: vwebsites `ed96c8f`, this package `e8186eb`. Graham's other uncommitted files in vwebsites (the Wada scheme, `models/css/sb.css`, `xxx`) were left alone.

> **User:** yes, push both

Both pushed to `main`.

> **User:** got it, thanks

**Claude** suggested the next step: build the input form from the server's own description of the parameters, instead of hand-written HTML.

> **User:** write today's transcript into docs

This file.
