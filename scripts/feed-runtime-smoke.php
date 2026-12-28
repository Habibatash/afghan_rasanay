<?php
declare(strict_types=1);
if(!in_array('sqlite',PDO::getAvailableDrivers(),true)){fwrite(STDERR,"pdo_sqlite is required\n");exit(2);}
$mode=$argv[1]??'full';if(!in_array($mode,['full','legacy'],true)){fwrite(STDERR,"Bad mode\n");exit(2);}
$source=@file_get_contents(dirname(__DIR__).'/api.php');if(!is_string($source)){fwrite(STDERR,"Missing api.php\n");exit(1);}
$GLOBALS['feedSmokePdo']=new PDO('sqlite::memory:');$GLOBALS['feedSmokePdo']->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);$GLOBALS['feedSmokePdo']->setAttribute(PDO::ATTR_DEFAULT_FETCH_MODE,PDO::FETCH_ASSOC);
$GLOBALS['feedSmokeViewer']=0;$GLOBALS['feedSmokeNow']=1760000000000;$_GET=['include_muted'=>'1'];
function db():PDO{return $GLOBALS['feedSmokePdo'];}
function q($sql,$args=[]):PDOStatement{
 $sql=trim((string)$sql);
 if(!empty($GLOBALS['feedSmokeFailUnionOnce'])&&strpos($sql,'SELECT post_id, MAX(activity_t)')===0){$GLOBALS['feedSmokeFailUnionOnce']=false;throw new PDOException('fixture union query failure');}
 if(!empty($GLOBALS['feedSmokeFailPostsOnce'])&&strpos($sql,'FROM posts p JOIN users u')!==false){$GLOBALS['feedSmokeFailPostsOnce']=false;throw new PDOException('fixture posts hydration failure');}
 if(preg_match('/^SHOW TABLES$/i',$sql))return db()->query("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name");
 if(stripos($sql,'SHOW COLUMNS FROM ')===0){$table=trim(substr($sql,18),' '.chr(96));return db()->query('PRAGMA table_info("'.$table.'")');}
 $st=db()->prepare($sql);$st->execute($args);return $st;
}
function me():int{return (int)$GLOBALS['feedSmokeViewer'];}
function now():int{return (int)$GLOBALS['feedSmokeNow'];}
function nawaFadeSql($a='p'):string{return '';}
function parentalPostVisibilitySql($uid):string{return '';}
function publishDueScheduledPosts():void{}
function ensureBatchBSchema():void{}
function userJ($r):array{return ['id'=>(int)($r['id']??0),'handle'=>(string)($r['handle']??''),'name'=>(string)($r['name']??''),'bio'=>(string)($r['bio']??''),'verified'=>(int)($r['verified']??0),'avatar'=>$r['avatar']??null,'cover'=>$r['cover']??null,'website'=>(string)($r['website']??''),'location'=>(string)($r['location']??''),'private_account'=>(int)($r['private_account']??0),'verified_tier'=>(string)($r['verified_tier']??'none'),'verified_until'=>$r['verified_until']??null,'badge_expires_at'=>$r['badge_expires_at']??null,'organization_id'=>$r['organization_id']??null,'badge_source'=>(string)($r['badge_source']??'none'),'is_spokesperson'=>(int)($r['is_spokesperson']??0),'role'=>(string)($r['role']??'user'),'created'=>(int)($r['created']??0),'country'=>(string)($r['country']??'')];}
function optimizeMediaUrl($v){return $v;}
function mediaPublicUrl($v){return $v;}
function parentalFilter($v){return $v;}
function attachCommunityNotes($v){return $v;}
function attachPollDataToPosts($v){return $v;}
function getUser($id){$r=q('SELECT * FROM users WHERE id=?',[(int)$id])->fetch();return $r?userJ($r):null;}
function extractFeedFn(string $s,string $name,string $next):string{$a=strpos($s,'function '.$name.'(');$b=strpos($s,"\nfunction ".$next.'(',$a===false?0:$a+10);if($a===false||$b===false)throw new RuntimeException('Missing '.$name);return substr($s,$a,$b-$a);}
$specs=[['schemaIdentifierOk','schemaLogThrowable'],['schemaLogThrowable','schemaTableExists'],['schemaTableExists','schemaColumnExists'],['schemaColumnExists','feedHasTableColumns'],['feedHasTableColumns','feedIsBlockedPairSafe'],['feedIsBlockedPairSafe','feedAssertNamedBindings'],['feedAssertNamedBindings','feedProfilePostCount'],['feedProfilePostCount','feedActiveFollowersCount'],['feedActiveFollowersCount','feedDirectColumnExists'],['feedDirectColumnExists','feedDirectTableColumnsAvailable'],['feedDirectTableColumnsAvailable','feedOptionalColumnSql'],['feedOptionalColumnSql','safeAddColumn'],['postsMinimalFallback','posts'],['posts','registerPostEntities'],['feedUnionPageStrict','feedUnionFallbackPage'],['feedUnionFallbackPage','feedUnionPage'],['feedUnionPage','parseFeedTopics']];
$code=[];foreach($specs as [$n,$next])$code[]=extractFeedFn($source,$n,$next);eval(implode("\n",$code));
function assertFeed(bool $ok,string $message):void{if(!$ok)throw new RuntimeException($message);}
function createFixture(bool $full):void{
 $p=db();
 if($full){
  $p->exec("CREATE TABLE users(id INTEGER PRIMARY KEY,handle TEXT,name TEXT,bio TEXT,verified INTEGER,avatar TEXT,cover TEXT,website TEXT,location TEXT,private_account INTEGER,verified_tier TEXT,verified_until INTEGER,badge_expires_at INTEGER,organization_id INTEGER,badge_source TEXT,is_spokesperson INTEGER,role TEXT,created INTEGER,country TEXT,account_status TEXT,deactivated_at TEXT)");
  $p->exec("CREATE TABLE posts(id INTEGER PRIMARY KEY,user_id INTEGER,text TEXT,created INTEGER,img TEXT,video_path TEXT,video_duration INTEGER,reply_policy TEXT,location_name TEXT,tagged_user_ids TEXT,content_disclosure TEXT,alt_text TEXT,edited INTEGER,is_pinned INTEGER,quote_post_id INTEGER,views INTEGER,sponsored_shadow INTEGER)");
  $p->exec("CREATE TABLE likes(post_id INTEGER,user_id INTEGER)");$p->exec("CREATE TABLE reposts(post_id INTEGER,user_id INTEGER,created INTEGER)");$p->exec("CREATE TABLE bookmarks(post_id INTEGER,user_id INTEGER)");
  $p->exec("CREATE TABLE comments(id INTEGER PRIMARY KEY,post_id INTEGER,user_id INTEGER,text TEXT,created INTEGER,edited INTEGER)");$p->exec("CREATE TABLE follows(follower_id INTEGER,followee_id INTEGER)");$p->exec("CREATE TABLE user_blocks(blocker_id INTEGER,blocked_id INTEGER)");$p->exec("CREATE TABLE user_mutes(muter_id INTEGER,muted_id INTEGER)");$p->exec("CREATE TABLE reports(target_type TEXT,target_id INTEGER,status TEXT,reporter_id INTEGER)");$p->exec("CREATE TABLE post_images(post_id INTEGER,image_path TEXT,sort_order INTEGER,id INTEGER)");$p->exec("CREATE TABLE user_sessions(user_id INTEGER,last_seen INTEGER)");
  $p->exec("INSERT INTO users VALUES(1,'author_one','Author One','bio',0,NULL,NULL,'','',NULL,'none',NULL,NULL,NULL,'none',0,'user',1,'',NULL,NULL)");
  $p->exec("INSERT INTO users VALUES(2,'viewer_two','Viewer Two','bio',0,NULL,NULL,'','',0,'none',NULL,NULL,NULL,'none',0,'user',2,'',NULL,NULL)");
  $st=$p->prepare("INSERT INTO posts VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)");$st->execute([10,1,'Visible fixture post',now()-1000,'/images/post.jpg','/videos/post.mp4',null,null,null,null,null,null,0,null,11,null,null]);$st->execute([11,2,'Quoted fixture post',now()-2000,null,null,null,null,null,null,null,null,0,0,null,null,0]);
  $p->exec("INSERT INTO likes VALUES(10,2)");$p->exec("INSERT INTO reposts VALUES(11,2,".(now()-500).")");$p->exec("INSERT INTO bookmarks VALUES(10,2)");$p->exec("INSERT INTO comments VALUES(1,10,2,'reply',".(now()-300).",NULL)");$p->exec("INSERT INTO follows VALUES(2,1)");$p->exec("INSERT INTO post_images VALUES(10,'/images/post.jpg',0,1)");$p->exec("INSERT INTO user_sessions VALUES(2,".now().")");
 }else{
  $p->exec("CREATE TABLE users(id INTEGER PRIMARY KEY,handle TEXT,name TEXT)");$p->exec("CREATE TABLE posts(id INTEGER PRIMARY KEY,user_id INTEGER,text TEXT,created INTEGER)");$p->exec("INSERT INTO users VALUES(1,'legacy_author','Legacy Author')");$p->exec("INSERT INTO posts VALUES(99,1,'Legacy post with optional columns absent',".(now()-10).")");
 }
}
createFixture($mode==='full');$n=0;
if($mode==='full'){
 $GLOBALS['feedSmokeViewer']=0;$guest=feedUnionPage(0,'fy',null,20);assertFeed(count($guest['items'])>0,'Guest feed empty');$n++;
 $GLOBALS['feedSmokeViewer']=2;$logged=feedUnionPage(2,'fy',null,20);assertFeed(count($logged['items'])>0,'Logged feed empty');$n++;
 $GLOBALS['feedSmokeFailUnionOnce']=true;$fallbackPage=feedUnionPage(2,'fy',null,20);assertFeed(count($fallbackPage['items'])>0,'Feed wrapper did not recover from strict SQL failure');$n++;
 $page=feedUnionPage(2,'fy',null,15);assertFeed(count($page['items'])>0,'feedPage page empty');$n++;
 $GLOBALS['feedSmokeFailPostsOnce']=true;$reels=posts('p.video_path IS NOT NULL',[],40,true,false);assertFeed(count($reels)>0&&($reels[0]['video']??null)==='/videos/post.mp4','Reels did not recover through minimal posts fallback');$n++;
 $profile=feedUnionPage(2,'profile',null,50,1);assertFeed(count($profile['items'])>0&&(int)$profile['items'][0]['user']['id']===1,'Other profile feed missing');$n++;
 assertFeed(feedProfilePostCount(1,2)>0,'Other profile post count missing');$n++;assertFeed(feedActiveFollowersCount(1)>0,'Active followers count missing');$n++;
 $null=$reels[0];assertFeed($null['video_duration']===null&&$null['reply_policy']===null&&$null['pinned']===false&&$null['views']===0,'Nullable optional columns defaults failed');$n++;
 $quoted=posts('p.id=:one_post',['one_post'=>11],1);assertFeed(count($quoted)===1&&(int)$quoted[0]['quotes']===1,'Quote-count alias failed');$n++;
}else{
 $GLOBALS['feedSmokeViewer']=2;$legacy=feedUnionPage(2,'fy',null,20);assertFeed(count($legacy['items'])===1&&$legacy['items'][0]['id']==='99','Legacy feed failed');$n++;
 $profile=feedUnionPage(2,'profile',null,20,1);assertFeed(count($profile['items'])===1,'Legacy profile feed failed');$n++;
 assertFeed(feedProfilePostCount(1,2)===1,'Legacy profile count failed');$n++;
 $reels=schemaColumnExists('posts','video_path')?posts('p.video_path IS NOT NULL',[],40,true,false):[];assertFeed($reels===[],'Legacy reels should safely return empty');$n++;
 $items=posts('p.id=:legacy_id',['legacy_id'=>99],1);assertFeed(count($items)===1&&$items[0]['video_duration']===null&&$items[0]['views']===0&&$items[0]['pinned']===false,'Legacy missing optional post fields failed');$n++;
}
echo strtoupper($mode)." SQLite runtime smoke passed ($n assertions).\n";
if($mode==='full'){passthru(escapeshellarg(PHP_BINARY).' '.escapeshellarg(__FILE__).' legacy',$exitCode);if($exitCode!==0)exit($exitCode);}
