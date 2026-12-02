#!/bin/bash
# shellcheck source-path=SCRIPTDIR
package="biglinux-docker-open-notebook"
packageName="open-notebook"
port="8502"
source "${0%/*}/../docker/dockerAppToggle.sh"
