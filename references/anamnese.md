# Anamnese

Objetivo: transformar "meu PC está estranho" numa **assinatura do sintoma** (uma linha) que orienta coleta, hipóteses e testes. A anamnese bem feita elimina metade das hipóteses antes de rodar qualquer comando.

## Sumário
1. Triagem de segurança (antes de tudo)
2. Perguntas universais
3. Perguntas por sintoma
4. Como conduzir
5. Resultado: assinatura do sintoma e foco de coleta

## 1. Triagem de segurança

Se o usuário relatar qualquer item abaixo, **interrompa o fluxo de software** e oriente:

| Sinal | Orientação imediata |
|---|---|
| Cheiro de queimado, fumaça, faísca, estalo elétrico | Desligar pela tomada/fonte, não religar, procurar assistência. |
| Bateria de notebook estufada (tampa levantando, trackpad duro) | Desligar, desconectar o carregador, não perfurar nem pressionar, descarte/assistência. |
| Líquido derramado | Desligar e desconectar de imediato, não ligar para "ver se funciona", retirar bateria se for possível. |
| HD fazendo clique/raspagem repetitivo | Desligar. Se há dados sem backup, não insistir: recuperação profissional. |
| Choque ao tocar no gabinete | Parar de usar, checar aterramento da tomada. |
| Máquina quente demais para encostar, desligando por calor | Desligar, deixar esfriar antes de qualquer teste. |

Também pergunte **cedo** se há dados importantes sem backup: isso muda a prioridade (backup antes de testes) e decide se testes pesados são aceitáveis.

## 2. Perguntas universais

Faça em 1-2 rodadas, de até 5-6 perguntas, preferindo opções quando houver (use a ferramenta de perguntas estruturadas se existir). Pule o que o usuário já respondeu.

1. **O que acontece, exatamente?** O que você vê/ouve/sente? Há mensagem ou código na tela?
2. **Quando começou** e foi gradual ou de repente? **Com que frequência** (várias vezes ao dia, semanal) e quanto dura?
3. **Em que momento ocorre?** Ocioso, ao jogar/renderizar (carga), ao ligar, ao mexer em cabos, depois de muito tempo ligado, aleatório.
4. **O que mudou antes de começar?** Atualização do Windows, driver, peça nova, overclock/XMP/EXPO, limpeza, mudança de lugar, queda de energia/tempestade, impacto físico, programa novo.
5. **O que já tentou e qual foi o resultado?** (reiniciar, reinstalar driver, trocar cabo, restaurar sistema). Evita repetir e é evidência.
6. **Que máquina é?** Desktop montado ou de marca / notebook; modelo se souber; idade aproximada; ambiente (poeira, calor, tomada direta/estabilizador/nobreak).

Complementares, quando relevantes:
- **Há dados importantes sem backup?**
- **Permissões e disposição:** pode rodar coleta somente-leitura? Consegue abrir o PowerShell como administrador? Toparia, mais adiante e só com seu OK, rodar testes de estresse ou abrir o gabinete?
- **Mais de uma máquina afetada ou só esta?** (separa PC de rede/periférico/tomada)

## 3. Perguntas por sintoma

Escolha o bloco que casa com o relato; combine se houver mais de um sintoma.

**Reinicia/desliga sozinho**
- Reinicia ou desliga (tela apaga sem aviso)? Com tela azul antes, ou instantâneo?
- Acontece sob carga (jogo) ou parado? Depois de quanto tempo ligado? Ventoinhas aceleram antes?
- Liga de novo na hora ou demora/precisa esperar?
- Desktop: a fonte é de qual marca/potência e de que idade? Foi trocada alguma peça (GPU nova) sem trocar a fonte?

**Tela azul (BSOD)**
- Qual mensagem/código aparece (ex.: `MEMORY_MANAGEMENT`, `0x0000001A`, driver citado como `nvlddmkm.sys`)? Foto ajuda.
- Sempre o mesmo código ou muda? Em que situação?

**Lentidão / travamentos**
- Tudo fica lento ou só um programa? Desde o boot ou depois de horas?
- O mouse trava junto (sistema inteiro) ou só o programa?
- Disco quase cheio? HD ou SSD? Ventoinha em rotação alta com o PC ocioso?

**Queda de FPS / artefatos / tela preta nos jogos**
- Quais jogos? Artefatos (pixels, listras) ou só queda de FPS? Driver de vídeo atualizado recentemente?
- Temperatura da GPU/CPU durante o jogo, se souber. Monitor/cabo (HDMI/DisplayPort) trocado?

**Superaquecimento / barulho**
- Barulho de ventoinha em qual momento? Último limpeza/pasta térmica? Notebook em superfície macia/colo?
- Algum som metálico/raspando/zumbido agudo? (diferencia ventoinha com defeito de HD)

**Disco / arquivos**
- Arquivos corrompidos, "disco não reconhecido", sumiço de unidade, lentidão ao copiar?
- Barulho do HD? Mudança recente de cabo/porta?

**Não liga / sem vídeo**
- Ligam luzes/ventoinhas? Há beeps ou LEDs de debug na placa (CPU/DRAM/VGA/BOOT)?
- Vídeo conectado na placa de vídeo ou na placa-mãe? Mexeu em algo antes (RAM, GPU, cabos)?

**Rede**
- Cabo ou Wi-Fi? Cai para todos os dispositivos ou só neste? Em que horários? Roteador reiniciado?

**Periférico (USB, áudio, teclado, mouse)**
- Qual dispositivo? Em outra porta/máquina o problema acompanha o dispositivo?

## 4. Como conduzir

- Uma pergunta aberta primeiro ("conta o que está acontecendo"), depois as fechadas. Pessoas leigas descrevem melhor o que viram do que o que "acham que é".
- Não use jargão sem explicar. Se o usuário não sabe responder, aceite "não sei" e registre como desconhecido; não induza.
- Não prometa diagnóstico em chat: explique o plano em uma frase ("vou coletar dados do seu PC só para leitura, pesquisar os seus modelos, e propor hipóteses; testes pesados só com seu OK").
- Confirme o resumo antes de seguir.

## 5. Resultado

Escreva `anamnese.md` (modelo em `modelos-relatorio.md`) com:

- **Assinatura do sintoma** (uma linha), por exemplo: *"Desktop desliga sem aviso e sem tela azul, só em jogo, 2-3x por semana, desde que trocou a GPU há 3 semanas; fonte antiga de 500 W."*
- Dados do usuário e do contexto, o que já foi tentado, prioridades (dados sem backup), consentimentos.
- **Foco de coleta**: quais seções extras do script (`-Foco`) e quais comandos do catálogo, por exemplo:

| Sintoma | `-Foco` extra sugerido |
|---|---|
| Reinício/desligamento/BSOD | `base` já cobre eventos, dumps, drivers; some `termica` e `energia` |
| Lentidão | `base`, `software` (processos, inicialização), `termica` |
| Jogos/GPU | `base` (gpu, eventos de vídeo), `termica` |
| Disco | `base` (disco, eventos de armazenamento); peça admin para SMART |
| Rede | `base`, `rede` e `-TesteRede` |
| Periféricos | `base` (drivers), `drivers` já tem dispositivos com erro |
| Sem boot | Nenhuma coleta possível: roteiro físico |
