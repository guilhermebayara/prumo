# Brief: funções do Torno

Escopo aprovado pelo Gui em 07/12/2026 ("podemos seguir com tudo"). Hoje ele usa o ImageOptim para imagem e o HandBrake para vídeo; o Torno passa a cobrir os dois e o que fica entre eles nas festas e eventos.

Ordem abaixo é a prioridade proposta. O recorte da primeira versão sai quando a Oficina voltar (painel, "A construir").

## 1. Perfis de tela

Receitas por aparelho de destino: telão de LED (players Novastar e parecidos), TV via USB, projetor, VJ.

Nas palavras do Gui: "a questão dos telões é mais de codec mesmo, o resto já fica resolvido no export do arquivo com formato, resolução. mas em alguns precisamos passar pra mpeg4".

- O foco do perfil é o codec. Resolução e formato de quadro continuam vindo do export do arquivo.
- Além de H.264, o perfil precisa oferecer MPEG-4 Part 2 para os aparelhos que só aceitam ele.
- O que costuma travar e o perfil resolve: HEVC do iPhone, HDR e 10 bits, taxa de quadros variável, rotação só em metadado, áudio fora de AAC 48 kHz.

## 2. Raio-x antes de converter

Lê cada arquivo e diz se passa no perfil escolhido e, se não passa, por quê. Só converte o que precisa; o resto segue intacto.

## 3. Preparar o pendrive

Copia sem os arquivos ocultos do Mac (._ e .DS_Store), numera os nomes na ordem de exibição, avisa quando o pendrive é FAT32 e há arquivo acima de 4 GB, e ejeta.

Escreve no pendrive e pode sobrescrever: pede revisão de outra família (CLAUDE.md, "Fluxo").

## 4. Paridade com o ImageOptim

Otimização sem perda de verdade e HEIC para JPEG das fotos que chegam de convidados e clientes.

## 5. Loop e playlist

Imagem ou logo virando vídeo em loop de N segundos. Vários clipes juntos em um arquivo único.

## 6. Volume igual entre clipes

Normaliza o áudio dos clipes de um lote.

## 7. Entrega ao cliente

Renomear em lote, marca d'água, compactado dividido para envio.
