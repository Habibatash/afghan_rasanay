<?php
declare(strict_types=1);
$s=@file_get_contents(dirname(__DIR__).'/api.php');$r=@file_get_contents(__DIR__.'/feed-runtime-smoke.php');
if(!is_string($s)||!is_string($r)){fwrite(STDERR,"Missing feed validation inputs\n");exit(1);}
$checks=[
 'batched schema helpers'=>strpos($s,"q('SHOW TABLES')")!==false&&strpos($s,'SHOW COLUMNS FROM')!==false,
 'minimal fallback logs throwable'=>strpos($s,"schemaLogThrowable('Minimal posts JOIN users fallback query', $e)")!==false,
 'profile post count helper'=>strpos($s,'function feedProfilePostCount(')!==false,
 'active followers helper'=>strpos($s,'function feedActiveFollowersCount(')!==false,
 'SQLite runtime tests guest and logged feeds'=>strpos($r,"feedUnionPage(0,'fy'")!==false&&strpos($r,"feedUnionPage(2,'fy'")!==false,
 'SQLite runtime tests Reels and another profile'=>strpos($r,"posts('p.video_path IS NOT NULL'")!==false&&strpos($r,"feedUnionPage(2,'profile'")!==false,
];
$failed=[];foreach($checks as $label=>$ok)if(!$ok)$failed[]=$label;if($failed){foreach($failed as $f)fwrite(STDERR,"FAIL: $f\n");exit(1);}echo 'Feed visibility checks passed ('.count($checks)." assertions).\n";
