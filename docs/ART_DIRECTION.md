# Jardins Celestiais

A imagem oficial organiza o caminho entre uma árvore vermelha que emoldura a partida e um arco de pedra elevado que enquadra o objetivo. A ponte estreita deixa o céu visível por baixo dos pés. Os tons quentes das tábuas e dos cristais dourados destacam o percurso sobre as quedas azuis. Ilhas menores, cachoeiras e ruínas em profundidade sugerem outras áreas exploráveis.

A implementação distribui essa composição por três enquadramentos jogáveis. A perspectiva lateral com FOV de 39° produz paralaxe real. O detalhe de rochas, folhagem e madeira combina geometria irregular, cor por vértice e variação procedural de superfície. A vegetação dos módulos recebe deslocamento de vento. A água usa faixas animadas, espuma nas extremidades e partículas junto à queda principal. As nuvens usam planos com borda translúcida e movimento de contorno.

| Área inicial | Ponte | Arco |
|---|---|---|
| ![Área inicial](inicio.png) | ![Ponte](ponte.png) | ![Arco](arco.png) |

As capturas são da execução no Godot. A copa, as rochas e o acabamento das ruínas ainda apresentam facetas visíveis. A ilustração oficial tem folhagem mais densa, rocha esculpida e texturas pintadas mais detalhadas.


## Perfis e Ilhas do Ocaso

O perfil Médio preserva a camada distante de nuvens com densidade reduzida e usa sete partículas na cascata principal. O Alto mostra a nuvem adicional, a espuma na base e o musgo pendente e usa doze partículas. O Baixo mantém o contorno da cascata, a espuma no topo e o primeiro plano, com as nuvens distantes e as partículas de spray ocultas.

As Ilhas do Ocaso usam fundo índigo, iluminação âmbar e plataformas frias. Os rastejantes usam o modelo Grumpy Gloop, com textura roxa e silhueta baixa nos dois cenários.
