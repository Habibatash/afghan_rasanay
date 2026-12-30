<?php
declare(strict_types=1);
if(!in_array('sqlite',PDO::getAvailableDrivers(),true)){fwrite(STDERR,"pdo_sqlite is required\n");exit(2);}
$mode=$argv[1]??'full';if(!in_array($mode,['full','legacy','poll'],true)){fwrite(STDERR,"Bad mode\n");exit(2);}
$source=@file_get_contents(dirname(__DIR__).'/api.php');if(!is_string($source)){fwrite(STDERR,"Missing api.php\n");exit(1);}
$rankStart=strpos($source,'function rankForYou(');
$rankEnd=$rankStart===false?false:strpos($source,"\nfunction ",$rankStart+10);
$rankSource=$rankStart!==false&&$rankEnd!==false?substr($source,$rankStart,$rankEnd-$rankStart):'';
if(strpos($rankSource,'$candidateAuthorIds')===false||strpos($rankSource,'followee_id IN (')===false){
 fwrite(STDERR,"For You ranking must limit follows to authors in the current feed batch.\n");exit(1);
}
$hotStart=strpos($source,'function ensureHotQueryIndexes(): void {');
$hotEnd=$hotStart===false?false:strpos($source,"\ntry { ensureCoreSchema(); }",$hotStart);
$hotSource=$hotStart!==false&&$hotEnd!==false?substr($source,$hotStart,$hotEnd-$hotStart):'';
if(strpos($hotSource,"fetchColumn()==='3'")===false||
   strpos($hotSource,'SHOW INDEX FROM')===false||
   strpos($hotSource,'array_slice($indexColumns,0,count($set))')===false){
 fwrite(STDERR,"Hot-index initializer must be versioned and detect existing index prefixes.\n");exit(1);
}
$feedStart=strpos($source,'function feedSimplePostsQuery(');
$feedEnd=$feedStart===false?false:strpos($source,"\nfunction postsMinimalFallback",$feedStart);
$feedSource=$feedStart!==false&&$feedEnd!==false?substr($source,$feedStart,$feedEnd-$feedStart):'';
foreach(['followee_id IN (','blocked_id IN (','blocker_id IN (','muted_id IN (','WHERE user_id IN (')] as $boundedLookup){
 if(strpos($feedSource,$boundedLookup)===false){
  fwrite(STDERR,"Feed relationship lookup must be restricted to candidate authors: ".$boundedLookup."\n");exit(1);
 }
}
$GLOBALS['feedSmokePdo']=new PDO('sqlite::memory:');$GLOBALS['feedSmokePdo']->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);$GLOBALS['feedSmokePdo']->setAttribute(PDO::ATTR_DEFAULT_FETCH_MODE,PDO::FETCH_ASSOC);
$GLOBALS['feedSmokeViewer']=0;$GLOBALS['feedSmokeNow']=1760000000000;$_GET=['include_muted'=>'1'];
function db():PDO{return $GLOBALS['feedSmokePdo'];}
function q($sql,$args=[]):PDOStatement{
 $sql=trim((string)$sql);
 if(preg_match('/^CREATE TABLE IF NOT EXISTS post_(?:polls|poll_options|poll_votes)\\s*\\(/i',$sql)){
  $sql=preg_replace('/id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY/i','id INTEGER PRIMARY KEY AUTOINCREMENT',$sql);
  $sql=preg_replace('/\\b(?:BIGINT|TINYINT) UNSIGNED\\b/i','INTEGER',$sql);
  $sql=preg_replace('/,\\s*KEY idx_[^\\n]+/i','',$sql);
  $sql=preg_replace('/\\)\\s*ENGINE=InnoDB DEFAULT CHARSET=utf8mb4\\s*$/i',')',$sql);
 }
 if(preg_match('/^SHOW TABLES$/i',$sql))return db()->query("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name");
 if(stripos($sql,'SHOW COLUMNS FROM ')===0){$table=trim(substr($sql,18),' '.chr(96));return db()->query('PRAGMA table_info("'.$table.'")');}
 $GLOBALS['feedSmokeLastSql']=$sql;
 if(preg_match('/(?<!:):[A-Za-z_][A-Za-z0-9_]*/',$sql))throw new PDOException('Named placeholders forbidden in positional smoke.');
 $st=db()->prepare($sql);$st->execute($args);return $st;
}
function me():int{return (int)$GLOBALS['feedSmokeViewer'];}
function now():int{return (int)$GLOBALS['feedSmokeNow'];}
function nawaFadeSql($a='p'):string{return " AND 1=1 ";}
function parentalPostVisibilitySql($uid):string{return " AND 1=1 ";}
function publishDueScheduledPosts():void{}
function ensureBatchBSchema():void{}
function userJ($r):array{return ['id'=>(int)($r['id']??0),'handle'=>(string)($r['handle']??''),'name'=>(string)($r['name']??''),'bio'=>(string)($r['bio']??''),'verified'=>(int)($r['verified']??0),'avatar'=>$r['avatar']??null,'cover'=>$r['cover']??null,'website'=>(string)($r['website']??''),'location'=>(string)($r['location']??''),'private_account'=>(int)($r['private_account']??0),'verified_tier'=>(string)($r['verified_tier']??'none'),'verified_until'=>$r['verified_until']??null,'badge_expires_at'=>$r['badge_expires_at']??null,'organization_id'=>$r['organization_id']??null,'badge_source'=>(string)($r['badge_source']??'none'),'is_spokesperson'=>(int)($r['is_spokesperson']??0),'role'=>(string)($r['role']??'user'),'created'=>(int)($r['created']??0),'country'=>(string)($r['country']??'')];}
function len($value): int {
 $value=(string)$value;
 return function_exists('mb_strlen')?mb_strlen($value,'UTF-8'):strlen($value);
}
function optimizeMediaUrl($v,$maxWidth=1080){return $v;}
function safeAddColumn($table,$column,$definition):void{}
function fail($message,$status=400):void{throw new RuntimeException((string)$message,(int)$status);}
function throttle($key,$limit,$seconds):void{}
function mediaPublicUrl($v){return $v;}
function parentalFilter($v){return $v;}
function attachCommunityNotes($v){return $v;}
function getUser($id){$r=q('SELECT * FROM users WHERE id=?',[(int)$id])->fetch();return $r?userJ($r):null;}
function extractFeedFn(string $s,string $name,string $next):string{$a=strpos($s,'function '.$name.'(');$b=strpos($s,"\nfunction ".$next.'(',$a===false?0:$a+10);if($a===false||$b===false)throw new RuntimeException('Missing '.$name);return substr($s,$a,$b-$a);}
$specs=[
 ['schemaIdentifierOk','schemaLogThrowable'],['schemaLogThrowable','schemaTableExists'],
 ['schemaTableExists','schemaColumnExists'],['schemaColumnExists','feedHasTableColumns'],
 ['feedHasTableColumns','feedIsBlockedPairSafe'],['feedIsBlockedPairSafe','feedAssertNamedBindings'],
 ['feedAssertNamedBindings','feedProfilePostCount'],['feedProfilePostCount','feedActiveFollowersCount'],
 ['feedActiveFollowersCount','feedDirectColumnExists'],['feedDirectColumnExists','feedDirectTableColumnsAvailable'],
 ['feedDirectTableColumnsAvailable','feedOptionalColumnSql'],['feedOptionalColumnSql','safeAddColumn'],
 ['feedSimpleColumnExpr','feedSimpleCompileWhere'],
 ['feedSimpleCompileWhere','feedSimpleSafeMedia'],['feedSimpleSafeMedia','feedSimpleUserPayload'],
 ['feedSimpleUserPayload','feedSimplePostsQuery'],['feedSimplePostsQuery','postsMinimalFallback'],
 ['postsMinimalFallback','posts'],['posts','registerPostEntities'],
 ['feedSimplePage','feedUnionPageStrict'],['feedUnionPageStrict','feedUnionFallbackPage'],
 ['feedUnionFallbackPage','feedUnionPage'],['feedUnionPage','parseFeedTopics'],['ensurePollTables','attachPollDataToPosts'],
 ['attachPollDataToPosts','pollSummaryForPost'],['pollSummaryForPost','createPostPoll'],
 ['createPostPoll','recordPollVote'],['recordPollVote','pollResultsForPost'],
 ['pollResultsForPost','submitPollVote'],['submitPollVote','getVisiblePollResults'],
 ['getVisiblePollResults','ensureGroupDmTables'],['postOne','nawaSaveTopic']
];
$chunks=[];foreach($specs as [$fn,$next])$chunks[]=extractFeedFn($source,$fn,$next);eval(implode("\n",$chunks));
function assertFeed(bool $ok,string $message):void{if(!$ok)throw new RuntimeException($message);}
function createFixture(bool $full):void{
 $p=db();
 if($full){
  $p->exec("CREATE TABLE users(id INTEGER PRIMARY KEY,handle TEXT,name TEXT,bio TEXT,verified INTEGER,avatar TEXT,cover TEXT,website TEXT,location TEXT,private_account INTEGER,verified_tier TEXT,verified_until INTEGER,badge_expires_at INTEGER,organization_id INTEGER,badge_source TEXT,is_spokesperson INTEGER,role TEXT,created INTEGER,country TEXT,account_status TEXT,deactivated_at TEXT)");
  $p->exec("CREATE TABLE posts(id INTEGER PRIMARY KEY,user_id INTEGER,text TEXT,created INTEGER,img TEXT,video_path TEXT,video_duration INTEGER,reply_policy TEXT,location_name TEXT,tagged_user_ids TEXT,content_disclosure TEXT,alt_text TEXT,edited INTEGER,is_pinned INTEGER,quote_post_id INTEGER,views INTEGER,sponsored_shadow INTEGER)");
  $p->exec("CREATE TABLE likes(post_id INTEGER,user_id INTEGER)");$p->exec("CREATE TABLE reposts(post_id INTEGER,user_id INTEGER,created INTEGER)");$p->exec("CREATE TABLE bookmarks(post_id INTEGER,user_id INTEGER)");
  $p->exec("CREATE TABLE comments(id INTEGER PRIMARY KEY,post_id INTEGER,user_id INTEGER,text TEXT,created INTEGER,edited INTEGER)");
  $p->exec("CREATE TABLE follows(follower_id INTEGER,followee_id INTEGER)");$p->exec("CREATE TABLE user_blocks(blocker_id INTEGER,blocked_id INTEGER)");
  $p->exec("CREATE TABLE user_mutes(muter_id INTEGER,muted_id INTEGER)");$p->exec("CREATE TABLE reports(target_type TEXT,target_id INTEGER,status TEXT,reporter_id INTEGER)");
  $p->exec("CREATE TABLE post_images(id INTEGER PRIMARY KEY,post_id INTEGER,image_path TEXT,sort_order INTEGER)");
  $p->exec("CREATE TABLE user_sessions(user_id INTEGER,last_seen INTEGER)");
  $p->exec("CREATE TABLE nawa_fading(user_id INTEGER PRIMARY KEY,hide_before INTEGER,days INTEGER)");$p->exec("CREATE TABLE muted_words(user_id INTEGER,word TEXT)");
  $p->exec("INSERT INTO users VALUES(1,'author_one','Author One','bio',0,NULL,NULL,'','',0,'none',NULL,NULL,NULL,'none',0,'user',1,'','active',NULL)");
  $p->exec("INSERT INTO users VALUES(2,'viewer_two','Viewer Two','bio',0,NULL,NULL,'','',0,'none',NULL,NULL,NULL,'none',0,'user',2,'','active',NULL)");
  $p->exec("INSERT INTO follows VALUES(2,1)");
  $st=$p->prepare("INSERT INTO posts(id,user_id,text,created,img,video_path,video_duration,reply_policy,location_name,tagged_user_ids,content_disclosure,alt_text,edited,is_pinned,quote_post_id,views,sponsored_shadow) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)");
  for($i=1;$i<=24;$i++){
   $kind=$i%3;$txt='Fixture post '.$i.($kind===0?' #news':'');
   $img=$kind===1?'https://images.example.test/post-'.$i.'.jpg':null;
   $video=$kind===2?'https://res.cloudinary.com/nawa/video/upload/v1/post-'.$i.'.mp4':null;
   $duration=$kind===2&&$i%2===0?null:($kind===2?28:null);
   $edited=$i%4===0?null:($i%2);$pinned=$i%6===0?1:0;
   $st->execute([1000+$i,1,$txt,now()-($i*1000),$img,$video,$duration,null,null,null,null,null,$edited,$pinned,null,$i*3,0]);
  }
  $p->exec("INSERT INTO likes VALUES(1001,2)");$p->exec("INSERT INTO reposts VALUES(1002,2,".(now()-500).")");$p->exec("INSERT INTO bookmarks VALUES(1003,2)");
  $p->exec("INSERT INTO comments VALUES(1,1001,2,'reply',".(now()-300).",NULL)");
  $p->exec("INSERT INTO post_images VALUES(1,1001,'https://images.example.test/gallery-1001.jpg',0)");
  $p->exec("INSERT INTO user_sessions VALUES(2,".now().")");
 }else{
  $p->exec("CREATE TABLE users(id INTEGER PRIMARY KEY,handle TEXT,name TEXT)");
  $p->exec("CREATE TABLE posts(id INTEGER PRIMARY KEY,user_id INTEGER,text TEXT,created INTEGER)");
  $p->exec("INSERT INTO users VALUES(1,'legacy_author','Legacy Author')");$p->exec("INSERT INTO posts VALUES(99,1,'Legacy post',".(now()-10).")");
 }
}
createFixture(in_array($mode,['full','poll'],true));$n=0;
if($mode==='poll'){
 $GLOBALS['feedSmokeViewer']=2;
 $pollPostId=2001;
 q('INSERT INTO posts (id,user_id,text,created,img,video_path,video_duration,reply_policy,location_name,tagged_user_ids,content_disclosure,alt_text,edited,is_pinned,quote_post_id,views,sponsored_shadow) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
   [$pollPostId,1,'ایا د نوا له سرعت څخه راضي یاست؟',now(),null,null,null,null,null,null,null,null,0,0,null,0,0]);
 createPostPoll($pollPostId,['هو','نه'],3600);
 $firstFeed=feedUnionPage(2,'fy',null,50);
 $firstPost=null;foreach($firstFeed['items'] as $item)if((string)$item['id']===(string)$pollPostId){$firstPost=$item;break;}
 assertFeed(is_array($firstPost)&&is_array($firstPost['poll']??null),'Feed did not attach the newly-created poll post');$n++;
 $before=$firstPost['poll'];
 assertFeed(count($before['options'])===2&&$before['total_votes']===0&&$before['closed']===false&&$before['ends_at']>now(),'Poll options or expiration were not saved');$n++;
 $optionId=(int)$before['options'][0]['id'];
 $voted=submitPollVote(2,$pollPostId,$optionId);
 assertFeed($voted['total_votes']===1&&$voted['voted_option_id']===(string)$optionId&&$voted['my_vote']===(string)$optionId,'pollVote endpoint helper did not save the viewer vote');$n++;
 $results=getVisiblePollResults($pollPostId,2);
 assertFeed($results['total_votes']===1&&$results['options'][0]['percent']===100,'pollResults endpoint helper returned incorrect counts/percentages');$n++;
 $afterFeed=feedUnionPage(2,'fy',null,50);
 $afterPost=null;foreach($afterFeed['items'] as $item)if((string)$item['id']===(string)$pollPostId){$afterPost=$item;break;}
 assertFeed(is_array($afterPost)&&$afterPost['poll']['total_votes']===1&&$afterPost['poll']['options'][0]['percent']===100,'Feed did not include updated vote results');$n++;
 $detail=postOne($pollPostId);
 assertFeed(is_array($detail)&&$detail['poll']['my_vote']===(string)$optionId,'Post detail did not attach poll results');$n++;
 echo "POLL positional runtime smoke passed ($n assertions).\n";
}else if($mode==='full'){
 $GLOBALS['feedSmokeViewer']=0;$guest=feedUnionPage(0,'fy',null,50);
 assertFeed(count($guest['items'])===24,'Guest feed did not return 24 posts');$n++;
 assertFeed(strpos($GLOBALS['feedSmokeLastSql'],'?')!==false&&strpos($GLOBALS['feedSmokeLastSql'],':')===false,'SQL did not use positional placeholders');$n++;
 $GLOBALS['feedSmokeViewer']=2;$logged=feedUnionPage(2,'fy',null,50);
 assertFeed(count($logged['items'])===24,'Logged-in feed did not return 24 posts');$n++;
 $page=feedUnionPage(2,'fy',null,15);assertFeed(count($page['items'])===15&&$page['has_more']===true&&$page['next_cursor']!==null,'feedPage first page failed');$n++;
 $page2=feedUnionPage(2,'fy',$page['next_cursor'],15);assertFeed(count($page2['items'])===9,'feedPage cursor did not return 9 posts');$n++;
 $reels=posts('p.video_path IS NOT NULL',[],50,true,false);assertFeed(count($reels)===8,'Reels did not return all 8 videos');$n++;
 $images=array_values(array_filter($logged['items'],static function($p){return !empty($p['img']);}));
 $videos=array_values(array_filter($logged['items'],static function($p){return !empty($p['video']);}));
 assertFeed(count($images)===8&&count($videos)===8,'Text/image/video shapes were not preserved');$n++;
 assertFeed(count(array_filter($logged['items'],static function($p){return $p['video_duration']===null;}))>=16,'NULL video_duration not preserved');$n++;
 assertFeed(count(array_filter($logged['items'],static function($p){return $p['edited']===false;}))>=6,'NULL edited did not map to false');$n++;
 assertFeed(count(array_filter($logged['items'],static function($p){return $p['pinned']===true;}))===4,'Pinned 0/1 values not preserved');$n++;
 foreach($reels as $videoPost)assertFeed(preg_match('~^https://res\\.cloudinary\\.com/nawa/video/upload/v1/post-[0-9]+\\.mp4$~',(string)($videoPost['video']??''))===1,'Cloudinary video URL was changed or lost');$n++;
 $profile=feedUnionPage(2,'profile',null,50,1);assertFeed(count($profile['items'])===24&&(int)$profile['items'][0]['user']['id']===1,'Other user profile failed');$n++;
 assertFeed(feedProfilePostCount(1,2)===24,'Profile post count incorrect');$n++;
 assertFeed(feedActiveFollowersCount(1)>0,'Active followers count failed');$n++;
 $named=posts('p.id=:one_post',['one_post'=>1001],1);assertFeed(count($named)===1&&(int)$named[0]['id']===1001,'Named caller filter failed to convert');$n++;
 $strict=feedUnionPageStrict(2,'fy',null,50);$fallback=feedUnionFallbackPage(2,'fy',null,50);
 assertFeed(count($strict['items'])===24&&count($fallback['items'])===24,'Strict/fallback wrappers failed');$n++;
}else{
 $GLOBALS['feedSmokeViewer']=2;$legacy=feedUnionPage(2,'fy',null,20);assertFeed(count($legacy['items'])===1&&$legacy['items'][0]['id']==='99','Legacy feed failed');$n++;
 $profile=feedUnionPage(2,'profile',null,20,1);assertFeed(count($profile['items'])===1,'Legacy profile feed failed');$n++;
 $reels=schemaColumnExists('posts','video_path')?posts('p.video_path IS NOT NULL',[],40,true,false):[];assertFeed($reels===[],'Legacy reels did not safely return empty');$n++;
 $items=posts('p.id=:legacy_id',['legacy_id'=>99],1);assertFeed(count($items)===1&&$items[0]['video_duration']===null&&$items[0]['pinned']===false,'Legacy optional fields not defaulted');$n++;
}
echo strtoupper($mode)." positional feed runtime smoke passed ($n assertions).\n";
if($mode==='full'){passthru(escapeshellarg(PHP_BINARY).' '.escapeshellarg(__FILE__).' legacy',$code);if($code!==0)exit($code);}
