#' Specials of the high-frequency models
#'
#' Specials used on the right-hand side of the formula of
#' [AIRLINE_DECOMPOSITION()], [MSTL()], [ISTL()], [STLPLUS()] and [X11PLUS()],
#' e.g. `MSTL(y ~ period(7, 365.25) + preadjust() + holidays(cal))`.
#'
#' @section Specials:
#' * `period(...)`: periodicities of the series (numeric values, possibly
#'   non-integer such as `365.25`). By default they are deduced from the index
#'   of the tsibble: `c(7, 365.25)` for daily series, `k * c(1, 7)` for
#'   series with `k` observations per day (daily and weekly periodicities, e.g.
#'   `c(48, 336)` for half-hourly series: the annual periodicity, `k * 365.25`,
#'   must be added explicitly with `period()`), `365.25 / 7` for weekly series. [STLPLUS()] and [X11PLUS()] only
#'   handle one periodicity: by default the smallest one is used.
#' * `preadjust(outliers = c("ao", "ls", "wo"), critical_value = 6, ...)`:
#'   pre-adjustment of the series with
#'   [rjd3highfreq::fractional_airline_estimation()] (outlier detection and
#'   estimation of the regression effects). The other arguments (`ndiff`, `ar`,
#'   `mean`, `precision`, `deps`, `approximate_hessian`) are passed to this
#'   function. Use `outliers = NULL` to disable the outlier detection.
#' * `holidays(calendar, type = "Skip", nonworking = NULL, single = FALSE)`:
#'   holidays regressors of a national calendar created with
#'   [rjd3toolkit::national_calendar()], computed with
#'   [rjd3toolkit::holidays()] (daily or infra-daily series only). Several
#'   `holidays()` can be used.
#' * `xreg(..., regeffect = "Irregular")`: user-defined regressors taken from
#'   the columns of the tsibble. `regeffect` is the component to which the
#'   estimated effect is allocated: `"Irregular"`, `"Trend"` or `"Calendar"`.
#'   Variables written directly in the formula (`y ~ var`) are handled by
#'   `xreg()`.
#'
#' As soon as `preadjust()`, `holidays()` or `xreg()` is used, the series is
#' first linearized with [rjd3highfreq::fractional_airline_estimation()] (with
#' the periodicities and the transformation of the model) and the
#' decomposition is done on the linearized series. Without `preadjust()`, no
#' outlier is searched for.
#'
#' @section Allocation of the regression effects:
#' The effects removed by the pre-adjustment are put back in the components,
#' following the JDemetra+ conventions:
#' * level shifts (LS) are added to the trend;
#' * additive outliers (AO) and switch outliers (WO) are added to the irregular;
#' * holidays (and `xreg(regeffect = "Calendar")`) are put in a separate
#'   `calendar` component, which is removed from the seasonally adjusted series;
#' * the other user-defined regressors are allocated according to `regeffect`.
#'
#' @name hf_specials
#' @seealso [AIRLINE_DECOMPOSITION()], [MSTL()]
NULL

#' @keywords internal
#' @noRd
.hf_regeffects <- c("Irregular", "Trend", "Calendar")

#' @keywords internal
#' @noRd
specials_hf <- fabletools::new_specials(
    period = function(...) {
        p <- as.numeric(c(...))
        if (length(p) == 0L || anyNA(p) || any(p <= 1)) {
            abort("`period()` must contain numeric periodicities greater than 1.")
        }
        p
    },
    preadjust = function(outliers = c("ao", "ls", "wo"), critical_value = 6, ...) {
        if (!is.null(outliers)) {
            outliers <- tolower(outliers)
            bad <- setdiff(outliers, c("ao", "ls", "wo"))
            if (length(bad)) {
                abort(sprintf("Unknown outlier type(s): %s. Use \"ao\", \"ls\" or \"wo\".", paste(bad, collapse = ", ")))
            }
        }
        list(outliers = outliers, critical_value = critical_value, ...)
    },
    holidays = function(calendar, type = "Skip", nonworking = NULL, single = FALSE) {
        if (!inherits(calendar, "JD3_CALENDAR")) {
            abort("`calendar` must be a national calendar created with `rjd3toolkit::national_calendar()`.")
        }
        list(calendar = calendar, type = type, nonworking = nonworking, single = single)
    },
    xreg = function(..., regeffect = "Irregular") {
        matched <- .hf_regeffects[tolower(regeffect)[1] == tolower(.hf_regeffects)]
        if (length(matched) == 0L) {
            abort(sprintf(
                "Argument `regeffect` invalid. Accepted values: %s.",
                paste(.hf_regeffects, collapse = ", ")
            ))
        }
        ex <- enexprs(...)
        val <- list(...)
        nm <- names(ex)
        if (is.null(nm)) {
            nm <- rep("", length(ex))
        }
        lab <- vapply(ex, as_label, character(1))
        nm <- make.names(ifelse(nm == "", lab, nm))
        list(vars = setNames(val, nm), regeffect = matched)
    }
)

# Regression variables (holidays and xreg) as a matrix, with the effect of each
# column. `specials` are evaluated on the data (training) or on `new_data`
# (forecasts); `dates` are the dates of the observations.
#' @keywords internal
#' @noRd
hf_build_xreg <- function(specials, dates, n) {
    blocks <- list()
    effects <- character()
    nhol <- length(specials$holidays)
    for (i in seq_len(nhol)) {
        spec <- specials$holidays[[i]]
        if (nhol > 1L) {
            spec$prefix <- sprintf("cal%d_", i)
        }
        X <- hf_holidays_matrix(spec, dates)
        blocks <- c(blocks, list(X))
        effects <- c(effects, rep("Calendar", ncol(X)))
    }
    for (x in specials$xreg) {
        if (length(x$vars) == 0L) {
            next
        }
        X <- do.call(cbind, lapply(x$vars, function(v) {
            v <- as.numeric(v)
            if (length(v) == 1L) rep(v, n) else v
        }))
        colnames(X) <- names(x$vars)
        blocks <- c(blocks, list(X))
        effects <- c(effects, rep(x$regeffect, ncol(X)))
    }
    if (length(blocks) == 0L) {
        return(NULL)
    }
    X <- do.call(cbind, blocks)
    if (nrow(X) != n) {
        abort("The regressors must have the same length as the series.")
    }
    if (anyNA(X)) {
        abort("The regressors must not contain missing values.")
    }
    colnames(X) <- make.unique(colnames(X), sep = "_")
    list(X = X, effects = effects)
}

# Pre-adjustment with fractional_airline_estimation(). Returns NULL when there is
# nothing to do. The effects are on the transformed scale (log if `log`).
#' @keywords internal
#' @noRd
hf_preadjust <- function(y, period, log, specials, dates) {
    has_pre <- length(specials$preadjust) > 0L
    reg <- hf_build_xreg(specials, dates, length(y))
    if (!has_pre && is.null(reg)) {
        return(NULL)
    }
    args <- if (has_pre) specials$preadjust[[length(specials$preadjust)]] else list(outliers = NULL)
    forbidden <- c("series", "period", "xreg", "log", "nfcasts", "series_time")
    if (any(names(args) %in% forbidden)) {
        warning(sprintf(
            "Arguments ignored in `preadjust()`: %s.",
            paste(intersect(names(args), forbidden), collapse = ", ")
        ))
        args[forbidden] <- NULL
    }
    est <- do.call(
        rjd3highfreq::fractional_airline_estimation,
        c(
            list(
                series = y,
                period = period,
                xreg = if (is.null(reg)) NULL else unname(reg$X),
                log = log
            ),
            args
        )
    )

    k <- if (is.null(reg)) 0L else ncol(reg$X)
    b <- as.numeric(est$model$b)
    bcov <- est$model$bcov
    xr <- est$model$xreg
    n <- length(y)
    nout <- length(b) - k
    eff <- list(
        trend = rep(0, n),
        irregular = rep(0, n),
        calendar = rep(0, n)
    )
    # Regression variables
    if (k > 0L) {
        for (j in seq_len(k)) {
            comp <- tolower(reg$effects[j])
            eff[[comp]] <- eff[[comp]] + reg$X[, j] * b[j]
        }
    }
    # Outliers: names "AO.<position>" (position in the series, 1-based)
    out <- tibble::tibble(
        term = character(),
        type = character(),
        position = integer(),
        column = integer()
    )
    if (nout > 0L) {
        lab <- unlist(est$model$variables)[k + seq_len(nout)]
        type <- toupper(substr(lab, 1, 2))
        pos <- as.integer(sub("^[A-Za-z]+[.]", "", lab))
        out <- tibble::tibble(
            term = sprintf("%s (%s)", type, format(dates_or_index(dates, pos))),
            type = type,
            position = pos,
            column = k + seq_len(nout)
        )
        for (j in seq_len(nout)) {
            col <- k + j
            comp <- if (type[j] == "LS") "trend" else "irregular"
            eff[[comp]] <- eff[[comp]] + xr[seq_len(n), col] * b[col]
        }
    }
    names_b <- c(if (k > 0L) colnames(reg$X), out$term)
    list(
        est = est,
        args = args,
        k = k,
        reg_names = if (k > 0L) colnames(reg$X) else character(),
        reg_effects = if (k > 0L) reg$effects else character(),
        has_holidays = length(specials$holidays) > 0L,
        has_xreg = any(lengths(lapply(specials$xreg, `[[`, "vars")) > 0L),
        holidays = specials$holidays,
        b = setNames(b, names_b),
        bcov = bcov,
        outliers = out,
        xreg_outliers = if (nout > 0L) xr[seq_len(n), k + seq_len(nout), drop = FALSE] else NULL,
        linearized = as.numeric(est$decomposition$linearized)[seq_len(n)],
        effects = eff
    )
}

#' @keywords internal
#' @noRd
dates_or_index <- function(dates, pos) {
    if (is.null(dates)) pos else dates[pos]
}

# Regression effects (transformed scale) out of the sample: `h` periods after
# the end (`future = TRUE`) or before the start of the series. `specials`: the
# specials evaluated on `new_data` (only needed for the user regressors).
#' @keywords internal
#' @noRd
hf_out_of_sample_effects <- function(object, h, dates, specials = NULL, future = TRUE) {
    pre <- object$pre
    if (is.null(pre)) {
        return(rep(0, h))
    }
    eff <- rep(0, h)
    if (pre$k > 0L) {
        if (pre$has_xreg) {
            if (!future) {
                abort("Backcasts are not available with user-defined regressors (`xreg()`).")
            }
            if (is.null(specials)) {
                abort("The values of the regressors are needed in `new_data`.")
            }
        } else {
            specials <- list()
        }
        specials$holidays <- pre$holidays
        specials$preadjust <- NULL
        reg <- hf_build_xreg(specials, dates, h)
        eff <- eff + as.numeric(reg$X %*% pre$b[seq_len(pre$k)])
    }
    # Outliers: level shifts are extended with their last (or first) value,
    # additive and switch outliers are null outside the sample.
    out <- pre$outliers
    for (j in seq_len(nrow(out))) {
        if (out$type[j] == "LS") {
            x <- pre$xreg_outliers[, j]
            val <- if (future) x[length(x)] else x[1]
            eff <- eff + val * pre$b[out$column[j]]
        }
    }
    eff
}
