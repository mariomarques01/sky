# Skybound — Ilhas Perdidas

## Jogar

Abra `project.godot` no Godot 4.7.2, aguarde a importação e pressione **F6** na cena World_01_Level_01 ou **F5** a partir de qualquer cena. A primeira importação extrai os materiais do explorador e prepara os recursos locais. O jogo funciona offline.

Atravesse a primeira ponte, passe pelo cogumelo e suba os terraços. Depois do arco, siga os cristais dourados pelas ilhas e ruínas até a Ponte Celestial, ou explore as ilhas elevadas em busca de tesouros. Saia do Templo Celestial pela direita para atravessar o Prado Florido. Aterrisse sobre as caixas com estrela para revelar as recompensas. As chamas azuis marcam os checkpoints. A queda devolve o explorador ao último checkpoint ativado nesta partida. O save em `user://skybound.cfg` registra separadamente os tesouros, as cenouras encontradas, o recorde e a conclusão de cada ilha.

| Ação | Teclado | Gamepad | Touch |
|---|---|---|---|
| Mover e acelerar | A/D ou ←/→ | Analógico esquerdo ou direcional | Direcional virtual |
| Saltar | Espaço ou W | Botão inferior | Botão Pulo |
| Salto duplo aéreo | Solte e pressione salto no ar | Segundo toque no botão inferior | Segundo toque em Pulo |
| Agachar ou deslizar durante a corrida | S ou ↓ | Direcional para baixo | Para baixo no direcional |
| Subir em poste | ↑ | Direcional para cima | Para cima no direcional |
| Usar reserva de cenoura | R | Ombro direito | Toque na reserva sob os contadores |
| Rolo (derrota rastejantes e rompe faixas e caixas) | X | Botão esquerdo | Ícone de rotação |
| Disparada | Correndo, segure X | Segure o botão esquerdo | Segure o ícone de rotação e deslize o polegar até Pulo para saltar |
| Giro no ar | X no ar | Botão esquerdo no ar | Ícone de rotação no ar |
| Pulo na parede | Espaço ou W ao tocar a parede no ar | Botão inferior | Pulo ao tocar a parede no ar |
| Impacto vertical (ground pound) | S ou ↓ no ar | Direcional para baixo no ar | Para baixo no direcional, no ar |
| Pausa | Esc | Start | Ⅱ |
| Exibir ou ocultar controles virtuais no computador | T | | |
| Orelhas Planadoras | Segure Pulo durante a queda | Segure o botão inferior | Segure Pulo durante a queda |
| Salto Dourado | Pressione Pulo pela terceira vez no ar | Terceiro toque no botão inferior | Terceiro toque em Pulo |
| Escavar | Impacto vertical na terra macia | Para baixo no ar sobre terra macia | Para baixo no direcional virtual, no ar sobre terra macia |
| Ímã de Cristal | Aproxime-se de cristais e moedas | Efeito automático | Efeito automático |

Soltar o salto cedo reduz a altura. Um salto sobre o cogumelo rende uma moeda. Abra **Como jogar** na pausa para consultar os controles. O menu permite reiniciar e alternar os perfis Baixo, Médio e Alto, ajustar tamanho e opacidade dos controles e inverter o lado do direcional. As preferências ficam salvas para a próxima partida.

Aperte salto logo após pousar em movimento para encadear o segundo salto. Corra e repita após o segundo pouso para o salto triplo. Agache e salte para saltar longe em movimento ou dar um mortal para trás parado. Inverta a direção durante a corrida e salte enquanto derrapa para o mortal lateral. Salte novamente ao tocar de frente uma parede no ar para quicar nela.

Pressione agachar no ar para preparar um impacto vertical. No chão, role para atacar. Quebre caixas surpresa com um pisão ou com o rolo. Use Pulo para disparar do canhão. Segure na direção de uma borda ao cair para agarrá-la e salte para subir. À esquerda do início há uma área com caixa quebrável, poste, trampolim, plataforma que cai, plataforma orbital e vento. Siga a placa **Treino de rolo** mais à esquerda para atravessar três rastejantes roxos, quebrar a caixa sob o teto baixo e ativar um checkpoint.

Depois do mirante, siga os cristais dourados pelo **Caminho dos Ventos**,
pelas **Ruínas das Cascatas** e pelo **Corredor de Espinhos**. Espere as
plataformas móveis, suba pelo poste e prepare o impacto vertical com o
direcional para baixo no ar para derrotar espinhos e Cascos de Pedra. Os
três trechos têm um tesouro único. O do corredor fica na rota alta opcional.
O Caminho dos Ventos tem um checkpoint na ilha de descanso, entre a
plataforma móvel e a subida para as Cascatas.

No Mirante, combine impacto vertical e salto para passar pelos espinhos e
pelo Casco de Pedra. Na trilha final, pule os barris e use o canhão ou o cipó. Passe pelo
checkpoint na ilha de chegada antes de enfrentar o Guardião. O clarão e o som anunciam o próximo ataque. Desvie dos saltos e das investidas e pule sobre as ondas da última fase. Acerte o Guardião com pisão ou impacto vertical. Recolha o cristal da vitória para concluir a ilha.

O resultado mostra o tempo de jogo e as moedas. O relógio para durante a
pausa, e o melhor tempo só é atualizado ao concluir a fase. Builds de
debug acrescentam uma linha JSON por partida concluída em
`user://run_log.txt`, com data UTC, tempo total e parciais por checkpoint.

As **Cenouras Douradas** são opcionais e liberam poderes até o fim da partida.
Ao reiniciar o mapa, as cenouras voltam e os poderes são zerados.
Dourada concede Salto Dourado, turquesa concede Orelhas Planadoras
e violeta concede Ímã de Cristal.
Explore a prateleira do Prado Florido, a prateleira alta das Cascatas e
o fim da rota alta do Corredor de Espinhos. O HUD mostra os poderes
conquistados, e o menu de pausa explica como usar cada um. Escavar está preparado para fases futuras. Todos usam os controles
existentes.

Agache ao coletar uma cenoura para guardar o poder num slot de reserva. Se o slot
estiver ocupado, a cenoura concede seu poder na hora.

Depois do Guardião, atravesse a meta luminosa mais alto para ganhar até nove
moedas. Os tesouros persistentes rendem uma estrela por terço encontrado.
O **Mapa das ilhas** abre ao escolher **Jogar** no menu principal e aparece de novo na conclusão da fase. Mostra os caminhos, as estrelas e as ilhas disponíveis. Conclua os Jardins Celestiais para abrir as **Ilhas do Ocaso** pelo mapa ou pelo botão **Próxima fase**. O Ocaso tem sete checkpoints, uma subida de parede, o caminho do Botão do Sol, a corrida da avalanche, a sequência de canhões, um slime que foge e volta ao seu ponto de origem, as cenouras de Salto Dourado e Orelhas Planadoras e um Guardião que começa pela investida. Pisões consecutivos antes de pousar rendem moedas crescentes, até cinco por inimigo.

O menu de pausa permite escolher o som (tudo, só efeitos ou desligado), sair para o mapa e reduzir o tremor da câmera. Os passos de grama, pedra
e madeira usam sons gerados por `procedural/bake_score.py`.

## Dicas e regras de combate

As dicas contextuais de rolo, disparada, giro, casco, parede, borda, cipó, impacto vertical e planeio aparecem na primeira oportunidade de cada ilha. O texto acompanha o uso de toque, teclado ou controle.

Pule em direção a uma quina para o coelho se segurar. Mantendo o direcional, ele sobe sozinho e continua a corrida. Uma borda pouco acima dos pés é vencida sem parar, e a quina de um bloco no alto desvia o pulo em vez de interrompê-lo.

Inimigos percebem o coelho a cerca de 5 m: mostram um "!", correm atrás e agacham antes de dar o bote. Voadores mergulham. Depois do bote eles ficam parados por um instante, a melhor hora para atacar. O pisão vence o bote. Eles não saltam para fora da plataforma.

O rolo dura 1,95 s e recarrega em 0,45 s. Rastejantes e voadores ao alcance podem ser derrotados com rolo ou pisão. Espinhos só caem com impacto vertical ou com um casco chutado. O Guardião mantém três pontos de vida, com cores e poses de antecipação próprias para salto, investida e ondas.

Para ativar a regra opcional de dano, defina `DAMAGE_CONSUMES_POWER = true` em `core/components/health.gd`. A Casca de Cristal absorve o golpe primeiro. Depois, o dano remove o poder ativo adquirido mais recentemente antes de descontar um coração. A cenoura na reserva fica guardada.

## Mecânicas da aventura

- **Lanternas** soltam moedas, ou um coração, com uma cabeçada por baixo ou um impacto vertical por cima.
- **Botão do Sol** revela plataformas de luz por alguns segundos. O tique acelera quando o tempo está acabando.
- **Flor-mola** lança o coelho quando ele passa ou cai sobre ela.
- **Slime saltador** agacha antes de pular. Pisão e rolo o derrotam.
- **Rolo em sequência**: cada alvo prolonga o rolo em 0,4 s, até a duração máxima, e rende uma moeda a mais que o anterior, até cinco.
- **Disparada**: segurar o rolo mantém o coelho em 6,4 de velocidade depois que o rolo termina, ou assim que ele corre durante a recarga. O salto da disparada sobe cerca de 19% mais. Soltar, virar ou agachar encerra.
- **Giro**: o rolo no ar dá um pequeno impulso, uma vez por salto. Girando, o coelho quica nos espinhos sem se ferir, e cada quique devolve o giro.
- **Casco de Pedra**: um pisão o fecha por 5 s. Encostar nele o chuta. O casco quebra caixas, bate em lanternas, ricocheteia até três vezes e derruba inimigos em sequência. Pisar nele o faz parar, e ele fere quem estiver na frente.
- **Sequência perfeita**: o quinto inimigo pisado sem tocar o chão, ou derrubado pelo mesmo casco, dá um coração. Com a vida cheia, dá uma Casca de Cristal. O som sobe a cada acerto.
- **Tocas**: agache sobre a entrada para visitar uma sala secreta com moedas e uma medalha. A saída fica mais à frente na fase.
- **Medalhas do Sol**: cinco por ilha. Juntar todas na mesma partida enche a vida e dá uma Casca de Cristal. O recorde fica salvo.
- **Cenoura-Cometa**: por 9 segundos, o coelho não leva dano e derrota inimigos comuns só de encostar. O brilho pisca no fim. O Guardião não é afetado.
- **30 moedas** recuperam um coração. Com a vida cheia, dão uma Casca de Cristal.
- **Avalanche** (Ocaso): o pedregulho persegue o coelho e recomeça depois de uma queda.
- **Canhões em sequência** (Ocaso): o primeiro espera Pulo e os seguintes disparam sozinhos.

Depois de cada golpe, o Guardião entra em **fúria**: volta ao centro, fica protegido e derruba cristais sobre as marcas que se enchem no chão, com um feixe de luz anunciando cada queda. Ao cair dos saltos, ele solta ondas curtas. Com um ponto de vida, ele mistura ondas, saltos e investidas. No Ocaso, ele chama um slime saltador a cada fúria, e o pisão só funciona quando ele brilha em verde. Estrelas girando sobre a cabeça mostram a hora de acertar.

O jogo pausa sozinho quando perde o foco. `procedural/build_adventure.py` gera os trechos novos, e `tests/ocaso.tscn` percorre o Ocaso e vence os dois Guardiões com entradas de jogador.

## Trilha e efeitos

`procedural/bake_score.py` sintetiza todas as músicas e quase todos os efeitos, com composições originais. A mesma paleta (marimba, kalimba, ocarina, baixo e percussão de mão) aparece nas músicas e nos efeitos. Todos usam o campo de ré maior e si menor, para combinar entre si. O vento e a cascata continuam com os WAVs anteriores.

| Momento | Arquivo em `audio/music/` |
|---|---|
| Menu | `title_loop.wav` |
| Jardins Celestiais | `celestial_gardens_intro.wav` e `celestial_gardens_loop.wav` |
| Ilhas do Ocaso | `dusk_isles_loop.wav` |
| Perto do Guardião | Camada `*_percussion.wav` da ilha |
| Guardião | `guardian_loop.wav` |
| Toca secreta | `burrow_loop.wav` |
| Cenoura-Cometa | `comet_loop.wav` |

Os temas da toca e do cometa cobrem a música da fase, que continua do ponto em que estava. Pulo e cristal têm três variações e moeda tem duas. Moedas e cristais em sequência sobem pela escala pentatônica. Só os sons sem altura definida, como batidas e passos, variam de tom ao acaso.

Rode `python3 procedural/bake_score.py`, com `sfx` ou `music` para refazer só uma parte, e reimporte o projeto. Para usar uma gravação, registre a licença nos [créditos de áudio](docs/AUDIO_CREDITS.md), coloque o WAV em `audio/source/` e rode `python3 procedural/import_samples.py`. Para ouvir as variações, rode `godot tests/audio.tscn -- --listen`.

`tests/stress.tscn` joga as duas ilhas com entradas aleatórias repetíveis e acusa estados impossíveis. Use `-- --seeds=20 --seconds=20` para uma busca longa.

## Projeto

A cena abre com a geometria do cenário já posicionada e editável. O GLB do personagem, os módulos de ambiente e o retrato estão incluídos. Python serve apenas para reconstruir as malhas procedurais quando necessário.

- [Arquitetura](docs/ARCHITECTURE.md)
- [Direção artística e capturas](docs/ART_DIRECTION.md)
- [Inventário de assets](docs/ASSET_INVENTORY.md)
- [Configuração mobile](docs/MOBILE_OPTIMIZATION.md)
- [Testes e reprodução](docs/TEST_REPORT.md)
- [Pendências de produção](docs/PENDING_TASKS.md)

## Jogar no navegador

Abra [Skybound no GitHub Pages](https://mariomarques01.github.io/sky/) em um navegador com WebGL 2 e descompressão gzip via `DecompressionStream` (Safari 16.4 ou mais recente no iPhone). Os controles virtuais aparecem ao abrir o jogo na Web. O navegador libera o áudio após o primeiro toque ou tecla. No iPhone, abra o jogo no Safari e use **Compartilhar → Adicionar à Tela de Início**. No Android, use **Instalar app** no menu do navegador. No celular, o jogo abre em paisagem. Se o navegador permanecer em retrato, a área do jogo gira dentro da página.

Na primeira abertura, aguarde o navegador preparar o cache offline depois que o jogo carregar. O pacote guarda as duas ilhas para que o mapa funcione também sem internet. Com internet, ele verifica atualizações ao voltar para a tela, ao reconectar e a cada minuto. Quando o download da versão nova termina, o jogo recarrega automaticamente.

São dois pacotes de cerca de 16 MB: um com texturas para computador e outro para celular. O navegador baixa só o que a placa de vídeo dele usa.

O workflow de Pages exporta a cena principal com o Godot 4.7.2 a cada push para main. Para reproduzir a publicação localmente, instale os templates dessa versão e execute os comandos abaixo. Acesse http://localhost:8000.

```sh
godot --headless --editor --import
mkdir -p build/web
godot --headless --export-release Web build/web/index.html
godot --headless --export-pack "Web Celular" build/web/index.mobile.pck
python3 web/package_pwa.py build/web "$(git rev-parse HEAD)"
python3 -m http.server 8000 --directory build/web
```
