# ==============================================================================
# Methods of some rjd3toolkit generics for tsibbles
#
# The `data.frame` methods of rjd3toolkit loop on `s[, i]`, which is still a
# tibble for a tsibble (infinite recursion), and would ignore the index (the
# series would be treated as annual). These methods convert each measured
# variable of each series (key) to a `ts` with the frequency of the index,
# apply the rjd3toolkit function and put the result back in the tsibble.
# ==============================================================================

#' Time series utilities of rjd3toolkit for tsibbles
#'
#' Methods of [rjd3toolkit::ts_adjust()], [rjd3toolkit::ts_interpolate()] and
#' [rjd3toolkit::differences()] for tsibbles. Each numeric measured variable of
#' each series (one per key) is converted to a `ts`, with the frequency deduced
#' from the index, and transformed with the function of \pkg{rjd3toolkit}. To
#' transform only some variables, select them first (e.g. with
#' `dplyr::select()`).
#'
#' These generics are re-exported, so that `library(fable.rjd3)` is enough to
#' use them.
#'
#' As for [X13()], the index must be of class `yearmonth` or `yearquarter`, with
#' an interval dividing a year, and the series must have no implicit gaps (see
#' [tsibble::fill_gaps()] to make the missing values explicit before
#' `ts_interpolate()`).
#'
#' @param s,data A tsibble.
#' @param method For `ts_adjust()`: `"LeapYear"` (correction of the leap year
#'   effect, the default) or `"LengthOfPeriod"` (correction of the length of
#'   the period). For `ts_interpolate()`: `"airline"` (interpolation with an
#'   airline model, the default) or `"average"`.
#' @param reverse For `ts_adjust()`: if `TRUE`, the inverse correction is
#'   applied.
#' @param lags,mean For `differences()`: lags of the differences and mean
#'   correction (see [rjd3toolkit::differences()]).
#'
#' @return A tsibble with the same rows, in which the numeric measured
#'   variables are transformed. For `differences()`, the first `sum(lags)` observations of
#'   each series are missing (as with [tsibble::difference()]).
#'
#' @examplesIf rjd3jars::check_java_version(silent = TRUE)
#' air <- as_tsibble(AirPassengers)
#'
#' # Leap year correction
#' ts_adjust(air)
#'
#' # Interpolation of missing values
#' air_na <- air
#' air_na$value[c(5, 50)] <- NA
#' ts_interpolate(air_na)
#'
#' # Regular and seasonal differences
#' differences(air, lags = c(1, 12))
#'
#' # Several series
#' air_tbl <- tibble::as_tibble(air)
#' two <- dplyr::bind_rows(
#'   dplyr::mutate(air_tbl, id = "a"),
#'   dplyr::mutate(air_tbl, id = "b", value = value * 2)
#' )
#' two <- as_tsibble(two, key = id, index = index)
#' ts_adjust(two)
#' @name toolkit_tsibble
NULL

# Apply `fun` (ts -> ts) to the variables `vars` of each series of `.data`.
# `fun` may return a shorter series: the result is matched on the dates.
#' @keywords internal
#' @noRd
jd3_ts_apply <- function(x_tbl, fun, vars = NULL) {
    if (!tsibble::is_tsibble(x_tbl)) {
        abort("The data must be a tsibble.")
    }
    idx_var <- tsibble::index_var(x_tbl)
    measures <- tsibble::measured_vars(x_tbl)
    if (is.null(vars)) {
        vars <- measures[vapply(measures, function(v) is.numeric(x_tbl[[v]]), logical(1))]
    } else {
        bad <- setdiff(vars, measures)
        if (length(bad)) {
            abort(sprintf("Unknown measured variable(s): %s.", paste(bad, collapse = ", ")))
        }
        not_num <- vars[!vapply(vars, function(v) is.numeric(x_tbl[[v]]), logical(1))]
        if (length(not_num)) {
            abort(sprintf("Variable(s) not numeric: %s.", paste(not_num, collapse = ", ")))
        }
    }
    if (length(vars) == 0L) {
        abort("No numeric variable to transform.")
    }
    rows <- tsibble::key_rows(x_tbl)
    out <- x_tbl
    for (v in vars) {
        new <- as.numeric(x_tbl[[v]])
        for (r in rows) {
            sub <- tsibble::as_tsibble(
                tibble::tibble(
                    !!idx_var := x_tbl[[idx_var]][r],
                    !!v := x_tbl[[v]][r]
                ),
                index = !!sym(idx_var)
            )
            if (tsibble::has_gaps(sub)$.gaps) {
                abort("The series has implicit gaps: fill them first (see `tsibble::fill_gaps()`).")
            }
            res <- fun(tsibble_to_ts(sub)$ts)
            res <- ts_to_tbl(res)
            pos <- match(as.Date(sub[[idx_var]]), as.Date(res$index))
            new[r] <- res$value[pos]
        }
        out[[v]] <- new
    }
    out
}

#' @rdname toolkit_tsibble
#' @exportS3Method rjd3toolkit::ts_adjust
ts_adjust.tbl_ts <- function(s, method = c("LeapYear", "LengthOfPeriod"), reverse = FALSE) {
    method <- match.arg(method)
    jd3_ts_apply(s, function(x) {
        rjd3toolkit::ts_adjust(x, method = method, reverse = reverse)
    })
}

#' @rdname toolkit_tsibble
#' @exportS3Method rjd3toolkit::ts_interpolate
ts_interpolate.tbl_ts <- function(s, method = c("airline", "average")) {
    method <- match.arg(method)
    jd3_ts_apply(s, function(x) {
        rjd3toolkit::ts_interpolate(x, method = method)
    })
}

#' @rdname toolkit_tsibble
#' @exportS3Method rjd3toolkit::differences
differences.tbl_ts <- function(data, lags = 1, mean = TRUE) {
    jd3_ts_apply(data, function(x) {
        rjd3toolkit::differences(x, lags = lags, mean = mean)
    })
}
