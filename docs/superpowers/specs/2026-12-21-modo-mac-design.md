# Modo Mac no Hyprland + Quickshell — spec e plano

## Context

O usuário quer um "modo Mac" ligável no rice atual: janelas livres (sem tiling), barra de título com semáforo, dock, minimizar, encaixe estilo Windows e as animações do Mac. A meta é "fazer jus ao Mac". O plugin `hyprbars` foi descartado por escolha dele: tudo é desenhado pelo Quickshell.

Um protótipo descartável (`~/projetos/mac-mode-proto`) validou as partes arriscadas, com testes do usuário a cada rodada. Este plano leva aquilo para o rice real, em todas as janelas, workspaces e nos dois monitores.

**Pronto quando:** um atalho ou botão liga e desliga o modo; ligado, tudo do protótipo funciona com apps reais; desligado, o tiling volta como era; e nenhuma falha do Quickshell deixa uma janela invisível.

## Decisões

| Tema | Decisão | Origem |
|---|---|---|
| Barra de título | Quickshell, sem plugin; segue o tema (kitty, wallpaper, claro/escuro) | usuário |
| Botões | Cada um acende sozinho; símbolos são formas centralizadas | usuário |
| Movimento | Janela e barrinha como uma peça só, sem atraso entre elas | usuário |
| Encaixe | Topo maximiza; laterais dividem ao meio; prévia atrás da janela | usuário |
| Firefox, Nautilus | Mantêm a própria barra, com os botões à esquerda | usuário |
| Dock | Um por monitor, sempre visível; maximizar para acima dele | usuário |
| Cursor | Nunca salta ao focar, abrir ou restaurar | usuário |
| Atalhos | `SUPER+SHIFT+M` liga/desliga, `SUPER+H` minimiza, `SUPER+Tab` Mission Control (os três estão livres) | padrão meu |
| Persistência | O modo ligado sobrevive a reinício | padrão meu |
| 🟢 | Clique maximiza; botão direito abre tela cheia em espaço próprio | padrão meu |

**Fora do escopo:** menus do app na barra de cima, cantos em quartos, esconder o dock, reordenar o dock arrastando.

## Arquitetura

```
hypr/configs/mac.lua ──(eventos)──▶ qs ipc "mac" ──▶ MacState (singleton)
        ▲                                               │
        └── quickshell-mac.json + hyprctl reload ◀──────┤
                                                        ▼
                              MacLayer × monitor (barrinhas, peças, dock)
```

### Novo: `~/.config/quickshell/control-center/mac/`

| Arquivo | Papel | Base no protótipo |
|---|---|---|
| `MacState.qml` | Singleton: liga/desliga, janelas, minimizadas, geometria salva, fixados, ações, `IpcHandler` "mac" | lógica de `shell.qml` |
| `MacLayer.qml` | Camada por monitor: barrinhas recortadas, entrada do mouse, prévia, peças em movimento, dock | visual de `shell.qml` |
| `Actor.qml`, `Genie.qml`, `Corners.qml`, `TrafficLight.qml`, `Dock.qml` | Peça única, gênio/fechar, cantos de cima, botão, dock | `Actor`, `Ghost`, `Corners`, `Light`, `Dock` |
| `Geometry.js` | Funções puras: recorte, alvo do encaixe, zona, acerto do clique | `cut`, `target`, `hit` |
| `clients.py` | Lê `j/clients` e imprime só mudanças: 8 ms durante movimento, 30 ms parado | `poll.py` |
| `test_geometry.mjs` | Teste do `Geometry.js` com `node` (já instalado) | — |
| `qmldir` | Registro do módulo | — |

### Novo: `~/.config/hypr/configs/mac.lua` (carregado no fim de `hyprland.lua`)

Lê `~/.local/state/quickshell-mac.json`. Desligado, não faz nada. Ligado:
- regra para novas janelas flutuarem e, se gerenciadas, nascerem invisíveis para a animação de abrir;
- animações nativas de abrir, fechar e mover desligadas;
- `SUPER+Q`, `SUPER+F` e `SUPER+H` passam pelo `qs ipc`, com o comando nativo como reserva se o Quickshell não responder;
- `hl.on("window.minimize")` avisa o Quickshell, para o botão minimizar do Firefox funcionar.

**Trava de segurança (obrigatória):** toda ocultação passa por uma função Lua que guarda a hora. Um `hl.timer` devolve a opacidade se o Quickshell não renovar em 1,5 s. Vale também para janela recém-aberta. Ao iniciar, o Quickshell torna todas visíveis.

### Arquivos existentes a alterar

- `control-center/shell.qml`: um `Variants` de `MacLayer`, no padrão dos outros.
- `bar/BarWindow.qml`: no modo Mac, `tasksPill` dá lugar ao nome do app em foco, em negrito.
- `Overview.qml`: linha "Modo Mac" com `ActionButton`, no padrão do tema.
- `bar/WorkspaceOverview.qml`: base do Mission Control.
- `hypr/configs/keybinds.lua` (atalho de alternar) e `hypr/hyprland.lua` (`require`).

**Reaproveitar:** `Theme.qml` (cores, `tr()` para pt/en), `BarState.iconFor`, `BarState.monitor` e `bar/icons.py`. O `Theme` expõe só `accent` e `tint`; acrescentar as três cores do semáforo em `theme-mode.py` e `Theme.qml`, já que ele é recarregado a cada troca de tema.

## Comportamento

**Ligar:** grava o estado e a geometria/tiling de cada janela, troca o `button-layout` do GTK (hoje `appmenu:close`, valor que fica salvo), dá `hyprctl reload` e solta as janelas onde estão, abrindo 30 px para a barrinha.
**Desligar:** traz as minimizadas para o workspace de origem, devolve ao tiling só o que o modo soltou, restaura o `button-layout` e recarrega.

**Mover (peça única), a ordem importa:**
1. A cópia ao vivo aparece por cima.
2. Após 36 ms a janela real vai a opacidade 0.
3. Só então a peça se move.
4. No fim a real vai para o lugar, reaparece, e a cópia sai.

Se a captura falhar em 400 ms, move a janela real diretamente. Focar sempre usa `no_warps` só durante o comando.

**Entre monitores:** coordenadas globais; cada `MacLayer` desenha a parte que lhe cabe. Ao soltar, a janela passa para o workspace ativo daquele monitor.

**Redimensionar pelas bordas:** faixas de 6 px na camada, usando a mesma peça única. É novo, não foi prototipado.

**Quem recebe barrinha:** toda janela normal, exceto a lista de apps com barra própria (Firefox, Nautilus e outros GNOME), popups e telas cheias. A lista fica no estado e pode ser editada. Apps com barra própria têm minimizar, dock e encaixe por atalho, mas não o arraste em peça única.

**Dock:** fixados (Arquivos, Firefox, kitty, Spotify), outros apps abertos e as minimizadas daquele monitor. Clicar foca a janela mais recente, restaura a minimizada ou abre o app. Botão direito fixa ou solta. Minimizadas ficam em `special:mac`, com a origem gravada no estado.

**Mission Control:** janelas do workspace se espalham em miniaturas ao vivo a partir da posição real, com os workspaces em cima. Clicar escolhe; Esc volta.

## Limites conhecidos

- `SUPER`+arrastar é feito pelo Hyprland: a barrinha pode atrasar um quadro.
- Há uma espera curta (estimada em menos de 0,1 s) entre clicar e a janela começar a andar.
- Os 10 px dos cantos de cima são atualizados a cada 0,4 s.
- `windowrules.lua` ignora pedidos de maximizar, então o botão verde do Firefox pode não responder. Se não houver evento utilizável, ele sai do `button-layout`.

## Etapas

Cada etapa termina com o rice funcionando e um teste do usuário.

0. **Preparar.** Copiar o protótipo para `~/projetos/mac-mode-proto` (o scratchpad pode ser limpo) e só depois fechá-lo, com as janelas `macproto-*`. Guardar cópia dos arquivos existentes que serão alterados. Salvar esta spec em `~/dotfiles/docs/superpowers/specs/2026-12-21-modo-mac-design.md`.
1. **Base segura.** `Geometry.js` com teste, `mac.lua`, trava de segurança, `MacState` com ligar/desligar. Ainda sem visual.
2. **Barrinhas.** `MacLayer` nos dois monitores: botões, tema, cantos, arrastar, encaixar, maximizar, abrir e fechar, em janelas reais.
3. **Bordas e monitores.** Redimensionar e arrastar entre telas. Se a peça única não servir para redimensionar, usar o `resize_on_border` do Hyprland e avisar.
4. **Dock e minimizar.** Dock por monitor, gênio, fixados, origem das minimizadas, nome do app na barra.
5. **Apps com barra própria.** `button-layout`, evento de minimizar, botão verde.
6. **Mission Control e tela cheia em espaço próprio.**
7. **Fechamento.** Botão na Central, textos pt/en, README, revisão com o agente `revisor`, cópia para `~/dotfiles`. Nos arquivos que já diferem lá (`windowrules.lua`, `autostart.lua`, READMEs), aplicar só as mudanças deste trabalho. Commit e push só com o ok do usuário.

## Verificação

- **Automática:** `node mac/test_geometry.mjs`; roteiro via `qs ipc` adaptado de `snap_test.py` (encaixes, soltar, clique sem mover, minimizar/restaurar, cursor parado); `hyprctl configerrors` vazio; log do `qs` sem erros.
- **Segurança:** com uma janela em movimento, matar o `qs` e confirmar que ela reaparece em até 1,5 s; repetir com janela recém-aberta e com `hyprctl reload` no meio.
- **Ida e volta:** gravar `hyprctl clients -j`, ligar e desligar com janelas em tiling, flutuantes e minimizadas, e comparar workspace, estado e `button-layout`.
- **Visual:** quadros com `grim` em câmera lenta, medindo o desvio entre barrinha e janela (aceito: 0 px na peça única).
- **Apps reais:** kitty translúcido (desfoque durante o movimento), Firefox, Nautilus, Spotify (XWayland), um diálogo e um jogo em tela cheia.
- **Desempenho:** no protótipo, cerca de 1% de CPU no `qs` e 3% no leitor; medir parado e arrastando no HDMI a 144 Hz, com meta de não passar disso parado.
- **Pelo usuário:** arraste, dock e animações com o mouse de verdade, ao fim de cada etapa.
