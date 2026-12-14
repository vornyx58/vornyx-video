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
rm -f txt/*
# Ogni riga va in un file a parte, senza a capo: così nessun carattere invisibile finisce nel video.
lines() {
  python3 - "$@" <<'PY'
import sys, textwrap
name, text, mx, width = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
text = " ".join(text.split())[:mx]
rows = textwrap.wrap(text, width, break_long_words=True) if text else []
for i, r in enumerate(rows, 1):
    open(f"txt/{name}_{i}.txt", "w", encoding="utf-8").write(r.strip())
print(len(rows))
PY
}
case "$TPL" in 1) HW=16; LW=20 ;; 2) HW=16; LW=17 ;; 3) HW=14; LW=19 ;; esac
NH=$(lines hook "${HOOK:-}" 90 "$HW")
NL=$(lines line2 "${LINE2:-}" 120 "$LW")
NC=$(lines cta "${CTA:-}" 60 24)
NP=$(lines product "$(printf '%s' "${PRODUCT:-}" | tr '[:lower:]' '[:upper:]')" 40 40)
printf '%s' 'VØRNYX' > txt/brand.txt
printf '%s' 'BUILT OUTSIDE THE SYSTEM' > txt/slogan.txt
[ "$NH" -gt 0 ] && [ "$NL" -gt 0 ] || { echo "Testo vuoto"; exit 1; }

# Scrive una riga di drawtext per ogni riga di testo: nome, x, y iniziale, dimensione, colore, passo, opzioni.
draw() {
  local n; n=$(ls txt/"$1"_*.txt 2>/dev/null | wc -l)
  for ((i = 1; i <= n; i++)); do
    printf 'drawtext=fontfile=%s:x=%s:textfile=txt/%s_%d.txt:fontsize=%s:fontcolor=%s:y=%d:%s,' "$FONT" "$2" "$1" "$i" "$4" "$5" $(( $3 + (i - 1) * $6 )) "$7"
  done
}

fade() { echo "if(lt(t,$1+0.4),(t-$1)/0.4,if(gt(t,$2-0.4),($2-t)/0.4,1))"; }
on() { echo "enable='between(t,$1,$2)':alpha='$(fade "$1" "$2")'"; }
C="fontfile=$FONT:x=(w-text_w)/2"
L="fontfile=$FONT:x=110"
LIME=0xC4FF42; INK=0x101110; BONE=0xF1F1EA; ASH=0x5A5D56

# Sfondi animati generati da FFmpeg (gratuiti, nessun file esterno, stesso risultato a ogni montaggio).
GRAIN="noise=alls=9:allf=t,vignette=angle=PI/4.5"
case "$TPL" in
1) SRC="gradients=s=1080x1920:r=30:d=9:c0=0x101110:c1=0x2C3D17:c2=0x101110:nb_colors=3:x0=0:y0=0:x1=1080:y1=1920:speed=0.012:seed=7"
   BGF="drawgrid=w=1080:h=6:t=2:color=black@0.45,$GRAIN" ;;
2) SRC="life=s=216x384:r=30:ratio=0.09:mold=6:life_color=0x334716:death_color=0x101110:mold_color=0x161B10:seed=11"
   BGF="scale=1080:1920:flags=neighbor,$GRAIN" ;;
3) SRC="gradients=s=1080x1920:r=30:d=9:c0=0x161815:c1=0x23262B:c2=0x14160F:nb_colors=3:x0=0:y0=1920:x1=1080:y1=0:speed=0.01:seed=3"
   BGF="drawgrid=w=108:h=108:t=1:color=0x5A5D56@0.4,$GRAIN" ;;
esac

case "$TPL" in
1) # CENTRO: barra lime, testo centrato con eco lime.
  VF="drawbox=x=80:y=520:w=920:h=8:color=$LIME:t=fill,"
  VF+="$(draw hook '(w-text_w)/2+6' 640 96 $LIME 116 "enable='between(t,0,3)':alpha='0.45*$(fade 0 3)'")"
  VF+="$(draw hook '(w-text_w)/2' 640 96 $BONE 116 "$(on 0 3)")"
  VF+="$(draw line2 '(w-text_w)/2' 640 76 $BONE 94 "$(on 3 6)")"
  ;;
2) # BLOCCO: apertura su fondo lime con testo scuro, poi stacco sul nero.
  VF="drawbox=x=0:y=0:w=1080:h=1920:color=$LIME:t=fill:enable='between(t,0,3)',"
  VF+="$(draw hook 110 560 90 $INK 112 "enable='between(t,0,3)'")"
  VF+="drawbox=x=110:y=500:w=160:h=14:color=$INK:t=fill:enable='between(t,0,3)',"
  VF+="drawbox=x=110:y=560:w=14:h=500:color=$LIME:t=fill:enable='between(t,3,6)',"
  VF+="$(draw line2 160 580 78 $BONE 96 "$(on 3 6)")"
  ;;
3) # CORNICE: cornice tecnica con angoli lime e numerazione.
  VF="drawbox=x=60:y=60:w=960:h=1800:color=$ASH:t=3,"
  VF+="drawbox=x=60:y=60:w=120:h=10:color=$LIME:t=fill,drawbox=x=60:y=60:w=10:h=120:color=$LIME:t=fill,"
  VF+="drawbox=x=900:y=1850:w=120:h=10:color=$LIME:t=fill,drawbox=x=1010:y=1740:w=10:h=120:color=$LIME:t=fill,"
  VF+="drawtext=fontfile=$FONT_L:x=110:y=120:text='01 / 03':fontsize=34:fontcolor=$ASH:enable='between(t,0,3)',"
  VF+="drawtext=fontfile=$FONT_L:x=110:y=120:text='02 / 03':fontsize=34:fontcolor=$ASH:enable='between(t,3,6)',"
  VF+="drawtext=fontfile=$FONT_L:x=110:y=120:text='03 / 03':fontsize=34:fontcolor=$ASH:enable='between(t,6,9)',"
  VF+="$(draw hook 110 620 98 $BONE 118 "$(on 0 3)")"
  VF+="$(draw line2 110 620 76 $LIME 94 "$(on 3 6)")"
  ;;
esac

# Chiusura comune: marchio, slogan, prodotto e invito finale.
VF+="drawtext=$C:textfile=txt/brand.txt:fontsize=150:fontcolor=$LIME:y=700:$(on 6 9),"
VF+="drawtext=$C:textfile=txt/slogan.txt:fontsize=48:fontcolor=$BONE:y=900:$(on 6 9)"
[ "$NP" -gt 0 ] && VF+=",$(draw product '(w-text_w)/2' 1080 52 $BONE 64 "$(on 6 9)")" && VF="${VF%,}"
[ "$NC" -gt 0 ] && VF+=",$(draw cta '(w-text_w)/2' 1500 56 $LIME 70 "$(on 6 9)")" && VF="${VF%,}"
# Barra di avanzamento in basso, uguale in tutti i modelli.
VF+=",drawbox=x=0:y=1904:w=1080:h=16:color=$ASH:t=fill"
VF+=",drawbox=x=0:y=1904:w=360:h=16:color=$LIME:t=fill:enable='gte(t,0)'"
VF+=",drawbox=x=360:y=1904:w=360:h=16:color=$LIME:t=fill:enable='gte(t,3)'"
VF+=",drawbox=x=720:y=1904:w=360:h=16:color=$LIME:t=fill:enable='gte(t,6)'"

ffmpeg -hide_banner -loglevel error -y \
  -f lavfi -t 9 -i "$SRC" \
  -f lavfi -i "anullsrc=r=48000:cl=stereo" \
  -vf "$BGF,format=yuv420p,$VF" -t 9 -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p \
  -c:a aac -b:a 128k -shortest -movflags +faststart -fflags +bitexact -flags:v +bitexact -flags:a +bitexact out/video.mp4

sha256sum out/video.mp4 | cut -d' ' -f1 > out/video.sha256
echo "OK modello $TPL $(cat out/video.sha256)"
