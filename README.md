# scrapessc

`scrapessc` builds a local catalog of SSC package metadata. It can also list and install user-written packages from the SSC, STB, and Stata Journal software archives.

It is mainly useful for setting up an air-gapped machine that cannot regularly download ado files from SSC, the Stata Journal, or the STB.

The package has a Python scraper and a Stata wrapper:

- `scrapessc.py`: a Python scraper with no dependencies. It downloads the browser-accessible SSC `.pkg` manifests concurrently and writes CSV and JSONL summaries.
- `scrapessc.ado`: a Stata command with subcommands that run the scraper, retrieve SSC hit counts, list packages from the SSC, STB, and SJ menus with Stata's `net` tools, and preview or install packages.

## Files

```text
scrapessc.ado              Stata wrapper
scrapessc_readpkglist.ado  Generic SMCL package-list parser
scrapessc.py               Python scraper
scrapessc.sthlp            Stata help file
scrapessc.pkg              Stata package manifest
stata.toc                  Net-install table of contents
scrapessc_demo.do          Example Stata do-file
README.md                  GitHub README
```

## Install From GitHub

`scrapessc` requires Stata 14 or later. `catalog` also needs Python 3.

```stata
net install scrapessc, from("https://raw.githubusercontent.com/ericabooth/ScrapeSSC-stata-public/main/") replace
discard
which scrapessc
help scrapessc
```

`net install` copies the command, its help file, and the Python scraper. To copy the example do-file to your working folder as well, run:

```stata
net get scrapessc, from("https://raw.githubusercontent.com/ericabooth/ScrapeSSC-stata-public/main/") replace
```

## Run The Python Scraper Directly

Full SSC scrape:

```bash
python3 scrapessc.py catalog --source ssc --outdir ssc_catalog --workers 16 --raw
```

Small test scrape:

```bash
python3 scrapessc.py catalog --source ssc --letters "a b" --outdir test_ab --workers 8
```

Outputs:

```text
catalog.csv
catalog.jsonl
summary.md
source_counts.csv
topic_counts.csv
keyword_counts.csv
errors.txt            only when a manifest could not be fetched or read
raw_pkg/              only when --raw is supplied
```

The scraper replaces files with these names in the output folder.

## Run From Stata

Full SSC catalog:

```stata
scrapessc catalog, source(ssc) outdir("ssc_catalog")
```

Small test catalog:

```stata
scrapessc catalog, source(ssc) letters(a b) outdir("test_ab")
```

If Stata cannot find the Python file, pass it explicitly:

```stata
scrapessc catalog, source(ssc) script("/path/to/scrapessc.py") outdir("ssc_catalog")
```

A leading `~` in `python()`, `script()`, or `outdir()` is expanded from your home
folder, including the `~/...` path that `findfile` reports under the default PLUS
folder. If Python does not run or does not finish, `scrapessc catalog` stops with
error 498. `letters()` may be given with or without quotes. On Windows the default interpreter is `python` (elsewhere
`python3`). A bare `scrapessc` with no subcommand runs `catalog`, which scrapes all
of SSC into `scrapessc_catalog/` in the working folder.

`catalog.csv` keeps each multi-line manifest in one quoted field, so read it with
`bindquote(strict)`:

```stata
import delimited using "ssc_catalog/catalog.csv", varnames(1) bindquote(strict) encoding("utf-8") clear
```

Package names in the catalog keep the case of each manifest's title line (often
upper case, as in the SSC hits data), and `list` returns the lower-case names that
`ssc install` uses. From 0.1.3 the catalog also has a `pkgname` column with the
lower-case name, so you can match catalog rows to `list` output or `ssc install`
without changing `package`.

## SSC Hit Counts

The `hits` subcommand is modeled on `ssccount` by Tim Morris. It downloads monthly SSC hit-count datasets, optionally filters them by author or package, and can save or graph the results.

```stata
scrapessc hits, package(reghdfe) from(2024m1) to(2024m12) clear ///
    saving("reghdfe_hits.dta", replace)
```

```stata
scrapessc hits, author("Correia") from(2023m1) to(2024m12) clear graph
```

## List And Install Packages

List packages from Stata's own package menus:

```stata
scrapessc list, source(ssc) letters(a) saving("ssc_a_packages.csv")
scrapessc list, source(stb) stbissues(1/5) saving("stb_1_5_packages.csv")
scrapessc list, source(sj) sjvolumes(23/25) sjissues(1/4)
```

`saving()` needs `replace`, as in `saving("ssc_a_packages.csv", replace)`, to overwrite a file.

Preview installation commands without changing your Stata setup:

```stata
scrapessc install, source(ssc) letters(z) dryrun
```

To install the packages, add `confirm`:

```stata
scrapessc install, source(ssc) letters(z) confirm
```

Add `all` only if you want the auxiliary files copied to the working directory:

```stata
scrapessc install, source(sj) sjvolumes(25) sjissues(1) confirm all
```

`sjissues()` was spelled `sjiissues()` before 0.1.2, and the old spelling still works.
`list` and `install` capture each STB/SJ menu through a privately named log, so they
also work while your own log is open. They read the menus that Stata prints, so run
them without `quietly` or `capture` (`capture noisily` works).

To overwrite packages that are already installed, add `replace`:

```stata
scrapessc install, source(ssc) letters(z) confirm replace
```

## Generic Package-List Utility

`scrapessc_readpkglist` parses a saved SMCL file from `ssc describe` or `net from` and returns installable package names.

```stata
ssc describe a, saving("a_desc.smcl", replace)
scrapessc_readpkglist "a_desc.smcl"
return list
display "`r(pkglist)'"
```

It looks for SMCL links such as:

```text
{net describe a2reg:a2reg}
@net:describe pkgname!pkgname@
```

## Speed Of The Python Scraper

The slow part of a full metadata catalog is downloading thousands of individual `.pkg` manifests. In Stata alone, `copy` or `net describe` has to do this mostly one file at a time. The Python scraper uses concurrent HTTP requests with `--workers`, then writes the CSV and JSONL files.

Benchmark on Eric Booth's Mac using StataNow/StataMP 19.5 environment and Python 3 on June 7, 2026:

```bash
/usr/bin/time -p python3 scrapessc.py catalog \
    --source ssc \
    --outdir /tmp/scrapessc_full_benchmark \
    --workers 16 \
    --progress 1000
```

Result:

```text
Found 3,937 package manifests
Processed 3,937/3,937
real 41.30
```

For a full SSC catalog, use the Python scraper. The `list` and `install` subcommands do a different job: they read package names from Stata's package menus and can install packages through the official `ssc install` and `net install` commands.

STB and Stata Journal software directories are designed to be viewed through Stata's built-in `net` command and not scraped as web pages. Use `scrapessc list` and `scrapessc install` for those sources.

## Safety Notes

- `scrapessc install` only previews the installation unless you specify `confirm`.
- The package never uninstalls or deletes existing Stata packages.
- `replace` is off unless you specify it.
- `all` is off unless you specify it, because auxiliary files are usually copied to the current working directory.
- Do not commit a generated catalog unless you want a snapshot of it in the repository.

## Changelog

- **0.1.7** (2026-12-27): `list` and `install` read menus with any characters in the package titles and ask to be run without `quietly`. `catalog` keeps an earlier catalog when no manifest can be read. `hits` checks `from()`, `to()`, and `fillin()` before the download.
- **0.1.6** (2026-12-27): `saving()` of `list` and `install` writes the file after the last menu has been read, and `hits` returns the error code of the download.
- **0.1.5** (2026-12-27): `saving()` of `list` and `install` takes `replace`, `letters()` takes several letters with spaces or commas, and the catalog counts every file type of a package and takes `pkgname` from the name of the manifest file.
- **0.1.4** (2026-12-24): `install` from the Stata Journal and the STB needs neither `all` nor `replace`.
- **0.1.3** (2026-11-10): `catalog.csv` and `catalog.jsonl` have a `pkgname` column with the package name in lower case. The `package` column is unchanged.
- **0.1.2** (2026-11-09): `letters()` accepts quoted lists. The Stata Journal option is named `sjissues()`, and `sjiissues()` still works. `list` and `install` run while a log is open. On Windows the default interpreter is `python`.
- **0.1.1** (2026-11-09): `python()`, `script()`, and `outdir()` accept a leading `~`. `catalog` confirms that the scraper finished and stops with error 498 if it did not.
- **0.1.0** (2026-06-07): first release.

## Companion book

`scrapessc` is described in Chapter 15 of:

Booth, E. A., and E. Teas. January 2027. *Applied Program Evaluation Using Stata:
A Practical Workflow from Data to Deliverables*. Austin, TX: Applied Evidence Press.
<https://ericabooth.github.io/applied-evaluation-stata/>

## Author

Eric A. Booth, Sr Researcher, Texas 2036 (eric.a.booth@gmail.com).
