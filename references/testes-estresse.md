# Testes de estresse (N2)

Teste de estresse **provoca** o defeito de forma controlada. É a última etapa de evidência, depois dos logs e das hipóteses, e só entra se um resultado do teste for capaz de **mudar a conclusão**. Gera calor, carga elétrica e, em peças já falhando, pode agravar o problema ou derrubar a fonte. Por isso é N2: pergunte, cumpra as pré-condições, monitore, aborte quando preciso.

## Sumário
1. Quando faz sentido (e quando não)
2. Pré-condições obrigatórias
3. Modelo de consentimento
4. Ferramentas por componente
5. Critérios de aborto
6. Procedimento
7. Interpretação

## 1. Quando faz sentido

- O sintoma só aparece sob carga e **não reproduz** em uso normal.
- Duas hipóteses se distinguem pelo teste (ex.: RAM com XMP vs sem XMP).
- Há suspeita de térmica/fonte que um teste curto e monitorado confirma.

**Não faça** quando:
- Há **disco suspeito de falha** (estresse/superfície nele pode piorar; faça backup e só então considere) ou dados valiosos sem backup e fonte sob suspeita.
- O PC já desliga/reinicia com frequência e há risco de corromper o sistema de arquivos: antes, estabilize/ faça backup.
- Há sinal de dano físico (triagem de segurança).
- Os resultados não mudariam a conclusão: não gaste o hardware à toa.

## 2. Pré-condições obrigatórias

Marque todas; se alguma falhar, não rode.

- [ ] Usuário concordou **com este teste**, ciente de duração e risco (modelo abaixo).
- [ ] **Backup** dos dados importantes ou o usuário assume o risco por escrito na conversa.
- [ ] **Monitoramento de temperatura** ativo (HWiNFO64 em modo sensores, ou monitor do próprio fabricante) com limites definidos **antes** (seção 5).
- [ ] Ventilação adequada (notebook em superfície dura e livre, gabinete fechado com fluxo normal, ambiente sem calor extremo).
- [ ] Energia estável (notebook na tomada; desktop sem extensões duvidosas).
- [ ] Usuário **presente** e capaz de interromper (teclado/botão), e sabe o critério de aborto.
- [ ] Uma carga por vez (a combinada só no fim, e só se a fonte for suspeita **e** os riscos aceitos).
- [ ] Ferramenta obtida pelo usuário **do site oficial**; versão registrada.

## 3. Modelo de consentimento

Peça assim, adaptando:

> Para confirmar a hipótese **[X]**, o próximo passo seria rodar **[ferramenta]** por cerca de **[tempo]**. Ele coloca **[CPU/RAM/GPU]** em carga máxima; isso aquece o PC e, se a peça já estiver com defeito, pode travar ou reiniciar o computador. Risco: **[baixo/médio/alto - motivo]**. Antes: fazer backup de **[o que]** e deixar o monitor de temperatura aberto. Eu paro se **[critério]**. Você aprova rodar este teste agora?

Aprovação de um teste **não vale** para outro.

## 4. Ferramentas por componente

Recomende pelo nome do projeto/fabricante; o usuário baixa do site oficial. Duração é referência, não regra.

| Componente | Ferramenta | Duração típica | Risco | Observação |
|---|---|---|---|---|
| RAM | **MemTest86** (UEFI) ou MemTest86+ | ≥ 4 passes (muitas horas; ideal à noite) | Baixo | Roda fora do Windows (pendrive). Testar com XMP desligado e depois ligado; módulos um a um. O `mdsched` do Windows é opção rápida (**reinicia o PC**, N2); resultado nos eventos. |
| CPU | **OCCT** (CPU) ou **Prime95** (Small FFT) | 30 min a 2 h (6 h para validar estabilidade de OC) | Médio (calor; AVX esquenta muito) | Vigie temperatura; abortar no limite. Prime95/AVX é mais extremo que uso real. |
| GPU | **3DMark / Unigine Superposition** ou OCCT (GPU) | 15-30 min | Médio | **FurMark** é muito mais agressivo que carga real: só curto e monitorado; evitar em fonte/GPU suspeitas. |
| Disco | **CrystalDiskInfo** (SMART, só leitura) e `smartctl`; testes de superfície só em HDD saudável | Leitura: segundos | Leitura: baixo; superfície: **médio/alto** | Não estressar disco suspeito. Teste de escrita exige backup. |
| Fonte | OCCT "Power" (CPU+GPU juntos) | 10-30 min | **Alto** | Pode derrubar fonte frágil e danificar peças; evitar se a fonte é muito degradada. Alternativa mais segura: **trocar por fonte conhecida boa**. |
| Térmica | Mesmo teste de CPU/GPU, observando temperatura e clock | 10-20 min | Médio | O objetivo é ver a curva (sobe rápido até o limite? clock cai?). |
| Rede | Ping contínuo (`ping -t`/`-n 100` no gateway), transferência longa | minutos | Baixo | Compare cabo/Wi-Fi e outro dispositivo. |

## 5. Critérios de aborto

Defina antes do teste e anuncie ao usuário. Valores genéricos e **conservadores**; **prevalece o limite oficial do modelo** (Tjmax/temperatura máxima na ficha do fabricante) quando conhecido, e a pesquisa deve buscá-lo.

- CPU ≥ **90 °C sustentado** (ou 5 °C abaixo do Tjmax do modelo, o que for menor) **[valor heurístico]**.
- GPU ≥ **85 °C** (temperatura de borda) sustentado **[valor heurístico]**; hotspot segue o limite do fabricante.
- NVMe ≥ **70 °C** **[valor heurístico]** ou acima do aviso do fabricante.
- **Qualquer** cheiro de queimado, ruído anormal, estalo, artefatos graves na tela, travamento: aborte.
- Reinício/desligamento espontâneo durante o teste: **é resultado** (registre carga, tempo, temperatura); não repita sem pensar.
- Erro reportado pela ferramenta (MemTest, OCCT): registre, **pare** e não repita só para "confirmar" em peça já reprovada.

## 6. Procedimento

1. Confirmar pré-condições e consentimento.
2. Abrir o monitor de sensores e anotar a linha de base (temperaturas e clocks em repouso).
3. Rodar **uma** carga; anotar horário de início.
4. Acompanhar temperatura; interromper por critério de aborto.
5. Ao final, registrar: duração, temperatura máxima, clocks sob carga, erros/reinícios, e **os eventos do sistema no período** (rode de novo a coleta com `-Foco eventos` e compare).
6. Voltar o resultado ao analista (`hipoteses.md`).

## 7. Interpretação

| Resultado | Significado provável |
|---|---|
| Erro de RAM sem XMP | Módulo defeituoso (confirme isolando módulos/slots) |
| Erro de RAM só com XMP | Perfil instável (clock/tensão/controlador), não necessariamente módulo ruim |
| Temperatura vai ao limite rápido, clock cai | Dissipação deficiente (poeira, pasta, cooler, fluxo) |
| Reinício súbito em carga combinada, sem bugcheck | Fonte (ou proteção térmica); confirmar trocando a fonte |
| Artefatos/travamento só na GPU com temperatura normal | VRAM/GPU/driver; testar outro driver e outro slot/máquina |
| Nada falha, mas o sintoma real continua | Estresse sintético não reproduz o defeito: voltar às hipóteses de software/uso real, manter logging |
| Falha somente em teste muito extremo (ex.: FurMark/AVX) | Pouca relevância prática; não diagnostique só por isso |

Um teste que **não falha** não prova saúde, só reduz probabilidade: registre como evidência contra, não como garantia.
