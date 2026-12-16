# fable.rjd3 (development version)

* Requires rjd3x13, rjd3tramoseats and rjd3toolkit >= 3.10.0 and rjd3jars >=
  0.0.7 (CRAN versions), and imports rjd3highfreq; the `Remotes` field is
  removed.
* `forecast()` and `backcast()` of `X13()`, `TRAMOSEATS()`, `REGARIMA()` and
  `TRAMO()` failed with the latest JD+ versions, where the indicators `l_f(h)`
  and `l_b(h)` return `NULL` (bug reported upstream): the log-scale forecasts now come from `ylin_f(h)`
  and `ylin_b(h)`. Same for `residuals(type = "regression")` (indicator `l`,
  now rebuilt from `ylin`).
* New high-frequency decompositions based on {rjd3highfreq} (imported):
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
* `forecast()` of `X13()`, `TRAMOSEATS()`, `REGARIMA()` and `TRAMO()` now uses
  the future values of the regressors of `xreg()` given in `new_data` (they
  were ignored): the regressors are extended and the model is re-estimated on
  the same data with the same specification.
* `xreg()` special: the `lag` and `coef` arguments were ignored, and with
  several `xreg(..., regeffect = "Calendar")` regressors only the first one
  was used. Both are fixed. `xreg(..., regeffect = )` is adapted to
  rjd3toolkit 3.10.0 (`add_usrdefvar()` takes `regeffect` instead of `effect`).
* Methods for tsibbles of the rjd3toolkit generics `ts_adjust()` (leap year and
  length-of-period corrections), `ts_interpolate()` (missing values) and
  `differences()`, re-exported by fable.rjd3. They work on each series (key)
  and each numeric measured variable (the `data.frame` methods of rjd3toolkit
  fail on tsibbles).

# fable.rjd3 0.1.0
