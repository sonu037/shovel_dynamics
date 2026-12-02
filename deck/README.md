# Live research deck

`research_progress.pptx` is generated, never edited by hand. It shows only
closed results; every number on a result slide is checked against the
archived summary `.mat` before the file is written.

| File | Role |
|---|---|
| `register.json` | The content: deck title, method, M1–M9 roadmap, one entry per closed result, open items. Each entry lists `checks` (file, field, value, tolerance). |
| `make_deck_figures.m` | Draws every figure in `figures/` from the archived run files (no re-simulation). |
| `template/cmpdi_base.pptx` | House style: the first CMPDI progress deck (Nov 2026) reduced to its title slide and masters (IIT/CMPDI/Coal India/MDL logos, header and footer bars). Colours and fonts in `build_deck.py` are measured from it. |
| `build_deck.py` | Verifies the checks, then builds the `.pptx` (python-pptx) on the template; typesets equations (matplotlib mathtext, Computer Modern) into `figures/equations/`. Register text accepts `x_{sub}` and `x^{sup}`. Each result gets two slides: question/model/setup, then results/figure. Stops with exit code 1 on any mismatch or missing figure. |

## Closure step (do this when a milestone or sub-part closes)
1. Record the result as usual (claims.md row, README, research_log) and commit.
2. Add or update its entry in `register.json`: text copied from the claims row,
   `sources`, `closed` date, and at least one `check` per key number that is in
   a v7 summary `.mat` (v7.3/HDF5 files cannot be read by scipy).
   Update the `roadmap` row and `open_items`.
3. If the entry needs a figure, add a section to `make_deck_figures.m` and run it
   through the MATLAB job runner.
4. `python deck/build_deck.py` → must print `Number checks: n/n`.
5. Open the deck, look at the new slide, commit `deck/` with the record.

Slide 2 (problem and objectives) waits for the synopsis text
(`deck.synopsis` in the register; set `pending` to false when filled).
An online copy (Google Slides / claude.ai) is published only on request, per version.
