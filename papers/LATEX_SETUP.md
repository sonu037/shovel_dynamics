# Writing papers in LaTeX on this PC

Set up 2026-11-25: MiKTeX 25.12 (user install, missing packages download
automatically) + VS Code extension LaTeX Workshop.

## Daily use

1. Close and reopen VS Code once after the install (so it sees MiKTeX).
2. In VS Code: File -> Open Folder -> the paper folder, e.g.
   `papers/paper1_identifiability_gmo`.
3. Open the `.tex` file. **Ctrl+S builds the PDF**
   (pdflatex -> bibtex -> pdflatex x2).
4. **Ctrl+Alt+V** opens the PDF beside the source.
   Ctrl+click in the PDF jumps to that line of the source (and back with Ctrl+Alt+J).
5. Errors and warnings appear in the Problems panel (Ctrl+Shift+M).

Command line (any folder with a .tex file):

```
pdflatex paper1_tmech
bibtex   paper1_tmech
pdflatex paper1_tmech
pdflatex paper1_tmech
```

## Papers

| Folder | Main file | Bibliography | Status |
|-|-|-|-|
| paper1_identifiability_gmo | paper1_tmech.tex | its own references.bib | builds: 8 pages, 15 references, no errors (2026-11-25) |
| paper2_electromechanical_drive | paper2_tie.tex | ../../papers_library/papers_library.bib | skeleton only; figures/ in this folder are "Not for publication" (claims.md) |

## Citations

- Shared library: `papers_library/papers_library.bib` (84 entries). Cite with
  `\cite{Rasuli2014Dynamic}`; keys are the first word after `@article{`.
- Personal reading notes go in the **`annote`** field, never `note`:
  IEEEtran/elsarticle print `note` in the published reference list.
  (All 26 such fields were renamed note -> annote on 2026-11-25.)
- Zotero (installed) can export to BibTeX; with the Better BibTeX add-on it
  keeps a .bib file updated automatically.

## Figures

Export from the experiment's MATLAB script, vector PDF:

```matlab
exportgraphics(gcf, fullfile('figures','fig_name.pdf'), 'ContentType','vector');
```

Then `\includegraphics[width=\columnwidth]{fig_name.pdf}`. Rule 2: a figure
that cannot be regenerated from its experiment folder does not go in a paper.

## Elsevier journals (e.g. MSSP, Automation in Construction)

Replace the first line with `\documentclass[review]{elsarticle}` and use
`\bibliographystyle{elsarticle-num}`; MiKTeX downloads the class on first build.

## Build output

`.aux .bbl .blg .log .out .synctex.gz` and the compiled `papers/*/*.pdf` are
git-ignored; only sources, `.bib` and `figures/` are tracked.
