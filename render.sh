#!/usr/bin/env bash
# Monta un video verticale 1080x1920 di 9 secondi con lo stile VØRNYX.
# Input da variabili d'ambiente: POST_ID, HOOK, LINE2, CTA, PRODUCT (facoltativo), TEMPLATE (facoltativo: 1, 2 o 3).
# Senza TEMPLATE il modello si sceglie dall'identificativo del post: stesso post, stesso video.
# Output: out/video.mp4 e out/video.sha256
set -euo pipefail

FONT="${FONT:-/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf}"
FONT_L="${FONT_L:-/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf}"
[[ "${POST_ID:-}" =~ ^[A-Za-z0-9._-]{1,60}$ ]] || { echo "POST_ID non valido"; exit 1; }
TPL="${TEMPLATE:-}"
[[ "$TPL" =~ ^[123]$ ]] || TPL=$(( $(printf '%s' "$POST_ID" | cksum | cut -d' ' -f1) % 3 + 1 ))

mkdir -p out txt
clean() { printf '%s' "$1" | tr -d '\r' | tr '\n' ' ' | cut -c1-"$2" | fold -s -w "$3"; }
clean "${HOOK:-}" 90 16 > txt/hook.txt
clean "${LINE2:-}" 120 20 > txt/line2.txt
clean "${CTA:-}" 60 24 > txt/cta.txt
clean "$(printf '%s' "${PRODUCT:-}" | tr '[:lower:]' '[:upper:]')" 40 40 > txt/product.txt
printf '%s' 'VØRNYX' > txt/brand.txt
printf '%s' 'BUILT OUTSIDE THE SYSTEM' > txt/slogan.txt
for f in hook line2; do [ -s "txt/$f.txt" ] || { echo "Testo $f vuoto"; exit 1; }; done

fade() { echo "if(lt(t,$1+0.4),(t-$1)/0.4,if(gt(t,$2-0.4),($2-t)/0.4,1))"; }
on() { echo "enable='between(t,$1,$2)':alpha='$(fade "$1" "$2")'"; }
C="fontfile=$FONT:x=(w-text_w)/2"
L="fontfile=$FONT:x=110"
LIME=0xC4FF42; INK=0x101110; BONE=0xF1F1EA; ASH=0x5A5D56

case "$TPL" in
1) # CENTRO: barra lime, testo centrato con eco lime.
  BG=$INK
  VF="drawbox=x=80:y=520:w=920:h=8:color=$LIME:t=fill,"
  VF+="drawtext=$C+6:textfile=txt/hook.txt:fontsize=96:fontcolor=$LIME:line_spacing=18:y=640:enable='between(t,0,3)':alpha='0.45*$(fade 0 3)',"
  VF+="drawtext=$C:textfile=txt/hook.txt:fontsize=96:fontcolor=$BONE:line_spacing=18:y=640:$(on 0 3),"
  VF+="drawtext=$C:textfile=txt/line2.txt:fontsize=76:fontcolor=$BONE:line_spacing=16:y=640:$(on 3 6),"
  ;;
2) # BLOCCO: apertura su fondo lime con testo scuro, poi stacco sul nero.
  BG=$INK
  VF="drawbox=x=0:y=0:w=1080:h=1920:color=$LIME:t=fill:enable='between(t,0,3)',"
  VF+="drawtext=$L:textfile=txt/hook.txt:fontsize=90:fontcolor=$INK:line_spacing=20:y=560:enable='between(t,0,3)',"
  VF+="drawbox=x=110:y=500:w=160:h=14:color=$INK:t=fill:enable='between(t,0,3)',"
  VF+="drawbox=x=110:y=560:w=14:h=500:color=$LIME:t=fill:enable='between(t,3,6)',"
  VF+="drawtext=fontfile=$FONT:x=160:textfile=txt/line2.txt:fontsize=78:fontcolor=$BONE:line_spacing=16:y=580:$(on 3 6),"
  ;;
3) # CORNICE: cornice tecnica con angoli lime e numerazione.
  BG=0x161815
  VF="drawbox=x=60:y=60:w=960:h=1800:color=$ASH:t=3,"
  VF+="drawbox=x=60:y=60:w=120:h=10:color=$LIME:t=fill,drawbox=x=60:y=60:w=10:h=120:color=$LIME:t=fill,"
  VF+="drawbox=x=900:y=1850:w=120:h=10:color=$LIME:t=fill,drawbox=x=1010:y=1740:w=10:h=120:color=$LIME:t=fill,"
  VF+="drawtext=fontfile=$FONT_L:x=110:y=120:text='01 / 03':fontsize=34:fontcolor=$ASH:enable='between(t,0,3)',"
  VF+="drawtext=fontfile=$FONT_L:x=110:y=120:text='02 / 03':fontsize=34:fontcolor=$ASH:enable='between(t,3,6)',"
  VF+="drawtext=fontfile=$FONT_L:x=110:y=120:text='03 / 03':fontsize=34:fontcolor=$ASH:enable='between(t,6,9)',"
  VF+="drawtext=$L:textfile=txt/hook.txt:fontsize=98:fontcolor=$BONE:line_spacing=18:y=620:$(on 0 3),"
  VF+="drawtext=$L:textfile=txt/line2.txt:fontsize=76:fontcolor=$LIME:line_spacing=16:y=620:$(on 3 6),"
  ;;
esac

# Chiusura comune: marchio, slogan, prodotto e invito finale.
VF+="drawtext=$C:textfile=txt/brand.txt:fontsize=150:fontcolor=$LIME:y=700:$(on 6 9),"
VF+="drawtext=$C:textfile=txt/slogan.txt:fontsize=48:fontcolor=$BONE:y=900:$(on 6 9)"
if [ -s txt/product.txt ]; then
  VF+=",drawtext=$C:textfile=txt/product.txt:fontsize=52:fontcolor=$BONE:y=1080:$(on 6 9)"
fi
if [ -s txt/cta.txt ]; then
  VF+=",drawtext=$C:textfile=txt/cta.txt:fontsize=56:fontcolor=$LIME:line_spacing=12:y=1500:$(on 6 9)"
fi
# Barra di avanzamento in basso, uguale in tutti i modelli.
VF+=",drawbox=x=0:y=1904:w=1080:h=16:color=$ASH:t=fill"
VF+=",drawbox=x=0:y=1904:w=360:h=16:color=$LIME:t=fill:enable='gte(t,0)'"
VF+=",drawbox=x=360:y=1904:w=360:h=16:color=$LIME:t=fill:enable='gte(t,3)'"
VF+=",drawbox=x=720:y=1904:w=360:h=16:color=$LIME:t=fill:enable='gte(t,6)'"

ffmpeg -hide_banner -loglevel error -y \
  -f lavfi -i "color=c=$BG:s=1080x1920:d=9:r=30" \
  -f lavfi -i "anullsrc=r=48000:cl=stereo" \
  -vf "$VF" -t 9 -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p \
  -c:a aac -b:a 128k -shortest -movflags +faststart -fflags +bitexact -flags:v +bitexact -flags:a +bitexact out/video.mp4

sha256sum out/video.mp4 | cut -d' ' -f1 > out/video.sha256
echo "OK modello $TPL $(cat out/video.sha256)"
