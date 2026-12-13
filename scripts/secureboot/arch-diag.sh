#!/bin/bash
# Diagnóstico de Secure Boot (Arch e CachyOS). Rode com sudo.
USER_REAL=${SUDO_USER:-$(logname 2>/dev/null || echo root)}
OUT=$(getent passwd "$USER_REAL" | cut -d: -f6)/secureboot/diag.txt
mkdir -p "$(dirname "$OUT")"
{
echo "== sbctl status"; sbctl status
echo "== sbctl verify"; sbctl verify
echo "== efibootmgr"; efibootmgr -v
echo "== efi files"; find /boot/efi -iname '*.efi'
echo "== grub.cfg entries"; grep -hA5 menuentry /boot/efi/grub/grub.cfg /boot/grub/grub.cfg 2>/dev/null | head -60
} > "$OUT" 2>&1
chmod 644 "$OUT"; chown "$USER_REAL": "$OUT" "$(dirname "$OUT")"; echo "ok -> $OUT"
