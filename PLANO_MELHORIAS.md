# PLANO_MELHORIAS.md — Auditoria Técnica e Plano de Evolução (HypeTv Roku TV)

> **Status de Execução (2026-12-07):** **Fases 1 a 5 implementadas no código-fonte** (aguardando rebuild de `hypetv.zip` e validação da Fase 5 em hardware Roku TV; **Fase 6** planejada para a próxima etapa). O texto diagnóstico da Seção 1 abaixo preserva o retrato original da auditoria pré-alterações para rastreabilidade.

---

## Sumário Executivo e Limites da Plataforma

A análise do código revela que **os travamentos percebidos em VOD e TV ao vivo não decorrem apenas da qualidade da lista Xtream, mas são amplificados por quatro gargalos claros em `components/Player.brs` e `components/MainScene.xml`**:
1. **Zero proteção pós-início:** após o primeiro `"playing"`, o `startTimer` (25 s) é desligado e não existe *watchdog* para rebuffering travado ou congelamento sem avanço de posição (`m.video.position`).
2. **Recuperação frágil:** após iniciar, o player faz **no máximo 1 tentativa na mesma rota** (`m.retriedMid`), nunca alterna automaticamente da rota direta para o relay `api/stream` em quedas no meio da transmissão e nunca reseta o contador após estabilizar.
3. **Timeout único de 25 s para Live e VOD:** trocar para um canal que falhou na rota direta obriga o usuário a esperar 25 s antes do fallback.
4. **Falta de tuning e visibilidade:** o `ContentNode` não configura `SwitchingStrategy`, `HttpHeaders` (User-Agent customizado), `bufferingStatus`, `enableDecoderStats` nem `asyncStopSemantics`, e o usuário não tem botão para alternar manualmente entre **Direto ↔ Servidor (Relay)**.

Sobre **TV 4K**: `ui_resolutions=fhd` no `manifest` **não impede** reprodução de vídeo 4K/HDR (no Roku OS, UI e decodificação de vídeo operam em planos separados). Contudo, faltam detecção de hardware (`roDeviceInfo`), correção do `backdrop` que hoje é decodificado em 720p (`1280×720`) e painel de diagnóstico real.

Além disso, foram confirmados **9 bugs/gargalos estruturais** (destaque para o bug na paginação `more` em `Section.brs`/`MainScene.brs`, escrita sem verificação de cota no `roRegistry` e poda arbitrária de `episodeMarks` em `Store.brs`).

---

## 1. Diagnóstico Técnico do Estado Atual

### 1.1 Streaming e Player (`components/Player.brs`)

#### Como o fluxo de reprodução funciona hoje
1. `play(item)` (`components/Player.brs` L37–62) monta `m.attempts` via `attemptsFor(item)` (L74–103):
   - **Tentativa 1 (`how: "direto"`):** `<servidor>/<movie|series|live>/<usuario>/<senha>/<id>.<ext>` (para `live`, força `ext = "m3u8"`).
   - **Tentativa 2 (`how: "servidor"`):** para listas comuns, `https://hypetvbr.com/api/stream?u=<esc(direto)>[&live=1]`; para listas dev (`/api/x/`), apenas em VOD usa `<direto>?via=vps` (Live dev tem só 1 tentativa).
2. `startAttempt()` (L105–119) cria um `ContentNode` apenas com `url`, `streamFormat`, `title`, `live` e (quando `start > 10`) `PlayStart = Int(start) - 3`, dispara `m.video.control = "play"` e inicia `m.startTimer` (`25s`, `components/MainScene.xml` L232).
3. `onVideoState()` (L138–183):
   - Ao entrar em `"playing"` (L141–147): para `startTimer`, define `m.started = true` e exibe o overlay por 4 s.
   - Ao entrar em `"buffering"` (L153–154): apenas exibe o spinner (`showBuffering(true)`), **sem nenhum timer**.
   - Ao entrar em `"error"` (L155–156): chama `failedAttempt()` (L186–207).
   - Ao entrar em `"finished"` em `live` (L158–173): se `not m.started`, chama `failedAttempt()`; se `m.started` e `not m.retriedMid`, reabre a mesma tentativa 1 vez; na 2ª queda, exibe tela de erro.

#### Por que o player trava ou demora a se recuperar hoje

| Causa Confirmada no Código | Localização (Arquivo / Função / Linha) | Efeito Prático para o Usuário |
|---|---|---|
| **Sem watchdog após `m.started = true`** | `components/Player.brs` → `onVideoState` (L141–154) | Se um stream HLS ou MP4 travar no meio do filme/canal em `state = "buffering"` (socket TCP preso, CDN engasgada, segmento 404 silencioso) ou congelar em `"playing"` sem `position` avançar, o spinner fica girando para sempre sem reconectar. |
| **Fallback `direto → api/stream` só roda antes de iniciar** | `components/Player.brs` → `failedAttempt` (L193) | `if not m.started and m.attemptIndex < m.attempts.Count() - 1`: se o canal/filme iniciar e cair após 5 segundos, `m.retriedMid` insiste na **mesma** rota problemática (L198–203) e vai para a tela de erro sem jamais tentar o relay `api/stream`. |
| **Apenas 1 retry por sessão (`m.retriedMid`) sem reset** | `components/Player.brs` → `onVideoState` (L163–166), `failedAttempt` (L198–202) | `m.retriedMid` nunca volta a `false` após o stream estabilizar. Em uma transmissão ao vivo longa (ex.: jogo de 2 horas), 2 micro-quedas separadas por 40 minutos derrubam o player definitivamente. |
| **Timeout inicial único de 25 s para Live e VOD** | `components/MainScene.xml` (L232), `components/Player.brs` → `onStartTimeout` (L124–136) | Em TV ao vivo, se a rota direta do painel Xtream estiver bloqueada ou lenta, o usuário espera **25 segundos** olhando para a tela preta antes de tentar `api/stream`. |
| **Retentativa manual volta sempre à rota 0** | `components/Player.brs` → `errorKey` (L541–544) | Ao clicar em *"Tentar de novo"*, `play(item)` reseta `m.attemptIndex = 0` (rota direta), repetindo o ciclo de 25 s de falha mesmo quando o usuário só precisava do relay. |
| **Ausência de `HttpHeaders` / User-Agent e `SwitchingStrategy`** | `components/Player.brs` → `startAttempt` (L105–119) | Servidores Xtream/CDNs com proteção anti-bot frequentemente estrangulam ou rejeitam o User-Agent padrão `Roku/DVP-...` na rota direta; além disso, streams HLS multi-bitrate não recebem `SwitchingStrategy = "full-adaptation"`. |
| **Sem troca rápida assíncrona no `stop`** | `components/Player.brs` → `onStartTimeout` (L128), `closePlayer` (L500) | O nó `Video` usa `stop` síncrono (padrão quando `asyncStopSemantics` não é ativado em Roku OS 12.5+), tornando zapping entre canais travados mais lento na Render Thread. |

#### Limites do Roku OS vs. Servidor / Lista Xtream

Para alinhar expectativas técnicas com precisão, a tabela abaixo separa o que pode ser resolvido no cliente Roku do que é limitação física da plataforma ou do servidor de origem:

| Aspecto | Controlável no Cliente Roku (Sim/Não) | Explicação Técnica |
|---|---|---|
| Detectar buffering travado / vídeo congelado e reconectar | **Sim** | Timer periódico observando `state = "buffering"` + delta de `m.video.position` (`onVideoPosition`). |
| Múltiplas reconexões com backoff e troca para `api/stream` pós-início | **Sim** | Máquina de estados em `Player.brs` alternando rotas, aplicando espera exponencial (ex.: 1,5 s → 3 s → 6 s) e resetando contadores após N segundos contínuos em `"playing"`. |
| Pré-carregar stream *antes* do clique (`control = "prebuffer"`) | **Sim (parcial)** | Reduz latência inicial na tela `Detail` (Fast Video Start). Porém, o Roku OS limita a **1 stream ativo/prebuffer global no app** — não permite pré-carregar o próximo episódio enquanto outro vídeo toca. |
| Definir tamanho exato do buffer (ex.: "15 s ou 30 MB de buffer") | **Não** | O Roku OS **não expõe** API para aumentar o tamanho/watermark do buffer interno do `Video` node; um delay artificial após `prebuffer` não força buffer infinito além do limite do firmware. |
| Melhorar latência do `prebuffer` / feedback de progresso | **Sim** | Observar `bufferingStatus` (`percentage`, `isUnderrun`, `prebufferDone`) para saber quando o firmware concluiu o pré-buffering. |
| Contornar bloqueio de User-Agent no painel Xtream direto | **Sim** | Configurar `ContentNode.HttpHeaders` (`["User-Agent: ..."]`, formato `"Nome:Valor"`) na rota direta. |
| Corrigir lista Xtream sem bitrate/banda ou segmentos corrompidos | **Não** | Se o painel de origem e o relay `api/stream` entregam throughput inferior ao bitrate do vídeo ou geram segmentos HLS quebrados, nenhum ajuste no Roku evita rebuffering — o app apenas reduz o tempo de recuperação. |
| Reproduzir `.ts` puro (MPEG-TS fora de `.m3u8`) ou `.avi`/`.wmv` | **Não** | Limitação nativa de codecs/containers do firmware Roku (`formatOf` em `Player.brs` L65–71 já força `.m3u8` para `live`). |

---

### 1.2 Reprodução e Experiência em TV 4K (`manifest`, `MainScene.xml`, `Player.brs`)

1. **UI FHD (`ui_resolutions=fhd`) vs. Vídeo 4K/UHD/HDR:**
   - **Confirmado (doc oficial Roku + `manifest` L13):** `ui_resolutions=fhd` controla apenas o **plano gráfico da interface** (`1920×1080`). No Roku OS, apps SceneGraph rodam a UI no máximo em FHD (1080p) para economizar memória de textura, enquanto o **plano de vídeo em hardware** decodifica e envia **4K UHD (`2160p`) e HDR10 / HLG / Dolby Vision** normalmente para a TV, desde que o dispositivo Roku suporte 4K e a saída HDMI esteja configurada para `2160p`.
   - Em `components/MainScene.xml` L184, `<Video id="video" width="1920" height="1080" enableUI="false" />` preenche 100% da tela lógica FHD e **não limita a resolução de decodificação de vídeo** (e `MaxVideoDecodeResolution` não está definido).
2. **Codecs e extensões para 4K (`components/Player.brs` L65–71):**
   - `formatOf` aceita `m3u8` (`hls`), `mkv` (`mkv`) e `mp4`/`m4v`/`mov`/vazio (`mp4`). Streams 4K em listas Xtream usam tipicamente **HEVC (H.265)** encapsulado em **MKV**, **MP4** ou **HLS (`.m3u8`)** — todos já aceitos pelo código atual.
3. **O que realmente falta para uma experiência 4K de ponta:**
   - **Detecção de capacidade do hardware (`roDeviceInfo`):** o app não consulta `GetVideoMode()` (para confirmar saída `2160p`), `CanDecodeVideo({ Codec: "hevc", Profile: "main" | "main10", Level: "5.1" })` nem `GetDisplayProperties()` (`hdr10`, `hlg`, `dolbyVision`). Assim, não consegue exibir badges reais de capacidade 4K/HDR nem avisar antes quando uma Roku 1080p antiga tentar abrir conteúdo HEVC 4K incompatível.
   - **Backdrop decodificado em 720p (`components/MainScene.xml` L33):** `<Poster id="backdrop" width="1344" height="756" loadWidth="1280" loadHeight="720" loadDisplayMode="scaleToZoom" />` força o decodificador de imagem a reduzir a arte de fundo para 720p antes de exibi-la em `1344×756` (e a TV 4K faz novo upscale), perdendo nitidez nos destaques do `Início` e `Detalhe`.
   - **Telemetria de stream no player:** faltam leituras de `video.videoFormat`, `video.audioFormat`, `video.streamInfo` (`streamBitrate`, `measuredBItrate`, `isUnderrun`, `streamUrl`) e `video.enableDecoderStats` / `decoderStats` (`frameDropCount`, `streamErrorCount`).
     - *Nota técnica importante:* segundo a documentação oficial do Roku SceneGraph, `streamInfo` **não expõe** chaves explícitas `videoWidth`/`videoHeight`. Portanto, o painel de diagnóstico deve reportar com honestidade técnica o **codec real (`hevc`/`mpeg4_10`)**, a **saída de vídeo da Roku (`GetVideoMode()`, ex.: `2160p60`)**, os **formatos HDR do display**, e o **bitrate real (`streamBitrate` / `measuredBItrate`)**.

---

### 1.3 Bugs e Gargalos Estruturais Confirmados no Código

| ID | Arquivo / Função / Linha | Bug / Gargalo Confirmado | Impacto Prático |
|---|---|---|---|
| **BUG-01** | `components/MainScene.brs` (`onAnswer` L105) e `components/Section.brs` (`onTitleFocused` L172–180, `fillTitles` L142–164) | 1) `onAnswer` aceita `what = "more"` mesmo com `Val(parts[1]) <> m.seq`; 2) `onTitleFocused` seta `m.lastAsk = invalid` e `s.loading = true` antes de `ask("more", ...)`; 3) `fillTitles` incrementa `loaded` sem checar se o grupo mudou e não trava se `items` vier vazio com `loaded < total`. | Trocar de categoria durante carregamento mistura itens da categoria anterior na nova; se uma página falhar, mostra *"Aperte OK para tentar de novo."* que não funciona e trava a paginação da categoria; se o servidor retornar menos itens que `total`, dispara chamadas infinitas ao mover o foco. |
| **BUG-02** | `components/Store.brs` (`saveJson` L18–22) | `r.Write(...)` e `r.Flush()` têm seus retornos booleanos ignorados. | Ao ultrapassar a cota de **16 KB** do `roRegistry` (com várias listas × 14 itens em `p<listKey>` × 160 marcas em `e<listKey>`), o progresso ou novas listas falham silenciosamente sem alerta ou poda emergencial. |
| **BUG-03** | `components/Store.brs` (`rememberPlay` L166–171) e `components/Account.brs` (`mergeAccount` L230–240) | Quando `m.episodeMarks.Count() > 160`, `Store.brs` deleta a primeira chave retornada na iteração do `roAssociativeArray` (ordem arbitrária, não LRU). Em `Account.brs`, `mergeAccount` adiciona `data.episodios` sem aplicar nenhum limite de quantidade. | Usuários de séries longas perdem marcas de episódios recém-assistidos aleatoriamente ou incham `e<listKey>` além de 160 entradas após sincronizar com a conta, acelerando o estouro de 16 KB. |
| **BUG-04** | `components/MainScene.brs` (`askApi` L85–88, `onAnswer` L112–115) e `components/JsonTask.brs` (L23–40) | Nenhuma chamada `GET` (`home`, `section`, `titles`, `more`, `search`, `detail`, `syncDown`) possui retry automático em falhas transitórias (`status = 0` ou HTTP `502/503/504`). | Micro-instabilidades de Wi-Fi ou servidor exigem interação manual constante do usuário com `OK` (e no caso de `syncDown`, a sincronização simplesmente é perdida até reabrir a lista). |
| **BUG-05** | `components/Detail.brs` (`showSeason` L218–225) e `components/Account.brs` (`mergeAccount` L237) | `Detail.brs` faz `mark[0] / mark[1]` assumindo `mark[1] > 0`. Porém `mergeAccount` grava `[numberOf(v[0]), numberOf(v[1]), ...]` sem validar `v[1] > 0`. | Risco de erro de divisão por zero (`&h02` / crash ou `INF` na barra de progresso) se a conta sincronizar uma marca com duração `0`. |
| **BUG-06** | `components/Player.brs` (`onVideoState` L175 e `closePlayer` L499) | Quando um filme termina (`state = "finished"`), `onVideoState` chama `rememberPlay(m.item, d, d)` (que chama `syncUp`) e imediatamente chama `closePlayer()`, que chama `savePosition()` (`m.started` ainda é `true` e `now` ainda é `> 0`), disparando `rememberPlay` + `POST api/roku/conta` **duas vezes**. | Tráfego duplicado de gravação no `roRegistry` (`Flush`) e requisição `POST` redundante ao servidor a cada término de filme/último episódio. |
| **BUG-07** | `components/Player.brs` (`failedAttempt` L198, `onVideoState` L163) | `m.retriedMid` nunca é resetado após recuperação bem-sucedida. | Impede recuperação após o segundo engasgo em transmissões longas. |
| **BUG-08** | `components/Player.brs` (`scrub` L220–229) | `scrub()` só substitui `usuario`/`senha` literais com `Len > 2`; não mascara versões *percent-encoded* (`esc(...)`) presentes dentro de `api/stream?u=...`. | Caso ocorra erro na tentativa via relay com credenciais contendo caracteres especiais (`@`, `:`, `/`, `#`), parte codificada da URL pode vazar em `api/report`. |
| **BUG-09** | `components/Fonts.brs` (`brandFont` L3–16) e `components/KeyItem.brs` (L20, L23) / renderers | `brandFont()` instancia um novo nó `roSGNode("Font")` por chamada; em `KeyItem.brs` `show()`, é recriado a cada atualização de item da grade. | Alocação repetida de nós SceneGraph na Render Thread durante rolagem/criação de grades. |

---

## 2. Estratégias de Contorno para Travamentos, Buffer e Erros

### 2.1 Arquitetura de Resiliência do Player (`components/Player.brs` + `components/MainScene.xml`)

#### A. Watchdog de Rebuffering e Congelamento de Posição
- **Mecanismo:** Adicionar um `<Timer id="stallTimer" repeat="true" duration="2" />` em `MainScene.xml` ativo enquanto o player estiver aberto (pausado quando `state = "paused"`).
- **Lógica no `Player.brs`:**
  - Registrar `m.stallSeconds` e `m.lastPosStamp` (ou `roTimespan` desde o último incremento real de `m.video.position`).
  - Se `m.video.state = "buffering"` por mais de **`12s` (Live)** ou **`18s` (VOD)** sem sair para `"playing"`, OU se `m.video.state = "playing"` com `m.video.position` congelada pelo mesmo período:
    1. Registrar evento no `m.attemptLog` (`"stall em Xs"`).
    2. Executar rotina unificada de recuperação (`recoverPlayback()`), sem esperar eternamente pelo `Video` node.

#### B. Máquina de Estados de Reconexão, Backoff e Alternância Inteligente Direto ↔ Relay
Substituir o booleano único `m.retriedMid` por uma política estruturada:
1. **Timeouts iniciais diferenciados:** `12s` para `live` e `22s` para `movie`/`series` (configurando `m.startTimer.duration` dinamicamente em `startAttempt()`).
2. **Ordem e alternância pós-início (`m.started = true`):**
   - Ao cair (por `error`, `stall` ou `finished` inesperado em `live`), **não insistir cegamente na mesma rota se houver rota alternativa disponível**:
     - Tentativa de recuperação 1: tentar a **rota alternativa** (`api/stream` ou `?via=vps`) a partir de `m.lastPosition` (VOD) ou ao vivo (`live`).
     - Tentativas de recuperação 2 e 3 (se voltar a cair): alternar rota com **backoff progressivo** via novo `<Timer id="reconnectTimer">` (`1.5s` → `4s`), exibindo feedback claro no HUD (`"Reconectando (tentativa 2/3)..."`) em vez de tela preta muda.
   - **Reset de estabilidade:** se o stream permanecer em `"playing"` contínuo com `position` avançando por **`45s`**, zerar o contador de recuperações da sessão (`m.recoverCount = 0`). Isso permite sobreviver a instabilidades esporádicas ao longo de horas de uso.
3. **Preferência de rota via `Configurações` (`prefs` em `Store.brs` + `Settings.brs`):**
   - O usuário define em `Configurações` a política padrão para **TV ao Vivo** e **VOD** (`Automático: Direto → Servidor`, `Sempre Direto` ou `Sempre Servidor`), além do **User-Agent** e do **Passo de Seek**.
4. **Botão emergencial na tela de erro (`playerError`):**
   - Mantém o overlay normal do player limpo (sem troca permanente de rota). Apenas quando todas as tentativas falharem (`playerError`), exibe um botão emergencial (*"Tentar via Servidor"* / *"Tentar Direto"*) para testar imediatamente a rota oposta naquela reprodução específica, sem alterar `prefs`.

#### C. Otimização do `ContentNode`, `Video` Node e Feedback de Buffer
- **`HttpHeaders` na rota direta (`attemptsFor` / `startAttempt`):**
  - Configurar `c.HttpHeaders = ["User-Agent: Lavf/58.76.100"]` (ou padrão compatível com painéis IPTV/Xtream, mantendo configurável via preferências; **não** aplicar no relay `hypetvbr.com/api/stream` para manter identificação Roku no BFF, se desejado). *Atenção:* na Roku, `ContentNode.HttpHeaders` exige `roArray` de strings `"Nome:Valor"`.
- **Estratégia ABR (`SwitchingStrategy`):**
  - Para `format = "hls"`, definir `c.SwitchingStrategy = "full-adaptation"` para acelerar adaptação de qualidade quando o canal tiver múltiplas variantes.
- **Observação de `bufferingStatus`:**
  - Observar `m.video.observeField("bufferingStatus", "onBufferingStatus")` para exibir percentual real (`"Carregando… 65%"`) e detectar `isUnderrun = true` (registrando contagem de underruns para o diagnóstico).
- **Stop assíncrono defensivo (`asyncStopSemantics`):**
  - Em `setupPlayer()`, checar `if m.video.hasField("asyncStopSemantics") then m.video.asyncStopSemantics = true`. Em `startAttempt()`, caso `m.video.state = "stopping"`, aguardar o evento `"stopped"` antes de setar `control = "play"`, evitando bloqueios da UI ao trocar de canal rapidamente.
- **Uso realista de `control = "prebuffer"` (Fast Video Start):**
  - Em `Detail.brs`, após `fillDetail` terminar e o foco estar em `detailButtons` (`Assistir` / `Continuar`), opcionalmente chamar `prebufferItem()` preparando o `Video` node com `control = "prebuffer"` para o filme ou episódio alvo (apenas quando `m.zone = "detailButtons"`, cancelando em `closeDetail`/troca de episódio/saída da página). Isso elimina 1–3 s da negociação inicial quando o usuário aperta `OK`, sem violar a regra Roku de 1 stream global.

---

### 2.2 Otimizações 4K / UHD / HDR e Diagnóstico Real

1. **Helper de Capacidades de Vídeo (`components/Ui.brs` ou `Player.brs` → `deviceVideoCaps()`):**
   - Consultar uma única vez em cache (`m.deviceCaps`):
     - `di = CreateObject("roDeviceInfo")`
     - `videoMode = di.GetVideoMode()` (ex.: `"2160p60"`, `"1080p"`)
     - `dp = di.GetDisplayProperties()` (`hdr10`, `hlg`, `dolbyVision`)
     - `hevc4k = di.CanDecodeVideo({ Codec: "hevc", Profile: "main10", Level: "5.1" }).result` e `hevcMain = di.CanDecodeVideo({ Codec: "hevc", Profile: "main", Level: "5.1" }).result`
2. **Aviso Proativo de Compatibilidade:**
   - Se a Roku estiver em modo 1080p/720p sem suporte a HEVC (`hevcMain = false`) e o vídeo falhar com erro de codec (`explain()`), orientar claramente que o dispositivo não decodifica H.265/4K e sugerir versão 1080p/H.264 na lista.
3. **Correção de Nitidez de Arte em 4K (`components/MainScene.xml` L33):**
   - Alterar `loadWidth="1280" loadHeight="720"` do `<Poster id="backdrop" ...>` para `loadWidth="1344" loadHeight="756"` (resolução exata do container na cena FHD, evitando downscale prévio para 720p).
4. **Painel de Diagnóstico ("Stats for Nerds", toggle em `Configurações`):**
   - Habilitar `m.video.enableDecoderStats = true` (com checagem `hasField`) em `setupPlayer()`.
   - Exibir painel compacto no canto superior direito durante a reprodução (controlado pelo toggle em `Configurações`, mantendo o overlay de botões limpo) com dados 100% reais da API Roku:
     - **Rota ativa:** `Direto` / `Servidor (Relay)` / `VPS`
     - **Container / Codec:** `streamFormat` · `videoFormat` · `audioFormat`
     - **Saída / Display:** `GetVideoMode()` + suporte `HDR10` / `Dolby Vision` / `HLG`
     - **Bitrate:** `streamInfo.streamBitrate` (alvo) e `streamInfo.measuredBItrate` (banda medida, atenção à grafia oficial `BI` maiúsculo da Roku)
     - **Saúde:** `bufferingStatus.percentage`, contador de rebuffers/underruns e `decoderStats.frameDropCount` / `streamErrorCount`.

---

### 2.3 Estratégias de Correção dos Bugs Estruturais (Zero Quebra de Contrato)

| Bug | Correção Cirúrgica Proposta | Preservação de Contratos |
|---|---|---|
| **BUG-01 (`more` em `Section.brs` + `MainScene.brs`)** | 1) Em `MainScene.brs` L105, **remover a exceção `and what <> "more"`** e usar `askApi("more", ...)` ou capturar `groupSnapshot = s.group` + verificar `Val(parts[1]) = m.seq` (incrementando `m.seq` apenas ao sair/trocar de grupo/página, nunca durante `more`).<br>2) Em `Section.brs` `fillTitles`, verificar `if count = 0 then s.total = s.loaded` (encerra paginação se servidor devolver página vazia antes de `total`).<br>3) Em caso de falha de `"more"`, resetar `s.loading = false` e permitir retry ou novo disparo ao rolar a grade. | Endpoint `titulos?kind=...&grupo=...&de=...` e headers permanecem intactos. |
| **BUG-02 (Cota 16 KB do `roRegistry` em `Store.brs`)** | 1) Em `saveJson`, capturar `ok = r.Write(...)` e `r.Flush()`; retornar booleano.<br>2) Criar função `registryBytesUsed()` somando tamanho das chaves da seção `"HypeTv"` e política de **poda emergencial** (reduzir `episodeMarks` de 160 → 80 → 40 e `progress` de 14 → 8 antes de abortar).<br>3) Garantir que novas features tenham teto rigoroso de bytes. | Mantém a mesma seção `"HypeTv"` e todas as chaves existentes (`lists`, `current`, `parental`, `account`, `p<listKey>`, `e<listKey>`). |
| **BUG-03 (Poda arbitrária de `episodeMarks`)** | Criar helper `pruneEpisodeMarks(maxCount = 160)` chamado tanto em `rememberPlay()` (`Store.brs`) quanto ao final de `mergeAccount()` (`Account.brs`). Converter em array `{ id, at }` e ordenar por `at` crescente (ou encontrar o menor `v[2]`) para remover **os episódios mais antigos**, preservando os assistidos recentemente. | Formato `[t, d, at]` em `e<listKey>` e contrato de `syncDown`/`syncUp` intactos. |
| **BUG-04 (Retry automático em `GET` de API)** | Em `MainScene.brs` (`onAnswer` / `askApi`), quando `what` for leitura idempotente (`home`, `section`, `titles`, `more`, `search`, `detail`) e `status = 0` ou `status >= 500`, executar até **2 retentativas automáticas** com backoff curto (`1s` → `2.5s`) via timer dedicado (`apiRetryTimer`) validando `m.seq` antes de mostrar erro manual. | Transparência total para o servidor `hypetvbr.com`. |
| **BUG-05 (Divisão por zero em `Detail.brs`)** | Em `Detail.brs` `showSeason` (L218–226), guardar `if mark[1] > 0` antes de dividir; em `Account.brs` `mergeAccount` (L233–238), ignorar entradas com `numberOf(v[1]) <= 0` ou tratá-las com segurança. | Nenhuma mudança no formato JSON. |
| **BUG-06 (Duplicidade em `closePlayer`)** | Em `Player.brs` `onVideoState` L174–180 (`finished` VOD), definir `m.item.finishedHandled = true` ou zerar `m.started = false` antes de chamar `closePlayer()`, evitando segunda chamada de `rememberPlay`/`syncUp`. | Reduz `POST api/roku/conta` duplicado pela metade ao fim de filmes. |
| **BUG-07 (Reset de `m.retriedMid`)** | Substituído pelo reset de contadores após 45 s contínuos de `"playing"` (item 2.1.B). | Interno ao player. |
| **BUG-08 (`scrub` incompleto)** | Atualizar `scrub()` em `Player.brs` para mascarar também `esc(secret)` e aplicar quando `Len(secret) >= 1` (exceto quando for `"-"` de listas dev). | Melhora privacidade sem alterar payload de `api/report`. |
| **BUG-09 (Cache de `Font`)** | Em `Fonts.brs`, armazenar nós `Font` em cache associativo (ex.: no `m.global` ou dicionário do componente) indexado por `weight + ":" + size.ToStr()`. | Reduz GC/alocação na Render Thread em `KeyItem` e `CardItem`. |

---

## 3. Catálogo de Melhorias e Novas Funcionalidades (Ranqueado)

### 3.1 Tabela Matriz de Priorização (Ordenada por Melhor Custo-Benefício)

| ID | Item | Categoria | Impacto | Esforço / Tempo Estimado | Prioridade | Arquivos Afetados | Risco Técnico |
|---|---|---|---|---|---|---|---|
| **M-01** | Corrigir paginação `more` (race condition com `m.seq`, retry e loop de fim de lista) (**BUG-01**) | Bug | Alto | Rápido (< 1h) | **P0** | `components/MainScene.brs`, `components/Section.brs` | Baixo |
| **M-02** | Watchdog de rebuffering/stall de `position` + alternância automática para Relay pós-início + backoff e reset de estabilidade (**BUG-07**) | Player & Buffer | Alto | Médio (1–3h) | **P0** | `components/Player.brs`, `components/MainScene.xml` | Médio |
| **M-03** | Timeouts diferenciados (12s Live / 22s VOD) + botão emergencial de rota oposta na tela `playerError` (sem alterar `prefs`) | Player & Buffer | Alto | Rápido (< 1h) | **P0** | `components/Player.brs`, `components/MainScene.xml` | Baixo |
| **M-04** | Poda LRU correta de `episodeMarks` + proteção de cota de 16 KB do `roRegistry` + guarda de divisão por zero e deduplicação de `syncUp` (**BUG-02, 03, 05, 06, 08**) | Bug | Alto | Médio (1–2h) | **P0** | `components/Store.brs`, `components/Account.brs`, `components/Detail.brs`, `components/Player.brs` | Baixo |
| **M-05** | `HttpHeaders` (User-Agent configurável na rota direta), `SwitchingStrategy="full-adaptation"`, `bufferingStatus` (%) e `asyncStopSemantics` defensivo | Player & Buffer | Alto | Rápido (< 1h) | **P0** | `components/Player.brs` | Baixo |
| **M-14** | **Tela dedicada `Configurações` (`Settings.brs` + item no `rail`)** e chave `prefs` no `roRegistry`: Rota Live, Rota VOD, User-Agent, Passo de Seek (`10s`/`15s`/`30s`) e bloco info (vídeo/HEVC/HDR + uso do `roRegistry` em KB) | UX / Arquitetura | Alto | Médio (1–2h) | **P0** | `components/Settings.brs`, `components/Store.brs`, `components/MainScene.xml`, `components/MainScene.brs`, `components/Player.brs` | Baixo |
| **M-06** | Retry automático com backoff para falhas transitórias de rede em requisições `GET` da API (**BUG-04**) | Bug | Médio | Médio (1–2h) | **P1** | `components/MainScene.brs`, `components/MainScene.xml` | Baixo |
| **M-07** | Seletor nativo de faixas de Áudio e Legendas no overlay do Player (`availableAudioTracks`/`audioTrack` e `availableSubtitleTracks`/`subtitleTrack`) | Nova Feature | Alto | Médio (2–3h) | **P1** | `components/Player.brs`, `components/MainScene.xml`, `components/Ui.brs` | Médio |
| **M-08** | Correção de nitidez 4K do `backdrop` (720p → 1344×756), detecção `roDeviceInfo` (2160p/HEVC/HDR) e aviso proativo de codec incompatível | 4K | Alto | Rápido (< 1h) | **P1** | `components/MainScene.xml`, `components/Player.brs`, `components/Ui.brs` | Baixo |
| **M-09** | Painel opcional de Diagnóstico Técnico de Stream ("Stats for Nerds": rota, codec, saída 2160p/HDR, bitrate real, buffer %, rebuffers e `decoderStats`), ativado via `Configurações` | 4K / Player & Buffer | Médio | Médio (1–2h) | **P1** | `components/Player.brs`, `components/Settings.brs`, `components/Store.brs`, `components/MainScene.xml` | Baixo |
| **M-10** | Fast Start (`control = "prebuffer"`) na tela de Detalhes ao focar *Assistir* / *Continuar*, controlado via toggle em `Configurações` | Player & Buffer | Médio | Médio (1–2h) | **P1** | `components/Detail.brs`, `components/Player.brs`, `components/Settings.brs`, `components/Store.brs` | Médio |
| **M-11** | Mini-guia / zapping visual de canais ao vivo dentro do player (painel lateral usando `m.zapList` sem sair do vídeo) | Nova Feature | Alto | Médio (2–3h) | **P2** | `components/Player.brs`, `components/MainScene.xml`, `components/Fonts.brs` | Médio |
| **M-12** | Sistema de Favoritos Locais por lista (`f<listKey>`, máx. 20 itens enxutos, fileira no `Início` e botão na tela `Detalhe`/Mini-Guia) | Nova Feature | Alto | Alto (3h+) | **P2** | `components/Store.brs`, `components/Home.brs`, `components/Detail.brs`, `components/Player.brs` | Médio |
| **M-13** | Recursos de QoL em tempo real no Player: Sleep Timer (15/30/60/90 min ou fim do episódio) e botão "Pular Intro" (+85s) | Nova Feature | Médio | Médio (2–3h) | **P2** | `components/Player.brs`, `components/MainScene.xml` | Baixo |
| **M-15** | Cache de nós `Font` (`brandFont`) para reduzir alocações em grades (**BUG-09**) | UX / Performance | Baixo | Rápido (< 1h) | **P3** | `components/Fonts.brs` | Baixo |
| **M-16** | Melhorias de Busca: botão "Limpar" e histórico de buscas recentes da sessão em memória (`m.recentSearches`) | UX | Médio | Rápido (< 1h) | **P3** | `components/Section.brs`, `components/MainScene.xml` | Baixo |
| **M-17** | Pré-aviso visual "Próximo episódio em 10s" com contagem regressiva nos últimos segundos de séries (permitindo cancelar ou pular antes do `finished`) | UX / Nova Feature | Médio | Médio (1–2h) | **P3** | `components/Player.brs`, `components/MainScene.xml` | Baixo |
| **M-18** | Modo de Zoom / Preencher Tela experimental para filmes 21:9 (ajuste de escala/recorte no nó `Video` com reset automático ao fechar) | Nova Feature | Baixo | Médio (1–2h) | **P3** | `components/Player.brs` | Médio |
| **M-19** | Menus dinâmicos em `Filmes`, `Séries` e `Ao Vivo` (barra horizontal `sectionCats`, pílula virtual `Favoritos`, seleção inteligente + `m.lastSectionGroup`, debounce `0.35s`, ordenação local e alternância para Mosaico) | UX / Catálogo | Alto | Médio (2–3h) | **P2** | `components/Section.brs`, `components/MainScene.xml`, `components/MainScene.brs`, `components/SeasonItem.brs` | Médio |
| **M-20** | Cache em RAM com TTL (`m.apiCache`, LRU 12 entradas / 5 min), atalho `Atualizar catálogo` no `rail` e otimização estrita de `loadWidth`/`loadHeight` em renderers | Performance | Alto | Médio (1–2h) | **P2** | `components/MainScene.brs`, `components/Store.brs`, `components/Detail.brs`, `components/CardItem.xml/.brs`, `components/CategoryCard.brs` | Baixo |
| **M-21** | Atalhos rápidos no Player e Busca: Canal Anterior (`Recall` em Live via `replay`), filtro local por tipo na Busca (`Todos`/`Filmes`/`Séries`/`Ao vivo`) e horário de término VOD (`Termina às HH:MM`) | UX / Nova Feature | Alto | Rápido (1h) | **P2** | `components/Player.brs`, `components/Section.brs`, `components/MainScene.xml` | Baixo |
| **M-22** | EPG Xtream (`player_api.php`): grade "Agora / A seguir" em Live e consulta de validade/conexões da lista em `Suas listas`/`Configurações` | Nova Feature | Alto | Médio (2–3h) | **P3** | `components/Connect.brs`, `components/Player.brs`, `components/Settings.brs`, `components/JsonTask.brs` | Médio |
| **M-23** | Expansão de `Configurações`: perfil Watchdog, `MaxBandwidth` HLS, autoplay/tempo de pular intro, tela inicial padrão, tempo do overlay, PIN em Configurações/Listas, teste de rota Direto vs Servidor e limpeza seletiva | UX / Player | Médio | Médio (2–3h) | **P3** | `components/Settings.brs`, `components/Store.brs`, `components/Player.brs`, `components/Parental.brs` | Baixo |
| **M-24** | Gestão de `Continuar assistindo`: remover item individual e marcar como visto diretamente da UI | UX | Médio | Rápido (< 1h) | **P3** | `components/Home.brs`, `components/Detail.brs`, `components/Store.brs`, `components/Account.brs` | Baixo |
| **M-25** | Gaveta de episódios dentro do player VOD para trocar de episódio sem sair do vídeo | UX / Nova Feature | Médio | Médio (1–2h) | **P3** | `components/Player.brs`, `components/MainScene.xml` | Médio |
| **M-26** | Escurecedor automático (screensaver leve) em pausa prolongada no player para proteção de tela | UX / TV | Baixo | Rápido (< 1h) | **P3** | `components/Player.brs`, `components/MainScene.xml` | Baixo |

---

### 3.2 Detalhamento das Novas Funcionalidades e Orçamento do `roRegistry`

- **Orçamento de 16 KB do `roRegistry` (como manter segurança absoluta):**
  - Estado atual por lista: `p<listKey>` (≤ 14 itens ≈ 3,5 KB) + `e<listKey>` (≤ 160 entradas ≈ 4,0 KB).
  - **Favoritos Locais (`M-12`):** armazenar em chave `f<listKey>` com payload mínimo `{ k, kind, id, title(≤48), ext, img }` (truncando `img` apenas para path relativo quando possível) e limite rígido de **20 favoritos** (≈ 2,8 KB máximo). Antes de gravar, validar `registryBytesUsed()`.
  - **Configurações do Player (`M-14`, `M-09`, `M-10`):** chave única global `prefs` (≈ 140 bytes): `{ liveRoute: "auto"|"direto"|"servidor", vodRoute: "auto"|"direto"|"servidor", ua: "roku"|"iptv", seekStep: 10|15|30 }` (expandida na Fase 2 com `prebuffer` e `stats`).
  - **Zero impacto no registro:** Diagnóstico, Seletor de Tela/Temporizador, Mini-Guia Live (`m.zapList`), Sleep Timer, Pular Intro, Histórico de Busca da sessão e todas as melhorias da Fase 5 (`m.apiCache`, menus dinâmicos `m.lastSectionGroup`, ordenação local, Recall Live `m.prevLiveItem`, filtros de busca e horário de término VOD) operam 100% em memória (`m.*`), consumindo **0 bytes** do `roRegistry`.

- **Separação entre `Configurações` e Overlay do Player:**
  - **Tela `Configurações` (`components/Settings.brs`, acessível pelo `rail`):** concentra todas as preferências globais persistidas (rotas Live/VOD, User-Agent, passo de seek e, na Fase 2, Fast Start e Diagnóstico) além do bloco informativo de vídeo 4K/HDR e espaço usado no `roRegistry`.
  - **Dentro do Player (`components/Player.brs`):** overlay permanece limpo, com apenas ações de uso imediato em tempo real: play/pause, seek, **Áudio, Legendas e Opções / Sleep Timer / Zoom** (via `Azul`, `Direita` em Live ou `Cima` em VOD), **Mini-Guia Live** (`Esquerda`), **Favoritar** (`Amarelo` no player ou `Play`/`Amarelo` no Mini-Guia) e **Pular Intro** (`Baixo` + `OK`), mantendo `*` (`options`) 100% livre para a Roku TV. A única exceção para rota fica na tela `playerError`, com botão emergencial para tentar a rota oposta naquela reprodução sem alterar `prefs`.

---

## 4. Roadmap de Execução em Fases

> **Regra de processo (conforme `AGENTS.md`):** Ao finalizar cada fase, atualizar `README.md` e `AGENTS.md` (incluindo o Histórico de Alterações da Documentação) documentando novos campos do `roRegistry`, novos timers/nós em `MainScene.xml`, novas regras de negócio e comportamentos confirmados em TV real.

### Fase 1: Estabilidade do Player, Base de Configurações e Bugs Críticos (`P0`) — ✅ Implementada e validada na TV
- **Itens:** `M-01`, `M-02`, `M-03`, `M-04`, `M-05`, `M-14` (base de `Configurações` + `prefs`).
- **Arquivos afetados:** `components/Settings.brs` (novo), `components/Player.brs`, `components/MainScene.xml`, `components/MainScene.brs`, `components/Section.brs`, `components/Store.brs`, `components/Account.brs`, `components/Detail.brs`.
- **Critérios de validação na Roku TV (Sideload + Telnet `<IP_ROKU> 8085`):**
  1. **Tela `Configurações` e Persistência `prefs`:** Navegar pelo `rail` até *Configurações*, alternar Rota Live, Rota VOD, User-Agent e Passo de Seek, conferir atualização imediata do espaço `KB / 16 KB`, reiniciar o app e confirmar persistência das escolhas.
  2. **Teste de Stall/Queda em Live e VOD:** Iniciar canal ao vivo; bloquear temporariamente o acesso direto ao painel Xtream (ou simular queda de rede por 15 s). Confirmar no log da porta `8085` que o `stallTimer` dispara após ~12 s, alterna para `api/stream` automaticamente e retoma sem congelar no spinner.
  3. **Teste de Sessão Longa:** Forçar 1 erro após `m.started = true`, aguardar 50 s de reprodução estável, forçar 2ª falha e confirmar nova recuperação bem-sucedida.
  4. **Teste de Rota Emergencial em `playerError`:** Forçar erro com rota fixa (`Sempre Direto` em canal problemático) e acionar o botão emergencial *"Tentar via Servidor"* na tela de erro, confirmando que reproduz sem alterar a opção salva em `Configurações`.
  5. **Teste de Paginação `more` (`Section.brs`):** Entrar em categoria grande (> 100 títulos), rolar até disparar `more` e pressionar `Back` imediatamente para trocar de categoria. Confirmar que nenhum título da categoria antiga vaza para a nova.
  6. **Teste de Cota e Integridade do `roRegistry`:** Verificar via log que `saveJson` retorna `true`, `episodeMarks` remove o item mais antigo por timestamp ao passar de 160, e `closePlayer` após término de filme dispara apenas **1** `POST api/roku/conta`.

### Fase 2: Experiência 4K, Áudio/Legendas e Controles Avançados (`P1`) — ✅ Implementada e validada na TV (4K/HDR confirmados)
- **Itens:** `M-06`, `M-07`, `M-08`, `M-09` (incl. toggle em `Configurações`), `M-10` (incl. toggle em `Configurações`).
- **Arquivos afetados:** `components/MainScene.brs`, `components/MainScene.xml`, `components/Player.brs`, `components/Detail.brs`, `components/Settings.brs`, `components/Store.brs`, `components/Ui.brs`.
- **Critérios de validação na Roku TV (Sideload + Telnet `8085`):**
  1. **Teste em TV 4K:** Ativar Diagnóstico em `Configurações`; abrir filme/série em 4K HEVC (MKV/MP4/HLS); validar exibição de `videoFormat = "hevc"`, `GetVideoMode()` (`2160p...`), flags HDR do display e `streamBitrate`/`measuredBItrate` atualizando sem erros BrightScript no console `8085`. Verificar nitidez do `backdrop` no `Início` e `Detalhe`.
  2. **Teste de Áudio e Legendas:** Abrir título multi-áudio/legenda (MKV ou HLS); pressionar `*` (`options`), trocar faixa de áudio e alternar legenda entre Desativada/Português/Inglês, confirmando troca em tempo real no vídeo.
  3. **Teste de `prebuffer` (`M-10`):** Com Fast Start ativado em `Configurações`, abrir página `Detalhe`, aguardar 2 s com foco em `Assistir` e pressionar `OK`; confirmar início visivelmente mais rápido e ausência de conflito/travamento ao voltar rapidamente (`Back`) antes do play ou trocar de episódio na grade.
  4. **Teste de Retry de API (`M-06`):** Simular perda momentânea de conexão ao abrir `Início` ou `Detalhe` e religar em seguida; confirmar recuperação automática pelo backoff antes de mostrar tela de falha.

### Fase 3: Mini-Guia Live, Favoritos Locais e QoL (`P2`) — ✅ Implementada (pendente validação na TV)
- **Itens:** `M-11`, `M-12`, `M-13`.
- **Arquivos afetados:** `components/Player.brs`, `components/MainScene.xml`, `components/MainScene.brs`, `components/Store.brs`, `components/Home.brs`, `components/Detail.brs`, `components/Fonts.brs`.
- **Critérios de validação na Roku TV (Sideload + Telnet `8085`):**
  1. **Mini-Guia Live:** Durante reprodução de canal ao vivo, abrir o mini-guia, navegar pelos canais da categoria e selecionar outro canal; confirmar troca direta de canal sem retornar à grade de categorias e sem erro de foco em `m.remote`.
  2. **Favoritos Locais:** Favoritar/desfavoritar filmes, séries e canais; confirmar aparição na fileira de Favoritos do `Início`, persistência após reabrir o app e respeito ao teto de 20 itens / cota de 16 KB.
  3. **Sleep Timer & Pular Intro:** Ativar Sleep Timer curto (teste com 1 min em debug ou 15 min) e validar parada limpa (`closePlayer` + salvamento de progresso); validar botão *"Pular Intro"* nos primeiros minutos de episódio.

### Fase 4: Polimento de Performance, Busca e Extras (`P3`) — ✅ Implementada (pendente validação na TV)
- **Itens:** `M-15`, `M-16`, `M-17`, `M-18`.
- **Arquivos afetados:** `components/Fonts.brs`, `components/Section.brs`, `components/Player.brs`, `components/MainScene.xml`.
- **Critérios de validação na Roku TV (Sideload + Telnet `8085`):**
  1. **Cache de Fontes (`M-15`):** Navegar rapidamente por `keys`, `mosaic` e `rows` monitorando memória/logs de SceneGraph (`sgnodes` no console `8085` ou fluidez visual sem engasgos).
  2. **Busca (`M-16`):** Testar botão *"Limpar"* e seleção de termos recentes da sessão.
  3. **Contagem de Próximo Episódio & Zoom (`M-17`, `M-18`):** Validar exibição do aviso de próximo episódio faltando ~15 s para o fim com opção de cancelar/pular, e testar alternância de Zoom em filme ultrawide (`21:9`) garantindo restauração de escala `1.0` ao fechar o player.

### Fase 5: Menus Dinâmicos, Cache em RAM e Atalhos Rápidos (`P2`) — ✅ Implementada (pendente validação na TV)
- **Itens:** `M-19`, `M-20`, `M-21` (consumo adicional no `roRegistry`: **0 bytes**).
- **Arquivos afetados:** `components/Section.brs`, `components/MainScene.xml`, `components/MainScene.brs`, `components/Store.brs`, `components/Detail.brs`, `components/Player.brs`, `components/CardItem.xml/.brs`, `components/CategoryCard.brs`, `components/SeasonItem.brs`.
- **Escopo implementado:**
  - **Menus dinâmicos em `Filmes`, `Séries` e `Ao vivo` (`M-19`):** abertura direta com barra horizontal deslizável de categorias (`sectionCats` usando `SeasonItem`), pílula virtual `Favoritos` no início quando há favoritos do `kind`, seleção inteligente inicial (priorizando lançamentos/destaques/4K/aberto/esporte/nacional e lembrando a última categoria em `m.lastSectionGroup[kind]`), debounce de `0.35s` (`catSwitchTimer`) ao navegar pelas pílulas, ordenação local (`Padrão` / `Recentes` / `Nota` / `A-Z` em VOD; `Padrão` / `A-Z` em Live) e alternância opcional para a grade em Mosaico (`Ver categorias`).
  - **Performance e cache em RAM (`M-20`):** cache LRU `m.apiCache` (máx. 12 entradas, TTL de `5 minutos`) para `secao`, `titulos` inicial e `titulo`, invalidado em troca de lista (`openList`), alteração de controle parental (`saveParental`) e pelo atalho **Atualizar catálogo** no `rail`; `loadWidth`/`loadHeight` estritos em `CardItem` (`212×318` / `384×216`) e `CategoryCard` (`120×180`).
  - **Atalhos rápidos (`M-21`):** Canal Anterior (`Recall`) em TV ao vivo com a tecla `replay`; pílulas de filtro local por tipo na Busca (`Todos`, `Filmes`, `Séries`, `Ao vivo` com contagem); horário estimado de término no overlay VOD (`Termina às HH:MM`).
- **Critérios de validação na Roku TV (Sideload + Telnet `8085`):**
  1. **Seções dinâmicas (`M-19`):** Abrir `Filmes`, `Séries` e `Ao vivo` confirmando abertura direta na barra de categorias + grade, presença de `Favoritos` quando aplicável, rolagem suave nas pílulas com debounce `0.35s`, paginação `de=` funcionando, alternância de ordenação local e ida/volta com **Ver categorias** e `Back`.
  2. **Cache e Atualização (`M-20`):** Reabrir categorias/detalhes visitados recentemente confirmando abertura instantânea sem spinner; usar **Atualizar catálogo** no menu lateral e alternar controle parental para confirmar invalidação imediata.
  3. **Atalhos (`M-21`):** Trocar de canal ao vivo e testar `replay` (Recall ida e volta); buscar termo amplo e alternar entre `Todos` / `Filmes` / `Séries` / `Ao vivo`; conferir `Termina às HH:MM` atualizado durante seek/reprodução VOD.

### Fase 6: EPG Xtream, Configurações Avançadas e UX do Player (`P3`) — ✅ Implementada (pendente validação na TV)
- **Itens:** `M-22`, `M-23`, `M-24`, `M-25`, `M-26`.
- **Arquivos afetados:** `components/Ui.brs`, `components/Store.brs`, `components/MainScene.xml`, `components/MainScene.brs`, `components/Parental.brs`, `components/Connect.brs`, `components/ListItem.brs`, `components/Settings.brs`, `components/Home.brs`, `components/Detail.brs`, `components/Player.brs`.
- **Escopo implementado:**
  1. **EPG e status da conta Xtream (`M-22`):** `player_api.php` via `JsonTask` para listas Xtream padrão (sem credenciais em logs/reports), exibindo `"Agora / A seguir"` no overlay Live e Mini-Guia (`m.epgCache`, 30 canais / TTL 5 min em RAM) e validade/conexões ativas em *Suas listas* (`fetchListsStatus`, `m.listStatusCache` em RAM).
  2. **Expansão de `Configurações` (`M-23`):** 15 cards roláveis com altura dinâmica (`scrollSettings`) — perfil Watchdog (`Agil`/`Equilibrado`/`Tolerante`), `MaxBandwidth` HLS (`Auto`/`10`/`5`/`2,5 Mbps`), toggle de autoplay, salto do Pular Intro (`Desativado`/`60s`/`85s`/`90s`), tempo do overlay (`3s`/`4s`/`6s`/`8s`), tela inicial ao abrir o app (`Início`/`Ao vivo`/`Filmes`/`Séries`/`Último canal`), proteção com PIN em *Configurações*/*Suas listas*, teste de conexão paralelo *Direto vs Servidor* e limpeza seletiva / restauração de padrões.
  3. **Gestão de `Continuar assistindo` e "Marcar como visto" (`M-24`):** `*` em *Continuar assistindo* (`Home.brs`) abre confirmação para remover item específico; botão *Marcar como visto* e atalho `*` nos episódios (`Detail.brs`) registram conclusão e sincronizam com a conta.
  4. **Gaveta de episódios no player (`M-25`):** painel lateral `epDrawerPanel` (via `Opções` ou pílula `Episódios` com `Baixo`) para alternar temporadas/episódios sem sair da reprodução (`*` segue liberado para a Roku TV).
  5. **Escurecedor automático em pausa longa (`M-26`):** `pauseDimmer` ativado após `120s` contínuos pausado; qualquer tecla (exceto `*`) desperta o player sem disparar seek/play acidental.
- **Critérios de validação na Roku TV (Sideload + Telnet `8085`):**
  1. **EPG e Status (`M-22`):** Abrir *Suas listas* em lista Xtream padrão e confirmar exibição de status/vencimento/telas sem travar a UI; abrir canal ao vivo e Mini-Guia confirmando *"Agora / A seguir"* sem erro no console `8085`.
  2. **Configurações (`M-23`):** Testar todos os 15 cards e a barra de rolagem até `settingsInfo`; validar trava de PIN ao abrir *Configurações* e ao apagar lista; rodar *Testar Conexão* e testar *Limpeza Seletiva*.
  3. **Progresso, Gaveta e Escurecedor (`M-24`, `M-25`, `M-26`):** Remover item em *Continuar assistindo* com `*`; marcar filme e episódio como visto em `Detalhe`; abrir gaveta `Episódios` em série e confirmar troca instantânea; pausar vídeo por 2 min para validar `pauseDimmer` e confirmar que `*` continua abrindo as configurações da Roku TV em qualquer painel.
