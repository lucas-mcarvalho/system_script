#!/bin/sh
# Equivalente niri do ~/.config/hypr/lid-monitor-mode.sh
# O niri nao tem espelhamento: "presentation" liga os dois monitores (estendidos).

LAPTOP_OUTPUT="eDP-1"
HDMI_OUTPUT="HDMI-A-1"
LAPTOP_MODE="1920x1080@165"
HDMI_EXTERNAL_MODE="1920x1080@179.961"
HDMI_PRESENTATION_MODE="1920x1080@60"

has_monitor() {
    niri msg outputs 2>/dev/null | grep -q "($1)"
}

case "$1" in
    external)
        if has_monitor "$HDMI_OUTPUT"; then
            niri msg output "$HDMI_OUTPUT" on
            niri msg output "$HDMI_OUTPUT" mode "$HDMI_EXTERNAL_MODE"
            niri msg output "$LAPTOP_OUTPUT" off
            niri msg action focus-workspace 1
        fi
        ;;
    lid-close)
        if has_monitor "$HDMI_OUTPUT"; then
            niri msg output "$HDMI_OUTPUT" on
            niri msg output "$LAPTOP_OUTPUT" off
            niri msg action focus-workspace 1
        else
            systemctl suspend
        fi
        ;;
    presentation|lid-open)
        niri msg output "$LAPTOP_OUTPUT" on
        niri msg output "$LAPTOP_OUTPUT" mode "$LAPTOP_MODE"
        if has_monitor "$HDMI_OUTPUT"; then
            niri msg output "$HDMI_OUTPUT" on
            niri msg output "$HDMI_OUTPUT" mode "$HDMI_PRESENTATION_MODE"
        fi
        niri msg action focus-workspace 1
        ;;
    laptop)
        niri msg output "$LAPTOP_OUTPUT" on
        niri msg output "$LAPTOP_OUTPUT" mode "$LAPTOP_MODE"
        niri msg output "$HDMI_OUTPUT" off
        niri msg action focus-workspace 1
        ;;
esac
