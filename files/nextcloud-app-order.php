<?php
// Faya Spot: Nextcloud's menu order for accounts that haven't arranged their own (plans#29).
// Run as www-data by steps/87-nextcloud-apps.sh and by its timer, so new accounts get it too:
//   php nextcloud-app-order.php <Nextcloud's folder> <settings file>
// The settings file is JSON: {"order": <the "apporder" value to give, or null to take ours away>,
// "previous": [<values given before>]}. An account gets "order" if it has no order of its own or
// still has one of ours; an order the person arranged themselves is left alone. Prints how many
// accounts it changed.

if ($argc !== 3) {
    fwrite(STDERR, "usage: php nextcloud-app-order.php <Nextcloud's folder> <settings file>\n");
    exit(2);
}
$settings = json_decode(file_get_contents($argv[2]), true, 512, JSON_THROW_ON_ERROR);
require_once $argv[1] . '/lib/base.php';

$new = $settings['order'] === null ? null : json_encode($settings['order']);
$ours = array_map('json_encode', $settings['previous'] ?? []);
if ($new !== null) {
    $ours[] = $new;
}
$config = \OCP\Server::get(\OCP\IConfig::class);
$changed = 0;
\OCP\Server::get(\OCP\IUserManager::class)->callForAllUsers(
    function (\OCP\IUser $user) use ($config, $new, $ours, &$changed): void {
        $uid = $user->getUID();
        $have = $config->getUserValue($uid, 'core', 'apporder', '');
        if ($have !== '' && !in_array($have, $ours, true)) {
            return; // arranged by the person
        }
        if ($new === null) {
            if ($have !== '') {
                $config->deleteUserValue($uid, 'core', 'apporder');
                $changed++;
            }
        } elseif ($have !== $new) {
            $config->setUserValue($uid, 'core', 'apporder', $new);
            $changed++;
        }
    }
);
echo $changed, "\n";
