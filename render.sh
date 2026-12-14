#!/usr/bin/env bash
# Monta un video verticale 1080x1920 di 9 secondi con lo stile VØRNYX.
# Input da variabili d'ambiente: POST_ID, HOOK, LINE2, CTA. Output: out/video.mp4
set -euo pipefail

FONT="${FONT:-/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf}"
[[ "${POST_ID:-}" =~ ^[A-Za-z0-9._-]{1,60}$ ]] || { echo "POST_ID non valido"; exit 1; }

mkdir -p out txt
clean() { printf '%s' "$1" | tr -d '\r' | tr '\n' ' ' | cut -c1-"$2" | fold -s -w "$3"; }
clean "${HOOK:-}" 90 16 > txt/hook.txt
clean "${LINE2:-}" 120 20 > txt/line2.txt
clean "${CTA:-}" 60 24 > txt/cta.txt
printf '%s' 'VØRNYX' > txt/brand.txt
printf '%s' 'BUILT OUTSIDE THE SYSTEM' > txt/slogan.txt
for f in hook line2; do [ -s "txt/$f.txt" ] || { echo "Testo $f vuoto"; exit 1; }; done

fade() { echo "if(lt(t,$1+0.4),(t-$1)/0.4,if(gt(t,$2-0.4),($2-t)/0.4,1))"; }
T="fontfile=$FONT:x=(w-text_w)/2"
VF="drawbox=x=80:y=520:w=920:h=8:color=0xC4FF42:t=fill,"
VF+="drawtext=$T+6:textfile=txt/hook.txt:fontsize=96:fontcolor=0xC4FF42:line_spacing=18:y=640:enable='between(t,0,3)':alpha='0.45*$(fade 0 3)',"
VF+="drawtext=$T:textfile=txt/hook.txt:fontsize=96:fontcolor=0xF1F1EA:line_spacing=18:y=640:enable='between(t,0,3)':alpha='$(fade 0 3)',"
VF+="drawtext=$T:textfile=txt/line2.txt:fontsize=76:fontcolor=0xF1F1EA:line_spacing=16:y=640:enable='between(t,3,6)':alpha='$(fade 3 6)',"
VF+="drawtext=$T:textfile=txt/brand.txt:fontsize=150:fontcolor=0xC4FF42:y=700:enable='between(t,6,9)':alpha='$(fade 6 9)',"
VF+="drawtext=$T:textfile=txt/slogan.txt:fontsize=48:fontcolor=0xF1F1EA:y=900:enable='between(t,6,9)':alpha='$(fade 6 9)'"
if [ -s txt/cta.txt ]; then
  VF+=",drawtext=$T:textfile=txt/cta.txt:fontsize=56:fontcolor=0xC4FF42:line_spacing=12:y=1500:enable='between(t,6,9)':alpha='$(fade 6 9)'"
fi

ffmpeg -hide_banner -loglevel error -y \
  -f lavfi -i "color=c=0x101110:s=1080x1920:d=9:r=30" \
  -f lavfi -i "anullsrc=r=48000:cl=stereo" \
  -vf "$VF" -t 9 -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p \
  -c:a aac -b:a 128k -shortest -movflags +faststart out/video.mp4

sha256sum out/video.mp4 | cut -d' ' -f1 > out/video.sha256
echo "OK $(cat out/video.sha256)"
