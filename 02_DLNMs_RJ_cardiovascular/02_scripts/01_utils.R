# 01_utils.R — Funções utilitárias reutilizáveis

`%||%` <- function(a, b) if (is.null(a)) b else a

#' Escrever CSV com auditoria básica (UTF-8, sem nomes de linha)
write_csv_audit <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  readr::write_csv(as.data.frame(x), path, na = "")
  invisible(path)
}

#' Salvar RDS criando diretório
save_rds_audit <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  saveRDS(x, path)
  invisible(path)
}

#' Converter datas do SIH (AAAAMMDD) e do SIM (DDMMAAAA)
parse_date_sih <- function(x) {
  x <- as.character(x)
  out <- as.Date(x, format = "%Y%m%d")
  # Fallback para formatos com hífen ou separadores
  bad <- is.na(out) & !is.na(x) & nzchar(x)
  if (any(bad)) {
    out[bad] <- suppressWarnings(as.Date(x[bad]))
  }
  out
}

parse_date_sim <- function(x) {
  x <- as.character(x)
  out <- as.Date(x, format = "%d%m%Y")
  bad <- is.na(out) & !is.na(x) & nzchar(x)
  if (any(bad)) {
    out[bad] <- suppressWarnings(as.Date(x[bad]))
  }
  out
}

#' Normalizar código CID-10 para 3 caracteres
cid3 <- function(x) {
  out <- toupper(trimws(as.character(x)))
  out <- gsub("[^A-Z0-9]", "", out)
  substr(out, 1, 3)
}

#' Normalizar município IBGE de 6 dígitos
normalize_ibge6 <- function(x) {
  x <- as.character(x)
  x <- gsub("[^0-9]", "", x)
  x <- substr(x, 1, 6)
  ifelse(nchar(x) == 6, x, NA_character_)
}

#' Mapear CID-10 para grupo cardiovascular não cerebrovascular
#' Retorna NA para códigos fora de I00–I99 e "cerebrovascular" para I60–I69.
group_cardiovascular <- function(cid) {
  out <- rep(NA_character_, length(cid))
  for (g in names(CARDIO_GRUPOS)) {
    out[cid %in% CARDIO_GRUPOS[[g]]] <- g
  }
  out[cid %in% CID_CEREBRO] <- "cerebrovascular"
  out
}

#' Rótulo legível de um grupo
label_grupo <- function(g) {
  unname(CARDIO_LABELS[g]) |>
    (\(x) ifelse(is.na(x), g, x))()
}

#' Feriados nacionais e estaduais do RJ (idêntico à frente 01)
get_brazilian_holidays <- function(years) {
  easter_date <- function(yr) {
    a <- yr %% 19; b <- yr %/% 100; c <- yr %% 100
    d <- b %/% 4; e <- b %% 4
    f <- (b + 8) %/% 25
    g <- (b - f + 1) %/% 3
    h <- (19 * a + b - d - g + 15) %% 30
    i <- c %/% 4; k <- c %% 4
    l <- (32 + 2 * e + 2 * i - h - k) %% 7
    m <- (a + 11 * h + 22 * l) %/% 451
    month <- (h + l - 7 * m + 114) %/% 31
    day <- ((h + l - 7 * m + 114) %% 31) + 1
    as.Date(sprintf("%04d-%02d-%02d", yr, month, day))
  }
  fixed_holidays <- function(yr) {
    dates <- as.Date(c(
      sprintf("%d-01-01", yr), sprintf("%d-04-21", yr),
      sprintf("%d-05-01", yr), sprintf("%d-09-07", yr),
      sprintf("%d-10-12", yr), sprintf("%d-11-02", yr),
      sprintf("%d-11-15", yr), sprintf("%d-12-25", yr),
      sprintf("%d-04-23", yr)  # São Jorge (RJ)
    ))
    if (yr <= 2023) dates <- c(dates, as.Date(sprintf("%d-11-20", yr)))
    dates
  }
  all_dates <- character()
  for (yr in years) {
    easter <- easter_date(yr)
    carnival <- easter - 47
    all_dates <- c(
      all_dates,
      as.character(carnival), as.character(carnival - 1),
      as.character(easter - 2), as.character(easter + 60),
      as.character(fixed_holidays(yr))
    )
  }
  sort(as.Date(unique(all_dates)))
}

#' Índice de calor de Rothfusz (usado apenas como exposição secundária,
#' quando explicitamente solicitado). Retorna graus Celsius.
heat_index_rothfusz_c <- function(temp_c, rh) {
  # Converter para Fahrenheit, aplicar Rothfusz e voltar para Celsius.
  # A fórmula é válida para T > 27 °C; fora disso, retorna a temperatura.
  t_f <- temp_c * 9 / 5 + 32
  hi_f <- -42.379 + 2.04901523 * t_f + 10.14333127 * rh -
    0.22475541 * t_f * rh - 0.00683783 * t_f^2 -
    0.05481717 * rh^2 + 0.00122874 * t_f^2 * rh +
    0.00085282 * t_f * rh^2 - 0.00000199 * t_f^2 * rh^2
  hi_c <- (hi_f - 32) * 5 / 9
  ifelse(is.na(temp_c) | is.na(rh) | temp_c < 27, temp_c, hi_c)
}

#' Extrair resíduos e diagnósticos de um modelo DLNM
diagnose_fit <- function(fit, region, outcome, exposure) {
  res <- residuals(fit$model, type = "deviance")
  dw <- tryCatch(lmtest::dwtest(res ~ 1, alternative = "two.sided"),
                 error = function(e) list(statistic = NA_real_, p.value = NA_real_))
  acf_vals <- stats::acf(res, plot = FALSE, lag.max = 14, na.action = na.pass)
  lb <- tryCatch(stats::Box.test(res, lag = 14, type = "Ljung-Box"),
                 error = function(e) list(statistic = NA_real_, p.value = NA_real_))
  tibble::tibble(
    macro_regiao = region,
    desfecho = outcome,
    exposicao = exposure,
    dw_statistic = as.numeric(dw$statistic),
    dw_pvalue = as.numeric(dw$p.value),
    acf_lag1 = as.numeric(acf_vals$acf[2]),
    acf_lag7 = as.numeric(acf_vals$acf[8]),
    acf_lag14 = as.numeric(acf_vals$acf[15]),
    lb_statistic = as.numeric(lb$statistic),
    lb_pvalue = as.numeric(lb$p.value),
    n_residuos = length(res),
    dispersao = fit$dispersion,
    alerta_convergencia = fit$alerta_convergencia
  )
}

#' Trapezoidal AUC do excesso de RR
trapezoid_auc <- function(x, y) {
  y_excess <- pmax(y - 1, 0)
  n <- length(x)
  if (n < 2) return(0)
  sum((x[2:n] - x[1:(n - 1)]) * (y_excess[2:n] + y_excess[1:(n - 1)])) / 2
}

#' Verificar pacotes necessários
check_packages <- function(pkgs) {
  missing <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing) > 0) {
    stop("Pacotes ausentes: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  invisible(TRUE)
}

#' Formatar IC95%
fmt_ci <- function(est, low, high, digits = 2) {
  sprintf(paste0("%.", digits, "f (%.", digits, "f–%.", digits, "f)"),
          est, low, high)
}

#' Converter log-RR em RR com IC
exp_ci <- function(log_rr, se) {
  list(rr = exp(log_rr), low = exp(log_rr - 1.96 * se),
       high = exp(log_rr + 1.96 * se))
}