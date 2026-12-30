<?php
declare(strict_types=1);
$root = dirname(__DIR__);
$api = file_get_contents($root . '/api.php');
$client = file_get_contents($root . '/mobile/lib/api_client.dart');
$main = file_get_contents($root . '/mobile/lib/main.dart');
$failures = [];
function emailCheck(bool $condition, string $message): void {
    global $failures;
    if (!$condition) $failures[] = $message;
}
emailCheck(strpos($api, "case 'sendAccountEmailChangeCode'") !== false, 'Current verified email OTP route is missing.');
emailCheck(strpos($api, "case 'verifyAccountEmailChangeCode'") !== false, 'Current email OTP verification route is missing.');
emailCheck(strpos($api, "case 'changeAccountEmail'") !== false, 'Verified email-change route is missing.');
emailCheck(strpos($api, 'password_hash($code,PASSWORD_DEFAULT)') !== false, 'Email OTP must be stored as a password hash.');
emailCheck(strpos($api, 'verified_token_hash') !== false && strpos($api, 'hash(') !== false, 'One-use approval token must be stored as a hash.');
emailCheck(strpos($api, 'sendMailCode(') !== false, 'Email OTP must use the existing SMTP mailer.');
emailCheck(strpos($api, 'email_verified=0,email_verify_code=NULL,email_verify_expires=NULL') !== false, 'New email must require its own verification.');
emailCheck(strpos($api, "email-change-send:") !== false && strpos($api, "email-change-verify:") !== false, 'Email-change rate limits are missing.');
emailCheck(strpos($api, "attempts >= 5") !== false, 'Email OTP attempt limit is missing.');
emailCheck(strpos($api, "case 'updateAccountCountry'") !== false, 'Account country update route is missing.');
emailCheck(strpos($api, 'د برېښنالیک بدلول یوازې د اوسني تایید شوي برېښنالیک') !== false, 'Legacy direct email update must be blocked.');
emailCheck(strpos($client, 'sendAccountEmailChangeCode') !== false &&
    strpos($client, 'verifyAccountEmailChangeCode') !== false &&
    strpos($client, 'changeAccountEmail') !== false, 'Flutter email-change API methods are missing.');
$emailStart = strpos($main, 'class AccountInformationPage extends StatefulWidget');
$emailEnd = strpos($main, 'class ChangePasswordPage extends StatefulWidget', $emailStart);
$account = ($emailStart !== false && $emailEnd !== false) ? substr($main, $emailStart, $emailEnd - $emailStart) : '';
emailCheck($account !== '' && strpos($account, 'د کارن نوم تازه کول') !== false &&
    strpos($account, 'class AccountEmailChangePage') !== false, 'Flat account UI and email-change screen are missing.');
emailCheck($account !== '' && strpos($account, 'Card(') === false &&
    strpos($account, 'phone_number') === false && strpos($account, 'ټیلیفون') === false,
    'The account details page must use a flat list and must not add a phone row.');
if ($failures) {
    foreach ($failures as $failure) fwrite(STDERR, "FAIL: {$failure}\n");
    exit(1);
}
echo "Account email-change smoke checks passed: hashed OTP, verified-current-email gate, SMTP, rate limits, one-use token, country and flat RTL account UI.\n";
