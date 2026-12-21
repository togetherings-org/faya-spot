<?php
// Faya Spot: check or set the admin's password in Nextcloud or Moodle (files/admin-passwords.py). Run as www-data:
//   php admin-passwords.php nextcloud|moodle <the app's folder> check|set
// with {"user": ..., "passwords": [...]} on standard input, so no password shows in the list of programs.
// The last line it prints is the number of the password that works, "none", "missing", or "done".

[, $app, $folder, $action] = $argv;
$ask = json_decode(stream_get_contents(STDIN), true);

if ($app === 'nextcloud') {
    require_once $folder . '/lib/base.php';
    $manager = \OCP\Server::get(\OCP\IUserManager::class);
    $user = $manager->get($ask['user']);
    $check = fn($password) => $manager->checkPassword($ask['user'], $password) !== false;
    $set = fn($password) => $user->setPassword($password);
} else {
    define('CLI_SCRIPT', true);
    require $folder . '/config.php';
    $user = $DB->get_record('user', ['username' => $ask['user'], 'auth' => 'manual', 'deleted' => 0]) ?: null;
    $check = fn($password) => validate_internal_user_password($user, $password);
    $set = fn($password) => update_internal_user_password($user, $password);
}

if ($user === null) {
    echo "\nmissing\n";
} elseif ($action === 'set') {
    echo $set($ask['passwords'][0]) ? "\ndone\n" : "\nfailed\n";
} else {
    $works = 'none';
    foreach ($ask['passwords'] as $i => $password) {
        if ($check($password)) {
            $works = $i;
            break;
        }
    }
    echo "\n$works\n";
}
