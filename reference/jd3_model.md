# Extract the model object from a fitted mable cell

Returns the model object stored in a fitted model. It is mostly useful
for programming;
[`jd3_indicator()`](https://aqlt.github.io/fable.rjd3/reference/jd3_indicator.md)
and
[`jd3_dictionary()`](https://aqlt.github.io/fable.rjd3/reference/jd3_dictionary.md)
call it internally.

## Usage

``` r
jd3_model(x)
```

## Arguments

- x:

  A `mdl_ts` (e.g. `mb$x13[[1]]`), a `jd3_model` or a `hf_model`.

## Value

For [`X13()`](https://aqlt.github.io/fable.rjd3/reference/X13.md),
[`TRAMOSEATS()`](https://aqlt.github.io/fable.rjd3/reference/TRAMOSEATS.md),
[`REGARIMA()`](https://aqlt.github.io/fable.rjd3/reference/REGARIMA.md)
and [`TRAMO()`](https://aqlt.github.io/fable.rjd3/reference/TRAMO.md), a
`jd3_model` object: a list holding the data (a tsibble), the series
(`ts`), the final specification (`spec`), the reference specification
(`ref_spec`), the modelling context, the engine, the name of the
response and a cache for the Java result.

For the high-frequency models
([`AIRLINE_DECOMPOSITION()`](https://aqlt.github.io/fable.rjd3/reference/AIRLINE_DECOMPOSITION.md),
[`MSTL()`](https://aqlt.github.io/fable.rjd3/reference/hf_stl_x11.md)...),
a `hf_model` object: a list holding the data, the series, the
periodicities, the transformation, the outputs of rjd3highfreq (`dec`
for the decomposition and, with a pre-adjustment, `pre$est` for
[`rjd3highfreq::fractional_airline_estimation()`](https://rjdverse.github.io/rjd3highfreq/reference/fractional_airline_estimation.html))
and the components.

## Examples

``` r
mb <- model(tsibble::as_tsibble(AirPassengers), x13 = X13(value))
m <- jd3_model(mb$x13[[1]])
class(m)
#> [1] "X13"          "jd3_model"    "jd3_sa_model"
```
