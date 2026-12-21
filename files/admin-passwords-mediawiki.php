<?php
// Faya Spot: check or set the admin's password in MediaWiki (files/admin-passwords.py). Run as www-data, from its folder:
//   php maintenance/run.php admin-passwords-mediawiki.php check|set
// Standard input and what it prints are as in admin-passwords.php.

use MediaWiki\Maintenance\Maintenance;
use MediaWiki\Settings\SettingsBuilder;

class FayaSpotAdminPassword extends Maintenance {
    public function __construct() {
        parent::__construct();
        $this->addArg('action', 'check or set');
    }

    // Its cache folder belongs to root on IIAB, so don't keep its messages there for this.
    public function finalSetup(SettingsBuilder $settingsBuilder) {
        parent::finalSetup($settingsBuilder);
        $settingsBuilder->putConfigValue('LocalisationCacheConf',
            ['storeClass' => 'LCStoreNull'] + $settingsBuilder->getConfig()->get('LocalisationCacheConf'));
    }

    public function execute() {
        $ask = json_decode(stream_get_contents(STDIN), true);
        $services = $this->getServiceContainer();
        $user = $services->getUserFactory()->newFromName($ask['user']);
        if (!$user || !$user->isRegistered()) {
            echo "\nmissing\n";
            return true;
        }
        if ($this->getArg(0) === 'set') {
            $password = $ask['passwords'][0];
            $status = $user->changeAuthenticationData(
                ['username' => $user->getName(), 'password' => $password, 'retype' => $password]);
            echo $status->isGood() ? "\ndone\n" : "\nfailed\n";
            return true;
        }
        $hash = $this->getReplicaDB()->newSelectQueryBuilder()->select('user_password')->from('user')
            ->where(['user_id' => $user->getId()])->caller(__METHOD__)->fetchField();
        $stored = $services->getPasswordFactory()->newFromCiphertext($hash);
        $works = 'none';
        foreach ($ask['passwords'] as $i => $password) {
            if ($stored->verify($password)) {
                $works = $i;
                break;
            }
        }
        echo "\n$works\n";
        return true;
    }
}

$maintClass = FayaSpotAdminPassword::class;
