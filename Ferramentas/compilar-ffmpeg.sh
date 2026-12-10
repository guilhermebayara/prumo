#!/bin/zsh
# Compila o ffmpeg e o ffprobe que vão dentro do Prumo, em versão LGPL (docs/decisoes.md, motor de
# vídeo). Roda uma vez por Mac, ou quando a versão abaixo mudar; o resultado fica em
# Ferramentas/bin, fora do git, e o build do app copia de lá.
#
#   Ferramentas/compilar-ffmpeg.sh
#
# Sem nada de GPL nem de "nonfree": H.264 e HEVC saem pelo codificador de hardware do Mac
# (VideoToolbox), MPEG-4 Part 2 e AAC pelos codificadores do próprio ffmpeg. O script para se o
# binário sair com --enable-gpl.
set -euo pipefail

VERSAO="9.1"
# Conferido na primeira compilação, contra a assinatura publicada em ffmpeg.org.
SHA256="1a4d394ae63d190a526cd052eb4415c156b5c5e2df37efab41a7de0b8fde2433"

raiz="${0:A:h:h}"
destino="$raiz/Ferramentas/bin"
obra="$raiz/build/ffmpeg"
pacote="ffmpeg-$VERSAO.tar.xz"

if [[ -x "$destino/ffmpeg" && -x "$destino/ffprobe" ]] && grep -qx "$VERSAO" "$destino/VERSAO" 2>/dev/null \
   && ! grep -q "$HOME" "$destino/LICENCA-FFMPEG.txt" 2>/dev/null; then
  echo "ffmpeg $VERSAO já está em Ferramentas/bin."
  exit 0
fi

mkdir -p "$obra" "$destino"
cd "$obra"
if [[ ! -f "$pacote" ]]; then
  curl -fL --retry 3 -o "$pacote.parcial" "https://ffmpeg.org/releases/$pacote"
  mv "$pacote.parcial" "$pacote"
fi
calculado="$(shasum -a 256 "$pacote" | cut -d' ' -f1)"
if [[ -z "$SHA256" ]]; then
  echo "error: SHA256 ainda não fixado no script. O pacote baixado tem $calculado; confira contra a assinatura de ffmpeg.org e fixe."
  exit 1
fi
if [[ "$calculado" != "$SHA256" ]]; then
  echo "error: o pacote baixado não confere ($calculado)."
  exit 1
fi

rm -rf "ffmpeg-$VERSAO"
tar -xf "$pacote"
cd "ffmpeg-$VERSAO"

# --prefix neutro: o caminho fica gravado no binário (-buildconf) e na licença que vai no app, e
# o caminho da pasta do repositório levaria o nome de usuário do Mac. O make install não é usado.
# --disable-autodetect: só entra o que está pedido aqui, nada que por acaso esteja instalado no Mac
# (Homebrew, por exemplo), para o binário ser o mesmo em qualquer máquina.
./configure \
  --prefix=/opt/prumo-ffmpeg \
  --arch=arm64 \
  --cc=clang \
  --extra-cflags="-mmacosx-version-min=27.0" \
  --extra-ldflags="-mmacosx-version-min=27.0" \
  --disable-autodetect \
  --disable-doc \
  --disable-debug \
  --disable-ffplay \
  --disable-network \
  --enable-pthreads \
  --enable-zlib \
  --enable-videotoolbox \
  --enable-audiotoolbox

make -j"$(sysctl -n hw.ncpu)" ffmpeg ffprobe

if ./ffmpeg -hide_banner -buildconf | grep -Eq -- '--enable-(gpl|nonfree)'; then
  echo "error: o ffmpeg saiu com GPL ou nonfree."
  exit 1
fi
for codificador in h264_videotoolbox hevc_videotoolbox mpeg4 aac; do
  ./ffmpeg -hide_banner -encoders | grep -q " $codificador " || { echo "error: falta o codificador $codificador."; exit 1; }
done
./ffmpeg -hide_banner -filters | grep -q " scale_vt " || { echo "error: falta o filtro scale_vt."; exit 1; }

cp ffmpeg ffprobe "$destino/"
cp COPYING.LGPLv2.1 "$destino/LICENCA-FFMPEG.txt"
{
  echo "ffmpeg $VERSAO, LGPL 2.1 ou posterior. Código-fonte: https://ffmpeg.org/releases/$pacote"
  echo "Compilado com:"
  ./ffmpeg -hide_banner -buildconf
} >> "$destino/LICENCA-FFMPEG.txt"
echo "$VERSAO" > "$destino/VERSAO"
echo "Pronto: ffmpeg $VERSAO em Ferramentas/bin."
