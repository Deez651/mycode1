#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

APP="mycode"
URL="https://github.com/Deez651/mycode1/releases/download/termux/$APP"

main() {
  if [ -z "${PREFIX:-}" ] || ! command -v pkg >/dev/null; then
    echo "Запусти этот скрипт в Termux"
    exit 1
  fi
  if [ "$(uname -m)" != "aarch64" ]; then
    echo "Нужен 64-битный телефон (aarch64)"
    exit 1
  fi

  local dir="$PREFIX/opt/$APP"
  local root="$dir/root"
  local loader="$PREFIX/glibc/lib/ld-linux-aarch64.so.1"

  echo "[1/4] Ставлю пакеты Termux..."
  pkg update -y </dev/null
  pkg install -y curl git ripgrep proot glibc-repo </dev/null
  pkg update -y </dev/null
  pkg install -y glibc-runner </dev/null
  pkg install -y gcc-libs-glibc </dev/null || echo "gcc-libs-glibc не установился, продолжаю"

  if [ ! -e "$loader" ]; then
    echo "Не найден файл $loader"
    exit 1
  fi

  echo "[2/4] Скачиваю $APP..."
  mkdir -p "$dir" "$root"/{lib,etc,usr,bin,tmp,dev,proc,sys,data}
  curl -fL --retry 3 -o "$dir/$APP.new" "$URL"
  chmod 755 "$dir/$APP.new"
  mv -f "$dir/$APP.new" "$dir/$APP"

  echo "[3/4] Создаю команду $APP..."
  cp -L "$loader" "$root/lib/ld-linux-aarch64.so.1"
  chmod 755 "$root/lib/ld-linux-aarch64.so.1"
  printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n' > "$root/etc/resolv.conf"
  printf '127.0.0.1 localhost\n::1 localhost\n' > "$root/etc/hosts"
  printf 'termux:x:%s:%s::%s:%s\n' "$(id -u)" "$(id -g)" "$HOME" "$PREFIX/bin/bash" > "$root/etc/passwd"

  cat > "$PREFIX/bin/$APP" <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
P="/data/data/com.termux/files/usr"
DIR="$P/opt/mycode"
ARGS=(--kill-on-exit -r "$DIR/root" -b "$P:/usr" -b "$P/bin:/bin" -b "$P/tmp:/tmp")
for d in /dev /proc /sys /data /system /apex /vendor /product /system_ext /odm /linkerconfig/ld.config.txt /storage /sdcard; do
  [ -e "$d" ] && ARGS+=(-b "$d")
done
unset LD_PRELOAD LD_LIBRARY_PATH
export OPENCODE_DISABLE_AUTOUPDATE=1
exec "$P/bin/proot" "${ARGS[@]}" -w "$PWD" "$DIR/mycode" "$@"
EOF
  chmod 755 "$PREFIX/bin/$APP"

  echo "[4/4] Проверяю запуск..."
  if "$PREFIX/bin/$APP" --version </dev/null; then
    echo "Готово! Запускай: $APP"
  else
    echo "Установилось, но не запускается. Пришли скрин этого текста."
    exit 1
  fi
}

main "$@"
