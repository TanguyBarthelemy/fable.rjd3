# STL and X-11 decompositions of high-frequency series

Define decompositions of high-frequency series (daily, hourly...) to be
used inside
[`fabletools::model()`](https://fabletools.tidyverts.org/reference/model.html):

- `MSTL()`: multiple STL
  ([`rjd3highfreq::mstl()`](https://rjdverse.github.io/rjd3highfreq/reference/mstl.html));

- `ISTL()`: iterative STL
  ([`rjd3highfreq::istl()`](https://rjdverse.github.io/rjd3highfreq/reference/istl.html));

- `STLPLUS()`: STL with one periodicity
  ([`rjd3highfreq::stlplus()`](https://rjdverse.github.io/rjd3highfreq/reference/stlplus.html));

- `X11PLUS()`: extended X-11 with one periodicity
  ([`rjd3highfreq::x11plus()`](https://rjdverse.github.io/rjd3highfreq/reference/x11plus.html)).

## Usage

``` r
MSTL(formula, multiplicative = TRUE, ...)

ISTL(formula, multiplicative = TRUE, ...)

STLPLUS(formula, multiplicative = TRUE, ...)

X11PLUS(formula, multiplicative = TRUE, ...)
```

## Arguments

- formula:

  Model formula: the name of the variable to decompose (`y`), or
  `y ~ specials` (see
  [hf_specials](https://aqlt.github.io/fable.rjd3/reference/hf_specials.md)).

- multiplicative:

  Multiplicative (`TRUE`, default) or additive (`FALSE`) decomposition.
  With `"auto"`, the choice is made with
  [`rjd3highfreq::loglevel()`](https://rjdverse.github.io/rjd3highfreq/reference/loglevel.html).

- ...:

  Other arguments passed to the function of rjd3highfreq (e.g.
  `swindow`, `twindow`, `robust` for `MSTL()`; `trend_horizon`,
  `seas_s0`, `seas_s1` for `X11PLUS()`).

## Value

A model definition that can be passed to
[`fabletools::model()`](https://fabletools.tidyverts.org/reference/model.html).
Once fitted, the mable column contains a `hf_model` object. Use
[components()](https://aqlt.github.io/fable.rjd3/reference/hf_model_methods.md)
to get the decomposition as a `dable`.

## Details

The series can be pre-adjusted (outliers, holidays, user-defined
regressors) with
[`rjd3highfreq::fractional_airline_estimation()`](https://rjdverse.github.io/rjd3highfreq/reference/fractional_airline_estimation.html):
see
[hf_specials](https://aqlt.github.io/fable.rjd3/reference/hf_specials.md).
With `multiplicative = TRUE`, the pre-adjustment is done on the log of
the series.

These models have no forecasting method: use
[`fabletools::decomposition_model()`](https://fabletools.tidyverts.org/reference/decomposition_model.html)
to forecast the components separately, or
[`AIRLINE_DECOMPOSITION()`](https://aqlt.github.io/fable.rjd3/reference/AIRLINE_DECOMPOSITION.md).

## See also

[`AIRLINE_DECOMPOSITION()`](https://aqlt.github.io/fable.rjd3/reference/AIRLINE_DECOMPOSITION.md),
[hf_specials](https://aqlt.github.io/fable.rjd3/reference/hf_specials.md),
[hf_model_methods](https://aqlt.github.io/fable.rjd3/reference/hf_model_methods.md)

## Examples

``` r
births <- tsibble::as_tsibble(
  tail(rjd3toolkit::Births, 365 * 4),
  index = date
)
mb <- model(
  births,
  mstl = MSTL(births),
  x11 = X11PLUS(births ~ period(7))
)
components(mb)
#> # A dable: 2,920 x 9 [1D]
#> # Key:     .model [2]
#> # :        births = trend * seasonal_week * seasonal_year * irregular
#>    .model date       births trend seasonal_week seasonal_year irregular
#>    <chr>  <date>      <int> <dbl>         <dbl>         <dbl>     <dbl>
#>  1 mstl   2021-01-02   1439 1932.         0.847         0.912     0.964
#>  2 mstl   2021-01-03   1427 1932.         0.888         0.956     0.870
#>  3 mstl   2021-01-04   1824 1932.         1.07          0.951     0.931
#>  4 mstl   2021-01-05   1878 1932.         1.10          0.957     0.921
#>  5 mstl   2021-01-06   1820 1932.         1.05          0.959     0.934
#>  6 mstl   2021-01-07   1762 1932.         1.03          0.965     0.913
#>  7 mstl   2021-01-08   1716 1932.         1.01          0.949     0.929
#>  8 mstl   2021-01-09   1434 1932.         0.848         0.977     0.896
#>  9 mstl   2021-01-10   1416 1932.         0.887         0.964     0.857
#> 10 mstl   2021-01-11   1693 1932.         1.06          0.939     0.877
#> # ℹ 2,910 more rows
#> # ℹ 2 more variables: season_adjust <dbl>, seasonal <dbl>

# Pre-adjustment of the outliers before the decomposition (weekly
# periodicity only, to keep the example fast)
mb <- model(
  births,
  mstl = MSTL(births ~ period(7) + preadjust(outliers = c("ao", "ls")))
)
outliers(mb)
#> # A tsibble: 3 x 3 [1D]
#> # Key:       .model [1]
#>   .model date       births
#>   <chr>  <date>      <int>
#> 1 mstl   2023-12-25   1276
#> 2 mstl   2024-01-01   1347
#> 3 mstl   2024-12-25   1394
```
