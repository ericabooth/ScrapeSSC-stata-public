{smcl}
{* *! version 0.1.7 27dec2026}{...}
{viewerjumpto "Syntax" "scrapessc##syntax"}{...}
{viewerjumpto "Description" "scrapessc##description"}{...}
{viewerjumpto "Examples" "scrapessc##examples"}{...}
{viewerjumpto "Stored results" "scrapessc##results"}{...}

{title:Title}

{pstd}
{cmd:scrapessc} {hline 2} fast SSC metadata scraping and package-list utilities for SSC, STB, and Stata Journal software


{marker syntax}{...}
{title:Syntax}

{pstd}
Fast Python-backed catalog scrape:

{phang2}
{cmd:scrapessc catalog}
[{cmd:,}
{opt source(ssc)}
{opt outdir(dirname)}
{opt python(path)}
{opt script(path)}
{opt letters(a b _)}
{opt raw}
{opt workers(#)}
]

{pstd}
{cmd:catalog} is also what runs when {cmd:scrapessc} is typed with no subcommand
(or with only options), so a bare {cmd:scrapessc} starts a full SSC scrape into
{cmd:scrapessc_catalog} in the working folder. The default {opt outdir()} is
{cmd:scrapessc_catalog} under the working folder.

{pstd}
SSC hit counts over time:

{phang2}
{cmd:scrapessc hits}
{cmd:,}
[{opt from(YYYYmM)}
{opt to(YYYYmM)}
{opt author(string)}
{opt package(pkgname)}
{opt clear}
{opt fillin(#)}
{opt graph}
{opt saving(filename, replace)}
]

{pstd}
List packages available from Stata's net/ssc menus:

{phang2}
{cmd:scrapessc list}
[{cmd:,}
{opt source(ssc|stb|sj|all)}
{opt letters(a b _)}
{opt stbissues(numlist)}
{opt sjvolumes(numlist)}
{opt sjissues(numlist)}
{opt saving(filename, replace)}
]

{pstd}
Install packages from SSC, STB, or SJ:

{phang2}
{cmd:scrapessc install}
[{cmd:,}
{opt source(ssc|stb|sj|all)}
{opt letters(a b _)}
{opt stbissues(numlist)}
{opt sjvolumes(numlist)}
{opt sjissues(numlist)}
{opt dryrun}
{opt confirm}
{opt all}
{opt replace}
{opt saving(filename, replace)}
]

{pstd}
Parse a SMCL package-description file:

{phang2}
{cmd:scrapessc_readpkglist} {it:filename}

{pstd}
The helper command is installed as a separate ado file and can be used directly
after {cmd:scrapessc} is installed.


{marker description}{...}
{title:Description}

{pstd}
{cmd:scrapessc catalog} calls the companion Python program
{cmd:scrapessc.py} to scrape SSC package manifests. It reads the
alphabetized Boston College {cmd:bocode} archive directories and downloads
the linked {cmd:.pkg} manifests concurrently. The Python scraper writes
{cmd:catalog.csv}, {cmd:catalog.jsonl}, {cmd:summary.md}, and count files, and
replaces files with these names in {opt outdir()}. If some manifests could not
be read, it says how many and lists them in {cmd:errors.txt}. If none could be
read, it stops and leaves the files of an earlier run as they are.

{pstd}
{cmd:scrapessc} requires Stata 14 or later; {cmd:catalog} also needs Python 3.

{pstd}
{opt python()}, {opt script()}, and {opt outdir()} may be quoted, may contain
spaces, and may start with {cmd:~}, which {cmd:scrapessc} expands from your home
folder. By default the script is the {cmd:scrapessc.py} installed with the
package. If the Python program does not run or does not finish (for example, a
wrong {opt python()} path), {cmd:scrapessc catalog} stops with error 498 rather
than returning as if it had worked. {opt letters()} may be given with or
without quotes, for example {cmd:letters(a b)} or {cmd:letters("a b")}. On
Windows the default {opt python()} is {cmd:python}; elsewhere it is {cmd:python3}.

{pstd}
{cmd:catalog.csv} stores each package's full manifest, which spans several lines,
in one quoted field. Read it with {cmd:bindquote(strict)} so each package stays on
one row:

{phang2}
{cmd:. import delimited using "ssc_catalog/catalog.csv", varnames(1) bindquote(strict) encoding("utf-8") clear}

{pstd}
Package names in the catalog keep the case used in each manifest's title line
(often upper case, as in the SSC hits data), while {cmd:list} returns the lower-case
names that {cmd:ssc install} uses. From version 0.1.3 the catalog also has a
{cmd:pkgname} column containing the lower-case name, so you can match catalog rows to
{cmd:list} output or {cmd:ssc install} directly; {cmd:package} keeps its case.
{cmd:pkgname} is the name of the {cmd:.pkg} file. The catalog reads the manifests
in the archive folders, and {cmd:list} reads SSC's menus, so each can contain a
few packages that the other does not.

{pstd}
{cmd:scrapessc hits} is modeled on {cmd:ssccount} by Tim Morris. It downloads the same
monthly SSC hit-count datasets used by {cmd:ssc hot}, optionally filters by
author or package, and can save or graph the resulting data. {opt package()} must
be the whole package name, and {opt author()} is a regular expression
({helpb regexm()}); neither depends on case. SSC's file for March
2009 repeats the counts of February 2009.

{pstd}
{cmd:scrapessc list} and {cmd:scrapessc install} use Stata's own
{cmd:ssc describe}, {cmd:net from}, {cmd:ssc install}, and {cmd:net install}
commands. Use these Stata-side routines for STB and Stata Journal software,
because those software directories are designed to be viewed with Stata's
{cmd:net} command rather than ordinary browser scraping. {cmd:install} defaults to a dry run unless
{cmd:confirm} is supplied, and it never uninstalls or deletes existing packages.
{opt sjissues()} picks the issues within each {opt sjvolumes()} volume (default
{cmd:1/4}); the older spelling {opt sjiissues()} is still accepted. Each STB or SJ
menu is captured through a privately named log, so these routines also work while
your own log is open. {opt letters()} takes one or more folder letters separated by
spaces or commas. Both commands read the menus that Stata prints, so they stop with
an error under {cmd:quietly} or {cmd:capture} ({cmd:capture noisily} works). {opt saving()} writes a text file with one source and package
name per line, and needs {opt replace} to overwrite a file.


{marker examples}{...}
{title:Examples}

{pstd}
Scrape the full SSC catalog into a local folder:

{phang2}
{cmd:. scrapessc catalog, source(ssc) outdir("ssc_catalog")}

{pstd}
Scrape a small test subset:

{phang2}
{cmd:. scrapessc catalog, source(ssc) letters(a b) outdir("ssc_ab")}

{pstd}
Include raw SSC package manifests:

{phang2}
{cmd:. scrapessc catalog, source(ssc) outdir("ssc_catalog") raw}

{pstd}
Download monthly hit counts for one package:

{phang2}
{cmd:. scrapessc hits, package(reghdfe) from(2024m1) to(2024m12) clear saving(reghdfe_hits, replace)}

{pstd}
List SSC packages beginning with {cmd:a} and save the package names:

{phang2}
{cmd:. scrapessc list, source(ssc) letters(a) saving(ssc_a_packages.csv)}

{pstd}
Preview installation commands without installing:

{phang2}
{cmd:. scrapessc install, source(sj) sjvolumes(23) sjissues(1) dryrun}

{pstd}
Install after explicit confirmation:

{phang2}
{cmd:. scrapessc install, source(ssc) letters(z) confirm}


{marker results}{...}
{title:Stored results}

{pstd}
{cmd:scrapessc catalog} stores:

{synoptset 20 tabbed}{...}
{synopt:{cmd:r(outdir)}}output directory (set only when the scraper finished){p_end}
{synopt:{cmd:r(source)}}requested source{p_end}

{pstd}
{cmd:scrapessc list} and {cmd:scrapessc install} store:

{synoptset 20 tabbed}{...}
{synopt:{cmd:r(pkglist)}}space-separated package list{p_end}
{synopt:{cmd:r(n)}}number of package records encountered{p_end}
{synopt:{cmd:r(errors)}}install errors, for {cmd:install}{p_end}

{pstd}
{cmd:scrapessc hits} stores:

{synoptset 20 tabbed}{...}
{synopt:{cmd:r(N)}}number of hit-count rows after filtering{p_end}
{synopt:{cmd:r(saving)}}saved dataset, if specified{p_end}


{title:Changes}

{pstd}0.1.7 (27dec2026): {cmd:list} and {cmd:install} read menus with any characters in
the package titles and ask to be run without {cmd:quietly}. {cmd:catalog} keeps an
earlier catalog when no manifest can be read. {cmd:hits} checks {opt from()},
{opt to()}, and {opt fillin()} before the download.

{pstd}0.1.6 (27dec2026): {opt saving()} of {cmd:list} and {cmd:install} writes the
file after the last menu has been read, and {cmd:hits} returns the error code of
the download.

{pstd}0.1.5 (27dec2026): {opt saving()} of {cmd:list} and {cmd:install} takes
{opt replace}, {opt letters()} takes several letters with spaces or commas, and the
catalog counts every file type of a package and takes {cmd:pkgname} from the name
of the manifest file.

{pstd}0.1.4 (24dec2026): {cmd:install} from the Stata Journal and the STB needs
neither {opt all} nor {opt replace}.

{pstd}0.1.3 (10nov2026): {cmd:catalog.csv} and {cmd:catalog.jsonl} have a
{cmd:pkgname} column with the package name in lower case. The {cmd:package}
column is unchanged.

{pstd}0.1.2 (09nov2026): {opt letters()} accepts quoted lists. The Stata Journal
option is named {opt sjissues()}, and {opt sjiissues()} still works. {cmd:list} and
{cmd:install} run while a log is open. On Windows the default interpreter is
{cmd:python}.

{pstd}0.1.1 (09nov2026): {opt python()}, {opt script()}, and {opt outdir()} accept a
leading {cmd:~}. {cmd:catalog} confirms that the scraper finished and stops with
error 498 if it did not.

{pstd}0.1.0 (07jun2026): first release.


{title:Author}

{pstd}
Eric A. Booth, Sr Researcher, Texas 2036{break}
eric.a.booth@gmail.com

