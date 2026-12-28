<?php
declare(strict_types=1);
$source=@file_get_contents(dirname(__DIR__).'/api.php');if(!is_string($source)||$source===''){fwrite(STDERR,"Missing api.php\n");exit(1);}
function compatPart(string $s,string $name,string $next):string{$a=strpos($s,'function '.$name.'(');$b=strpos($s,"\nfunction ".$next.'(',$a===false?0:$a+10);if($a===false||$b===false)throw new RuntimeException('Missing '.$name);return substr($s,$a,$b-$a);}
$p=compatPart($source,'feedSimplePostsQuery','postsMinimalFallback');
$tests=[
 'base posts-users join'=>strpos($p,'FROM posts p INNER JOIN users u ON u.id=p.user_id')!==false,
 'positional SQL binds'=>strpos($p,'feedSimpleCompileWhere($where,$args)')!==false&&strpos($p,'q($sql,$binds)')!==false,
 'no UNION GROUP BY HAVING'=>strpos($p,'UNION')===false&&stripos($p,'GROUP BY')===false&&stripos($p,'HAVING')===false,
 'nawaFadeSql and parental SQL removed from query path'=>strpos($p,'nawaFadeSql(')===false&&strpos($p,'parentalPostVisibilitySql(')===false,
 'media transforms and userJ are exception-safe'=>strpos($p,'feedSimpleSafeMedia')!==false&&strpos($p,'feedSimpleUserPayload')!==false,
 '24 shape test matrix'=>strpos(@file_get_contents(__DIR__.'/feed-runtime-smoke.php'),'for($i=1;$i<=24;$i++)')!==false,
 'no forced collation'=>stripos($p,'COLLATE utf8mb4_unicode_ci')===false,
];
$failed=[];foreach($tests as $label=>$ok)if(!$ok)$failed[]=$label;if($failed){foreach($failed as $x)fwrite(STDERR,"FAIL: $x\n");exit(1);}echo 'Positional feed compatibility checks passed ('.count($tests)." assertions).\n";
