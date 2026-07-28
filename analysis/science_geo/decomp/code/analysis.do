set more off
clear all
capture log close
program drop _all
set scheme modern
graph set window fontface "Arial Narrow"
pause on
set seed 8975
global y_name "Productivity"
global pat_adj_wt_name "Patent-to-Paper Citations"
global ln_patent_name "Log Patent-to-Paper Citations"
global ln_y_name "Log Productivity"
global x_name "Cluster Size"
global ln_x_name "Log Cluster Size"
global time year 
program main
    use ../external/samp/athr_panel_full_comb_year_second, clear
    contract inst inst_id 
    drop _freq
    save ../temp/inst_xw, replace
    foreach t in year_second {
        *clustering, samp(`t')
        *additive_decomp, samp(`t') 
        *var_decomp, samp(`t') 
        match_effects, samp(`t')
        *output_tables, samp(`t') 
    }
end
program clustering
    syntax, samp(str)
    use ../external/movers/mover_temp_`samp', clear
    bys inst_id athr_id : gen athr_cnter = _n == 1
    bys inst_id  : egen athr_cnt= total(athr_cnter)
    bys inst_id athr_id year : gen athr_cnt_id = _n == 1
    bys inst_id year : egen athr_yrs = total(athr_cnt_id)
    bys inst_id year : gen athr_yr_id = _n ==1
    replace athr_yrs = . if athr_yr_id != 1
    bys inst_id: egen avg_athr_yrs = mean(athr_yrs)
    bys inst_id: egen tot_movers = total(athr_cnter &  mover == 1)
*j    drop if athr_cnt < 50 & tot_movers < 10 
    *drop if tot_movers < 10
    gen ln_y = ln(impact_cite_affl_wt)
    sum ln_y , d
    local p1 = r(p1)
    local p5 = r(p5)
    local p10 = r(p10)
    local p25 = r(p25)
    local p50 = r(p50)
    local p75 = r(p75)
    local p90 = r(p90)
    local p95 = r(p95)
    local p99 = r(p99)
    gen marker1 = ln_y <= `p1'
    gen marker2 = ln_y <= `p5'
    gen marker3 = ln_y <= `p10'
    gen marker4 = ln_y <= `p25'
    gen marker5 = ln_y <= `p50'
    gen marker6 = ln_y <= `p75'
    gen marker7 = ln_y <= `p90'
    gen marker8 = ln_y <= `p95'
    gen marker9 = ln_y <= `p99'
    collapse (mean) marker* [fw = athr_cnt], by(inst_id inst)
    cluster kmeans marker*, k(100) name(cluster)
    save ../output/cluster, replace
end

program additive_decomp
    syntax, samp(str)
    use ../external/movers/mover_temp_`samp', clear
    merge m:1 athr_id using ../external/movers/mover_xw_`samp', keep(1 3) nogen
    merge m:1 inst_id using ../output/cluster, assert(1 3) keep(3)  nogen
    gen ln_y = ln(impact_cite_affl_wt)
    bys inst_id year: gen yr_cnt = _n == 1
    bys inst_id: egen tot_yrs = total(yr_cnt)
    bys inst_id athr_id : gen athr_cnter = _n == 1
    bys inst_id  : egen athr_cnt= total(athr_cnter)
    bys inst_id: egen tot_movers = total(athr_cnter &  mover == 1)
    bys inst_id athr_id year : gen athr_cnt_id = _n == 1
    bys inst_id year : egen athr_yrs = total(athr_cnt_id)
    bys inst_id year : gen athr_yr_id = _n ==1
    replace athr_yrs = . if athr_yr_id != 1
    bys inst_id: egen avg_athr_yrs = mean(athr_yrs)
/*    preserve
    gegen inst_str = group(inst_id)
    reghdfe ln_y i.inst_str,  absorb(athr_fes = athr_id year_fes = year) residual  
    predict y_hat , xbd
    replace y_hat = y_hat -  year_fes

    //eb shrink inst_cluster
    glevelsof inst_str, local(inst_clusters)
    foreach i in `inst_clusters' {
        cap mat eb = nullmat(eb) \ ( `i', _b[`i'.inst_str], _se[`i'.inst_])       
    }
    svmat eb
    keep eb1 eb2 eb3
    rename (eb1 eb2 eb3) (inst_id beta se)
    drop if mi(beta)
    drop if se == 0 
    sum beta
    local mean = r(mean)
    gen eb = (beta-`mean')^2
    gen se2 = se*se
    gen sigma = eb - se2
    sum sigma
    local sigma = r(mean)
    gen beta_eb = `mean'*(se2/(se2+`sigma'))+beta*(`sigma'/(se2+`sigma'))
    keep inst_id beta se beta_eb
    save ../temp/eb_shrink, replace
    restore*/
    *drop if athr_cnt < 100 & tot_movers < 10
    *drop if tot_movers < 10
    *drop if avg_athr_yrs < 100 
    gegen inst_str = group(inst_id)
    reghdfe ln_y, absorb(inst_fes = inst_str athr_fes = athr_id year_fes = year) residual
    predict y_hat , xbd
    replace y_hat = y_hat -  year_fes
    corr inst_fes athr_fes
    preserve
    gcollapse (mean) y_hat , by(inst_id year)
    gcollapse (mean) y_hat , by(inst_id)
    drop if mi(y_hat)
    sum y_hat, d
    local y_var = r(Var)
    local y_p50 = r(p50)
    local y_p95 = r(p95)
    local y_p5 = r(p5)
    local y_p90 = r(p90)
    local y_p10 = r(p10)
    local y_p75 = r(p75)
    local y_p25 = r(p25)
    foreach i in 5 10 25 50 {
        local top = 100 - `i'
        gen top_`top' = y_hat > `y_p`top''
        gen bottom_`i' = y_hat < `y_p`i''
    }
    merge 1:1 inst_id using ../temp/inst_xw, keep(3) nogen
    save ../temp/inst_ranks, replace
    restore
    merge m:1 inst_id using ../temp/inst_ranks, keep(3) nogen
    foreach i in 5 10 25 50 {
        preserve
        local top = 100 - `i'
        keep if top_`top' == 1
        gcollapse (mean) y_hat athr_fes (firstnm) inst_fes, by(inst_id year) 
        gcollapse (mean) y_hat athr_fes (firstnm) inst_fes, by(inst_id) 
        qui sum y_hat 
        local y_top_mean = r(mean)
        qui sum inst_fes 
        local inst_top_mean = r(mean)
        qui sum athr_fes 
        local athr_top_mean = r(mean)
        restore
        preserve
        keep if bottom_`i' == 1 
        gcollapse (mean) y_hat athr_fes (firstnm) inst_fes, by(inst_id year) 
        gcollapse (mean) y_hat athr_fes (firstnm) inst_fes, by(inst_id) 
        qui sum y_hat 
        local y_bottom_mean = r(mean)
        sum inst_fes, d
        qui sum inst_fes 
        local inst_bottom_mean = r(mean)
        qui sum athr_fes 
        local athr_bottom_mean = r(mean)
        restore
        mat add_decomp_`samp' = nullmat(add_decomp_`samp') , (`y_top_mean' - `y_bottom_mean' \ `athr_top_mean' - `athr_bottom_mean' \ `inst_top_mean' - `inst_bottom_mean' \ (`athr_top_mean' - `athr_bottom_mean')/(`y_top_mean' - `y_bottom_mean') \ (`inst_top_mean' - `inst_bottom_mean')/(`y_top_mean' - `y_bottom_mean')) 
    }
*    contract inst_id inst_fes beta_eb
*    drop if mi(inst_fes)
*    drop _freq
*    tw hist inst_fes, freq color(lavender%80) || hist beta_eb , freq color(dkorange%80) xtitle("Institution Effect", size(small)) ytitle("Frequency", size(small)) legend(label(1 "Unadjusted") label(2 "EB Adjusted") ring(0) pos(1) region(fcolor(none))) xlabel(#8)
*    graph export ../output/figures/eb_shrink_dist.pdf, replace
end

program var_decomp
    syntax, samp(str)
    use ../external/movers/mover_temp_`samp', clear
    merge m:1 athr_id using ../external/movers/mover_xw_`samp', assert(1 3) keep(1 3) nogen
    merge m:1 athr_id year using ../external/stars/stars_inst_id_`samp', assert(1 3) keep(1 3) 
    rename _merge star
    replace star = 0 if star != 3
    replace star = 1 if star == 3
    gen ln_y = ln(impact_cite_affl_wt)
    bys inst_id athr_id: gen athr_tag = _n == 1 & analysis_cond == 1
    bys inst_id: egen num_athrs = total(athr_tag)
    bys inst_id year: gen yr_cnt = _n == 1
    bys inst_id: egen tot_yrs = total(yr_cnt)
    bys inst_id athr_id : gen athr_cnter = _n == 1
    bys inst_id  : egen athr_cnt= total(athr_cnter)
    bys inst_id athr_id year : gen athr_cnt_id = _n == 1
    bys inst_id year : egen athr_yrs = total(athr_cnt_id)
    bys inst_id year : gen athr_yr_id = _n ==1
    replace athr_yrs = . if athr_yr_id != 1
    bys inst_id: egen avg_athr_yrs = mean(athr_yrs)
    bys inst_id: egen tot_movers = total(athr_cnter &  mover == 1)
*    drop if athr_cnt < 50 & tot_movers < 10 
    *drop if tot_movers < 10
    gegen inst_str = group(inst_id)
    reghdfe ln_y , absorb(inst_fes = inst_id athr_fes = athr_id year_fes = year) residual
    hashsort year year_fes
    by year:  replace year_fes = year_fes[_n-1] if mi(year_fes)
    hashsort athr_id athr_fes
    by athr_id:  replace athr_fes = athr_fes[_n-1] if mi(athr_fes)
    replace athr_fes = 0 if mi(athr_fes)
    replace year_fes = 0 if mi(year_fes)
    hashsort inst_id inst_fes
    by inst_id:  replace inst_fes = inst_fes[_n-1] if mi(inst_fes)
    hashsort year year_fes
    by year:  replace year_fes = year_fes[_n-1] if mi(year_fes)
    hashsort athr_id athr_fes
    by athr_id:  replace athr_fes = athr_fes[_n-1] if mi(athr_fes)
    predict y_hat , xbd
    replace y_hat = y_hat -  year_fes
    gen star_athr_fes = athr_fes if star == 1
    gcollapse (mean) y_hat ln_y athr_fes star_athr_fes (firstnm) inst_fes , by(inst_id year)
    gcollapse (mean) y_hat ln_y athr_fes star_athr_fes (firstnm) inst_fes , by(inst_id)
    drop if mi(y_hat)
    corr inst_fes star_athr_fes
    corr inst_fes athr_fes
    local corr = r(rho)
    sum y_hat, d
    local y_var = r(Var)
    sum inst_fes, d
    local inst_var = r(Var)
    sum athr_fes, d
    local athr_var = r(Var)

    di "variance reduction if we equalize place-factors is: " 1-`athr_var'/`y_var'
    di "variance reduction if we equalize person-factors is: " 1-`inst_var'/`y_var'
    mat var_decomp_`samp'_uncorr = `y_var' \ `inst_var' \ `athr_var' \ `corr' \  (1-`inst_var'/`y_var') \ (1-`athr_var'/`y_var') 
    
    use ../external/movers/mover_temp_`samp', clear
    merge m:1 athr_id using ../external/movers/mover_xw_`samp', assert(1 3) keep(1 3) nogen
    merge m:1 athr_id year using ../external/stars/stars_inst_id_`samp', assert(1 3) keep(1 3) 
    merge m:1 inst_id using ../output/cluster, assert(1 3) keep(3)  nogen
    rename _merge star
    replace star = 0 if star != 3
    replace star = 1 if star == 3
    gen ln_y = ln(impact_cite_affl_wt)
    bys inst_id athr_id: gen athr_tag = _n == 1 & analysis_cond == 1
    bys inst_id: egen num_athrs = total(athr_tag)
    bys inst_id year: gen yr_cnt = _n == 1
    bys inst_id: egen tot_yrs = total(yr_cnt)
    bys inst_id athr_id : gen athr_cnter = _n == 1
    bys inst_id  : egen athr_cnt= total(athr_cnter)
    bys inst_id athr_id year : gen athr_cnt_id = _n == 1
    bys inst_id year : egen athr_yrs = total(athr_cnt_id)
    bys inst_id year : gen athr_yr_id = _n ==1
    replace athr_yrs = . if athr_yr_id != 1
    bys inst_id: egen avg_athr_yrs = mean(athr_yrs)
    bys inst_id: egen tot_movers = total(athr_cnter &  mover == 1)
    gegen inst_str = group(inst_id)
    gen rel =  year-move_year
    reghdfe ln_y , absorb(inst_fes = cluster athr_fes = athr_id year_fes = year) residual
    hashsort year year_fes
    by year:  replace year_fes = year_fes[_n-1] if mi(year_fes)
    hashsort athr_id athr_fes
    by athr_id:  replace athr_fes = athr_fes[_n-1] if mi(athr_fes)
    replace athr_fes = 0 if mi(athr_fes)
    replace year_fes = 0 if mi(year_fes)
    hashsort inst_id inst_fes
    by inst_id:  replace inst_fes = inst_fes[_n-1] if mi(inst_fes)
    hashsort year year_fes
    by year:  replace year_fes = year_fes[_n-1] if mi(year_fes)
    hashsort athr_id athr_fes
    by athr_id:  replace athr_fes = athr_fes[_n-1] if mi(athr_fes)
    predict y_hat , xbd
    replace y_hat = y_hat -  year_fes
    gen star_athr_fes = athr_fes if star == 1
    gcollapse (mean) y_hat ln_y athr_fes star_athr_fes (firstnm) inst_fes , by(inst_id year)
    gcollapse (mean) y_hat ln_y athr_fes star_athr_fes (firstnm) inst_fes , by(inst_id)
    drop if mi(y_hat)
    corr inst_fes star_athr_fes
    corr inst_fes athr_fes
    local corr = r(rho)
    sum y_hat, d
    local y_var = r(Var)
    sum inst_fes, d
    local inst_var = r(Var)
    sum athr_fes, d
    local athr_var = r(Var)

    di "variance reduction if we equalize place-factors is: " 1-`athr_var'/`y_var'
    di "variance reduction if we equalize person-factors is: " 1-`inst_var'/`y_var'
    mat var_decomp_`samp' = `y_var' \ `inst_var' \ `athr_var' \ `corr' \  (1-`inst_var'/`y_var') \ (1-`athr_var'/`y_var') 

    use ../external/movers/mover_temp_`samp', clear
    merge m:1 athr_id using ../external/movers/mover_xw_`samp', assert(1 3) keep(1 3) nogen
    merge m:1 athr_id year using ../external/stars/stars_inst_id_`samp', assert(1 3) keep(1 3) 
    rename _merge star
    replace star = 0 if star != 3
    replace star = 1 if star == 3
    gen ln_y = ln(impact_cite_affl_wt)
    bys inst_id athr_id: gen athr_tag = _n == 1 & analysis_cond == 1
    bys inst_id: egen num_athrs = total(athr_tag)
    bys inst_id year: gen yr_cnt = _n == 1
    bys inst_id: egen tot_yrs = total(yr_cnt)
    bys inst_id athr_id : gen athr_cnter = _n == 1
    bys inst_id  : egen athr_cnt= total(athr_cnter)
    bys inst_id athr_id year : gen athr_cnt_id = _n == 1
    bys inst_id year : egen athr_yrs = total(athr_cnt_id)
    bys inst_id year : gen athr_yr_id = _n ==1
    replace athr_yrs = . if athr_yr_id != 1
    bys inst_id: egen avg_athr_yrs = mean(athr_yrs)
    bys inst_id: egen tot_movers = total(athr_cnter &  mover == 1)
    drop if tot_movers <25 
    gegen inst_str = group(inst_id)

    reghdfe ln_y i.inst_str,  absorb(athr_fes = athr_id year_fes = year)  residual
    glevelsof inst_str, local(inst_clusters)
    gen inst_fes =.
    foreach i in `inst_clusters' {
        cap mat eb = nullmat(eb) \ ( `i', _b[`i'.inst_str], _se[`i'.inst_str])       
        replace inst_fes = _b[`i'.inst_str] if inst_str == `i'
    }
    preserve
    svmat eb
    keep eb1 eb2 eb3 
    rename (eb1 eb2 eb3) (inst_str beta se)
    drop if mi(beta)
    drop if se == 0 
    sum beta
    local mean = r(mean)
    gen eb = (beta-`mean')^2
    gen se2 = se*se
    gen sigma = eb - se2
    sum sigma
    local sigma = r(mean)
    gen beta_eb = `mean'*(se2/(se2+`sigma'))+beta*(`sigma'/(se2+`sigma'))
    keep inst_str beta se beta_eb
    save ../temp/eb_shrink_30, replace
    restore

*    reghdfe ln_y , absorb(inst_fes = inst_id athr_fes = athr_id year_fes = year) residual
    hashsort inst_id inst_fes
    by inst_id:  replace inst_fes = inst_fes[_n-1] if mi(inst_fes)
    hashsort year year_fes
    by year:  replace year_fes = year_fes[_n-1] if mi(year_fes)
    hashsort athr_id athr_fes
    by athr_id:  replace athr_fes = athr_fes[_n-1] if mi(athr_fes)
    predict y_hat , xbd
    replace y_hat = y_hat -  year_fes
    gcollapse (mean) y_hat ln_y athr_fes (firstnm) inst_fes inst_str, by(inst_id year)
    gcollapse (mean) y_hat ln_y athr_fes (firstnm) inst_fes inst_str, by(inst_id)
    merge 1:1 inst_str using ../temp/eb_shrink_30, keep(3) nogen
    drop if mi(y_hat)
    corr inst_fes athr_fes
    local corr = r(rho)
    sum y_hat, d
    local y_var = r(Var)
    sum inst_fes, d
    local inst_var = r(Var)
    sum beta_eb, d
    local inst_beta_var = r(Var)
    sum athr_fes, d
    local athr_var = r(Var)
    corr beta_eb athr_fes
    local corr_beta = r(rho)

    di "variance reduction if we equalize place-factors is: " 1-`athr_var'/`y_var'
    di "variance reduction if we equalize person-factors is: " 1-`inst_var'/`y_var'
    mat var_decomp_`samp'_restric = `y_var' \ `inst_var' \ `athr_var' \ `corr' \  (1-`inst_var'/`y_var') \ (1-`athr_var'/`y_var') 
    mat var_decomp_`samp'_eb= `y_var' \ `inst_beta_var' \ `athr_var' \ `corr_beta' \  (1-`inst_beta_var'/`y_var') \ (1-`athr_var'/`y_var') 
    mat var_comp = var_decomp_`samp'_uncorr, var_decomp_`samp', var_decomp_`samp'_restric, var_decomp_`samp'_eb
    tw hist inst_fes, freq color(lavender%70) || hist beta_eb, freq color(dkorange%70) legend(on label(1 "Unadjusted") label(2 "EB Adjusted") pos(1) ring(0)) xtitle("Institution Effect") xlabel(#8)
    graph export ../output/figures/eb_dist_30.pdf , replace                                                                                                                                          
end

program match_effects
    syntax, samp(str)
    use ../external/movers/mover_temp_`samp', clear
    merge m:1 athr_id using ../external/movers/mover_xw_`samp', assert(1 3) keep(1 3) nogen
    merge m:1 athr_id year using ../external/stars/stars_inst_id_`samp', assert(1 3) keep(1 3) 
    gen ln_y = ln(impact_cite_affl_wt)
	
	*** SECTION 0: SETUP ***

cap drop q_resid 
cap drop sgrp 
cap drop igrp 
cap drop igrp_s 
cap drop sgrp_m

bysort athr_id inst_id: gen _f = _n==1
bysort athr_id: egen _ni = total(_f)
drop _f _ni

reghdfe ln_y, absorb(year) residual(q_resid)

preserve
collapse (mean) q = q_resid, by(athr_id)
cap cluster drop km
cluster kmeans q, k(5) start(krandom(12345)) name(km)
bysort km: egen m = mean(q)
egen sgrp = group(m)
keep athr_id sgrp
tempfile sg
save `sg'
restore
merge m:1 athr_id using `sg', nogen

preserve
collapse (mean) q = q_resid, by(inst_id)
cap cluster drop km
cluster kmeans q, k(5) start(krandom(12345)) name(km)
bysort km: egen m = mean(q)
egen igrp = group(m)
keep inst_id igrp
tempfile ig
save `ig'
restore
merge m:1 inst_id using `ig', nogen

preserve
keep if mover==0
collapse (mean) q = q_resid, by(inst_id)
cap cluster drop km
cluster kmeans q, k(5) start(krandom(12345)) name(km)
bysort km: egen m = mean(q)
egen igrp_s = group(m)
keep inst_id igrp_s
tempfile igs
save `igs'
restore
merge m:1 inst_id using `igs', nogen

preserve
keep if mover==1
collapse (mean) q = q_resid, by(athr_id)
cap cluster drop km
cluster kmeans q, k(5) start(krandom(12345)) name(km)
bysort km: egen m = mean(q)
egen sgrp_m = group(m)
keep athr_id sgrp_m
tempfile sgm
save `sgm'
restore
merge m:1 athr_id using `sgm', nogen


*** SECTION 1: TEST FOR MATCH EFFECTS ***

reghdfe ln_y i.sgrp##i.igrp, absorb(athr_id year) cluster(inst_id)
testparm i.sgrp#i.igrp


*** SECTION 2: SLOPES BY TALENT GROUP, THREE SPECIFICATIONS ***

* slopes estimated in one step (linear-in-igrp imposed directly) so the
* clustered SEs are valid; the old two-step projection of saturated fitted
* values understated SEs 2-4x (see table2_se_check.do)
tempname pf
postfile `pf' spec grp double(slope se) using "../output/match_slopes_`samp'.dta", replace

reghdfe ln_y ibn.sgrp#c.igrp, absorb(year sgrp) cluster(inst_id)
forvalues g = 1/5 {
    post `pf' (1) (`g') (_b[`g'.sgrp#c.igrp]) (_se[`g'.sgrp#c.igrp])
}

reghdfe ln_y ibn.sgrp_m#c.igrp_s if mover==1, absorb(year sgrp_m) cluster(inst_id)
forvalues g = 1/5 {
    post `pf' (2) (`g') (_b[`g'.sgrp_m#c.igrp_s]) (_se[`g'.sgrp_m#c.igrp_s])
}

reghdfe ln_y ibn.sgrp#c.igrp, absorb(athr_id year) cluster(inst_id)
forvalues g = 1/5 {
    post `pf' (3) (`g') (_b[`g'.sgrp#c.igrp]) (_se[`g'.sgrp#c.igrp])
}

postclose `pf'

preserve
use ../output/match_slopes_`samp', clear
gen hi = slope + 1.96*se
gen lo = slope - 1.96*se
tw (rcap hi lo grp if spec == 3, color(ebblue%60)) ///
   (connected slope grp if spec == 3, color(ebblue)), ///
   legend(off) ///
   xtitle("Scientist talent group (1=low, 5=high)", size(small)) ///
   ytitle("Return to institution quality group", size(small)) xlabel(1/5)
graph export ../output/figures/match_slopes_`samp'.pdf, replace
restore


*** SECTION 2b: PREDICTED OUTPUT SURFACE ***

cap drop yh_surf
reghdfe ln_y i.sgrp##i.igrp, absorb(year) cluster(inst_id)
predict double yh_surf, xb
preserve
collapse (mean) yh_surf, by(sgrp igrp)
save ../output/match_surface_`samp'.dta, replace
tw (connected yh_surf igrp if sgrp == 1, color(gs8)) ///
   (connected yh_surf igrp if sgrp == 2, color(lavender)) ///
   (connected yh_surf igrp if sgrp == 3, color(dkorange)) ///
   (connected yh_surf igrp if sgrp == 4, color(emerald)) ///
   (connected yh_surf igrp if sgrp == 5, color(ebblue)), ///
   legend(order(1 "Group 1 (lowest talent)" 2 "Group 2" 3 "Group 3" 4 "Group 4" 5 "Group 5 (highest talent)") ///
          ring(1) pos(3) cols(1) region(fcolor(none)) size(small)) ///
   xtitle("Institution quality group (1=low, 5=high)", size(small)) ///
   ytitle("Predicted log output", size(small)) xlabel(1/5)
graph export ../output/figures/match_surface_`samp'.pdf, replace
restore


*** SECTION 2c: SLOPES WITH SE AND EQUALITY TEST ***

reghdfe ln_y ibn.sgrp#c.igrp, absorb(athr_id year) cluster(inst_id)
test 1.sgrp#c.igrp = 2.sgrp#c.igrp = 3.sgrp#c.igrp = 4.sgrp#c.igrp = 5.sgrp#c.igrp
lincom 5.sgrp#c.igrp - 3.sgrp#c.igrp
lincom 1.sgrp#c.igrp - 3.sgrp#c.igrp


*** SECTION 3: VARIANCE DECOMPOSITION AND MAGNITUDE ***

reghdfe ln_y i.sgrp i.igrp, absorb(year)
local r2_add = e(r2)
reghdfe ln_y i.sgrp##i.igrp, absorb(year)
local r2_full = e(r2)

cap drop s_full pmean_g kmean_g gmean_g person_f place_f match_f
predict double s_full, xb
egen double pmean_g = mean(s_full), by(sgrp)
egen double kmean_g = mean(s_full), by(igrp)
egen double gmean_g = mean(s_full)
gen double person_f = pmean_g - gmean_g
gen double place_f  = kmean_g - gmean_g
gen double match_f  = s_full - pmean_g - kmean_g + gmean_g

qui sum ln_y
local vtot = r(Var)
qui sum person_f
local vp = r(Var)
qui sum place_f
local vpl = r(Var)
qui sum match_f
local vm = r(Var)
qui corr person_f place_f, cov
local cv = r(cov_12)

di "R2 additive            = " %6.3f `r2_add'
di "R2 with interactions   = " %6.3f `r2_full'
di "R2 gain                = " %6.3f `r2_full'-`r2_add'
di "Person share of total  = " %6.3f `vp'/`vtot'
di "Place share of total   = " %6.3f `vpl'/`vtot'
di "Sorting (2cov) of total= " %6.3f 2*`cv'/`vtot'
di "Match share of total   = " %6.3f `vm'/`vtot'
di "Match share of place   = " %6.3f `vm'/`vpl'
di "Match / (place+match)  = " %6.3f `vm'/(`vpl'+`vm')


*** SECTION 4: CEILING CHECK ***

tabstat ln_y, by(sgrp) stats(mean p50 p90 p99 max) columns(statistics)

cap drop y_lev
gen double y_lev = exp(ln_y)
reghdfe y_lev ibn.sgrp#c.igrp, absorb(i.sgrp year) noconstant cluster(inst_id)


*** SECTION 5: REALLOCATION COUNTERFACTUAL ***

preserve
reghdfe ln_y i.sgrp##i.igrp, absorb(year)
cap drop surf
predict double surf, xb
keep sgrp igrp surf ln_y
collapse (mean) cell=surf (count) n=ln_y, by(sgrp igrp)
gen double lev = exp(cell)
egen double Qobs = total(n*lev)
bysort sgrp: egen double nt = total(n)
bysort igrp: egen double mk = total(n)
egen double N = total(n)
gen double n_rand = nt*mk/N
egen double Qrand = total(n_rand*lev)
di "Observed (sorted) output = " %14.0f Qobs[1]
di "Random-matching output   = " %14.0f Qrand[1]
di "Gain from sorting        = " %6.3f (Qobs[1]-Qrand[1])/Qrand[1]
restore

* one-step slopes with valid clustered SEs (see table2_se_check.do)
matrix PA = J(5, 6, .)

reghdfe ln_y ibn.sgrp#c.igrp, absorb(year sgrp) cluster(inst_id)
local n1 = e(N)
forvalues g = 1/5 {
    matrix PA[`g', 1] = _b[`g'.sgrp#c.igrp]
    matrix PA[`g', 2] = _se[`g'.sgrp#c.igrp]
}
test 1.sgrp#c.igrp = 2.sgrp#c.igrp = 3.sgrp#c.igrp = 4.sgrp#c.igrp = 5.sgrp#c.igrp
local peq1 = r(p)
preserve
qui keep if e(sample) & mover == 1
qui gunique athr_id
local nm1 = r(unique)
restore

reghdfe ln_y ibn.sgrp_m#c.igrp_s if mover==1, absorb(year sgrp_m) cluster(inst_id)
local n2 = e(N)
forvalues g = 1/5 {
    matrix PA[`g', 3] = _b[`g'.sgrp_m#c.igrp_s]
    matrix PA[`g', 4] = _se[`g'.sgrp_m#c.igrp_s]
}
test 1.sgrp_m#c.igrp_s = 2.sgrp_m#c.igrp_s = 3.sgrp_m#c.igrp_s = 4.sgrp_m#c.igrp_s = 5.sgrp_m#c.igrp_s
local peq2 = r(p)
preserve
qui keep if e(sample) & mover == 1
qui gunique athr_id
local nm2 = r(unique)
restore

reghdfe ln_y ibn.sgrp#c.igrp, absorb(athr_id year) cluster(inst_id)
local n3 = e(N)
forvalues g = 1/5 {
    matrix PA[`g', 5] = _b[`g'.sgrp#c.igrp]
    matrix PA[`g', 6] = _se[`g'.sgrp#c.igrp]
}
test 1.sgrp#c.igrp = 2.sgrp#c.igrp = 3.sgrp#c.igrp = 4.sgrp#c.igrp = 5.sgrp#c.igrp
local peq3 = r(p)
preserve
qui keep if e(sample) & mover == 1
qui gunique athr_id
local nm3 = r(unique)
restore

matrix colnames PA = "Grouped" "SE" "CCE" "SE" "IndFE" "SE"
matrix rownames PA = "Group_1" "Group_2" "Group_3" "Group_4" "Group_5"

di ""
di "========== PANEL A: SLOPES =========="
matrix list PA, format(%9.4f)
di ""
di "Equality p:  Grouped=" %6.4f `peq1' "  CCE=" %6.4f `peq2' "  IndFE=" %6.4f `peq3'
di "N:           Grouped=" %9.0f `n1' "  CCE=" %9.0f `n2' "  IndFE=" %9.0f `n3'
di "Movers:      Grouped=" %9.0f `nm1' "  CCE=" %9.0f `nm2' "  IndFE=" %9.0f `nm3'

reghdfe ln_y i.sgrp i.igrp, absorb(year)
local r2a1 = e(r2)
reghdfe ln_y i.sgrp##i.igrp, absorb(year)
local r2f1 = e(r2)
reghdfe ln_y i.sgrp_m i.igrp_s if mover==1, absorb(year)
local r2a2 = e(r2)
reghdfe ln_y i.sgrp_m##i.igrp_s if mover==1, absorb(year)
local r2f2 = e(r2)
reghdfe ln_y i.sgrp i.igrp, absorb(athr_id year)
local r2a3 = e(r2)
reghdfe ln_y i.sgrp##i.igrp, absorb(athr_id year)
local r2f3 = e(r2)

di ""
di "R2 additive: Grouped=" %6.4f `r2a1' "  CCE=" %6.4f `r2a2' "  IndFE=" %6.4f `r2a3'
di "R2 interact: Grouped=" %6.4f `r2f1' "  CCE=" %6.4f `r2f2' "  IndFE=" %6.4f `r2f3'
di "R2 gain:     Grouped=" %6.4f `r2f1'-`r2a1' "  CCE=" %6.4f `r2f2'-`r2a2' "  IndFE=" %6.4f `r2f3'-`r2a3'

*** SECTION 5b: LATEX TABLE ***

local lab1 "Group 1 (lowest talent)"
local lab2 "Group 2"
local lab3 "Group 3"
local lab4 "Group 4"
local lab5 "Group 5 (highest talent)"
cap file close fh
file open fh using ../output/tables/match_slopes_`samp'.tex, write replace
file write fh "\begin{table}[H]" _n
file write fh "\centering" _n
file write fh "\scriptsize" _n
file write fh "\setlength{\tabcolsep}{8pt}" _n
file write fh "\caption{Returns to Institutional Quality by Scientist Talent Group}" _n
file write fh "\label{tab:match_slopes}" _n
file write fh "\begin{singlespace}" _n
file write fh "\begin{tabular}{@{}lccc@{}}" _n
file write fh "\toprule" _n
file write fh " & Grouped & Movers (CCE) & Individual FE \\" _n
file write fh "\midrule" _n
forvalues g = 1/5 {
    local brow ""
    local serow ""
    forvalues col = 1/3 {
        local c = 2*`col' - 1
        local b : di %6.3f PA[`g', `c']
        local s : di %6.3f PA[`g', `c'+1]
        local brow "`brow' & `=strtrim("`b'")'"
        local serow "`serow' & (`=strtrim("`s'")')"
    }
    file write fh "`lab`g''`brow' \\" _n
    file write fh "`serow' \\" _n
}
file write fh "\midrule" _n
local prow ""
local r2arow ""
local r2frow ""
local nrow ""
forvalues col = 1/3 {
    if `peq`col'' < 0.001 {
        local pfmt "$<$0.001"
    }
    else {
        local pfmt : di %5.3f `peq`col''
        local pfmt = strtrim("`pfmt'")
    }
    local prow "`prow' & `pfmt'"
    local r2afmt : di %6.4f `r2a`col''
    local r2arow "`r2arow' & `=strtrim("`r2afmt'")'"
    local r2ffmt : di %6.4f `r2f`col''
    local r2frow "`r2frow' & `=strtrim("`r2ffmt'")'"
    local nfmt : di %12.0fc `nm`col''
    local nrow "`nrow' & `=strtrim("`nfmt'")'"
}
file write fh "Equality of slopes (\$p\$-value)`prow' \\" _n
file write fh "\$R^2\$ (additive model)`r2arow' \\" _n
file write fh "\$R^2\$ (with interactions)`r2frow' \\" _n
file write fh "Movers`nrow' \\" _n
file write fh "\bottomrule" _n
file write fh "\end{tabular}" _n
file write fh "\end{singlespace}" _n
file write fh "\fnote{Notes: Each column reports talent-group-specific linear slopes of log productivity in institution quality group, estimated in one step with standard errors clustered by institution in parentheses. Scientist talent groups and institution quality groups are formed by \$k\$-means (\$k=5\$) on scientist- and institution-level mean log productivity residualized of year effects. Column 1 absorbs talent-group and year fixed effects on the full sample. Column 2 restricts to movers, with talent groups re-estimated among movers and institution quality groups defined from stayers only. Column 3 absorbs scientist and year fixed effects. The \$R^2\$ rows compare an additive model in talent-group and institution-group indicators with the fully interacted model, holding the same fixed effects as the corresponding column. Movers counts the distinct moving scientists in each column's estimation sample.}" _n
file write fh "\end{table}" _n
file close fh

di ""
di "========== PANEL B: VARIANCE DECOMPOSITION =========="

reghdfe ln_y i.sgrp i.igrp, absorb(year)
local r2a = e(r2)
reghdfe ln_y i.sgrp##i.igrp, absorb(year)
local r2f = e(r2)

cap drop s_full pmean_g kmean_g gmean_g person_f place_f match_f
predict double s_full, xb
egen double pmean_g = mean(s_full), by(sgrp)
egen double kmean_g = mean(s_full), by(igrp)
egen double gmean_g = mean(s_full)
gen double person_f = pmean_g - gmean_g
gen double place_f  = kmean_g - gmean_g
gen double match_f  = s_full - pmean_g - kmean_g + gmean_g

qui sum ln_y
local vtot = r(Var)
qui sum person_f
local vp = r(Var)
qui sum place_f
local vpl = r(Var)
qui sum match_f
local vm = r(Var)
qui corr person_f place_f, cov
local cv = r(cov_12)

di "R-sq additive          = " %6.4f `r2a'
di "R-sq with interactions = " %6.4f `r2f'
di "R-sq gain              = " %6.4f `r2f'-`r2a'
di ""
di "Person share of total  = " %6.4f `vp'/`vtot'
di "Place share of total   = " %6.4f `vpl'/`vtot'
di "Sorting (2cov)/total   = " %6.4f 2*`cv'/`vtot'
di "Match share of total   = " %6.4f `vm'/`vtot'
di "Match share of place   = " %6.4f `vm'/`vpl'
end
program output_tables
    syntax, samp(str)
    foreach file in add_decomp var_decomp { 
         qui matrix_to_txt, saving("../output/tables/`file'_`samp'.txt") matrix(`file'_`samp') ///
           title(<tab:`file'_`samp'>) format(%20.4f) replace
    }
end
** 
main
