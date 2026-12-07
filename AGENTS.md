# AGENTS.md — Guia Operacional para Agentes de IA (HypeTv Roku TV)

Este documento define o contexto arquitetural, as convenções, as restrições críticas e o protocolo de manutenção para qualquer agente de IA que analise ou modifique este repositório.

> **Base da informação:** Análise estática completa de `manifest`, `source/main.brs` e `components/*` (versão **3.2.0** do aplicativo). Sempre distinga o que é **Confirmado (código)** do que é **Inferido (comentário/uso de campos)**. Consulte também [README.md](README.md).

---

## 1. Stack e Modelo de Execução (Roku BrightScript + SceneGraph)

- **Plataforma e resolução:** Roku OS (BrightScript + SceneGraph XML), travado em `ui_resolutions=fhd` (`1920×1080`) em `manifest`. Não utiliza bibliotecas externas (`sg_component_libs`), constantes de build (`bs_const`) nem `Roku_Ads`.
- **Isolamento de threads (regra estrita do Roku OS):**
  - **Main/App Thread (`source/main.brs`):** Apenas instancia `roSGScreen`, cria `MainScene`, observa `exitApp` e executa `wait(0, port)`. Não contém lógica de negócio.
  - **Render Thread (`components/MainScene.xml` + 11 scripts `.brs` + 5 item renderers):** Responsável por UI, eventos de controle remoto (`onKeyEvent`), estado `m.*`, persistência local (`roRegistrySection`) e controle do nó `Video`. **É proibido** executar chamadas de rede bloqueantes, loops de espera (`wait()`) ou instanciar `roUrlTransfer` nesta thread (motivo pelo qual `esc()` em `components/Ui.brs` faz *percent-encoding* manualmente).
  - **Task Thread (`components/JsonTask.xml` / `components/JsonTask.brs`):** Única thread autorizada a fazer requisições HTTP/HTTPS via `roUrlTransfer` (`AsyncGetToString` / `AsyncPostFromString` com `wait(timeout * 1000, port)`).
- **Comunicação entre threads e componentes:**
  - Requisições disparam um novo nó `JsonTask` via `ask()` (`components/MainScene.brs`), passando `url`, `method`, `body`, `headers`, `timeout` e `tag`, e retornando dados via campo `<field id="done" type="boolean" alwaysNotify="true" />` observado por `onAnswer`.
  - Dados de listas e grades são sempre construídos como `ContentNode` com campos customizados via `addFields(...)`.
- **Escopo único na `MainScene`:** Todos os 11 scripts listados em `components/MainScene.xml` executam no mesmo contexto `m` e compartilham o mesmo namespace global de funções.

---

## 2. Mapa de Impacto por Camada

| Arquivo | Responsabilidade / Quando Editar |
|---|---|
| `manifest` | Metadados do canal (`title`, `subtitle`, versão), ícones, splash screen e `ui_resolutions`. |
| `source/main.brs` | Ponto de entrada (`Main`), criação da `roSGScreen`, loop de `roMessagePort` e encerramento via `exitApp`. |
| `components/MainScene.xml` | Declaração visual de todas as páginas (`connect`, `devcode`, `listsPage`, `parentalPage`, `home`, `section`, `search`, `detail`), overlays (`topBar`, `rail`, `backdropGroup`, `loading`, `status`, `player`), timers, animações (`slide`, `spin`) e inclusão de `<script>`s. |
| `components/MainScene.brs` | Inicialização (`init`), `m.server`, despachante de rede (`ask`, `askApi`, `onAnswer`, `failed`, `retryFailed`), controle de páginas (`showPage`, `restorePage`), menu lateral (`buildRail`, `paintRail`, `railKey`), foco (`focusZone`, `lift`) e roteamento de teclas (`onKeyEvent`, `goBack`). |
| `components/JsonTask.xml` / `components/JsonTask.brs` | Transporte HTTP/HTTPS (`roUrlTransfer`), certificados `common:/certs/ca-bundle.crt`, timeout e `ParseJson`. |
| `components/Store.brs` | Persistência em `roRegistrySection("HypeTv")`, gestão de listas (`addLists`, `removeList`, `useList`), geração de `listHeaders`, `pinHash` e registro de progresso (`rememberPlay`). |
| `components/Connect.brs` | Tela *Conecte sua lista* (QR/código + long-poll), *Digitar na TV* (`StandardKeyboardDialog`), *Código de desenvolvedor* (`api/dev`) e tela *Suas listas* (`listsKey`). |
| `components/Account.brs` | Sessão da conta HypeTv (`signIn`, `signOut`, `accountGone`), listas dev da conta e merge de progresso (`syncDown`, `syncUp`, `mergeAccount`). |
| `components/Parental.brs` | Fluxo de criação/validação de PIN de 4 dígitos, toggle do controle parental e filtragem local (`visibleProgress`, `isAdultText`). |
| `components/Home.brs` | Tela *Início*: `hero`, fileira local *Continuar assistindo* (`addContinue`, `resume`) e fileiras do servidor (`buildRows`). |
| `components/Section.brs` | Seções *Filmes*, *Séries*, *Ao vivo* (mosaico + paginação com `de`) e tela *Busca* (teclado virtual + debounce `typing`). |
| `components/Detail.brs` | Página de detalhes de filme/série, temporadas, episódios, cálculo de `nextEp` e `m.autoPlay`. |
| `components/Player.brs` | Reprodução via `Video`, resolução de URLs (`attemptsFor`: direto vs `api/stream` / `?via=vps`), timeouts, retries, seek, zapping, overlay customizado e `reportFailure` (`api/report`). |
| `components/Ui.brs` | Helpers de UI (`makeButton`, `makeButtons`, `paintButtons`, `moveAlong`, `makeFacts`, `accentTitle`, `confirm`) e helpers defensivos de JSON/URL (`text`, `isTrue`, `arrayOf`, `firstOf`, `score`, `picture`, `esc`, `clockOf`, `leftOf`). |
| `components/Fonts.brs` | Fábrica de nós `Font` (`brandFont`) apontando para `pkg:/fonts/*.ttf`. |
| `components/CardItem.xml` / `.brs` | Renderer de cards (`poster`, `rank`, `wide`, `channel`). |
| `components/CategoryCard.xml` / `.brs` | Renderer de card de categoria com leque de até 3 pôsteres. |
| `components/KeyItem.xml` / `.brs` | Renderer de tecla para `pad`, `pinPad` e `keys`. |
| `components/ListItem.xml` / `.brs` | Renderer de item da lista salva em `listGrid`. |
| `components/SeasonItem.xml` / `.brs` | Renderer de pílula de temporada em `seasons`. |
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
- **Estado compartilhado:** Variáveis de estado da cena vivem em `m.*` (ex.: `m.zone`, `m.page`, `m.pageId`, `m.seq`, `m.stack`, `m.lists`, `m.listIndex`, `m.parental`, `m.account`). Evite nomes genéricos ao criar novos campos em `m` para não colidir entre os 11 scripts.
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
   - Não renomeie a seção `"HypeTv"` nem as chaves `lists`, `current`, `parental`, `account`, `p<listKey>`, `e<listKey>`.
   - **Não altere** a fórmula de `listKey` (primeiros 10 chars hex de MD5 de `servidor + Chr(10) + usuario`) nem o prefixo de `pinHash` (`"hypetv-roku-pin:" + pin`): alterá-los invalida o histórico e o PIN de dispositivos em produção.
   - Respeite o orçamento de **16 KB** do `roRegistry` da Roku e os limites de poda (**14** itens em `m.progress`, **160** em `m.episodeMarks`, título truncado em **70** chars no registro e **300** no `syncUp`).
2. **Contratos HTTP e Headers (`components/Store.brs`, `components/Account.brs`, `components/Player.brs`):**
   - Preserve os nomes exatos dos headers: `x-hypetv-servidor`, `x-hypetv-usuario`, `x-hypetv-senha`, `x-hypetv-parental` (`"1"`) e `authorization: Bearer <token>`.
   - Mantenha `esc()` nos valores de `x-hypetv-*` em `listHeaders`.
   - Preserve os caminhos de API (`api/roku/codigo`, `api/roku/qr.png`, `api/roku/lista/*`, `api/dev`, `api/conta/*`, `api/roku/conta`, `api/stream`, `api/report`) e a construção de URL direta Xtream (`<base>/<movie|series|live>/<usuario>/<senha>/<id>.<ext>`).
3. **Semântica de `m.seq` e tags:** Não remova o incremento de `m.seq` em trocas de página/grupo/busca nem a verificação em `onAnswer`, evitando race conditions visuais. (Se corrigir o caso de `what = "more"` em `Section.brs`/`MainScene.brs`, preserve a paginação contínua.)
4. **Foco e Controle Remoto (`components/MainScene.brs`, `components/Parental.brs`):**
   - Nunca dê foco à `Scene` (`m.top.setFocus(true)`); zonas sem lista/grade devem focar `m.remote` via `focusZone()` para evitar que `RowList`/`MarkupGrid` capturem setas por baixo do menu ou overlay.
   - Mantenha o bloqueio de **400 ms** em `parentalKey` (`m.pinClosed.TotalMilliseconds() < 400`) ao fechar o teclado de PIN.
   - Mantenha a observação de `exitApp` em `source/main.brs` para saída limpa pela tela de confirmação.
5. **Segurança e Privacidade nos Logs/Reports (`components/Player.brs`):**
   - Nunca logue ou envie `usuario`/`senha` em texto claro para `api/report` — mantenha e utilize `scrub()`.
6. **Limites e Temporizações Críticas:**
   - Busca: mínimo 2 caracteres, debounce `0.6s` (`typing`).
   - Player: timeout de início `25s` (`startTimer`), `PlayStart = start - 3` (quando `start > 10`), seek `±10s`/`±60s` aplicado após `0.7s` (`seekTimer`) até `duration - 5`, salvamento periódico a cada `15s` (`saveTimer`), conclusão em `>= 95%` da duração ou `< 90s` restantes, registro em `Continuar assistindo` somente após `>= 20s` assistidos.
7. **`manifest`:** Não remova `ui_resolutions=fhd` sem adaptar todas as coordenadas fixas (`1920×1080`) de `MainScene.xml` e dos renderers.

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
   - **Catálogo e Busca:** navegar no `Início`, abrir categorias, testar paginação (`de=...`) e busca com debounce.
   - **Player:** testar filme (`mp4`/`mkv`), série (retomada, *"A seguir"* e avanço automático), canal ao vivo (HLS, zapping `▲`/`▼`), timeout de `25s`, fallback para `api/stream` e tela de erro.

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
