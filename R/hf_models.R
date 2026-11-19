# ==============================================================================
# High-frequency decomposition models (rjd3highfreq)
#
# Every model is fitted in two steps:
# 1. optional pre-adjustment with fractional_airline_estimation() (outliers,
#    holidays, user-defined regressors): the decomposition is then done on the
#    linearized series;
# 2. decomposition with one of the functions of rjd3highfreq.
#
# Everything is computed on the "transformed scale" `z` (log of the series for
# multiplicative decompositions, the series itself otherwise), where the
# components are additive: z = trend + seasonal(s) + irregular. The effects of
# the pre-adjustment are added back in components().
#
# Inconsistencies of rjd3highfreq (3.0.x) handled here:
# - multi_airline_decomposition() prefixes the components with "tsi_component."
#   when there are several periodicities (rjdverse/rjd3highfreq#74), and the
#   irregular may be missing (#46): it is then recomputed;
# - with `log = TRUE`, the airline decompositions return additive components in
#   level, whereas the STL/X-11 functions return multiplicative factors: the
#   airline decomposition is therefore always done on the log of the series
#   with `log = FALSE`;
# - `stde = TRUE` and `sn = TRUE` fail (#71): they are not used;
# - fractional_airline_estimation() returns no variable names when no outlier
#   is detected: the names are rebuilt here.
# ==============================================================================

#' @keywords internal
#' @noRd
.hf_methods <- list(
    AIRLINE_DECOMPOSITION = list(
        fun = "multi_airline_decomposition",
        label = "Airline",
        multi_period = TRUE,
        mode_arg = "log"
    ),
    MSTL = list(fun = "mstl", label = "MSTL", multi_period = TRUE, mode_arg = "multiplicative"),
    ISTL = list(fun = "istl", label = "ISTL", multi_period = TRUE, mode_arg = "multiplicative"),
    STLPLUS = list(fun = "stlplus", label = "STL+", multi_period = FALSE, mode_arg = "multiplicative"),
    X11PLUS = list(fun = "x11plus", label = "X-11+", multi_period = FALSE, mode_arg = "multiplicative")
)

# Arguments that are managed by fable.rjd3 and cannot be passed through `...`.
#' @keywords internal
#' @noRd
.hf_reserved_args <- c(
    "series",
    "period",
    "log",
    "multiplicative",
    "nfcasts",
    "nbcasts",
    "stde",
    "sn",
    "series_time"
)

# Run the decomposition on the transformed series `z`.
#' @keywords internal
#' @noRd
hf_run_decomposition <- function(name, z, period, log, dots, nfcasts = 0, nbcasts = 0) {
    m <- .hf_methods[[name]]
    f <- getExportedValue("rjd3highfreq", m$fun)
    if (name == "AIRLINE_DECOMPOSITION") {
        args <- list(series = z, period = period, log = FALSE, nfcasts = nfcasts, nbcasts = nbcasts)
    } else {
        args <- list(series = if (log) exp(z) else z, period = period, multiplicative = log)
    }
    do.call(f, c(args, dots))
}

# Components of the output of rjd3highfreq on the transformed scale.
#' @keywords internal
#' @noRd
hf_dec_components <- function(dec, period, log, factors) {
    nm <- sub("^tsi_component[.]", "", names(dec))
    names(dec) <- nm
    seas_cols <- grep("^s(-?[0-9.]+)?$", nm, value = TRUE)
    if (length(seas_cols) != length(period)) {
        abort(sprintf(
            "Unexpected output of rjd3highfreq: %d seasonal component(s) for %d periodicity(ies).",
            length(seas_cols),
            length(period)
        ))
    }
    tr <- function(x) if (factors && log) base::log(x) else x
    z <- tr(dec$series)
    trend <- tr(dec$t)
    seasonal <- lapply(seas_cols, function(s) tr(dec[[s]]))
    irregular <- if ("i" %in% nm) {
        tr(dec$i)
    } else {
        z - trend - Reduce(`+`, seasonal)
    }
    list(trend = trend, seasonal = seasonal, irregular = irregular)
}

# Generic training function
#' @keywords internal
#' @noRd
train_hf <- function(.data, specials, name, mode, ...) {
    hf_check_pkg()
    m <- .hf_methods[[name]]
    info <- hf_index_info(.data)
    resp <- tsibble::measured_vars(.data)
    y <- as.numeric(.data[[resp]])
    if (anyNA(y)) {
        abort("The series must not contain missing values.")
    }

    user_period <- length(specials$period) > 0L
    period <- if (user_period) specials$period[[length(specials$period)]] else info$default_period
    if (is.null(period)) {
        abort("The periodicities cannot be deduced from the index: use the special `period()`.")
    }
    if (!m$multi_period && length(period) > 1L) {
        if (user_period) {
            abort(sprintf("%s() only handles one periodicity.", name))
        }
        period <- min(period)
    }

    dots <- list(...)
    bad <- intersect(names(dots), .hf_reserved_args)
    if (length(bad)) {
        warning(sprintf("Arguments ignored: %s.", paste(bad, collapse = ", ")))
        dots[bad] <- NULL
    }

    log <- hf_resolve_log(mode, y, period, m$mode_arg)
    pre <- hf_preadjust(y, period, log, specials, info$dates)
    z <- if (!is.null(pre)) pre$linearized else if (log) base::log(y) else y

    dec <- hf_run_decomposition(name, z, period, log, dots)
    comps <- hf_dec_components(
        dec$decomposition,
        period = period,
        log = log,
        factors = name != "AIRLINE_DECOMPOSITION"
    )

    structure(
        list(
            data = .data,
            resp = resp,
            y = y,
            z = z,
            period = period,
            log = log,
            name = name,
            method = m$label,
            dots = dots,
            pre = pre,
            dec = dec,
            components = comps,
            obs_per_day = info$obs_per_day,
            cache = new.env(parent = emptyenv())
        ),
        class = c(name, "hf_model")
    )
}

#' Airline-based decomposition of high-frequency series
#'
#' Defines a decomposition of a high-frequency series (daily, hourly...) based
#' on an extended (fractional) airline model, to be used inside
#' [fabletools::model()]. It is estimated with
#' [rjd3highfreq::multi_airline_decomposition()] (which handles one or
#' several, possibly non-integer, periodicities).
#'
#' The series can be pre-adjusted (outliers, holidays, user-defined regressors)
#' with [rjd3highfreq::fractional_airline_estimation()]: see [hf_specials].
#'
#' @param formula Model formula: the name of the variable to decompose (`y`),
#'   or `y ~ specials` (see [hf_specials]).
#' @param log Multiplicative (`TRUE`) or additive (`FALSE`) decomposition. With
#'   `"auto"`, the choice is made with [rjd3highfreq::loglevel()].
#' @param ... Other arguments passed to
#'   [rjd3highfreq::multi_airline_decomposition()] (e.g. `ndiff`, `ar`, `eps`,
#'   `deps`).
#'
#' @return A model definition that can be passed to [fabletools::model()]. Once
#'   fitted, the mable column contains a `hf_model` object. Use
#'   [components()][hf_model_methods] to get the decomposition as a `dable`.
#'
#' @details
#' Contrary to [MSTL()], [ISTL()], [STLPLUS()] and [X11PLUS()], this model can
#' be used to forecast and backcast the series (see
#' [forecast()][hf_model_methods]).
#'
#' With `log = TRUE`, the decomposition is done on the log of the series and
#' the components are exponentiated, so that `y = trend * seasonal * irregular`
#' (`rjd3highfreq::multi_airline_decomposition(log = TRUE)` returns additive
#' components in level).
#'
#' @seealso [MSTL()], [hf_specials], [hf_model_methods]
#'
#' @examplesIf rjd3jars::check_java_version(silent = TRUE) && requireNamespace("rjd3highfreq", quietly = TRUE)
#' births <- tsibble::as_tsibble(
#'   tail(rjd3toolkit::Births, 365 * 4),
#'   index = date
#' )
#'
#' # Daily series: the default periodicities are 7 and 365.25. Only the weekly
#' # one is used in these examples, which is much faster (see the vignette
#' # "high-frequency" for the annual periodicity).
#' mb <- model(births, airline = AIRLINE_DECOMPOSITION(births ~ period(7), log = TRUE))
#' components(mb)
#'
#' # Pre-adjustment: outliers and French holidays
#' cal <- rjd3toolkit::national_calendar(list(
#'   rjd3toolkit::special_day("NEWYEAR"),
#'   rjd3toolkit::special_day("EASTERMONDAY"),
#'   rjd3toolkit::special_day("MAYDAY"),
#'   rjd3toolkit::fixed_day(7, 14),
#'   rjd3toolkit::special_day("CHRISTMAS")
#' ))
#' mb <- model(
#'   births,
#'   airline = AIRLINE_DECOMPOSITION(
#'     births ~ period(7) + preadjust() + holidays(cal),
#'     log = TRUE
#'   )
#' )
#' tidy(mb)
#' forecast(mb, h = 14)
#' @export
AIRLINE_DECOMPOSITION <- function(formula, log = FALSE, ...) {
    mod <- new_model_class(
        "AIRLINE_DECOMPOSITION",
        train = train_airline_decomposition,
        specials = specials_hf
    )
    new_model_definition(mod, {{ formula }}, log = log, ...)
}
#' @keywords internal
#' @noRd
train_airline_decomposition <- function(.data, specials, log = FALSE, ...) {
    train_hf(.data, specials, name = "AIRLINE_DECOMPOSITION", mode = log, ...)
}

#' STL and X-11 decompositions of high-frequency series
#'
#' Define decompositions of high-frequency series (daily, hourly...) to be used
#' inside [fabletools::model()]:
#' * `MSTL()`: multiple STL ([rjd3highfreq::mstl()]);
#' * `ISTL()`: iterative STL ([rjd3highfreq::istl()]);
#' * `STLPLUS()`: STL with one periodicity ([rjd3highfreq::stlplus()]);
#' * `X11PLUS()`: extended X-11 with one periodicity
#'   ([rjd3highfreq::x11plus()]).
#'
#' The series can be pre-adjusted (outliers, holidays, user-defined regressors)
#' with [rjd3highfreq::fractional_airline_estimation()]: see [hf_specials].
#' With `multiplicative = TRUE`, the pre-adjustment is done on the log of the
#' series.
#'
#' These models have no forecasting method: use [fabletools::decomposition_model()]
#' to forecast the components separately, or [AIRLINE_DECOMPOSITION()].
#'
#' @inheritParams AIRLINE_DECOMPOSITION
#' @param multiplicative Multiplicative (`TRUE`, default) or additive
#'   (`FALSE`) decomposition. With `"auto"`, the choice is made with
#'   [rjd3highfreq::loglevel()].
#' @param ... Other arguments passed to the function of \pkg{rjd3highfreq}
#'   (e.g. `swindow`, `twindow`, `robust` for `MSTL()`; `trend_horizon`,
#'   `seas_s0`, `seas_s1` for `X11PLUS()`).
#'
#' @return A model definition that can be passed to [fabletools::model()]. Once
#'   fitted, the mable column contains a `hf_model` object. Use
#'   [components()][hf_model_methods] to get the decomposition as a `dable`.
#'
#' @seealso [AIRLINE_DECOMPOSITION()], [hf_specials], [hf_model_methods]
#'
#' @examplesIf rjd3jars::check_java_version(silent = TRUE) && requireNamespace("rjd3highfreq", quietly = TRUE)
#' births <- tsibble::as_tsibble(
#'   tail(rjd3toolkit::Births, 365 * 4),
#'   index = date
#' )
#' mb <- model(
#'   births,
#'   mstl = MSTL(births),
#'   x11 = X11PLUS(births ~ period(7))
#' )
#' components(mb)
#'
#' # Pre-adjustment of the outliers before the decomposition (weekly
#' # periodicity only, to keep the example fast)
#' mb <- model(
#'   births,
#'   mstl = MSTL(births ~ period(7) + preadjust(outliers = c("ao", "ls")))
#' )
#' outliers(mb)
#' @name hf_stl_x11
NULL

#' @rdname hf_stl_x11
#' @export
MSTL <- function(formula, multiplicative = TRUE, ...) {
    mod <- new_model_class("MSTL", train = train_mstl, specials = specials_hf)
    new_model_definition(mod, {{ formula }}, multiplicative = multiplicative, ...)
}
#' @keywords internal
#' @noRd
train_mstl <- function(.data, specials, multiplicative = TRUE, ...) {
    train_hf(.data, specials, name = "MSTL", mode = multiplicative, ...)
}

#' @rdname hf_stl_x11
#' @export
ISTL <- function(formula, multiplicative = TRUE, ...) {
    mod <- new_model_class("ISTL", train = train_istl, specials = specials_hf)
    new_model_definition(mod, {{ formula }}, multiplicative = multiplicative, ...)
}
#' @keywords internal
#' @noRd
train_istl <- function(.data, specials, multiplicative = TRUE, ...) {
    train_hf(.data, specials, name = "ISTL", mode = multiplicative, ...)
}

#' @rdname hf_stl_x11
#' @export
STLPLUS <- function(formula, multiplicative = TRUE, ...) {
    mod <- new_model_class("STLPLUS", train = train_stlplus, specials = specials_hf)
    new_model_definition(mod, {{ formula }}, multiplicative = multiplicative, ...)
}
#' @keywords internal
#' @noRd
train_stlplus <- function(.data, specials, multiplicative = TRUE, ...) {
    train_hf(.data, specials, name = "STLPLUS", mode = multiplicative, ...)
}

#' @rdname hf_stl_x11
#' @export
X11PLUS <- function(formula, multiplicative = TRUE, ...) {
    mod <- new_model_class("X11PLUS", train = train_x11plus, specials = specials_hf)
    new_model_definition(mod, {{ formula }}, multiplicative = multiplicative, ...)
}
#' @keywords internal
#' @noRd
train_x11plus <- function(.data, specials, multiplicative = TRUE, ...) {
    train_hf(.data, specials, name = "X11PLUS", mode = multiplicative, ...)
}
