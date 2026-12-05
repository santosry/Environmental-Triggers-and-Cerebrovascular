#!/usr/bin/env Rscript
# rerun_principal_corrigido.R — Reexecução corrigida da análise principal DLNM
# =============================================================================
# Reajusta os 128 modelos da frente cerebrovascular (2010–2024) com:
#   - três estratégias de centragem explícitas (MMT P10–P90, MMT irrestrito, P50);
#   - erro HAC de Newey–West propagado por gradiente delta CORRETO;
#   - fallback binomial negativa (dispersão > 3) igual ao pipeline original.
#
# Entrada: 01_DLNMs_RJ_cerebrovascular/data_processed/dataset_dlnm_macrorregiao.rds
#          .../04_REANALISE_2010_2024/scripts/combinacoes_128_modelos_originais.csv
# Saída:   AUDITORIA_RBEPID_2026/resultados/*.csv

suppressPackageStartupMessages({
  library(dlnm); library(splines); library(MASS); library(sandwich)
  library(dplyr); library(readr); library(tibble); library(purrr); library(stringr)
})

args <- commandArgs(trailingOnly = FALSE)
hit <- grep("^--file=", args, value = TRUE)
SCRIPT_DIR <- if (length(hit) > 0) dirname(normalizePath(sub("^--file=", "", hit[1]),
                                                         winslash = "/", mustWork = TRUE)) else getwd()
ROOT <- normalizePath(file.path(SCRIPT_DIR, ".."), winslash = "/", mustWork = TRUE)
source(file.path(SCRIPT_DIR, "correcoes", "dlnm_core_corrigido.R"))

DATA <- file.path(ROOT, "01_DLNMs_RJ_cerebrovascular", "data_processed",
                  "dataset_dlnm_macrorregiao.rds")
COMBOS <- file.path(ROOT, "01_DLNMs_RJ_cerebrovascular", "04_REANALISE_2010_2024",
                    "scripts", "combinacoes_128_modelos_originais.csv")
OUT <- file.path(SCRIPT_DIR, "resultados")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)

cat("Início:", format(Sys.time()), "\n")
cat("ROOT:", ROOT, "\n")

dat_all <- readRDS(DATA)
dat <- dat_all |>
  dplyr::filter(data >= as.Date("2010-01-01"), data <= as.Date("2024-12-31")) |>
  dplyr::mutate(dow = factor(dow), feriado = as.logical(feriado),
                pandemia = as.logical(pandemia))
stopifnot(nrow(dat) == 9 * 5479)

combos <- readr::read_csv(COMBOS, show_col_types = FALSE)
cat("Combinações:", nrow(combos), "| linhas 2010-2024:", nrow(dat), "\n")
cat("Totais: internações =", sum(dat$internacoes_i60_i69),
    "| óbitos =", sum(dat$obitos_i60_i69), "\n")

# ---------------------------------------------------------------------------
# Ajuste UMA vez por célula (o modelo não depende da centragem) e predição
# nas três referências.
# ---------------------------------------------------------------------------
fit_one <- function(dd, outcome, exposure) {
  y <- dd[[outcome]]
  if (sum(y, na.rm = TRUE) < 50 || sum(y > 0, na.rm = TRUE) < 30) return(NULL)
  x <- dd[[exposure]]
  if (diff(range(x, na.rm = TRUE)) <= 0) return(NULL)

  cb <- dlnm::crossbasis(x, lag = 14,
                         argvar = list(fun = "ns", df = 4),
                         arglag = list(fun = "ns",
                                       knots = dlnm::logknots(14, df = 3)))
  comp <- if (exposure == "temp_med") "ur_med" else "temp_med"
  n_anos <- length(unique(dd$ano))
  covars <- paste0("splines::ns(tempo, df = ", 7 * n_anos, ")",
                   " + dow + feriado + pandemia + splines::ns(",
                   comp, ", df = 3)")
  form <- stats::as.formula(paste(outcome, "~ cb +", covars,
                                  "+ offset(offset_log_populacao)"))
  form_red <- stats::as.formula(paste(outcome, "~", covars,
                                      "+ offset(offset_log_populacao)"))

  warns <- character()
  m_qp <- tryCatch(withCallingHandlers(
    stats::glm(form, family = stats::quasipoisson(link = "log"), data = dd,
               na.action = stats::na.exclude,
               control = stats::glm.control(maxit = 50)),
    warning = function(w) { warns <<- c(warns, conditionMessage(w)); invokeRestart("muffleWarning") }
  ), error = function(e) NULL)
  if (is.null(m_qp)) return(NULL)

  disp <- sum(stats::residuals(m_qp, type = "pearson")^2, na.rm = TRUE) / m_qp$df.residual
  model <- m_qp; fam <- "quasipoisson"
  if (is.finite(disp) && disp > 3) {
    m_nb <- tryCatch(withCallingHandlers(
      MASS::glm.nb(form, data = dd, na.action = stats::na.exclude),
      warning = function(w) { warns <<- c(warns, conditionMessage(w)); invokeRestart("muffleWarning") }
    ), error = function(e) NULL)
    nb_ok <- !is.null(m_nb) && isTRUE(m_nb$converged) &&
      !any(grepl("converg|alternation|iteration|limit|step", warns, ignore.case = TRUE))
    if (nb_ok) { model <- m_nb; fam <- "negative_binomial" }
  }

  red <- tryCatch({
    if (fam == "negative_binomial") {
      withCallingHandlers(MASS::glm.nb(form_red, data = dd,
                                       na.action = stats::na.exclude),
                          warning = function(w) invokeRestart("muffleWarning"))
    } else {
      stats::glm(form_red, family = stats::quasipoisson(link = "log"), data = dd,
                 na.action = stats::na.exclude)
    }
  }, error = function(e) NULL)

  p_assoc <- NA_real_
  if (!is.null(red)) {
    p_assoc <- tryCatch({
      test <- if (fam == "negative_binomial") "Chisq" else "F"
      tab <- stats::anova(red, model, test = test)
      pcol <- grep("^Pr", names(tab), value = TRUE)[1]
      as.numeric(tail(tab[[pcol]], 1))
    }, error = function(e) NA_real_)
  }
  if (!is.finite(p_assoc)) {
    p_assoc <- tryCatch({
      idx <- grep("^cb", names(stats::coef(model)))
      b <- stats::coef(model)[idx]; v <- stats::vcov(model)[idx, idx, drop = FALSE]
      stats::pchisq(drop(t(b) %*% solve(v) %*% b), df = length(idx), lower.tail = FALSE)
    }, error = function(e) NA_real_)
  }

  # HAC (calculado uma única vez; independe da centragem)
  nw_cov <- tryCatch(sandwich::NeweyWest(model, lag = 21, prewhite = FALSE),
                     error = function(e) NULL)

  q <- c(0.001, 0.999)
  pred_at <- seq(stats::quantile(x, q[1], na.rm = TRUE),
                 stats::quantile(x, q[2], na.rm = TRUE), length.out = 80)
  p50 <- stats::quantile(x, 0.50, na.rm = TRUE)
  p10 <- stats::quantile(x, 0.10, na.rm = TRUE)
  p90 <- stats::quantile(x, 0.90, na.rm = TRUE)
  in_band <- pred_at >= p10 & pred_at <= p90

  pred_p50 <- dlnm::crosspred(cb, model, at = pred_at, cen = p50,
                              bylag = 1, cumul = TRUE)
  rr_p50 <- pred_p50$allRRfit
  mmt_irr <- pred_at[which.min(rr_p50)]
  mmt_band <- pred_at[which.min(ifelse(in_band, rr_p50, Inf))]

  cen_map <- c(mmt_p10_p90 = mmt_band, mmt_irrestrito = mmt_irr, p50 = p50)

  cb_idx <- grep("^cb", names(stats::coef(model)))

  res <- list()
  for (cen_ref in names(cen_map)) {
    cen <- cen_map[[cen_ref]]
    pr <- dlnm::crosspred(cb, model, at = pred_at, cen = cen,
                          bylag = 1, cumul = TRUE)
    rr <- pr$allRRfit
    i_max <- which.max(rr)
    x_max <- pred_at[i_max]
    se_hac <- NA_real_
    if (!is.null(nw_cov) && length(cb_idx) == ncol(cb)) {
      g <- grad_log_rr_cum(cb, x_max, cen)
      vc <- nw_cov[cb_idx, cb_idx, drop = FALSE]
      se_hac <- tryCatch(sqrt(as.numeric(t(g) %*% vc %*% g)), error = function(e) NA_real_)
    }
    se_model <- (log(pr$allRRhigh[i_max]) - log(pr$allRRlow[i_max])) / (2 * 1.96)
    res[[cen_ref]] <- tibble::tibble(
      cen_ref = cen_ref,
      cen = cen,
      cen_percentil = round(mean(x <= cen, na.rm = TRUE) * 100, 1),
      mmt_irrestrito = mmt_irr, mmt_p10_p90 = mmt_band,
      rr_max = rr[i_max], exposicao_rr_max = x_max,
      rr_max_low = pr$allRRlow[i_max], rr_max_high = pr$allRRhigh[i_max],
      se_log_rr_model = se_model, se_log_rr_hac = se_hac,
      rr_max_hac_low = exp(log(rr[i_max]) - 1.96 * se_hac),
      rr_max_hac_high = exp(log(rr[i_max]) + 1.96 * se_hac)
    )
  }
  dplyr::bind_rows(res) |>
    dplyr::mutate(familia = fam, dispersao = disp, p_associacao = p_assoc,
                  n_eventos = sum(y, na.rm = TRUE),
                  n_nonzero = sum(y > 0, na.rm = TRUE))
}

rows <- list()
k <- 0L
for (i in seq_len(nrow(combos))) {
  cc <- combos[i, ]
  dd <- dplyr::filter(dat, macro_regiao == cc$macro_regiao)
  k <- k + 1L
  if (k %% 16 == 0) cat("  ", k, "/", nrow(combos), "\n")
  fit <- tryCatch(fit_one(dd, cc$desfecho, cc$exposicao), error = function(e) NULL)
  if (is.null(fit)) next
  rows[[i]] <- fit |>
    dplyr::mutate(modelo_id = cc$modelo_id, macro_regiao = cc$macro_regiao,
                  desfecho = cc$desfecho, exposicao = cc$exposicao, .before = 1)
}
res <- dplyr::bind_rows(rows)
cat("Células ajustadas:", length(unique(res$modelo_id)), "/ 128\n")

# FDR (BH) por estratégia de centragem (sobre o p global, que é comum)
res <- res |>
  dplyr::group_by(cen_ref) |>
  dplyr::mutate(p_fdr = stats::p.adjust(p_associacao, method = "fdr"),
                fdr_significativo = p_fdr < 0.05) |>
  dplyr::ungroup()

readr::write_csv(res, file.path(OUT, "resultados_128_modelos_3_centragens.csv"), na = "")

# ---------------------------------------------------------------------------
# Resumo comparativo das 3 estratégias nos modelos FDR < 0,05 (referência P10–P90)
# ---------------------------------------------------------------------------
prim <- res |> dplyr::filter(cen_ref == "mmt_p10_p90")
sig_ids <- prim |> dplyr::filter(fdr_significativo) |> dplyr::pull(modelo_id)

comp <- res |>
  dplyr::filter(modelo_id %in% sig_ids) |>
  dplyr::select(modelo_id, macro_regiao, desfecho, exposicao, cen_ref,
                cen_percentil, rr_max, rr_max_low, rr_max_high,
                se_log_rr_hac, rr_max_hac_low, rr_max_hac_high, familia) |>
  tidyr::pivot_wider(names_from = cen_ref,
                     values_from = c(cen_percentil, rr_max, rr_max_low, rr_max_high,
                                     se_log_rr_hac, rr_max_hac_low, rr_max_hac_high))

readr::write_csv(comp, file.path(OUT, "comparacao_centragens_fdr005.csv"), na = "")

cat("\nModelos FDR < 0,05 (referência MMT P10–P90):", length(sig_ids), "\n")
cat("Resumo comparativo salvo.\n")

# ---------------------------------------------------------------------------
# Priorização corrigida (MMT P10–P90 como principal)
# ---------------------------------------------------------------------------
prio <- prim |>
  dplyr::mutate(
    flag_mmt_extremo = cen_percentil < 10 | cen_percentil > 90,
    flag_estimativa_extrema = rr_max > 5 | rr_max < 0.20,
    flag_ic_amplo = log(pmax(rr_max_high, 1e-9) / pmax(rr_max_low, 1e-9)) > log(20),
    flag_ic_exclui_1 = is.finite(rr_max_low) & rr_max_low > 1,
    flag_poucos_eventos = n_eventos < 500 | n_nonzero < 365,
    flag_magnitude = rr_max >= 1.10,
    n_flags = rowSums(cbind(flag_mmt_extremo, flag_estimativa_extrema,
                            flag_ic_amplo, flag_poucos_eventos), na.rm = TRUE),
    flag_critica = !fdr_significativo | flag_estimativa_extrema |
      flag_poucos_eventos | flag_ic_amplo | !flag_ic_exclui_1 | flag_mmt_extremo,
    categoria = dplyr::case_when(
      fdr_significativo & flag_ic_exclui_1 & flag_magnitude &
        !flag_critica & n_flags == 0 ~ "robusto",
      fdr_significativo & flag_ic_exclui_1 & flag_magnitude ~ "cautela",
      !fdr_significativo & rr_max >= 1.5 & !flag_estimativa_extrema &
        !flag_poucos_eventos & !flag_ic_amplo ~ "exploratorio_magnitude",
      TRUE ~ "nao_prioritario"
    )
  )

readr::write_csv(prio, file.path(OUT, "priorizacao_corrigida_2010_2024.csv"), na = "")

cat("\nCategorias corrigidas (MMT P10–P90):\n")
print(dplyr::count(prio, categoria) |> as.data.frame(), row.names = FALSE)

cat("\nRobustos:\n")
print(prio |> dplyr::filter(categoria == "robusto") |>
        dplyr::select(modelo_id, rr_max, rr_max_low, rr_max_high,
                      rr_max_hac_low, rr_max_hac_high, cen_percentil, p_fdr) |>
        as.data.frame(), row.names = FALSE)

cat("\nCautela:\n")
print(prio |> dplyr::filter(categoria == "cautela") |>
        dplyr::select(modelo_id, rr_max, rr_max_low, rr_max_high,
                      cen_percentil, p_fdr, n_flags) |>
        as.data.frame(), row.names = FALSE)

cat("\nFim:", format(Sys.time()), "\n")
