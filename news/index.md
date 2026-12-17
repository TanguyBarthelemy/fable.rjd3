# Changelog

## fable.rjd3 0.1.0.9000

## fable.rjd3 (development version)

- Requires rjd3x13, rjd3tramoseats and rjd3toolkit \>= 3.10.0 and
  rjd3jars \>= 0.0.7 (CRAN versions), and imports rjd3highfreq; the
  `Remotes` field is removed.
- [`forecast()`](https://generics.r-lib.org/reference/forecast.html) and
  [`backcast()`](https://aqlt.github.io/fable.rjd3/reference/backcast.md)
  of [`X13()`](https://aqlt.github.io/fable.rjd3/reference/X13.md),
  [`TRAMOSEATS()`](https://aqlt.github.io/fable.rjd3/reference/TRAMOSEATS.md),
  [`REGARIMA()`](https://aqlt.github.io/fable.rjd3/reference/REGARIMA.md)
  and [`TRAMO()`](https://aqlt.github.io/fable.rjd3/reference/TRAMO.md)
  failed with the latest JD+ versions, where the indicators `l_f(h)` and
  `l_b(h)` return `NULL` (bug reported upstream): the log-scale
  forecasts now come from `ylin_f(h)` and `ylin_b(h)`. Same for
  `residuals(type = "regression")` (indicator `l`, now rebuilt from
  `ylin`).
- New high-frequency decompositions based on {rjd3highfreq} (imported):
  [`AIRLINE_DECOMPOSITION()`](https://aqlt.github.io/fable.rjd3/reference/AIRLINE_DECOMPOSITION.md),
  [`MSTL()`](https://aqlt.github.io/fable.rjd3/reference/hf_stl_x11.md),
  [`ISTL()`](https://aqlt.github.io/fable.rjd3/reference/hf_stl_x11.md),
  [`STLPLUS()`](https://aqlt.github.io/fable.rjd3/reference/hf_stl_x11.md)
  and
  [`X11PLUS()`](https://aqlt.github.io/fable.rjd3/reference/hf_stl_x11.md).
  The series can be pre-adjusted (outliers, holidays, user-defined
  regressors) with
  [`rjd3highfreq::fractional_airline_estimation()`](https://rjdverse.github.io/rjd3highfreq/reference/fractional_airline_estimation.html)
  through the specials `preadjust()`, `holidays()` and `xreg()`; the
  removed effects are put back in the components (see
  [`?hf_specials`](https://aqlt.github.io/fable.rjd3/reference/hf_specials.md)).
  The periodicities can be set with the special `period()`
  (e.g. `period(7, 365.25)`, non-integer values allowed). Without it,
  they are deduced from the index: `c(7, 365.25)` for daily series,
  daily and weekly periodicities only for infra-daily series (e.g.
  `c(48, 336)` for half-hourly data; add the annual one with
  `period()`).
- Methods
  [`components()`](https://generics.r-lib.org/reference/components.html),
  [`forecast()`](https://generics.r-lib.org/reference/forecast.html) and
  [`backcast()`](https://aqlt.github.io/fable.rjd3/reference/backcast.md)
  (airline only),
  [`fitted()`](https://rdrr.io/r/stats/fitted.values.html),
  [`residuals()`](https://rdrr.io/r/stats/residuals.html),
  [`tidy()`](https://generics.r-lib.org/reference/tidy.html),
  [`glance()`](https://generics.r-lib.org/reference/glance.html),
  [`outliers()`](https://fabletools.tidyverts.org/reference/outliers.html),
  [`report()`](https://fabletools.tidyverts.org/reference/report.html)
  and
  [`model_sum()`](https://fabletools.tidyverts.org/reference/model_sum.html)
  for these models.
- New vignette
  [`vignette("high-frequency")`](https://aqlt.github.io/fable.rjd3/articles/high-frequency.md).
- [`forecast()`](https://generics.r-lib.org/reference/forecast.html) of
  [`X13()`](https://aqlt.github.io/fable.rjd3/reference/X13.md),
  [`TRAMOSEATS()`](https://aqlt.github.io/fable.rjd3/reference/TRAMOSEATS.md),
  [`REGARIMA()`](https://aqlt.github.io/fable.rjd3/reference/REGARIMA.md)
  and [`TRAMO()`](https://aqlt.github.io/fable.rjd3/reference/TRAMO.md)
  now uses the future values of the regressors of `xreg()` given in
  `new_data` (they were ignored): the regressors are extended and the
  model is re-estimated on the same data with the same specification.
- `xreg()` special: the `lag` and `coef` arguments were ignored, and
  with several `xreg(..., regeffect = "Calendar")` regressors only the
  first one was used. Both are fixed. `xreg(..., regeffect = )` is
  adapted to rjd3toolkit 3.10.0 (`add_usrdefvar()` takes `regeffect`
  instead of `effect`).
- Methods for tsibbles of the rjd3toolkit generics
  [`ts_adjust()`](https://rjdverse.github.io/rjd3toolkit/reference/ts_adjust.html)
  (leap year and length-of-period corrections),
  [`ts_interpolate()`](https://rjdverse.github.io/rjd3toolkit/reference/ts_interpolate.html)
  (missing values) and
  [`differences()`](https://rjdverse.github.io/rjd3toolkit/reference/differences.html),
  re-exported by fable.rjd3. They work on each series (key) and each
  numeric measured variable (the `data.frame` methods of rjd3toolkit
  fail on tsibbles).

## fable.rjd3 0.1.0
