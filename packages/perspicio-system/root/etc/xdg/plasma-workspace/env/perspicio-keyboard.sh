# O KWin em Wayland não lê o teclado escolhido na instalação (/etc/default/keyboard) e usaria o
# americano. Isto informa o layout do sistema como padrão. O que a pessoa escolher depois, nas
# configurações de teclado, tem prioridade.
if [ -z "${XKB_DEFAULT_LAYOUT-}" ] && [ -r /etc/default/keyboard ]; then
    _perspicio_kb=$(. /etc/default/keyboard && printf '%s|%s|%s|%s' "${XKBMODEL-}" "${XKBLAYOUT-}" "${XKBVARIANT-}" "${XKBOPTIONS-}")
    IFS='|' read -r XKB_DEFAULT_MODEL XKB_DEFAULT_LAYOUT XKB_DEFAULT_VARIANT XKB_DEFAULT_OPTIONS <<EOF
$_perspicio_kb
EOF
    if [ -n "$XKB_DEFAULT_LAYOUT" ]; then
        export XKB_DEFAULT_MODEL XKB_DEFAULT_LAYOUT XKB_DEFAULT_VARIANT XKB_DEFAULT_OPTIONS
    else
        unset XKB_DEFAULT_MODEL XKB_DEFAULT_LAYOUT XKB_DEFAULT_VARIANT XKB_DEFAULT_OPTIONS
    fi
    unset _perspicio_kb
fi
