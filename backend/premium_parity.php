<?php
/* Additive, InfinityFree-safe Premium-equivalent feature routes for Nawa.
 * Articles, advanced Radar search, Media Studio, gift credits, VIP support,
 * and personal impersonation reporting. Existing video limits are unchanged.
 */
function nawaPremiumParityEnsureTables(bool $strict = false): bool {
    static $state = null;
    if ($state === true) return true;
    if ($state === false) {
        if ($strict) fail('د Premium ځانګړنو جدولونه اوس چمتو نه دي.', 503);
        return false;
    }
    try {
        q("CREATE TABLE IF NOT EXISTS nawa_articles (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            author_id BIGINT UNSIGNED NOT NULL,
            title VARCHAR(180) NOT NULL,
            excerpt VARCHAR(500) NOT NULL DEFAULT '',
            body MEDIUMTEXT NOT NULL,
            cover_url VARCHAR(500) NOT NULL DEFAULT '',
            status VARCHAR(16) NOT NULL DEFAULT 'draft',
            views BIGINT UNSIGNED NOT NULL DEFAULT 0,
            created BIGINT UNSIGNED NOT NULL,
            updated BIGINT UNSIGNED NOT NULL,
            published_at BIGINT UNSIGNED NULL,
            KEY idx_nawa_articles_public(status,published_at,id),
            KEY idx_nawa_articles_author(author_id,status,updated)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS nawa_premium_gifts (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            sender_id BIGINT UNSIGNED NOT NULL,
            recipient_id BIGINT UNSIGNED NOT NULL,
            recipient_handle VARCHAR(32) NOT NULL,
            tier VARCHAR(8) NOT NULL,
            billing_period VARCHAR(8) NOT NULL,
            amount_afn INT UNSIGNED NOT NULL,
            payment_receipt VARCHAR(255) NOT NULL,
            status VARCHAR(16) NOT NULL DEFAULT 'pending',
            staff_note VARCHAR(500) NOT NULL DEFAULT '',
            created BIGINT UNSIGNED NOT NULL,
            updated BIGINT UNSIGNED NOT NULL,
            reviewed_by BIGINT UNSIGNED NULL,
            KEY idx_nawa_gifts_recipient(recipient_id,status,created),
            KEY idx_nawa_gifts_sender(sender_id,created),
            KEY idx_nawa_gifts_review(status,created)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS nawa_premium_support_tickets (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            user_id BIGINT UNSIGNED NOT NULL,
            category VARCHAR(24) NOT NULL,
            subject VARCHAR(180) NOT NULL,
            details MEDIUMTEXT NOT NULL,
            priority VARCHAR(12) NOT NULL DEFAULT 'standard',
            status VARCHAR(16) NOT NULL DEFAULT 'open',
            staff_note VARCHAR(500) NOT NULL DEFAULT '',
            created BIGINT UNSIGNED NOT NULL,
            updated BIGINT UNSIGNED NOT NULL,
            reviewed_by BIGINT UNSIGNED NULL,
            KEY idx_nawa_support_queue(status,priority,created),
            KEY idx_nawa_support_user(user_id,created)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS nawa_impersonation_reports (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            reporter_id BIGINT UNSIGNED NOT NULL,
            target_user_id BIGINT UNSIGNED NULL,
            target_handle VARCHAR(32) NOT NULL,
            target_url VARCHAR(500) NOT NULL DEFAULT '',
            evidence_url VARCHAR(500) NOT NULL DEFAULT '',
            details MEDIUMTEXT NOT NULL,
            status VARCHAR(16) NOT NULL DEFAULT 'open',
            staff_note VARCHAR(500) NOT NULL DEFAULT '',
            created BIGINT UNSIGNED NOT NULL,
            updated BIGINT UNSIGNED NOT NULL,
            reviewed_by BIGINT UNSIGNED NULL,
            KEY idx_nawa_impersonation_queue(status,created),
            KEY idx_nawa_impersonation_target(target_user_id,created),
            KEY idx_nawa_impersonation_reporter(reporter_id,created)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS nawa_premium_gift_redemptions (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            gift_id BIGINT UNSIGNED NOT NULL,
            verification_request_id BIGINT UNSIGNED NOT NULL,
            recipient_id BIGINT UNSIGNED NOT NULL,
            status VARCHAR(16) NOT NULL DEFAULT 'pending',
            created BIGINT UNSIGNED NOT NULL,
            updated BIGINT UNSIGNED NOT NULL,
            UNIQUE KEY uq_nawa_gift_redemption_gift(gift_id),
            UNIQUE KEY uq_nawa_gift_redemption_request(verification_request_id),
            KEY idx_nawa_gift_redemption_recipient(recipient_id,status)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        $state = true;
        return true;
    } catch (Throwable $e) {
        $state = false;
        error_log('[afghan-rasanay] premium parity schema initialization failed.');
        if ($strict) fail('د Premium ځانګړنو جدولونه نه شول چمتو کېدای.', 503);
        return false;
    }
}

function nawaPremiumParityUserTier(int $uid): string {
    $row = q('SELECT id,role,handle,verified,verified_tier,verified_until,badge_expires_at,verification_review_status FROM users WHERE id=? LIMIT 1', [$uid])->fetch();
    if (!$row) return 'none';
    if (in_array((string)($row['role'] ?? ''), ['admin','moderator','staff'], true)) return 'staff';
    $tier = activeTier($row['verified_tier'] ?? ((int)($row['verified'] ?? 0) ? 'blue' : 'none'), $row['badge_expires_at'] ?? $row['verified_until'] ?? null);
    if ((string)($row['verification_review_status'] ?? 'approved') === 'pending_re_review') return 'none';
    return in_array($tier, ['blue','gold','gray'], true) ? $tier : 'none';
}

function nawaPremiumArticleRow(array $row, int $viewerId): array {
    $author = q('SELECT * FROM users WHERE id=? AND deactivated_at IS NULL LIMIT 1', [(int)$row['author_id']])->fetch();
    return [
        'id'=>(string)$row['id'], 'title'=>(string)$row['title'],
        'excerpt'=>(string)$row['excerpt'], 'body'=>(string)$row['body'],
        'cover_url'=>(string)$row['cover_url'], 'status'=>(string)$row['status'],
        'views'=>(int)$row['views'], 'created'=>(int)$row['created'],
        'updated'=>(int)$row['updated'], 'published_at'=>isset($row['published_at'])?(int)$row['published_at']:null,
        'own'=>(int)$row['author_id']===$viewerId,
        'author'=>$author?userJ($author):null
    ];
}

function nawaHandlePremiumParityRead(string $route): void {
    nawaPremiumParityEnsureTables(true);
    switch ($route) {
        case 'articleList': {
            $uid=(int)me();
            $query=isset($_GET['q'])&&is_string($_GET['q'])?trim($_GET['q']):'';
            if (len($query)>80) fail('د مقالې لټون تر ۸۰ تورو لنډ وساتئ');
            $cursor=(int)($_GET['cursor']??0);
            $where=["(a.status='published' OR a.author_id=:article_owner)","(u.private_account=0 OR a.author_id=:article_self)","u.deactivated_at IS NULL","(u.account_status='active' OR u.account_status IS NULL OR u.account_status='' OR a.author_id=:article_active_owner)"];
            $args=['article_owner'=>$uid,'article_self'=>$uid,'article_active_owner'=>$uid];
            if($query!==''){$where[]="(a.title LIKE :article_q1 OR a.excerpt LIKE :article_q2 OR a.body LIKE :article_q3)";$like='%'.$query.'%';$args['article_q1']=$like;$args['article_q2']=$like;$args['article_q3']=$like;}
            if($cursor>0){$where[]='a.id<:article_cursor';$args['article_cursor']=$cursor;}
            $rows=q("SELECT a.*,u.name AS author_name,u.handle AS author_handle FROM nawa_articles a JOIN users u ON u.id=a.author_id WHERE ".implode(' AND ',$where)." ORDER BY COALESCE(a.published_at,a.updated) DESC,a.id DESC LIMIT 31",$args)->fetchAll();
            $more=count($rows)>30;if($more)array_pop($rows);
            $items=array_map(static function($r)use($uid){return nawaPremiumArticleRow($r,$uid);},$rows);
            out(['items'=>$items,'next_cursor'=>$rows?(string)end($rows)['id']:null,'has_more'=>$more]);
        }
        case 'articleGet': {
            $uid=(int)me();$id=filter_var($_GET['id']??null,FILTER_VALIDATE_INT);
            if(!$id)fail('مقاله ونه موندل شوه',404);
            $row=q("SELECT a.* FROM nawa_articles a JOIN users u ON u.id=a.author_id WHERE a.id=? AND (a.status='published' OR a.author_id=?) AND u.deactivated_at IS NULL AND (u.account_status='active' OR u.account_status IS NULL OR u.account_status='' OR a.author_id=?) AND (u.private_account=0 OR a.author_id=? OR EXISTS(SELECT 1 FROM follows af WHERE af.follower_id=? AND af.followee_id=u.id))",[$id,$uid,$uid,$uid,$uid])->fetch();
            if(!$row)fail('مقاله ونه موندل شوه',404);
            if((int)$row['author_id']!==$uid)q('UPDATE nawa_articles SET views=views+1 WHERE id=?',[$id]);
            $row=q('SELECT a.*,u.name AS author_name,u.handle AS author_handle FROM nawa_articles a JOIN users u ON u.id=a.author_id WHERE a.id=? LIMIT 1',[$id])->fetch();
            out(nawaPremiumArticleRow($row,$uid));
        }
        case 'radarSearch': {
            $uid=need();
            requireVerifiedPerkTier($uid,['blue','gold','gray'],'Radar Search د ټولو فعالو تایید شوو نښو لپاره دی.');
            $query=isset($_GET['q'])&&is_string($_GET['q'])?trim($_GET['q']):'';
            $from=isset($_GET['from'])&&is_string($_GET['from'])?strtolower(ltrim(trim($_GET['from']),'@')):'';
            $since=(int)($_GET['since']??0);$until=(int)($_GET['until']??0);
            $minLikes=max(0,min(100000,(int)($_GET['min_likes']??0)));
            $minReposts=max(0,min(100000,(int)($_GET['min_reposts']??0)));
            $minReplies=max(0,min(100000,(int)($_GET['min_replies']??0)));
            $tier=isset($_GET['tier'])&&is_string($_GET['tier'])?$_GET['tier']:'all';
            $media=isset($_GET['media'])&&is_string($_GET['media'])?$_GET['media']:'all';
            $sort=isset($_GET['sort'])&&is_string($_GET['sort'])?$_GET['sort']:'latest';
            if(len($query)>100||($from!==''&&!preg_match('/^[a-z0-9_]{3,20}$/',$from))||!in_array($tier,['all','blue','gold','gray','none'],true)||!in_array($media,['all','image','video','text'],true)||!in_array($sort,['latest','popular'],true)||($since>0&&$until>0&&$since>$until))fail('د Radar Search فلټرونه ناسم دي');
            $where=["u.deactivated_at IS NULL","(u.account_status='active' OR u.account_status IS NULL OR u.account_status='')","(u.private_account=0 OR u.id=:radar_self OR EXISTS(SELECT 1 FROM follows rf WHERE rf.follower_id=:radar_follower AND rf.followee_id=u.id))"];
            $args=['radar_self'=>$uid,'radar_follower'=>$uid];
            if($query!==''){$where[]='p.text LIKE :radar_q';$args['radar_q']='%'.addcslashes($query,'\\%_').'%';}
            if($from!==''){$where[]='u.handle=:radar_from';$args['radar_from']=$from;}
            if($since>0){$where[]='p.created>=:radar_since';$args['radar_since']=$since;}
            if($until>0){$where[]='p.created<=:radar_until';$args['radar_until']=$until;}
            if($tier!=='all'){
                if($tier==='none'){$where[]="(u.verified_tier IS NULL OR u.verified_tier='none' OR (u.badge_expires_at IS NOT NULL AND u.badge_expires_at>0 AND u.badge_expires_at<=:radar_now))";$args['radar_now']=now();}
                else {$where[]='u.verified_tier=:radar_tier';$args['radar_tier']=$tier;$where[]='(u.badge_expires_at IS NULL OR u.badge_expires_at=0 OR u.badge_expires_at>:radar_expiry_now)';$args['radar_expiry_now']=now();}
            }
            if($media==='video')$where[]="p.video_path IS NOT NULL AND p.video_path<>''";
            elseif($media==='image')$where[]="(p.img IS NOT NULL AND p.img<>'')";
            elseif($media==='text')$where[]="(p.img IS NULL OR p.img='') AND (p.video_path IS NULL OR p.video_path='')";
            if($minLikes>0){$where[]='(SELECT COUNT(*) FROM likes rl WHERE rl.post_id=p.id)>=:radar_likes';$args['radar_likes']=$minLikes;}
            if($minReposts>0){$where[]='(SELECT COUNT(*) FROM reposts rr WHERE rr.post_id=p.id)>=:radar_reposts';$args['radar_reposts']=$minReposts;}
            if($minReplies>0){$where[]='(SELECT COUNT(*) FROM comments rc WHERE rc.post_id=p.id)>=:radar_replies';$args['radar_replies']=$minReplies;}
            $items=posts(implode(' AND ',$where),$args,100,true,false,false);
            if($sort==='popular')usort($items,static function($a,$b){$as=(int)($a['likes']??0)+2*(int)($a['rts']??0)+2*(int)($a['cm']??0);$bs=(int)($b['likes']??0)+2*(int)($b['rts']??0)+2*(int)($b['cm']??0);return $bs<=>$as ?: ((int)($b['t']??0)<=>(int)($a['t']??0));});
            out(['items'=>array_slice($items,0,50),'filters'=>['q'=>$query,'from'=>$from,'since'=>$since,'until'=>$until,'min_likes'=>$minLikes,'min_reposts'=>$minReposts,'min_replies'=>$minReplies,'tier'=>$tier,'media'=>$media,'sort'=>$sort]]);
        }
        case 'mediaStudio': {
            $uid=need();requireVerifiedPerkTier($uid,['blue','gold','gray'],'Media Studio د فعالې تایید نښې لپاره دی.');
            $type=isset($_GET['type'])&&is_string($_GET['type'])?$_GET['type']:'all';
            if(!in_array($type,['all','image','video'],true))fail('د رسنیو ډول ناسم دی');
            $where=['p.user_id=:studio_owner','(u.deactivated_at IS NULL)','(u.account_status=\'active\' OR u.account_status IS NULL OR u.account_status=\'\')'];
            $args=['studio_owner'=>$uid];
            if($type==='video')$where[]="p.video_path IS NOT NULL AND p.video_path<>''";
            elseif($type==='image')$where[]="(p.img IS NOT NULL AND p.img<>'')";
            else $where[]="((p.img IS NOT NULL AND p.img<>'') OR (p.video_path IS NOT NULL AND p.video_path<>''))";
            $items=posts(implode(' AND ',$where),$args,80,false,false,true);
            out(['items'=>$items,'count'=>count($items),'type'=>$type]);
        }
        case 'premiumGiftList': {
            $uid=need();
            $rows=q("SELECT g.id,g.sender_id,g.tier,g.billing_period,g.amount_afn,g.status,g.staff_note,g.created,u.name AS sender_name,u.handle AS sender_handle
                     FROM nawa_premium_gifts g JOIN users u ON u.id=g.sender_id
                     WHERE g.recipient_id=? ORDER BY g.created DESC LIMIT 30",[$uid])->fetchAll();
            out(array_map(static function($r){return ['id'=>(string)$r['id'],'tier'=>$r['tier'],'period'=>$r['billing_period'],'amount_afn'=>(int)$r['amount_afn'],'status'=>$r['status'],'staff_note'=>$r['staff_note'],'created'=>(int)$r['created'],'sender'=>['name'=>$r['sender_name'],'handle'=>$r['sender_handle']]];},$rows));
        }
        case 'premiumSupportList': {
            $uid=need();
            $rows=q("SELECT id,category,subject,details,priority,status,staff_note,created,updated FROM nawa_premium_support_tickets WHERE user_id=? ORDER BY created DESC LIMIT 50",[$uid])->fetchAll();
            out($rows);
        }
        case 'impersonationReportList': {
            $uid=need();
            $rows=q("SELECT id,target_handle,target_url,evidence_url,details,status,staff_note,created,updated FROM nawa_impersonation_reports WHERE reporter_id=? ORDER BY created DESC LIMIT 30",[$uid])->fetchAll();
            out($rows);
        }
        case 'premiumParityAdminQueue': {
            needStaff(['admin']); throttle('premium-parity-admin-queue',60,600);
            ensureOrganizationAffiliationTables(true); ensureSponsoredAdsCampaignColumns();
            $verificationRows=q("SELECT v.*,u.name AS username,u.handle,u.avatar,u.verified_tier AS account_verified_tier
                FROM verification_requests v JOIN users u ON u.id=v.user_id
                WHERE v.status='pending' ORDER BY v.created ASC,v.id ASC LIMIT 100")->fetchAll();
            $verification=[];
            foreach($verificationRows as $r){$rid=(string)$r['id'];$verification[]=[
                'id'=>$rid,'user_id'=>(string)$r['user_id'],
                'user'=>['id'=>(string)$r['user_id'],'name'=>(string)$r['username'],'handle'=>(string)$r['handle'],'avatar'=>!empty($r['avatar'])?optimizeMediaUrl($r['avatar'],200):null,'verified_tier'=>(string)($r['account_verified_tier']??'none')],
                'full_name'=>(string)$r['full_name'],'category'=>(string)$r['category'],'proof_links'=>(string)($r['proof_links']??''),'details'=>(string)($r['details']??''),
                'tier'=>(string)($r['requested_tier']??'blue'),'period'=>(string)($r['billing_period']??'month'),'amount_afn'=>(int)($r['amount_afn']??0),'payment_status'=>(string)($r['payment_status']??'not_required'),
                'organization_email'=>(string)($r['organization_email']??''),'website_url'=>(string)($r['website_url']??''),
                'organization_logo'=>!empty($r['organization_logo'])?mediaPublicUrl($r['organization_logo']):null,'has_organization_logo'=>!empty($r['organization_logo']),
                'has_registration_document'=>!empty($r['registration_document']),'registration_document_url'=>!empty($r['registration_document'])?'api.php?r=adminVerificationDocument&id='.$rid.'&type=registration':null,
                'has_authority_document'=>!empty($r['authority_document']),'authority_document_url'=>!empty($r['authority_document'])?'api.php?r=adminVerificationDocument&id='.$rid.'&type=authority':null,
                'has_private_id'=>!empty($r['private_id_file']),'private_id_url'=>!empty($r['private_id_file'])?'api.php?r=adminVerificationFile&id='.$rid:null,
                'has_payment_receipt'=>!empty($r['payment_receipt']),'payment_receipt_url'=>!empty($r['payment_receipt'])?'api.php?r=adminPaymentReceipt&type=verification&id='.$rid:null,
                'status'=>(string)$r['status'],'created'=>(int)$r['created'],'updated'=>(int)($r['updated']??$r['created'])
            ];}
            $tickets=q("SELECT t.*,u.name AS user_name,u.handle AS user_handle FROM nawa_premium_support_tickets t JOIN users u ON u.id=t.user_id WHERE t.status IN ('open','in_progress') AND t.priority IN ('vip','priority') ORDER BY FIELD(t.priority,'vip','priority'),t.created ASC LIMIT 100")->fetchAll();
            $reports=q("SELECT r.*,u.name AS reporter_name,u.handle AS reporter_handle,t.name AS target_name FROM nawa_impersonation_reports r JOIN users u ON u.id=r.reporter_id LEFT JOIN users t ON t.id=r.target_user_id WHERE r.status IN ('open','reviewing') ORDER BY r.created ASC LIMIT 100")->fetchAll();
            $gifts=q("SELECT g.id,g.sender_id,g.recipient_id,g.recipient_handle,g.tier,g.billing_period,g.amount_afn,g.status,g.staff_note,g.created,s.name AS sender_name,s.handle AS sender_handle,r.name AS recipient_name FROM nawa_premium_gifts g JOIN users s ON s.id=g.sender_id JOIN users r ON r.id=g.recipient_id WHERE g.status='pending' ORDER BY g.created ASC LIMIT 100")->fetchAll();
            $sponsoredRows=q("SELECT a.*,u.name AS username,u.handle,u.avatar FROM sponsored_ads a JOIN users u ON u.id=a.user_id WHERE a.status='pending' ORDER BY a.created ASC LIMIT 100")->fetchAll();
            $sponsored=[];foreach($sponsoredRows as $r)$sponsored[]=['id'=>(string)$r['id'],'post_id'=>!empty($r['post_id'])?(string)$r['post_id']:null,'user'=>['id'=>(string)$r['user_id'],'name'=>(string)$r['username'],'handle'=>(string)$r['handle'],'avatar'=>!empty($r['avatar'])?optimizeMediaUrl($r['avatar'],200):null],'text'=>(string)($r['text']??''),'img'=>!empty($r['image_path'])?mediaPublicUrl($r['image_path']):null,'video'=>!empty($r['video_path'])?mediaPublicVideoUrl($r['video_path']):null,'link_url'=>(string)($r['link_url']??''),'budget_afn'=>(int)($r['amount_afn']??0),'amount_afn'=>(int)($r['amount_afn']??0),'duration_days'=>(int)($r['duration_days']??30),'target_region'=>(string)($r['target_region']??'افغانستان'),'has_payment_receipt'=>!empty($r['payment_receipt']),'payment_receipt_url'=>!empty($r['payment_receipt'])?'api.php?r=adminPaymentReceipt&type=sponsored&id='.(string)$r['id']:null,'organization_id'=>!empty($r['organization_id'])?(string)$r['organization_id']:null,'credit_funded'=>!empty($r['credit_funded']),'status'=>(string)$r['status'],'created'=>(int)$r['created']];
            out(['verification'=>$verification,'support'=>$tickets,'impersonation'=>$reports,'gifts'=>$gifts,'sponsored'=>$sponsored]);
        }
        default: fail('لار ونه موندل شوه',404);
    }
}

function nawaHandlePremiumParityWrite(string $route): void {
    nawaPremiumParityEnsureTables(true);
    switch ($route) {
        case 'articleSave': {
            $uid=need();requireCurrentTerms($uid);requireVerifiedPerkTier($uid,['blue','gold','gray'],'د مقالې خپرول د ټولو فعالو تایید شوو نښو لپاره دي.');
            $b=body();$id=filter_var($b['id']??null,FILTER_VALIDATE_INT);
            $title=validText($b['title']??null,3,180,'د مقالې سرلیک باید ۳ تر ۱۸۰ توري وي');
            $excerpt=isset($b['excerpt'])&&is_string($b['excerpt'])?trim($b['excerpt']):'';
            $body=validText($b['body']??null,50,50000,'د مقالې متن باید ۵۰ تر ۵۰ زره توري وي');
            $cover=isset($b['cover_url'])&&is_string($b['cover_url'])?trim($b['cover_url']):'';
            $status=isset($b['status'])&&is_string($b['status'])?$b['status']:'draft';
            if(len($excerpt)>500||!in_array($status,['draft','published'],true)||len($cover)>500)fail('د مقالې معلومات ناسم دي');
            if($cover!==''&&(!filter_var($cover,FILTER_VALIDATE_URL)||strtolower((string)parse_url($cover,PHP_URL_SCHEME))!=='https'))fail('د پوښ انځور باید HTTPS لینک وي');
            guardSpammyText($title."\n".$body);moderateUserText($uid,$title."\n".$body,true);
            $stamp=now();
            if($id){
                $existing=q('SELECT id,status,published_at FROM nawa_articles WHERE id=? AND author_id=? LIMIT 1',[$id,$uid])->fetch();
                if(!$existing)fail('مقاله ونه موندل شوه',404);
                q("UPDATE nawa_articles SET title=?,excerpt=?,body=?,cover_url=?,status=?,updated=?,published_at=CASE WHEN ?='published' THEN COALESCE(published_at,?) ELSE NULL END WHERE id=? AND author_id=?",
                  [$title,$excerpt,$body,$cover,$status,$stamp,$status,$stamp,$id,$uid]);
            } else {
                q("INSERT INTO nawa_articles (author_id,title,excerpt,body,cover_url,status,created,updated,published_at) VALUES (?,?,?,?,?,?, ?,?,?)",
                  [$uid,$title,$excerpt,$body,$cover,$status,$stamp,$stamp,$status==='published'?$stamp:null]);
                $id=(int)db()->lastInsertId();
            }
            out(['saved'=>true,'id'=>(string)$id,'status'=>$status]);
        }
        case 'articleDelete': {
            $uid=need();$b=body();$id=filter_var($b['id']??null,FILTER_VALIDATE_INT);
            if(!$id)fail('مقاله ونه موندل شوه',404);
            $deleted=q('DELETE FROM nawa_articles WHERE id=? AND author_id=?',[$id,$uid])->rowCount();
            if(!$deleted)fail('مقاله ونه موندل شوه',404);
            out(['deleted'=>true]);
        }
        case 'premiumGiftRequest': {
            $uid=need();requireCurrentTerms($uid);throttle('premium-gift:'.$uid,5,86400);
            $b=body();$handle=isset($b['recipient_handle'])&&is_string($b['recipient_handle'])?strtolower(ltrim(trim($b['recipient_handle']),'@')):'';
            $tier=isset($b['tier'])&&is_string($b['tier'])?$b['tier']:'gold';
            $period=isset($b['period'])&&is_string($b['period'])?$b['period']:'month';
            if(!preg_match('/^[a-z0-9_]{3,20}$/',$handle)||!in_array($tier,['gold','gray'],true)||!in_array($period,['month','year'],true))fail('د ډالۍ معلومات ناسم دي');
            $recipient=q("SELECT id,handle FROM users WHERE handle=? AND id<>? AND deactivated_at IS NULL AND (account_status='active' OR account_status IS NULL OR account_status='') LIMIT 1",[$handle,$uid])->fetch();
            if(!$recipient)fail('د ډالۍ اخیستونکي فعال حساب ونه موندل شو',404);
            $amount=$tier==='gold'?($period==='year'?12000:1000):($period==='year'?6000:500);
            if(empty($b['payment_receipt'])||!is_string($b['payment_receipt'])||strlen($b['payment_receipt'])>950000)fail('د ډالۍ بانکي رسید اړین دی');
            $receipt=privateImage($b['payment_receipt'],'receipt_');
            try{
                q("INSERT INTO nawa_premium_gifts (sender_id,recipient_id,recipient_handle,tier,billing_period,amount_afn,payment_receipt,status,created,updated) VALUES (?,?,?,?,?,?,?,'pending',?,?)",
                  [$uid,(int)$recipient['id'],$handle,$tier,$period,$amount,$receipt,now(),now()]);
            }catch(Throwable $e){deletePrivateImage($receipt);throw $e;}
            nawaStaffNotify('verification');
            out(['submitted'=>true,'status'=>'pending','recipient_handle'=>$handle,'tier'=>$tier,'period'=>$period,'amount_afn'=>$amount]);
        }
        case 'premiumSupportCreate': {
            $uid=need();requireCurrentTerms($uid);throttle('premium-support:'.$uid,8,86400);
            $b=body();$category=isset($b['category'])&&is_string($b['category'])?$b['category']:'account';
            $subject=validText($b['subject']??null,3,180,'د ملاتړ سرلیک ولیکئ');
            $details=validText($b['details']??null,10,8000,'د ستونزې بشپړ وضاحت ولیکئ');
            if(!in_array($category,['account','billing','verification','security','technical','organization'],true))fail('د ملاتړ کټګوري ناسم ده');
            $tier=nawaPremiumParityUserTier($uid);$priority=$tier!=='none'?'vip':'standard';
            $stamp=now();
            q("INSERT INTO nawa_premium_support_tickets (user_id,category,subject,details,priority,status,created,updated) VALUES (?,?,?,?,?,'open',?,?)",
              [$uid,$category,$subject,$details,$priority,$stamp,$stamp]);
            nawaStaffNotify('support');
            out(['submitted'=>true,'status'=>'open','priority'=>$priority,'id'=>(string)db()->lastInsertId()]);
        }
        case 'impersonationReportCreate': {
            $uid=need();requireCurrentTerms($uid);throttle('personal-impersonation-report:'.$uid,6,86400);
            $b=body();$handle=isset($b['target_handle'])&&is_string($b['target_handle'])?strtolower(ltrim(trim($b['target_handle']),'@')):'';
            $url=isset($b['target_url'])&&is_string($b['target_url'])?trim($b['target_url']):'';
            $evidence=isset($b['evidence_url'])&&is_string($b['evidence_url'])?trim($b['evidence_url']):'';
            $details=validText($b['details']??null,10,4000,'د جعل وضاحت او د ثبوت معلومات ولیکئ');
            if(!preg_match('/^[a-z0-9_]{3,20}$/',$handle))fail('د راپور شوي حساب کارن نوم ناسم دی');
            foreach(['target_url'=>$url,'evidence_url'=>$evidence] as $field=>$link)if($link!==''&&(!filter_var($link,FILTER_VALIDATE_URL)||!in_array(strtolower((string)parse_url($link,PHP_URL_SCHEME)),['http','https'],true)))fail('د راپور لینک ناسم دی: '.$field);
            $target=q('SELECT id FROM users WHERE handle=? LIMIT 1',[$handle])->fetchColumn();
            $stamp=now();
            q("INSERT INTO nawa_impersonation_reports (reporter_id,target_user_id,target_handle,target_url,evidence_url,details,status,created,updated) VALUES (?,?,?,?,?,?,'open',?,?)",
              [$uid,$target?(int)$target:null,$handle,$url,$evidence,$details,$stamp,$stamp]);
            nawaStaffNotify('report');
            out(['submitted'=>true,'status'=>'open','id'=>(string)db()->lastInsertId()]);
        }
        case 'premiumParityAdminAction': {
            $staff=needStaff(['admin']);throttle('premium-parity-admin-action:'.$staff['id'],60,600);
            $b=body();$type=isset($b['type'])&&is_string($b['type'])?$b['type']:'';$id=filter_var($b['id']??null,FILTER_VALIDATE_INT);
            $action=isset($b['action'])&&is_string($b['action'])?$b['action']:'';
            $note=isset($b['note'])&&is_string($b['note'])?trim($b['note']):'';
            if(!$id||len($note)>500||!in_array($type,['support','impersonation','gift'],true))fail('د اداري پرېکړې معلومات ناسم دي');
            $table=$type==='support'?'nawa_premium_support_tickets':($type==='impersonation'?'nawa_impersonation_reports':'nawa_premium_gifts');
            $allowed=$type==='support'?['in_progress','resolve','close']:($type==='impersonation'?['review','resolve','reject']:['approve','reject']);
            if(!in_array($action,$allowed,true))fail('د اداري پرېکړې ډول ناسم دی');
            $row=q('SELECT * FROM '.$table.' WHERE id=? LIMIT 1',[$id])->fetch();
            if(!$row)fail('غوښتنه ونه موندل شوه',404);
            if($type==='gift'){
                if($row['status']!=='pending')fail('د ډالۍ غوښتنه مخکې ارزول شوې ده',409);
                $status=$action==='approve'?'approved':'rejected';
                q('UPDATE nawa_premium_gifts SET status=?,staff_note=?,reviewed_by=?,updated=? WHERE id=?',[$status,$note,$staff['id'],now(),$id]);
                nawaTell((int)$row['sender_id'],$status==='approved'?'premium_gift_approved':'premium_gift_rejected',(string)$row['recipient_handle'],'verification');
                nawaTell((int)$row['recipient_id'],'premium_gift_received',(string)$row['tier'],'verification');
            } elseif($type==='support'){
                $status=$action==='resolve'?'resolved':($action==='close'?'closed':'in_progress');
                q('UPDATE nawa_premium_support_tickets SET status=?,staff_note=?,reviewed_by=?,updated=? WHERE id=?',[$status,$note,$staff['id'],now(),$id]);
                nawaTell((int)$row['user_id'],'support_ticket_update',(string)$id,'support');
            } else {
                $status=$action==='resolve'?'resolved':($action==='reject'?'rejected':'reviewing');
                q('UPDATE nawa_impersonation_reports SET status=?,staff_note=?,reviewed_by=?,updated=? WHERE id=?',[$status,$note,$staff['id'],now(),$id]);
                nawaTell((int)$row['reporter_id'],'impersonation_report_update',(string)$id,'report');
            }
            audit($staff['id'],'premium_parity_'.$type.'_'.$status,$type,(string)$id,$note);
            out(['saved'=>true,'status'=>$status]);
        }
        default: fail('لار ونه موندل شوه',404);
    }
}
