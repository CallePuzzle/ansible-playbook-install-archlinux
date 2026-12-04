#!/bin/bash
# Limpia los backups que deja Ansible en ~/.config al ejecutar los playbooks
# (las tareas con ini_file y backup: true crean <fichero>.<pid>.<fecha>@<hora>~).
# De cada fichero conserv únicamente el backup más reciente.
#
# Uso: ./clean-config-backups.sh [directorio]     (por defecto ~/.config)

set -euo pipefail

CONFIG_DIR="${1:-$HOME/.config}"

shopt -s nullglob
backups=("$CONFIG_DIR"/*.[0-9]*.[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]@*~)

if [[ ${#backups[@]} -eq 0 ]]; then
    echo "Sin backups de Ansible en $CONFIG_DIR: nada que limpiar"
    exit 0
fi

timestamp_of() {
    sed -E 's/.*\.([0-9]{4}-[0-9]{2}-[0-9]{2}@[0-9:]{8})~$/\1/' <<< "$1"
}

declare -A newest_of
deleted=0
for f in "${backups[@]}"; do
    base=$(basename "$f" | sed -E 's/\.[0-9]+\.[0-9]{4}-[0-9]{2}-[0-9]{2}@.*~$//')
    newest=${newest_of[$base]:-}
    if [[ -z "$newest" ]]; then
        newest_of[$base]="$f"
        continue
    fi
    if [[ $(timestamp_of "$f") > $(timestamp_of "$newest") ]]; then
        rm -v -- "$newest"
        newest_of[$base]="$f"
    else
        rm -v -- "$f"
    fi
    deleted=$((deleted + 1))
done

echo
echo "Eliminados $deleted backups; conservados ${#newest_of[@]} (el más reciente de cada fichero):"
for f in "${newest_of[@]}"; do
    echo "  $(basename "$f")"
done
