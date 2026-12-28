<?php
declare(strict_types=1);

/* Fixture-backed regression: information_schema is unavailable, SHOW works,
 * and the production minimal posts JOIN users helper must return one real row. */
$apiPath=dirname(__DIR__).'/api.php';
$source=@file_get_contents($apiPath);
if(!is_string($source)||$source===''){fwrite(STDERR,"Cannot read api.php\n");exit(1);}

final class FeedSmokeStatement {
    private array $rows;
    public function __construct(array $rows=[]){$this->rows=$rows;}
    public function fetchColumn(int $column=0){if(!$this->rows)return false;return array_values($this->rows[0])[$column]??false;}
    public function fetchAll(): array{return $this->rows;}
}
$GLOBALS['feed_smoke_schema']=[
 'posts'=>['id','user_id','text','created','img','video_path'],
 'users'=>['id','handle','name','account_status','deactivated_at','private_account'],
];
$GLOBALS['feed_smoke_tables']=['posts','users'];
$GLOBALS['feed_smoke_counts']=['tables'=>[],'columns'=>[]];
$GLOBALS['feed_smoke_last_sql']='';
$GLOBALS['feed_smoke_last_table_pattern']='';
$GLOBALS['feed_smoke_last_column_pattern']='';

function q($sql,$args=[]){
 $sql=(string)$sql;$GLOBALS['feed_smoke_last_sql']=$sql;
 if(strpos($sql,'information_schema.')!==false)throw new RuntimeException('information_schema denied in fixture');
 if(stripos($sql,'SHOW TABLES LIKE ?')===0){
  $GLOBALS['feed_smoke_last_table_pattern']=(string)($args[0]??'');
  $table=str_replace(['\\_','\\%'],['_','%'],(string)($args[0]??''));
  $GLOBALS['feed_smoke_counts']['tables'][$table]=($GLOBALS['feed_smoke_counts']['tables'][$table]??0)+1;
  return new FeedSmokeStatement(in_array($table,$GLOBALS['feed_smoke_tables'],true)?[['table_name'=>$table]]:[]);
 }
 if(preg_match('/^SHOW COLUMNS FROM \x60([A-Za-z_][A-Za-z0-9_]*)\x60 LIKE \?$/i',$sql,$m)){
  $table=$m[1];$GLOBALS['feed_smoke_last_column_pattern']=(string)($args[0]??'');$column=str_replace(['\\_','\\%'],['_','%'],(string)($args[0]??''));$key=$table.'.'.$column;
  $GLOBALS['feed_smoke_counts']['columns'][$key]=($GLOBALS['feed_smoke_counts']['columns'][$key]??0)+1;
  $ok=in_array($table,$GLOBALS['feed_smoke_tables'],true)&&in_array($column,$GLOBALS['feed_smoke_schema'][$table]??[],true);
  return new FeedSmokeStatement($ok?[['Field'=>$column]]:[]);
 }
 if(preg_match('/FROM \x60([A-Za-z_][A-Za-z0-9_]*)\x60 \x60([A-Za-z_][A-Za-z0-9_]*)\x60 LIMIT 0$/i',$sql,$m)){
  $table=$m[1];$alias=$m[2];
  if(!in_array($table,$GLOBALS['feed_smoke_tables'],true))throw new RuntimeException('Missing fixture table '.$table);
  preg_match_all('/\x60'.preg_quote($alias,'/').'\x60\.\x60([A-Za-z_][A-Za-z0-9_]*)\x60/',$sql,$cols);
  foreach($cols[1]??[] as $column){
   if(!in_array($column,$GLOBALS['feed_smoke_schema'][$table]??[],true))throw new RuntimeException('Missing fixture column '.$table.'.'.$column);
  }
  return new FeedSmokeStatement([]);
 }
 if(strpos($sql,'FROM posts p JOIN users u')!==false){
  return new FeedSmokeStatement([[
   'id'=>4107,'author'=>73,'text'=>'Existing post from minimal fixture',
   'created'=>1760000000000,'img'=>null,'video_path'=>null,'video_duration'=>null,
   'quote_post_id'=>null,'is_pinned'=>0,'author_id'=>73,'handle'=>'fixture_user','name'=>'Fixture User'
  ]]);
 }
 throw new RuntimeException('Unexpected smoke query: '.$sql);
}
function me(): int{return 0;}
function now(): int{return 1760000000000;}
function nawaFadeSql($alias='p'): string{return '';}
function parentalPostVisibilitySql($viewerId): string{return '';}
function extractApiFunction(string $source,string $name,string $nextName): string{
 $start=strpos($source,'function '.$name.'(');
 $end=strpos($source,"\nfunction ".$nextName.'(',$start===false?0:$start+10);
 if($start===false||$end===false)throw new RuntimeException('Missing API function '.$name);
 return substr($source,$start,$end-$start);
}
$code=[
 extractApiFunction($source,'schemaIdentifierOk','schemaTableExists'),
 extractApiFunction($source,'schemaTableExists','schemaColumnExists'),
 extractApiFunction($source,'schemaColumnExists','feedDirectColumnExists'),
 extractApiFunction($source,'feedDirectColumnExists','feedDirectTableColumnsAvailable'),
 extractApiFunction($source,'feedDirectTableColumnsAvailable','feedOptionalColumnSql'),
 extractApiFunction($source,'postsMinimalFallback','posts'),
];
eval(implode("\n",$code));

$failures=[];
function expectFeed(bool $ok,string $message): void{global $failures;if(!$ok)$failures[]=$message;}
expectFeed(schemaTableExists('posts')===true,'SHOW TABLES fallback did not find posts.');
expectFeed(schemaTableExists('user_blocks')===false,'Missing underscored table was reported present.');
expectFeed($GLOBALS['feed_smoke_last_table_pattern']==='user\\_blocks','SHOW TABLES LIKE did not escape literal underscores.');
$lookups=$GLOBALS['feed_smoke_counts']['tables']['posts']??0;
expectFeed(schemaTableExists('posts')===true,'Cached table result changed.');
expectFeed(($GLOBALS['feed_smoke_counts']['tables']['posts']??0)===$lookups,'Table check was not cached.');
expectFeed(schemaColumnExists('posts','id')===true,'SHOW COLUMNS fallback did not find posts.id.');
expectFeed(schemaColumnExists('posts','video_duration')===false,'Missing optional video_duration reported present.');
expectFeed($GLOBALS['feed_smoke_last_column_pattern']==='video\\_duration','SHOW COLUMNS LIKE did not escape literal underscores.');
$lookups=$GLOBALS['feed_smoke_counts']['columns']['posts.video_duration']??0;
expectFeed(schemaColumnExists('posts','video_duration')===false,'Cached missing column changed.');
expectFeed(($GLOBALS['feed_smoke_counts']['columns']['posts.video_duration']??0)===$lookups,'Column check was not cached.');

$items=postsMinimalFallback('1=1',[],15,false,false,false);
expectFeed(count($items)>0,'Minimal posts JOIN users returned empty despite existing row.');
expectFeed(($items[0]['id']??'')==='4107','Wrong fallback post id.');
expectFeed(($items[0]['text']??'')==='Existing post from minimal fixture','Post text missing in fallback.');
expectFeed(($items[0]['user']['id']??0)===73,'Author missing in fallback.');
expectFeed(($items[0]['video_duration']??null)===null,'Missing video duration did not default to null.');
expectFeed(strpos($GLOBALS['feed_smoke_last_sql'],"(u.account_status='active' OR u.account_status IS NULL OR u.account_status='')")!==false,'NULL account_status is not accepted.');
expectFeed(strpos($GLOBALS['feed_smoke_last_sql'],'u.deactivated_at IS NULL')!==false,'NULL deactivated_at is not accepted.');
expectFeed(strpos($GLOBALS['feed_smoke_last_sql'],'COALESCE(u.private_account,0)=0')!==false,'Guest public-account guard missing.');

$postsBody=extractApiFunction($source,'posts','registerPostEntities');
$strictBody=extractApiFunction($source,'feedUnionPageStrict','feedUnionFallbackPage');
expectFeed(strpos($postsBody,'return postsMinimalFallback(')!==false,'posts() does not call minimal fallback.');
expectFeed(strpos($strictBody,'throw new RuntimeException')!==false,'Strict feed guard still returns empty page.');
expectFeed(strpos($postsBody,'$quoteCountPostIdField')!==false,'Quote count does not use qp alias.');
expectFeed(strpos($postsBody,'COLLATE utf8mb4_unicode_ci')===false,'Muted words still force mismatched collation.');
expectFeed(strpos($source,"if (\$me < 1) return '';")!==false,'Guest For You still inherits fade rules.');
if($failures){foreach($failures as $failure)fwrite(STDERR,"FAIL: ".$failure."\n");exit(1);}
echo "Feed visibility smoke passed: ".count($failures)." failures; 22 assertions; existing post returned with information_schema unavailable.\n";
