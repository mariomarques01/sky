# Android e iOS

O projeto usa o renderizador Mobile, área lógica 1920 × 1080, orientação horizontal e expansão para outras proporções. A interface converte a área segura do dispositivo em coordenadas do viewport. Cada dedo pode manter uma ação independente e deslizar para outra. O jogo usa uma luz direcional. As ilhas distantes possuem malhas menores, sem colisões, e a importação de cenas gera LODs quando a geometria permite.

| Perfil | Escala interna | Sombra direcional | Custo ambiental |
|---|---:|---|---|
| Baixo | 65% | Desligada | Água simples, sem névoa de partículas da queda, sem motas e camada adicional de nuvens |
| Médio | 82% | Até 18 unidades | Água completa e camadas de nuvens |
| Alto | 100% | Até 35 unidades | Detalhe ambiental completo |

As flores são distribuídas em quatro MultiMeshes com alcance de visibilidade de 33 unidades. A ponte separa as colisões do balanço visual. O personagem preserva a malha original e as texturas usam compressão de VRAM e mipmaps. O frustum culling da engine opera sobre as instâncias. O cenário aberto oferece pouca oclusão estável. O pequeno número de coletas únicas permite liberar o efeito de cada coleta ao terminar.

Os presets de exportação incluem Android ARM64 e iOS. Para gerar um pacote, instale os templates correspondentes à versão do Godot. Android requer SDK/JDK configurados. A distribuição iOS requer macOS, Xcode, equipe de desenvolvimento e assinatura. A medição de 60 FPS requer aparelhos físicos e deve incluir aquecimento, resolução nativa, memória de texturas e o custo de overdraw das nuvens.


## Perfil Baixo no Godot 4.7.2

Medição de 75 quadros por tomada nas Cascatas, janela de 960 × 540, perfil Baixo e renderização Compatibility. X11 virtual e Mesa llvmpipe (quatro threads), com renderização por software. Os tempos de renderização vêm dos contadores de CPU e GPU do viewport do Godot. Nesta máquina, a coluna GPU representa o rasterizador por software. As duas colunas de memória vêm dos contadores do Godot e podem se sobrepor no driver de software.

| Tomada | Quadro mediana / p90 | Render CPU mediana | Render GPU mediana | Memória estática | Memória de vídeo |
|---|---:|---:|---:|---:|---:|
| Oeste | 69,25 / 97,56 ms | 50,91 ms | 59,36 ms | 58,02 MiB | 42,39 MiB |
| Leste | 73,20 / 95,34 ms | 57,96 ms | 61,24 ms | 58,05 MiB | 42,39 MiB |

Execute `godot --rendering-method gl_compatibility tests/captures.tscn -- --cascades --benchmark-low` em uma sessão gráfica para repetir. Ainda é necessário medir CPU, GPU e memória em Android e iOS.

O explorador usa os LODs gerados na importação do GLB. O viés de LOD é 0,45 no Baixo, 0,8 no Médio e 1 no Alto. Esses níveis reutilizam a malha importada, seu esqueleto e seus UVs. A diferença de silhueta e custo do explorador em um celular ainda requer comparação no aparelho.
