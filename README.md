# HypeTv — Aplicativo Roku TV (BrightScript & SceneGraph)

Documentação técnica e de negócio obtida exclusivamente por análise estática do código-fonte extraído do pacote Roku TV (`manifest`, `source/` e `components/`).

> **Legenda de Rastreabilidade (Confirmado vs. Inferido)**
> - **Confirmado (código):** Comportamento, rota, header, chave de registro ou regra diretamente implementada e observada nos arquivos BrightScript/XML/`manifest` deste repositório.
> - **Inferido (comentário/uso de campos):** Comportamento atribuído ao servidor remoto, painel Xtream ou processo de build externo (arquivos ausentes do pacote, como `server/*.ts`, `build.ts`, `src/lib/parental.ts`, `art.ts` e `prints/roku-*.png`) deduzido a partir de comentários no código-fonte ou dos campos JSON consumidos/enviados pelo cliente Roku.

---

## 1. Visão Geral

O **HypeTv** é um cliente de streaming para dispositivos **Roku TV** voltado à reprodução de canais ao vivo, filmes e séries a partir de listas Xtream gerenciadas pelo usuário e mediadas pelo servidor `https://hypetvbr.com/`.

- **Confirmado (código):** O aplicativo exibe telas em português do Brasil, conecta listas via pareamento por QR Code/código numérico, digitação manual na TV ou código de desenvolvedor (`components/Connect.brs`), autentica opcionalmente uma conta HypeTv para sincronizar listas de desenvolvedor e progresso de exibição (`components/Account.brs`), aplica controle parental local e por header HTTP (`components/Parental.brs`, `components/Store.brs`), navega por catálogo/busca/detalhes (`components/Home.brs`, `components/Section.brs`, `components/Detail.brs`) e reproduz mídia via `Video` nativo com fallback de relay (`components/Player.brs`).
- **Inferido (comentário/uso de campos):** O servidor HypeTv (`server/roku.ts`, `server/rokulink.ts`, `server/rokusync.ts`, `server/filmcdn.ts`, `server/index.ts`, não presentes neste pacote) atua como BFF (*Backend for Frontend*), traduzindo e filtrando as páginas de catálogo da lista Xtream para o formato consumido pela Roku e intermediando o stream quando a reprodução direta falha.

---

## 2. Configuração e Metadados (`manifest`)

| Propriedade (`manifest`) | Valor | Observação |
|---|---|---|
| `title` | `HypeTv` | Nome exibido no canal Roku |
| `subtitle` | `Canais, filmes e séries` | Subtítulo do pacote |
| `major_version` / `minor_version` / `build_version` | `3` / `2` / `0` | Versão **3.2.0** |
| `ui_resolutions` | `fhd` | Suporte restrito à resolução **1920×1080** |
| `mm_icon_focus_fhd` | `pkg:/images/icon_focus_fhd.png` | Ícone de foco FHD |
| `mm_icon_focus_hd` | `pkg:/images/icon_focus_hd.png` | Ícone de foco HD |
| `mm_icon_focus_sd` | `pkg:/images/icon_focus_sd.png` | Ícone de foco SD |
| `splash_screen_fhd` | `pkg:/images/splash_fhd.png` | Tela de abertura FHD |
| `splash_screen_hd` | `pkg:/images/splash_hd.png` | Tela de abertura HD |
| `splash_color` | `#0A0A0F` | Cor de fundo da splash |
| `splash_min_time` | `1000` | Tempo mínimo da splash em ms (1 segundo) |

**Recursos ausentes (Confirmado via busca estática em `manifest`, `source/` e `components/`):**
- **Sem constantes de build (`bs_const`)** e **sem bibliotecas externas (`sg_component_libs` / `Library`)** nem `rsg_version` ou `mm_icon_side_*`.
- **Sem Deep Linking:** `manifest` não declara `supports_input_launch`, `source/main.brs` define `sub Main()` sem parâmetro `args` e não há tratamento de `roInputEvent`, `contentId` ou `mediaType`.
- **Sem anúncios (RAF):** Nenhuma referência a `Roku_Ads`.
- **Sem DRM ou DASH:** Nenhuma referência a `drmParams` ou formato DASH; reprodução limitada a `hls`, `mkv` e `mp4` (`components/Player.brs` → `formatOf`).
- **Sem analytics de terceiros:** Não utiliza RIDA/ChannelClientId; a única telemetria existente é o envio de falhas de reprodução para `api/report` (`components/Player.brs` → `reportFailure`).

---

## 3. Estrutura de Diretórios

O pacote atual do canal possui **106 arquivos** distribuídos na raiz e em 4 pastas:

```text
hypetv/
├── manifest                  # Metadados do canal Roku (1 arquivo)
├── source/                   # Ponto de entrada BrightScript (1 arquivo)
│   └── main.brs              # Main(), loop roMessagePort e encerramento
├── components/               # Cena única, lógica de páginas, Tasks e renderers (27 arquivos: 19 .brs, 8 .xml)
│   ├── MainScene.xml         # Árvore visual completa (1920×1080), animações, timers e inclusão dos scripts
│   ├── MainScene.brs         # Inicialização, fila de rede, cache LRU em RAM (m.apiCache), menu lateral, foco e onKeyEvent
│   ├── JsonTask.xml / .brs   # Task thread HTTP/HTTPS assíncrona (roUrlTransfer)
│   ├── Store.brs             # Persistência local (roRegistrySection "HypeTv"), cota 16 KB, prefs, favoritos, progresso e headers
│   ├── Connect.brs           # Pareamento QR/código, digitação na TV, código dev, Suas listas e status Xtream
│   ├── Account.brs           # Login/logout da conta HypeTv e sincronização bidirecional de progresso
│   ├── Parental.brs          # Controle parental por PIN (SHA-256), trava opcional de PIN, filtro local e header servidor
│   ├── Settings.brs          # Tela Configurações (16 cards deslizantes: rotas, watchdog, banda HLS, autoplay, intro, overlay, tela inicial, parental, PIN, teste de rede, limpeza, info 4K e cota)
│   ├── Home.brs              # Tela Início (hero, Continuar assistindo com remoção via *, Favoritos, fileiras e tela inicial configurável)
│   ├── Section.brs           # Seções dinâmicas Filmes/Séries/Ao vivo (vitrine VOD + pílulas fixas/EPG vertical em Ao vivo) e Busca com filtros
│   ├── Detail.brs            # Página de detalhes (filme/série, temporadas, episódios, marcar como visto e autoplay)
│   ├── Player.brs            # Reprodutor (Video), watchdog configurável, MaxBandwidth, EPG Xtream, gaveta de episódios, escurecedor de pausa, backoff, mini-guia, opções, Recall, término VOD, seek e report
│   ├── Ui.brs                # Paleta (hypColor/hypFocusLabelColor), botões, metadados (makeFacts), diálogos de sistema, sanitização/Base64/época Xtream e helpers JSON/URL
│   ├── Fonts.brs             # Carregamento de fontes da marca com cache em memória (brandFont)
│   ├── CardItem.xml / .brs   # Renderer de cards (modos poster, rank, wide, channel, channelPoster) com MaskGroup de cantos arredondados e loadWidth/loadHeight estritos
│   ├── CategoryCard.xml/.brs # Renderer de card de categoria em vodCatsGrid com leque de até 3 pôsteres (120×180)
│   ├── KeyItem.xml / .brs    # Renderer de tecla para teclados numéricos (dev/PIN) e alfanumérico (busca)
│   ├── ListItem.xml / .brs   # Renderer de item da lista salva em Suas listas
│   ├── LiveEpgItem.xml/.brs  # Renderer de linha vertical (1668×96) com logo, barra de progresso/até HH:MM, A seguir e estrela de favorito em Ao vivo
│   └── SeasonItem.xml / .brs # Renderer de pílula de temporada/categoria (Detail e Section)
├── fonts/                    # Tipografia e licenças (7 arquivos: 4 .ttf + 3 OFL-*.txt)
│   ├── InstrumentSans-Regular.ttf
│   ├── InstrumentSans-SemiBold.ttf
│   ├── InstrumentSerif-Italic.ttf
│   ├── FragmentMono-Regular.ttf
│   └── OFL-*.txt
└── images/                   # Assets gráficos, 9-patches (.9.png), ícones, splash, rankings, gradientes e máscaras de canto (70 arquivos)
```

---

## 4. Arquitetura e Fluxo de Execução

### 4.1 Ciclo de Vida e Inicialização (`source/main.brs` e `components/MainScene.brs`)

1. **Entrada (`source/main.brs` → `Main`):** Cria `roSGScreen`, associa um `roMessagePort`, instancia `MainScene`, exibe a tela (`screen.show()`) e observa o campo booleano `exitApp`. O loop principal bloqueia em `wait(0, port)` até receber `roSGScreenEvent` com `isScreenClosed()` ou `roSGNodeEvent` no campo `exitApp` (disparado por `onExitChosen` em `components/MainScene.brs` após confirmação no diálogo *"Sair do HypeTv?"*).
2. **Inicialização da cena (`components/MainScene.brs` → `init`):**
   - Define `m.server = "https://hypetvbr.com/"` (comentário indica substituição por `build.ts`).
   - Resolve todos os nós principais por `findNode`, configura o fundo `0x0A0A0FFF` e aplica a paleta escura aos diálogos de sistema via `RSGPalette` (`darkDialogs`).
   - Carrega estado persistido: `loadStore()` (`components/Store.brs`) e `loadAccountSession()` (`components/Account.brs`).
   - Inicializa os módulos de página (`setupConnect`, `setupHome`, `setupSection`, `setupDetail`, `setupPlayer`, `setupParental`, `setupSettings`), constrói o menu lateral (`buildRail`) e inicia o relógio (`clockTimer` a cada 20 s → `tick`).
   - **Decisão inicial:** Se `m.lists.Count() = 0`, abre `showConnect(false)` (sem poder voltar). Caso contrário, executa `openList()`, que atualiza o chip da lista no topo, reseta `m.live = false` e `m.homeData = invalid`, reconstrói o menu lateral, abre a tela `Início` (`showHome`), coloca o foco nos botões do hero (`focusZone("hero")`) e dispara `syncDown()` em segundo plano (`components/Account.brs`).

```mermaid
flowchart TD
    A["Main() em source/main.brs"] --> B["Cria roSGScreen + MainScene"]
    B --> C["MainScene.init(): loadStore() + loadAccountSession()"]
    C --> D{"m.lists.Count() == 0?"}
    D -- "Sim" --> E["showConnect(false): Conecte sua lista"]
    E --> F["Pareamento QR / Digitar na TV / Codigo Dev / Conta"]
    F --> G["checkLists(): GET api/roku/lista/conferir"]
    G -- "ok = true" --> H["addLists() -> openList()"]
    D -- "Nao" --> H["openList()"]
    H --> I["showHome() + syncDown() em paralelo"]
    I --> J["Navegacao via Menu Lateral (rail): Atualizar catalogo, Inicio, Busca, Filmes, Series, Ao vivo*, (espaco), Configuracoes (incl. Parental), Suas listas"]
    J --> K["openDetail() (empilha m.stack) ou playChannel()"]
    K --> L["Player.play() (overlay Video)"]
    J -- "Back no Inicio/rail -> Sair" --> M["scene.exitApp = true -> encerra Main()"]
```

### 4.2 Arquitetura SceneGraph e Escopo Único

- **Cena monolítica (`components/MainScene.xml`):** Existe apenas uma `Scene`. Ela importa **12 arquivos `.brs`** diretamente no escopo da `MainScene` (`MainScene.brs`, `Fonts.brs`, `Ui.brs`, `Store.brs`, `Connect.brs`, `Home.brs`, `Section.brs`, `Detail.brs`, `Player.brs`, `Parental.brs`, `Settings.brs`, `Account.brs`). Consequentemente, todos compartilham a variável de estado `m` e o mesmo namespace global de funções.
- **Telas como `Group`s:** As páginas ficam dentro de `<Group id="pages">` e têm sua visibilidade alternada por `showPage(name)` (`components/MainScene.brs`): `connect`, `devcode`, `listsPage` (`name = "lists"`), `parentalPage` (`name = "parental"`), `settingsPage` (`name = "settings"`), `home`, `section`, `search` e `detail`.
- **Camadas sobrepostas em `MainScene.xml`:**
  - `backdropGroup`: Imagem do herói (`[576,0]`, `1344×756`, `loadWidth`/`loadHeight` `1344×756`, `loadDisplayMode="scaleToZoom"`) com gradiente `pkg:/images/hero_fade.png`, visível em `home` e `detail`. Um único `Poster` (`backdrop`): no `Início` exibe exclusivamente `m.homeData.hero` enquanto `m.zone = "hero"` (opacidade `1.0`) e faz fade-out suave via `backdropFade` (`0.2s`) até `0.0` ao descer para `rows`/`lift()`; em `Detail` permanece mostrando o backdrop do título aberto.
  - `topBar`: Logo, relógio (`clock`) e pílula com o nome da lista ativa (`listChip`), ocultos em `connect` e `devcode`.
  - `rail`: Menu lateral retrátil à esquerda (ícones quando fechado; painel `menu_panel.png` com rótulos e escurecimento da página para `opacity = 0.38` via `paintDim` quando `m.zone = "rail"`). **Atualizar catálogo** fica no topo acima de `Início` (`y = 148`) e limpa `m.homeData`, `m.apiCache`, `m.epgCache`, `m.sectionAllCache` e `m.listStatusCache`. O item *Ao vivo* só é inserido se `m.live = true` (sinalizado pela resposta de `inicio`), mantendo espaçamento visual antes de `Configurações` (`y = 834`, que abriga o *Controle parental*) e `Suas listas` (`y = 928`).
  - `loading` / `status`: Spinner animado (`spin`) e label central para mensagens de estado e erro.
  - `player`: Grupo de tela cheia (`videoViewport` com `clippingRect="[0,0,1920,1080]"`, `videoFrame` escalonável contendo `Video` fixo em `1920×1080` com `enableUI="false"`, `overlay` customizado com `playerEpg` e `epPill`, `pauseDimmer`, `statsPanel` de diagnóstico, `trackPanel` de opções, `guidePanel` de mini-guia ao vivo com EPG, `epDrawerPanel` de episódios em séries, `skipIntroPill`, `nextCountdown`, `buffering` e `playerError`).
- **Timers e animações declarados em `components/MainScene.xml`:**
  - `slide` (`0.24s` `outCubic`): Desliza `homeBody` ou `detailBody` verticalmente (`lift()` em `components/MainScene.brs`) ao navegar para `rows`, `seasons` ou `episodes`.
  - `settingsSlide` (`0.2s` `outCubic`): Desliza `settingsScroll` verticalmente dentro de `settingsViewport` ao navegar pelas opções em `Configurações` (`scrollSettings()` em `components/Settings.brs`).
  - `backdropFade` (`0.2s` linear): Anima `backdropGroup.opacity` entre `1.0` (hero/`Detail`) e `0.0` (fileiras do `Início`) via `fadeBackdropTo()` em `components/MainScene.brs`.
  - `spin` (`0.9s` loop linear): Gira `spinner` e `playerSpinner`.
  - `clockTimer` (`20s`, repetitivo): Atualiza hora local (`tick`).
  - `typing` (`0.6s`, único): Debounce da busca (`runSearch` em `components/Section.brs`).
  - `catSwitchTimer` (`0.35s`, único): Continua declarado em `MainScene.xml`, mas não é mais iniciado; as categorias só mudam ao pressionar `OK` (`onCatSwitchFire` em `components/Section.brs`).
  - `sectionEpgTimer` (`0.35s`, único): Debounce para carregar EPG curto (`Agora / A seguir`) dos canais visíveis na lista vertical de **Ao vivo** (`onSectionEpgTimerFire` em `components/Section.brs`).
  - `retry` (`4s`, único): Retentativa automática de código/polling na tela `connect` (`onRetry` → `connectRetry`).
  - `overlayTimer` (`3s`/`4s`/`6s`/`8s` conforme `prefs.overlaySec`, único): Oculta automaticamente o overlay do player quando em reprodução (`hideOverlay`).
  - `seekTimer` (`0.7s`, único): Acumula saltos de seek antes de aplicar `m.video.seek` (`applySeek`).
  - `saveTimer` (`15s`, repetitivo): Salva posição de reprodução periodicamente (`savePosition`).
  - `startTimer` (`25s` no XML; ajustado dinamicamente conforme o perfil `prefs.watchdog` — `8s`/`12s`/`20s` Live e `14s`/`22s`/`30s` VOD — em `Player.brs`, único): Timeout de início de reprodução de cada tentativa (`onStartTimeout`).
  - `stallTimer` (`2s`, repetitivo): Watchdog pós-início que detecta rebuffering travado ou congelamento de `position` (`8s`/`12s`/`18s` Live e `12s`/`18s`/`25s` VOD conforme `prefs.watchdog`) e dispara recuperação (`onStallTick`).
  - `reconnectTimer` (`2s` no XML; ajustado para `1.5s`, `3.0s`, `5.0s`, único): Aplica backoff progressivo entre tentativas de reconexão (`onReconnectFire`).
  - `apiRetryTimer` (`1s` / `2.5s`, único): Retry automático com backoff em falhas transitórias (`status = 0` ou `>= 500`) de requisições `GET` de catálogo (`onApiRetryFire` em `components/MainScene.brs`).
  - `sleepTimer` (`60s`, repetitivo): Contagem regressiva do temporizador de desligamento do player (`onSleepTick` em `components/Player.brs`).
  - `epgTimer` (`1.5s`, único): Busca assíncrona de EPG curto (`get_short_epg`) após estabilizar reprodução ao vivo (`onEpgTimerFire`).
  - `guideEpgTimer` (`0.4s`, único): Debounce para busca de EPG do canal destacado ao navegar no `guidePanel` (`onGuideEpgTimerFire`).
  - `pauseDimTimer` (`120s`, único): Ativa o escurecedor automático (`pauseDimmer`) após 2 minutos contínuos em pausa (`onPauseDimFire`).

### 4.3 Componentes Reutilizáveis (Item Renderers) e `ContentNode`

Todos os renderers estendem `Group`, incluem `Fonts.brs`, desativam o feedback nativo das grades (`drawFocusFeedback="false"`) e desenham seu próprio anel de foco: em grades (`MarkupGrid`), usam estritamente `itemHasFocus and gridHasFocus` (com reset no início de `show()` para evitar duplicação em células recicladas); em fileiras horizontais (`RowList`), usam `rowListHasFocus and rowHasFocus and focusPercent > 0.5`:

| Componente | Onde é usado | Modos / Campos extras em `ContentNode` | Comportamento |
|---|---|---|---|
| `CardItem` (`components/CardItem.xml` / `.brs`) | `rows` (Início), `titles` (Seção), `results` (Busca), `episodes` (Detalhe) | `mode` (`poster`, `rank`, `wide`, `channel`, `channelPoster`), `itemId`, `kind`, `ext`, `score`, `meta`, `rank`, `progress`, `pk`, `si`, `ei` | `poster` (2:3, `212×318`); `rank` exibe `rank_1..10.png`; `wide` (16:9, `384×216`) exibe progresso; `channel` (`384×216`) e `channelPoster` (`212×318`) usam `scaleToFit` com `loadWidth`/`loadHeight` proporcionais. A capa, o placeholder e o progresso ficam dentro de um `MaskGroup` (`mask_poster.png` / `mask_wide.png`, raio `14`, escalado ao tamanho desenhado), com o anel de foco fora da máscara |
| `CategoryCard` (`components/CategoryCard.xml` / `.brs`) | `vodCatsGrid` (Filmes/Séries) | `title`, `ShortDescriptionLine1` (contagem), `groupId`, `posters` (até 3 URIs) | Exibe até 3 pôsteres em leque (`120×180` com `loadWidth`/`loadHeight` estritos) e escurecimento progressivo (`0xFFFFFFFF`, `0xB8B8BCFF`, `0x76767CFF`) |
| `KeyItem` (`components/KeyItem.xml` / `.brs`) | `pad` (Código dev), `pinPad` (PIN), `keys` (Busca) | `title`, `key`, `icon`, `white` (fundo branco para confirmar), `size` | Renderiza teclas alfanuméricas, numéricas ou de ação (`erase`, `check`) |
| `ListItem` (`components/ListItem.xml` / `.brs`) | `listGrid` (Suas listas) | `title`, `description`, `current` (booleano), `icon` | Mostra nome da lista, host/usuário (ou `"Lista de desenvolvedor"`) e badge `"Em uso"` |
| `LiveEpgItem` (`components/LiveEpgItem.xml` / `.brs`) | `liveList` (Ao vivo) | `epgNow`, `epgNext`, `epgStart`, `epgEnd`, `epgNextStart`, `isFav`, `itemId`, `kind`, `ext` | Linha horizontal (`1668×96`) com logo `60×60`, nome, programa atual (sanitizado contra caracteres ausentes da fonte), barra coral + `até HH:MM`, `A seguir` à direita e estrela de favorito reativa via `observeField` |
| `SeasonItem` (`components/SeasonItem.xml` / `.brs`) | `seasons` (Detalhe), `sectionCats` (Seção) | `title`, `current` (booleano) | Pílula branca quando selecionada (`pill_sm.9.png`), translúcida caso contrário (`pill_glass_sm.9.png`), com truncamento em 1 linha e folga vertical automática (`9px`) em `sectionCats` e em `seasons` (`Detail`, `rowItemSize` `[[220,88]]`, deixando `6px` de folga acima e abaixo do anel) para não cortar a borda de foco |

### 4.4 Comunicação Assíncrona (Render Thread vs Task Thread)

- **Confirmado (código):** Toda comunicação HTTP/HTTPS ocorre em `components/JsonTask.xml` / `components/JsonTask.brs` (nó `Task` executando `askServer()` em thread separada). Cada chamada em `components/MainScene.brs` → `ask(what, url, opts)` cria um novo `JsonTask`, atribui `tag = what + ":" + m.seq.ToStr()`, observa `done` em `onAnswer` e armazena a referência em `m.tasks[tag]` até a conclusão.
- **Cache em RAM com TTL (`m.apiCache` em `components/MainScene.brs`):**
  - Leituras `GET` iniciais de `secao` (`section`), `titulos` (`titles`, página `de=0`) e `titulo` (`detail`) usam cache LRU em memória (máx. **12 entradas**, TTL de **5 minutos** / `300 s`, **0 bytes** no `roRegistry`).
  - Invalidado integralmente em `openList()`, ao alterar o controle parental (`saveParental()`) e ao acionar **Atualizar catálogo** (`refreshCatalog()` no `rail`).
- **Descarte de respostas obsoletas (`onAnswer` em `components/MainScene.brs`):**
  - Requisições com prefixo `acct-` (`components/Account.brs` → `askAccount`), `epg-` (`components/Player.brs`), `lstat-` (`components/Connect.brs`), `nettest-` (`components/Settings.brs`), `secall-` (`components/Section.brs`) e `hubfill-` (`components/Section.brs`) são despachadas diretamente aos seus respectivos módulos independentemente da trava padrão `m.seq`.
  - Todas as outras respostas (incluindo `what = "more"`) são descartadas se `Val(parts[1]) <> m.seq`. Em falha de `more`, `m.titlesState.loading` é resetado para `false` permitindo nova tentativa via `retryFailed` (`OK`) ou rolagem.
  - `m.seq` é incrementado em `showPage`, `restorePage`, `selectSectionCategory` e `runSearch`.

### 4.5 Navegação, Gerenciamento de Foco e Controle Remoto

- **Controle centralizado por `m.zone` (`components/MainScene.brs` → `focusZone`):**
  - Quando o foco vai para uma lista/grade (`rows`, `titles`, `liveList`, `vodTop10`, `vodNew`, `vodCats`, `sectionCats`, `keys`, `results`, `seasons`, `episodes`, `pad`, `listGrid`, `pinPad`), `focusZone` chama `node.setFocus(true)`.
  - Quando o foco vai para botões customizados, menu lateral, configurações, filtros, recentes ou player (`rail`, `hero`, `connectButtons`, `listButtons`, `parentalButtons`, `settings`, `vodHubPills`, `keyActions`, `searchFilters`, `recent`, `detailButtons`, `video`), `focusZone` atribui o foco ao nó vazio `<Group id="remote" />` — o comentário em `MainScene.xml` e `MainScene.brs` explica que dar foco à própria `Scene` permitiria que listas abaixo dela continuassem capturando eventos direcionais.
- **Roteamento de teclas (`components/MainScene.brs` → `onKeyEvent`):**
  1. Ignora eventos com `press = false`.
  2. Se `m.zone = "video"` → delega tudo para `playerKey(key)` (`components/Player.brs`).
  3. Se `key = "back"` → executa `goBack()`.
  4. Se `m.zone = "rail"` → executa `railKey(key)`.
  5. Se `key = "OK"` e `m.failedAsk <> invalid` → executa `retryFailed()`.
  6. Roteia pela página atual (`m.page`): `connectKey`, `devKey`, `listsKey`, `settingsKey`, `parentalKey`, `homeKey`, `sectionKey`, `searchKey`, `detailKey`.
- **Fluxo do botão `Back` (`goBack` em `components/MainScene.brs`):**
  - `connect`: se `m.connectBack = true`, cancela polling (`stopConnect`) e reabre a lista atual (`openList`); caso contrário (1º acesso sem lista), retorna `false` para encerrar o app.
  - `devcode` → retorna para `showConnect(m.connectBack)`.
  - `parental` com teclado de PIN aberto (`m.pinStep <> ""`) → fecha o PIN (`leavePin`); quando aberto via `Configurações` (`m.parentalFromSettings = true`), `Back` retorna para `showSettings()`.
  - `detail` com histórico em `m.stack` → desempilha e restaura página/zona anterior (`restorePage`).
  - `section` em **Filmes** e **Séries** no modo de grade (`m.vodViewMode = "grid"`), `Back` fora do `rail` retorna para a vitrine (`showVodHub`).
  - Qualquer zona fora do menu → move foco para `rail`.
  - No `rail` fora do `Início` (`m.pageId <> "home"`) → limpa `m.stack`, abre `Início` mantendo foco no `rail`.
  - No `rail` em `Início` → exibe diálogo de confirmação *"Sair do HypeTv?"* (`Sair` define `m.top.exitApp = true`; `Ficar` mantém no `rail`).
- **Deep Linking:** Não suportado (confirmado em `manifest` e `source/main.brs`).

---

## 5. Regras de Negócio Mapeadas

### 5.1 Listas e Pareamento (`components/Connect.brs`, `components/Store.brs`)
- **Pareamento por QR Code / Código (`showConnect`, `newCode`, `pollCode`, `onConnectAnswer`):**
  - Solicita código ao servidor (`POST api/roku/codigo`), exibe com espaço no meio (`ABC DEF` via `Left(code, 3) + " " + Mid(code, 4)`), carrega imagem `api/roku/qr.png?c=<codigo>` e exibe dica com `<host>/r`.
  - Faz *long-polling* em `GET api/roku/codigo/<codigo>` (timeout do cliente: 40 s; comentário indica espera de 25 s no servidor).
  - Respostas tratadas: `200` com `listas.Count() > 0` inicia validação; `204` reenvia o polling imediatamente; `404` (código expirado) solicita novo código; outros erros agendam retentativa em 4 s (`m.retry`).

```mermaid
sequenceDiagram
    participant R as "Roku (Connect.brs)"
    participant S as "Servidor HypeTv"
    participant C as "Celular (hypetvbr.com/r)"
    R->>S: "POST api/roku/codigo"
    S-->>R: "200 { codigo }"
    R->>S: "GET api/roku/qr.png?c=codigo"
    R->>S: "GET api/roku/codigo/codigo (long-poll)"
    C->>S: "Envia lista(s) para o codigo (inferido)"
    S-->>R: "200 { listas: [{ nome, servidor, usuario, senha }] }"
    R->>S: "GET api/roku/lista/conferir (headers x-hypetv-*)"
    S-->>R: "200 { ok: true }"
    R->>R: "addLists() salva no roRegistry e chama openList()"
```

- **Digitação na TV (`typeList`, `askField`, `onFieldButton`):** Solicita sequencialmente `servidor` → `usuario` → `senha` (campo `senha` com `secureMode = true`) usando `StandardKeyboardDialog` (fallback `KeyboardDialog`). Campos vazios reabrem o mesmo diálogo. Se o endereço não tiver `://`, prefixa `http://`; o nome padrão da lista é o host extraído (`hostOf`).
- **Código de desenvolvedor (`showDevCode`, `sendDevCode`, `onDevAnswer`):** Teclado numérico de até 16 dígitos. Envia `POST api/dev` com `{ code }`. Em sucesso (`key` e `lists`), converte cada item para `{ nome: "[dev] " + l.name, servidor: m.server + "api/x/k/" + key + "/" + l.id, usuario: "-", senha: "-" }`.
- **Validação obrigatória (`checkLists`, `onChecked`):** Toda lista vinda do celular ou digitada na TV é verificada em `GET api/roku/lista/conferir` **antes** de ser gravada. Nota: `checkLists` envia apenas os headers de `lists[0]`; se passar, salva todo o array `m.pendingLists`. Em caso de erro, exibe *"Essa lista não abriu: <motivo>."* e gera um novo código se estiver na tela `connect`. (Listas recebidas por `api/dev` são gravadas diretamente sem passar por `conferir`.)
- **Deduplicação e seleção (`addLists`, `useList`, `removeList` em `components/Store.brs`):**
  - Listas são deduplicadas pelo par `(servidor, usuario)`. Se já existir, substitui a entrada; se `nome` vier vazio, assume `"Minha lista"`. A primeira lista do lote passa a ser a ativa (`m.listIndex`).
  - Na tela *Suas listas* (`listsKey` em `components/Connect.brs`), `OK` ativa a lista e recarrega o app; a tecla `*` (`options`) solicita confirmação (exigindo o PIN parental antes quando `m.parental.on = true` e `m.prefs.pinLock = true`) e remove a lista junto com suas chaves de progresso e favoritos (`p<listKey>`, `e<listKey>`, `f<listKey>`). Se não restarem listas, redireciona para `showConnect(false)`.
  - Ao abrir *Suas listas*, listas com suporte a `player_api.php` (`supportsXtreamApi`, incluindo listas Xtream padrão e tentativas silenciosas via proxy `/api/x/k/` em listas `[dev]`) são consultadas em segundo plano (`fetchListsStatus`, cache em RAM `m.listStatusCache`), exibindo status (`Ativa`/`Expirada`/`Suspensa`), data de vencimento (`exp_date`) e conexões (`active_cons/max_connections telas`) quando retornados. Listas `[dev]` sem resposta de status permanecem apenas com `"Lista de desenvolvedor"`.

### 5.2 Conta HypeTv e Sincronização (`components/Account.brs`)
- **Autenticação (`signIn`, `onAccountField`, `onSignedIn`, `signOut`, `accountGone`):**
  - Login via `StandardKeyboardDialog` (`usuario` e `senha` com `secureMode = true`) → `POST api/conta/entrar`.
  - Sucesso salva `{ user, token }` na chave `account` do registro, busca listas de desenvolvedor vinculadas à conta (`POST api/dev` com `Bearer`, adicionando apenas servidores ainda ausentes sem alterar a lista ativa) e dispara `syncDown()`.
  - Logout explícito (`signOut`) envia `POST api/conta/sair` (sem aguardar sucesso) e apaga a chave `account`, mantendo o progresso local na Roku.
  - Se `GET` ou `POST api/roku/conta` retornar HTTP `401`, `accountGone()` remove a sessão local silenciosamente.
- **Sincronização de progresso (`syncDown`, `syncUp`, `mergeAccount`):**
  - `syncDown` (`GET api/roku/conta`) roda ao abrir uma lista (`openList`) e após login (`onSignedIn`).
  - **Regra de merge ("último assistido vence"):**
    - Para cada entrada `r` em `data.itens`, compara timestamps `at` (`numberOf(mine.at) < numberOf(r.at)`); a mais recente prevalece.
    - Para `data.vistos` (mapa `{ k: timestamp }`), remove de `Continuar assistindo` qualquer item local cujo `at` seja menor que o timestamp em `vistos`.
    - Ordena o resultado por `at` decrescente e mantém no máximo **14 itens**.
    - Para `data.episodios` (mapa `{ episodeId: [t, d, at] }`), atualiza `m.episodeMarks[id]` apenas se não existir localmente ou se `mineAt < v[2]`.
    - Salva no registro local e atualiza a tela `Início` se visível (`refreshContinue`).
  - `syncUp` (`POST api/roku/conta`) é chamado ao final de `rememberPlay` (`components/Store.brs`) apenas para `movie` e `series`, enviando `title` truncado em 300 caracteres e `at: nowSeconds()`.

### 5.3 Controle Parental (`components/Parental.brs`, `components/Store.brs`)
- **Escopo:** Configuração global do dispositivo Roku (afeta todas as listas cadastradas).
- **PIN:** Numérico de **4 dígitos** (`pinDone`). Ativar exige digitar e confirmar o PIN duas vezes (`new` → `again`); desativar (`off`) ou trocar (`change`) exige validar o PIN atual. O PIN é armazenado como hash SHA-256 hex com salt fixo `"hypetv-roku-pin:" + pin` (`components/Store.brs` → `pinHash`). Não há recuperação de PIN: a própria UI instrui o usuário a remover e reinstalar o aplicativo caso esqueça.
- **Proteção contra duplo-OK (`parentalKey`):** Eventos `OK` são ignorados nos **400 ms** seguintes ao fechamento do teclado de PIN (`m.pinClosed.TotalMilliseconds() < 400`).
- **Trava de PIN em Configurações e Remoção de Lista (`pinLockActive`, `requestPinGate`):** Quando `m.parental.on = true` e `m.prefs.pinLock = true`, abrir *Configurações* pelo `rail` ou tentar remover uma lista via `*` em *Suas listas* exige validar o PIN de 4 dígitos antes de prosseguir.
- **Filtragem dupla:**
  1. **No servidor (Inferido por comentário):** Quando `m.parental.on = true`, `listHeaders` (`components/Store.brs`) envia o header `x-hypetv-parental: 1` em todas as chamadas `api/roku/lista/...`. Alterar o estado invalida `m.homeData` (`saveParental`) para forçar recarregamento do `Início`.
  2. **Local (`visibleProgress`, `isAdultText`):** Filtra a lista `Continuar assistindo` na Roku usando a regex case-insensitive `\b(adult[oa]?s?|xxx|porn\w*|er[oó]tic[oa]?s?|hentai|playboy)\b|\+ ?18\b|\b18 ?\+` sobre `p.title`.

### 5.4 Catálogo, Seções e Busca (`components/Home.brs`, `components/Section.brs`)
- **Início (`components/Home.brs`):**
  - Exibe `hero` (botão primário `Assistir` ou `Continuar` se houver progresso local + botão `Detalhes`), seguido pelas fileiras locais `Continuar assistindo` e `Favoritos` (quando houver itens visíveis após o filtro parental) e pelas fileiras do servidor (`data.rows`).
  - Pressionar `*` (`options`) sobre um item da fileira `Continuar assistindo` abre confirmação para removê-lo individualmente (`removeContinueItem` em `components/Store.brs`).
  - Quando configurado em `Configurações` (`prefs.startPage <> "home"`), ao concluir o carregamento inicial do `Início` na abertura da lista (`openList(true)`), o app redireciona automaticamente para `Filmes`, `Séries`, `Ao vivo` ou retoma o `Último canal` salvo (`prefs.lastLive`).
  - Fileiras com `ranked = true` usam `CardItem` no modo `rank` (números `rank_1.png`..`rank_10.png`, largura `378×396`); demais usam `poster` (`212×396`) ou `channel` quando `kind = "live"`.
  - O `backdropGroup` exibe exclusivamente a imagem do destaque (`m.homeData.hero`) enquanto `m.zone = "hero"`. Ao descer para as fileiras (`m.zone = "rows"` ou `lift()` de `homeBody`), a opacidade faz fade-out suave (`backdropFade`, `0.2s`) até `0.0`, deixando o fundo preto sólido (`#0A0A0F`) atrás das fileiras; voltar ao hero restaura `1.0`. Não há troca de imagem por foco de fileira.
  - Se `hero` for `movie`, `Assistir`/`Continuar` inicia reprodução direta; se for `series`, abre a página de detalhes com `m.autoPlay = { first: true }` (`pressHero`).
  - O campo booleano `data.live` controla dinamicamente a presença do item **Ao vivo** no menu lateral (`fillHome`).
- **Seções Filmes / Séries / Ao vivo (`components/Section.brs`):**
  - **Vitrine Hub em `Filmes` e `Séries` (`vodHub` / `vodHubBody`):** ao abrir **Filmes** ou **Séries**, exibe primeiro o painel vitrine com:
    1. **4 pílulas de atalho (`vodHubPills`):** **`Todos os filmes (N)` / `Todas as séries (N)`** (abre a grade completa `Todos` ordenada A–Z), **`Favoritos (N)`**, **`Recentes`** (abre a categoria mais recente ordenada por ano) e **`Categorias`** (desce direto para a grade de categorias).
    2. **Fileira `Top 10 filmes da semana` / `Top 10 séries da semana` (`vodTop10Row`):** carrossel horizontal com os números grandes vazados (`CardItem` modo `rank`), preenchido via `m.homeData.rows` ou fallback em `m.vodHubCache[kind]`.
    3. **Fileira `Filmes novos` / `Séries novas` (`vodNewRow`):** carrossel horizontal de lançamentos/novidades (`CardItem` modo `poster`).
    4. **Bloco `Explorar por categoria` (`vodCatsGrid`):** grade 4×N de `CategoryCard` (`lift` vertical suave em `m.vodHubBody`); escolher uma categoria entra no modo grade (`openVodGrid`), e `Voltar` retorna à vitrine.
  - **Visão direta em grade e lista vertical EPG (`sectionCats` + `titles` / `liveList`):** ao entrar por uma categoria/atalho em **Filmes**/**Séries**, exibe pílulas (`SeasonItem`, com `80px` de altura total e folga para não cortar a borda de foco) + grade `7` colunas `212×396` (`titles`); em **Ao vivo**, abre diretamente a lista vertical expandida em formato de **Guia EPG** (`liveList` com `LiveEpgItem`, `1668×96`), mostrando logo `60×60`, título do canal, programa atual (sanitizado por `sanitizeEpgText`), barra de progresso coral com `até HH:MM`, bloco `A seguir` à direita e estrela de favorito (`*` ou `Amarelo` para favoritar na hora), carregando EPG sob demanda (`sectionEpgTimer` `0,35 s`, janela de `8` canais visíveis, cache em RAM `m.epgCache` até 120 canais).
  - **Pílulas fixas no Ao vivo (`fillLiveSection`, `liveBucketFor`) e virtuais em VOD:**
    - Em **Ao vivo**, exibe pílulas horizontais com contagem nesta ordem: **`Todos`**, **`Favoritos`**, **`Recentes`** (até **20** canais assistidos nesta sessão em `m.recentLive`, apenas em RAM e limpo em `openList`) e, na sequência, apenas as categorias não vazias mapeadas por nome das pastas do provedor (`Eventos`, `Abertos`, `Esportes`, `Pay-per-view`, `Filmes e séries`, `Notícias`, `Infantil`, `Documentários`, `Variedades`, `Religiosos`, `24 horas`, `4K e H265`, `Adultos`; pastas que não se encaixam ficam apenas em `Todos`). Cada bucket usa cache em RAM `m.sectionAllCache["live|<bucket>"]` (até **800 itens**, ordem inicial **Padrão**).
    - Em **Filmes**/**Séries**, quando existem itens do `kind` atual em `visibleFavorites()`, `"Favoritos"` (`id = "__fav__"`) aparece como primeira pílula carregando diretamente da memória sem chamada HTTP (atualizada também ao voltar de `Detalhe`).
    - `"Todos"` (`id = "__all__"`) agrega e deduplica até **800 itens** de todas as pastas da seção em paralelo (`secall-`, até 6 requisições simultâneas, reutilizando `m.apiCache`, com cache em RAM `m.sectionAllCache[kind]`) e é exibido por padrão em ordem **A–Z** em **Séries** (`m.sectionSort = "az"`), enquanto **Ao vivo -> Todos** abre em **Padrão**. Em **Ao vivo**, o número da pílula **`Todos`** é sempre a soma real das categorias (`m.liveAllTotal`), nunca o limite parcial de `800` itens retornado pela paginação de `titulos`; o subtítulo `sectionCaption` abaixo do título da seção mostra apenas o nome do grupo, sem contador (`sectionCaptionText`).
  - **Seleção inteligente inicial e memória por sessão (`pickInitialSectionCategory`):** prioriza a última categoria aberta na sessão (`m.lastSectionGroup[kind]`, limpa ao trocar de lista ou parental); em **Ao vivo**, sempre abre em **`Todos`** (índice 0) com **`Ordem: Padrão`**.
  - **Troca de categoria (`sectionCats`):** as categorias só mudam ao pressionar `OK`; focar uma pílula não carrega nada (`catSwitchTimer` não é mais iniciado) e `Baixo` apenas move o foco para a lista/grade da categoria atual. Os antigos botões superiores `Ordem` e `Ver categorias` (`sectionActions` / `mosaic`) foram removidos; a ordenação padrão automática de cada modo (`az` em `Séries -> Todos`, `recent` em `Recentes`, `default` em `Ao vivo` e categorias) segue ativa em `sortedSectionItems`.
  - **Paginação automática (`onTitleFocused` / `onLiveEpgFocused`):** Dispara `askApi("more", ...&de=<s.loaded>)` quando o foco se aproxima do fim carregado (desativada nas pílulas virtuais `Favoritos` e `Todos`). Caso o servidor retorne página vazia (`count = 0`), encerra a paginação definindo `s.total = s.loaded`.
  - Selecionar item `live` abre diretamente o player com zapping; `movie` ou `series` abre a página de detalhes (`openItem`).
- **Busca (`components/Section.brs`):**
  - Teclado em tela de 6×6 com `A–Z` e `1–9, 0` (convertidos para minúsculas ao digitar) mais botões `Espaço`, `Apagar` e `Limpar`.
  - Debounce de **0,6 s** (`m.typing` → `runSearch`). Exige pelo menos **2 caracteres** (`Len(q) < 2` limpa resultados).
  - **Filtros locais por tipo (`searchFilters`):** acima de `results`, exibe pílulas **`Todos (N)`**, **`Filmes (N)`**, **`Séries (N)`** e **`Ao vivo (N)`** filtrando em memória `m.searchRawItems` sem novas chamadas HTTP (canais ao vivo exibidos no modo `channelPoster` para manter o mesmo porte de `poster`).
  - **Buscas recentes na sessão (`recentBox`, zona `"recent"`):** Quando não há resultados carregados, exibe até **5 termos** recentemente pesquisados com sucesso na sessão atual (armazenados em `m.recentSearches`, apenas em memória, e limpos em `openList` ao trocar de lista), permitindo re-executar uma busca com `OK`.

### 5.5 Detalhes de Título e Séries (`components/Detail.brs`)
- Filmes exibem metadados, elenco/direção (`Elenco: ... · Direção: ...`) e botões `Assistir` ou `Continuar` + `Do começo` (se houver entrada `m<id>` em `m.progress`), além dos botões **`Favoritar`** / **`Nos favoritos`** e **`Marcar como visto`** (`markDetailTargetWatched`).
- Séries carregam temporadas em `seasons` e episódios em `episodes` (`showSeason`). O botão principal aponta para o episódio em andamento em `Continuar assistindo` (`s<id>`) ou para o primeiro episódio disponível (`firstEpisode`), exibindo rótulo `Assistir T<x> E<y>` / `Continuar T<x> E<y>` (seguido por **`Favoritar`** / **`Nos favoritos`** e **`Marcar como visto`**; `m.autoPlay.first` não dispara automaticamente se o único botão no índice `0` for o de favoritos).
- Na grade de episódios (`episodes`), pressionar `*` (`options`) sobre um episódio destacado marca-o imediatamente como visto (`rememberPlay(..., dur, dur)` + `syncUp()`). Um episódio com marca `mark[0] >= mark[1] * 0.95` recebe texto `"Visto"` e barra cheia (`progress = 1`); caso contrário exibe o tempo restante (`"faltam X min"` / `"faltam Xh YYmin"` via `leftOf` em `components/Ui.brs`).
- Ao tocar um episódio (`playEpisode`), já calcula e anexa `item.nextEp` (próximo episódio da mesma temporada ou primeiro da temporada seguinte via `nextEpisode`).

### 5.6 Reprodução de Mídia (`components/Player.brs`)
- **Formatos suportados (`formatOf`):** `m3u8` → `hls`; `mkv` → `mkv`; `mp4`, `m4v`, `mov` ou vazio `""` → `mp4`. Qualquer outra extensão retorna `""` e exibe erro imediato ao usuário sem tentar reproduzir. Canais `live` sempre forçam `ext = "m3u8"` (`hls`).
- **Estratégia de fallback e preferências (`attemptsFor`, `components/Settings.brs`):**
  1. **Tentativa direta (`direto`):** `<servidor>/<movie|series|live>/<usuario>/<senha>/<id>.<ext>`.
  2. **Tentativa servidor (`servidor`):**
     - Se lista comum: `https://hypetvbr.com/api/stream?u=<esc(direto)>` (com `&live=1` se `kind = "live"`).
     - Se lista de desenvolvedor (`servidor` contém `/api/x/`) e **não** for `live`: `<direto>?via=vps`. (Listas dev `live` possuem apenas 1 tentativa.)
  3. **Ordem definida em `Configurações` (`m.prefs.liveRoute` / `m.prefs.vodRoute`):** `auto` testa `direto` → `servidor`; `direto` tenta somente a rota direta; `servidor` tenta somente o relay/VPS (quando disponível).
- **Configuração de transporte, `prebuffer` e `Video` node (`setupPlayer`, `launchAttempt`, `prebufferItem`):**
  - Ativa `asyncStopSemantics = true` e `enableDecoderStats = true` defensivamente (`hasField`), além de observar `streamInfo` e `bufferingStatus`.
  - Aguarda `state = "stopped"` (`m.pendingStart`) antes de iniciar nova tentativa.
  - Em HLS, configura `SwitchingStrategy = "full-adaptation"` e aplica `MaxBandwidth` (em Kbps) quando configurado em `m.prefs.maxBw > 0`. Na rota direta, se `m.prefs.ua = "iptv"`, envia `HttpHeaders = ["User-Agent: Lavf/58.76.100"]`.
  - **Fast Start (`prebufferItem` / `stopPrebuffer`):** quando `m.prefs.prebuffer = true`, a página `Detalhe` (`components/Detail.brs`) pré-carrega em segundo plano a tentativa primária do filme/episódio alvo (`control = "prebuffer"`). Ao pressionar `Assistir`/`Continuar`, `launchAttempt()` reutiliza o mesmo `ContentNode` sem reatribuição se chave e posição coincidirem; sair de `Detalhe` cancela o pré-carregamento.
- **Resiliência e recuperação (`onStartTimeout`, `onStallTick`, `recoverMidPlayback`, `onVideoState`, `failedAttempt`):**
  - Timeout inicial e watchdog configuráveis via perfil `m.prefs.watchdog`: **Ágil** (`8s`/`14s` start, `8s`/`12s` stall), **Equilibrado** (`12s`/`22s` start, `12s`/`18s` stall) e **Tolerante** (`20s`/`30s` start, `18s`/`25s` stall) entre Live e VOD. Antes de iniciar (`not m.started`), `onStartTimeout` avança para a próxima rota disponível.
  - Watchdog pós-início (`m.stallTimer` a cada 2 s): se permanecer em `"buffering"` ou em `"playing"` com `position` congelada pelo limite do perfil escolhido, interrompe o vídeo e dispara `recoverMidPlayback`.
  - Recuperação pós-início (`recoverMidPlayback`): executa até **3 reconexões** com backoff progressivo (**1,5 s → 3 s → 5 s** via `m.reconnectTimer`), alternando entre as rotas disponíveis em `m.attempts` e retomando da `m.lastPosition` em VOD. Se permanecer **45 s** contínuos em `"playing"` com avanço de posição, o contador `m.recoverCount` é resetado.
  - Retomada (`launchAttempt`): se `start > 10` (e não for `live`), define `PlayStart = Int(start) - 3` (recua 3 segundos).
- **Painel Opções (`openTrackPanel`, `trackKey`, `applyTrackSelection`) e Gaveta de Episódios (`openEpDrawer`, `epDrawerKey`):**
  - Acessado durante o vídeo (Live ou VOD) por **`Azul` (`blue`)**, **`Direita` (`right`)** em canais ao vivo ou **`Cima` (`up`)** em VOD (quando nenhuma pílula inferior está focada), abre `trackPanel` diretamente na lista única de opções (sem abas de áudio/legendas; fecha com `Voltar` ou `Azul`, altera valores com `OK`, `Direita` ou `Esquerda`):
    1. **Episódios (apenas em séries com `m.detailData`):** abre a gaveta lateral `epDrawerPanel`, permitindo trocar de temporada com `Esquerda`/`Direita`, navegar nos episódios (com indicador `dot` no atual e selo `Visto`) e iniciar outro episódio sem sair do player. Também acessível em VOD pela pílula **`Episódios`** (`epPill`) via `Baixo`.
    2. **Temporizador (`cycleSleepTimer`):** `Desligado`, `15 min`, `30 min`, `60 min`, `90 min` via `sleepTimer` de `60s`, ou `"Fim do episódio"` em VOD.
    3. **Tela (`applyVideoZoom`, `videoZoomModes`, `cycleVideoZoom`):** 2 modos seguros sem artefatos — `Normal (16:9)` (`[1.0, 1.0]`) e `Reduzido (90%)` (`[0.9, 0.9]`). Mantém o nó `Video` fixo em `1920×1080` e escala o container pai `videoFrame` centralizado (`scaleRotateCenter="[960,540]"`) dentro de `videoViewport` (`clippingRect="[0,0,1920,1080]"`), restaurando `"normal"` em `play()` e `closePlayer()`. *(Confirmado em TV real: escalas `> 1.0`, como zoom 110%/120%/21:9 ou esticar horizontal, geram artefatos visuais e distorção de cor no plano de vídeo em hardware da Roku TV; por isso, ampliações/zoom devem ser feitas nativamente via tecla `*` → **Configurações de imagem → Tamanho da imagem** da própria TV.)*
    4. **Favoritos (`isCurrentFavorite`, `toggleCurrentFavorite`):** adiciona ou remove o canal/título atual dos favoritos locais.
- **Mini-Guia de Canais Ao Vivo e EPG (`openGuidePanel`, `guideKey`, `fetchEpgForChannel`):**
  - Em `live`, pressionar `Esquerda` abre o painel `guidePanel` à esquerda com abas **`Todos`** (canais de `m.zapList`) e **`Favoritos`** (canais ao vivo salvos localmente), permitindo trocar com `OK`, favoritar/remover o canal destacado com **`Play` ou `Amarelo` (`yellow`)** e fechar com `Voltar`.
  - Para listas compatíveis (`supportsXtreamApi`, incluindo listas Xtream padrão e tentativa silenciosa em listas `[dev]` via `/api/x/k/`), consulta `action=get_short_epg&limit=2` via `JsonTask` (`1,5 s` após iniciar o canal e com debounce de `0,4 s` no Mini-Guia, cache LRU em RAM `m.epgCache` de até 120 canais / TTL 5 min, incluindo campos estruturados `nowTitle`/`nextTitle`/`nowStartTs`/`nowEndTs`/`nextStartTs` usados na lista `Ao vivo`), decodificando Base64 defensivamente (`decodeXtreamText`) e exibindo `"Agora: ..."` e `"A seguir: ..."` no overlay (`playerEpg`) e no rodapé do Mini-Guia (`guideEpgNow`/`guideEpgNext`, com fallback silencioso se o proxy não responder).
- **Escurecedor Automático em Pausa (`pauseDimmer`, `pauseDimTimer`):**
  - Após **120 s (2 minutos)** contínuos com `state = "paused"`, cobre o vídeo com camada escura (`0x000000C4`), relógio grande e aviso discreto. Qualquer tecla (exceto `*`) desperta o vídeo sem disparar play/seek acidental.
- **Pular Intro e Contagem de Próximo Episódio (`canSkipIntro`, `updateVodPrompts`, `applySkipIntro`):**
  - Em episódios de séries com duração `> 240 s`, quando `skipIntroSeconds() > 0` (`60s`/`85s`/`90s` configurável, padrão `85s`), a pílula **`Pular intro (+Xs)`** é exibida apenas junto com o overlay nos primeiros 5 minutos (**`0–300 s`**), sumindo em `overlayDuration()` s junto com a barra (`hideOverlay`); pressionar `▼` abre o overlay já focando a pílula e `OK` avança `+Xs` até no máximo `duration - 5`.
  - Nos últimos **15 s** antes do término (`d > 60 s`, `autoNextEnabled() = true` e `sleepMinutes <> -1`), exibe o card `nextCountdown` (*"Próximo episódio em Xs"*), permitindo avançar imediatamente com `OK` ou cancelar o avanço automático com `Voltar`.
- **Diagnóstico Técnico de Stream (`paintStats`, `statsPanel`):**
  - Quando `m.prefs.stats = true`, exibe painel no canto superior direito com rota ativa, formato, saída HDMI e HDR (`deviceVideoCaps()`), codecs reais (`videoFormat`/`audioFormat`), bitrate alvo/medido (`streamInfo.streamBitrate`/`measuredBItrate`), status de buffer (`Buffer: OK` quando em `"playing"` com `0%` pendente, ou percentual atual), contagem de rebuffers, tentativas de reconexão e `decoderStats` (`frameDropCount`/`streamErrorCount`).
- **Tela de erro (`showPlayerError`, `errorKey`):** Além de *"Tentar de novo"* e *"Voltar"*, exibe botão emergencial (*"Tentar via Servidor"* ou *"Tentar Direto"*) quando há rota alternativa disponível, permitindo testá-la naquela reprodução sem alterar `m.prefs`.
- **Controles e HUD (`playerKey`, `seekBy`, `zap`):**
- **`*` (`options`):** sempre retorna `false` em `playerKey`, `guideKey`, `trackKey` e `epDrawerKey` para que o botão asterisco abra livremente as configurações nativas da Roku TV durante a reprodução.
  - `OK` / `play`: pausa/retoma, aplica `Pular intro` se focado (`OK`), ou inicia próximo episódio quando `nextCountdown` ou *"A seguir"* estiver focado (`OK`).
  - `Azul` (`blue`): abre/fecha o painel de Opções (`trackPanel`).
  - `Amarelo` (`yellow`): adiciona/remove o título ou canal atual nos favoritos locais (`toggleCurrentFavorite`) e exibe `"Favorito"` no subtítulo do overlay.
  - `left`: em `live`, abre o Mini-Guia de canais; em VOD, aplica `-seekStep()` s. `replay`: em `live`, executa **Canal Anterior (`Recall`)** alternando entre o canal atual e `m.prevLiveItem` (ou exibe `"Sem canal anterior"` no overlay); em VOD, aplica `-seekStep()` s. `right`: em `live`, abre o painel Opções; em VOD, aplica `+seekStep()` s (`10 s`, `15 s` ou `30 s` configurados em `Configurações`). `rewind`: `-60 s`; `fastforward`: `+60 s`. Saltos acumulam e são aplicados após **0,7 s** (`seekTimer`), limitados entre `0` e `duration - 5`.
  - Em VOD com duração conhecida (`d > 0`), `paintBar()` exibe ao lado da duração total o horário estimado de término (`Termina às HH:MM` via `endClockOf`), atualizado em tempo real por `onVideoPosition()` e `seekBy()`.
  - Em `live`, `up` / `down` alternam ciclicamente entre os canais irmãos (`m.zapList`, capturada da fileira/grade de origem ou atualizada ao selecionar canal pela aba `Favoritos` do Mini-Guia; também funciona na tela de erro).
  - Em VOD, `down` abre o overlay focando `Pular intro (+85s)` (quando elegível nos primeiros `300 s` via `canSkipIntro`) e, na sequência, a pílula *"A seguir"* (quando há `nextEp`); `up` retorna o foco das pílulas ou, quando nenhuma está focada, abre o painel Opções. Ao término natural (`state = "finished"`), marca `m.finishedHandled = true` (evitando disparo duplicado em `closePlayer`) e reproduz o próximo episódio automaticamente (exceto se cancelado ou se o Sleep Timer estiver em `"Fim do episódio"`).
- **Mapeamento de erros e telemetria (`explain`, `scrub`, `reportFailure`):**
  - Traduz erros que contenham `404`, `403`/`401`/`458` (conta vencida ou limite de telas) e `codec`/`unsupported`/`decod` (incluindo aviso específico caso `deviceVideoCaps()` indique ausência de decodificação HEVC para 4K).
  - Antes de enviar a falha para `POST api/report`, `scrub()` substitui `usuario` e `senha` (tanto literais quanto *percent-encoded* via `esc()`, exceto `"-"`) por `"-"` nas mensagens de tentativa, enviando também `ua: "Roku " + di.GetModel()`.

### 5.7 Progresso, Favoritos Locais e "Continuar Assistindo" (`components/Store.brs`)
- **Progresso (`rememberPlay`):**
  - Canais `live` nunca são gravados; posições inválidas ou `d <= 0` são ignoradas.
  - **Critério de conclusão:** `ended = (t >= d * 0.95) or (d - t < 90)`.
  - Para `series`, sempre atualiza `m.episodeMarks[item.id]` com `[d, d, nowSeconds()]` (se concluído) ou `[t, d, nowSeconds()]`, limitando o mapa a **160 episódios** com poda LRU por `at` (`pruneEpisodeMarks`).
  - A chave em `m.progress` é `"m" + id` (filme) ou `"s" + sid` (série).
  - **Inclusão em `Continuar assistindo`:**
    - Se `not ended` e `t >= 20`, insere no topo com `title` truncado em 70 caracteres.
    - Se `ended` e for `series` com `item.nextEp <> invalid`, insere no topo apontando para o próximo episódio com `t = 0, d = 0` (exibido como `"Próximo episódio"` em `addContinue` de `components/Home.brs`).
    - Se `ended` em filme ou último episódio da série, o item sai de `Continuar assistindo`.
  - Lista limitada a **14 entradas**, salva a cada **15 s** durante a reprodução (`saveTimer`), ao sair do player (`closePlayer`) e ao finalizar (`onVideoState`). Em seguida chama `syncUp()`.
- **Favoritos locais (`toggleFavorite`, `visibleFavorites`):**
  - Disponível em `Detalhe` (`Favoritar` / `Nos favoritos`), no painel `Opções` do player (`Azul` / `Direita` em Live / `Cima` em VOD), pelo atalho direto `Amarelo` durante a reprodução e no Mini-Guia de canais (`Play` ou `Amarelo`).
  - Na fileira `Favoritos` do `Início` (`components/Home.brs`), canais ao vivo usam o modo `channelPoster` de `CardItem`, exibindo o logo em `scaleToFit` dentro de cards com o mesmo tamanho 2:3 (`212×318`) dos filmes e séries.
  - Armazenado localmente por lista na chave `f<listKey>` (máximo **20 itens**, `title` truncado em 48 caracteres e `img` compactado sem o prefixo `m.server` via `compactImg`). Também passa pelo filtro parental `isAdultText` ao exibir em `Início` e no Mini-Guia.

### 5.8 Configurações (`components/Settings.brs`, `components/Store.brs`)
- Acessível pelo menu lateral (`rail`, protegido por PIN quando `Controle parental` e `Proteção com PIN` estiverem ativos), apresenta um painel deslizante vertical (`settingsViewport` com `clippingRect="[0,0,1624,764]"`, animação `settingsSlide` via `scrollSettings()`, contador `X de 16` e barra proporcional `settingsScrollThumb`) com cards ampliados e armazena preferências globais na chave `prefs` do `roRegistry` (`loadPrefs`, `savePrefs`):
  - **Rota de TV ao Vivo:** `Automático (Direto - Servidor)` (`"auto"`), `Sempre Direto` (`"direto"`), `Sempre Servidor (Relay)` (`"servidor"`).
  - **Rota de Filmes e Séries (VOD):** mesmas 3 opções (`"auto"`, `"direto"`, `"servidor"`).
  - **Perfil de Estabilidade (Watchdog):** `Agil (8s/14s)` (`"fast"`), `Equilibrado (12s/22s)` (`"balanced"`), `Tolerante (20s/30s)` (`"tolerant"`).
  - **Qualidade / Limite de Banda HLS (`MaxBandwidth`):** `Sem limite (Auto)` (`0`), `10 Mbps` (`10000`), `5 Mbps` (`5000`), `2,5 Mbps` (`2500`).
  - **User-Agent (Rota Direta):** `Padrão Roku` (`"roku"`) ou `Compatível IPTV` (`"iptv"`).
  - **Avanço e Retrocesso (Passo de Seek):** `10`, `15` ou `30` segundos.
  - **Próximo Episódio Automático (`autoNext`):** `Ativado` (`true`) ou `Desativado` (`false`).
  - **Salto do Pular Intro (`skipIntroSec`):** `Desativado` (`0`), `60s`, `85s`, `90s`.
  - **Tempo da Barra do Player (`overlaySec`):** `3s`, `4s`, `6s`, `8s`.
  - **Início Rápido (Fast Start):** `Ativado` (`true`) ou `Desativado` (`false`).
  - **Tela Inicial ao Abrir o App (`startPage`):** `Início` (`"home"`), `Ao vivo` (`"live"`), `Filmes` (`"movie"`), `Séries` (`"series"`), `Último canal` (`"lastLive"`, persistindo `lastLive` compacto apenas quando selecionado).
  - **Controle Parental (`parental`):** atalho que abre o gerenciamento do PIN de 4 números e bloqueio de conteúdo adulto (`showParental(true)`), retornando para `Configurações` ao pressionar `Voltar`.
  - **Proteção com PIN (`pinLock`):** `Desativado` (`false`) ou `Exigir PIN` (`true`) para abrir `Configurações` e remover listas em `Suas listas`.
  - **Diagnóstico Técnico no Player (Stats):** `Ativado` (`true`) ou `Desativado` (`false`).
  - **Testar Conexão (Direto vs Servidor):** executa duas requisições paralelas via `JsonTask` (`nettest-direct` e `nettest-server`, timeout `8s`) medindo latência em ms (`roTimespan`).
  - **Limpeza Seletiva e Restauração:** `Direita` alterna entre *Limpar Continuar assistindo*, *Limpar marcas de episódios*, *Limpar cache em memória* e *Restaurar padrões*; `OK` solicita confirmação.
- Exibe bloco informativo somente leitura com saída HDMI, suporte a hardware HEVC e HDR (`deviceVideoCaps()`) e consumo estimado do `roRegistry` (`KB / 16 KB`).

---

## 6. Mapa de Integrações e Endpoints

URL base configurada em `components/MainScene.brs` (`init`): `https://hypetvbr.com/`. Todas as requisições HTTP/HTTPS do app (exceto imagens em `Poster` e streaming em `Video`) passam por `components/JsonTask.brs`.

| # | Método e Caminho | Headers / Corpo Enviado | Campos Consumidos / Resposta Esperada | Origem e Status |
|---|---|---|---|---|
| 1 | `POST api/roku/codigo` | Body `{}` · timeout 20s | `{ codigo }` | **Confirmado:** `components/Connect.brs` (`newCode`, `onConnectAnswer`) · **Inferido:** servidor gera código temporário |
| 2 | `GET api/roku/codigo/<codigo>` | Sem headers customizados · timeout 40s | `200 { listas: [{ nome, servidor, usuario, senha }] }`; `204` pendente; `404` expirado | **Confirmado:** `components/Connect.brs` (`pollCode`, `onConnectAnswer`) · **Inferido:** servidor segura long-poll por 25s |
| 3 | `GET api/roku/qr.png?c=<codigo>` | Via nó `Poster` (`m.qr.uri`) | Imagem PNG do QR Code | **Confirmado:** `components/Connect.brs` (`onConnectAnswer`) |
| 4 | `GET api/roku/lista/conferir` | `x-hypetv-servidor`, `x-hypetv-usuario`, `x-hypetv-senha`, opcional `x-hypetv-parental: 1` · timeout 60s | `{ ok: true }` ou `{ error }` | **Confirmado:** `components/Connect.brs` (`checkLists`, `onChecked`), `components/Store.brs` (`listHeaders`) |
| 5 | `GET api/roku/lista/inicio` | `listHeaders` · timeout 60s | `{ live, hero: { id, kind, title, year, rating, duration, genres, plot, backdrop, poster, ext }, rows: [{ title, ranked, items: [{ id, kind, title, poster, rating, year, ext }] }] }` | **Confirmado:** `components/MainScene.brs` (`askApi`), `components/Home.brs` (`showHome`, `fillHome`) |
| 6 | `GET api/roku/lista/secao?kind=<movie\|series\|live>` | `listHeaders` · timeout 60s | `{ groups: [{ id, name, count, posters: [] }] }` | **Confirmado:** `components/Section.brs` (`showSection`, `fillSection`) |
| 7 | `GET api/roku/lista/titulos?kind=<...>&grupo=<esc>[&de=<offset>]` | `listHeaders` · timeout 60s | `{ items: [{ id, kind, title, poster, rating, year, ext }], total }` | **Confirmado:** `components/Section.brs` (`openGroup`, `onTitleFocused`, `fillTitles`) |
| 8 | `GET api/roku/lista/busca?q=<esc>` | `listHeaders` · timeout 60s | `{ items: [{ id, kind, title, poster, rating, year, ext }] }` | **Confirmado:** `components/Section.brs` (`runSearch`, `fillResults`) |
| 9 | `GET api/roku/lista/titulo?kind=<...>&id=<esc>` | `listHeaders` · timeout 60s | `{ id, kind, title, year, rating, duration, genres, plot, cast, director, backdrop, poster, ext, seasons: [{ season, episodes: [{ id, episode, title, poster, duration, ext }] }] }` | **Confirmado:** `components/Detail.brs` (`openDetail`, `fillDetail`) |
| 10 | `POST api/dev` (código manual) | Body `{ code }` · timeout 20s | `{ key, lists: [{ id, name }] }` ou `{ error }` | **Confirmado:** `components/Connect.brs` (`sendDevCode`, `onDevAnswer`) |
| 11 | `POST api/dev` (vinculado à conta) | `authorization: Bearer <token>`, body `{}` · timeout 20s | `{ key, lists: [{ id, name }] }` | **Confirmado:** `components/Account.brs` (`onSignedIn`, `onAccountDevLists`) |
| 12 | `POST api/conta/entrar` | Body `{ usuario, senha }` · timeout 20s | `{ token, usuario }` ou `{ error }` | **Confirmado:** `components/Account.brs` (`onAccountField`, `onSignedIn`) |
| 13 | `POST api/conta/sair` | `authorization: Bearer <token>`, body `{}` · timeout 10s | Resposta ignorada | **Confirmado:** `components/Account.brs` (`signOut`) |
| 14 | `GET api/roku/conta` | `listHeaders` + `authorization: Bearer <token>` · timeout 20s | `{ itens: [...], vistos: { k: at }, episodios: { id: [t, d, at] } }`; `401` encerra sessão local | **Confirmado:** `components/Account.brs` (`syncDown`, `mergeAccount`) |
| 15 | `POST api/roku/conta` | `listHeaders` + `authorization: Bearer <token>`; body `{ item: { kind, id, sid, title, season, episode, ext, img, t, d, at } }` · timeout 20s | `401` encerra sessão local | **Confirmado:** `components/Account.brs` (`syncUp`, `onAccountAnswer`) |
| 16 | `POST api/report` | Body `{ what: "roku-player", live, started, reason, ext, attempts, ua }` · timeout 10s | Resposta ignorada | **Confirmado:** `components/Player.brs` (`reportFailure`) |
| 17 | `<servidor>/<movie\|series\|live>/<usuario>/<senha>/<id>.<ext>` | Via nó `Video` (`ca-bundle.crt`) | Fluxo de mídia (`hls`, `mkv`, `mp4`) direto no painel Xtream | **Confirmado:** `components/Player.brs` (`attemptsFor`) |
| 18 | `GET api/stream?u=<esc(direto)>[&live=1]` ou `<direto>?via=vps` | Via nó `Video` (`ca-bundle.crt`) | Relay de mídia no servidor HypeTv (ou bypass de CDN em listas dev VOD) | **Confirmado:** `components/Player.brs` (`attemptsFor`) · **Inferido:** `server/filmcdn.ts` |
| 19 | URI relativa de imagem (ex.: `api/img?u=...`) | Via nó `Poster` (`picture()`) | Imagem resolvida como `m.server + uri`; URLs `http*` são mantidas como estão | **Confirmado:** `components/Ui.brs` (`picture`) · **Inferido:** endpoint `api/img` citado em comentário |
| 20 | `GET <servidor>/player_api.php?username=<esc>&password=<esc>` | Credenciais na query (`supportsXtreamApi`: padrão e tentativa `[dev]`) · timeout 10s | `user_info: { status, exp_date, active_cons, max_connections }` (status em *Suas listas* e teste de latência) | **Confirmado:** `components/Connect.brs` (`fetchListsStatus`, `onListStatusAnswer`), `components/Settings.brs` (`runConnectionTest`) |
| 21 | `GET <servidor>/player_api.php?...&action=get_short_epg&stream_id=<id>&limit=2` | Credenciais na query (`supportsXtreamApi`: padrão e tentativa `[dev]`) · timeout 8s | `epg_listings: [{ title, start_timestamp, stop_timestamp, start, end }]` (`title` decodificado de Base64 quando aplicável) | **Confirmado:** `components/Player.brs` (`fetchEpgForChannel`, `onEpgAnswer`), `components/Ui.brs` (`decodeXtreamText`) |

> **Nota sobre encoding de headers (`components/Store.brs` → `listHeaders` / `components/Ui.brs` → `esc`):** Todos os valores de `x-hypetv-servidor`, `x-hypetv-usuario` e `x-hypetv-senha` são codificados com *percent-encoding* via função própria `esc()` porque a Roku não permite instanciar `roUrlTransfer` na thread de renderização para chamar `Escape()`.

---

## 7. Persistência Local (`roRegistry`)

Todos os dados locais são serializados em JSON dentro de uma única seção: `CreateObject("roRegistrySection", "HypeTv")` (`components/Store.brs` → `registry`, `loadJson`, `saveJson`).

| Seção | Chave | Formato / Conteúdo | Origem / Ciclo de Vida |
|---|---|---|---|
| `HypeTv` | `lists` | Array JSON: `[{ nome, servidor, usuario, senha }]` (credenciais em texto puro) | `components/Store.brs` (`loadStore`, `addLists`, `removeList`, `saveLists`) |
| `HypeTv` | `current` | Inteiro JSON: índice (`m.listIndex`) da lista ativa em `lists` | `components/Store.brs` (`loadStore`, `useList`, `saveLists`) |
| `HypeTv` | `parental` | Objeto JSON: `{ on: boolean, pin: string }` (`pin` = SHA-256 hex de `"hypetv-roku-pin:" + PIN`) | `components/Store.brs` (`loadParental`, `saveParental`, `pinHash`), `components/Parental.brs` (`pinDone`) |
| `HypeTv` | `account` | Objeto JSON: `{ user: string, token: string }` | `components/Account.brs` (`loadAccountSession`, `onSignedIn`); removida em `signOut` e `accountGone` |
| `HypeTv` | `prefs` | Objeto JSON: `{ liveRoute, vodRoute, ua, seekStep, prebuffer, stats, watchdog, maxBw, autoNext, skipIntroSec, overlaySec, startPage, pinLock, lastLive }` | `components/Store.brs` (`loadPrefs`, `savePrefs`, `saveLastLive`), `components/Settings.brs`, `components/Player.brs`, `components/Home.brs` |
| `HypeTv` | `p<listKey>` | Array JSON (máx. 14 itens): `[{ k, kind, id, sid, title, ep, season, episode, ext, img, t, d, at }]`, onde `k` é `"m<id>"` ou `"s<sid>"` | `components/Store.brs` (`loadProgress`, `saveProgress`, `rememberPlay`, `reclaimRegistrySpace`), `components/Account.brs` (`mergeAccount`); apagada em `removeList` |
| `HypeTv` | `e<listKey>` | Objeto JSON (máx. 160 entradas com poda LRU por `at`): `{ "<episodeId>": [t, d, at] }` | `components/Store.brs` (`loadProgress`, `saveProgress`, `rememberPlay`, `pruneEpisodeMarks`), `components/Account.brs` (`mergeAccount`); apagada em `removeList` |
| `HypeTv` | `f<listKey>` | Array JSON (máx. 20 itens): `[{ k, kind, id, title, ext, img }]`, onde `k` é `"m<id>"`, `"s<sid>"` ou `"l<id>"` | `components/Store.brs` (`loadFavorites`, `saveFavorites`, `toggleFavorite`, `visibleFavorites`, `compactImg`), `components/Home.brs`, `components/Detail.brs`, `components/Player.brs`; apagada em `removeList` |

- **Cálculo de `<listKey>` (`components/Store.brs` → `listKey`):** Primeiros 10 caracteres hexadecimais do hash MD5 da string `servidor + Chr(10) + usuario` (`"none"` se não houver lista).
- **Escrita única e limites centralizados (`components/Store.brs` → `strRegistryWrite`, `strRegistryLimits`, `saveJson`):** toda gravação passa pela escrita verificada `strRegistryWrite` (`Write`+`Flush` com retorno conferido, também usada nos cortes emergenciais de `reclaimRegistrySpace`); `saveJson` pula a escrita quando o JSON é byte a byte o já gravado (cache `m.regCache` chave → último raw, invalidado em deleções como `removeList`/`signOut`), evitando reescrever `e<listKey>` a cada salvamento de 15 s de um filme. Tetos de progresso/marcas/favoritos e limiares de poda vivem em `strRegistryLimits()` (14 / 160 / 20, títulos 70/48, cortes 80→30 marcas e 8 itens, limiares 14.000/14.500 B) em vez de literais espalhados.
- **Auditoria de pior caso do `roRegistry` (valores JSON, sem o overhead de ~2 B + chave por entrada):** com premissas de pior caso realista (títulos nos tetos do código, `img` ≤ 200 chars, ids ≤ 16 chars, `t/d` com 6 dígitos, `at` epoch de 10 dígitos), uma lista completa soma `p<chave>` ≈ **6.679 B** (14 × ~477 B) + `f<chave>` ≈ **6.921 B** (20 × ~346 B) + `e<chave>` ≈ **7.681 B** (160 × ~48 B) = **21.281 B só nas três chaves por lista**; com comprimentos típicos (título 30, `img` 80, ids de 8 chars) são ≈ 4.103 + 3.741 + 6.401 = **14.245 B**. Somando as chaves globais (`lists` ≈ 206 B/lista, `prefs` ≤ 332 B, `parental` 84 B, `account` ≈ 254 B com token de 200 chars, `current` 1 B): **1 lista ≈ 22.160 B (pior caso) / ≈ 14.942 B (típico)** e **5 listas ≈ 22.988 B / ≈ 15.770 B**, contra o orçamento de **16.384 B**. Formalmente o consumo é **ilimitado** (não há teto no código para número de listas, `img`, ids, `nome`/`servidor`/`usuario`/`senha` nem para o token da conta, e `mergeAccount` aceita títulos vindos da conta acima do teto local de 70), de modo que o estouro só é contido em runtime por `saveJson`+`reclaimRegistrySpace` — cujo piso pós-corte (progresso 8 + marcas 30 + favoritos intactos 20), nas mesmas premissas de pior caso, é ≈ **12.179 B**. Ou seja: caber em 16 KB depende da poda emergencial, não de uma garantia estrutural.

---

## 8. Observações Técnicas e Pontos de Atenção

1. **URL base hardcoded e build externo ausente:** `m.server = "https://hypetvbr.com/"` está fixo em `components/MainScene.brs` (`init`), com comentário indicando injeção por um script `build.ts` ausente do repositório.
2. **Código-fonte não ofuscado, porém acoplado a servidor externo ausente:** Os arquivos `.brs`/`.xml` estão legíveis e comentados em inglês, mas referenciam arquivos de servidor e design ausentes (`server/roku.ts`, `server/rokulink.ts`, `server/rokusync.ts`, `server/filmcdn.ts`, `server/index.ts`, `src/lib/parental.ts`, `art.ts`, `prints/roku-*.png`). Toda regra atribuída ao servidor neste documento é **inferida** do contrato observado no cliente.
3. **Exposição de credenciais Xtream:** Usuário e senha da lista ficam salvos em texto puro na chave `lists` do `roRegistry`, trafegam em headers (`x-hypetv-*`) para o servidor HypeTv, compõem a URL direta de reprodução (frequentemente em `http://` sem TLS, conforme fallback `Connect.brs` / `Player.brs`) e vão dentro do query param `u` do relay `api/stream`.
4. **Segurança do PIN parental:** O hash SHA-256 usa prefixo estático conhecido (`"hypetv-roku-pin:"`), tornando um PIN de 4 dígitos (10.000 combinações) trivialmente reversível caso o registry seja lido; não existe mecanismo de redefinição sem reinstalar o app.
5. **Escopo do filtro parental local:** A regex `isAdultText` (`components/Parental.brs`) protege apenas o bloco local *Continuar assistindo*; a ocultação nas demais telas depende integralmente de o servidor respeitar o header `x-hypetv-parental: 1`.
6. **Colisão de namespace na `MainScene`:** Os 12 scripts importados em `components/MainScene.xml` dividem o mesmo dicionário `m` e o mesmo escopo global de funções. Qualquer função ou campo `m.*` adicionado com nome duplicado sobrescreve silenciosamente o anterior.
7. **Orçamento de 16 KB do `roRegistry`:** Embora `saveJson` em `components/Store.brs` agora verifique o retorno de `Write`/`Flush` e execute poda emergencial (`reclaimRegistrySpace`), cadastrar muitas listas simultâneas continua sujeito à cota física de 16 KB da Roku.
8. **Resolução e compatibilidade:** `manifest` trava `ui_resolutions=fhd` e os layouts em `MainScene.xml` e renderers usam coordenadas absolutas para 1920×1080 (o plano de vídeo ainda decodifica 4K/HDR normalmente). Não há suporte a Deep Linking nem `rsg_version`/`bs_const`.
9. **Retry automático de catálogo vs. autenticação:** Chamadas `GET` de catálogo (`home`, `section`, `titles`, `more`, `search`, `detail`) já executam até **2 retentativas automáticas** (`1,0 s` e `2,5 s` via `apiRetryTimer`) para erros transitórios (`status = 0` ou `>= 500`), enquanto falhas de autenticação de lista/conta exigem ação manual (`retryFailed` ou novo código). Para o roadmap completo de evolução, consulte [PLANO_MELHORIAS.md](PLANO_MELHORIAS.md).
10. **Empacotamento com `build.ps1` (Windows/PowerShell):** Na raiz do workspace, `.\build.ps1` (opcional: `-OutputPath <caminho>`) gera `hypetv.zip` contendo apenas `manifest`, `source/`, `components/`, `fonts/` e `images/` — excluindo `.md`, `.agents/`, `.git/`, `skills-lock.json` e o próprio script — com o `manifest` na raiz do pacote e separadores `/` nas entradas (esperados pelo Roku), usando uma pasta temporária de staging. Ao final o script valida o conteúdo do `.zip` (`manifest` na raiz, nenhuma entrada fora do canal), exibe a contagem de entradas e o **tamanho final em bytes**. O zip resultante vai direto ao Developer Application Installer da Roku para sideload.

---

## 9. Histórico de Alterações

| Data | Versão do App | Resumo |
|---|---|---|
| 2026-12-08 | `3.2.0` (`manifest`) | **Revisão de qualidade/perf/Clean Code sem mudança de negócio, layout ou contratos:** remoção de código morto (`kindName`, `isStandardXtreamList` em `Ui.brs`; ids `canvas`/`logo`/`spinner`/`seekTrack`/`playerSpinner` apenas resolvidos e nunca lidos) e de 6 imagens órfãs (`backdrop_fade_bottom.png`, `corners_panel.9.png`, `icon_pause.png`, `icon_phone.png`, `pause_big.png`, `ring_poster.9.png`; 35.090 B brutos — zip equivalente do HEAD 449.692 → 425.784 B); decomposição mecânica com helpers tipados por domínio (`ply*` em Player — `play`, `onVideoState`, `playerKey`, `attemptsFor`; `sec*` em Section — `selectSectionCategory`, `sectionKey`; `set*`/`setOnOffLabel` em Settings; `answerTryScheduleApiRetry`/`answerFillApi`/`msc*` em `MainScene`); centralização de paleta (`hypColor`/`hypFocusLabelColor` em `Ui.brs`) e de limites do registry (`strRegistryLimits`/`strRegistryWrite`/`strBuildProgressEntry`/`strPlayEnded` em `Store.brs`, com `saveJson` escapando escrita byte-idêntica via `m.regCache`); dirty-checks nos renderers (guardas de `uri`/texto/fonte por assinatura em `CardItem`/`CategoryCard`/`KeyItem`/`ListItem`/`SeasonItem`/`LiveEpgItem`, pôsteres em pool no `CategoryCard`, cache de sanitização EPG e `roDateTime` reutilizado no `LiveEpgItem`); novo `build.ps1` para o zip de sideload (106 entradas, `manifest` na raiz). Verificação estática completa aprovada (XML, 0 colisões, 0 mortos, 0 reservadas, escalas ≤ 1.0, `options` liberado) e auditoria do `roRegistry` registrada na §7 (pior caso formal ilimitado; 1 lista típica ≈ 14.942 B / 16.384 B, contido por `reclaimRegistrySpace`). |
| 2026-12-08 | `3.2.0` (`manifest`) | Correção da borda da pílula de temporada em `Detail` (`seasons` com `rowItemSize` `[[220,88]]` e `clippingRect`, deixando `6px` acima e abaixo do anel; `episodes` reposicionado em `layoutDetail()`); restauração do `backdropGroup` original (`[576,0]`, `1344×756`, `loadWidth/loadHeight` iguais, `hero_fade.png`) com exibição restrita ao hero do `Início`, fade-out em `rows` e manutenção em `Detail` — remoção de `backdropNext`, `backdropCrossfade` e `backdropDebounceTimer`; remoção do contador de canais no subtítulo de **Ao vivo** (`sectionCaptionText`) e garantia de que a pílula `Todos` use sempre a soma das categorias (`m.liveAllTotal`). |
