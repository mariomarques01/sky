# Arquitetura

A cena em `worlds/world_01/level_01/` contém os terrenos, os vãos da ponte, os triggers, o inimigo, as ruínas e a câmera. Cada prop GLB é uma PackedScene independente. A composição de Background fica atrás do plano de movimento e dispensa física. O mundo aplica materiais compartilhados e instala os efeitos ambientais na inicialização.

`player/player.tscn` compõe CharacterBody3D, colisão, máquina de estados, saúde e visual com esqueleto. O controlador amostra ações por tick físico, aplica aceleração, gravidade, tolerância de borda e fila de salto, resolve o movimento com move_and_slide e seleciona o estado. A velocidade em Z é zero e o corpo retorna ao plano central. O estado emite entered quando muda. O controlador encerra o rolo ao saltar, sair do chão ou bater na parede. Health controla a janela de imunidade. As propriedades exportadas desses nós ajustam o comportamento no Inspector.

A câmera suaviza posição e antecipação e recebe o sinal `impact` para deslocamento transitório.

Cada coletável é uma Area3D com bloqueio de coleta dupla. O GameManager contabiliza por tipo e emite changed ou finished. O HUD escuta esses sinais. O patrulheiro usa limites e um RayCast3D apontado para o piso. A diferença entre os pés do jogador e o centro do inimigo, junto à velocidade vertical, caracteriza o impacto por cima.

Quatro autoloads concentram o estado da partida, persistência ConfigFile, reprodução de áudio e reinício de cena. O checkpoint dura uma tentativa da fase. Reiniciar restaura inimigos, coletas e vida. A interface e o menu usam processamento durante pausa, com liberação das ações de toque ao abrir o menu.

### Áudio e impacto

`Audio` distribui efeitos entre SFX, SFX Seco e UI com oito vozes. Quando todas estão ocupadas, efeitos de prioridade maior podem substituir uma voz de prioridade menor. O gerenciador descobre WAVs numerados pelo prefixo e evita repetir a última variação do mesmo efeito. Na Web, registra as variações como samples na inicialização. O bus SFX aplica reverb curto aos novos sons de pulo e coleta em builds nativos. A reprodução como sample do Godot na Web toca os WAVs sem processamento de reverb. Os demais efeitos conservam o caminho seco. [Documentação do Godot](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html#audio-playback)

As caixas tocam o som quando recebem o golpe e liberam os estilhaços ao fim da compressão.
O perfil Baixo usa nove fragmentos de madeira em vez de dezoito.

A música usa dois players no bus Música. O Guardião troca o loop da fase
pelo tema da luta e restaura o loop da fase na derrota, com fades cruzados
de 0,5 s. A conclusão para a música e toca o jingle de vitória no bus SFX Seco.
`procedural/bake_score.py` faz a síntese. `procedural/import_samples.py` sobrepõe as amostras creditadas quando disponíveis.

`Game.hit_stop(0.05)` aplica a pausa de stomp, ground pound e acertos no Guardião.
Um único temporizador ignora a escala do tempo e continua com o menu pausado.
Impactos sobrepostos estendem o prazo até o maior tempo restante. O fim da pausa
ou o reinício da fase restaura a escala anterior.

### Animação do explorador

O controlador passa a pose, as velocidades e o tempo restante de pouso ao Visual.
O AnimationTree em `player/player.tscn` tem um nó para cada clipe da tabela.
Ao importar ou substituir o clipe com esse nome na biblioteca padrão do
AnimationPlayer do Explorer, o nó passa a usá-lo automaticamente. Para escolher
um clipe de outra biblioteca, selecione-o no campo **Animation** do nó da árvore.

| Nó e nome exato do clipe | Duração recomendada | Reprodução |
| --- | --- | --- |
| `Idle` | 3,20 s | Loop |
| `Jump` | 0,25 s | Uma vez, mantém a última pose |
| `Fall` | 0,60 s | Loop |
| `Land` | 0,08 s | Uma vez |
| `Roll` | 1,95 s por padrão | Pose dedicada e cambalhota procedural |
| `Hurt` | 0,23 s | Uma vez |
| `Death` | 0,35 s | Uma vez |

As durações são de referência. A física controla a troca de estado e pode
interromper o clipe. `Landing` seleciona `Land`. Anime o esqueleto no lugar,
com os mesmos nomes de ossos. O deslocamento fica com o controlador.

`Walking` é o marcador de fallback. Um clipe ausente também mantém a pose
procedural, com respiração no Idle. O Bunny atual tem uma única malha sem
blend shapes ou ossos de pálpebras. O piscar depende de um rig facial futuro.
A árvore avança em passos de física e as poses têm blend de até 140 ms.
Walk e Run seguem sincronizados com a distância. Squash/stretch, poeira do rolo,
intermitência de dano e deslocamento do arco de morte ficam na camada visual.
O clipe `Death` anima o esqueleto durante a cambalhota e o arco de morte.

### HUD e toque

O direcional, Pulo e Rolo capturam dedos independentes.
O HUD guarda tamanho, opacidade e lado na seção `toque` de Save. A área segura
contém o menu e o controle virtual. O mínimo físico usa o DPI informado pelo sistema.
Game emite `collected(kind)` e `checkpoint_activated` para os avisos do HUD.
A conclusão apresenta o relógio de jogo da fase (pausas excluídas), as moedas da
partida e o recorde persistente de cristais dourados.

### Arena de inimigos

Abra `worlds/test_enemies/Arena.tscn` com F6. Espinhos, voador e guardião
especializam o deslocamento e o contato da patrulha do cogumelo. Cogumelos e
espinhos se comprimem durante a pausa de 150 ms antes da virada. O voador
antecipa os extremos horizontais do voo senoidal com a mesma compressão.
O contato desses três inimigos causa dano após 150 ms de sobreposição contínua.
Golpes válidos ainda podem derrotá-los durante a antecipação. Ao fim da
animação de derrota, cada inimigo libera oito partículas de CPU de vida curta.
O impacto vertical também atinge espinhos próximos pelo sinal `ground_pound`.
O Casco de Pedra pertence a `slam_target` e recebe `take_ground_pound(player)`
só quando o jogador aterrissa com impacto vertical no raio de 1,45. O pisão
chama `tuck`, e um novo contato chama `kick` na Pedra Rolante. Outros
alvos do grupo preservam a chamada `take_movement_hit`. O barril usa um
RigidBody3D restrito ao plano e uma Area3D para distinguir o rolo do contato que causa dano.

O Guardião alterna saltos, investidas e ondas de chão conforme perde seus três pontos de vida. No Ocaso, as duas primeiras fases se invertem. Cada ataque começa com um aviso sonoro, um brilho de contorno (`telegraph.gdshader`, como segundo passe da piscada) e uma pose própria. O brilho preserva a textura e o rosto. As repetições alternam o alcance do salto, a duração da investida ou a velocidade das ondas. Pisão e impacto vertical causam dano. O contato durante o ataque machuca o jogador mesmo durante o rolo. Após um acerto, o Guardião fica invulnerável por 0,85 s. O HUD recebe `health_changed` e exibe `ui/boss_bar.gd` durante a luta, com uma gema por golpe, entre os controles e abaixo da ação. A câmera enquadra a arena e aproxima o Guardião na derrota.

A morte do jogador restaura vida, posição, ataque e materiais do Guardião
no mesmo nó. Ela também libera câmera, HUD e música para o retorno ao
checkpoint. A distância de ativação na trilha mantém o checkpoint fora do
alcance da luta. Na vitória, a animação e as partículas antecedem a criação
de `GuardianCrystal`. A câmera volta a seguir o jogador. Coletar o cristal
conclui a fase e dispara o jingle.

O canhão captura na entrada e lança com Pulo. O cipó fornece uma
âncora móvel ao grupo `climb_pole`: segure cima para agarrar e Pulo para soltar.

### Percurso após o mirante

`Expansion.tscn` encadeia quatro cenas depois de `FlowerMeadow`. Os
cristais dourados guiam a rota principal. Cada um dos três trechos novos
tem um tesouro com `persistent_id`, registrado em `JardinsTesouros` e
independente do cristal que conclui a fase.

| Trecho | Coordenadas X aproximadas | Progressão |
| --- | --- | --- |
| `WindWalk` | 102–125 | Plataforma móvel isolada, rajadas entre ilhas, dois voadores e ferry sob vento. A ilha de descanso dá acesso ao tesouro alto. |
| `CascadeRuins` | 125–156 | Poste, degraus e paredes para ensaiar o salto de parede, depois plataforma que cai sobre uma rota de recuperação. O patamar central tem checkpoint, coração e acesso ao nicho alto. |
| `SpikeCorridor` | 155–187 | Espinhos e Casco de Pedra apresentados em separado antes da patrulha combinada. A rota alta guarda um tesouro e desemboca no descanso com checkpoint e caixa surpresa. |
| `LookoutTrail` | 187–224 | Rampa dos barris, canhão e cipó, último checkpoint e arena do Guardião (x=219). |

As posições e os limites de patrulha do trecho final são locais à cena,
com raiz sem deslocamento dentro da expansão. A distância de ativação
do gerador de barris é relativa ao jogador. Na rota principal, os checkpoints
ficam aproximadamente em `10,6`, `47,2`, `96,25`, `141,7`, `176,6` e `212,6`.
O limite direito da câmera é x=224. O ponto inicial e o plano de queda
em y=-7 continuam válidos. O perfil Baixo usa o shader simplificado
também na nova cachoeira.

A meta de ritmo é de 3 a 5 minutos no primeiro percurso e cerca de
90 segundos para quem já conhece a fase. Os testes automatizados verificam
a travessia e a gravação de progresso. A duração depende de sessões de jogo
com pessoas.


## Ilha seguinte e tutoriais

`LevelDefinition` define a cena seguinte, o ponto inicial, o limite de queda e as seções de progresso. `Scenes.advance` abre a cena vinculada ao concluir a ilha. O mapa consulta a conclusão da ilha anterior antes de permitir a viagem. O save conserva o histórico de cenouras e as estrelas por ilha. Recolher novamente uma cenoura em outra partida libera seu poder para a nova tentativa.

O HUD verifica o contexto de cada movimento e registra a primeira exibição nas seções `DicasJardins` e `DicasOcaso`. O texto acompanha o esquema de entrada ativo. A seção opcional `RollPractice` fica à esquerda da área inicial dos Jardins e compartilha as regras de rolo do Ocaso.
