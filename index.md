# fable.rjd3

`fable.rjd3` brings the seasonal adjustment algorithms of [JDemetra+
v3](https://github.com/jdemetra/jdplus-main) to the
[`fable`](https://fable.tidyverts.org/) framework. It lets you
seasonally adjust `tsibble` series with the standard
[`model()`](https://fabletools.tidyverts.org/reference/model.html) /
[`components()`](https://generics.r-lib.org/reference/components.html)
workflow, on one or many series at once, and gives access to everything
JDemetra+ computes.

- **Four models for monthly and quarterly series**:
  [`X13()`](https://aqlt.github.io/fable.rjd3/reference/X13.md)
  (X-13ARIMA),
  [`TRAMOSEATS()`](https://aqlt.github.io/fable.rjd3/reference/TRAMOSEATS.md)
  (TRAMO-SEATS), and the pre-adjustment models
  [`REGARIMA()`](https://aqlt.github.io/fable.rjd3/reference/REGARIMA.md)
  and [`TRAMO()`](https://aqlt.github.io/fable.rjd3/reference/TRAMO.md).
- **Five decompositions of high-frequency series** (daily, hourly…),
  based on [`rjd3highfreq`](https://rjdverse.github.io/rjd3highfreq/):
  [`AIRLINE_DECOMPOSITION()`](https://aqlt.github.io/fable.rjd3/reference/AIRLINE_DECOMPOSITION.md)
  (extended airline model),
  [`MSTL()`](https://aqlt.github.io/fable.rjd3/reference/hf_stl_x11.md),
  [`ISTL()`](https://aqlt.github.io/fable.rjd3/reference/hf_stl_x11.md),
  [`STLPLUS()`](https://aqlt.github.io/fable.rjd3/reference/hf_stl_x11.md)
  and
  [`X11PLUS()`](https://aqlt.github.io/fable.rjd3/reference/hf_stl_x11.md),
  with an optional pre-adjustment (outliers, holidays, regressors).
- **Full control of the specification**, either with the specification
  objects of the `rjd3*` packages or with specials in the model formula,
  including regressors taken from the columns of the `tsibble`.
- **Standard verbs**:
  [`components()`](https://generics.r-lib.org/reference/components.html),
  [`forecast()`](https://generics.r-lib.org/reference/forecast.html),
  [`glance()`](https://generics.r-lib.org/reference/glance.html),
  [`tidy()`](https://generics.r-lib.org/reference/tidy.html),
  [`report()`](https://fabletools.tidyverts.org/reference/report.html),
  [`fitted()`](https://rdrr.io/r/stats/fitted.values.html),
  [`residuals()`](https://rdrr.io/r/stats/residuals.html),
  [`augment()`](https://generics.r-lib.org/reference/augment.html),
  [`outliers()`](https://fabletools.tidyverts.org/reference/outliers.html),
  [`refit()`](https://generics.r-lib.org/reference/refit.html),
  [`stream()`](https://fabletools.tidyverts.org/reference/stream.html),
  and
  [`backcast()`](https://aqlt.github.io/fable.rjd3/reference/backcast.md).
- **Any JDemetra+ indicator** with
  [`jd3_indicator()`](https://aqlt.github.io/fable.rjd3/reference/jd3_indicator.md),
  from the Java result kept in the model.
- **JDemetra+ workspaces**:
  [`import_jws()`](https://aqlt.github.io/fable.rjd3/reference/import_jws.md)
  and
  [`export_jws()`](https://aqlt.github.io/fable.rjd3/reference/export_jws.md).

## Installation

`fable.rjd3` is built on the JDemetra+ v3 R packages (`rjd3toolkit`,
`rjd3x13` and `rjd3tramoseats` \>= 3.10.0, `rjd3workspace`,
`rjd3highfreq`), available on CRAN, which require Java 21 or higher.

To install the developpment version:

- From [r-universe](https://aqlt.r-universe.dev/fable.rjd3):

``` r

install.packages("fable.rjd3", repos = c("https://aqlt.r-universe.dev", "https://cloud.r-project.org"))
```

- From GitHub:

``` r

# install.packages("pak")
pak::pak("AQLT/fable.rjd3")
```

## Example

The series must be a regular, univariate `tsibble` with a `yearmonth` or
`yearquarter` index. Monthly, bimonthly, quarterly, four-monthly and
semi-annual series are supported: the frequency is deduced from the
interval between observations (for example, a `yearmonth` index with a
step of 6 months is a semi-annual series).

``` r

library(fable.rjd3)

air <- as_tsibble(AirPassengers)

mb <- model(
    air,
    x13 = X13(value),
    ts  = TRAMOSEATS(value)
)
mb
#> # A mable: 1 x 2
#>                                x13                                 ts
#>                            <model>                            <model>
#> 1 <X-13ARIMA, ARIMA(0,1,1)(0,1,1)> <TRAMO-SEATS, ARIMA(0,1,0)(0,1,1)>
```

[`components()`](https://generics.r-lib.org/reference/components.html)
returns the decomposition as a `dable` (trend, seasonal, irregular and
seasonally adjusted series):

``` r

components(mb)
#> # A dable: 288 x 7 [1M]
#> # Key:     .model [2]
#> # :        value = trend * seasonal * irregular
#>    .model    index value trend seasonal irregular season_adjust
#>    <chr>     <mth> <dbl> <dbl>    <dbl>     <dbl>         <dbl>
#>  1 x13    1949 jan   112  122.    0.920     0.996          122.
#>  2 x13    1949 fév   118  124.    0.948     1.00           125.
#>  3 x13    1949 mar   132  126.    1.05      0.994          125.
#>  4 x13    1949 avr   129  128.    1.00      1.01           129.
#>  5 x13    1949 mai   121  128.    0.939     1.01           129.
#>  6 x13    1949 jui   135  127.    1.07      0.998          127.
#>  7 x13    1949 jul   148  126.    1.19      0.988          125.
#>  8 x13    1949 aoû   148  126.    1.17      0.999          126.
#>  9 x13    1949 sep   136  127.    1.07      1.00           128.
#> 10 x13    1949 oct   119  128.    0.925     1.00           129.
#> # ℹ 278 more rows
```

``` r

library(ggtime)
ggplot2::autoplot(components(mb))
```

![](reference/figures/README-example-plot-1.png)

### Specification

The specification is set with the `spec` argument, or with specials in
the formula:

``` r

mb_log <- model(
    air,
    x13 = X13(
        value ~ transform(fun = "Log") +
            outlier(outliers.type = c("AO", "LS")),
        spec = "rsa3"
    )
)
```

### Diagnostics

``` r

glance(mb)
#> # A tibble: 2 × 22
#>   .model  aicc  nobs nparams  nout lb_stat lb_pvalue normality_stat
#>   <chr>  <dbl> <dbl>   <dbl> <dbl>   <dbl>     <dbl>          <dbl>
#> 1 x13     947.   144       6     1    23.9     0.354          0.763
#> 2 ts      936.   144       7     2    30.8     0.128          0.834
#> # ℹ 14 more variables: normality_pvalue <dbl>, ftest_sa_stat <dbl>,
#> #   ftest_sa_pvalue <dbl>, qs_test_sa_stat <dbl>, qs_test_sa_pvalue <dbl>,
#> #   combined_test_sa <chr>, combined_test_sa_lastyears <chr>,
#> #   td_on_sa_stat <dbl>, td_on_sa_pvalue <dbl>, Q <dbl>, Q_M2 <dbl>,
#> #   seas_var <dbl>, irr_var <dbl>, seas_irr_corr <dbl>
tidy(mb_log)
#> # A tibble: 2 × 6
#>   .model term      estimate std.error statistic  p.value
#>   <chr>  <chr>        <dbl>     <dbl>     <dbl>    <dbl>
#> 1 x13    theta(1)    -0.402    0.0896     -4.48 1.62e- 5
#> 2 x13    btheta(1)   -0.557    0.0731     -7.62 5.05e-12
report(mb["x13"])
#> Series: value 
#> Model: X-13ARIMA, ARIMA(0,1,1)(0,1,1) 
#> Mode: Multiplicative; N obs.: 144 
#> 
#> 
#> Coefficients
#>                Estimate Std. Error t value Pr(>|t|)    
#> theta(1)     -0.1155344  0.1085487  -1.064   0.2892    
#> btheta(1)    -0.4974142  0.0722919  -6.881 2.55e-10 ***
#> td2          -0.0029497  0.0005334  -5.530 1.79e-07 ***
#> easter [1]    0.0177674  0.0072985   2.434   0.0163 *  
#> AO (1951-05)  0.1001562  0.0208399   4.806 4.33e-06 ***
#> ---
#> Signif. codes:  0 '***' 0.001 '**' 0.01 '*' 0.05 '.' 0.1 ' ' 1
#> 
#> Tests on residuals: Independence (Ljung-Box: Good, 0.354); Normality (Doornik-Hansen: Good, 0.683)
#> Filters: S3X3, H-9; M-Statistics: q (Good, 0.198); q-m2 (Good, 0.219)
#> Tests on SA: QS (Good, 1.000); F-test (Good, 0.959)
#> Combined test on SA: None (last years: None)
#> Residual trading days on SA (F-test): Good (0.223)
```

### Forecasts

The forecasts of the raw series come from the pre-adjustment model, as
distributions:

``` r

forecast(mb, h = 12)
#> # A fable: 24 x 4 [1M]
#> # Key:     .model [2]
#>    .model    index
#>    <chr>     <mth>
#>  1 x13    1961 jan
#>  2 x13    1961 fév
#>  3 x13    1961 mar
#>  4 x13    1961 avr
#>  5 x13    1961 mai
#>  6 x13    1961 jui
#>  7 x13    1961 jul
#>  8 x13    1961 aoû
#>  9 x13    1961 sep
#> 10 x13    1961 oct
#> # ℹ 14 more rows
#> # ℹ 2 more variables: value <dist>, .mean <dbl>
```

### Updating a model

``` r

air_old <- air[air$index < yearmonth("1960 Jan"), ]
air_new <- air[air$index >= yearmonth("1960 Jan"), ]

mb_old <- model(air_old, x13 = X13(value))
mb_new <- stream(mb_old, air_new)   # refresh policy "Fixed" by default
```

### High-frequency series

Daily series have weekly and annual periodicities (7 and 365.25 days),
detected from the index. The series can be pre-adjusted for outliers and
holidays before the decomposition:

``` r

births <- as_tsibble(tail(rjd3toolkit::Births, 365 * 4), index = date)
cal <- rjd3toolkit::national_calendar(list(
    rjd3toolkit::special_day("NEWYEAR"),
    rjd3toolkit::special_day("CHRISTMAS")
))
mb_hf <- model(
    births,
    airline = AIRLINE_DECOMPOSITION(births ~ preadjust() + holidays(cal), log = TRUE),
    mstl = MSTL(births)
)
components(mb_hf)
#> # A dable: 2,920 x 9 [1D]
#> # Key:     .model [2]
#> # :        births = trend * seasonal_week * seasonal_year * calendar *
#> #   irregular
#>    .model date       births trend seasonal_week seasonal_year calendar irregular
#>    <chr>  <date>      <int> <dbl>         <dbl>         <dbl>    <dbl>     <dbl>
#>  1 airli… 2021-01-02   1439 1781.         0.880         0.933        1     0.985
#>  2 airli… 2021-01-03   1427 1781.         0.870         0.930        1     0.990
#>  3 airli… 2021-01-04   1824 1781.         1.02          0.991        1     1.01 
#>  4 airli… 2021-01-05   1878 1781.         1.08          0.966        1     1.01 
#>  5 airli… 2021-01-06   1820 1781.         1.05          0.966        1     1.00 
#>  6 airli… 2021-01-07   1762 1781.         1.06          0.943        1     0.990
#>  7 airli… 2021-01-08   1716 1781.         1.06          0.927        1     0.980
#>  8 airli… 2021-01-09   1434 1781.         0.880         0.935        1     0.978
#>  9 airli… 2021-01-10   1416 1781.         0.870         0.932        1     0.980
#> 10 airli… 2021-01-11   1693 1781.         1.02          0.944        1     0.987
#> # ℹ 2,910 more rows
#> # ℹ 1 more variable: season_adjust <dbl>
```

See
[`vignette("high-frequency", package = "fable.rjd3")`](https://aqlt.github.io/fable.rjd3/articles/high-frequency.md)
for more details.

### JDemetra+ workspaces

``` r

mb <- import_jws("path/to/workspace.xml")   # keys: `sap` and `series`
export_jws(mb, "path/to/new_workspace.xml")
```
