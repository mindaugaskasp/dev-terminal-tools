# Package manager backends: one file per manager, named after it (apt.sh
# defines apt_*). Files starting with _ are skipped. lib/pm.sh loads them
# all and calls an operation with:  pm MANAGER OPERATION ARGS...
#
# Every backend defines:
#   NAME_detect             0 when this manager can be used here
#   NAME_available PKG      0 when PKG can be installed
#   NAME_install PKG...
#   NAME_installed PKG      0 when PKG is installed
#   NAME_remove PKG...      remove PKGs, and any dependencies only they needed
#
# and may define (the default is in brackets):
#   NAME_label              name in messages [NAME]
#   NAME_setup              before installing, e.g. check for sudo [needs sudo unless root]
#   NAME_refresh            refresh the package lists, once per run [nothing]
#   NAME_prepare            cache what's installed, once per run [nothing]
#   NAME_prepare_update     cache what's upgradable, once per run [nothing]
#   NAME_version PKG        installed version [unknown]
#   NAME_latest PKG         newest version, or the installed one when current [unknown]
#   NAME_upgrade PKG        upgrade PKG; return 2 to leave it to the user [left to the user]
#   NAME_keep PKG           mark PKG as wanted by the user, not just a dependency [nothing]
#
# Run commands that change the system through `run`, prefixed with $SUDO.
# Cache files go in $PM_CACHE.
