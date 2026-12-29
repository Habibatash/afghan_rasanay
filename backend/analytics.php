<?php
/* Creator-facing account metrics and eligibility snapshot. */
/** Private readiness summary for the signed-in account. Never returns date of birth or exact age. */
function creatorReadinessSnapshot(int $uid): array {
    $age = parentalAge($uid);
    $account = q('SELECT account_status,deactivated_at FROM users WHERE id=? LIMIT 1', [$uid])->fetch() ?: [];
    $since = now() - (30 * 86400000);
    $followers = (int)q('SELECT COUNT(*) FROM follows WHERE followee_id=?', [$uid])->fetchColumn();
    $metrics = q("SELECT SUM(CASE WHEN created>=? THEN 1 ELSE 0 END) AS posts_30d,
                         COALESCE(SUM(CASE WHEN created>=? THEN views ELSE 0 END),0) AS views_30d
                  FROM posts WHERE user_id=?", [$since, $since, $uid])->fetch() ?: [];
    $posts30 = (int)($metrics['posts_30d'] ?? 0);
    $views30 = (int)($metrics['views_30d'] ?? 0);
    $ageKnown = $age !== null;
    $adult = $ageKnown && $age >= 18;
    $status = strtolower(trim((string)($account['account_status'] ?? 'active')));
    $accountActive = empty($account['deactivated_at']) && in_array($status, ['active', ''], true);
    $metricsReady = $followers >= 500 && $posts30 >= 5 && $views30 >= 10000;
    return [
        'age_known' => $ageKnown ? 1 : 0,
        'age_18_plus' => $adult ? 1 : 0,
        'is_18_plus' => $adult ? 1 : 0,
        'account_active' => $accountActive ? 1 : 0,
        'followers' => $followers,
        'posts_30d' => $posts30,
        'views_30d' => $views30,
        'followers_required' => 500,
        'posts_30d_required' => 5,
        'views_30d_required' => 10000,
        'metrics_ready' => $metricsReady ? 1 : 0,
        'creator_monetization_ready' => ($adult && $accountActive && $metricsReady) ? 1 : 0,
        'age_gate_required' => 1,
    ];
}

function nawaHandleAnalyticsRoute(string $route): void {
    switch ($route) {
case 'creatorReadiness': {
        $uid=need();
        out(creatorReadinessSnapshot((int)$uid));
    }

    case 'creatorDashboard': {
        ensureCreatorMonetizationTables(true);
        $uid=need(); requireVerifiedPerkTier((int)$uid, ['blue','gold','gray'], 'Creator Dashboard د ټولو فعالو تایید شوو نښو لپاره دی.'); requireAdultMonetization($uid); $readiness=creatorReadinessSnapshot((int)$uid); $since=now()-(30*86400000);
        $followers=(int)q('SELECT COUNT(*) FROM follows WHERE followee_id=?',[$uid])->fetchColumn();
        $metrics=q("SELECT COUNT(*) AS posts_total,
                    SUM(CASE WHEN created>=? THEN 1 ELSE 0 END) AS posts_30d,
                    COALESCE(SUM(views),0) AS views_total,
                    COALESCE(SUM(CASE WHEN created>=? THEN views ELSE 0 END),0) AS views_30d
                    FROM posts WHERE user_id=?",[$since,$since,$uid])->fetch();
        $likes=(int)q('SELECT COUNT(*) FROM likes l JOIN posts p ON p.id=l.post_id WHERE p.user_id=?',[$uid])->fetchColumn();
        $reposts=(int)q('SELECT COUNT(*) FROM reposts r JOIN posts p ON p.id=r.post_id WHERE p.user_id=?',[$uid])->fetchColumn();
        $comments=(int)q('SELECT COUNT(*) FROM comments c JOIN posts p ON p.id=c.post_id WHERE p.user_id=?',[$uid])->fetchColumn();
        $tips=(int)q("SELECT COALESCE(SUM(amount_afn),0) FROM creator_tips WHERE creator_id=? AND status='approved'",[$uid])->fetchColumn();
        $subscriptions=(int)q("SELECT COALESCE(SUM(amount_afn),0) FROM creator_subscriptions WHERE creator_id=? AND status='approved'",[$uid])->fetchColumn();
        $payouts=(int)q("SELECT COALESCE(SUM(amount_afn),0) FROM creator_payout_requests WHERE creator_id=? AND status IN ('pending','approved','paid')",[$uid])->fetchColumn();
        $paidOut=(int)q("SELECT COALESCE(SUM(amount_afn),0) FROM creator_payout_requests WHERE creator_id=? AND status='paid'",[$uid])->fetchColumn();
        $activeSubs=(int)q("SELECT COUNT(*) FROM creator_subscriptions WHERE creator_id=? AND status='approved' AND ends_at>?",[$uid,now()])->fetchColumn();
        $gross=$tips+$subscriptions;
        $available=max(0,$gross-$payouts);
        $eligible=$followers>=500 && (int)($metrics['posts_30d'] ?? 0)>=5 && (int)($metrics['views_30d'] ?? 0)>=10000;
        $recentTips=q("SELECT t.id,t.amount_afn,t.status,t.created,u.name,u.handle FROM creator_tips t JOIN users u ON u.id=t.supporter_id WHERE t.creator_id=? ORDER BY t.created DESC LIMIT 10",[$uid])->fetchAll();
        $recentSubs=q("SELECT s.id,s.amount_afn,s.plan,s.status,s.created,u.name,u.handle FROM creator_subscriptions s JOIN users u ON u.id=s.subscriber_id WHERE s.creator_id=? ORDER BY s.created DESC LIMIT 10",[$uid])->fetchAll();
        $recentPayouts=q("SELECT id,amount_afn,payout_method,status,created,staff_note FROM creator_payout_requests WHERE creator_id=? ORDER BY created DESC LIMIT 10",[$uid])->fetchAll();
        out([
            'metrics'=>[
                'followers'=>$followers,'posts_total'=>(int)($metrics['posts_total'] ?? 0),
                'posts_30d'=>(int)($metrics['posts_30d'] ?? 0),
                'views_total'=>(int)($metrics['views_total'] ?? 0),
                'views_30d'=>(int)($metrics['views_30d'] ?? 0),
                'likes'=>$likes,'reposts'=>$reposts,'comments'=>$comments,
                'engagement'=>$likes+$reposts+$comments,
            ],
            'eligibility'=>[
                'eligible'=>$eligible,'status'=>$eligible?'eligible':'building',
                'followers_required'=>500,'posts_30d_required'=>5,'views_30d_required'=>10000,
                'age_18_plus'=>1,'creator_monetization_ready'=>(int)$readiness['creator_monetization_ready'],
            ],
            'readiness'=>$readiness,
            'earnings'=>[
                'tips_approved'=>$tips,'subscriptions_approved'=>$subscriptions,
                'gross_approved'=>$gross,'payouts_reserved'=>$payouts,'paid_out'=>$paidOut,
                'available_afn'=>$available,'active_subscribers'=>$activeSubs,
            ],
            'recent_tips'=>array_map(static function($r){return ['id'=>(string)$r['id'],'amount_afn'=>(int)$r['amount_afn'],'status'=>$r['status'],'created'=>(int)$r['created'],'supporter'=>['name'=>$r['name'],'handle'=>$r['handle']]];},$recentTips),
            'recent_subscriptions'=>array_map(static function($r){return ['id'=>(string)$r['id'],'amount_afn'=>(int)$r['amount_afn'],'plan'=>$r['plan'],'status'=>$r['status'],'created'=>(int)$r['created'],'supporter'=>['name'=>$r['name'],'handle'=>$r['handle']]];},$recentSubs),
            'payout_requests'=>array_map(static function($r){return ['id'=>(string)$r['id'],'amount_afn'=>(int)$r['amount_afn'],'method'=>$r['payout_method'],'status'=>$r['status'],'created'=>(int)$r['created'],'staff_note'=>$r['staff_note']];},$recentPayouts),
        ]);
    }
        default: fail('لار ونه موندل شوه', 404);
    }
}
