# Ferramentas embutidas no Prumo

Pesquisa de 09/12/2026, com base nas [decisões de 07/12](../decisoes.md), no [brief de funções](funcoes.md) e na [configuração do app](../../project.yml).

## Resumo

Embutir `ffmpeg` e `ffprobe` 9.1 como executáveis arm64 separados em `Contents/Helpers`. Compilar as bibliotecas do FFmpeg sob LGPL 2.1 ou posterior e ligá-las estaticamente aos próprios executáveis. O Swift chama os dois por caminho absoluto. Isso mantém a integração em argumentos, arquivos e progresso, dispensa dylibs do FFmpeg dentro do processo do Prumo e facilita reproduzir o build e distribuir seu fonte. H.264 e HEVC saem pelo VideoToolbox, AAC pelo codificador nativo do FFmpeg e MPEG-4 Part 2 pelo `mpeg4`. A entrega local atual comporta assinatura ad hoc com hardened runtime.

Começar com **oxipng** para PNG e **jpegtran do libjpeg-turbo** para JPEG. Para cobrir a faixa de formatos do ImageOptim, acrescentar **Gifsicle** para GIF quando estiver definida a forma de distribuição da ferramenta GPL e **SVGO** em JavaScriptCore, com regras conservadoras, para SVG. WebP é uma extensão: usar **libwebp** para WebP estático já lossless e para remover metadados no contêiner sem recodificar. O otimizador recebe uma cópia ou a saída do ImageIO em pasta temporária e só entrega ao motor um candidato conferido. Cada formato precisa verificar o efeito de “Manter” e “Remover” antes de publicar a saída.

**Decisões do Gui.** Antes de distribuir, escolher o canal. A recomendação para a primeira distribuição a terceiros é Developer ID com notarização fora da App Store. Se a Mac App Store entrar no plano, confirmar cedo o modelo de distribuição LGPL, o sandbox e o tratamento de GIF. Para telão, confirmar os modelos e manuais que exigem MPEG-4 Part 2, o contêiner e a tag. Uma receita só deve ganhar o nome de um aparelho depois de tocar nele. No Mac do ensaio, o ImageIO não anunciou escrita de WebP. A conversão segue pelo motor atual, que consulta os formatos graváveis.

## 1. Licença do FFmpeg

**Fonte.** O FFmpeg usa LGPL 2.1 ou posterior no build aqui proposto. Use `--disable-gpl --disable-nonfree --disable-version3 --disable-autodetect` e habilite explicitamente as integrações desejadas. Os três primeiros mantêm desativadas as opções que mudam a licença ou tornam um binário não redistribuível. O último evita descobrir dependências por acaso. As opções de licença têm padrão desativado e vale explicitá-las. Conferir `CONFIG_GPL`, `CONFIG_NONFREE` e `CONFIG_VERSION3` no build, a licença em `-L` e as dependências Mach-O com `otool -L`. O fonte também identifica avisos específicos, como o crédito à Independent JPEG Group para a distribuição apenas em executável de código derivado dela. [Licença e checklist do FFmpeg](https://ffmpeg.org/legal.html) · [Licenças do fonte 9.1](https://github.com/FFmpeg/FFmpeg/blob/n9.1/LICENSE.md) · [configure 9.1](https://github.com/FFmpeg/FFmpeg/blob/n9.1/configure)

| O que fica de fora | O que o Prumo usa |
| --- | --- |
| `libx264` e `libx265` exigem GPL no build integrado ao FFmpeg. | `h264_videotoolbox` e `hevc_videotoolbox` com hardware obrigatório. |
| `libxvid` exige GPL. `librubberband`, `libvidstab`, `frei0r` e `libdvdread` são outros exemplos que o configure põe atrás de GPL. | `mpeg4` nativo para MPEG-4 Part 2, inclusive quando o aparelho requer a tag de contêiner `xvid`. |
| `libfdk_aac` fica de fora por escolha explícita de dependências. No 9.1, o configure exige `--enable-nonfree` para a combinação com GPL. O próprio FFmpeg considera a combinação só LGPL provavelmente compatível. OpenSSL também fica de fora. | `aac` nativo em AAC-LC. `aac_at` do AudioToolbox também fica disponível neste build, sujeito ao que o framework oferecer. |
| Dependências que exigem versão 3, como `libopencore_amrnb`, `libvo_amrwbenc` e `liblensfun`. | Nenhuma delas é necessária para as receitas deste brief. |

[configure 9.1](https://github.com/FFmpeg/FFmpeg/blob/n9.1/configure) · [Licenças do fonte 9.1](https://github.com/FFmpeg/FFmpeg/blob/n9.1/LICENSE.md) · [Encoders do FFmpeg](https://ffmpeg.org/ffmpeg-codecs.html)

**Distribuição.** Para cada release que sai do Mac do Gui, incluir avisos de autoria, o texto integral da LGPL 2.1 e um endereço estável para o código correspondente aos binários, com o tarball exato, patches aplicados, arquivos de interface associados e scripts de compilação e instalação pertinentes, incluindo flags e versão do SDK. Preservar os termos do componente e a permissão de redistribuí-lo nos termos da LGPL. A recomendação é oferecer o download do fonte junto ao do app, com vínculo por versão. A LGPL §4 prevê acesso equivalente ao fonte quando o código objeto é oferecido para download em local designado. A oferta escrita de pelo menos três anos é uma alternativa prevista na §6(c) para o material que essa seção exige em um combinado. Um link genérico para o upstream não identifica o que foi entregue. O checklist recomenda também a atribuição no app, nas páginas de download e nos termos aplicáveis. Uso privado e entrega a terceiros têm efeitos distintos na licença. [LGPL 2.1, §§1, 2, 4, 6 e 10](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.en.html#SEC1) · [Checklist do FFmpeg](https://ffmpeg.org/legal.html#License-Compliance-Checklist)

| Integração | Consequência para o Prumo fechado |
| --- | --- |
| Swift ligado a `libavcodec.dylib` e às demais bibliotecas | Aplicam-se as condições da LGPL §6 ao combinado. Dar aviso e cópia da licença e permitir modificação para uso próprio e engenharia reversa para depurá-la. Para usar a alternativa da §6(b), o mecanismo de ligação compartilhada precisa funcionar com uma biblioteca modificada que seja compatível na interface. Só empacotar um `.dylib` assinado não prova isso. Com ligação estática ao app ou sem substituição viável, considerar §6(a) com fonte da biblioteca e material do aplicativo suficiente para religar, inclusive objetos se couber. A assinatura selada e o Library Validation precisam entrar nessa avaliação. |
| Swift chama `ffmpeg` e `ffprobe` como programas independentes | A entrega do FFmpeg continua sujeita à LGPL. O combinado em cada CLI e o material de reconstrução ficam no próprio fonte do FFmpeg. A leitura recomendada é de programas separados quando a comunicação usa a CLI pública, arquivos de mídia, texto e JSON, sem código ligado ao Swift. O mesmo pacote de distribuição, por si só, não estende a LGPL ao Prumo. O grau de acoplamento também conta. |

[LGPL 2.1, §§2, 5 e 6](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.en.html#SEC1) · [FAQ GNU sobre agregação e programas separados](https://www.gnu.org/licenses/gpl-faq.html#MereAggregation) · [Apple sobre selagem de código interno](https://developer.apple.com/library/archive/technotes/tn2206/)

**Recomendação para o Prumo.** Usar os executáveis independentes com os avisos, o fonte correspondente e instruções para reconstruir e rodar cada CLI separadamente. Evitar termos que restrinjam direitos da LGPL, inclusive os da §6 quando aplicável. Rever os termos de distribuição e patentes de codecs antes de oferecer o app a terceiros. A licença do código e os direitos sobre padrões de vídeo são questões distintas. [Checklist e perguntas sobre patentes do FFmpeg](https://ffmpeg.org/legal.html) · [LGPL 2.1, §11](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.en.html#SEC1)

## 2. Build reproduzível

A lista do macOS 27 Golden Gate inclui somente Macs com Apple silicon, inclusive o MacBook Neo com A18 Pro. Para o mínimo 27.0 em `project.yml`, basta arm64. A série estável mais nova consultada foi **FFmpeg 9.1 Gauss**, lançada em 20/11/2026. Fixar essa versão e repetir o procedimento com novo pin ao adotar atualização da série. [Macs compatíveis segundo a Apple](https://support.apple.com/en-us/127255) · [Lançamentos do FFmpeg](https://ffmpeg.org/download.html#releases)

Proposta de `Ferramentas/build-ffmpeg.sh`, para executar em shell arm64 com Xcode e GnuPG instalados. Recebe o diretório novo onde deposita os artefatos e aceita `PRUMO_BUILD_JOBS` para limitar o paralelismo. Usar Xcode 27.2 com SDK 27.2 para reproduzir o ambiente verificado. A verificação usa a assinatura OpenPGP clássica e confere o fingerprint divulgado pelo FFmpeg. SDK e compilador entram no registro do build. Para reproduzir o binário de uma release com precisão, guardar também o script efetivamente usado e a versão completa do Xcode. [Verificação dos lançamentos](https://ffmpeg.org/download.html#release_verification) · [configure 9.1](https://github.com/FFmpeg/FFmpeg/blob/n9.1/configure)

```bash
#!/bin/bash
set -euo pipefail
umask 077

[[ "$(uname -m)" == arm64 ]] || { echo 'Use um shell arm64.' >&2; exit 1; }
[[ $# == 1 ]] || { echo 'Informe um diretório de saída novo.' >&2; exit 1; }
command -v gpg >/dev/null
version=9.1
archive="ffmpeg-${version}.tar.xz"
sha256=1a4d394ae63d190a526cd052eb4415c156b5c5e2df37efab41a7de0b8fde2433
fingerprint=FCF986EA15E6E293A5644F10B4322F04D67658D8
work="$(mktemp -d "${TMPDIR:-/tmp}/prumo-ffmpeg.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
mkdir -- "$1"
out="$(cd -- "$1" && pwd -P)"
cd "$work"

base=https://ffmpeg.org/releases
/usr/bin/curl -fLsS -o "$archive" "$base/$archive"
/usr/bin/curl -fLsS -o "$archive.asc" "$base/$archive.asc"
/usr/bin/curl -fLsS -o upstream.asc https://ffmpeg.org/ffmpeg-devel.asc
printf '%s  %s\n' "$sha256" "$archive" | /usr/bin/shasum -a 256 -c -
mkdir gpg
gpg --homedir "$work/gpg" --batch --import upstream.asc
gpg --homedir "$work/gpg" --batch --export "$fingerprint" > "$work/ffmpeg.gpg"
test -s "$work/ffmpeg.gpg"
gpg --homedir "$work/gpg" --batch --no-default-keyring \
  --keyring "$work/ffmpeg.gpg" --verify "$archive.asc" "$archive"
/usr/bin/tar -xJf "$archive"
cd "ffmpeg-$version"

export MACOSX_DEPLOYMENT_TARGET=27.0
export SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"
flags=(
  --arch=arm64 --target-os=darwin --cc="$(xcrun --find clang)"
  --extra-cflags="-arch arm64 -mmacosx-version-min=27.0"
  --extra-ldflags="-arch arm64 -mmacosx-version-min=27.0"
  --disable-gpl --disable-nonfree --disable-version3 --disable-autodetect
  --enable-static --disable-shared --disable-debug --disable-doc
  --disable-ffplay --disable-avdevice --disable-network --disable-protocols
  --enable-protocol=file,pipe --enable-ffmpeg --enable-ffprobe
  --enable-videotoolbox --enable-audiotoolbox --enable-zlib
)
./configure "${flags[@]}"
/usr/bin/make -j "${PRUMO_BUILD_JOBS:-$(sysctl -n hw.logicalcpu)}" ffmpeg ffprobe

for flag in GPL NONFREE VERSION3; do
  /usr/bin/grep -qx "#define CONFIG_$flag 0" config.h
done
for tool in ffmpeg ffprobe; do
  [[ "$(xcrun lipo -archs "$tool")" == arm64 ]]
  "./$tool" -L > "$work/$tool-license.txt" 2>&1
  /usr/bin/grep -qi 'Lesser General Public' "$work/$tool-license.txt"
  xcrun otool -L "$tool"
done
./ffmpeg -hide_banner -encoders > "$work/encoders.txt"
for encoder in h264_videotoolbox hevc_videotoolbox mpeg4 aac aac_at; do
  /usr/bin/grep -Eq "[[:space:]]${encoder}[[:space:]]" "$work/encoders.txt"
done
./ffmpeg -hide_banner -protocols
/usr/bin/install -m 0755 ffmpeg ffprobe "$out"
/bin/cp COPYING.LGPLv2.1 LICENSE.md "$work/$archive" "$work/$archive.asc" "$out"
{
  xcodebuild -version
  xcrun --sdk macosx --show-sdk-version
  printf 'MACOSX_DEPLOYMENT_TARGET=%s\n' "$MACOSX_DEPLOYMENT_TARGET"
  printf './configure'
  printf ' %q' "${flags[@]}"
  printf '\n'
} > "$out/build.txt"
/usr/bin/stat -f '%N: %z bytes' "$out/ffmpeg" "$out/ffprobe"
```

Copiar para o app somente os dois Mach-O e os avisos da distribuição. Guardar o tarball e o registro ao lado dos artefatos da release. O build mantém os decodificadores, filtros e contêineres padrão permitidos pela licença para preservar a variedade de entradas. Usa apenas os protocolos `file` e `pipe`, e os vínculos dinâmicos esperados apontam para o sistema, inclusive os frameworks da Apple e zlib. Conferir a lista completa de `otool -L` e rejeitar caminhos de Homebrew, de build ou dylibs de terceiros. A versão mínima consta em `xcrun vtool -show-build`. Neste Mac, antes da assinatura final, `ffmpeg` ficou com 22.314.968 bytes e `ffprobe` com 22.105.912 bytes. São **44,4 MB** no total (42,4 MiB), fora avisos e otimizadores. O fonte compactado ocupa cerca de 12,6 MB. [configure 9.1](https://github.com/FFmpeg/FFmpeg/blob/n9.1/configure)

## 3. Pacote, assinatura e distribuição

**Estrutura recomendada.** Colocar os CLIs em `Prumo.app/Contents/Helpers/` e os textos de licença em `Contents/Resources/Licencas/`. A Apple também admite `Contents/MacOS/` para ferramentas auxiliares e usa esse caminho em seu exemplo de Copy Files no Xcode. Se houver dylibs, cabem em `Contents/Frameworks/`, com referências de carga relativas ao pacote, conferidas antes de assinar. [Locais oficiais em um bundle](https://developer.apple.com/documentation/bundleresources/placing-content-in-a-bundle) · [Exemplo de helper da Apple](https://developer.apple.com/documentation/xcode/embedding-a-helper-tool-in-a-sandboxed-app)

**Hoje.** Copiar, dar permissão de execução e assinar cada Mach-O interno antes de o Xcode assinar o app. No build local, usar a identidade ad hoc `-`, com `--options runtime --timestamp=none` e identificador distinto por helper. Os CLIs de vídeo e imagem deste plano não precisam de entitlements especiais no app local sem sandbox. Manter as proteções padrão do hardened runtime. Se um otimizador trouxer dylibs próprias, o build de distribuição deve assiná-las com a identidade apropriada e verificar o carregamento sob Library Validation. Usar `--deep` para verificar o pacote, preservando a assinatura individual de cada componente. [Assinatura de distribuição, ordem e Library Validation](https://developer.apple.com/documentation/xcode/creating-distribution-signed-code-for-the-mac) · [Hardened Runtime](https://developer.apple.com/documentation/security/hardened-runtime) · [TN2206](https://developer.apple.com/library/archive/technotes/tn2206/)

```bash
# Na fase de build, após a cópia e antes da assinatura do app.
for tool in ffmpeg ffprobe; do
  codesign --force --sign - --options runtime --timestamp=none \
    --identifier "${PRODUCT_BUNDLE_IDENTIFIER}.$tool" \
    "${TARGET_BUILD_DIR}/${CONTENTS_FOLDER_PATH}/Helpers/$tool"
done

# Depois que o Xcode assinar o app. APP é o caminho absoluto do .app.
codesign --verify --deep --strict --verbose=2 "$APP"
codesign -d --verbose=4 "$APP/Contents/Helpers/ffmpeg"
```

**Developer ID.** Assinar por dentro e depois por fora com `Developer ID Application`, timestamp seguro e hardened runtime. O perfil de distribuição precisa sair sem `get-task-allow`. Enviar ZIP, DMG ou PKG ao notário com `xcrun notarytool submit ... --wait`, verificar a resposta e aplicar o ticket com `xcrun stapler staple` ao app ou ao contêiner aceito. Para ZIP, grampear o app antes de recriar o ZIP. Conferir com `stapler validate` e testar o download em um Mac com Gatekeeper. Um instalador PKG para fora da loja usa também a identidade `Developer ID Installer` para o pacote. Nenhuma dessas etapas é necessária para a compilação local ad hoc. [Notarização da Apple](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) · [Problemas comuns de notarização](https://developer.apple.com/documentation/security/resolving-common-notarization-issues)

**Mac App Store.** Usar Archive e a distribuição App Store Connect do Xcode, com identidade de distribuição e App Sandbox. O app recebe `com.apple.security.app-sandbox` e os acessos de arquivo que precisar, por exemplo `com.apple.security.files.user-selected.read-write` para destinos autorizados pela pessoa. Para um CLI filho com sandbox herdado, a Apple documenta exatamente as duas chaves de sandbox `com.apple.security.app-sandbox` e `com.apple.security.inherit` no helper, sem `get-task-allow`. O exemplo oficial de ferramenta externa usa assinatura de preparação e Code Sign On Copy. A herança cobre direitos estáticos. Para direitos concedidos em execução via painel de abertura ou bookmark, usar cópia no contêiner do app ou descritor já aberto. Testar leitura, destinos e pendrives com um Archive exportado. As ferramentas precisam fazer parte do app submetido e encerrar com o trabalho ou com o app. [Exemplo oficial com ferramenta externa](https://developer.apple.com/documentation/xcode/embedding-a-helper-tool-in-a-sandboxed-app) · [Herança e acesso a arquivos](https://developer.apple.com/library/archive/documentation/Miscellaneous/Reference/EntitlementKeyReference/Chapters/EnablingAppSandbox.html) · [App Store Review Guidelines, 2.4.5 e 2.5.2](https://developer.apple.com/app-store/review/guidelines/)

**Aceitação pela loja.** As regras públicas admitem a estrutura de helper embutido e não listam a LGPL como motivo de rejeição. A EULA padrão da Apple ressalva permissões da licença de componentes abertos em sua cláusula sobre modificação e engenharia reversa. Isso deixa a porta aberta para submissão, com risco de revisão e de compatibilidade entre os termos efetivos da loja, a assinatura e os direitos da LGPL. Não encontrei compromisso público da Apple de aprovar um app fechado com este build ou decisão aplicável ao Prumo. A aprovação da loja também não comprova cumprimento da licença. Antes da submissão, revisar as §§6, 10 e 11 e a EULA com quem responder pela distribuição, testar o pacote exportado e explicar o helper e o acesso ao fonte nas notas da revisão. A recomendação é evitar a ligação do Swift a dylibs LGPL dentro do app da loja e manter Developer ID como caminho de distribuição independente. [EULA padrão da Apple](https://www.apple.com/legal/macapps/dev/stdeula/) · [App Store Review Guidelines, 2.4.5, 2.5.2 e 5.2](https://developer.apple.com/app-store/review/guidelines/) · [LGPL 2.1](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.en.html#SEC1)

## 4. Receitas de vídeo e raio-x

Os valores de telão abaixo são pontos de partida a validar no firmware de destino. A resolução do export é mantida, com dimensões pares exigidas para o perfil 4:2:0 proposto. Conferir resolução e nível antes de codificar. Se a receita exigir alteração de resolução ou dimensão ímpar, reportar essa incompatibilidade ao motor para tratamento pelo perfil. Para Instagram, o exemplo supõe um export SDR progressivo de até 1080 × 1920 a 30 fps, idealmente 9:16 para Reels. A documentação do endpoint pede H.264 ou HEVC progressivo com GOP fechado e 4:2:0, 23 a 60 fps, AAC mono ou estéreo até 48 kHz a 128 kb/s e vídeo VBR de até 25 Mb/s. O endpoint também pede MOV ou MP4 com `moov` no início, sem edit lists, com duração entre 3 segundos e 15 minutos e tamanho de até 300 MB. Conferir o tamanho efetivo, sobretudo em clipes longos, e ajustar o bitrate ao orçamento de bytes. Para entrada entrelaçada, verificar `field_order` e desentrelaçar antes de `fps`. [Especificações de Reels no endpoint da Meta](https://developers.facebook.com/documentation/instagram-platform/instagram-graph-api/reference/ig-user/media#reel-specifications)

Em todos os exemplos, `$IN` aponta para a entrada absoluta e `$OUT` é um nome exclusivo na pasta temporária. `-hide_banner` reduz ruído, `-loglevel warning` preserva avisos e erros, `-nostdin` desliga interação, `-n` veda sobrescrita, `-nostats` desativa a linha de terminal e `-progress pipe:1` fornece eventos para o motor. `-map 0:V:0` escolhe o primeiro vídeo real, excluindo capas. `-map '0:a:0?'` escolhe o primeiro áudio se presente. `fps=30` ou `fps=25` retima quadros para a cadência do perfil, com `-fps_mode cfr` na saída. `format=yuv420p` negocia 4:2:0 planar de 8 bits. Para HDR, substituir o filtro conforme a tabela mais abaixo. `-c:a aac -profile:a aac_low -ar 48000 -ac 2 -b:a 128k` produz AAC-LC estéreo a 48 kHz com alvo de 128 kb/s. `-f mp4` explicita o contêiner e `+faststart` põe o índice `moov` no começo para leitura progressiva, por meio de uma segunda passagem no arquivo. [CLI do FFmpeg](https://ffmpeg.org/ffmpeg.html) · [Filtros](https://ffmpeg.org/ffmpeg-filters.html) · [Muxer MOV/MP4](https://ffmpeg.org/ffmpeg-formats.html#mov_002c-mp4_002c-ismv)

### H.264 por VideoToolbox para Instagram

```bash
ffmpeg -hide_banner -loglevel warning -nostdin -nostats -progress pipe:1 -n \
  -i "$IN" -map 0:V:0 -map '0:a:0?' -vf 'fps=30,format=yuv420p' -fps_mode cfr \
  -c:v h264_videotoolbox -allow_sw 0 -profile:v high -level:v 4.1 \
  -b:v 8M -maxrate:v 12M -g 60 -bf 0 \
  -c:a aac -profile:a aac_low -ar 48000 -ac 2 -b:a 128k \
  -avoid_negative_ts disabled -use_editlist 0 -movflags +faststart -f mp4 "$OUT"
```

High 4.1 é o ponto de partida para 1080 × 1920 a 30 fps. Os 8 Mb/s de alvo e 12 Mb/s de limite solicitado deixam margem em relação ao teto da Meta. O GOP solicitado de 60 quadros corresponde a dois segundos. `-bf 0` elimina quadros B. Para validar GOP fechado, conferir se os pontos periódicos de acesso são IDR no bitstream. `-use_editlist 0` suprime a edit list do muxer. `-avoid_negative_ts disabled` desativa o deslocamento automático de timestamps, que no ensaio alongou o primeiro quadro por causa do priming do AAC. O exemplo parte de áudio e vídeo alinhados. Conferir sincronização no início, especialmente em entradas com atraso intencional de uma trilha, que pode precisar ser materializado no áudio ou no vídeo antes do mux. `-allow_sw 0` exige o encoder de hardware. `-maxrate:v` pede a propriedade de limite do VideoToolbox numa janela de um segundo. Conferir o fluxo real se houver teto rígido. Fixar um bitrate facilita o dimensionamento do arquivo. Como opção de qualidade para testes, VideoToolbox tem `-q:v` em configurações suportadas, com semântica própria do encoder. CRF e presets de x264 ou x265 não se aplicam. [Implementação do VideoToolbox no FFmpeg 9.1](https://github.com/FFmpeg/FFmpeg/blob/n9.1/libavcodec/videotoolboxenc.c) · [Opções do muxer MP4](https://ffmpeg.org/ffmpeg-formats.html)

### H.264 por VideoToolbox para telão

```bash
ffmpeg -hide_banner -loglevel warning -nostdin -nostats -progress pipe:1 -n \
  -i "$IN" -map 0:V:0 -map '0:a:0?' -vf 'fps=30,format=yuv420p' -fps_mode cfr \
  -c:v h264_videotoolbox -allow_sw 0 -profile:v baseline -level:v 4.0 \
  -bf 0 -b:v 6M -maxrate:v 8M -g 30 \
  -c:a aac -profile:a aac_low -ar 48000 -ac 2 -b:a 128k \
  -movflags +faststart -f mp4 "$OUT"
```

Baseline 4.0 e `-bf 0` são uma escolha conservadora inicial até 1920 × 1080 a 30 fps. O alvo de 6 Mb/s, o limite solicitado de 8 Mb/s e o GOP de cerca de um segundo são valores para ensaio. Perfil, nível, taxa de quadros, dimensões, bitrate e áudio devem seguir o manual do aparelho quando ele os especificar. Conferir o perfil e o nível emitidos, pois o FFmpeg pode avisar e seguir com outra combinação se a propriedade do VideoToolbox for recusada. [Implementação do VideoToolbox no FFmpeg 9.1](https://github.com/FFmpeg/FFmpeg/blob/n9.1/libavcodec/videotoolboxenc.c) · [Especificação H.264, limites de nível no Anexo A](https://www.itu.int/rec/T-REC-H.264)

### HEVC por VideoToolbox

```bash
ffmpeg -hide_banner -loglevel warning -nostdin -nostats -progress pipe:1 -n \
  -i "$IN" -map 0:V:0 -map '0:a:0?' -vf 'fps=30,format=yuv420p' -fps_mode cfr \
  -c:v hevc_videotoolbox -allow_sw 0 -profile:v main \
  -b:v 5M -maxrate:v 8M -g 60 -tag:v hvc1 \
  -c:a aac -profile:a aac_low -ar 48000 -ac 2 -b:a 128k \
  -movflags +faststart -f mp4 "$OUT"
```

Main é o perfil de 8 bits deste export SDR. `hvc1` é a tag MP4 recomendada para a reprodução no ecossistema Apple. O wrapper escolhe nível automaticamente para HEVC. Conferir o nível e a tag de saída se houver teto no receptor. Alvo de 5 Mb/s, limite solicitado de 8 Mb/s e GOP de dois segundos são ponto de partida. No 9.1 o wrapper pode continuar em HEVC mesmo que o VideoToolbox recuse a propriedade de limite de taxa. Para destino explicitamente Main10, o perfil e o formato seriam `-profile:v main10` e `p010le`, com tratamento de cor e verificação próprios. [Implementação do VideoToolbox no FFmpeg 9.1](https://github.com/FFmpeg/FFmpeg/blob/n9.1/libavcodec/videotoolboxenc.c) · [Apple sobre tags HEVC](https://developer.apple.com/documentation/http-live-streaming/hls-authoring-specification-for-apple-devices)

### MPEG-4 Part 2 para telão legado

```bash
ffmpeg -hide_banner -loglevel warning -nostdin -nostats -progress pipe:1 -n \
  -i "$IN" -map 0:V:0 -map '0:a:0?' -vf 'fps=25,format=yuv420p' -fps_mode cfr \
  -c:v mpeg4 -profile:v 0 -q:v 3 -bf 0 -g 25 \
  -c:a aac -profile:a aac_low -ar 48000 -ac 2 -b:a 128k \
  -movflags +faststart -f mp4 "$OUT"
```

```bash
# Variante para aparelho que exige AVI com FourCC xvid. Exemplo de vídeo silencioso.
ffmpeg -hide_banner -loglevel warning -nostdin -nostats -progress pipe:1 -n \
  -i "$IN" -map 0:V:0 -vf 'fps=25,format=yuv420p' -fps_mode cfr \
  -c:v mpeg4 -profile:v 0 -q:v 3 -bf 0 -g 25 -an -vtag xvid -f avi "$OUT"
```

`-c:v mpeg4` usa o encoder nativo de MPEG-4 Part 2. `-profile:v 0` seleciona Simple Profile, `-bf 0` desliga quadros B e `-g 25` pede GOP de um segundo. `-q:v 3` usa quantizador fixo com qualidade alta como ponto de partida. Números maiores tendem a reduzir qualidade e tamanho. Se o aparelho impuser teto de taxa, testar controle por `-b:v` com `-maxrate:v` e `-bufsize:v` adequados ao modelo no lugar de `-q:v`. Simple Profile ainda exige conferir o nível e as dimensões aceitos pelo aparelho. Em MP4, o muxer escreve `mp4v`. Para FourCC `xvid`, usar AVI se o manual o exigir. `-vtag xvid` troca a tag, mantendo o codificador `mpeg4`. Em AVI, deixar o arquivo sem áudio só quando a receita assim pedir. Se o manual aceitar PCM, usar `-map '0:a:0?'` e `-c:a pcm_s16le -ar 48000 -ac 2` no lugar de `-an`. Confirmar o áudio do AVI por aparelho antes de criar uma receita com som. [CLI e tags do FFmpeg](https://ffmpeg.org/ffmpeg.html) · [Tags RIFF/AVI no 9.1](https://github.com/FFmpeg/FFmpeg/blob/n9.1/libavformat/riff.c) · [Muxer MOV/MP4 no 9.1](https://github.com/FFmpeg/FFmpeg/blob/n9.1/libavformat/movenc.c)

### Detectar antes, conferir depois

```bash
ffprobe -v error -show_format -show_streams -of json "$IN"
ffprobe -v error -select_streams V:0 -read_intervals '%+12' -show_frames \
  -show_entries 'frame=best_effort_timestamp_time,duration_time,pix_fmt,color_range,color_space,color_primaries,color_transfer:frame_side_data' \
  -of json "$IN"
```

Ler o primeiro vídeo real e a trilha de áudio escolhida, além do contêiner. A leitura de 12 segundos serve para diagnóstico inicial. Para garantir CFR no raio-x, medir o fluxo completo se a amostra for inconclusiva ou se a receita exigir confirmação. Inspecionar diferenças entre timestamps de apresentação em ordem, com tolerância ao arredondamento de `time_base`, e registrar lacunas ou descontinuidades. Para um arquivo que já passe no perfil, manter os bytes de entrada. Se só o áudio falhar e o contêiner aceitar o vídeo, usar a variante com `-c:v copy`, sem filtro ou `-fps_mode` de transcodificação, e ajustar só a trilha de áudio. [Documentação do ffprobe](https://ffmpeg.org/ffprobe.html) · [Streamcopy e opções de vídeo](https://ffmpeg.org/ffmpeg.html)

| Problema | Detectar no ffprobe | Corrigir |
| --- | --- | --- |
| HEVC de iPhone | `codec_name=hevc`, `profile`, `codec_tag_string` e dados de cor. A origem iPhone só deve ser atribuída quando os metadados a sustentarem. | Nas receitas de H.264 ou Part 2, decodificar a entrada e recodificar para o codec da receita. Aplicar a correção HDR quando indicada. |
| HDR e 10 bits em destino SDR | `color_transfer=smpte2084` para PQ ou `arib-std-b67` para HLG, primárias, matriz, faixa e side data de Dolby Vision, mastering ou luz de conteúdo. Para profundidade, ler `pix_fmt`, como `yuv420p10le` ou `p010le`, e `bits_per_raw_sample` se disponível. | Para PQ e HLG com sinalização válida, usar a cadeia de conversão SDR abaixo. Para SDR de 10 bits, converter profundidade com dithering e preservar o espaço de cor, ou convertê-lo se o perfil exigir. Se o HDR estiver mal sinalizado ou o perfil Dolby Vision não tiver base compatível conhecida, pedir classificação explícita e amostra validada. |
| Taxa de quadros variável | `avg_frame_rate` e `r_frame_rate` são indícios. Medir os deltas dos timestamps, pois taxas iguais podem esconder variação. | `fps=N` e `-fps_mode cfr`, usando o valor da receita, que pode ser fracionário como `30000/1001`. Conferir novamente a cadência e a sincronização com o áudio. |
| Rotação só no metadado | `side_data_list` com Display Matrix e `rotation`. Alguns arquivos antigos usam `tags.rotate`. Conferir também espelhamento na matriz. | Durante transcodificação, manter a autorrotação padrão do FFmpeg e conferir pixels de pé e ausência de rotação não identitária na saída. Se a entrada tiver apenas tag antiga que o demuxer não converte, interpretar a convenção do arquivo, aplicar a rotação explícita com `-noautorotate` e limpar a matriz de entrada com `-display_rotation:v:0 0` antes de `-i` quando presente. Verificar a saída para evitar dupla rotação. |
| Áudio fora do perfil | `codec_name`, `profile`, `sample_rate` e `channels` da trilha escolhida. | Usar AAC-LC a 48 kHz como nos comandos. Se a receita exigir som e a origem for silenciosa, tratar isso antes de executar. |

Para HDR sinalizado corretamente, substituir o `-vf` do exemplo de 30 fps e declarar as características de saída como abaixo. O `scale` do FFmpeg 9.1 usa libswscale para mapear tons e gamut com `intent=perceptual`. A matriz, primárias e transferência passam a BT.709, com faixa limitada e dithering Bayer antes de entregar 8 bits. Preservar a cadência do perfil, por exemplo trocando `fps=30` por `fps=25`. Em Dolby Vision 8.4 do iPhone, a camada base HLG permite este caminho SDR, usando o sinal HLG sem prometer a mesma intenção de um render Dolby Vision. Conferir o resultado com amostras reais de iPhone e HDR10 e inspecionar os rótulos e side data da saída. As quatro opções finais de cor são usadas nos perfis de saída com sinalização de cor, como H.264 e HEVC em MP4. [Filtros do FFmpeg](https://ffmpeg.org/ffmpeg-filters.html#scale) · [Implementação do mapeamento no 9.1](https://github.com/FFmpeg/FFmpeg/blob/n9.1/libswscale/cms.c) · [Opções da libswscale](https://github.com/FFmpeg/FFmpeg/blob/n9.1/libswscale/options.c) · [Dolby sobre iPhone e a base HLG](https://professionalsupport.dolby.com/s/article/A-Guide-to-Dolby-Vision-on-iOS-From-Capture-to-Playback)

```bash
-vf 'fps=30,scale=out_color_matrix=bt709:out_primaries=bt709:out_transfer=bt709:out_range=tv:intent=perceptual:sws_dither=bayer,format=yuv420p' \
-color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv
```

**Validação local.** No macOS 27.0.1 com Xcode 27.2, conferi o SHA-256 e a assinatura destacada do tarball, compilei os dois Mach-O e validei a assinatura ad hoc com hardened runtime num pacote de ensaio. Com acesso ao VideoToolbox, os cinco comandos produziram arquivos em amostras sintéticas. O `ffprobe` confirmou H.264 High 4.1 com rotação aplicada aos pixels, H.264 Baseline 4.0, HEVC Main com `hvc1`, MPEG-4 Part 2 com `mp4v` em MP4 e `xvid` em AVI. O ensaio de Reels em 1080 × 1920 confirmou cadência de 30 fps, IDRs periódicos, `moov` antes dos dados de mídia e ausência de edit lists. As trilhas dos quatro MP4 saíram em AAC-LC a 48 kHz. A cadeia HDR gerou BT.709 de 8 bits a partir de entradas sintéticas HLG e PQ. Ficam pendentes ensaios com gravações reais de iPhone, upload no Instagram, players de telão e pacotes de distribuição Developer ID ou Mac App Store.

## 5. Otimizadores de imagem sem perda

O que conta como sem perda aqui é preservar amostras decodificadas, inclusive RGB sob alfa zero quando o formato o representa, ou preservar coeficientes no caso de JPEG. Para animações, conferir a composição ao longo do tempo e o loop. Para SVG, preservar o comportamento do documento no subconjunto admitido. Comparar também a cor interpretada e a orientação. A otimização de um arquivo existente parte dos bytes dele. Quando uma receita pede conversão ou redimensionamento, otimizar os bytes gerados pelo ImageIO e comparar o candidato a essa saída. O código atual consulta `CGImageDestinationCopyTypeIdentifiers()` para descobrir se o sistema oferece um gravador, inclusive WebP. [Motor de imagem](../../Fontes/Motor/Imagem.swift) · [Ferramentas usadas pelo ImageOptim](https://github.com/ImageOptim/ImageOptim)

| Ferramenta e formatos | Licença e execução no Mac | Modo sem perda e padrão de metadados | Ganho sobre saída ImageIO |
| --- | --- | --- | --- |
| oxipng, PNG e APNG | MIT. CLI nativo arm64, Rust no build. | Usar `-o 2 --out "$OUT" "$IN"`, sem `--alpha`. Por padrão preserva chunks que continuam válidos, mas remove alguns ao mudar a representação, e versões recentes removem `caBX` e `iDOT` por padrão. Para Manter, conferir as propriedades e pular se algum chunk exigido se perder. Para Remover, lista explícita de chunks pessoais e validação do arquivo. `--strip all` também elimina dados de animação de APNG. | 28,2% a 53,7% na amostra de ícones abaixo. Sem estimativa confiável para fotos ou APNG. |
| zopflipng, PNG | Apache 2.0. CLI C/C++ nativo arm64. | Sem `--lossy_8bit` ou `--lossy_transparent`. O padrão descarta chunks auxiliares fora da seleção do encoder. `--keepchunks=...` mantém os nomeados. Exige inspeção e verificação de cor e metadados para Manter. Reservar para PNG estático. | 30,2% a 54,0% na mesma amostra, cerca de 0,7% a 6,1% abaixo dos resultados do oxipng em bytes. Custo de tempo maior a medir no lote real. |
| ECT, PNG e JPEG | Apache 2.0 para ECT, com avisos próprios das bibliotecas integradas. C++/CMake, com release arm64 para macOS. | Usar `--strict` e evitar `-autorotate=force`, que pode descartar bordas. O padrão deixa `-strip` desligado, mas a verificação de chunks continua necessária, sobretudo em PNG. A CLI otimiza no lugar, então só receberia cópia de trabalho. | Na mesma amostra, 24,6% a 56,4% em PNG e 19,1% a 22,9% em JPEG. Repete os formatos já cobertos pelas duas recomendações iniciais. |
| `jpegtran` do libjpeg-turbo ou do MozJPEG, JPEG | IJG e BSD de 3 cláusulas, com termos zlib nas partes em que se aplicam. Preservar os avisos de cada distribuição, inclusive o crédito IJG. CLI C/CMake nativo arm64 nas duas variantes. | `-optimize` recodifica a entropia preservando os coeficientes. O padrão do libjpeg-turbo é `-copy comments`, que perde EXIF e ICC. Para Manter, `-copy all -optimize -outfile "$OUT" "$IN"`. Para Remover, `-copy none` ou `-copy icc` quando o perfil fizer parte da aparência e a versão oferecer a opção. Os marcadores estruturais de JPEG permanecem. Conferir JPEGs com gain map, MPF ou dados após o codestream antes de substituir. | Libjpeg-turbo, 19,1% a 22,9% na amostra. Sem medição equivalente de MozJPEG. Seu `jpegtran` também pode otimizar a organização das passagens progressivas. |
| Gifsicle, GIF | **GPL 2.0 somente**, com licença alternativa publicada pelo autor e possibilidade de autorização para usos incompatíveis com GPL. CLI C nativo arm64, sem Node ou Python. | `-O2 "$IN" -o "$OUT"`, sem `--lossy` ou redução de cores. O uso padrão não pede remoção de comentários, nomes ou extensões. Para Remover, `--no-comments --no-names` cobre esses dois tipos. Inspecionar extensões de aplicação e remover as pessoais de forma seletiva, preservando a de loop. Conferir frames compostos, atrasos e repetições. | Na amostra de GIF estático, praticamente zero: de 0,2% menor até 0,05% maior. Animações têm outro potencial por diferenças entre quadros. Não encontrei medição comparável de animação escrita pelo ImageIO. |
| `cwebp` e `webpmux` do libwebp, WebP | BSD de 3 cláusulas e concessão de patentes no arquivo `PATENTS`. CLI C nativo arm64. | `cwebp -lossless -exact -q 100 -m 6 -metadata all "$IN" -o "$OUT"` para WebP estático já lossless. `-exact` preserva RGB transparente e `-metadata all` pede ICC, EXIF e XMP. O padrão de `cwebp` é codificação com perda e `-metadata none`. Para só retirar EXIF e XMP de WebP com ou sem animação, usar `webpmux -strip exif` e `-strip xmp` em remuxes temporários, mantendo o codestream. Preservar ICC conforme a política de cor. | Sem base comparável do ImageIO neste Mac. O identificador WebP não constava na lista de formatos graváveis e `sips` recusou a escrita. Em WebP já comprimido, aceitar só candidato menor e equivalente. Para remux, o ganho vem dos blocos removidos. |
| SVGO, SVG | MIT. CLI JavaScript depende de Node. O bundle oficial para navegador permite prototipar um recurso local em JavaScriptCore sem Node instalado no Mac da pessoa. | O preset padrão remove `metadata` e `desc`, altera IDs e pode arredondar números. Para o Prumo, desativar `preset-default` e validar uma lista explícita de plugins de acordo com a opção de metadados. Começar com SVG estático sem CSS ou referências externas cujo significado possa mudar. Preservar IDs, acessibilidade, `viewBox`, precisão e texto. | O ImageIO não fornece uma base de escrita SVG no ensaio. O ganho depende da quantidade de markup eliminável e dos plugins aprovados. |

Fontes por ferramenta. [oxipng e licença](https://github.com/oxipng/oxipng) · [Manual do oxipng](https://github.com/oxipng/oxipng/blob/master/MANUAL.txt) · [Licença Zopfli](https://github.com/google/zopfli/blob/master/COPYING) · [Código da CLI zopflipng](https://github.com/google/zopfli/blob/master/src/zopflipng/zopflipng_bin.cc) · [Licença ECT](https://github.com/fhanau/Efficient-Compression-Tool/blob/master/License.txt) · [Licenças de terceiros no ECT](https://github.com/fhanau/Efficient-Compression-Tool/tree/master/licenses) · [CLI do ECT](https://github.com/fhanau/Efficient-Compression-Tool/blob/master/src/main.cpp) · [Releases do ECT](https://github.com/fhanau/Efficient-Compression-Tool/releases)

[Licença libjpeg-turbo](https://github.com/libjpeg-turbo/libjpeg-turbo/blob/main/LICENSE.md) · [Opções do jpegtran](https://github.com/libjpeg-turbo/libjpeg-turbo/blob/main/doc/usage.txt) · [MozJPEG e jpegtran](https://github.com/mozilla/mozjpeg) · [Licença MozJPEG](https://github.com/mozilla/mozjpeg/blob/master/LICENSE.md) · [Licença do Gifsicle](https://github.com/kohler/gifsicle) · [Manual do Gifsicle](https://www.lcdf.org/gifsicle/man.html)

[Licença libwebp](https://chromium.googlesource.com/webm/libwebp/+/refs/heads/main/COPYING) · [PATENTS do libwebp](https://chromium.googlesource.com/webm/libwebp/+/refs/heads/main/PATENTS) · [Manual cwebp](https://developers.google.com/speed/webp/docs/cwebp) · [Manual webpmux](https://developers.google.com/speed/webp/docs/webpmux) · [Contêiner WebP](https://developers.google.com/speed/webp/docs/riff_container) · [Licença SVGO](https://github.com/svg/svgo/blob/main/LICENSE) · [Preset padrão](https://svgo.dev/docs/preset-default/) · [Bundle SVGO para navegador](https://svgo.dev/docs/usage/browser/) · [JavaScriptCore](https://developer.apple.com/documentation/javascriptcore)

**Medição local.** Regravei com `sips` os ícones de 256, 512 e 1024 px do Prumo em PNG, JPEG com qualidade 85 e GIF estático. Comparei a contagem de bytes de cada saída com oxipng 9.0.0 nível 2, zopflipng com cinco iterações e os chunks `iCCP,sRGB,gAMA,cHRM,eXIf` solicitados, ECT 0.9.5 com `--strict -3`, libjpeg-turbo 3.2.1 com `jpegtran -copy all -optimize` e Gifsicle 1.88 com `-O2`. Os hashes SHA-256 dos pixels decodificados em RGBA foram iguais aos respectivos arquivos de entrada. Isso mede pixels e tamanho nesta amostra de um mesmo desenho em três escalas. Para estimar ganho típico no uso do Gui, medir mediana, percentis e tempo por formato num lote real de fotos, PNG com transparência e animações. Medir Manter e Remover separadamente e registrar as saídas iguais ou maiores. Para SVG e WebP neste ambiente, usar como referência o arquivo de entrada. [Ícones de ensaio](../../App/Recursos/Assets.xcassets/AppIcon.appiconset)

**Contrato de metadados.** Em Manter, verificar EXIF, GPS, XMP, IPTC, orientação e metadados que a origem realmente tiver, além de perfil de cor, resolução e dados de animação. Se o otimizador perdeu um item requerido, usar a saída anterior que já tenha passado na validação ou manter o original, conforme a receita. Em Remover, seguir a decisão de 07/12. Eliminar dados pessoais, miniaturas e comentários, com permissão para os campos técnicos de cor, medidas e resolução. Aplicar a orientação antes de retirar sua marca quando ela for necessária para a aparência. Se JPEG exigir rotação e o `jpegtran -perfect` indicar que o arquivo perderia bordas, sinalizar o conflito em modo estritamente sem perda. Para verificar remoção, inspecionar os marcadores, chunks ou extensões do contêiner, além das propriedades conhecidas pelo ImageIO. Se o resultado ficar maior, ainda pode ser o candidato correto quando Remover for obrigatório. Reaproveitar o original nesse caso só depois de verificar que já cumpre Remover. A implementação posterior da remoção precisa da revisão prevista no repositório. [Decisão sobre EXIF técnico](../decisoes.md#07122026-gui-exif-técnico) · [Fluxo do repositório](../../CLAUDE.md#fluxo)

**Conjunto mínimo recomendado.** oxipng e jpegtran do libjpeg-turbo cobrem a primeira entrega PNG/JPEG. Para chegar à faixa PNG/JPEG/GIF/SVG do ImageOptim, acrescentar Gifsicle como CLI independente e SVGO com execução local e lista de transformações conservadora. Enquanto a forma de distribuição GPL estiver em aberto, Gifsicle pode ser usado na instalação local do Gui ou obtido por ele separadamente. Para embutir e distribuir, avaliar agregação e obrigações da GPL 2.0, incluindo fonte correspondente e ausência de restrições adicionais. Para a loja, preferir permissão alternativa expressa do autor ou escolher depois uma solução de GIF compatível com os termos da loja. O `svgcleaner` é nativo em Rust, mas tem GPL 2.0 e limitações para CSS e referências, por isso fica fora da recomendação. Usar libwebp na etapa opcional de WebP e manter a conversão existente sob o ImageIO onde o sistema oferece escrita. [ImageOptim](https://github.com/ImageOptim/ImageOptim) · [Licenciamento do Gifsicle](https://github.com/kohler/gifsicle) · [GPL 2.0, §§2, 3 e 6](https://www.gnu.org/licenses/old-licenses/gpl-2.0.en.html) · [GNU sobre agregação](https://www.gnu.org/licenses/gpl-faq.html#MereAggregation) · [svgcleaner e limitações](https://github.com/RazrFalcon/svgcleaner)

## 6. Execução, progresso e gravação

**Recomendação.** Usar o pacote Swift `Subprocess`, fixado em versão compatível com o Xcode, para executar por caminho absoluto e integrar as operações à tarefa do Swift. A API oferece streams de saída e encerramento escalonado no cancelamento. Resolver o helper dentro de `Bundle.main.bundleURL/Contents/Helpers` e passar argumentos como elementos de uma lista, sem shell. Fixar diretório de trabalho e caminhos temporários por tarefa. Usar receitas validadas com listas de opções e formatos permitidos. `Foundation.Process` também atende se a equipe preferir usar só o SDK, com supervisão própria da tarefa, drenagem dos dois pipes e escalonamento explícito dos sinais. [Subprocess](https://github.com/swiftlang/swift-subprocess) · [Foundation.Process](https://developer.apple.com/documentation/foundation/process)

1. **Preparar.** Criar diretório temporário privado e exclusivo por item, com permissão restrita e espaço suficiente. Abrir a origem no Prumo, registrar identidade, e entregar ao helper uma cópia local com nome controlado. Para volumes externos ou App Sandbox, a cópia fica dentro da área temporária acessível ao app e ao filho. O motor pode usar clone de arquivo quando disponível e cópia como alternativa. O filho recebe só nomes da área de trabalho, nunca o caminho do original nem o destino final. Definir saída diferente da entrada, salvo CLI que opere sobre sua própria cópia descartável. Reservar espaço também para a etapa final, que pode estar em outro volume. [Herança de sandbox da Apple](https://developer.apple.com/library/archive/documentation/Miscellaneous/Reference/EntitlementKeyReference/Chapters/EnablingAppSandbox.html) · [Gravação atual do Prumo](../../Fontes/Motor/Gravacao.swift)
2. **Executar.** Drenar stdout e stderr ao mesmo tempo, com leitura incremental e limite para o diagnóstico. Com `-progress pipe:1`, interpretar pares `chave=valor` e fechar cada bloco em `progress=continue` ou `progress=end`. Usar `out_time_us` dividido pela duração esperada da saída em microssegundos, levando em conta cortes e mudanças de velocidade. A duração incerta ou `N/A` pede progresso indeterminado. Limitar a fração e evitar regressão na apresentação. Só concluir depois do status do processo, fechamento dos pipes, validação e gravação. A saída de mídia deve ir para um arquivo temporário, deixando stdout livre para progresso. Em otimizadores sem progresso incremental, usar estado por arquivo e avanço por item concluído. [Opção de progresso do FFmpeg](https://ffmpeg.org/ffmpeg.html) · [Emissão de progresso no 9.1](https://github.com/FFmpeg/FFmpeg/blob/n9.1/fftools/ffmpeg.c)
3. **Cancelar.** Cancelar a tarefa que supervisiona o subprocesso. Configurar uma sequência com SIGINT, pequena janela para saída, SIGTERM e SIGKILL ao esgotar a espera, usando a supervisão do `Subprocess`. Drenar os pipes e aguardar o fim antes de limpar o diretório. Saída parcial, exit code diferente de zero e cancelamento são motivos para descartar o candidato, mesmo se apareceu `progress=end`. Limitar concorrência do lote para o disco e o VideoToolbox. [Cancelamento do Subprocess](https://github.com/swiftlang/swift-subprocess#graceful-teardown) · [Implementação do progresso](https://github.com/FFmpeg/FFmpeg/blob/n9.1/fftools/ffmpeg.c)
4. **Conferir e entregar.** Verificar que o candidato é regular, pertence à área do item e abre com o formato esperado. Para imagem, conferir dimensões, equivalência e regras de metadados. Para vídeo, usar `ffprobe` e verificar codec, perfil, nível, cadência, orientação, cor e áudio. A leitura de cabeçalho pode passar com conteúdo quebrado, então incluir uma passagem de decodificação quando a receita for substituir ou mandar o original para a Lixeira. Só então o adaptador de `Gravacao` deve copiar o candidato de forma incremental para um temporário exclusivo no volume de destino, verificar a cópia, aplicar datas e revalidar a identidade do original. A lógica de nome livre, troca atômica e retorno da Lixeira continua no motor. Fazer uma última checagem de cancelamento antes de iniciar a operação de publicação. Se já começou, concluir ou reverter a operação e reportar seu resultado efetivo. O caminho padrão de pasta nova preserva o original. [Gravação atual do Prumo](../../Fontes/Motor/Gravacao.swift) · [Brief de funções](funcoes.md)

Todo código que processa o arquivo roda com as permissões do processo filho. O diretório de trabalho isolado controla os caminhos passados, enquanto o App Sandbox é que limita o acesso fora dele numa distribuição com sandbox. Para entradas do Prumo, restringir os formatos de mídia aceitos e excluir listas ou manifests que mandem a ferramenta abrir outros caminhos. Limpar a área de trabalho em sucesso, falha e cancelamento, com recuperação de restos de jobs interrompidos no próximo início. [App Sandbox da Apple](https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox) · [Formatos e protocolos do FFmpeg](https://ffmpeg.org/ffmpeg-formats.html)
