*! version 0.1.7 27dec2026
*! Eric A. Booth, Sr Researcher, Texas 2036 (eric.a.booth@gmail.com)
* hits is modeled on ssccount by Tim Morris.
* 0.1.7 27dec2026: list and install read menus with any characters in the titles and
*       ask to be run without quietly; catalog keeps an earlier catalog when no
*       manifest can be read; hits checks from(), to(), and fillin() first
* 0.1.6 27dec2026: saving() of list and install writes the file after the last menu
*       has been read; hits returns the error code of the download
* 0.1.5 27dec2026: saving() of list and install takes replace; the catalog counts
*       every file type of a package; letters() takes several letters, with or without commas
* 0.1.4 24dec2026: install from the Stata Journal and the STB needs neither all
*       nor replace
* 0.1.3 10nov2026: lower-case pkgname column in catalog.csv and catalog.jsonl
* 0.1.2 09nov2026: letters() accepts quoted lists; sjissues() (sjiissues() still
*       works); list and install run while a log is open; python is the default
*       interpreter on Windows
* 0.1.1 09nov2026: leading ~ in script(), python(), and outdir(); catalog
*       confirms that the scraper finished
* 0.1.0 07jun2026: first release

program define scrapessc, rclass
    version 14.0

    gettoken subcmd 0 : 0, parse(" ,")
    if `"`subcmd'"' == "" {
        local subcmd "catalog"
    }
    else if `"`subcmd'"' == "," {
        local 0 `", `macval(0)'"'
        local subcmd "catalog"
    }

    local subcmd = lower(`"`subcmd'"')
    if inlist(`"`subcmd'"', "catalog", "cat", "scrape") {
        _scrapessc_catalog `macval(0)'
        return add
    }
    else if inlist(`"`subcmd'"', "hits", "count") {
        _scrapessc_hits `macval(0)'
        return add
    }
    else if inlist(`"`subcmd'"', "list", "describe") {
        _scrapessc_list `macval(0)'
        return add
    }
    else if `"`subcmd'"' == "install" {
        _scrapessc_install `macval(0)'
        return add
    }
    else {
        di as error `"unknown scrapessc subcommand: `subcmd'"'
        di as text  "valid subcommands are catalog, hits, list, and install"
        exit 198
    }
end


program define _scrapessc_catalog, rclass
    version 14.0
    syntax [, SOURCE(string) OUTdir(string) PYthon(string) ///
        SCRIPT(string) LETTERS(string) STBIssues(string) ///
        SJVolumes(string) SJIssues(string) sjiissues(string) ALL RAW WORKers(integer 16) ]

    if `"`source'"' == "" local source "ssc"
    if "`all'" != "" local source "all"
    local source = lower(`"`source'"')
    if `"`source'"' != "ssc" {
        di as error "scrapessc catalog currently supports source(ssc) only"
        di as text "use scrapessc list or scrapessc install for STB and Stata Journal software"
        exit 198
    }

    if `"`stbissues'`sjvolumes'`sjissues'`sjiissues'"' != "" {
        di as text "note: stbissues(), sjvolumes() and sjissues() apply to list and install; catalog ignores them"
    }

    local iswin = ("`c(os)'" == "Windows")
    if `"`outdir'"' == "" local outdir "`c(pwd)'/scrapessc_catalog"
    mata: st_local("misread", strofreal(_scrapessc_misread("outdir")))
    if `misread' {
        di as error "outdir(): Stata reads a part of the name as a macro ($ or a left quote); use another name"
        exit 198
    }
    if `"`python'"' == "" {
        if `iswin' local python "python"
        else local python "python3"
    }
    if `"`script'"' == "" {
        capture findfile scrapessc.py
        if _rc {
            di as error "could not find scrapessc.py; specify script(path)"
            exit 601
        }
        local script `"`r(fn)'"'
    }

    * The shell does not expand a ~ inside double quotes, and findfile returns
    * ~/... when PLUS is the default ~/Library/.../plus/ or ~/ado/plus/
    foreach opt in script python outdir {
        _scrapessc_tilde `"``opt''"'
        local `opt' `"`r(path)'"'
    }
    capture confirm file `"`script'"'
    if _rc {
        di as error `"scrapessc.py not found at `script'"'
        exit 601
    }

    * Python's exit status does not come back through -shell-, so the
    * scraper writes this marker as its last step and Stata checks for it
    tempfile donefile
    capture erase `"`donefile'"'

    local cmd `""`python'" "`script'" catalog --source `source' --outdir "`outdir'" --workers `workers' --done-file "`donefile'""'
    if `"`letters'"' != "" local cmd `"`cmd' --letters "`letters'""'
    if "`raw'" != "" local cmd `"`cmd' --raw"'

    di as text `"running: `cmd'"'
    * cmd.exe strips the first and last quote of a line that starts with a
    * quote and holds more than two, so wrap the whole line in one more pair
    if `iswin' local cmd `""`cmd'""'
    capture noisily shell `cmd'
    if _rc {
        di as error "Python scraper returned error code " _rc
        exit _rc
    }
    capture confirm file `"`donefile'"'
    if _rc {
        di as error "the Python scraper did not finish; no catalog was written"
        di as error `"check python() (now `python') and the messages above"'
        exit 498
    }
    capture erase `"`donefile'"'

    return local outdir `"`outdir'"'
    return local source `"`source'"'
end


program define _scrapessc_tilde, rclass
    version 14.0
    args path
    if substr(`"`path'"', 1, 1) == "~" & inlist(substr(`"`path'"', 2, 1), "", "/", "\\") {
        local home : env HOME
        if "`c(os)'" == "Windows" {
            local up : env USERPROFILE
            local hd : env HOMEDRIVE
            local hp : env HOMEPATH
            if `"`up'"' != "" local home `"`up'"'
            else if `"`hd'`hp'"' != "" local home `"`hd'`hp'"'
        }
        if `"`home'"' == "" {
            di as error "cannot expand ~: HOME is not set"
            exit 601
        }
        local rest = substr(`"`path'"', 2, .)
        local path `"`home'`rest'"'
    }
    return local path `"`path'"'
end


program define _scrapessc_list, rclass
    version 14.0
    syntax [, SOURCE(string) LETTERS(string asis) STBIssues(numlist integer) ///
        SJVolumes(numlist integer) SJIssues(numlist integer) sjiissues(numlist integer) ///
        SAVing(string asis) ]
    if "`sjissues'" == "" local sjissues "`sjiissues'"

    _scrapessc_package_loop, mode(list) source(`"`source'"') letters(`"`letters'"') ///
        stbissues(`"`stbissues'"') sjvolumes(`"`sjvolumes'"') sjissues(`"`sjissues'"') ///
        saving(`macval(saving)')
    return add
end


program define _scrapessc_install, rclass
    version 14.0
    syntax [, SOURCE(string) LETTERS(string asis) STBIssues(numlist integer) ///
        SJVolumes(numlist integer) SJIssues(numlist integer) sjiissues(numlist integer) ///
        DRYrun CONFIRM REPLACE ALL SAVing(string asis) ]
    if "`sjissues'" == "" local sjissues "`sjiissues'"

    if "`confirm'" == "" {
        local dryrun "dryrun"
        di as text "install defaults to dryrun; specify confirm to install packages"
    }

    _scrapessc_package_loop, mode(install) source(`"`source'"') letters(`"`letters'"') ///
        stbissues(`"`stbissues'"') sjvolumes(`"`sjvolumes'"') sjissues(`"`sjissues'"') ///
        saving(`macval(saving)') `dryrun' `replace' `all'
    return add
end


program define _scrapessc_package_loop, rclass
    version 14.0
    syntax , MODE(string) [ SOURCE(string) LETTERS(string asis) ///
        STBIssues(numlist integer) SJVolumes(numlist integer) ///
        SJIssues(numlist integer) SAVing(string asis) DRYrun REPLACE ALL ]

    if `"`source'"' == "" local source "ssc"
    local source = lower(`"`source'"')
    if !inlist(`"`source'"', "ssc", "stb", "sj", "all") {
        di as error "source() must be one of ssc, stb, sj, or all"
        exit 198
    }

    if `"`saving'"' != "" {
        mata: st_local("misread", strofreal(_scrapessc_misread("saving")))
        if `misread' {
            di as error "saving(): Stata reads a part of the name as a macro ($ or a left quote); use another name"
            exit 198
        }
        _scrapessc_saving `saving'
        local saving `"`r(filename)'"'
    }
    * one folder letter per word: quotes and commas count as spaces
    mata: st_local("letters", strtrim(ustrregexra(st_local("letters"), "[\x22\x27\x60,]", " ")))

    tempfile pkgbase
    local pkgsmcl "`pkgbase'.smcl"
    _scrapessc_shown `"`pkgsmcl'"'
    tempname outfh
    local nfound = 0
    local nerrors = 0
    local pkglist ""

    if `"`saving'"' != "" {
        * check now that the file can be written; it is replaced at the end,
        * so a run that stops leaves an earlier file as it was
        capture confirm new file `"`saving'"'
        local isnew = (_rc == 0)
        quietly file open `outfh' using `"`saving'"', write append
        file close `outfh'
        if `isnew' erase `"`saving'"'
        tempfile outtmp
        quietly file open `outfh' using `"`outtmp'"', write replace
    }

    if inlist(`"`source'"', "ssc", "all") {
        if `"`letters'"' == "" local letters "`c(alpha)' _"
        foreach d of local letters {
            ssc describe `d', saving(`"`pkgsmcl'"', replace)
            scrapessc_readpkglist `"`pkgsmcl'"'
            local these `"`r(pkglist)'"'
            foreach pkg of local these {
                local ++nfound
                local pkglist `"`pkglist' `pkg'"'
                if `"`saving'"' != "" file write `outfh' "ssc,`pkg'" _n
                if `"`mode'"' == "install" {
                    _scrapessc_install_one ssc `pkg', `dryrun' `replace' `all'
                    local nerrors = `nerrors' + r(error)
                }
            }
        }
    }

    if inlist(`"`source'"', "stb", "all") {
        if `"`stbissues'"' == "" local stbissues "1/61"
        foreach issue of numlist `stbissues' {
            _scrapessc_netfrom http://www.stata.com/stb/stb`issue'/, smcl(`"`pkgsmcl'"')
            if r(rc) == 0 {
                scrapessc_readpkglist `"`pkgsmcl'"'
                local these `"`r(pkglist)'"'
                foreach pkg of local these {
                    local ++nfound
                    local pkglist `"`pkglist' `pkg'"'
                    if `"`saving'"' != "" file write `outfh' "stb`issue',`pkg'" _n
                    if `"`mode'"' == "install" {
                        _scrapessc_install_one net `pkg', from(http://www.stata.com/stb/stb`issue'/) `dryrun' `replace' `all'
                        local nerrors = `nerrors' + r(error)
                    }
                }
            }
        }
    }

    if inlist(`"`source'"', "sj", "all") {
        if `"`sjvolumes'"' == "" {
            local current_year = substr("$S_DATE", -4, 4)
            local current_vol = `current_year' - 2000
            local sjvolumes "1/`current_vol'"
        }
        if `"`sjissues'"' == "" local sjissues "1/4"
        foreach vol of numlist `sjvolumes' {
            foreach issue of numlist `sjissues' {
                local sjurl "http://www.stata-journal.com/software/sj`vol'-`issue'/"
                _scrapessc_netfrom `sjurl', smcl(`"`pkgsmcl'"')
                if r(rc) == 0 {
                    scrapessc_readpkglist `"`pkgsmcl'"'
                    local these `"`r(pkglist)'"'
                    foreach pkg of local these {
                        local ++nfound
                        local pkglist `"`pkglist' `pkg'"'
                        if `"`saving'"' != "" file write `outfh' "sj`vol'-`issue',`pkg'" _n
                        if `"`mode'"' == "install" {
                            _scrapessc_install_one net `pkg', from(`sjurl') `dryrun' `replace' `all'
                            local nerrors = `nerrors' + r(error)
                        }
                    }
                }
            }
        }
    }

    if `"`saving'"' != "" {
        file close `outfh'
        quietly copy `"`outtmp'"' `"`saving'"', replace
    }
    capture erase `"`pkgsmcl'"'
    local pkglist : list uniq pkglist
    return local pkglist `"`pkglist'"'
    return scalar n = `nfound'
    return scalar errors = `nerrors'
    di as text "packages found: " as result `nfound'
    if `"`mode'"' == "install" di as text "install errors: " as result `nerrors'
end


* saving(filename [, replace]) of list and install
program define _scrapessc_saving, rclass
    version 14.0
    syntax anything(name=filename id="filename") [, REPLACE]
    local filename `filename'
    if "`replace'" == "" confirm new file `"`filename'"'
    return local filename `"`filename'"'
end


* The package names are read from the menus that Stata prints, and a log records
* nothing under quietly or capture. Stop then, before a file is written. The
* line displayed here is a SMCL comment, so nothing appears on the screen.
program define _scrapessc_shown
    version 14.0
    args smcl
    capture log close _scrapessc
    quietly log using `"`smcl'"', replace smcl name(_scrapessc)
    display as text "{* menus are shown}" _continue
    quietly log close _scrapessc
    mata: st_local("shown", strofreal(any(strpos(cat(st_local("smcl")), "menus are shown"))))
    if "`shown'" == "0" {
        di as error "list and install read the package menus that Stata prints;"
        di as error "run them without quietly or capture (capture noisily works)"
        exit 198
    }
end


* Show one net-from menu and capture it to a SMCL file. The capture log has
* its own name, so an unnamed log the user already has open is not touched.
program define _scrapessc_netfrom, rclass
    version 14.0
    syntax anything(name=url), SMCL(string)
    capture log close _scrapessc
    quietly log using `"`smcl'"', replace smcl name(_scrapessc)
    capture noisily net from `url'
    local rc = _rc
    quietly log close _scrapessc
    return scalar rc = `rc'
end


program define _scrapessc_install_one, rclass
    version 14.0
    gettoken method 0 : 0
    gettoken pkg 0 : 0, parse(" ,")
    syntax [, FROM(string asis) DRYrun REPLACE ALL ]

    local opts ""
    if "`all'" != "" local opts "`opts' all"
    if "`replace'" != "" local opts "`opts' replace"
    local nopts `", from(`from')`opts'"'
    if `"`opts'"' != "" local opts ",`opts'"

    if "`dryrun'" != "" {
        if `"`method'"' == "ssc" di as text "dryrun: ssc install `pkg'`opts'"
        else di as text `"dryrun: net install `pkg'`nopts'"'
        return scalar error = 0
        exit
    }

    if `"`method'"' == "ssc" {
        capture noisily ssc install `pkg'`opts'
    }
    else {
        capture noisily net install `pkg'`nopts'
    }
    if _rc {
        di as error "error installing `pkg' (return code " _rc ")"
        return scalar error = 1
    }
    else {
        return scalar error = 0
    }
end


program define _scrapessc_hits, rclass
    version 14.0
    syntax , [ FRom(string) TO(string) AUthor(string) CLEAR Fillin(string) ///
        GRaph PACKage(string) SAVing(string) ]

    tempvar command

    if `"`saving'"' != "" {
        mata: st_local("misread", strofreal(_scrapessc_misread("saving")))
        if `misread' {
            di as error "saving(): Stata reads a part of the name as a macro ($ or a left quote); use another name"
            exit 198
        }
        _prefix_saving `saving'
        local saving `"`s(filename)'"'
        local replace `"`s(replace)'"'
        if `"`replace'"' == "" confirm new file `"`s(filename)'"'
    }

    if "`from'" == "" {
        local fromno 570
    }
    else {
        tokenize "`from'", parse("m")
        local fromno = ym(`1', `3')
    }
    if "`to'" == "" {
        local tono = mofd(td("`c(current_date)'")) - 2
    }
    else {
        tokenize "`to'", parse("m")
        local tono = ym(`1', `3')
    }
    local numdsets = 1 + `tono' - `fromno'

    if missing(`fromno', `tono') {
        di as error "from() and to() take a year and a month, such as 2024m1"
        exit 198
    }
    if `"`fillin'"' != "" confirm number `fillin'
    if `fromno' < 570 {
        di as error "from() must be 2007m7 or later"
        exit 198
    }
    if `tono' < 570 {
        di as error "to() must be 2007m7 or later"
        exit 198
    }
    if `fromno' > `tono' {
        di as error "from() is after to()"
        exit 198
    }

    di as text "downloading `numdsets' months of SSC hits (" %tmm_CY `fromno' " to " %tmm_CY `tono' ")"
    capture use "http://repec.org/docs/sschotP`fromno'.dta", `clear'
    local rc = _rc
    if `rc' == 4 {
        di as error "data in memory would be lost; specify clear"
        exit 4
    }
    if `rc' {
        di as error "first month of hits data not available"
        exit `rc'
    }

    local two = `fromno' + 1
    forvalues i = `two'/`tono' {
        capture quietly append using "http://repec.org/docs/sschotP`i'.dta"
        if _rc di as error "warning: hits dataset " %tmm_CY `i' " not found"
    }

    capture confirm numeric variable npkghit589
    if _rc == 0 {
        * the March 2009 file has neither mo nor npkghit
        capture generate mo = .
        capture generate double npkghit = .
        quietly replace mo = 590 if mo == .
        quietly replace npkghit = npkghit589 if npkghit589 != .
        drop npkghit589
    }

    if `"`package'"' != "" quietly keep if package == upper(`"`package'"')
    if `"`author'"' != "" quietly keep if regexm(lower(author), lower(`"`author'"'))

    quietly count
    return scalar N = r(N)
    if r(N) == 0 di as error "warning: no matching hits records"

    quietly encode package, generate(`command')
    label var author "Author"
    label var npkghit "Number of hits"
    format npkghit %9.0f
    label var mo "Date"
    format mo %tmMon_CCYY
    label var `command' "Package"
    label var package "Package"

    if `"`fillin'"' != "" & _N > 0 {
        quietly fillin package mo
        quietly replace npkghit = `fillin' if missing(npkghit)
        drop _fillin
    }

    quietly compress
    sort author `command' mo

    if "`graph'" != "" & "`author'" == "" & "`package'" == "" {
        di as error "graph requires author() or package() to avoid thousands of panels"
    }
    else if "`graph'" != "" & _N > 0 {
        quietly tab `command' author
        if `r(r)' == 1 & `r(c)' == 1 {
            twoway (line npkghit mo) (lowess npkghit mo), ///
                ytitle("Number of hits") ylabel(, format(%9.0f) angle(0)) xlabel(, angle(45))
        }
        else if `r(r)' == 1 & `r(c)' > 1 {
            twoway (line npkghit mo) (lowess npkghit mo), by(author, note("")) ///
                ytitle("Number of hits") ylabel(, format(%9.0f) angle(0)) xlabel(, angle(45))
        }
        else if `r(r)' > 1 & `r(c)' == 1 {
            twoway (line npkghit mo) (lowess npkghit mo), by(`command', note("")) ///
                ytitle("Number of hits") ylabel(, format(%9.0f) angle(0)) xlabel(, angle(45))
        }
        else {
            twoway (line npkghit mo) (lowess npkghit mo), by(author `command', note("")) ///
                ytitle("Number of hits") ylabel(, format(%9.0f) angle(0)) xlabel(, angle(45))
        }
    }

    if `"`saving'"' != "" {
        capture drop __*
        sort author package mo
        save `"`saving'"', `replace'
        return local saving `"`saving'"'
    }
end


version 14.0
mata:
// Does Stata read a part of the text in local macro n as a macro of its own?
// A file name with such a part would lead to another file.
real scalar _scrapessc_misread(string scalar n)
{
    if (_stata("local _ss_v " + char(96) + char(34) + char(96) + n + char(39) + char(34) + char(39), 1)) return(1)
    return(st_local("_ss_v") != st_local(n))
}
end
