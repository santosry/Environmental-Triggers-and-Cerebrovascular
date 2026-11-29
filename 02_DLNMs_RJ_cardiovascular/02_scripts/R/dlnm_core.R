# 02_scripts/R/dlnm_core.R — Núcleo DLNM reutilizável
# Implementa a mesma especificação da frente cerebrovascular:
# - cross-basis: spline natural da exposição (df4) × spline natural dos lags
# (df3, log-knots, lag máximo14);
# - GLM Quasi-Poisson com link log; fallback binomial negativa se dispersão > 3;
# - tendência temporal: ns(tempo, df  7 × n_anos);
# - dia da semana, feriado, pandemia e exposição complementar (ns, df3);
# - offset log(população);
# - referência central P50 (padrão) e MMT empírico como diagnóstico;
# - erros-padrão Newey-West HAC (21 lags), com IC aproximado por delta method.
#
# As funções retornam objetos compactos (sem o glm completo) para permitir
# salvar centenas de modelos sem inflar o repositório.

#' Ajustar um DLNM para uma macrorregião × desfecho × exposição
fit_dlnm_one <- function(dat, outcome, exposure,
                         df_exp = DLNM_DF_EXP,
                         df_lag = DLNM_DF_LAG,
                         lag_max = DLNM_LAG_MAX,
                         use_mmt = DLNM_MMT_ENABLE,
                         nw_hac = DLNM_NW_HAC_ENABLE,
                         nw_lags = DLNM_NW_LAGS,
                         min_events = MIN_EVENTS_MODEL,
                         min_nonzero = MIN_NONZERO_DAYS,
                         extra_covariates = character()) {
  stopifnot(outcome %in% names(dat), exposure %in% names(dat))
  y <- dat[[outcome]]
  if (sum(y, na.rm = TRUE) < min_events ||
      sum(y > 0, na.rm = TRUE) < min_nonzero) {
    return(NULL)
  }
  if (diff(range(dat[[exposure]], na.rm = TRUE)) <= 0) return(NULL)

  model_warnings <- character()
  capture_warnings <- function(expr) {
    withCallingHandlers(
      expr,
      warning = function(w) {
        model_warnings <<- c(model_warnings, conditionMessage(w))
        invokeRestart("muffleWarning")
      }
    )
  }

  cb <- dlnm::crossbasis(
    dat[[exposure]], lag = lag_max,
    argvar = list(fun = "ns", df = df_exp),
    arglag = list(fun = "ns",
                  knots = dlnm::logknots(lag_max, df = df_lag))
  )

  complementary <- if (exposure == "temp_med") "ur_med" else "temp_med"
  n_anos <- length(unique(dat$ano))
  covars <- paste0(
    "splines::ns(tempo, df = ", DLNM_TIME_DF_PER_YEAR * n_anos, ")",
    " + dow + feriado + pandemia",
    " + splines::ns(", complementary, ", df = ", DLNM_COMPLEMENTAR_DF, ")"
  )
  if (length(extra_covariates) > 0) {
    covars <- paste(covars, paste(extra_covariates, collapse = " + "), sep = " + ")
  }

  form <- stats::as.formula(
    paste(outcome, "~ cb +", covars, "+ offset(offset_log_populacao)")
  )
  form_reduced <- stats::as.formula(
    paste(outcome, "~", covars, "+ offset(offset_log_populacao)")
  )

  qp_error <- NULL
  m_qp <- tryCatch(
    capture_warnings(
      stats::glm(form, family = stats::quasipoisson(link = "log"),
                 data = dat, na.action = stats::na.exclude,
                 control = stats::glm.control(maxit = 50))
    ),
    error = function(e) {
      qp_error <<- conditionMessage(e)
      NULL
    }
  )
  if (is.null(m_qp)) {
    log_msg("ERROR", "Quasi-Poisson não convergiu: ", outcome, " / ",
            exposure, " — ", qp_error)
    return(NULL)
  }

  dispersion <- sum(stats::residuals(m_qp, type = "pearson")^2, na.rm = TRUE) /
    m_qp$df.residual
  model <- m_qp
  family_used <- "quasipoisson"
  p_method <- "Quasi-Poisson F test"

  # Fallback binomial negativa (mesmo critério da frente 01)
  if (is.finite(dispersion) && dispersion > 3) {
    nb_warnings <- character()
    nb_error <- NULL
    m_nb <- tryCatch(
      withCallingHandlers(
        MASS::glm.nb(form, data = dat, na.action = stats::na.exclude),
        warning = function(w) {
          nb_warnings <<- c(nb_warnings, conditionMessage(w))
          invokeRestart("muffleWarning")
        }
      ),
      error = function(e) {
        nb_error <<- conditionMessage(e)
        NULL
      }
    )

    nb_unstable <- is.null(m_nb) ||
      isFALSE(m_nb$converged) ||
      any(stringr::str_detect(
        stringr::str_to_lower(nb_warnings),
        "converg|alternation|iteration|limite|limit|step size|divergence"
      ))

    if (!nb_unstable) {
      model <- m_nb
      family_used <- "negative_binomial"
      p_method <- "Negative binomial LRT"
    } else {
      model_warnings <- c(
        model_warnings,
        paste0("Binomial negativa rejeitada por instabilidade numérica; mantido Quasi-Poisson.",
               if (!is.null(nb_error)) paste0(" Erro: ", nb_error) else "")
      )
    }
  }

  # Teste global de associação
  reduced <- tryCatch({
    if (identical(family_used, "negative_binomial")) {
      capture_warnings(MASS::glm.nb(form_reduced, data = dat,
                                    na.action = stats::na.exclude))
    } else {
      capture_warnings(stats::glm(form_reduced,
                                  family = stats::quasipoisson(link = "log"),
                                  data = dat, na.action = stats::na.exclude))
    }
  }, error = function(e) NULL)

  p_association <- NA_real_
  if (!is.null(reduced)) {
    p_association <- tryCatch({
      test <- if (identical(family_used, "negative_binomial")) "Chisq" else "F"
      tab <- stats::anova(reduced, model, test = test)
      pcol <- grep("^Pr", names(tab), value = TRUE)[1]
      as.numeric(tail(tab[[pcol]], 1))
    }, error = function(e) NA_real_)
  }
  if (!is.finite(p_association)) {
    p_association <- tryCatch({
      idx <- grep("^cb", names(stats::coef(model)))
      beta <- stats::coef(model)[idx]
      vc <- stats::vcov(model)[idx, idx, drop = FALSE]
      stat <- drop(t(beta) %*% solve(vc) %*% beta)
      stats::pchisq(stat, df = length(idx), lower.tail = FALSE)
    }, error = function(e) NA_real_)
  }

  # Grade de predição: P0,1–P99,9 (80 pontos), como na frente 01
  exp_q <- stats::quantile(dat[[exposure]], c(0.01, 0.50, 0.99), na.rm = TRUE)
  pred_at <- seq(
    stats::quantile(dat[[exposure]], DLNM_PRED_QUANTILES[1], na.rm = TRUE),
    stats::quantile(dat[[exposure]], DLNM_PRED_QUANTILES[2], na.rm = TRUE),
    length.out = DLNM_PRED_POINTS
  )

  # Referência central: P50 (padrão) ou MMT empírico (alternativa).
  # O MMT é sempre calculado como diagnóstico, mas não é usado como
  # referência primária, pois pode cair na borda da distribuição.
  cen_p50 <- stats::quantile(dat[[exposure]], 0.50, na.rm = TRUE)
  pred_p50 <- dlnm::crosspred(cb, model, at = pred_at, cen = cen_p50,
                              bylag = 1, cumul = TRUE)
  mmt_idx <- which.min(pred_p50$allRRfit)
  cen_mmt <- pred_at[mmt_idx]
  cen_percentil_mmt <- round(mean(dat[[exposure]] <= cen_mmt, na.rm = TRUE) * 100, 1)

  if (isTRUE(use_mmt)) {
    cen <- cen_mmt
    cen_ref <- "mmt"
  } else {
    cen <- cen_p50
    cen_ref <- "p50"
  }

  pred <- dlnm::crosspred(cb, model, at = pred_at, cen = cen,
                          bylag = 1, cumul = TRUE)

  # Newey-West HAC com propagação aproximada para o RR cumulativo
  se_log_rr_hac <- NA_real_
  nw_cov <- NULL
  if (nw_hac && requireNamespace("sandwich", quietly = TRUE)) {
    nw_cov <- tryCatch(
      sandwich::NeweyWest(model, lag = nw_lags, prewhite = FALSE),
      error = function(e) NULL
    )
    if (!is.null(nw_cov)) {
      cb_idx <- grep("^cb", names(stats::coef(model)))
      if (length(cb_idx) > 0) {
        # Aproximação idêntica à frente 01: gradiente médio do RR cumulativo
        grad_cumul <- colSums(pred$matRRfit) / nrow(pred$matRRfit)
        vc_cb <- nw_cov[cb_idx, cb_idx, drop = FALSE]
        se_log_rr_hac <- tryCatch(
          sqrt(as.numeric(t(grad_cumul) %*% vc_cb %*% grad_cumul)),
          error = function(e) NA_real_
        )
      }
    }
  }

  alerta_convergencia <- isFALSE(model$converged) ||
    any(stringr::str_detect(
      stringr::str_to_lower(model_warnings),
      "converg|alternation|iteration|limite|limit"
    ))

  list(
    model = model,
    cb = cb,
    pred = pred,
    family = family_used,
    dispersion = dispersion,
    p_association = p_association,
    p_method = p_method,
    cen_ref = cen_ref,
    cen = cen,
    cen_mmt = cen_mmt,
    cen_percentil_mmt = cen_percentil_mmt,
    se_log_rr_hac = se_log_rr_hac,
    alerta_convergencia = alerta_convergencia,
    model_warnings = model_warnings,
    exposure = exposure,
    outcome = outcome,
    df_exp = df_exp,
    df_lag = df_lag,
    lag_max = lag_max,
    n_obs = nrow(dat),
    n_events = sum(y, na.rm = TRUE),
    n_nonzero = sum(y > 0, na.rm = TRUE),
    exposure_q = as.list(exp_q)
  )
}

#' Resumir um ajuste DLNM em uma linha
summarise_dlnm <- function(fit, region, dominio) {
  if (is.null(fit)) return(NULL)
  pv <- fit$pred$predvar
  if (is.list(pv)) pv <- pv[[1]]
  rr <- fit$pred$allRRfit
  low <- fit$pred$allRRlow
  high <- fit$pred$allRRhigh
  n <- length(rr)

  idx_q <- function(p) which.min(abs(pv - p))
  i01 <- idx_q(fit$exposure_q[["1%"]]); i50 <- idx_q(fit$exposure_q[["50%"]]); i99 <- idx_q(fit$exposure_q[["99%"]])

  rr_cum <- rr[n]
  if (is.finite(fit$se_log_rr_hac) && fit$se_log_rr_hac > 0) {
    hac_low <- exp(log(rr_cum) - 1.96 * fit$se_log_rr_hac)
    hac_high <- exp(log(rr_cum) + 1.96 * fit$se_log_rr_hac)
  } else {
    hac_low <- low[n]; hac_high <- high[n]
  }

  # Lag do RR máximo na exposição P99
  lag_p99 <- which.max(fit$pred$matRRfit[i99, ]) - 1

  tibble::tibble(
    dominio = dominio,
    macro_regiao = region,
    desfecho = fit$outcome,
    exposicao = fit$exposure,
    familia = fit$family,
    dispersao = fit$dispersion,
    p_associacao = fit$p_association,
    metodo_p = fit$p_method,
    alerta_convergencia = fit$alerta_convergencia,
    n_obs = fit$n_obs,
    n_eventos = fit$n_events,
    n_dias_com_evento = fit$n_nonzero,
    df_exposicao = fit$df_exp,
    df_lag = fit$df_lag,
    lag_max = fit$lag_max,
    cen_ref = fit$cen_ref,
    cen = fit$cen,
    cen_mmt = fit$cen_mmt,
    cen_percentil_mmt = fit$cen_percentil_mmt,
    se_log_rr_hac = fit$se_log_rr_hac,
    rr_cumulativo = rr_cum,
    rr_cumulativo_low = low[n],
    rr_cumulativo_high = high[n],
    rr_cumulativo_hac_low = hac_low,
    rr_cumulativo_hac_high = hac_high,
    rr_p01 = rr[i01], rr_p01_low = low[i01], rr_p01_high = high[i01],
    rr_p50 = rr[i50], rr_p50_low = low[i50], rr_p50_high = high[i50],
    rr_p99 = rr[i99], rr_p99_low = low[i99], rr_p99_high = high[i99],
    rr_max = max(rr, na.rm = TRUE),
    exposicao_rr_max = pv[which.max(rr)],
    lag_rr_max_p99 = lag_p99
  )
}

#' AUC do excesso e da proteção de RR
summarise_auc_dlnm <- function(fit, region, dominio) {
  if (is.null(fit)) return(NULL)
  pv <- fit$pred$predvar
  if (is.list(pv)) pv <- pv[[1]]
  rr <- fit$pred$allRRfit
  n <- length(rr)
  tibble::tibble(
    dominio = dominio,
    macro_regiao = region,
    desfecho = fit$outcome,
    exposicao = fit$exposure,
    auc_excesso_rr = trapezoid_auc(pv, rr),
    auc_protecao_rr = trapezoid_auc(pv, 2 - rr),
    rr_cumulativo = rr[n],
    rr_max = max(rr, na.rm = TRUE),
    exposicao_rr_max = pv[which.max(rr)],
    p_associacao = fit$p_association,
    familia = fit$family,
    alerta_convergencia = fit$alerta_convergencia
  )
}

#' Extrair curvas exposição-resposta, lag-resposta e superfície
extrair_curvas_dlnm <- function(fit, region, dominio) {
  if (is.null(fit)) return(NULL)
  pv <- fit$pred$predvar
  if (is.list(pv)) pv <- pv[[1]]
  lags <- 0:fit$lag_max
  rr <- fit$pred$allRRfit
  low <- fit$pred$allRRlow
  high <- fit$pred$allRRhigh

  # Curva exposição-resposta cumulativa (RR acumulado em todos os lags)
  curva_exp <- tibble::tibble(
    dominio = dominio,
    macro_regiao = region,
    desfecho = fit$outcome,
    exposicao = fit$exposure,
    tipo = "exposicao_resposta_cumulativa",
    percentil = NA_character_,
    exposicao_valor = pv,
    lag = NA_integer_,
    rr = rr, rr_low = low, rr_high = high
  )

  # Curvas lag-resposta em P01, P50 e P99
  idx_q <- function(x) which.min(abs(pv - x))
  percentis <- c("P01" = fit$exposure_q[["1%"]],
                 "P50" = fit$exposure_q[["50%"]],
                 "P99" = fit$exposure_q[["99%"]])
  curva_lag <- purrr::map_dfr(names(percentis), function(nm) {
    i <- idx_q(percentis[[nm]])
    tibble::tibble(
      dominio = dominio,
      macro_regiao = region,
      desfecho = fit$outcome,
      exposicao = fit$exposure,
      tipo = "lag_resposta",
      percentil = nm,
      exposicao_valor = pv[i],
      lag = lags,
      rr = fit$pred$matRRfit[i, ],
      rr_low = fit$pred$matRRlow[i, ],
      rr_high = fit$pred$matRRhigh[i, ]
    )
  })

  # Superfície exposição × lag (formato longo, tipo  "superficie")
  superficie <- tibble::tibble(
    dominio = dominio,
    macro_regiao = region,
    desfecho = fit$outcome,
    exposicao = fit$exposure,
    tipo = "superficie",
    percentil = NA_character_,
    exposicao_valor = rep(pv, each = length(lags)),
    lag = rep(lags, times = length(pv)),
    rr = as.vector(t(fit$pred$matRRfit)),
    rr_low = as.vector(t(fit$pred$matRRlow)),
    rr_high = as.vector(t(fit$pred$matRRhigh)),
    rr_surf = as.vector(t(fit$pred$matRRfit))
  )

  curva_exp$rr_surf <- NA_real_
  curva_lag$rr_surf <- curva_lag$rr

  dplyr::bind_rows(curva_exp, curva_lag, superficie)
}

#' Especificação compacta de um ajuste
spec_dlnm <- function(fit, region, dominio, outcome_col, exposure_col) {
  if (is.null(fit)) return(NULL)
  tibble::tibble(
    dominio = dominio,
    modelo_id = paste(region, outcome_col, exposure_col, sep = "__"),
    macro_regiao = region,
    desfecho = outcome_col,
    exposicao = exposure_col,
    familia = fit$family,
    link = "log",
    df_exposicao = fit$df_exp,
    df_lag = fit$df_lag,
    lag_max = fit$lag_max,
    lag_knots = paste(dlnm::logknots(fit$lag_max, df = fit$df_lag),
                      collapse = ";"),
    controle_tempo = paste0("ns(tempo, df=", DLNM_TIME_DF_PER_YEAR,
                            "*n_anos)"),
    covariaveis = paste0("dow + feriado + pandemia + ns(exposicao_complementar, df=",
                         DLNM_COMPLEMENTAR_DF, ")"),
    offset = "log(populacao_macrorregiao_ano)",
    centro_predicao = if (identical(fit$cen_ref, "p50")) "P50" else "MMT empirico",
    cen_ref = fit$cen_ref,
    cen = fit$cen,
    cen_mmt = fit$cen_mmt,
    cen_percentil_mmt = fit$cen_percentil_mmt,
    grade_predicao = "P0.1 a P99.9, 80 pontos",
    n_obs = fit$n_obs,
    n_eventos = fit$n_events,
    alerta_convergencia = fit$alerta_convergencia,
    avisos_modelo = paste(unique(fit$model_warnings), collapse = " | ")
  )
}

#' Rodar grade de modelos DLNM
run_dlnm_grid <- function(dat, dominio, outcomes, exposures, regions,
                          df_exp = DLNM_DF_EXP, df_lag = DLNM_DF_LAG,
                          lag_max = DLNM_LAG_MAX,
                          min_events = MIN_EVENTS_MODEL,
                          min_nonzero = MIN_NONZERO_DAYS,
                          verbose = TRUE) {
  fits <- list()
  resumos <- list()
  aucs <- list()
  curvas <- list()
  especificacoes <- list()
  diagnosticos <- list()

  for (regiao in regions) {
    d <- dplyr::filter(dat, macro_regiao == regiao)
    for (outcome in outcomes) {
      if (!outcome %in% names(d)) next
      for (exposure in exposures) {
        if (!exposure %in% names(d)) next
        fit <- tryCatch(
          fit_dlnm_one(d, outcome, exposure,
                       df_exp = df_exp, df_lag = df_lag,
                       lag_max = lag_max,
                       min_events = min_events,
                       min_nonzero = min_nonzero),
          error = function(e) {
            log_msg("ERROR", "Falha no ajuste: ", regiao, " / ",
                    outcome, " / ", exposure, " — ", conditionMessage(e))
            NULL
          }
        )
        if (is.null(fit)) {
          if (verbose) log_msg("WARN", "Modelo não elegível/estimável: ",
                               regiao, " / ", outcome, " / ", exposure)
          next
        }
        key <- paste(regiao, outcome, exposure, sep = "__") |>
          janitor::make_clean_names()
        if (verbose) log_msg("INFO", "Ajustado: ", key,
                             " [", fit$family, "]")
        fits[[key]] <- fit
        resumos[[key]] <- summarise_dlnm(fit, regiao, dominio) |>
          dplyr::mutate(modelo_id = key, .before = 1)
        aucs[[key]] <- summarise_auc_dlnm(fit, regiao, dominio) |>
          dplyr::mutate(modelo_id = key, .before = 1)
        curvas[[key]] <- extrair_curvas_dlnm(fit, regiao, dominio) |>
          dplyr::mutate(modelo_id = key, .before = 1)
        especificacoes[[key]] <- spec_dlnm(fit, regiao, dominio,
                                           outcome, exposure)
        diagnosticos[[key]] <- diagnose_fit(fit, regiao, outcome, exposure) |>
          dplyr::mutate(modelo_id = key, dominio = dominio, .before = 1)
      }
    }
  }

  resumo_tbl <- dplyr::bind_rows(resumos)
  auc_tbl <- dplyr::bind_rows(aucs)
  if (nrow(auc_tbl) > 0) {
    auc_tbl <- auc_tbl |>
      dplyr::mutate(
        p_fdr = stats::p.adjust(p_associacao, method = "fdr"),
        fdr_significante = p_fdr < 0.05,
        nivel_evidencia = dplyr::case_when(
          p_fdr < 0.01 ~ "forte",
          p_fdr < 0.05 ~ "moderada",
          p_fdr < 0.10 ~ "fraca",
          TRUE ~ "insuficiente"
        )
      )
    resumo_tbl <- resumo_tbl |>
      dplyr::left_join(auc_tbl |> dplyr::select(modelo_id, p_fdr,
                                                fdr_significante,
                                                nivel_evidencia),
                       by = "modelo_id")
  }

  list(
    fits = fits,
    resumo = resumo_tbl,
    auc = auc_tbl,
    curvas = dplyr::bind_rows(curvas),
    especificacoes = dplyr::bind_rows(especificacoes),
    diagnosticos = dplyr::bind_rows(diagnosticos)
  )
}

#' Compactar ajuste para salvar (sem glm/pred completos)
compactar_fit <- function(fit, resumo, curvas, spec) {
  list(
    meta = list(
      dominio = resumo$dominio,
      macro_regiao = resumo$macro_regiao,
      desfecho = resumo$desfecho,
      exposicao = resumo$exposicao,
      familia = resumo$familia,
      p_associacao = resumo$p_associacao,
      p_fdr = resumo$p_fdr,
      cen = resumo$cen,
      cen_mmt = resumo$cen_mmt,
      lag_max = resumo$lag_max,
      n_eventos = resumo$n_eventos,
      alerta_convergencia = resumo$alerta_convergencia
    ),
    resumo = resumo,
    curvas = curvas,
    especificacao = spec
  )
}

#' Teste formal de interação grupo × exposição-defasagem (modelo empilhado)
#' Compara dois desfechos (cardio vs cerebro) na mesma macrorregião,
#' com cross-basis específico por grupo e erros-padrão clusterizados por data.
fit_comparacao_empilhada <- function(dat, outcome_cardio, outcome_cerebro,
                                     exposure, region,
                                     df_exp = DLNM_DF_EXP,
                                     df_lag = DLNM_DF_LAG,
                                     lag_max = DLNM_LAG_MAX,
                                     nw_lags = DLNM_NW_LAGS) {
  d <- dplyr::filter(dat, macro_regiao == region)
  if (!all(c(outcome_cardio, outcome_cerebro, exposure) %in% names(d))) return(NULL)

  # Elegibilidade dos dois desfechos
  if (sum(d[[outcome_cardio]], na.rm = TRUE) < MIN_EVENTS_MODEL ||
      sum(d[[outcome_cerebro]], na.rm = TRUE) < MIN_EVENTS_MODEL) return(NULL)
  if (sum(d[[outcome_cardio]] > 0, na.rm = TRUE) < MIN_NONZERO_DAYS ||
      sum(d[[outcome_cerebro]] > 0, na.rm = TRUE) < MIN_NONZERO_DAYS) return(NULL)

  # Empilhar os dois desfechos (duas linhas por data)
  base <- d |>
    dplyr::transmute(
      data, !!rlang::sym("y_cardio") := .data[[outcome_cardio]],
      !!rlang::sym("y_cerebro") := .data[[outcome_cerebro]],
      !!rlang::sym(exposure) := .data[[exposure]],
      ur_med, temp_med, tempo, dow, feriado, pandemia,
      offset_log_populacao
    )

  stack <- dplyr::bind_rows(
    base |>
      dplyr::transmute(data, grupo = "cardio", y = y_cardio,
                       exposicao = .data[[exposure]],
                       ur_med, temp_med, tempo, dow, feriado, pandemia,
                       offset_log_populacao),
    base |>
      dplyr::transmute(data, grupo = "cerebro", y = y_cerebro,
                       exposicao = .data[[exposure]],
                       ur_med, temp_med, tempo, dow, feriado, pandemia,
                       offset_log_populacao)
  ) |>
    dplyr::mutate(grupo = factor(grupo, levels = c("cardio", "cerebro")))

  cb <- dlnm::crossbasis(
    stack$exposicao, lag = lag_max,
    argvar = list(fun = "ns", df = df_exp),
    arglag = list(fun = "ns", knots = dlnm::logknots(lag_max, df = df_lag))
  )
  cb_cardio <- cb * (as.integer(stack$grupo == "cardio"))
  cb_cerebro <- cb * (as.integer(stack$grupo == "cerebro"))

  complementary <- if (exposure == "temp_med") "ur_med" else "temp_med"
  n_anos <- length(unique(lubridate::year(stack$data)))
  form <- stats::as.formula(paste0(
    "y ~ cb_cardio + cb_cerebro + grupo + ",
    "splines::ns(tempo, df = ", DLNM_TIME_DF_PER_YEAR * n_anos, ") + ",
    "dow + feriado + pandemia + splines::ns(", complementary, ", df = ",
    DLNM_COMPLEMENTAR_DF, ") + offset(offset_log_populacao)"
  ))

  model <- tryCatch(
    stats::glm(form, family = stats::quasipoisson(link = "log"),
               data = stack, na.action = stats::na.exclude),
    error = function(e) NULL
  )
  if (is.null(model)) return(NULL)

  # Vcov clusterizada por data (duas observações por data)
  vc <- tryCatch(
    sandwich::vcovCL(model, cluster = stack$data, type = "HC0"),
    error = function(e) NULL
  )
  if (is.null(vc)) return(NULL)

  b <- stats::coef(model)
  idx_c <- grep("^cb_cardio", names(b))
  idx_e <- grep("^cb_cerebro", names(b))
  if (length(idx_c) == 0 || length(idx_e) == 0 ||
      length(idx_c) != length(idx_e)) {
    return(NULL)
  }

  # H0: coeficientes do cross-basis cardio  coeficientes do cross-basis cerebro
  q <- length(idx_c)
  L <- matrix(0, nrow = q, ncol = length(b))
  L[cbind(seq_len(q), idx_c)] <- 1
  L[cbind(seq_len(q), idx_e)] <- -1

  diff_beta <- drop(L %*% b)
  V <- L %*% vc %*% t(L)
  wald <- tryCatch(drop(t(diff_beta) %*% solve(V) %*% diff_beta),
                   error = function(e) {
                     tryCatch(drop(t(diff_beta) %*% MASS::ginv(V) %*% diff_beta),
                              error = function(e2) NA_real_)
                   })
  p_interacao <- if (is.finite(wald)) {
    stats::pchisq(wald, df = q, lower.tail = FALSE)
  } else NA_real_

  tibble::tibble(
    macro_regiao = region,
    desfecho_cardio = outcome_cardio,
    desfecho_cerebro = outcome_cerebro,
    exposicao = exposure,
    n_obs_empilhado = nrow(stack),
    n_coef_crossbasis = q,
    wald = wald,
    df = q,
    p_interacao = p_interacao,
    metodo = "GLM Quasi-Poisson empilhado; cross-basis por grupo; vcov clusterizada por data (HC0)"
  )
}

#' Rodar cenários de sensibilidade para uma grade específica de modelos
#' model_grid deve ter colunas: dominio, macro_regiao, desfecho, exposicao
run_sensitivity_models <- function(dat, model_grid, cenario,
                                   lag_max = DLNM_LAG_MAX,
                                   df_exp = DLNM_DF_EXP,
                                   df_lag = DLNM_DF_LAG,
                                   excluir_pandemia = FALSE,
                                   dow_numerico = FALSE,
                                   nw_hac = FALSE) {
  if (excluir_pandemia) {
    dat <- dplyr::filter(dat, !(data >= PANDEMIC_START & data <= PANDEMIC_END))
  }
  if (dow_numerico) {
    dat <- dplyr::mutate(dat, dow = as.integer(dow))
  }

  resultados <- list()
  for (i in seq_len(nrow(model_grid))) {
    r <- model_grid[i, ]
    d <- dplyr::filter(dat, macro_regiao == r$macro_regiao)
    if (nrow(d) == 0) next
    if (!all(c(r$desfecho, r$exposicao) %in% names(d))) next
    fit <- tryCatch(
      fit_dlnm_one(d, r$desfecho, r$exposicao,
                   df_exp = df_exp, df_lag = df_lag,
                   lag_max = lag_max, nw_hac = nw_hac),
      error = function(e) NULL
    )
    if (is.null(fit)) next
    s <- summarise_dlnm(fit, r$macro_regiao, r$dominio)
    resultados[[i]] <- tibble::tibble(
      dominio = r$dominio,
      cenario = cenario,
      macro_regiao = r$macro_regiao,
      desfecho = r$desfecho,
      exposicao = r$exposicao,
      lag_max = lag_max,
      df_exposicao = df_exp,
      df_lag = df_lag,
      familia = s$familia,
      p_associacao = s$p_associacao,
      rr_p01 = s$rr_p01, rr_p01_low = s$rr_p01_low, rr_p01_high = s$rr_p01_high,
      rr_p99 = s$rr_p99, rr_p99_low = s$rr_p99_low, rr_p99_high = s$rr_p99_high,
      rr_max = s$rr_max,
      alerta_convergencia = s$alerta_convergencia
    )
  }
  dplyr::bind_rows(resultados)
}
# Ajuste de dois poluentes com cross-basis de temperatura e PM2,5.
# A exposição de PM2,5 é a série disponível (mensal atribuída aos dias).
fit_two_pollutant_dlnm <- function(dat, outcome, temp = "temp_med",
                                   pm = "pm25_mensal",
                                   pm_argvar = c("ns", "lin"),
                                   df_temp = 4, df_temp_lag = 3,
                                   df_pm_exp = 3, df_pm_lag = 3,
                                   lag_max = 14,
                                   extra_covariates = character(),
                                   nw_hac = FALSE) {
  pm_argvar <- match.arg(pm_argvar)
  cb_t <- dlnm::crossbasis(
    dat[[temp]], lag = lag_max,
    argvar = list(fun = "ns", df = df_temp),
    arglag = list(fun = "ns", knots = dlnm::logknots(lag_max, df = df_temp_lag))
  )
  argvar_pm <- if (pm_argvar == "ns") {
    list(fun = "ns", df = df_pm_exp)
  } else {
    list(fun = "lin")
  }
  cb_p <- dlnm::crossbasis(
    dat[[pm]], lag = lag_max,
    argvar = argvar_pm,
    arglag = list(fun = "ns", knots = dlnm::logknots(lag_max, df = df_pm_lag))
  )

  n_anos <- length(unique(dat$ano))
  covars <- paste0(
    "splines::ns(tempo, df = ", DLNM_TIME_DF_PER_YEAR * n_anos, ")",
    " + dow + feriado + pandemia",
    " + splines::ns(ur_med, df = ", DLNM_COMPLEMENTAR_DF, ")"
  )
  if (length(extra_covariates) > 0) {
    covars <- paste(covars, paste(extra_covariates, collapse = " + "), sep = " + ")
  }
  form <- stats::as.formula(
    paste(outcome, "~ cb_t + cb_p +", covars, "+ offset(offset_log_populacao)")
  )

  model <- tryCatch(
    stats::glm(form, family = stats::quasipoisson(link = "log"),
               data = dat, na.action = stats::na.exclude,
               control = stats::glm.control(maxit = 50)),
    error = function(e) NULL
  )
  if (is.null(model)) return(NULL)

  exp_q <- stats::quantile(dat[[temp]], c(0.01, 0.50, 0.99), na.rm = TRUE)
  at <- seq(stats::quantile(dat[[temp]], 0.001, na.rm = TRUE),
            stats::quantile(dat[[temp]], 0.999, na.rm = TRUE),
            length.out = DLNM_PRED_POINTS)
  cen <- exp_q[["50%"]]
  pred <- tryCatch(
    dlnm::crosspred(cb_t, model, at = at, cen = cen, bylag = 1, cumul = TRUE),
    error = function(e) NULL
  )
  if (is.null(pred)) return(NULL)

  idx_q <- function(q) which.min(abs(at - q))
  i01 <- idx_q(exp_q[["1%"]]); i50 <- idx_q(exp_q[["50%"]]); i99 <- idx_q(exp_q[["99%"]])

  idx_cb <- grep("^cb_t", names(stats::coef(model)))
  p_temp <- tryCatch({
    beta <- stats::coef(model)[idx_cb]
    vc <- stats::vcov(model)[idx_cb, idx_cb, drop = FALSE]
    stat <- drop(t(beta) %*% solve(vc) %*% beta)
    stats::pchisq(stat, df = length(idx_cb), lower.tail = FALSE)
  }, error = function(e) NA_real_)

  disp <- sum(stats::residuals(model, type = "pearson")^2, na.rm = TRUE) /
    model$df.residual
  X <- stats::model.matrix(model)
  kappa_x <- tryCatch(kappa(X), error = function(e) NA_real_)
  aliased <- any(is.na(stats::coef(model)))
  kappa_cb <- tryCatch(kappa(cbind(cb_t, cb_p)), error = function(e) NA_real_)
  cor_temp_pm <- stats::cor(dat[[temp]], dat[[pm]], use = "complete.obs")

  list(
    model = model, cb_t = cb_t, cb_p = cb_p, pred = pred,
    p_temp = p_temp, dispersion = disp, aliased = aliased,
    kappa_model = kappa_x, kappa_crossbasis = kappa_cb,
    cor_temp_pm = cor_temp_pm,
    rr_p01 = pred$allRRfit[i01], rr_p01_low = pred$allRRlow[i01],
    rr_p01_high = pred$allRRhigh[i01],
    rr_p50 = pred$allRRfit[i50],
    rr_p99 = pred$allRRfit[i99], rr_p99_low = pred$allRRlow[i99],
    rr_p99_high = pred$allRRhigh[i99],
    cen = cen, n_events = sum(dat[[outcome]], na.rm = TRUE),
    pm_argvar = pm_argvar
  )
}
