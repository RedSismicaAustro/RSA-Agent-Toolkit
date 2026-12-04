#!/usr/bin/env bash
# ==============================================================================
# Script de Autocompletado Bash para gestionar_montajes.sh
# Ubicación: /home/rsa/git/scripts/autocompletar_montajes.bash
# Red Sísmica del Austro (RSA)
# ==============================================================================

_gestionar_montajes_complete() {
    local cur prev
    COMPREPLY=()
    cur="${COMP_WORDS[COMP_CWORD]}"
    prev="${COMP_WORDS[COMP_CWORD-1]}"

    local comandos="conectar desconectar estado menu ayuda instalar-completado c d s"
    local dispositivos="dev00 ubuntu pi todos all"

    if [ "$COMP_CWORD" -eq 1 ]; then
        COMPREPLY=( $(compgen -W "$comandos" -- "$cur") )
        return 0
    elif [ "$COMP_CWORD" -eq 2 ]; then
        case "$prev" in
            conectar|c|mount|desconectar|d|umount)
                COMPREPLY=( $(compgen -W "$dispositivos" -- "$cur") )
                return 0
                ;;
            *)
                COMPREPLY=()
                return 0
                ;;
        esac
    fi
}

# Registrar autocompletado para diferentes formas de llamada
complete -F _gestionar_montajes_complete gm
complete -F _gestionar_montajes_complete gmontajes
complete -F _gestionar_montajes_complete ./gmontajes.sh
complete -F _gestionar_montajes_complete gmontajes.sh
complete -F _gestionar_montajes_complete ./scripts/gestionar_montajes.sh
complete -F _gestionar_montajes_complete scripts/gestionar_montajes.sh
complete -F _gestionar_montajes_complete /home/rsa/git/scripts/gestionar_montajes.sh
complete -F _gestionar_montajes_complete gestionar_montajes.sh
complete -F _gestionar_montajes_complete ./gestionar_montajes.sh
