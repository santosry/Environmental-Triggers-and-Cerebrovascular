source("00_config.R"); source("01_utils.R")
suppressPackageStartupMessages({library(dplyr)})
res <- readr::read_csv(file.path(DIRS$tabelas,"pm25_tres_formas.csv"), show_col_types=FALSE)
primario <- dplyr::bind_rows(
  readr::read_csv(file.path(DIRS$tabelas,"tabela_resumo_dlnm_cardio.csv"),show_col_types=FALSE),
  readr::read_csv(file.path(DIRS$tabelas,"tabela_resumo_dlnm_cerebro.csv"),show_col_types=FALSE)
) |> dplyr::select(modelo_id, dominio, macro_regiao, desfecho, exposicao, rr_p01_primario=rr_p01, rr_p99_primario=rr_p99)
res$modelo_id <- vapply(seq_len(nrow(res)), function(i) janitor::make_clean_names(paste(res$macro_regiao[i], res$desfecho[i], res$exposicao[i], sep="__")), character(1))
res <- res |> dplyr::select(-any_of(c("rr_p01_primario","rr_p99_primario","ratio_p01","ratio_p99","mudanca_p01","mudanca_p99"))) |>
  dplyr::left_join(primario, by=c("modelo_id","dominio","macro_regiao","desfecho","exposicao")) |>
  dplyr::mutate(ratio_p01=rr_p01/rr_p01_primario, ratio_p99=rr_p99/rr_p99_primario,
    mudanca_p01=abs(log(ratio_p01))>log(1.10), mudanca_p99=abs(log(ratio_p99))>log(1.10))
write_csv_audit(res, file.path(DIRS$tabelas,"pm25_tres_formas.csv"))
resumo <- res |> dplyr::group_by(forma,variante,dominio,desfecho) |>
  dplyr::summarise(n_modelos=dplyr::n(), n_mudanca_p01=sum(mudanca_p01,na.rm=TRUE), n_mudanca_p99=sum(mudanca_p99,na.rm=TRUE),
    mediana_ratio_p01=median(ratio_p01,na.rm=TRUE), mediana_ratio_p99=median(ratio_p99,na.rm=TRUE),
    max_ratio_p01=max(ratio_p01,na.rm=TRUE), min_ratio_p01=min(ratio_p01,na.rm=TRUE),
    kappa_mediana=median(kappa_crossbasis,na.rm=TRUE), cor_mediana=median(cor_temp_pm25,na.rm=TRUE),
    n_aliased=sum(aliased %in% TRUE,na.rm=TRUE), .groups="drop") |> dplyr::arrange(forma,dominio,desfecho)
write_csv_audit(resumo, file.path(DIRS$tabelas,"pm25_tres_formas_resumo.csv"))
colin <- res |> dplyr::select(forma,variante,dominio,macro_regiao,desfecho,kappa_modelo,kappa_crossbasis,cor_temp_pm25,aliased) |> dplyr::distinct()
write_csv_audit(colin, file.path(DIRS$tabelas,"pm25_colinearidade.csv"))
cat("ok",nrow(res),"\n"); print(as.data.frame(resumo), row.names=FALSE)
