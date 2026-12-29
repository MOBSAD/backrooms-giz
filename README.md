# Backrooms Giz

Backrooms Giz é um jogo 3D de exploração e suspense em primeira pessoa feito com
Godot 4.8. Cada fase gera um labirinto diferente, procura os fusíveis espalhados
pelo mapa e leva todos até o painel da saída.

> Versão atual: **0.21.0**. Veja as mudanças anteriores no [CHANGELOG](CHANGELOG.md).

## Objetivo

1. Explore o labirinto e pegue os fusíveis.
2. Equipe o fusível e segure o botão de interação no painel da saída por 3 segundos.
3. Coloque a quantidade de fusíveis exigida no painel para concluir a fase.
4. Complete novas fases: o mapa, o tema visual, o tamanho e os modificadores mudam.

O contador no alto da tela mostra a fase atual e quantos fusíveis já foram encontrados.
Ao concluir uma fase, o jogo registra a maior fase alcançada localmente.

### Labirinto e itens

- O labirinto muda enquanto você não o observa. Também pode haver apagões, nos
  quais várias paredes mudam no escuro.
- Os quadrados escuros no chão são carpetes.
- As paredes protegidas por uma marca feita pelo jogador não são movidas nas duas
  primeiras mudanças seguintes à marca.
- Nem todas as marcas no cenário foram feitas por você.
- O giz é limitado e serve para riscar paredes ou ser jogado como distração.
  Equipe-o com **2** no PC ou tocando no slot do giz no Android.
- Riscar uma parede com giz a protege por duas mudanças. Arremessar giz pode
  distrair a criatura, mas ela pode aprender a ignorar o truque.
- Cartazes espalhados pelo labirinto lembram como usar o giz.
- Fusíveis e giz são pegos pelo botão de interação. Equipe o fusível com **1** no
  PC ou tocando no slot do fusível no Android.
- Fases mais avançadas deixam o labirinto maior e mais complexo, reduzem ou
  alteram a disponibilidade de recursos e adicionam modificadores, como piscadas
  forçadas mais frequentes, apagões, menos giz e marcas falsas.

### O lugar

- São 13 ambientes, do Escritório Amarelo ao Arquivo Subterrâneo.
- Portais raros mostram o destino antes da travessia. Depois de usados, ficam inativos.
- Câmeras nas paredes, luzes de emergência e piscadas forçadas aumentam a tensão.
- Ao fim da run, o jogo mostra fase, recorde, tempo, paredes travadas e fusíveis.

## Menu e configurações

O menu principal contém **Jogar**, **Configurações** e **Sair**. O mesmo painel de
configurações aparece durante a pausa da partida:

As opções são separadas em **Gráficos**, **Áudio** (volume e microfone) e
**Jogabilidade**:

- Sensibilidade do mouse e do toque (de 0,2 a 3,0)
- Volume geral (de 0% a 100%)
- Limite de FPS (até 120; 0 é ilimitado)
- Resolução 3D (de 50% a 100%)
- Modo leve para PCs fracos (nos executáveis de PC; reinicia o jogo)
- Mostrar ou esconder o contador de FPS
- VSync

A barra de fôlego fica no canto inferior direito durante a partida.

Na pausa, é possível continuar, encerrar a run com confirmação, voltar ao menu
principal ou sair do jogo.

## A criatura

A partir da fase 2 algo caça você.

- **Ouve:** correr e ofegar chamam atenção; parado, você quase some. Paredes abafam o som.
- **Vê:** só a poucos metros e na frente dela. No apagão, menos ainda.
- **Espreita:** às vezes espera imóvel e em silêncio perto de um fusível ou da saída.
- **Aprende:** lembra para que lado você vira e como escapou, e se adapta.
- **Persegue:** te segue em silêncio, ri quando é flagrada e ataca se você der as costas.
- **Engana:** finge que desistiu e imita o som do seu giz.
- **Avisa:** estala quando desconfia, grita quando te acha e lamenta quando desiste.

Jogue um giz para atraí-la para longe. Quanto mais você usa o truque, menos ela cai.

### Microfone

O microfone vem ligado e se ajusta sozinho ao ruído do ambiente. Em **Configurações
→ Microfone e calibração** dá para desligar, calibrar com a sua voz e mudar a
sensibilidade. Fique em silêncio: falar faz a
criatura vir olhar, gritar faz ela caçar. A barra em pé no canto inferior esquerdo mostra o volume e fica
vermelha quando ela pode ouvir. Use fone de ouvido, para o som do jogo não entrar
no microfone. O áudio não é gravado nem enviado. No Android, o jogo pede a
permissão ao abrir.

## Controles

| Ação                  | PC                    | Android                        |
| --------------------- | --------------------- | ------------------------------ |
| Andar                 | WASD                  | Joystick no lado esquerdo      |
| Olhar                 | Mouse                 | Arrastar no lado direito       |
| Correr                | Shift esquerdo        | Botão Correr                   |
| Arrastar móvel        | E (liga e desliga)    | Botão Arrastar                 |
| Agachar               | C                     | Botão Agachar                  |
| Riscar                | Clique esquerdo       | Botão Riscar                   |
| Girar a marca         | Rodinha do mouse      | Botão Girar                    |
| Equipar/guardar item  | 1 = fusível, 2 = giz  | Toque no slot do item          |
| Interagir/segurar     | F ou clique esquerdo  | Botão Usar                     |
| Jogar giz (distrair)  | G, com o giz na mão   | Botão Jogar                    |
| Pausa                 | Esc                   | Botão II no topo ou Voltar     |

## Download

Baixe na aba [Releases](https://github.com/MOBSAD/backrooms-giz/releases).

- **Windows:** extraia `jogo-windows.zip` e execute `jogo.exe`.
- **Linux:** extraia `jogo-linux.zip`, torne o binário executável e execute-o:
  ```bash
  chmod +x jogo.x86_64
  ./jogo.x86_64
  ```
- **Android:** instale `jogo.apk`. Em dispositivos que bloqueiam fontes
  desconhecidas, habilite temporariamente a instalação pelo aplicativo usado.

## Atualizações

Quando existe uma versão mais nova, o menu principal mostra o botão **Nova versão disponível**.
Ao tocar nele, o jogo abre o arquivo correspondente à plataforma no GitHub.
Essa consulta e o download exigem conexão com a internet.

## Executar o projeto

Requisitos:

- [Godot Engine 4.8](https://godotengine.org/download/) — uso confirmado pelo
  projeto e pelas exportações configuradas.
- Para exportar Android, configure o SDK e os templates Android no Godot.

No editor:

1. Abra a pasta do repositório ou o arquivo `project.godot`.
2. Selecione a cena `cenas/menu.tscn` já definida como cena principal.
3. Execute com **F5**.

Os dados locais de configuração e recorde são armazenados no diretório `user://`
do sistema. Em cada partida, o contador de FPS, o limite de quadros e a
sensibilidade usam as opções feitas no painel.

## Exportação

O arquivo `export_presets.cfg` já possui presets para Linux, Windows Desktop e
Android. Os arquivos gerados são escritos em `build/`:

- `build/jogo.x86_64`
- `build/jogo.exe`
- `build/jogo.apk`

Para exportar manualmente pelo terminal, use os nomes dos presets configurados:

```bash
godot --headless --export-release "Linux" build/jogo.x86_64
godot --headless --export-release "Windows Desktop" build/jogo.exe
godot --headless --export-release "Android" build/jogo.apk
```

O script `release.sh` exige uma árvore Git sem alterações, exige que a versão no
`project.godot` e no preset Android seja a informada e um `version/code` maior que o
da última release. Depois cria os três builds e
publica os arquivos no GitHub Releases:

```bash
./release.sh X.Y.Z "Notas desta versão"
```

Antes de executar o script, tenha commitadas as alterações, esteja autenticado
pela CLI `gh` e tenha o Godot disponível no `PATH`.

## Estrutura do projeto

- `cenas/` — cenas principais, jogador, itens e lâmpadas
- `scripts/` — movimento, interação, inventário, geração do mapa, menu e modificadores
- `texturas/` — modelos 2D e ícones usados pela interface e pelos itens
- `modelos/` — modelos 3D do giz e do fusível
- `sons/` — efeitos sonoros
- `shaders/` — efeitos de parede e piscada
- `scripts/criatura*.gd` — comportamento, sentidos, memória, sons e corpo da criatura
- `export_presets.cfg` — configuração dos builds
- `release.sh` — exportação e criação da release
- `CHANGELOG.md` — histórico das versões

## Feedback

Achou um bug ou tem uma ideia? Abra uma [issue](https://github.com/MOBSAD/backrooms-giz/issues).
Informe a versão exibida no menu e na pausa, a plataforma e a fase em que ocorreu.

## Créditos

- Desenvolvido por [MOBSAD](https://github.com/MOBSAD)
- Feito com [Godot Engine](https://godotengine.org)
