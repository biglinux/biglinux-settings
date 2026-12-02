#!/bin/bash
# shellcheck source-path=SCRIPTDIR
package="biglinux-docker-jellyfin"
packageName="jellyfin"
port="8096"
source "${0%/*}/dockerAppToggle.sh"
