#!/bin/bash
# Sourced by each kernel parameter *Run.sh after it sets parameter.
# shellcheck disable=SC2154 # parameter comes from the sourcing script

#Translation
export TEXTDOMAINDIR="/usr/share/locale"
export TEXTDOMAIN=biglinux-settings

# Assign the received arguments to variables with clear names
function="$1"
originalUser="$2"
userDisplay="$3"
userXauthority="$4"
userDbusAddress="$5"
userLang="$6"
userLanguage="$7"

# Helper function to run a command as the original user
runAsUser() {
  runuser -u "$originalUser" -- env DISPLAY="$userDisplay" XAUTHORITY="$userXauthority" \
    DBUS_SESSION_BUS_ADDRESS="$userDbusAddress" LANG="$userLang" LC_ALL="$userLang" \
    LANGUAGE="$userLanguage" "$@"
}

grub=/etc/default/grub

# Adds or removes the words of $parameter in the quoted command line
# assignments. The shell keeps the last assignment, so enable writes there;
# a value it cannot edit safely is left for commandLineIsSet to refuse.
editCommandLine() {
  local edited
  edited=$(mktemp "$grub.XXXXXX") || return 1
  if ! awk -v mode="$function" -v words="$parameter" '
    function rewrite(line,   eq, quote, rest, end, count, word, i, out, have) {
      eq = index(line, "=")
      quote = substr(line, eq + 1, 1)
      if (quote != "\"" && quote != "\047") return line
      rest = substr(line, eq + 2)
      end = index(rest, quote)
      if (!end || substr(rest, end - 1, 1) == "\\") return line
      count = split(substr(rest, 1, end - 1), word)
      for (i = 1; i <= count; i++) {
        if (mode == "disable" && word[i] in wanted) continue
        out = out (out == "" ? "" : " ") word[i]
        have[word[i]]
      }
      if (mode == "enable")
        for (i = 1; i <= wantedCount; i++)
          if (!(order[i] in have)) out = out (out == "" ? "" : " ") order[i]
      return substr(line, 1, eq) quote out quote substr(rest, end + 1)
    }
    BEGIN {
      wantedCount = split(words, order)
      for (i = 1; i <= wantedCount; i++) wanted[order[i]]
    }
    FNR == NR {
      if ($0 ~ /^[[:space:]]*(export[[:space:]]+)?GRUB_CMDLINE_LINUX_DEFAULT=/) lastDefault = FNR
      else if ($0 ~ /^[[:space:]]*(export[[:space:]]+)?GRUB_CMDLINE_LINUX=/) lastLinux = FNR
      next
    }
    mode == "disable" && /^[[:space:]]*(export[[:space:]]+)?GRUB_CMDLINE_LINUX(_DEFAULT)?=/ { $0 = rewrite($0) }
    mode == "enable" && FNR == (lastDefault ? lastDefault : lastLinux) { $0 = rewrite($0) }
    { print }
    END {
      if (mode == "enable" && !lastDefault && !lastLinux)
        print "GRUB_CMDLINE_LINUX_DEFAULT=\"" words "\""
    }' "$grub" "$grub" >"$edited" || ! commandLineIsSet "$edited" ||
    ! chmod --reference="$grub" "$edited" || ! mv -f "$edited" "$grub"; then
    rm -f "$edited"
    return 1
  fi
}

# Whether the command line grub-mkconfig builds from the defaults (or FILE in
# their place) and their drop-ins holds every word (enable) or none of them
# (disable).
commandLineIsSet() {
  local line word
  line=" $(
    for file in "${1:-$grub}" /etc/default/grub.d/*.cfg; do
      # shellcheck source=/dev/null
      [[ -e $file ]] && . "$file" >/dev/null 2>&1
    done
    printf '%s %s' "${GRUB_CMDLINE_LINUX-}" "${GRUB_CMDLINE_LINUX_DEFAULT-}"
  ) "
  for word in $parameter; do
    if [[ $function == enable && $line != *[[:space:]]"$word"[[:space:]]* ]] ||
      [[ $function == disable && $line == *[[:space:]]"$word"[[:space:]]* ]]; then
      return 1
    fi
  done
}

# Edits the GRUB defaults and writes the menu, also when the defaults were
# already set: an earlier try may have failed after its edit. Its output feeds
# the progress dialog.
updateGrubTask() {
  exitCode=1
  [[ $function == enable || $function == disable ]] || return
  # update-grub and grub-mkconfig may be missing from PATH, so their files are checked.
  local candidate generator=
  for candidate in /usr/bin/update-grub /usr/sbin/update-grub /usr/bin/grub-mkconfig \
    /usr/sbin/grub-mkconfig /usr/bin/grub2-mkconfig /usr/sbin/grub2-mkconfig; do
    if [[ -e $candidate ]]; then
      generator=$candidate
      break
    fi
  done
  [[ -n $generator ]] || return
  commandLineIsSet || editCommandLine || return
  case $generator in
  */update-grub) "$generator" ;;
  */grub2-mkconfig) "$generator" -o /boot/grub2/grub.cfg ;;
  *) "$generator" -o /boot/grub/grub.cfg ;;
  esac
  exitCode=$?
}
zenityText=$"Applying, please wait..."
updateGrubTask > >(runAsUser zenity --progress --title=grub --text="$zenityText" --pulsate --auto-close --no-cancel)
# The progress dialog closes before the result dialog opens.
wait "$!"

# Shows the result.
if [[ "$exitCode" -eq 0 ]]; then
  zenityText=$"GRUB updated successfully!\nRestart your computer for it to take effect."
  runAsUser zenity --info --text="$zenityText"
else
  zenityText=$"An error occurred while updating GRUB."
  runAsUser zenity --error --text="$zenityText"
fi

# Exits the script with the correct exit code
exit "$exitCode"
