# Email between people on the box (togetherings-org/plans#28). Sourced by install.sh.
# Switch: FAYA_EMAIL.
#
# Everyone with an account has an address, <username>@<the box's domain>, and reads their mail in
# Nextcloud Mail with nothing to set up. Mail never leaves the box, even with an internet connection:
# the box's domain is never looked up, and every other domain is refused.
#
# - Postfix takes mail in and Dovecot keeps it, both from Debian (the internet is needed the first
#   time), both only reachable from the box itself. If the box already has a mail server that isn't
#   ours, this step leaves everything alone.
# - The domain is IIAB's own (FQDN in /etc/iiab/iiab.env, from iiab_hostname and iiab_domain). After a
#   change of name, new mail comes from the new one, and mail to the old ones still arrives.
# - Who has a mailbox: files/email-accounts.py, every minute.
# - Nextcloud signs in to the mail server for everyone with one random password, made here and kept in
#   /etc/faya-spot/email/password (files/nextcloud-mail.php).
# Settings: FAYA_EMAIL_MAILBOX_MB (100), FAYA_EMAIL_ATTACHMENT_MB (10), FAYA_EMAIL_MAX_RECIPIENTS (50),
# FAYA_EMAIL_BLOCKED_FILES (file endings), FAYA_EMAIL_KEEP_DAYS (30, for a deleted account's mailbox).
# Turning it off stops the mail server and takes Mail out of Nextcloud. The packages and people's mail
# (/library/mail) stay, so turning it on again brings everything back.
# shellcheck shell=bash disable=SC2154 # $here is install.sh's folder

echo "Email on the box:"
eml_before=$FAYA_CHANGED
eml_nc=/library/www/nextcloud
eml_etc=/etc/faya-spot/email
eml_lib=/var/lib/faya-spot/email
eml_share=/usr/local/share/faya-spot
eml_mail=/library/mail
eml_unit=/etc/systemd/system/faya-spot-email-accounts
eml_dropin=/etc/systemd/system/dovecot.service.d/faya-spot-email.conf
eml_mailbox="${FAYA_EMAIL_MAILBOX_MB:-100}"
eml_attach="${FAYA_EMAIL_ATTACHMENT_MB:-10}"
eml_people="${FAYA_EMAIL_MAX_RECIPIENTS:-50}"
eml_keep="${FAYA_EMAIL_KEEP_DAYS:-30}"
eml_blocked="${FAYA_EMAIL_BLOCKED_FILES-exe msi bat cmd com scr pif vbs vbe js jse wsf wsh hta ps1 jar lnk reg apk app dmg pkg deb rpm sh}"
eml_domain="$(iiab_env FQDN)"
eml_domain="${eml_domain,,}"

for pair in "MAILBOX_MB $eml_mailbox" "ATTACHMENT_MB $eml_attach" "MAX_RECIPIENTS $eml_people" "KEEP_DAYS $eml_keep"; do
    if [[ ! ${pair#* } =~ ^[1-9][0-9]{0,5}$ ]]; then
        echo "FAYA_EMAIL_${pair% *} must be a whole number above 0, not '${pair#* }'." >&2
        exit 1
    fi
done
for ending in $eml_blocked; do
    if [[ ! $ending =~ ^[A-Za-z0-9]+$ ]]; then
        echo "FAYA_EMAIL_BLOCKED_FILES: '$ending' isn't a file ending (letters and numbers, no dot)." >&2
        exit 1
    fi
done

eml_occ() { (cd "$eml_nc" && sudo -u www-data php occ "$@"); }
# eml_set WHAT KEY VALUE TYPE: one of Nextcloud's system or Mail's own settings, if it's different.
eml_set() {
    local now
    if [[ $1 == system ]]; then
        now="$(eml_occ config:system:get "$2" 2>/dev/null || true)"
        [[ $now == "$3" ]] && return
        eml_occ config:system:set "$2" --value="$3" --type="$4" >/dev/null
    else
        now="$(eml_occ config:app:get mail "$2" 2>/dev/null || true)"
        [[ $now == "$3" ]] && return
        eml_occ config:app:set mail "$2" --value="$3" >/dev/null
    fi
    echo "  Nextcloud: set $2"
    FAYA_CHANGED=$((FAYA_CHANGED + 1))
}

eml_on=1
if ! step_enabled EMAIL; then
    eml_on=0
elif [[ ! $eml_domain =~ ^[a-z0-9-]+(\.[a-z0-9-]+)+$ ]]; then
    echo "  the box has no domain in /etc/iiab/iiab.env: skipped"
    eml_on=2
elif [[ -z $FAYA_ROOT && ! -f $eml_nc/occ ]]; then
    echo "  Nextcloud isn't installed here: skipped"
    eml_on=2
elif [[ -z $FAYA_ROOT && ! -f $eml_lib/installed && -e /usr/sbin/sendmail ]]; then
    echo "  this box already has another mail server: skipped"
    eml_on=2
fi

# The packages. Their services stay masked until our settings are in place, since Dovecot's own
# would let the whole network reach it.
if [[ $eml_on -eq 1 && -z $FAYA_ROOT && ! -f $eml_lib/installed ]]; then
    systemctl mask -q dovecot.service dovecot.socket postfix.service 2>/dev/null || true
    echo "postfix postfix/main_mailer_type select No configuration" | debconf-set-selections
    eml_install() {
        DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends \
            postfix dovecot-imapd dovecot-lmtpd </dev/null >/dev/null 2>&1
    }
    if eml_install || { apt-get update -q >/dev/null 2>&1 && eml_install; }; then
        mkdir -p "$eml_lib"
        touch "$eml_lib/installed"
        echo "  installed Postfix and Dovecot"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
    else
        echo "  couldn't install Postfix and Dovecot (they need the internet the first time): skipped" >&2
        eml_on=2
    fi
    systemctl unmask -q dovecot.service dovecot.socket postfix.service 2>/dev/null || true
fi

if [[ $eml_on -eq 1 ]]; then
    mkdir -p "$FAYA_ROOT$eml_etc" "$FAYA_ROOT$eml_lib"
    if [[ -z $FAYA_ROOT ]]; then
        if ! id faya-mail >/dev/null 2>&1; then
            useradd --system --user-group --home-dir "$eml_mail" --no-create-home --shell /usr/sbin/nologin faya-mail
        fi
        if [[ ! -d $eml_mail/users ]]; then
            install -d -m 750 -o faya-mail -g faya-mail "$eml_mail"
            install -d -m 700 -o faya-mail -g faya-mail "$eml_mail/users" "$eml_mail/removed"
        fi
    fi

    # The password Nextcloud uses, made once.
    if [[ ! -s $FAYA_ROOT$eml_etc/password ]]; then
        (umask 077 && python3 -c 'import secrets; print(secrets.token_urlsafe(32))' > "$FAYA_ROOT$eml_etc/password")
        echo "  made the mail server's password"
        FAYA_CHANGED=$((FAYA_CHANGED + 1))
    fi
    eml_password="$(cat "$FAYA_ROOT$eml_etc/password")"

    # The box's names: today's first, then older ones, which still get mail.
    eml_old="$(grep -vxF "$eml_domain" "$FAYA_ROOT$eml_lib/domains" 2>/dev/null || true)"
    if put_file "$eml_lib/domains" 644 <<< "$eml_domain${eml_old:+$'\n'$eml_old}"; then :; fi
    mapfile -t eml_domains < "$FAYA_ROOT$eml_lib/domains"
    eml_domains_re="$(IFS='|'; echo "${eml_domains[*]//./\\.}")"

    eml_postfix=0
    eml_dovecot=0
    # An attachment grows by about 38% when sent, and the message around it needs some room.
    eml_message=$((eml_attach * 1048576 * 138 / 100 + 524288))
    if put_file /etc/postfix/main.cf 644 <<EOF; then eml_postfix=1; fi
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# Email between people on the box, and nowhere else (steps/88-email.sh).
compatibility_level = 3.10
myhostname = $eml_domain
inet_interfaces = 127.0.0.1
inet_protocols = ipv4
mynetworks =
biff = no

# The box's names: straight to Dovecot's mailboxes, never looked up. Anywhere else: refused.
virtual_mailbox_domains = ${eml_domains[*]}
virtual_mailbox_maps = \$default_database_type:$eml_etc/mailboxes
virtual_transport = lmtp:unix:private/dovecot-lmtp
default_transport = error:5.7.1 Email on this box only goes to people on this box
relay_transport = error:5.7.1 Email on this box only goes to people on this box
relay_domains =

# Notes from the system itself (such as cron's) aren't kept.
myorigin = localhost
mydestination = localhost
local_recipient_maps =
local_transport = discard:not kept
alias_maps =
notify_classes =
bounce_template_file = $eml_etc/bounce

# Only Nextcloud, signed in as the person, and only from that person's own address.
smtpd_sasl_auth_enable = yes
smtpd_sasl_type = dovecot
smtpd_sasl_path = private/auth
smtpd_sasl_security_options = noanonymous
smtpd_tls_security_level = none
smtpd_peername_lookup = no
smtpd_helo_required = no
smtpd_delay_reject = yes
smtpd_sender_login_maps = regexp:$eml_etc/senders
smtpd_sender_restrictions = reject_sender_login_mismatch
smtpd_relay_restrictions = check_recipient_access regexp:$eml_etc/recipients, reject_unauth_destination
smtpd_recipient_restrictions = reject_unlisted_recipient, permit_sasl_authenticated, reject
smtpd_reject_unlisted_recipient = yes
unknown_virtual_mailbox_reject_code = 550

# Limits.
message_size_limit = $eml_message
mailbox_size_limit = 0
virtual_mailbox_limit = 0
smtpd_recipient_limit = $eml_people
smtpd_recipient_overshoot_limit = 1
mime_header_checks = regexp:$eml_etc/attachments
maximal_queue_lifetime = 1d
bounce_queue_lifetime = 1d
EOF
    if put_file "$eml_etc/senders" 644 <<EOF; then eml_postfix=1; fi
# faya-spot: whose address each one is.
/^(.+)@($eml_domains_re)\$/ \$1
EOF
    if put_file "$eml_etc/recipients" 644 <<EOF; then eml_postfix=1; fi
# faya-spot: only addresses at the box's own names ("localhost" is for the system's own notes).
!/@($eml_domains_re)\$/ REJECT Email here only goes to people on this box, at addresses that end in @$eml_domain
EOF
    if put_file "$eml_etc/bounce" 644 <<'EOF'; then eml_postfix=1; fi
# faya-spot: what people get when an email can't be delivered, such as to a full mailbox.
failure_template = <<END
Charset: us-ascii
From: MAILER-DAEMON (The box's email)
Subject: Your email wasn't delivered

Your email couldn't be delivered to one or more people. The reason for
each one is below, and your email is attached.

END
EOF
    if put_file "$eml_etc/attachments" 644 < <(
        echo "# faya-spot: files that can't be sent, by the end of their names (FAYA_EMAIL_BLOCKED_FILES)."
        if [[ -n ${eml_blocked// /} ]]; then
            read -r -a eml_list <<< "$eml_blocked"
            echo "/^Content-(Type|Disposition):.*name[*0-9]*[[:space:]]*=[^;]*\\.($(IFS='|'; echo "${eml_list[*]}"))[\"[:space:]]*(;|\$)/ REJECT This type of file can't be sent by email"
        fi
    ); then eml_postfix=1; fi

    if put_file "$eml_etc/dovecot.conf" 600 <<EOF; then eml_dovecot=1; fi
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# People's mailboxes on the box (steps/88-email.sh).
dovecot_config_version = 2.4.1
dovecot_storage_version = 2.4.1
protocols = imap lmtp
listen = 127.0.0.1
ssl = no
auth_allow_cleartext = yes
auth_mechanisms = plain login
auth_username_format = %{user | username | lower}
auth_username_chars = abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-@

mail_uid = faya-mail
mail_gid = faya-mail
mail_home = $eml_mail/users/%{user}
mail_driver = maildir
mail_path = ~/Maildir
mailbox_list_index = yes

# Nextcloud signs in for everyone, with one password.
passdb static {
  password = {PLAIN}$eml_password
}
userdb static {
  static_allow_all_users = yes
}

mail_plugins {
  quota = yes
}
protocol imap {
  mail_plugins {
    imap_quota = yes
  }
}
quota "Mailbox" {
  quota_storage_size = ${eml_mailbox}M
}
quota_exceeded_message = This person's mailbox is full

namespace inbox {
  inbox = yes
  mailbox Drafts {
    special_use = \\Drafts
    auto = subscribe
  }
  mailbox Sent {
    special_use = \\Sent
    auto = subscribe
  }
  mailbox Archive {
    special_use = \\Archive
    auto = no
  }
  mailbox Trash {
    special_use = \\Trash
    auto = subscribe
    autoexpunge = 30d
  }
}

service imap-login {
  inet_listener imap {
    port = 143
  }
  inet_listener imaps {
    port = 0
  }
}
service lmtp {
  unix_listener /var/spool/postfix/private/dovecot-lmtp {
    mode = 0600
    user = postfix
    group = postfix
  }
}
service auth {
  unix_listener /var/spool/postfix/private/auth {
    mode = 0600
    user = postfix
    group = postfix
  }
}
EOF
    if put_file "$eml_dropin" 644 <<EOF; then eml_dovecot=1; reload_systemd; fi
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# Dovecot with our settings; Debian's file stays as it is.
[Unit]
After=postfix.service

[Service]
ExecStart=
ExecStart=/usr/sbin/dovecot -F -c $eml_etc/dovecot.conf
ExecReload=
ExecReload=/usr/bin/doveadm -c $eml_etc/dovecot.conf reload
ExecStop=
ExecStop=/usr/bin/doveadm -c $eml_etc/dovecot.conf stop
EOF

    # Who has a mailbox: now, and every minute.
    put_file "$eml_share/email-accounts.py" 755 < "$here/files/email-accounts.py" || true
    put_file "$eml_etc/accounts.json" 644 < <(python3 -c '
import json, sys
keep, etc, lib, mail = sys.argv[1:5]
print(json.dumps({"domains": sys.argv[5:], "keep_days": int(keep), "map": etc + "/mailboxes", "mail": mail,
                  "state": lib + "/accounts.json", "kolibri": "/library/kolibri/db.sqlite3",
                  "dovecot": etc + "/dovecot.conf"}, indent=1))
' "$eml_keep" "$eml_etc" "$eml_lib" "$eml_mail" "${eml_domains[@]}") || true
    eml_units=0
    if put_file "$eml_unit.service" 644 <<EOF; then eml_units=1; fi
# Faya Spot: who has a mailbox (steps/88-email.sh).
[Unit]
Description=Faya Spot: who has a mailbox

[Service]
Type=oneshot
ExecStart=$eml_share/email-accounts.py $eml_etc/accounts.json
Nice=10
# Not two lines in the log every minute.
LogLevelMax=notice
EOF
    if put_file "$eml_unit.timer" 644 <<'EOF'; then eml_units=1; fi
# Faya Spot: who has a mailbox (steps/88-email.sh).
[Unit]
Description=Faya Spot: who has a mailbox, every minute

[Timer]
OnBootSec=1min
OnUnitActiveSec=1min
AccuracySec=10s

[Install]
WantedBy=timers.target
EOF
    if [[ $eml_units -eq 1 ]]; then reload_systemd; fi

    if [[ -z $FAYA_ROOT ]]; then
        eml_out="$("$eml_share/email-accounts.py" "$eml_etc/accounts.json" 2>&1)" || true
        if [[ -n $eml_out ]]; then
            while read -r line; do echo "  $line"; done <<< "$eml_out"
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
        fi
        if ! doveconf -c "$eml_etc/dovecot.conf" >/dev/null 2>&1; then
            echo "  Dovecot doesn't accept its settings: $(doveconf -c "$eml_etc/dovecot.conf" 2>&1 >/dev/null | tail -n 1)" >&2
        fi
        for unit in postfix dovecot; do
            if ! systemctl is-enabled -q "$unit" 2>/dev/null; then systemctl enable -q "$unit" 2>/dev/null; fi
        done
        if [[ $eml_postfix -eq 1 ]] || ! systemctl is-active -q postfix; then
            restart_service postfix
        fi
        if [[ $eml_dovecot -eq 1 ]] || ! systemctl is-active -q dovecot; then
            restart_service dovecot
        fi
        if ! systemctl is-enabled -q faya-spot-email-accounts.timer 2>/dev/null; then
            systemctl enable -q --now faya-spot-email-accounts.timer
            echo "  started the timer for new accounts"
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
        fi

        # Nextcloud Mail, with everyone's mailbox in it.
        if ! eml_occ app:list --enabled 2>/dev/null | grep -q '^  - mail:'; then
            if eml_occ app:enable mail >/dev/null 2>&1 || eml_occ app:install mail >/dev/null 2>&1; then
                touch "$eml_lib/nextcloud-mail-added"
                echo "  Nextcloud: added Mail"
                FAYA_CHANGED=$((FAYA_CHANGED + 1))
            else
                echo "  Nextcloud: couldn't add Mail (it needs the internet the first time), skipped" >&2
            fi
        fi
        if eml_occ app:list --enabled 2>/dev/null | grep -q '^  - mail:'; then
            # Mail may use a server on the box itself. 88-sign-in-with-kolibri.sh needs the same.
            eml_set system allow_local_remote_servers true boolean
            eml_set system app.mail.attachment-size-limit "$((eml_attach * 1048576))" integer
            # Only the box's own email: nobody types the password of an outside account over plain HTTP.
            eml_set mail allow_new_mail_accounts 0
            # Sorting mail by importance trains a model for each person: too much for a Pi.
            eml_set mail importance_classification_default 0
            put_file "$eml_share/nextcloud-mail.php" 644 < "$here/files/nextcloud-mail.php" || true
            # shellcheck disable=SC2024 # root reads the file on purpose: www-data can't
            eml_out="$(sudo -u www-data php -f "$eml_share/nextcloud-mail.php" "$eml_nc" on "$eml_domain" 143 25 \
                < "$eml_etc/password" 2>&1 | tail -n 1)" || true
            if [[ $eml_out == changed ]]; then
                echo "  Nextcloud: everyone's address is <username>@$eml_domain"
                FAYA_CHANGED=$((FAYA_CHANGED + 1))
            elif [[ -n $eml_out ]]; then
                echo "  Nextcloud: couldn't set up people's mailboxes: $eml_out" >&2
            fi
        fi
    fi
elif [[ $eml_on -eq 0 ]]; then
    if [[ -z $FAYA_ROOT && -f $eml_lib/installed ]]; then
        if [[ -f $eml_share/nextcloud-mail.php && -f $eml_nc/occ ]]; then
            sudo -u www-data php -f "$eml_share/nextcloud-mail.php" "$eml_nc" off >/dev/null 2>&1 || true
        fi
        if [[ -f $eml_lib/nextcloud-mail-added ]]; then
            for key in allow_new_mail_accounts importance_classification_default; do
                eml_occ config:app:delete mail "$key" >/dev/null 2>&1 || true
            done
            eml_occ config:system:delete app.mail.attachment-size-limit >/dev/null 2>&1 || true
            eml_occ app:disable mail >/dev/null 2>&1 || true
            rm -f "$eml_lib/nextcloud-mail-added"
            echo "  Nextcloud: turned off Mail"
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
        fi
        for unit in faya-spot-email-accounts.timer dovecot postfix; do
            if systemctl is-enabled -q "$unit" 2>/dev/null || systemctl is-active -q "$unit"; then
                systemctl disable -q --now "$unit" 2>/dev/null || true
                echo "  stopped $unit"
                FAYA_CHANGED=$((FAYA_CHANGED + 1))
            fi
        done
    fi
    eml_units=0
    for path in "$eml_unit.timer" "$eml_unit.service" "$eml_dropin"; do
        if remove_file "$path"; then eml_units=1; fi
    done
    if [[ $eml_units -eq 1 ]]; then reload_systemd; fi
    if grep -q "written by install.sh" "$FAYA_ROOT/etc/postfix/main.cf" 2>/dev/null; then
        remove_file /etc/postfix/main.cf || true
    fi
    for path in "$eml_etc/senders" "$eml_etc/recipients" "$eml_etc/bounce" "$eml_etc/attachments" "$eml_etc/dovecot.conf" \
        "$eml_etc/accounts.json" "$eml_share/email-accounts.py" "$eml_share/nextcloud-mail.php"; do
        remove_file "$path" || true
    done
fi
if [[ $FAYA_CHANGED -eq $eml_before && $eml_on -ne 2 ]]; then echo "  up to date"; fi
