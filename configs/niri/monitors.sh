#!/bin/sh
# Equivalente do monitors.lua do Hyprland.
# Com monitor externo: painel interno DESLIGADO, HDMI em 1920x1080@179.96.
# Sem externo: painel interno ligado em 1920x1080@165.
# Uso: monitors.sh         aplica o layout uma vez
#      monitors.sh --watch aplica e reaplica a cada hotplug

LAPTOP="eDP-1"
EXTERNAL="HDMI-A-1"
LAPTOP_MODE="1920x1080@165"
EXTERNAL_MODE="1920x1080@179.961"
EXTERNAL_CHECK="$HOME/.config/hypr/external-connected.sh"

apply() {
    if "$EXTERNAL_CHECK"; then
        niri msg output "$EXTERNAL" on
        niri msg output "$EXTERNAL" mode "$EXTERNAL_MODE"
        niri msg output "$EXTERNAL" position set x=0 y=0
        niri msg output "$LAPTOP" off
    else
        # Fail-safe: nunca deixar zero monitor ativo.
        niri msg output "$LAPTOP" on
        niri msg output "$LAPTOP" mode "$LAPTOP_MODE"
        niri msg output "$LAPTOP" position set x=0 y=0
    fi
}

apply

if [ "$1" = "--watch" ]; then
    udevadm monitor --udev --subsystem-match=drm | while read -r _; do
        # Debounce: espera a rajada de eventos assentar e descarta o resto.
        sleep 2
        while read -r -t 0.2 _; do :; done
        apply
    done
fi
