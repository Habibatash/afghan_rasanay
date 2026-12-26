# Nawa / نوا — Store Listing

This file contains copy-ready store text and implementation-aware notes for the Google Play Data safety and Apple App Privacy forms.

## App name

**Nawa / نوا**

## Short description

### Pashto

> له خلکو سره وصل شئ، پوسټونه شریک کړئ او خبرې اترې وکړئ.

### English

> Connect, share posts, follow people, and join conversations.

## Full description

### Pashto

> نوا (Nawa) د خلکو د نښلولو او د نظرونو د شریکولو لپاره یوه ټولنیزه شبکه ده.
>
> خپل حساب جوړ کړئ او پروفایل مو تنظیم کړئ. د متن، عکسونو او ویډیوګانو له لارې خپل پوسټونه او تازه معلومات شریک کړئ.
>
> نور حسابونه تعقیب کړئ، پوسټونه خوښ کړئ، نظرونه او ځوابونه ولیکئ، او د خبرتیاوو له لارې له نویو تعاملاتو خبر شئ.
>
> د پیغامونو له لارې له نورو کاروونکو سره اړیکه ونیسئ. په هغو ژوندیو ناستو کې چې دا ځانګړنه پکې فعاله وي، د غږ او ویډیو امکانات وکاروئ.
>
> د حساب د محرمیت تنظیمات او د ټولنې اصول په پام کې ونیسئ. د محرمیت تګلاره، د کارولو شرایط، د ټولنې اصول، د مرستې مرکز او د حساب حذفولو لارښود د نوا په عامه وېبپاڼه کې شته.
>
> نوا وکاروئ، خپل غږ شریک کړئ او له ټولنې سره په درناوي اړیکه وساتئ.

### English

> Nawa is a social network for connecting with people and sharing updates.
>
> Create an account and set up your profile. Share posts and updates using text, photos, and videos.
>
> Follow other accounts, like posts, write comments and replies, and stay informed about new interactions through notifications.
>
> Use messaging to communicate with other users. Where live sessions are available, take part using supported audio and video features.
>
> Review your account privacy settings and follow the community rules. Nawa's public website provides the Privacy Policy, Terms of Use, Community Rules, Help Center, and account-deletion instructions.
>
> Join Nawa, share your voice, and take part in the community respectfully.

## Category

**Social**

## Data Safety / App Privacy — submission notes

> **Important:** These notes are a preparation guide, not a completed legal or store declaration. Confirm the production build, backend configuration, and current third-party SDK behavior before submitting either store form. Store forms must describe actual collection, sharing, purposes, retention, security, and deletion behavior.

### Data described by the current Privacy Policy

The published Privacy Policy currently describes the following categories:

- **Account and profile information:** name, username/handle, email address, date of birth, profile photo, and biography.
- **User content and communications:** posts, comments, replies, messages, and user-uploaded media.
- **App activity and social interactions:** likes, follows, and related interactions.
- **Technical and security information:** session identifiers, basic device or browser information, and security / abuse-prevention logs.
- **Media processing:** photos and videos submitted by users may be delivered or processed through a media provider such as Cloudinary, as described in the policy.

The app also includes integrations or dependencies for Google Sign-In, Firebase messaging, and LiveKit real-time audio/video. Verify the exact data each enabled integration receives in the production configuration. In particular, review authentication data, push-notification tokens, identifiers, diagnostics, and audio/video session processing.

### Permissions and user-initiated media

The iOS permission prompts explain that:

- **Camera:** used when a user chooses to take a photo or record a video for a post or profile.
- **Photo Library:** used when a user chooses a photo or video to share.
- **Microphone:** used for video with sound and supported voice/video live sessions.

Do not describe these permissions as background collection. Confirm the actual behavior of the shipped build and any additional permissions introduced by future SDKs.

### Items to verify in Google Play Data safety and Apple App Privacy

1. **Collection:** confirm whether each category above is collected by Nawa, its backend, hosting provider, or an SDK. Include any IP-derived or approximate-country information and any device or push-token identifiers actually processed.
2. **Sharing:** identify service providers that receive data to operate authentication, notifications, media delivery, hosting, database, or live audio/video. Distinguish service-provider processing from public posts and from sharing with other users. Do not mark “no sharing” without checking each provider.
3. **Public and private content:** explain that public posts and profile information may be visible to other users according to account and privacy settings. Confirm how private messages and protected-account content are handled.
4. **Purpose:** map each collected category to the real purpose, such as account creation and authentication, social features, notifications, media delivery, live sessions, security, and service operation.
5. **Encryption in transit:** verify all app, API, and provider connections used by the production build. The configured API base URL is HTTPS, but that alone does not verify every integration or endpoint.
6. **Retention and deletion:** confirm actual retention periods for backend records, uploaded media, logs, backups, and provider-held data. Test the account-deletion flow and describe any lawful or operational retention exceptions.
7. **Tracking and advertising:** review all SDKs and any sponsored-content or advertising integrations. Do not claim that the app does not track users, or that no advertising-related data is processed, until the production SDK and provider configuration has been checked.
8. **Diagnostics:** declare crash, performance, and diagnostic data only if the shipped app or an enabled provider actually collects it. Do not infer collection merely from a package being present.

### Initial App Privacy review checklist

Use this as a verification checklist, not as a pre-filled privacy label:

- Contact information and account details (for example, email, name, username, and date of birth).
- User content (for example, posts, profile media, uploaded photos/videos, and messages).
- Identifiers (for example, account IDs and push-notification/device tokens, if collected).
- Usage data (for example, social interactions and feature activity, if retained).
- Diagnostics (only if collected by the app or an enabled SDK).
- Location: the current iOS plist does not request GPS location permission. Check whether the backend or hosting stack derives approximate country or other location information from network metadata before answering location questions.

The current Privacy Policy states that personal information is not sold. Re-check that statement against all live integrations and business practices before relying on it in a store submission.

## Public policy and support links

- **Privacy Policy:** https://afghanrasanay.kesug.com/privacy.html
- **Terms of Use:** https://afghanrasanay.kesug.com/terms.html
- **Account Deletion:** https://afghanrasanay.kesug.com/account-deletion.html
- **Community Rules:** https://afghanrasanay.kesug.com/community-rules.html
- **Help Center:** https://afghanrasanay.kesug.com/help.html
