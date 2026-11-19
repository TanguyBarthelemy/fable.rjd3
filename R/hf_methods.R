#' Methods for fitted high-frequency models
#'
#' Standard `fabletools` / `generics` verbs for models fitted with
#' [AIRLINE_DECOMPOSITION()], [MSTL()], [ISTL()], [STLPLUS()] and [X11PLUS()].
#' They can be applied directly on a mable.
#'
#' @param object,x A `hf_model` (usually accessed through a mable).
#' @param new_data A tsibble with the future dates (and the values of the
#'   user-defined regressors, if any).
#' @param specials Specials evaluated on `new_data` (passed by
#'   \pkg{fabletools}).
#' @param type Type of residuals: `"innovation"` (residuals of the airline
#'   model, on the transformed scale) or `"response"` (`y - fitted`).
#' @param h Number of periods to backcast.
#' @param ... Unused.
#'
#' @return
#' * `components()`: a `dable` with the response and the columns `trend`, one
#'   seasonal column per periodicity (`seasonal`, or `seasonal_week`,
#'   `seasonal_year`...), `calendar` (when holidays or calendar regressors are
#'   used), `irregular` and `season_adjust`. The effects of the
#'   pre-adjustment are allocated as described in [hf_specials].
#' * `forecast()` and `backcast()` (only for [AIRLINE_DECOMPOSITION()]): point
#'   forecasts as degenerate distributions (\pkg{rjd3highfreq} does not provide
#'   their standard errors yet). The forecasts of the linearized series given
#'   by the airline model are combined with the regression effects (holidays,
#'   user-defined regressors from `new_data`, level shifts).
#' * `fitted()`, `residuals()`: from the airline model (the pre-adjustment
#'   model, or the airline model of [AIRLINE_DECOMPOSITION()]); missing values
#'   for the STL/X-11 models without pre-adjustment.
#' * `tidy()`: the parameters of the airline model and the regression
#'   coefficients, with their standard errors.
#' * `glance()`: a one-row tibble with the likelihood statistics.
#' * `outliers()`: the rows of the data with an outlier detected by the
#'   pre-adjustment.
#' * `report()`: invisibly, the model.
#'
#' @examplesIf rjd3jars::check_java_version(silent = TRUE) && requireNamespace("rjd3highfreq", quietly = TRUE)
#' births <- tsibble::as_tsibble(
#'   tail(rjd3toolkit::Births, 365 * 4),
#'   index = date
#' )
#' mb <- model(
#'   births,
#'   airline = AIRLINE_DECOMPOSITION(births ~ period(7) + preadjust(), log = TRUE)
#' )
#' components(mb)
#' tidy(mb)
#' glance(mb)
#' report(mb)
#' forecast(mb, h = 28)
#' backcast(mb, h = 7)
#' @name hf_model_methods
NULL

# Lazy estimation of the airline model on the transformed series (used for
# fitted values and residuals of AIRLINE_DECOMPOSITION() without pre-adjustment).
#' @keywords internal
#' @noRd
hf_estimation <- function(object) {
    if (!is.null(object$pre)) {
        return(object$pre$est)
    }
    if (object$name != "AIRLINE_DECOMPOSITION") {
        return(NULL)
    }
    if (is.null(object$cache$est)) {
        hf_check_pkg()
        object$cache$est <- rjd3highfreq::fractional_airline_estimation(
            object$z,
            period = object$period,
            log = FALSE
        )
    }
    object$cache$est
}

# Airline model whose parameters are reported: the pre-adjustment model (joint
# estimation of the airline parameters and of the regression coefficients) or,
# without pre-adjustment, the model of AIRLINE_DECOMPOSITION().
#' @keywords internal
#' @noRd
hf_airline_fit <- function(object) {
    if (!is.null(object$pre)) {
        list(estimation = object$pre$est$estimation, likelihood = object$pre$est$likelihood)
    } else if (object$name == "AIRLINE_DECOMPOSITION") {
        list(estimation = object$dec$estimation, likelihood = object$dec$likelihood)
    } else {
        NULL
    }
}

#' @keywords internal
#' @noRd
hf_param_names <- function(n, period, ar = FALSE) {
    np <- length(period)
    nm <- c(if (isTRUE(ar)) "phi" else "theta", sprintf("btheta(%s)", hf_fmt(period)))
    if (n == np + 1L) {
        nm
    } else {
        sprintf("param%d", seq_len(n))
    }
}

#' @keywords internal
#' @noRd
hf_coef_table <- function(est, se, names) {
    stat <- est / se
    tibble::tibble(
        term = names,
        estimate = est,
        std.error = se,
        statistic = stat,
        p.value = 2 * stats::pnorm(-abs(stat))
    )
}

#' @rdname hf_model_methods
#' @export
components.hf_model <- function(object, ...) {
    comps <- object$components
    eff <- if (is.null(object$pre)) NULL else object$pre$effects
    add <- function(x, e) if (is.null(e)) x else x + e
    back <- if (object$log) exp else identity

    seas_nm <- hf_seasonal_names(object$period, object$obs_per_day)
    has_cal <- !is.null(object$pre) &&
        (object$pre$has_holidays || any(object$pre$reg_effects == "Calendar"))

    out <- object$data
    out$trend <- back(add(comps$trend, eff$trend))
    for (j in seq_along(seas_nm)) {
        out[[seas_nm[j]]] <- back(comps$seasonal[[j]])
    }
    cols <- c("trend", seas_nm)
    if (has_cal) {
        out$calendar <- back(eff$calendar)
        cols <- c(cols, "calendar")
    }
    out$irregular <- back(add(comps$irregular, eff$irregular))
    cols <- c(cols, "irregular")
    op <- if (object$log) "*" else "+"
    out$season_adjust <- if (object$log) out$trend * out$irregular else out$trend + out$irregular

    combine <- function(x) Reduce(function(a, b) rlang::call2(op, a, b), rlang::syms(x))
    aliases <- rlang::list2(
        !!object$resp := combine(cols),
        season_adjust = combine(c("trend", "irregular"))
    )
    seasons <- stats::setNames(
        lapply(object$period, function(p) list(period = p, base = if (object$log) 1 else 0)),
        seas_nm
    )
    fabletools::as_dable(
        out,
        method = object$method,
        resp = !!sym(object$resp),
        seasons = seasons,
        aliases = aliases
    )
}

#' @rdname hf_model_methods
#' @export
model_sum.hf_model <- function(x) {
    sprintf(
        "%s(%s)%s",
        x$method,
        paste(hf_fmt(x$period), collapse = ", "),
        if (is.null(x$pre)) "" else " + preadj."
    )
}

#' @rdname hf_model_methods
#' @export
fitted.hf_model <- function(object, ...) {
    res <- stats::residuals(object, type = "innovation")
    z <- if (object$log) log(object$y) else object$y
    f <- z - res
    if (object$log) exp(f) else f
}

#' @rdname hf_model_methods
#' @export
residuals.hf_model <- function(object, type = c("innovation", "response"), ...) {
    type <- match.arg(type)
    n <- length(object$y)
    est <- hf_estimation(object)
    if (is.null(est)) {
        return(rep(NA_real_, n))
    }
    if (type == "response") {
        return(object$y - stats::fitted(object))
    }
    r <- as.numeric(est$decomposition$residuals)
    r <- r[seq_len(min(length(r), n))]
    c(rep(NA_real_, n - length(r)), r)
}

#' @rdname hf_model_methods
#' @export
tidy.hf_model <- function(x, ...) {
    res <- list()
    fit <- hf_airline_fit(x)
    if (!is.null(fit)) {
        est <- as.numeric(fit$estimation$parameters)
        se <- sqrt(diag(as.matrix(fit$estimation$covariance)))
        res <- c(res, list(hf_coef_table(est, se, hf_param_names(length(est), x$period, ar = if (is.null(x$pre)) x$dots$ar else x$pre$args$ar))))
    }
    if (!is.null(x$pre) && length(x$pre$b) > 0L) {
        se <- sqrt(diag(as.matrix(x$pre$bcov)))
        res <- c(res, list(hf_coef_table(unname(x$pre$b), se, names(x$pre$b))))
    }
    if (length(res) == 0L) {
        return(tibble::tibble(
            term = character(),
            estimate = double(),
            std.error = double(),
            statistic = double(),
            p.value = double()
        ))
    }
    do.call(rbind, res)
}

#' @rdname hf_model_methods
#' @export
glance.hf_model <- function(x, ...) {
    fit <- hf_airline_fit(x)
    nout <- if (is.null(x$pre)) 0L else nrow(x$pre$outliers)
    if (is.null(fit)) {
        return(tibble::tibble(nobs = length(x$y), nout = nout))
    }
    ll <- fit$likelihood
    tibble::tibble(
        nobs = ll$nobs,
        nparams = ll$nparams,
        log_lik = ll$ll,
        AIC = ll$aic,
        AICc = ll$aicc,
        BIC = ll$bic,
        nout = nout
    )
}

#' @rdname hf_model_methods
#' @export
outliers.hf_model <- function(object, ...) {
    if (is.null(object$pre)) {
        return(integer())
    }
    sort(unique(object$pre$outliers$position))
}

#' @rdname hf_model_methods
#' @export
report.hf_model <- function(object, ...) {
    cat(sprintf(
        "Method: %s, periodicities: %s\n",
        object$method,
        paste(hf_fmt(object$period), collapse = ", ")
    ))
    cat(sprintf("Decomposition: %s\n", if (object$log) "multiplicative" else "additive"))
    if (!is.null(object$pre)) {
        cat(sprintf(
            "Pre-adjustment: %d regressor(s), %d outlier(s)\n",
            object$pre$k,
            nrow(object$pre$outliers)
        ))
    }
    td <- tidy(object)
    if (nrow(td) > 0L) {
        cat("\nCoefficients:\n")
        m <- as.matrix(td[, c("estimate", "std.error", "statistic", "p.value")])
        colnames(m) <- c("Estimate", "Std. Error", "z value", "Pr(>|z|)")
        rownames(m) <- td$term
        stats::printCoefmat(m, signif.legend = FALSE)
    }
    gl <- glance(object)
    if (!is.null(gl$log_lik)) {
        cat(sprintf(
            "\nlog likelihood = %.2f, AIC = %.2f, AICc = %.2f, BIC = %.2f\n",
            gl$log_lik,
            gl$AIC,
            gl$AICc,
            gl$BIC
        ))
    }
    invisible(object)
}

#' @keywords internal
#' @noRd
hf_check_forecastable <- function(object) {
    if (object$name != "AIRLINE_DECOMPOSITION") {
        abort(sprintf(
            "No forecasting method for %s(): use AIRLINE_DECOMPOSITION() or fabletools::decomposition_model().",
            object$name
        ))
    }
}

#' @rdname hf_model_methods
#' @export
forecast.hf_model <- function(object, new_data = NULL, specials = NULL, ...) {
    hf_check_forecastable(object)
    h <- nrow(new_data)
    dec <- hf_run_decomposition(object$name, object$z, object$period, object$log, object$dots, nfcasts = h)
    zf <- utils::tail(dec$decomposition$series, h)
    dates <- hf_dates(new_data[[tsibble::index_var(new_data)]])
    zf <- zf + hf_out_of_sample_effects(object, h, dates, specials = specials, future = TRUE)
    distributional::dist_degenerate(if (object$log) exp(zf) else zf)
}

#' @rdname hf_model_methods
#' @export
backcast.hf_model <- function(object, h, ...) {
    hf_check_forecastable(object)
    dec <- hf_run_decomposition(object$name, object$z, object$period, object$log, object$dots, nbcasts = h)
    zb <- utils::head(dec$decomposition$series, h)
    idx <- tsibble::index_var(object$data)
    past <- hf_past_index(object$data[[idx]], h)
    zb <- zb + hf_out_of_sample_effects(object, h, hf_dates(past), future = FALSE)
    out <- tibble::tibble(
        !!idx := past,
        dist = distributional::dist_degenerate(if (object$log) exp(zb) else zb)
    )
    tsibble::as_tsibble(out, index = !!rlang::sym(idx))
}
