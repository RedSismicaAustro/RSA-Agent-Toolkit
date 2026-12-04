#!/usr/bin/env bash
# ==============================================================================
# Script de Gestión de Montajes SSHFS - Red Sísmica del Austro (RSA)
# Ubicación: /home/rsa/git/scripts/gestionar_montajes.sh
# ==============================================================================

# Directorios de referencia
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
MONTAJES_DIR="$WORKSPACE_DIR/montajes"

# ------------------------------------------------------------------------------
# Configuración de Dispositivos
# ------------------------------------------------------------------------------
# 1. Acelerógrafo DEV00 (Raspberry Pi de adquisición)
DEV00_NAME="Acelerógrafo DEV00"
DEV00_HOST="acelerografo-dev00"
DEV00_REMOTE="/home/rsa/git/RSA-Acelerografo"
DEV00_MOUNT="$MONTAJES_DIR/acelerografo-DEV00"

# 2. Servidor Ubuntu (Servidor central RSA)
UBUNTU_NAME="Servidor Ubuntu"
UBUNTU_HOST="ubuntu-server"
UBUNTU_REMOTE="/home/rsa/git/"
UBUNTU_MOUNT="$MONTAJES_DIR/server-ubuntu"

# 3. Servidor Pi (Dispositivo remoto Raspberry Pi)
# Nota: Si no tienes el alias 'server-pi' en ~/.ssh/config, puedes
# definir aquí directamente el usuario y la IP (ej. rsa@10.22.147.XX)
PI_NAME="Servidor Pi"
PI_HOST="server-pi"
PI_REMOTE="/home/rsa/git/"
PI_MOUNT="$MONTAJES_DIR/server-pi"

# Opciones estándar de SSHFS
SSHFS_OPTS="-o reconnect"

# ------------------------------------------------------------------------------
# Colores para salida de terminal
# ------------------------------------------------------------------------------
GREEN="\033[0;32m"
RED="\033[0;31m"
YELLOW="\033[1;33m"
BLUE="\033[0;34m"
CYAN="\033[0;36m"
BOLD="\033[1m"
RESET="\033[0m"

# ------------------------------------------------------------------------------
# Funciones Auxiliares
# ------------------------------------------------------------------------------
is_mounted() {
    local mount_point="$1"
    mountpoint -q "$mount_point" 2>/dev/null
}

conectar_dispositivo() {
    local name="$1"
    local host="$2"
    local remote_path="$3"
    local mount_point="$4"

    echo -e "${BLUE}▶ Conectando $name...${RESET}"

    # Asegurar que el punto de montaje exista
    mkdir -p "$mount_point"

    if is_mounted "$mount_point"; then
        echo -e "  ${YELLOW}⚠ Ya se encuentra montado en:${RESET} $mount_point"
        return 0
    fi

    # Ejecutar montaje SSHFS
    sshfs "$host:$remote_path" "$mount_point" $SSHFS_OPTS 2>/tmp/sshfs_err.log
    local status=$?

    if [ $status -eq 0 ] && is_mounted "$mount_point"; then
        echo -e "  ${GREEN}✓ Conexión exitosa:${RESET} $host:$remote_path -> $mount_point"
        rm -f /tmp/sshfs_err.log
    else
        echo -e "  ${RED}✗ Error al conectar $name:${RESET}"
        if [ -s /tmp/sshfs_err.log ]; then
            cat /tmp/sshfs_err.log | sed 's/^/    /'
        else
            echo "    No se pudo montar. Verifica la conexión SSH con: ssh $host"
        fi
        rm -f /tmp/sshfs_err.log
        return 1
    fi
}

desconectar_dispositivo() {
    local name="$1"
    local mount_point="$2"

    echo -e "${BLUE}▶ Desconectando $name...${RESET}"

    if ! is_mounted "$mount_point"; then
        echo -e "  ${YELLOW}ℹ No estaba montado:${RESET} $mount_point"
        return 0
    fi

    # Desmontaje forzado/lazy con fusermount
    fusermount -uz "$mount_point" 2>/tmp/fusermount_err.log
    local status=$?

    if [ $status -eq 0 ] && ! is_mounted "$mount_point"; then
        echo -e "  ${GREEN}✓ Desmontado correctamente:${RESET} $mount_point"
        rm -f /tmp/fusermount_err.log
    else
        echo -e "  ${RED}✗ Error al desmontar $name:${RESET}"
        if [ -s /tmp/fusermount_err.log ]; then
            cat /tmp/fusermount_err.log | sed 's/^/    /'
        fi
        rm -f /tmp/fusermount_err.log
        return 1
    fi
}

mostrar_estado() {
    echo -e "\n${BOLD}=== Estado Actual de Montajes SSHFS ===${RESET}"
    
    # DEV00
    if is_mounted "$DEV00_MOUNT"; then
        echo -e "  1. $DEV00_NAME ($DEV00_HOST): [ ${GREEN}CONECTADO${RESET} ] -> $DEV00_MOUNT"
    else
        echo -e "  1. $DEV00_NAME ($DEV00_HOST): [ ${RED}DESCONECTADO${RESET} ]"
    fi

    # Ubuntu
    if is_mounted "$UBUNTU_MOUNT"; then
        echo -e "  2. $UBUNTU_NAME ($UBUNTU_HOST): [ ${GREEN}CONECTADO${RESET} ] -> $UBUNTU_MOUNT"
    else
        echo -e "  2. $UBUNTU_NAME ($UBUNTU_HOST): [ ${RED}DESCONECTADO${RESET} ]"
    fi

    # Server Pi
    if is_mounted "$PI_MOUNT"; then
        echo -e "  3. $PI_NAME ($PI_HOST): [ ${GREEN}CONECTADO${RESET} ] -> $PI_MOUNT"
    else
        echo -e "  3. $PI_NAME ($PI_HOST): [ ${RED}DESCONECTADO${RESET} ]"
    fi
    echo ""
}

conectar_todos() {
    echo -e "\n${BOLD}--- Conectando todos los dispositivos ---${RESET}"
    conectar_dispositivo "$DEV00_NAME" "$DEV00_HOST" "$DEV00_REMOTE" "$DEV00_MOUNT"
    conectar_dispositivo "$UBUNTU_NAME" "$UBUNTU_HOST" "$UBUNTU_REMOTE" "$UBUNTU_MOUNT"
    conectar_dispositivo "$PI_NAME" "$PI_HOST" "$PI_REMOTE" "$PI_MOUNT"
}

desconectar_todos() {
    echo -e "\n${BOLD}--- Desconectando todos los dispositivos ---${RESET}"
    desconectar_dispositivo "$DEV00_NAME" "$DEV00_MOUNT"
    desconectar_dispositivo "$UBUNTU_NAME" "$UBUNTU_MOUNT"
    desconectar_dispositivo "$PI_NAME" "$PI_MOUNT"
}

instalar_autocompletado() {
    echo -e "\n${BLUE}▶ Instalando autocompletado con TAB y alias 'gm' y 'gmontajes'...${RESET}"
    local rc_file="$HOME/.bashrc"
    local alias_file="$HOME/.bash_aliases"
    local comp_script="$SCRIPT_DIR/autocompletar_montajes.bash"

    # 1. Añadir/actualizar alias en ~/.bash_aliases
    if [ -f "$alias_file" ]; then
        # Limpiar entradas previas de montajes para evitar colisiones
        sed -i "/alias montajes=/d" "$alias_file" 2>/dev/null
        sed -i "/alias gm=/d" "$alias_file" 2>/dev/null
        sed -i "/alias gmontajes=/d" "$alias_file" 2>/dev/null
    fi

    echo "alias gm='$SCRIPT_DIR/gestionar_montajes.sh'" >> "$alias_file"
    echo "alias gmontajes='$SCRIPT_DIR/gestionar_montajes.sh'" >> "$alias_file"
    echo -e "  ${GREEN}✓ Alias 'gm' y 'gmontajes' configurados en $alias_file${RESET}"

    # 2. Añadir carga de autocompletado a ~/.bashrc si no existe
    if ! grep -q "autocompletar_montajes.bash" "$rc_file" 2>/dev/null; then
        echo "" >> "$rc_file"
        echo "# Autocompletado para gestor de montajes SSHFS (RSA)" >> "$rc_file"
        echo "[ -f \"$comp_script\" ] && . \"$comp_script\"" >> "$rc_file"
        echo -e "  ${GREEN}✓ Autocompletado agregado a $rc_file${RESET}"
    else
        sed -i "s|.*autocompletar_montajes\.bash.*|[ -f \"$comp_script\" ] \&\& . \"$comp_script\"|" "$rc_file"
        echo -e "  ${GREEN}✓ Ruta de autocompletado actualizada en $rc_file${RESET}"
    fi

    echo ""
    echo -e "${BOLD}Para activarlo inmediatamente en esta terminal, ejecuta:${RESET}"
    echo -e "  ${CYAN}source ~/.bashrc${RESET}"
    echo ""
    echo -e "Ahora podrás usar ${BOLD}gm <TAB>${RESET} o ${BOLD}gmontajes <TAB>${RESET} desde cualquier carpeta."
}

mostrar_ayuda() {
    echo -e "${BOLD}Uso:${RESET} $0 [COMANDO] [DISPOSITIVO]"
    echo ""
    echo -e "${BOLD}Comandos disponibles:${RESET}"
    echo "  conectar, c, mount          Conectar dispositivo(s)"
    echo "  desconectar, d, umount      Desconectar dispositivo(s)"
    echo "  estado, s, status           Mostrar estado de las conexiones"
    echo "  instalar-completado         Instala autocompletado [TAB] y alias 'gm' / 'gmontajes'"
    echo "  menu, -i                    Abrir menú interactivo (por defecto si no hay argumentos)"
    echo "  ayuda, -h, --help           Mostrar esta ayuda"
    echo ""
    echo -e "${BOLD}Dispositivos disponibles:${RESET}"
    echo "  dev00                       $DEV00_NAME"
    echo "  ubuntu                      $UBUNTU_NAME"
    echo "  pi                          $PI_NAME"
    echo "  todos, all                  Todos los dispositivos (opción por defecto)"
    echo ""
    echo -e "${BOLD}Ejemplos:${RESET}"
    echo "  gm                          # Abre el menú interactivo"
    echo "  gm conectar todos           # Conecta los 3 dispositivos"
    echo "  gm c dev00                  # Conecta solo acelerografo-DEV00"
    echo "  gm desconectar ubuntu       # Desconecta solo el servidor Ubuntu"
    echo "  gm d todos                  # Desconecta todos los dispositivos"
    echo "  gm estado                   # Muestra qué dispositivos están montados"
}

menu_interactivo() {
    while true; do
        clear
        echo -e "${CYAN}${BOLD}====================================================${RESET}"
        echo -e "${CYAN}${BOLD}    GESTOR DE MONTAJES SSHFS - RED SÍSMICA DEL AUSTRO${RESET}"
        echo -e "${CYAN}${BOLD}====================================================${RESET}"
        mostrar_estado
        echo -e "${BOLD}Acciones individuales:${RESET}"
        echo -e "  ${GREEN}1)${RESET} Conectar Acelerógrafo DEV00      ${RED}2)${RESET} Desconectar Acelerógrafo DEV00"
        echo -e "  ${GREEN}3)${RESET} Conectar Servidor Ubuntu          ${RED}4)${RESET} Desconectar Servidor Ubuntu"
        echo -e "  ${GREEN}5)${RESET} Conectar Servidor Pi              ${RED}6)${RESET} Desconectar Servidor Pi"
        echo ""
        echo -e "${BOLD}Acciones globales y utilidades:${RESET}"
        echo -e "  ${GREEN}7)${RESET} Conectar TODOS                    ${RED}8)${RESET} Desconectar TODOS"
        echo -e "  ${BLUE}9)${RESET} Actualizar estado                 ${CYAN}i)${RESET} Instalar autocompletado [TAB] ('gm')"
        echo -e "  ${YELLOW}0)${RESET} Salir"
        echo ""
        read -p "Selecciona una opción: " opcion

        case "$opcion" in
            1) conectar_dispositivo "$DEV00_NAME" "$DEV00_HOST" "$DEV00_REMOTE" "$DEV00_MOUNT" ;;
            2) desconectar_dispositivo "$DEV00_NAME" "$DEV00_MOUNT" ;;
            3) conectar_dispositivo "$UBUNTU_NAME" "$UBUNTU_HOST" "$UBUNTU_REMOTE" "$UBUNTU_MOUNT" ;;
            4) desconectar_dispositivo "$UBUNTU_NAME" "$UBUNTU_MOUNT" ;;
            5) conectar_dispositivo "$PI_NAME" "$PI_HOST" "$PI_REMOTE" "$PI_MOUNT" ;;
            6) desconectar_dispositivo "$PI_NAME" "$PI_MOUNT" ;;
            7) conectar_todos ;;
            8) desconectar_todos ;;
            9) continue ;;
            i|I) instalar_autocompletado ;;
            0) echo -e "\nHasta luego.\n"; exit 0 ;;
            *) echo -e "${RED}Opción inválida.${RESET}" ;;
        esac

        echo ""
        read -p "Presiona ENTER para continuar..." dummy
    done
}

# ------------------------------------------------------------------------------
# Flujo Principal (Procesamiento de Argumentos)
# ------------------------------------------------------------------------------
COMANDO="${1:-menu}"
DISPOSITIVO="${2:-todos}"

case "$COMANDO" in
    conectar|c|mount)
        case "$DISPOSITIVO" in
            dev00|acelerografo|acelerografo-dev00)
                conectar_dispositivo "$DEV00_NAME" "$DEV00_HOST" "$DEV00_REMOTE" "$DEV00_MOUNT"
                ;;
            ubuntu|server-ubuntu|ubuntu-server)
                conectar_dispositivo "$UBUNTU_NAME" "$UBUNTU_HOST" "$UBUNTU_REMOTE" "$UBUNTU_MOUNT"
                ;;
            pi|server-pi)
                conectar_dispositivo "$PI_NAME" "$PI_HOST" "$PI_REMOTE" "$PI_MOUNT"
                ;;
            todos|all)
                conectar_todos
                ;;
            *)
                echo -e "${RED}Dispositivo desconocido: '$DISPOSITIVO'${RESET}"
                echo "Opciones: dev00, ubuntu, pi, todos"
                exit 1
                ;;
        esac
        ;;
    desconectar|d|umount)
        case "$DISPOSITIVO" in
            dev00|acelerografo|acelerografo-dev00)
                desconectar_dispositivo "$DEV00_NAME" "$DEV00_MOUNT"
                ;;
            ubuntu|server-ubuntu|ubuntu-server)
                desconectar_dispositivo "$UBUNTU_NAME" "$UBUNTU_MOUNT"
                ;;
            pi|server-pi)
                desconectar_dispositivo "$PI_NAME" "$PI_MOUNT"
                ;;
            todos|all)
                desconectar_todos
                ;;
            *)
                echo -e "${RED}Dispositivo desconocido: '$DISPOSITIVO'${RESET}"
                echo "Opciones: dev00, ubuntu, pi, todos"
                exit 1
                ;;
        esac
        ;;
    estado|s|status)
        mostrar_estado
        ;;
    instalar-completado|instalar-autocompletado)
        instalar_autocompletado
        ;;
    menu|-i|--interactive)
        menu_interactivo
        ;;
    ayuda|-h|--help)
        mostrar_ayuda
        ;;
    *)
        echo -e "${RED}Comando no reconocido: '$COMANDO'${RESET}\n"
        mostrar_ayuda
        exit 1
        ;;
esac
