# test_dlnm_core.R — Testes unitários da implementação DLNM corrigida.
# =============================================================================
# Executa sobre DADOS SINTÉTICOS (não são resultados do estudo). O objetivo é
# validar o CÓDIGO (centragem, gradiente delta e estabilidade), não produzir
# estimativas epidemiológicas.
#
# Uso: Rscript test_dlnm_core.R
# =============================================================================

suppressPackageStartupMessages({
  library(dlnm); library(splines); library(MASS); library(sandwich)
  library(dplyr); library(tibble); library(purrr)
})

# caminho do arquivo corrigido
args <- commandArgs(trailingOnly = FALSE)
hit <- grep("^--file=", args, value = TRUE)
here <- if (length(hit) > 0) dirname(sub("^--file=", "", hit[1])) else getwd()
source(file.path(here, "..", "correcoes", "dlnm_core_corrigido.R"))

set.seed(20261204)

# ---------------------------------------------------------------------------
# 1. Gerador de dados sintéticos com resposta em "U" e defasagem decrescente
# ---------------------------------------------------------------------------
make_synthetic <- function(n = 5479) {
  data <- seq.Date(as.Date("2010-01-01"), length.out = n, by = "day")
  t <- seq_len(n)
  # temperatura com sazonalidade + ruído
  temp <- 23 + 5 * sin(2 * pi * (t - 120) / 365) + rnorm(n, 0, 2)
  ur   <- 70 + 12 * cos(2 * pi * (t - 200) / 365) + rnorm(n, 0, 6)
  ur   <- pmin(100, pmax(20, ur))

  # risco relativo "em U" centrado em 24°C, com defasagem média ~3 dias
  lag_w <- dlnm::logknots(14, df = 3)
  # efeito da exposição (curva em U)
  f_exp <- 0.006 * (temp - 24)^2
  # defasagem (peso decrescente simples), lag 0..14
  lag_wts <- c(0.05, 0.10, 0.15, 0.18, 0.16, 0.12, 0.09, 0.06,
               0.04, 0.02, 0.01, 0.008, 0.005, 0.003, 0.002)
  # média de exposição defasada ponderada (usa apenas dias passados válidos)
  temp_lag <- numeric(n)
  for (i in seq_len(n)) {
    idx <- i - 0:14
    valid <- idx >= 1
    w <- lag_wts[valid]
    temp_lag[i] <- sum(temp[idx[valid]] * w) / sum(w)
  }
  log_rr <- 0.006 * (temp_lag - 24)^2
  pop <- 100000
  mu <- pop * exp(log_rr) / 1000   # escala arbitrária
  mu <- pmax(mu, 0.01)
  y <- rnbinom(n, size = 0.8, mu = mu)

  tibble::tibble(
    data = data,
    ano = as.integer(format(data, "%Y")),
    tempo = as.numeric(data - data[1]),
    dow = factor(weekdays(data)),
    feriado = as.logical(FALSE),
    pandemia = as.logical(data >= as.Date("2020-03-01") & data <= as.Date("2022-12-31")),
    temp_med = temp,
    ur_med = ur,
    offset_log_populacao = log(pop),
    internacoes_i60_i69 = as.integer(y)
  )
}

dat <- make_synthetic()
cat("Série sintética:", nrow(dat), "dias; eventos =", sum(dat$internacoes_i60_i69), "\n")

results <- list()

# ---------------------------------------------------------------------------
# 2. Ajuste nas três estratégias de centragem
# ---------------------------------------------------------------------------
fits <- list(
  irr = fit_dlnm_corrigido(dat, "internacoes_i60_i69", "temp_med", cen_ref = "mmt_irrestrito"),
  p1090 = fit_dlnm_corrigido(dat, "internacoes_i60_i69", "temp_med", cen_ref = "mmt_p10_p90"),
  p50 = fit_dlnm_corrigido(dat, "internacoes_i60_i69", "temp_med", cen_ref = "p50")
)

results$centragem <- tibble::tibble(
  cen_ref = names(fits),
  cen = vapply(fits, function(f) f$cen, numeric(1)),
  cen_percentil = vapply(fits, function(f) f$cen_percentil, numeric(1)),
  rr_max = vapply(fits, function(f) f$rr_max, numeric(1)),
  se_hac = vapply(fits, function(f) f$se_log_rr_hac, numeric(1))
)
cat("\n[centragem]\n"); print(as.data.frame(results$centragem), row.names = FALSE)

stopifnot(!any(is.na(fits$irr$cen)), !any(is.na(fits$p1090$cen)))

# MMT restrito deve estar dentro de [P10, P90]
p10 <- quantile(dat$temp_med, 0.10); p90 <- quantile(dat$temp_med, 0.90)
cat("\nP10 =", p10, "| P90 =", p90, "| MMT p10-p90 =", fits$p1090$mmt_p10_p90, "\n")
stopifnot(fits$p1090$mmt_p10_p90 >= p10 - 1e-8,
          fits$p1090$mmt_p10_p90 <= p90 + 1e-8)

# MMT (posição do mínimo) deve ser igual entre as estratégias de MMT,
# pois a localização do mínimo é invariante à centragem.
stopifnot(abs(fits$irr$mmt_irrestrito - fits$p1090$mmt_irrestrito) < 1e-6)

# ---------------------------------------------------------------------------
# 3. Gradiente delta: analítico vs. numérico
# ---------------------------------------------------------------------------
f <- fits$p1090
g_an <- grad_log_rr_cum(f$cb, f$exposicao_rr_max, f$cen)
g_num <- grad_log_rr_cum_numeric(f$cb, f$model, f$exposicao_rr_max, f$cen,
                                 pred_at = f$pred$predvar)
rel_err <- max(abs(g_an - g_num)) / max(abs(g_num))
cat("\n[gradiente] max |analitico - numerico| / max |numerico| =", rel_err, "\n")
stopifnot(rel_err < 1e-4)

# gradiente deve ter comprimento igual ao número de coeficientes do cross-basis
cb_idx <- grep("^cb", names(coef(f$model)))
cat("n coef cross-basis =", length(cb_idx), "| ncol cb =", ncol(f$cb),
    "| len grad =", length(g_an), "\n")
stopifnot(length(g_an) == length(cb_idx), length(cb_idx) == ncol(f$cb))

# ---------------------------------------------------------------------------
# 4. Erro HAC deve ser finito e positivo
# ---------------------------------------------------------------------------
cat("\nSE HAC (log-RR) =", f$se_log_rr_hac, "| SE modelo =", f$se_log_rr_model, "\n")
stopifnot(is.finite(f$se_log_rr_hac), f$se_log_rr_hac > 0)

# ---------------------------------------------------------------------------
# 5. Bootstrap do MMT (pequeno, apenas para validar execução)
# ---------------------------------------------------------------------------
boot <- bootstrap_mmt(dat, "internacoes_i60_i69", "temp_med", B = 30,
                      block = 7, cen_ref = "mmt_p10_p90")
cat("\n[bootstrap MMT] replicações válidas =", sum(!is.na(boot$mmt)), "/ 30\n")
cat("MMT mediano (bootstrap) =", median(boot$mmt, na.rm = TRUE),
    "| IQR =", IQR(boot$mmt, na.rm = TRUE), "\n")

# ---------------------------------------------------------------------------
# 6. Sensibilidade à grade de predição
# ---------------------------------------------------------------------------
grid <- mmt_grid_sensitivity(dat, "internacoes_i60_i69", "temp_med",
                             n_points = c(40, 80, 160))
cat("\n[sensibilidade de grade]\n"); print(as.data.frame(grid), row.names = FALSE)

cat("\nTodos os testes unitários passaram.\n")
