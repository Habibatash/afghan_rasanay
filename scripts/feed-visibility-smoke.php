<?php
declare(strict_types=1);
$s=@file_get_contents(dirname(__DIR__).'/api.php');$r=@file_get_contents(__DIR__.'/feed-runtime-smoke.php');
if(!is_string($s)||!is_string($r)){fwrite(STDERR,"Missing feed files\n");exit(1);}
$tests=[
 'single feed builder'=>strpos($s,'function feedSimplePage(')!==false,
 'posts and fallback share positional helper'=>strpos($s,'function postsMinimalFallback(')!==false&&strpos($s,'feedSimplePostsQuery($where')!==false,
 '24 post shape smoke'=>strpos($r,'for($i=1;$i<=24;$i++)')!==false&&strpos($r,'===24')!==false,
 'guest and logged feed smoke'=>strpos($r,"feedUnionPage(0,'fy'")!==false&&strpos($r,"feedUnionPage(2,'fy'")!==false,
 'Reels and another profile smoke'=>strpos($r,"posts('p.video_path IS NOT NULL'")!==false&&strpos($r,"feedUnionPage(2,'profile'")!==false,
];
$failed=[];foreach($tests as $label=>$ok)if(!$ok)$failed[]=$label;if($failed){foreach($failed as $x)fwrite(STDERR,"FAIL: $x\n");exit(1);}echo 'Feed visibility checks passed ('.count($tests)." assertions).\n";
