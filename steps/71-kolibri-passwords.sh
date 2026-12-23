# Learners need their password to sign in to Kolibri (plans#25). Sourced by install.sh.
# Switch: FAYA_KOLIBRI_PASSWORDS.
#
# IIAB sets Kolibri up as a "formal" school, which lets learners sign in with only their username, even
# when they have a password. With Kolibri as the box's sign-in, anyone who knows a learner's username could
# then open that learner's files, books, and email. So, once on each box, this step changes two of Kolibri's
# own settings (Facility > Settings):
# - learners need a password to sign in. One whose account has no password is asked to make one.
# - learners can change their own password, since "Reset password" has an admin choose it for them.
# After that the settings are the school's: running the recipe again leaves them alone, whatever they are.
# Guest access stays as it is. A school that uses picture passwords is left alone, since they need the first
# setting the other way. What the settings were is kept in /var/lib/faya-spot, and turning the step off puts
# back each one that nobody has changed since.
# shellcheck shell=bash

echo "Kolibri's passwords for learners:"
kpw_home=/library/kolibri
kpw_saved=/var/lib/faya-spot/kolibri-passwords.json

# kpw_run on|off: change the settings inside Kolibri, and print KPW-DONE and what they were, as JSON.
# Turning off reads what they were from KPW_WAS.
kpw_run() {
    runuser -u kolibri -- env KOLIBRI_HOME="$kpw_home" KPW_DO="$1" KPW_WAS="${2:-}" kolibri shell 2>/dev/null <<'PY' || true
import json, os
from kolibri.core.auth.models import Facility
OURS = {"learner_can_login_with_no_password": False, "learner_can_edit_password": True}
facility = Facility.get_default_facility()
if facility is None:
    print("KPW-NO-FACILITY")
else:
    data = facility.dataset
    was = {}
    if os.environ["KPW_DO"] == "on":
        if data.picture_password_settings is not None:
            print("KPW-PICTURES")
        else:
            for name, value in OURS.items():
                if getattr(data, name) != value:
                    was[name] = getattr(data, name)
                    setattr(data, name, value)
    else:
        saved = json.loads(os.environ["KPW_WAS"])
        if saved["dataset"] == data.id:
            for name, value in saved["was"].items():
                if getattr(data, name) == OURS[name]:
                    was[name] = getattr(data, name)
                    setattr(data, name, value)
    if was:
        data.save()
    print("KPW-DONE " + json.dumps({"dataset": data.id, "was": was}))
PY
}

if [[ -n $FAYA_ROOT ]]; then
    echo "  (test mode: no Kolibri settings to change)"
elif ! systemctl cat kolibri.service >/dev/null 2>&1; then
    echo "  Kolibri isn't installed here: skipped"
elif step_enabled KOLIBRI_PASSWORDS; then
    if [[ -f $kpw_saved ]]; then
        echo "  up to date (the settings are the school's now: Facility > Settings in Kolibri)"
    else
        kpw_out="$(kpw_run on)"
        # A command beside the running Kolibri can wipe its cache.
        if systemctl is-enabled -q kolibri 2>/dev/null; then restart_service kolibri; fi
        if [[ $kpw_out == *KPW-DONE* ]]; then
            mkdir -p "$(dirname "$kpw_saved")"
            sed -n 's/^.*KPW-DONE //p' <<< "$kpw_out" > "$kpw_saved"
            if [[ $kpw_out == *KPW-PICTURES* ]]; then echo "  this school uses picture passwords: left alone"; fi
            if grep -q no_password "$kpw_saved"; then echo "  learners need their password to sign in"; fi
            if grep -q edit_password "$kpw_saved"; then echo "  learners can change their own password"; fi
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
        elif [[ $kpw_out == *KPW-NO-FACILITY* ]]; then
            echo "  Kolibri isn't set up yet: run this again once it is" >&2
        else
            echo "  couldn't change Kolibri's settings" >&2
        fi
    fi
elif [[ -f $kpw_saved ]]; then
    kpw_out="$(kpw_run off "$(cat "$kpw_saved")")"
    if systemctl is-enabled -q kolibri 2>/dev/null; then restart_service kolibri; fi
    if [[ $kpw_out == *KPW-DONE* ]]; then
        rm -f "$kpw_saved"
        echo "  put back Kolibri's settings where nobody changed them since"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
    else
        echo "  couldn't put back Kolibri's settings" >&2
    fi
else
    echo "  turned off"
fi
