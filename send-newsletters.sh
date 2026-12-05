#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CUSTOMERS_CSV="${CUSTOMERS_CSV:-$SCRIPT_DIR/customers/kontakte.csv}"
NEWSLETTER_DIR="${NEWSLETTER_DIR:-$SCRIPT_DIR/newsletters}"
OUTBOX_DIR="${OUTBOX_DIR:-$SCRIPT_DIR/outbox}"
LOG_DIR="${LOG_DIR:-$SCRIPT_DIR/logs}"
LOG_FILE="${LOG_FILE:-$LOG_DIR/sending-newsletters-log.txt}"
CARE_REPORT="${CARE_REPORT:-$LOG_DIR/customer-care-report.txt}"

readonly -a SPECIES=("Hunde" "Katzen" "Vögel" "Nager" "Fische" "Reptilien" "Amphibien")
declare -A SLUG=(
  ["Hunde"]="hunde" ["Katzen"]="katzen" ["Vögel"]="voegel"
  ["Nager"]="nager" ["Fische"]="fische" ["Reptilien"]="reptilien"
  ["Amphibien"]="amphibien"
)
declare -A SECTION_TEMPLATE=()
declare -A ACTION_ROWS=()
error_count=0

log() {
  printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S%z')" "$*" >> "$LOG_FILE"
}

report_error() {
  local message="$1"
  error_count=$((error_count + 1))
  log "ERROR: $message"
  if ! printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S%z')" "$message" >> "$CARE_REPORT"; then
    printf 'WARN: Customer-Care-Report konnte nicht geschrieben werden: %s\n' "$message" >&2
  fi
}

fatal() {
  local message="$1"
  report_error "ABBRUCH: $message"
  exit 1
}

trim() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

html_escape() {
  local value="$1"
  value=${value//&/\&amp;}
  value=${value//</\&lt;}
  value=${value//>/\&gt;}
  value=${value//\"/\&quot;}
  value=${value//\'/\&#39;}
  printf '%s' "$value"
}

replace_placeholder() {
  local text="$1" placeholder="$2" value="$3"
  printf '%s' "${text//"$placeholder"/"$value"}"
}

species_known() {
  [[ -n "${SLUG[$1]+present}" ]]
}

validate_readable_file() {
  [[ -f "$1" && -r "$1" ]] || fatal "Datei fehlt oder ist nicht lesbar: $1"
}

mkdir -p -- "$OUTBOX_DIR" "$LOG_DIR" || {
  printf 'Ausgabe- oder Logverzeichnis kann nicht angelegt werden.\n' >&2
  exit 1
}
[[ -w "$LOG_DIR" ]] || { printf 'Logverzeichnis ist nicht beschreibbar: %s\n' "$LOG_DIR" >&2; exit 1; }
touch -- "$LOG_FILE" "$CARE_REPORT" || {
  printf 'Logdateien können nicht angelegt/beschrieben werden.\n' >&2
  exit 1
}
[[ -w "$OUTBOX_DIR" ]] || fatal "Outbox ist nicht beschreibbar: $OUTBOX_DIR"

validate_readable_file "$CUSTOMERS_CSV"
validate_readable_file "$NEWSLETTER_DIR/mail-template.html"
validate_readable_file "$NEWSLETTER_DIR/aktion-zeile.html"
validate_readable_file "$NEWSLETTER_DIR/aktionen.csv"

MAIN_TEMPLATE=$(<"$NEWSLETTER_DIR/mail-template.html")
ACTION_TEMPLATE=$(<"$NEWSLETTER_DIR/aktion-zeile.html")
for species in "${SPECIES[@]}"; do
  template="$NEWSLETTER_DIR/${SLUG[$species]}.html"
  validate_readable_file "$template"
  SECTION_TEMPLATE[$species]=$(<"$template")
  ACTION_ROWS[$species]=''
done

today=$(date '+%Y%m%d') || fatal "Heutiges Datum kann nicht ermittelt werden."
action_count=0
action_row=0
{
  IFS= read -r header || fatal "Rabattdatei ist leer."
  header="${header#$'\xef\xbb\xbf'}"
  header="${header%$'\r'}"
  [[ "$header" == "Tierart;Produkt;Rabatt;GueltigBis" ]] ||
    fatal "Unerwarteter Header in aktionen.csv: $header"

  while IFS= read -r line || [[ -n "$line" ]]; do
    action_row=$((action_row + 1))
    line="${line%$'\r'}"
    [[ -z "$line" ]] && continue
    [[ "$line" == *';'*';'*';'* && "$line" != *';'*';'*';'*';'* ]] || {
      report_error "Rabattdatei Zeile $((action_row + 1)): erwartet werden genau vier Felder."
      continue
    }
    IFS=';' read -r species product discount valid_until <<< "$line"
    species=$(trim "$species")
    product=$(trim "$product")
    discount=$(trim "$discount")
    valid_until=$(trim "$valid_until")
    if ! species_known "$species"; then
      report_error "Rabattdatei Zeile $((action_row + 1)): unbekannte Tierart '$species'."
      continue
    fi
    if [[ -z "$product" || ! "$discount" =~ ^[0-9]+%$ ]]; then
      report_error "Rabattdatei Zeile $((action_row + 1)): Produkt oder Rabatt ist ungültig."
      continue
    fi
    if [[ ! "$valid_until" =~ ^([0-9]{2})\.([0-9]{2})\.([0-9]{4})$ ]]; then
      report_error "Rabattdatei Zeile $((action_row + 1)): ungültiges Gültigkeitsdatum '$valid_until'."
      continue
    fi
    if ! action_date=$(date -d "${BASH_REMATCH[3]}-${BASH_REMATCH[2]}-${BASH_REMATCH[1]}" '+%Y%m%d' 2>/dev/null) ||
      [[ "$(date -d "${BASH_REMATCH[3]}-${BASH_REMATCH[2]}-${BASH_REMATCH[1]}" '+%Y-%m-%d' 2>/dev/null)" != "${BASH_REMATCH[3]}-${BASH_REMATCH[2]}-${BASH_REMATCH[1]}" ]]; then
      report_error "Rabattdatei Zeile $((action_row + 1)): ungültiges Gültigkeitsdatum '$valid_until'."
      continue
    fi
    [[ "$action_date" < "$today" ]] && continue

    row=$ACTION_TEMPLATE
    row=$(replace_placeholder "$row" '{{PRODUKT}}' "$(html_escape "$product")")
    row=$(replace_placeholder "$row" '{{RABATT}}' "$(html_escape "$discount")")
    row=$(replace_placeholder "$row" '{{GUELTIG_BIS}}' "$(html_escape "$valid_until")")
    ACTION_ROWS[$species]+="$row"$'\n'
    action_count=$((action_count + 1))
  done
} < "$NEWSLETTER_DIR/aktionen.csv"

customer_count=0
sent_count=0
customer_row=0
{
  IFS= read -r header || fatal "Kundenliste ist leer."
  header="${header#$'\xef\xbb\xbf'}"
  header="${header%$'\r'}"
  [[ "$header" == "Name;E-Mail;Interessante Tierarten" ]] ||
    fatal "Unerwarteter Header in kontakte.csv: $header"

  while IFS= read -r line || [[ -n "$line" ]]; do
    customer_row=$((customer_row + 1))
    line="${line%$'\r'}"
    [[ -z "$line" ]] && continue
    customer_count=$((customer_count + 1))
    if [[ "$line" != *';'*';'* || "$line" == *';'*';'*';'* ]]; then
      report_error "Kundenliste Zeile $((customer_row + 1)): erwartet werden genau drei Felder."
      continue
    fi
    IFS=';' read -r name email interests <<< "$line"
    name=$(trim "$name")
    email=$(trim "$email")
    interests=$(trim "$interests")
    if [[ -z "$name" || ! "$email" =~ ^[^[:space:]@\;]+@[^[:space:]@\;]+\.[^[:space:]@\;]+$ || -z "$interests" ]]; then
      report_error "Kundenliste Zeile $((customer_row + 1)): Name, E-Mail oder Interessen fehlen/ungültig (E-Mail: '$email')."
      continue
    fi

    selected=()
    invalid_interests=()
    IFS=',' read -ra interests_array <<< "$interests"
    for interest in "${interests_array[@]}"; do
      interest=$(trim "$interest")
      if ! species_known "$interest"; then
        [[ -n "$interest" ]] && invalid_interests+=("$interest")
        continue
      fi
      already_selected=0
      for existing in "${selected[@]}"; do
        [[ "$existing" == "$interest" ]] && already_selected=1
      done
      (( already_selected )) || selected+=("$interest")
    done
    for invalid in "${invalid_interests[@]}"; do
      report_error "Kunde '$name' (Zeile $((customer_row + 1))): unbekannte Tierart '$invalid'; gültige Interessen werden trotzdem verarbeitet."
    done
    if (( ${#selected[@]} == 0 )); then
      report_error "Kunde '$name' (Zeile $((customer_row + 1))): keine unterstützte Tierart; keine Ausgabe erstellt."
      continue
    fi

    content=''
    for species in "${selected[@]}"; do
      section=${SECTION_TEMPLATE[$species]}
      section=$(replace_placeholder "$section" '{{AKTIONSZEILEN}}' "${ACTION_ROWS[$species]}")
      section=$(replace_placeholder "$section" '{{TIER_BILD_PFAD}}' "../newsletters/images/${SLUG[$species]}.jpg")
      content+="$section"$'\n'
    done

    rendered=$(replace_placeholder "$MAIN_TEMPLATE" '{{NAME}}' "$(html_escape "$name")")
    rendered=$(replace_placeholder "$rendered" '{{EMAIL}}' "$(html_escape "$email")")
    rendered=$(replace_placeholder "$rendered" '{{NEWSLETTER_INHALT}}' "$content")
    rendered=$(replace_placeholder "$rendered" '{{HEADER_BILD_PFAD}}' "../newsletters/images/haustiere.jpg")

    slug=$(printf '%s' "$name" | iconv -f UTF-8 -t ASCII//TRANSLIT 2>/dev/null | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//')
    if [[ -z "$slug" ]]; then
      report_error "Kunde '$name' (Zeile $((customer_row + 1))): Name ergibt keinen gültigen Dateinamen."
      continue
    fi
    destination="$OUTBOX_DIR/$slug.txt"
    if [[ -e "$destination" ]]; then
      report_error "Kunde '$name' (Zeile $((customer_row + 1))): Ausgabedatei existiert bereits: $destination; nicht überschrieben."
      continue
    fi

    temporary=$(mktemp "$OUTBOX_DIR/.newsletter.XXXXXX") || {
      report_error "Kunde '$name' (Zeile $((customer_row + 1))): temporäre Ausgabedatei kann nicht angelegt werden."
      continue
    }
    if ! printf '%s\n' "$rendered" > "$temporary"; then
      rm -f -- "$temporary"
      report_error "Kunde '$name' (Zeile $((customer_row + 1))): Newsletter-Datei konnte nicht geschrieben werden."
      continue
    fi
    if ! ln -- "$temporary" "$destination"; then
      rm -f -- "$temporary"
      report_error "Kunde '$name' (Zeile $((customer_row + 1))): Ausgabedatei konnte nicht sicher angelegt werden: $destination."
      continue
    fi
    rm -f -- "$temporary"
    log "OK: simuliert erstellt für '$name' ($email): $destination"
    sent_count=$((sent_count + 1))
  done
} < "$CUSTOMERS_CSV"

log "Durchlauf beendet: Kunden=$customer_count, Ausgaben=$sent_count, Fehler=$error_count, gültige Rabattzeilen=$action_count."
printf 'Durchlauf abgeschlossen: %d Kunden, %d Ausgaben, %d Fehler. Details: %s\n' \
  "$customer_count" "$sent_count" "$error_count" "$LOG_FILE"
(( error_count == 0 )) || exit 1
