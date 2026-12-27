# Relatório de validação

## Disparada, giro, casco e luta do Guardião

`tests/moves.tscn` compara a altura do salto comum e da disparada, confirma
um giro por salto, o quique sem dano nos espinhos e o dano quando o coelho
não gira. Também fecha e chuta um casco, conta três inimigos derrubados em
sequência, espera o ricochete ferir o jogador e para o casco com um pisão.
Cinco pisões no ar rendem um único coração. O polegar que desliza do rolo ao
pulo mantém a disparada.

Quadros nativos de 1280x590 da luta nas duas ilhas mostram rosto, textura e
volume em todos os avisos. A barra fica entre os controles, sobre a rocha.

`web/pack-loader.js` estende a tela até a altura do aparelho quando o app
instalado no iPhone informa uma página mais curta. Verificado no Chromium com
essas medidas simuladas (440x897 em uma tela de 440x956). Falta confirmar em
um iPhone.

## Ataques, quinas, carregamento e interface

`tests/combat.tscn` coloca rastejante, espinhos, casco e voador diante do
coelho e verifica o aviso, o bote, o acerto e o descanso. Também confirma
que o pisão vence o bote e que o inimigo não salta para fora da plataforma.
Quatro quinas, de 2,2 a 3,0 m, exigem que o coelho se segure, suba e
continue correndo. `tests/calm.gd` desliga o bote e reduz a visão dos
inimigos nos testes de rota, que dependem da posição deles.

`procedural/optimize_models.py` reduz os triângulos dos modelos e mantém
UVs, esqueleto e animações. O download da Web caiu de 63 MB para 16 MB.
Os números vêm de Chromium com renderização por software. Falta medir em
aparelhos reais.

## Pegadas nas Cascatas e no Mirante

O percurso de expansão usa eventos de toque para subir o poste das
Cascatas, agarrar a parede em baixa velocidade e subir com Pulo. Também
salta da margem do Mirante segurando a diagonal de cima, agarra o cipó
e pousa na ilha após soltar. A rota do canhão continua coberta no teste.

## Efeitos de impacto e quebra

O impacto vertical abre um anel rente ao chão e levanta lascas com
cores de pedra ou grama. O anel dura 460 ms e os fragmentos foram
ampliados. O perfil Baixo mantém o anel com menos poeira
e fragmentos. Caixas soltam lascas e tábuas animadas que quicam no piso
sem criar corpos físicos. `tests/movement.tscn` verifica o anel, os
fragmentos e o quique das tábuas.

## Cenouras e poderes por partida

O modelo usa o FBX fornecido no repositório, convertido para GLB com
texturas de 512 px, cerca de 6 mil triângulos e altura visual de 0,92 unidade.
A coleta toca um jingle sintetizado e mostra o nome do poder com a instrução.
O perfil Baixo usa menos partículas. Dourado identifica Salto Dourado,
turquesa identifica Orelhas Planadoras e violeta identifica Ímã de Cristal.

`tests/powers.tscn` usa uma pasta de save vazia para coletar as cinco
variantes. Verifica o planeio por até 2,5 s e sua recarga no pouso, o
terceiro salto, a terra macia antes e depois de
Escavar, e o Ímã de Cristal a 2,5 unidades. O ímã respeita paredes e
ignora tesouros únicos. O teste verifica que os poderes zeram na partida
seguinte e que a mesma cenoura pode ser coletada novamente.

`tests/expansion.tscn` conclui a fase sem poderes. Em seguida coleta
as três cenouras do Prado, das Cascatas e do Corredor e confirma que
elas voltam em uma nova partida. Uma queda na mesma partida mantém
os poderes e a coleta. A celebração com aura dura 2 s. O teste tenta
atravessar os Ventos, as Cascatas e o Corredor em um só voo com três pulos e Orelhas. Nos três casos os
trajetos testados exigiram um pouso intermediário. A investida da
plataforma da cachoeira principal inicialmente pulava a saída das
Cascatas. Um afloramento acima do trajeto básico bloqueou essa tentativa
sem impedir a coleta da cenoura nem a travessia padrão.

Para repetir a suíte com saves isolados:

```sh
for cena in route playthrough expansion enemies movement powers islands ocaso adventure combat moves audio; do
  XDG_DATA_HOME="$(mktemp -d)" godot --headless "tests/$cena.tscn" || exit 1
done
```

## Itens, barris e tesouros

A caixa opcional acima do degrau do Caminho dos Ventos entrega a Pluma
de Vento. Segurar salto durante a queda limita a descida a 2,5 unidades/s
por seis segundos, ou a 1,15 em uma corrente. A caixa do Corredor entrega
a Casca de Cristal, que absorve um golpe. Os itens têm ícones próprios
e sons sintetizados, assim como o bônus de raspão no barril.

`movement` cobre a coleta dos dois itens, o fim do planeio, a sustentação
extra na corrente e a perda do escudo após um golpe. `enemies` verifica
que o segundo salto limpo sobre o mesmo barril rende zero cristais
adicionais e que a Pedra Rolante acionada pelo rolo quebra uma caixa e
derrota uma patrulha. `expansion` chega à Caixa da Pluma pelo salto duplo,
confere a recompensa das duas caixas e verifica o HUD e o resultado.
O denominador conta os nove tesouros únicos da fase, incluindo o baú
e os prêmios já coletados no save.

## Câmera, salvamento e consultas do jogador

O teste de salto em solo plano espera a câmera estabilizar e mede todo o
salto. O jogador sobe mais de 1,2 unidade e a câmera varia menos de 0,035.
A expansão continua verificando o enquadramento no mirante e na rota
elevada. `playthrough` também verifica a emissão e o reaproveitamento de
poeira, enquanto `movement` cobre o rolo e a entrada e saída de uma zona de vento criada
com o cenário em execução.

O salvamento mantém preferências e coletas em memória até o próximo
checkpoint, a entrada ou saída do menu de pausa, a conclusão, a pausa
do aplicativo, a perda de foco ou o encerramento. Os testes que abrem
o arquivo em disco chamam `Save.flush()`.

### Tempo de quadro antes e depois

Uma execução por revisão no Godot 4.7.2, Linux, Compatibility
(Mesa llvmpipe, quatro threads), perfil Médio, janela de 960 × 540,
áudio Dummy e simulação fixa de 60 Hz. Cada execução usou uma pasta de
salvamento nova. O teste recolhe o primeiro tesouro da CloudNook, faz
uma deslizada no começo da fase e sobe o poste das Cascatas. Os tempos
em ms são intervalos entre quadros renderizados, medidos com
`Time.get_ticks_usec()`. As três janelas têm 8, 14 e 45 quadros.

| Ação | Primeiro quadro da janela | Mediana | Percentil 90 | Máximo |
| --- | ---: | ---: | ---: | ---: |
| Tesouro | 165,19 → 175,53 | 121,16 → 117,28 | 293,20 → 191,65 | 293,20 → 191,65 |
| Deslizada | 185,49 → 181,87 | 162,87 → 168,88 | 168,65 → 181,87 | 185,49 → 214,44 |
| Poste | 64,86 → 65,24 | 78,98 → 78,51 | 87,71 → 86,43 | 88,78 → 90,32 |

A coleta teve um pico menor nesta amostra, a mediana da subida ficou
próxima da anterior e a mediana da deslizada aumentou. Os números
incluem a renderização por software. O ganho em aparelho móvel ou na
Web ainda precisa ser medido.

Para repetir, use uma janela com renderização habilitada e dados de
salvamento isolados.

```sh
LP_NUM_THREADS=4 XDG_DATA_HOME="$(mktemp -d)" godot --rendering-method gl_compatibility \
  --audio-driver Dummy --resolution 960x540 --fixed-fps 60 tests/captures.tscn -- --profile-actions
```

Na revisão anterior, use o mesmo `tests/captures.gd` para comparar as
mesmas ações e janelas.

## Visual das Ruínas das Cascatas

As duas paredes usam módulos de pedra apoiados nas ilhas. A cachoeira
sai de um canal no penhasco, passa por um lábio com espuma e se dissipa
na névoa. As três placas ganharam suportes, e o aviso de checkpoint tem
margem dentro da área segura. As formas de colisão, os corpos, as áreas
e as posições de plataformas, poste, checkpoint e itens foram comparados
com a versão anterior.

| Enquadramento | Antes | Depois |
| --- | --- | --- |
| Oeste, poste, torre e cachoeira | [Captura](cascatas_oeste_antes.png) | [Captura](cascatas_oeste_depois.png) |
| Leste, torre e aviso de checkpoint | [Captura](cascatas_leste_antes.png) | [Captura](cascatas_leste_depois.png) |

As capturas foram feitas com Godot 4.7.2 e Compatibility, a 960 × 540.
Para reproduzir na versão atual, execute
`godot --rendering-method gl_compatibility --resolution 960x540 --fixed-fps 60 tests/captures.tscn -- --cascades`
com renderização habilitada. Na revisão anterior, copie o mesmo script de
captura e acrescente `--before` para salvar com o sufixo `antes`.

No perfil Baixo, os respingos e a segunda cortina ficam desligados, e
as pedras das Cascatas usam iluminação simplificada e LOD mais agressivo.
Com `--cascades --benchmark-low`, foram medidos 75 intervalos entre quadros
renderizados por câmera, após 24 ciclos de física de aquecimento. No
Compatibility com Mesa llvmpipe e quatro threads, as medianas antes e
depois foram 27,82 → 25,34 ms no oeste e 25,73 → 22,83 ms no leste.
Os percentis 90 foram 34,54 → 32,82 ms e 37,34 → 27,90 ms,
respectivamente. A medição foi feita por software e não mede FPS em um
aparelho móvel.

## Quebra de caixas

Medição antes e depois com Godot 4.7.2 no Linux, janela de 480 × 270,
renderizador Compatibility (Mesa llvmpipe), áudio Dummy, VSync desativado
e simulação a 60 Hz. Uma cena de diagnóstico carregou a fase com qualidade
alta, aguardou 90 quadros e soltou o jogador de 2,4 unidades sobre cada
uma de duas caixas com moeda, em sequência. Cada versão rodou em um
processo novo. A instrumentação temporária usou `Time.get_ticks_usec()`
dentro de `_shatter()` e entre chamadas consecutivas de `_process()`.
O tempo de quadro inclui o trabalho de renderização por software.

| Quebra | CPU antes | CPU depois | Quadros antes (ms) | Quadros depois (ms) |
| --- | ---: | ---: | --- | --- |
| Primeira (quadro 115) | 286 µs | 97 µs | 131,77 · 124,77 · 124,41 · 120,13 | 128,40 · 129,43 · 127,30 · 128,17 |
| Segunda (quadro 190) | 263 µs | 74 µs | 122,07 · 122,56 · 119,92 · 135,58 | 122,24 · 123,31 · 126,46 · 125,03 |

A janela de amostragem contém o quadro anterior, o quadro do evento e os
dois seguintes. A recompensa e o efeito de madeira ficam preparados por
caixa, e as cópias visuais de aquecimento são liberadas após três quadros.
O custo de CPU de `_shatter()` caiu nesta execução. Os tempos de quadro
variaram entre as execuções, e a travada relatada no aparelho ainda precisa
de validação em hardware móvel. `tests/movement.tscn` confirma que os pousos
sobre as caixas quebram e quicam sem hit-stop.

## Ativação de checkpoint

Na mesma medição, após as duas quebras o jogador entrou pela primeira vez
em uma instância de `Checkpoint.tscn`. A ativação e o aviso ocorreram no
quadro 242. O tempo de `_activate()` inclui a emissão do sinal e a chamada
síncrona a `show_checkpoint()`.

| Medida | Antes | Depois |
| --- | ---: | ---: |
| CPU em `_activate()` | 140 µs | 174 µs |
| CPU em `show_checkpoint()` | 43 µs | 44 µs |
| Quadros 241–244 (ms) | 117,65 · 121,89 · 123,53 · 113,38 | 121,87 · 119,98 · 127,36 · 128,90 |

O aviso é preparado com a fonte de 38 px e contorno de 5 px durante dois
quadros transparentes. A chama é renderizada fora da câmera durante o
carregamento e o áudio é preparado na inicialização. O tween de 150 ms
leva a chama a uma escala final explícita. `tests/playthrough.tscn`
confirma o aviso, a escala final e o respawn do primeiro checkpoint da
ponte. Esta medição por software não mostrou redução no tempo de quadro
do checkpoint. O áudio Dummy e o renderizador por software deixam em
aberto o efeito dessas mudanças no aparelho.

## Áudio e resposta ao impacto

`tests/audio.tscn` verifica os WAVs e fallbacks, o sorteio sem repetição, as seis alturas da moeda, o teto da cadeia, o reinício após 650 ms e as rotas de áudio. Passe `-- --listen` ao abrir a cena sem `--headless` para ouvir a sequência.

`tests/playthrough.tscn` verifica a prioridade das vozes do pool, os buses, o
loop da fase, o jingle de vitória e o fim do hit-stop com impactos
sobrepostos e o menu pausado. Dois stomps verificam o congelamento durante
o impacto de 50 ms e comparam o ápice com o botão de pulo solto e segurado.
`tests/movement.tscn` verifica o hit-stop do ground pound.
`tests/enemies.tscn` valida a pausa de impacto e a transição musical do Guardião.

## Entrada do Mirante

`tests/expansion.tscn` verifica a remoção das duas placas de combate na
entrada do Mirante e a presença das demais. O percurso usa impacto vertical
nos espinhos e salta sobre o Casco de Pedra, com o Flyer ativo e sem perder
vida no desafio combinado.

## Caminho dos Ventos, Ruínas das Cascatas e Corredor de Espinhos

`tests/expansion.tscn` percorre do mirante à nova arena com as ações do
jogador. O teste usa as plataformas móveis e o poste, pisa na plataforma
que cai, pega o coração e coleta os três novos tesouros. Também derruba
espinhos e um Casco de Pedra com impacto vertical, usa o caminho alto do
corredor e atravessa a rampa dos barris e o vão do canhão.

Uma tentativa adicional espera a plataforma da cascata cair e voltar, e
confirma o acesso ao checkpoint pelos degraus de recuperação. O teste
ativa os quatro checkpoints a partir do Caminho dos Ventos, incluindo o
novo marco na ilha WindRest. Simula quedas ali e na arena para verificar
os respawns e percorre a CloudNook e o acesso ao poste após o novo marco.
Também verifica o cristal final, a gravação da conclusão e do recorde e
a ausência dos tesouros já coletados na nova partida. Uma execução
automatizada fez o percurso do mirante à arena, com os três tesouros, em
cerca de 46 s de jogo.

## Cronômetro e parciais

`tests/playthrough.tscn` verifica que o cronômetro avança em jogo, congela
na pausa e na conclusão e zera em uma nova partida. O melhor tempo é lido
de volta do disco após conclusões com tempos melhores e piores. O teste
em debug também lê `user://run_log.txt` e confere a data, o total e as
parciais. `tests/expansion.tscn` verifica a ordem das parciais na rota e a
exibição de tempo e moedas no resultado.

Os tempos são de execuções automatizadas do Godot 4.7.2 em modo headless.
O ritmo da fase não foi medido com jogadores em aparelhos.

## Luta do Guardião

`tests/enemies.tscn` verifica os flashes e a pausa antes de saltos e investidas,
a câmera e o HUD, a derrota e a sequência cristal–jingle. O teste simula a
morte por contato com o Guardião, confirma o respawn e reativa o mesmo chefe.
Também verifica que o Casco de Pedra resiste a pisão e rolo e morre com o
impacto vertical. `tests/expansion.tscn` confirma que atravessar a última ilha
sem o cristal mantém a fase em andamento.

## Revisão dos saltos e das caixas

A Travessia das Ilhas tem vãos de até 2,11 unidades entre bordas, incluindo os extremos da plataforma móvel. No início da fase, a plataforma que cai foi afastada do poste de escalada, e a plataforma orbital tem um curso menor perto dela. O teste sai do poste com um salto e confirma que a contagem da queda começa após a aterrissagem.

Os testes verificam o contato por cima, a emissão e a remoção dos estilhaços, a coleta das recompensas e a derrota das patrulhas. A primeira caixa surpresa fica em terreno livre. Uma sentinela guarda a caixa de cristal e duas patrulhas ficam nos lados da caixa do coração.

## Prado Florido

A continuação acrescenta cerca de 35 unidades de percurso horizontal entre o templo e o novo ponto de conclusão. Os três módulos de chão têm colisões sobrepostas nas junções, e as rampas ligam os dois terraços ao caminho principal.

- `tests/expansion.tscn` percorre o templo e o prado com as ações do jogador. Verifica o impacto lateral, a quebra das quatro caixas por cima, moeda, cristal, coração, a subida opcional, o checkpoint, o respawn e a nova conclusão.
- Caixas abertas continuam abertas após um respawn e voltam numa nova partida. As regras de gravação dos tesouros únicos continuam cobertas pelo teste.
- As cenas `route` e `playthrough` passaram no Godot 4.7.2, assim como a exportação com o preset Web. A composição foi inspecionada no Chromium com WebGL 2. O desempenho em celulares físicos não foi medido.

## Expansão dos Jardins Celestiais antes do Prado Florido

Validada no Godot 4.7.2 com as cenas `tests/route.tscn`, `tests/playthrough.tscn` e `tests/expansion.tscn` a 60 Hz. Cada cena usa uma pasta de dados temporária no workflow do GitHub Pages.

- O percurso original chega ao arco com a coleta azul e continua na mesma cena. Os testes de regressão cobrem movimentação, salto duplo, rolo, dano, pausa, ponte original e multitouch.
- O teste da expansão usa as ações do jogador entre os pontos de partida das duas rotas. Na travessia principal, o maior vão entre bordas é de 2,41 unidades incluindo os extremos da plataforma móvel. O salto simples a 6,6 unidades/s cobre cerca de 4,3 unidades com elevação de 0,62. Os saltos também foram percorridos com a aceleração real, partindo das áreas de pouso.
- A rota opcional inclui sete pousos, recuperação de um ponto de vida, abertura do baú e retorno à ponte. Foram validados a passagem nas ruínas, o alcance vertical da câmera, a conclusão no templo e a recuperação após quedas.
- O teste recarrega a gravação do disco e reinstancia a fase para confirmar que o cristal raro, o cristal épico e o baú não reaparecem. A conclusão continua disponível em uma nova partida.
- O preset Web produziu HTML, WASM e PCK e abriu no Chromium com WebGL 2 em modo Compatibility. Foram inspecionados os setores em viewport horizontal e verificado o toque simultâneo de movimento e salto no Chromium emulado. O desempenho e a latência do toque em aparelhos físicos não foram medidos.

## Validação do mapa original

Os resultados abaixo registram a versão anterior à expansão.

Ambiente Linux x86_64, Godot 4.7.2.stable. A cena principal foi executada em modo headless e renderizada no backend Forward Mobile com Vulkan 1.4.305 e Mesa llvmpipe. As imagens em inicio.png, ponte.png e arco.png são capturas do viewport. A janela de captura mede 960 × 540, com área lógica base de 1920 × 1080.

## Reprodução

Execute na raiz com Godot 4.7.2 disponível no PATH.

```sh
godot --headless --editor --import
godot --headless tests/playthrough.tscn
godot --headless tests/route.tscn
godot tests/captures.tscn
```

O teste de percurso usa as ações normais desde o spawn até o arco. Terminou com três vidas, cinco cristais dourados, três moedas e um cristal azul. O teste de mecânicas reposiciona o personagem em situações específicas para isolar cada comportamento. Os testes gravam preferências e recordes na pasta de dados local da aplicação. No Linux, definir XDG_DATA_HOME para uma pasta temporária isola esses dados.

| Verificação executada | Resultado observado |
|---|---|
| Importação e carregamento | Cópia em diretório separado, cache reconstruído, cena principal carregada |
| Integridade do protagonista | SHA-256 do GLB do projeto idêntico ao do anexo |
| Locomoção | Spawn no chão, aceleração até corrida, salto, salto duplo e velocidade do rolo |
| Multitouch | Dois eventos ScreenTouch enviados ao viewport, ações de direita e salto ativas simultaneamente e liberadas ao levantar os dedos |
| Ponte | Atravessada com movimento lateral contínuo. Um ressalto na junção final foi corrigido e o percurso repetido |
| Coletáveis | Area3D incrementou o contador e o cristal azul concluiu a fase |
| Checkpoint | Cruzamento registrou a segunda ilha. Queda no abismo levou o jogador de volta com vida restaurada |
| Inimigo | Dano lateral, janela de imunidade e derrota por impacto com recompensa |
| Menu e gráficos | Pausa e retomada do SceneTree, troca e gravação do perfil |
| Controles | InputMap lido pela engine para teclas físicas, direcional, analógico, botões de ação e Start |
| Apresentação | Capturas horizontais da partida, ponte e ruínas. O personagem ocupa aproximadamente um quinto da altura na partida |

O teste contínuo e as 17 verificações do teste de mecânicas passaram. A execução em tempo real terminou sem erro de script ou runtime. Em execução acelerada com --fixed-fps, o driver Dummy pode emitir um aviso de liberação de AudioStreamPlaybackWAV ao encerrar imediatamente após um efeito. A execução em tempo real foi usada para o resultado final.

Faltam medições em GPUs móveis, testes com gamepad e tela sensível ao toque físicos, pacotes assinados e validação das áreas seguras nos dois sistemas. A renderização por software permite inspecionar composição e shaders, mas não fornece um benchmark de telefone.

## Canhão Dourado do Mirante

O GLB fornecido tem uma malha única e não inclui clipes. A versão usada na fase mantém as texturas do modelo e reduz a geometria de aproximadamente 193 mil para 10 mil triângulos. A mira oscila em torno do eixo das rodas. Pulo ou Ação dispara o canhão com recuo e clarão na boca.

Godot 4.7.2 retornou código 0 em `route`, `playthrough`, `expansion`, `enemies`, `movement` e `powers`, em modo headless com dados isolados. O teste de inimigos verifica oscilação, recuo, clarão e retorno ao repouso. O teste de expansão dispara pelo controle de toque e segue para o cipó. `playthrough` e `powers` emitiram avisos de recursos ainda em uso no encerramento. Execução em aparelho e PWA não realizada.

### Barris do Mirante

O canhão aponta para a rampa quando está vazio. Os barris saem da boca na direção da mira, com clarão e recuo, e rolam pela rampa. Com o coelho embarcado, o disparo automático aguarda e o canhão volta a mirar na travessia. Barris do mesmo canhão preservam o embarque caso ainda estejam em movimento.

`route`, `playthrough`, `expansion`, `enemies`, `movement` e `powers` passaram em modo headless. O teste de inimigos verifica a origem, a direção e o efeito do disparo. O teste de expansão percorre a rampa e atravessa o vão pelo canhão.

### Coletáveis dos Jardins

O coração é recolhido mesmo com a vida cheia e respeita o limite de três pontos. A joia do baú desaparece na abertura. Bandeiras identificam os checkpoints. O cristal-guia dos Ventos acompanha a balsa, e o cristal do Mirante fica sobre a ilha de chegada.

`route`, `playthrough`, `expansion`, `enemies`, `movement` e `powers` passaram no Godot 4.7.2 em modo headless. A expansão confirmou a coleta dos dois cristais pela rota, a coleta do coração com vida cheia, a cura com vida faltando e o desaparecimento da joia do baú. A conferência visual em celular e PWA ficou pendente.


## Rolo, Guardião e Ilhas do Ocaso

Godot 4.7.2 no Linux. A suíte headless cobre a rota, a travessia, a expansão, os inimigos, o movimento, os poderes e as duas ilhas. `islands` verifica o alvo de toque da reserva em formato estreito, a pausa, a caixa de rolo, os checkpoints, o pulo na parede, a transição pelo mapa, a luta final do Ocaso e o progresso separado por ilha. Algumas cenas emitem avisos de recursos em uso no encerramento do Godot.

O preset Web foi exportado e empacotado como PWA. A página carregou no Chromium com WebGL 2, em viewport de 390 × 844, com a área segura criada e sem erros no console durante a inicialização. Os números do perfil Baixo estão em [Configuração mobile](MOBILE_OPTIMIZATION.md).

| Validação nativa | Resultado |
|---|---|
| Android | A exportação parou na configuração local do Java SDK e Android SDK, incluindo `adb` e `apksigner`. |
| iOS | A exportação parou porque o preset requer um App Store Team ID. |
| Android e iPhone reais | Assinatura, instalação, toque, áreas seguras e suspender/retomar ainda não foram verificados em aparelhos. |
