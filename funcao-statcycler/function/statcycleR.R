# FUNÇÃO PARA CICLICIDADE 

# Objetivo 

# Identificar, para cada indivíduo e comportamento, qual valor de ciclo (24 a 30 dias) melhor explica o padrão comportamental — com base no menor AIC e significância estatística. 

## FUNÇÃO COMPLETA 

# Configurar paralelização para usar todos os cores disponíveis (ou especifique)

testa_ciclo_melhorada <- function(df, 
                                  ciclo_range = 24:30, 
                                  modelo_familia = "auto", 
                                  id_individuo = "identificacao",
                                  testar_glmm = TRUE,
                                  plot = TRUE) {
  
  library(dplyr)
  library(purrr)
  library(ggplot2)
  library(glmmTMB)
  library(MASS)
  
  # 🔎 Checagens iniciais
  if (!("frequencia" %in% names(df)) | !("data" %in% names(df))) {
    return(list(erro = "Colunas 'frequencia' e 'data' são obrigatórias"))
  }
  
  if (!inherits(df$data, "Date")) {
    df$data <- as.Date(df$data)
    if (any(is.na(df$data))) return(list(erro = "Conversão de 'data' falhou"))
  }
  
  df <- df %>% filter(!is.na(frequencia), !is.na(data))
  if (nrow(df) < 10) return(list(erro = "Poucos dados no grupo"))
  
  if (all(df$frequencia == 0)) return(list(erro = "Todos os valores de frequencia são zero"))
  if (length(unique(df$frequencia)) == 1) return(list(erro = "Sem variação em frequencia"))
  
  dias_desde_inicio <- as.numeric(df$data - min(df$data))
  if (all(dias_desde_inicio == 0)) return(list(erro = "Sem variação em datas"))
  
  prop_zeros <- mean(df$frequencia == 0)
  
  # --- Função interna para rodar cada ciclo ---
  rodar_ciclo <- function(ciclo_dias) {
    message("Testando ciclo de ", ciclo_dias, " dias")
    
    dia_ciclo <- dias_desde_inicio %% ciclo_dias
    angulo <- 2 * pi * dia_ciclo / ciclo_dias
    seno_ciclo <- sin(angulo)
    cosseno_ciclo <- cos(angulo)
    
    df_ciclo <- df %>% 
      mutate(dia_ciclo = dia_ciclo,
             seno_ciclo = seno_ciclo,
             cosseno_ciclo = cosseno_ciclo)
    
    modelos <- list()
    aics <- c()
    tipos <- c()
    dispersao <- NA
    
    # ---- Poisson ----
    modelo_poisson <- try(glm(frequencia ~ seno_ciclo + cosseno_ciclo, 
                              family = poisson, data = df_ciclo, na.action = na.omit), silent = TRUE)
    if (!inherits(modelo_poisson, "try-error")) {
      dispersao <- sum(residuals(modelo_poisson, type = "pearson")^2) / modelo_poisson$df.residual
      modelos$poisson <- modelo_poisson
      aics["poisson"] <- AIC(modelo_poisson)
      tipos["poisson"] <- "poisson"
    }
    
    # ---- Quasi-Poisson ----
    if (modelo_familia == "quasipoisson" || (modelo_familia == "auto" && !is.na(dispersao) && dispersao > 1.5)) {
      modelo_quasi <- try(glm(frequencia ~ seno_ciclo + cosseno_ciclo, 
                              family = quasipoisson, data = df_ciclo, na.action = na.omit), silent = TRUE)
      if (!inherits(modelo_quasi, "try-error")) {
        modelos$quasipoisson <- modelo_quasi
        aics["quasipoisson"] <- NA
        tipos["quasipoisson"] <- "quasipoisson"
      }
    }
    
    # ---- Neg Binomial ----
    if (modelo_familia == "neg_binomial" || (modelo_familia == "auto" && !is.na(dispersao) && dispersao > 2)) {
      modelo_nb <- try(MASS::glm.nb(frequencia ~ seno_ciclo + cosseno_ciclo, 
                                    data = df_ciclo, na.action = na.omit), silent = TRUE)
      if (!inherits(modelo_nb, "try-error")) {
        modelos$neg_binomial <- modelo_nb
        aics["neg_binomial"] <- AIC(modelo_nb)
        tipos["neg_binomial"] <- "neg_binomial"
      }
    }
    
    # ---- Zero Inflated ----
    if (requireNamespace("glmmTMB", quietly = TRUE) && 
        (modelo_familia == "zero_inflated" || 
         (modelo_familia == "auto" && !is.na(dispersao) && dispersao > 1.5 && prop_zeros > 0.3))) {
      formula_zi <- as.formula("frequencia ~ seno_ciclo + cosseno_ciclo")
      modelo_zi <- try(glmmTMB(formula_zi, ziformula = ~1, family = nbinom2, 
                               data = df_ciclo, na.action = na.omit), silent = TRUE)
      if (!inherits(modelo_zi, "try-error")) {
        modelos$zero_inflated <- modelo_zi
        aics["zero_inflated"] <- AIC(modelo_zi)
        tipos["zero_inflated"] <- "zero_inflated"
      }
    }
    
    # ---- GLMM ----
    if (!is.null(id_individuo) && testar_glmm && id_individuo %in% names(df_ciclo)) {
      formula_glmm <- as.formula(paste0("frequencia ~ seno_ciclo + cosseno_ciclo + (1|", id_individuo, ")"))
      modelo_misto <- try(glmmTMB(formula_glmm, family = nbinom2, 
                                  data = df_ciclo, na.action = na.omit), silent = TRUE)
      if (!inherits(modelo_misto, "try-error")) {
        modelos$glmm <- modelo_misto
        aics["glmm"] <- AIC(modelo_misto)
        tipos["glmm"] <- "glmm"
      }
    }
    
    # ---- Seleção final ----
    if (length(aics) > 0) {
      modelo_escolhido <- names(which.min(aics))
      modelo_final <- modelos[[modelo_escolhido]]
      tipo_modelo <- tipos[[modelo_escolhido]]
    } else if ("quasipoisson" %in% names(modelos)) {
      modelo_final <- modelos$quasipoisson
      tipo_modelo <- "quasipoisson"
    } else {
      return(NULL)
    }
    
    # ---- Extração segura ----
    if (inherits(modelo_final, "glmmTMB")) {
      resumo <- summary(modelo_final)
      pvals <- tryCatch(resumo$coefficients$cond[, "Pr(>|z|)"], error = function(e) return(NA))
      coefs <- tryCatch(resumo$coefficients$cond[, "Estimate"], error = function(e) return(NA))
      residuos <- tryCatch(residuals(modelo_final, type = "pearson"), error = function(e) return(NA))
      valores_ajustados <- tryCatch(predict(modelo_final), error = function(e) return(NA))
    } else {
      resumo <- summary(modelo_final)
      pvals <- tryCatch(resumo$coefficients[, 4], error = function(e) return(NA))
      coefs <- tryCatch(resumo$coefficients[, 1], error = function(e) return(NA))
      residuos <- tryCatch(residuals(modelo_final, type = "pearson"), error = function(e) return(NA))
      valores_ajustados <- tryCatch(fitted(modelo_final), error = function(e) return(NA))
    }
    
    if (anyNA(pvals)) return(NULL)
    
    autocor <- tryCatch(acf(residuos, plot = FALSE)$acf[2], error = function(e) return(NA))
    desvio_residuos <- sd(residuos, na.rm = TRUE)
    aic_base <- if (!is.null(aics[tipo_modelo])) aics[tipo_modelo] else NA
    aic_penalizado <- if (!is.na(aic_base)) {
      aic_base + 10 * abs(autocor) + 2 * desvio_residuos
    } else {
      NA
    }
    
    list(
      modelo = modelo_final,
      tipo_modelo = tipo_modelo,
      ciclo_dias = ciclo_dias,
      dispersao = round(dispersao, 3),
      significativo = any(pvals[c("seno_ciclo", "cosseno_ciclo")] < 0.05),
      p_seno = pvals["seno_ciclo"],
      p_cosseno = pvals["cosseno_ciclo"],
      coef_seno = coefs["seno_ciclo"],
      coef_cosseno = coefs["cosseno_ciclo"],
      AIC = aic_base,
      AIC_penalizado = round(aic_penalizado, 3),
      residuos = residuos,
      fitted = valores_ajustados,
      autocor_resid = round(autocor, 3),
      sd_resid = round(desvio_residuos, 3)
    )
  }
  
  # ---- Loop sobre ciclos ----
  resultados <- map(ciclo_range, ~ tryCatch(rodar_ciclo(.x), error = function(e) NULL))
  resultados <- resultados[!sapply(resultados, is.null)]
  if (length(resultados) == 0) return(list(erro = "Nenhum modelo pôde ser ajustado"))
  
  res_filtrados <- resultados[!sapply(resultados, function(x) is.na(x$AIC_penalizado))]
  if (length(res_filtrados) == 0) return(list(erro = "Nenhum modelo com resíduos utilizáveis"))
  
  ordenados_por_residuo <- res_filtrados[order(sapply(res_filtrados, function(x) abs(x$autocor_resid)))]
  top_residuos <- head(ordenados_por_residuo, 3)
  resultado_final <- top_residuos[[which.min(sapply(top_residuos, function(x) x$AIC_penalizado))]]
  
  # ---- Plot opcional ----
  if (plot) {
    ciclos <- sapply(resultados, function(x) x$ciclo_dias)
    pvals_seno <- sapply(resultados, function(x) x$p_seno)
    pvals_cosseno <- sapply(resultados, function(x) x$p_cosseno)
    dfs <- data.frame(ciclo = ciclos, p_seno = pvals_seno, p_cosseno = pvals_cosseno)
    print(
      ggplot(dfs, aes(x = ciclo)) + 
        geom_line(aes(y = p_seno), color = "blue") +
        geom_line(aes(y = p_cosseno), color = "red") +
        geom_hline(yintercept = 0.05, linetype = "dashed") +
        labs(title = "p-values dos termos seno e cosseno para diferentes ciclos",
             y = "p-value", x = "Duração do ciclo (dias)") +
        theme_minimal()
    )
  }
  
  return(resultado_final)
}



# === TESTAR CICLOS VARIADOS COM A NOVA FUNÇÃO COMPLETA === #

ciclos_testar <- 24:30  # ou 21:26 para Hallana

resultados_multiplos_cicloscat <- dadoslj %>%  # alterar aqui a base de dados
  group_by(identificacao, comportamento) %>%   # alterar aqui a identificação, se necessário
  group_split() %>%
  purrr::map_dfr(function(sub_df) {
    
    res <- testa_ciclo_melhorada(
      df = sub_df,
      ciclo_range = ciclos_testar,
      modelo_familia = "auto",
      id_individuo = "identificacao",  # alterar aqui a identificação
      testar_glmm = TRUE,
      plot = FALSE  # deixe TRUE se quiser visualizar todos os plots
    )
    
    if (!is.null(res$erro)) return(NULL)
    
    tibble(
      grupo = if ("grupo" %in% names(sub_df)) unique(sub_df$grupo) else NA,
      identificacao = unique(sub_df$identificacao),  # alterar aqui a identificação
      comportamento = unique(sub_df$comportamento),
      ciclo_dias = res$ciclo_dias,
      tipo_modelo = res$tipo_modelo,
      dispersao = res$dispersao,
      significativo = res$significativo,
      p_sin = res$p_seno,
      p_cos = res$p_cosseno,
      coef_sin = res$coef_seno,
      coef_cos = res$coef_cosseno,
      AIC = res$AIC,
      AIC_penalizado = res$AIC_penalizado,
      autocor_resid = res$autocor_resid,
      sd_resid = res$sd_resid
    )
  }) %>%
  filter(significativo == TRUE) %>%
  group_by(identificacao, comportamento) %>%  # alterar aqui a identificação
  slice_min(order_by = AIC_penalizado, n = 1)


# Testes 

dadoslj %>% 
  filter(is.na(frequencia) | is.na(data))

# grupos problemáticos 

bad_groups <- dadoslj %>% 
  group_by(identificacao, comportamento) %>%
  group_split() %>%
  keep(~ any(is.na(.x$frequencia) | is.na(.x$data)))

bad_groups

# grupos dando erros 

testar_grupos <- dadoslj %>% 
  group_by(identificacao, comportamento) %>%
  group_split()

purrr::map(testar_grupos, ~ try(testa_ciclo_melhorada(.x, ciclo_range = 25:30, plot = FALSE)))

