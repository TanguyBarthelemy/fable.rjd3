# fable.rjd3 (development version)

* New high-frequency decompositions based on {rjd3highfreq} (suggested):
  `AIRLINE_DECOMPOSITION()`, `MSTL()`, `ISTL()`, `STLPLUS()` and `X11PLUS()`.
  The series can be pre-adjusted (outliers, holidays, user-defined regressors)
  with `rjd3highfreq::fractional_airline_estimation()` through the specials
  `preadjust()`, `holidays()` and `xreg()`; the removed effects are put back in
  the components (see `?hf_specials`). The periodicities can be set with the
  special `period()` (e.g. `period(7, 365.25)`, non-integer values allowed).
  Without it, they are deduced from the index: `c(7, 365.25)` for daily
  series, daily and weekly periodicities only for infra-daily series (e.g.
  `c(48, 336)` for half-hourly data; add the annual one with `period()`).
* Methods `components()`, `forecast()` and `backcast()` (airline only),
  `fitted()`, `residuals()`, `tidy()`, `glance()`, `outliers()`, `report()` and
  `model_sum()` for these models.
* New vignette `vignette("high-frequency")`.
* Methods for tsibbles of the rjd3toolkit generics `ts_adjust()` (leap year and
  length-of-period corrections), `ts_interpolate()` (missing values) and
  `differences()`, re-exported by fable.rjd3. They work on each series (key)
  and each numeric measured variable (the `data.frame` methods of rjd3toolkit
  fail on tsibbles).

# fable.rjd3 0.1.0
