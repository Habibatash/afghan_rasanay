<?php
/* Creator-facing account metrics and eligibility snapshot. */
/** Private readiness summary for the signed-in account. Never returns date of birth or exact age. */
function creatorReadinessSnapshot(int $uid): array {
    $age = parentalAge($uid);
    $account = q('SELECT account_status,deactivated_at,role,verified,verified_tier,badge_expires_at,verified_until FROM users WHERE id=? LIMIT 1', [$uid])->fetch() ?: [];
    $since = now() - (90 * 86400000);
    $postsSince = now() - (30 * 86400000);
    $followers = (int)q('SELECT COUNT(*) FROM follows WHERE followee_id=?', [$uid])->fetchColumn();
    $verifiedFollowers = (int)q("SELECT COUNT(*) FROM follows f JOIN users u ON u.id=f.follower_id
        WHERE f.followee_id=? AND u.deactivated_at IS NULL
          AND (u.account_status='active' OR u.account_status IS NULL OR u.account_status='')
          AND CASE WHEN u.verified_tier IN ('blue','gold','gray') THEN u.verified_tier WHEN u.verified=1 THEN 'blue' ELSE 'none' END IN ('blue','gold','gray')
          AND COALESCE(u.verification_review_status,'approved')<>'pending_re_review'
          AND (u.badge_expires_at IS NULL OR u.badge_expires_at=0 OR u.badge_expires_at>=?)",
        [$uid, now()])->fetchColumn();
    $posts30 = (int)q('SELECT COUNT(*) FROM posts WHERE user_id=? AND created>=?', [$uid,$postsSince])->fetchColumn();
    $impressions90 = 0;
    try {
        if (function_exists('nawaEnsureCreatorImpressionTables') && nawaEnsureCreatorImpressionTables(false)) {
            $impressions90 = (int)q('SELECT COUNT(*) FROM nawa_creator_home_impressions WHERE creator_id=? AND occurred_at>=?', [$uid,$since])->fetchColumn();
        }
    } catch (Throwable $e) {
        error_log('[afghan-rasanay] Creator impression metrics unavailable.');
    }
    $ageKnown = $age !== null;
    $adult = $ageKnown && $age >= 18;
    $status = strtolower(trim((string)($account['account_status'] ?? 'active')));
    $accountActive = empty($account['deactivated_at']) && in_array($status, ['active', ''], true);
    $tier = function_exists('activeTier')
        ? activeTier($account['verified_tier'] ?? ((int)($account['verified']??0) ? 'blue' : 'none'), $account['badge_expires_at'] ?? $account['verified_until'] ?? null)
        : strtolower((string)($account['verified_tier'] ?? 'none'));
    $role = strtolower(trim((string)($account['role'] ?? 'user')));
    // All three active verification tiers can use Creator monetization. Existing
    // age, account-status, audience and public-office policy checks still apply.
    $creatorTypeEligible = in_array($tier, ['blue','gold','gray'], true)
        && !in_array($role, ['government','government_official','politician','political'], true);
    $originalRewardsReady = $adult && $accountActive && $creatorTypeEligible
        && $verifiedFollowers >= 500 && $impressions90 >= 500000;
    $subscriptionsReady = $adult && $accountActive && $creatorTypeEligible
        && $verifiedFollowers >= 2000 && $impressions90 >= 5000000;
    return [
        'age_known' => $ageKnown ? 1 : 0,
        'age_18_plus' => $adult ? 1 : 0,
        'is_18_plus' => $adult ? 1 : 0,
        'account_active' => $accountActive ? 1 : 0,
        'verified_tier' => $tier,
        'creator_type_eligible' => $creatorTypeEligible ? 1 : 0,
        'followers' => $followers,
        'verified_followers' => $verifiedFollowers,
        'verified_followers_required' => 500,
        'posts_30d' => $posts30,
        'home_impressions_90d' => $impressions90,
        'original_content_impressions_required' => 500000,
        'subscriptions_impressions_required' => 5000000,
        'subscriptions_verified_followers_required' => 2000,
        'original_content_rewards_ready' => $originalRewardsReady ? 1 : 0,
        'subscriptions_ready' => $subscriptionsReady ? 1 : 0,
        'metrics_ready' => $originalRewardsReady ? 1 : 0,
        'creator_monetization_ready' => ($originalRewardsReady || $subscriptionsReady) ? 1 : 0,
        'age_gate_required' => 1,
        'measurement_window_days' => 90,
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
        $verifiedFollowers=(int)($readiness['verified_followers']??0);$homeImpressions90=(int)($readiness['home_impressions_90d']??0);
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
        $eligible=!empty($readiness['original_content_rewards_ready']);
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
                'verified_followers'=>$verifiedFollowers,'home_impressions_90d'=>$homeImpressions90,
            ],
            'eligibility'=>[
                'eligible'=>$eligible,'status'=>$eligible?'eligible':'building',
                'verified_followers_required'=>500,'home_impressions_90d_required'=>500000,
                'subscriptions_verified_followers_required'=>2000,'subscriptions_impressions_90d_required'=>5000000,
                'age_18_plus'=>(int)$readiness['age_18_plus'],'creator_type_eligible'=>(int)$readiness['creator_type_eligible'],
                'original_content_rewards_ready'=>(int)$readiness['original_content_rewards_ready'],'subscriptions_ready'=>(int)$readiness['subscriptions_ready'],
                'creator_monetization_ready'=>(int)$readiness['creator_monetization_ready'],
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
