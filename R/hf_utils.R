# ==============================================================================
# Utilities for the high-frequency models (rjd3highfreq)
#
# The functions of rjd3highfreq work on plain numeric vectors: the time index is
# handled here (default periodicities, dates of the observations for the
# holidays, future and past dates for the forecasts).
# ==============================================================================

#' @keywords internal
#' @noRd
hf_check_pkg <- function() {
    if (!requireNamespace("rjd3highfreq", quietly = TRUE)) {
        abort("The package {rjd3highfreq} is required for the high-frequency models.")
    }
    invisible(TRUE)
}

# Information on the index of a tsibble:
# - `step_days`: interval between two observations, in days (NA if unknown);
# - `obs_per_day`: number of observations per day (NULL if the series is not
#   daily or infra-daily);
# - `default_period`: default periodicities;
# - `dates`: date (Date) of each observation (NULL if not daily/infra-daily).
#' @keywords internal
#' @noRd
hf_index_info <- function(.data) {
    if (length(tsibble::measured_vars(.data)) > 1) {
        abort("Seasonal adjustment only applies to a single (univariate) series.")
    }
    if (tsibble::has_gaps(.data)$.gaps) {
        abort("The series has implicit gaps: fill them first (see `tsibble::fill_gaps()`).")
    }
    idx <- .data[[tsibble::index_var(.data)]]
    if (length(idx) < 2L) {
        abort("The series must have at least two observations.")
    }
    step_days <- NA_real_
    dates <- NULL
    default_period <- NULL
    obs_per_day <- NULL

    if (inherits(idx, "yearmonth")) {
        default_period <- 12
    } else if (inherits(idx, "yearquarter")) {
        default_period <- 4
    } else if (inherits(idx, c("Date", "yearweek"))) {
        d <- as.Date(idx)
        step_days <- unique(diff(as.numeric(d)))
    } else if (inherits(idx, "POSIXt")) {
        step_days <- unique(diff(as.numeric(idx))) / 86400
        d <- as.Date(format(idx, "%Y-%m-%d"))
    }
    if (length(step_days) != 1L) {
        abort("The series must be regular: the interval between observations must be constant.")
    }
    if (!is.na(step_days)) {
        if (step_days <= 1) {
            obs_per_day <- round(1 / step_days)
            if (abs(obs_per_day * step_days - 1) > 1e-8) {
                abort("With infra-daily data, a day must contain an integer number of observations.")
            }
            dates <- d
            default_period <- if (obs_per_day == 1) {
                c(7, 365.25)
            } else {
                # the annual periodicity is not used by default with infra-daily data:
                # it is costly to estimate and rarely relevant on a few years
                obs_per_day * c(1, 7)
            }
        } else if (step_days == 7) {
            default_period <- 365.25 / 7
        }
    }
    list(
        index = idx,
        step_days = step_days,
        obs_per_day = obs_per_day,
        default_period = default_period,
        dates = dates
    )
}

# Names of the seasonal components: "seasonal" with a single periodicity,
# "seasonal_day", "seasonal_week", "seasonal_year" (or "seasonal_<period>")
# otherwise.
#' @keywords internal
#' @noRd
hf_seasonal_names <- function(period, obs_per_day = NULL) {
    if (length(period) == 1L) {
        return("seasonal")
    }
    lab <- vapply(
        period,
        function(p) {
            if (!is.null(obs_per_day)) {
                r <- p / obs_per_day
                if (isTRUE(all.equal(r, 1))) return("day")
                if (isTRUE(all.equal(r, 7))) return("week")
                if (r >= 365 && r <= 366) return("year")
            }
            hf_fmt(p)
        },
        character(1)
    )
    make.unique(paste0("seasonal_", lab), sep = "_")
}

# Names of the holidays of a national calendar (one per day of the calendar).
#' @keywords internal
#' @noRd
hf_holiday_names <- function(calendar) {
    nm <- vapply(
        calendar$days,
        function(x) {
            if (inherits(x, "JD3_SPECIALDAY")) {
                if (!is.null(x$offset) && x$offset != 0) {
                    sprintf("%s%+d", x$event, as.integer(x$offset))
                } else {
                    x$event
                }
            } else if (inherits(x, "JD3_FIXEDDAY")) {
                sprintf("%02d-%02d", as.integer(x$month), as.integer(x$day))
            } else if (inherits(x, "JD3_EASTERDAY")) {
                sprintf("EASTER%+d", as.integer(x$offset))
            } else if (inherits(x, "JD3_SINGLEDAY")) {
                as.character(x$date)
            } else if (inherits(x, "JD3_FIXEDWEEKDAY")) {
                sprintf("%02d-W%d-D%d", as.integer(x$month), as.integer(x$week), as.integer(x$dayofweek))
            } else {
                "holiday"
            }
        },
        character(1)
    )
    make.unique(nm, sep = "_")
}

# rjd3toolkit::holidays() does not return the columns in the order of the days of
# the calendar (fixed days come first). The position of each column is found by
# comparison with the regressors of each day alone (with type = "All", that
# does not depend on the other days). Unmatched columns (e.g. holidays that do
# not occur in the span) keep the order of the calendar.
#' @keywords internal
#' @noRd
hf_holidays_order <- function(calendar, start, length) {
    nd <- length(calendar$days)
    full <- rjd3toolkit::holidays(calendar, start, length, nonworking = integer(), type = "All")
    singles <- lapply(calendar$days, function(d) {
        cal <- rjd3toolkit::national_calendar(list(d))
        as.numeric(rjd3toolkit::holidays(cal, start, length, nonworking = integer(), type = "All")[, 1])
    })
    ord <- rep(NA_integer_, nd)
    for (j in seq_len(ncol(full))) {
        for (k in setdiff(seq_len(nd), ord)) {
            if (any(singles[[k]] != 0) && all(as.numeric(full[, j]) == singles[[k]])) {
                ord[j] <- k
                break
            }
        }
    }
    ord[is.na(ord)] <- setdiff(seq_len(nd), ord)
    ord
}

# Holidays regressors (rjd3toolkit::holidays()) for the given dates (one row per
# observation: with infra-daily data, all the observations of a day share the
# same value).
#' @keywords internal
#' @noRd
hf_holidays_matrix <- function(spec, dates) {
    if (is.null(dates)) {
        abort("`holidays()` can only be used with daily or infra-daily series.")
    }
    days <- seq(min(dates), max(dates), by = "day")
    args <- list(
        calendar = spec$calendar,
        start = format(days[1]),
        length = length(days),
        type = spec$type,
        single = spec$single
    )
    if (!is.null(spec$nonworking)) {
        args$nonworking <- spec$nonworking
    }
    X <- do.call(rjd3toolkit::holidays, args)
    X <- X[match(dates, days), , drop = FALSE]
    rownames(X) <- NULL
    colnames(X) <- if (isTRUE(spec$single)) {
        "holidays"
    } else {
        ord <- hf_holidays_order(spec$calendar, start = args$start, length = args$length)
        hf_holiday_names(spec$calendar)[ord]
    }
    if (!is.null(spec$prefix)) {
        colnames(X) <- paste0(spec$prefix, colnames(X))
    }
    X
}

# Dates of the observations of an index (for the holidays), or NULL.
#' @keywords internal
#' @noRd
hf_dates <- function(idx) {
    if (inherits(idx, c("Date", "yearweek"))) {
        as.Date(idx)
    } else if (inherits(idx, "POSIXt")) {
        as.Date(format(idx, "%Y-%m-%d"))
    } else {
        NULL
    }
}

# The `h` dates preceding the first observation.
#' @keywords internal
#' @noRd
hf_past_index <- function(idx, h) {
    step <- idx[2] - idx[1]
    idx[1] - rev(seq_len(h)) * step
}

# Log/level choice with rjd3highfreq::loglevel() (TRUE: log transformation).
#' @keywords internal
#' @noRd
hf_auto_log <- function(y, period) {
    freq <- max(1, round(period[1]))
    res <- rjd3highfreq::loglevel(stats::ts(y, frequency = freq))
    unname(res[["AICc_log"]] < res[["AICc_level"]])
}

# Resolve a `log` / `multiplicative` argument: TRUE, FALSE or "auto".
#' @keywords internal
#' @noRd
hf_resolve_log <- function(x, y, period, arg) {
    if (is.character(x)) {
        if (!identical(tolower(x), "auto")) {
            abort(sprintf("`%s` must be TRUE, FALSE or \"auto\".", arg))
        }
        if (any(y <= 0, na.rm = TRUE)) {
            return(FALSE)
        }
        return(hf_auto_log(y, period))
    }
    if (!is.logical(x) || length(x) != 1L || is.na(x)) {
        abort(sprintf("`%s` must be TRUE, FALSE or \"auto\".", arg))
    }
    if (x && any(y <= 0, na.rm = TRUE)) {
        abort("A multiplicative decomposition requires a strictly positive series.")
    }
    x
}

# Periodicities as text, each one with its own digits (7, 365.25).
#' @keywords internal
#' @noRd
hf_fmt <- function(x) vapply(x, function(v) format(v, trim = TRUE), character(1))
