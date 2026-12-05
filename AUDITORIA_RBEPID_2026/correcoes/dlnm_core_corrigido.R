# dlnm_core_corrigido.R — Núcleo DLNM corrigido (auditoria RBEPID 2026)
# =============================================================================
# Correções sobre 01_DLNMs_RJ_cerebrovascular/04_REANALISE_2010_2024/scripts/R/dlnm_core.R:
#
#  1) Centragem explícita em TRÊS estratégias independentes:
#       "mmt_irrestrito"  -> mínimo do RR cumulativo na grade P0,1–P99,9
#       "mmt_p10_p90"     -> mínimo restrito a [P10, P90]  (referência principal)
#       "p50"             -> P50 fixo
#     A referência efetiva fica registrada (cen_ref, cen, cen_percentil).
#
#  2) Propagação delta do erro HAC de Newey–West CORRETA:
#       grad log RR_cum(x0) = kronecker(B_exp(x0)-B_exp(cen), colSums(B_lag))
#     (o código original usava colSums(pred$matRRfit)/nrow, que era
#      dimensionalmente incompatível e não era um gradiente).
#
#  3) Fallback binomial negativa (dispersão > 3) com o mesmo critério do
#     pipeline original, registrando a família efetivamente usada.

suppressPackageStartupMessages({
  library(dlnm); library(splines); library(MASS); library(sandwich)
})

`%||%` <- function(x, y) if (is.null(x)) y else x

# ---------------------------------------------------------------------------
# Base do cross-basis em um ponto (ou vetor) de exposição x0.
# Usa os MESMOS knots/Boundary.knots do objeto crossbasis.
# ---------------------------------------------------------------------------
crossbasis_exp_basis <- function(cb, x0) {
  av <- attr(cb, "argvar")
  b <- dlnm::onebasis(x0, fun = av$fun, knots = av$knots,
                      intercept = av$intercept %||% FALSE,
                      Boundary.knots = av$Boundary.knots)
  unname(as.matrix(b))
}
crossbasis_lag_basis <- function(cb, lags) {
  al <- attr(cb, "arglag")
  b <- dlnm::onebasis(lags, fun = al$fun, knots = al$knots,
                      intercept = al$intercept %||% TRUE,
                      Boundary.knots = al$Boundary.knots)
  unname(as.matrix(b))
}

# Gradiente analítico do log-RR cumulativo (soma sobre lags 0..lag_max)
# em relação aos coeficientes do cross-basis, avaliado em x0 com centro cen.
grad_log_rr_cum <- function(cb, x0, cen) {
  b_x0  <- crossbasis_exp_basis(cb, x0)
  b_cen <- crossbasis_exp_basis(cb, cen)
  b_lag <- crossbasis_lag_basis(cb, 0:max(attr(cb, "lag")))
  d_exp <- drop(b_x0 - b_cen)
  s_lag <- colSums(b_lag)
  as.vector(kronecker(d_exp, s_lag))
}

# Gradiente numérico (diferenças finitas centrais) — validação.
grad_log_rr_cum_numeric <- function(cb, model, x0, cen, pred_at, eps = 1e-6) {
  beta0 <- stats::coef(model)
  cb_idx <- grep("^cb", names(beta0))
  p <- length(cb_idx)
  g <- numeric(p)
  f <- function(b) {
    m <- model
    m$coefficients <- beta0
    m$coefficients[cb_idx] <- b
    pr <- dlnm::crosspred(cb, m, at = pred_at, cen = cen, cumul = TRUE)
    log(pr$allRRfit[which.min(abs(pred_at - x0))])
  }
  for (j in seq_len(p)) {
    b_plus <- beta0[cb_idx]; b_plus[j] <- b_plus[j] + eps
    b_minus <- beta0[cb_idx]; b_minus[j] <- b_minus[j] - eps
    g[j] <- (f(b_plus) - f(b_minus)) / (2 * eps)
  }
  g
}

# ---------------------------------------------------------------------------
# Ajuste DLNM corrigido (uma célula: região × desfecho × exposição)
# ---------------------------------------------------------------------------
fit_dlnm_corrigido <- function(dat, outcome, exposure,
                               df_exp = 4, df_lag = 3, lag_max = 14,
                               time_df_per_year = 7, complementar_df = 3,
                               include_complementar = TRUE,
                               force_family = NULL,
                               cen_ref = c("mmt_p10_p90", "mmt_irrestrito", "p50"),
                               nw_hac = TRUE, nw_lags = 21,
                               min_events = 50, min_nonzero = 30,
                               pred_points = 80, pred_quantiles = c(0.001, 0.999),
                               m10 = 0.10, m90 = 0.90) {
  cen_ref <- match.arg(cen_ref)
  stopifnot(outcome %in% names(dat), exposure %in% names(dat))

  y <- dat[[outcome]]
  if (sum(y, na.rm = TRUE) < min_events || sum(y > 0, na.rm = TRUE) < min_nonzero) {
    return(NULL)
  }
  if (diff(range(dat[[exposure]], na.rm = TRUE)) <= 0) return(NULL)

  x <- dat[[exposure]]
  cb <- dlnm::crossbasis(
    x, lag = lag_max,
    argvar = list(fun = "ns", df = df_exp),
    arglag = list(fun = "ns", knots = dlnm::logknots(lag_max, df = df_lag))
  )

  complementary <- if (exposure == "temp_med") "ur_med" else "temp_med"
  n_anos <- length(unique(dat$ano))
  covars <- paste0(
    "splines::ns(tempo, df = ", time_df_per_year * n_anos, ")",
    " + dow + feriado + pandemia"
  )
  if (isTRUE(include_complementar)) {
    covars <- paste0(covars, " + splines::ns(", complementary, ", df = ", complementar_df, ")")
  }
  form <- stats::as.formula(
    paste(outcome, "~ cb +", covars, "+ offset(offset_log_populacao)")
  )
  form_reduced <- stats::as.formula(
    paste(outcome, "~", covars, "+ offset(offset_log_populacao)")
  )

  model_warnings <- character()
  capture_warnings <- function(expr) {
    withCallingHandlers(expr, warning = function(w) {
      model_warnings <<- c(model_warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    })
  }

  m_qp <- tryCatch(
    capture_warnings(stats::glm(form, family = stats::quasipoisson(link = "log"),
                                data = dat, na.action = stats::na.exclude,
                                control = stats::glm.control(maxit = 50))),
    error = function(e) NULL
  )
  if (is.null(m_qp)) return(NULL)

  dispersion <- sum(stats::residuals(m_qp, type = "pearson")^2, na.rm = TRUE) /
    m_qp$df.residual
  model <- m_qp
  family_used <- "quasipoisson"

  if (is.null(force_family) && is.finite(dispersion) && dispersion > 3) {
    m_nb <- tryCatch(
      capture_warnings(MASS::glm.nb(form, data = dat,
                                    na.action = stats::na.exclude)),
      error = function(e) NULL
    )
    nb_unstable <- is.null(m_nb) || !isTRUE(m_nb$converged) ||
      any(grepl("converg|alternation|iteration|limit|step", model_warnings,
                ignore.case = TRUE))
    if (!nb_unstable) {
      model <- m_nb
      family_used <- "negative_binomial"
    }
  } else if (!is.null(force_family) && force_family == "negative_binomial") {
    m_nb <- tryCatch(
      capture_warnings(MASS::glm.nb(form, data = dat, na.action = stats::na.exclude)),
      error = function(e) NULL
    )
    if (!is.null(m_nb) && isTRUE(m_nb$converged)) {
      model <- m_nb; family_used <- "negative_binomial"
    }
  }

  # p global do cross-basis (F para quasi-Poisson; LRT para NB)
  p_association <- NA_real_
  reduced <- tryCatch({
    if (family_used == "negative_binomial") {
      capture_warnings(MASS::glm.nb(form_reduced, data = dat,
                                    na.action = stats::na.exclude))
    } else {
      capture_warnings(stats::glm(form_reduced, family = stats::quasipoisson(link = "log"),
                                  data = dat, na.action = stats::na.exclude))
    }
  }, error = function(e) NULL)
  if (!is.null(reduced)) {
    p_association <- tryCatch({
      test <- if (family_used == "negative_binomial") "Chisq" else "F"
      tab <- stats::anova(reduced, model, test = test)
      pcol <- grep("^Pr", names(tab), value = TRUE)[1]
      as.numeric(tail(tab[[pcol]], 1))
    }, error = function(e) NA_real_)
  }
  if (!is.finite(p_association)) {
    p_association <- tryCatch({
      idx <- grep("^cb", names(stats::coef(model)))
      b <- stats::coef(model)[idx]
      v <- stats::vcov(model)[idx, idx, drop = FALSE]
      stats::pchisq(drop(t(b) %*% solve(v) %*% b), df = length(idx),
                    lower.tail = FALSE)
    }, error = function(e) NA_real_)
  }

  # Grade de predição e restrição P10–P90
  q_lo <- stats::quantile(x, pred_quantiles[1], na.rm = TRUE)
  q_hi <- stats::quantile(x, pred_quantiles[2], na.rm = TRUE)
  pred_at <- seq(q_lo, q_hi, length.out = pred_points)
  p50 <- stats::quantile(x, 0.50, na.rm = TRUE)
  p10 <- stats::quantile(x, m10, na.rm = TRUE)
  p90 <- stats::quantile(x, m90, na.rm = TRUE)
  in_band <- pred_at >= p10 & pred_at <= p90

  pred_p50 <- dlnm::crosspred(cb, model, at = pred_at, cen = p50,
                              bylag = 1, cumul = TRUE)
  rr_curve_p50 <- pred_p50$allRRfit
  idx_mmt_irr <- which.min(rr_curve_p50)
  idx_mmt_band <- which.min(ifelse(in_band, rr_curve_p50, Inf))

  cen <- switch(cen_ref,
                "mmt_irrestrito" = pred_at[idx_mmt_irr],
                "mmt_p10_p90"     = pred_at[idx_mmt_band],
                "p50"             = p50)
  cen_idx <- which.min(abs(pred_at - cen))
  cen_percentil <- round(mean(x <= cen, na.rm = TRUE) * 100, 1)

  pred <- dlnm::crosspred(cb, model, at = pred_at, cen = cen,
                          bylag = 1, cumul = TRUE)
  rr <- pred$allRRfit
  i_max <- which.max(rr)
  x_max <- pred_at[i_max]

  # HAC Newey–West com gradiente delta CORRETO no ponto de RR máximo.
  se_log_rr_hac <- NA_real_
  if (nw_hac && requireNamespace("sandwich", quietly = TRUE)) {
    nw_cov <- tryCatch(sandwich::NeweyWest(model, lag = nw_lags, prewhite = FALSE),
                       error = function(e) NULL)
    if (!is.null(nw_cov)) {
      cb_idx <- grep("^cb", names(stats::coef(model)))
      if (length(cb_idx) == ncol(cb)) {
        g <- grad_log_rr_cum(cb, x_max, cen)
        vc <- nw_cov[cb_idx, cb_idx, drop = FALSE]
        se_log_rr_hac <- tryCatch(sqrt(as.numeric(t(g) %*% vc %*% g)),
                                  error = function(e) NA_real_)
      }
    }
  }

  se_log_rr_model <- (log(pred$allRRhigh[i_max]) - log(pred$allRRlow[i_max])) /
    (2 * 1.96)

  list(
    model = model, cb = cb, pred = pred,
    cen_ref = cen_ref, cen = cen, cen_percentil = cen_percentil,
    mmt_irrestrito = pred_at[idx_mmt_irr],
    mmt_p10_p90 = pred_at[idx_mmt_band],
    rr = rr, rr_low = pred$allRRlow, rr_high = pred$allRRhigh,
    rr_max = rr[i_max], exposicao_rr_max = x_max,
    rr_max_low = pred$allRRlow[i_max], rr_max_high = pred$allRRhigh[i_max],
    rr_p01 = rr[which.min(abs(pred_at - stats::quantile(x, 0.01, na.rm = TRUE)))],
    rr_p99 = rr[which.min(abs(pred_at - stats::quantile(x, 0.99, na.rm = TRUE)))],
    se_log_rr_model = se_log_rr_model,
    se_log_rr_hac = se_log_rr_hac,
    rr_max_hac_low = exp(log(rr[i_max]) - 1.96 * se_log_rr_hac),
    rr_max_hac_high = exp(log(rr[i_max]) + 1.96 * se_log_rr_hac),
    family = family_used, dispersion = dispersion,
    p_association = p_association,
    n_events = sum(y, na.rm = TRUE), n_nonzero = sum(y > 0, na.rm = TRUE)
  )
}

# Bootstrap do MMT (reamostragem de datas em bloco)
bootstrap_mmt <- function(dat, outcome, exposure, B = 200, block = 7,
                          cen_ref = "mmt_p10_p90", seed = 20261204) {
  set.seed(seed)
  n <- nrow(dat)
  idx <- seq_len(n)
  n_blocks <- ceiling(n / block)
  starts <- sample(seq_len(n), size = n_blocks * B, replace = TRUE)
  res <- numeric(B)
  for (b in seq_len(B)) {
    st <- starts[((b - 1) * n_blocks + 1):(b * n_blocks)]
    ids <- unlist(lapply(st, function(s) { i <- s:(s + block - 1); i[i <= n] }))
    ids <- unique(ids[ids >= 1 & ids <= n])
    fit <- tryCatch(fit_dlnm_corrigido(dat[sort(ids), ], outcome, exposure,
                                       cen_ref = cen_ref, nw_hac = FALSE),
                    error = function(e) NULL)
    res[b] <- if (is.null(fit)) NA_real_ else fit$cen
  }
  tibble::tibble(replicacao = seq_len(B), mmt = res,
                 pct = vapply(res, function(z) mean(dat[[exposure]] <= z, na.rm = TRUE) * 100,
                              numeric(1)))
}
