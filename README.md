# Backrooms Giz

Jogo 3D de exploração e suspense em primeira pessoa, inspirado em Backrooms.
Encontre os fusíveis e ache a saída de um labirinto que **muda quando você não está olhando**.

> Em desenvolvimento. Veja as novidades no [CHANGELOG](CHANGELOG.md).

## Como jogar

- Segure o item antes de usar: giz para riscar, fusível para o painel.
- Pegue os fusíveis e segure o botão de interação por 3 segundos no painel da saída.
- Pegue giz pelo caminho e marque o chão e as paredes.
- Uma parede riscada por você fica travada por 2 mudanças.
- Quando as luzes piscarem, o labirinto vai mudar.
- Nem toda marca foi feita por você.

## Menu e configurações

O menu principal tem **Jogar**, **Configurações** e **Sair**. As configurações também aparecem na pausa:

- Sensibilidade do mouse e do toque
- Limite de FPS (até 120; 0 é ilimitado)
- Mostrar ou esconder o contador de FPS
- VSync

## Controles

| Ação         | PC              | Android                  |
| ------------ | --------------- | ------------------------ |
| Andar        | WASD            | Joystick (lado esquerdo) |
| Olhar        | Mouse           | Arrastar no lado direito |
| Correr       | Shift           | Botão Correr             |
| Riscar       | Clique esquerdo | Botão Riscar             |
| Girar a seta | Rodinha         | Botão Girar              |
| Item na mão  | 1 fusível, 2 giz | Toque no item            |
| Interagir    | F ou clique     | Botão Usar               |
| Pausa        | Esc             | Botão II ou Voltar       |

## Download

Baixe na aba [Releases](https://github.com/MOBSAD/backrooms-giz/releases).

- **Windows:** extraia o zip e execute `jogo.exe`.
- **Linux:** extraia o zip e rode `chmod +x jogo.x86_64 && ./jogo.x86_64`.
- **Android:** instale o `jogo.apk` e permita apps de fontes desconhecidas.

## Atualizações

Quando existe uma versão mais nova, o menu principal mostra o botão **Nova versão disponível**.
Ele abre o navegador para baixar o arquivo do seu sistema (precisa de internet).

## Rodando pelo código

Abra o `project.godot` no Godot 4.8 e aperte **F5**.

## Feedback

Achou um bug ou tem uma ideia? Abra uma _issue_ ou me chame no Discord.
Informe a versão (aparece no menu de pausa), a plataforma e a fase.

## Créditos

- Desenvolvido por [MOBSAD](https://github.com/MOBSAD)
- Feito com [Godot Engine](https://godotengine.org)
- Sons: freesound.org
