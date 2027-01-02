# Backrooms Giz

**Backrooms Giz** é um jogo 3D de exploração e suspense em primeira pessoa,
feito na **Godot 4.8** para Windows, Linux e Android.

Cada fase é um labirinto diferente. Explore os corredores, reúna os fusíveis
espalhados pelo mapa e leve-os ao painel da saída antes que a criatura te
encontre.

> Versão atual: **0.23.0**. Veja o histórico completo no [CHANGELOG](CHANGELOG.md).

## Como jogar

1. Comece no menu principal e escolha **Jogar**.
2. Explore o labirinto e procure pelos fusíveis.
3. Pegue um fusível e equipe-o com `1` no PC ou tocando no slot no celular.
4. Vá até o painel da saída, segure o fusível na mão e mantenha a interação
   pressionada por 3 segundos para entregar os fusíveis.
5. Quando todos forem colocados, avance para uma nova fase.

O contador no alto da tela mostra a fase atual e a quantidade de fusíveis
coletados. Ao concluir uma fase, o jogo gera outro labirinto, ambiente e
modificadores. Se a run terminar, o painel de morte mostra o resultado e permite
tentar a mesma fase novamente.

### O labirinto

- Os corredores mudam quando o jogador não está observando determinadas paredes.
- Durante um apagão, várias paredes podem mudar no escuro.
- Marcas feitas com giz travam uma parede por duas mudanças seguintes.
- O giz é limitado. Risque paredes para protegê-las ou o jogue para distrair a
  criatura; usar a mesma isca muitas vezes pode fazer ela aprender a ignorar.
- Há 13 ambientes, do Escritório Amarelo ao Arquivo Subterrâneo.
- Portais raros mostram o destino antes da travessia e ficam inativos depois do uso.
- À medida que a fase avança, o mapa cresce, os recursos diminuem e surgem
  efeitos como piscadas forçadas, apagões frequentes e marcas falsas.

### A criatura

A partir da fase 2, uma criatura passa a caçar o jogador.

- **Som:** correr e ofegar atraem atenção. Ficar parado ajuda a passar despercebido.
- **Visão:** ela vê apenas poucos metros à frente e ainda menos no apagão.
- **Emboscadas:** pode esperar imóvel e em silêncio perto de objetivos.
- **Aprendizado:** lembra curvas, fugas e truques usados pelo jogador.
  Essa memória continua nas próximas runs e pode ser apagada em **Jogabilidade**.
- **Perseguição:** pode fingir desistir, imitar o som do giz e atacar quem dá as costas.
- **Avisos:** estala ao desconfiar, grita ao encontrar o jogador e lamenta ao desistir.

Agachar reduz o som dos passos e dificulta a sua detecção. Mover ou esbarrar em
móveis faz barulho e pode chamar a criatura.

### Saída e válvulas

Encaixe todos os fusíveis na caixa ao lado da porta de saída para abri-la.

No Esgoto, também é preciso fechar as válvulas dos canos que vazam: **Interagir**
segura o volante, `D` fecha e `A` abre. `W`, `S` ou **Interagir** soltam.

### Armários

Segure **Interagir** na frente de um armário para se esconder e toque de novo para sair.

- Se ela vir você entrando, vai direto até ele.
- Falar no microfone ou entrar sem fôlego chama a atenção dela.
- Depois de uns 20 segundos o ar começa a faltar.
- Cada fuga assim faz ela conferir mais os próximos armários.

### Microfone

O microfone vem ligado por padrão e ajusta automaticamente o ruído do ambiente.
Falar pode fazer a criatura te procurar; gritar pode fazê-la caçar.

Em **Configurações → Áudio → Microfone e calibração**, é possível:

- ligar ou desligar a detecção;
- calibrar silêncio e voz;
- voltar ao ajuste automático;
- alterar a sensibilidade.

A barra vertical no lado esquerdo mostra o nível do microfone. Ela fica
vermelha quando o som está alto o suficiente para ser detectado. Use fone de
ouvido para evitar que sons do próprio jogo sejam enviados ao microfone.

O áudio não é gravado nem enviado pela aplicação. No Android, a permissão de
microfone é solicitada ao abrir o jogo.

## Controles

| Ação | PC | Android |
| --- | --- | --- |
| Andar | `W` `A` `S` `D` | Joystick |
| Olhar | Mouse | Arrastar fora do joystick |
| Correr | `Shift` | Botão **Correr** |
| Agachar | `C` | Botão **Agachar** |
| Interagir / segurar | `F` ou clique esquerdo | Botão **Usar** |
| Equipar fusível | `1` | Toque no slot do fusível |
| Equipar giz | `2` | Toque no slot do giz |
| Riscar parede | Clique esquerdo com o giz na mão | Botão **Riscar** |
| Girar a marca | Roda do mouse | Botão **Girar** |
| Jogar giz | `G` com o giz na mão | Botão **Jogar** |
| Girar válvula | `D` fecha, `A` abre | Joystick para os lados |
| Arrastar móvel | `E` | Botão **Arrastar** |
| Pausar | `Esc` | Botão no topo ou botão Voltar |

## Menu e configurações

O menu principal oferece **Jogar**, **Configurações** e **Sair**. Durante uma
partida, as mesmas opções podem ser abertas pelo menu de pausa.

As opções são separadas em categorias:

- **Gráficos:** qualidade (Baixa, Média, Alta ou personalizada), sombras, luzes, distância, portais,
  resolução 3D, limite de FPS (30, 45, 60 ou ilimitado), FPS visível, VSync e modo leve no PC.
  As mudanças só valem ao apertar **Aplicar**;
- **Áudio:** volume geral e configuração do microfone;
- **Jogabilidade:** sensibilidade do mouse e do toque. No celular, **Editar controles
  na tela** permite mover e redimensionar cada peça do HUD.

A sensibilidade varia de `0.2` a `3.0`, o volume de `0%` a `100%`, o limite de FPS
até `120` e a resolução 3D de `50%` a `100%`. O valor `0` no limite de FPS mantém
o FPS ilimitado.

Na pausa é possível continuar, encerrar a run com confirmação, voltar ao menu
principal ou sair do jogo. Configurações e recorde são armazenados no diretório
`user://` da plataforma.

## Download

Baixe os builds prontos na aba
[Releases](https://github.com/MOBSAD/backrooms-giz/releases).

- **Windows:** extraia `jogo-windows.zip` e execute `jogo.exe`.
- **Linux:** extraia `jogo-linux.zip`, torne o binário executável e execute:

  ```bash
  chmod +x jogo.x86_64
  ./jogo.x86_64
  ```

- **Android:** instale `jogo.apk`. Se o dispositivo bloquear fontes
  desconhecidas, habilite temporariamente a instalação pelo aplicativo usado.

Quando existe uma versão mais nova, o menu principal mostra
**Nova versão disponível**. Ao tocar no botão, o jogo abre o arquivo correspondente
à plataforma atual no GitHub. A consulta e o download exigem internet.

## Executar pelo código-fonte

### Requisitos

- [Godot Engine 4.8](https://godotengine.org/download/);
- para exportar Android, SDK Android e templates Android configurados no Godot.

### No editor

1. Abra a pasta do repositório ou o arquivo `project.godot`.
2. Confirme que `cenas/menu.tscn` está definida como cena principal.
3. Execute com `F5`.

## Exportar manualmente

O arquivo `export_presets.cfg` já contém os presets `Linux`, `Windows Desktop` e
`Android`. Os builds são escritos em `build/`:

- `build/jogo.x86_64`
- `build/jogo.exe`
- `build/jogo.apk`

Exporte pelo terminal com o mesmo nome dos presets configurados:

```bash
godot --headless --export-release "Linux" build/jogo.x86_64
godot --headless --export-release "Windows Desktop" build/jogo.exe
godot --headless --export-release "Android" build/jogo.apk
```

## Publicar uma release

O script `release.sh` valida a árvore Git, a versão do projeto, a versão Android
e o código da versão antes de criar os três builds.

Antes de executar:

- confirme que todas as alterações estão commitadas;
- atualize `config/version` no `project.godot`;
- atualize `version/name` e aumente `version/code` no preset Android;
- tenha `godot` no `PATH`;
- tenha autenticado a CLI `gh`.

```bash
./release.sh X.Y.Z "Notas desta versão"
```

O script envia os commits para o remoto, cria os arquivos ZIP e publica os builds
como uma release no GitHub.

## Estrutura do projeto

- `cenas/` — cenas do menu, mapa, jogador e itens;
- `scripts/` — geração do mapa, movimento, criatura, interações e interfaces;
- `scripts/criatura*.gd` — sentidos, memória, comportamento, sons e corpo da criatura;
- `texturas/` — texturas e ícones;
- `modelos/` — recursos 3D do giz e do fusível;
- `sons/` — efeitos sonoros;
- `shaders/` — efeitos das paredes e das piscadas;
- `export_presets.cfg` — presets de exportação;
- `release.sh` — validação, exportação e publicação;
- `CHANGELOG.md` — histórico das versões.

## Feedback

Encontrou um bug ou tem uma ideia? Abra uma
[issue](https://github.com/MOBSAD/backrooms-giz/issues).

Inclua a versão exibida no menu, a plataforma, a fase e o máximo de detalhes
possível sobre como reproduzir o problema.

## Créditos

- Desenvolvido por [MOBSAD](https://github.com/MOBSAD);
- feito com [Godot Engine](https://godotengine.org).
