<?php
// Faya Spot: everyone's mailbox in Nextcloud Mail (steps/88-email.sh). Run as www-data:
//   php nextcloud-mail.php <Nextcloud's folder> on <domain> <IMAP port> <SMTP port>   (the password on standard input)
//   php nextcloud-mail.php <Nextcloud's folder> off
// "on" gives every account the address <username>@<domain>, on the box's own mail server, with the one
// password that server takes from Nextcloud (Mail's "master password"), so nobody types or sees one.
// "off" takes those mailboxes out of Mail again. Prints "changed" if it changed anything.

use OCA\Mail\Service\Provisioning\Manager;

if ($argc < 3) {
    fwrite(STDERR, "usage: php nextcloud-mail.php <Nextcloud's folder> on|off ...\n");
    exit(2);
}
require_once $argv[1] . '/lib/base.php';
\OC_App::loadApp('mail');
$manager = \OCP\Server::get(Manager::class);
$config = \OCP\Server::get(\OCP\IConfig::class);
$ours = (int)$config->getAppValue('mail', 'faya_spot_provisioning', '0');
$have = $ours > 0 ? $manager->getConfigById($ours) : null;

if ($argv[2] === 'off') {
    if ($have !== null) {
        $manager->deprovision($have);
        echo "changed\n";
    }
    $config->deleteAppValue('mail', 'faya_spot_provisioning');
    exit(0);
}

[$domain, $imap, $smtp] = [$argv[3], (int)$argv[4], (int)$argv[5]];
$password = trim(stream_get_contents(STDIN));
$want = [
    'provisioningDomain' => '*',
    'emailTemplate' => '%USERID%@' . $domain,
    'imapUser' => '%USERID%', 'imapHost' => '127.0.0.1', 'imapPort' => $imap, 'imapSslMode' => 'none',
    'smtpUser' => '%USERID%', 'smtpHost' => '127.0.0.1', 'smtpPort' => $smtp, 'smtpSslMode' => 'none',
    'masterPasswordEnabled' => true, 'masterPassword' => $password,
    'sieveEnabled' => false,
];
$changed = false;
if ($have === null) {
    foreach ($manager->getConfigs() as $other) {
        if ($other->getProvisioningDomain() === '*') {
            fwrite(STDERR, "Mail already sets up everyone's mailbox another way\n");
            exit(1);
        }
    }
    $new = $manager->newProvisioning($want);
    $config->setAppValue('mail', 'faya_spot_provisioning', (string)$new->getId());
    $changed = true;
} else {
    $now = $have->jsonSerialize();
    $now['masterPassword'] = $have->getMasterPassword();
    foreach ($want as $key => $value) {
        if ($now[$key] != $value) {
            $changed = true;
        }
    }
    if ($changed) {
        $manager->updateProvisioning(['id' => $ours] + $want);
    }
}
if ($changed) {
    $manager->provision();
    echo "changed\n";
}
