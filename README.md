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

O pacote extraído possui **105 arquivos** distribuídos na raiz e em 4 pastas:

```text
hypetv/
├── manifest                  # Metadados do canal Roku (1 arquivo)
├── source/                   # Ponto de entrada BrightScript (1 arquivo)
│   └── main.brs              # Main(), loop roMessagePort e encerramento
├── components/               # Cena única, lógica de páginas, Tasks e renderers (24 arquivos: 17 .brs, 7 .xml)
│   ├── MainScene.xml         # Árvore visual completa (1920×1080), animações, timers e inclusão dos scripts
│   ├── MainScene.brs         # Inicialização, fila de rede (ask/askApi/onAnswer), menu lateral, foco e onKeyEvent
│   ├── JsonTask.xml / .brs   # Task thread HTTP/HTTPS assíncrona (roUrlTransfer)
│   ├── Store.brs             # Persistência local (roRegistrySection "HypeTv"), progresso e headers de lista
│   ├── Connect.brs           # Pareamento QR/código, digitação na TV, código dev e tela Suas listas
│   ├── Account.brs           # Login/logout da conta HypeTv e sincronização bidirecional de progresso
│   ├── Parental.brs          # Controle parental por PIN (SHA-256), filtro local e header servidor
│   ├── Home.brs              # Tela Início (hero, Continuar assistindo e fileiras do servidor)
│   ├── Section.brs           # Seções Filmes/Séries/Ao vivo (mosaico + paginação) e tela Busca
│   ├── Detail.brs            # Página de detalhes (filme/série, temporadas, episódios e autoplay)
│   ├── Player.brs            # Reprodutor (Video), fallback direto→relay, seek, zapping e report de erros
│   ├── Ui.brs                # Botões, metadados (makeFacts), diálogos de sistema e helpers JSON/URL
│   ├── Fonts.brs             # Carregamento de fontes da marca (brandFont)
│   ├── CardItem.xml / .brs   # Renderer de cards (modos poster, rank, wide e channel)
│   ├── CategoryCard.xml/.brs # Renderer de card de categoria com leque de até 3 pôsteres
│   ├── KeyItem.xml / .brs    # Renderer de tecla para teclados numéricos (dev/PIN) e alfanumérico (busca)
│   ├── ListItem.xml / .brs   # Renderer de item da lista salva em Suas listas
│   └── SeasonItem.xml / .brs # Renderer de pílula de temporada na página de detalhes
├── fonts/                    # Tipografia e licenças (7 arquivos: 4 .ttf + 3 OFL-*.txt)
│   ├── InstrumentSans-Regular.ttf
│   ├── InstrumentSans-SemiBold.ttf
│   ├── InstrumentSerif-Italic.ttf
│   ├── FragmentMono-Regular.ttf
│   └── OFL-*.txt
└── images/                   # Assets gráficos, 9-patches (.9.png), ícones, splash e rankings (72 arquivos)
```

---

## 4. Arquitetura e Fluxo de Execução

### 4.1 Ciclo de Vida e Inicialização (`source/main.brs` e `components/MainScene.brs`)

1. **Entrada (`source/main.brs` → `Main`):** Cria `roSGScreen`, associa um `roMessagePort`, instancia `MainScene`, exibe a tela (`screen.show()`) e observa o campo booleano `exitApp`. O loop principal bloqueia em `wait(0, port)` até receber `roSGScreenEvent` com `isScreenClosed()` ou `roSGNodeEvent` no campo `exitApp` (disparado por `onExitChosen` em `components/MainScene.brs` após confirmação no diálogo *"Sair do HypeTv?"*).
2. **Inicialização da cena (`components/MainScene.brs` → `init`):**
   - Define `m.server = "https://hypetvbr.com/"` (comentário indica substituição por `build.ts`).
   - Resolve todos os nós principais por `findNode`, configura o fundo `0x0A0A0FFF` e aplica a paleta escura aos diálogos de sistema via `RSGPalette` (`darkDialogs`).
   - Carrega estado persistido: `loadStore()` (`components/Store.brs`) e `loadAccountSession()` (`components/Account.brs`).
   - Inicializa os módulos de página (`setupConnect`, `setupHome`, `setupSection`, `setupDetail`, `setupPlayer`, `setupParental`), constrói o menu lateral (`buildRail`) e inicia o relógio (`clockTimer` a cada 20 s → `tick`).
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
    I --> J["Navegacao via Menu Lateral (rail): Inicio, Busca, Filmes, Series, Ao vivo*, Parental, Suas listas"]
    J --> K["openDetail() (empilha m.stack) ou playChannel()"]
    K --> L["Player.play() (overlay Video)"]
    J -- "Back no Inicio/rail -> Sair" --> M["scene.exitApp = true -> encerra Main()"]
```

### 4.2 Arquitetura SceneGraph e Escopo Único

- **Cena monolítica (`components/MainScene.xml`):** Existe apenas uma `Scene`. Ela importa **11 arquivos `.brs`** diretamente no escopo da `MainScene` (`MainScene.brs`, `Fonts.brs`, `Ui.brs`, `Store.brs`, `Connect.brs`, `Home.brs`, `Section.brs`, `Detail.brs`, `Player.brs`, `Parental.brs`, `Account.brs`). Consequentemente, todos compartilham a variável de estado `m` e o mesmo namespace global de funções.
- **Telas como `Group`s:** As páginas ficam dentro de `<Group id="pages">` e têm sua visibilidade alternada por `showPage(name)` (`components/MainScene.brs`): `connect`, `devcode`, `listsPage` (`name = "lists"`), `parentalPage` (`name = "parental"`), `home`, `section`, `search` e `detail`.
- **Camadas sobrepostas em `MainScene.xml`:**
  - `backdropGroup`: Imagem de destaque nos dois terços direitos (`[576,0]`, `1344×756`) com gradiente `pkg:/images/hero_fade.png`, visível em `home` e `detail`.
  - `topBar`: Logo, relógio (`clock`) e pílula com o nome da lista ativa (`listChip`), ocultos em `connect` e `devcode`.
  - `rail`: Menu lateral retrátil à esquerda (ícones quando fechado; painel `menu_panel.png` com rótulos e escurecimento da página para `opacity = 0.38` via `paintDim` quando `m.zone = "rail"`). O item *Ao vivo* só é inserido se `m.live = true` (sinalizado pela resposta de `inicio`).
  - `loading` / `status`: Spinner animado (`spin`) e label central para mensagens de estado e erro.
  - `player`: Grupo de tela cheia (`Video` com `enableUI="false"`, `overlay` customizado, `buffering` e `playerError`).
- **Timers e animações declarados em `components/MainScene.xml`:**
  - `slide` (`0.24s` `outCubic`): Desliza `homeBody` ou `detailBody` verticalmente (`lift()` em `components/MainScene.brs`) ao navegar para `rows`, `seasons` ou `episodes`.
  - `spin` (`0.9s` loop linear): Gira `spinner` e `playerSpinner`.
  - `clockTimer` (`20s`, repetitivo): Atualiza hora local (`tick`).
  - `typing` (`0.6s`, único): Debounce da busca (`runSearch` em `components/Section.brs`).
  - `retry` (`4s`, único): Retentativa automática de código/polling na tela `connect` (`onRetry` → `connectRetry`).
  - `overlayTimer` (`4s`, único): Oculta automaticamente o overlay do player quando em reprodução (`hideOverlay`).
  - `seekTimer` (`0.7s`, único): Acumula saltos de seek antes de aplicar `m.video.seek` (`applySeek`).
  - `saveTimer` (`15s`, repetitivo): Salva posição de reprodução periodicamente (`savePosition`).
  - `startTimer` (`25s`, único): Timeout de início de reprodução de cada tentativa (`onStartTimeout`).

### 4.3 Componentes Reutilizáveis (Item Renderers) e `ContentNode`

Todos os renderers estendem `Group`, incluem `Fonts.brs`, desativam o feedback nativo das grades (`drawFocusFeedback="false"`) e desenham seu próprio anel de foco quando `itemHasFocus` / `focusPercent > 0.5` e o container pai (`gridHasFocus` ou `rowListHasFocus` + `rowHasFocus`) está focado:

| Componente | Onde é usado | Modos / Campos extras em `ContentNode` | Comportamento |
|---|---|---|---|
| `CardItem` (`components/CardItem.xml` / `.brs`) | `rows` (Início), `titles` (Seção), `results` (Busca), `episodes` (Detalhe) | `mode` (`poster`, `rank`, `wide`, `channel`), `itemId`, `kind`, `ext`, `score`, `meta`, `rank`, `progress`, `pk`, `si`, `ei` | `poster` (2:3); `rank` exibe `rank_1..10.png` atrás da borda esquerda; `wide` (16:9) exibe barra de progresso; `channel` usa `scaleToFit` para logo de canal |
| `CategoryCard` (`components/CategoryCard.xml` / `.brs`) | `mosaic` (Filmes/Séries/Ao vivo) | `title`, `ShortDescriptionLine1` (contagem), `groupId`, `posters` (até 3 URIs) | Exibe até 3 pôsteres em leque com escurecimento progressivo (`0xFFFFFFFF`, `0xB8B8BCFF`, `0x76767CFF`) |
| `KeyItem` (`components/KeyItem.xml` / `.brs`) | `pad` (Código dev), `pinPad` (PIN), `keys` (Busca) | `title`, `key`, `icon`, `white` (fundo branco para confirmar), `size` | Renderiza teclas alfanuméricas, numéricas ou de ação (`erase`, `check`) |
| `ListItem` (`components/ListItem.xml` / `.brs`) | `listGrid` (Suas listas) | `title`, `description`, `current` (booleano), `icon` | Mostra nome da lista, host/usuário (ou `"Lista de desenvolvedor"`) e badge `"Em uso"` |
| `SeasonItem` (`components/SeasonItem.xml` / `.brs`) | `seasons` (Detalhe de série) | `title`, `current` (booleano) | Pílula branca quando selecionada (`pill_sm.9.png`), translúcida caso contrário (`pill_glass_sm.9.png`) |

### 4.4 Comunicação Assíncrona (Render Thread vs Task Thread)

- **Confirmado (código):** Toda comunicação HTTP/HTTPS ocorre em `components/JsonTask.xml` / `components/JsonTask.brs` (nó `Task` executando `askServer()` em thread separada). Cada chamada em `components/MainScene.brs` → `ask(what, url, opts)` cria um novo `JsonTask`, atribui `tag = what + ":" + m.seq.ToStr()`, observa `done` em `onAnswer` e armazena a referência em `m.tasks[tag]` até a conclusão.
- **Descarte de respostas obsoletas (`onAnswer` em `components/MainScene.brs`):**
  - Requisições com prefixo `acct-` (`components/Account.brs` → `askAccount`) são sempre entregues a `onAccountAnswer`, independentemente de mudança de tela.
  - Todas as outras respostas são descartadas se `Val(parts[1]) <> m.seq`, **exceto** `what = "more"` (paginação infinita de categoria).
  - `m.seq` é incrementado em `showPage`, `restorePage`, `openGroup`, `backToMosaic` e `runSearch`.

### 4.5 Navegação, Gerenciamento de Foco e Controle Remoto

- **Controle centralizado por `m.zone` (`components/MainScene.brs` → `focusZone`):**
  - Quando o foco vai para uma lista/grade (`rows`, `mosaic`, `titles`, `keys`, `results`, `seasons`, `episodes`, `pad`, `listGrid`, `pinPad`), `focusZone` chama `node.setFocus(true)`.
  - Quando o foco vai para botões customizados, menu lateral ou player (`rail`, `hero`, `connectButtons`, `listButtons`, `parentalButtons`, `keyActions`, `detailButtons`, `video`), `focusZone` atribui o foco ao nó vazio `<Group id="remote" />` — o comentário em `MainScene.xml` e `MainScene.brs` explica que dar foco à própria `Scene` permitiria que listas abaixo dela continuassem capturando eventos direcionais.
- **Roteamento de teclas (`components/MainScene.brs` → `onKeyEvent`):**
  1. Ignora eventos com `press = false`.
  2. Se `m.zone = "video"` → delega tudo para `playerKey(key)` (`components/Player.brs`).
  3. Se `key = "back"` → executa `goBack()`.
  4. Se `m.zone = "rail"` → executa `railKey(key)`.
  5. Se `key = "OK"` e `m.failedAsk <> invalid` → executa `retryFailed()`.
  6. Roteia pela página atual (`m.page`): `connectKey`, `devKey`, `listsKey`, `parentalKey`, `homeKey`, `sectionKey`, `searchKey`, `detailKey`.
- **Fluxo do botão `Back` (`goBack` em `components/MainScene.brs`):**
  - `connect`: se `m.connectBack = true`, cancela polling (`stopConnect`) e reabre a lista atual (`openList`); caso contrário (1º acesso sem lista), retorna `false` para encerrar o app.
  - `devcode` → retorna para `showConnect(m.connectBack)`.
  - `parental` com teclado de PIN aberto (`m.pinStep <> ""`) → fecha o PIN (`leavePin`).
  - `detail` com histórico em `m.stack` → desempilha e restaura página/zona anterior (`restorePage`).
  - `section` exibindo grade de títulos (`m.titles.visible`) → volta ao mosaico de categorias (`backToMosaic`).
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
  - Na tela *Suas listas* (`listsKey` em `components/Connect.brs`), `OK` ativa a lista e recarrega o app; a tecla `*` (`options`) solicita confirmação e remove a lista junto com suas chaves de progresso (`p<listKey>` e `e<listKey>`). Se não restarem listas, redireciona para `showConnect(false)`.
  - Listas cujo `servidor` contém `/api/x/k/` são exibidas com descrição `"Lista de desenvolvedor"` (`fillListGrid`).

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
- **Filtragem dupla:**
  1. **No servidor (Inferido por comentário):** Quando `m.parental.on = true`, `listHeaders` (`components/Store.brs`) envia o header `x-hypetv-parental: 1` em todas as chamadas `api/roku/lista/...`. Alterar o estado invalida `m.homeData` (`saveParental`) para forçar recarregamento do `Início`.
  2. **Local (`visibleProgress`, `isAdultText`):** Filtra a lista `Continuar assistindo` na Roku usando a regex case-insensitive `\b(adult[oa]?s?|xxx|porn\w*|er[oó]tic[oa]?s?|hentai|playboy)\b|\+ ?18\b|\b18 ?\+` sobre `p.title`.

### 5.4 Catálogo, Seções e Busca (`components/Home.brs`, `components/Section.brs`)
- **Início (`components/Home.brs`):**
  - Exibe `hero` (botão primário `Assistir` ou `Continuar` se houver progresso local + botão `Detalhes`), seguido pela fileira local `Continuar assistindo` (se houver itens visíveis) e pelas fileiras do servidor (`data.rows`).
  - Fileiras com `ranked = true` usam `CardItem` no modo `rank` (números `rank_1.png`..`rank_10.png`, largura `378×396`); demais usam `poster` (`212×396`) ou `channel` quando `kind = "live"`.
  - Se `hero` for `movie`, `Assistir`/`Continuar` inicia reprodução direta; se for `series`, abre a página de detalhes com `m.autoPlay = { first: true }` (`pressHero`).
  - O campo booleano `data.live` controla dinamicamente a presença do item **Ao vivo** no menu lateral (`fillHome`).
- **Seções Filmes / Séries / Ao vivo (`components/Section.brs`):**
  - Carrega mosaico de categorias (`secao?kind=<movie|series|live>`). A legenda exibe contagem formatada com separador de milhar por ponto (ex.: `18.240 filmes`) e distingue `"categorias"` (VOD) de `"pastas"` (`live`).
  - Ao abrir uma categoria (`openGroup`), carrega a primeira página (`titulos?kind=...&grupo=...`). Para `live`, usa grade de 4 colunas (`384×294`, modo `channel`); para `movie`/`series`, 7 colunas (`212×396`, modo `poster`).
  - **Paginação automática (`onTitleFocused`):** Dispara `ask("more", ...&de=<s.loaded>)` quando `m.titles.itemFocused >= s.loaded - 21` e `s.loaded < s.total`.
  - Selecionar item `live` abre diretamente o player com zapping; `movie` ou `series` abre a página de detalhes (`openItem`).
- **Busca (`components/Section.brs`):**
  - Teclado em tela de 6×6 com `A–Z` e `1–9, 0` (convertidos para minúsculas ao digitar) mais botões `Espaço` e `Apagar`.
  - Debounce de **0,6 s** (`m.typing` → `runSearch`). Exige pelo menos **2 caracteres** (`Len(q) < 2` limpa resultados).

### 5.5 Detalhes de Título e Séries (`components/Detail.brs`)
- Filmes exibem metadados, elenco/direção (`Elenco: ... · Direção: ...`) e botões `Assistir` ou `Continuar` + `Do começo` (se houver entrada `m<id>` em `m.progress`).
- Séries carregam temporadas em `seasons` e episódios em `episodes` (`showSeason`). O botão principal aponta para o episódio em andamento em `Continuar assistindo` (`s<id>`) ou para o primeiro episódio disponível (`firstEpisode`), exibindo rótulo `Assistir T<x> E<y>` / `Continuar T<x> E<y>`.
- Na grade de episódios, um episódio com marca `mark[0] >= mark[1] * 0.95` recebe texto `"Visto"` e barra cheia (`progress = 1`); caso contrário exibe o tempo restante (`"faltam X min"` / `"faltam Xh YYmin"` via `leftOf` em `components/Ui.brs`).
- Ao tocar um episódio (`playEpisode`), já calcula e anexa `item.nextEp` (próximo episódio da mesma temporada ou primeiro da temporada seguinte via `nextEpisode`).

### 5.6 Reprodução de Mídia (`components/Player.brs`)
- **Formatos suportados (`formatOf`):** `m3u8` → `hls`; `mkv` → `mkv`; `mp4`, `m4v`, `mov` ou vazio `""` → `mp4`. Qualquer outra extensão retorna `""` e exibe erro imediato ao usuário sem tentar reproduzir. Canais `live` sempre forçam `ext = "m3u8"` (`hls`).
- **Estratégia de fallback (`attemptsFor`):**
  1. **Tentativa 1 (`direto`):** `<servidor>/<movie|series|live>/<usuario>/<senha>/<id>.<ext>`.
  2. **Tentativa 2 (`servidor`):**
     - Se lista comum: `https://hypetvbr.com/api/stream?u=<esc(direto)>` (com `&live=1` se `kind = "live"`).
     - Se lista de desenvolvedor (`servidor` contém `/api/x/`) e **não** for `live`: `<direto>?via=vps`. (Listas dev `live` possuem apenas 1 tentativa.)
- **Resiliência e recuperação (`onStartTimeout`, `onVideoState`, `failedAttempt`):**
  - Cada tentativa tem **25 s** (`m.startTimer`) para atingir o estado `"playing"`. Se estourar o timeout sem iniciar, para o vídeo, registra falha e avança para a próxima tentativa.
  - Se ocorrer erro após o início (`m.started = true`), tenta **1 vez** (`m.retriedMid`) reabrir a mesma tentativa a partir de `m.lastPosition`.
  - Se um canal `live` emitir `state = "finished"`: antes de iniciar conta como falha de tentativa; depois de iniciado, reabre **1 vez** (`m.retriedMid`) e, se cair de novo, exibe erro.
  - Retomada (`startAttempt`): se `start > 10` (e não for `live`), define `PlayStart = Int(start) - 3` (recua 3 segundos).
- **Controles e HUD (`playerKey`, `seekBy`, `zap`):**
  - `OK` / `play`: pausa/retoma (ou inicia próximo episódio se o botão *"A seguir"* estiver focado).
  - `left` / `replay`: `-10 s`; `right`: `+10 s`; `rewind`: `-60 s`; `fastforward`: `+60 s`. Saltos acumulam e são aplicados após **0,7 s** (`seekTimer`), limitados entre `0` e `duration - 5`.
  - Em `live`, `up` / `down` alternam ciclicamente entre os canais irmãos (`m.zapList`, capturada da fileira ou grade de origem; também funciona na tela de erro).
  - Em VOD com `nextEp`, `down` foca a pílula *"A seguir"* e ao término natural (`state = "finished"`) reproduz o próximo episódio automaticamente.
- **Mapeamento de erros e telemetria (`explain`, `scrub`, `reportFailure`):**
  - Traduz erros que contenham `404`, `403`/`401`/`458` (conta vencida ou limite de telas) e `codec`/`unsupported`/`decod`.
  - Antes de enviar a falha para `POST api/report`, `scrub()` substitui `usuario` e `senha` (quando tiverem mais de 2 caracteres) por `"-"` nas mensagens de tentativa, enviando também `ua: "Roku " + di.GetModel()`.

### 5.7 Progresso e "Continuar Assistindo" (`components/Store.brs` → `rememberPlay`)
- Canais `live` nunca são gravados; posições inválidas ou `d <= 0` são ignoradas.
- **Critério de conclusão:** `ended = (t >= d * 0.95) or (d - t < 90)`.
- Para `series`, sempre atualiza `m.episodeMarks[item.id]` com `[d, d, nowSeconds()]` (se concluído) ou `[t, d, nowSeconds()]`, limitando o mapa a **160 episódios**.
- A chave em `m.progress` é `"m" + id` (filme) ou `"s" + sid` (série).
- **Inclusão em `Continuar assistindo`:**
  - Se `not ended` e `t >= 20`, insere no topo com `title` truncado em 70 caracteres.
  - Se `ended` e for `series` com `item.nextEp <> invalid`, insere no topo apontando para o próximo episódio com `t = 0, d = 0` (exibido como `"Próximo episódio"` em `addContinue` de `components/Home.brs`).
  - Se `ended` em filme ou último episódio da série, o item sai de `Continuar assistindo`.
- Lista limitada a **14 entradas**, salva a cada **15 s** durante a reprodução (`saveTimer`), ao sair do player (`closePlayer`) e ao finalizar (`onVideoState`). Em seguida chama `syncUp()`.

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
| `HypeTv` | `p<listKey>` | Array JSON (máx. 14 itens): `[{ k, kind, id, sid, title, ep, season, episode, ext, img, t, d, at }]`, onde `k` é `"m<id>"` ou `"s<sid>"` | `components/Store.brs` (`loadProgress`, `saveProgress`, `rememberPlay`), `components/Account.brs` (`mergeAccount`); apagada em `removeList` |
| `HypeTv` | `e<listKey>` | Objeto JSON (máx. 160 entradas): `{ "<episodeId>": [t, d, at] }` | `components/Store.brs` (`loadProgress`, `saveProgress`, `rememberPlay`), `components/Account.brs` (`mergeAccount`); apagada em `removeList` |

- **Cálculo de `<listKey>` (`components/Store.brs` → `listKey`):** Primeiros 10 caracteres hexadecimais do hash MD5 da string `servidor + Chr(10) + usuario` (`"none"` se não houver lista).

---

## 8. Observações Técnicas e Pontos de Atenção

1. **URL base hardcoded e build externo ausente:** `m.server = "https://hypetvbr.com/"` está fixo em `components/MainScene.brs` (`init`), com comentário indicando injeção por um script `build.ts` ausente do repositório.
2. **Código-fonte não ofuscado, porém acoplado a servidor externo ausente:** Os arquivos `.brs`/`.xml` estão legíveis e comentados em inglês, mas referenciam arquivos de servidor e design ausentes (`server/roku.ts`, `server/rokulink.ts`, `server/rokusync.ts`, `server/filmcdn.ts`, `server/index.ts`, `src/lib/parental.ts`, `art.ts`, `prints/roku-*.png`). Toda regra atribuída ao servidor neste documento é **inferida** do contrato observado no cliente.
3. **Exposição de credenciais Xtream:** Usuário e senha da lista ficam salvos em texto puro na chave `lists` do `roRegistry`, trafegam em headers (`x-hypetv-*`) para o servidor HypeTv, compõem a URL direta de reprodução (frequentemente em `http://` sem TLS, conforme fallback `Connect.brs` / `Player.brs`) e vão dentro do query param `u` do relay `api/stream`.
4. **Segurança do PIN parental:** O hash SHA-256 usa prefixo estático conhecido (`"hypetv-roku-pin:"`), tornando um PIN de 4 dígitos (10.000 combinações) trivialmente reversível caso o registry seja lido; não existe mecanismo de redefinição sem reinstalar o app.
5. **Escopo do filtro parental local:** A regex `isAdultText` (`components/Parental.brs`) protege apenas o bloco local *Continuar assistindo*; a ocultação nas demais telas depende integralmente de o servidor respeitar o header `x-hypetv-parental: 1`.
6. **Colisão de namespace na `MainScene`:** Os 11 scripts importados em `components/MainScene.xml` dividem o mesmo dicionário `m` e o mesmo escopo global de funções. Qualquer função ou campo `m.*` adicionado com nome duplicado sobrescreve silenciosamente o anterior.
7. **Risco na paginação de categorias (`more`):** Em `components/MainScene.brs` (`onAnswer`), respostas com `what = "more"` ignoram a verificação `Val(parts[1]) <> m.seq`, podendo injetar itens da categoria anterior caso o usuário troque de grupo durante uma requisição lenta. Além disso, `onTitleFocused` (`components/Section.brs`) define `m.lastAsk = invalid` e `s.loading = true` antes de chamar `ask("more", ...)`; se a requisição falhar, `failed()` salva `m.failedAsk = invalid` (exibindo *"Aperte OK para tentar de novo."* sem efeito) e `s.loading` permanece `true`, travando o carregamento das páginas seguintes.
8. **Poda arbitrária de `episodeMarks`:** Em `components/Store.brs` (`rememberPlay`), quando `m.episodeMarks.Count() > 160`, o laço `for each k in m.episodeMarks` apaga a **primeira chave retornada na iteração do AssociativeArray** e sai com `exit for`, não removendo necessariamente o episódio assistido há mais tempo.
9. **Limite de 16 KB do `roRegistry`:** Conforme documentado no cabeçalho de `components/Store.brs`, a Roku impõe limite de 16 KB ao registro do aplicativo. `saveJson` não verifica o retorno booleano de `r.Write()` / `r.Flush()`; cadastrar muitas listas com até 14 itens em `p<listKey>` e 160 marcas em `e<listKey>` pode exceder a cota e causar perda silenciosa de gravação.
10. **Resolução e compatibilidade:** `manifest` trava `ui_resolutions=fhd` e os layouts em `MainScene.xml` e renderers usam coordenadas absolutas para 1920×1080. Não há suporte a Deep Linking nem `rsg_version`/`bs_const`.
11. **Ausência de retry/backoff genérico:** Apenas o pareamento na tela `connect` possui retentativa automática (`retry` timer de 4 s). Demais falhas de API exigem que o usuário pressione `OK` manualmente (`retryFailed`).
