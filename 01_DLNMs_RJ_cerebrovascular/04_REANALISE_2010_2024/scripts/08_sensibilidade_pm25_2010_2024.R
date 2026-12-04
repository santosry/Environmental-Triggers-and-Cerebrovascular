#!/usr/bin/env Rscript
# 08_sensibilidade_pm25_2010_2024.R - sensibilidade com MP2,5 mensal.
# 108 modelos GAM de sensibilidade: 9 macrorregiões x 2 desfechos totais x 6
# especificações (dois poluentes com MP2,5 ns, dois poluentes com MP2,5 linear
# e quatro termos lineares com lags fixos/médias móveis).

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(tibble)
  library(tidyr)
  library(purrr)
  library(stringr)
  library(dlnm)
  library(splines)
  library(MASS)
  library(zoo)
})

.script_file <- local({
  args <- commandArgs(trailingOnly = FALSE)
  hit <- grep("^--file=", args, value = TRUE)
  if (length(hit) > 0) sub("^--file=", "", hit[1]) else NA_character_
})
SCRIPT_DIR <- if (!is.na(.script_file) && nzchar(.script_file)) {
  normalizePath(dirname(.script_file), winslash = "/", mustWork = TRUE)
} else {
  normalizePath(getwd(), winslash = "/", mustWork = TRUE)
}
source(file.path(SCRIPT_DIR, "00_config.R"))
source(file.path(SCRIPT_DIR, "R", "dlnm_core.R"))

# ------------------------- MP2,5 mensal -------------------------------------
pm_path <- file.path(PROJECT_ROOT, "02_MP25_RJ_exposicao", "data_processed",
                     "mp25_macroregiao_mensal_2010_2025.csv")
pm <- readr::read_delim(pm_path, delim = ";", show_col_types = FALSE) |>
  dplyr::transmute(
    macro_regiao = dplyr::recode(
      Macroregiao,
      "Baía da Ilha Grande" = "Baia da Ilha Grande",
      "Baixada Litorânea" = "Baixada Litoranea",
      "Centro-Sul" = "Centro-Sul",
      "Médio Paraíba" = "Medio Paraiba",
      "Metropolitana I" = "Metropolitana I",
      "Metropolitana II" = "Metropolitana II",
      "Noroeste" = "Noroeste",
      "Norte" = "Norte",
      "Serrana" = "Serrana"
    ),
    ano = as.integer(Ano), mes = as.integer(Mes),
    pm25_mensal = as.numeric(PM25)
  ) |>
  dplyr::filter(ano >= 2010, ano <= 2024)

dat <- readRDS(DATA_PATH) |>
  dplyr::filter(data >= DATE_START, data <= DATE_END) |>
  dplyr::mutate(
    dow = factor(dow),
    feriado = as.logical(feriado),
    pandemia = as.logical(pandemia),
    mes = as.integer(format(data, "%m"))
  ) |>
  dplyr::left_join(pm, by = c("macro_regiao", "ano", "mes")) |>
  dplyr::arrange(macro_regiao, data) |>
  dplyr::group_by(macro_regiao) |>
  dplyr::mutate(
    pm25_lag0 = pm25_mensal,
    pm25_ma0_3 = as.numeric(zoo::rollmeanr(pm25_mensal, 4, fill = NA)),
    pm25_ma0_7 = as.numeric(zoo::rollmeanr(pm25_mensal, 8, fill = NA)),
    pm25_ma0_14 = as.numeric(zoo::rollmeanr(pm25_mensal, 15, fill = NA))
  ) |>
  dplyr::ungroup()

stopifnot(!anyNA(dat$pm25_mensal))
log_msg("INFO", "MP2.5 mensal unido à base: ", nrow(dat), " linhas")

# ------------------------- descritivo ---------------------------------------
desc_macro <- pm |>
  dplyr::group_by(macro_regiao) |>
  dplyr::summarise(
    meses = dplyr::n(),
    media = mean(pm25_mensal),
    min = min(pm25_mensal),
    max = max(pm25_mensal),
    .groups = "drop"
  ) |>
  dplyr::arrange(dplyr::desc(media))
readr::write_csv(desc_macro,
                 file.path(OUT_TABLES, "pm25_descritivo_macro_2010_2024.csv"),
                 na = "")
desc_geral <- tibble::tibble(
  meses_macro = nrow(pm),
  media = mean(pm$pm25_mensal),
  min = min(pm$pm25_mensal),
  max = max(pm$pm25_mensal),
  macro_maior = desc_macro$macro_regiao[1],
  media_maior = desc_macro$media[1],
  macro_menor = desc_macro$macro_regiao[nrow(desc_macro)],
  media_menor = desc_macro$media[nrow(desc_macro)]
)
readr::write_csv(desc_geral,
                 file.path(OUT_TABLES, "pm25_descritivo_geral_2010_2024.csv"),
                 na = "")

# ------------------------- dois poluentes -----------------------------------
fit_two_pollutant_dlnm <- function(dat, outcome, temp = "temp_med",
                                   pm = "pm25_mensal",
                                   pm_argvar = c("ns", "lin"),
                                   df_temp = 4, df_temp_lag = 3,
                                   df_pm_exp = 3, df_pm_lag = 3,
                                   lag_max = 14,
                                   nw_hac = FALSE) {
  pm_argvar <- match.arg(pm_argvar)
  cb_t <- dlnm::crossbasis(
    dat[[temp]], lag = lag_max,
    argvar = list(fun = "ns", df = df_temp),
    arglag = list(fun = "ns", knots = dlnm::logknots(lag_max, df = df_temp_lag))
  )
  argvar_pm <- if (pm_argvar == "ns") list(fun = "ns", df = df_pm_exp) else list(fun = "lin")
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
  i01 <- idx_q(exp_q[["1%"]]); i99 <- idx_q(exp_q[["99%"]])
  idx_cb <- grep("^cb_t", names(stats::coef(model)))
  p_temp <- tryCatch({
    beta <- stats::coef(model)[idx_cb]
    vc <- stats::vcov(model)[idx_cb, idx_cb, drop = FALSE]
    stat <- drop(t(beta) %*% solve(vc) %*% beta)
    stats::pchisq(stat, df = length(idx_cb), lower.tail = FALSE)
  }, error = function(e) NA_real_)
  list(
    rr_p01 = pred$allRRfit[i01], rr_p99 = pred$allRRfit[i99],
    p_temp = p_temp, n_events = sum(dat[[outcome]], na.rm = TRUE),
    cor_temp_pm = stats::cor(dat[[temp]], dat[[pm]], use = "complete.obs")
  )
}

# ------------------------- ajustes ------------------------------------------
outcomes <- c("internacoes_i60_i69", "obitos_i60_i69")
resultados <- list()

for (regiao in MACRORREGIOES) {
  d <- dplyr::filter(dat, macro_regiao == regiao)
  for (outcome in outcomes) {
    # base sem MP2.5, com referência P50, para comparação justa
    base_fit <- fit_dlnm_one(
      dat = d, outcome = outcome, exposure = "temp_med",
      use_mmt = FALSE, nw_hac = FALSE
    )
    base_p01 <- base_fit$pred$allRRfit[which.min(abs(
      base_fit$pred$predvar - stats::quantile(d$temp_med, 0.01, na.rm = TRUE)))]
    base_p99 <- base_fit$pred$allRRfit[which.min(abs(
      base_fit$pred$predvar - stats::quantile(d$temp_med, 0.99, na.rm = TRUE)))]
    for (forma in c("forma1_dois_poluentes", "forma2_lag_linear")) {
      argvar <- if (forma == "forma1_dois_poluentes") "ns" else "lin"
      fit <- fit_two_pollutant_dlnm(d, outcome, pm_argvar = argvar)
      if (is.null(fit)) next
      resultados[[length(resultados) + 1]] <- tibble::tibble(
        forma = forma,
        variante = if (argvar == "ns") "MP2,5 ns(df=3), lag spline" else "MP2,5 linear, lag spline",
        macro_regiao = regiao, desfecho = outcome, exposicao = "temp_med",
        rr_p01 = fit$rr_p01, rr_p99 = fit$rr_p99,
        rr_p01_base = base_p01, rr_p99_base = base_p99,
        p_exposicao = fit$p_temp, n_eventos = fit$n_events,
        cor_temp_pm25 = fit$cor_temp_pm
      )
    }
    for (var_pm in c("pm25_lag0", "pm25_ma0_3", "pm25_ma0_7", "pm25_ma0_14")) {
      fit <- fit_dlnm_one(
        dat = d, outcome = outcome, exposure = "temp_med",
        use_mmt = FALSE, nw_hac = FALSE,
        extra_covariates = var_pm
      )
      if (is.null(fit)) next
      pv <- fit$pred$predvar
      i01 <- which.min(abs(pv - stats::quantile(d$temp_med, 0.01, na.rm = TRUE)))
      i99 <- which.min(abs(pv - stats::quantile(d$temp_med, 0.99, na.rm = TRUE)))
      resultados[[length(resultados) + 1]] <- tibble::tibble(
        forma = "forma3_lags_fixos", variante = var_pm,
        macro_regiao = regiao, desfecho = outcome, exposicao = "temp_med",
        rr_p01 = fit$pred$allRRfit[i01], rr_p99 = fit$pred$allRRfit[i99],
        rr_p01_base = base_p01, rr_p99_base = base_p99,
        p_exposicao = fit$p_association, n_eventos = fit$n_events,
        cor_temp_pm25 = stats::cor(d$temp_med, d[[var_pm]], use = "complete.obs")
      )
    }
  }
}

res <- dplyr::bind_rows(resultados) |>
  dplyr::mutate(
    ratio_p01 = rr_p01 / rr_p01_base,
    ratio_p99 = rr_p99 / rr_p99_base,
    mudanca_p01 = abs(log(ratio_p01)) > log(1.10),
    mudanca_p99 = abs(log(ratio_p99)) > log(1.10)
  )
readr::write_csv(res, file.path(OUT_TABLES, "sensibilidade_pm25_2010_2024.csv"),
                 na = "")

resumo <- res |>
  dplyr::group_by(forma, variante, desfecho) |>
  dplyr::summarise(
    n_modelos = dplyr::n(),
    n_mudanca_p01 = sum(mudanca_p01, na.rm = TRUE),
    n_mudanca_p99 = sum(mudanca_p99, na.rm = TRUE),
    mediana_ratio_p01 = median(ratio_p01, na.rm = TRUE),
    mediana_ratio_p99 = median(ratio_p99, na.rm = TRUE),
    max_ratio_p01 = max(ratio_p01, na.rm = TRUE),
    min_ratio_p01 = min(ratio_p01, na.rm = TRUE),
    max_ratio_p99 = max(ratio_p99, na.rm = TRUE),
    min_ratio_p99 = min(ratio_p99, na.rm = TRUE),
    .groups = "drop"
  ) |>
  dplyr::arrange(forma, desfecho)
readr::write_csv(resumo,
                 file.path(OUT_TABLES, "sensibilidade_pm25_resumo_2010_2024.csv"),
                 na = "")

cat("\nDescritivo MP2,5 2010-2024:\n")
print(as.data.frame(desc_geral), row.names = FALSE)
cat("\nResumo PM2,5:\n")
print(as.data.frame(resumo), row.names = FALSE)
log_msg("INFO", "Modelos PM2,5 ajustados: ", nrow(res))
