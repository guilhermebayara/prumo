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

# Confere um par ffmpeg e ffprobe e a licença: LGPL, sem GPL nem nonfree, com os codificadores e o
# filtro que o Prumo usa, e a licença com o texto da LGPL e a origem do código. Serve para o que
# acabou de compilar e para aceitar o que já está em Ferramentas/bin.
conferir() {
  local pasta="$1" licenca="$2"
  [[ -x "$pasta/ffmpeg" && -x "$pasta/ffprobe" ]] || { echo "falta o ffmpeg ou o ffprobe"; return 1; }
  # As duas ferramentas passam pelas mesmas regras, e têm de sair da mesma compilação.
  local config ferramenta referencia=""
  for ferramenta in ffmpeg ffprobe; do
    # Só as opções de configuração: o ffmpeg 9.1 ainda escreve "Exiting with exit code 0" no fim.
    config="$("$pasta/$ferramenta" -hide_banner -buildconf 2>/dev/null)" || { echo "o $ferramenta não roda"; return 1; }
    config="$(grep -E -- '^[[:space:]]*--' <<<"$config" || true)"
    [[ -n "$config" ]] || { echo "o $ferramenta não mostra a configuração"; return 1; }
    if grep -Eq -- '--enable-(gpl|nonfree|version3)' <<<"$config"; then echo "o $ferramenta tem GPL, LGPL 3 ou nonfree"; return 1; fi
    if grep -q "/Users/" <<<"$config"; then echo "o $ferramenta guarda um caminho com nome de usuário"; return 1; fi
    "$pasta/$ferramenta" -hide_banner -version 2>/dev/null | head -1 | grep -q "^$ferramenta version $VERSAO " \
      || { echo "o $ferramenta não é a versão $VERSAO"; return 1; }
    if [[ -z "$referencia" ]]; then referencia="$config"
    elif [[ "$config" != "$referencia" ]]; then echo "o ffmpeg e o ffprobe vêm de compilações diferentes"; return 1; fi
  done
  for codificador in h264_videotoolbox hevc_videotoolbox mpeg4 aac; do
    "$pasta/ffmpeg" -hide_banner -encoders | grep -q " $codificador " || { echo "falta o codificador $codificador"; return 1; }
  done
  "$pasta/ffmpeg" -hide_banner -filters | grep -q " scale_vt " || { echo "falta o filtro scale_vt"; return 1; }
  if [[ -n "$licenca" ]]; then
    grep -q "GNU LESSER GENERAL PUBLIC LICENSE" "$licenca" 2>/dev/null || { echo "a licença não tem o texto da LGPL"; return 1; }
    grep -q "https://ffmpeg.org/releases/$pacote" "$licenca" || { echo "a licença não diz a origem do código"; return 1; }
    if grep -q "/Users/" "$licenca"; then echo "a licença guarda um caminho com nome de usuário"; return 1; fi
  fi
  return 0
}

if grep -qx "$VERSAO" "$destino/VERSAO" 2>/dev/null && motivo="$(conferir "$destino" "$destino/LICENCA-FFMPEG.txt")"; then
  echo "ffmpeg $VERSAO já está em Ferramentas/bin e confere."
  exit 0
fi
[[ -d "$destino" ]] && echo "Compilando de novo: ${motivo:-versão diferente}."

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

cp ffmpeg ffprobe "$destino/"
cp COPYING.LGPLv2.1 "$destino/LICENCA-FFMPEG.txt"
{
  echo "ffmpeg $VERSAO, LGPL 2.1 ou posterior. Código-fonte: https://ffmpeg.org/releases/$pacote"
  echo "Compilado com:"
  ./ffmpeg -hide_banner -buildconf
} >> "$destino/LICENCA-FFMPEG.txt"
if ! motivo="$(conferir "$destino" "$destino/LICENCA-FFMPEG.txt")"; then
  rm -f "$destino/VERSAO"
  echo "error: $motivo."
  exit 1
fi
echo "$VERSAO" > "$destino/VERSAO"
echo "Pronto: ffmpeg $VERSAO em Ferramentas/bin."
