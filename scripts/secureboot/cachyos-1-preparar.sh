#!/bin/bash
# CachyOS — Fase 1 (Secure Boot ainda DESLIGADO): cria chaves próprias com o
# sbctl, reinstala o GRUB com todos os módulos embutidos e assina tudo.
# Não mexe nas chaves do firmware (isso é a fase 2: arch-2-registrar-chaves.sh).
#
# Layout esperado (padrão do instalador do CachyOS com GRUB):
#   ESP em /boot/efi, GRUB em /boot/grub, entrada do firmware "cachyos"
#   apontando para \EFI\cachyos\grubx64.efi, kernels /boot/vmlinuz-linux-cachyos*
set -euo pipefail
[ "$EUID" -eq 0 ] || { echo "rode com sudo"; exit 1; }

ESP=/boot/efi
BOOTDIR=/boot
GRUBDIR=$BOOTDIR/grub
CFG=$GRUBDIR/grub.cfg
BOOTLOADER_ID=cachyos
MODDIR=/usr/lib/grub/x86_64-efi

USER_REAL=${SUDO_USER:-$(logname 2>/dev/null || echo root)}
USER_HOME=$(getent passwd "$USER_REAL" | cut -d: -f6)
OUT=$USER_HOME/secureboot

# --- checagens ---------------------------------------------------------------
for bin in sbctl grub-install grub-mkconfig efibootmgr; do
  command -v "$bin" >/dev/null || { echo "falta '$bin' (sudo pacman -S sbctl grub efibootmgr)"; exit 1; }
done
findmnt "$ESP" >/dev/null || { echo "ESP não está montada em $ESP"; exit 1; }
[ -f "$CFG" ] || { echo "não achei $CFG"; exit 1; }
if sbctl status 2>/dev/null | grep -q 'Secure Boot:.*Enabled'; then
  echo "O Secure Boot já está LIGADO. Desligue na BIOS antes de rodar a fase 1."; exit 1
fi
if grep -q '^GRUB_THEME=' /etc/default/grub; then
  echo "AVISO: GRUB_THEME ainda está ativo em /etc/default/grub. Temas carregam"
  echo "fontes/imagens de fora e podem falhar com Secure Boot. Recomendo comentar."
fi

mkdir -p "$OUT"

echo "==> Backup da ESP e do /boot/grub em $OUT"
tar -C "$ESP" -cf "$OUT/esp-backup.tar" .
tar -C "$BOOTDIR" -cf "$OUT/boot-grub-backup.tar" grub

echo "==> Chaves do sbctl"
[ -d /var/lib/sbctl/keys/db ] || sbctl create-keys

echo "==> Calculando módulos do GRUB"
# Base recomendada pela ArchWiki para GRUB sem shim
mods="all_video boot btrfs cat chain configfile echo efifwsetup efinet ext2 fat
font gettext gfxmenu gfxterm gfxterm_background gzio halt help iso9660 jpeg
keystatus loadenv loopback linux ls lsefi lsefimmap lsefisystab memdisk minicmd
normal ntfs part_msdos part_gpt password_pbkdf2 png probe reboot regexp search
search_fs_uuid search_fs_file search_label serial sleep smbios test tpm true
video bli blsuki efibootnext"
cfgs="$CFG"; [ -f "$GRUBDIR/grub-btrfs.cfg" ] && cfgs="$cfgs $GRUBDIR/grub-btrfs.cfg"
# módulos citados via insmod
mods="$mods $(grep -hoP '^\s*insmod\s+\K\S+' $cfgs | tr -d '"' || true)"
# módulos que fornecem cada comando usado no cfg
for cmd in $(awk '{print $1}' $cfgs | grep -E '^[a-z_][a-z0-9_.-]*$' | sort -u); do
  m=$(grep -E "^\*?${cmd//./\\.}: " $MODDIR/command.lst | head -1 | cut -d' ' -f2 || true)
  [ -n "$m" ] && mods="$mods $m"
done
# só os que existem
final=""
for m in $(echo $mods | tr ' ' '\n' | sort -u); do
  [ -f "$MODDIR/$m.mod" ] && final="$final $m"
done
echo "$final" > "$OUT/grub-modules.txt"
echo "    $(echo $final | wc -w) módulos (lista em $OUT/grub-modules.txt)"

echo "==> Reinstalando GRUB em \\EFI\\$BOOTLOADER_ID (mesma entrada do firmware)"
grub-install --target=x86_64-efi --efi-directory="$ESP" --boot-directory="$BOOTDIR" \
  --bootloader-id="$BOOTLOADER_ID" --disable-shim-lock --modules="$final"
grub-mkconfig -o "$CFG"

echo "==> Assinando (o sbctl guarda a lista e reassina sozinho nas atualizações)"
sbctl sign -s "$ESP/EFI/$BOOTLOADER_ID/grubx64.efi"
shopt -s nullglob
kernels=("$BOOTDIR"/vmlinuz-*)
[ ${#kernels[@]} -gt 0 ] || { echo "nenhum kernel em $BOOTDIR/vmlinuz-*"; exit 1; }
for k in "${kernels[@]}"; do sbctl sign -s "$k"; done

echo "==> Ordem de boot: CachyOS primeiro"
cur=$(efibootmgr | grep -iP "^Boot[0-9A-F]{4}\*?\s+$BOOTLOADER_ID\b" | grep -oP '^Boot\K[0-9A-F]{4}' | head -1 || true)
if [ -n "$cur" ]; then
  order=$(efibootmgr | awk '/^BootOrder/{print $2}')
  rest=$(echo "$order" | tr ',' '\n' | grep -vx "$cur" | paste -sd, -)
  efibootmgr -o "$cur${rest:+,$rest}" >/dev/null
else
  echo "AVISO: não achei a entrada '$BOOTLOADER_ID' no firmware."
fi

chown -R "$USER_REAL": "$OUT"

echo "==> Verificação"
sbctl verify || true
efibootmgr | head -5
echo
echo "OK. Reinicie (Secure Boot ainda DESLIGADO) e confirme que GRUB, CachyOS e Windows sobem."
echo "Depois: BIOS em Setup Mode -> sudo ./scripts/secureboot/arch-2-registrar-chaves.sh"
echo
echo "IMPORTANTE: se um dia rodar grub-install na mão, rode este script de novo"
echo "(um GRUB sem os módulos embutidos não abre com o Secure Boot ligado)."
