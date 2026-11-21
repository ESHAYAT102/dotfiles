#!/bin/bash
# Measures this machine's storage for the island's storage card, in the background
# and read-only: nothing is changed or deleted. Prints one record per line:
#   T <total_bytes> <used_bytes>    the disk that holds /home
#   P <path>                        what is being measured now
#   A <idx> <bytes>                 a finished path's size, added to category idx
#   F <idx> <text>                  a real fact about category idx
#   C <path>                        a cache entry (for the "Clearing caches" line)
#   R <path>                        a Trash entry (for the "Emptying the Trash" line)
#   E                               done
# Categories (idx): 0 Apps 1 Developer 2 Photos 3 Movies 4 Documents 5 Music 6 System data 7 Caches 8 Trash
export LC_ALL=C
H="$HOME"
tilde() { printf '%s' "${1/#$H/\~}"; }
bytes() { du -sxB1 -- "$1" 2>/dev/null | awk 'NR==1{print $1}' ; }
human() { awk -v b="$1" 'BEGIN{ if (b>=1e9) printf "%.1f GB", b/1e9; else if (b>=1e6) printf "%.0f MB", b/1e6; else printf "%.0f KB", b/1e3 }'; }
measure() { # idx path
  local idx=$1 p=$2 b
  [ -e "$p" ] || return 0
  echo "P $(tilde "$p")"
  b=$(nice -n 19 ionice -c3 du -sxB1 -- "$p" 2>/dev/null | awk 'NR==1{print $1}')
  echo "A $idx ${b:-0}"
}

read -r total used < <(df -B1 --output=size,used "$H" 2>/dev/null | awk 'NR==2{print $1, $2}')
echo "T ${total:-0} ${used:-0}"

# --- 0 Apps: what the package manager says is installed, plus Flatpaks and /opt
echo "P /var/lib/pacman/local"
if command -v pacman >/dev/null 2>&1; then
  pk=$(pacman -Qi 2>/dev/null | awk -F': *' '
    /^Name/ {n=$2}
    /^Installed Size/ { split($2,a," "); m=1; if(a[2]=="KiB")m=1024; else if(a[2]=="MiB")m=1048576; else if(a[2]=="GiB")m=1073741824; s=a[1]*m; sum+=s; cnt++; if(s>best){best=s; bn=n} }
    END { printf "%d %d %s %d", sum, cnt, bn, best }')
  set -- $pk
  echo "A 0 ${1:-0}"
  pkgs=${2:-0}; bigname=${3:-}; bigsize=${4:-0}
fi
fp=0
for d in /var/lib/flatpak "$H/.local/share/flatpak"; do
  [ -d "$d" ] && { echo "P $(tilde "$d")"; b=$(nice -n 19 ionice -c3 du -sxB1 -- "$d" 2>/dev/null | awk 'NR==1{print $1}'); echo "A 0 ${b:-0}"; fp=$((fp+${b:-0})); }
done
[ -d /opt ] && { echo "P /opt"; b=$(nice -n 19 ionice -c3 du -sxB1 /opt 2>/dev/null | awk 'NR==1{print $1}'); echo "A 0 ${b:-0}"; }
nfp=$(flatpak list --app 2>/dev/null | wc -l)
fact="$pkgs packages"
[ "${nfp:-0}" -gt 0 ] && fact="$fact and $nfp Flatpak apps"
[ -n "$bigname" ] && fact="$fact. $bigname is the largest at $(human "$bigsize")."
echo "F 0 $fact"

# --- 1 Developer: code, toolchains and package stores
devs=("$H/code" "$H/Code" "$H/projects" "$H/dev" "$H/.cargo" "$H/.rustup" "$H/.bun" "$H/.npm" "$H/.pnpm-store" "$H/.local/share/pnpm" "$H/.local/share/mise" "$H/.local/share/uv" "$H/.local/share/go" "$H/go" "$H/.gradle" "$H/.m2" "$H/.local/share/vite-plus" "$H/.local/share/nvim" "$H/.nvm" "$H/.deno" "$H/.docker")
bestb=0; bestp=""; devtotal=0
for d in "${devs[@]}"; do
  [ -d "$d" ] || continue
  echo "P $(tilde "$d")"
  b=$(nice -n 19 ionice -c3 du -sxB1 -- "$d" 2>/dev/null | awk 'NR==1{print $1}'); b=${b:-0}
  echo "A 1 $b"; devtotal=$((devtotal+b))
  [ "$b" -gt "$bestb" ] && { bestb=$b; bestp=$d; }
done
nproj=$(find "$H/code" "$H/Code" -maxdepth 2 -name .git 2>/dev/null | wc -l)
fact=""
[ -n "$bestp" ] && fact="$(tilde "$bestp") is the largest at $(human "$bestb")."
[ "${nproj:-0}" -gt 0 ] && fact="$fact $nproj Git projects."
echo "F 1 ${fact:-No developer folders found.}"

# --- 2 Photos, 3 Movies, 4 Documents, 5 Music
count_files() { # dir regex -> count
  find "$1" -type f 2>/dev/null | grep -ciE "$2"
}
biggest() { # dir -> "name<TAB>bytes"
  find "$1" -type f -printf '%s\t%f\n' 2>/dev/null | sort -rn | head -1 | awk -F'\t' '{print $2 "\t" $1}'
}
for spec in "2:$H/Pictures" "3:$H/Videos" "3:$H/Movies" "4:$H/Documents" "4:$H/Downloads" "4:$H/Desktop" "5:$H/Music"; do
  idx=${spec%%:*}; d=${spec#*:}
  measure "$idx" "$d"
done
np=$(count_files "$H/Pictures" '\.(jpe?g|png|heic|webp|gif|raw|dng|tiff?|avif)$')
nv=$(find "$H/Pictures" -type f 2>/dev/null | grep -ciE '\.(mp4|mov|mkv|webm)$')
if [ "${np:-0}" -gt 0 ]; then f="$np photos"; [ "${nv:-0}" -gt 0 ] && f="$f and $nv videos"; echo "F 2 $f."; else echo "F 2 No photos in ~/Pictures."; fi
mv=0; mb=""; for d in "$H/Videos" "$H/Movies"; do [ -d "$d" ] && mv=$((mv+$(count_files "$d" '\.(mp4|mov|mkv|webm|avi|m4v)$'))); done
for d in "$H/Videos" "$H/Movies"; do [ -d "$d" ] && { r=$(biggest "$d"); [ -n "$r" ] && { [ "${r#*$'\t'}" -gt "${mb#*$'\t'}" ] 2>/dev/null || [ -z "$mb" ]; } && mb=$r; }; done
if [ -n "$mb" ]; then echo "F 3 $mv videos. ${mb%%$'\t'*} is the largest at $(human "${mb#*$'\t'}")."; else echo "F 3 No videos in ~/Videos."; fi
bd=""; for d in "$H/Documents" "$H/Downloads"; do [ -d "$d" ] && { r=$(biggest "$d"); [ -n "$r" ] && { [ -z "$bd" ] || [ "${r#*$'\t'}" -gt "${bd#*$'\t'}" ]; } && bd=$r; }; done
if [ -n "$bd" ]; then echo "F 4 Your largest file is ${bd%%$'\t'*} at $(human "${bd#*$'\t'}")."; else echo "F 4 No documents found."; fi
ns=$(count_files "$H/Music" '\.(mp3|flac|ogg|opus|m4a|wav|aac)$')
if [ "${ns:-0}" -gt 0 ]; then echo "F 5 $ns songs."; else echo "F 5 No music in ~/Music."; fi

# --- 6 System data: logs, swap and the parts of / that no app owns; the rest is worked out by the card
for d in /var/log /var/lib/systemd /var/tmp /boot /etc /root; do measure 6 "$d"; done
swap=$(awk 'NR>1 && $1 !~ /zram/ {s+=$3} END{printf "%d", s*1024}' /proc/swaps 2>/dev/null)
logs=$(journalctl --disk-usage 2>/dev/null | grep -o '[0-9.]*[KMG]' | head -1 | sed -E 's/([KMG])$/ \1B/')
f="Logs, settings and everything the system keeps for itself."
[ "${swap:-0}" -gt 0 ] && f="$f Swap takes $(human "$swap")."
[ -n "$logs" ] && f="$f The journal takes ${logs}."
echo "F 6 $f"

# --- 7 Caches: ~/.cache and the package caches
echo "P $(tilde "$H/.cache")"
b=$(nice -n 19 ionice -c3 du -sxB1 -- "$H/.cache" 2>/dev/null | awk 'NR==1{print $1}'); echo "A 7 ${b:-0}"
big=$(nice -n 19 ionice -c3 du -sxB1 -- "$H"/.cache/* 2>/dev/null | sort -rn | head -12)
bn=""; bb=0
while read -r sz p; do [ -z "$p" ] && continue; echo "C $(tilde "$p")"; [ "$bb" -eq 0 ] && { bb=$sz; bn=$(basename "$p"); }; done <<< "$big"
for d in /var/cache; do [ -d "$d" ] && { echo "P $d"; b=$(nice -n 19 ionice -c3 du -sxB1 -- "$d" 2>/dev/null | awk 'NR==1{print $1}'); echo "A 7 ${b:-0}"; echo "C $d/pacman"; }; done
if [ -n "$bn" ]; then echo "F 7 $bn is the largest at $(human "$bb"). Apps rebuild these when they need them again."; else echo "F 7 Apps rebuild these when they need them again."; fi

# --- 8 Trash
T="$H/.local/share/Trash"
measure 8 "$T"
nt=$(ls -A "$T/files" 2>/dev/null | wc -l)
ls -A "$T/files" 2>/dev/null | head -12 | while read -r n; do echo "R ~/.local/share/Trash/files/$n"; done
if [ "${nt:-0}" -gt 0 ]; then echo "F 8 $nt items you already deleted. Empty it to free the space."; else echo "F 8 The Trash is empty."; fi

echo E
