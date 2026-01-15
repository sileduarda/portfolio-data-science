# StatCycleR  
### Automated Statistical Model Selection for Cyclical Pattern Detection

## 📌 Sobre o Projeto
O **StatCycleR** é uma solução estatística automatizada desenvolvida em **R** para identificar padrões cíclicos em dados temporais de contagem.  
O projeto foi criado para lidar com desafios comuns em dados reais, como **sobredispersão**, **excesso de zeros** e **dependência temporal**, oferecendo uma abordagem robusta, escalável e reprodutível para análise de padrões.

Embora tenha sido desenvolvido inicialmente em um contexto de pesquisa, o método é **diretamente aplicável a problemas de mercado**, como análise de comportamento do consumidor, ciclos de vendas, eventos operacionais, padrões financeiros e séries temporais complexas.

---

## 🎯 Problema Resolvido
Análises de dados temporais frequentemente sofrem com:
- Escolha inadequada do modelo estatístico  
- Alta taxa de **falsas negativas** na detecção de padrões  
- Processos manuais pouco escaláveis  
- Falta de critérios claros para seleção de modelos  

Esses problemas comprometem a **qualidade da decisão baseada em dados**.

---

## 🚀 Solução
O StatCycleR automatiza todo o processo de modelagem estatística ao:

- Testar múltiplos modelos estatísticos de forma automática:
  - Poisson  
  - Quasi-Poisson  
  - Binomial Negativa  
  - Zero-Inflated  
  - Modelos Mistos (GLMM)  
- Ajustar dinamicamente o modelo para:
  - Sobredispersão  
  - Excesso de zeros  
- Selecionar o modelo mais apropriado com base em:
  - AIC  
  - Diagnóstico de resíduos  
  - Penalização por autocorrelação  
- Reduzir vieses estatísticos e **falsas negativas** na identificação de padrões cíclicos  

---

## 📊 Metodologia
- Transformação temporal dos dados em componentes senoidais (seno e cosseno)
- Avaliação de múltiplas durações de ciclo (ex.: 24 a 30 dias)
- Diagnóstico de resíduos e autocorrelação
- Seleção do modelo final via **AIC penalizado**
- Execução escalável para múltiplos indivíduos e categorias

---

## 📈 Impacto Analítico
- Aumento da precisão na detecção de padrões temporais  
- Padronização e reprodutibilidade das análises  
- Automação de decisões estatísticas complexas  
- Aplicação escalável para diferentes domínios de negócio  

---

## 🛠️ Tecnologias Utilizadas
- R  
- Tidyverse (dplyr, purrr, ggplot2)  
- MASS  
- glmmTMB  

---

## ▶️ Exemplo de Uso
```r
resultado <- testa_ciclo_melhorada(
  df = dados,
  ciclo_range = 24:30,
  modelo_familia = "auto",
  id_individuo = "id",
  testar_glmm = TRUE,
  plot = TRUE
)