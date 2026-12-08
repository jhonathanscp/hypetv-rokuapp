# AGENTS.md — Guia Operacional para Agentes de IA (HypeTv Roku TV)

Este documento define o contexto arquitetural, as convenções, as restrições críticas e o protocolo de manutenção para qualquer agente de IA que analise ou modifique este repositório.

> **Base da informação:** Análise estática completa de `manifest`, `source/main.brs` e `components/*` (versão **3.2.0** do aplicativo). Sempre distinga o que é **Confirmado (código)** do que é **Inferido (comentário/uso de campos)**. Consulte também [README.md](README.md).

---

## 1. Stack e Modelo de Execução (Roku BrightScript + SceneGraph)

- **Plataforma e resolução:** Roku OS (BrightScript + SceneGraph XML), travado em `ui_resolutions=fhd` (`1920×1080`) em `manifest`. Não utiliza bibliotecas externas (`sg_component_libs`), constantes de build (`bs_const`) nem `Roku_Ads`.
- **Isolamento de threads (regra estrita do Roku OS):**
  - **Main/App Thread (`source/main.brs`):** Apenas instancia `roSGScreen`, cria `MainScene`, observa `exitApp` e executa `wait(0, port)`. Não contém lógica de negócio.
  - **Render Thread (`components/MainScene.xml` + 12 scripts `.brs` + 5 item renderers):** Responsável por UI, eventos de controle remoto (`onKeyEvent`), estado `m.*`, persistência local (`roRegistrySection`) e controle do nó `Video`. **É proibido** executar chamadas de rede bloqueantes, loops de espera (`wait()`) ou instanciar `roUrlTransfer` nesta thread (motivo pelo qual `esc()` em `components/Ui.brs` faz *percent-encoding* manualmente).
  - **Task Thread (`components/JsonTask.xml` / `components/JsonTask.brs`):** Única thread autorizada a fazer requisições HTTP/HTTPS via `roUrlTransfer` (`AsyncGetToString` / `AsyncPostFromString` com `wait(timeout * 1000, port)`).
- **Comunicação entre threads e componentes:**
  - Requisições disparam um novo nó `JsonTask` via `ask()` (`components/MainScene.brs`), passando `url`, `method`, `body`, `headers`, `timeout` e `tag`, e retornando dados via campo `<field id="done" type="boolean" alwaysNotify="true" />` observado por `onAnswer`.
  - Dados de listas e grades são sempre construídos como `ContentNode` com campos customizados via `addFields(...)`.
- **Escopo único na `MainScene`:** Todos os 12 scripts listados em `components/MainScene.xml` executam no mesmo contexto `m` e compartilham o mesmo namespace global de funções.

---

## 2. Mapa de Impacto por Camada

| Arquivo | Responsabilidade / Quando Editar |
|---|---|
| `manifest` | Metadados do canal (`title`, `subtitle`, versão), ícones, splash screen e `ui_resolutions`. |
| `source/main.brs` | Ponto de entrada (`Main`), criação da `roSGScreen`, loop de `roMessagePort` e encerramento via `exitApp`. |
| `components/MainScene.xml` | Declaração visual de todas as páginas (`connect`, `devcode`, `listsPage`, `parentalPage`, `settingsPage` com `settingsViewport`/`settingsScroll`/`settingsCounter`/`settingsScrollThumb`, `home`, `section` com `vodHub`/`vodTop10Row`/`vodNewRow`/`vodCatsGrid`/`sectionActions`/`sectionCats`/`titles`/`liveList`, `search` com `searchFilters`, `detail`), overlays (`topBar`, `rail`, `backdropGroup`, `loading`, `status`, `player` com `videoViewport`/`videoFrame`, `playerEpg`, `epPill`, `pauseDimmer`, `statsPanel`, `trackPanel` de `Opções`, `guidePanel` com EPG, `epDrawerPanel`, `skipIntroPill`, `nextCountdown`), `recentBox` na busca, timers (`catSwitchTimer`, `sectionEpgTimer`, `startTimer`, `stallTimer`, `reconnectTimer`, `apiRetryTimer`, `sleepTimer`, `epgTimer`, `guideEpgTimer`, `pauseDimTimer`), animações (`slide`, `settingsSlide`, `spin`) e inclusão de `<script>`s. |
| `components/MainScene.brs` | Inicialização (`init`), `m.server`, despachante de rede (`ask`, `askApi`, `onAnswer` com rotas `acct-`, `epg-`, `lstat-`, `nettest-`, `secall-`, `hubfill-`, `onApiRetryFire`, `failed`, `retryFailed`), cache LRU em RAM (`m.apiCache`, TTL 5 min), controle de páginas (`showPage`, `restorePage`), menu lateral (`buildRail` com `Atualizar catálogo` no topo acima de `Início`, `Ao vivo*`, espaçamento e `Configurações`/`Suas listas` embaixo, `paintRail`, `railKey`, `refreshCatalog`), foco (`focusZone`, `lift`) e roteamento de teclas (`onKeyEvent`, `goBack`). |
| `components/JsonTask.xml` / `components/JsonTask.brs` | Transporte HTTP/HTTPS (`roUrlTransfer`), certificados `common:/certs/ca-bundle.crt`, timeout e `ParseJson`. |
| `components/Store.brs` | Persistência em `roRegistrySection("HypeTv")`, proteção de cota de 16 KB (`registryBytesUsed`, `reclaimRegistrySpace`), preferências expandidas (`prefs` + `saveLastLive`), favoritos locais (`f<listKey>`, `toggleFavorite`, `visibleFavorites`, `compactImg`), gestão de listas (`addLists`, `removeList`, `useList`), `listHeaders`, `pinHash`, invalidação de `m.apiCache`/`m.sectionAllCache` em `saveParental`, remoção individual (`removeContinueItem`) e registro/poda LRU de progresso (`rememberPlay`, `pruneEpisodeMarks`). |
| `components/Connect.brs` | Tela *Conecte sua lista* (QR/código + long-poll), *Digitar na TV* (`StandardKeyboardDialog`), *Código de desenvolvedor* (`api/dev`) e tela *Suas listas* (`listsKey`, consulta de status Xtream `fetchListsStatus` com cache em RAM `m.listStatusCache` e trava de PIN na remoção). |
| `components/Account.brs` | Sessão da conta HypeTv (`signIn`, `signOut`, `accountGone`), listas dev da conta e merge de progresso (`syncDown`, `syncUp`, `mergeAccount`). |
| `components/Parental.brs` | Fluxo de criação/validação de PIN de 4 dígitos (acessado via *Configurações* com `showParental(true)`), trava opcional `pinLockActive`/`requestPinGate`, toggle do controle parental e filtragem local (`visibleProgress`, `isAdultText`). |
| `components/Settings.brs` | Tela *Configurações*: painel deslizante vertical dinâmico (`scrollSettings`, `settingsSlide`, 16 cards incluindo `Controle Parental`), edição e persistência de `prefs` (rotas Live/VOD, Watchdog, `MaxBandwidth` HLS, User-Agent, passo de seek, autoplay, Pular Intro, tempo de overlay, Fast Start, tela inicial, trava de PIN, diagnóstico `stats`), teste de conexão (`runConnectionTest`), limpeza seletiva (`confirmCleanupAction`) e resumo de hardware 4K/HDR e uso do `roRegistry`. |
| `components/Home.brs` | Tela *Início*: `hero`, fileiras locais *Continuar assistindo* (`addContinue`, `resume`, remoção via `*` em `onRemoveContinueChosen`) e *Favoritos* (`visibleFavorites`, canais com `mode = "channelPoster"`), fileiras do servidor (`buildRows`) e redirecionamento para `m.pendingStartPage`. |
| `components/Section.brs` | Seções dinâmicas *Filmes* e *Séries* em modo vitrine (`vodHub` com 4 pílulas `vodHubPills`, `Top 10`, `Novos` e `Explorar por categoria` em `vodCatsGrid`, abrindo o modo grade com retorno via `Back`), *Ao vivo* (pílulas horizontais fixas `sectionCats` via `liveBucketFor`: `Todos`, `Favoritos`, `Recentes` em RAM `m.recentLive`, e 13 categorias mapeadas por nome de pasta com agregação `secall-`/`m.sectionAllCache["live\|<bucket>"]` até 800 canais, lista vertical em formato de guia EPG `liveList`/`LiveEpgItem` com `sectionEpgTimer` e sem botão `Ver categorias`), troca de categoria só por `OK` (`catSwitchTimer` declarado, mas não iniciado), ordenação local, toggle para mosaico em VOD, paginação `de` e tela *Busca* (`Limpar`, filtros locais `searchFilters`, `recentBox` e debounce `typing`). |
| `components/Detail.brs` | Página de detalhes de filme/série, temporadas, episódios, botões `Favoritar`/`Nos favoritos` e `Marcar como visto`, atalho `*` na grade de episódios para marcar visto, cálculo de `nextEp`, `m.autoPlay` e disparo de `prebufferItem` quando habilitado. |
| `components/Player.brs` | Reprodução via `Video`, Fast Start (`prebufferItem`/`stopPrebuffer`), resolução de URLs (`attemptsFor`, `MaxBandwidth` HLS), `HttpHeaders`, `SwitchingStrategy`, `bufferingStatus`, `asyncStopSemantics`, `stallTimer` e `startTimer` configuráveis (`watchdogConfig`), backoff (`reconnectTimer`), liberação de `*` (`options`) no player para o sistema da TV, EPG ao vivo (`fetchEpgForChannel`, `m.epgCache`), gaveta de episódios (`epDrawerPanel` + `epPill`), escurecedor em pausa longa (`pauseDimmer`), painel direto `Opções` (`trackPanel` via `Azul`, `Direita` em Live ou `Cima` em VOD: Episódios em séries, Temporizador `sleepTimer`, 2 modos de Tela seguros em `videoZoomModes` — `Normal (16:9)` e `Reduzido (90%)` — via `m.videoFrame.scale` com `<Video>` fixo em `1920×1080`, e Favoritos), atalho `Amarelo`, Canal Anterior (`recallPreviousLiveChannel`), Mini-Guia Live (`guidePanel`), `Pular intro` configurável, contagem `nextCountdown`, horário de término VOD (`endClockOf`), diagnóstico `statsPanel`, botão emergencial em `playerError`, seek configurável, zapping e `reportFailure`. |
| `components/Ui.brs` | Helpers de UI (`makeButton`, `makeButtons`, `paintButtons`, `moveAlong`, `makeFacts`, `accentTitle`, `confirm`), `deviceVideoCaps`, `joinStrings`, helpers Xtream/tempo (`isStandardXtreamList`, `supportsXtreamApi`, `xtreamBaseUrl`, `decodeXtreamText`, `formatEpochDate`, `formatEpochTime`, `parseDurationSeconds`) e helpers defensivos de JSON/URL (`text`, `isTrue`, `arrayOf`, `firstOf`, `score`, `picture`, `esc`, `clockOf`, `leftOf`). |
| `components/Fonts.brs` | Fábrica de nós `Font` (`brandFont`) apontando para `pkg:/fonts/*.ttf` com cache em memória (`m.fontCache`). |
| `components/CardItem.xml` / `.brs` | Renderer de cards (`poster`, `rank`, `wide`, `channel`, `channelPoster`) com `loadWidth`/`loadHeight` estritos por modo (`212×318` / `384×216`). |
| `components/CategoryCard.xml` / `.brs` | Renderer de card de categoria com leque de até 3 pôsteres (`120×180`). |
| `components/KeyItem.xml` / `.brs` | Renderer de tecla para `pad`, `pinPad` e `keys`. |
| `components/ListItem.xml` / `.brs` | Renderer de item da lista salva em `listGrid`. |
| `components/LiveEpgItem.xml` / `.brs` | Renderer de linha vertical EPG para `liveList` em *Ao vivo* (`1668×96`: logo `60×60`, nome, título do programa atual, barra de progresso coral com `até HH:MM`, bloco `A seguir` à direita e estrela de favorito reativa via `observeField`). |
| `components/SeasonItem.xml` / `.brs` | Renderer de pílula em `seasons` (`Detail`) e `sectionCats` (`Section`). |
| `fonts/` e `images/` | Fontes `.ttf`/licenças `OFL-*.txt` e assets PNG/9-patch referenciados por `pkg:/...`. |

---

## 3. Convenções do Código Existente

### 3.1 Estrutura de Módulos e Nomenclatura
- **Ciclo padrão de módulo de página:**
  - `setup<Modulo>()` — resolve nós via loop `for each id in [...] : m[id] = m.top.findNode(id) : end for`, define fontes e registra `observeField`.
  - `show<Modulo>(...)` — define `m.pageId`, chama `showPage(...)`, inicializa estado, dispara requisição se necessário e chama `focusZone(...)`.
  - `fill<Modulo>(data)` — popula `ContentNode`s ou labels com o retorno da API.
  - `<modulo>Key(key as string) as boolean` — trata eventos de controle remoto quando a página está ativa.
  - `on<Evento>()` — callbacks de `observeField` (ex.: `onRowItem`, `onSeasonFocused`, `onVideoState`).
- **Estado compartilhado:** Variáveis de estado da cena vivem em `m.*` (ex.: `m.zone`, `m.page`, `m.pageId`, `m.seq`, `m.stack`, `m.lists`, `m.listIndex`, `m.parental`, `m.prefs`, `m.account`). Evite nomes genéricos ao criar novos campos em `m` para não colidir entre os 12 scripts.
- **Idioma:** Comentários e nomes de símbolos internos são em **inglês** (com alguns nomes de endpoints/rotas em português vindos do servidor); todos os textos exibidos ao usuário são em **português do Brasil**.
- **Inclusão de novos scripts:** Qualquer novo `.brs` de página/utilitário usado pela cena principal precisa de `<script type="text/brightscript" uri="..." />` em `components/MainScene.xml`.

### 3.2 Padrão de Rede e Parsing Defensivo
- **Tags e concorrência (`components/MainScene.brs`):**
  - Toda chamada usa `ask(what, url, opts)` ou `askApi(what, path)`. O `tag` gerado tem o formato `"<what>:<m.seq>"`.
  - Requisições de conta usam `askAccount` (`components/Account.brs`), gerando `"acct-<what>-<seq>"` para não serem descartadas por navegação de tela.
  - **Para adicionar um novo endpoint:**
    1. Escolha um identificador `what` único.
    2. Use `askApi(what, path)` se o endpoint pertencer a `api/roku/lista/...` e exigir `listHeaders(currentList())` + retry com `OK`; caso contrário, use `ask(...)` ou `askAccount(...)`.
    3. Adicione o tratamento da resposta em `onAnswer` (`components/MainScene.brs`) — ou dentro de `onConnectAnswer` / `onAccountAnswer` conforme o domínio.
- **Leitura segura de JSON:** Nunca acesse campos de JSON assumindo o tipo sem checagem. Use sempre os helpers de `components/Ui.brs`: `text(v)`, `isTrue(v)`, `arrayOf(v)`, `firstOf(a, b)` e `numberOf(v)` (`components/Account.brs`).

### 3.3 Padrão Visual, Botões e Renderers
- **Paleta de cores (`0xRRGGBBAA`):**
  - Fundo principal: `0x0A0A0FFF` (em `manifest`: `#0A0A0F`)
  - Texto primário: `0xEDEDF0FF`
  - Texto secundário: `0xC8C8D0FF` / `0x9A9AA6FF` / `0x8F8F9AFF`
  - Acento coral (caret, barra de progresso, estrela): `0xFF7F5CFF`
  - Erro/alerta: `0xFF8A8EFF` / `0xFF6369FF`
- **Tipografia e botões:** Use `brandFont(size, weight)` (`"r"`, `"b"`, `"serif"`, `"mono"`) de `components/Fonts.brs`. Para botões em pílula, use `makeButtons` / `paintButtons` / `moveAlong` (`components/Ui.brs`).
- **Renderers customizados:** Sempre implemente `<interface>` padrão (`itemContent`, `width`, `height`, `focusPercent`, e `itemHasFocus`/`gridHasFocus` ou `rowListHasFocus`/`rowHasFocus`), mantenha `drawFocusFeedback="false"` no `MarkupGrid`/`RowList` pai e desenhe o anel de foco (`ring_*.9.png`) dentro do próprio componente.

---

## 4. Restrições e Cuidados Críticos (O Que Não Quebrar)

1. **Contrato do `roRegistry` (`components/Store.brs`, `components/Account.brs`):**
   - Não renomeie a seção `"HypeTv"` nem as chaves `lists`, `current`, `parental`, `prefs`, `account`, `p<listKey>`, `e<listKey>`, `f<listKey>`.
   - **Não altere** a fórmula de `listKey` (primeiros 10 chars hex de MD5 de `servidor + Chr(10) + usuario`) nem o prefixo de `pinHash` (`"hypetv-roku-pin:" + pin`): alterá-los invalida o histórico e o PIN de dispositivos em produção.
   - Respeite o orçamento de **16 KB** do `roRegistry` da Roku e os limites de poda (**14** itens em `m.progress`, **160** em `m.episodeMarks` com poda LRU por `at`, **20** favoritos em `m.favorites`, título truncado em **70** chars no progresso, **48** nos favoritos e **300** no `syncUp`, além de `img` compactado via `compactImg`). Sempre use `saveJson()` com verificação de retorno booleano.
2. **Contratos HTTP e Headers (`components/Store.brs`, `components/Account.brs`, `components/Player.brs`):**
   - Preserve os nomes exatos dos headers: `x-hypetv-servidor`, `x-hypetv-usuario`, `x-hypetv-senha`, `x-hypetv-parental` (`"1"`) e `authorization: Bearer <token>`.
   - Mantenha `esc()` nos valores de `x-hypetv-*` em `listHeaders`.
   - Preserve os caminhos de API (`api/roku/codigo`, `api/roku/qr.png`, `api/roku/lista/*`, `api/dev`, `api/conta/*`, `api/roku/conta`, `api/stream`, `api/report`) e a construção de URL direta Xtream (`<base>/<movie|series|live>/<usuario>/<senha>/<id>.<ext>`).
3. **Semântica de `m.seq` e tags:** Não remova o incremento de `m.seq` em trocas de página/grupo/busca nem a verificação em `onAnswer` (incluindo `what = "more"`), evitando race conditions visuais.
4. **Foco e Controle Remoto (`components/MainScene.brs`, `components/Parental.brs`, `components/Settings.brs`):**
   - Nunca dê foco à `Scene` (`m.top.setFocus(true)`); zonas sem lista/grade (como `rail`, `settings`, `sectionActions`, `searchFilters`, `recent` e botões) devem focar `m.remote` via `focusZone()` para evitar que `RowList`/`MarkupGrid` capturem setas por baixo do menu ou overlay. No player, overlays internos (`guidePanel`, `trackPanel`, `playerError`) interceptam teclas dentro de `playerKey` mantendo `m.zone = "video"`.
   - Em `askApi`, chamadas cacheáveis (`section`, `titles` inicial, `detail`) podem responder sincronamente via `m.apiCache`; portanto, sempre chame `focusZone(...)` **antes** de `askApi` ao abrir `section` ou `detail`.
   - Ao sair/trocar de categoria em `section` (`showPage`, `restorePage`, `openSectionMosaic`, `onSectionCatSelected`), pare sempre `m.catSwitchTimer` (mantido por segurança, mas não é mais iniciado), e proteja `onSectionCatFocused` com `m.sectionCatsReady`.
   - Mantenha o bloqueio de **400 ms** em `parentalKey` (`m.pinClosed.TotalMilliseconds() < 400`) ao fechar o teclado de PIN.
   - Mantenha a observação de `exitApp` em `source/main.brs` para saída limpa pela tela de confirmação.
5. **Segurança e Privacidade nos Logs/Reports (`components/Player.brs`):**
   - **Segurança em logs e reports:** Nunca logue ou envie `usuario`/`senha` (nem URLs com `player_api.php?username=...`) para `api/report`, UI de erros ou mensagens ao usuário — mantenha e utilize `scrub()`.
   - **Cache e RAM extras:** EPG ao vivo (`m.epgCache`: máx. 120 canais, TTL `300s`, 0 bytes no `roRegistry`, incluindo `nowTitle`/`nextTitle`/`nowStartTs`/`nowEndTs`/`nextStartTs`), canais ao vivo recentes da sessão (`m.recentLive`: máx. 20 canais em RAM, limpos em `openList()`) e status das listas (`m.listStatusCache`, RAM apenas) são limpos em `openList()` / `refreshCatalog()`.
   - **Nunca** intercepte `"options"` (`*`) dentro do player (`playerKey`, `guideKey`, `trackKey`, `epDrawerKey` e o handler do `pauseDimmer` devem retornar `false` para `"options"`) para preservar as configurações nativas da Roku TV.
   - **Pause Dimmer (`pauseDimmer`, `pauseDimTimer`):** `120s` contínuos em `state = "paused"` ativam o escurecedor; qualquer tecla exceto `"options"` apenas desliga o escurecedor sem acionar play/seek.
6. **Limites e Temporizações Críticas:**
   - Seções e Cache em RAM: troca de categoria só ao pressionar `OK` (`catSwitchTimer` continua declarado em `MainScene.xml`, mas não é mais iniciado); cache LRU `m.apiCache` de até **12 entradas** com TTL de **5 minutos** (`300s`, 0 bytes no `roRegistry`), e cache `m.sectionAllCache` em RAM (até **800 itens** por seção/bucket agregados para *Séries -> Todos*, *Ao vivo -> Todos* e categorias mapeadas `live|<bucket>` em A–Z), invalidados em `openList()`, `saveParental()` e `refreshCatalog()`.
   - Busca: mínimo 2 caracteres, debounce `0.6s` (`typing`), filtro local por tipo em `searchFilters` (`Todos`/`Filmes`/`Séries`/`Ao vivo`) e até **5 termos** recentes apenas em memória (`m.recentSearches`, limpos ao trocar de lista).
   - Player: timeout inicial `12s` Live / `22s` VOD (`startTimer`), watchdog pós-início `stallTimer` (`2s`, limite `12s` Live / `18s` VOD), até `3` reconexões com backoff (`1.5s`, `3.0s`, `5.0s` em `reconnectTimer`) e reset após `45s` estáveis, `PlayStart = start - 3` (quando `start > 10`), seek `±seekStep` (`10`/`15`/`30s`) / `±60s` aplicado após `0.7s` (`seekTimer`) até `duration - 5`, Recall ao canal anterior em Live via `replay`, horário de término VOD (`Termina às HH:MM` via `endClockOf`), salvamento periódico a cada `15s` (`saveTimer`), conclusão em `>= 95%` da duração ou `< 90s` restantes, registro em `Continuar assistindo` somente após `>= 20s` assistidos.
   - Player (QoL e Extras): Sleep Timer com ciclo `[Desligado, 15, 30, 60, 90 min]` (+ `"Fim do episódio"` em VOD) via `sleepTimer` de `60s`, `Pular intro (+85s)` habilitado em séries nos primeiros `0–300s` (`d > 240s` via `canSkipIntro()`) e exibido apenas junto com `m.overlay.visible` (sumindo em `4s` em `hideOverlay()` ou acessível por `▼`), contagem `nextCountdown` nos últimos `15s` (`d > 60s`), e 2 modos de Tela seguros em `videoZoomModes()` (`Normal (16:9)` `[1.0, 1.0]` e `Reduzido (90%)` `[0.9, 0.9]`) aplicados em `m.videoFrame.scale` com `<Video>` fixo em `1920×1080` dentro de `videoViewport` (`clippingRect`), sempre restaurados para `"normal"` em `play()` e `closePlayer()`. **Regra de hardware Roku TV (confirmado em TV real):** nunca adicione modos com `scale > 1.0` em `videoZoomModes()`, pois ampliar ou esticar o container além de `100%` gera artefatos de imagem e distorção de cor no plano de vídeo em hardware.
   - Separação UI e teclas na Roku TV: mantenha preferências globais na tela `Configurações` (`components/Settings.brs`); o overlay normal do player deve conter apenas controles em tempo real (play/pause, seek, mini-guia Live via `Esquerda`, painel direto `Opções` via `Azul` / `Direita` em Live / `Cima` em VOD, favorito direto via `Amarelo` no player ou `Play`/`Amarelo` no mini-guia, pular intro via `Baixo` + `OK` e botão emergencial de rota oposta apenas em `playerError`). **Nunca** intercepte `"options"` (`*`) dentro do player (`playerKey`, `guideKey` e `trackKey` devem retornar `false` para `"options"`) para preservar as configurações nativas da Roku TV.
   - Fast Start (`prebuffer`): ao passar de `prebuffer` para `play`, **nunca reatribua `m.video.content`** quando o `ContentNode` pré-carregado coincidir com o stream alvo (para não descartar o buffer já baixado), e sempre cancele com `stopPrebuffer()` ao sair de `Detail`.
   - API retry (`apiRetryTimer`): só retente automaticamente leituras `GET` idempotentes (`home`, `section`, `titles`, `more`, `search`, `detail`) em erros transitórios (`status = 0` ou `>= 500`), validando `m.seq` antes de disparar.
7. **`manifest`:** Não remova `ui_resolutions=fhd` sem adaptar todas as coordenadas fixas (`1920×1080`) de `MainScene.xml` e dos renderers.
8. **Armadilhas da sintaxe BrightScript e fontes:** Nunca use nomes de funções builtin ou palavras reservadas (`pos`, `rem`, `step`, `stop`, `str`, `val`, `len`, `int`, `tab`, `box`, `type`, etc.) como identificadores de variáveis locais (causa erro de compilação `&h9d`), lembre-se de que `roArray` não possui `.Join()` (concatene com loop), nunca compare `.color`/`.blendColor` de nós SceneGraph com strings `"0x..."` (ao serem lidos, esses campos retornam `roInt` e geram erro `&h18` de *Type Mismatch*), e evite setas/símbolos Unicode (`→`, `◄`, `►`) em strings de UI pois a fonte `InstrumentSans` não possui esses glifos (use `-`, `/` ou texto simples).

---

## 5. Como Validar Alterações

> **Nota:** Este repositório não possui scripts de build, linter ou testes automatizados (nenhum `package.json`, `Makefile` ou `build.ts` está presente). O procedimento abaixo descreve o fluxo padrão da plataforma Roku OS para validação manual:

1. **Empacotamento (Sideload):** Comprima em `.zip` apenas os arquivos/pastas da raiz do canal (`manifest`, `source/`, `components/`, `fonts/`, `images/`), garantindo que `manifest` esteja na raiz do arquivo `.zip` (sem incluir `README.md` ou `AGENTS.md` se quiser reduzir o pacote final).
2. **Deploy e Debug Console:** Instale o `.zip` via interface web de desenvolvedor da Roku (Developer Application Installer) e conecte-se ao console BrightScript via Telnet na **porta `8085`** para acompanhar exceções de runtime, avisos de SceneGraph e logs.
3. **Checklist mínimo de testes manuais na Roku:**
   - **1º acesso (sem lista):** confirmar exibição do QR Code/código, falha graciosa sem rede e pareamento via `hypetvbr.com/r`, *Digitar na TV* e *Código dev*.
   - **Suas listas:** alternar listas (`OK`), remover lista (`*`), confirmar limpeza de progresso e retorno para `connect` ao apagar a última lista.
   - **Conta HypeTv:** login, sincronização de `Continuar assistindo` (`syncDown`/`syncUp`), listas dev automáticas e tratamento de `401`.
   - **Controle parental:** criar PIN (4 dígitos), confirmar bloqueio de conteúdo adulto no `Início`/`Continuar assistindo`, validar erro de PIN e desativação.
   - **Catálogo, Seções Dinâmicas, Favoritos e Busca:** navegar no `Início`, testar `Atualizar catálogo` no `rail`, validar abertura direta de `Filmes`/`Séries`/`Ao vivo` com pílulas `sectionCats` (incluindo `Favoritos`), troca de categoria só por `OK`, ordenação local, alternância com `Ver categorias` (mosaico) + `Back`, paginação `de=...`, cache em RAM `m.apiCache`, fileira `Favoritos` no `Início`, e Busca com filtros `Todos`/`Filmes`/`Séries`/`Ao vivo`, botão `Limpar` e termos recentes da sessão.
   - **Player:** testar filme (`mp4`/`mkv`/4K HEVC e horário `Termina às HH:MM` no overlay), série (retomada, `Pular intro` configurável com `▼` + `OK`, gaveta de episódios `epDrawerPanel` via `Opções` ou pílula `Episódios`, contagem `15s` de *"Próximo episódio"*, *"A seguir"* e avanço automático respeitando `autoNext`), canal ao vivo (HLS, EPG "Agora / A seguir" no overlay e no Mini-Guia em listas Xtream padrão, zapping `▲`/`▼`, `replay` alternando com o canal anterior `Recall` e aviso quando vazio, Mini-Guia via `Esquerda` com abas `Todos`/`Favoritos` e `Play`/`Amarelo`), escurecedor automático após `2 min` pausado (`pauseDimmer`), painel direto `Opções` (via `Azul`, `Direita` em Live ou `Cima` em VOD), favorito direto com `Amarelo`, confirmação de que `*` abre as configurações da Roku TV sem conflito, painel de diagnóstico (`statsPanel`), Fast Start (`prebuffer`), timeouts/watchdog conforme perfil escolhido, `MaxBandwidth` HLS, reconexão com backoff, fallback para `api/stream` e botão emergencial na tela de erro.
   - **Configurações, Listas e Gestão de Progresso:** alternar os 15 cards de `Configurações` (rotas, Watchdog, MaxBandwidth, UA, seek, autoplay, Pular Intro, tempo de overlay, Fast Start, tela inicial, trava de PIN, diagnóstico, **Testar Conexão** Direto vs Servidor e **Limpeza Seletiva**), validar status/vencimento/conexões em *Suas listas*, validar trava de PIN ao abrir `Configurações` ou apagar lista com `*`, testar remoção individual em *Continuar assistindo* (`*`) e *Marcar como visto* em `Detalhe` (botão + `*` nos episódios).

---

## 6. Checklist Rápido Antes de Editar

- [ ] Identifiquei em qual script `.brs` da `MainScene` (ou renderer `.xml`/`.brs`) a mudança reside e verifiquei colisões de nomes em `m.*` e funções globais?
- [ ] A operação de rede está isolada em `JsonTask` (`ask`/`askApi`/`askAccount`) sem bloqueio na Render Thread?
- [ ] O foco foi atualizado via `focusZone()` (usando `m.remote` quando não for lista/grade) e `m.seq` foi respeitado?
- [ ] As chaves de `roRegistry`, headers HTTP e formato de resposta esperados do servidor foram preservados?
- [ ] Ao concluir a tarefa, atualizei `AGENTS.md` e `README.md` conforme o protocolo abaixo?

---

## 7. Perguntas Abertas (Não Verificáveis Estaticamente)

Os itens abaixo dependem exclusivamente do servidor `https://hypetvbr.com/` e dos arquivos externos citados em comentários (ausentes deste workspace):
- Lógica exata do servidor em `server/roku.ts`, `server/rokulink.ts`, `server/rokusync.ts`, `server/filmcdn.ts`, `server/index.ts`, `src/lib/parental.ts` e `build.ts`.
- Schemas completos (campos opcionais ou não lidos pela Roku) retornados pelos endpoints `api/roku/*`, `api/dev`, `api/conta/*`.
- Comportamento real do proxy de imagens (`api/img?u=...` citado em comentário de `components/Ui.brs`) e regras de cache/CDN em `api/stream`.
- Limites de taxa (*rate limiting*), tamanho máximo de payloads e tempo exato de expiração de códigos em `api/roku/codigo`.

---

## 8. Protocolo de Atualização Contínua (Obrigatório)

**Regra permanente para todos os agentes:** A cada nova descoberta técnica, refatoração, correção de bug ou adição de funcionalidade realizada neste repositório em sessões futuras, o agente **DEVE** atualizar **tanto este `AGENTS.md` quanto o `README.md`** na mesma tarefa antes de finalizá-la.

Especificamente, sempre atualize ambos os arquivos quando houver mudança em:
1. **Endpoints, headers, parâmetros ou formatos de payload** consumidos/enviados pelo app.
2. **Chaves ou estruturas do `roRegistry`** (`components/Store.brs` / `components/Account.brs`).
3. **Regras de negócio** (pareamento, controle parental, cálculo de progresso, fallback de reprodução, paginação, busca).
4. **Arquitetura SceneGraph** (novas páginas, zonas de foco, componentes `.xml`/`.brs`, timers, animações ou propriedades do `manifest`).
5. **Constatações sobre comportamentos antes marcados como Inferidos** (promovendo para **Confirmado** ou corrigindo caso a implementação/servidor revele divergência).

Mantenha sempre o registro abaixo atualizado a cada alteração relevante da documentação.

### Histórico de Alterações da Documentação

| Data | Versão do App | Resumo |
|---|---|---|
| 2026-12-06 | `3.2.0` (`manifest`) | Criação inicial de `README.md` e `AGENTS.md` a partir da análise estática completa do pacote Roku TV (`manifest`, `source/main.brs` e 24 arquivos em `components/`). |
| 2026-12-06 | `3.2.0` (`manifest`) | Implementação da **Fase 1** (`PLANO_MELHORIAS.md`): criação de `components/Settings.brs` (`prefs`, hardware 4K e cota), correções `BUG-01`..`08` (paginação `more`, proteção 16 KB, poda LRU, guarda `mark[1] > 0`, deduplicação `syncUp`, `scrub` percent-encoded) e resiliência do player (`stallTimer`, `reconnectTimer`, `bufferingStatus`, `SwitchingStrategy`, `HttpHeaders`, `asyncStopSemantics`, timeouts 12s/22s e botão emergencial em `playerError`). |
| 2026-12-06 | `3.2.0` (`manifest`) | Implementação da **Fase 2** (`PLANO_MELHORIAS.md`): criação de `images/icon_settings.png`, retry automático de `GET` em catálogo (`apiRetryTimer`), `backdrop` 1344×756, detecção centralizada 4K/HEVC/HDR (`deviceVideoCaps`) com aviso proativo de codec, seletor de Áudio e Legendas (`trackPanel` via `*`), diagnóstico técnico (`statsPanel`, `streamInfo`, `decoderStats`), Fast Start (`prebuffer`) em `Detail.brs`/`Player.brs` e expansão de `Settings.brs`/`prefs` (`prebuffer`, `stats`). |
| 2026-12-06 | `3.2.0` (`manifest`) | Implementação das **Fases 3 e 4** (`PLANO_MELHORIAS.md`): Mini-Guia Ao Vivo (`guidePanel` via `Esquerda`), Favoritos Locais (`f<listKey>`, máx. 20, `Home`/`Detail`/Player), aba `Opções` no menu `*` (Temporizador de sono `sleepTimer`, Zoom `21:9` via `applyVideoZoom` e Favoritos), `Pular intro (+85s)`, contagem `nextCountdown`, cache de fontes (`m.fontCache`), botão `Limpar` e buscas recentes da sessão (`recentBox`), além de `Buffer: OK` em `statsPanel`. |
| 2026-12-06 | `3.2.0` (`manifest`) | Remapeamento de controles no player (`components/Player.brs`, `components/MainScene.xml`): liberação total de `*` (`options`) em `playerKey`/`guideKey`/`trackKey` para as configurações da Roku TV; painel `Áudio e opções` (`trackPanel`) mapeado para `Azul` (`blue`) + `Direita` (Live) / `Cima` (VOD); favoritos no player/Mini-Guia via `Amarelo` (`yellow`) e `Play` (no Mini-Guia), com `Baixo` focando `Pular intro` / `A seguir` em VOD. |
| 2026-12-06 | `3.2.0` (`manifest`) | Ajuste de `Pular intro (+85s)` (`components/Player.brs`): `canSkipIntro()` (`0–300s`, `d > 240s`) vinculado a `m.overlay.visible` e ocultado junto em `hideOverlay()`, evitando pílula flutuante fora do overlay. |
| 2026-12-07 | `3.2.0` (`manifest`) | Reformulação da tela *Configurações* (`components/MainScene.xml`, `components/Settings.brs`) em painel deslizante vertical (`settingsViewport`, animação `settingsSlide`, contador e barra de rolagem) com cards/botões ampliados e descrições em português claro; padronização dos cards de canais favoritos em `Início` (`components/Home.brs`, `components/CardItem.brs`, modo `channelPoster` 2:3 igual a filmes/séries). |
| 2026-12-07 | `3.2.0` (`manifest`) | Simplificação do `trackPanel` para painel direto `Opções` sem abas de Áudio/Legendas (`components/Player.brs`, `components/MainScene.xml`) e correção do zoom/aspecto de tela via `videoViewport` (`clippingRect`) + `videoFrame.scale` com `<Video>` fixo em `1920×1080` e 6 modos (`Normal`, `Zoom Leve 110%`, `Zoom Médio 120%`, `Zoom Cinema 21:9`, `Esticar Horizontal 4:3`, `Reduzido 90%`). |
| 2026-12-07 | `3.2.0` (`manifest`) | Restrição de `videoZoomModes()` em `components/Player.brs` aos 2 modos livres de artefatos (`Normal (16:9)` `[1.0, 1.0]` e `Reduzido (90%)` `[0.9, 0.9]`), removendo escalas `> 1.0` (`zoom1`, `zoom2`, `zoom21`, `stretchH`) que causam falhas de cor/renderização no plano de vídeo em hardware na Roku TV. |
| 2026-12-07 | `3.2.0` (`manifest`) | Implementação da **Fase 5** (`PLANO_MELHORIAS.md`) e planejamento das Fases 5 e 6: seções dinâmicas com `sectionCats` (`SeasonItem`), pílula virtual `Favoritos`, seleção inteligente + `m.lastSectionGroup`, `catSwitchTimer` (`0.35s`), ordenação local e toggle para mosaico; cache LRU em RAM `m.apiCache` (12 entradas, TTL 5 min) + item **Atualizar catálogo** no `rail`; bounds estritos `loadWidth`/`loadHeight` em `CardItem`/`CategoryCard`; Canal Anterior (`Recall` em Live via `replay`), filtros por tipo na Busca (`searchFilters`) e horário de término VOD (`Termina às HH:MM`). |
| 2026-12-07 | `3.2.0` (`manifest`) | Implementação da **Fase 6** (`PLANO_MELHORIAS.md`): EPG Xtream (`player_api.php?action=get_short_epg` com `decodeXtreamText` e cache `m.epgCache` em RAM) no overlay Live e Mini-Guia + status/validade/telas em *Suas listas* (`fetchListsStatus`); expansão de `Configurações` (`Settings.brs`, `Store.brs` para 15 cards: perfil Watchdog, `MaxBandwidth` HLS, autoplay/tempo de Pular Intro, tempo do overlay, tela inicial, trava com PIN em *Configurações*/*Suas listas*, teste de conexão paralelo Direto vs Servidor e limpeza seletiva); remoção individual de *Continuar assistindo* (`*` em `Home.brs`) e *Marcar como visto* em `Detail.brs`; gaveta de episódios no player (`epDrawerPanel` + `epPill`) e escurecedor automático após 2 min pausado (`pauseDimmer` + `pauseDimTimer`). |
| 2026-12-07 | `3.2.0` (`manifest`) | Adição de `supportsXtreamApi` (`components/Ui.brs`) para habilitar tentativa de EPG (`get_short_epg`), status de lista e teste de conexão também em listas `[dev]` (`/api/x/k/...`) mantendo fallback silencioso. |
| 2026-12-07 | `3.2.0` (`manifest`) | Adição da pílula virtual `Todos` após `Favoritos` em *Ao vivo* (`components/Section.brs`, `components/MainScene.brs`), selecionada como abertura padrão da seção Live com agregação em RAM (`m.liveAllCache`, até 800 canais via `liveall-`) e ordenação inicial **A–Z** (`m.sectionSort = "az"`). |
| 2026-12-07 | `3.2.0` (`manifest`) | Reorganização do menu lateral (`Atualizar catálogo` acima de `Início`, remoção de `Controle parental` do `rail` gerando espaçamento antes de `Configurações` e entrada do `Controle parental` movida para dentro de `Configurações` em `Settings.brs`/`Parental.brs`), generalização de `Todos` A–Z para **Séries** e **Ao vivo** (`m.sectionAllCache` / `secall-`), e nova visualização vertical em formato de guia EPG (`liveList`, `LiveEpgItem.xml`/`LiveEpgItem.brs`, `sectionEpgTimer` e cache `m.epgCache` ampliado para 120 canais) ao entrar em **Ao vivo**. |
| 2026-12-08 | `3.2.0` (`manifest`) | Novo layout vitrine (`vodHub`) em **Filmes** e **Séries** (`components/MainScene.xml`, `components/MainScene.brs`, `components/Section.brs`): barra superior com 4 atalhos (`Todos`, `Favoritos`, `Recentes`, `Categorias`), fileira `Top 10 da semana` (`rank`), fileira `Novos` (`poster`) com fallback `hubfill-`/`m.vodHubCache`, e bloco `Explorar por categoria` (`vodCatsGrid`) que entra no modo grade e retorna à vitrine com `Back`. |
| 2026-12-08 | `3.2.0` (`manifest`) | Redesenho de **Ao vivo** (`components/Section.brs`, `components/LiveEpgItem.xml`/`.brs`, `components/MainScene.xml`, `components/Player.brs`): pílulas horizontais fixas com contagem (`Todos`, `Favoritos`, `Recentes` em RAM `m.recentLive`, e categorias mapeadas por nome de pasta via `liveBucketFor`), ocultação de `Ver categorias` no Live, lista vertical expandida (`1668×96`) com logo `60×60`, título do programa atual, barra de progresso coral + `até HH:MM`, `A seguir` à direita e dados estruturados de EPG em `m.epgCache`. |
| 2026-12-08 | `3.2.0` (`manifest`) | Ajustes de **Ao vivo** e categorias (`components/MainScene.xml`, `components/Section.brs`): `liveList` realinhada com as pílulas e o botão de ordenação (`1668×96` em `[162,300]`); categorias de Filmes/Séries/Ao vivo só mudam ao pressionar `OK` (foco não carrega mais; `catSwitchTimer` fica declarado, mas não é iniciado) e `Baixo` apenas move para a lista/grade atual; **Ao vivo** sempre abre em `Todos` com `Ordem: Padrão` (buckets também em `Padrão`, enquanto Séries -> Todos segue em A–Z). |
