<?php
declare(strict_types=1);
$source=@file_get_contents(dirname(__DIR__).'/api.php');
if(!is_string($source)||$source===''){fwrite(STDERR,"Cannot read api.php\n");exit(1);}
function feedCompatPart(string $s,string $name,string $next):string{$a=strpos($s,'function '.$name.'(');$b=strpos($s,"\nfunction ".$next.'(',$a===false?0:$a+10);if($a===false||$b===false)throw new RuntimeException('Missing '.$name);return substr($s,$a,$b-$a);}
$t=feedCompatPart($source,'schemaTableExists','schemaColumnExists');$c=feedCompatPart($source,'schemaColumnExists','feedHasTableColumns');$p=feedCompatPart($source,'posts','registerPostEntities');$f=feedCompatPart($source,'feedUnionPageStrict','feedUnionFallbackPage');
$checks=[
 'parameter-free cached SHOW TABLES'=>strpos($t,"q('SHOW TABLES')")!==false&&strpos($t,'static $cache = null')!==false&&strpos($t,'SHOW TABLES LIKE ?')===false,
 'unbound table metadata fallback'=>strpos($t,'information_schema.TABLES')!==false,
 'whole-table cached SHOW COLUMNS'=>strpos($c,'SHOW COLUMNS FROM')!==false&&strpos($c,'fetchAll(PDO::FETCH_ASSOC)')!==false&&strpos($c,'LIKE ?')===false,
 'unbound column metadata fallback'=>strpos($c,'information_schema.COLUMNS')!==false,
 'qp quote count alias or zero'=>strpos($p,"'qp.quote_post_id' : '0'")!==false,
 'separate viewer placeholders'=>strpos($p,':viewer_like')!==false&&strpos($p,':viewer_repost')!==false&&strpos($p,':viewer_bookmark')!==false,
 'posts preserves original binds for minimal fallback'=>strpos($p,'$fallbackArgs = $args')!==false&&strpos($p,'return postsMinimalFallback($where, $fallbackArgs, $limit, $excludeMuted, $pinnedFirst, $includeFaded)')!==false,
 'posts and feed parameter validation'=>strpos($p,'feedAssertNamedBindings(')!==false&&strpos($f,'feedAssertNamedBindings(')!==false,
 'no forced utf8mb4 collation'=>stripos($p,'COLLATE utf8mb4_unicode_ci')===false,
 'dynamic profile count'=>strpos($source,'feedProfilePostCount($id, $meId)')!==false&&strpos($source,'feedActiveFollowersCount($id)')!==false,
 'detailed exception logging'=>strpos($source,'get_class($e)')!==false&&strpos($source,'$e->getFile()')!==false&&strpos($source,'$e->getLine()')!==false,
 'reels checks optional video_path'=>strpos($source,"schemaColumnExists('posts', 'video_path')")!==false,
];
$failed=[];foreach($checks as $label=>$ok)if(!$ok)$failed[]=$label;if($failed){foreach($failed as $f)fwrite(STDERR,"FAIL: $f\n");exit(1);}echo 'Feed schema compatibility checks passed ('.count($checks)." assertions).\n";
