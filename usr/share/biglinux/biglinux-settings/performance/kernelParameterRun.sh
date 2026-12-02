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
  # Single quotes around variables are a good security practice
  su "$originalUser" -c "export DISPLAY='$userDisplay'; export XAUTHORITY='$userXauthority'; export DBUS_SESSION_BUS_ADDRESS='$userDbusAddress'; export LANG='$userLang'; export LC_ALL='$userLang'; export LANGUAGE='$userLanguage'; $1"
}

# Edits the GRUB configuration; its output feeds the progress dialog.
updateGrubTask() {
  if [[ "$function" == "enable" ]]; then
    if grep -q "$parameter" "/etc/default/grub"; then
      # Already enabled, nothing to do. Inform zenity and exit the function gracefully.
      echo $"Already enabled. No changes made."
      exitCode=0
      return
    elif grep -q "GRUB_CMDLINE_LINUX_DEFAULT=" "/etc/default/grub"; then
      # Add the parameter
      sed -i.bak -E "/^GRUB_CMDLINE_LINUX_DEFAULT=/ s|(['\"])$| $parameter\1|" "/etc/default/grub"
    elif grep -q "GRUB_CMDLINE_LINUX=" "/etc/default/grub"; then
      # Add the parameter
      sed -i.bak -E "/^GRUB_CMDLINE_LINUX=/ s|(['\"])$| $parameter\1|" "/etc/default/grub"
    fi
  else
    # remove the parameter
    sed -i -E "s/ ?$parameter//g" "/etc/default/grub"
  fi

  # Run update-grub only if changes were made
  # some systems do not have update-grub and grub-mkconfig in the path, so check the file directly.
  if [[ -e "/usr/bin/update-grub" ]];then
    /usr/bin/update-grub
  elif [[ -e "/usr/sbin/update-grub" ]];then
    /usr/sbin/update-grub
  elif [[ -e "/usr/bin/grub-mkconfig" ]];then
    /usr/bin/grub-mkconfig
  elif [[ -e "/usr/sbin/grub-mkconfig" ]];then
    /usr/sbin/grub-mkconfig
  elif [[ -e "/usr/bin/grub2-mkconfig" ]];then
    /usr/bin/grub2-mkconfig
  elif [[ -e "/usr/sbin/grub2-mkconfig" ]];then
    /usr/sbin/grub2-mkconfig
  fi
  exitCode=$?
}
zenityText=$"Applying, please wait..."
updateGrubTask > >(runAsUser "zenity --progress --title='grub' --text=\"$zenityText\" --pulsate --auto-close --no-cancel")

# Shows the final result to the user, also with the correct theme.
if [[ "$exitCode" -eq 0 ]]; then
  zenityText=$"GRUB updated successfully!\nRestart your computer for it to take effect."
  runAsUser "zenity --info --text=\"$zenityText\""
else
  zenityText=$"An error occurred while updating GRUB."
  runAsUser "zenity --error --text=\"$zenityText\""
fi

# Exits the script with the correct exit code
exit "$exitCode"
